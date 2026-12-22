# Roadmap DZECK — Murni + Universal

Disusun ulang 2026-12-21 mengikuti visi pemilik proyek:

1. **Murni** — inti DZECK (compiler, standard library, tools) pada
   akhirnya 100% ditulis dalam DZECK sendiri melalui self-hosting.
   Bahasa bootstrap (Rust pada awalnya) hanyalah tangga sementara
   dan sudah dibuang pada 2026-12-22 setelah self-hosting terbukti.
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
| 6 | Self-hosting: `selfhost/dzeckc.dzeck` mengompilasi dirinya sendiri, diperluas sampai paritas bahasa inti + assembler/linker DZECK | **SELESAI paritas inti** (subset 0.6.0, paritas Tahap 2) |
| 7 | Universal tingkat 1-2: FFI lengkap dan generator binding | **SELESAI** (0.7.0) |
| 8 | Universal tingkat 3: jembatan runtime Python/JS/JVM/.NET, format data/query | **SELESAI** (0.8.0) |
| 9 | Universal tingkat 4: frontend sumber bahasa lain dan target Windows/macOS/ARM/WebAssembly | **SELESAI** (0.9.0, subset) |
| 10 | Concurrency/async, package manager, formatter, LSP, debugger | **SELESAI** (0.10.0) |
| 11 | Pengujian produksi, stabilisasi, dokumentasi, rilis DZECK 1.0 | **SELESAI** (1.0.0) |

Total tetap 11 fase. Koreksi jujur: pada Fase 6 kemurnian inti
**belum** tercapai penuh — compiler DZECK saat itu baru subset
inti. Itu sudah dikerjakan pada Tahap 2: compiler DZECK
(`selfhost/dzeckc.dzeck`, kini 12.807 baris) setara bahasa inti
dengan bootstrap Rust (enum/match/impl/generik/Map/modul/FFI/
closure/async/HTTP/SQLite, cek semantik/type checker,
ownership/borrowing, drop otomatis), ditambah assembler
(`tools/asm.dzeck`), linker ELF (`tools/link.dzeck`), stdlib
kode `.dzeck`, dan tools fmt/pkg/lsp dalam DZECK. Rantai
kompilasi berjalan tanpa `cc` dan tanpa Rust, dibuktikan
`scripts/paritas-test.sh` (semua contoh resmi, website curl,
tes negatif, stdlib, tools, generasi kedua identik
byte-per-byte). Ayam-telur: satu bibit binary awal tetap perlu
dan terlampir di `bootstrap/` dengan hash serta bangun ulang
identik; CI memakainya tanpa Rust. Sesudah Tahap 3-5 dan
pemindahan fitur sisa ke tools DZECK (frontend Python/JS/C,
bindgen, target Wasm/ARM/Windows/macOS subset, debugger),
bootstrap Rust (`compiler/`, Cargo) **DIHAPUS** pada
2026-12-22: seluruh kode proyek kini 100% DZECK + bibit
binary `bootstrap/`. Yang masih terbatas jujur: builtin inti
stdlib masih runtime assembly; assembler/linker hanya subset
Linux x86-64.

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

## Tahap 1-5 (sesudah 1.3.0, menuju 2.0.0)

1. **Kejujuran dan bukti** — SELESAI, CI hijau.
2. **Self-hosting penuh inti** — SELESAI paritas inti:
   compiler+assembler+linker+stdlib+tools DZECK, rantai tanpa
   cc/Rust, paritas 39/39 di CI murni.
3. **Backend seperti Python** — SELESAI subset teruji:
   HTTP terstruktur, JSON penuh, client http/https, statis,
   upload, session, query builder+migrasi, WebSocket,
   registry online (backend 12/12, backend2 15/15,
   registry 15/15).
4. **Framework seperti Next.js** — SELESAI subset teruji:
   routing berbasis berkas, SSR, middleware, API routes,
   hot reload, satu binary (kerangka 19/19).
5. **Jangkauan** — SELESAI sebagian jujur: Wasm subset jalan
   di Node; ARM64/Windows/macOS subset terakit clang menjadi
   objek; mode windows-exe/macos-exe/arm64-exe menulis
   executable native langsung dari kode DZECK (PE32+/Mach-O/
   ELF AArch64 statis, subset + struct/array lokal, tes
   target-native 14/14 mock/simulasi), belum dijalankan di
   Windows/macOS/ARM asli; Termux belum
   terbukti di perangkat (docs/TERMUX_ARM64.md); rilis 2.0.0.
   Bootstrap Rust kemudian DIHAPUS (2026-12-22) sesudah
   debugger dipindahkan ke `tools/debug.dzeck`; proyek kini
   100% kode DZECK + bibit binary bootstrap/.

## Penyempurnaan batch 1-5 (sesudah 2.0.0, menuju 2.1.0)

Versi naik minor ke **2.1.0 (belum dirilis)** pantas karena
batch 1-4 menambah fitur, bukan hanya perbaikan; artefak
`dist/` masih 2.0.0 sampai `scripts/rilis.sh 2.1.0`
dijalankan dan diunggah.

1. **Batch 1 keandalan registry** — SELESAI teruji lokal:
   admin backup/restore snapshot SQLite bertoken env,
   keep-alive multi-koneksi, retry `pkg`
   (keandalan-registry 25/25). Belum: backup berkala ke
   registry publik terpasang, volume persisten HostKB
   terkonfirmasi.
2. **Batch 2 target native** — SELESAI subset teruji:
   windows-exe/macos-exe/arm64-exe dari kode DZECK tanpa
   clang/cc, struct/array lokal di semua target
   (target-native 14/14 mock/simulasi). Belum: jalan di
   Windows/macOS/ARM asli, Termux di perangkat.
3. **Batch 3 kematangan bahasa** — SELESAI subset teruji:
   i128/u128, rentang terbuka/slice salinan, aritmetika
   pointer, trait default + &dyn, NLL dasar + lifetime
   bernama, bibit bootstrap diperbarui
   (kematangan3 28/28). Belum: i128 const/kunci
   Map/rentang/indeks/FFI/cast penyempitan/parse_i128,
   slice view, &mut dyn, NLL penuh.
4. **Batch 4 support all** — SELESAI subset teruji:
   frontend Go/Rust/Java/PHP/Ruby (total 8), jembatan
   Perl + argumen/JSON Python/JS, katalog jujur
   (support-all 24/24). Belum: frontend bahasa katalog
   lain, jembatan Java/.NET terbukti, runtime
   Ruby/PHP/Go; 280 entri katalog tetap visi.
5. **Batch 5 integrasi** — semua `scripts/*-test.sh` +
   `scripts/lsp-test.py` berurutan hijau sesudah satu
   perbaikan regresi batch 3 di `stdlib/web.dzeck`
   (aritmetika referensi `&mut buf[0] + 0` -> pola
   `wmemcpy`; putaran pertama backend2 7/15, kerangka
   5/19, akar sama; sesudah perbaikan 15/15 dan 19/19,
   dan putaran penuh ulang semua exit 0). Dokumentasi
   README/ROADMAP/CHANGELOG/index.html diselaraskan ke
   2.1.0 belum dirilis.

### Batas tersisa persis (2.1.0 belum dirilis)

- Bibit bootstrap hanya Linux x86-64 glibc; assembler
  subset keluaran backend DZECK; linker satu `.o`,
  non-PIE Linux x86-64, DT_NEEDED selalu
  libc/libm/libpthread/libdl; builtin inti stdlib masih
  runtime assembly di compiler.
- Bahasa: batas i128/dyn/NLL/slice di batch 3 di atas;
  borrow checker belum NLL penuh.
- Universal: frontend subset 8 bahasa saja; FFI C jalur
  ada untuk bahasa ber-C-ABI lain tetapi belum diuji per
  bahasa; binding library ekosistem lain belum teruji
  selain libc/libm/libpthread/libdl/SQLite; format
  XML/YAML/GraphQL/Protobuf belum.
- Target/paket: non-Linux subset, belum OS/CPU asli;
  Windows/macOS `dist/` struktur saja tanpa binary;
  Termux aarch64 struktur saja tanpa binary.
- Registry publik HostKB: persistensi redeploy/restart
  belum terbukti; backup berkala + volume persisten
  belum; handler serial satu mutex; belum verifikasi
  email/reset token/rate-limit/pencabutan token; paket
  lama tanpa namespace tanpa token; nama modul = nama
  paket saja; berkas paket teks datar, body <= 8 MiB.
- String berakhir NUL: data biner ber-NUL terpotong.
- Langkah berikut berurutan: unggah batch 1-5 + bibit
  bootstrap baru dan buktikan CI hijau; bangun rilis
  2.1.0 (`scripts/rilis.sh 2.1.0`); pasang backup berkala
  registry publik / volume persisten; uji target di
  Windows/macOS/ARM/Termux asli bila perangkat tersedia.
