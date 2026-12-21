# Laporan Fase 5 — Ownership, Stdlib Inti, Berkas, Argumen CLI

Versi: dzeckc 0.5.0 (2026-12-21)

## Ownership / borrowing

- Tipe heap (`String`, `Vec`, `Map`, `Option`, struct, enum) kini
  ber-semantik **move**: penugasan, argumen fungsi, nilai kembalian,
  field struct, payload enum, dan elemen koleksi memindahkan
  kepemilikan. Memakai variabel sesudah move ditolak `E0501`.
- Pinjaman `&T` dan `&mut T` sebagai tipe parameter/variabel,
  ekspresi `&x` / `&mut x`, dereferensi `*r`, dan auto-deref untuk
  metode/field/indeks/print. Pinjaman `&mut` eksklusif; konflik
  pinjaman dan move selagi dipinjam ditolak `E0502`.
- Memindahkan nilai keluar dari field/indeks/referensi ditolak
  `E0503`; gunakan `.clone()` (salin dalam untuk semua tipe heap).
  Untuk parameter generik `T`, move keluar field/indeks di-clone
  otomatis bila instansnya heap.
- Penerima metode dan iterasi `for` meminjam, tidak memindahkan.
  `Option::unwrap_or` mengonsumsi Option-nya.
- **Drop otomatis**: nilai heap dibebaskan rekursif di akhir
  lingkup, sebelum `return`/`break`/`continue`, dan saat variabel/
  field/indeks ditimpa nilai baru. Flag pemilik runtime mencegah
  bebas ganda sesudah move dan pada cabang bersyarat.

## Standard library inti

Fungsi bawaan (argumen String dipinjam, tidak dipindahkan):

- `args() -> Vec<String>` — argumen CLI termasuk nama program.
- `read_file(path) -> Option<String>`, `write_file(path, isi) -> bool`,
  `append_file(path, isi) -> bool`, `file_exists(path) -> bool`.
- `read_line() -> String` — satu baris stdin tanpa newline.
- `parse_i64(s) -> Option<i64>`, `parse_f64(s) -> Option<f64>`.
- `to_string(x) -> String` untuk numerik/bool/char/String.
- `env_var(nama) -> Option<String>`, `exit(kode)`.
- `abs_i64`, `min_i64`, `max_i64`, `sqrt_f64`, `pow_f64`.

Contoh: `examples/ownership.dzeck`, `examples/berkas.dzeck`.

## Verifikasi

- 179 pengujian lulus (debug dan release), clippy/rustfmt bersih.
- Contoh ownership dan berkas dikompilasi dan dijalankan dengan
  argumen CLI; berkas uji ditulis, ditambah, dan dibaca kembali.

## Batas jujur

- Borrow checker masih sederhana: pinjaman berakhir di akhir
  lingkup tempat ia dibuat (atau sesudah panggilan untuk argumen),
  belum ada lifetime bernama, reborrow berantai, atau pinjaman
  yang disimpan di dalam struct.
- `self` metode adalah pinjaman; mengembalikan field heap dari
  `self` perlu `.clone()`.
- Penggantian nilai lewat `Vec::set`/`Map::insert` pada kunci yang
  sudah ada dan `Map::remove` belum membebaskan nilai lama yang
  tertimpa (kebocoran kecil, bukan bebas ganda).
- Target tetap Linux x86-64, assembler/linker `cc` sementara,
  `i128`/`u128` belum codegen.
- Tersisa 6 fase; berikutnya Fase 6 self-hosting.
