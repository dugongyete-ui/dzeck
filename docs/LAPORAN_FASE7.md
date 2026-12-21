# Laporan Fase 7 — Universal Tingkat 1-2: FFI Lengkap + Generator Binding

Versi: dzeckc 0.7.0 (2026-12-21)

## FFI lengkap

- **Variadic**: `extern "C" { fn printf(fmt: String, ...) -> i32; }`
  — argumen tambahan integer/float/String mengikuti ABI variadik
  System V (`al` = jumlah register float).
- **Callback**: tipe pointer fungsi `fn(A, B) -> C`; nama fungsi
  DZECK dapat dipakai sebagai nilai dan diteruskan ke C, mis.
  komparator `qsort`. Variabel pointer fungsi dapat dipanggil.
- **Pointer mentah**: `*mut T` / `*const T`, literal `null`,
  dereferensi baca/tulis `*p`, perbandingan pointer dengan `null`.
  `&T`/`&mut T` dapat diteruskan sebagai `*const T`/`*mut T`.
- **Tipe FFI diperluas**: `bool`, `char`, dan struct (sebagai
  pointer ke layout slot 64-bit DZECK) kini diizinkan di batas
  `extern "C"`, selain integer/float/String yang sudah ada.
  `Vec`/`Map`/`Option`/referensi tetap ditolak E0216.

Contoh: `examples/ffi_lengkap.dzeck` (printf variadic, qsort
dengan komparator DZECK, malloc/free, null) — keluarannya
terverifikasi.

## Generator binding

- `dzeckc --bindgen berkas.h [-o binding.dzeck]` membaca header C
  (prototipe fungsi, variadic, pointer fungsi, tipe stdint/size_t)
  dan menghasilkan blok `extern "C"` DZECK siap pakai.
- `dzeckc --emit-header berkas.dzeck [-o berkas.h]` menghasilkan
  header C dari fungsi DZECK (`dzeck_<nama>`) dan struct, agar
  pustaka DZECK dapat dipanggil dari C.

Keduanya teruji: binding hasil `--bindgen` dari header contoh
dikompilasi dan dijalankan; header hasil `--emit-header`
memuat prototipe yang benar.

## Verifikasi

- 181 pengujian lulus (debug dan release), clippy/rustfmt bersih.

## Batas jujur

- Bindgen menangani header C sederhana: prototipe fungsi saja.
  Makro, typedef kompleks, struct bersarang, dan enum C belum
  diterjemahkan; periksa hasil binding sebelum dipakai.
- Struct yang diteruskan ke C adalah pointer ke layout slot
  64-bit DZECK, bukan layout `repr(C)` terpadatkan; struct C
  dengan field kecil harus diakses lewat pointer mentah.
- Aritmetika pointer (`p + 1`) belum didukung; gunakan indeks
  Vec atau `&mut v[i]`.
- Target tetap Linux x86-64, assembler/linker `cc` sementara.

Tersisa 4 fase; berikutnya Fase 8 universal tingkat 3
(jembatan runtime Python/JavaScript/JVM/.NET, format data/query).
