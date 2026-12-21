# Laporan Fase 6 — Self-Hosting

Versi: dzeckc 0.6.0 (2026-12-21)

## Hasil

`selfhost/dzeckc.dzeck` adalah compiler DZECK yang ditulis dalam
DZECK sendiri (sekitar 3.100 baris termasuk runtime assembly yang
ditanam sebagai data): lexer, parser recursive descent, dan
codegen x86-64.

Bukti self-hosting (bootstrap tiga tahap):

1. **Stage1**: `dzeckc` bootstrap (Rust) mengompilasi
   `selfhost/dzeckc.dzeck` menjadi executable.
2. **Stage2**: stage1 mengompilasi `selfhost/dzeckc.dzeck` menjadi
   assembly, dirakit `cc` menjadi executable compiler DZECK murni.
3. **Stage3**: stage2 mengompilasi `selfhost/dzeckc.dzeck` lagi.
   Assembly stage2 dan stage3 **identik byte-per-byte** (`diff`
   kosong) — compiler DZECK mengompilasi dirinya sendiri secara
   stabil.

Stage2 juga mengompilasi dan menjalankan contoh `hello`, `fungsi`,
`alur_kendali`, `ownership`, dan `berkas` dengan keluaran benar.

Cara membangun:

```sh
dzeckc selfhost/dzeckc.dzeck -o dzeckc-stage1
./dzeckc-stage1 selfhost/dzeckc.dzeck stage2.s
cc stage2.s -o dzeckc-dzeck -lm
./dzeckc-dzeck program.dzeck program.s
cc program.s -o program -lm
```

## Cakupan compiler DZECK

Subset inti: `fn`, `struct`, `let`/`mut`, `if`/`else`, `while`,
`loop`, `for` rentang dan iterasi Vec/String, `return`/`break`/
`continue`, integer/float/bool/char/String, `Vec`, `Option`,
borrow `&`/`&mut`, metode bawaan String/Vec/Option, dan stdlib
`args`/berkas/`read_line`/`parse_*`/`to_string`/`chars`/`join`/
`env_var`/`exit`/matematika.

Dua fungsi stdlib baru ditambahkan untuk kebutuhan compiler:
`chars(String) -> Vec<char>` (akses karakter O(1)) dan
`join(Vec<String>, pemisah) -> String` (penggabungan efisien).

## Batas jujur

- Compiler DZECK belum mencakup seluruh bahasa: belum ada
  `enum`/`match`, `impl`/metode pengguna, generik pengguna,
  `Map`, modul multi-berkas, FFI `extern`, dan pemeriksaan
  semantik/ownership (program salah dapat menghasilkan assembly
  salah, bukan diagnostik rapi). Compiler bootstrap Rust masih
  menjadi compiler lengkapnya; membuang Rust sepenuhnya menunggu
  compiler DZECK mencapai paritas fitur (pekerjaan lanjutan,
  sejalan Fase 7-9).
- Kode hasil compiler DZECK tidak melakukan drop (memori bocor
  selama proses berjalan, aman untuk program berumur pendek).
- Assembler/linker masih `cc` sistem sebagai alat bantu sementara.
- Target tetap Linux x86-64.

Tersisa 5 fase; berikutnya Fase 7 universal tingkat 1-2
(FFI lengkap + generator binding).
