# DZECK 1.2 — Closure, Async, Assembler Sendiri

- Closure `|x| x + 1` dan `|x: i64| -> i64 { ... }` dengan
  capture variabel lingkungan (environment heap), dapat disimpan
  di variabel bertipe `fn(...) -> ...` dan dipanggil.
- `async fn` + `await`: fungsi async berjalan di thread,
  `await` mengambil hasilnya.
- Assembler x86-64 DZECK sendiri: backend assembly kini dirakit
  menjadi ELF object oleh assembler bawaan (encoder instruksi +
  relokasi + penulis ELF), bukan GNU as/cc. Linker sistem hanya
  tersisa untuk menautkan libc pada executable akhir.
  Terbukti: semua contoh resmi dikompilasi dengan assembler
  sendiri dan berjalan benar, termasuk showcase gabungan.

Contoh: `examples/closure_async.dzeck`.
