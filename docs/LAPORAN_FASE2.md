# Laporan Fase 2 — Semantic Analyzer + Type Checker DZECK

Tanggal: 2026-12-21 · Versi: dzeckc 0.2.0 · Status: **SELESAI**

## 1. Ringkasan

Fase 2 menambahkan tahap semantik di atas fondasi Fase 1: compiler
kini menolak program yang sintaksnya sah tetapi maknanya salah,
misalnya `let nama: String = 22;`, mengubah variabel tanpa `mut`,
memakai variabel sebelum diisi, atau memanggil fungsi dengan
argumen yang salah. Seluruhnya diimplementasikan dalam Rust sebagai
bootstrap sementara, tanpa dependensi eksternal, dan diuji dengan
136 pengujian yang seluruhnya lulus tanpa warning.

Pada hari yang sama roadmap disusun ulang mengikuti visi pemilik
proyek, **murni + universal** (lihat `docs/ROADMAP.md` dan
`docs/KATALOG_KOMPATIBILITAS.md`): inti DZECK 100% murni melalui
self-hosting pada Fase 6, interoperabilitas dengan semua bahasa
bertahap pada Fase 3 dan 7–9.

## 2. Yang dibangun

| Berkas | Perubahan |
|--------|-----------|
| `compiler/src/semantic.rs` | Baru: semantic analyzer + type checker, diagnostik E0201–E0215/W0201–W0202, 44 unit test |
| `compiler/src/ast.rs` | `Stmt::Expr` mencatat `has_semi` (ekor bernilai vs nilai dibuang); pretty-printer mempertahankan `;` asli |
| `compiler/src/parser.rs` | Mengisi `has_semi`; dua warning lama di helper tes dibersihkan |
| `compiler/src/lib.rs` | Pipeline `check_source` (lex → parse → semantic), 3 tes pipeline baru |
| `compiler/src/main.rs` | CLI menjalankan tahap semantik; peringatan tampil tanpa menggagalkan; `--ast` mencetak hanya kode DZECK ke stdout |
| `compiler/tests/semantik.rs` + berkas uji | Integrasi: semua contoh valid semantik; contoh salah makna ditolak E0201/E0205/E0206 |
| `examples/alur_kendali.dzeck` | `let i` → `let mut i` agar sah menurut aturan mutabilitas |
| `docs/ROADMAP.md`, `docs/KATALOG_KOMPATIBILITAS.md` | Roadmap murni + universal dan katalog 280 entri |
| `docs/GRAMMAR.md` | Bagian 9: aturan semantik dan kode diagnostik Fase 2 |

## 3. Aturan yang ditegakkan

- Tabel simbol per blok; deklarasi ganda satu lingkup ditolak,
  bayangan (shadow) di lingkup dalam diizinkan; variabel/fungsi
  tak terdefinisi ditolak.
- Mutabilitas: hanya `let mut` yang dapat diubah sesudah terisi;
  pengisian pertama variabel belum terisi selalu boleh; parameter,
  variabel `for`, dan `const` tidak dapat diubah; inisialisasi
  `const` wajib ekspresi konstanta.
- Definite assignment: variabel wajib terisi sebelum dipakai,
  termasuk analisis pengisian di cabang `if`/`else` (kedua cabang
  menjamin, satu cabang/perulangan tidak).
- Tipe primitif lengkap (`i8`..`i128`, `u8`..`u128`, `isize`,
  `usize`, `f32`, `f64`, `bool`, `char`, `String`, unit), inferensi
  `let` tanpa anotasi, pelebaran numerik aman (`i32 + i64 -> i64`),
  literal menyesuaikan tipe yang diduga dan diperiksa rentangnya
  (termasuk batas negatif seperti `-128` untuk `i8`).
- Operator dan kondisi diperiksa tipenya; cabang `if`/`else`
  sebagai nilai wajib bertipe cocok.
- Fungsi: jumlah/tipe argumen, tipe kembalian, kewajiban
  mengembalikan nilai di semua jalur, ekspresi ekor sebagai nilai,
  dan kewajiban `fn main()` tanpa parameter/nilai kembalian.
- Builtin `print`/`println`: tepat satu argumen primitif/`String`,
  namanya dicadangkan.
- `break`/`continue` hanya di dalam perulangan; `for` hanya
  mengiterasi rentang bilangan bulat.
- Peringatan variabel/parameter/konstanta tak terpakai (W0201) dan
  fungsi tak pernah dipanggil (W0202).

## 4. Hasil pengujian

```
running 129 tests ... ok (unit: 82 lama + 44 semantic + 3 pipeline)
running 2 tests ... ok (integrasi contoh valid + round-trip)
running 2 tests ... ok (integrasi contoh salah sintaks)
running 2 tests ... ok (integrasi semantik)
running 1 test  ... ok (doctest)
TOTAL: 136 lulus, 0 gagal, 0 warning
```

Verifikasi CLI: kelima contoh di `examples/` lolos pemeriksaan
leksikal, sintaksis, dan semantik (satu peringatan jujur:
variabel `baris` di `tipe_dan_string.dzeck` tidak pernah dipakai);
berkas salah semantik ditolak dengan exit code 1 dan tiga
diagnostik tepat (E0205, E0206, E0201); `--ast` menghasilkan kode
DZECK murni di stdout.

## 5. Yang BELUM tersedia (tidak diklaim)

- Pembangkitan kode/executable dan `print` yang benar-benar
  mencetak — Fase 3. Program DZECK belum dapat dijalankan.
- Struct, enum, `match`, metode, field, indeks, koleksi, modul —
  Fase 4 (pemakaiannya kini ditolak E0212).
- Ownership/borrowing dan standard library — Fase 5. DZECK belum
  memory-safe.
- Self-hosting (inti 100% murni) — Fase 6. Compiler saat ini masih
  bootstrap Rust.
- Interoperabilitas bahasa lain (FFI, runtime, frontend sumber) —
  fondasi ABI/FFI C pada Fase 3, perluasan pada Fase 7–9.

## 6. Rencana Fase 3 — Codegen native + fondasi universal

1. DZECK IR sederhana dari AST yang sudah lolos semantik.
2. Backend native sendiri (Linux x86-64 lebih dulu): fungsi,
   variabel lokal, aritmetika, percabangan, perulangan, pemanggilan,
   string literal, dan `print`/`println` nyata melalui syscall.
3. ABI stabil dan FFI C dasar: memanggil fungsi library C dari
   DZECK dan sebaliknya — pintu universal tingkat pertama.
4. Pengujian: program contoh dikompilasi menjadi executable dan
   keluarannya diverifikasi.

## 7. Addendum 0.2.1 — pengujian menyeluruh

Atas permintaan pemilik proyek, seluruh permukaan compiler diuji
ulang: `cargo test` debug dan release, warnings-as-errors, clippy
(`--all-targets -D warnings`), rustfmt, semua mode CLI, kasus tepi
(berkas kosong, BOM, CRLF, biner non-UTF8, argumen salah), 3.279
kasus fuzz mutasi/token-soup/unicode (tanpa panic/hang), dan masukan
ekstrem. Ditemukan dan diperbaiki: stack overflow pada kode
bersarang/rantai operator sangat dalam (kini E0104 dengan batas
256/512), render diagnostik kuadratik pada baris raksasa
(982 MB/22 detik menjadi 1,3 MB/0,2 detik pada kasus uji 5.000
fungsi), penolakan BOM UTF-8, dan `loop`/`while true` yang pasti
return belum diakui. Total pengujian menjadi 141, seluruhnya lulus
tanpa warning dan bersih clippy.
