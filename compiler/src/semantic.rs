//! Semantic analyzer + type checker DZECK (Fase 2).
//!
//! Tahap ini berjalan setelah parser dan memeriksa *makna* program:
//!
//! - tabel simbol per blok: variabel/fungsi ganda dan tak terdefinisi;
//! - mutabilitas: penugasan ke `let` tanpa `mut` atau ke `const`
//!   ditolak, kecuali pengisian pertama variabel yang belum terisi;
//! - *definite assignment*: variabel wajib terisi sebelum dipakai,
//!   termasuk analisis cabang `if`/`else` dan perulangan;
//! - tipe primitif (`i8`..`i128`, `u8`..`u128`, `isize`, `usize`,
//!   `f32`, `f64`, `bool`, `char`, `String`, unit) dengan inferensi
//!   `let` tanpa anotasi dan pelebaran numerik yang aman
//!   (mis. `i32 + i64 -> i64`);
//! - pemanggilan fungsi: keberadaan, jumlah argumen, tipe argumen,
//!   tipe kembalian, dan kewajiban mengembalikan nilai;
//! - builtin `print`/`println` (satu argumen bertipe primitif/String);
//! - `break`/`continue` hanya di dalam perulangan, kondisi harus
//!   `bool`, rentang `for` harus bilangan bulat, dan program wajib
//!   memiliki `fn main()` tanpa parameter dan tanpa nilai kembalian.
//!
//! Kode diagnostik tahap ini: E0201–E0215 dan peringatan W0201–W0202
//! (lihat docs/GRAMMAR.md bagian semantik).
//!
//! Belum dicakup fase ini (menyusul sesuai roadmap): struct/enum/
//! metode/field/indeks (Fase 4), ownership/borrowing (Fase 5), dan
//! pembangkitan kode (Fase 3). Pemakaian fitur tersebut ditolak
//! dengan E0212, bukan diterima diam-diam.

use std::collections::{HashMap, HashSet};
use std::fmt;

use crate::ast::{
    BinOp, Block, Expr, Ident, Item, ItemKind, Literal, Mutability, Pattern, Stmt, Type, TypeKind,
    UnOp,
};
use crate::diagnostics::Diagnostics;
use crate::token::{FloatSuffix, IntSuffix, Span};

/// Tipe semantik DZECK Fase 2.
#[derive(Debug, Clone, PartialEq)]
pub enum Ty {
    Int(IntSuffix),
    Float(FloatSuffix),
    Bool,
    Char,
    /// `String`.
    Str,
    /// Tidak mengembalikan nilai.
    Unit,
    /// Rentang bilangan bulat, mis. `0..10` bertipe `Range<i32>`.
    Range(Box<Ty>),
    /// Struct/enum pengguna, mis. `Titik`, `Kotak<i32>` (Fase 4).
    Named(String, Vec<Ty>),
    /// `Vec<T>` (Fase 4).
    Vec(Box<Ty>),
    /// `Map<K, V>` (Fase 4).
    Map(Box<Ty>, Box<Ty>),
    /// `Option<T>` (Fase 4).
    Option(Box<Ty>),
    /// Parameter generik, mis. `T` (Fase 4).
    Param(String),
    /// Referensi pinjam `&T` / `&mut T` (Fase 5).
    Ref(Box<Ty>, bool),
    /// Pointer mentah `*mut T` / `*const T` (Fase 7).
    Ptr(Box<Ty>, bool),
    /// Pointer fungsi `fn(A) -> B` (Fase 7 callback).
    FnPtr(Vec<Ty>, Box<Ty>),
    /// Tipe pemulihan setelah kesalahan; cocok dengan apa pun agar
    /// satu kesalahan tidak beranak menjadi banyak kesalahan turunan.
    Error,
}

impl fmt::Display for Ty {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Ty::Int(s) => write!(f, "{}", s.nama()),
            Ty::Float(s) => write!(f, "{}", s.nama()),
            Ty::Bool => write!(f, "bool"),
            Ty::Char => write!(f, "char"),
            Ty::Str => write!(f, "String"),
            Ty::Unit => write!(f, "unit"),
            Ty::Range(e) => write!(f, "Range<{}>", e),
            Ty::Named(nama, args) => {
                if args.is_empty() {
                    write!(f, "{}", nama)
                } else {
                    write!(
                        f,
                        "{}<{}>",
                        nama,
                        args.iter()
                            .map(|a| a.to_string())
                            .collect::<Vec<_>>()
                            .join(", ")
                    )
                }
            }
            Ty::Vec(e) => write!(f, "Vec<{}>", e),
            Ty::Map(k, v) => write!(f, "Map<{}, {}>", k, v),
            Ty::Option(e) => write!(f, "Option<{}>", e),
            Ty::Param(nama) => write!(f, "{}", nama),
            Ty::Ref(e, mutable) => {
                write!(f, "&{}{}", if *mutable { "mut " } else { "" }, e)
            }
            Ty::Ptr(e, mutable) => {
                write!(f, "*{} {}", if *mutable { "mut" } else { "const" }, e)
            }
            Ty::FnPtr(params, ret) => {
                let ps = params
                    .iter()
                    .map(|p| p.to_string())
                    .collect::<Vec<_>>()
                    .join(", ");
                write!(f, "fn({}) -> {}", ps, ret)
            }
            Ty::Error => write!(f, "<tidak diketahui>"),
        }
    }
}

impl Ty {
    pub(crate) fn is_int(&self) -> bool {
        matches!(self, Ty::Int(_))
    }
    fn is_numeric(&self) -> bool {
        matches!(self, Ty::Int(_) | Ty::Float(_))
    }
    fn is_error(&self) -> bool {
        matches!(self, Ty::Error)
    }
    /// Tipe heap yang dimiliki (move, bukan copy): String, Vec,
    /// Map, Option, struct/enum. Parameter generik diperlakukan
    /// sebagai move karena instansnya bisa heap.
    pub(crate) fn is_heap(&self) -> bool {
        matches!(
            self,
            Ty::Str | Ty::Named(..) | Ty::Vec(_) | Ty::Map(..) | Ty::Option(_) | Ty::Param(_)
        )
    }
    /// Tipe di balik referensi (atau dirinya sendiri).
    pub(crate) fn deref_ty(&self) -> Ty {
        match self {
            Ty::Ref(e, _) | Ty::Ptr(e, _) => (**e).clone(),
            _ => self.clone(),
        }
    }
}

/// (bertanda?, lebar bit) untuk akhiran integer; `isize`/`usize`
/// diperlakukan sebagai 64-bit.
pub(crate) fn int_info(s: IntSuffix) -> (bool, u32) {
    use IntSuffix::*;
    match s {
        I8 => (true, 8),
        I16 => (true, 16),
        I32 => (true, 32),
        I64 => (true, 64),
        I128 => (true, 128),
        Isize => (true, 64),
        U8 => (false, 8),
        U16 => (false, 16),
        U32 => (false, 32),
        U64 => (false, 64),
        U128 => (false, 128),
        Usize => (false, 64),
    }
}

/// Apakah nilai bertipe `from` aman dipakai di tempat bertipe `to`
/// tanpa konversi eksplisit? Hanya pelebaran yang tidak kehilangan
/// nilai: sesama bertanda/tak-bertanda ke bit lebih besar,
/// tak-bertanda ke bertanda yang bitnya lebih besar, `f32 -> f64`.
pub(crate) fn assignable(from: &Ty, to: &Ty) -> bool {
    if from.is_error() || to.is_error() || from == to {
        return true;
    }
    match (from, to) {
        (Ty::Int(a), Ty::Int(b)) => {
            let (sa, ba) = int_info(*a);
            let (sb, bb) = int_info(*b);
            if sa == sb {
                ba <= bb
            } else {
                // Hanya uN -> iM dengan M > N yang aman.
                !sa && sb && ba < bb
            }
        }
        (Ty::Float(FloatSuffix::F32), Ty::Float(FloatSuffix::F64)) => true,
        // &mut T dapat dipakai sebagai &T (pinjaman bersama).
        (Ty::Ref(a, true), Ty::Ref(b, false)) => a == b,
        // null (*const unit) dapat dipakai sebagai pointer apa pun.
        (Ty::Ptr(a, _), Ty::Ptr(_, _)) if **a == Ty::Unit => true,
        (Ty::Ptr(a, _), Ty::FnPtr(..)) if **a == Ty::Unit => true,
        // *mut T dapat dipakai sebagai *const T.
        (Ty::Ptr(a, true), Ty::Ptr(b, false)) => a == b,
        // &T / &mut T dapat dipakai sebagai *const T / *mut T (FFI).
        (Ty::Ref(a, _), Ty::Ptr(b, false)) => a == b,
        (Ty::Ref(a, true), Ty::Ptr(b, true)) => a == b,
        _ => false,
    }
}

/// Tipe bersama dua operand, bila ada (yang lebih lebar menang).
pub(crate) fn unify(a: &Ty, b: &Ty) -> Option<Ty> {
    if a.is_error() {
        return Some(b.clone());
    }
    if b.is_error() || a == b {
        return Some(a.clone());
    }
    if assignable(a, b) {
        return Some(b.clone());
    }
    if assignable(b, a) {
        return Some(a.clone());
    }
    None
}

/// Ganti parameter generik pada tipe menurut peta substitusi.
pub(crate) fn subst_ty(ty: &Ty, subst: &HashMap<String, Ty>) -> Ty {
    match ty {
        Ty::Param(nama) => subst.get(nama).cloned().unwrap_or_else(|| ty.clone()),
        Ty::Range(e) => Ty::Range(Box::new(subst_ty(e, subst))),
        Ty::Named(nama, args) => Ty::Named(
            nama.clone(),
            args.iter().map(|a| subst_ty(a, subst)).collect(),
        ),
        Ty::Vec(e) => Ty::Vec(Box::new(subst_ty(e, subst))),
        Ty::Map(k, v) => Ty::Map(Box::new(subst_ty(k, subst)), Box::new(subst_ty(v, subst))),
        Ty::Option(e) => Ty::Option(Box::new(subst_ty(e, subst))),
        Ty::Ref(e, m) => Ty::Ref(Box::new(subst_ty(e, subst)), *m),
        _ => ty.clone(),
    }
}

/// Inferensi substitusi generik dari pasangan (tipe pola, tipe nyata).
pub(crate) fn infer_subst(pola: &Ty, nyata: &Ty, subst: &mut HashMap<String, Ty>) {
    match (pola, nyata) {
        (Ty::Param(nama), t) => {
            subst.entry(nama.clone()).or_insert_with(|| t.clone());
        }
        (Ty::Range(a), Ty::Range(b)) => infer_subst(a, b, subst),
        (Ty::Vec(a), Ty::Vec(b)) => infer_subst(a, b, subst),
        (Ty::Option(a), Ty::Option(b)) => infer_subst(a, b, subst),
        (Ty::Ref(a, _), Ty::Ref(b, _)) => infer_subst(a, b, subst),
        (Ty::Ptr(a, _), Ty::Ptr(b, _)) => infer_subst(a, b, subst),
        (Ty::Map(a, b), Ty::Map(c, d)) => {
            infer_subst(a, c, subst);
            infer_subst(b, d, subst);
        }
        (Ty::Named(_, args), Ty::Named(_, nyata_args)) => {
            for (a, b) in args.iter().zip(nyata_args.iter()) {
                infer_subst(a, b, subst);
            }
        }
        _ => {}
    }
}

/// Apakah tipe mengandung parameter generik di mana pun?
pub(crate) fn contains_param(ty: &Ty) -> bool {
    match ty {
        Ty::Param(_) => true,
        Ty::Vec(e) | Ty::Option(e) | Ty::Range(e) | Ty::Ref(e, _) => contains_param(e),
        Ty::Map(a, b) => contains_param(a) || contains_param(b),
        Ty::Named(_, args) => args.iter().any(contains_param),
        _ => false,
    }
}

/// Apakah literal integer `value` (atau `-value` bila `negatif`)
/// muat dalam tipe integer `s`?
fn int_literal_fits(value: u64, negatif: bool, s: IntSuffix) -> bool {
    use IntSuffix::*;
    match s {
        I8 => value <= if negatif { 128 } else { 127 },
        I16 => value <= if negatif { 32_768 } else { 32_767 },
        I32 => {
            value
                <= if negatif {
                    2_147_483_648
                } else {
                    2_147_483_647
                }
        }
        I64 | Isize => {
            value
                <= if negatif {
                    9_223_372_036_854_775_808
                } else {
                    9_223_372_036_854_775_807
                }
        }
        I128 => true,
        U8 => !negatif && value <= 255,
        U16 => !negatif && value <= 65_535,
        U32 => !negatif && value <= 4_294_967_295,
        U64 | U128 | Usize => !negatif,
    }
}

/// Ubah tipe sintaksis menjadi tipe semantik tanpa diagnostik
/// (untuk tahap IR sesudah semantic bersih).
pub(crate) fn resolve_type_quiet(ty: &Type, type_params: &[String]) -> Ty {
    if let TypeKind::Ref { mutable, inner } = &ty.kind {
        return Ty::Ref(Box::new(resolve_type_quiet(inner, type_params)), *mutable);
    }
    if let TypeKind::Ptr { mutable, inner } = &ty.kind {
        return Ty::Ptr(Box::new(resolve_type_quiet(inner, type_params)), *mutable);
    }
    if let TypeKind::FnPtr { params, ret } = &ty.kind {
        return Ty::FnPtr(
            params
                .iter()
                .map(|p| resolve_type_quiet(p, type_params))
                .collect(),
            Box::new(
                ret.as_ref()
                    .map(|r| resolve_type_quiet(r, type_params))
                    .unwrap_or(Ty::Unit),
            ),
        );
    }
    let TypeKind::Named { path, args } = &ty.kind else {
        return Ty::Error;
    };
    let nama = path
        .iter()
        .map(|i| i.name.clone())
        .collect::<Vec<_>>()
        .join("::");
    let args: Vec<Ty> = args
        .iter()
        .map(|a| resolve_type_quiet(a, type_params))
        .collect();
    match nama.as_str() {
        "bool" => Ty::Bool,
        "char" => Ty::Char,
        "String" => Ty::Str,
        "unit" => Ty::Unit,
        "Vec" if args.len() == 1 => Ty::Vec(Box::new(args.into_iter().next().unwrap())),
        "Map" if args.len() == 2 => {
            let mut it = args.into_iter();
            Ty::Map(Box::new(it.next().unwrap()), Box::new(it.next().unwrap()))
        }
        "Option" if args.len() == 1 => Ty::Option(Box::new(args.into_iter().next().unwrap())),
        _ if type_params.contains(&nama) && args.is_empty() => Ty::Param(nama),
        _ => IntSuffix::from_ident(&nama)
            .map(Ty::Int)
            .or_else(|| FloatSuffix::from_ident(&nama).map(Ty::Float))
            .unwrap_or(Ty::Named(nama, args)),
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum SymbolKind {
    Var,
    Const,
    Param,
    LoopVar,
}

#[derive(Debug, Clone)]
struct Symbol {
    ty: Ty,
    mutable: bool,
    initialized: bool,
    used: bool,
    /// Nilai heap sudah dipindahkan (move) ke pemilik lain.
    moved: bool,
    /// Pengikatan alias (pola match/elemen for/self): meminjam nilai
    /// milik lain, tidak dapat dipindahkan keluar.
    alias: bool,
    kind: SymbolKind,
    span: Span,
}

#[derive(Debug, Clone)]
struct Sig {
    type_params: Vec<String>,
    params: Vec<(Ident, Ty)>,
    ret: Ty,
    variadic: bool,
    span: Span,
}

#[derive(Debug, Clone)]
pub(crate) struct StructDef {
    pub type_params: Vec<String>,
    /// (nama, tipe, pub)
    pub fields: Vec<(Ident, Ty, bool)>,
    pub origin: Option<String>,
}

#[derive(Debug, Clone)]
pub(crate) struct EnumDef {
    pub type_params: Vec<String>,
    pub variants: Vec<(Ident, Vec<Ty>)>,
}

#[derive(Debug, Clone)]
struct MethodSig {
    type_params: Vec<String>,
    params: Vec<(Ident, Ty)>,
    ret: Ty,
    has_self: bool,
    pub_: bool,
    origin: Option<String>,
}

/// Opsi pemeriksaan semantik.
#[derive(Debug, Clone, Copy)]
pub struct CheckOptions {
    /// Wajib ada `fn main()` (program executable). Dimatikan untuk
    /// kompilasi pustaka/objek (`-c`).
    pub require_main: bool,
}

impl Default for CheckOptions {
    fn default() -> Self {
        CheckOptions { require_main: true }
    }
}

/// Nama builtin yang dicadangkan Fase 2.
const BUILTIN: [&str; 45] = [
    "print",
    "println",
    "args",
    "read_file",
    "write_file",
    "append_file",
    "file_exists",
    "read_line",
    "exit",
    "parse_i64",
    "parse_f64",
    "to_string",
    "env_var",
    "abs_i64",
    "min_i64",
    "max_i64",
    "sqrt_f64",
    "pow_f64",
    "chars",
    "join",
    "run_command",
    "python_eval",
    "js_eval",
    "json_get",
    "json_escape",
    "csv_field",
    "csv_count",
    "split",
    "trim",
    "upper",
    "lower",
    "runtime_available",
    "java_eval",
    "dotnet_eval",
    "thread_spawn",
    "thread_join",
    "sleep_ms",
    "time_ms",
    "mutex_lock",
    "mutex_unlock",
    "panic",
    "assert",
    "http_serve",
    "http_response",
    "sqlite_exec",
];

/// Periksa semantik seluruh program hasil parser.
pub fn check(items: &[Item]) -> Diagnostics {
    check_with_options(items, CheckOptions::default())
}

/// Periksa semantik dengan opsi (mis. tanpa kewajiban `main`).
pub fn check_with_options(items: &[Item], options: CheckOptions) -> Diagnostics {
    let mut a = Analyzer {
        diags: Diagnostics::new(),
        functions: HashMap::new(),
        used_functions: HashSet::new(),
        scopes: Vec::new(),
        borrows: Vec::new(),
        loop_depth: 0,
        current_ret: Ty::Unit,
        current_fn: String::new(),
        structs: HashMap::new(),
        enums: HashMap::new(),
        methods: HashMap::new(),
        type_params: Vec::new(),
        self_ty: None,
        origin: None,
    };
    a.collect_types(items);
    a.collect_functions(items, options.require_main);
    for item in items {
        a.check_item(item);
    }
    a.warn_unused_functions(items);
    a.diags
}

struct Analyzer {
    diags: Diagnostics,
    functions: HashMap<String, Sig>,
    used_functions: HashSet<String>,
    scopes: Vec<HashMap<String, Symbol>>,
    /// Pinjaman aktif per lingkup: (nama variabel akar, mutabel).
    borrows: Vec<Vec<(String, bool)>>,
    loop_depth: usize,
    current_ret: Ty,
    current_fn: String,
    structs: HashMap<String, StructDef>,
    enums: HashMap<String, EnumDef>,
    methods: HashMap<(String, String), MethodSig>,
    type_params: Vec<String>,
    self_ty: Option<Ty>,
    origin: Option<(String, String)>,
}

/// Keadaan `initialized` seluruh simbol yang sedang hidup, untuk
/// analisis definite assignment melintasi cabang/perulangan.
type InitState = Vec<HashMap<String, (bool, bool)>>;

impl Analyzer {
    fn error(&mut self, code: &'static str, msg: impl Into<String>, span: Span) {
        let mut d = crate::diagnostics::Diagnostic::error(code, msg, span);
        if let Some((file, source)) = &self.origin {
            d.file = Some(file.clone());
            d.source = Some(source.clone());
        }
        self.diags.push(d);
    }

    /// `true` bila definisi berasal dari berkas yang sama dengan
    /// kode yang sedang diperiksa (atau tanpa konteks modul).
    fn same_origin(&self, def_origin: &Option<String>) -> bool {
        match (&self.origin, def_origin) {
            (None, _) | (_, None) => true,
            (Some((f, _)), Some(g)) => f == g,
        }
    }

    fn warning(&mut self, code: &'static str, msg: impl Into<String>, span: Span) {
        let mut d = crate::diagnostics::Diagnostic::warning(code, msg, span);
        if let Some((file, source)) = &self.origin {
            d.file = Some(file.clone());
            d.source = Some(source.clone());
        }
        self.diags.push(d);
    }

    // ---------- tipe ----------

    fn resolve_type(&mut self, ty: &Type, report: bool) -> Ty {
        if let TypeKind::Ref { mutable, inner } = &ty.kind {
            let inner = self.resolve_type(inner, report);
            return Ty::Ref(Box::new(inner), *mutable);
        }
        if let TypeKind::Ptr { mutable, inner } = &ty.kind {
            let inner = self.resolve_type(inner, report);
            return Ty::Ptr(Box::new(inner), *mutable);
        }
        if let TypeKind::FnPtr { params, ret } = &ty.kind {
            let params: Vec<Ty> = params
                .iter()
                .map(|p| self.resolve_type(p, report))
                .collect();
            let ret = match ret {
                Some(r) => self.resolve_type(r, report),
                None => Ty::Unit,
            };
            return Ty::FnPtr(params, Box::new(ret));
        }
        let TypeKind::Named { path, args } = &ty.kind else {
            return Ty::Error;
        };
        let nama = path
            .iter()
            .map(|i| i.name.clone())
            .collect::<Vec<_>>()
            .join("::");
        let span = path.last().map(|i| i.span).unwrap_or(ty.span);
        let args: Vec<Ty> = args.iter().map(|a| self.resolve_type(a, report)).collect();
        let primitif = match nama.as_str() {
            "bool" => Some(Ty::Bool),
            "char" => Some(Ty::Char),
            "String" => Some(Ty::Str),
            "unit" => Some(Ty::Unit),
            _ => IntSuffix::from_ident(&nama)
                .map(Ty::Int)
                .or_else(|| FloatSuffix::from_ident(&nama).map(Ty::Float)),
        };
        if let Some(t) = primitif {
            if !args.is_empty() && report {
                self.error(
                    "E0204",
                    format!("tipe '{}' tidak menerima argumen generik", nama),
                    span,
                );
            }
            return t;
        }
        match nama.as_str() {
            "Vec" if args.len() == 1 => return Ty::Vec(Box::new(args.into_iter().next().unwrap())),
            "Map" if args.len() == 2 => {
                let mut it = args.into_iter();
                return Ty::Map(Box::new(it.next().unwrap()), Box::new(it.next().unwrap()));
            }
            "Option" if args.len() == 1 => {
                return Ty::Option(Box::new(args.into_iter().next().unwrap()))
            }
            "Vec" | "Map" | "Option" => {
                if report {
                    self.error(
                        "E0204",
                        format!(
                            "tipe '{}' membutuhkan {} argumen generik",
                            nama,
                            if nama == "Map" { 2 } else { 1 }
                        ),
                        span,
                    );
                }
                return Ty::Error;
            }
            _ => {}
        }
        if self.type_params.contains(&nama) && args.is_empty() {
            return Ty::Param(nama);
        }
        if nama == "Self" {
            if let Some(t) = &self.self_ty {
                return t.clone();
            }
        }
        let arity = self
            .structs
            .get(&nama)
            .map(|d| d.type_params.len())
            .or_else(|| self.enums.get(&nama).map(|d| d.type_params.len()));
        match arity {
            Some(n) => {
                if args.len() != n && report {
                    self.error(
                        "E0204",
                        format!(
                            "tipe '{}' membutuhkan {} argumen generik, diberikan {}",
                            nama,
                            n,
                            args.len()
                        ),
                        span,
                    );
                }
                Ty::Named(nama, args)
            }
            None => {
                if report {
                    self.error("E0204", format!("tipe '{}' tidak dikenal", nama), span);
                }
                Ty::Error
            }
        }
    }

    fn expect_assignable(&mut self, from: &Ty, to: &Ty, konteks: &str, span: Span) {
        if !assignable(from, to) {
            self.error(
                "E0205",
                format!(
                    "tipe tidak cocok pada {}: diduga {}, ditemukan {}",
                    konteks, to, from
                ),
                span,
            );
        }
    }

    // ---------- fungsi ----------

    fn signature(&mut self, item: &Item, report: bool) -> Option<(Ident, Sig)> {
        let ItemKind::Fn {
            name,
            type_params,
            params,
            ret,
            ..
        } = &item.kind
        else {
            return None;
        };
        let lama = std::mem::replace(
            &mut self.type_params,
            type_params.iter().map(|p| p.name.clone()).collect(),
        );
        let params = params
            .iter()
            .map(|p| (p.name.clone(), self.resolve_type(&p.ty, report)))
            .collect();
        let ret = match ret {
            Some(t) => self.resolve_type(t, report),
            None => Ty::Unit,
        };
        self.type_params = lama;
        Some((
            name.clone(),
            Sig {
                type_params: type_params.iter().map(|p| p.name.clone()).collect(),
                params,
                ret,
                variadic: false,
                span: item.span,
            },
        ))
    }

    fn register_function(&mut self, name: Ident, sig: Sig) {
        if BUILTIN.contains(&name.name.as_str()) {
            self.error(
                "E0203",
                format!(
                    "'{}' adalah nama bawaan (builtin) dan tidak dapat didefinisikan ulang",
                    name.name
                ),
                name.span,
            );
            return;
        }
        if self.functions.contains_key(&name.name) {
            self.error(
                "E0203",
                format!("fungsi '{}' didefinisikan lebih dari sekali", name.name),
                name.span,
            );
            return;
        }
        self.functions.insert(name.name.clone(), sig);
    }

    /// Tipe yang boleh melintasi batas FFI C pada Fase 3.
    fn check_ffi_type(&mut self, ty: &Ty, konteks: &str, span: Span, boleh_unit: bool) {
        let ok = match ty {
            Ty::Int(_)
            | Ty::Float(_)
            | Ty::Str
            | Ty::Bool
            | Ty::Char
            | Ty::Named(..)
            | Ty::Ptr(..)
            | Ty::FnPtr(..)
            | Ty::Error => true,
            Ty::Unit => boleh_unit,
            Ty::Range(_)
            | Ty::Vec(_)
            | Ty::Map(..)
            | Ty::Option(_)
            | Ty::Param(_)
            | Ty::Ref(..) => false,
        };
        if !ok {
            self.error(
                "E0216",
                format!(
                    "tipe {} pada {} belum dapat dipakai untuk FFI C; gunakan integer, float, bool, char, String, struct (pointer), *mut/*const, fn pointer, atau unit (nilai kembalian)",
                    ty, konteks
                ),
                span,
            );
        }
    }

    fn collect_types(&mut self, items: &[Item]) {
        // Daftarkan nama dulu agar field dapat merujuk tipe lain.
        for item in items {
            self.origin = item.origin.clone();
            match &item.kind {
                ItemKind::Struct {
                    name, type_params, ..
                } => {
                    if self.structs.contains_key(&name.name) || self.enums.contains_key(&name.name)
                    {
                        self.error(
                            "E0203",
                            format!("tipe '{}' didefinisikan lebih dari sekali", name.name),
                            name.span,
                        );
                    } else {
                        self.structs.insert(
                            name.name.clone(),
                            StructDef {
                                type_params: type_params.iter().map(|p| p.name.clone()).collect(),
                                fields: Vec::new(),
                                origin: item.origin.as_ref().map(|(f, _)| f.clone()),
                            },
                        );
                    }
                }
                ItemKind::Enum {
                    name, type_params, ..
                } => {
                    if self.structs.contains_key(&name.name) || self.enums.contains_key(&name.name)
                    {
                        self.error(
                            "E0203",
                            format!("tipe '{}' didefinisikan lebih dari sekali", name.name),
                            name.span,
                        );
                    } else {
                        self.enums.insert(
                            name.name.clone(),
                            EnumDef {
                                type_params: type_params.iter().map(|p| p.name.clone()).collect(),
                                variants: Vec::new(),
                            },
                        );
                    }
                }
                _ => {}
            }
        }
        for item in items {
            self.origin = item.origin.clone();
            match &item.kind {
                ItemKind::Struct {
                    name,
                    type_params,
                    fields,
                    ..
                } => {
                    let lama = std::mem::replace(
                        &mut self.type_params,
                        type_params.iter().map(|p| p.name.clone()).collect(),
                    );
                    let mut seen = HashSet::new();
                    let mut resolved = Vec::new();
                    for f in fields {
                        if !seen.insert(f.name.name.clone()) {
                            self.error(
                                "E0203",
                                format!(
                                    "field '{}' pada struct '{}' didefinisikan lebih dari sekali",
                                    f.name.name, name.name
                                ),
                                f.name.span,
                            );
                        }
                        resolved.push((f.name.clone(), self.resolve_type(&f.ty, true), f.pub_));
                    }
                    self.type_params = lama;
                    if let Some(def) = self.structs.get_mut(&name.name) {
                        def.fields = resolved;
                    }
                }
                ItemKind::Enum {
                    name,
                    type_params,
                    variants,
                    ..
                } => {
                    let lama = std::mem::replace(
                        &mut self.type_params,
                        type_params.iter().map(|p| p.name.clone()).collect(),
                    );
                    let mut seen = HashSet::new();
                    let mut resolved = Vec::new();
                    for v in variants {
                        if !seen.insert(v.name.name.clone()) {
                            self.error(
                                "E0203",
                                format!(
                                    "varian '{}' pada enum '{}' didefinisikan lebih dari sekali",
                                    v.name.name, name.name
                                ),
                                v.name.span,
                            );
                        }
                        resolved.push((
                            v.name.clone(),
                            v.fields
                                .iter()
                                .map(|t| self.resolve_type(t, true))
                                .collect(),
                        ));
                    }
                    self.type_params = lama;
                    if let Some(def) = self.enums.get_mut(&name.name) {
                        def.variants = resolved;
                    }
                }
                _ => {}
            }
        }
    }

    fn collect_functions(&mut self, items: &[Item], require_main: bool) {
        for item in items {
            self.origin = item.origin.clone();
            match &item.kind {
                ItemKind::Fn { .. } => {
                    if let Some((name, sig)) = self.signature(item, true) {
                        self.register_function(name, sig);
                    }
                }
                ItemKind::Extern { abi, fns } => {
                    if abi != "C" {
                        self.error(
                            "E0216",
                            format!(
                                "ABI extern \"{}\" belum didukung; Fase 3 hanya mendukung extern \"C\"",
                                abi
                            ),
                            item.span,
                        );
                    }
                    for f in fns {
                        let params: Vec<(Ident, Ty)> = f
                            .params
                            .iter()
                            .map(|p| (p.name.clone(), self.resolve_type(&p.ty, true)))
                            .collect();
                        for (pname, pty) in &params {
                            self.check_ffi_type(
                                pty,
                                &format!(
                                    "parameter '{}' fungsi asing '{}'",
                                    pname.name, f.name.name
                                ),
                                pname.span,
                                false,
                            );
                        }
                        let ret = match &f.ret {
                            Some(t) => self.resolve_type(t, true),
                            None => Ty::Unit,
                        };
                        self.check_ffi_type(
                            &ret,
                            &format!("nilai kembalian fungsi asing '{}'", f.name.name),
                            f.name.span,
                            true,
                        );
                        if f.name.name == "main" {
                            self.error(
                                "E0214",
                                "fungsi 'main' tidak dapat dideklarasikan sebagai extern; main harus ditulis dalam DZECK",
                                f.name.span,
                            );
                            continue;
                        }
                        self.register_function(
                            f.name.clone(),
                            Sig {
                                type_params: Vec::new(),
                                params,
                                ret,
                                variadic: f.variadic,
                                span: f.span,
                            },
                        );
                    }
                }
                ItemKind::Impl {
                    type_params,
                    target,
                    methods,
                } => {
                    let target_name = target.path_string();
                    let lama = std::mem::replace(
                        &mut self.type_params,
                        type_params.iter().map(|p| p.name.clone()).collect(),
                    );
                    let target_ty = self.resolve_type(target, true);
                    let lama_self = self.self_ty.replace(target_ty);
                    for m in methods {
                        let mut tp: Vec<String> =
                            type_params.iter().map(|p| p.name.clone()).collect();
                        tp.extend(m.type_params.iter().map(|p| p.name.clone()));
                        let lama2 = std::mem::replace(&mut self.type_params, tp.clone());
                        let has_self = m.params.first().is_some_and(|p| p.is_self);
                        let params = m
                            .params
                            .iter()
                            .filter(|p| !p.is_self)
                            .map(|p| (p.name.clone(), self.resolve_type(&p.ty, true)))
                            .collect();
                        let ret = match &m.ret {
                            Some(t) => self.resolve_type(t, true),
                            None => Ty::Unit,
                        };
                        self.type_params = lama2;
                        let key = (target_name.clone(), m.name.name.clone());
                        match self.methods.entry(key) {
                            std::collections::hash_map::Entry::Occupied(_) => {
                                self.error(
                                    "E0203",
                                    format!(
                                        "metode '{}' pada '{}' didefinisikan lebih dari sekali",
                                        m.name.name, target_name
                                    ),
                                    m.name.span,
                                );
                            }
                            std::collections::hash_map::Entry::Vacant(e) => {
                                e.insert(MethodSig {
                                    type_params: tp,
                                    params,
                                    ret,
                                    has_self,
                                    pub_: m.pub_,
                                    origin: item.origin.as_ref().map(|(f, _)| f.clone()),
                                });
                            }
                        }
                    }
                    self.self_ty = lama_self;
                    self.type_params = lama;
                }
                ItemKind::Struct { .. }
                | ItemKind::Enum { .. }
                | ItemKind::Mod { .. }
                | ItemKind::Use { .. } => {}
            }
        }
        match self.functions.get("main") {
            None => {
                if require_main {
                    self.error(
                        "E0214",
                        "program wajib memiliki fungsi 'main': fn main() { ... }",
                        Span::new(1, 1),
                    );
                }
            }
            Some(sig) => {
                if !sig.params.is_empty() || sig.ret != Ty::Unit || !sig.type_params.is_empty() {
                    let span = sig.span;
                    self.error(
                        "E0214",
                        "fungsi 'main' harus tanpa parameter dan tanpa nilai kembalian: fn main() { ... }",
                        span,
                    );
                }
            }
        }
    }

    fn warn_unused_functions(&mut self, items: &[Item]) {
        for item in items {
            self.origin = item.origin.clone();
            let ItemKind::Fn { name, .. } = &item.kind else {
                continue;
            };
            if name.name != "main"
                && self.functions.contains_key(&name.name)
                && !self.used_functions.contains(&name.name)
            {
                self.warning(
                    "W0202",
                    format!("fungsi '{}' tidak pernah dipanggil", name.name),
                    name.span,
                );
            }
        }
    }

    fn check_body(
        &mut self,
        nama: &str,
        params: &[(Ident, Ty)],
        ret: &Ty,
        body: &Block,
        self_param: Option<Ty>,
    ) {
        self.current_fn = nama.to_string();
        self.current_ret = ret.clone();
        self.loop_depth = 0;
        self.push_scope();
        if let Some(ty) = self_param {
            self.declare(
                &Ident {
                    name: "self".to_string(),
                    span: body.span,
                },
                Symbol {
                    ty,
                    mutable: false,
                    initialized: true,
                    used: false,
                    moved: false,
                    alias: true,
                    kind: SymbolKind::Param,
                    span: body.span,
                },
            );
        }
        for (pname, pty) in params {
            self.declare(
                pname,
                Symbol {
                    ty: pty.clone(),
                    mutable: false,
                    initialized: true,
                    used: false,
                    moved: false,
                    alias: false,
                    kind: SymbolKind::Param,
                    span: pname.span,
                },
            );
        }
        let body_ty = self.check_block(body, Some(ret));
        self.pop_scope();
        if *ret == Ty::Unit {
            if body_ty != Ty::Unit && !body_ty.is_error() && !block_definitely_returns(body) {
                self.error(
                    "E0210",
                    format!(
                        "fungsi '{}' tidak mengembalikan nilai, tetapi ekspresi ekornya bertipe {}; tambahkan ';' bila nilai memang dibuang",
                        nama, body_ty
                    ),
                    body.span,
                );
            }
        } else if !assignable(&body_ty, ret) && !block_definitely_returns(body) {
            self.error(
                "E0210",
                format!(
                    "fungsi '{}' harus mengembalikan {}, tetapi jalur ini berakhir dengan {}",
                    nama, ret, body_ty
                ),
                body.span,
            );
        }
    }

    fn check_item(&mut self, item: &Item) {
        self.origin = item.origin.clone();
        match &item.kind {
            ItemKind::Fn { name, body, .. } => {
                let Some((_, sig)) = self.signature(item, false) else {
                    return;
                };
                let lama = std::mem::replace(&mut self.type_params, sig.type_params.clone());
                self.check_body(&name.name, &sig.params, &sig.ret, body, None);
                self.type_params = lama;
            }
            ItemKind::Impl {
                type_params,
                target,
                methods,
            } => {
                let target_name = target.path_string();
                let lama = std::mem::replace(
                    &mut self.type_params,
                    type_params.iter().map(|p| p.name.clone()).collect(),
                );
                let target_ty = self.resolve_type(target, false);
                let lama_self = self.self_ty.replace(target_ty.clone());
                for m in methods {
                    let Some(msig) = self
                        .methods
                        .get(&(target_name.clone(), m.name.name.clone()))
                        .cloned()
                    else {
                        continue;
                    };
                    let lama2 = std::mem::replace(&mut self.type_params, msig.type_params.clone());
                    let self_param = if msig.has_self {
                        Some(target_ty.clone())
                    } else {
                        None
                    };
                    self.check_body(&m.name.name, &msig.params, &msig.ret, &m.body, self_param);
                    self.type_params = lama2;
                }
                self.self_ty = lama_self;
                self.type_params = lama;
            }
            ItemKind::Mod { name, .. } => {
                self.error(
                    "E0401",
                    format!(
                        "modul '{}' membutuhkan konteks berkas; kompilasi lewat berkas program utama",
                        name.name
                    ),
                    name.span,
                );
            }
            _ => {}
        }
    }

    // ---------- lingkup & simbol ----------

    fn push_scope(&mut self) {
        self.scopes.push(HashMap::new());
        self.borrows.push(Vec::new());
    }

    fn pop_scope(&mut self) {
        self.borrows.pop();
        let Some(scope) = self.scopes.pop() else {
            return;
        };
        let mut unused: Vec<(String, Symbol)> = scope
            .into_iter()
            .filter(|(nama, s)| !s.used && !nama.starts_with('_'))
            .collect();
        unused.sort_by_key(|(_, s)| (s.span.line, s.span.col));
        for (nama, s) in unused {
            let sebutan = match s.kind {
                SymbolKind::Var => "variabel",
                SymbolKind::Const => "konstanta",
                SymbolKind::Param => "parameter",
                SymbolKind::LoopVar => "variabel perulangan",
            };
            self.warning(
                "W0201",
                format!("{} '{}' tidak pernah dipakai", sebutan, nama),
                s.span,
            );
        }
    }

    fn declare(&mut self, name: &Ident, symbol: Symbol) {
        if BUILTIN.contains(&name.name.as_str()) {
            self.error(
                "E0203",
                format!("'{}' adalah nama bawaan (builtin) dan tidak dapat dipakai sebagai nama variabel", name.name),
                name.span,
            );
            return;
        }
        let Some(scope) = self.scopes.last_mut() else {
            return;
        };
        if scope.contains_key(&name.name) {
            self.error(
                "E0203",
                format!("'{}' sudah dideklarasikan di lingkup yang sama", name.name),
                name.span,
            );
            return;
        }
        scope.insert(name.name.clone(), symbol);
    }

    fn lookup(&self, nama: &str) -> Option<Symbol> {
        self.scopes.iter().rev().find_map(|s| s.get(nama).cloned())
    }

    fn lookup_mut(&mut self, nama: &str) -> Option<&mut Symbol> {
        self.scopes.iter_mut().rev().find_map(|s| s.get_mut(nama))
    }

    fn active_borrows(&self, nama: &str) -> (bool, bool) {
        let mut shared = false;
        let mut mutable = false;
        for scope in &self.borrows {
            for (n, m) in scope {
                if n == nama {
                    if *m {
                        mutable = true;
                    } else {
                        shared = true;
                    }
                }
            }
        }
        (shared, mutable)
    }

    /// Tandai ekspresi sebagai dipindahkan (move) bila ia variabel
    /// heap. Memindahkan keluar dari field/indeks/deref ditolak.
    fn mark_move(&mut self, e: &Expr) {
        match e {
            Expr::Var(id) => {
                if let Some(sym) = self.lookup(&id.name) {
                    if sym.ty.is_heap() && !sym.moved {
                        let (shared, mutable) = self.active_borrows(&id.name);
                        if shared || mutable {
                            self.error(
                                "E0502",
                                format!(
                                    "variabel '{}' tidak dapat dipindahkan selagi dipinjam",
                                    id.name
                                ),
                                id.span,
                            );
                        }
                        if let Some(s) = self.lookup_mut(&id.name) {
                            s.moved = true;
                        }
                    }
                }
            }
            Expr::Field { .. } | Expr::Index { .. } => {
                // Hanya bermasalah bila hasilnya heap; tipe dicek
                // pemanggil lewat check_expr_move.
            }
            _ => {}
        }
    }

    fn check_expr_move(&mut self, e: &Expr, expected: Option<&Ty>) -> Ty {
        let t = self.check_expr(e, expected);
        if t.is_heap() {
            match e {
                Expr::Field { .. } | Expr::Index { .. } if !matches!(t, Ty::Param(_)) => {
                    self.error(
                        "E0503",
                        format!(
                            "nilai {} tidak dapat dipindahkan keluar dari field/indeks; gunakan .clone()",
                            t
                        ),
                        expr_span(e),
                    );
                }
                Expr::Unary {
                    op: UnOp::Deref, ..
                } => {
                    self.error(
                        "E0503",
                        format!(
                            "nilai {} tidak dapat dipindahkan keluar dari referensi; gunakan .clone()",
                            t
                        ),
                        expr_span(e),
                    );
                }
                Expr::Var(id) => {
                    if let Some(sym) = self.lookup(&id.name) {
                        if sym.alias {
                            self.error(
                                "E0503",
                                format!(
                                    "nilai '{}' adalah pinjaman dari pemilik lain dan tidak dapat dipindahkan; gunakan .clone()",
                                    id.name
                                ),
                                id.span,
                            );
                            return t;
                        }
                    }
                    self.mark_move(e)
                }
                _ => self.mark_move(e),
            }
        }
        t
    }

    fn snapshot_init(&self) -> InitState {
        self.scopes
            .iter()
            .map(|s| {
                s.iter()
                    .map(|(k, v)| (k.clone(), (v.initialized, v.moved)))
                    .collect()
            })
            .collect()
    }

    fn restore_init(&mut self, state: &InitState) {
        for (scope, saved) in self.scopes.iter_mut().zip(state.iter()) {
            for (nama, sym) in scope.iter_mut() {
                if let Some((init, moved)) = saved.get(nama) {
                    sym.initialized = *init;
                    sym.moved = *moved;
                }
            }
        }
    }

    /// Gabungkan dua keadaan cabang: variabel hanya dianggap terisi
    /// sesudah cabang bila terisi di *kedua* cabang.
    fn merge_init(&mut self, a: &InitState, b: &InitState) {
        for (i, scope) in self.scopes.iter_mut().enumerate() {
            for (nama, sym) in scope.iter_mut() {
                let ia = a
                    .get(i)
                    .and_then(|s| s.get(nama))
                    .copied()
                    .unwrap_or((sym.initialized, sym.moved));
                let ib = b
                    .get(i)
                    .and_then(|s| s.get(nama))
                    .copied()
                    .unwrap_or((sym.initialized, sym.moved));
                sym.initialized = ia.0 && ib.0;
                // Dipindahkan di salah satu cabang = dianggap pindah.
                sym.moved = ia.1 || ib.1;
            }
        }
    }

    // ---------- blok & pernyataan ----------

    fn check_block(&mut self, block: &Block, expected: Option<&Ty>) -> Ty {
        self.push_scope();
        let mut tail = Ty::Unit;
        let n = block.stmts.len();
        for (i, stmt) in block.stmts.iter().enumerate() {
            let terakhir = i + 1 == n;
            if let Some(t) = self.check_stmt(stmt, terakhir, if terakhir { expected } else { None })
            {
                tail = t;
            }
        }
        self.pop_scope();
        tail
    }

    /// Mengembalikan tipe ekspresi ekor bila pernyataan ini adalah
    /// ekspresi terakhir blok tanpa `;`.
    fn check_stmt(&mut self, stmt: &Stmt, terakhir: bool, expected: Option<&Ty>) -> Option<Ty> {
        match stmt {
            Stmt::Let {
                mutability,
                name,
                ty,
                init,
                ..
            } => {
                let annotated = ty.as_ref().map(|t| self.resolve_type(t, true));
                let init_ty = init.as_ref().map(|e| match &annotated {
                    Some(Ty::Ref(..)) => self.check_expr(e, annotated.as_ref()),
                    _ => self.check_expr_move(e, annotated.as_ref()),
                });
                let var_ty = match (&annotated, &init_ty) {
                    (Some(a), Some(i)) => {
                        self.expect_assignable(
                            i,
                            a,
                            &format!("inisialisasi '{}'", name.name),
                            expr_span(init.as_ref().unwrap()),
                        );
                        a.clone()
                    }
                    (Some(a), None) => a.clone(),
                    (None, Some(i)) => {
                        if *i == Ty::Unit {
                            self.error(
                                "E0205",
                                format!("variabel '{}' tidak dapat diisi nilai unit (ekspresi tanpa nilai)", name.name),
                                expr_span(init.as_ref().unwrap()),
                            );
                            Ty::Error
                        } else {
                            i.clone()
                        }
                    }
                    (None, None) => {
                        self.error(
                            "E0213",
                            format!(
                                "tipe variabel '{}' tidak dapat disimpulkan: beri anotasi tipe atau nilai awal",
                                name.name
                            ),
                            name.span,
                        );
                        Ty::Error
                    }
                };
                self.declare(
                    name,
                    Symbol {
                        ty: var_ty,
                        mutable: *mutability == Mutability::Mutable,
                        initialized: init.is_some(),
                        used: false,
                        moved: false,
                        alias: false,
                        kind: SymbolKind::Var,
                        span: name.span,
                    },
                );
                None
            }
            Stmt::Const { name, ty, init, .. } => {
                let annotated = self.resolve_type(ty, true);
                let init_ty = self.check_expr(init, Some(&annotated));
                self.expect_assignable(
                    &init_ty,
                    &annotated,
                    &format!("inisialisasi konstanta '{}'", name.name),
                    expr_span(init),
                );
                if !self.is_const_expr(init) {
                    self.error(
                        "E0215",
                        format!("inisialisasi konstanta '{}' harus berupa ekspresi konstanta (literal/konstanta lain)", name.name),
                        expr_span(init),
                    );
                }
                self.declare(
                    name,
                    Symbol {
                        ty: annotated,
                        mutable: false,
                        initialized: true,
                        used: false,
                        moved: false,
                        alias: false,
                        kind: SymbolKind::Const,
                        span: name.span,
                    },
                );
                None
            }
            Stmt::Expr { expr, has_semi, .. } => {
                if terakhir && !has_semi {
                    Some(match expected {
                        Some(Ty::Ref(..)) => self.check_expr(expr, expected),
                        _ => self.check_expr_move(expr, expected),
                    })
                } else {
                    self.check_expr(expr, None);
                    None
                }
            }
            Stmt::Return { value, span } => {
                let ret = self.current_ret.clone();
                match value {
                    Some(e) => {
                        let t = if matches!(ret, Ty::Ref(..)) {
                            self.check_expr(e, Some(&ret))
                        } else {
                            self.check_expr_move(e, Some(&ret))
                        };
                        if !assignable(&t, &ret) {
                            self.error(
                                "E0210",
                                format!(
                                    "'return' pada fungsi '{}' mengembalikan {}, diduga {}",
                                    self.current_fn, t, ret
                                ),
                                expr_span(e),
                            );
                        }
                    }
                    None => {
                        if ret != Ty::Unit {
                            self.error(
                                "E0210",
                                format!("'return' tanpa nilai pada fungsi '{}' yang harus mengembalikan {}", self.current_fn, ret),
                                *span,
                            );
                        }
                    }
                }
                None
            }
            Stmt::While { cond, body, .. } => {
                let t = self.check_expr(cond, Some(&Ty::Bool));
                self.expect_assignable(&t, &Ty::Bool, "kondisi 'while'", expr_span(cond));
                let sebelum = self.snapshot_init();
                self.loop_depth += 1;
                self.check_block(body, None);
                self.loop_depth -= 1;
                // Badan while mungkin tidak pernah berjalan.
                self.restore_init(&sebelum);
                None
            }
            Stmt::Loop { body, .. } => {
                let sebelum = self.snapshot_init();
                self.loop_depth += 1;
                self.check_block(body, None);
                self.loop_depth -= 1;
                // 'break' dapat terjadi sebelum pengisian variabel.
                self.restore_init(&sebelum);
                None
            }
            Stmt::For {
                var,
                mutable,
                iter,
                body,
                ..
            } => {
                let iter_ty = self.check_expr(iter, None);
                let elem = match &iter_ty {
                    Ty::Range(e) => (**e).clone(),
                    Ty::Vec(e) => (**e).clone(),
                    Ty::Str => Ty::Char,
                    Ty::Error => Ty::Error,
                    lain => {
                        self.error(
                            "E0212",
                            format!("'for' hanya dapat mengiterasi rentang, Vec, atau String, ditemukan {}", lain),
                            expr_span(iter),
                        );
                        Ty::Error
                    }
                };
                let sebelum = self.snapshot_init();
                self.push_scope();
                self.declare(
                    var,
                    Symbol {
                        ty: elem.clone(),
                        mutable: *mutable,
                        initialized: true,
                        used: false,
                        moved: false,
                        alias: elem.is_heap(),
                        kind: SymbolKind::LoopVar,
                        span: var.span,
                    },
                );
                self.loop_depth += 1;
                self.check_block(body, None);
                self.loop_depth -= 1;
                self.pop_scope();
                self.restore_init(&sebelum);
                None
            }
            Stmt::Break { span } => {
                if self.loop_depth == 0 {
                    self.error("E0209", "'break' hanya boleh di dalam perulangan", *span);
                }
                None
            }
            Stmt::Continue { span } => {
                if self.loop_depth == 0 {
                    self.error("E0209", "'continue' hanya boleh di dalam perulangan", *span);
                }
                None
            }
        }
    }

    fn is_const_expr(&self, e: &Expr) -> bool {
        match e {
            Expr::Literal(..) => true,
            Expr::Var(id) => self
                .lookup(&id.name)
                .map(|s| s.kind == SymbolKind::Const)
                .unwrap_or(false),
            Expr::Unary { operand, .. } => self.is_const_expr(operand),
            Expr::Binary { lhs, rhs, .. } => self.is_const_expr(lhs) && self.is_const_expr(rhs),
            _ => false,
        }
    }
}

impl Analyzer {
    // ---------- ekspresi ----------

    fn check_expr(&mut self, expr: &Expr, expected: Option<&Ty>) -> Ty {
        match expr {
            Expr::Literal(lit, span) => self.check_literal(lit, *span, expected, false),
            Expr::Var(id) => self.check_var(id),
            Expr::Binary { op, lhs, rhs, span } => {
                self.check_binary(*op, lhs, rhs, *span, expected)
            }
            Expr::Unary { op, operand, span } => self.check_unary(*op, operand, *span, expected),
            Expr::Call { callee, args, span } => self.check_call(callee, args, *span, expected),
            Expr::Closure {
                params, ret, body, ..
            } => {
                let param_tys: Vec<Ty> = params
                    .iter()
                    .map(|p| self.resolve_type(&p.ty, true))
                    .collect();
                let ret_ty = ret
                    .as_ref()
                    .map(|t| self.resolve_type(t, true))
                    .unwrap_or(Ty::Int(IntSuffix::I64));
                self.push_scope();
                for (p, ty) in params.iter().zip(param_tys.iter()) {
                    self.declare(
                        &p.name,
                        Symbol {
                            ty: ty.clone(),
                            mutable: false,
                            initialized: true,
                            used: false,
                            moved: false,
                            alias: false,
                            kind: SymbolKind::Param,
                            span: p.name.span,
                        },
                    );
                }
                let lama = std::mem::replace(&mut self.current_ret, ret_ty.clone());
                self.check_block(body, Some(&ret_ty));
                self.current_ret = lama;
                self.pop_scope();
                Ty::FnPtr(param_tys, Box::new(ret_ty))
            }
            Expr::Await(e, _) => {
                self.check_expr(e, None);
                Ty::Int(IntSuffix::I64)
            }
            Expr::Method {
                receiver,
                name,
                args,
                span,
            } => self.check_method(receiver, name, args, *span),
            Expr::Field { base, name, .. } => {
                let base_ty = self.check_expr(base, None).deref_ty();
                self.field_type(&base_ty, name)
            }
            Expr::Index { base, index, span } => {
                let base_ty = self.check_expr(base, None).deref_ty();
                let index_ty = self.check_expr(index, Some(&Ty::Int(IntSuffix::I64)));
                if !index_ty.is_int() && !index_ty.is_error() {
                    self.error(
                        "E0205",
                        format!("indeks harus bilangan bulat, ditemukan {}", index_ty),
                        expr_span(index),
                    );
                }
                match &base_ty {
                    Ty::Vec(e) => (**e).clone(),
                    Ty::Str => Ty::Char,
                    Ty::Error => Ty::Error,
                    lain => {
                        self.error(
                            "E0205",
                            format!("tipe {} tidak dapat diindeks; hanya Vec dan String", lain),
                            *span,
                        );
                        Ty::Error
                    }
                }
            }
            Expr::StructLit { path, fields, span } => {
                self.check_struct_lit(path, fields, *span, expected)
            }
            Expr::Path(path, span) => self.check_path_value(path, *span, expected),
            Expr::Match {
                scrutinee,
                arms,
                span,
            } => self.check_match(scrutinee, arms, *span, expected),
            Expr::ArrayLit(elems, span) => {
                let expected_elem = match expected {
                    Some(Ty::Vec(e)) => Some((**e).clone()),
                    _ => None,
                };
                // Vec<T> yang diduga: elemen nyata menentukan T.
                let mut elem_ty = expected_elem.clone().filter(|t| !contains_param(t));
                for e in elems {
                    let t = self.check_expr_move(e, elem_ty.as_ref());
                    match &elem_ty {
                        None => elem_ty = Some(t),
                        Some(prev) => match unify(prev, &t) {
                            Some(u) => elem_ty = Some(u),
                            None => {
                                self.error(
                                    "E0205",
                                    format!(
                                        "elemen koleksi bertipe tidak seragam: {} dan {}",
                                        prev, t
                                    ),
                                    expr_span(e),
                                );
                            }
                        },
                    }
                }
                match elem_ty.or(expected_elem) {
                    Some(t) => Ty::Vec(Box::new(t)),
                    None => {
                        self.error(
                            "E0213",
                            "tipe elemen koleksi kosong tidak dapat disimpulkan; beri anotasi Vec<T>",
                            *span,
                        );
                        Ty::Error
                    }
                }
            }
            Expr::Assign {
                target,
                value,
                span,
            } => self.check_assign(target, value, *span),
            Expr::Range {
                start, end, span, ..
            } => {
                let start_ty = self.check_expr(start, None);
                let elem = match end {
                    Some(end) => {
                        let end_ty = self.check_expr(end, Some(&start_ty));
                        match unify(&start_ty, &end_ty) {
                            Some(t) => t,
                            None => {
                                self.error(
                                    "E0205",
                                    format!(
                                        "ujung rentang bertipe tidak cocok: {} dan {}",
                                        start_ty, end_ty
                                    ),
                                    *span,
                                );
                                Ty::Error
                            }
                        }
                    }
                    None => start_ty,
                };
                if !elem.is_int() && !elem.is_error() {
                    self.error(
                        "E0205",
                        format!("rentang hanya untuk bilangan bulat, ditemukan {}", elem),
                        *span,
                    );
                    return Ty::Error;
                }
                Ty::Range(Box::new(elem))
            }
            Expr::If {
                cond,
                then,
                else_,
                span,
            } => self.check_if(cond, then, else_.as_deref(), *span, expected),
            Expr::Block(block, _) => self.check_block(block, expected),
            Expr::Error(_) => Ty::Error,
        }
    }

    fn subst_named(&self, type_params: &[String], args: &[Ty]) -> HashMap<String, Ty> {
        type_params
            .iter()
            .cloned()
            .zip(args.iter().cloned())
            .collect()
    }

    fn field_type(&mut self, base_ty: &Ty, name: &Ident) -> Ty {
        match base_ty {
            Ty::Named(nama, args) => {
                if let Some(def) = self.structs.get(nama).cloned() {
                    let subst = self.subst_named(&def.type_params, args);
                    for (fname, fty, fpub) in &def.fields {
                        if fname.name == name.name {
                            if !fpub && !self.same_origin(&def.origin) {
                                self.error(
                                    "E0402",
                                    format!(
                                        "field '{}' pada struct '{}' tidak pub; tidak dapat diakses dari berkas lain",
                                        name.name, nama
                                    ),
                                    name.span,
                                );
                            }
                            return subst_ty(fty, &subst);
                        }
                    }
                    self.error(
                        "E0201",
                        format!("struct '{}' tidak memiliki field '{}'", nama, name.name),
                        name.span,
                    );
                    Ty::Error
                } else if self.enums.contains_key(nama) {
                    self.error(
                        "E0205",
                        format!(
                            "enum '{}' tidak memiliki field; gunakan match untuk membaca isinya",
                            nama
                        ),
                        name.span,
                    );
                    Ty::Error
                } else {
                    Ty::Error
                }
            }
            Ty::Error => Ty::Error,
            lain => {
                self.error(
                    "E0205",
                    format!("tipe {} tidak memiliki field '{}'", lain, name.name),
                    name.span,
                );
                Ty::Error
            }
        }
    }

    fn check_struct_lit(
        &mut self,
        path: &[Ident],
        fields: &[(Ident, Expr)],
        span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        let nama = path
            .iter()
            .map(|i| i.name.clone())
            .collect::<Vec<_>>()
            .join("::");
        let Some(def) = self.structs.get(&nama).cloned() else {
            for (_, v) in fields {
                self.check_expr(v, None);
            }
            self.error(
                "E0204",
                format!("struct '{}' tidak terdefinisi", nama),
                span,
            );
            return Ty::Error;
        };
        // Argumen generik dari tipe yang diduga bila cocok.
        let args: Vec<Ty> = match expected {
            Some(Ty::Named(n, a)) if *n == nama && a.len() == def.type_params.len() => a.clone(),
            _ => def
                .type_params
                .iter()
                .map(|p| Ty::Param(p.clone()))
                .collect(),
        };
        let subst = self.subst_named(&def.type_params, &args);
        let mut seen = HashSet::new();
        let mut inferred: HashMap<String, Ty> = HashMap::new();
        for (fname, nilai) in fields {
            if !seen.insert(fname.name.clone()) {
                self.error(
                    "E0203",
                    format!("field '{}' diisi lebih dari sekali", fname.name),
                    fname.span,
                );
            }
            match def.fields.iter().find(|(n, _, _)| n.name == fname.name) {
                Some((_, fty, fpub)) => {
                    if !fpub && !self.same_origin(&def.origin) {
                        self.error(
                            "E0402",
                            format!(
                                "field '{}' pada struct '{}' tidak pub; literal struct dari berkas lain tidak diizinkan",
                                fname.name, nama
                            ),
                            fname.span,
                        );
                    }
                    let expected_ty = subst_ty(fty, &subst);
                    let t = if matches!(expected_ty, Ty::Ref(..)) {
                        self.check_expr(nilai, Some(&expected_ty))
                    } else {
                        self.check_expr_move(nilai, Some(&expected_ty))
                    };
                    infer_subst(fty, &t, &mut inferred);
                    if !contains_param(&expected_ty) {
                        self.expect_assignable(
                            &t,
                            &expected_ty,
                            &format!("field '{}'", fname.name),
                            expr_span(nilai),
                        );
                    }
                }
                None => {
                    self.check_expr(nilai, None);
                    self.error(
                        "E0201",
                        format!("struct '{}' tidak memiliki field '{}'", nama, fname.name),
                        fname.span,
                    );
                }
            }
        }
        for (fname, _, _) in &def.fields {
            if !seen.contains(&fname.name) {
                self.error(
                    "E0205",
                    format!(
                        "literal struct '{}' kekurangan field '{}'",
                        nama, fname.name
                    ),
                    span,
                );
            }
        }
        let final_args: Vec<Ty> = def
            .type_params
            .iter()
            .enumerate()
            .map(|(i, p)| {
                inferred
                    .get(p)
                    .cloned()
                    .unwrap_or_else(|| args.get(i).cloned().unwrap_or(Ty::Error))
            })
            .collect();
        Ty::Named(nama, final_args)
    }

    /// Nilai jalur tanpa panggilan: varian enum tanpa payload,
    /// `Option::None`.
    fn check_path_value(&mut self, path: &[Ident], span: Span, expected: Option<&Ty>) -> Ty {
        if path.len() == 2 && path[0].name == "Option" && path[1].name == "None" {
            return match expected {
                Some(Ty::Option(e)) => Ty::Option(e.clone()),
                _ => Ty::Option(Box::new(Ty::Error)),
            };
        }
        if path.len() >= 2 {
            let enum_name = path[..path.len() - 1]
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::");
            let variant = &path[path.len() - 1];
            if let Some(def) = self.enums.get(&enum_name).cloned() {
                if let Some((_, payload)) =
                    def.variants.iter().find(|(n, _)| n.name == variant.name)
                {
                    if !payload.is_empty() {
                        self.error(
                            "E0208",
                            format!(
                                "varian '{}::{}' membutuhkan {} nilai",
                                enum_name,
                                variant.name,
                                payload.len()
                            ),
                            span,
                        );
                    }
                    let args = match expected {
                        Some(Ty::Named(n, a)) if *n == enum_name => a.clone(),
                        _ => def
                            .type_params
                            .iter()
                            .map(|p| Ty::Param(p.clone()))
                            .collect(),
                    };
                    return Ty::Named(enum_name, args);
                }
                self.error(
                    "E0201",
                    format!(
                        "enum '{}' tidak memiliki varian '{}'",
                        enum_name, variant.name
                    ),
                    variant.span,
                );
                return Ty::Error;
            }
        }
        self.error(
            "E0201",
            format!(
                "nama '{}' tidak terdefinisi",
                path.iter()
                    .map(|i| i.name.clone())
                    .collect::<Vec<_>>()
                    .join("::")
            ),
            span,
        );
        Ty::Error
    }

    fn check_match(
        &mut self,
        scrutinee: &Expr,
        arms: &[crate::ast::MatchArm],
        span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        let scrut_ty = self.check_expr(scrutinee, None);
        let mut result: Option<Ty> = expected.cloned();
        for arm in arms {
            self.push_scope();
            self.check_pattern(&arm.pattern, &scrut_ty);
            let arm_ty = self.check_expr(&arm.body, result.as_ref());
            self.pop_scope();
            match &result {
                None => result = Some(arm_ty),
                Some(prev) => match unify(prev, &arm_ty) {
                    Some(u) => result = Some(u),
                    None => {
                        self.error(
                            "E0205",
                            format!(
                                "lengan match bertipe {} tidak cocok dengan lengan sebelumnya {}",
                                arm_ty, prev
                            ),
                            expr_span(&arm.body),
                        );
                    }
                },
            }
        }
        let rows: Vec<Vec<Pattern>> = arms.iter().map(|a| vec![a.pattern.clone()]).collect();
        if !scrut_ty.is_error() && !self.patterns_exhaustive(rows, vec![scrut_ty.clone()]) {
            self.error(
                "E0217",
                format!(
                    "match atas '{}' belum lengkap; ada kemungkinan nilai yang belum ditangani (tambah lengan varian yang kurang atau '_')",
                    scrut_ty
                ),
                span,
            );
        }
        result.unwrap_or(Ty::Unit)
    }

    /// Periksa pola (termasuk bersarang) terhadap tipe nilai dan
    /// daftarkan pengikatannya dengan tipe yang benar.
    fn check_pattern(&mut self, pattern: &Pattern, ty: &Ty) {
        match pattern {
            Pattern::Wildcard(_) => {}
            Pattern::Binding(id) => {
                self.declare(
                    id,
                    Symbol {
                        ty: ty.clone(),
                        mutable: false,
                        initialized: true,
                        used: false,
                        moved: false,
                        alias: ty.is_heap(),
                        kind: SymbolKind::Var,
                        span: id.span,
                    },
                );
            }
            Pattern::Literal(lit, lspan, negatif) => {
                let t = self.check_literal(lit, *lspan, Some(ty), *negatif);
                if unify(&t, ty).is_none() && !ty.is_error() {
                    self.error(
                        "E0205",
                        format!("pola bertipe {} tidak cocok dengan nilai match {}", t, ty),
                        *lspan,
                    );
                }
            }
            Pattern::Variant {
                path,
                bindings,
                span: pspan,
            } => {
                let payload_tys = self.variant_payload(ty, path, *pspan);
                if bindings.len() != payload_tys.len() {
                    self.error(
                        "E0208",
                        format!(
                            "pola varian membutuhkan {} pengikatan, diberikan {}",
                            payload_tys.len(),
                            bindings.len()
                        ),
                        *pspan,
                    );
                }
                for (b, bty) in bindings.iter().zip(payload_tys.iter()) {
                    self.check_pattern(b, bty);
                }
            }
        }
    }

    /// Kelengkapan match lewat matriks pola (mendukung pola
    /// bersarang, mis. Option<Option<T>>).
    fn patterns_exhaustive(&self, rows: Vec<Vec<Pattern>>, tys: Vec<Ty>) -> bool {
        if tys.is_empty() {
            return !rows.is_empty();
        }
        if rows.is_empty() {
            return false;
        }
        let (first_ty, rest_tys) = tys.split_first().unwrap();
        // Varian untuk enum/Option/bool.
        let variants: Option<Vec<(String, Vec<Ty>)>> = match first_ty {
            Ty::Option(e) => Some(vec![
                ("Some".to_string(), vec![(**e).clone()]),
                ("None".to_string(), Vec::new()),
            ]),
            Ty::Named(nama, args) => self.enums.get(nama).map(|def| {
                let subst = self.subst_named(&def.type_params, args);
                def.variants
                    .iter()
                    .map(|(n, payload)| {
                        (
                            n.name.clone(),
                            payload.iter().map(|t| subst_ty(t, &subst)).collect(),
                        )
                    })
                    .collect()
            }),
            Ty::Bool => Some(vec![
                ("true".to_string(), Vec::new()),
                ("false".to_string(), Vec::new()),
            ]),
            _ => None,
        };
        match variants {
            Some(variants) => variants.iter().all(|(vname, payload)| {
                let mut new_rows: Vec<Vec<Pattern>> = Vec::new();
                for row in &rows {
                    let (pat, rest) = row.split_first().unwrap();
                    match pat {
                        Pattern::Wildcard(_) | Pattern::Binding(_) => {
                            let mut r: Vec<Pattern> = payload
                                .iter()
                                .map(|_| Pattern::Wildcard(Span::new(1, 1)))
                                .collect();
                            r.extend(rest.iter().cloned());
                            new_rows.push(r);
                        }
                        Pattern::Variant { path, bindings, .. }
                            if path.last().map(|i| &i.name) == Some(vname) =>
                        {
                            let mut r: Vec<Pattern> = bindings.clone();
                            while r.len() < payload.len() {
                                r.push(Pattern::Wildcard(Span::new(1, 1)));
                            }
                            r.extend(rest.iter().cloned());
                            new_rows.push(r);
                        }
                        Pattern::Literal(Literal::Bool(b), _, _) if b.to_string() == *vname => {
                            new_rows.push(rest.to_vec());
                        }
                        _ => {}
                    }
                }
                let mut new_tys = payload.clone();
                new_tys.extend(rest_tys.iter().cloned());
                self.patterns_exhaustive(new_rows, new_tys)
            }),
            None => {
                // Tipe literal tak berhingga: hanya penangkap semua
                // yang menutup kolom ini.
                let new_rows: Vec<Vec<Pattern>> = rows
                    .iter()
                    .filter(|row| {
                        matches!(
                            row.first(),
                            Some(Pattern::Wildcard(_)) | Some(Pattern::Binding(_))
                        )
                    })
                    .map(|row| row[1..].to_vec())
                    .collect();
                self.patterns_exhaustive(new_rows, rest_tys.to_vec())
            }
        }
    }

    fn variant_payload(&mut self, scrut_ty: &Ty, path: &[Ident], span: Span) -> Vec<Ty> {
        if path.len() == 2 && path[0].name == "Option" {
            return match (&path[1].name[..], scrut_ty) {
                ("Some", Ty::Option(e)) => vec![(**e).clone()],
                ("None", Ty::Option(_)) => Vec::new(),
                _ => {
                    self.error(
                        "E0201",
                        format!("Option tidak memiliki varian '{}'", path[1].name),
                        path[1].span,
                    );
                    Vec::new()
                }
            };
        }
        if let Ty::Named(nama, args) = scrut_ty {
            if let Some(def) = self.enums.get(nama).cloned() {
                let variant = &path[path.len() - 1];
                if let Some((_, payload)) =
                    def.variants.iter().find(|(n, _)| n.name == variant.name)
                {
                    let subst = self.subst_named(&def.type_params, args);
                    return payload.iter().map(|t| subst_ty(t, &subst)).collect();
                }
                self.error(
                    "E0201",
                    format!("enum '{}' tidak memiliki varian '{}'", nama, variant.name),
                    variant.span,
                );
                return Vec::new();
            }
        }
        if !scrut_ty.is_error() {
            self.error(
                "E0205",
                format!("pola varian tidak cocok dengan tipe {}", scrut_ty),
                span,
            );
        }
        Vec::new()
    }

    fn root_var<'a>(&self, e: &'a Expr) -> Option<&'a Ident> {
        match e {
            Expr::Var(id) => Some(id),
            Expr::Field { base, .. } => self.root_var(base),
            Expr::Index { base, .. } => self.root_var(base),
            _ => None,
        }
    }

    fn check_mutable_root(&mut self, receiver: &Expr, aksi: &str, span: Span) {
        if let Some(id) = self.root_var(receiver) {
            if let Some(sym) = self.lookup(&id.name) {
                let boleh = match &sym.ty {
                    Ty::Ref(_, mutable) => *mutable,
                    _ => sym.mutable && sym.kind != SymbolKind::Const,
                };
                if !boleh {
                    self.error(
                        "E0206",
                        format!(
                            "{} membutuhkan variabel 'let mut', tetapi '{}' tidak mut",
                            aksi, id.name
                        ),
                        span,
                    );
                }
            }
        }
    }

    fn check_args(
        &mut self,
        args: &[Expr],
        params: &[(Ident, Ty)],
        konteks: &str,
        span: Span,
    ) -> Vec<Ty> {
        self.check_args_move(args, params, konteks, span, true)
    }

    fn check_args_borrow(
        &mut self,
        args: &[Expr],
        params: &[(Ident, Ty)],
        konteks: &str,
        span: Span,
    ) -> Vec<Ty> {
        self.check_args_move(args, params, konteks, span, false)
    }

    fn check_args_move(
        &mut self,
        args: &[Expr],
        params: &[(Ident, Ty)],
        konteks: &str,
        span: Span,
        move_args: bool,
    ) -> Vec<Ty> {
        if args.len() != params.len() {
            self.error(
                "E0208",
                format!(
                    "{} menerima {} argumen, diberikan {}",
                    konteks,
                    params.len(),
                    args.len()
                ),
                span,
            );
        }
        let borrow_lens: Vec<usize> = self.borrows.iter().map(|b| b.len()).collect();
        let mut tys = Vec::new();
        for (i, a) in args.iter().enumerate() {
            let expected = params.get(i).map(|(_, t)| t);
            let t = match expected {
                Some(Ty::Ref(..)) => self.check_expr(a, expected),
                _ if move_args => self.check_expr_move(a, expected),
                _ => self.check_expr(a, expected),
            };
            if let Some((pname, pty)) = params.get(i) {
                if !contains_param(pty) {
                    self.expect_assignable(
                        &t,
                        pty,
                        &format!("argumen '{}' {}", pname.name, konteks),
                        expr_span(a),
                    );
                }
            }
            tys.push(t);
        }
        // Pinjaman yang dibuat untuk argumen panggilan berakhir
        // sesudah panggilan.
        for (scope, len) in self.borrows.iter_mut().zip(borrow_lens.iter()) {
            scope.truncate(*len);
        }
        tys
    }

    fn check_method(&mut self, receiver: &Expr, name: &Ident, args: &[Expr], span: Span) -> Ty {
        let recv_ty = self.check_expr(receiver, None).deref_ty();
        if name.name == "clone" {
            self.check_args(args, &[], "metode 'clone'", span);
            return recv_ty;
        }
        let m = name.name.as_str();
        let i64_ty = Ty::Int(IntSuffix::I64);
        let usize_ty = Ty::Int(IntSuffix::Usize);
        match &recv_ty {
            Ty::Str => match m {
                "len" => {
                    self.check_args(args, &[], "metode 'len'", span);
                    usize_ty
                }
                "is_empty" => {
                    self.check_args(args, &[], "metode 'is_empty'", span);
                    Ty::Bool
                }
                "contains" | "starts_with" => {
                    self.check_args_borrow(
                        args,
                        &[(name.clone(), Ty::Str)],
                        &format!("metode '{}'", m),
                        span,
                    );
                    Ty::Bool
                }
                "push_str" => {
                    self.check_mutable_root(receiver, "push_str", span);
                    self.check_args(args, &[(name.clone(), Ty::Str)], "metode 'push_str'", span);
                    Ty::Str
                }
                _ => {
                    for a in args {
                        self.check_expr(a, None);
                    }
                    self.error(
                        "E0201",
                        format!("String tidak memiliki metode '{}'", m),
                        name.span,
                    );
                    Ty::Error
                }
            },
            Ty::Vec(elem) => {
                let elem = (**elem).clone();
                match m {
                    "push" => {
                        self.check_mutable_root(receiver, "push", span);
                        self.check_args(args, &[(name.clone(), elem)], "metode 'push'", span);
                        Ty::Unit
                    }
                    "pop" => {
                        self.check_mutable_root(receiver, "pop", span);
                        self.check_args(args, &[], "metode 'pop'", span);
                        Ty::Option(Box::new(elem))
                    }
                    "len" => {
                        self.check_args(args, &[], "metode 'len'", span);
                        usize_ty
                    }
                    "is_empty" => {
                        self.check_args(args, &[], "metode 'is_empty'", span);
                        Ty::Bool
                    }
                    "get" => {
                        self.check_args(args, &[(name.clone(), i64_ty)], "metode 'get'", span);
                        Ty::Option(Box::new(elem))
                    }
                    "set" => {
                        self.check_mutable_root(receiver, "set", span);
                        self.check_args(
                            args,
                            &[(name.clone(), i64_ty), (name.clone(), elem)],
                            "metode 'set'",
                            span,
                        );
                        Ty::Unit
                    }
                    "contains" => {
                        if matches!(
                            elem,
                            Ty::Named(..) | Ty::Vec(_) | Ty::Map(..) | Ty::Option(_)
                        ) {
                            self.error(
                                "E0205",
                                format!(
                                    "Vec::contains belum mendukung elemen {}; bandingkan field/isinya",
                                    elem
                                ),
                                span,
                            );
                        }
                        self.check_args_borrow(
                            args,
                            &[(name.clone(), elem)],
                            "metode 'contains'",
                            span,
                        );
                        Ty::Bool
                    }
                    _ => {
                        for a in args {
                            self.check_expr(a, None);
                        }
                        self.error(
                            "E0201",
                            format!("Vec tidak memiliki metode '{}'", m),
                            name.span,
                        );
                        Ty::Error
                    }
                }
            }
            Ty::Map(k, v) => {
                let (k, v) = ((**k).clone(), (**v).clone());
                if matches!(k, Ty::Float(_)) {
                    self.error("E0205", "kunci Map tidak boleh float", span);
                }
                match m {
                    "insert" => {
                        self.check_mutable_root(receiver, "insert", span);
                        self.check_args(
                            args,
                            &[(name.clone(), k), (name.clone(), v)],
                            "metode 'insert'",
                            span,
                        );
                        Ty::Unit
                    }
                    "get" => {
                        self.check_args_borrow(args, &[(name.clone(), k)], "metode 'get'", span);
                        Ty::Option(Box::new(v))
                    }
                    "contains_key" => {
                        self.check_args_borrow(
                            args,
                            &[(name.clone(), k)],
                            "metode 'contains_key'",
                            span,
                        );
                        Ty::Bool
                    }
                    "remove" => {
                        self.check_mutable_root(receiver, "remove", span);
                        self.check_args_borrow(args, &[(name.clone(), k)], "metode 'remove'", span);
                        Ty::Bool
                    }
                    "len" => {
                        self.check_args(args, &[], "metode 'len'", span);
                        usize_ty
                    }
                    "is_empty" => {
                        self.check_args(args, &[], "metode 'is_empty'", span);
                        Ty::Bool
                    }
                    _ => {
                        for a in args {
                            self.check_expr(a, None);
                        }
                        self.error(
                            "E0201",
                            format!("Map tidak memiliki metode '{}'", m),
                            name.span,
                        );
                        Ty::Error
                    }
                }
            }
            Ty::Option(elem) => {
                let elem = (**elem).clone();
                match m {
                    "is_some" | "is_none" => {
                        self.check_args(args, &[], &format!("metode '{}'", m), span);
                        Ty::Bool
                    }
                    "unwrap_or" => {
                        self.mark_move(receiver);
                        self.check_args(
                            args,
                            &[(name.clone(), elem.clone())],
                            "metode 'unwrap_or'",
                            span,
                        );
                        elem
                    }
                    _ => {
                        for a in args {
                            self.check_expr(a, None);
                        }
                        self.error(
                            "E0201",
                            format!("Option tidak memiliki metode '{}'", m),
                            name.span,
                        );
                        Ty::Error
                    }
                }
            }
            Ty::Named(nama, recv_args) => {
                let key = (nama.clone(), m.to_string());
                match self.methods.get(&key).cloned() {
                    Some(msig) => {
                        if !msig.has_self {
                            for a in args {
                                self.check_expr(a, None);
                            }
                            self.error(
                                "E0202",
                                format!(
                                    "'{}::{}' adalah fungsi terkait, panggil lewat nama tipenya",
                                    nama, m
                                ),
                                name.span,
                            );
                            return Ty::Error;
                        }
                        if !msig.pub_ && !self.same_origin(&msig.origin) {
                            self.error(
                                "E0402",
                                format!(
                                    "metode '{}' pada '{}' tidak pub; tidak dapat dipanggil dari berkas lain",
                                    m, nama
                                ),
                                name.span,
                            );
                        }
                        // Substitusi dari argumen generik penerima:
                        // parameter impl dipetakan menurut urutan
                        // argumen tipe penerima.
                        let mut subst: HashMap<String, Ty> = HashMap::new();
                        for (p, a) in msig.type_params.iter().zip(recv_args.iter()) {
                            subst.insert(p.clone(), a.clone());
                        }
                        let params: Vec<(Ident, Ty)> = msig
                            .params
                            .iter()
                            .map(|(n, t)| (n.clone(), subst_ty(t, &subst)))
                            .collect();
                        let arg_tys =
                            self.check_args(args, &params, &format!("metode '{}'", m), span);
                        for ((_, pty), aty) in msig.params.iter().zip(arg_tys.iter()) {
                            infer_subst(pty, aty, &mut subst);
                        }
                        subst_ty(&msig.ret, &subst)
                    }
                    None => {
                        for a in args {
                            self.check_expr(a, None);
                        }
                        self.error(
                            "E0201",
                            format!("tipe '{}' tidak memiliki metode '{}'", nama, m),
                            name.span,
                        );
                        Ty::Error
                    }
                }
            }
            Ty::Error => {
                for a in args {
                    self.check_expr(a, None);
                }
                Ty::Error
            }
            lain => {
                for a in args {
                    self.check_expr(a, None);
                }
                self.error(
                    "E0205",
                    format!("tipe {} tidak memiliki metode '{}'", lain, m),
                    name.span,
                );
                Ty::Error
            }
        }
    }

    fn check_literal(
        &mut self,
        lit: &Literal,
        span: Span,
        expected: Option<&Ty>,
        negatif: bool,
    ) -> Ty {
        match lit {
            Literal::Int { value, suffix } => {
                if let Some(s) = suffix {
                    if !int_literal_fits(*value, negatif, *s) {
                        self.error(
                            "E0211",
                            format!(
                                "literal {}{} berada di luar rentang tipe {}",
                                if negatif { "-" } else { "" },
                                value,
                                s.nama()
                            ),
                            span,
                        );
                    }
                    return Ty::Int(*s);
                }
                // Tanpa akhiran, literal menyesuaikan tipe yang diduga.
                match expected {
                    Some(Ty::Int(s)) => {
                        if !int_literal_fits(*value, negatif, *s) {
                            self.error(
                                "E0211",
                                format!(
                                    "literal {}{} berada di luar rentang tipe {}",
                                    if negatif { "-" } else { "" },
                                    value,
                                    s.nama()
                                ),
                                span,
                            );
                        }
                        Ty::Int(*s)
                    }
                    Some(Ty::Float(f)) => Ty::Float(*f),
                    _ => {
                        // Literal tanpa akhiran: i32 bila muat, selain itu i64.
                        let batas_i32 = if negatif {
                            2_147_483_648
                        } else {
                            2_147_483_647
                        };
                        if *value > batas_i32 {
                            Ty::Int(IntSuffix::I64)
                        } else {
                            Ty::Int(IntSuffix::I32)
                        }
                    }
                }
            }
            Literal::Float { value, suffix } => {
                if !value.is_finite() {
                    self.error("E0211", "literal pecahan berada di luar rentang f64", span);
                }
                match suffix {
                    Some(f) => Ty::Float(*f),
                    None => match expected {
                        Some(Ty::Float(f)) => Ty::Float(*f),
                        _ => Ty::Float(FloatSuffix::F64),
                    },
                }
            }
            Literal::Str { .. } => Ty::Str,
            Literal::Char(_) => Ty::Char,
            Literal::Bool(_) => Ty::Bool,
        }
    }

    fn check_var(&mut self, id: &Ident) -> Ty {
        match self.lookup(&id.name) {
            Some(sym) => {
                if let Some(s) = self.lookup_mut(&id.name) {
                    s.used = true;
                }
                if sym.moved {
                    self.error(
                        "E0501",
                        format!(
                            "variabel '{}' sudah dipindahkan (move) ke pemilik lain dan tidak dapat dipakai lagi; gunakan .clone() bila masih dibutuhkan",
                            id.name
                        ),
                        id.span,
                    );
                }
                if !sym.initialized {
                    self.error(
                        "E0207",
                        format!("variabel '{}' dipakai sebelum diisi nilai", id.name),
                        id.span,
                    );
                }
                sym.ty
            }
            None => {
                if id.name == "null" {
                    return Ty::Ptr(Box::new(Ty::Unit), false);
                }
                if let Some(sig) = self.functions.get(&id.name).cloned() {
                    // Nama fungsi sebagai nilai pointer fungsi (callback).
                    self.used_functions.insert(id.name.clone());
                    return Ty::FnPtr(
                        sig.params.iter().map(|(_, t)| t.clone()).collect(),
                        Box::new(sig.ret),
                    );
                }
                if BUILTIN.contains(&id.name.as_str()) {
                    self.error(
                        "E0202",
                        format!(
                            "'{}' adalah fungsi bawaan dan tidak dapat dipakai sebagai nilai",
                            id.name
                        ),
                        id.span,
                    );
                } else {
                    self.error(
                        "E0201",
                        format!("variabel '{}' tidak terdefinisi", id.name),
                        id.span,
                    );
                }
                Ty::Error
            }
        }
    }

    fn check_binary(
        &mut self,
        op: BinOp,
        lhs: &Expr,
        rhs: &Expr,
        span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        // Untuk aritmetika, tipe yang diduga diteruskan agar literal
        // tanpa akhiran menyesuaikan (mis. `let x: i64 = 1 + 2;`).
        let operand_expected = match op {
            BinOp::Add | BinOp::Sub | BinOp::Mul | BinOp::Div | BinOp::Rem => expected,
            _ => None,
        };
        let lt_raw = self.check_expr(lhs, operand_expected);
        let rt_raw = self.check_expr(rhs, Some(&lt_raw));
        if matches!(op, BinOp::Eq | BinOp::NotEq)
            && matches!(lt_raw, Ty::Ptr(..) | Ty::FnPtr(..))
            && matches!(rt_raw, Ty::Ptr(..) | Ty::FnPtr(..))
        {
            return Ty::Bool;
        }
        let lt = lt_raw.deref_ty();
        let rt = rt_raw.deref_ty();
        if op == BinOp::Add && lt == Ty::Str && rt == Ty::Str {
            self.mark_move(lhs);
            self.mark_move(rhs);
        }
        let simbol = op.simbol();
        let tidak_cocok = |a: &mut Self| {
            a.error(
                "E0205",
                format!(
                    "operator '{}' tidak dapat dipakai pada {} dan {}",
                    simbol, lt, rt
                ),
                span,
            );
            Ty::Error
        };
        match op {
            BinOp::And | BinOp::Or => {
                if (lt == Ty::Bool || lt.is_error()) && (rt == Ty::Bool || rt.is_error()) {
                    Ty::Bool
                } else {
                    tidak_cocok(self)
                }
            }
            BinOp::Eq | BinOp::NotEq => match unify(&lt, &rt) {
                Some(t)
                    if t != Ty::Unit
                        && !matches!(
                            t,
                            Ty::Range(_) | Ty::Named(..) | Ty::Vec(_) | Ty::Map(..) | Ty::Option(_)
                        ) =>
                {
                    Ty::Bool
                }
                _ => tidak_cocok(self),
            },
            BinOp::Lt | BinOp::Gt | BinOp::LtEq | BinOp::GtEq => match unify(&lt, &rt) {
                Some(t)
                    if t.is_numeric()
                        || t == Ty::Char
                        || t == Ty::Str
                        || matches!(t, Ty::Param(_)) =>
                {
                    Ty::Bool
                }
                _ => tidak_cocok(self),
            },
            BinOp::Add => {
                if matches!(lt, Ty::Param(_)) || matches!(rt, Ty::Param(_)) {
                    unify(&lt, &rt).unwrap_or(lt.clone())
                } else if lt.is_numeric() && rt.is_numeric() {
                    unify(&lt, &rt).unwrap_or_else(|| tidak_cocok(self))
                } else if (lt == Ty::Str && (rt == Ty::Str || rt == Ty::Char))
                    || (lt == Ty::Char && rt == Ty::Str)
                {
                    Ty::Str
                } else if lt.is_error() || rt.is_error() {
                    Ty::Error
                } else {
                    tidak_cocok(self)
                }
            }
            BinOp::Sub | BinOp::Mul | BinOp::Div | BinOp::Rem => {
                if matches!(lt, Ty::Param(_)) || matches!(rt, Ty::Param(_)) {
                    unify(&lt, &rt).unwrap_or(lt.clone())
                } else if lt.is_numeric() && rt.is_numeric() {
                    unify(&lt, &rt).unwrap_or_else(|| tidak_cocok(self))
                } else if lt.is_error() || rt.is_error() {
                    Ty::Error
                } else {
                    tidak_cocok(self)
                }
            }
        }
    }

    fn check_unary(&mut self, op: UnOp, operand: &Expr, span: Span, expected: Option<&Ty>) -> Ty {
        match op {
            UnOp::Neg => {
                // `-128` harus muat di i8: periksa literalnya sebagai
                // nilai negatif, bukan 128 positif lalu dinegasikan.
                if let Expr::Literal(lit @ Literal::Int { .. }, lspan) = operand {
                    let t = self.check_literal(lit, *lspan, expected, true);
                    if t.is_int() {
                        return t;
                    }
                }
                let t = self.check_expr(operand, expected).deref_ty();
                if t.is_numeric() || t.is_error() || matches!(t, Ty::Param(_)) {
                    t
                } else {
                    self.error(
                        "E0205",
                        format!("operator '-' tidak dapat dipakai pada {}", t),
                        span,
                    );
                    Ty::Error
                }
            }
            UnOp::Not => {
                let t = self.check_expr(operand, Some(&Ty::Bool)).deref_ty();
                if t == Ty::Bool || t.is_error() {
                    Ty::Bool
                } else {
                    self.error(
                        "E0205",
                        format!("operator '!' hanya untuk bool, ditemukan {}", t),
                        span,
                    );
                    Ty::Error
                }
            }
            UnOp::Ref | UnOp::RefMut => {
                let mutable = op == UnOp::RefMut;
                let t = self.check_expr(operand, None);
                if matches!(t, Ty::Ref(..)) {
                    self.error(
                        "E0502",
                        "tidak dapat meminjam referensi dari referensi",
                        span,
                    );
                    return Ty::Error;
                }
                match self.root_var(operand) {
                    Some(root) => {
                        let root_name = root.name.clone();
                        if let Some(sym) = self.lookup(&root_name) {
                            if mutable && !sym.mutable {
                                self.error(
                                    "E0502",
                                    format!(
                                        "pinjaman &mut membutuhkan variabel 'let mut', tetapi '{}' tidak mut",
                                        root_name
                                    ),
                                    span,
                                );
                            }
                            let (shared, mut_borrow) = self.active_borrows(&root_name);
                            if mutable && (shared || mut_borrow) {
                                self.error(
                                    "E0502",
                                    format!(
                                        "variabel '{}' sudah dipinjam; pinjaman &mut harus eksklusif",
                                        root_name
                                    ),
                                    span,
                                );
                            }
                            if !mutable && mut_borrow {
                                self.error(
                                    "E0502",
                                    format!(
                                        "variabel '{}' sedang dipinjam &mut; tidak dapat dipinjam lagi",
                                        root_name
                                    ),
                                    span,
                                );
                            }
                        }
                        if let Some(scope) = self.borrows.last_mut() {
                            scope.push((root_name, mutable));
                        }
                    }
                    None => {
                        self.error(
                            "E0502",
                            "hanya variabel/field/indeks yang dapat dipinjam dengan &",
                            span,
                        );
                    }
                }
                Ty::Ref(Box::new(t), mutable)
            }
            UnOp::Deref => {
                let t = self.check_expr(operand, None);
                match t {
                    Ty::Ref(inner, _) | Ty::Ptr(inner, _) => *inner,
                    Ty::Error => Ty::Error,
                    lain => {
                        self.error(
                            "E0205",
                            format!("operator '*' hanya untuk referensi, ditemukan {}", lain),
                            span,
                        );
                        Ty::Error
                    }
                }
            }
        }
    }

    fn check_call(
        &mut self,
        callee: &Expr,
        args: &[Expr],
        span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        if let Expr::Path(path, _) = callee {
            return self.check_path_call(path, args, span, expected);
        }
        let Expr::Var(id) = callee else {
            self.check_expr(callee, None);
            for a in args {
                self.check_expr(a, None);
            }
            self.error(
                "E0212",
                "memanggil nilai fungsi belum didukung; panggil fungsi berdasarkan namanya",
                span,
            );
            return Ty::Error;
        };

        if id.name == "print" || id.name == "println" {
            if args.len() != 1 {
                self.error(
                    "E0208",
                    format!(
                        "'{}' menerima tepat 1 argumen, diberikan {}",
                        id.name,
                        args.len()
                    ),
                    span,
                );
            }
            for a in args {
                let t = self.check_expr(a, None).deref_ty();
                if !(t.is_numeric()
                    || t == Ty::Bool
                    || t == Ty::Char
                    || t == Ty::Str
                    || matches!(t, Ty::Param(_))
                    || t.is_error())
                {
                    self.error(
                        "E0205",
                        format!("'{}' tidak dapat mencetak nilai bertipe {}", id.name, t),
                        expr_span(a),
                    );
                }
            }
            return Ty::Unit;
        }

        if BUILTIN.contains(&id.name.as_str()) {
            return self.check_stdlib(&id.name, args, span);
        }

        if let Some(sym) = self.lookup(&id.name) {
            if let Ty::FnPtr(params, ret) = &sym.ty {
                if let Some(s) = self.lookup_mut(&id.name) {
                    s.used = true;
                }
                let param_pairs: Vec<(Ident, Ty)> = params
                    .iter()
                    .enumerate()
                    .map(|(i, t)| {
                        (
                            Ident {
                                name: format!("arg{}", i),
                                span,
                            },
                            t.clone(),
                        )
                    })
                    .collect();
                self.check_args(args, &param_pairs, "pointer fungsi", span);
                return ret.as_ref().clone();
            }
        }
        if let Some(sig) = self.functions.get(&id.name).cloned() {
            self.used_functions.insert(id.name.clone());
            if (!sig.variadic && args.len() != sig.params.len())
                || (sig.variadic && args.len() < sig.params.len())
            {
                self.error(
                    "E0208",
                    format!(
                        "fungsi '{}' menerima {} argumen, diberikan {}",
                        id.name,
                        sig.params.len(),
                        args.len()
                    ),
                    span,
                );
            }
            let mut subst: HashMap<String, Ty> = HashMap::new();
            let borrow_lens: Vec<usize> = self.borrows.iter().map(|b| b.len()).collect();
            for (i, a) in args.iter().enumerate() {
                let expected = sig.params.get(i).map(|(_, t)| t);
                let t = match expected {
                    Some(Ty::Ref(..)) => self.check_expr(a, expected),
                    _ => self.check_expr_move(a, expected),
                };
                if let Some((pname, pty)) = sig.params.get(i) {
                    infer_subst(pty, &t, &mut subst);
                    if !contains_param(pty) {
                        self.expect_assignable(
                            &t,
                            pty,
                            &format!("argumen '{}' fungsi '{}'", pname.name, id.name),
                            expr_span(a),
                        );
                    }
                }
            }
            for (scope, len) in self.borrows.iter_mut().zip(borrow_lens.iter()) {
                scope.truncate(*len);
            }
            return subst_ty(&sig.ret, &subst);
        }

        for a in args {
            self.check_expr(a, None);
        }
        if self.lookup(&id.name).is_some() {
            self.error(
                "E0202",
                format!("'{}' adalah variabel, bukan fungsi", id.name),
                id.span,
            );
        } else {
            self.error(
                "E0202",
                format!("fungsi '{}' tidak terdefinisi", id.name),
                id.span,
            );
        }
        Ty::Error
    }

    fn check_stdlib(&mut self, nama: &str, args: &[Expr], span: Span) -> Ty {
        let i64_ty = Ty::Int(IntSuffix::I64);
        let f64_ty = Ty::Float(FloatSuffix::F64);
        let (params, ret): (Vec<Ty>, Ty) = match nama {
            "args" => (vec![], Ty::Vec(Box::new(Ty::Str))),
            "read_file" => (vec![Ty::Str], Ty::Option(Box::new(Ty::Str))),
            "write_file" | "append_file" => (vec![Ty::Str, Ty::Str], Ty::Bool),
            "file_exists" => (vec![Ty::Str], Ty::Bool),
            "read_line" => (vec![], Ty::Str),
            "exit" => (vec![Ty::Int(IntSuffix::I32)], Ty::Unit),
            "parse_i64" => (vec![Ty::Str], Ty::Option(Box::new(i64_ty.clone()))),
            "parse_f64" => (vec![Ty::Str], Ty::Option(Box::new(f64_ty.clone()))),
            "env_var" => (vec![Ty::Str], Ty::Option(Box::new(Ty::Str))),
            "chars" => (vec![Ty::Str], Ty::Vec(Box::new(Ty::Char))),
            "join" => (vec![Ty::Vec(Box::new(Ty::Str)), Ty::Str], Ty::Str),
            "run_command" | "python_eval" | "js_eval" | "java_eval" | "dotnet_eval"
            | "json_escape" | "trim" | "upper" | "lower" => (vec![Ty::Str], Ty::Str),
            "json_get" => (vec![Ty::Str, Ty::Str], Ty::Str),
            "split" => (vec![Ty::Str, Ty::Str], Ty::Vec(Box::new(Ty::Str))),
            "csv_field" => (vec![Ty::Str, Ty::Int(IntSuffix::I64)], Ty::Str),
            "csv_count" => (vec![Ty::Str], Ty::Int(IntSuffix::I64)),
            "runtime_available" => (vec![Ty::Str], Ty::Bool),
            "thread_spawn" => (
                vec![
                    Ty::FnPtr(
                        vec![Ty::Int(IntSuffix::I64)],
                        Box::new(Ty::Int(IntSuffix::I64)),
                    ),
                    Ty::Int(IntSuffix::I64),
                ],
                Ty::Int(IntSuffix::I64),
            ),
            "thread_join" => (vec![Ty::Int(IntSuffix::I64)], Ty::Int(IntSuffix::I64)),
            "sleep_ms" => (vec![Ty::Int(IntSuffix::I64)], Ty::Unit),
            "time_ms" => (vec![], Ty::Int(IntSuffix::I64)),
            "mutex_lock" | "mutex_unlock" => (vec![], Ty::Unit),
            "panic" => (vec![Ty::Str], Ty::Unit),
            "http_serve" => (
                vec![
                    Ty::Int(IntSuffix::I64),
                    Ty::FnPtr(vec![Ty::Str], Box::new(Ty::Str)),
                ],
                Ty::Unit,
            ),
            "http_response" => (vec![Ty::Int(IntSuffix::I64), Ty::Str, Ty::Str], Ty::Str),
            "sqlite_exec" => (vec![Ty::Str, Ty::Str], Ty::Str),
            "assert" => (vec![Ty::Bool, Ty::Str], Ty::Unit),
            "abs_i64" => (vec![i64_ty.clone()], i64_ty.clone()),
            "min_i64" | "max_i64" => (vec![i64_ty.clone(), i64_ty.clone()], i64_ty.clone()),
            "sqrt_f64" => (vec![f64_ty.clone()], f64_ty.clone()),
            "pow_f64" => (vec![f64_ty.clone(), f64_ty.clone()], f64_ty.clone()),
            "to_string" => {
                if args.len() != 1 {
                    self.error(
                        "E0208",
                        format!(
                            "'to_string' menerima tepat 1 argumen, diberikan {}",
                            args.len()
                        ),
                        span,
                    );
                }
                for a in args {
                    let t = self.check_expr(a, None).deref_ty();
                    if !(t.is_numeric()
                        || t == Ty::Bool
                        || t == Ty::Char
                        || t == Ty::Str
                        || matches!(t, Ty::Param(_))
                        || t.is_error())
                    {
                        self.error(
                            "E0205",
                            format!("'to_string' tidak dapat dipakai pada {}", t),
                            expr_span(a),
                        );
                    }
                }
                return Ty::Str;
            }
            _ => return Ty::Error,
        };
        let param_pairs: Vec<(Ident, Ty)> = params
            .iter()
            .enumerate()
            .map(|(i, t)| {
                (
                    Ident {
                        name: format!("arg{}", i),
                        span,
                    },
                    t.clone(),
                )
            })
            .collect();
        // Argumen String stdlib dipinjam, tidak dipindahkan.
        self.check_args_borrow(args, &param_pairs, &format!("fungsi '{}'", nama), span);
        ret
    }

    fn check_path_call(
        &mut self,
        path: &[Ident],
        args: &[Expr],
        span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        let nama_path = path
            .iter()
            .map(|i| i.name.clone())
            .collect::<Vec<_>>()
            .join("::");
        // Konstruktor koleksi/Option bawaan.
        if path.len() == 2 && path[1].name == "new" {
            match path[0].name.as_str() {
                "Vec" => {
                    self.check_args(args, &[], "Vec::new", span);
                    return match expected {
                        Some(Ty::Vec(e)) => Ty::Vec(e.clone()),
                        _ => {
                            self.error(
                                "E0213",
                                "tipe elemen Vec::new tidak dapat disimpulkan; beri anotasi Vec<T>",
                                span,
                            );
                            Ty::Vec(Box::new(Ty::Error))
                        }
                    };
                }
                "Map" => {
                    self.check_args(args, &[], "Map::new", span);
                    return match expected {
                        Some(Ty::Map(k, v)) => Ty::Map(k.clone(), v.clone()),
                        _ => {
                            self.error(
                                "E0213",
                                "tipe Map::new tidak dapat disimpulkan; beri anotasi Map<K, V>",
                                span,
                            );
                            Ty::Map(Box::new(Ty::Error), Box::new(Ty::Error))
                        }
                    };
                }
                _ => {}
            }
        }
        if path.len() == 2 && path[0].name == "Option" && path[1].name == "Some" {
            if args.len() != 1 {
                self.error(
                    "E0208",
                    format!("Option::Some menerima 1 argumen, diberikan {}", args.len()),
                    span,
                );
            }
            let t = args
                .first()
                .map(|a| self.check_expr(a, None))
                .unwrap_or(Ty::Error);
            return Ty::Option(Box::new(t));
        }
        // Konstruksi varian enum.
        if path.len() >= 2 {
            let enum_name = path[..path.len() - 1]
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::");
            let variant = &path[path.len() - 1];
            if let Some(def) = self.enums.get(&enum_name).cloned() {
                if let Some((_, payload)) =
                    def.variants.iter().find(|(n, _)| n.name == variant.name)
                {
                    let params: Vec<(Ident, Ty)> = payload
                        .iter()
                        .enumerate()
                        .map(|(i, t)| {
                            (
                                Ident {
                                    name: format!("nilai{}", i),
                                    span,
                                },
                                t.clone(),
                            )
                        })
                        .collect();
                    let arg_tys =
                        self.check_args(args, &params, &format!("varian '{}'", nama_path), span);
                    let mut subst: HashMap<String, Ty> = HashMap::new();
                    for (pty, aty) in payload.iter().zip(arg_tys.iter()) {
                        infer_subst(pty, aty, &mut subst);
                    }
                    let final_args: Vec<Ty> = def
                        .type_params
                        .iter()
                        .map(|p| {
                            subst
                                .get(p)
                                .cloned()
                                .unwrap_or_else(|| Ty::Param(p.clone()))
                        })
                        .collect();
                    return Ty::Named(enum_name, final_args);
                }
                self.error(
                    "E0201",
                    format!(
                        "enum '{}' tidak memiliki varian '{}'",
                        enum_name, variant.name
                    ),
                    variant.span,
                );
                for a in args {
                    self.check_expr(a, None);
                }
                return Ty::Error;
            }
            // Fungsi terkait impl: Tipe::nama(args)
            let key = (enum_name.clone(), variant.name.clone());
            if let Some(msig) = self.methods.get(&key).cloned() {
                if msig.has_self {
                    self.error(
                        "E0202",
                        format!(
                            "'{}' adalah metode; panggil lewat nilai, mis. nilai.{}()",
                            nama_path, variant.name
                        ),
                        span,
                    );
                    for a in args {
                        self.check_expr(a, None);
                    }
                    return Ty::Error;
                }
                if !msig.pub_ && !self.same_origin(&msig.origin) {
                    self.error(
                        "E0402",
                        format!(
                            "fungsi terkait '{}' tidak pub; tidak dapat dipanggil dari berkas lain",
                            nama_path
                        ),
                        span,
                    );
                }
                let arg_tys = self.check_args(
                    args,
                    &msig.params,
                    &format!("fungsi terkait '{}'", nama_path),
                    span,
                );
                let mut subst: HashMap<String, Ty> = HashMap::new();
                for ((_, pty), aty) in msig.params.iter().zip(arg_tys.iter()) {
                    infer_subst(pty, aty, &mut subst);
                }
                // Argumen generik tipe dari nilai kembalian bila ada.
                return subst_ty(&msig.ret, &subst);
            }
        }
        for a in args {
            self.check_expr(a, None);
        }
        self.error(
            "E0202",
            format!("fungsi '{}' tidak terdefinisi", nama_path),
            span,
        );
        Ty::Error
    }

    fn check_assign(&mut self, target: &Expr, value: &Expr, span: Span) -> Ty {
        match target {
            Expr::Unary {
                op: UnOp::Deref,
                operand,
                ..
            } => {
                let t = self.check_expr(operand, None);
                match t {
                    Ty::Ref(inner, mutable) | Ty::Ptr(inner, mutable) => {
                        if !mutable {
                            self.error(
                                "E0502",
                                "tidak dapat menulis lewat referensi & (gunakan &mut)",
                                span,
                            );
                        }
                        let vt = self.check_expr_move(value, Some(&inner));
                        self.expect_assignable(
                            &vt,
                            &inner,
                            "penugasan dereferensi",
                            expr_span(value),
                        );
                        return vt;
                    }
                    _ => {
                        self.error(
                            "E0205",
                            "penugasan '*' hanya untuk referensi &mut atau *mut",
                            span,
                        );
                        return self.check_expr(value, None);
                    }
                }
            }
            Expr::Field { base, name, .. } => {
                let base_ty = self.check_expr(base, None).deref_ty();
                let field_ty = self.field_type(&base_ty, name);
                self.check_mutable_root(base, "penugasan field", span);
                let t = self.check_expr_move(value, Some(&field_ty));
                self.expect_assignable(
                    &t,
                    &field_ty,
                    &format!("penugasan field '{}'", name.name),
                    expr_span(value),
                );
                return t;
            }
            Expr::Index { base, index, .. } => {
                let base_ty = self.check_expr(base, None).deref_ty();
                self.check_expr(index, Some(&Ty::Int(IntSuffix::I64)));
                self.check_mutable_root(base, "penugasan indeks", span);
                let elem = match &base_ty {
                    Ty::Vec(e) => (**e).clone(),
                    Ty::Error => Ty::Error,
                    lain => {
                        self.error(
                            "E0205",
                            format!("tipe {} tidak dapat ditugaskan lewat indeks", lain),
                            span,
                        );
                        Ty::Error
                    }
                };
                let t = self.check_expr_move(value, Some(&elem));
                self.expect_assignable(&t, &elem, "penugasan indeks", expr_span(value));
                return t;
            }
            _ => {}
        }
        let Expr::Var(id) = target else {
            let t = self.check_expr(value, None);
            self.error(
                "E0212",
                "target penugasan harus berupa variabel, field, atau indeks",
                span,
            );
            return t;
        };
        let Some(sym) = self.lookup(&id.name) else {
            let t = self.check_expr(value, None);
            if self.functions.contains_key(&id.name) {
                self.error(
                    "E0206",
                    format!("tidak dapat menugaskan nilai ke fungsi '{}'", id.name),
                    id.span,
                );
            } else {
                self.error(
                    "E0201",
                    format!("variabel '{}' tidak terdefinisi", id.name),
                    id.span,
                );
            }
            return t;
        };
        let (shared, mut_borrow) = self.active_borrows(&id.name);
        if shared || mut_borrow {
            self.error(
                "E0502",
                format!("variabel '{}' tidak dapat diubah selagi dipinjam", id.name),
                id.span,
            );
        }
        let t = if matches!(sym.ty, Ty::Ref(..)) {
            self.check_expr(value, Some(&sym.ty))
        } else {
            self.check_expr_move(value, Some(&sym.ty))
        };
        self.expect_assignable(
            &t,
            &sym.ty,
            &format!("penugasan ke '{}'", id.name),
            expr_span(value),
        );
        // Pengisian pertama variabel yang belum terisi selalu boleh;
        // sesudah itu hanya `let mut` yang boleh diubah.
        if sym.kind == SymbolKind::Const || (!sym.mutable && sym.initialized && !sym.moved) {
            let alasan = match sym.kind {
                SymbolKind::Const => format!("konstanta '{}' tidak dapat diubah", id.name),
                SymbolKind::Param => format!("parameter '{}' tidak dapat diubah", id.name),
                SymbolKind::LoopVar => format!("variabel perulangan '{}' tidak dapat diubah", id.name),
                SymbolKind::Var => format!(
                    "variabel '{}' tidak dapat diubah karena dideklarasikan tanpa 'mut' (tulis 'let mut {}')",
                    id.name, id.name
                ),
            };
            self.error("E0206", alasan, id.span);
        }
        if let Some(s) = self.lookup_mut(&id.name) {
            s.initialized = true;
            s.moved = false;
        }
        t
    }

    fn check_if(
        &mut self,
        cond: &Expr,
        then: &Block,
        else_: Option<&Expr>,
        _span: Span,
        expected: Option<&Ty>,
    ) -> Ty {
        let t = self.check_expr(cond, Some(&Ty::Bool));
        self.expect_assignable(&t, &Ty::Bool, "kondisi 'if'", expr_span(cond));

        let sebelum = self.snapshot_init();
        let then_ty = self.check_block(then, expected);
        let then_returns = block_definitely_returns(then);
        let state_then = self.snapshot_init();
        self.restore_init(&sebelum);

        match else_ {
            Some(else_expr) => {
                let else_expected = expected.or(if then_ty == Ty::Unit {
                    None
                } else {
                    Some(&then_ty)
                });
                let else_ty = self.check_expr(else_expr, else_expected);
                let else_returns = expr_definitely_returns(else_expr);
                let state_else = self.snapshot_init();
                if then_returns && !else_returns {
                    self.restore_init(&state_else);
                } else if else_returns && !then_returns {
                    self.restore_init(&state_then);
                } else {
                    self.merge_init(&state_then, &state_else);
                }
                match unify(&then_ty, &else_ty) {
                    Some(t) => t,
                    None => {
                        self.error(
                            "E0205",
                            format!(
                                "cabang 'if' bertipe {} tetapi cabang 'else' bertipe {}",
                                then_ty, else_ty
                            ),
                            expr_span(else_expr),
                        );
                        Ty::Error
                    }
                }
            }
            None => {
                // Cabang then mungkin tidak berjalan: pengisian di
                // dalamnya tidak menjamin variabel terisi sesudahnya.
                self.restore_init(&sebelum);
                Ty::Unit
            }
        }
    }
}

fn expr_span(e: &Expr) -> Span {
    match e {
        Expr::Literal(_, s) => *s,
        Expr::Var(id) => id.span,
        Expr::Binary { span, .. }
        | Expr::Unary { span, .. }
        | Expr::Call { span, .. }
        | Expr::Index { span, .. }
        | Expr::Assign { span, .. }
        | Expr::Range { span, .. }
        | Expr::StructLit { span, .. }
        | Expr::Match { span, .. }
        | Expr::If { span, .. } => *span,
        Expr::Path(_, s) => *s,
        Expr::ArrayLit(_, s) => *s,
        Expr::Method { name, .. } => name.span,
        Expr::Field { name, .. } => name.span,
        Expr::Block(b, s) => {
            let _ = b;
            *s
        }
        Expr::Closure { span, .. } => *span,
        Expr::Await(_, s) => *s,
        Expr::Error(s) => *s,
    }
}

fn block_definitely_returns(block: &Block) -> bool {
    block.stmts.iter().any(stmt_definitely_returns)
}

fn stmt_definitely_returns(stmt: &Stmt) -> bool {
    match stmt {
        Stmt::Return { .. } => true,
        Stmt::Expr { expr, .. } => expr_definitely_returns(expr),
        // Perulangan tanpa jalan keluar selain `return` di badannya
        // pasti mengembalikan nilai bila badannya pasti return dan
        // tidak ada `break` yang menargetkan perulangan ini.
        Stmt::Loop { body, .. } => block_definitely_returns(body) && !block_has_own_break(body),
        Stmt::While { cond, body, .. } => {
            matches!(cond, Expr::Literal(Literal::Bool(true), _))
                && block_definitely_returns(body)
                && !block_has_own_break(body)
        }
        _ => false,
    }
}

/// Apakah blok mengandung `break` yang menargetkan perulangan
/// terluar blok ini (break di perulangan bersarang tidak dihitung)?
fn block_has_own_break(block: &Block) -> bool {
    block.stmts.iter().any(stmt_has_own_break)
}

fn stmt_has_own_break(stmt: &Stmt) -> bool {
    match stmt {
        Stmt::Break { .. } => true,
        Stmt::Expr { expr, .. } => expr_has_own_break(expr),
        // Perulangan bersarang menelan break-nya sendiri.
        _ => false,
    }
}

fn expr_has_own_break(e: &Expr) -> bool {
    match e {
        Expr::If { then, else_, .. } => {
            block_has_own_break(then) || else_.as_deref().map(expr_has_own_break).unwrap_or(false)
        }
        Expr::Block(block, _) => block_has_own_break(block),
        Expr::Match { arms, .. } => arms.iter().any(|a| expr_has_own_break(&a.body)),
        _ => false,
    }
}

fn expr_definitely_returns(e: &Expr) -> bool {
    match e {
        Expr::If {
            then,
            else_: Some(else_),
            ..
        } => block_definitely_returns(then) && expr_definitely_returns(else_),
        Expr::Block(block, _) => block_definitely_returns(block),
        Expr::Match { arms, .. } => {
            !arms.is_empty() && arms.iter().all(|a| expr_definitely_returns(&a.body))
        }
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::parse_source;

    fn periksa(sumber: &str) -> Diagnostics {
        let (items, diags) = parse_source(sumber);
        assert!(
            !diags.has_errors(),
            "sumber tes harus valid sintaks: {:?}",
            diags.items()
        );
        check(&items)
    }

    fn bersih(sumber: &str) {
        let d = periksa(sumber);
        assert!(!d.has_errors(), "diduga bersih, ditemukan: {:?}", d.items());
    }

    fn kode(sumber: &str, code: &str) {
        let d = periksa(sumber);
        assert!(
            d.has_code(code),
            "diduga {}, ditemukan: {:?}",
            code,
            d.items()
        );
    }

    #[test]
    fn program_valid_lolos() {
        bersih("fn main() { let nama: String = \"DZECK\"; let usia: i32 = 22; print(nama); if usia >= 18 { print(\"Dewasa\"); } }");
    }

    #[test]
    fn variabel_tidak_terdefinisi() {
        kode("fn main() { print(x); }", "E0201");
    }

    #[test]
    fn deklarasi_ganda_satu_lingkup() {
        kode(
            "fn main() { let x: i32 = 1; let x: i32 = 2; print(x); }",
            "E0203",
        );
    }

    #[test]
    fn bayangan_di_lingkup_dalam_boleh() {
        bersih("fn main() { let x: i32 = 1; if true { let x: i32 = 2; print(x); } print(x); }");
    }

    #[test]
    fn tipe_tidak_dikenal() {
        kode("fn main() { let x: Foo = 1; print(x); }", "E0204");
    }

    #[test]
    fn tipe_inisialisasi_tidak_cocok() {
        kode("fn main() { let x: String = 22; print(x); }", "E0205");
    }

    #[test]
    fn inferensi_tipe_let() {
        bersih("fn main() { let x = 40 + 2; let s = \"halo\"; print(x); print(s); }");
    }

    #[test]
    fn let_tanpa_tipe_dan_nilai() {
        kode("fn main() { let x; print(1); }", "E0213");
    }

    #[test]
    fn penugasan_ke_immutable_ditolak() {
        kode(
            "fn main() { let i: i32 = 0; i = i + 1; print(i); }",
            "E0206",
        );
    }

    #[test]
    fn penugasan_ke_mut_boleh() {
        bersih("fn main() { let mut i: i32 = 0; i = i + 1; print(i); }");
    }

    #[test]
    fn pengisian_pertama_tanpa_mut_boleh() {
        bersih("fn main() { let x: i32; x = 42; print(x); }");
    }

    #[test]
    fn pakai_sebelum_diisi() {
        kode("fn main() { let x: i32; print(x); }", "E0207");
    }

    #[test]
    fn pengisian_kedua_tanpa_mut_ditolak() {
        kode("fn main() { let x: i32; x = 1; x = 2; print(x); }", "E0206");
    }

    #[test]
    fn pengisian_di_kedua_cabang_terjamin() {
        bersih("fn main() { let x: i32; if true { x = 1; } else { x = 2; } print(x); }");
    }

    #[test]
    fn pengisian_di_satu_cabang_tidak_terjamin() {
        kode(
            "fn main() { let x: i32; if true { x = 1; } print(x); }",
            "E0207",
        );
    }

    #[test]
    fn pengisian_di_while_tidak_terjamin() {
        kode("fn main() { let x: i32; let mut i: i32 = 0; while i < 1 { x = 1; i = i + 1; } print(x); }", "E0207");
    }

    #[test]
    fn fungsi_tidak_terdefinisi() {
        kode("fn main() { halo(); }", "E0202");
    }

    #[test]
    fn jumlah_argumen_salah() {
        kode(
            "fn tambah(a: i32, b: i32) -> i32 { return a + b; } fn main() { print(tambah(1)); }",
            "E0208",
        );
    }

    #[test]
    fn tipe_argumen_salah() {
        kode("fn tambah(a: i32, b: i32) -> i32 { return a + b; } fn main() { print(tambah(1, \"x\")); }", "E0205");
    }

    #[test]
    fn return_tipe_salah() {
        kode(
            "fn f() -> i32 { return \"x\"; } fn main() { print(f()); }",
            "E0210",
        );
    }

    #[test]
    fn fungsi_tidak_mengembalikan_nilai() {
        kode(
            "fn f() -> i32 { let x: i32 = 1; print(x); } fn main() { print(f()); }",
            "E0210",
        );
    }

    #[test]
    fn ekspresi_ekor_sebagai_nilai_kembali() {
        bersih("fn f() -> i32 { 40 + 2 } fn main() { print(f()); }");
    }

    #[test]
    fn nilai_ekor_di_fungsi_unit_ditolak() {
        kode("fn main() { 42 }", "E0210");
    }

    #[test]
    fn loop_dan_while_true_yang_return() {
        bersih("fn f() -> i32 { loop { return 1; } } fn main() { print(f()); }");
        bersih("fn f() -> i32 { while true { return 1; } } fn main() { print(f()); }");
        kode(
            "fn f(c: bool) -> i32 { loop { if c { break; } return 1; } } fn main() { print(f(true)); }",
            "E0210",
        );
    }

    #[test]
    fn extern_c_valid() {
        bersih(
            "extern \"C\" { fn abs(x: i32) -> i32; fn puts(s: String) -> i32; } fn main() { print(abs(-3)); }",
        );
    }

    #[test]
    fn extern_abi_salah_ditolak() {
        kode(
            "extern \"Rust\" { fn f(x: i32) -> i32; } fn main() { print(f(1)); }",
            "E0216",
        );
    }

    #[test]
    fn extern_tipe_vec_ditolak() {
        kode(
            "extern \"C\" { fn f(x: Vec<i32>) -> i32; } fn main() { print(f([1])); }",
            "E0216",
        );
    }

    #[test]
    fn extern_main_ditolak() {
        kode("extern \"C\" { fn main(); }", "E0214");
    }

    #[test]
    fn main_hilang() {
        kode("fn f() { print(1); }", "E0214");
    }

    #[test]
    fn main_dengan_parameter_ditolak() {
        kode("fn main(x: i32) { print(x); }", "E0214");
    }

    #[test]
    fn break_di_luar_perulangan() {
        kode("fn main() { break; }", "E0209");
    }

    #[test]
    fn kondisi_harus_bool() {
        kode("fn main() { if 1 { print(1); } }", "E0205");
    }

    #[test]
    fn string_tambah_angka_ditolak() {
        kode(
            "fn main() { let s: String = \"usia \" + 22; print(s); }",
            "E0205",
        );
    }

    #[test]
    fn pelebaran_i32_ke_i64() {
        bersih(
            "fn main() { let a: i32 = 10; let b: i64 = 1_000_000; let c: i64 = a + b; print(c); }",
        );
    }

    #[test]
    fn penyempitan_i64_ke_i32_ditolak() {
        kode(
            "fn main() { let b: i64 = 10; let a: i32 = b; print(a); }",
            "E0205",
        );
    }

    #[test]
    fn literal_di_luar_rentang() {
        kode("fn main() { let x: u8 = 300; print(x); }", "E0211");
    }

    #[test]
    fn literal_negatif_batas_i8() {
        bersih("fn main() { let x: i8 = -128; print(x); }");
        kode("fn main() { let x: i8 = -129; print(x); }", "E0211");
    }

    #[test]
    fn print_builtin() {
        bersih("fn main() { print(42); println(\"halo\"); print(true); print('x'); print(3.14); }");
        kode("fn main() { print(); }", "E0208");
        kode(
            "fn print(x: i32) { print(x); } fn main() { print(1); }",
            "E0203",
        );
    }

    #[test]
    fn konstanta_tidak_dapat_diubah() {
        kode("fn main() { const V: i32 = 1; V = 2; print(V); }", "E0206");
    }

    #[test]
    fn konstanta_harus_ekspresi_konstanta() {
        kode(
            "fn main() { let x: i32 = 1; const V: i32 = x + 1; print(V); }",
            "E0215",
        );
        bersih("fn main() { const A: i32 = 1; const B: i32 = A + 2; print(B); }");
    }

    #[test]
    fn for_rentang() {
        bersih("fn main() { for i in 0..10 { print(i); } for j in 0..=3 { print(j); } }");
        kode("fn main() { for i in 10 { print(i); } }", "E0212");
        kode(
            "fn main() { for i in 0..10 { i = i + 1; print(i); } }",
            "E0206",
        );
    }

    #[test]
    fn metode_string_dan_tidak_dikenal() {
        bersih(
            "fn main() { let s: String = \"halo\"; print(s.len()); print(s.contains(\"al\")); }",
        );
        kode(
            "fn main() { let s: String = \"x\"; print(s.panjang()); }",
            "E0201",
        );
    }

    #[test]
    fn struct_dan_metode() {
        bersih(
            "struct Titik { x: i32, y: i32 } impl Titik { fn jarak2(self) -> i32 { return self.x * self.x + self.y * self.y; } } fn main() { let mut t: Titik = Titik { x: 3, y: 4 }; t.x = 6; print(t.jarak2()); }",
        );
        kode(
            "struct Titik { x: i32, y: i32 } fn main() { let t: Titik = Titik { x: 3 }; print(t.x); }",
            "E0205",
        );
        kode(
            "struct Titik { x: i32 } fn main() { let t: Titik = Titik { x: 3 }; print(t.z); }",
            "E0201",
        );
    }

    #[test]
    fn enum_dan_match_lengkap() {
        bersih(
            "enum Bentuk { Lingkaran(f64), Kosong } fn main() { let b: Bentuk = Bentuk::Lingkaran(2.0); print(match b { Bentuk::Lingkaran(r) => r, Bentuk::Kosong => 0.0 }); }",
        );
        kode(
            "enum Bentuk { Lingkaran(f64), Kosong } fn main() { let b: Bentuk = Bentuk::Kosong; print(match b { Bentuk::Kosong => 0.0 }); }",
            "E0217",
        );
    }

    #[test]
    fn koleksi_vec_map_option() {
        bersih(
            "fn main() { let mut v: Vec<i32> = [1, 2, 3]; v.push(4); print(v[0]); print(v.len()); let mut m: Map<String, i32> = Map::new(); m.insert(\"a\", 1); print(m.get(\"a\").unwrap_or(0)); for x in v { print(x); } }",
        );
        kode(
            "fn main() { let v: Vec<i32> = [1, 2]; v.push(3); print(v.len()); }",
            "E0206",
        );
    }

    #[test]
    fn generik_struct_dan_fungsi() {
        bersih(
            "struct Kotak<T> { isi: T } fn identitas<T>(x: T) -> T { return x; } fn main() { let k: Kotak<i32> = Kotak { isi: 42 }; print(identitas(k.isi)); print(identitas(\"halo\")); }",
        );
    }

    #[test]
    fn if_ekspresi_cabang_tidak_cocok() {
        kode(
            "fn main() { let x: i32 = if true { 1 } else { \"x\" }; print(x); }",
            "E0205",
        );
    }

    #[test]
    fn logika_harus_bool() {
        kode("fn main() { let b: bool = 1 && true; print(b); }", "E0205");
    }

    #[test]
    fn variabel_tidak_dipakai_peringatan() {
        let d = periksa("fn main() { let x: i32 = 1; print(2); }");
        assert!(!d.has_errors());
        assert!(d.has_code("W0201"));
    }

    #[test]
    fn fungsi_tidak_dipakai_peringatan() {
        let d = periksa("fn f() { print(1); } fn main() { print(2); }");
        assert!(!d.has_errors());
        assert!(d.has_code("W0202"));
    }

    #[test]
    fn penugasan_berantai_mut() {
        bersih(
            "fn main() { let mut a: i32 = 0; let mut b: i32 = 0; a = b = 5; print(a); print(b); }",
        );
    }

    #[test]
    fn parameter_tidak_dapat_diubah() {
        kode(
            "fn f(x: i32) { x = x + 1; print(x); } fn main() { f(1); }",
            "E0206",
        );
    }

    #[test]
    fn fungsi_ganda_ditolak() {
        kode(
            "fn f() { print(1); } fn f() { print(2); } fn main() { f(); }",
            "E0203",
        );
    }
}
