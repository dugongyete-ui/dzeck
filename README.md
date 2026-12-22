<div align="center">

# DZECK

[![CI DZECK](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml/badge.svg)](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml)
[![Situs resmi](https://img.shields.io/badge/situs-dzeck-6c5cff)](https://dugongyete-ui.github.io/dzeck/)
[![Registry paket](https://img.shields.io/badge/registry-paket-6c5cff)](https://dzeck-registry-iqw13u.hostkb.com)
[![Playground](https://img.shields.io/badge/playground-coba%20langsung-6c5cff)](https://dzeck-playground-z0lq45.hostkb.com)

**ONE LANGUAGE. EVERY PLATFORM. EVERY POSSIBILITY.**

Bahasa pemrograman universal multi-paradigma — performa tinggi,
keamanan memori, dan sintaks yang nyaman.

Compiler: **dzeckc** · CLI: **dzeck** · Berkas sumber: **.dzeck**

</div>

---

## Status proyek

DZECK dibangun bertahap menuju dua tujuan: **inti 100% murni**
(compiler, standard library, dan tools ditulis dalam DZECK sendiri
melalui self-hosting; bootstrap Rust awal sudah dihapus) dan
**universal** (interoperabilitas dengan semua bahasa dalam
[Katalog Kompatibilitas](docs/KATALOG_KOMPATIBILITAS.md)).
Roadmap lengkap: [docs/ROADMAP.md](docs/ROADMAP.md).

| Fase | Cakupan | Status |
|------|---------|--------|
| 1 | Fondasi bahasa: token, lexer, parser, AST | **SELESAI** (0.1.0) |
| 2 | Semantic analyzer + type checker dasar | **SELESAI** (0.2.0) |
| 3 | Codegen native: DZECK IR, backend sendiri, FFI C dasar | **SELESAI** (0.3.0) |
| 4 | Struct, enum, match, generic terbatas, koleksi, modul | **SELESAI** (0.4.2) |
| 5 | Ownership/borrowing, standard library inti, berkas, argumen CLI | **SELESAI** (0.5.0) |
| 6 | Self-hosting: `selfhost/dzeckc.dzeck` mengompilasi dirinya sendiri (stage2=stage3 identik), diperluas sampai paritas bahasa inti + assembler/linker DZECK | **SELESAI paritas inti** (subset 0.6.0, paritas Tahap 2) |
| 7 | Universal tingkat 1-2: FFI lengkap dan generator binding | **SELESAI** (0.7.0) |
| 8 | Universal tingkat 3: jembatan runtime Python/JS/JVM/.NET, format data/query | **SELESAI** (0.8.0) |
| 9 | Universal tingkat 4: frontend sumber bahasa lain dan target Windows/macOS/ARM/WebAssembly | **SELESAI** (0.9.0, subset) |
| 10 | Concurrency/async, package manager, formatter, LSP, debugger | **SELESAI** (0.10.0) |
| 11 | Pengujian produksi, stabilisasi, dokumentasi, rilis DZECK 1.0 | **SELESAI** (1.0.0) |

> **Jujur soal status (2.2.0 dirilis 2026-12-22 sebagai
> artefak lokal `dist/`; belum diunggah ke GitHub
> Releases/CI saat catatan ini ditulis):** compiler,
> assembler, linker, standard library lapisan atas, dan tools
> kini ditulis dalam DZECK sendiri dan rantai kompilasinya
> berjalan **tanpa `cc` dan tanpa Rust**:
> `selfhost/dzeckc.dzeck` (14.611 baris; enum/match, impl, Map,
> generik, modul, FFI, closure, async, HTTP, SQLite, cek
> semantik/type checker, ownership/borrowing, drop otomatis),
> `tools/asm.dzeck` (assembler x86-64), `tools/link.dzeck`
> (linker ELF), `stdlib/*.dzeck`, dan `tools/fmt|pkg|lsp.dzeck`.
> Buktinya `scripts/paritas-test.sh`: semua contoh resmi +
> website (curl) + 8 tes negatif berkode E + stdlib + tools +
> generasi kedua rantai membangun dirinya lagi, assembly
> generasi pertama dan kedua identik byte-per-byte.
> Ayam-telur self-hosting: satu bibit binary awal tetap perlu;
> bibitnya terlampir di [`bootstrap/`](bootstrap/README.md)
> (Linux x86-64, dibangun rantai DZECK sendiri, hash tercatat,
> bangun ulang identik byte-per-byte) dan CI memakainya tanpa
> Rust. Bootstrap Rust (`compiler/`, Cargo) sudah **DIHAPUS**
> pada 2026-12-22 sesudah paritas terbukti di CI dan fitur
> sisanya dipindahkan ke tools DZECK (frontend subset
> Python/JS/C/Go/Rust/Java/PHP/Ruby/TypeScript/Kotlin/
> Swift/Dart,
> bindgen, target Wasm/ARM/Windows/macOS subset teruji,
> debugger `tools/debug.dzeck`). Sejarah jujurnya: proyek ini
> dimulai dari bootstrap compiler Rust (Fase 1-11, 0.1.0-1.3.0)
> yang dipakai membangun compiler DZECK sampai paritas, lalu
> dibuang. Sekarang seluruh kode proyek adalah **100% DZECK**,
> ditambah satu bibit binary awal di `bootstrap/` (ayam-telur
> self-hosting: binary hasil rantai DZECK sendiri, hash
> tercatat, bangun ulang identik byte-per-byte). Batas lain yang jujur:
> assembler hanya subset assembly keluaran backend DZECK
> (relokasi PC32/PLT32/GOTPCREL di `.text`); linker hanya satu
> berkas `.o`, non-PIE Linux x86-64 glibc, DT_NEEDED selalu
> libc/libm/libpthread/libdl; builtin inti stdlib (print,
> berkas, HTTP, SQLite) masih runtime assembly di compiler,
> `stdlib/*.dzeck` adalah lapisan DZECK di atasnya; target
> selain Linux x86-64 masih subset alat target (i64/String
> literal + struct sederhana/array tetap lokal): Wasm jalan di
> Node, ARM64/Windows/macOS assembly terakit clang menjadi
> objek, dan mode windows-exe/macos-exe/arm64-exe menulis
> executable native langsung dari kode DZECK (PE32+ impor
> KERNEL32, Mach-O impor libSystem, ELF AArch64 statis
> syscall) tanpa clang/cc — tetapi BELUM dijalankan di
> Windows/macOS/ARM asli; buktinya struktur header/impor +
> eksekusi kode mesin x86-64 dengan mock KERNEL32/libSystem
> di Linux + simulasi instruksi AArch64
> (`scripts/target-native-test.sh` 14/14). ARM64/Termux belum terbukti di
> perangkat (docs/TERMUX_ARM64.md). Backend (HTTP terstruktur,
> JSON, HTTPS, statis/upload/session, WebSocket), framework
> routing berbasis berkas + SSR + hot reload + satu binary,
> dan registry paket online sudah ada dan teruji
> (backend 12/12, backend2 15/15, kerangka 19/19,
> registry 15/15, target 20/20, target native 14/14).
> Backend produksi: `stdlib/server.dzeck`
> concurrent + keep-alive + rate limit per IP + CORS + gzip
> + HTTPS TLS dan `stdlib/session.dzeck` session SQLite
> persisten + kedaluwarsa, contoh
> `examples/server_produksi.dzeck`
> (`scripts/backend-produksi-test.sh` 17/17).
> CLI/tools: `stdlib/argumen.dzeck` parser
> argumen (bendera/opsi `--nama=nilai`/pendek gabungan/
> subcommand/`--`, `--help` Indonesia exit 0, galat exit 2),
> `stdlib/terminal.dzeck` warna ANSI sadar TTY
> (`NO_COLOR`/`TERM=dumb`/`CLICOLOR_FORCE`) + progress bar/
> spinner, `stdlib/toml.dzeck` parser TOML subset bergalat
> berbaris, `stdlib/log.dzeck` logging terstruktur
> teks/JSON ke stderr, contoh `examples/cli.dzeck`
> (`scripts/cli-test.sh` 35/35). Compiler tidak berubah.
> Data/biner: `stdlib/bytes.dzeck` byte
> mentah tanpa batas NUL + berkas biner, `base64.dzeck`
> RFC 4648/MIME/URL-safe, `peta.dzeck` hash map kunci
> String/i64/Bytes (FNV-1a), `xml.dzeck`/`yaml.dzeck`
> parser subset bergalat berbaris Indonesia, contoh
> `examples/data_biner.dzeck`
> (`scripts/data-biner-test.sh` 132/132). Compiler
> diperbaiki untuk modul bersarang dan bibit bootstrap
> dibangun ulang genA=genB identik.
> GUI/game dasar: `stdlib/tui.dzeck`
> terminal layar-penuh (layar alternatif, buffer sel +
> render diff, kotak/teks berwarna, ukuran ioctl, mode
> mentah termios, tombol panah/WASD/q) dan
> `stdlib/sdl.dzeck` binding SDL2 dlopen (jendela +
> renderer perangkat lunak + persegi/garis/titik +
> kejadian; libSDL2 2.30.0 di mesin ini terbukti headless
> `SDL_VIDEODRIVER=dummy`, SDL absen = galat jelas),
> contoh `examples/ular.dzeck` (interaktif/`--demo`
> deterministik/`--uji` logika) dan
> `examples/jendela_sdl.dzeck`
> (`scripts/tui-test.sh` 24/24). Compiler tidak berubah.
> Support all lanjutan: frontend subset
> bertambah TypeScript, Kotlin, Swift, Dart (total 12
> bahasa; contoh `examples/frontend/fib.ts|fib.kt|fib.swift|
> fib.dart`), jembatan `ruby_eval`/`php_eval` (+`_arg`/
> `_json`) di `stdlib/jembatan.dzeck` — kode ada tetapi
> **belum terbukti runtime** karena tidak ada interpreter
> ruby/php di VM pengembangan (hasil kosong +
> `ruby=false`/`php=false` teruji)
> (`scripts/support-all2-test.sh` 19/19). Compiler tidak
> berubah; katalog 280 entri tetap visi, bukan 280 bahasa
> jalan.
> Stdlib produksi tahap 2:
> `stdlib/antrean.dzeck` antrean pekerjaan SQLite
> (prioritas/tunda/coba ulang/dead-letter/pulihkan
> terbengkalai), `cache.dzeck` TTL + eviksi LRU,
> `email.dzeck` klien SMTP AUTH PLAIN/LOGIN + STARTTLS/
> TLS implisit + MIME teks/HTML, `webhook.dzeck`
> verifikasi HMAC-SHA256 anti-replay + contoh pembayaran,
> `metrik.dzeck` counter/gauge Prometheus + health JSON
> 200/503, `migrasi.dzeck` migrasi berversi checksum +
> rollback, contoh `examples/produksi.dzeck`, panduan
> `docs/PRODUKSI.md` (`scripts/produksi2-test.sh` 49/49,
> server SMTP Python lokal + integrasi HTTP curl).
> Compiler tidak berubah.
> Tools produksi: `tools/fmt.dzeck`
> formatter penuh token-aware (indentasi + spasi operator/
> koma, generik/uner rapat, idempoten, `-i`/`--check`),
> `stdlib/uji.dzeck` kerangka pengujian (Penguji
> sama_bulat/sama_teks/dekat_angka/dll, saring/diam env,
> ringkasan exit 0/1) + runner `tools/uji.dzeck`
> (berkas/direktori, --saring/--diam/--timeout, argumen
> sesudah `--`), `stdlib/bench.dzeck` benchmark
> (ukur otomatis/ukur_sebanyak, ns/iterasi +
> operasi/detik + ceksum, rangkaian/banding), contoh
> `examples/pengujian.dzeck`. Error compiler nama tak
> terdefinisi/field/metode/varian kini menyarankan nama
> mirip ("; maksud Anda 'println'?", jarak Damerau <= 2);
> bibit `bootstrap/dzeckc-dzeck` dibangun ulang gen1=gen2
> identik (829.016 -> 845.400 byte, `c7857d3c...` ->
> `02dcf4c4...`; asm/link identik). Tesnya
> `scripts/tools-produksi-test.sh` 52/52.
>
> Keamanan/installer/toko: `stdlib/auth.dzeck`
> PBKDF2-HMAC-SHA256 + `stdlib/peran.dzeck` RBAC +
> contoh login aman dan rate limit/reset token registry
> (`scripts/keamanan-test.sh` 41/41); `install.sh`
> installer satu perintah fail-closed hash
> (`scripts/installer-test.sh` 8/8 offline; aset rilis
> belum terbit di GitHub Releases, lihat batas);
> `examples/toko/` toko SQLite + keranjang session +
> checkout (`scripts/toko-test.sh` 22/22);
> Situs/contoh: `stdlib/komponen.dzeck` template komponen
> bersarang + aksesibilitas ARIA/semantik + `periksa_html`,
> `stdlib/i18n.dzeck` kamus/negosiasi Accept-Language/jamak,
> `stdlib/cari_dok.dzeck` indeks pencarian dokumentasi +
> `tools/indeks_dok.dzeck` (`docs/indeks-cari.json` 27
> halaman dimuat pencarian `docs/index.html`), contoh
> `examples/situs_lengkap/` blog+ecommerce+chat+cari docs
> satu binary, panduan [docs/SITUS.md](docs/SITUS.md)
> (`scripts/situs-test.sh` 38/38). Compiler tidak berubah.
> [docs/FASE_100.md](docs/FASE_100.md) 100 fase sisa
> (68 selesai sebagian, 25 belum, 7 butuh perangkat;
> dihitung ulang pada integrasi akhir empat batch
> sesudah 2.2.0, lihat di bawah).
> Keamanan2: CSRF double-submit + header keamanan
> bawaan kerangka (`app.pakai_csrf()`/
> `app.pakai_header_keamanan()`), SHA-256 cepat,
> PBKDF2 bawaan 16384, JWT HS256 ketat
> `stdlib/jwt.dzeck` (RFC 7515 A.1)
> (`scripts/keamanan2-test.sh` 15/15).
> Stdlib2: `stdlib/regex.dzeck` mesin regex sendiri
> berbatas langkah, `stdlib/waktu.dzeck` tanggal/zona/
> DST/format-parse, `stdlib/desimal.dzeck` desimal
> presisi eksak, `stdlib/iterator.dzeck` iterator malas
> + adapter, `stdlib/hasil.dzeck` Hasil/Option
> (`scripts/stdlib2-test.sh` 102/102).
> Web API: `stdlib/graphql.dzeck` GraphQL subset
> query/mutation resolver peta (tanpa SDL/introspeksi/
> subscription), `stdlib/openapi.dzeck` generator
> OpenAPI 3.0.3 JSON dari rute, klien protokol murni
> `stdlib/postgres.dzeck`/`mysql.dzeck`/`redis.dzeck`
> — teruji lawan **mock server protokol lokal**, belum
> server asli; panduan [docs/WEB_API.md](docs/WEB_API.md)
> (`scripts/webapi-test.sh` 109/109).
> Tools2: `tools/lint.dzeck` linter terkonfigurasi,
> `tools/cakupan.dzeck` cakupan baris,
> `tools/profil.dzeck` profiler fn tingkat atas, cache
> inkremental `scripts/rantai-dzeck.sh` (kunci hash
> sumber+modul+binary; `DZECK_TANPA_CACHE=1` melewati)
> (`scripts/tools2-test.sh` 48/48).
> Media: `stdlib/arsip.dzeck` DEFLATE/zlib/gzip/tar/zip
> murni DZECK + `stdlib/png.dzeck` PNG encoder 8 bit &
> decoder color type 0/2/3/4/6 (termasuk Adam7), dua
> arah lawan Python (`scripts/media-test.sh` 86/86).
> Compiler tidak berubah di lima batch terakhir, jadi
> bibit tidak dibangun ulang.
> Media2 (sesudah 2.2.0, belum dirilis): `stdlib/
> wav.dzeck` WAV PCM 8/16/24/32 + float 32/64 baca/tulis
> (extensible/RIFX; mu-law/RF64 ditolak jelas),
> `stdlib/pdf.dzeck` penulis PDF 1.4 (teks WinAnsi font
> standar, bentuk, gambar RGB/JPEG tertanam, metadata
> UTF-16BE), `stdlib/jpeg.dzeck` decoder JPEG baseline
> (abu/YCbCr/RGB/CMYK, sampling 4:4:4-4:1:1, restart;
> progresif ditolak jelas, upsampling nearest),
> `stdlib/grafem.dzeck` klaster grafem UAX #29 subset
> (bendera, emoji ZWJ, aksen, konjungsi Indic). Contoh
> `examples/media2.dzeck`, panduan
> [docs/MEDIA.md](docs/MEDIA.md), tes dua arah lawan
> Python + pdfinfo/pdftotext (`scripts/media2-test.sh`
> 78/78). Compiler tidak berubah di batch media2.
> Bahasa (sesudah 2.2.0, belum dirilis): makro deklaratif
> sederhana `makro nama(p) { ekspresi }`/`nama!(arg)`
> (higiene lokal, bersarang, batas 64, E0219), operator
> overload terbatas lewat metode bernama Indonesia
> (tambah/kurang/.../negasi/ambil/taruh), atribut item
> `#[cfg/turunan/usang/sebaris/uji/izinkan]` (E0220),
> escape Unicode/hex dan char non-ASCII diperbaiki,
> builtin `char_ke_kode`/`kode_ke_char`. Contoh
> `examples/bahasa_baru.dzeck`, panduan
> [docs/GRAMMAR.md](docs/GRAMMAR.md)
> (`scripts/bahasa-baru-test.sh` 31/31 termasuk regresi
> negasi uner f64 di integrasi akhir).
> Jaringan/web (sesudah 2.2.0, belum dirilis):
> `stdlib/dns.dzeck` klien DNS RFC 1035 UDP/TC->TCP
> (A/AAAA/MX/TXT/CNAME/dll., tanpa DNSSEC/DoH),
> `stdlib/ws_klien.dzeck` klien WebSocket RFC 6455
> (handshake terverifikasi, fragmentasi, ping otomatis;
> `wss://` ditolak jelas), `stdlib/kolam_http.dzeck`
> kolam HTTP/1.1 keep-alive (chunked, koneksi basi
> dicoba ulang metode idempoten; http polos saja),
> `stdlib/orm.dzeck` ORM/query builder di atas db
> (JOIN/GROUP BY/HAVING, nilai ter-escape, transaksi
> terverifikasi). Contoh `examples/jaringan_web.dzeck`,
> panduan [docs/JARINGAN_WEB.md](docs/JARINGAN_WEB.md),
> tes lawan mock lokal (`scripts/jaringan-web-test.sh`
> 75/75). Compiler tidak berubah di batch jaringan.
>
> **Integrasi 2.2.0:** semua `scripts/*-test.sh`
> (32 skrip) + `scripts/lsp-test.py` berurutan satu
> putaran dengan `DZECK_TANPA_CACHE=1`, semua exit 0
> tanpa regresi dan tanpa perbaikan kode: async 4/4,
> backend-produksi 17/17, backend 12/12, backend2
> 15/15, bootstrap gen1=gen2 identik, cli 35/35,
> data-biner 132/132, ekosistem 23/23, installer 8/8
> (offline), keamanan 41/41, keamanan2 15/15,
> keandalan-registry 25/25, kematangan2 15/15,
> kematangan3 28/28, kerangka 19/19, media 86/86,
> oauth-github 13/13 (mock lokal), paritas 39/39,
> produksi2 49/49, proxy-https 5/5, registry 15/15,
> stdlib2 102/102, support-all 24/24, support-all2
> 19/19, target-native 14/14, target 20/20, toko
> 22/22, tools-produksi 52/52, tools2 48/48, tui
> 24/24, webapi 109/109 (mock DB lokal), website OK,
> lsp 50/50 (1.080 pemeriksaan bernama + bukti
> bootstrap/website). Bibit: `sha256sum -c
> bootstrap/SHA256SUMS` cocok ketiganya, assembly
> gen1=gen2 identik byte-per-byte (4.009.734 byte);
> dibanding 2.1.0 hanya `dzeckc-dzeck` berubah
> (824.920 -> 845.400 byte, `1357a164...` ->
> `02dcf4c4...`, modul bersarang Batch C + saran nama
> mirip), `asm-dzeck`/`link-dzeck` identik. Artefak
> `dist/` 2.2.0 dibangun `scripts/rilis.sh 2.2.0`
> (tarball sumber, deb amd64 fungsional, deb Termux
> struktur-saja, zip Windows + tarball macOS
> struktur-saja, `dist/SHA256SUMS`); belum diunggah.
>
> **Integrasi akhir empat batch sesudah 2.2.0**
> (bahasa makro/overload/atribut, media2
> WAV/PDF/JPEG/grafem, jaringan DNS/WS-klien/kolam
> HTTP/ORM, situs komponen/i18n/cari/blog-ecommerce-
> chat; belum dirilis): bug negasi uner f64 diperbaiki
> di selfhost (`-0.25`/`-x` dulu -16 karena `neg rax`
> integer pada bit float, kini flip bit tanda
> `xor rax, QWORD PTR [rip+.Lfloat_sign]`; regresi di
> `scripts/bahasa-baru-test.sh` 31/31). Semua
> `scripts/*-test.sh` (36 skrip) + `scripts/lsp-test.py`
> dengan `DZECK_TANPA_CACHE=1` exit 0: bahasa-baru
> 31/31, jaringan-web 75/75 (mock lokal), media2
> 78/78, situs 38/38, dan 32 skrip lama tetap hijau
> (paritas 39/39, webapi 109/109 mock DB lokal, lsp
> 50/50, dst. — daftar lengkap di CHANGELOG), total
> 1.302 pemeriksaan bernama + bukti bootstrap/website.
> Bibit `bootstrap/dzeckc-dzeck` dibangun ulang
> gen1=gen2 identik byte-per-byte (927.336 byte,
> `f0a0ff53...`, assembly 4.403.464 byte;
> asm/link identik, `SHA256SUMS` cocok).
> [docs/FASE_100.md](docs/FASE_100.md) dihitung ulang:
> 68 selesai sebagian, 25 belum, 7 butuh perangkat.
> Belum push/CI/unggah.

### Penyempurnaan batch 1-4 (2.1.0, dirilis 2026-12-22)

1. **Keandalan registry** — endpoint admin backup/restore
   snapshot SQLite (token env, tanpa token nonaktif),
   server keep-alive multi-koneksi, retry otomatis `pkg`
   lawan 5xx/koneksi gagal (`keandalan-registry-test.sh`
   25/25). Volume persisten registry publik belum
   terbukti; backup berkala + restore pengamannya, lihat
   batas di bawah.
2. **Target native dari kode DZECK** — mode
   `windows-exe`/`macos-exe`/`arm64-exe` menulis PE32+/
   Mach-O/ELF AArch64 langsung tanpa clang/cc, subset
   struct/array lokal di semua target
   (`target-native-test.sh` 14/14, mock/simulasi; belum
   dijalankan di Windows/macOS/ARM asli).
3. **Kematangan bahasa** — `i128`/`u128`, rentang terbuka
   dan slice salinan, aritmetika pointer `*mut T`, trait
   metode default + `&dyn Trait`, NLL dasar + lifetime
   bernama; bibit `bootstrap/` diperbarui dari sumber baru
   (`kematangan3-test.sh` 28/28). Integrasi batch 5
   menemukan regresi batch ini di `stdlib/web.dzeck`
   (`&mut buf[0] + 0` kini ditolak E0205) dan
   memperbaikinya lewat pola `wmemcpy` seperti
   `stdlib/saluran.dzeck`, tanpa melemahkan tes.
4. **Support all** — frontend subset bertambah Go, Rust,
   Java, PHP, Ruby (total 8 bersama Python/JS/C); jembatan
   runtime Perl + argumen/JSON Python/JS; katalog
   kompatibilitas berstatus jujur per bahasa
   (`support-all-test.sh` 24/24). Katalog 280 entri adalah
   visi, **bukan** 280 bahasa jalan.

Batch 5 (integrasi) menjalankan **semua** `scripts/*-test.sh`
+ `scripts/lsp-test.py` berurutan: async 4/4, backend 12/12,
backend2 15/15, bootstrap gen1=gen2 identik, ekosistem 23/23,
keandalan-registry 25/25, kematangan2 15/15, kematangan3
28/28, kerangka 19/19, oauth-github 13/13 (mock lokal),
paritas 39/39, proxy-https 5/5, registry 15/15, support-all
24/24, target-native 14/14, target 20/20, website OK,
lsp 50/50 — semua exit 0 sesudah perbaikan `web.dzeck` di
atas (putaran pertama: backend2 7/15 dan kerangka 5/19,
akar yang sama).

**Batas tersisa, persis (2.2.0):** bibit
bootstrap hanya Linux x86-64 glibc; assembler/linker
subset Linux x86-64 (satu `.o`, non-PIE); builtin inti
masih runtime assembly di compiler; `i128` tanpa
const/kunci Map/rentang/indeks/FFI, tanpa cast
penyempitan dan `parse_i128`; slice salinan bukan view;
`&mut dyn`/metode `&mut self`/`Self` pada dyn ditolak;
NLL konservatif di loop/blok luar/tersimpan; frontend
hanya subset 14 bahasa (konstruksi luar ditolak);
jembatan Java/.NET dan Ruby/PHP belum terbukti runtime
(tidak ada interpreter java/dotnet/ruby/php di VM),
runtime Go belum; XML tanpa DTD/skema/entitas buatan,
YAML anchor/alias/tag/merge/dokumen kedua ditolak, TOML
tanpa array-tabel/string multi-baris/tabel inline/
tanggal/inf-nan; String tetap berakhir NUL (data ber-NUL
lewat `stdlib::bytes`); server gzip/TLS bergantung
libz/libssl sistem, panggilan nilai fn 8 argumen masih
rusak, const antar-modul belum bisa diimpor; TUI
karakter lebar ganda/gabungan bisa bergeser, SDL dasar
saja (belum tekstur/font/audio/GPU, butuh libSDL2,
terbukti headless dummy); target non-Linux subset dan
belum jalan di OS/CPU asli, ARM64/Termux belum terbukti
di perangkat; paket Windows/macOS/Termux di `dist/`
masih struktur saja, artefak `dist/` 2.2.0 dibangun
lokal tetapi belum diunggah ke GitHub Releases/CI
(aset installer `curl | sh` bawaan belum hidup sampai
diunggah); klien PostgreSQL/MySQL/Redis baru teruji
lawan mock protokol lokal, belum server asli, tanpa
TLS/pool; GraphQL tanpa SDL/introspeksi/subscription,
OpenAPI JSON saja dari rute manual; regex tanpa
lookahead/lookbehind, zona waktu bukan tzdata penuh,
PBKDF2 bawaan 16384 masih jauh di bawah rekomendasi
OWASP 600.000, CSRF double-submit belum terikat
session server; registry publik di HostKB:
persistensi volume saat redeploy/restart belum
terbukti (DB pernah hilang saat redeploy; backup berkala
+ restore pengamannya), handler terserialisasi satu
mutex, belum verifikasi email/pencabutan token tanpa
pengganti (rate limit + reset token kini ada), paket
lama tanpa namespace masih bisa terbit tanpa token.

## Buat proyek seperti create-next-app

Sesudah DZECK terpasang (`sh install.sh` dari repo/tarball,
memasang perintah `dzeck` + `dzeckc` ke `~/.local/dzeck/bin`),
tidak perlu clone repo lagi untuk mulai — persis pola
`npx create-next-app`:

```sh
dzeck new situs-saya          # website umum bersih (bawaan)
# pilihan lain: dzeck new blog-saya blog | toko | booking | game-ular | game-2d | gui-audio | android
cd situs-saya
dzeck dev                     # Preview: http://localhost:3000
dzeck bangun                  # executable produksi ./situs-saya
dzeck template                # daftar template

# Android ARM64:
dzeck new create-app android
cd create-app
dzeck dev                     # Preview: http://localhost:3000
dzeck android                 # create-app.apk (WebView + native DZECK)
```

Template website bawaan berstruktur `app/` terpecah seperti
Next.js (`app/page.dzeck`, `app/layout.dzeck`,
`app/api/route.dzeck`, `dzeck.toml`); proyek satu berkas
`main.dzeck` lama tetap didukung penuh, hanya bukan bawaan.
`dzeck dev` (proksi dev sendiri) mencetak output rapi ala
`next dev` (siap dalam X dtk, tabel rute, log request,
`--senyap`), hot reload browser otomatis untuk proyek
`app/` maupun satu berkas, dan overlay galat kompilator di
browser saat bangun ulang gagal. `dzeck doctor`/`info`
memeriksa rantai/stdlib/port/proyek; `dzeck service
systemd|docker` men-generate unit/Dockerfile/compose.
Streaming SSE/chunked kini di port yang sama dengan halaman
(`server::layani_aliran`), klien `http_permintaan_aliran`
mendekode chunked per potongan. Panduan:
[docs/PREVIEW.md](docs/PREVIEW.md); bukti:
`scripts/dev-ux-test.sh`, `scripts/doctor-test.sh`,
`scripts/streaming-test.sh`. `dzeck tunnel <port>` (alias `share`) membagikan preview
lewat reverse-tunnel ke server koordinasi self-host
(token tantangan, kuota 2/token, kedaluwarsa, reconnect,
streaming; tes `scripts/tunnel-test.sh` 10/10 lokal), dan
`dzeck deploy` mengunggah chunk+resume ke platform
lokal/self-host (produksi/pratinjau/daftar/hapus/log/
rollback/status, env terenkripsi sisi klien; tes
`scripts/deploy-test.sh` 12/12 lokal). **Jujur: server
koordinasi tunnel + hosting publik DZECK belum live**
(butuh hosting + domain + DNS wildcard + TLS); panduan
[docs/TUNNEL.md](docs/TUNNEL.md) +
[docs/DEPLOY.md](docs/DEPLOY.md). Panduan awam:
[docs/MULAI.md](docs/MULAI.md); template:
[templates/README.md](templates/README.md); Android:
[docs/ANDROID.md](docs/ANDROID.md); bukti:
`sh scripts/buat-test.sh` (7/7) + `scripts/installer-test.sh`
(9/9, termasuk `dzeck new` hasil install dari nol) +
`scripts/android-test.sh` (10/10 struktur APK/DEX/AXML/
native ARM64 + simulasi HTTP; belum HP Android asli).

## Online publik

Sudah hidup dan terverifikasi pada 2026-12-22:

- **Situs resmi:** <https://dugongyete-ui.github.io/dzeck/>
- **Registry paket:** <https://dzeck-registry-iqw13u.hostkb.com>
  — paket pertama `dugongyete-ui/hitung` versi `0.1.0` sudah
  terbit, dan login GitHub nyata (`pkg login-github`) sudah
  berhasil.
- **Playground:** <https://dzeck-playground-z0lq45.hostkb.com>
  — coba DZECK langsung di browser tanpa install.

Login dan pasang paket dari registry publik:

```sh
pkg login-github https://dzeck-registry-iqw13u.hostkb.com
# buka https://github.com/login/device, masukkan kode yang tampil
pkg install dugongyete-ui/hitung "0.1.0" https://dzeck-registry-iqw13u.hostkb.com
```

Catatan jujur: registry publik saat ini di-host di HostKB dan
persistensi basis datanya saat redeploy/restart **belum
terbukti**; paket yang terbit bisa hilang bila container
dibangun ulang tanpa volume persisten. Detail ekosistem:
[docs/EKOSISTEM.md](docs/EKOSISTEM.md); login GitHub:
[docs/OAUTH_GITHUB.md](docs/OAUTH_GITHUB.md).

## Contoh kode

```dzeck
fn main() {
    let name: String = "DZECK";
    let age: i32 = 22;

    print("Hello from " + name);

    if age >= 18 {
        print("Adult");
    }

    let kategori: String = if age >= 18 { "Dewasa" } else { "Anak" };

    for i in 0..10 {
        print(i);
    }
}
```

Grammar lengkap: [docs/GRAMMAR.md](docs/GRAMMAR.md).

## Struktur proyek

```
DZECK/
├── selfhost/               # compiler DZECK (dzeckc.dzeck)
├── tools/                  # assembler, linker, fmt, pkg, lsp (.dzeck)
├── stdlib/                 # standard library kode .dzeck
├── bootstrap/              # bibit binary awal + SHA256SUMS
├── scripts/                # rantai-dzeck.sh, paritas-test.sh, bootstrap-test.sh
├── examples/               # contoh program .dzeck
├── docs/                   # dokumentasi resmi
├── CHANGELOG.md
├── LICENSE                 # MIT
└── README.md
```

## Prasyarat

- Untuk rantai DZECK murni: Linux x86-64 glibc saja. Bibit
  binary di `bootstrap/` menjalankan compiler+assembler+linker
  DZECK; tidak perlu Rust dan tidak perlu `cc`.
- Tidak perlu Rust/Cargo: bootstrap Rust sudah dihapus.

## Build dan pengujian

```bash
# bukti paritas penuh rantai DZECK murni dari bibit bootstrap/
PARITAS_AWAL=bootstrap sh scripts/paritas-test.sh

# kompilasi program dengan rantai DZECK tanpa cc
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh examples/hello.dzeck hello && ./hello

# bukti self-hosting gen1=gen2 dari bibit bootstrap/
sh scripts/bootstrap-test.sh
```

## Penggunaan dzeckc

```bash
dzeckc --version                 # versi compiler
dzeckc contoh.dzeck              # periksa leksikal + sintaksis + semantik
dzeckc contoh.dzeck -o contoh    # kompilasi menjadi executable native
./contoh                         # jalankan
dzeckc program.dzeck --link bantuan.o -o program   # tautkan objek C
dzeckc pustaka.dzeck -c          # kompilasi menjadi berkas objek saja
dzeckc --emit-ir contoh.dzeck    # tampilkan DZECK IR
dzeckc --emit-asm contoh.dzeck   # tampilkan assembly x86-64
dzeckc --lex-only contoh.dzeck   # tampilkan daftar token
dzeckc --ast contoh.dzeck        # tampilkan AST sebagai kode DZECK
dzeckc --help                    # bantuan
```

Contoh keluaran diagnostik (semua galat berkode E0xxx
mencetak berkas:baris:kolom, cuplikan 1-3 baris, tanda
`^`, dan saran perbaikan Indonesia):

```text
error[E0501]: variabel 'a' sudah dipindahkan (move) ke pemilik lain dan tidak dapat dipakai lagi; gunakan .clone() bila masih dibutuhkan
  --> contoh.dzeck:8:13
   |
 7 |     }
 8 |     println(a);
   |             ^
 9 | }
   = saran: gunakan .clone() bila nilai lama masih dibutuhkan, atau pinjam dengan &
```

## Dokumentasi

- [Roadmap murni + universal](docs/ROADMAP.md)
- [100 fase sisa](docs/FASE_100.md)
- [Situs: komponen, i18n, aksesibilitas, pencarian](docs/SITUS.md)
- [Web API: GraphQL/OpenAPI/Redis/PostgreSQL/MySQL](docs/WEB_API.md)
- [Produksi: antrean/cache/email/webhook/metrik/migrasi](docs/PRODUKSI.md)
- [Contoh toko nyata](examples/toko/README.md)
- [ChatGPT sederhana 100% DZECK](docs/CHATGPT_DZECK.md)
- [Katalog Kompatibilitas](docs/KATALOG_KOMPATIBILITAS.md)
- [Grammar resmi (EBNF) + aturan semantik](docs/GRAMMAR.md)
- [Laporan Fase 1](docs/LAPORAN_FASE1.md)
- [Laporan Fase 2](docs/LAPORAN_FASE2.md)
- [Laporan Fase 3](docs/LAPORAN_FASE3.md)
- [Changelog](CHANGELOG.md)

## Kontribusi

Proyek ini mengikuti standar kualitas ketat: tidak ada implementasi
palsu, setiap modul wajib punya pengujian, setiap fitur wajib
terdokumentasi, dan tidak ada klaim fitur sebelum benar-benar teruji.
Seluruh penjelasan pengembang ditulis dalam bahasa Indonesia.

## Lisensi

MIT — lihat [LICENSE](LICENSE).
