//! AST (Abstract Syntax Tree) DZECK.
//!
//! AST adalah representasi struktur program hasil tahap parser.
//! Struktur fase 1 mencakup: item fungsi, pernyataan (let, const,
//! while, loop, for, break, continue, return, ekspresi), dan
//! ekspresi (literal, variabel, operator, pemanggilan, metode, field,
//! indeks, penugasan, rentang, if-ekspresi, blok-ekspresi).
//!
//! Keputusan desain penting:
//!
//! - `if` adalah **ekspresi** (bisa jadi nilai, mis. pengisi `let`),
//!   mengikuti filosofi Rust; `while`/`loop`/`for` adalah pernyataan.
//! - Blok boleh berisi satu **ekspresi ekor** tanpa `;` (baris terakhir
//!   blok); semantik nilainya dianalisis pada fase semantic.
//! - `Expr::Error` adalah simpul pemulihan agar parser tetap
//!   menghasilkan AST sebisa mungkin setelah kesalahan sintaks.
//! - Semua simpul menyimpan `Span` posisi token pertamanya.

use std::fmt;

use crate::token::{FloatSuffix, IntSuffix, Span};

/// Pengidentifikasi beserta posisinya.
#[derive(Debug, Clone, PartialEq)]
pub struct Ident {
    pub name: String,
    pub span: Span,
}

impl fmt::Display for Ident {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}", self.name)
    }
}

/// Satu item tingkat atas program.
#[derive(Debug, Clone, PartialEq)]
pub struct Item {
    pub kind: ItemKind,
    pub span: Span,
    /// (berkas, sumber) asal item bila dari modul lain.
    pub origin: Option<(String, String)>,
}

#[derive(Debug, Clone, PartialEq)]
pub enum ItemKind {
    Fn {
        pub_: bool,
        name: Ident,
        type_params: Vec<Ident>,
        params: Vec<Param>,
        ret: Option<Type>,
        body: Block,
    },
    /// Blok FFI: `extern "C" { fn puts(s: String) -> i32; }`.
    Extern { abi: String, fns: Vec<ExternFn> },
    /// `struct Titik { x: i32, y: i32 }` (Fase 4).
    Struct {
        pub_: bool,
        name: Ident,
        type_params: Vec<Ident>,
        fields: Vec<StructField>,
    },
    /// `enum Bentuk { Lingkaran(f64), Kosong }` (Fase 4).
    Enum {
        pub_: bool,
        name: Ident,
        type_params: Vec<Ident>,
        variants: Vec<EnumVariant>,
    },
    /// `impl Titik { fn jarak2(self) -> i32 { ... } }` (Fase 4).
    Impl {
        type_params: Vec<Ident>,
        target: Type,
        methods: Vec<Method>,
    },
    /// `mod matematika;` — modul berkas lain (Fase 4).
    Mod { pub_: bool, name: Ident },
    /// `use matematika::tambah;` (Fase 4).
    Use { path: Vec<Ident> },
}

/// Deklarasi satu fungsi asing di dalam blok `extern`.
#[derive(Debug, Clone, PartialEq)]
pub struct ExternFn {
    pub name: Ident,
    pub params: Vec<Param>,
    pub ret: Option<Type>,
    pub variadic: bool,
    pub span: Span,
}

#[derive(Debug, Clone, PartialEq)]
pub struct StructField {
    pub pub_: bool,
    pub name: Ident,
    pub ty: Type,
    pub span: Span,
}

#[derive(Debug, Clone, PartialEq)]
pub struct EnumVariant {
    pub name: Ident,
    pub fields: Vec<Type>,
    pub span: Span,
}

/// Metode di dalam blok `impl`. Parameter pertama dapat berupa
/// `self` (ditandai `is_self` pada Param).
#[derive(Debug, Clone, PartialEq)]
pub struct Method {
    pub pub_: bool,
    pub name: Ident,
    pub type_params: Vec<Ident>,
    pub params: Vec<Param>,
    pub ret: Option<Type>,
    pub body: Block,
    pub span: Span,
}

/// Parameter fungsi: `nama: Tipe`, atau `self` pada metode.
#[derive(Debug, Clone, PartialEq)]
pub struct Param {
    pub name: Ident,
    pub ty: Type,
    pub is_self: bool,
    pub span: Span,
}

/// Tipe bernama, dapat berjalur modul (`matematika::Titik`) dan
/// berargumen generik (`Vec<i32>`, `Map<String, i32>`).
#[derive(Debug, Clone, PartialEq)]
pub struct Type {
    pub kind: TypeKind,
    pub span: Span,
}

#[derive(Debug, Clone, PartialEq)]
pub enum TypeKind {
    Named {
        path: Vec<Ident>,
        args: Vec<Type>,
    },
    /// Referensi pinjam `&T` / `&mut T` (Fase 5).
    Ref {
        mutable: bool,
        inner: Box<Type>,
    },
    /// Pointer mentah `*mut T` / `*const T` (Fase 7 FFI).
    Ptr {
        mutable: bool,
        inner: Box<Type>,
    },
    /// Tipe pointer fungsi `fn(A, B) -> C` (Fase 7 callback).
    FnPtr {
        params: Vec<Type>,
        ret: Option<Box<Type>>,
    },
}

impl Type {
    /// Nama terakhir jalur tipe, mis. `Titik` pada `matematika::Titik`.
    pub fn name(&self) -> &str {
        match &self.kind {
            TypeKind::Named { path, .. } => path.last().map(|i| i.name.as_str()).unwrap_or(""),
            TypeKind::Ref { inner, .. } | TypeKind::Ptr { inner, .. } => inner.name(),
            TypeKind::FnPtr { .. } => "fn",
        }
    }

    pub fn path_string(&self) -> String {
        match &self.kind {
            TypeKind::Named { path, .. } => path
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::"),
            TypeKind::Ref { inner, .. } | TypeKind::Ptr { inner, .. } => inner.path_string(),
            TypeKind::FnPtr { .. } => "fn".to_string(),
        }
    }

    pub fn args(&self) -> &[Type] {
        match &self.kind {
            TypeKind::Named { args, .. } => args,
            TypeKind::Ref { .. } | TypeKind::Ptr { .. } | TypeKind::FnPtr { .. } => &[],
        }
    }
}

impl fmt::Display for Type {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let (path, args) = match &self.kind {
            TypeKind::Named { path, args } => (path, args),
            TypeKind::Ref { mutable, inner } => {
                return write!(f, "&{}{}", if *mutable { "mut " } else { "" }, inner);
            }
            TypeKind::Ptr { mutable, inner } => {
                return write!(f, "*{} {}", if *mutable { "mut" } else { "const" }, inner);
            }
            TypeKind::FnPtr { params, ret } => {
                let ps = params
                    .iter()
                    .map(|p| p.to_string())
                    .collect::<Vec<_>>()
                    .join(", ");
                return match ret {
                    Some(r) => write!(f, "fn({}) -> {}", ps, r),
                    None => write!(f, "fn({})", ps),
                };
            }
        };
        let nama = path
            .iter()
            .map(|i| i.name.clone())
            .collect::<Vec<_>>()
            .join("::");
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
}

/// Blok pernyataan: `{ ... }`.
#[derive(Debug, Clone, PartialEq)]
pub struct Block {
    pub stmts: Vec<Stmt>,
    pub span: Span,
}

impl Block {
    pub fn kosong(span: Span) -> Self {
        Block {
            stmts: Vec::new(),
            span,
        }
    }
}

/// Kemutakan pengikatan `let`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Mutability {
    Immutable,
    Mutable,
}

/// Pernyataan.
#[derive(Debug, Clone, PartialEq)]
pub enum Stmt {
    /// `let [mut] nama [: Tipe] [= ekspr];`
    Let {
        mutability: Mutability,
        name: Ident,
        ty: Option<Type>,
        init: Option<Expr>,
        span: Span,
    },
    /// `const NAMA: Tipe = ekspr;` (tipe wajib).
    Const {
        name: Ident,
        ty: Type,
        init: Expr,
        span: Span,
    },
    /// Pernyataan ekspresi; `;` boleh dihilangkan bila ekspresi
    /// blok-seperti (if/blok) atau merupakan ekspresi ekor blok.
    /// `has_semi` membedakan ekspresi ekor bernilai (`{ 42 }`) dari
    /// pernyataan yang nilainya dibuang (`{ 42; }`) untuk semantic.
    Expr {
        expr: Expr,
        has_semi: bool,
        span: Span,
    },
    /// `return [ekspr];`
    Return { value: Option<Expr>, span: Span },
    /// `while kondisi blok`
    While { cond: Expr, body: Block, span: Span },
    /// `loop blok`
    Loop { body: Block, span: Span },
    /// `for var in rentang blok`
    For {
        var: Ident,
        mutable: bool,
        iter: Expr,
        body: Block,
        span: Span,
    },
    /// `break;`
    Break { span: Span },
    /// `continue;`
    Continue { span: Span },
}

/// Ekspresi.
#[derive(Debug, Clone, PartialEq)]
pub enum Expr {
    /// Literal.
    Literal(Literal, Span),
    /// Referensi variabel.
    Var(Ident),
    /// Operasi biner: aritmetika, perbandingan, logika.
    Binary {
        op: BinOp,
        lhs: Box<Expr>,
        rhs: Box<Expr>,
        span: Span,
    },
    /// Operasi uner: `-x`, `!x`.
    Unary {
        op: UnOp,
        operand: Box<Expr>,
        span: Span,
    },
    /// Pemanggilan: `f(a, b)`.
    Call {
        callee: Box<Expr>,
        args: Vec<Expr>,
        span: Span,
    },
    /// Metode: `penerima.nama(arg)`.
    Method {
        receiver: Box<Expr>,
        name: Ident,
        args: Vec<Expr>,
        span: Span,
    },
    /// Field: `basis.nama`.
    Field {
        base: Box<Expr>,
        name: Ident,
        span: Span,
    },
    /// Indeks: `basis[indeks]`.
    Index {
        base: Box<Expr>,
        index: Box<Expr>,
        span: Span,
    },
    /// Penugasan: `target = nilai` (asosiatif kanan).
    Assign {
        target: Box<Expr>,
        value: Box<Expr>,
        span: Span,
    },
    /// Rentang: `mulai..akhir`, `mulai..=akhir`, `mulai..`.
    Range {
        start: Box<Expr>,
        end: Option<Box<Expr>>,
        inclusive: bool,
        span: Span,
    },
    /// If-ekspresi: `if kondisi blok [else (if/blok)]`.
    If {
        cond: Box<Expr>,
        then: Block,
        else_: Option<Box<Expr>>,
        span: Span,
    },
    /// Blok sebagai ekspresi: `{ ... }`.
    Block(Block, Span),
    /// Closure: `|x: i64| -> i64 { ... }` atau `|x| x + 1`.
    Closure {
        params: Vec<Param>,
        ret: Option<Type>,
        body: Block,
        span: Span,
    },
    /// Await hasil async: `await f(1)`.
    Await(Box<Expr>, Span),
    /// Literal struct: `Titik { x: 1, y: 2 }` (Fase 4).
    StructLit {
        path: Vec<Ident>,
        fields: Vec<(Ident, Expr)>,
        span: Span,
    },
    /// Jalur nama: `Bentuk::Lingkaran`, `Option::None`,
    /// `matematika::tambah` (Fase 4).
    Path(Vec<Ident>, Span),
    /// `match nilai { pola => ekspr, ... }` (Fase 4).
    Match {
        scrutinee: Box<Expr>,
        arms: Vec<MatchArm>,
        span: Span,
    },
    /// Literal koleksi: `[1, 2, 3]` bertipe `Vec<T>` (Fase 4).
    ArrayLit(Vec<Expr>, Span),
    /// Simpul pemulihan setelah kesalahan parsing.
    Error(Span),
}

/// Literal DZECK.
#[derive(Debug, Clone, PartialEq)]
pub enum Literal {
    Int {
        value: u64,
        suffix: Option<IntSuffix>,
    },
    Float {
        value: f64,
        suffix: Option<FloatSuffix>,
    },
    Str {
        value: String,
        /// `true` bila berasal dari string mentah `r"..."`.
        raw: bool,
    },
    Char(char),
    Bool(bool),
}

/// Operator biner.
/// Pola pada lengan `match` (Fase 4).
#[derive(Debug, Clone, PartialEq)]
pub enum Pattern {
    Wildcard(Span),
    Binding(Ident),
    /// Literal pola; bool = negatif (untuk literal numerik `-3`).
    Literal(Literal, Span, bool),
    /// `Bentuk::Lingkaran(r)` / `Option::Some(x)`.
    Variant {
        path: Vec<Ident>,
        bindings: Vec<Pattern>,
        span: Span,
    },
}

#[derive(Debug, Clone, PartialEq)]
pub struct MatchArm {
    pub pattern: Pattern,
    pub body: Expr,
    pub span: Span,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BinOp {
    Add,
    Sub,
    Mul,
    Div,
    Rem,
    Eq,
    NotEq,
    Lt,
    Gt,
    LtEq,
    GtEq,
    And,
    Or,
}

impl BinOp {
    /// Simbol operator untuk pretty-printer.
    pub fn simbol(&self) -> &'static str {
        match self {
            BinOp::Add => "+",
            BinOp::Sub => "-",
            BinOp::Mul => "*",
            BinOp::Div => "/",
            BinOp::Rem => "%",
            BinOp::Eq => "==",
            BinOp::NotEq => "!=",
            BinOp::Lt => "<",
            BinOp::Gt => ">",
            BinOp::LtEq => "<=",
            BinOp::GtEq => ">=",
            BinOp::And => "&&",
            BinOp::Or => "||",
        }
    }
}

/// Operator uner.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum UnOp {
    /// Negasi aritmetika `-`.
    Neg,
    /// Negasi logika `!`.
    Not,
    /// Pinjam `&x` (Fase 5).
    Ref,
    /// Pinjam mutabel `&mut x` (Fase 5).
    RefMut,
    /// Dereferensi `*x` (Fase 5).
    Deref,
}

impl UnOp {
    pub fn simbol(&self) -> &'static str {
        match self {
            UnOp::Neg => "-",
            UnOp::Not => "!",
            UnOp::Ref => "&",
            UnOp::RefMut => "&mut ",
            UnOp::Deref => "*",
        }
    }
}

// ============================================================
// Pretty-printer: AST -> kode DZECK yang valid
// ============================================================

/// Cetak AST kembali menjadi kode DZECK dengan format baku
/// (indentasi 4 spasi). Output dijamin dapat di-parse ulang dan
/// menghasilkan pohon yang identik — sifat ini diuji pada
/// pengujian round-trip.
pub fn to_dzeck(items: &[Item]) -> String {
    let mut p = Printer::new();
    for (i, item) in items.iter().enumerate() {
        if i > 0 {
            p.baris("");
        }
        p.item(item);
    }
    if !p.out.is_empty() {
        p.out.push('\n');
    }
    p.out
}

/// Apakah ekspresi ini "blok-seperti" (if atau blok), sehingga
/// `;` setelahnya boleh dihilangkan.
pub fn is_block_like(e: &Expr) -> bool {
    matches!(e, Expr::If { .. } | Expr::Block(..) | Expr::Match { .. })
}

fn daftar_param(params: &[Param]) -> String {
    params
        .iter()
        .map(|p| {
            if p.is_self {
                "self".to_string()
            } else {
                format!("{}: {}", p.name.name, p.ty)
            }
        })
        .collect::<Vec<_>>()
        .join(", ")
}

fn daftar_type_param(params: &[Ident]) -> String {
    if params.is_empty() {
        String::new()
    } else {
        format!(
            "<{}>",
            params
                .iter()
                .map(|p| p.name.clone())
                .collect::<Vec<_>>()
                .join(", ")
        )
    }
}

struct Printer {
    out: String,
    indent: usize,
}

impl Printer {
    fn new() -> Self {
        Printer {
            out: String::new(),
            indent: 0,
        }
    }

    /// Mulai baris baru: baris pertama berkas tanpa baris kosong di depan.
    fn mulai_baris(&mut self) {
        if !self.out.is_empty() {
            self.out.push('\n');
        }
        for _ in 0..self.indent * 4 {
            self.out.push(' ');
        }
    }

    fn baris(&mut self, teks: &str) {
        self.mulai_baris();
        self.out.push_str(teks);
    }

    fn push(&mut self, teks: &str) {
        self.out.push_str(teks);
    }

    fn item(&mut self, item: &Item) {
        match &item.kind {
            ItemKind::Fn {
                pub_,
                name,
                type_params,
                params,
                ret,
                body,
            } => {
                let mut sig = String::new();
                if *pub_ {
                    sig.push_str("pub ");
                }
                sig.push_str(&format!(
                    "fn {}{}(",
                    name.name,
                    daftar_type_param(type_params)
                ));
                sig.push_str(&daftar_param(params));
                sig.push(')');
                if let Some(t) = ret {
                    sig.push_str(&format!(" -> {}", t));
                }
                sig.push_str(" {");
                self.baris(&sig);
                self.indent += 1;
                self.stmts(body);
                self.indent -= 1;
                self.baris("}");
            }
            ItemKind::Extern { abi, fns } => {
                self.baris(&format!("extern {:?} {{", abi));
                self.indent += 1;
                for f in fns {
                    let mut sig = format!("fn {}(", f.name.name);
                    sig.push_str(&daftar_param(&f.params));
                    sig.push(')');
                    if let Some(t) = &f.ret {
                        sig.push_str(&format!(" -> {}", t));
                    }
                    sig.push(';');
                    self.baris(&sig);
                }
                self.indent -= 1;
                self.baris("}");
            }
            ItemKind::Struct {
                pub_,
                name,
                type_params,
                fields,
            } => {
                self.baris(&format!(
                    "{}struct {}{} {{",
                    if *pub_ { "pub " } else { "" },
                    name.name,
                    daftar_type_param(type_params)
                ));
                self.indent += 1;
                for f in fields {
                    self.baris(&format!(
                        "{}{}: {},",
                        if f.pub_ { "pub " } else { "" },
                        f.name.name,
                        f.ty
                    ));
                }
                self.indent -= 1;
                self.baris("}");
            }
            ItemKind::Enum {
                pub_,
                name,
                type_params,
                variants,
            } => {
                self.baris(&format!(
                    "{}enum {}{} {{",
                    if *pub_ { "pub " } else { "" },
                    name.name,
                    daftar_type_param(type_params)
                ));
                self.indent += 1;
                for v in variants {
                    if v.fields.is_empty() {
                        self.baris(&format!("{},", v.name.name));
                    } else {
                        self.baris(&format!(
                            "{}({}),",
                            v.name.name,
                            v.fields
                                .iter()
                                .map(|t| t.to_string())
                                .collect::<Vec<_>>()
                                .join(", ")
                        ));
                    }
                }
                self.indent -= 1;
                self.baris("}");
            }
            ItemKind::Impl {
                type_params,
                target,
                methods,
            } => {
                self.baris(&format!(
                    "impl{} {} {{",
                    daftar_type_param(type_params),
                    target
                ));
                self.indent += 1;
                for m in methods {
                    let mut sig = String::new();
                    if m.pub_ {
                        sig.push_str("pub ");
                    }
                    sig.push_str(&format!(
                        "fn {}{}(",
                        m.name.name,
                        daftar_type_param(&m.type_params)
                    ));
                    sig.push_str(&daftar_param(&m.params));
                    sig.push(')');
                    if let Some(t) = &m.ret {
                        sig.push_str(&format!(" -> {}", t));
                    }
                    sig.push_str(" {");
                    self.baris(&sig);
                    self.indent += 1;
                    self.stmts(&m.body);
                    self.indent -= 1;
                    self.baris("}");
                }
                self.indent -= 1;
                self.baris("}");
            }
            ItemKind::Mod { pub_, name } => {
                self.baris(&format!(
                    "{}mod {};",
                    if *pub_ { "pub " } else { "" },
                    name.name
                ));
            }
            ItemKind::Use { path } => {
                self.baris(&format!(
                    "use {};",
                    path.iter()
                        .map(|i| i.name.clone())
                        .collect::<Vec<_>>()
                        .join("::")
                ));
            }
        }
    }

    fn stmts(&mut self, b: &Block) {
        let n = b.stmts.len();
        for (i, s) in b.stmts.iter().enumerate() {
            self.stmt(s, i + 1 == n);
        }
    }

    fn stmt(&mut self, s: &Stmt, terakhir: bool) {
        match s {
            Stmt::Let {
                mutability,
                name,
                ty,
                init,
                ..
            } => {
                let mut baris = String::from("let ");
                if *mutability == Mutability::Mutable {
                    baris.push_str("mut ");
                }
                baris.push_str(&name.name);
                if let Some(t) = ty {
                    baris.push_str(&format!(": {}", t));
                }
                self.baris(&baris);
                if let Some(e) = init {
                    self.push(" = ");
                    self.expr(e, 1);
                }
                self.push(";");
            }
            Stmt::Const { name, ty, init, .. } => {
                self.baris(&format!("const {}: {} = ", name.name, ty));
                self.expr(init, 1);
                self.push(";");
            }
            Stmt::Expr { expr, has_semi, .. } => {
                self.mulai_baris();
                self.expr(expr, 1);
                // Pertahankan `;` asli; pernyataan bukan terakhir
                // selalu membutuhkannya agar dapat di-parse ulang.
                if *has_semi || !terakhir {
                    self.push(";");
                }
            }
            Stmt::Return { value, .. } => {
                self.mulai_baris();
                self.push("return");
                if let Some(v) = value {
                    self.push(" ");
                    self.expr(v, 1);
                }
                self.push(";");
            }
            Stmt::While { cond, body, .. } => {
                self.baris("while ");
                self.expr(cond, 1);
                self.push(" {");
                self.indent += 1;
                self.stmts(body);
                self.indent -= 1;
                self.baris("}");
            }
            Stmt::Loop { body, .. } => {
                self.baris("loop {");
                self.indent += 1;
                self.stmts(body);
                self.indent -= 1;
                self.baris("}");
            }
            Stmt::For {
                var,
                mutable,
                iter,
                body,
                ..
            } => {
                self.baris(&format!(
                    "for {}{} in ",
                    if *mutable { "mut " } else { "" },
                    var.name
                ));
                self.expr(iter, 1);
                self.push(" {");
                self.indent += 1;
                self.stmts(body);
                self.indent -= 1;
                self.baris("}");
            }
            Stmt::Break { .. } => self.baris("break;"),
            Stmt::Continue { .. } => self.baris("continue;"),
        }
    }

    /// Tingkat kekakuan ekspresi (semakin besar semakin rapat).
    fn prec(e: &Expr) -> u8 {
        match e {
            Expr::Assign { .. } => 1,
            Expr::Range { .. } => 2,
            Expr::Binary { op, .. } => match op {
                BinOp::Or => 3,
                BinOp::And => 4,
                BinOp::Eq | BinOp::NotEq => 5,
                BinOp::Lt | BinOp::Gt | BinOp::LtEq | BinOp::GtEq => 6,
                BinOp::Add | BinOp::Sub => 7,
                BinOp::Mul | BinOp::Div | BinOp::Rem => 8,
            },
            Expr::Unary { .. } => 9,
            Expr::Call { .. } | Expr::Method { .. } | Expr::Field { .. } | Expr::Index { .. } => 10,
            _ => 11,
        }
    }

    fn expr(&mut self, e: &Expr, min: u8) {
        let prec = Printer::prec(e);
        let perlu_kurung = prec < min;
        if perlu_kurung {
            self.push("(");
        }
        match e {
            Expr::Literal(lit, _) => self.literal(lit),
            Expr::Var(id) => self.push(&id.name),
            Expr::Binary { op, lhs, rhs, .. } => {
                let p = Printer::prec(e);
                self.expr(lhs, p);
                self.push(&format!(" {} ", op.simbol()));
                self.expr(rhs, p + 1);
            }
            Expr::Unary { op, operand, .. } => {
                self.push(op.simbol());
                self.expr(operand, 9);
            }
            Expr::Assign { target, value, .. } => {
                self.expr(target, 2);
                self.push(" = ");
                self.expr(value, 1);
            }
            Expr::Range {
                start,
                end,
                inclusive,
                ..
            } => {
                self.expr(start, 3);
                self.push(if *inclusive { "..=" } else { ".." });
                if let Some(akhir) = end {
                    self.expr(akhir, 3);
                }
            }
            Expr::Call { callee, args, .. } => {
                self.expr(callee, 10);
                self.daftar_arg(args);
            }
            Expr::Method {
                receiver,
                name,
                args,
                ..
            } => {
                self.expr(receiver, 10);
                self.push(&format!(".{}", name.name));
                self.daftar_arg(args);
            }
            Expr::Field { base, name, .. } => {
                self.expr(base, 10);
                self.push(&format!(".{}", name.name));
            }
            Expr::Index { base, index, .. } => {
                self.expr(base, 10);
                self.push("[");
                self.expr(index, 1);
                self.push("]");
            }
            Expr::If {
                cond, then, else_, ..
            } => {
                self.if_expr(cond, then, else_.as_deref());
            }
            Expr::Block(b, _) => self.blok(b),
            Expr::StructLit { path, fields, .. } => {
                self.push(&format!(
                    "{} {{ ",
                    path.iter()
                        .map(|i| i.name.clone())
                        .collect::<Vec<_>>()
                        .join("::")
                ));
                for (i, (nama, nilai)) in fields.iter().enumerate() {
                    if i > 0 {
                        self.push(", ");
                    }
                    self.push(&format!("{}: ", nama.name));
                    self.expr(nilai, 1);
                }
                self.push(" }");
            }
            Expr::Path(path, _) => {
                self.push(
                    &path
                        .iter()
                        .map(|i| i.name.clone())
                        .collect::<Vec<_>>()
                        .join("::"),
                );
            }
            Expr::Match {
                scrutinee, arms, ..
            } => {
                self.push("match ");
                self.expr(scrutinee, 1);
                self.push(" {");
                self.indent += 1;
                for arm in arms {
                    self.mulai_baris();
                    self.pattern(&arm.pattern);
                    self.push(" => ");
                    self.expr(&arm.body, 1);
                    self.push(",");
                }
                self.indent -= 1;
                self.baris("}");
            }
            Expr::ArrayLit(elems, _) => {
                self.push("[");
                for (i, e) in elems.iter().enumerate() {
                    if i > 0 {
                        self.push(", ");
                    }
                    self.expr(e, 1);
                }
                self.push("]");
            }
            Expr::Closure { params, body, .. } => {
                self.push("|");
                for (i, p) in params.iter().enumerate() {
                    if i > 0 {
                        self.push(", ");
                    }
                    self.push(&format!("{}: {}", p.name.name, p.ty));
                }
                self.push("| ");
                self.blok(body);
            }
            Expr::Await(e, _) => {
                self.push("await ");
                self.expr(e, 9);
            }
            Expr::Error(_) => self.push("/* kesalahan parsing */"),
        }
        if perlu_kurung {
            self.push(")");
        }
    }

    fn pattern(&mut self, p: &Pattern) {
        match p {
            Pattern::Wildcard(_) => self.push("_"),
            Pattern::Binding(id) => self.push(&id.name),
            Pattern::Literal(lit, _, negatif) => {
                if *negatif && matches!(lit, Literal::Int { .. }) {
                    self.push("-");
                }
                self.literal(lit)
            }
            Pattern::Variant { path, bindings, .. } => {
                self.push(
                    &path
                        .iter()
                        .map(|i| i.name.clone())
                        .collect::<Vec<_>>()
                        .join("::"),
                );
                if !bindings.is_empty() {
                    self.push("(");
                    for (i, b) in bindings.iter().enumerate() {
                        if i > 0 {
                            self.push(", ");
                        }
                        self.pattern(b);
                    }
                    self.push(")");
                }
            }
        }
    }

    fn daftar_arg(&mut self, args: &[Expr]) {
        self.push("(");
        for (i, a) in args.iter().enumerate() {
            if i > 0 {
                self.push(", ");
            }
            self.expr(a, 1);
        }
        self.push(")");
    }

    fn if_expr(&mut self, cond: &Expr, then: &Block, else_: Option<&Expr>) {
        self.push("if ");
        self.expr(cond, 1);
        self.push(" {");
        self.indent += 1;
        self.stmts(then);
        self.indent -= 1;
        self.baris("}");
        if let Some(els) = else_ {
            match els {
                Expr::If {
                    cond, then, else_, ..
                } => {
                    self.push(" else ");
                    self.if_expr(cond, then, else_.as_deref());
                }
                Expr::Block(b, _) => {
                    self.push(" else {");
                    self.indent += 1;
                    self.stmts(b);
                    self.indent -= 1;
                    self.baris("}");
                }
                lain => {
                    self.push(" else ");
                    self.expr(lain, 1);
                }
            }
        }
    }

    fn blok(&mut self, b: &Block) {
        if b.stmts.is_empty() {
            self.push("{ }");
            return;
        }
        self.push("{");
        self.indent += 1;
        self.stmts(b);
        self.indent -= 1;
        self.baris("}");
    }

    fn literal(&mut self, l: &Literal) {
        match l {
            Literal::Int { value, suffix } => {
                self.push(&value.to_string());
                if let Some(s) = suffix {
                    self.push(s.nama());
                }
            }
            Literal::Float { value, suffix } => {
                let mut teks = format!("{}", value);
                // Pastikan tercetak ulang sebagai float (mis. 1e10 -> 10000000000.0).
                if !teks.contains('.') && !teks.contains('e') {
                    teks.push_str(".0");
                }
                self.push(&teks);
                if let Some(s) = suffix {
                    self.push(s.nama());
                }
            }
            Literal::Str { value, raw } => {
                if *raw {
                    let n = payar_mentah(value);
                    let pagar = "#".repeat(n);
                    self.push(&format!("r{}\"{}\"{}", pagar, value, pagar));
                } else {
                    self.push("\"");
                    self.push(&escape_string(value));
                    self.push("\"");
                }
            }
            Literal::Char(c) => {
                self.push(&format!("'{}'", escape_char(*c)));
            }
            Literal::Bool(b) => self.push(if *b { "true" } else { "false" }),
        }
    }
}

/// Hitung jumlah `#` minimal agar string mentah dapat dicetak ulang
/// tanpa ambiguity (penutup `"` + `#`*n tidak muncul di isi).
fn payar_mentah(value: &str) -> usize {
    for n in 0..8 {
        let penutup = format!("\"{}", "#".repeat(n));
        if !value.contains(&penutup) {
            return n;
        }
    }
    8
}

fn escape_string(value: &str) -> String {
    let mut out = String::new();
    for c in value.chars() {
        match c {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\0' => out.push_str("\\0"),
            c => out.push(c),
        }
    }
    out
}

fn escape_char(c: char) -> String {
    match c {
        '\\' => "\\\\".into(),
        '\'' => "\\'".into(),
        '\n' => "\\n".into(),
        '\r' => "\\r".into(),
        '\t' => "\\t".into(),
        '\0' => "\\0".into(),
        c => c.to_string(),
    }
}

// ============================================================
// Pengujian
// ============================================================

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tipe_dan_operator_tampil_benar() {
        let id = Ident {
            name: "i32".into(),
            span: Span::new(1, 1),
        };
        let t = Type {
            kind: TypeKind::Named {
                path: vec![id],
                args: Vec::new(),
            },
            span: Span::new(1, 1),
        };
        assert_eq!(t.to_string(), "i32");
        assert_eq!(BinOp::GtEq.simbol(), ">=");
        assert_eq!(BinOp::And.simbol(), "&&");
        assert_eq!(UnOp::Neg.simbol(), "-");
    }

    #[test]
    fn blok_kosong() {
        let b = Block::kosong(Span::new(1, 1));
        assert!(b.stmts.is_empty());
    }

    #[test]
    fn ekspresi_blok_seperti() {
        let span = Span::new(1, 1);
        let if_e = Expr::If {
            cond: Box::new(Expr::Literal(Literal::Bool(true), span)),
            then: Block::kosong(span),
            else_: None,
            span,
        };
        assert!(is_block_like(&if_e));
        assert!(is_block_like(&Expr::Block(Block::kosong(span), span)));
        assert!(!is_block_like(&Expr::Error(span)));
    }
}
