# Roadmap DZECK — Murni + Universal

Disusun ulang 2026-12-21 mengikuti visi pemilik proyek:

1. **Murni** — inti DZECK (compiler, standard library, tools) pada
   akhirnya 100% ditulis dalam DZECK sendiri melalui self-hosting.
   Bahasa bootstrap (saat ini Rust) hanyalah tangga sementara dan
   dibuang setelah self-hosting terbukti.
2. **Universal** — DZECK mendukung dan berinteroperasi dengan semua
   bahasa dan teknologi lain dalam
   [Katalog Kompatibilitas](KATALOG_KOMPATIBILITAS.md) (280 entri,
   247 nama unik, 15 kategori) melalui empat tingkat: native FFI,
   library interoperability, runtime interoperability, dan source
   interoperability.

Prinsip urutan: capai kemurnian inti secepat yang jujur, siapkan
fondasi universal (IR, ABI, FFI) sejak fase codegen, dan bangun
fitur pelengkap setelah inti murni agar pengembangannya sendiri
sudah memakai DZECK.

## Fase

| Fase | Cakupan | Status |
|------|---------|--------|
| 1 | Fondasi bahasa: token, lexer, parser, AST, diagnostik | **SELESAI** (0.1.0) |
| 2 | Semantic analyzer + type checker dasar: tabel simbol, mutabilitas, definite assignment, tipe primitif, builtin `print`/`println`, diagnostik E02xx | **SELESAI** (0.2.0) |
| 3 | Codegen native: DZECK IR, backend native sendiri (Linux x86-64 lebih dulu), executable asli, `print` nyata, ABI stabil + FFI C dasar | **SELESAI** (0.3.0) |
| 4 | Struct, enum, `match`, generic terbatas, koleksi (`Vec`, `Map`, `String` penuh), sistem modul | **SELESAI** (0.4.2) |
| 5 | Manajemen memori (ownership/borrowing), standard library inti, baca-tulis berkas, argumen CLI | **SELESAI** (0.5.0) |
| 6 | Self-hosting subset inti: `selfhost/dzeckc.dzeck` mengompilasi dirinya sendiri | **SELESAI subset** (0.6.0); paritas penuh belum |
| 7 | Universal tingkat 1-2: FFI lengkap dan generator binding | **SELESAI** (0.7.0) |
| 8 | Universal tingkat 3: jembatan runtime Python/JS/JVM/.NET, format data/query | **SELESAI** (0.8.0) |
| 9 | Universal tingkat 4: frontend sumber bahasa lain dan target Windows/macOS/ARM/WebAssembly | **SELESAI** (0.9.0, subset) |
| 10 | Concurrency/async, package manager, formatter, LSP, debugger | **SELESAI** (0.10.0) |
| 11 | Pengujian produksi, stabilisasi, dokumentasi, rilis DZECK 1.0 | **SELESAI** (1.0.0) |

Total tetap 11 fase. Koreksi jujur: kemurnian inti **belum**
tercapai penuh pada Fase 6 — compiler DZECK baru subset inti dan
bootstrap Rust masih compiler lengkap. Paritas self-hosting penuh
(enum/match/impl/generik/Map/modul/FFI/closure/async/HTTP/SQLite,
cek semantik/ownership/drop, stdlib dan tools dalam DZECK) adalah
pekerjaan Tahap 2 berikutnya; Rust baru dibuang setelah paritas
terbukti di CI.

## Catatan kejujuran status

- LLVM tidak lagi menjadi rencana backend utama karena DZECK
  mengejar backend pembangkit kode miliknya sendiri; kalaupun alat
  luar dipakai sementara (misalnya linker sistem pada Fase 3),
  statusnya dicatat sebagai alat bantu sementara, bukan bagian inti.
- "Support semua bahasa" berarti arsitektur disiapkan agar tiap
  bahasa dapat dihubungkan melalui salah satu dari empat tingkat
  kompatibilitas, dikerjakan bertahap menurut prioritas — bukan
  klaim 280 bahasa langsung bekerja sekaligus.
- Sistem operasi dan prosesor berada di luar proyek; yang dikejar
  100% murni adalah seluruh kode proyek DZECK itu sendiri.
