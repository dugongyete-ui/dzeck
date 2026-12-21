# Laporan Fase 1 — Fondasi Bahasa DZECK

Tanggal: 2026-12-21 · Versi: dzeckc 0.1.0 · Status: **SELESAI**

## 1. Ringkasan

Fase 1 membangun fondasi compiler DZECK: sistem token, lexer, AST,
parser, dan mesin diagnostik — semuanya diimplementasikan dalam Rust,
**tanpa satu pun dependensi eksternal**, dan diuji dengan 87 pengujian
yang seluruhnya lulus. Contoh program dari spesifikasi proyek ter-parse
apa adanya tanpa perubahan.

## 2. Lingkungan pengembangan

| Komponen | Versi | Status |
|----------|-------|--------|
| rustc | 1.100.1 (2026-11-25) | terpasang |
| cargo | 1.100.1 (2026-11-05) | terpasang |
| git | 2.47.3 | terpasang |
| cc (linker) | GCC 14.2.0 (Debian) | terpasang |
| LLVM | — | **belum terpasang** |

LLVM tidak dibutuhkan untuk fase 1 dan baru wajib terpasang pada
Fase 3 (codegen native). Keberadaannya diperiksa dengan `llvm-config`
dan tidak ditemukan — ini dicatat secara jujur, bukan disembunyikan.

## 3. Berkas yang dibuat dan fungsi setiap modul

| Berkas | Fungsi |
|--------|--------|
| `Cargo.toml` (root) | Workspace Cargo; anggota: `compiler` |
| `compiler/Cargo.toml` | Crate `dzeckc` (lib + bin), tanpa dependensi |
| `compiler/src/token.rs` | Jenis token (70+ varian), `Span` baris-kolom, akhiran tipe, kata kunci aktif + 23 cadangan, deskripsi token untuk diagnostik |
| `compiler/src/lexer.rs` | Pemindaian karakter → token: seluruh literal, string mentah `r#"..."#`, komentar blok bersarang, deteksi rentang vs float, posisi presisi, pemindaian lanjut setelah kesalahan |
| `compiler/src/ast.rs` | Struktur AST (fungsi, 9 jenis pernyataan, 15 bentuk ekspresi, 5 literal) + pretty-printer AST → kode DZECK yang idempoten |
| `compiler/src/parser.rs` | Recursive descent penuh grammar fase 1: presedensi 11 tingkat, if-ekspresi, blok-ekspresi, rentang, pemulihan mode-panik, penanganan kata kunci cadangan |
| `compiler/src/diagnostics.rs` | Kumpulan diagnostik + render gaya rustc: kode, posisi, potongan baris, penunjuk `^`, ringkasan |
| `compiler/src/lib.rs` | Pipeline fase 1 (`parse_source`) + dokumen crate |
| `compiler/src/main.rs` | CLI `dzeckc`: `--version`, `--help`, `--lex-only`, `--ast`, kode keluar 0/1/2 |
| `compiler/tests/parse_examples.rs` | Integrasi: seluruh contoh valid + round-trip pretty-printer idempoten |
| `compiler/tests/contoh_salah.rs` + `tests/berkas/contoh_salah.dzeck` | Integrasi regresi: kode salah ditolak dengan kode diagnostik tepat |
| `examples/hello.dzeck` | Contoh persis dari spesifikasi proyek |
| `examples/fungsi.dzeck` | Fungsi, parameter, tipe kembalian, pemanggilan bersarang |
| `examples/aritmetika.dzeck` | Operator, presedensi, literal hex/oktal/biner/eksponen |
| `examples/alur_kendali.dzeck` | if/else-if/else, while, loop, for, break, continue, if sebagai ekspresi |
| `examples/tipe_dan_string.dzeck` | String escape, string mentah, karakter unicode, const, let tanpa nilai awal |
| `docs/GRAMMAR.md` | Spesifikasi grammar EBNF resmi + tabel presedensi + kode diagnostik |
| `README.md`, `CHANGELOG.md`, `LICENSE` | Pengantar proyek, catatan perubahan, lisensi MIT |

## 4. Perintah instalasi (lingkungan)

```bash
# Rust + Cargo (profil minimal)
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal
source "$HOME/.cargo/env"

# (Fase 3 nanti) LLVM untuk backend
# Debian/Ubuntu: sudo apt install llvm-dev clang
```

## 5. Perintah build

```bash
cd DZECK
cargo build              # debug: lib + binary dzeckc
cargo build --release    # teroptimasi
./target/release/dzeckc --version
# dzeckc 0.1.0 (DZECK — Fase 1: lexer, parser, AST)
```

## 6. Perintah pengujian

```bash
cargo test               # seluruh 87 pengujian
cargo test --lib         # hanya unit test modul
cargo test --test parse_examples     # integrasi contoh
cargo test --test contoh_salah       # integrasi regresi
```

## 7. Hasil pengujian

```
running 82 tests ... test result: ok. 82 passed; 0 failed   (unit, lib)
running 2 tests  ... test result: ok. 2 passed; 0 failed     (integrasi contoh valid)
running 2 tests  ... test result: ok. 2 passed; 0 failed     (integrasi kode salah)
running 1 test   ... test result: ok. 1 passed; 0 failed    (doctest)
TOTAL: 87 lulus, 0 gagal
```

Rincian per modul: lexer 32, parser 34, token 6, diagnostik 4,
AST 3, pipeline 3, integrasi 4, doctest 1.

Pengujian mencakup: seluruh jenis token dan posisinya; semua bentuk
literal termasuk kasus sulit (`1..5` vs `1.5`, `0b102`, string mentah
bertingkat pagar, escape `\u{1F600}`); presedensi dan asosiativitas
operator; pemanggilan/metode/field/indeks; penugasan berantai;
if-ekspresi bertingkat; blok-ekspresi; rentang terbuka; pemulihan
kesalahan (AST tetap terbentuk setelah `;` hilang); penolakan kata
kunci cadangan; dan **round-trip**: parse → cetak → parse menghasilkan
cetakan dan struktur AST identik untuk seluruh berkas contoh.

## 8. Fitur yang sudah berhasil (teruji)

- Lexer: kata kunci aktif + cadangan, pengidentifikasi ASCII,
  integer desimal/hex/oktal/biner dengan `_` dan akhiran tipe,
  float dengan eksponen dan akhiran, string escape, string mentah,
  karakter (termasuk unicode), komentar baris dan blok bersarang,
  seluruh operator/tanda baca fase 1, posisi baris-kolom presisi.
- Parser: fungsi dengan parameter (koma buntut diizinkan) dan tipe
  kembalian; `let` (mut, tipe opsional, nilai awal opsional);
  `const`; `if`/`else if`/`else` sebagai **ekspresi**; `while`,
  `loop`, `for-in-rentang`, `break`, `continue`, `return`;
  ekspresi lengkap 11 tingkat presedensi; pemanggilan, metode,
  field, indeks; penugasan; rentang `..`/`..=`/terbuka; blok dan
  if sebagai pernyataan tanpa `;`; ekspresi ekor blok.
- Diagnostik: kode E0001–E0011 (lexer) dan E0101–E0103 (parser),
  tampilan potongan kode + penunjuk `^`, beberapa kesalahan dalam
  satu jalan, pemulihan parsing.
- Pretty-printer AST → kode DZECK (dipakai `--ast`), idempoten dan
  diuji round-trip.
- CLI `dzeckc` dengan `--version`, `--help`, `--lex-only`, `--ast`,
  kode keluar 0/1/2 yang konsisten.

## 9. Fitur yang BELUM tersedia (tidak diklaim)

- Semantic analysis, pemeriksaan tipe, type inference — Fase 2/4.
- Kompilasi native, DZECK IR, LLVM, linker, executable — Fase 3.
- Struct, enum, generic, trait, pattern matching — Fase 4.
- Ownership, borrowing, lifetime — Fase 5 (**DZECK belum
  memory-safe**).
- Standard library, runtime — Fase 6.
- Concurrency, async — Fase 7.
- Package manager, formatter, debugger, LSP — Fase 8.
- FFI/ABI, WebAssembly, platform selain Linux x86-64 — Fase 9.
- Self-hosting — Fase 10.
- Operator bitwise, operator majemuk (`+=`), `?`, lifetime,
  tipe generik pada posisi tipe, fungsi bersarang — ditangguhkan
  ke fase yang relevan (lihat GRAMMAR.md bagian 7).

## 10. Keputusan desain penting

1. **`if` adalah ekspresi** (menghasilkan nilai); `while`/`loop`/`for`
   adalah pernyataan — mengikuti filosofi Rust namun dengan identitas
   grammar milik DZECK sendiri.
2. **Kata kunci cadangan sejak fase 1** agar penambahan fitur tidak
   merusak kompatibilitas antarversi.
3. **Ekspresi ekor blok** boleh tanpa `;` (membuka jalan bagi nilai
   blok pada semantic fase 2).
4. **Komentar blok dapat bersarang** — lebih aman untuk menonaktifkan
   kode yang sudah berisi komentar.
5. **Angka pecahan wajib digit di kedua sisi titik** (`1.` dan `.5`
   ditolak) agar tidak ambigu dengan `.` dan `..`.
6. **Tanpa dependensi eksternal** — fondasi compiler sepenuhnya
   mandiri dan mudah diaudit.
7. Nama identifier memakai bahasa Inggris (konvensi ekosistem),
   seluruh komentar/dokumentasi/penamaan publik yang menghadap
   pengguna memakai bahasa Indonesia.
8. `compiler` sementara satu crate dengan modul internal; pemecahan
   menjadi crate terpisah dilakukan ketika komponen fase 2/3 hadir.

## 11. Rencana Fase 2 — Compiler dasar

1. Semantic analyzer: tabel simbol per blok, pengecekan variabel
   ganda/tak terdefinisi, pengecekan jumlah argumen pemanggilan.
2. Type checker dasar: tipe primitif (i8..i64, u8..u64, f32/f64,
   bool, char, String), unifikasi tipe biner (`String + String`,
   `int op int`), konversi implisit yang aman.
3. Definite assignment: `let x;` harus terisi sebelum dipakai.
4. Evaluator/interpreter lintas-ujian (bukan produk akhir — hanya
   untuk memvalidasi semantic) ATAU langsung mulai DZECK IR bila
   LLVM telah terpasang.
5. Ekstensi pengujian: suite program uji + hasil semantic yang
   diharapkan.
