# 100 Fase Sisa DZECK

Daftar konkret pekerjaan sisa sesudah Fase 1–11, Tahap 1–5,
dan batch penyempurnaan menuju 2.2.0 (lihat
[ROADMAP.md](ROADMAP.md) dan status jujur di
[README.md](../README.md)). Seratus fase ini adalah **sisa**,
bukan klaim selesai: tiap fase menyebut bukti yang harus ada
sebelum boleh disebut selesai, dan statusnya hari ini.

Status yang dipakai hanya tiga:

- **selesai sebagian** — subset sudah ada dan teruji; sisa
  persisnya disebut di kolom fase/bukti.
- **belum** — belum ada implementasi yang teruji.
- **butuh perangkat** — bukti akhirnya memerlukan OS,
  perangkat, atau akun asli di luar VM pengembangan ini
  (mock/simulasi/struktur berkas tidak cukup).

Aturan mainnya sama seperti sebelumnya: satu fase selesai
dan teruji dulu baru lanjut, tidak ada fitur diklaim sebelum
ada tesnya, CI hijau, dokumentasi diperbarui bersamaan,
pesan galat Bahasa Indonesia, batas yang belum terbukti
dilaporkan apa adanya.

Hitungan status sesudah integrasi empat batch paralel
2026-12-22 (FASE_100+installer+toko, keamanan,
produksi2, tools): 60 selesai sebagian, 33 belum,
7 butuh perangkat. Belum ada fase yang selesai penuh.

Ringkasan kelompok: Bahasa 1–12 · Compiler 13–24 ·
Stdlib 25–36 · Web 37–48 · CLI 49–56 · GUI 57–63 ·
Mobile 64–70 · Target 71–79 · Ekosistem 80–87 ·
Keamanan 88–93 · Dokumentasi 94–97 · Komunitas 98–100.

## Bahasa (1–12)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 1 | `i128`/`u128` lengkap: const, kunci Map, rentang, indeks, FFI, cast penyempitan, `parse_i128` | Tes kematangan i128 semua jalur + tes negatif overflow | selesai sebagian |
| 2 | Slice sebagai view sejati (bukan salinan), termasuk `&mut` slice dan sub-slice | Tes mutasi lewat slice terlihat di pemilik asal | selesai sebagian |
| 3 | `&dyn Trait` penuh: metode `&mut self`, `Self` pada dyn, trait object bersarang | Tes dyn semua bentuk penerima | selesai sebagian |
| 4 | NLL penuh: loop, blok luar, pinjaman tersimpan; lifetime elision lebih luas | Tes positif/negatif borrow checker per pola | selesai sebagian |
| 5 | `const` antar-modul dapat diimpor + `const fn` | Tes modul const + evaluasi compile-time | selesai sebagian |
| 6 | Escape string `\u{...}`/`\x..` menjadi byte benar + raw string | Tes byte keluaran persis | selesai sebagian |
| 7 | Pattern matching lengkap: guard, or-pattern, destructure struct/enum bersarang, exhaustiveness | Tes match + galat non-exhaustive berspan | selesai sebagian |
| 8 | Generik penuh: bounds majemuk, impl generik, associated type, generik const | Tes generik majemuk + paritas self-host | selesai sebagian |
| 9 | Makro deklaratif higienis | Tes ekspansi makro + diagnostik span asal | belum |
| 10 | Async penuh: trait Future, `select`, timeout, cancellation | Tes async deterministik tanpa sleep rapuh | selesai sebagian |
| 11 | Operator overloading lewat trait (Add/Sub/Index/dll.) | Tes operator tipe buatan pengguna | belum |
| 12 | Spesifikasi bahasa 1.0 yang dibekukan + suite uji kesesuaian | Suite spesifikasi jalan di CI, perubahan sintaks wajib edisi baru | belum |

## Compiler (13–24)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 13 | Panggilan nilai fungsi 8 argumen ke atas benar (bug diketahui) | Tes regresi 8–12 argumen semua tipe | selesai sebagian |
| 14 | Optimasi IR: constant folding, dead-code elimination, inlining, alokasi register lebih baik | Benchmark sebelum/sesudah + paritas tetap identik | selesai sebagian |
| 15 | Debug info DWARF + debugger breakpoint/step/variabel nyata | Sesi debug terekam di tes | selesai sebagian |
| 16 | Kompilasi inkremental + cache modul | Build kedua terukur lebih cepat, hasil identik | belum |
| 17 | Diagnostik: saran perbaikan otomatis, multi-span, `--explain` per kode E | Saran nama mirip "maksud Anda" (jarak Damerau <= 2) teruji `tools-produksi-test.sh` 52/52; sisa: multi-span, `--explain`, snapshot menyeluruh | selesai sebagian |
| 18 | Lint/warning dapat dikonfigurasi (unused, shadow, dll.) | Tes lint positif/negatif + konfigurasi | belum |
| 19 | Assembler x86-64 subset instruksi umum + relokasi lengkap | Tes rakit-banding per keluarga instruksi | selesai sebagian |
| 20 | Linker multi-objek, PIE, shared library `.so`, arsip `.a` | Executable multi-objek + `.so` dimuat program lain | selesai sebagian |
| 21 | Builtin inti (print, berkas, HTTP, SQLite) dipindah dari runtime assembly ke kode DZECK | Compiler tanpa runtime assembly, paritas hijau | selesai sebagian |
| 22 | Cross-compile semua target dari satu binary tanpa alat luar | Satu binary menghasilkan semua target di CI | selesai sebagian |
| 23 | Fuzzing compiler + korpus regresi + mode sanitizer | Fuzz terjadwal, temuan jadi tes regresi | belum |
| 24 | Reproduksibilitas: bibit dibangun ulang identik di CI bersih + panduan verifikasi pihak ketiga | Dua build independen hash sama | selesai sebagian |

## Stdlib (25–36)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 25 | String Unicode penuh: grapheme, normalisasi, case folding | Tes Unicode per skrip | selesai sebagian |
| 26 | Koleksi generik penuh: HashMap, HashSet, BTreeMap, antrean prioritas | Tes koleksi + kompleksitas kasar | selesai sebagian |
| 27 | Tanggal/waktu: zona waktu, format/parse, aritmetika kalender | Tes tanggal tepi (kabisat, DST) | selesai sebagian |
| 28 | Regex mesin sendiri (tanpa pustaka luar) | Tes regex + batas backtracking | belum |
| 29 | Kripto: SHA-2/3, HMAC, KDF kata sandi, API acak aman | HMAC-SHA256 + PBKDF2 vektor RFC 4231/8018, token acak getrandom (`keamanan-test.sh` 41/41); sisa: SHA-3, iterasi PBKDF2 bawaan 4096 di bawah rekomendasi OWASP karena SHA-256 DZECK lambat | selesai sebagian |
| 30 | Berkas/direktori: walk, metadata, symlink, watch perubahan | Tes filesystem di direktori sementara | selesai sebagian |
| 31 | Proses: spawn dengan pipe, env, sinyal, status keluar terstruktur | Tes proses anak nyata | selesai sebagian |
| 32 | Jaringan TCP/UDP mentah + DNS + IPv6 | Tes loopback TCP/UDP/IPv6 | selesai sebagian |
| 33 | Basis data: transaksi, prepared statement, pool, klien Postgres/MySQL | Tes lawan server basis data nyata | selesai sebagian |
| 34 | Serialisasi penuh: JSON derive/skema, TOML/YAML/XML tanpa subset | Tes round-trip dokumen sulit | selesai sebagian |
| 35 | Kompresi zip/gzip/tar murni DZECK | Tes round-trip + baca arsip alat lain | belum |
| 36 | Framework uji bawaan: test runner, mock, coverage | `stdlib/uji.dzeck` (Penguji) + `tools/uji.dzeck` runner berkas/direktori teruji 52/52; sisa: mock, coverage, subcommand `dzeck test` terpadu | selesai sebagian |

## Web (37–48)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 37 | Contoh proyek nyata toko: produk SQLite, keranjang session persisten, checkout form → pesanan + stok | `scripts/toko-test.sh` curl + cookie jar (22/22 saat fase ini dikerjakan); sisa: akun, pembayaran, admin | selesai sebagian |
| 38 | Auth lengkap: hash kata sandi, login/logout, reset, verifikasi email | `stdlib/auth.dzeck` PBKDF2 + `stdlib/peran.dzeck` RBAC + `examples/login_aman.dzeck` daftar/masuk/ganti-sandi/keluar/admin peran teruji 41/41; sisa: reset kata sandi via email, verifikasi email, token CSRF (fase 39) | selesai sebagian |
| 39 | Token CSRF + header keamanan bawaan kerangka | Tes POST tanpa token ditolak | belum |
| 40 | ORM/query builder relasi + migrasi dengan rollback | `stdlib/migrasi.dzeck` checksum + transaksi + rollback ke target teruji `produksi2-test.sh` 49/49; sisa: ORM/query builder relasi | selesai sebagian |
| 41 | Template: pewarisan layout, komponen, auto-escape menyeluruh | Tes render + XSS ter-escape | selesai sebagian |
| 42 | WebSocket pub/sub, room, reconnect klien | Tes banyak klien serentak | selesai sebagian |
| 43 | Unggah berkas biner utuh (tanpa potong NUL) + streaming | Tes unggah biner hash sama | selesai sebagian |
| 44 | Server HTTP/2 (dan penilaian HTTP/3) | Klien HTTP/2 nyata lawan server DZECK | belum |
| 45 | SSR streaming + hidrasi + routing sisi klien | Contoh SPA terhidrasi di browser | selesai sebagian |
| 46 | Hot reload stateful + halaman galat dev server | Ubah kode, state bertahan, galat tampil | selesai sebagian |
| 47 | Deploy satu binary: unit systemd, reverse proxy, TLS otomatis (ACME) | Deploy bersih dari nol terdokumentasi teruji | selesai sebagian |
| 48 | Observabilitas web: metrik, tracing, log akses terstruktur | `stdlib/metrik.dzeck` counter/gauge Prometheus + `/healthz` JSON teruji integrasi HTTP 49/49; sisa: tracing, log akses terstruktur menyeluruh | selesai sebagian |

## CLI (49–56)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 49 | `dzeck new` scaffolding proyek (template web/CLI/API) | Proyek hasil scaffold langsung jalan | selesai sebagian |
| 50 | Satu CLI terpadu `dzeck build/run/test/fmt/doc/pkg` | Semua subcommand teruji satu binary | selesai sebagian |
| 51 | Manajer versi `dzeckup`: pasang versi, update, rollback | Update lalu rollback teruji | belum |
| 52 | Shell completion bash/zsh/fish + man page | Completion terpasang dan bekerja | belum |
| 53 | Framework TUI widget lengkap: input, tabel, scroll, fokus | Contoh TUI interaktif teruji | selesai sebagian |
| 54 | REPL interaktif: riwayat, multiline, bantuan | Sesi REPL terekam di tes | belum |
| 55 | Profiler CPU/memori + flamegraph | Profil program contoh terbaca | belum |
| 56 | Alur paket CLI ujung-ke-ujung di proyek baru: init → install → build | Proyek baru memakai paket registry | selesai sebagian |

## GUI (57–63)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 57 | SDL lengkap: tekstur, font, audio, gamepad | Contoh SDL semua subsistem (headless + nyata) | selesai sebagian |
| 58 | Jendela native + widget GUI: tombol, input, layout | Aplikasi GUI contoh jalan | belum |
| 59 | Binding GPU OpenGL/Vulkan + contoh render | Segitiga GPU ter-render | belum |
| 60 | Text shaping font + IME | Teks kompleks tampil benar | belum |
| 61 | Aksesibilitas: screen reader, navigasi keyboard penuh | Uji aksesibilitas tercatat | belum |
| 62 | Game contoh lengkap 2D: aset, suara, level, skor | Game dapat dimainkan ujung-ke-ujung | selesai sebagian |
| 63 | GUI builder/desainer visual | Desain visual menghasilkan kode DZECK | belum |

## Mobile (64–70)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 64 | Termux ARM64: rantai DZECK jalan di perangkat Android asli | Rekaman/log dari perangkat asli | butuh perangkat |
| 65 | Android: APK contoh DZECK terbangun (NDK) | APK terpasang dan jalan | belum |
| 66 | iOS: aplikasi contoh DZECK di perangkat/simulator Apple | Jalan di iOS asli | butuh perangkat |
| 67 | UI mobile: sentuh, layout responsif, navigasi | Contoh UI mobile teruji | belum |
| 68 | API perangkat: notifikasi, kamera, GPS, penyimpanan | Tiap API terbukti di perangkat | butuh perangkat |
| 69 | Contoh toko mobile memakai backend DZECK yang sama | Toko mobile checkout nyata | belum |
| 70 | Pipeline rilis Play Store / TestFlight | Build terunggah ke kanal uji | butuh perangkat |

## Target (71–79)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 71 | Windows: `.exe` hasil DZECK jalan di Windows asli + installer | Log jalan di Windows asli | butuh perangkat |
| 72 | macOS: binary jalan di macOS asli + notarization | Log jalan di Mac asli | butuh perangkat |
| 73 | ARM64 Linux: jalan di perangkat + bibit bootstrap ARM64 | Rantai penuh di ARM64 asli | butuh perangkat |
| 74 | WebAssembly penuh: stdlib web, DOM, WASI | Program Wasm di browser + WASI | selesai sebagian |
| 75 | Backend RISC-V | Executable RISC-V jalan (emulator/perangkat) | belum |
| 76 | musl statis + paket Alpine | Binary statis jalan di Alpine | belum |
| 77 | FreeBSD/OpenBSD | Rantai jalan di BSD | belum |
| 78 | Bare metal/embedded (Cortex-M) | Firmware contoh jalan di papan | belum |
| 79 | Backend bytecode JVM/.NET (bukan hanya jembatan) | Kelas/assembly hasil DZECK jalan | selesai sebagian |

## Ekosistem (80–87)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 80 | Installer satu perintah `curl \| sh` aman: verifikasi hash, PATH, staging atomik | `scripts/installer-test.sh` 8/8 offline + kanal main terbukti unduh nyata; sisa: aset rilis `dzeck-2.1.0.tar.gz` belum terbit di GitHub Releases (404 saat dicek 2026-12-22), jadi perintah bawaan belum hidup sampai aset diunggah | selesai sebagian |
| 81 | Registry publik: volume persisten terkonfirmasi + backup terjadwal yang terbukti restore | Redeploy tanpa kehilangan paket + restore teruji | selesai sebagian |
| 82 | Registry: verifikasi email, reset token, pencabutan token, rate limit | Rate limit per IP 429+Retry-After (XFF opt-in) + reset token sendiri/admin teruji `keamanan-test.sh` 41/41; sisa: verifikasi email, pencabutan token tanpa pengganti, reset mandiri saat token hilang | selesai sebagian |
| 83 | Paket resmi tambahan terbit di registry (bukan hanya contoh pertama) | Paket resmi terpasang dari registry publik | selesai sebagian |
| 84 | Tanda tangan paket + provenance/SBOM | Paket bertanda tangan terverifikasi klien | belum |
| 85 | Distribusi resmi: repo apt, Homebrew tap binary nyata, winget | Pasang dari tiap kanal resmi | selesai sebagian |
| 86 | Ekstensi VS Code terbit di marketplace + LSP penuh (rename, workspace) | Terpasang dari marketplace, LSP teruji | selesai sebagian |
| 87 | Playground: simpan/bagikan kode, contoh interaktif, batas sumber daya | Tautan berbagi jalan, batas terbukti | selesai sebagian |

## Keamanan (88–93)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 88 | Audit keamanan compiler/stdlib + perbaikan temuan | Laporan audit + tes regresi temuan | belum |
| 89 | Fuzzing berkelanjutan parser/server/registry | Fuzz terjadwal, temuan jadi tes | belum |
| 90 | Sandbox eksekusi kode tak tepercaya (playground/registry) | Kode jahat uji terkurung | selesai sebagian |
| 91 | Rantai pasok: semua unduhan di-pin hash, rilis bertanda tangan | Verifikasi gagal bila hash berubah | selesai sebagian |
| 92 | Manajemen rahasia: env aman, redaksi log, rotasi token | Rotasi token registry (sendiri/admin, lama langsung tidak sah) + rotasi kunci webhook HMAC teruji; sisa: redaksi log menyeluruh, rotasi terjadwal | selesai sebagian |
| 93 | `SECURITY.md`, proses disclosure, penomoran CVE | Kebijakan terbit dan terpakai | belum |

## Dokumentasi (94–97)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 94 | Buku DZECK lengkap pemula → produksi (Bahasa Indonesia) | Buku terbit, contohnya teruji CI | selesai sebagian |
| 95 | Referensi stdlib otomatis lengkap terbit di situs | Setiap fungsi publik terdokumentasi | selesai sebagian |
| 96 | Contoh proyek nyata per domain (toko, API, CLI, game) teruji CI | Tiap contoh punya tes curl/jalan di CI | selesai sebagian |
| 97 | Terjemahan dokumentasi Inggris + glosarium istilah | Docs Inggris setara Indonesia | belum |

## Komunitas (98–100)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 98 | `CONTRIBUTING.md`, kode etik, template issue/PR, label | Berkas terbit di repo | belum |
| 99 | Kanal komunitas pengguna + showcase proyek DZECK | Komunitas hidup, showcase terisi | belum |
| 100 | Rilis berkala terjadwal + kebijakan LTS + roadmap publik diperbarui tiap rilis | Dua rilis berurutan sesuai jadwal | selesai sebagian |

## Cara membaca daftar ini

- Nomor fase adalah urutan kelompok, bukan janji urutan
  pengerjaan; prioritas dipilih per batch dan dicatat di
  CHANGELOG.
- Fase yang dikerjakan pada batch installer + toko
  (2026-12-22): **37** (contoh toko) dan **80** (installer
  satu perintah), keduanya *selesai sebagian* dengan sisa
  persis seperti tertulis di barisnya — bukan selesai penuh.
- Batch keamanan (2026-12-22) mengerjakan **29, 38, 82,
  92**; batch produksi2 (antrean/cache/email/webhook/
  metrik/migrasi) mengerjakan **40, 48** — antrean, cache,
  email SMTP, dan webhook tidak punya nomor fase sendiri
  di daftar ini; batch tools (fmt/uji/bench/did-you-mean)
  mengerjakan **17, 36**. Semuanya *selesai sebagian*.
- Fase **39** (token CSRF) tetap *belum*: batch keamanan
  tidak mengerjakannya, tidak ada kode CSRF di repo.
- Fase berstatus *butuh perangkat* tidak boleh dinaikkan
  statusnya hanya dengan mock/simulasi; buktinya harus dari
  OS/perangkat/akun asli.
