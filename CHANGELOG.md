# Changelog DZECK

Semua perubahan penting pada proyek DZECK didokumentasikan di sini.
Format mengikuti [Keep a Changelog](https://keepachangelog.com/id/1.1.0/)
dan versi mengikuti [Semantic Versioning](https://semver.org/lang/id/).

## [2.1.0] — 2026-12-22

Naik minor dari 2.0.0 karena batch 1-4 menambah fitur
(keandalan registry, target native, kematangan bahasa,
support all). Dirilis lokal 2026-12-22: artefak 2.1.0
dibangun `scripts/rilis.sh 2.1.0` ke `dist/` +
`SHA256SUMS` (tar.gz sumber, .deb amd64 fungsional,
.deb aarch64 struktur-saja, zip Windows struktur,
tarball macOS struktur).

### Diperbaiki / diverifikasi (integrasi batch 5)

- Semua `scripts/*-test.sh` + `scripts/lsp-test.py`
  dijalankan berurutan. Putaran pertama menemukan regresi
  batch 3: `stdlib/web.dzeck` memakai `&mut buf[0] + 0`
  yang kini ditolak E0205 (referensi tidak boleh
  diarimetika), membuat backend2 7/15 dan kerangka 5/19.
  Diperbaiki tanpa melemahkan tes: alamat diambil lewat
  pola `wmemcpy(p, null, 0)` seperti `stdlib/saluran.dzeck`
  (DZECK tidak punya cast). Sesudah perbaikan backend2
  15/15, kerangka 19/19, dan putaran penuh ulang semua
  skrip exit 0: async 4/4, backend 12/12, backend2 15/15,
  bootstrap gen1=gen2 identik byte-per-byte, ekosistem
  23/23, keandalan-registry 25/25, kematangan2 15/15,
  kematangan3 28/28, kerangka 19/19, oauth-github 13/13
  (mock lokal), paritas 39/39, proxy-https 5/5, registry
  15/15, support-all 24/24, target-native 14/14, target
  20/20, website OK, lsp 50/50.
- Catatan kompatibilitas: kode yang mengandalkan
  aritmetika referensi (`&x + n`) kini ditolak E0205;
  gunakan pointer `*mut T` untuk aritmetika pointer.
- README, ROADMAP, CHANGELOG, dan `docs/index.html`
  diselaraskan: ringkasan batch 1-4, versi 2.1.0 dirilis
  2026-12-22, batas tersisa di bawah.

### Batas yang diketahui (2.1.0)

- Bibit bootstrap hanya Linux x86-64 glibc; assembler/
  linker subset Linux x86-64; builtin inti stdlib masih
  runtime assembly di compiler.
- i128: tanpa const/kunci Map/rentang/indeks/FFI, cast
  penyempitan, `parse_i128`; slice salinan bukan view;
  `&mut dyn`/metode `&mut self`/`Self` pada dyn ditolak;
  NLL konservatif, belum penuh.
- Frontend subset 8 bahasa saja; jembatan Java/.NET
  belum terbukti (tidak ada java/dotnet di VM), runtime
  Ruby/PHP/Go belum; katalog 280 entri adalah visi.
- Target Windows/macOS/ARM subset, belum dijalankan di
  OS/CPU asli; Termux belum terbukti di perangkat;
  paket Windows/macOS/Termux `dist/` struktur saja.
- Registry publik HostKB: persistensi redeploy/restart
  belum terbukti, backup berkala + volume persisten
  belum terpasang/terkonfirmasi, handler serial satu
  mutex, belum verifikasi email/reset token/rate-limit/
  pencabutan token.
- String berakhir NUL; data biner ber-NUL terpotong.

### Ditambahkan (support all batch 4)

- Frontend subset `tools/frontend.dzeck` bertambah lima bahasa:
  Go, Rust, Java, PHP, Ruby (total 8 bersama Python/JS/C).
  Masing-masing terbukti fungsi/rekursi, variabel, if/else,
  for rentang, while, dan cetak lewat contoh
  `examples/frontend/fib.go|fib.rs|Fib.java|fib.php|fib.rb`
  yang diterjemahkan ke DZECK, dikompilasi rantai bootstrap,
  dan dijalankan dengan keluaran persis. Konstruksi di luar
  subset ditolak exit non-nol pesan Indonesia + nomor baris.
  Anotasi parameter Python kini dihormati tipenya.
- Jembatan runtime diperluas `stdlib/jembatan.dzeck`:
  `perl_eval`/`perl_eval_arg`/`perl_eval_json` (Perl terbukti
  di VM), `python_eval_arg`/`js_eval_arg` (variabel `arg`),
  `python_eval_json`/`js_eval_json` (hasil JSON), `shell_eval`,
  `runtime_eval` dispatch, `runtime_daftar`. Java/.NET tetap
  belum terbukti: tidak ada java/dotnet/ruby/php/go/rustc di VM.
  Contoh `examples/jembatan_runtime2.dzeck`.
- `docs/KATALOG_KOMPATIBILITAS.md` diperbarui berstatus jujur
  per bahasa/kategori (terbukti subset / jembatan runtime /
  FFI C / format parser / belum); 280 entri ditegaskan katalog
  visi, bukan 280 bahasa jalan.
- Tes baru `scripts/support-all-test.sh` 24/24.

### Ditambahkan (kematangan bahasa batch 3)

- `i128`/`u128` codegen penuh subset: literal 128-bit +
  akhiran, aritmetika `+ - * / %` bertanda/tak bertanda,
  negasi, perbandingan, `print`/`to_string`, pelebaran int
  kecil, parameter/kembalian/field/Vec/Map-nilai/Option/match.
  Representasi kotak heap 16 byte bersifat Copy; sebelumnya
  nilai i128 diam-diam terpotong 64-bit. Batas: const/kunci
  Map/rentang/indeks/FFI i128 ditolak berpesan Indonesia,
  belum ada cast penyempitan dan `parse_i128`.
- Rentang terbuka `a..`, `..b`, `..=b`, `..` pada `for`;
  slice `v[a..b]`/`v[a..]`/`v[..b]`/`v[..=b]`/`v[..]` sebagai
  salinan Vec/String baru (bukan view), batas luar panic 101.
- Aritmetika pointer `*mut T + n`, `- n`, selisih pointer
  sejenis, perbandingan, indeks pointer, skala pointee.
- Trait metode default (disintesis ke impl, boleh ditimpa,
  lewat bound generik) dan `&dyn Trait` dispatch dinamis
  vtable heap saat koersi; `&mut dyn`/metode `&mut self`/
  `Self` pada dyn ditolak object-safety.
- NLL dasar: pinjaman berakhir sesudah pemakaian terakhir
  pemegangnya (konservatif di loop/blok luar/tersimpan);
  lifetime bernama `fn f<'a>(&'a T) -> &'a T` ditegakkan
  dari asal parameter (E0504 bila salah asal).
- Contoh `examples/kematangan_bahasa.dzeck`; tes baru
  `scripts/kematangan3-test.sh` 28/28 (positif + negatif
  berkode E + panic runtime).

### Ditambahkan (target native dari kode DZECK)

- `tools/target.dzeck` mode baru `windows-exe`, `macos-exe`,
  `arm64-exe`: encoder x86-64/AArch64 + penulis format
  PE32+/Mach-O/ELF ditulis dalam DZECK, menghasilkan
  executable native subset langsung tanpa clang/cc/ld.
  PE32+ mengimpor KERNEL32 `GetStdHandle`/`WriteFile`/
  `ExitProcess`; Mach-O memakai `LC_MAIN` + impor libSystem
  `_write`/`_exit` lewat GOT/bind opcode dyld klasik; ELF
  AArch64 statis memakai syscall write(64)/exit(93).
- Subset target diperluas: struct sederhana lokal (field
  integer, literal, baca/tulis field) dan array tetap i64
  lokal (literal, indeks literal, `a.len()`) di semua mode
  (wasm/arm64/windows/macos + native). Struct/array sebagai
  parameter/kembalian/nilai utuh dan indeks dinamis ditolak
  pesan Indonesia.
- Perbaikan bug lama assembly arm64: slot lokal kini via
  frame pointer x29 (sebelumnya relatif sp, rusak sesudah
  push temporer binop/panggilan).
- Contoh `examples/target_native.dzeck`; tes baru
  `scripts/target-native-test.sh` 14/14 (+ helper parser/
  mock/simulator `scripts/bukti-target-native.py`): struktur
  `file`/readelf/llvm-objdump, kode mesin PE/Mach-O
  dieksekusi dengan mock KERNEL32/libSystem di Linux,
  instruksi ARM64 disimulasikan. Jujur: BELUM dijalankan di
  Windows/macOS/ARM asli (tidak ada OS/CPU itu di sini,
  tanpa qemu-aarch64).

### Ditambahkan (keandalan registry)

- Registry: endpoint admin `GET /admin/backup` +
  `POST /admin/restore` (snapshot SQLite `VACUUM INTO`
  sebagai JSON base64 + sha256, validasi
  integrity_check/skema sebelum mengganti berkas, salinan
  lama `.sebelum-restore`). Aktif hanya bila env
  `DZECK_REGISTRY_ADMIN_TOKEN` terisi; kosong berarti 404,
  token salah 401. Untuk selamat dari redeploy tanpa volume
  persisten lewat backup berkala dari luar.
- Registry: server keep-alive multi-koneksi (kolam 16
  thread pekerja, maks 100 request/koneksi, idle 10 detik,
  body chunked + `Expect: 100-continue`) menggantikan
  `http_serve` satu-request. Membaca koneksi paralel;
  eksekusi handler terserialisasi mutex demi keamanan
  SQLite.
- `pkg`: retry otomatis publish/install/search/view/
  deprecate sampai 4 kali dengan backoff bila koneksi
  gagal/respons tidak terbaca/5xx (4xx tidak di-retry;
  login tidak di-retry). Client HTTP stdlib diberi batas
  tunggu socket 30 detik per operasi.
- Tes baru `scripts/keandalan-registry-test.sh` 25/25:
  backup->DB dirusak->restore->paket kembali, restore ke
  instance baru, admin tanpa token/env kosong ditolak,
  keep-alive satu koneksi, klien parsial tidak memblokir,
  retry lawan server flaky gagal 2x lalu sukses.

### Diperbaiki / Ditambahkan (Fase C kematangan batch 2)

- Bug compiler: panggilan 8 argumen langsung di dalam
  `vec.push(...)` merusak argumen ke-7/8 (pad penyelarasan
  `sub rsp, 8` disisipkan sesudah argumen stack, menggeser
  offset System V). Pad kini dihitung dari push luar yang
  masih hidup dan ditaruh sebelum argumen stack; kedalaman
  stack sesudah cleanup argumen juga diperbaiki.
- Borrow checker diperkuat: mengembalikan referensi ke
  variabel lokal (langsung, lewat variabel referensi, field
  lokal, atau ekspresi ekor) ditolak E0504; mutasi pemilik
  (`push`/`pop`/`set`/`insert`/`remove`/`push_str`, metode
  `&mut`, penugasan field/indeks) selagi pinjaman
  field/indeks aktif ditolak E0502 karena dapat dangling
  (mis. Vec realokasi). Mengembalikan pinjaman dari
  parameter/field parameter tetap boleh dan kini benar
  secara codegen (tidak ikut dideref).
- Trait sederhana: `trait Nama { fn m(&self) -> T; }`,
  `impl Nama for Tipe { ... }` (metode hilang/berlebih/
  tanda tangan beda/impl ganda ditolak), dan bound generik
  `fn f<T: Nama>(...)` ditegakkan saat monomorfisasi
  (E0218 bila tipe tidak mengimpl trait); metode trait
  dapat dipanggil pada parameter generik berbatas.
  Contoh: `examples/trait_generik.dzeck`; tes:
  `scripts/kematangan2-test.sh` 15/15.

### Dihapus

- Bootstrap Rust (`compiler/`, `Cargo.toml`, `Cargo.lock`)
  DIHAPUS sesudah paritas self-hosting terbukti di CI dan
  fitur sisanya dipindahkan ke tools DZECK (frontend,
  bindgen, target, debugger). Proyek kini 100% kode DZECK
  ditambah bibit binary awal di `bootstrap/`. Sejarah:
  Rust adalah bootstrap awal Fase 1-11 (0.1.0-1.3.0) yang
  membangun compiler DZECK sampai paritas, lalu dibuang.
  Semua tes (paritas/backend/backend2/kerangka/registry/
  target/ekosistem) hijau tanpa Rust/Cargo.

## [2.0.0] — 2026-12-22

### Ditambahkan

- Self-hosting paritas inti: compiler, assembler, linker,
  stdlib lapisan atas, dan tools ditulis dalam DZECK; rantai
  kompilasi tanpa `cc`/Rust dari bibit `bootstrap/`, CI DZECK
  murni hijau (paritas 39/39).
- Backend seperti Python: HTTP terstruktur, JSON penuh,
  HTTP/HTTPS client, file statis, upload, session, query
  builder + migrasi SQLite, WebSocket (backend 12/12,
  backend2 15/15).
- Framework seperti Next.js: routing berbasis berkas, SSR
  template, middleware, API routes, hot reload, deploy satu
  binary, contoh situs + tutorial (kerangka 19/19).
- Registry paket online: `pkg publish`/`pkg install` lewat
  HTTP + server registry contoh dalam DZECK (registry 15/15).
- Target dari alat DZECK: Wasm subset jalan di Node;
  ARM64/Windows/macOS subset terakit clang menjadi objek
  ELF AArch64/COFF/Mach-O (belum dijalankan di CPU/OS asli).
- Frontend Python/JS/C subset dan bindgen/emit-header dalam
  DZECK (target 20/20).
- Dokumentasi Termux/ARM64 yang jujur soal bukti.

### Batas yang diketahui

- Saat 2.0.0 dirilis `compiler/` Rust belum dihapus;
  penghapusan menyusul sesudah bukti itu (lihat entri di atas).
- Bibit bootstrap hanya Linux x86-64 glibc; ARM64/Termux
  belum terbukti di perangkat.
- Registry tanpa auth/tanda tangan; versi persis saja.
- Data biner ber-NUL terpotong (String berakhir NUL).

## [1.3.0] — 2026-12-22

### Ditambahkan

- Server HTTP bawaan `http_serve`/`http_response` dan contoh
  website; database `sqlite_exec`.
- Playground browser tanpa install, ekstensi VS Code,
  panduan AI `llms.txt`, lisensi MIT, tutorial.
- Paket binary siap pakai untuk publik.

## [1.2.0] — 2026-12-22

### Ditambahkan

- Closure dengan capture lingkungan dan `async fn`/`await`.
- Assembler x86-64 DZECK sendiri (ELF object + relokasi);
  cc hanya tersisa sebagai linker libc.
- Contoh `examples/closure_async.dzeck`.

## [1.1.0] — 2026-12-21

### Ditambahkan

- Operator majemuk `+= -= *= /= %=`.
- Optimasi IR: constant folding, identitas aljabar, cabang
  konstan.
- LSP completion + hover; registry paket lokal
  (`pkg publish`/`pkg install`).
- Target `--target windows` dan `--target macos` (assembly
  COFF/Mach-O terbukti dirakit clang).
- Total 191 pengujian.

## [1.0.0] — 2026-12-21

### Rilis — Fase 11

- Audit produksi akhir: 190 pengujian, semua contoh resmi,
  showcase gabungan, self-hosting tiga tahap identik, fuzz
  bersih.
- Dokumentasi final (`docs/LAPORAN_FASE11.md`), skrip
  `install.sh`, roadmap 11 fase selesai.

## [0.10.0] — 2026-12-21

### Ditambahkan — Fase 10

- Concurrency: `thread_spawn`/`thread_join` (pthread),
  `mutex_lock`/`mutex_unlock`, `sleep_ms`, `time_ms`,
  `assert`, `panic`.
- Package manager: `dzeckc new`, `pkg add`, `pkg list`
  dengan manifest `dzeck.toml`.
- Formatter `dzeckc --fmt`, server LSP `dzeckc --lsp`
  (diagnostik editor), debugger `dzeckc debug`.
- Contoh `examples/concurrency.dzeck`. Total 190 pengujian.

## [0.9.0] — 2026-12-21

### Ditambahkan — Fase 9

- Frontend sumber: `--from-python`, `--from-js`, `--from-c`
  menerjemahkan subset ketiga bahasa menjadi DZECK.
- Target baru: `--target wasm` (WebAssembly biner, subset
  i64/String, terbukti di Node.js) dan `--target arm64`
  (assembly AArch64, terbukti dirakit clang).
- Contoh `examples/frontend/` dan `examples/target_wasm_arm.dzeck`.
  Total 187 pengujian.

## [0.8.0] — 2026-12-21

### Ditambahkan — Fase 8

- Jembatan runtime: `python_eval` (libpython tertanam via dlopen),
  `js_eval` (Node.js), `java_eval` (jshell), `dotnet_eval`
  (dotnet fsi), `runtime_available`, dan `run_command` umum.
- Format data: `json_get`, `json_escape`, `csv_field`,
  `csv_count`, `split`, `trim`, `upper`, `lower`.
- Contoh `examples/jembatan_runtime.dzeck`. Total 182 pengujian.

## [0.7.0] — 2026-12-21

### Ditambahkan — Fase 7

- FFI lengkap: fungsi variadic (`...`), callback pointer fungsi
  `fn(A) -> B`, pointer mentah `*mut T`/`*const T` dan `null`,
  serta `bool`/`char`/struct-pointer di batas `extern "C"`.
- Generator binding: `dzeckc --bindgen berkas.h` menghasilkan
  deklarasi `extern "C"` DZECK; `dzeckc --emit-header berkas.dzeck`
  menghasilkan header C.
- Contoh `examples/ffi_lengkap.dzeck`. Total 181 pengujian.

## [0.6.0] — 2026-12-21

### Ditambahkan — Fase 6

- Self-hosting: `selfhost/dzeckc.dzeck`, compiler DZECK yang
  ditulis dalam DZECK (lexer, parser, codegen x86-64 subset inti).
  Bootstrap tiga tahap terverifikasi: assembly hasil stage2 dan
  stage3 identik byte-per-byte.
- Stdlib baru: `chars(String) -> Vec<char>` dan
  `join(Vec<String>, pemisah) -> String`.
- `&mut T` kini dapat dipakai sebagai `&T`; pinjaman argumen
  panggilan berakhir sesudah panggilan.

## [0.5.0] — 2026-12-21

### Ditambahkan — Fase 5

- Ownership: move semantics untuk tipe heap (E0501 use-after-move),
  borrow `&T`/`&mut T` dengan pemeriksaan konflik (E0502), larangan
  move keluar field/indeks/referensi (E0503), `.clone()` salin dalam,
  dan drop/free heap otomatis rekursif di akhir lingkup.
- Standard library inti: `args`, `read_file`, `write_file`,
  `append_file`, `file_exists`, `read_line`, `parse_i64`,
  `parse_f64`, `to_string`, `env_var`, `exit`, `abs_i64`,
  `min_i64`, `max_i64`, `sqrt_f64`, `pow_f64`.
- Contoh `examples/ownership.dzeck` dan `examples/berkas.dzeck`.
- Total 179 pengujian, seluruhnya lulus.

## [0.4.2] — 2026-12-21

### Diperbaiki — audit penyempurnaan Fase 4

Sebelumnya 0.4.1 memperbaiki slot temporer pemanggilan bersarang.
Audit 66 program probe (struct/enum/match/generik/koleksi/modul)
menemukan dan memperbaiki:

- `Vec<i32>=` tanpa spasi gagal parse (`>=` tidak dipecah parser).
- Pola match negatif (`-3`) ditolak di luar rentang.
- Pola match bersarang (`Option::Some(Option::Some(n))`) belum
  bertipe dan belum diuji tag-nya; kini penuh termasuk pemeriksaan
  kelengkapan matriks pola dan match bool true/false.
- Float yang masuk Vec/Map/Option lewat push/set/contains/insert/
  unwrap_or rusak (register ABI float vs bit heap runtime).
- Iterasi `for c in "a😀b"` menghasilkan karakter salah sesudah
  karakter multi-byte.
- Inferensi generik dari argumen `Vec<T>` (`pertama([9, 8])`) gagal.
- `pub` pada field dan metode kini ditegakkan antar-berkas (E0402),
  termasuk literal struct ber-field privat.
- `Vec::contains` untuk elemen struct/enum/koleksi ditolak jelas
  (sebelumnya membandingkan pointer diam-diam).
- Ditambahkan `for mut p in vec` agar field elemen dapat diubah.
- Total 176 pengujian, seluruhnya lulus.

## [0.4.0] — 2026-12-21

### Ditambahkan — FASE 4: Struct, enum, match, generik, koleksi, modul

- `struct` dengan field, literal struct, akses/penugasan field,
  blok `impl` dengan metode `self` dan fungsi terkait
  (`Titik::baru(...)`).
- `enum` dengan payload, konstruksi varian (`Bentuk::Lingkaran(r)`),
  dan `match` sebagai ekspresi dengan pemeriksaan kelengkapan
  (E0217); pola varian, literal, pengikatan, dan `_`.
- Generik terbatas: `struct Kotak<T>`, `enum Hasil<T>`,
  `fn identitas<T>`, `impl<T>` — dimonomorfisasi saat lowering
  (instansiasi per kombinasi tipe yang dipakai).
- Koleksi: `Vec<T>` (literal `[1, 2, 3]`, `push`/`pop`/`get`/`set`/
  `len`/`is_empty`/`contains`, indeks, iterasi `for`), `Map<K, V>`
  (hash table, `insert`/`get`/`contains_key`/`remove`/`len`),
  `Option<T>` (`Some`/`None`, `is_some`/`is_none`/`unwrap_or`),
  dan metode String (`len`/`is_empty`/`contains`/`starts_with`/
  `push_str`, indeks karakter, iterasi karakter).
- Sistem modul: `mod matematika;` memuat `matematika.dzeck`,
  `use matematika::tambah;`, jalur `matematika::tambah(...)`,
  visibilitas `pub` ditegakkan (E0401/E0402), diagnostik menunjuk
  berkas modul asal.
- Indeks di luar batas berhenti rapi (pesan + kode keluar 101).
- Contoh baru `examples/struct_enum.dzeck`, `examples/koleksi.dzeck`,
  dan `examples/modul/` (multi-berkas).
- Batas kedalaman parser diturunkan 256 -> 128 (simpul AST Fase 4
  lebih besar; mencegah stack overflow pada thread pengujian).
- Total 173 pengujian, seluruhnya lulus, bersih clippy/rustfmt.

## [0.3.0] — 2026-12-21

### Ditambahkan — FASE 3: Codegen native + FFI C

- `ir`: DZECK IR bertipe — AST yang lolos semantik diturunkan
  menjadi fungsi/slot lokal/string terinternir dengan simbol ABI
  (`main`, `dzeck_<nama>`, nama extern persis). `--emit-ir`
  menampilkan IR.
- `codegen`: backend native x86-64 milik sendiri (bukan LLVM),
  ABI System V AMD64: argumen register/stack, float SSE, rekursi,
  hubung-singkat, perbandingan string, luapan membungkus, dan
  pembagian nol berhenti rapi (pesan + kode keluar 101).
- Runtime kecil dalam assembly hasil backend: `print`/`println`
  nyata untuk integer/float/bool/char/String, penggabungan string
  dan konversi char lewat `malloc`.
- FFI C dasar: blok `extern "C" { fn ...; }` untuk memanggil
  fungsi C (libc maupun objek sendiri lewat `--link`), dan fungsi
  DZECK dapat dipanggil dari C sebagai `dzeck_<nama>`.
- CLI: `-o/--output`, `--build`, `-c` (objek saja, tanpa kewajiban
  `main`), `--link`, `--emit-asm`, `--emit-ir`, `--check`.
  Assembler/linker sistem (`cc`) masih alat bantu sementara.
- Contoh baru `examples/ffi_c.dzeck`; seluruh contoh kini
  dikompilasi dan dijalankan dalam pengujian integrasi.
- Diagnostik baru E0216 (ABI/tipe FFI) dan E0301 (belum dapat
  dibangkitkan, mis. `i128`/`u128`).
- 20 pengujian baru (total 161, seluruhnya lulus, bersih clippy
  dan rustfmt).

## [0.2.1] — 2026-12-21

### Diperbaiki — pengujian menyeluruh Fase 2

- Masukan bersarang sangat dalam (ribuan kurung/blok/uner/else-if/
  penugasan/panggilan) dan rantai operator sangat panjang dulu
  membuat compiler abort karena stack overflow; kini dibatasi
  (256 tingkat rekursi, 512 rantai operator) dan ditolak rapi
  dengan diagnostik E0104.
- Render diagnostik pada baris raksasa satu baris dulu mencetak
  seluruh baris untuk setiap diagnostik (kasus uji 5.000 fungsi:
  keluaran 982 MB, 22 detik); kini baris dipotong menjadi jendela
  di sekitar penunjuk dan hasil pindai baris di-cache
  (kasus yang sama: 1,3 MB, 0,2 detik).
- Berkas berawalan BOM UTF-8 kini diterima.
- `loop { return ...; }` dan `while true { return ...; }` tanpa
  `break` kini diakui pasti mengembalikan nilai.
- Seluruh kode diformat dengan rustfmt dan bersih dari clippy
  (`cargo clippy --all-targets -- -D warnings`).
- 5 pengujian regresi baru (total 141, seluruhnya lulus).

## [0.2.0] — 2026-12-21

### Ditambahkan — FASE 2: Semantic analyzer + type checker

- `semantic`: tabel simbol per blok, deklarasi ganda/tak terdefinisi,
  mutabilitas (`let mut`, parameter, variabel `for`, `const`),
  definite assignment termasuk analisis cabang `if`/`else` dan
  perulangan, serta peringatan variabel/fungsi tak terpakai.
- Type checker dasar: tipe primitif lengkap, inferensi `let` tanpa
  anotasi, pelebaran numerik aman (`i32 + i64 -> i64`), literal
  menyesuaikan tipe yang diduga dan diperiksa rentangnya, aturan
  operator, kondisi `bool`, cabang `if`/`else` bertipe cocok.
- Pemeriksaan fungsi: jumlah/tipe argumen, tipe kembalian,
  kewajiban mengembalikan nilai, ekspresi ekor blok sebagai nilai,
  dan kewajiban `fn main()` tanpa parameter/nilai kembalian.
- Builtin `print`/`println` (tepat satu argumen primitif/`String`),
  dicadangkan agar tidak didefinisikan ulang.
- Diagnostik semantik E0201–E0215 dan peringatan W0201–W0202;
  CLI menjalankan tahap semantik, menampilkan peringatan tanpa
  menggagalkan kompilasi, dan `--ast` kini mencetak hanya kode
  DZECK ke stdout.
- AST mencatat keberadaan `;` (`has_semi`) agar ekspresi ekor
  bernilai dibedakan dari pernyataan yang nilainya dibuang.
- Contoh `alur_kendali.dzeck` diperbaiki menjadi `let mut i`;
  kelima contoh kini valid sampai tahap semantik.
- 49 pengujian baru (total 136, seluruhnya lulus, tanpa warning),
  termasuk integrasi contoh salah semantik.
- Roadmap disusun ulang mengikuti visi **murni + universal**
  (`docs/ROADMAP.md`): self-hosting maju ke Fase 6, interoperabilitas
  bertahap pada Fase 3 dan 7–9, backend native dibangun sendiri
  (bukan LLVM). Katalog kompatibilitas 280 entri dicatat di
  `docs/KATALOG_KOMPATIBILITAS.md`.

## [0.1.0] — 2026-12-21

### Ditambahkan — FASE 1: Fondasi bahasa

- Workspace Cargo dengan crate `dzeckc` (compiler) — tanpa dependensi
  eksternal.
- `token`: definisi token, `Span` posisi baris-kolom, akhiran tipe
  integer/float, kata kunci aktif dan 23 kata kunci cadangan.
- `lexer`: pemindaian karakter menjadi token; literal integer
  (desimal/heksadesimal/oktal/biner, pemisah `_`, akhiran tipe), float
  (pecahan/eksponen/akhiran), string dengan escape `\u{...}`, string
  mentah `r"..."`/`r#"..."#`, karakter; komentar baris dan komentar blok
  bersarang; posisi presisi; pemindaian berlanjut setelah kesalahan.
- `ast`: struktur AST (item fungsi, 9 jenis pernyataan, 15 bentuk
  ekspresi, literal) + pretty-printer AST → kode DZECK yang idempoten.
- `parser`: recursive descent penuh untuk grammar fase 1, dengan
  presedensi standar, if-ekspresi, blok-ekspresi, rentang, pemulihan
  kesalahan mode-panik, dan simpul `Expr::Error`.
- `diagnostics`: mesin diagnostik bergaya rustc (kode E00xx/E01xx,
  potongan sumber, penunjuk `^`, ringkasan jumlah kesalahan).
- CLI `dzeckc`: `--version`, `--help`, `--lex-only`, `--ast`,
  kode keluar 0/1/2.
- 87 pengujian (unit per modul + integrasi berkas contoh + doctest),
  seluruhnya lulus.
- 5 berkas contoh `.dzeck` di `examples/`.
- Dokumentasi: README, GRAMMAR (EBNF penuh), LAPORAN_FASE1, CHANGELOG.

### Keputusan arsitektur

- `compiler` sementara menjadi satu crate dengan modul internal;
  pemecahan menjadi crate terpisah dilakukan saat komponen fase
  berikutnya (semantic, ir, codegen) mulai diimplementasikan.
- Kata kunci fitur lanjutan (struct, enum, trait, match, async, dst.)
- dicadangkan sejak fase 1 agar penambahan grammar di masa depan
  tidak merusak kompatibilitas.
- `if` diposisikan sebagai ekspresi (dapat menjadi nilai), mengikuti
  filosofi Rust; `while`/`loop`/`for` sebagai pernyataan.
- Blok mengizinkan satu ekspresi ekor tanpa `;`.
