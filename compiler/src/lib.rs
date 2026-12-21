//! # dzeckc — Compiler DZECK
//!
//! Crate ini adalah implementasi referensi compiler DZECK. Fase 1–3
//! mencakup komponen fondasi dan backend native:
//!
//! | Modul          | Tanggung jawab                                    |
//! |----------------|---------------------------------------------------|
//! | [`token`]      | definisi token dan posisi sumber (Span)           |
//! | [`lexer`]      | pemindaian karakter menjadi token                 |
//! | [`ast`]        | Abstract Syntax Tree + pretty-printer             |
//! | [`parser`]     | recursive descent: token menjadi AST              |
//! | [`diagnostics`]| pesan kesalahan bergaya rustc dengan penunjuk `^`  |
//! | [`semantic`]   | semantic analyzer + type checker dasar (Fase 2)     |
//! | [`ir`]         | DZECK IR + lowering AST bertipe (Fase 3)            |
//! | [`codegen`]    | backend native x86-64 + runtime kecil (Fase 3)      |
//!
//! Komponen fase berikutnya — struct/enum/koleksi, ownership/borrow
//! checker, standard library, dan self-hosting — menyusul sesuai
//! peta jalan murni + universal di `docs/ROADMAP.md`.
//!
//! ## Contoh
//!
//! ```
//! let (items, diags) = dzeckc::check_source(
//!     "fn main() { print(\"halo\"); }"
//! );
//! assert!(!diags.has_errors());
//! assert_eq!(items.len(), 1);
//! ```

#![forbid(unsafe_code)]

pub mod assembler;
pub mod ast;
pub mod bindgen;
pub mod codegen;
pub mod diagnostics;
pub mod frontend;
pub mod ir;
pub mod lexer;
pub mod modules;
pub mod parser;
pub mod semantic;
pub mod target;
pub mod token;
pub mod tools;

/// Jalankan tahap Fase 1 terhadap kode sumber: lexing lalu parsing.
///
/// Mengembalikan AST (kosong bila lexing gagal) dan gabungan
/// diagnostik kedua tahap.
pub fn parse_source(sumber: &str) -> (Vec<ast::Item>, diagnostics::Diagnostics) {
    let (tokens, mut diags) = lexer::tokenize(sumber);
    if diags.has_errors() {
        return (Vec::new(), diags);
    }
    let (items, diags_parser) = parser::parse(tokens);
    diags.extend(diags_parser);
    (items, diags)
}

/// Jalankan seluruh tahap Fase 1–2 terhadap kode sumber: lexing,
/// parsing, lalu semantic analysis + type checking.
///
/// Tahap berikutnya hanya berjalan bila tahap sebelumnya bersih dari
/// kesalahan, agar diagnostik tidak beranak dari AST yang rusak.
pub fn check_source(sumber: &str) -> (Vec<ast::Item>, diagnostics::Diagnostics) {
    let (items, mut diags) = parse_source(sumber);
    if diags.has_errors() {
        return (items, diags);
    }
    diags.extend(semantic::check(&items));
    (items, diags)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pipeline_fase_1_program_valid() {
        let (items, diags) = parse_source("fn main() { print(\"halo\"); }");
        assert!(!diags.has_errors());
        assert_eq!(items.len(), 1);
    }

    #[test]
    fn pipeline_fase_1_kesalahan_lexing_menghentikan_parsing() {
        let (items, diags) = parse_source("fn main() { let x = $; }");
        assert!(diags.has_errors());
        assert!(diags.has_code("E0001"));
        assert!(items.is_empty());
    }

    #[test]
    fn pipeline_fase_1_kesalahan_parsing() {
        let (items, diags) = parse_source("fn main() { let x: i32 = 5 }");
        assert!(diags.has_errors());
        assert!(diags.has_code("E0102"));
        assert_eq!(items.len(), 1); // AST tetap terbentuk (pemulihan).
    }

    #[test]
    fn pipeline_fase_2_program_valid() {
        let (_items, diags) = check_source("fn main() { let x: i32 = 42; print(x); }");
        assert!(!diags.has_errors(), "{:?}", diags.items());
    }

    #[test]
    fn pipeline_fase_2_kesalahan_semantik() {
        let (_items, diags) = check_source("fn main() { let x: String = 22; print(x); }");
        assert!(diags.has_errors());
        assert!(diags.has_code("E0205"));
    }

    #[test]
    fn pipeline_fase_2_semantik_dilewati_bila_sintaks_salah() {
        let (_items, diags) = check_source("fn main() { let x: i32 = 5 }");
        assert!(diags.has_code("E0102"));
        assert!(!diags.has_code("E0205"));
    }
}
