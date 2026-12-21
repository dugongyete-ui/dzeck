//! Pengujian integrasi Fase 2: seluruh contoh harus lolos semantic
//! analysis + type checking, dan berkas yang salah makna harus
//! ditolak dengan kode diagnostik E02xx yang tepat.

use std::fs;
use std::path::PathBuf;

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
fn semua_contoh_valid_secara_semantik() {
    for berkas in daftar_contoh() {
        let sumber = fs::read_to_string(&berkas).expect("gagal membaca contoh");
        let (_items, diags) = dzeckc::check_source(&sumber);
        assert!(
            !diags.has_errors(),
            "contoh '{}' seharusnya valid semantik:\n{}",
            berkas.display(),
            diags.render("contoh.dzeck", &sumber)
        );
    }
}

#[test]
fn contoh_salah_semantik_ditolak_dengan_kode_tepat() {
    let berkas =
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("tests/berkas/contoh_salah_semantik.dzeck");
    let sumber = fs::read_to_string(&berkas).expect("gagal membaca berkas uji");

    // Sintaksnya sah: tahap Fase 1 harus bersih.
    let (_items, diags_parse) = dzeckc::parse_source(&sumber);
    assert!(!diags_parse.has_errors(), "sintaks contoh ini memang sah");

    // Maknanya salah: tiga kesalahan semantik yang berbeda.
    let (_items, diags) = dzeckc::check_source(&sumber);
    assert!(diags.has_errors());
    assert!(
        diags.has_code("E0205"),
        "String diisi angka: {:?}",
        diags.items()
    );
    assert!(
        diags.has_code("E0206"),
        "penugasan tanpa mut: {:?}",
        diags.items()
    );
    assert!(
        diags.has_code("E0201"),
        "variabel tak terdefinisi: {:?}",
        diags.items()
    );

    let tampilan = diags.render("contoh_salah_semantik.dzeck", &sumber);
    assert!(tampilan.contains("error[E0205]"));
    assert!(tampilan.contains("--> contoh_salah_semantik.dzeck:"));
}
