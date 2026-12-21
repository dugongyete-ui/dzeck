//! Pengujian integrasi: berkas yang sengaja salah harus
//! menghasilkan diagnostik dengan kode yang tepat (regresi).

use std::fs;
use std::path::PathBuf;

fn baca_salah() -> String {
    let berkas = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/berkas/contoh_salah.dzeck");
    fs::read_to_string(&berkas).expect("berkas contoh salah harus ada")
}

#[test]
fn contoh_salah_ditolak_dengan_kode_tepat() {
    let sumber = baca_salah();
    let (items, diags) = dzeckc::parse_source(&sumber);

    assert!(
        diags.has_errors(),
        "kode salah harus menghasilkan diagnostik"
    );
    // ';' hilang setelah 'let x: i32 = 5'.
    assert!(
        diags.has_code("E0102"),
        "harus ada E0102 (';'):\n{}",
        diags.render("contoh_salah.dzeck", &sumber)
    );
    // 'struct' adalah kata kunci cadangan.
    assert!(
        diags.has_code("E0103"),
        "harus ada E0103 (kata kunci cadangan):\n{}",
        diags.render("contoh_salah.dzeck", &sumber)
    );

    // Pemulihan: fungsi main tetap terbentuk meski ada kesalahan.
    assert!(!items.is_empty());
}

#[test]
fn diagnostik_menampilkan_potongan_kode() {
    let sumber = baca_salah();
    let (_, diags) = dzeckc::parse_source(&sumber);
    let teks = diags.render("contoh_salah.dzeck", &sumber);
    assert!(teks.contains("error[E0102]"), "tampilan:\n{teks}");
    assert!(
        teks.contains("--> contoh_salah.dzeck:8:5"),
        "tampilan:\n{teks}"
    );
    assert!(teks.contains("let y: i32 = 10;"), "tampilan:\n{teks}");
    assert!(teks.contains("let trait: i32 = 1;"), "tampilan:\n{teks}");
    assert!(teks.contains('^'));
}
