# Laporan Fase 9 — Universal Tingkat 4: Frontend Bahasa Lain + Target Baru

Versi: dzeckc 0.9.0 (2026-12-21)

## Frontend sumber bahasa lain

- `dzeckc --from-python berkas.py -o berkas.dzeck`
- `dzeckc --from-js berkas.js -o berkas.dzeck`
- `dzeckc --from-c berkas.c -o berkas.dzeck`

Subset yang diterjemahkan: definisi fungsi, parameter, return,
if/elif/else, while, for rentang (`range`, gaya C), variabel,
penugasan majemuk, aritmetika/perbandingan/logika, dan print
(`print`/`console.log`/`printf`). Contoh di `examples/frontend/`
ketiganya diterjemahkan, dikompilasi, dan dijalankan:
Python fib(15)=610 dan total 45; JS 42, 0, 1, 2; C 81.

## Target baru

- `dzeckc --target wasm program.dzeck -o program.wasm` —
  modul WebAssembly biner asli (bukan WAT), subset i64/String:
  fungsi, rekursi, if/while/for, print lewat impor
  `env.print_i64`/`env.print_str`/`env.print_newline`, memori
  diekspor. Terbukti dijalankan Node.js: `Halo Wasm`, `610`, `45`.
- `dzeckc --target arm64 program.dzeck -o program.s` — assembly
  AArch64 Linux subset yang sama. Terbukti dirakit clang
  `--target=aarch64-linux-gnu` menjadi objek ELF ARM aarch64.

Contoh: `examples/target_wasm_arm.dzeck`.

## Verifikasi

- 187 pengujian lulus (debug dan release), clippy/rustfmt bersih.

## Batas jujur

- Frontend adalah transpiler subset, bukan penerjemah bahasa
  penuh: kelas, list/dict Python, closure JS, pointer/struct C,
  dan pustaka standar bahasa asal belum diterjemahkan.
- Target wasm/arm64 adalah subset i64/String literal; float,
  struct/enum/Vec/Map, ownership/drop, dan FFI belum ada di
  target ini. Windows/macOS belum menjadi target (assembly
  x86-64 System V saat ini khusus Linux).
- Target utama tetap Linux x86-64 dengan `cc` sementara.

Tersisa 2 fase; berikutnya Fase 10 (concurrency/async, package
manager, formatter, LSP, debugger).
