# Laporan Fase 3 — Codegen Native + FFI C DZECK

Tanggal: 2026-12-21 · Versi: dzeckc 0.3.0 · Status: **SELESAI**

## 1. Ringkasan

Program DZECK kini benar-benar berjalan. Compiler menurunkan AST
yang lolos semantik menjadi **DZECK IR**, lalu backend native milik
sendiri membangkitkan assembly **x86-64** mengikuti ABI System V
AMD64 (ABI yang sama dengan C di Linux). Assembler/linker sistem
(`cc`) mengubah assembly itu menjadi executable — alat bantu
sementara yang dicatat jujur, bukan bagian inti bahasa dan bukan
LLVM.

```bash
dzeckc examples/ffi_c.dzeck -o ffi_c && ./ffi_c
# Halo dari fungsi C puts
# 42
# 5
# 12
```

## 2. Yang dibangun

| Berkas | Isi |
|--------|-----|
| `compiler/src/ir.rs` | DZECK IR: fungsi, slot lokal, ekspresi bertipe, string terinternir, simbol ABI; lowering dari AST; tampilan `--emit-ir` |
| `compiler/src/codegen.rs` | Backend x86-64 (sintaks Intel) + runtime kecil assembly: print, string, panic pembagian nol |
| token/lexer/parser/AST/semantic | Kata kunci `extern`, blok `extern "C" { fn ...; }`, diagnostik E0216, opsi tanpa kewajiban `main` untuk `-c` |
| `compiler/src/main.rs` | CLI `-o/--output`, `--build`, `-c`, `--link`, `--emit-asm`, `--emit-ir`, `--check` |
| `compiler/tests/codegen.rs` | Integrasi: kompilasi + jalankan + verifikasi keluaran, FFI libc, FFI dua arah dengan objek C, pembagian nol, semua contoh |
| `examples/ffi_c.dzeck` | Contoh memanggil `puts`/`abs`/`strlen`/`sqrt` dari C |

## 3. ABI DZECK Fase 3

- Argumen integer/pointer: `rdi rsi rdx rcx r8 r9`, sisanya stack.
  Argumen float: `xmm0`–`xmm7`, sisanya stack. Nilai kembalian di
  `rax` (integer/pointer) atau `xmm0` (float). `al` diisi jumlah
  register float agar fungsi variadik C (mis. `printf`) bekerja.
- Simbol: `fn main` → `main`; fungsi DZECK lain `fn tambah` →
  `dzeck_tambah` sehingga C dapat memanggilnya dengan nama itu;
  fungsi `extern "C"` memakai namanya persis.
- `String` adalah pointer byte UTF-8 berakhiran NUL (seperti
  `const char*`). Penggabungan string dan `char`→string
  mengalokasikan lewat `malloc`; memori belum dibebaskan sampai
  manajemen memori Fase 5.
- Tipe FFI yang diizinkan: integer, `f32`/`f64`, `String`, dan
  `unit` sebagai nilai kembalian. `bool`/`char` di batas FFI
  ditolak E0216 pada fase ini.
- Objek/library C tambahan ditautkan dengan `--link <arg>`;
  `-c` menghasilkan berkas objek saja tanpa kewajiban `main`.

## 4. Semantik runtime yang ditetapkan

- `print` tanpa baris baru, `println` dengan baris baru. Float
  dicetak format `%g`; bool `true`/`false`; char sebagai UTF-8.
- Luapan integer membungkus (wrap) pada lebar tipenya; penugasan
  memotong ke lebar tipe tujuan.
- Pembagian/sisa integer dengan nol berhenti dengan pesan
  `dzeck: pembagian dengan nol` di stderr dan kode keluar 101,
  bukan crash sinyal. Float mengikuti IEEE (inf/NaN).
- `&&`/`||` hubung-singkat; perbandingan string leksikografis
  lewat `strcmp`; `for` inklusif aman di ujung tipe (mis. u8 255).

## 5. Hasil pengujian

```
cargo test            : 161 lulus, 0 gagal, 0 warning
cargo clippy -D warnings (semua target): bersih
cargo fmt --check     : bersih
```

Pengujian integrasi mengompilasi dan menjalankan: hello/aritmetika,
alur kendali, rekursi fib(20), fungsi 8 argumen (argumen stack),
luapan u8/i8, pembagian negatif, float, FFI libc
(`puts`/`abs`/`strlen`/`sqrt`), FFI dua arah (DZECK memanggil C
yang memanggil balik `dzeck_tambah`), pembagian nol (exit 101), dan
seluruh berkas `examples/` termasuk `ffi_c.dzeck`.

Verifikasi manual tambahan: fungsi 10 argumen float, `printf`
variadik dari DZECK, `for` u8 253..=255, u64 maksimum, i64 minimum,
perbandingan NaN, hubung-singkat tanpa efek samping, penggabungan
string dalam loop, fib(25) = 75025, dan loop 1.000.000 iterasi.

## 6. Yang BELUM tersedia (tidak diklaim)

- Target selain Linux x86-64 (ARM/Windows/macOS/WebAssembly: Fase 9).
- Tipe `i128`/`u128` di codegen (ditolak E0301), struct/enum/
  koleksi/modul (Fase 4), ownership/standard library/argumen CLI
  program (Fase 5).
- Pembebasan memori string hasil penggabungan (Fase 5).
- Assembler/linker masih `cc` sistem sebagai alat bantu sementara;
  backend pembangkit kodenya sendiri sudah milik DZECK.
- Optimasi kode (backend saat ini stack-machine sederhana yang
  mengutamakan kebenaran).

## 7. Rencana Fase 4 — Struct, enum, match, koleksi, modul

1. `struct` + field + metode, `enum` + `match` dengan pemeriksaan
   kelengkapan pola.
2. Generic terbatas dan koleksi `Vec`/`Map`/`String` penuh di atas
   representasi Fase 3.
3. Sistem modul (`mod`/`use`/`pub`) agar program dapat dipecah ke
   banyak berkas — prasyarat menulis compiler dalam DZECK (Fase 6).
