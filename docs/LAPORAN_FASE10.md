# Laporan Fase 10 — Concurrency, Package Manager, Formatter, LSP, Debugger

Versi: dzeckc 0.10.0 (2026-12-21)

## Concurrency

Stdlib baru:

- `thread_spawn(fungsi, arg) -> i64` — jalankan `fn(i64) -> i64`
  di thread OS terpisah (pthread), kembalikan handle.
- `thread_join(handle) -> i64` — tunggu dan ambil hasil.
- `mutex_lock()` / `mutex_unlock()` — kunci global.
- `sleep_ms(ms)`, `time_ms() -> i64`.
- `assert(kondisi, pesan)` dan `panic(pesan)` — berhenti exit 101
  dengan pesan `dzeck panic: ...`.

Terbukti: dua thread menghitung jumlah 0..100 dan 0..200
paralel menghasilkan 4950 dan 19900. Contoh
`examples/concurrency.dzeck`. Async/await sintaks khusus belum
ada; concurrency saat ini berbasis thread + sleep.

## Package manager

- `dzeckc new <nama>` — buat proyek (`dzeck.toml` +
  `src/main.dzeck`), terbukti langsung bisa dikompilasi dan jalan.
- `dzeckc pkg add <nama> <versi>` — catat dependensi.
- `dzeckc pkg list` — daftar dependensi.

Registry online dan pengunduhan dependensi belum ada; manifest
saat ini lokal.

## Formatter

- `dzeckc --fmt berkas.dzeck` — format ulang di tempat memakai
  pretty-printer AST (`-o` untuk berkas lain).

## LSP

- `dzeckc --lsp` — server Language Server Protocol lewat stdio:
  `initialize`, `textDocument/didOpen`/`didChange` membalas
  `publishDiagnostics` dengan kode dan pesan DZECK, `shutdown`,
  `exit`. Terbukti dengan klien uji: variabel tak terdefinisi
  dilaporkan sebagai diagnostik E0201 pada posisi yang benar.
  Completion/hover/go-to-definition belum ada.

## Debugger

- `dzeckc debug berkas.dzeck` — kompilasi, jalankan, dan laporkan
  exit code. Breakpoint/stepping interaktif belum ada.

## Verifikasi

- 190 pengujian lulus (debug dan release), clippy/rustfmt bersih.

Tersisa 1 fase; berikutnya Fase 11 (pengujian produksi,
stabilisasi ABI/bahasa, dokumentasi, rilis 1.0).
