//! Sistem token DZECK.
//!
//! Token adalah satuan leksikal terkecil hasil tahap *lexer*: kata kunci,
//! pengidentifikasi, literal, operator, dan tanda baca. Setiap token
//! menyimpan `kind` (jenis), `lexeme` (teks aslinya di sumber), dan
//! `span` (posisi baris-kolom awal token) agar mesin diagnostik dapat
//! menunjuk lokasi kesalahan secara presisi.
//!
//! Konvensi penamaan jenis token mengikuti gaya rustc
//! (mis. `FnKw`, `Plus`, `Eof`).

use std::fmt;

/// Posisi awal sebuah token dalam berkas sumber (berbasis 1).
///
/// Catatan fase 1: `span` hanya menyimpan titik awal token/simpul.
/// Rentang penuh (awal-akhir) akan diperkenalkan bersama modul semantic
/// pada fase berikutnya.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Span {
    /// Baris (mulai dari 1).
    pub line: usize,
    /// Kolom (mulai dari 1, dihitung dalam karakter, bukan byte).
    pub col: usize,
}

impl Span {
    pub fn new(line: usize, col: usize) -> Self {
        Span { line, col }
    }
}

impl fmt::Display for Span {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "baris {}, kolom {}", self.line, self.col)
    }
}

/// Akhiran tipe bilangan bulat pada literal, mis. `22i32`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum IntSuffix {
    I8,
    I16,
    I32,
    I64,
    I128,
    U8,
    U16,
    U32,
    U64,
    U128,
    Isize,
    Usize,
}

impl IntSuffix {
    /// Ubah teks akhiran menjadi jenis akhiran, mis. `"i32"` -> `I32`.
    pub fn from_ident(s: &str) -> Option<Self> {
        Some(match s {
            "i8" => IntSuffix::I8,
            "i16" => IntSuffix::I16,
            "i32" => IntSuffix::I32,
            "i64" => IntSuffix::I64,
            "i128" => IntSuffix::I128,
            "u8" => IntSuffix::U8,
            "u16" => IntSuffix::U16,
            "u32" => IntSuffix::U32,
            "u64" => IntSuffix::U64,
            "u128" => IntSuffix::U128,
            "isize" => IntSuffix::Isize,
            "usize" => IntSuffix::Usize,
            _ => return None,
        })
    }

    /// Nasa tipe sebagai teks, mis. `i32`.
    pub fn nama(&self) -> &'static str {
        match self {
            IntSuffix::I8 => "i8",
            IntSuffix::I16 => "i16",
            IntSuffix::I32 => "i32",
            IntSuffix::I64 => "i64",
            IntSuffix::I128 => "i128",
            IntSuffix::U8 => "u8",
            IntSuffix::U16 => "u16",
            IntSuffix::U32 => "u32",
            IntSuffix::U64 => "u64",
            IntSuffix::U128 => "u128",
            IntSuffix::Isize => "isize",
            IntSuffix::Usize => "usize",
        }
    }
}

/// Akhiran tipe bilangan pecahan pada literal, mis. `3.14f64`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum FloatSuffix {
    F32,
    F64,
}

impl FloatSuffix {
    pub fn from_ident(s: &str) -> Option<Self> {
        Some(match s {
            "f32" => FloatSuffix::F32,
            "f64" => FloatSuffix::F64,
            _ => return None,
        })
    }

    pub fn nama(&self) -> &'static str {
        match self {
            FloatSuffix::F32 => "f32",
            FloatSuffix::F64 => "f64",
        }
    }
}

/// Jenis token DZECK.
#[derive(Debug, Clone, PartialEq)]
pub enum TokenKind {
    // ===== Literal =====
    /// Bilangan bulat, mis. `22`, `0xFF`, `1_000`, `10u8`.
    Int {
        value: u64,
        suffix: Option<IntSuffix>,
    },
    /// Bilangan pecahan, mis. `3.14`, `1e10`, `2.5e-3f64`.
    Float {
        value: f64,
        suffix: Option<FloatSuffix>,
    },
    /// String. `value` berisi hasil dekode escape; `raw` menandai
    /// string mentah `r"..."` / `r#"..."#` yang tidak memproses escape.
    Str {
        value: String,
        raw: bool,
    },
    /// Karakter, mis. `'a'`, `'\n'`, `'\u{1F600}'`.
    Char {
        value: char,
    },

    /// Pengidentifikasi (nama variabel, fungsi, tipe).
    Ident(String),

    // ===== Kata kunci aktif (dipakai grammar fase 1) =====
    FnKw,
    LetKw,
    MutKw,
    ConstKw,
    IfKw,
    ElseKw,
    WhileKw,
    LoopKw,
    ForKw,
    InKw,
    BreakKw,
    ContinueKw,
    ReturnKw,
    ExternKw,
    StructKw,
    EnumKw,
    ImplKw,
    MatchKw,
    ModKw,
    PubKw,
    UseKw,
    SelfKw,
    TrueKw,
    FalseKw,

    /// Kata kunci yang dicadangkan untuk fase pengembangan berikutnya
    /// (struct, enum, trait, match, async, dsb.). Lexer tetap
    /// mengenalinya agar perubahan grammar di masa depan tidak
    /// merusak kompatibilitas.
    Reserved(String),

    // ===== Operator =====
    Plus,      // +
    Minus,     // -
    Star,      // *
    Slash,     // /
    Percent,   // %
    EqEq,      // ==
    NotEq,     // !=
    Lt,        // <
    Gt,        // >
    LtEq,      // <=
    GtEq,      // >=
    AndAnd,    // &&
    OrOr,      // ||
    Not,       // !
    Assign,    // =
    PlusEq,    // +=
    MinusEq,   // -=
    StarEq,    // *=
    SlashEq,   // /=
    PercentEq, // %=
    Pipe,      // |
    /// `&` — dicadangkan untuk sistem peminjaman (Fase 5).
    Amp,
    /// `..` rentang eksklusif.
    DotDot,
    /// `..=` rentang inklusif.
    DotDotEq,
    Ellipsis,

    // ===== Tanda baca =====
    LParen,     // (
    RParen,     // )
    LBrace,     // {
    RBrace,     // }
    LBracket,   // [
    RBracket,   // ]
    Comma,      // ,
    Semi,       // ;
    Colon,      // :
    ColonColon, // ::
    Dot,        // .
    /// `->` (tipe kembalian fungsi).
    Arrow,
    /// `=>` (lengan match).
    FatArrow,

    /// Akhir berkas. Selalu menjadi token terakhir.
    Eof,
}

impl TokenKind {
    /// Deskripsi singkat untuk pesan diagnostik, mis. `"'fn'"`,
    /// `"literal integer"`, atau `"akhir berkas"`.
    pub fn describe(&self) -> String {
        match self {
            TokenKind::Int { .. } => "literal integer".into(),
            TokenKind::Float { .. } => "literal float".into(),
            TokenKind::Str { .. } => "literal string".into(),
            TokenKind::Char { .. } => "literal karakter".into(),
            TokenKind::Ident(n) => format!("pengidentifikasi '{}'", n),
            TokenKind::Reserved(kw) => format!("kata kunci cadangan '{}'", kw),
            TokenKind::Eof => "akhir berkas".into(),
            k => format!("'{}'", k),
        }
    }

    /// Apakah token ini kata kunci (aktif maupun cadangan)?
    pub fn is_keyword(&self) -> bool {
        matches!(
            self,
            TokenKind::FnKw
                | TokenKind::LetKw
                | TokenKind::MutKw
                | TokenKind::ConstKw
                | TokenKind::IfKw
                | TokenKind::ElseKw
                | TokenKind::WhileKw
                | TokenKind::LoopKw
                | TokenKind::ForKw
                | TokenKind::InKw
                | TokenKind::BreakKw
                | TokenKind::ContinueKw
                | TokenKind::ReturnKw
                | TokenKind::ExternKw
                | TokenKind::StructKw
                | TokenKind::EnumKw
                | TokenKind::ImplKw
                | TokenKind::MatchKw
                | TokenKind::ModKw
                | TokenKind::PubKw
                | TokenKind::UseKw
                | TokenKind::SelfKw
                | TokenKind::TrueKw
                | TokenKind::FalseKw
                | TokenKind::Reserved(_)
        )
    }
}

impl fmt::Display for TokenKind {
    /// Tampilan ringkas untuk alat bantu CLI (mis. `--lex-only`).
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            TokenKind::Int { value, suffix } => match suffix {
                Some(s) => write!(f, "{}{}", value, s.nama()),
                None => write!(f, "{}", value),
            },
            TokenKind::Float { value, suffix } => match suffix {
                Some(s) => write!(f, "{}{}", value, s.nama()),
                None => write!(f, "{}", value),
            },
            TokenKind::Str { value, raw } => {
                if *raw {
                    write!(f, "raw string ({} karakter)", value.chars().count())
                } else {
                    write!(f, "string ({} karakter)", value.chars().count())
                }
            }
            TokenKind::Char { value } => write!(f, "'{}'", value),
            TokenKind::Ident(n) => write!(f, "{}", n),
            TokenKind::Reserved(kw) => write!(f, "{}(cadangan)", kw),
            TokenKind::FnKw => write!(f, "fn"),
            TokenKind::LetKw => write!(f, "let"),
            TokenKind::MutKw => write!(f, "mut"),
            TokenKind::ConstKw => write!(f, "const"),
            TokenKind::IfKw => write!(f, "if"),
            TokenKind::ElseKw => write!(f, "else"),
            TokenKind::WhileKw => write!(f, "while"),
            TokenKind::LoopKw => write!(f, "loop"),
            TokenKind::ForKw => write!(f, "for"),
            TokenKind::InKw => write!(f, "in"),
            TokenKind::BreakKw => write!(f, "break"),
            TokenKind::ContinueKw => write!(f, "continue"),
            TokenKind::ReturnKw => write!(f, "return"),
            TokenKind::ExternKw => write!(f, "extern"),
            TokenKind::StructKw => write!(f, "struct"),
            TokenKind::EnumKw => write!(f, "enum"),
            TokenKind::ImplKw => write!(f, "impl"),
            TokenKind::MatchKw => write!(f, "match"),
            TokenKind::ModKw => write!(f, "mod"),
            TokenKind::PubKw => write!(f, "pub"),
            TokenKind::UseKw => write!(f, "use"),
            TokenKind::SelfKw => write!(f, "self"),
            TokenKind::FatArrow => write!(f, "=>"),
            TokenKind::TrueKw => write!(f, "true"),
            TokenKind::FalseKw => write!(f, "false"),
            TokenKind::Plus => write!(f, "+"),
            TokenKind::Minus => write!(f, "-"),
            TokenKind::Star => write!(f, "*"),
            TokenKind::Slash => write!(f, "/"),
            TokenKind::Percent => write!(f, "%"),
            TokenKind::EqEq => write!(f, "=="),
            TokenKind::NotEq => write!(f, "!="),
            TokenKind::Lt => write!(f, "<"),
            TokenKind::Gt => write!(f, ">"),
            TokenKind::LtEq => write!(f, "<="),
            TokenKind::GtEq => write!(f, ">="),
            TokenKind::AndAnd => write!(f, "&&"),
            TokenKind::OrOr => write!(f, "||"),
            TokenKind::Not => write!(f, "!"),
            TokenKind::Assign => write!(f, "="),
            TokenKind::PlusEq => write!(f, "+="),
            TokenKind::MinusEq => write!(f, "-="),
            TokenKind::StarEq => write!(f, "*="),
            TokenKind::SlashEq => write!(f, "/="),
            TokenKind::PercentEq => write!(f, "%="),
            TokenKind::Pipe => write!(f, "|"),
            TokenKind::Amp => write!(f, "&"),
            TokenKind::DotDot => write!(f, ".."),
            TokenKind::DotDotEq => write!(f, "..="),
            TokenKind::Ellipsis => write!(f, "..."),
            TokenKind::LParen => write!(f, "("),
            TokenKind::RParen => write!(f, ")"),
            TokenKind::LBrace => write!(f, "{{"),
            TokenKind::RBrace => write!(f, "}}"),
            TokenKind::LBracket => write!(f, "["),
            TokenKind::RBracket => write!(f, "]"),
            TokenKind::Comma => write!(f, ","),
            TokenKind::Semi => write!(f, ";"),
            TokenKind::Colon => write!(f, ":"),
            TokenKind::ColonColon => write!(f, "::"),
            TokenKind::Dot => write!(f, "."),
            TokenKind::Arrow => write!(f, "->"),
            TokenKind::Eof => write!(f, "eof"),
        }
    }
}

/// Satu token lengkap: jenis + teks asli + posisi.
#[derive(Debug, Clone, PartialEq)]
pub struct Token {
    pub kind: TokenKind,
    /// Teks asli token persis seperti di sumber (untuk diagnostik
    /// dan alat bantu).
    pub lexeme: String,
    pub span: Span,
}

impl Token {
    pub fn new(kind: TokenKind, lexeme: String, span: Span) -> Self {
        Token { kind, lexeme, span }
    }
}

impl fmt::Display for Token {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} ({})", self.kind.describe(), self.span)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn span_menampilkan_baris_kolom() {
        let s = Span::new(3, 14);
        assert_eq!(s.to_string(), "baris 3, kolom 14");
        assert_eq!(s, Span::new(3, 14));
    }

    #[test]
    fn akhiran_integer_valid() {
        assert_eq!(IntSuffix::from_ident("i32"), Some(IntSuffix::I32));
        assert_eq!(IntSuffix::from_ident("usize"), Some(IntSuffix::Usize));
        assert_eq!(IntSuffix::from_ident("f32"), None);
        assert_eq!(IntSuffix::from_ident("bukan"), None);
        assert_eq!(IntSuffix::I64.nama(), "i64");
    }

    #[test]
    fn akhiran_float_valid() {
        assert_eq!(FloatSuffix::from_ident("f64"), Some(FloatSuffix::F64));
        assert_eq!(FloatSuffix::from_ident("i32"), None);
        assert_eq!(FloatSuffix::F32.nama(), "f32");
    }

    #[test]
    fn deskripsi_token_informatif() {
        assert_eq!(TokenKind::FnKw.describe(), "'fn'");
        assert_eq!(
            TokenKind::Ident("nama".into()).describe(),
            "pengidentifikasi 'nama'"
        );
        assert_eq!(
            TokenKind::Int {
                value: 1,
                suffix: None
            }
            .describe(),
            "literal integer"
        );
        assert_eq!(TokenKind::Eof.describe(), "akhir berkas");
        assert_eq!(
            TokenKind::Reserved("struct".into()).describe(),
            "kata kunci cadangan 'struct'"
        );
    }

    #[test]
    fn kata_kunci_terdeteksi() {
        assert!(TokenKind::LetKw.is_keyword());
        assert!(TokenKind::Reserved("enum".into()).is_keyword());
        assert!(!TokenKind::Ident("let".into()).is_keyword());
        assert!(!TokenKind::Plus.is_keyword());
    }

    #[test]
    fn tampilan_operator() {
        assert_eq!(TokenKind::DotDotEq.to_string(), "..=");
        assert_eq!(TokenKind::Arrow.to_string(), "->");
        assert_eq!(
            TokenKind::Int {
                value: 22,
                suffix: Some(IntSuffix::I32)
            }
            .to_string(),
            "22i32"
        );
    }
}
