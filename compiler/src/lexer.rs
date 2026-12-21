//! Lexer (pemindai) DZECK.
//!
//! Lexer mengubah karakter kode sumber menjadi aliran [`Token`].
//! Ia menangani:
//!
//! - kata kunci aktif dan kata kunci cadangan,
//! - pengidentifikasi ASCII,
//! - literal integer (desimal, heksadesimal `0x`, oktal `0o`, biner `0b`,
//!   pemisah `_`, akhiran tipe seperti `22i32`),
//! - literal float (pecahan, eksponen, akhiran `f32`/`f64`),
//! - literal string dengan escape (`\n`, `\t`, `\u{1F600}`, dsb.),
//! - string mentah `r"..."` dan `r#"..."#`,
//! - literal karakter,
//! - komentar baris `//` dan komentar blok bersarang `/* /* */ */`,
//! - seluruh operator dan tanda baca grammar fase 1.
//!
//! Lexer tidak berhenti pada kesalahan pertama: kesalahan dicatat ke
//! [`Diagnostics`] dan pemindaian dilanjutkan agar pengguna melihat
//! sebanyak mungkin masalah dalam sekali jalan.

use std::str::FromStr;

use crate::diagnostics::Diagnostics;
use crate::token::{FloatSuffix, IntSuffix, Span, Token, TokenKind};

// ===== Kode diagnostik lexer =====
const E_KARAKTER_TAK_DIKENAL: &str = "E0001";
const E_STRING_TIDAK_DITUTUP: &str = "E0002";
const E_ESCAPE_TAK_VALID: &str = "E0003";
const E_INT_TERLALU_BESAR: &str = "E0004";
const E_AKHIRAN_TAK_VALID: &str = "E0005";
const E_KOMENTAR_TIDAK_DITUTUP: &str = "E0006";
const E_CHAR_TAK_VALID: &str = "E0007";
const E_FLOAT_TAK_VALID: &str = "E0008";
const E_IDENT_NON_ASCII: &str = "E0009";
const E_DIGIT_BASIS_KURANG: &str = "E0010";
const E_DIGIT_BASIS_SALAH: &str = "E0011";

/// Daftar kata kunci yang dicadangkan untuk fase pengembangan
/// berikutnya (struct/enum/trait pada Fase 4, async pada Fase 10,
/// self untuk metode, dsb.). Lexer mengenalinya sejak sekarang agar
/// penambahan fitur di masa depan tidak merusak kompatibilitas.
const KATA_KUNCI_CADANGAN: &[&str] = &[
    "as", "box", "crate", "dyn", "move", "ref", "Self", "super", "trait", "type", "union",
    "unsafe", "where",
];

/// Pindai sumber menjadi daftar token (selalu diakhiri `Eof`)
/// beserta diagnostik yang ditemukan.
pub fn tokenize(sumber: &str) -> (Vec<Token>, Diagnostics) {
    let mut lx = Lexer::new(sumber);
    let tokens = lx.run();
    (tokens, lx.diags)
}

struct Lexer {
    chars: Vec<char>,
    pos: usize,
    line: usize,
    col: usize,
    diags: Diagnostics,
}

impl Lexer {
    fn new(sumber: &str) -> Self {
        // Berkas dari sebagian editor diawali BOM UTF-8; lewati agar
        // tidak ditolak sebagai karakter tak dikenal.
        let sumber = sumber.strip_prefix('\u{feff}').unwrap_or(sumber);
        Lexer {
            chars: sumber.chars().collect(),
            pos: 0,
            line: 1,
            col: 1,
            diags: Diagnostics::new(),
        }
    }

    // ===== Primitif navigasi =====

    fn peek(&self) -> Option<char> {
        self.chars.get(self.pos).copied()
    }

    fn peek2(&self) -> Option<char> {
        self.chars.get(self.pos + 1).copied()
    }

    /// Karakter pada offset `n` relatif terhadap posisi sekarang.
    fn peek_at(&self, n: usize) -> Option<char> {
        self.chars.get(self.pos + n).copied()
    }

    fn bump(&mut self) -> Option<char> {
        let c = self.chars.get(self.pos).copied()?;
        self.pos += 1;
        if c == '\n' {
            self.line += 1;
            self.col = 1;
        } else {
            self.col += 1;
        }
        Some(c)
    }

    /// Posisi saat ini.
    fn span(&self) -> Span {
        Span::new(self.line, self.col)
    }

    /// Teks asli token dari posisi `awal` hingga posisi sekarang.
    fn lexeme_dari(&self, awal: usize) -> String {
        self.chars[awal..self.pos].iter().collect()
    }

    // ===== Loop utama =====

    fn run(&mut self) -> Vec<Token> {
        let mut tokens: Vec<Token> = Vec::new();
        loop {
            self.skip_trivia();
            let start = self.span();
            let pos0 = self.pos;

            let Some(c) = self.peek() else {
                tokens.push(Token::new(TokenKind::Eof, String::new(), start));
                break;
            };

            let token = match c {
                // 'r' diikuti '"'/'#' adalah string mentah; harus dicek
                // sebelum arm pengidentifikasi umum.
                'r' if matches!(self.peek2(), Some('"') | Some('#')) => self.read_raw_string(),
                'a'..='z' | 'A'..='Z' | '_' => self.read_ident(),
                '0'..='9' => self.read_number(),
                '"' => self.read_string(),
                '\'' => self.read_char(),
                _ => match self.read_operator() {
                    Some(t) => t,
                    None => {
                        let pesan = match c {
                            '|' => "karakter '|' tidak dikenal (operator bitwise tunggal belum didukung pada fase ini)".to_string(),
                            '^' | '~' => format!("karakter '{}' tidak dikenal (operator bitwise belum didukung pada fase ini)", c),
                            '?' => "karakter '?' tidak dikenal (operator penanganan kesalahan akan datang pada fase berikutnya)".to_string(),
                            _ => format!("karakter tidak dikenal: '{}'", c),
                        };
                        self.diags.error(E_KARAKTER_TAK_DIKENAL, pesan, start);
                        self.bump();
                        continue;
                    }
                },
            };
            let _ = pos0;
            tokens.push(token);
        }
        tokens
    }

    /// Lewati spasi, tab, baris baru, dan komentar (baris maupun blok
    /// bersarang).
    fn skip_trivia(&mut self) {
        loop {
            match self.peek() {
                Some(c) if c.is_whitespace() => {
                    self.bump();
                }
                Some('/') if self.peek2() == Some('/') => {
                    while let Some(c) = self.peek() {
                        if c == '\n' {
                            break;
                        }
                        self.bump();
                    }
                }
                Some('/') if self.peek2() == Some('*') => {
                    let awal = self.span();
                    self.bump();
                    self.bump();
                    let mut kedalaman = 1usize;
                    loop {
                        match self.peek() {
                            None => {
                                self.diags.error(
                                    E_KOMENTAR_TIDAK_DITUTUP,
                                    "komentar blok '/*' tidak pernah ditutup dengan '*/'",
                                    awal,
                                );
                                return;
                            }
                            Some('/') if self.peek2() == Some('*') => {
                                self.bump();
                                self.bump();
                                kedalaman += 1;
                            }
                            Some('*') if self.peek2() == Some('/') => {
                                self.bump();
                                self.bump();
                                kedalaman -= 1;
                                if kedalaman == 0 {
                                    break;
                                }
                            }
                            Some(_) => {
                                self.bump();
                            }
                        }
                    }
                }
                _ => break,
            }
        }
    }

    // ===== Pengidentifikasi dan kata kunci =====

    fn read_ident(&mut self) -> Token {
        let start = self.span();
        let pos0 = self.pos;
        let mut teks = String::new();
        while let Some(c) = self.peek() {
            if c.is_ascii_alphanumeric() || c == '_' {
                teks.push(c);
                self.bump();
            } else {
                break;
            }
        }
        // Pengidentifikasi hanya boleh ASCII pada fase 1.
        if let Some(c) = self.peek() {
            if c.is_alphanumeric() {
                while let Some(c) = self.peek() {
                    if c.is_alphanumeric() || c == '_' {
                        self.bump();
                    } else {
                        break;
                    }
                }
                self.diags.error(
                    E_IDENT_NON_ASCII,
                    format!(
                        "pengidentifikasi hanya boleh berisi karakter ASCII; karakter '{}' tidak valid",
                        c
                    ),
                    start,
                );
            }
        }
        let kind = match kata_kunci(&teks) {
            Some(k) => k,
            None => TokenKind::Ident(teks.clone()),
        };
        Token::new(kind, self.lexeme_dari(pos0), start)
    }

    // ===== Bilangan =====

    fn read_number(&mut self) -> Token {
        let start = self.span();

        // Basis khusus: 0x, 0o, 0b.
        if self.peek() == Some('0') && matches!(self.peek2(), Some('x') | Some('o') | Some('b')) {
            return self.read_radix_int();
        }

        let pos0 = self.pos;
        let mut teks = String::new();
        while let Some(c) = self.peek() {
            if c.is_ascii_digit() || c == '_' {
                teks.push(c);
                self.bump();
            } else {
                break;
            }
        }
        let bersih: String = teks.chars().filter(|&c| c != '_').collect();

        // Pecahan: '.' diikuti digit, atau eksponen 'e'/'E' valid.
        let ada_titik =
            self.peek() == Some('.') && matches!(self.peek2(), Some(d) if d.is_ascii_digit());
        let ada_eksponen = matches!(self.peek(), Some('e') | Some('E'))
            && (matches!(self.peek2(), Some(d) if d.is_ascii_digit())
                || (matches!(self.peek2(), Some('+') | Some('-'))
                    && matches!(self.peek_at(2), Some(d) if d.is_ascii_digit())));

        if ada_titik || ada_eksponen {
            return self.read_float(bersih, start, pos0);
        }

        // Bilangan bulat desimal.
        let value = match u64::from_str(&bersih) {
            Ok(v) => v,
            Err(_) => {
                self.diags.error(
                    E_INT_TERLALU_BESAR,
                    format!(
                        "literal integer '{}' melebihi batas 64-bit tanpa tanda",
                        teks
                    ),
                    start,
                );
                u64::MAX
            }
        };
        let akhiran = self.read_suffix();
        let kind = self.kind_dari_akhiran_int(value, &akhiran, start);
        Token::new(kind, self.lexeme_dari(pos0), start)
    }

    /// Tentukan jenis token integer dari teks akhiran; akhiran float
    /// (`f32`/`f64`) mengubah literal menjadi float.
    fn kind_dari_akhiran_int(&mut self, value: u64, akhiran: &str, start: Span) -> TokenKind {
        if akhiran.is_empty() {
            return TokenKind::Int {
                value,
                suffix: None,
            };
        }
        if let Some(s) = IntSuffix::from_ident(akhiran) {
            return TokenKind::Int {
                value,
                suffix: Some(s),
            };
        }
        if let Some(s) = FloatSuffix::from_ident(akhiran) {
            return TokenKind::Float {
                value: value as f64,
                suffix: Some(s),
            };
        }
        self.diags.error(
            E_AKHIRAN_TAK_VALID,
            format!("akhiran literal '{}' tidak dikenal", akhiran),
            start,
        );
        TokenKind::Int {
            value,
            suffix: None,
        }
    }

    /// Baca literal float. `bulat` adalah bagian depan yang sudah
    /// dikonsumsi (mis. `"3"` untuk `3.14`). Menangani `.14`,
    /// eksponen, dan akhiran `f32`/`f64`.
    fn read_float(&mut self, bulat: String, start: Span, pos0: usize) -> Token {
        let mut teks = bulat;
        if self.peek() == Some('.') {
            self.bump();
            teks.push('.');
            while let Some(c) = self.peek() {
                if c.is_ascii_digit() || c == '_' {
                    teks.push(c);
                    self.bump();
                } else {
                    break;
                }
            }
        }
        if matches!(self.peek(), Some('e') | Some('E')) {
            self.bump();
            teks.push('e');
            if matches!(self.peek(), Some('+') | Some('-')) {
                if let Some(t) = self.peek() {
                    teks.push(t);
                    self.bump();
                }
            }
            while let Some(c) = self.peek() {
                if c.is_ascii_digit() || c == '_' {
                    teks.push(c);
                    self.bump();
                } else {
                    break;
                }
            }
        }
        let bersih: String = teks.chars().filter(|&c| c != '_').collect();
        let value: f64 = match bersih.parse() {
            Ok(v) => v,
            Err(_) => {
                self.diags.error(
                    E_FLOAT_TAK_VALID,
                    format!("literal float '{}' tidak valid", teks),
                    start,
                );
                0.0
            }
        };
        if value.is_infinite() {
            self.diags.error(
                E_FLOAT_TAK_VALID,
                format!(
                    "literal float '{}' terlalu besar (menghasilkan tak hingga)",
                    teks
                ),
                start,
            );
        }
        let akhiran = self.read_suffix();
        let suffix = if akhiran.is_empty() {
            None
        } else if let Some(s) = FloatSuffix::from_ident(&akhiran) {
            Some(s)
        } else {
            self.diags.error(
                E_AKHIRAN_TAK_VALID,
                format!("akhiran literal float '{}' tidak dikenal", akhiran),
                start,
            );
            None
        };
        Token::new(
            TokenKind::Float { value, suffix },
            self.lexeme_dari(pos0),
            start,
        )
    }

    /// Baca literal integer berbasis 16/8/2 (`0x`, `0o`, `0b`).
    fn read_radix_int(&mut self) -> Token {
        let start = self.span();
        let pos0 = self.pos;
        self.bump(); // '0'
        let awalan2 = self.bump().unwrap(); // 'x' / 'o' / 'b'
        let radix: u32 = match awalan2 {
            'x' => 16,
            'o' => 8,
            _ => 2,
        };
        let mut digit = String::new();
        while let Some(c) = self.peek() {
            if c.is_digit(radix) || c == '_' {
                digit.push(c);
                self.bump();
            } else {
                break;
            }
        }
        let bersih: String = digit.chars().filter(|&c| c != '_').collect();
        if bersih.is_empty() {
            self.diags.error(
                E_DIGIT_BASIS_KURANG,
                format!("digit tidak ditemukan setelah awalan basis '{}'", awalan2),
                start,
            );
            return Token::new(
                TokenKind::Int {
                    value: 0,
                    suffix: None,
                },
                self.lexeme_dari(pos0),
                start,
            );
        }
        let value = match u64::from_str_radix(&bersih, radix) {
            Ok(v) => v,
            Err(_) => {
                self.diags.error(
                    E_INT_TERLALU_BESAR,
                    format!(
                        "literal integer '{}' melebihi batas 64-bit tanpa tanda",
                        self.lexeme_dari(pos0)
                    ),
                    start,
                );
                u64::MAX
            }
        };
        // Digit yang tidak cocok dengan basis, mis. '2' pada 0b.
        if let Some(c) = self.peek() {
            if c.is_ascii_digit() {
                self.diags.error(
                    E_DIGIT_BASIS_SALAH,
                    format!(
                        "karakter '{}' bukan digit valid untuk bilangan basis {}",
                        c, radix
                    ),
                    Span::new(self.line, self.col),
                );
                self.bump();
            }
        }
        let akhiran = self.read_suffix();
        let kind = self.kind_dari_akhiran_int(value, &akhiran, start);
        Token::new(kind, self.lexeme_dari(pos0), start)
    }

    /// Baca teks akhiran literal jika ada (diawali huruf).
    fn read_suffix(&mut self) -> String {
        if self.peek().is_some_and(|c| c.is_ascii_alphabetic()) {
            let pos0 = self.pos;
            while let Some(c) = self.peek() {
                if c.is_ascii_alphanumeric() || c == '_' {
                    self.bump();
                } else {
                    break;
                }
            }
            self.lexeme_dari(pos0)
        } else {
            String::new()
        }
    }

    // ===== String dan karakter =====

    fn read_string(&mut self) -> Token {
        let start = self.span();
        let pos0 = self.pos;
        self.bump(); // '"'
        let mut value = String::new();
        loop {
            match self.peek() {
                None | Some('\n') => {
                    self.diags.error(
                        E_STRING_TIDAK_DITUTUP,
                        "literal string tidak ditutup sebelum akhir baris",
                        start,
                    );
                    break;
                }
                Some('"') => {
                    self.bump();
                    return Token::new(
                        TokenKind::Str { value, raw: false },
                        self.lexeme_dari(pos0),
                        start,
                    );
                }
                Some('\\') => {
                    self.bump();
                    if let Some(c) = self.baca_escape() {
                        value.push(c);
                    }
                }
                Some(c) => {
                    value.push(c);
                    self.bump();
                }
            }
        }
        // String bermasalah: tetap kembalikan token agar parser
        // melanjutkan pemulihan.
        Token::new(
            TokenKind::Str { value, raw: false },
            self.lexeme_dari(pos0),
            start,
        )
    }

    /// String mentah `r"..."` atau `r#"..."#` tanpa pemrosesan escape.
    fn read_raw_string(&mut self) -> Token {
        let start = self.span();
        let pos0 = self.pos;
        self.bump(); // 'r'
        let mut pagar = 0usize;
        while self.peek() == Some('#') {
            pagar += 1;
            self.bump();
        }
        if self.peek() != Some('"') {
            self.diags.error(
                E_STRING_TIDAK_DITUTUP,
                "diduga '\"' setelah awalan string mentah 'r#...'",
                start,
            );
            return Token::new(
                TokenKind::Str {
                    value: String::new(),
                    raw: true,
                },
                self.lexeme_dari(pos0),
                start,
            );
        }
        self.bump(); // '"'
        let mut value = String::new();
        loop {
            match self.peek() {
                None => {
                    self.diags
                        .error(E_STRING_TIDAK_DITUTUP, "string mentah tidak ditutup", start);
                    break;
                }
                Some('"') => {
                    // Tutup hanya jika diikuti jumlah '#' yang sama.
                    let mut k = 1usize;
                    while k <= pagar && self.peek_at(k) == Some('#') {
                        k += 1;
                    }
                    if k == pagar + 1 {
                        self.bump();
                        for _ in 0..pagar {
                            self.bump();
                        }
                        return Token::new(
                            TokenKind::Str { value, raw: true },
                            self.lexeme_dari(pos0),
                            start,
                        );
                    }
                    value.push('"');
                    self.bump();
                }
                Some(c) => {
                    value.push(c);
                    self.bump();
                }
            }
        }
        Token::new(
            TokenKind::Str { value, raw: true },
            self.lexeme_dari(pos0),
            start,
        )
    }

    fn read_char(&mut self) -> Token {
        let start = self.span();
        let pos0 = self.pos;
        self.bump(); // '\''
        let value: Option<char> = match self.peek() {
            None | Some('\n') => {
                self.diags.error(
                    E_CHAR_TAK_VALID,
                    "literal karakter tidak ditutup dengan \"'\"",
                    start,
                );
                None
            }
            Some('\'') => {
                self.bump();
                self.diags.error(
                    E_CHAR_TAK_VALID,
                    "literal karakter kosong '' tidak valid",
                    start,
                );
                None
            }
            Some('\\') => {
                self.bump();
                self.baca_escape()
            }
            Some(c) => {
                self.bump();
                Some(c)
            }
        };
        if let Some(v) = value {
            if self.peek() == Some('\'') {
                self.bump();
            } else {
                let petunjuk = if v.is_alphabetic() {
                    " (catatan: sintaks lifetime akan tersedia pada Fase 5)"
                } else {
                    ""
                };
                self.diags.error(
                    E_CHAR_TAK_VALID,
                    format!(
                        "literal karakter harus tepat satu karakter dan ditutup dengan \"'\"{}",
                        petunjuk
                    ),
                    start,
                );
            }
        }
        Token::new(
            TokenKind::Char {
                value: value.unwrap_or('\0'),
            },
            self.lexeme_dari(pos0),
            start,
        )
    }

    /// Baca satu escape setelah tanda `\`. Kembalikan karakter hasil
    /// dekode, atau `None` (dengan diagnostik) jika escape tidak valid.
    fn baca_escape(&mut self) -> Option<char> {
        let span = self.span();
        let Some(c) = self.bump() else {
            self.diags.error(
                E_ESCAPE_TAK_VALID,
                "escape tidak lengkap di akhir berkas",
                span,
            );
            return None;
        };
        let ch = match c {
            'n' => '\n',
            'r' => '\r',
            't' => '\t',
            '0' => '\0',
            '\\' => '\\',
            '"' => '"',
            '\'' => '\'',
            'u' => {
                if self.peek() != Some('{') {
                    self.diags
                        .error(E_ESCAPE_TAK_VALID, "diduga '{' setelah escape \\u", span);
                    return None;
                }
                self.bump();
                let mut hex = String::new();
                while let Some(h) = self.peek() {
                    if h.is_ascii_hexdigit() {
                        hex.push(h);
                        self.bump();
                    } else {
                        break;
                    }
                }
                if hex.is_empty() || hex.len() > 6 {
                    self.diags.error(
                        E_ESCAPE_TAK_VALID,
                        "escape \\u{...} membutuhkan 1-6 digit heksadesimal",
                        span,
                    );
                }
                if self.peek() != Some('}') {
                    self.diags.error(
                        E_ESCAPE_TAK_VALID,
                        "diduga '}' untuk menutup escape \\u{...}",
                        span,
                    );
                    return None;
                }
                self.bump();
                match u32::from_str_radix(&hex, 16).ok().and_then(char::from_u32) {
                    Some(ch) => ch,
                    None => {
                        self.diags.error(
                            E_ESCAPE_TAK_VALID,
                            format!("nilai unicode U+{} bukan karakter yang valid", hex),
                            span,
                        );
                        return None;
                    }
                }
            }
            lain => {
                self.diags.error(
                    E_ESCAPE_TAK_VALID,
                    format!("escape '\\{}' tidak dikenal", lain),
                    span,
                );
                return None;
            }
        };
        Some(ch)
    }

    // ===== Operator dan tanda baca =====

    fn read_operator(&mut self) -> Option<Token> {
        let start = self.span();
        let pos0 = self.pos;
        let c = self.peek()?;

        use TokenKind::*;
        let kind = match c {
            '+' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    PlusEq
                } else {
                    Plus
                }
            }
            '*' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    StarEq
                } else {
                    Star
                }
            }
            '/' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    SlashEq
                } else {
                    Slash
                }
            }
            '%' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    PercentEq
                } else {
                    Percent
                }
            }
            '-' => {
                if self.peek2() == Some('>') {
                    self.bump();
                    Arrow
                } else if self.peek2() == Some('=') {
                    self.bump();
                    MinusEq
                } else {
                    Minus
                }
            }
            '=' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    EqEq
                } else if self.peek2() == Some('>') {
                    self.bump();
                    FatArrow
                } else {
                    Assign
                }
            }
            '!' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    NotEq
                } else {
                    Not
                }
            }
            '<' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    LtEq
                } else {
                    Lt
                }
            }
            '>' => {
                if self.peek2() == Some('=') {
                    self.bump();
                    GtEq
                } else {
                    Gt
                }
            }
            '&' => {
                if self.peek2() == Some('&') {
                    self.bump();
                    AndAnd
                } else {
                    Amp
                }
            }
            '|' => {
                if self.peek2() == Some('|') {
                    self.bump();
                    OrOr
                } else {
                    Pipe
                }
            }
            '.' => {
                if self.peek2() == Some('.') {
                    self.bump();
                    if self.peek2() == Some('=') {
                        self.bump();
                        DotDotEq
                    } else if self.peek2() == Some('.') {
                        self.bump();
                        Ellipsis
                    } else {
                        DotDot
                    }
                } else {
                    Dot
                }
            }
            ':' => {
                if self.peek2() == Some(':') {
                    self.bump();
                    ColonColon
                } else {
                    Colon
                }
            }
            '(' => LParen,
            ')' => RParen,
            '{' => LBrace,
            '}' => RBrace,
            '[' => LBracket,
            ']' => RBracket,
            ',' => Comma,
            ';' => Semi,
            _ => return None,
        };
        self.bump(); // karakter pertama (atau karakter sisa operator dua-tiga huruf)
        Some(Token::new(kind, self.lexeme_dari(pos0), start))
    }
}

/// Cari kata kunci berdasarkan teks pengidentifikasi.
fn kata_kunci(teks: &str) -> Option<TokenKind> {
    use TokenKind::*;
    let k = match teks {
        "fn" => FnKw,
        "let" => LetKw,
        "mut" => MutKw,
        "const" => ConstKw,
        "if" => IfKw,
        "else" => ElseKw,
        "while" => WhileKw,
        "loop" => LoopKw,
        "for" => ForKw,
        "in" => InKw,
        "break" => BreakKw,
        "continue" => ContinueKw,
        "return" => ReturnKw,
        "extern" => ExternKw,
        "struct" => StructKw,
        "enum" => EnumKw,
        "impl" => ImplKw,
        "match" => MatchKw,
        "mod" => ModKw,
        "pub" => PubKw,
        "use" => UseKw,
        "self" => SelfKw,
        "true" => TrueKw,
        "false" => FalseKw,
        _ => {
            return if KATA_KUNCI_CADANGAN.contains(&teks) {
                Some(TokenKind::Reserved(teks.to_string()))
            } else {
                None
            };
        }
    };
    Some(k)
}

// ============================================================
// Pengujian
// ============================================================

#[cfg(test)]
mod tests {
    use super::*;
    use crate::token::{IntSuffix, TokenKind as TK};

    fn kinds(sumber: &str) -> Vec<TokenKind> {
        tokenize(sumber).0.into_iter().map(|t| t.kind).collect()
    }

    fn diagnostik(sumber: &str) -> Diagnostics {
        tokenize(sumber).1
    }

    #[test]
    fn berkas_kosong_hanya_eof() {
        assert_eq!(kinds(""), vec![TK::Eof]);
        assert!(diagnostik("").is_empty());
    }

    #[test]
    fn bom_utf8_dilewati() {
        assert_eq!(kinds("\u{feff}fn main() {}")[0], TK::FnKw);
        assert!(diagnostik("\u{feff}fn main() {}").is_empty());
    }

    #[test]
    fn semua_kata_kunci_aktif() {
        let src = "fn let mut const if else while loop for in break continue return true false";
        let hasil = kinds(src);
        assert_eq!(
            hasil,
            vec![
                TK::FnKw,
                TK::LetKw,
                TK::MutKw,
                TK::ConstKw,
                TK::IfKw,
                TK::ElseKw,
                TK::WhileKw,
                TK::LoopKw,
                TK::ForKw,
                TK::InKw,
                TK::BreakKw,
                TK::ContinueKw,
                TK::ReturnKw,
                TK::TrueKw,
                TK::FalseKw,
                TK::Eof,
            ]
        );
    }

    #[test]
    fn kata_kunci_cadangan() {
        assert_eq!(kinds("struct"), vec![TK::StructKw, TK::Eof]);
        assert_eq!(kinds("match"), vec![TK::MatchKw, TK::Eof]);
        for kw in ["trait", "Self", "crate", "where"] {
            assert_eq!(
                kinds(kw),
                vec![TK::Reserved(kw.into()), TK::Eof],
                "kata kunci {}",
                kw
            );
        }
    }

    #[test]
    fn pengidentifikasi() {
        assert_eq!(
            kinds("nama _p _1 dzeckc Panjang123"),
            vec![
                TK::Ident("nama".into()),
                TK::Ident("_p".into()),
                TK::Ident("_1".into()),
                TK::Ident("dzeckc".into()),
                TK::Ident("Panjang123".into()),
                TK::Eof,
            ]
        );
        // 'r' biasa tetap pengidentifikasi.
        assert_eq!(kinds("radius"), vec![TK::Ident("radius".into()), TK::Eof]);
    }

    #[test]
    fn pengidentifikasi_non_ascii_ditolak() {
        let d = diagnostik("namaé = 1;");
        assert!(d.has_errors());
        assert!(d.has_code(E_IDENT_NON_ASCII));
    }

    #[test]
    fn seluruh_operator_dan_tanda_baca() {
        assert_eq!(
            kinds("+ - * / % == != < > <= >= && || ! = & .. ..= -> :: : . , ; ( ) { } [ ]"),
            vec![
                TK::Plus,
                TK::Minus,
                TK::Star,
                TK::Slash,
                TK::Percent,
                TK::EqEq,
                TK::NotEq,
                TK::Lt,
                TK::Gt,
                TK::LtEq,
                TK::GtEq,
                TK::AndAnd,
                TK::OrOr,
                TK::Not,
                TK::Assign,
                TK::Amp,
                TK::DotDot,
                TK::DotDotEq,
                TK::Arrow,
                TK::ColonColon,
                TK::Colon,
                TK::Dot,
                TK::Comma,
                TK::Semi,
                TK::LParen,
                TK::RParen,
                TK::LBrace,
                TK::RBrace,
                TK::LBracket,
                TK::RBracket,
                TK::Eof,
            ]
        );
    }

    #[test]
    fn integer_desimal() {
        assert_eq!(
            kinds("42 22 1_000_000"),
            vec![
                TK::Int {
                    value: 42,
                    suffix: None
                },
                TK::Int {
                    value: 22,
                    suffix: None
                },
                TK::Int {
                    value: 1_000_000,
                    suffix: None
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn integer_dengan_akhiran() {
        assert_eq!(
            kinds("22i32 10u8 5usize"),
            vec![
                TK::Int {
                    value: 22,
                    suffix: Some(IntSuffix::I32)
                },
                TK::Int {
                    value: 10,
                    suffix: Some(IntSuffix::U8)
                },
                TK::Int {
                    value: 5,
                    suffix: Some(IntSuffix::Usize)
                },
                TK::Eof,
            ]
        );
        // Akhiran float pada bilangan bulat -> float.
        assert_eq!(
            kinds("10f64"),
            vec![
                TK::Float {
                    value: 10.0,
                    suffix: Some(crate::token::FloatSuffix::F64)
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn integer_radix() {
        assert_eq!(
            kinds("0xFF 0o17 0b1010"),
            vec![
                TK::Int {
                    value: 255,
                    suffix: None
                },
                TK::Int {
                    value: 15,
                    suffix: None
                },
                TK::Int {
                    value: 10,
                    suffix: None
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn integer_radix_tanpa_digit() {
        let d = diagnostik("let x = 0x;");
        assert!(d.has_code(E_DIGIT_BASIS_KURANG));
    }

    #[test]
    fn digit_radix_salah() {
        let d = diagnostik("0b102");
        assert!(d.has_code(E_DIGIT_BASIS_SALAH));
    }

    #[test]
    fn integer_terlalu_besar() {
        let d = diagnostik("99999999999999999999999");
        assert!(d.has_code(E_INT_TERLALU_BESAR));
    }

    #[test]
    fn akhiran_tidak_dikenal() {
        let d = diagnostik("10xyz");
        assert!(d.has_code(E_AKHIRAN_TAK_VALID));
    }

    #[test]
    #[allow(clippy::approx_constant)] // 3.14 di sini literal uji, bukan konstanta PI.
    fn float_berbagai_bentuk() {
        assert_eq!(
            kinds("3.14 1e10 2.5e-3 0.5"),
            vec![
                TK::Float {
                    value: 3.14,
                    suffix: None
                },
                TK::Float {
                    value: 1e10,
                    suffix: None
                },
                TK::Float {
                    value: 2.5e-3,
                    suffix: None
                },
                TK::Float {
                    value: 0.5,
                    suffix: None
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn float_dengan_akhiran() {
        assert_eq!(
            kinds("1.5f32"),
            vec![
                TK::Float {
                    value: 1.5,
                    suffix: Some(crate::token::FloatSuffix::F32)
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn rentang_bukan_float() {
        // Titik-titik harus dibaca sebagai rentang, bukan pecahan.
        assert_eq!(
            kinds("1..5"),
            vec![
                TK::Int {
                    value: 1,
                    suffix: None
                },
                TK::DotDot,
                TK::Int {
                    value: 5,
                    suffix: None
                },
                TK::Eof,
            ]
        );
        assert_eq!(
            kinds("0..=9"),
            vec![
                TK::Int {
                    value: 0,
                    suffix: None
                },
                TK::DotDotEq,
                TK::Int {
                    value: 9,
                    suffix: None
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn string_dengan_escape() {
        assert_eq!(
            kinds("\"a\\nb\\t\\\\\\\"A\\u{41}\""),
            vec![
                // a + baris-baru + b + tab + backslash + kutip + 'A' + 'A' (\u{41})
                TK::Str {
                    value: "a\nb\t\\\"AA".into(),
                    raw: false
                },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn string_tidak_ditutup() {
        let d = diagnostik("\"abc");
        assert!(d.has_code(E_STRING_TIDAK_DITUTUP));
        // Baris baru juga menutup paksa string.
        assert!(diagnostik("\"abc\ndef").has_code(E_STRING_TIDAK_DITUTUP));
    }

    #[test]
    fn escape_tidak_valid() {
        assert!(diagnostik("\"\\q\"").has_code(E_ESCAPE_TAK_VALID));
        assert!(diagnostik("\"\\u{}\"").has_code(E_ESCAPE_TAK_VALID));
        assert!(diagnostik("\"\\u{ZZ}\"").has_code(E_ESCAPE_TAK_VALID));
    }

    #[test]
    fn string_mentah_sederhana() {
        assert_eq!(
            kinds("r\"abc\""),
            vec![
                TK::Str {
                    value: "abc".into(),
                    raw: true
                },
                TK::Eof
            ]
        );
        // Escape tidak diproses pada string mentah.
        assert_eq!(
            kinds("r\"a\\nb\""),
            vec![
                TK::Str {
                    value: "a\\nb".into(),
                    raw: true
                },
                TK::Eof
            ]
        );
    }

    #[test]
    fn string_mentah_dengan_pagar() {
        assert_eq!(
            kinds("r#\"bisa berisi \\\"kutip\\\"\"#"),
            vec![
                TK::Str {
                    value: "bisa berisi \\\"kutip\\\"".into(),
                    raw: true
                },
                TK::Eof,
            ]
        );
        assert_eq!(
            kinds("r##\"x\"#y\"##"),
            vec![
                TK::Str {
                    value: "x\"#y".into(),
                    raw: true
                },
                TK::Eof
            ]
        );
    }

    #[test]
    fn string_mentah_tidak_ditutup() {
        assert!(diagnostik("r\"abc").has_code(E_STRING_TIDAK_DITUTUP));
        assert!(diagnostik("r#\"abc\"").has_code(E_STRING_TIDAK_DITUTUP));
    }

    #[test]
    fn karakter_berbagai_bentuk() {
        assert_eq!(
            kinds("'a' '\\n' '\\u{1F600}' '\\\\'"),
            vec![
                TK::Char { value: 'a' },
                TK::Char { value: '\n' },
                TK::Char { value: '\u{1F600}' },
                TK::Char { value: '\\' },
                TK::Eof,
            ]
        );
    }

    #[test]
    fn karakter_invalid() {
        assert!(diagnostik("''").has_code(E_CHAR_TAK_VALID));
        assert!(diagnostik("'ab'").has_code(E_CHAR_TAK_VALID));
        assert!(diagnostik("'a").has_code(E_CHAR_TAK_VALID));
    }

    #[test]
    fn komentar_baris() {
        let (tokens, d) = tokenize("let // komentar ini diabaikan\n x");
        assert!(!d.has_errors());
        assert_eq!(
            tokens.iter().map(|t| t.kind.clone()).collect::<Vec<_>>(),
            vec![TK::LetKw, TK::Ident("x".into()), TK::Eof]
        );
    }

    #[test]
    fn komentar_blok_bersarang() {
        let (tokens, d) = tokenize("/* luar /* dalam */ masih luar */ let");
        assert!(!d.has_errors(), "komentar bersarang harus valid");
        assert_eq!(tokens[0].kind, TK::LetKw);
        assert_eq!(tokens[1].kind, TK::Eof);
    }

    #[test]
    fn komentar_blok_tidak_ditutup() {
        assert!(diagnostik("/* abc").has_code(E_KOMENTAR_TIDAK_DITUTUP));
        assert!(diagnostik("/* a /* b */").has_code(E_KOMENTAR_TIDAK_DITUTUP));
    }

    #[test]
    fn karakter_tidak_dikenal() {
        assert!(diagnostik("$").has_code(E_KARAKTER_TAK_DIKENAL));
        assert!(diagnostik("@").has_code(E_KARAKTER_TAK_DIKENAL));
        assert!(diagnostik("`").has_code(E_KARAKTER_TAK_DIKENAL));
        assert!(diagnostik("~").has_code(E_KARAKTER_TAK_DIKENAL));
    }

    #[test]
    fn lexer_melanjutkan_setelah_kesalahan() {
        // Dua kesalahan -> dua diagnostik, pemindaian tetap selesai.
        let d = diagnostik("$ @");
        assert_eq!(d.error_count(), 2);
    }

    #[test]
    fn posisi_token_akurat() {
        let (tokens, _) = tokenize("fn\n  let");
        assert_eq!(tokens[0].span, Span::new(1, 1));
        assert_eq!(tokens[1].span, Span::new(2, 3));
        assert_eq!(tokens[2].span, Span::new(2, 6));
    }

    #[test]
    fn lexeme_tersimpan() {
        let (tokens, _) = tokenize("let 22i32 ..= \"halo\"");
        assert_eq!(tokens[0].lexeme, "let");
        assert_eq!(tokens[1].lexeme, "22i32");
        assert_eq!(tokens[2].lexeme, "..=");
        assert_eq!(tokens[3].lexeme, "\"halo\"");
    }

    #[test]
    fn komentar_dokumentasi_belum_spesial() {
        // /// hanyalah komentar baris biasa pada fase 1.
        let (tokens, d) = tokenize("/// dok\nlet");
        assert!(!d.has_errors());
        assert_eq!(tokens[0].kind, TK::LetKw);
    }
}
