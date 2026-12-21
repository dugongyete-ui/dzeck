//! DZECK IR — representasi antara bertipe (Fase 3).
//!
//! AST yang sudah lolos semantic diturunkan (*lowering*) menjadi IR:
//! nama variabel diganti nomor slot stack, tipe setiap ekspresi
//! diselesaikan, literal string dikumpulkan, dan simbol fungsi
//! ditentukan menurut ABI DZECK:
//!
//! - `fn main` -> simbol `main`
//! - fungsi DZECK lain `fn tambah` -> simbol `dzeck_tambah`
//! - fungsi `extern "C" fn puts` -> simbol persis `puts`
//!
//! Backend native (`codegen`) hanya membaca IR ini, tidak lagi AST,
//! sehingga target berikutnya (ARM, WebAssembly, Fase 9) tinggal
//! menulis backend baru di atas IR yang sama.
//!
//! Batas Fase 3 yang dinyatakan jujur: tipe 128-bit (`i128`/`u128`)
//! belum dapat dibangkitkan kodenya dan ditolak dengan pesan jelas;
//! nilai rentang hanya hidup sebagai pengendali `for`.

use std::collections::HashMap;
use std::fmt;

use crate::ast::{
    BinOp, Block, Expr, Ident, Item, ItemKind, Literal, Param, Pattern, Stmt, Type, TypeKind, UnOp,
};
use crate::semantic::{
    infer_subst, int_info, resolve_type_quiet, subst_ty, unify, EnumDef, StructDef, Ty,
};
use crate::token::Span;
use crate::token::{FloatSuffix, IntSuffix};

/// Program dalam bentuk IR.
#[derive(Debug, Clone)]
pub struct IrProgram {
    pub functions: Vec<IrFunction>,
    /// Literal string yang dipakai program (tanpa duplikat).
    pub strings: Vec<String>,
    /// Definisi struct/enum untuk pembangkitan drop/clone (Fase 5).
    pub(crate) structs: HashMap<String, StructDef>,
    pub(crate) enums: HashMap<String, EnumDef>,
}

/// Satu nilai heap lokal yang harus dibebaskan di akhir lingkup.
#[derive(Debug, Clone, PartialEq)]
pub struct DropInfo {
    pub slot: usize,
    pub flag: usize,
    pub ty: Ty,
}

#[derive(Debug, Clone, PartialEq)]
pub struct IrFunction {
    pub name: String,
    pub symbol: String,
    pub params: Vec<Ty>,
    pub param_flags: Vec<Option<usize>>,
    pub ret: Ty,
    /// Jumlah slot lokal 64-bit (termasuk parameter di slot awal).
    pub locals: usize,
    /// Tipe tiap slot lokal (indeks = nomor slot).
    pub locals_ty: Vec<Ty>,
    pub body: IrBlock,
}

#[derive(Debug, Clone, PartialEq)]
pub struct IrBlock {
    pub stmts: Vec<IrStmt>,
    /// Ekspresi ekor bernilai, bila ada.
    pub tail: Option<Box<IrExpr>>,
    /// Nilai heap milik lingkup blok ini, dibebaskan sesudah ekor
    /// dievaluasi (flag mencegah bebas ganda sesudah move).
    pub drops: Vec<DropInfo>,
}

#[derive(Debug, Clone, PartialEq)]
pub enum IrStmt {
    Let {
        slot: usize,
        init: Option<IrExpr>,
        flag: Option<usize>,
    },
    Expr(IrExpr),
    /// Bebaskan nilai heap sementara hasil ekspresi pernyataan.
    DropTemp {
        expr: IrExpr,
        ty: Ty,
    },
    Return(Option<IrExpr>, Vec<DropInfo>),
    While {
        cond: IrExpr,
        body: IrBlock,
    },
    Loop {
        body: IrBlock,
    },
    For {
        slot: usize,
        end_slot: usize,
        start: IrExpr,
        end: IrExpr,
        inclusive: bool,
        ty: Ty,
        body: IrBlock,
    },
    Break(Vec<DropInfo>),
    Continue(Vec<DropInfo>),
    /// Iterasi Vec/String (Fase 4).
    ForIter {
        slot: usize,
        iter_slot: usize,
        index_slot: usize,
        iter: IrExpr,
        iter_drop_ty: Option<Ty>,
        elem_ty: Ty,
        is_string: bool,
        body: IrBlock,
    },
}

#[derive(Debug, Clone, PartialEq)]
pub enum MatchTest {
    Always,
    Tag(i64),
    Int(i64),
    Str(usize),
    Float(u64),
}

#[derive(Debug, Clone, PartialEq)]
pub struct IrMatchArm {
    /// Uji pola: (jalur offset payload dari nilai match, uji).
    /// Jalur kosong = nilai match itu sendiri; mendukung pola
    /// bersarang seperti `Option::Some(Option::Some(n))`.
    pub tests: Vec<(Vec<usize>, MatchTest)>,
    /// (slot, jalur offset payload, tipe)
    pub bindings: Vec<(usize, Vec<usize>, Ty)>,
    pub body: IrExpr,
}

#[derive(Debug, Clone, PartialEq)]
pub enum IrExpr {
    /// Bit pola 64-bit nilai integer/bool/char.
    ConstInt(i64),
    ConstFloat(f64),
    /// Indeks ke `IrProgram::strings`.
    ConstStr(usize),
    Local(usize),
    Binary {
        op: BinOp,
        /// Tipe operand bersama (untuk aritmetika/perbandingan).
        ty: Ty,
        lhs_ty: Ty,
        rhs_ty: Ty,
        lhs: Box<IrExpr>,
        rhs: Box<IrExpr>,
    },
    Unary {
        op: UnOp,
        ty: Ty,
        operand: Box<IrExpr>,
    },
    Call {
        symbol: String,
        args: Vec<IrExpr>,
        /// Tipe tiap argumen (untuk klasifikasi register ABI).
        arg_tys: Vec<Ty>,
        ret: Ty,
    },
    Print {
        arg: Box<IrExpr>,
        ty: Ty,
        newline: bool,
    },
    Assign {
        slot: usize,
        flag: Option<usize>,
        ty: Ty,
        value: Box<IrExpr>,
    },
    If {
        cond: Box<IrExpr>,
        then: IrBlock,
        else_: Option<Box<IrExpr>>,
        ty: Ty,
    },
    Block(IrBlock),
    /// Alokasi heap sejumlah slot 64-bit (struct/enum/Option).
    Alloc {
        values: Vec<IrExpr>,
        tys: Vec<Ty>,
    },
    Field {
        base: Box<IrExpr>,
        index: usize,
        ty: Ty,
    },
    FieldAssign {
        base: Box<IrExpr>,
        index: usize,
        ty: Ty,
        value: Box<IrExpr>,
    },
    VecLit {
        elems: Vec<IrExpr>,
        elem_ty: Ty,
    },
    Index {
        base: Box<IrExpr>,
        index: Box<IrExpr>,
        elem_ty: Ty,
        is_string: bool,
    },
    IndexAssign {
        base: Box<IrExpr>,
        index: Box<IrExpr>,
        elem_ty: Ty,
        value: Box<IrExpr>,
    },
    Match {
        scrut_slot: usize,
        scrut_flag: Option<usize>,
        scrut_ty: Ty,
        scrut: Box<IrExpr>,
        arms: Vec<IrMatchArm>,
        ty: Ty,
    },
    /// Pindahkan nilai heap dari variabel (flag pemilik dimatikan).
    Move {
        slot: usize,
        flag: Option<usize>,
        ty: Ty,
    },
    /// Salin dalam (deep clone) nilai heap.
    Clone {
        operand: Box<IrExpr>,
        ty: Ty,
    },
    /// Alamat slot lokal (untuk &variabel).
    LocalAddr(usize),
    /// Baca lewat referensi.
    Deref {
        operand: Box<IrExpr>,
        ty: Ty,
    },
    /// Tulis lewat referensi &mut.
    AssignDeref {
        addr: Box<IrExpr>,
        value: Box<IrExpr>,
        ty: Ty,
    },
    /// Alamat fungsi (callback FFI).
    FnAddr(String),
    /// Nilai closure: lingkungan [alamat fungsi, capture...].
    Closure {
        symbol: String,
        captures: Vec<IrExpr>,
        capture_tys: Vec<Ty>,
    },
    /// Panggilan lewat pointer fungsi.
    CallIndirect {
        callee: Box<IrExpr>,
        args: Vec<IrExpr>,
        arg_tys: Vec<Ty>,
        ret: Ty,
    },
}

impl IrExpr {
    /// Tipe hasil ekspresi menurut catatan lowering.
    pub fn result_ty(&self, locals_ty: &[Ty]) -> Ty {
        match self {
            IrExpr::ConstInt(_) => Ty::Int(IntSuffix::I64),
            IrExpr::ConstFloat(_) => Ty::Float(FloatSuffix::F64),
            IrExpr::ConstStr(_) => Ty::Str,
            IrExpr::Local(slot) => locals_ty.get(*slot).cloned().unwrap_or(Ty::Error),
            IrExpr::Binary { op, ty, .. } => match op {
                BinOp::Eq
                | BinOp::NotEq
                | BinOp::Lt
                | BinOp::Gt
                | BinOp::LtEq
                | BinOp::GtEq
                | BinOp::And
                | BinOp::Or => Ty::Bool,
                BinOp::Add if *ty == Ty::Str => Ty::Str,
                _ => ty.clone(),
            },
            IrExpr::Unary { op, ty, .. } => match op {
                UnOp::Not => Ty::Bool,
                UnOp::Neg => ty.clone(),
                UnOp::Ref => Ty::Ref(Box::new(ty.clone()), false),
                UnOp::RefMut => Ty::Ref(Box::new(ty.clone()), true),
                UnOp::Deref => ty.clone(),
            },
            IrExpr::Move { ty, .. } | IrExpr::Clone { ty, .. } | IrExpr::Deref { ty, .. } => {
                ty.clone()
            }
            IrExpr::LocalAddr(slot) => Ty::Ref(
                Box::new(locals_ty.get(*slot).cloned().unwrap_or(Ty::Error)),
                false,
            ),
            IrExpr::AssignDeref { ty, .. } => ty.clone(),
            IrExpr::Call { ret, .. } => ret.clone(),
            IrExpr::Print { .. } => Ty::Unit,
            IrExpr::Assign { ty, .. } => ty.clone(),
            IrExpr::If { ty, .. } => ty.clone(),
            IrExpr::Block(b) => b
                .tail
                .as_ref()
                .map(|t| t.result_ty(locals_ty))
                .unwrap_or(Ty::Unit),
            IrExpr::Alloc { .. } => Ty::Error,
            IrExpr::Field { ty, .. } => ty.clone(),
            IrExpr::FieldAssign { ty, .. } => ty.clone(),
            IrExpr::VecLit { elem_ty, .. } => Ty::Vec(Box::new(elem_ty.clone())),
            IrExpr::Index { elem_ty, .. } => elem_ty.clone(),
            IrExpr::IndexAssign { elem_ty, .. } => elem_ty.clone(),
            IrExpr::Match { ty, .. } => ty.clone(),
            IrExpr::FnAddr(_) => Ty::Ptr(Box::new(Ty::Unit), false),
            IrExpr::CallIndirect { ret, .. } => ret.clone(),
            IrExpr::Closure { .. } => Ty::FnPtr(vec![], Box::new(Ty::Int(IntSuffix::I64))),
        }
    }
}

#[derive(Debug, Clone)]
struct SigInfo {
    type_params: Vec<String>,
    params: Vec<Ty>,
    ret: Ty,
    symbol: String,
    item_idx: usize,
}

#[derive(Debug, Clone)]
struct MethodInfo {
    type_params: Vec<String>,
    params: Vec<Ty>,
    ret: Ty,
    impl_idx: usize,
    method_idx: usize,
}

enum Job {
    Fn {
        item_idx: usize,
        subst: HashMap<String, Ty>,
        symbol: String,
        name: String,
    },
    Closure {
        idx: usize,
        capture_names: Vec<String>,
        capture_tys: Vec<Ty>,
        symbol: String,
    },
    Method {
        impl_idx: usize,
        method_idx: usize,
        subst: HashMap<String, Ty>,
        symbol: String,
        name: String,
        self_ty: Option<Ty>,
    },
}

fn mangle_ty(ty: &Ty) -> String {
    match ty {
        Ty::Int(s) => s.nama().to_string(),
        Ty::Float(f) => f.nama().to_string(),
        Ty::Bool => "bool".into(),
        Ty::Char => "char".into(),
        Ty::Str => "String".into(),
        Ty::Unit => "unit".into(),
        Ty::Range(e) => format!("Range_{}", mangle_ty(e)),
        Ty::Named(nama, args) => {
            let dasar = nama.replace("::", "__");
            if args.is_empty() {
                dasar
            } else {
                format!(
                    "{}_{}",
                    dasar,
                    args.iter().map(mangle_ty).collect::<Vec<_>>().join("_")
                )
            }
        }
        Ty::Vec(e) => format!("Vec_{}", mangle_ty(e)),
        Ty::Map(k, v) => format!("Map_{}_{}", mangle_ty(k), mangle_ty(v)),
        Ty::Option(e) => format!("Option_{}", mangle_ty(e)),
        Ty::Ref(e, _) => format!("Ref_{}", mangle_ty(e)),
        Ty::Ptr(e, _) => format!("Ptr_{}", mangle_ty(e)),
        Ty::FnPtr(params, ret) => format!(
            "FnPtr_{}_{}",
            params.iter().map(mangle_ty).collect::<Vec<_>>().join("_"),
            mangle_ty(ret)
        ),
        Ty::Param(nama) => nama.clone(),
        Ty::Error => "error".into(),
    }
}

fn mangle_subst(type_params: &[String], subst: &HashMap<String, Ty>) -> String {
    type_params
        .iter()
        .map(|p| subst.get(p).map(mangle_ty).unwrap_or_else(|| p.clone()))
        .collect::<Vec<_>>()
        .join("_")
}

fn symbol_for(name: &str, extern_: bool) -> String {
    if extern_ || name == "main" {
        name.to_string()
    } else {
        format!("dzeck_{}", name)
    }
}

fn check_supported(ty: &Ty, konteks: &str) -> Result<(), String> {
    match ty {
        Ty::Int(s) if int_info(*s).1 > 64 => Err(format!(
            "error[E0301]: tipe {} pada {} belum dapat dibangkitkan kodenya pada Fase 3 (backend 64-bit); gunakan i64/u64 atau lebih kecil",
            ty, konteks
        )),
        Ty::Range(inner) | Ty::Vec(inner) | Ty::Option(inner) => {
            check_supported(inner, konteks)
        }
        Ty::Map(k, v) => {
            check_supported(k, konteks)?;
            check_supported(v, konteks)
        }
        Ty::Named(_, args) => {
            for a in args {
                check_supported(a, konteks)?;
            }
            Ok(())
        }
        _ => Ok(()),
    }
}

fn stdlib_ret(nama: &str) -> Option<Ty> {
    let i64_ty = Ty::Int(IntSuffix::I64);
    let f64_ty = Ty::Float(FloatSuffix::F64);
    Some(match nama {
        "args" => Ty::Vec(Box::new(Ty::Str)),
        "chars" => Ty::Vec(Box::new(Ty::Char)),
        "read_file" | "env_var" => Ty::Option(Box::new(Ty::Str)),
        "write_file" | "append_file" | "file_exists" | "runtime_available" => Ty::Bool,
        "read_line" | "to_string" | "join" | "run_command" | "python_eval" | "js_eval"
        | "java_eval" | "dotnet_eval" | "json_get" | "json_escape" | "csv_field" | "trim"
        | "upper" | "lower" | "http_response" | "sqlite_exec" => Ty::Str,
        "csv_count" => i64_ty.clone(),
        "split" => Ty::Vec(Box::new(Ty::Str)),
        "exit" | "sleep_ms" | "mutex_lock" | "mutex_unlock" | "panic" | "assert" | "http_serve" => {
            Ty::Unit
        }
        "thread_spawn" | "thread_join" | "time_ms" => i64_ty.clone(),
        "parse_i64" => Ty::Option(Box::new(i64_ty)),
        "parse_f64" => Ty::Option(Box::new(f64_ty)),
        "abs_i64" | "min_i64" | "max_i64" => i64_ty,
        "sqrt_f64" | "pow_f64" => f64_ty,
        _ => return None,
    })
}

fn stdlib_params(nama: &str) -> Option<Vec<Ty>> {
    let i64_ty = Ty::Int(IntSuffix::I64);
    let f64_ty = Ty::Float(FloatSuffix::F64);
    Some(match nama {
        "args" | "read_line" | "time_ms" | "mutex_lock" | "mutex_unlock" => vec![],
        "thread_spawn" => vec![
            Ty::FnPtr(vec![i64_ty.clone()], Box::new(i64_ty.clone())),
            i64_ty.clone(),
        ],
        "thread_join" | "sleep_ms" => vec![i64_ty.clone()],
        "panic" => vec![Ty::Str],
        "assert" => vec![Ty::Bool, Ty::Str],
        "read_file" | "file_exists" | "parse_i64" | "parse_f64" | "env_var" | "chars"
        | "run_command" | "python_eval" | "js_eval" | "java_eval" | "dotnet_eval"
        | "json_escape" | "csv_count" | "trim" | "upper" | "lower" | "runtime_available" => {
            vec![Ty::Str]
        }
        "write_file" | "append_file" | "json_get" | "split" | "sqlite_exec" => {
            vec![Ty::Str, Ty::Str]
        }
        "http_serve" => vec![i64_ty.clone(), Ty::FnPtr(vec![Ty::Str], Box::new(Ty::Str))],
        "http_response" => vec![i64_ty.clone(), Ty::Str, Ty::Str],
        "csv_field" => vec![Ty::Str, i64_ty.clone()],
        "join" => vec![Ty::Vec(Box::new(Ty::Str)), Ty::Str],
        "exit" => vec![Ty::Int(IntSuffix::I32)],
        "abs_i64" => vec![i64_ty],
        "min_i64" | "max_i64" => vec![i64_ty.clone(), i64_ty],
        "sqrt_f64" => vec![f64_ty],
        "pow_f64" => vec![f64_ty.clone(), f64_ty],
        _ => return None,
    })
}

// ===== Optimasi: constant folding =====

fn fold_expr(e: IrExpr) -> IrExpr {
    match e {
        IrExpr::Binary {
            op,
            ty,
            lhs_ty,
            rhs_ty,
            lhs,
            rhs,
        } => {
            let lhs = fold_expr(*lhs);
            let rhs = fold_expr(*rhs);
            if let (IrExpr::ConstInt(a), IrExpr::ConstInt(b)) = (&lhs, &rhs) {
                let (a, b) = (*a, *b);
                let hasil = match op {
                    BinOp::Add => Some(a.wrapping_add(b)),
                    BinOp::Sub => Some(a.wrapping_sub(b)),
                    BinOp::Mul => Some(a.wrapping_mul(b)),
                    BinOp::Div if b != 0 => Some(a.wrapping_div(b)),
                    BinOp::Rem if b != 0 => Some(a.wrapping_rem(b)),
                    BinOp::Eq => Some((a == b) as i64),
                    BinOp::NotEq => Some((a != b) as i64),
                    BinOp::Lt => Some((a < b) as i64),
                    BinOp::Gt => Some((a > b) as i64),
                    BinOp::LtEq => Some((a <= b) as i64),
                    BinOp::GtEq => Some((a >= b) as i64),
                    BinOp::And => Some(((a != 0) && (b != 0)) as i64),
                    BinOp::Or => Some(((a != 0) || (b != 0)) as i64),
                    _ => None,
                };
                if let Some(v) = hasil {
                    // Hormati lebar tipe sempit (luapan membungkus).
                    let v = if let Ty::Int(sfx) = &ty {
                        let (signed, bits) = int_info(*sfx);
                        if bits >= 64 {
                            v
                        } else {
                            let mask = (1i64 << bits) - 1;
                            let w = v & mask;
                            if signed && w >= (1i64 << (bits - 1)) {
                                w - (1i64 << bits)
                            } else {
                                w
                            }
                        }
                    } else {
                        v
                    };
                    return IrExpr::ConstInt(v);
                }
            }
            if let (IrExpr::ConstFloat(a), IrExpr::ConstFloat(b)) = (&lhs, &rhs) {
                let (a, b) = (*a, *b);
                match op {
                    BinOp::Add => return IrExpr::ConstFloat(a + b),
                    BinOp::Sub => return IrExpr::ConstFloat(a - b),
                    BinOp::Mul => return IrExpr::ConstFloat(a * b),
                    BinOp::Div => return IrExpr::ConstFloat(a / b),
                    BinOp::Eq => return IrExpr::ConstInt((a == b) as i64),
                    BinOp::NotEq => return IrExpr::ConstInt((a != b) as i64),
                    BinOp::Lt => return IrExpr::ConstInt((a < b) as i64),
                    BinOp::Gt => return IrExpr::ConstInt((a > b) as i64),
                    BinOp::LtEq => return IrExpr::ConstInt((a <= b) as i64),
                    BinOp::GtEq => return IrExpr::ConstInt((a >= b) as i64),
                    _ => {}
                }
            }
            // Identitas aljabar aman.
            match (&op, &lhs, &rhs) {
                (BinOp::Add, _, IrExpr::ConstInt(0)) => return lhs,
                (BinOp::Add, IrExpr::ConstInt(0), _) => return rhs,
                (BinOp::Sub, _, IrExpr::ConstInt(0)) => return lhs,
                (BinOp::Mul, _, IrExpr::ConstInt(1)) => return lhs,
                (BinOp::Mul, IrExpr::ConstInt(1), _) => return rhs,
                _ => {}
            }
            IrExpr::Binary {
                op,
                ty,
                lhs_ty,
                rhs_ty,
                lhs: Box::new(lhs),
                rhs: Box::new(rhs),
            }
        }
        IrExpr::Unary { op, ty, operand } => {
            let operand = fold_expr(*operand);
            if let IrExpr::ConstInt(a) = operand {
                return IrExpr::ConstInt(match op {
                    UnOp::Neg => a.wrapping_neg(),
                    UnOp::Not => (a == 0) as i64,
                    _ => a,
                });
            }
            if let IrExpr::ConstFloat(a) = operand {
                if op == UnOp::Neg {
                    return IrExpr::ConstFloat(-a);
                }
            }
            IrExpr::Unary {
                op,
                ty,
                operand: Box::new(operand),
            }
        }
        IrExpr::Call {
            symbol,
            args,
            arg_tys,
            ret,
        } => IrExpr::Call {
            symbol,
            args: args.into_iter().map(fold_expr).collect(),
            arg_tys,
            ret,
        },
        IrExpr::Print { arg, ty, newline } => IrExpr::Print {
            arg: Box::new(fold_expr(*arg)),
            ty,
            newline,
        },
        IrExpr::Assign {
            slot,
            flag,
            ty,
            value,
        } => IrExpr::Assign {
            slot,
            flag,
            ty,
            value: Box::new(fold_expr(*value)),
        },
        IrExpr::If {
            cond,
            then,
            else_,
            ty,
        } => {
            let cond = fold_expr(*cond);
            if let IrExpr::ConstInt(c) = cond {
                if c != 0 {
                    return IrExpr::Block(fold_block(then));
                }
                return match else_ {
                    Some(e) => fold_expr(*e),
                    None => IrExpr::ConstInt(0),
                };
            }
            IrExpr::If {
                cond: Box::new(cond),
                then: fold_block(then),
                else_: else_.map(|e| Box::new(fold_expr(*e))),
                ty,
            }
        }
        IrExpr::Block(b) => IrExpr::Block(fold_block(b)),
        IrExpr::Alloc { values, tys } => IrExpr::Alloc {
            values: values.into_iter().map(fold_expr).collect(),
            tys,
        },
        IrExpr::Field { base, index, ty } => IrExpr::Field {
            base: Box::new(fold_expr(*base)),
            index,
            ty,
        },
        IrExpr::FieldAssign {
            base,
            index,
            ty,
            value,
        } => IrExpr::FieldAssign {
            base: Box::new(fold_expr(*base)),
            index,
            ty,
            value: Box::new(fold_expr(*value)),
        },
        IrExpr::VecLit { elems, elem_ty } => IrExpr::VecLit {
            elems: elems.into_iter().map(fold_expr).collect(),
            elem_ty,
        },
        IrExpr::Index {
            base,
            index,
            elem_ty,
            is_string,
        } => IrExpr::Index {
            base: Box::new(fold_expr(*base)),
            index: Box::new(fold_expr(*index)),
            elem_ty,
            is_string,
        },
        IrExpr::IndexAssign {
            base,
            index,
            elem_ty,
            value,
        } => IrExpr::IndexAssign {
            base: Box::new(fold_expr(*base)),
            index: Box::new(fold_expr(*index)),
            elem_ty,
            value: Box::new(fold_expr(*value)),
        },
        IrExpr::Match {
            scrut_slot,
            scrut_flag,
            scrut_ty,
            scrut,
            arms,
            ty,
        } => IrExpr::Match {
            scrut_slot,
            scrut_flag,
            scrut_ty,
            scrut: Box::new(fold_expr(*scrut)),
            arms: arms
                .into_iter()
                .map(|a| IrMatchArm {
                    body: fold_expr(a.body),
                    ..a
                })
                .collect(),
            ty,
        },
        IrExpr::Clone { operand, ty } => IrExpr::Clone {
            operand: Box::new(fold_expr(*operand)),
            ty,
        },
        IrExpr::Deref { operand, ty } => IrExpr::Deref {
            operand: Box::new(fold_expr(*operand)),
            ty,
        },
        IrExpr::AssignDeref { addr, value, ty } => IrExpr::AssignDeref {
            addr: Box::new(fold_expr(*addr)),
            value: Box::new(fold_expr(*value)),
            ty,
        },
        IrExpr::Closure {
            symbol,
            captures,
            capture_tys,
        } => IrExpr::Closure {
            symbol,
            captures: captures.into_iter().map(fold_expr).collect(),
            capture_tys,
        },
        IrExpr::CallIndirect {
            callee,
            args,
            arg_tys,
            ret,
        } => IrExpr::CallIndirect {
            callee: Box::new(fold_expr(*callee)),
            args: args.into_iter().map(fold_expr).collect(),
            arg_tys,
            ret,
        },
        lain => lain,
    }
}

fn fold_block(b: IrBlock) -> IrBlock {
    IrBlock {
        stmts: b.stmts.into_iter().map(fold_stmt).collect(),
        tail: b.tail.map(|t| Box::new(fold_expr(*t))),
        drops: b.drops,
    }
}

fn fold_stmt(s: IrStmt) -> IrStmt {
    match s {
        IrStmt::Let { slot, init, flag } => IrStmt::Let {
            slot,
            init: init.map(fold_expr),
            flag,
        },
        IrStmt::Expr(e) => IrStmt::Expr(fold_expr(e)),
        IrStmt::DropTemp { expr, ty } => IrStmt::DropTemp {
            expr: fold_expr(expr),
            ty,
        },
        IrStmt::Return(v, drops) => IrStmt::Return(v.map(fold_expr), drops),
        IrStmt::While { cond, body } => IrStmt::While {
            cond: fold_expr(cond),
            body: fold_block(body),
        },
        IrStmt::Loop { body } => IrStmt::Loop {
            body: fold_block(body),
        },
        IrStmt::For {
            slot,
            end_slot,
            start,
            end,
            inclusive,
            ty,
            body,
        } => IrStmt::For {
            slot,
            end_slot,
            start: fold_expr(start),
            end: fold_expr(end),
            inclusive,
            ty,
            body: fold_block(body),
        },
        IrStmt::ForIter {
            slot,
            iter_slot,
            index_slot,
            iter,
            iter_drop_ty,
            elem_ty,
            is_string,
            body,
        } => IrStmt::ForIter {
            slot,
            iter_slot,
            index_slot,
            iter: fold_expr(iter),
            iter_drop_ty,
            elem_ty,
            is_string,
            body: fold_block(body),
        },
        lain => lain,
    }
}

/// Optimasi program IR (constant folding + identitas aljabar +
/// cabang konstan). Dipanggil otomatis sesudah lowering.
pub fn optimize(program: &mut IrProgram) {
    for f in &mut program.functions {
        let body = std::mem::replace(
            &mut f.body,
            IrBlock {
                stmts: Vec::new(),
                tail: None,
                drops: Vec::new(),
            },
        );
        f.body = fold_block(body);
    }
}

#[derive(Clone)]
struct ClosureDef {
    params: Vec<Param>,
    ret: Option<Type>,
    body: Block,
    span: Span,
    captures: Vec<String>,
}

fn kumpulkan_closure_expr(e: &Expr, out: &mut Vec<ClosureDef>) {
    match e {
        Expr::Closure {
            params,
            ret,
            body,
            span,
        } => {
            let mut bound: Vec<String> = params.iter().map(|p| p.name.name.clone()).collect();
            kumpulkan_bound_block(body, &mut bound);
            let mut vars = Vec::new();
            kumpulkan_var_block(body, &mut vars);
            let mut captures: Vec<String> = Vec::new();
            for v in vars {
                if !bound.contains(&v) && !captures.contains(&v) {
                    captures.push(v);
                }
            }
            out.push(ClosureDef {
                params: params.clone(),
                ret: ret.clone(),
                body: body.clone(),
                span: *span,
                captures,
            });
            kumpulkan_closure_block(body, out);
        }
        Expr::Binary { lhs, rhs, .. } => {
            kumpulkan_closure_expr(lhs, out);
            kumpulkan_closure_expr(rhs, out);
        }
        Expr::Unary { operand, .. } | Expr::Await(operand, _) => {
            kumpulkan_closure_expr(operand, out)
        }
        Expr::Call { callee, args, .. } => {
            kumpulkan_closure_expr(callee, out);
            for a in args {
                kumpulkan_closure_expr(a, out);
            }
        }
        Expr::Method { receiver, args, .. } => {
            kumpulkan_closure_expr(receiver, out);
            for a in args {
                kumpulkan_closure_expr(a, out);
            }
        }
        Expr::Field { base, .. } => kumpulkan_closure_expr(base, out),
        Expr::Index { base, index, .. } => {
            kumpulkan_closure_expr(base, out);
            kumpulkan_closure_expr(index, out);
        }
        Expr::Assign { target, value, .. } => {
            kumpulkan_closure_expr(target, out);
            kumpulkan_closure_expr(value, out);
        }
        Expr::If {
            cond, then, else_, ..
        } => {
            kumpulkan_closure_expr(cond, out);
            kumpulkan_closure_block(then, out);
            if let Some(e2) = else_ {
                kumpulkan_closure_expr(e2, out);
            }
        }
        Expr::Block(b, _) => kumpulkan_closure_block(b, out),
        Expr::ArrayLit(elems, _) => {
            for a in elems {
                kumpulkan_closure_expr(a, out);
            }
        }
        Expr::StructLit { fields, .. } => {
            for (_, a) in fields {
                kumpulkan_closure_expr(a, out);
            }
        }
        Expr::Match {
            scrutinee: scrut,
            arms,
            ..
        } => {
            kumpulkan_closure_expr(scrut, out);
            for a in arms {
                kumpulkan_closure_expr(&a.body, out);
            }
        }
        Expr::Range { start, end, .. } => {
            kumpulkan_closure_expr(start, out);
            if let Some(e2) = end {
                kumpulkan_closure_expr(e2, out);
            }
        }
        _ => {}
    }
}

fn kumpulkan_closure_block(b: &Block, out: &mut Vec<ClosureDef>) {
    for stmt in &b.stmts {
        match stmt {
            Stmt::Let { init: Some(e), .. } => kumpulkan_closure_expr(e, out),
            Stmt::Const { init, .. } => kumpulkan_closure_expr(init, out),
            Stmt::Expr { expr, .. } => kumpulkan_closure_expr(expr, out),
            Stmt::Return { value: Some(e), .. } => kumpulkan_closure_expr(e, out),
            Stmt::While { cond, body, .. } => {
                kumpulkan_closure_expr(cond, out);
                kumpulkan_closure_block(body, out);
            }
            Stmt::Loop { body, .. } => kumpulkan_closure_block(body, out),
            Stmt::For { iter, body, .. } => {
                kumpulkan_closure_expr(iter, out);
                kumpulkan_closure_block(body, out);
            }
            _ => {}
        }
    }
}

fn kumpulkan_bound_block(b: &Block, bound: &mut Vec<String>) {
    for stmt in &b.stmts {
        match stmt {
            Stmt::Let { name, .. } | Stmt::Const { name, .. } => bound.push(name.name.clone()),
            Stmt::While { body, .. } | Stmt::Loop { body, .. } => {
                kumpulkan_bound_block(body, bound)
            }
            Stmt::For { var, body, .. } => {
                bound.push(var.name.clone());
                kumpulkan_bound_block(body, bound);
            }
            _ => {}
        }
    }
}

fn kumpulkan_var_block(b: &Block, vars: &mut Vec<String>) {
    for stmt in &b.stmts {
        match stmt {
            Stmt::Let { init: Some(e), .. } => kumpulkan_var_expr(e, vars),
            Stmt::Const { init, .. } => kumpulkan_var_expr(init, vars),
            Stmt::Expr { expr, .. } => kumpulkan_var_expr(expr, vars),
            Stmt::Return { value: Some(e), .. } => kumpulkan_var_expr(e, vars),
            Stmt::While { cond, body, .. } => {
                kumpulkan_var_expr(cond, vars);
                kumpulkan_var_block(body, vars);
            }
            Stmt::Loop { body, .. } => kumpulkan_var_block(body, vars),
            Stmt::For { iter, body, .. } => {
                kumpulkan_var_expr(iter, vars);
                kumpulkan_var_block(body, vars);
            }
            _ => {}
        }
    }
}

fn kumpulkan_var_expr(e: &Expr, vars: &mut Vec<String>) {
    match e {
        Expr::Var(id) => vars.push(id.name.clone()),
        Expr::Binary { lhs, rhs, .. } => {
            kumpulkan_var_expr(lhs, vars);
            kumpulkan_var_expr(rhs, vars);
        }
        Expr::Unary { operand, .. } | Expr::Await(operand, _) => kumpulkan_var_expr(operand, vars),
        Expr::Call { callee, args, .. } => {
            kumpulkan_var_expr(callee, vars);
            for a in args {
                kumpulkan_var_expr(a, vars);
            }
        }
        Expr::Method { receiver, args, .. } => {
            kumpulkan_var_expr(receiver, vars);
            for a in args {
                kumpulkan_var_expr(a, vars);
            }
        }
        Expr::Field { base, .. } => kumpulkan_var_expr(base, vars),
        Expr::Index { base, index, .. } => {
            kumpulkan_var_expr(base, vars);
            kumpulkan_var_expr(index, vars);
        }
        Expr::Assign { target, value, .. } => {
            kumpulkan_var_expr(target, vars);
            kumpulkan_var_expr(value, vars);
        }
        Expr::If {
            cond, then, else_, ..
        } => {
            kumpulkan_var_expr(cond, vars);
            kumpulkan_var_block(then, vars);
            if let Some(e2) = else_ {
                kumpulkan_var_expr(e2, vars);
            }
        }
        Expr::Block(b, _) => kumpulkan_var_block(b, vars),
        Expr::ArrayLit(elems, _) => {
            for a in elems {
                kumpulkan_var_expr(a, vars);
            }
        }
        Expr::StructLit { fields, .. } => {
            for (_, a) in fields {
                kumpulkan_var_expr(a, vars);
            }
        }
        Expr::Match {
            scrutinee: scrut,
            arms,
            ..
        } => {
            kumpulkan_var_expr(scrut, vars);
            for a in arms {
                kumpulkan_var_expr(&a.body, vars);
            }
        }
        _ => {}
    }
}

/// Turunkan AST (yang sudah lolos semantic) menjadi IR.
pub fn lower(items: &[Item]) -> Result<IrProgram, String> {
    // Registri tipe pengguna.
    let mut structs: HashMap<String, StructDef> = HashMap::new();
    let mut enums: HashMap<String, EnumDef> = HashMap::new();
    for item in items {
        match &item.kind {
            ItemKind::Struct {
                name,
                type_params,
                fields,
                ..
            } => {
                let tp: Vec<String> = type_params.iter().map(|p| p.name.clone()).collect();
                structs.insert(
                    name.name.clone(),
                    StructDef {
                        origin: None,
                        type_params: tp.clone(),
                        fields: fields
                            .iter()
                            .map(|f| (f.name.clone(), resolve_type_quiet(&f.ty, &tp), f.pub_))
                            .collect(),
                    },
                );
            }
            ItemKind::Enum {
                name,
                type_params,
                variants,
                ..
            } => {
                let tp: Vec<String> = type_params.iter().map(|p| p.name.clone()).collect();
                enums.insert(
                    name.name.clone(),
                    EnumDef {
                        type_params: tp.clone(),
                        variants: variants
                            .iter()
                            .map(|v| {
                                (
                                    v.name.clone(),
                                    v.fields
                                        .iter()
                                        .map(|t| resolve_type_quiet(t, &tp))
                                        .collect(),
                                )
                            })
                            .collect(),
                    },
                );
            }
            _ => {}
        }
    }

    let mut sigs: HashMap<String, SigInfo> = HashMap::new();
    let mut methods: HashMap<(String, String), MethodInfo> = HashMap::new();
    for (idx, item) in items.iter().enumerate() {
        match &item.kind {
            ItemKind::Fn {
                name,
                type_params,
                params,
                ret,
                ..
            } => {
                let tp: Vec<String> = type_params.iter().map(|p| p.name.clone()).collect();
                let params: Vec<Ty> = params
                    .iter()
                    .map(|p| resolve_type_quiet(&p.ty, &tp))
                    .collect();
                let ret = ret
                    .as_ref()
                    .map(|t| resolve_type_quiet(t, &tp))
                    .unwrap_or(Ty::Unit);
                sigs.insert(
                    name.name.clone(),
                    SigInfo {
                        type_params: tp,
                        params,
                        ret,
                        symbol: symbol_for(&name.name, false),
                        item_idx: idx,
                    },
                );
            }
            ItemKind::Extern { fns, .. } => {
                for f in fns {
                    let params: Vec<Ty> = f
                        .params
                        .iter()
                        .map(|p| resolve_type_quiet(&p.ty, &[]))
                        .collect();
                    let ret = f
                        .ret
                        .as_ref()
                        .map(|t| resolve_type_quiet(t, &[]))
                        .unwrap_or(Ty::Unit);
                    for t in params.iter().chain(std::iter::once(&ret)) {
                        check_supported(
                            t,
                            &format!("tanda tangan fungsi asing '{}'", f.name.name),
                        )?;
                    }
                    sigs.insert(
                        f.name.name.clone(),
                        SigInfo {
                            type_params: Vec::new(),
                            params,
                            ret,
                            symbol: symbol_for(&f.name.name, true),
                            item_idx: usize::MAX,
                        },
                    );
                }
            }
            ItemKind::Impl {
                type_params,
                target,
                methods: ms,
            } => {
                let target_name = target.path_string();
                for (midx, m) in ms.iter().enumerate() {
                    let mut tp: Vec<String> = type_params.iter().map(|p| p.name.clone()).collect();
                    tp.extend(m.type_params.iter().map(|p| p.name.clone()));
                    methods.insert(
                        (target_name.clone(), m.name.name.clone()),
                        MethodInfo {
                            type_params: tp.clone(),
                            params: m
                                .params
                                .iter()
                                .filter(|p| !p.is_self)
                                .map(|p| resolve_type_quiet(&p.ty, &tp))
                                .collect(),
                            ret: m
                                .ret
                                .as_ref()
                                .map(|t| resolve_type_quiet(t, &tp))
                                .unwrap_or(Ty::Unit),
                            impl_idx: idx,
                            method_idx: midx,
                        },
                    );
                }
            }
            _ => {}
        }
    }

    let mut closures: Vec<ClosureDef> = Vec::new();
    for item in items {
        match &item.kind {
            ItemKind::Fn { body, .. } => kumpulkan_closure_block(body, &mut closures),
            ItemKind::Impl { methods: ms, .. } => {
                for m in ms {
                    kumpulkan_closure_block(&m.body, &mut closures);
                }
            }
            _ => {}
        }
    }
    let mut strings: Vec<String> = Vec::new();
    let mut string_ids: HashMap<String, usize> = HashMap::new();
    let mut functions: Vec<IrFunction> = Vec::new();
    let mut queue: Vec<Job> = Vec::new();
    let mut queued: std::collections::HashSet<String> = std::collections::HashSet::new();

    for (idx, item) in items.iter().enumerate() {
        if let ItemKind::Fn {
            name, type_params, ..
        } = &item.kind
        {
            if type_params.is_empty() {
                let symbol = symbol_for(&name.name, false);
                queued.insert(symbol.clone());
                queue.push(Job::Fn {
                    item_idx: idx,
                    subst: HashMap::new(),
                    symbol,
                    name: name.name.clone(),
                });
            }
        }
    }

    let mut qi = 0;
    while qi < queue.len() {
        // Ambil pekerjaan tanpa meminjam queue selama lowering.
        let job = match &queue[qi] {
            Job::Fn {
                item_idx,
                subst,
                symbol,
                name,
            } => Job::Fn {
                item_idx: *item_idx,
                subst: subst.clone(),
                symbol: symbol.clone(),
                name: name.clone(),
            },
            Job::Closure {
                idx,
                capture_names,
                capture_tys,
                symbol,
            } => Job::Closure {
                idx: *idx,
                capture_names: capture_names.clone(),
                capture_tys: capture_tys.clone(),
                symbol: symbol.clone(),
            },
            Job::Method {
                impl_idx,
                method_idx,
                subst,
                symbol,
                name,
                self_ty,
            } => Job::Method {
                impl_idx: *impl_idx,
                method_idx: *method_idx,
                subst: subst.clone(),
                symbol: symbol.clone(),
                name: name.clone(),
                self_ty: self_ty.clone(),
            },
        };
        qi += 1;

        let (name, symbol, subst, params_ast, ret_ty, body_ast, self_ty, param_tys_override) =
            match &job {
                Job::Fn {
                    item_idx,
                    subst,
                    symbol,
                    name,
                } => {
                    let ItemKind::Fn {
                        type_params,
                        params,
                        ret,
                        body,
                        ..
                    } = &items[*item_idx].kind
                    else {
                        continue;
                    };
                    let tp: Vec<String> = type_params.iter().map(|p| p.name.clone()).collect();
                    let ret_ty = subst_ty(
                        &ret.as_ref()
                            .map(|t| resolve_type_quiet(t, &tp))
                            .unwrap_or(Ty::Unit),
                        subst,
                    );
                    (
                        name.clone(),
                        symbol.clone(),
                        subst.clone(),
                        params.clone(),
                        ret_ty,
                        body.clone(),
                        None,
                        None,
                    )
                }
                Job::Closure {
                    idx,
                    capture_names,
                    capture_tys,
                    symbol,
                } => {
                    let def = closures[*idx].clone();
                    let mut params_ast: Vec<Param> = capture_names
                        .iter()
                        .map(|n| Param {
                            name: Ident {
                                name: n.clone(),
                                span: def.span,
                            },
                            ty: Type {
                                kind: TypeKind::Named {
                                    path: vec![Ident {
                                        name: "i64".to_string(),
                                        span: def.span,
                                    }],
                                    args: Vec::new(),
                                },
                                span: def.span,
                            },
                            is_self: false,
                            span: def.span,
                        })
                        .collect();
                    params_ast.extend(def.params.clone());
                    let mut tys = capture_tys.clone();
                    for p in &def.params {
                        tys.push(resolve_type_quiet(&p.ty, &[]));
                    }
                    let ret_ty = def
                        .ret
                        .as_ref()
                        .map(|t| resolve_type_quiet(t, &[]))
                        .unwrap_or(Ty::Int(IntSuffix::I64));
                    (
                        format!("closure{}", idx),
                        symbol.clone(),
                        HashMap::new(),
                        params_ast,
                        ret_ty,
                        def.body.clone(),
                        None,
                        Some(tys),
                    )
                }
                Job::Method {
                    impl_idx,
                    method_idx,
                    subst,
                    symbol,
                    name,
                    self_ty,
                } => {
                    let ItemKind::Impl { methods: ms, .. } = &items[*impl_idx].kind else {
                        continue;
                    };
                    let m = &ms[*method_idx];
                    let info = methods
                        .values()
                        .find(|i| i.impl_idx == *impl_idx && i.method_idx == *method_idx)
                        .expect("info metode")
                        .clone();
                    let ret_ty = subst_ty(&info.ret, subst);
                    (
                        name.clone(),
                        symbol.clone(),
                        subst.clone(),
                        m.params.clone(),
                        ret_ty,
                        m.body.clone(),
                        self_ty.clone(),
                        None,
                    )
                }
            };

        let type_params: Vec<String> = subst.keys().cloned().collect();
        let mut lw = Lowerer {
            sigs: &sigs,
            methods: &methods,
            structs: &structs,
            enums: &enums,
            strings: &mut strings,
            string_ids: &mut string_ids,
            scopes: vec![HashMap::new()],
            loop_scopes: Vec::new(),
            next_slot: 0,
            locals_ty: Vec::new(),
            ret_ty: ret_ty.clone(),
            subst: subst.clone(),
            type_params,
            queue: &mut queue,
            queued: &mut queued,
            closures: &closures,
        };
        let mut param_tys: Vec<Ty> = Vec::new();
        for (pi, p) in params_ast.iter().enumerate() {
            let ty = if let Some(ov) = &param_tys_override {
                ov[pi].clone()
            } else if p.is_self {
                self_ty.clone().unwrap_or(Ty::Error)
            } else {
                let tp: Vec<String> = lw.subst.keys().cloned().collect();
                subst_ty(&resolve_type_quiet(&p.ty, &tp), &lw.subst.clone())
            };
            check_supported(&ty, &format!("parameter '{}'", p.name.name))?;
            param_tys.push(ty.clone());
            let slot = lw.alloc();
            if p.is_self {
                lw.declare_alias(&p.name.name, slot, ty);
            } else {
                lw.declare_no_flag(&p.name.name, slot, ty);
            }
        }
        // Flag pemilik parameter dialokasikan sesudah slot parameter
        // agar slot parameter tetap 0..n-1 untuk ABI.
        let param_names: Vec<String> = params_ast.iter().map(|p| p.name.name.clone()).collect();
        for nama in &param_names {
            lw.assign_flag(nama);
        }
        let param_flags: Vec<Option<usize>> = param_names
            .iter()
            .map(|n| lw.lookup_full(n).and_then(|(_, _, f, _)| f))
            .collect();
        check_supported(&ret_ty, &format!("nilai kembalian '{}'", name))?;
        let mut body = lw.lower_block(&body_ast, Some(&ret_ty))?;
        // Parameter heap dibebaskan di akhir fungsi (flag mati bila
        // sudah dipindahkan/dikembalikan).
        body.drops.extend(lw.scope_drops(0));
        let body = body;
        functions.push(IrFunction {
            name,
            symbol,
            params: param_tys,
            param_flags,
            ret: ret_ty,
            locals: lw.next_slot,
            locals_ty: lw.locals_ty.clone(),
            body,
        });
    }

    let mut program = IrProgram {
        functions,
        strings,
        structs,
        enums,
    };
    optimize(&mut program);
    Ok(program)
}

type ScopeEntry = (usize, Ty, Option<usize>, bool);

struct Lowerer<'a> {
    sigs: &'a HashMap<String, SigInfo>,
    methods: &'a HashMap<(String, String), MethodInfo>,
    structs: &'a HashMap<String, StructDef>,
    enums: &'a HashMap<String, EnumDef>,
    strings: &'a mut Vec<String>,
    string_ids: &'a mut HashMap<String, usize>,
    /// (slot, tipe, flag pemilik, alias)
    scopes: Vec<HashMap<String, ScopeEntry>>,
    loop_scopes: Vec<usize>,
    next_slot: usize,
    locals_ty: Vec<Ty>,
    ret_ty: Ty,
    subst: HashMap<String, Ty>,
    type_params: Vec<String>,
    queue: &'a mut Vec<Job>,
    queued: &'a mut std::collections::HashSet<String>,
    closures: &'a [ClosureDef],
}

impl Lowerer<'_> {
    fn alloc(&mut self) -> usize {
        let slot = self.next_slot;
        self.next_slot += 1;
        slot
    }

    fn declare(&mut self, name: &str, slot: usize, ty: Ty) -> Option<usize> {
        self.declare_inner(name, slot, ty, false, true)
    }

    fn declare_alias(&mut self, name: &str, slot: usize, ty: Ty) -> Option<usize> {
        self.declare_inner(name, slot, ty, true, true)
    }

    fn declare_no_flag(&mut self, name: &str, slot: usize, ty: Ty) -> Option<usize> {
        self.declare_inner(name, slot, ty, false, false)
    }

    fn declare_inner(
        &mut self,
        name: &str,
        slot: usize,
        ty: Ty,
        alias: bool,
        with_flag: bool,
    ) -> Option<usize> {
        if self.locals_ty.len() <= slot {
            self.locals_ty.resize(slot + 1, Ty::Error);
        }
        self.locals_ty[slot] = ty.clone();
        let flag = if with_flag && ty.is_heap() && !alias {
            let f = self.alloc();
            if self.locals_ty.len() <= f {
                self.locals_ty.resize(f + 1, Ty::Error);
            }
            self.locals_ty[f] = Ty::Int(IntSuffix::I64);
            Some(f)
        } else {
            None
        };
        self.scopes
            .last_mut()
            .expect("lingkup ada")
            .insert(name.to_string(), (slot, ty, flag, alias));
        flag
    }

    /// Beri flag pemilik pada entri yang sudah dideklarasikan tanpa
    /// flag (parameter, agar slotnya tetap di awal).
    fn assign_flag(&mut self, name: &str) {
        let perlu = self
            .scopes
            .last()
            .and_then(|s| s.get(name))
            .map(|(_, ty, flag, alias)| ty.is_heap() && flag.is_none() && !alias)
            .unwrap_or(false);
        if perlu {
            let f = self.alloc();
            if self.locals_ty.len() <= f {
                self.locals_ty.resize(f + 1, Ty::Error);
            }
            self.locals_ty[f] = Ty::Int(IntSuffix::I64);
            if let Some(entry) = self.scopes.last_mut().and_then(|s| s.get_mut(name)) {
                entry.2 = Some(f);
            }
        }
    }

    fn lookup(&self, name: &str) -> Option<(usize, Ty)> {
        self.scopes
            .iter()
            .rev()
            .find_map(|s| s.get(name).map(|(slot, ty, _, _)| (*slot, ty.clone())))
    }

    fn lookup_full(&self, name: &str) -> Option<ScopeEntry> {
        self.scopes.iter().rev().find_map(|s| s.get(name).cloned())
    }

    fn scope_drops(&self, from: usize) -> Vec<DropInfo> {
        let mut drops = Vec::new();
        for scope in self.scopes.iter().skip(from) {
            let mut entries: Vec<DropInfo> = scope
                .values()
                .filter_map(|(slot, ty, flag, _)| {
                    flag.map(|flag| DropInfo {
                        slot: *slot,
                        flag,
                        ty: ty.clone(),
                    })
                })
                .collect();
            entries.sort_by_key(|d| std::cmp::Reverse(d.slot));
            drops.extend(entries);
        }
        drops
    }

    /// Lowering dalam konteks move: variabel heap dipindahkan,
    /// literal String di-clone ke heap, field/indeks di-clone.
    fn lower_expr_move(&mut self, e: &Expr, expected: Option<&Ty>) -> Result<IrExpr, String> {
        match e {
            Expr::Var(id) => {
                if let Some((slot, ty, flag, alias)) = self.lookup_full(&id.name) {
                    if ty.is_heap() && !alias {
                        return Ok(IrExpr::Move { slot, flag, ty });
                    }
                    if ty.is_heap() && alias {
                        return Ok(IrExpr::Clone {
                            operand: Box::new(IrExpr::Local(slot)),
                            ty,
                        });
                    }
                }
                self.lower_expr(e, expected)
            }
            Expr::Literal(crate::ast::Literal::Str { value, .. }, _) => {
                let id = self.intern(value);
                Ok(IrExpr::Clone {
                    operand: Box::new(IrExpr::ConstStr(id)),
                    ty: Ty::Str,
                })
            }
            Expr::Field { .. } | Expr::Index { .. } => {
                let ty = self.ty_of(e, None);
                let inner = self.lower_expr(e, Some(&ty))?;
                if ty.is_heap() {
                    Ok(IrExpr::Clone {
                        operand: Box::new(inner),
                        ty,
                    })
                } else {
                    Ok(inner)
                }
            }
            _ => self.lower_expr(e, expected),
        }
    }

    fn intern(&mut self, s: &str) -> usize {
        if let Some(id) = self.string_ids.get(s) {
            return *id;
        }
        let id = self.strings.len();
        self.strings.push(s.to_string());
        self.string_ids.insert(s.to_string(), id);
        id
    }

    fn resolve(&self, ty: &crate::ast::Type) -> Ty {
        subst_ty(&resolve_type_quiet(ty, &self.type_params), &self.subst)
    }

    fn subst_named(&self, type_params: &[String], args: &[Ty]) -> HashMap<String, Ty> {
        type_params
            .iter()
            .cloned()
            .zip(args.iter().cloned())
            .collect()
    }

    // ---------- inferensi tipe (cermin semantic, tanpa diagnostik) ----------

    fn ty_of(&self, e: &Expr, expected: Option<&Ty>) -> Ty {
        match e {
            Expr::Literal(lit, _) => match lit {
                Literal::Int { value, suffix } => match suffix {
                    Some(s) => Ty::Int(*s),
                    None => match expected {
                        Some(Ty::Int(s)) => Ty::Int(*s),
                        _ if *value > 2_147_483_647 => Ty::Int(IntSuffix::I64),
                        _ => Ty::Int(IntSuffix::I32),
                    },
                },
                Literal::Float { suffix, .. } => match suffix {
                    Some(f) => Ty::Float(*f),
                    None => match expected {
                        Some(Ty::Float(f)) => Ty::Float(*f),
                        _ => Ty::Float(FloatSuffix::F64),
                    },
                },
                Literal::Str { .. } => Ty::Str,
                Literal::Char(_) => Ty::Char,
                Literal::Bool(_) => Ty::Bool,
            },
            Expr::Var(id) => {
                if let Some((_, ty)) = self.lookup(&id.name) {
                    ty
                } else if id.name == "null" {
                    Ty::Ptr(Box::new(Ty::Unit), false)
                } else if let Some(sig) = self.sigs.get(&id.name) {
                    Ty::FnPtr(sig.params.clone(), Box::new(sig.ret.clone()))
                } else {
                    Ty::Error
                }
            }
            Expr::Binary { op, lhs, rhs, .. } => match op {
                BinOp::And
                | BinOp::Or
                | BinOp::Eq
                | BinOp::NotEq
                | BinOp::Lt
                | BinOp::Gt
                | BinOp::LtEq
                | BinOp::GtEq => Ty::Bool,
                BinOp::Add => {
                    let (a, b) = (self.ty_of(lhs, None), self.ty_of(rhs, None));
                    if a == Ty::Str || b == Ty::Str {
                        Ty::Str
                    } else {
                        unify(&a, &b).unwrap_or(a)
                    }
                }
                _ => {
                    let (a, b) = (self.ty_of(lhs, None), self.ty_of(rhs, None));
                    unify(&a, &b).unwrap_or(a)
                }
            },
            Expr::Unary { op, operand, .. } => match op {
                UnOp::Not => Ty::Bool,
                UnOp::Neg => self.ty_of(operand, expected).deref_ty(),
                UnOp::Ref => Ty::Ref(Box::new(self.ty_of(operand, None)), false),
                UnOp::RefMut => Ty::Ref(Box::new(self.ty_of(operand, None)), true),
                UnOp::Deref => self.ty_of(operand, None).deref_ty(),
            },
            Expr::Call { callee, args, .. } => match callee.as_ref() {
                Expr::Var(id) => {
                    if id.name == "print" || id.name == "println" {
                        Ty::Unit
                    } else if let Some(ret) = stdlib_ret(&id.name) {
                        ret
                    } else if let Some((_, Ty::FnPtr(_, ret))) = self.lookup(&id.name) {
                        *ret
                    } else if let Some(sig) = self.sigs.get(&id.name) {
                        let mut subst: HashMap<String, Ty> = HashMap::new();
                        for (pty, arg) in sig.params.iter().zip(args.iter()) {
                            infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                        }
                        subst_ty(&sig.ret, &subst)
                    } else {
                        Ty::Error
                    }
                }
                Expr::Path(path, _) => self.path_call_ty(path, args, expected),
                _ => Ty::Error,
            },
            Expr::Method {
                receiver,
                name,
                args,
                ..
            } => {
                if name.name == "clone" {
                    self.ty_of(receiver, None).deref_ty()
                } else {
                    self.method_ty(&self.ty_of(receiver, None).deref_ty(), &name.name, args)
                }
            }
            Expr::Field { base, name, .. } => {
                let base_ty = self.ty_of(base, None).deref_ty();
                match &base_ty {
                    Ty::Named(nama, recv_args) => self
                        .structs
                        .get(nama)
                        .and_then(|def| {
                            let subst = self.subst_named(&def.type_params, recv_args);
                            def.fields
                                .iter()
                                .find(|(n, _, _)| n.name == name.name)
                                .map(|(_, t, _)| subst_ty(t, &subst))
                        })
                        .unwrap_or(Ty::Error),
                    _ => Ty::Error,
                }
            }
            Expr::Index { base, .. } => match self.ty_of(base, None).deref_ty() {
                Ty::Vec(e) => *e,
                Ty::Str => Ty::Char,
                _ => Ty::Error,
            },
            Expr::StructLit { path, fields, .. } => {
                let nama = path
                    .iter()
                    .map(|i| i.name.clone())
                    .collect::<Vec<_>>()
                    .join("::");
                match expected {
                    Some(Ty::Named(n, a)) if *n == nama => Ty::Named(nama, a.clone()),
                    _ => {
                        let mut subst: HashMap<String, Ty> = HashMap::new();
                        if let Some(def) = self.structs.get(&nama) {
                            for (fname, nilai) in fields {
                                if let Some((_, fty, _)) =
                                    def.fields.iter().find(|(n, _, _)| n.name == fname.name)
                                {
                                    infer_subst(fty, &self.ty_of(nilai, None), &mut subst);
                                }
                            }
                            let args = def
                                .type_params
                                .iter()
                                .map(|p| subst.get(p).cloned().unwrap_or(Ty::Int(IntSuffix::I64)))
                                .collect();
                            Ty::Named(nama, args)
                        } else {
                            Ty::Error
                        }
                    }
                }
            }
            Expr::Path(path, _) => {
                if path.len() == 2 && path[0].name == "Option" && path[1].name == "None" {
                    match expected {
                        Some(Ty::Option(e)) => Ty::Option(e.clone()),
                        _ => Ty::Option(Box::new(Ty::Int(IntSuffix::I64))),
                    }
                } else if path.len() >= 2 {
                    let enum_name = path[..path.len() - 1]
                        .iter()
                        .map(|i| i.name.clone())
                        .collect::<Vec<_>>()
                        .join("::");
                    match expected {
                        Some(Ty::Named(n, a)) if *n == enum_name => Ty::Named(enum_name, a.clone()),
                        _ => self
                            .enums
                            .get(&enum_name)
                            .map(|def| {
                                Ty::Named(
                                    enum_name.clone(),
                                    def.type_params
                                        .iter()
                                        .map(|_| Ty::Int(IntSuffix::I64))
                                        .collect(),
                                )
                            })
                            .unwrap_or(Ty::Error),
                    }
                } else {
                    Ty::Error
                }
            }
            Expr::Match {
                scrutinee, arms, ..
            } => {
                let scrut_ty = self.ty_of(scrutinee, None);
                for arm in arms {
                    let t = self.match_arm_ty(&scrut_ty, arm, expected);
                    if t != Ty::Error {
                        return t;
                    }
                }
                Ty::Unit
            }
            Expr::ArrayLit(elems, _) => {
                let elem = match expected {
                    Some(Ty::Vec(e)) => (**e).clone(),
                    _ => elems
                        .first()
                        .map(|e| self.ty_of(e, None))
                        .unwrap_or(Ty::Int(IntSuffix::I64)),
                };
                Ty::Vec(Box::new(elem))
            }
            Expr::Assign { target, .. } => self.ty_of(target, None),
            Expr::Await(..) => Ty::Int(IntSuffix::I64),
            Expr::Closure { params, ret, .. } => Ty::FnPtr(
                params
                    .iter()
                    .map(|p| resolve_type_quiet(&p.ty, &[]))
                    .collect(),
                Box::new(
                    ret.as_ref()
                        .map(|t| resolve_type_quiet(t, &[]))
                        .unwrap_or(Ty::Int(IntSuffix::I64)),
                ),
            ),
            Expr::Range { start, .. } => Ty::Range(Box::new(self.ty_of(start, None))),
            Expr::If { then, else_, .. } => {
                let t = self.block_ty(then);
                if t != Ty::Unit {
                    t
                } else {
                    else_
                        .as_ref()
                        .map(|e| self.ty_of(e, expected))
                        .unwrap_or(Ty::Unit)
                }
            }
            Expr::Block(b, _) => self.block_ty(b),
            _ => Ty::Error,
        }
    }

    fn collect_pattern_tys(&self, pattern: &Pattern, ty: &Ty, out: &mut HashMap<String, Ty>) {
        match pattern {
            Pattern::Binding(id) => {
                out.insert(id.name.clone(), ty.clone());
            }
            Pattern::Variant { path, bindings, .. } => {
                if let Ok((_, payload)) = self.variant_info(ty, path) {
                    for (b, bty) in bindings.iter().zip(payload.iter()) {
                        self.collect_pattern_tys(b, bty, out);
                    }
                }
            }
            _ => {}
        }
    }

    fn match_arm_ty(&self, scrut_ty: &Ty, arm: &crate::ast::MatchArm, expected: Option<&Ty>) -> Ty {
        // Tipe pengikatan pola, agar `match h { Sukses(v) => v }`
        // bertipe payload v.
        let mut binding_tys: HashMap<String, Ty> = HashMap::new();
        self.collect_pattern_tys(&arm.pattern, scrut_ty, &mut binding_tys);
        match &arm.body {
            Expr::Var(id) => binding_tys
                .get(&id.name)
                .cloned()
                .unwrap_or_else(|| self.ty_of(&arm.body, expected)),
            Expr::Binary { lhs, rhs, .. } => {
                let lt = match lhs.as_ref() {
                    Expr::Var(id) => binding_tys
                        .get(&id.name)
                        .cloned()
                        .unwrap_or_else(|| self.ty_of(lhs, None)),
                    _ => self.ty_of(lhs, None),
                };
                let rt = match rhs.as_ref() {
                    Expr::Var(id) => binding_tys
                        .get(&id.name)
                        .cloned()
                        .unwrap_or_else(|| self.ty_of(rhs, None)),
                    _ => self.ty_of(rhs, None),
                };
                if lt == Ty::Str || rt == Ty::Str {
                    Ty::Str
                } else {
                    unify(&lt, &rt).unwrap_or(lt)
                }
            }
            _ => self.ty_of(&arm.body, expected),
        }
    }

    fn path_call_ty(&self, path: &[Ident], args: &[Expr], expected: Option<&Ty>) -> Ty {
        if path.len() == 2 && path[1].name == "new" {
            return match (path[0].name.as_str(), expected) {
                ("Vec", Some(Ty::Vec(e))) => Ty::Vec(e.clone()),
                ("Map", Some(Ty::Map(k, v))) => Ty::Map(k.clone(), v.clone()),
                _ => Ty::Error,
            };
        }
        if path.len() == 2 && path[0].name == "Option" && path[1].name == "Some" {
            let t = args
                .first()
                .map(|a| self.ty_of(a, None))
                .unwrap_or(Ty::Error);
            return Ty::Option(Box::new(t));
        }
        if path.len() >= 2 {
            let enum_name = path[..path.len() - 1]
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::");
            let variant = &path[path.len() - 1].name;
            if let Some(def) = self.enums.get(&enum_name) {
                let mut subst: HashMap<String, Ty> = HashMap::new();
                if let Some((_, payload)) = def.variants.iter().find(|(n, _)| &n.name == variant) {
                    for (pty, arg) in payload.iter().zip(args.iter()) {
                        infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                    }
                }
                if let Some(Ty::Named(n, a)) = expected {
                    if *n == enum_name {
                        return Ty::Named(enum_name, a.clone());
                    }
                }
                return Ty::Named(
                    enum_name,
                    def.type_params
                        .iter()
                        .map(|p| subst.get(p).cloned().unwrap_or(Ty::Int(IntSuffix::I64)))
                        .collect(),
                );
            }
            if let Some(info) = self.methods.get(&(enum_name, variant.clone())) {
                let mut subst: HashMap<String, Ty> = HashMap::new();
                for (pty, arg) in info.params.iter().zip(args.iter()) {
                    infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                }
                if let Some(exp) = expected {
                    infer_subst(&info.ret, exp, &mut subst);
                }
                return subst_ty(&info.ret, &subst);
            }
        }
        Ty::Error
    }

    fn method_ty(&self, recv_ty: &Ty, m: &str, args: &[Expr]) -> Ty {
        let usize_ty = Ty::Int(IntSuffix::Usize);
        match recv_ty {
            Ty::Str => match m {
                "len" => usize_ty,
                "is_empty" | "contains" | "starts_with" => Ty::Bool,
                "push_str" => Ty::Str,
                _ => Ty::Error,
            },
            Ty::Vec(elem) => match m {
                "push" | "set" => Ty::Unit,
                "pop" | "get" => Ty::Option(elem.clone()),
                "len" => usize_ty,
                "is_empty" | "contains" => Ty::Bool,
                _ => Ty::Error,
            },
            Ty::Map(_, v) => match m {
                "insert" => Ty::Unit,
                "get" => Ty::Option(v.clone()),
                "contains_key" | "remove" | "is_empty" => Ty::Bool,
                "len" => usize_ty,
                _ => Ty::Error,
            },
            Ty::Option(elem) => match m {
                "is_some" | "is_none" => Ty::Bool,
                "unwrap_or" => (**elem).clone(),
                _ => Ty::Error,
            },
            Ty::Named(nama, recv_args) => self
                .methods
                .get(&(nama.clone(), m.to_string()))
                .map(|info| {
                    let mut subst: HashMap<String, Ty> = HashMap::new();
                    for (p, a) in info.type_params.iter().zip(recv_args.iter()) {
                        subst.insert(p.clone(), a.clone());
                    }
                    for (pty, arg) in info.params.iter().zip(args.iter()) {
                        infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                    }
                    subst_ty(&info.ret, &subst)
                })
                .unwrap_or(Ty::Error),
            _ => Ty::Error,
        }
    }

    fn block_ty(&self, b: &Block) -> Ty {
        match b.stmts.last() {
            Some(Stmt::Expr {
                expr,
                has_semi: false,
                ..
            }) => self.ty_of(expr, None),
            _ => Ty::Unit,
        }
    }

    // ---------- lowering ----------

    fn lower_block(&mut self, block: &Block, expected: Option<&Ty>) -> Result<IrBlock, String> {
        self.scopes.push(HashMap::new());
        let mut stmts = Vec::new();
        let mut tail = None;
        let n = block.stmts.len();
        for (i, stmt) in block.stmts.iter().enumerate() {
            let terakhir = i + 1 == n;
            if terakhir {
                if let Stmt::Expr {
                    expr,
                    has_semi: false,
                    ..
                } = stmt
                {
                    tail = Some(Box::new(match expected {
                        Some(Ty::Ref(..)) => self.lower_expr(expr, expected)?,
                        _ => self.lower_expr_move(expr, expected)?,
                    }));
                    continue;
                }
            }
            if let Some(s) = self.lower_stmt(stmt)? {
                stmts.push(s);
            }
        }
        let drops = self.scope_drops(self.scopes.len() - 1);
        self.scopes.pop();
        Ok(IrBlock { stmts, tail, drops })
    }

    fn lower_stmt(&mut self, stmt: &Stmt) -> Result<Option<IrStmt>, String> {
        match stmt {
            Stmt::Let { name, ty, init, .. } => {
                let declared = ty.as_ref().map(|t| self.resolve(t));
                if let Some(t) = &declared {
                    check_supported(t, &format!("variabel '{}'", name.name))?;
                }
                let init_ir = match init {
                    Some(e) => Some(match &declared {
                        Some(Ty::Ref(..)) => self.lower_expr(e, declared.as_ref())?,
                        _ => self.lower_expr_move(e, declared.as_ref())?,
                    }),
                    None => None,
                };
                let var_ty = declared
                    .clone()
                    .or_else(|| init.as_ref().map(|e| self.ty_of(e, None)))
                    .unwrap_or(Ty::Error);
                check_supported(&var_ty, &format!("variabel '{}'", name.name))?;
                let slot = self.alloc();
                let flag = self.declare(&name.name, slot, var_ty);
                Ok(Some(IrStmt::Let {
                    slot,
                    init: init_ir,
                    flag,
                }))
            }
            Stmt::Const { name, ty, init, .. } => {
                let var_ty = self.resolve(ty);
                check_supported(&var_ty, &format!("konstanta '{}'", name.name))?;
                let init_ir = self.lower_expr_move(init, Some(&var_ty))?;
                let slot = self.alloc();
                let flag = self.declare(&name.name, slot, var_ty);
                Ok(Some(IrStmt::Let {
                    slot,
                    init: Some(init_ir),
                    flag,
                }))
            }
            Stmt::Expr { expr, .. } => {
                let ty = self.ty_of(expr, None);
                let ir = self.lower_expr(expr, None)?;
                if ty.is_heap()
                    && !matches!(
                        expr,
                        Expr::Var(_)
                            | Expr::Field { .. }
                            | Expr::Index { .. }
                            | Expr::Assign { .. }
                            | Expr::Literal(..)
                    )
                    && !matches!(ir, IrExpr::Assign { .. })
                {
                    Ok(Some(IrStmt::DropTemp { expr: ir, ty }))
                } else {
                    Ok(Some(IrStmt::Expr(ir)))
                }
            }
            Stmt::Return { value, .. } => {
                let v = match value {
                    Some(e) => {
                        let ret = self.ret_ty.clone();
                        Some(if matches!(ret, Ty::Ref(..)) {
                            self.lower_expr(e, Some(&ret))?
                        } else {
                            self.lower_expr_move(e, Some(&ret))?
                        })
                    }
                    None => None,
                };
                let drops = self.scope_drops(0);
                Ok(Some(IrStmt::Return(v, drops)))
            }
            Stmt::While { cond, body, .. } => {
                let cond = self.lower_expr(cond, Some(&Ty::Bool))?;
                self.loop_scopes.push(self.scopes.len());
                let body = self.lower_block(body, None)?;
                self.loop_scopes.pop();
                Ok(Some(IrStmt::While { cond, body }))
            }
            Stmt::Loop { body, .. } => {
                self.loop_scopes.push(self.scopes.len());
                let body = self.lower_block(body, None)?;
                self.loop_scopes.pop();
                Ok(Some(IrStmt::Loop { body }))
            }
            Stmt::For {
                var, iter, body, ..
            } => {
                if !matches!(iter, Expr::Range { .. }) {
                    let iter_ty = self.ty_of(iter, None);
                    let (elem_ty, is_string) = match &iter_ty {
                        Ty::Vec(e) => ((**e).clone(), false),
                        Ty::Str => (Ty::Char, true),
                        _ => return Err(
                            "error[E0301]: for hanya dapat mengiterasi rentang, Vec, atau String"
                                .to_string(),
                        ),
                    };
                    check_supported(&elem_ty, "variabel perulangan")?;
                    let iter_ir = self.lower_expr(iter, Some(&iter_ty))?;
                    let slot = self.alloc();
                    let iter_slot = self.alloc();
                    let index_slot = self.alloc();
                    for (slt, t) in [
                        (iter_slot, iter_ty.clone()),
                        (index_slot, Ty::Int(IntSuffix::I64)),
                    ] {
                        if self.locals_ty.len() <= slt {
                            self.locals_ty.resize(slt + 1, Ty::Error);
                        }
                        self.locals_ty[slt] = t;
                    }
                    self.scopes.push(HashMap::new());
                    self.declare_alias(&var.name, slot, elem_ty.clone());
                    self.loop_scopes.push(self.scopes.len());
                    let body_ir = self.lower_block(body, None)?;
                    self.loop_scopes.pop();
                    self.scopes.pop();
                    let iter_drop_ty = if iter_ty.is_heap()
                        && !matches!(
                            iter,
                            Expr::Var(_)
                                | Expr::Field { .. }
                                | Expr::Index { .. }
                                | Expr::Literal(..)
                        ) {
                        Some(iter_ty.clone())
                    } else {
                        None
                    };
                    return Ok(Some(IrStmt::ForIter {
                        slot,
                        iter_slot,
                        index_slot,
                        iter: iter_ir,
                        iter_drop_ty,
                        elem_ty,
                        is_string,
                        body: body_ir,
                    }));
                }
                let Expr::Range {
                    start,
                    end,
                    inclusive,
                    ..
                } = iter
                else {
                    unreachable!()
                };
                let ty = self.ty_of(start, None);
                check_supported(&ty, "variabel perulangan")?;
                let start_ir = self.lower_expr(start, Some(&ty))?;
                let end_ir = match end {
                    Some(e) => self.lower_expr(e, Some(&ty))?,
                    None => {
                        return Err(
                            "error[E0301]: rentang terbuka (a..) belum dapat dibangkitkan kodenya pada Fase 3; beri ujung rentang"
                                .to_string(),
                        )
                    }
                };
                let slot = self.alloc();
                let end_slot = self.alloc();
                if self.locals_ty.len() <= end_slot {
                    self.locals_ty.resize(end_slot + 1, Ty::Error);
                }
                self.locals_ty[end_slot] = ty.clone();
                self.scopes.push(HashMap::new());
                self.declare(&var.name, slot, ty.clone());
                self.loop_scopes.push(self.scopes.len());
                let body_ir = self.lower_block(body, None)?;
                self.loop_scopes.pop();
                self.scopes.pop();
                Ok(Some(IrStmt::For {
                    slot,
                    end_slot,
                    start: start_ir,
                    end: end_ir,
                    inclusive: *inclusive,
                    ty,
                    body: body_ir,
                }))
            }
            Stmt::Break { .. } => {
                let from = self.loop_scopes.last().copied().unwrap_or(0);
                Ok(Some(IrStmt::Break(self.scope_drops(from))))
            }
            Stmt::Continue { .. } => {
                let from = self.loop_scopes.last().copied().unwrap_or(0);
                Ok(Some(IrStmt::Continue(self.scope_drops(from))))
            }
        }
    }

    fn lower_ref(&mut self, operand: &Expr) -> Result<IrExpr, String> {
        match operand {
            Expr::Var(id) => {
                let (slot, _) = self.lookup(&id.name).ok_or_else(|| {
                    format!("error[E0301]: variabel '{}' tidak ditemukan", id.name)
                })?;
                Ok(IrExpr::LocalAddr(slot))
            }
            Expr::Field { base, name, .. } => {
                let base_ty = self.ty_of(base, None).deref_ty();
                let index = match &base_ty {
                    Ty::Named(nama, _) => self
                        .structs
                        .get(nama)
                        .and_then(|def| def.fields.iter().position(|(n, _, _)| n.name == name.name))
                        .ok_or_else(|| {
                            format!("error[E0301]: field '{}' tidak ditemukan", name.name)
                        })?,
                    _ => return Err("error[E0301]: pinjam field tidak didukung".into()),
                };
                let base_ir = self.lower_expr(base, Some(&base_ty))?;
                Ok(IrExpr::Binary {
                    op: BinOp::Add,
                    ty: Ty::Int(IntSuffix::I64),
                    lhs_ty: Ty::Int(IntSuffix::I64),
                    rhs_ty: Ty::Int(IntSuffix::I64),
                    lhs: Box::new(base_ir),
                    rhs: Box::new(IrExpr::ConstInt((index * 8) as i64)),
                })
            }
            Expr::Index { base, index, .. } => {
                let base_ty = self.ty_of(base, None).deref_ty();
                let base_ir = self.lower_expr(base, Some(&base_ty))?;
                let index_ir = self.lower_expr(index, Some(&Ty::Int(IntSuffix::I64)))?;
                Ok(self.runtime_call(
                    "dzeck_rt_vec_elem_addr",
                    vec![base_ir, index_ir],
                    vec![base_ty, Ty::Int(IntSuffix::I64)],
                    Ty::Int(IntSuffix::I64),
                ))
            }
            Expr::Unary {
                op: UnOp::Deref,
                operand: inner,
                ..
            } => self.lower_expr(inner, None),
            _ => Err("error[E0301]: hanya variabel/field/indeks yang dapat dipinjam".into()),
        }
    }

    fn lower_expr(&mut self, e: &Expr, expected: Option<&Ty>) -> Result<IrExpr, String> {
        match e {
            Expr::Literal(lit, _) => Ok(match lit {
                Literal::Int { value, .. } => IrExpr::ConstInt(*value as i64),
                Literal::Float { value, .. } => IrExpr::ConstFloat(*value),
                Literal::Str { value, .. } => IrExpr::ConstStr(self.intern(value)),
                Literal::Char(c) => IrExpr::ConstInt(*c as i64),
                Literal::Bool(b) => IrExpr::ConstInt(*b as i64),
            }),
            Expr::Var(id) => {
                if self.lookup(&id.name).is_none() {
                    if id.name == "null" {
                        return Ok(IrExpr::ConstInt(0));
                    }
                    if let Some(sig) = self.sigs.get(&id.name).cloned() {
                        return Ok(IrExpr::Closure {
                            symbol: sig.symbol,
                            captures: Vec::new(),
                            capture_tys: Vec::new(),
                        });
                    }
                }
                let (slot, ty) = self.lookup(&id.name).ok_or_else(|| {
                    format!(
                        "error[E0301]: variabel '{}' tidak ditemukan saat lowering",
                        id.name
                    )
                })?;
                if matches!(ty, Ty::Ref(..))
                    && matches!(expected, Some(t) if !matches!(t, Ty::Ref(..)))
                {
                    Ok(IrExpr::Deref {
                        operand: Box::new(IrExpr::Local(slot)),
                        ty: ty.deref_ty(),
                    })
                } else {
                    Ok(IrExpr::Local(slot))
                }
            }
            Expr::Binary { op, lhs, rhs, .. } => {
                let (a, b) = (
                    self.ty_of(lhs, None).deref_ty(),
                    self.ty_of(rhs, None).deref_ty(),
                );
                let ty = if *op == BinOp::Add && (a == Ty::Str || b == Ty::Str) {
                    Ty::Str
                } else if matches!(op, BinOp::And | BinOp::Or) {
                    Ty::Bool
                } else {
                    unify(&a, &b).unwrap_or(a.clone())
                };
                check_supported(&ty, "operasi")?;
                let concat = *op == BinOp::Add && ty == Ty::Str;
                Ok(IrExpr::Binary {
                    op: *op,
                    ty: ty.clone(),
                    lhs_ty: a.clone(),
                    rhs_ty: b.clone(),
                    lhs: Box::new(if concat {
                        self.lower_expr_move(lhs, Some(&a))?
                    } else {
                        self.lower_expr(lhs, Some(&ty))?
                    }),
                    rhs: Box::new(if concat {
                        self.lower_expr_move(rhs, Some(&b))?
                    } else {
                        self.lower_expr(rhs, Some(&ty))?
                    }),
                })
            }
            Expr::Unary { op, operand, .. } => {
                // -literal digabung menjadi konstanta negatif agar
                // batas seperti -128 untuk i8 tepat.
                if *op == UnOp::Neg {
                    if let Expr::Literal(Literal::Int { value, .. }, _) = operand.as_ref() {
                        return Ok(IrExpr::ConstInt(((*value as i128).wrapping_neg()) as i64));
                    }
                    if let Expr::Literal(Literal::Float { value, .. }, _) = operand.as_ref() {
                        return Ok(IrExpr::ConstFloat(-value));
                    }
                }
                match op {
                    UnOp::Ref | UnOp::RefMut => return self.lower_ref(operand),
                    UnOp::Deref => {
                        let ty = self.ty_of(operand, None).deref_ty();
                        return Ok(IrExpr::Deref {
                            operand: Box::new(self.lower_expr(operand, None)?),
                            ty,
                        });
                    }
                    _ => {}
                }
                let ty = self.ty_of(operand, expected).deref_ty();
                Ok(IrExpr::Unary {
                    op: *op,
                    ty: ty.clone(),
                    operand: Box::new(self.lower_expr(operand, Some(&ty))?),
                })
            }
            Expr::Closure { span, .. } => {
                let idx = self
                    .closures
                    .iter()
                    .position(|c| c.span.line == span.line && c.span.col == span.col)
                    .ok_or_else(|| "error[E0301]: closure tidak terdaftar".to_string())?;
                let def = self.closures[idx].clone();
                let mut capture_names = Vec::new();
                let mut capture_tys = Vec::new();
                let mut captures = Vec::new();
                for nama in &def.captures {
                    if let Some((slot, ty)) = self.lookup(nama) {
                        capture_names.push(nama.clone());
                        capture_tys.push(ty.clone());
                        captures.push(IrExpr::Local(slot));
                    }
                }
                let symbol = format!("dzeck_closure_{}", idx);
                if self.queued.insert(symbol.clone()) {
                    self.queue.push(Job::Closure {
                        idx,
                        capture_names,
                        capture_tys: capture_tys.clone(),
                        symbol: symbol.clone(),
                    });
                }
                Ok(IrExpr::Closure {
                    symbol,
                    captures,
                    capture_tys,
                })
            }
            Expr::Await(e, _) => {
                let handle = self.lower_expr(e, None)?;
                Ok(IrExpr::Call {
                    symbol: "dzeck_rt_std_thread_join".to_string(),
                    args: vec![handle],
                    arg_tys: vec![Ty::Int(IntSuffix::I64)],
                    ret: Ty::Int(IntSuffix::I64),
                })
            }
            Expr::Call { callee, args, .. } => self.lower_call(callee, args, expected),
            Expr::Method {
                receiver,
                name,
                args,
                ..
            } => self.lower_method(receiver, name, args),
            Expr::Field { base, name, .. } => {
                let base_ty = self.ty_of(base, None).deref_ty();
                let ty = self.ty_of(e, None);
                let index = match &base_ty {
                    Ty::Named(nama, _) => self
                        .structs
                        .get(nama)
                        .and_then(|def| def.fields.iter().position(|(n, _, _)| n.name == name.name))
                        .ok_or_else(|| {
                            format!("error[E0301]: field '{}' tidak ditemukan", name.name)
                        })?,
                    _ => {
                        return Err(format!(
                            "error[E0301]: field pada {} tidak didukung",
                            base_ty
                        ))
                    }
                };
                Ok(IrExpr::Field {
                    base: Box::new(self.lower_expr(base, Some(&base_ty))?),
                    index,
                    ty,
                })
            }
            Expr::Index { base, index, .. } => {
                let base_ty = self.ty_of(base, None).deref_ty();
                let (elem_ty, is_string) = match &base_ty {
                    Ty::Vec(elem) => ((**elem).clone(), false),
                    Ty::Str => (Ty::Char, true),
                    _ => {
                        return Err(format!(
                            "error[E0301]: indeks pada {} tidak didukung",
                            base_ty
                        ))
                    }
                };
                Ok(IrExpr::Index {
                    base: Box::new(self.lower_expr(base, Some(&base_ty))?),
                    index: Box::new(self.lower_expr(index, Some(&Ty::Int(IntSuffix::I64)))?),
                    elem_ty,
                    is_string,
                })
            }
            Expr::StructLit { path, fields, .. } => {
                let nama = path
                    .iter()
                    .map(|i| i.name.clone())
                    .collect::<Vec<_>>()
                    .join("::");
                let def =
                    self.structs.get(&nama).cloned().ok_or_else(|| {
                        format!("error[E0301]: struct '{}' tidak ditemukan", nama)
                    })?;
                let lit_ty = self.ty_of(e, expected);
                let args = match &lit_ty {
                    Ty::Named(_, a) => a.clone(),
                    _ => Vec::new(),
                };
                let subst = self.subst_named(&def.type_params, &args);
                let mut values = Vec::new();
                let mut tys = Vec::new();
                for (fname, fty, _) in &def.fields {
                    let ty = subst_ty(fty, &subst);
                    let nilai = fields
                        .iter()
                        .find(|(n, _)| n.name == fname.name)
                        .map(|(_, v)| v)
                        .ok_or_else(|| format!("error[E0301]: field '{}' hilang", fname.name))?;
                    values.push(self.lower_expr_move(nilai, Some(&ty))?);
                    tys.push(ty);
                }
                Ok(IrExpr::Alloc { values, tys })
            }
            Expr::Path(path, _) => {
                if path.len() == 2 && path[0].name == "Option" && path[1].name == "None" {
                    let elem = match expected {
                        Some(Ty::Option(e)) => (**e).clone(),
                        _ => Ty::Int(IntSuffix::I64),
                    };
                    return Ok(IrExpr::Alloc {
                        values: vec![IrExpr::ConstInt(0), IrExpr::ConstInt(0)],
                        tys: vec![Ty::Int(IntSuffix::I64), elem],
                    });
                }
                // Varian enum tanpa payload.
                self.lower_path_call(path, &[], expected)
            }
            Expr::Match {
                scrutinee, arms, ..
            } => self.lower_match(scrutinee, arms, expected),
            Expr::ArrayLit(elems, _) => {
                let elem_ty = match expected {
                    Some(Ty::Vec(e)) => (**e).clone(),
                    _ => elems
                        .first()
                        .map(|e| self.ty_of(e, None))
                        .unwrap_or(Ty::Int(IntSuffix::I64)),
                };
                let mut ir_elems = Vec::new();
                for el in elems {
                    ir_elems.push(self.lower_expr_move(el, Some(&elem_ty))?);
                }
                Ok(IrExpr::VecLit {
                    elems: ir_elems,
                    elem_ty,
                })
            }
            Expr::Assign { target, value, .. } => match target.as_ref() {
                Expr::Unary {
                    op: UnOp::Deref,
                    operand,
                    ..
                } => {
                    let ty = self.ty_of(operand, None).deref_ty();
                    Ok(IrExpr::AssignDeref {
                        addr: Box::new(self.lower_expr(operand, None)?),
                        value: Box::new(self.lower_expr_move(value, Some(&ty))?),
                        ty,
                    })
                }
                Expr::Var(id) => {
                    let (slot, ty, flag, _) = self.lookup_full(&id.name).ok_or_else(|| {
                        format!(
                            "error[E0301]: variabel '{}' tidak ditemukan saat lowering",
                            id.name
                        )
                    })?;
                    Ok(IrExpr::Assign {
                        slot,
                        flag,
                        ty: ty.clone(),
                        value: Box::new(if matches!(ty, Ty::Ref(..)) {
                            self.lower_expr(value, Some(&ty))?
                        } else {
                            self.lower_expr_move(value, Some(&ty))?
                        }),
                    })
                }
                Expr::Field { base, name, .. } => {
                    let base_ty = self.ty_of(base, None).deref_ty();
                    let ty = self.ty_of(target, None);
                    let index = match &base_ty {
                        Ty::Named(nama, _) => self
                            .structs
                            .get(nama)
                            .and_then(|def| {
                                def.fields.iter().position(|(n, _, _)| n.name == name.name)
                            })
                            .ok_or_else(|| {
                                format!("error[E0301]: field '{}' tidak ditemukan", name.name)
                            })?,
                        _ => return Err("error[E0301]: penugasan field tidak didukung".into()),
                    };
                    Ok(IrExpr::FieldAssign {
                        base: Box::new(self.lower_expr(base, Some(&base_ty))?),
                        index,
                        ty: ty.clone(),
                        value: Box::new(self.lower_expr_move(value, Some(&ty))?),
                    })
                }
                Expr::Index { base, index, .. } => {
                    let base_ty = self.ty_of(base, None).deref_ty();
                    let elem_ty = match &base_ty {
                        Ty::Vec(elem) => (**elem).clone(),
                        _ => return Err("error[E0301]: penugasan indeks hanya untuk Vec".into()),
                    };
                    Ok(IrExpr::IndexAssign {
                        base: Box::new(self.lower_expr(base, Some(&base_ty))?),
                        index: Box::new(self.lower_expr(index, Some(&Ty::Int(IntSuffix::I64)))?),
                        elem_ty: elem_ty.clone(),
                        value: Box::new(self.lower_expr_move(value, Some(&elem_ty))?),
                    })
                }
                _ => Err("error[E0301]: target penugasan tidak didukung".into()),
            },
            Expr::If {
                cond, then, else_, ..
            } => {
                let ty = expected.cloned().unwrap_or_else(|| self.ty_of(e, None));
                let cond_ir = self.lower_expr(cond, Some(&Ty::Bool))?;
                let then_ir = self.lower_block(then, Some(&ty))?;
                let else_ir = match else_ {
                    Some(e2) => Some(Box::new(self.lower_expr(e2, Some(&ty))?)),
                    None => None,
                };
                Ok(IrExpr::If {
                    cond: Box::new(cond_ir),
                    then: then_ir,
                    else_: else_ir,
                    ty,
                })
            }
            Expr::Block(b, _) => Ok(IrExpr::Block(self.lower_block(b, expected)?)),
            Expr::Range { .. } => Err(
                "error[E0301]: nilai rentang di luar for belum dapat dibangkitkan kodenya"
                    .to_string(),
            ),
            Expr::Error(_) => Err("error[E0301]: AST mengandung simpul kesalahan".to_string()),
        }
    }
}

impl Lowerer<'_> {
    fn runtime_call(
        &mut self,
        symbol: &str,
        args: Vec<IrExpr>,
        arg_tys: Vec<Ty>,
        ret: Ty,
    ) -> IrExpr {
        IrExpr::Call {
            symbol: symbol.to_string(),
            args,
            arg_tys,
            ret,
        }
    }

    fn key_kind(&self, ty: &Ty) -> i64 {
        match ty {
            Ty::Str => 1,
            Ty::Float(_) => 2,
            _ => 0,
        }
    }

    fn lower_call(
        &mut self,
        callee: &Expr,
        args: &[Expr],
        expected: Option<&Ty>,
    ) -> Result<IrExpr, String> {
        match callee {
            Expr::Path(path, _) => self.lower_path_call(path, args, expected),
            Expr::Var(id) => {
                if id.name == "print" || id.name == "println" {
                    let arg = &args[0];
                    let ty = self.ty_of(arg, None).deref_ty();
                    check_supported(&ty, "argumen print")?;
                    return Ok(IrExpr::Print {
                        arg: Box::new(self.lower_expr(arg, Some(&ty))?),
                        ty,
                        newline: id.name == "println",
                    });
                }
                if id.name == "to_string" {
                    let arg = &args[0];
                    let ty = self.ty_of(arg, None).deref_ty();
                    let symbol = match &ty {
                        Ty::Int(sfx) => {
                            if int_info(*sfx).0 {
                                "dzeck_rt_to_string_i64"
                            } else {
                                "dzeck_rt_to_string_u64"
                            }
                        }
                        Ty::Float(_) => "dzeck_rt_to_string_f64",
                        Ty::Bool => "dzeck_rt_to_string_bool",
                        Ty::Char => "dzeck_rt_char_to_str",
                        _ => "dzeck_rt_to_string_str",
                    };
                    let nilai = self.lower_expr(arg, Some(&ty))?;
                    return Ok(self.runtime_call(symbol, vec![nilai], vec![ty], Ty::Str));
                }
                if let (Some(params), Some(ret)) = (stdlib_params(&id.name), stdlib_ret(&id.name)) {
                    let mut ir_args = Vec::new();
                    for (ai, (arg, pty)) in args.iter().zip(params.iter()).enumerate() {
                        // thread_spawn/http_serve menerima alamat fungsi mentah.
                        if (id.name == "thread_spawn" && ai == 0)
                            || (id.name == "http_serve" && ai == 1)
                        {
                            if let Expr::Var(f) = arg {
                                if let Some(sig) = self.sigs.get(&f.name).cloned() {
                                    ir_args.push(IrExpr::FnAddr(sig.symbol));
                                    continue;
                                }
                            }
                            if let Expr::Closure { span, .. } = arg {
                                if let Some(idx) = self.closures.iter().position(|c| {
                                    c.span.line == span.line && c.span.col == span.col
                                }) {
                                    let lowered = self.lower_expr(arg, Some(pty))?;
                                    let _ = lowered;
                                    ir_args.push(IrExpr::FnAddr(format!("dzeck_closure_{}", idx)));
                                    continue;
                                }
                            }
                        }
                        ir_args.push(self.lower_expr(arg, Some(pty))?);
                    }
                    let symbol = match id.name.as_str() {
                        "sqrt_f64" => "sqrt".to_string(),
                        "pow_f64" => "pow".to_string(),
                        "exit" => "exit".to_string(),
                        lain => format!("dzeck_rt_std_{}", lain),
                    };
                    return Ok(IrExpr::Call {
                        symbol,
                        args: ir_args,
                        arg_tys: params,
                        ret,
                    });
                }
                if let Some((slot, Ty::FnPtr(params, ret))) = self.lookup(&id.name) {
                    let mut ir_args = Vec::new();
                    for (arg, pty) in args.iter().zip(params.iter()) {
                        ir_args.push(self.lower_expr(arg, Some(pty))?);
                    }
                    return Ok(IrExpr::CallIndirect {
                        callee: Box::new(IrExpr::Local(slot)),
                        args: ir_args,
                        arg_tys: params,
                        ret: *ret,
                    });
                }
                let sig = self.sigs.get(&id.name).cloned().ok_or_else(|| {
                    format!(
                        "error[E0301]: fungsi '{}' tidak ditemukan saat lowering",
                        id.name
                    )
                })?;
                // Substitusi generik dari tipe argumen.
                let mut subst: HashMap<String, Ty> = HashMap::new();
                for (pty, arg) in sig.params.iter().zip(args.iter()) {
                    infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                }
                if let Some(exp) = expected {
                    infer_subst(&sig.ret, exp, &mut subst);
                }
                let param_tys: Vec<Ty> = sig.params.iter().map(|t| subst_ty(t, &subst)).collect();
                let ret = subst_ty(&sig.ret, &subst);
                let symbol = if sig.type_params.is_empty() {
                    sig.symbol.clone()
                } else {
                    let sym = format!(
                        "dzeck_{}__{}",
                        id.name,
                        mangle_subst(&sig.type_params, &subst)
                    );
                    if self.queued.insert(sym.clone()) {
                        self.queue.push(Job::Fn {
                            item_idx: sig.item_idx,
                            subst: subst.clone(),
                            symbol: sym.clone(),
                            name: id.name.clone(),
                        });
                    }
                    sym
                };
                let mut ir_args = Vec::new();
                let mut arg_tys = param_tys.clone();
                for (i, arg) in args.iter().enumerate() {
                    if let Some(pty) = param_tys.get(i) {
                        // Callback ke C: alamat fungsi mentah.
                        if sig.item_idx == usize::MAX && matches!(pty, Ty::FnPtr(..)) {
                            if let Expr::Var(f) = arg {
                                if let Some(fsig) = self.sigs.get(&f.name).cloned() {
                                    ir_args.push(IrExpr::FnAddr(fsig.symbol));
                                    continue;
                                }
                            }
                            if let Expr::Closure { span, .. } = arg {
                                if let Some(idx) = self.closures.iter().position(|c| {
                                    c.span.line == span.line && c.span.col == span.col
                                }) {
                                    let _ = self.lower_expr(arg, Some(pty))?;
                                    ir_args.push(IrExpr::FnAddr(format!("dzeck_closure_{}", idx)));
                                    continue;
                                }
                            }
                        }
                        ir_args.push(if matches!(pty, Ty::Ref(..)) {
                            self.lower_expr(arg, Some(pty))?
                        } else {
                            self.lower_expr_move(arg, Some(pty))?
                        });
                    } else {
                        // Argumen variadic FFI.
                        let aty = self.ty_of(arg, None).deref_ty();
                        ir_args.push(self.lower_expr(arg, Some(&aty))?);
                        arg_tys.push(aty);
                    }
                }
                Ok(IrExpr::Call {
                    symbol,
                    args: ir_args,
                    arg_tys,
                    ret,
                })
            }
            _ => Err("error[E0301]: pemanggilan bukan fungsi bernama belum didukung".to_string()),
        }
    }

    fn lower_path_call(
        &mut self,
        path: &[Ident],
        args: &[Expr],
        expected: Option<&Ty>,
    ) -> Result<IrExpr, String> {
        if path.len() == 2 && path[1].name == "new" {
            match path[0].name.as_str() {
                "Vec" => {
                    return Ok(self.runtime_call(
                        "dzeck_rt_vec_new",
                        Vec::new(),
                        Vec::new(),
                        expected.cloned().unwrap_or(Ty::Error),
                    ))
                }
                "Map" => {
                    let kind = match expected {
                        Some(Ty::Map(k, _)) => self.key_kind(k),
                        _ => 0,
                    };
                    return Ok(self.runtime_call(
                        "dzeck_rt_map_new",
                        vec![IrExpr::ConstInt(kind)],
                        vec![Ty::Int(IntSuffix::I64)],
                        expected.cloned().unwrap_or(Ty::Error),
                    ));
                }
                _ => {}
            }
        }
        if path.len() == 2 && path[0].name == "Option" && path[1].name == "Some" {
            let ty = self.ty_of(&args[0], None);
            let nilai = self.lower_expr_move(&args[0], Some(&ty))?;
            return Ok(IrExpr::Alloc {
                values: vec![IrExpr::ConstInt(1), nilai],
                tys: vec![Ty::Int(IntSuffix::I64), ty],
            });
        }
        if path.len() >= 2 {
            let enum_name = path[..path.len() - 1]
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::");
            let variant = &path[path.len() - 1].name;
            if let Some(def) = self.enums.get(&enum_name).cloned() {
                let (tag, payload) = def
                    .variants
                    .iter()
                    .enumerate()
                    .find(|(_, (n, _))| &n.name == variant)
                    .map(|(i, (_, p))| (i as i64, p.clone()))
                    .ok_or_else(|| format!("error[E0301]: varian '{}' tidak ditemukan", variant))?;
                let mut subst: HashMap<String, Ty> = HashMap::new();
                if let Some(Ty::Named(n, a)) = expected {
                    if *n == enum_name {
                        subst = self.subst_named(&def.type_params, a);
                    }
                }
                for (pty, arg) in payload.iter().zip(args.iter()) {
                    infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                }
                let payload_tys: Vec<Ty> = payload.iter().map(|t| subst_ty(t, &subst)).collect();
                let mut values = vec![IrExpr::ConstInt(tag)];
                let mut tys = vec![Ty::Int(IntSuffix::I64)];
                for (arg, pty) in args.iter().zip(payload_tys.iter()) {
                    values.push(self.lower_expr_move(arg, Some(pty))?);
                    tys.push(pty.clone());
                }
                // Samakan ukuran alokasi enum: tag + payload terbanyak.
                let maks = def.variants.iter().map(|(_, p)| p.len()).max().unwrap_or(0);
                while values.len() < maks + 1 {
                    values.push(IrExpr::ConstInt(0));
                    tys.push(Ty::Int(IntSuffix::I64));
                }
                return Ok(IrExpr::Alloc { values, tys });
            }
            if let Some(info) = self
                .methods
                .get(&(enum_name.clone(), variant.clone()))
                .cloned()
            {
                let mut subst: HashMap<String, Ty> = HashMap::new();
                for (pty, arg) in info.params.iter().zip(args.iter()) {
                    infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                }
                if let Some(exp) = expected {
                    infer_subst(&info.ret, exp, &mut subst);
                }
                let param_tys: Vec<Ty> = info.params.iter().map(|t| subst_ty(t, &subst)).collect();
                let ret = subst_ty(&info.ret, &subst);
                let symbol = format!(
                    "dzeck_{}__{}__{}",
                    enum_name.replace("::", "__"),
                    variant,
                    mangle_subst(&info.type_params, &subst)
                );
                if self.queued.insert(symbol.clone()) {
                    self.queue.push(Job::Method {
                        impl_idx: info.impl_idx,
                        method_idx: info.method_idx,
                        subst: subst.clone(),
                        symbol: symbol.clone(),
                        name: variant.clone(),
                        self_ty: None,
                    });
                }
                let mut ir_args = Vec::new();
                for (arg, pty) in args.iter().zip(param_tys.iter()) {
                    ir_args.push(if matches!(pty, Ty::Ref(..)) {
                        self.lower_expr(arg, Some(pty))?
                    } else {
                        self.lower_expr_move(arg, Some(pty))?
                    });
                }
                return Ok(IrExpr::Call {
                    symbol,
                    args: ir_args,
                    arg_tys: param_tys,
                    ret,
                });
            }
        }
        Err(format!(
            "error[E0301]: fungsi '{}' tidak ditemukan saat lowering",
            path.iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::")
        ))
    }

    fn lower_method(
        &mut self,
        receiver: &Expr,
        name: &Ident,
        args: &[Expr],
    ) -> Result<IrExpr, String> {
        let recv_ty = self.ty_of(receiver, None).deref_ty();
        let m = name.name.as_str();
        let i64_ty = Ty::Int(IntSuffix::I64);
        let usize_ty = Ty::Int(IntSuffix::Usize);
        if m == "clone" {
            let operand = self.lower_expr(receiver, Some(&recv_ty))?;
            return Ok(IrExpr::Clone {
                operand: Box::new(operand),
                ty: recv_ty,
            });
        }
        let recv = if m == "unwrap_or" {
            self.lower_expr_move(receiver, Some(&recv_ty))?
        } else {
            self.lower_expr(receiver, Some(&recv_ty))?
        };
        let lower_args = |lw: &mut Self, tys: &[Ty]| -> Result<Vec<IrExpr>, String> {
            let mut out = Vec::new();
            for (a, t) in args.iter().zip(tys.iter()) {
                out.push(if matches!(t, Ty::Ref(..)) {
                    lw.lower_expr(a, Some(t))?
                } else {
                    lw.lower_expr_move(a, Some(t))?
                });
            }
            Ok(out)
        };
        match &recv_ty {
            Ty::Str => match m {
                "len" => {
                    Ok(self.runtime_call("dzeck_rt_str_len", vec![recv], vec![Ty::Str], usize_ty))
                }
                "is_empty" => Ok(self.runtime_call(
                    "dzeck_rt_str_is_empty",
                    vec![recv],
                    vec![Ty::Str],
                    Ty::Bool,
                )),
                "contains" | "starts_with" => {
                    let mut a = vec![recv];
                    a.push(self.lower_expr(&args[0], Some(&Ty::Str))?);
                    Ok(self.runtime_call(
                        if m == "contains" {
                            "dzeck_rt_str_contains"
                        } else {
                            "dzeck_rt_str_starts_with"
                        },
                        a,
                        vec![Ty::Str, Ty::Str],
                        Ty::Bool,
                    ))
                }
                "push_str" => {
                    let mut a = vec![recv];
                    a.extend(lower_args(self, &[Ty::Str])?);
                    let hasil = self.runtime_call(
                        "dzeck_rt_str_concat",
                        a,
                        vec![Ty::Str, Ty::Str],
                        Ty::Str,
                    );
                    if let Expr::Var(id) = receiver {
                        if let Some((slot, _, flag, _)) = self.lookup_full(&id.name) {
                            return Ok(IrExpr::Assign {
                                slot,
                                flag,
                                ty: Ty::Str,
                                value: Box::new(hasil),
                            });
                        }
                    }
                    Ok(hasil)
                }
                _ => Err(format!("error[E0301]: metode String '{}' tidak dikenal", m)),
            },
            Ty::Vec(elem) => {
                let elem = (**elem).clone();
                match m {
                    "push" => {
                        let mut a = vec![recv];
                        a.extend(lower_args(self, std::slice::from_ref(&elem))?);
                        Ok(self.runtime_call(
                            "dzeck_rt_vec_push",
                            a,
                            vec![recv_ty.clone(), elem],
                            Ty::Unit,
                        ))
                    }
                    "pop" => Ok(self.runtime_call(
                        "dzeck_rt_vec_pop_option",
                        vec![recv],
                        vec![recv_ty.clone()],
                        Ty::Option(Box::new(elem)),
                    )),
                    "len" => Ok(self.runtime_call(
                        "dzeck_rt_vec_len",
                        vec![recv],
                        vec![recv_ty.clone()],
                        usize_ty,
                    )),
                    "is_empty" => Ok(self.runtime_call(
                        "dzeck_rt_vec_is_empty",
                        vec![recv],
                        vec![recv_ty.clone()],
                        Ty::Bool,
                    )),
                    "get" => {
                        let mut a = vec![recv];
                        a.extend(lower_args(self, std::slice::from_ref(&i64_ty))?);
                        let hasil = self.runtime_call(
                            "dzeck_rt_vec_get_option",
                            a,
                            vec![recv_ty.clone(), i64_ty],
                            Ty::Option(Box::new(elem.clone())),
                        );
                        if elem.is_heap() {
                            Ok(IrExpr::Clone {
                                operand: Box::new(hasil),
                                ty: Ty::Option(Box::new(elem)),
                            })
                        } else {
                            Ok(hasil)
                        }
                    }
                    "set" => {
                        let mut a = vec![recv];
                        a.extend(lower_args(self, &[i64_ty.clone(), elem.clone()])?);
                        Ok(self.runtime_call(
                            "dzeck_rt_vec_set",
                            a,
                            vec![recv_ty.clone(), i64_ty, elem],
                            Ty::Unit,
                        ))
                    }
                    "contains" => {
                        let kind = self.key_kind(&elem);
                        let mut a = vec![recv];
                        a.push(self.lower_expr(&args[0], Some(&elem))?);
                        a.push(IrExpr::ConstInt(kind));
                        Ok(self.runtime_call(
                            "dzeck_rt_vec_contains",
                            a,
                            vec![recv_ty.clone(), elem, i64_ty],
                            Ty::Bool,
                        ))
                    }
                    _ => Err(format!("error[E0301]: metode Vec '{}' tidak dikenal", m)),
                }
            }
            Ty::Map(k, v) => {
                let (k, v) = ((**k).clone(), (**v).clone());
                match m {
                    "insert" => {
                        let mut a = vec![recv];
                        a.extend(lower_args(self, &[k.clone(), v.clone()])?);
                        Ok(self.runtime_call(
                            "dzeck_rt_map_insert",
                            a,
                            vec![recv_ty.clone(), k, v],
                            Ty::Unit,
                        ))
                    }
                    "get" => {
                        let mut a = vec![recv];
                        a.push(self.lower_expr(&args[0], Some(&k))?);
                        let hasil = self.runtime_call(
                            "dzeck_rt_map_get_option",
                            a,
                            vec![recv_ty.clone(), k],
                            Ty::Option(Box::new(v.clone())),
                        );
                        if v.is_heap() {
                            Ok(IrExpr::Clone {
                                operand: Box::new(hasil),
                                ty: Ty::Option(Box::new(v)),
                            })
                        } else {
                            Ok(hasil)
                        }
                    }
                    "contains_key" => {
                        let mut a = vec![recv];
                        a.push(self.lower_expr(&args[0], Some(&k))?);
                        Ok(self.runtime_call(
                            "dzeck_rt_map_contains",
                            a,
                            vec![recv_ty.clone(), k],
                            Ty::Bool,
                        ))
                    }
                    "remove" => {
                        let mut a = vec![recv];
                        a.push(self.lower_expr(&args[0], Some(&k))?);
                        Ok(self.runtime_call(
                            "dzeck_rt_map_remove",
                            a,
                            vec![recv_ty.clone(), k],
                            Ty::Bool,
                        ))
                    }
                    "len" => Ok(self.runtime_call(
                        "dzeck_rt_map_len",
                        vec![recv],
                        vec![recv_ty.clone()],
                        usize_ty,
                    )),
                    "is_empty" => Ok(self.runtime_call(
                        "dzeck_rt_map_is_empty",
                        vec![recv],
                        vec![recv_ty.clone()],
                        Ty::Bool,
                    )),
                    _ => Err(format!("error[E0301]: metode Map '{}' tidak dikenal", m)),
                }
            }
            Ty::Option(elem) => {
                let elem = (**elem).clone();
                match m {
                    "is_some" => Ok(self.runtime_call(
                        "dzeck_rt_option_is_some",
                        vec![recv],
                        vec![recv_ty.clone()],
                        Ty::Bool,
                    )),
                    "is_none" => Ok(self.runtime_call(
                        "dzeck_rt_option_is_none",
                        vec![recv],
                        vec![recv_ty.clone()],
                        Ty::Bool,
                    )),
                    "unwrap_or" => {
                        let mut a = vec![recv];
                        a.extend(lower_args(self, std::slice::from_ref(&elem))?);
                        Ok(self.runtime_call(
                            "dzeck_rt_option_unwrap_or",
                            a,
                            vec![recv_ty.clone(), elem.clone()],
                            elem,
                        ))
                    }
                    _ => Err(format!("error[E0301]: metode Option '{}' tidak dikenal", m)),
                }
            }
            Ty::Named(nama, recv_args) => {
                let info = self
                    .methods
                    .get(&(nama.clone(), m.to_string()))
                    .cloned()
                    .ok_or_else(|| {
                        format!("error[E0301]: metode '{}::{}' tidak ditemukan", nama, m)
                    })?;
                let mut subst: HashMap<String, Ty> = HashMap::new();
                for (p, a) in info.type_params.iter().zip(recv_args.iter()) {
                    subst.insert(p.clone(), a.clone());
                }
                for (pty, arg) in info.params.iter().zip(args.iter()) {
                    infer_subst(pty, &self.ty_of(arg, None), &mut subst);
                }
                let param_tys: Vec<Ty> = info.params.iter().map(|t| subst_ty(t, &subst)).collect();
                let ret = subst_ty(&info.ret, &subst);
                let symbol = format!(
                    "dzeck_{}__{}__{}",
                    nama.replace("::", "__"),
                    m,
                    mangle_subst(&info.type_params, &subst)
                );
                if self.queued.insert(symbol.clone()) {
                    self.queue.push(Job::Method {
                        impl_idx: info.impl_idx,
                        method_idx: info.method_idx,
                        subst: subst.clone(),
                        symbol: symbol.clone(),
                        name: m.to_string(),
                        self_ty: Some(recv_ty.clone()),
                    });
                }
                let mut ir_args = vec![recv];
                ir_args.extend(lower_args(self, &param_tys)?);
                let mut arg_tys = vec![recv_ty.clone()];
                arg_tys.extend(param_tys);
                Ok(IrExpr::Call {
                    symbol,
                    args: ir_args,
                    arg_tys,
                    ret,
                })
            }
            _ => Err(format!(
                "error[E0301]: metode '{}' pada {} tidak didukung",
                m, recv_ty
            )),
        }
    }

    fn lower_match(
        &mut self,
        scrutinee: &Expr,
        arms: &[crate::ast::MatchArm],
        expected: Option<&Ty>,
    ) -> Result<IrExpr, String> {
        let scrut_ty = self.ty_of(scrutinee, None).deref_ty();
        let owned = scrut_ty.is_heap()
            && !matches!(scrutinee, Expr::Field { .. } | Expr::Index { .. })
            && !matches!(
                scrutinee,
                Expr::Var(id) if self
                    .lookup_full(&id.name)
                    .map(|(_, _, _, alias)| alias)
                    .unwrap_or(false)
            );
        let scrut = if owned {
            self.lower_expr_move(scrutinee, Some(&scrut_ty))?
        } else {
            self.lower_expr(scrutinee, Some(&scrut_ty))?
        };
        let scrut_slot = self.alloc();
        if self.locals_ty.len() <= scrut_slot {
            self.locals_ty.resize(scrut_slot + 1, Ty::Error);
        }
        self.locals_ty[scrut_slot] = scrut_ty.clone();
        let scrut_flag = if owned {
            let f = self.alloc();
            if self.locals_ty.len() <= f {
                self.locals_ty.resize(f + 1, Ty::Error);
            }
            self.locals_ty[f] = Ty::Int(IntSuffix::I64);
            Some(f)
        } else {
            None
        };
        let result_ty = expected.cloned().unwrap_or_else(|| {
            arms.iter()
                .map(|a| self.match_arm_ty(&scrut_ty, a, None))
                .find(|t| *t != Ty::Error)
                .unwrap_or(Ty::Unit)
        });
        let mut ir_arms = Vec::new();
        for arm in arms {
            self.scopes.push(HashMap::new());
            let mut tests: Vec<(Vec<usize>, MatchTest)> = Vec::new();
            let mut bindings: Vec<(usize, Vec<usize>, Ty)> = Vec::new();
            self.lower_pattern(&arm.pattern, &scrut_ty, &[], &mut tests, &mut bindings)?;
            let body = if matches!(result_ty, Ty::Ref(..)) {
                self.lower_expr(&arm.body, Some(&result_ty))?
            } else {
                self.lower_expr_move(&arm.body, Some(&result_ty))?
            };
            self.scopes.pop();
            ir_arms.push(IrMatchArm {
                tests,
                bindings,
                body,
            });
        }
        Ok(IrExpr::Match {
            scrut_slot,
            scrut_flag,
            scrut_ty,
            scrut: Box::new(scrut),
            arms: ir_arms,
            ty: result_ty,
        })
    }

    fn lower_pattern(
        &mut self,
        pattern: &Pattern,
        ty: &Ty,
        path: &[usize],
        tests: &mut Vec<(Vec<usize>, MatchTest)>,
        bindings: &mut Vec<(usize, Vec<usize>, Ty)>,
    ) -> Result<(), String> {
        match pattern {
            Pattern::Wildcard(_) => Ok(()),
            Pattern::Binding(id) => {
                let slot = self.alloc();
                self.declare_alias(&id.name, slot, ty.clone());
                bindings.push((slot, path.to_vec(), ty.clone()));
                Ok(())
            }
            Pattern::Literal(lit, _, negatif) => {
                let test = match lit {
                    Literal::Int { value, .. } => MatchTest::Int(if *negatif {
                        (*value as i64).wrapping_neg()
                    } else {
                        *value as i64
                    }),
                    Literal::Bool(b) => MatchTest::Int(*b as i64),
                    Literal::Char(c) => MatchTest::Int(*c as i64),
                    Literal::Str { value, .. } => MatchTest::Str(self.intern(value)),
                    Literal::Float { value, .. } => MatchTest::Float(value.to_bits()),
                };
                tests.push((path.to_vec(), test));
                Ok(())
            }
            Pattern::Variant {
                path: vpath,
                bindings: bs,
                ..
            } => {
                let (tag, payload_tys) = self.variant_info(ty, vpath)?;
                tests.push((path.to_vec(), MatchTest::Tag(tag)));
                for (i, b) in bs.iter().enumerate() {
                    let bty = payload_tys
                        .get(i)
                        .cloned()
                        .unwrap_or(Ty::Int(IntSuffix::I64));
                    let mut sub = path.to_vec();
                    sub.push(i);
                    self.lower_pattern(b, &bty, &sub, tests, bindings)?;
                }
                Ok(())
            }
        }
    }

    fn variant_info(&self, scrut_ty: &Ty, path: &[Ident]) -> Result<(i64, Vec<Ty>), String> {
        if path.len() == 2 && path[0].name == "Option" {
            let elem = match scrut_ty {
                Ty::Option(e) => (**e).clone(),
                _ => Ty::Int(IntSuffix::I64),
            };
            return Ok(match path[1].name.as_str() {
                "Some" => (1, vec![elem]),
                _ => (0, Vec::new()),
            });
        }
        if let Ty::Named(nama, args) = scrut_ty {
            if let Some(def) = self.enums.get(nama) {
                let variant = &path[path.len() - 1].name;
                if let Some((tag, (_, payload))) = def
                    .variants
                    .iter()
                    .enumerate()
                    .find(|(_, (n, _))| &n.name == variant)
                {
                    let subst = self.subst_named(&def.type_params, args);
                    return Ok((
                        tag as i64,
                        payload.iter().map(|t| subst_ty(t, &subst)).collect(),
                    ));
                }
            }
        }
        Err("error[E0301]: varian match tidak ditemukan saat lowering".to_string())
    }
}

// ---------- tampilan IR (--emit-ir) ----------

impl fmt::Display for IrProgram {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        for (i, s) in self.strings.iter().enumerate() {
            writeln!(f, "str{} = {:?}", i, s)?;
        }
        for func in &self.functions {
            writeln!(
                f,
                "fn {} [{}] ({}) -> {} locals={}",
                func.name,
                func.symbol,
                func.params
                    .iter()
                    .map(|t| t.to_string())
                    .collect::<Vec<_>>()
                    .join(", "),
                func.ret,
                func.locals
            )?;
            fmt_block(f, &func.body, 1)?;
        }
        Ok(())
    }
}

fn fmt_block(f: &mut fmt::Formatter<'_>, b: &IrBlock, indent: usize) -> fmt::Result {
    let pad = "  ".repeat(indent);
    for s in &b.stmts {
        match s {
            IrStmt::Let { slot, init, .. } => {
                writeln!(
                    f,
                    "{}let #{} = {}",
                    pad,
                    slot,
                    init.as_ref()
                        .map(|e| e.to_string())
                        .unwrap_or_else(|| "_".into())
                )?;
            }
            IrStmt::Expr(e) => writeln!(f, "{}{}", pad, e)?,
            IrStmt::DropTemp { expr, ty } => writeln!(f, "{}drop_temp {} ({})", pad, expr, ty)?,
            IrStmt::Return(v, _) => writeln!(
                f,
                "{}return {}",
                pad,
                v.as_ref().map(|e| e.to_string()).unwrap_or_default()
            )?,
            IrStmt::While { cond, body } => {
                writeln!(f, "{}while {} {{", pad, cond)?;
                fmt_block(f, body, indent + 1)?;
                writeln!(f, "{}}}", pad)?;
            }
            IrStmt::Loop { body } => {
                writeln!(f, "{}loop {{", pad)?;
                fmt_block(f, body, indent + 1)?;
                writeln!(f, "{}}}", pad)?;
            }
            IrStmt::For {
                slot,
                start,
                end,
                inclusive,
                body,
                ..
            } => {
                writeln!(
                    f,
                    "{}for #{} in {}{}{} {{",
                    pad,
                    slot,
                    start,
                    if *inclusive { "..=" } else { ".." },
                    end
                )?;
                fmt_block(f, body, indent + 1)?;
                writeln!(f, "{}}}", pad)?;
            }
            IrStmt::ForIter {
                slot, iter, body, ..
            } => {
                writeln!(f, "{}for #{} in {} {{", pad, slot, iter)?;
                fmt_block(f, body, indent + 1)?;
                writeln!(f, "{}}}", pad)?;
            }
            IrStmt::Break(_) => writeln!(f, "{}break", pad)?,
            IrStmt::Continue(_) => writeln!(f, "{}continue", pad)?,
        }
    }
    if let Some(tail) = &b.tail {
        writeln!(f, "{}tail {}", pad, tail)?;
    }
    Ok(())
}

impl fmt::Display for IrExpr {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            IrExpr::ConstInt(v) => write!(f, "{}", v),
            IrExpr::ConstFloat(v) => write!(f, "{}", v),
            IrExpr::ConstStr(i) => write!(f, "str{}", i),
            IrExpr::Local(slot) => write!(f, "#{}", slot),
            IrExpr::Binary {
                op, ty, lhs, rhs, ..
            } => {
                write!(f, "({} {}:{} {})", lhs, op.simbol(), ty, rhs)
            }
            IrExpr::Unary { op, operand, .. } => write!(f, "({}{})", op.simbol(), operand),
            IrExpr::Call { symbol, args, .. } => write!(
                f,
                "{}({})",
                symbol,
                args.iter()
                    .map(|a| a.to_string())
                    .collect::<Vec<_>>()
                    .join(", ")
            ),
            IrExpr::Print { arg, newline, .. } => {
                write!(f, "{}({})", if *newline { "println" } else { "print" }, arg)
            }
            IrExpr::Assign { slot, value, .. } => write!(f, "(#{} = {})", slot, value),
            IrExpr::If {
                cond, then, else_, ..
            } => {
                write!(f, "(if {} ", cond)?;
                // Ringkas: tampilkan ekor cabang saja.
                match &then.tail {
                    Some(t) => write!(f, "{}", t)?,
                    None => write!(f, "unit")?,
                }
                if let Some(e) = else_ {
                    write!(f, " else {}", e)?;
                }
                write!(f, ")")
            }
            IrExpr::Block(b) => match &b.tail {
                Some(t) => write!(f, "{{ {} }}", t),
                None => write!(f, "{{ }}"),
            },
            IrExpr::Alloc { values, .. } => write!(
                f,
                "alloc({})",
                values
                    .iter()
                    .map(|v| v.to_string())
                    .collect::<Vec<_>>()
                    .join(", ")
            ),
            IrExpr::Field { base, index, .. } => write!(f, "{}.#{}", base, index),
            IrExpr::FieldAssign {
                base, index, value, ..
            } => write!(f, "({}.#{} = {})", base, index, value),
            IrExpr::VecLit { elems, .. } => write!(
                f,
                "[{}]",
                elems
                    .iter()
                    .map(|e| e.to_string())
                    .collect::<Vec<_>>()
                    .join(", ")
            ),
            IrExpr::Index { base, index, .. } => write!(f, "{}[{}]", base, index),
            IrExpr::IndexAssign {
                base, index, value, ..
            } => write!(f, "({}[{}] = {})", base, index, value),
            IrExpr::Move { slot, .. } => write!(f, "move #{}", slot),
            IrExpr::Clone { operand, .. } => write!(f, "clone({})", operand),
            IrExpr::LocalAddr(slot) => write!(f, "&#{}", slot),
            IrExpr::Deref { operand, .. } => write!(f, "*{}", operand),
            IrExpr::AssignDeref { addr, value, .. } => write!(f, "(*{} = {})", addr, value),
            IrExpr::Match { scrut, arms, .. } => {
                write!(f, "(match {} {} lengan)", scrut, arms.len())
            }
            IrExpr::FnAddr(symbol) => write!(f, "&{}", symbol),
            IrExpr::Closure {
                symbol, captures, ..
            } => {
                write!(f, "closure {}[{} capture]", symbol, captures.len())
            }
            IrExpr::CallIndirect { callee, args, .. } => write!(
                f,
                "{}({})",
                callee,
                args.iter()
                    .map(|a| a.to_string())
                    .collect::<Vec<_>>()
                    .join(", ")
            ),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn turunkan(sumber: &str) -> IrProgram {
        let (items, diags) = crate::check_source(sumber);
        assert!(!diags.has_errors(), "{:?}", diags.items());
        lower(&items).expect("lowering berhasil")
    }

    #[test]
    fn lowering_hello() {
        let ir = turunkan("fn main() { let nama: String = \"DZECK\"; println(\"Halo \" + nama); }");
        assert_eq!(ir.functions.len(), 1);
        assert_eq!(ir.functions[0].symbol, "main");
        assert_eq!(ir.strings, vec!["DZECK".to_string(), "Halo ".to_string()]);
        let teks = ir.to_string();
        assert!(teks.contains("println"), "{}", teks);
    }

    #[test]
    fn simbol_fungsi_dan_extern() {
        let ir = turunkan(
            "extern \"C\" { fn abs(x: i32) -> i32; } fn tambah(a: i32, b: i32) -> i32 { return a + b; } fn main() { print(tambah(abs(-1), 2)); }",
        );
        assert_eq!(ir.functions.len(), 2);
        assert_eq!(ir.functions[0].symbol, "dzeck_tambah");
        let teks = ir.to_string();
        assert!(teks.contains("abs("), "{}", teks);
        assert!(teks.contains("dzeck_tambah("), "{}", teks);
    }

    #[test]
    fn i128_ditolak_codegen() {
        let (items, diags) = crate::check_source("fn main() { let x: i128 = 1; print(x); }");
        assert!(!diags.has_errors());
        let err = lower(&items).unwrap_err();
        assert!(err.contains("E0301"), "{}", err);
    }

    #[test]
    fn slot_shadowing_berbeda() {
        let ir = turunkan("fn main() { let x: i32 = 1; { let x: i32 = 2; print(x); } print(x); }");
        assert!(ir.functions[0].locals >= 2);
    }
}
