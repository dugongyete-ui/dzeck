//! Pengujian integrasi: seluruh berkas contoh di `examples/`
//! harus lolos lexing + parsing, dan hasil pretty-printer harus
//! dapat di-parse ulang menjadi AST yang identik (round-trip).

use std::fs;
use std::path::PathBuf;

use dzeckc::ast;
use dzeckc::lexer;

/// Kumpulkan semua berkas .dzeck di direktori examples/.
fn daftar_contoh() -> Vec<PathBuf> {
    let dir = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../examples");
    let mut hasil: Vec<PathBuf> = fs::read_dir(&dir)
        .expect("direktori examples harus ada")
        .filter_map(|e| e.ok())
        .map(|e| e.path())
        .filter(|p| p.extension().is_some_and(|x| x == "dzeck"))
        .collect();
    hasil.sort();
    assert!(!hasil.is_empty(), "minimal harus ada satu berkas contoh");
    hasil
}

#[test]
fn semua_contoh_valid_secara_leksikal_dan_sintaksis() {
    for berkas in daftar_contoh() {
        let sumber = fs::read_to_string(&berkas).expect("gagal membaca contoh");
        let (items, diags) = dzeckc::parse_source(&sumber);
        assert!(
            !diags.has_errors(),
            "contoh '{}' seharusnya valid:\n{}",
            berkas.display(),
            diags.render("contoh.dzeck", &sumber)
        );
        assert!(
            !items.is_empty(),
            "contoh '{}' seharusnya punya minimal satu fungsi",
            berkas.display()
        );
    }
}

#[test]
fn pretty_printer_round_trip_idempoten() {
    for berkas in daftar_contoh() {
        let sumber = fs::read_to_string(&berkas).expect("gagal membaca contoh");

        // Parse pertama.
        let (tokens, diags_l) = lexer::tokenize(&sumber);
        assert!(
            !diags_l.has_errors(),
            "lexer gagal pada {}",
            berkas.display()
        );
        let (items1, diags_p1) = dzeckc::parser::parse(tokens);
        assert!(
            !diags_p1.has_errors(),
            "parser gagal pada {}",
            berkas.display()
        );

        // Cetak, parse ulang, cetak lagi.
        let cetakan1 = ast::to_dzeck(&items1);
        let (items2, diags_p2) = dzeckc::parse_source(&cetakan1);
        assert!(
            !diags_p2.has_errors(),
            "hasil cetakan '{}' tidak valid:\n{}\n--- cetakan ---\n{}",
            berkas.display(),
            diags_p2.render("cetakan.dzeck", &cetakan1),
            cetakan1
        );
        let cetakan2 = ast::to_dzeck(&items2);

        assert_eq!(
            cetakan1,
            cetakan2,
            "cetakan '{}' harus idempoten",
            berkas.display()
        );
        // catatan: span pada AST boleh berbeda karena format dinormalkan;
        // kestabilan struktur dibuktikan oleh kesamaan cetakan di atas.
    }
}
