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

Hitungan status sesudah integrasi akhir empat batch
paralel 2026-12-22 sesudah 2.2.0 (bahasa makro/overload/
atribut 31/31 termasuk regresi negasi uner f64, media2
WAV/PDF/JPEG/grafem 78/78, jaringan DNS/WS-klien/kolam
HTTP/ORM 75/75, situs komponen/i18n/cari/blog-ecommerce-
chat 38/38) dan bukti perangkat Termux asli fase 64,
dihitung ulang dari tabel di bawah dengan
grep baris `| <no> | ... | <status> |`:
93 selesai sebagian, 1 belum,
6 butuh perangkat (total 100). Belum ada fase yang
selesai penuh. Kenaikan dari 66/27/7 pada integrasi
2.2.0 berasal dari batch bahasa (fase 9 makro dan 11
operator overload: belum -> selesai sebagian) dan bukti
perangkat asli Termux (fase 64: butuh perangkat ->
selesai sebagian); batch
media2/jaringan/situs memperdalam fase yang sudah
selesai sebagian (35/25, 32/33/40/42, 41/96) tanpa
mengubah statusnya.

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
| 6 | Escape string `\u{...}`/`\x..` menjadi byte benar + raw string | Escape string/char di-decode lexer menjadi karakter asli + validasi rentang/surrogate/ASCII (`scripts/bahasa-baru-test.sh` 31/31); sebelumnya rusak diam-diam karena literal penanda escape di sumber compiler sendiri ter-decode generasi sebelumnya menjadi NUL; sisa: raw string subset yang sudah ada belum diuji byte-per-byte menyeluruh | selesai sebagian |
| 7 | Pattern matching lengkap: guard, or-pattern, destructure struct/enum bersarang, exhaustiveness | Tes match + galat non-exhaustive berspan | selesai sebagian |
| 8 | Generik penuh: bounds majemuk, impl generik, associated type, generik const | Tes generik majemuk + paritas self-host | selesai sebagian |
| 9 | Makro deklaratif higienis | `makro nama(p) { ekspresi }` + `nama!(arg)`: substitusi token berkurung, higiene nama lokal let/for, makro bersarang, batas ekspansi 64, galat E0219 Indonesia (`scripts/bahasa-baru-test.sh` 31/31, `examples/bahasa_baru.dzeck`); sisa: tidak diekspor antar-modul, badan satu ekspresi saja (bukan item/pernyataan), binding pola/closure di badan tidak diganti nama, diagnostik belum menunjuk span asal makro | selesai sebagian |
| 10 | Async penuh: trait Future, `select`, timeout, cancellation | Tes async deterministik tanpa sleep rapuh | selesai sebagian |
| 11 | Operator overloading lewat trait (Add/Sub/Index/dll.) | Metode bernama Indonesia pada impl biasa/trait: tambah/kurang/kali/bagi/sisa/sama/kurang_dari/kurang_sama/lebih_dari/lebih_sama/negasi/ambil/taruh, desugar panggilan metode, petunjuk metode pada galat E0205 (`scripts/bahasa-baru-test.sh` 31/31); sisa: `&&`/`||` tidak dapat di-overload, tidak ada trait operator bawaan bernama baku (Tambah dsb. didefinisikan pengguna), penerima generik bergantung tebakan tipe codegen | selesai sebagian |
| 12 | Spesifikasi bahasa 1.0 yang dibekukan + suite uji kesesuaian | Suite spesifikasi jalan di CI, perubahan sintaks wajib edisi baru | Spesifikasi Edisi 1 dibekukan docs/SPESIFIKASI.md + suite 30/30 scripts/spesifikasi-test.sh; sisa CI/label, FFI/modul/async di luar normatif | selesai sebagian |

## Compiler (13–24)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 13 | Panggilan nilai fungsi 8 argumen ke atas benar (bug diketahui) | Tes regresi 8–12 argumen semua tipe | selesai sebagian |
| 14 | Optimasi IR: constant folding, dead-code elimination, inlining, alokasi register lebih baik | Benchmark sebelum/sesudah + paritas tetap identik | selesai sebagian |
| 15 | Debug info DWARF + debugger breakpoint/step/variabel nyata | Sesi debug terekam di tes | selesai sebagian |
| 16 | Kompilasi inkremental + cache modul | Cache `scripts/rantai-dzeck.sh` kunci SHA-256 sumber + modul transitif (mod/use/stdlib) + hash binary rantai; build kedua dari cache identik byte-per-byte dan terukur lebih cepat, ubah modul transitif/binary menginvalidasi (`scripts/tools2-test.sh`); sisa: cache per-modul/objek terpisah (sekarang executable utuh), eviction/batas ukuran, tes paritas wajib `DZECK_TANPA_CACHE=1` agar bukti kompilasi ulang tidak tertutup cache | selesai sebagian |
| 17 | Diagnostik: saran perbaikan otomatis, multi-span, `--explain` per kode E | Saran nama mirip "maksud Anda" (jarak Damerau <= 2) teruji `tools-produksi-test.sh` 52/52; sisa: multi-span, `--explain`, snapshot menyeluruh | selesai sebagian |
| 18 | Lint/warning dapat dikonfigurasi (unused, shadow, dll.) | `tools/lint.dzeck` aturan tidak-terpakai/bayangan/nama, tingkat peringatan/tolak/izinkan dari `--config`/`dzeck-lint.toml`/CLI + `// lint-izinkan:` per baris, tes positif/negatif/konfigurasi `scripts/tools2-test.sh`; sisa: aturan lain (mut tak perlu, kompleksitas), binding pola match/parameter closure, analisis scope/tipe compiler, integrasi LSP | selesai sebagian |
| 19 | Assembler x86-64 subset instruksi umum + relokasi lengkap | Tes rakit-banding per keluarga instruksi | selesai sebagian |
| 20 | Linker multi-objek, PIE, shared library `.so`, arsip `.a` | Executable multi-objek + `.so` dimuat program lain | selesai sebagian |
| 21 | Builtin inti (print, berkas, HTTP, SQLite) dipindah dari runtime assembly ke kode DZECK | Compiler tanpa runtime assembly, paritas hijau | selesai sebagian |
| 22 | Cross-compile semua target dari satu binary tanpa alat luar | Satu binary menghasilkan semua target di CI | selesai sebagian |
| 23 | Fuzzing compiler + korpus regresi + mode sanitizer | Fuzz terjadwal, temuan jadi tes regresi | Fuzz deterministik scripts/fuzz-dzeck.py + korpus 24 + sanitizer subset, tanda-fuzz-audit 58/58; sisa terjadwal/coverage-guided/ASan native | selesai sebagian |
| 24 | Reproduksibilitas: bibit dibangun ulang identik di CI bersih + panduan verifikasi pihak ketiga | Dua build independen hash sama | selesai sebagian |

## Stdlib (25–36)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 25 | String Unicode penuh: grapheme, normalisasi, case folding | `stdlib/grafem.dzeck` klaster grafem subset UAX #29 (GB3-GB13: combining, ZWJ emoji, bendera RI, keycap, Hangul, konjungsi Indic) + builtin `char_ke_kode`/`kode_ke_char` + literal char non-ASCII benar, teruji `scripts/bahasa-baru-test.sh` 31/31; sisa: tabel bukan data Unicode resmi lengkap, normalisasi dan case folding belum ada | selesai sebagian |
| 26 | Koleksi generik penuh: HashMap, HashSet, BTreeMap, antrean prioritas | Tes koleksi + kompleksitas kasar; `stdlib/iterator.dzeck` iterator malas + adapter (petakan/saring/ambil_n/lewati/enumerasi/rantai/gabung, `scripts/stdlib2-test.sh` 102/102) dan `stdlib/desimal.dzeck` desimal presisi eksak (0.1+0.2=0.3, format Indonesia) + `stdlib/hasil.dzeck` Hasil/Option tidak punya nomor fase sendiri; sisa koleksi: BTreeMap/antrean prioritas penuh, iterator atas semua koleksi | selesai sebagian |
| 27 | Tanggal/waktu: zona waktu, format/parse, aritmetika kalender | `stdlib/waktu.dzeck`: Gregorian civil-from-days, kabisat 1900/2000/2100, epoch negatif, ISO 8601 parse/format, pola format/parse nama hari/bulan Indonesia, tambah hari/bulan/tahun jepit akhir bulan, minggu ISO, durasi; zona UTC/WIB/WITA/WIT + Asia tetap + DST aturan modern EU/AS/Sydney terverifikasi lawan zoneinfo 2025, `scripts/stdlib2-test.sh` 102/102; sisa: bukan tzdata penuh (zona bernama terbatas + `zona_tetap`), aturan DST historis, waktu lokal ambigu DST, detik kabisat ditolak, presisi milidetik | selesai sebagian |
| 28 | Regex mesin sendiri (tanpa pustaka luar) | `stdlib/regex.dzeck`: parser DZECK -> bytecode -> VM backtracking DZECK (bukan PCRE/RE2/libc): kelas, `\d\w\s` ASCII, grup bernama/backreference, alternasi, serakah/malas, `{n,m}`, bendera i/m/s sebaris+berlingkup, cari/semua/ganti/pisah; pola katastrofik `(a+)+$` dihentikan batas langkah 200000 bergalat Indonesia, `scripts/stdlib2-test.sh` 102/102; sisa: tanpa lookahead/lookbehind/posesif/atomik (galat jelas), `\w`/kasus hanya ASCII, rentang kelas non-ASCII tidak dijamin, pengulangan dikembangkan maks 1000 | selesai sebagian |
| 29 | Kripto: SHA-2/3, HMAC, KDF kata sandi, API acak aman | HMAC-SHA256 + PBKDF2 vektor RFC 4231/8018, token acak getrandom (`keamanan-test.sh` 41/41); SHA-256 cepat stdlib (inkremental/midstate HMAC/tabel byte, PBKDF2 4096 terukur ~2,8 dtk -> ~0,45 dtk) + JWT HS256 `stdlib/jwt.dzeck` vektor RFC 7515 A.1 (`keamanan2-test.sh` 15/15, unit 24/24); sisa: SHA-3, iterasi PBKDF2 bawaan naik 4096 -> 16384 (~1,8 dtk/login) tetapi masih jauh di bawah rekomendasi OWASP 600.000 karena SHA-256 DZECK tanpa operator bitwise/native | selesai sebagian |
| 30 | Berkas/direktori: walk, metadata, symlink, watch perubahan | Tes filesystem di direktori sementara | selesai sebagian |
| 31 | Proses: spawn dengan pipe, env, sinyal, status keluar terstruktur | Tes proses anak nyata | selesai sebagian |
| 32 | Jaringan TCP/UDP mentah + DNS + IPv6 | Klien DNS murni DZECK `stdlib/dns.dzeck` (RFC 1035 UDP, TC diulang TCP; A/AAAA/NS/CNAME/PTR/MX/TXT/SOA/SRV terformat, tipe lain hex RDATA; lawan mock lokal `scripts/mock-jaringan.py`) + kolam koneksi HTTP/1.1 keep-alive `stdlib/kolam_http.dzeck` (pakai ulang socket per host:port, chunked/1xx, koneksi basi dicoba ulang metode idempoten), teruji `scripts/jaringan-web-test.sh` 75/75, panduan `docs/JARINGAN_WEB.md`; sisa: DNSSEC/EDNS0/DoH/DoT/cache, nama ASCII/punycode saja, server DNS IPv4, kolam http:// polos saja (https belum dipakai ulang), IPv6 mentah menyeluruh belum terbukti | selesai sebagian |
| 33 | Basis data: transaksi, prepared statement, pool, klien Postgres/MySQL | SQLite transaksi/prepared statement teruji batch sebelumnya; klien protokol murni DZECK `stdlib/postgres.dzeck` (frontend/backend v3, auth trust/cleartext/MD5/SCRAM-SHA-256, simple + extended `$1..$n`), `stdlib/mysql.dzeck` (native/caching_sha2 jalur cepat/auth switch, `kueri_param` sisi klien), dan `stdlib/redis.dzeck` (RESP2, pipeline, biner ber-NUL) teruji `scripts/webapi-test.sh` 109/109 — tetapi **lawan mock server protokol lokal** `scripts/mock-webapi.py`, **belum server PostgreSQL/MySQL/Redis asli** (tidak ada servernya di VM); sisa: bukti server asli, TLS klien DB, pool koneksi DB (kolam HTTP keep-alive `stdlib/kolam_http.dzeck` sudah ada, lihat fase 32), prepared statement server MySQL, tipe hasil kaya (bukan teks rata) | selesai sebagian |
| 34 | Serialisasi penuh: JSON derive/skema, TOML/YAML/XML tanpa subset | Tes round-trip dokumen sulit; terkait API: `stdlib/graphql.dzeck` GraphQL subset query/mutation resolver peta (variabel/alias/fragmen/@skip/@include, tanpa SDL/introspeksi/subscription) + `stdlib/openapi.dzeck` generator OpenAPI 3.0.3 JSON dari daftar rute (tanpa YAML, rute didaftarkan manual) teruji `scripts/webapi-test.sh` 109/109, panduan `docs/WEB_API.md`; keduanya tidak punya nomor fase sendiri; sisa: JSON derive/skema, TOML/YAML/XML tanpa subset | selesai sebagian |
| 35 | Kompresi zip/gzip/tar murni DZECK | `stdlib/arsip.dzeck` CRC32/Adler/DEFLATE (inflate stored/fixed/dynamic, encoder fixed-Huffman LZ77)/zlib/gzip multi-member/tar ustar+pax+GNU-longname/zip store+deflate+data-descriptor + `stdlib/png.dzeck` encoder 8 bit & decoder color type 0/2/3/4/6, depth 1/2/4/8/16, tRNS, Adam7; tes dua arah lawan Python `scripts/media-test.sh` 86/86 + `examples/media.dzeck`; sisa: streaming, dynamic-Huffman saat menulis, Zip64/enkripsi/metode zip lain, tar link/device/sparse, PNG tulis palet/interlace/16 bit; media2: `stdlib/wav.dzeck` WAV PCM/float baca-tulis, `stdlib/pdf.dzeck` penulis PDF 1.4 subset, `stdlib/jpeg.dzeck` decoder JPEG baseline subset (progresif ditolak), contoh `examples/media2.dzeck`, panduan `docs/MEDIA.md`, tes `scripts/media2-test.sh` 78/78 | selesai sebagian |
| 36 | Framework uji bawaan: test runner, mock, coverage | `stdlib/uji.dzeck` (Penguji) + `tools/uji.dzeck` runner berkas/direktori teruji 52/52 + `tools/cakupan.dzeck` cakupan baris pernyataan instrumentasi (persen + baris belum tercakup + ambang `--gagal-di-bawah`) teruji `scripts/tools2-test.sh`; sisa: mock, cakupan cabang/kondisi, subcommand `dzeck test` terpadu | selesai sebagian |

## Web (37–48)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 37 | Contoh proyek nyata toko: produk SQLite, keranjang session persisten, checkout form → pesanan + stok | `scripts/toko-test.sh` curl + cookie jar (22/22 saat fase ini dikerjakan); sisa: akun, pembayaran, admin | selesai sebagian |
| 38 | Auth lengkap: hash kata sandi, login/logout, reset, verifikasi email | `stdlib/auth.dzeck` PBKDF2 + `stdlib/peran.dzeck` RBAC + `examples/login_aman.dzeck` daftar/masuk/ganti-sandi/keluar/admin peran teruji 41/41; sisa: reset kata sandi via email, verifikasi email | selesai sebagian |
| 39 | Token CSRF + header keamanan bawaan kerangka | `app.pakai_csrf()` double-submit (cookie HttpOnly SameSite=Lax otomatis, field `_csrf`/header `X-CSRF-Token`, kecuali awalan API) + `app.pakai_header_keamanan()` (nosniff, anti-framing, CSP ketat, referrer, permissions, COOP/CORP; HSTS opt-in HTTPS) di `stdlib/kerangka.dzeck`; POST tanpa/salah token 403, token sah 200, header di 200/403/404 teruji `keamanan2-test.sh` 15/15 + `examples/keamanan_web.dzeck`; sisa: token terikat session server, pemeriksaan Origin, CSP nonce untuk skrip inline | selesai sebagian |
| 40 | ORM/query builder relasi + migrasi dengan rollback | `stdlib/migrasi.dzeck` checksum + transaksi + rollback ke target teruji `produksi2-test.sh` 49/49; `stdlib/orm.dzeck` ORM/query builder di atas `stdlib::db` (model buat_tabel/sisip id terbukti/sisip_banyak/cari_id/perbarui_id/hapus_id, query berantai pilih/dimana/IN/BETWEEN/JOIN/GROUP BY/HAVING/urut/batas, nilai bertipe selalu ter-escape, perbarui/hapus bersyarat wajib, transaksi commit/rollback terverifikasi) teruji `scripts/jaringan-web-test.sh` 75/75, panduan `docs/JARINGAN_WEB.md`; sisa: eager loading/mapping struct otomatis, grup kurung AND/OR bersarang, hasil baris format teks `kolom\|kolom` warisan db (nilai ber-pipa/newline tidak terbedakan, NULL jadi teks kosong) | selesai sebagian |
| 41 | Template: pewarisan layout, komponen, auto-escape menyeluruh | `stdlib/komponen.dzeck` template komponen bernama/bersarang (prop `{{kunci}}` ter-escape, `{{{kunci}}}` mentah tepercaya, slot, `{{>komponen}}` maks 8 tingkat) + pembantu aksesibilitas ARIA/semantik (skip-link/landmark, aria-current, isian berlabel, role search/status/alert) + `periksa_html` heuristik, teruji `scripts/situs-test.sh` 38/38, panduan `docs/SITUS.md`; sisa: pewarisan layout gaya extends/block belum ada (komposisi lewat komponen/slot), auto-escape konteks atribut/URL/JS belum menyeluruh | selesai sebagian |
| 42 | WebSocket pub/sub, room, reconnect klien | Server WS + klien WS murni DZECK `stdlib/ws_klien.dzeck` (RFC 6455: handshake 101 + Sec-WebSocket-Accept dihitung ulang, frame keluar bermask getrandom, fragmentasi dirangkai, ping dibalas pong otomatis, biner ber-NUL utuh, close berkode) teruji lawan mock + interop server DZECK `scripts/jaringan-web-test.sh` 75/75, panduan `docs/JARINGAN_WEB.md`; sisa: pub/sub/room bawaan, reconnect otomatis klien, `wss://` ditolak jelas (TLS belum dirangkai), ekstensi/subprotokol | selesai sebagian |
| 43 | Unggah berkas biner utuh (tanpa potong NUL) + streaming | Tes unggah biner hash sama | selesai sebagian |
| 44 | Server HTTP/2 (dan penilaian HTTP/3) | `stdlib/http2.dzeck` server h2c prior-knowledge murni DZECK: preface/SETTINGS/PING/GOAWAY/RST, HPACK decoder lengkap termasuk Huffman RFC 7541 + tabel dinamis, multiplexing, flow control, CONTINUATION; klien nyata curl/nghttp2 `--http2-prior-knowledge` + klien mentah Python, `scripts/http2-test.sh` 26/26, panduan `docs/HTTP2.md`; sisa: HTTP/2-over-TLS/ALPN (browser), upgrade h2c, server push, handler sekuensial per koneksi, HTTP/3 belum (perlu kripto TLS 1.3 + QUIC + QPACK, dinilai di docs) | selesai sebagian |
| 45 | SSR streaming + hidrasi + routing sisi klien | Contoh SPA terhidrasi di browser | selesai sebagian |
| 46 | Hot reload stateful + halaman galat dev server | Ubah kode, state bertahan, galat tampil | selesai sebagian |
| 47 | Deploy satu binary: unit systemd, reverse proxy, TLS otomatis (ACME) | Deploy bersih dari nol terdokumentasi teruji | selesai sebagian |
| 48 | Observabilitas web: metrik, tracing, log akses terstruktur | `stdlib/metrik.dzeck` counter/gauge Prometheus + `/healthz` JSON teruji integrasi HTTP 49/49; sisa: tracing, log akses terstruktur menyeluruh | selesai sebagian |

## CLI (49–56)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 49 | `dzeck new` scaffolding proyek (template web/CLI/API) | Proyek hasil scaffold langsung jalan | selesai sebagian |
| 50 | Satu CLI terpadu `dzeck build/run/test/fmt/doc/pkg` | Semua subcommand teruji satu binary | selesai sebagian |
| 51 | Manajer versi `dzeckup`: pasang versi, update, rollback | Update lalu rollback teruji | tools/dzeckup.dzeck pasang/perbarui/rollback offline teruji cli-lanjut 44/44; sisa kanal online | selesai sebagian |
| 52 | Shell completion bash/zsh/fish + man page | Completion terpasang dan bekerja | tools/lengkap.dzeck completion bash/zsh/fish + man Indonesia; fish/groff struktural di VM | selesai sebagian |
| 53 | Framework TUI widget lengkap: input, tabel, scroll, fokus | Contoh TUI interaktif teruji | selesai sebagian |
| 54 | REPL interaktif: riwayat, multiline, bantuan | Sesi REPL terekam di tes | tools/repl.dzeck riwayat/multiline/editor TTY teruji; sisa efek samping sesi diulang | selesai sebagian |
| 55 | Profiler CPU/memori + flamegraph | `tools/profil.dzeck` pembungkus fn tingkat atas: panggilan/total/rata-rata/maks waktu inklusif resolusi 1 ms, rekursi terhitung, program contoh terbaca (`scripts/tools2-test.sh`); sisa: sampling CPU, profil memori, flamegraph, metode impl/fn bersarang, resolusi sub-ms, fungsi keluar lewat exit/panic tidak tercatat | selesai sebagian |
| 56 | Alur paket CLI ujung-ke-ujung di proyek baru: init → install → build | Proyek baru memakai paket registry | selesai sebagian |

## GUI (57–63)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 57 | SDL lengkap: tekstur, font, audio, gamepad | Contoh SDL semua subsistem (headless + nyata) | selesai sebagian |
| 58 | Jendela native + widget GUI: tombol, input, layout | Aplikasi GUI contoh jalan | stdlib/gui.dzeck widget/layout/hit-test SDL headless gui-mobile 81/81; sisa widget majemuk/screen reader | selesai sebagian |
| 59 | Binding GPU OpenGL/Vulkan + contoh render | `stdlib/gpu.dzeck` binding OpenGL via dlopen + konteks SDL_GL, shader/program/VAO/VBO/draw/readback; contoh `examples/gpu_segitiga.dzeck` segitiga ter-render piksel tengah tepat di Mesa llvmpipe Xvfb, `scripts/gpu-test.sh` 26/26, panduan `docs/GPU.md`; sisa: GPU fisik/layar asli (langkah uji di UJI_PERANGKAT), Vulkan baru deteksi loader 1.3.275 belum render | selesai sebagian |
| 60 | Text shaping font + IME | Teks kompleks tampil benar | stdlib/bentuk_teks.dzeck bidi/Arab/ligatur/IME subset; bukan HarfBuzz | selesai sebagian |
| 61 | Aksesibilitas: screen reader, navigasi keyboard penuh | Uji aksesibilitas tercatat | Fokus keyboard/pohon akses/kontras WCAG di gui.dzeck; belum AT-SPI/UIA/VoiceOver | selesai sebagian |
| 62 | Game contoh lengkap 2D: aset, suara, level, skor | Game dapat dimainkan ujung-ke-ujung | selesai sebagian |
| 63 | GUI builder/desainer visual | Desain visual menghasilkan kode DZECK | stdlib/builder_gui.dzeck + editor HTML + generator kode teruji ujung-ke-ujung; editor statis | selesai sebagian |

## Mobile (64–70)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 64 | Termux ARM64: rantai DZECK jalan di perangkat Android asli | Paket nyata `dist/dzeck_2.2.0_aarch64.deb` (24.012 byte) berisi binary ARM64 statis hasil target DZECK: dzeck-halo/website/ular/jalankan (interpreter subset) + dzeck-termux, `scripts/termux-test.sh` 16/16 simulasi instruksi+curl; **terbukti di perangkat Termux asli pengguna 2026-12-22: `pkg install dzeck` 2.2.0 berhasil dan `dzeck-halo` mengeluarkan `fib(20) = 6765`**; sisa: compiler penuh ARM64, bukti perangkat untuk dzeck-website/ular/jalankan, dan perluasan subset interpreter (String nilai/Vec/struct/enum/modul) | selesai sebagian |
| 65 | Android: APK contoh DZECK terbangun | Builder tanpa SDK/NDK (`packaging/android/buat_apk.py` Python+OpenSSL): manifest AXML biner, DEX loader Activity/WebView, `lib/arm64-v8a/libdzeck.so` ELF AArch64 ET_DYN hasil target DZECK `android-so` (ekspor JNI_OnLoad/dzeck_main), assets UI, tanda JAR v1, lib sejajar 16K; template `android` + `dzeck new create-app android` + `dzeck android`; `scripts/android-test.sh` 10/10 struktur+simulasi HTTP; **belum dipasang di HP Android asli**, targetSdk 28 sideload, belum Signature Scheme v2/AAB/Play Store/API perangkat native | selesai sebagian |
| 66 | iOS: aplikasi contoh DZECK di perangkat/simulator Apple | Jalan di iOS asli | butuh perangkat |
| 67 | UI mobile: sentuh, layout responsif, navigasi | Contoh UI mobile teruji | stdlib/mobile.dzeck UI sentuh responsif web; bukan native | selesai sebagian |
| 68 | API perangkat: notifikasi, kamera, GPS, penyimpanan | Tiap API terbukti di perangkat | butuh perangkat |
| 69 | Contoh toko mobile memakai backend DZECK yang sama | Toko mobile checkout nyata | Toko mobile checkout backend/session/SQLite sama teruji curl dua arah; web bukan native | selesai sebagian |
| 70 | Pipeline rilis Play Store / TestFlight | Build terunggah ke kanal uji | butuh perangkat |

## Target (71–79)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 71 | Windows: `.exe` hasil DZECK jalan di Windows asli + installer | Log jalan di Windows asli | butuh perangkat |
| 72 | macOS: binary jalan di macOS asli + notarization | Log jalan di Mac asli | butuh perangkat |
| 73 | ARM64 Linux: jalan di perangkat + bibit bootstrap ARM64 | Rantai penuh di ARM64 asli | butuh perangkat |
| 74 | WebAssembly penuh: stdlib web, DOM, WASI | Program Wasm di browser + WASI | selesai sebagian |
| 75 | Backend RISC-V | Executable RISC-V jalan (emulator/perangkat) | target riscv-exe ELF RV64IM simulasi target-baru 17/17; belum CPU/qemu asli | selesai sebagian |
| 76 | musl statis + paket Alpine | Binary statis jalan di Alpine | linux-musl-exe statis jalan + .apk Alpine; belum Alpine asli/tanda tangan | selesai sebagian |
| 77 | FreeBSD/OpenBSD | Rantai jalan di BSD | freebsd/openbsd-exe struktur/syscall; belum OS asli, OpenBSD pinsyscalls | selesai sebagian |
| 78 | Bare metal/embedded (Cortex-M) | Target `cortex-m`/`cortex-m-stm32` di `tools/target.dzeck`: firmware Thumb-2 subset DZECK nyata (fn/rekursi/loop/MMIO/semihosting), vektor SP/Reset, contoh `examples/bare_metal.dzeck`; bukti struktur+simulasi instruksi+disassembly `scripts/bare-metal-test.sh` 10/10, panduan `docs/BARE_METAL.md`; sisa: belum QEMU (tidak ada di VM) dan belum papan asli, tanpa interupsi/clock/FPU | selesai sebagian |
| 79 | Backend bytecode JVM/.NET (bukan hanya jembatan) | Kelas/assembly hasil DZECK jalan | selesai sebagian |

## Ekosistem (80–87)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 80 | Installer satu perintah `curl \| sh` aman: verifikasi hash, PATH, staging atomik | `scripts/installer-test.sh` 8/8 offline + kanal main terbukti unduh nyata; sisa: aset rilis belum terbit di GitHub Releases (`dzeck-2.1.0.tar.gz` 404 saat dicek 2026-12-22; artefak 2.2.0 dibangun lokal belum diunggah), jadi perintah bawaan belum hidup sampai aset diunggah | selesai sebagian |
| 81 | Registry publik: volume persisten terkonfirmasi + backup terjadwal yang terbukti restore | Redeploy tanpa kehilangan paket + restore teruji | selesai sebagian |
| 82 | Registry: verifikasi email, reset token, pencabutan token, rate limit | Rate limit per IP 429+Retry-After (XFF opt-in) + reset token sendiri/admin teruji `keamanan-test.sh` 41/41; sisa: verifikasi email, pencabutan token tanpa pengganti, reset mandiri saat token hilang | selesai sebagian |
| 83 | Paket resmi tambahan terbit di registry (bukan hanya contoh pertama) | Paket resmi terpasang dari registry publik | selesai sebagian |
| 84 | Tanda tangan paket + provenance/SBOM | Paket bertanda tangan terverifikasi klien | stdlib/tools tanda_paket HMAC+SBOM CycloneDX+provenance, pkg/registry integrasi; bukan Ed25519/GPG | selesai sebagian |
| 85 | Distribusi resmi: repo apt, Homebrew tap binary nyata, winget | Pasang dari tiap kanal resmi | selesai sebagian |
| 86 | Ekstensi VS Code terbit di marketplace + LSP penuh (rename, workspace) | Terpasang dari marketplace, LSP teruji | selesai sebagian |
| 87 | Playground: simpan/bagikan kode, contoh interaktif, batas sumber daya | Tautan berbagi jalan, batas terbukti | selesai sebagian |

## Keamanan (88–93)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 88 | Audit keamanan compiler/stdlib + perbaikan temuan | Laporan audit + tes regresi temuan | Audit docs/KEAMANAN.md 7 temuan diperbaiki+regresi termasuk segfault sarang E0221 | selesai sebagian |
| 89 | Fuzzing berkelanjutan parser/server/registry | Fuzz terjadwal, temuan jadi tes | Fuzz parser/JSON/HTTP/registry deterministik + korpus; belum terjadwal berkelanjutan | selesai sebagian |
| 90 | Sandbox eksekusi kode tak tepercaya (playground/registry) | Kode jahat uji terkurung | selesai sebagian |
| 91 | Rantai pasok: semua unduhan di-pin hash, rilis bertanda tangan | Verifikasi gagal bila hash berubah | selesai sebagian |
| 92 | Manajemen rahasia: env aman, redaksi log, rotasi token | Rotasi token registry (sendiri/admin, lama langsung tidak sah) + rotasi kunci webhook HMAC teruji; sisa: redaksi log menyeluruh, rotasi terjadwal | selesai sebagian |
| 93 | `SECURITY.md`, proses disclosure, penomoran CVE | Kebijakan terbit dan terpakai | SECURITY.md disclosure GHSA/CVE; private reporting perlu diaktifkan pemilik | selesai sebagian |

## Dokumentasi (94–97)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 94 | Buku DZECK lengkap pemula → produksi (Bahasa Indonesia) | Buku terbit, contohnya teruji CI | selesai sebagian |
| 95 | Referensi stdlib otomatis lengkap terbit di situs | Setiap fungsi publik terdokumentasi | selesai sebagian |
| 96 | Contoh proyek nyata per domain (toko, API, CLI, game) teruji CI | Tiap contoh punya tes curl/jalan di CI; tambahan batch situs: `examples/situs_lengkap/` blog + ecommerce + chat + pencarian dokumentasi satu binary (CSRF, i18n id/en `stdlib/i18n.dzeck`, indeks cari `stdlib/cari_dok.dzeck` + `tools/indeks_dok.dzeck` -> `docs/indeks-cari.json` 27 halaman dimuat `docs/index.html`), teruji `scripts/situs-test.sh` 38/38; tambahan template siap pakai `templates/{website,blog,toko,game-ular,game-2d}` + `docs/MULAI.md`, teruji `scripts/template-test.sh` 34/34; sisa: contoh domain lain dan bukti CI untuk contoh terbaru (belum push saat catatan ini ditulis) | selesai sebagian |
| 97 | Terjemahan dokumentasi Inggris + glosarium istilah | Docs Inggris setara Indonesia | docs/en/README+GLOSSARY; teks Indonesia normatif, belum setara penuh | selesai sebagian |

## Komunitas (98–100)

| No | Fase konkret | Bukti selesai | Status |
|----|--------------|---------------|--------|
| 98 | `CONTRIBUTING.md`, kode etik, template issue/PR, label | Berkas terbit di repo | CONTRIBUTING/CODE_OF_CONDUCT/template issue PR; label GitHub perlu dibuat pemilik | selesai sebagian |
| 99 | Kanal komunitas pengguna + showcase proyek DZECK | Infrastruktur siap: `docs/KOMUNITAS.md` (kanal, aturan, moderasi, 6 langkah aktivasi pemilik), `docs/showcase.html` 5 proyek nyata repo, templat+contoh entri showcase, `.github/ISSUE_TEMPLATE/showcase.yml`, `scripts/komunitas-test.sh` 11/11; **belum** komunitas hidup: Discussions belum diaktifkan pemilik, belum ada pengguna/entri luar, jadi status tetap belum menurut bukti selesainya | belum |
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
- Batch keamanan2 (2026-12-22) mengerjakan **39**
  (token CSRF double-submit + header keamanan bawaan
  kerangka) dan **29** (SHA-256 cepat, PBKDF2 bawaan
  4096 -> 16384, JWT HS256 `stdlib/jwt.dzeck` vektor
  RFC 7515 A.1); *selesai sebagian*, teruji
  `scripts/keamanan2-test.sh` 15/15. (Catatan lama
  "fase 39 tetap belum" berlaku sebelum batch ini.)
- Batch tools2 (2026-12-22) mengerjakan **16** (cache
  inkremental rantai), **18** (lint), **36** (cakupan
  baris), **55** (profiler sederhana); semuanya *selesai
  sebagian* dengan sisa persis seperti tertulis di
  barisnya, teruji `scripts/tools2-test.sh` 48/48.
- Batch stdlib2 (2026-12-22) mengerjakan **27**
  (tanggal/waktu zona/DST/format/parse) dan **28**
  (regex mesin sendiri berbatas langkah), plus
  `stdlib/desimal.dzeck` (presisi eksak),
  `stdlib/iterator.dzeck`, dan `stdlib/hasil.dzeck`
  yang tidak punya nomor fase sendiri (dicatat di
  baris **26**); semuanya *selesai sebagian* dengan
  sisa persis seperti tertulis di barisnya, teruji
  `scripts/stdlib2-test.sh` 102/102.
- Batch media (2026-12-22) mengerjakan **35**
  (kompresi/arsip murni DZECK + PNG encoder/decoder
  `stdlib/png.dzeck`); *selesai sebagian*, teruji dua
  arah lawan Python `scripts/media-test.sh` 86/86.
- Batch media2 (2026-12-22) mengerjakan **35** lanjutan
  (WAV PCM/float baca/tulis `stdlib/wav.dzeck`, penulis
  PDF subset `stdlib/pdf.dzeck`, decoder JPEG baseline
  subset `stdlib/jpeg.dzeck` — progresif ditolak jelas)
  dan **25** sebagian (klaster grafem UAX #29 subset
  `stdlib/grafem.dzeck`); *selesai sebagian*, teruji
  `scripts/media2-test.sh` 78/78 lawan Python +
  pdfinfo/pdftotext/pdfimages, panduan `docs/MEDIA.md`.
- Batch webapi (2026-12-22) mengerjakan **33** (klien
  PostgreSQL/MySQL/Redis protokol murni — lawan mock
  lokal, belum server asli, lihat barisnya) plus
  GraphQL subset dan generator OpenAPI 3.0.3 yang
  tidak punya nomor fase sendiri (dicatat di baris
  **34**, panduan `docs/WEB_API.md`); *selesai
  sebagian*, teruji `scripts/webapi-test.sh` 109/109.
- Batch bahasa (2026-12-22, sesudah 2.2.0) mengerjakan
  **9** (makro sederhana), **11** (operator overload
  terbatas), **6** (escape Unicode/hex diperbaiki), dan
  **25** (grafem + kode_char), plus atribut item
  cfg/turunan/usang/sebaris/uji/izinkan yang tidak punya
  nomor fase sendiri; semuanya *selesai sebagian* dengan
  sisa persis seperti tertulis di barisnya, teruji
  `scripts/bahasa-baru-test.sh` 31/31 dan bibit bootstrap
  dibangun ulang gen1=gen2 identik. Hitungan sesudah batch
  ini: 68 selesai sebagian, 25 belum, 7 butuh perangkat.
- Batch jaringan/web (2026-12-22, sesudah 2.2.0)
  mengerjakan **32** (klien DNS `stdlib/dns.dzeck` +
  kolam HTTP keep-alive `stdlib/kolam_http.dzeck`),
  **40** (ORM/query builder `stdlib/orm.dzeck`), dan
  **42** sebagian (klien WebSocket
  `stdlib/ws_klien.dzeck`; pub/sub/room/reconnect
  belum); semuanya *selesai sebagian* dengan sisa persis
  seperti tertulis di barisnya, teruji lawan mock lokal
  `scripts/jaringan-web-test.sh` 75/75, panduan
  `docs/JARINGAN_WEB.md`. Compiler tidak berubah di
  batch ini.
- Batch situs/contoh (2026-12-22, sesudah 2.2.0)
  mengerjakan **41** (komponen + aksesibilitas
  `stdlib/komponen.dzeck`) dan **96** (contoh
  `examples/situs_lengkap/` blog+ecommerce+chat+cari
  docs), plus `stdlib/i18n.dzeck` dan
  `stdlib/cari_dok.dzeck` yang tidak punya nomor fase
  sendiri; *selesai sebagian*, teruji
  `scripts/situs-test.sh` 38/38, panduan `docs/SITUS.md`.
  Compiler tidak berubah di batch ini.
- Integrasi akhir empat batch di atas (2026-12-22):
  bug negasi uner f64 (`-0.25`/`-x` menjadi -16 karena
  `neg rax` integer pada bit float) diperbaiki di
  selfhost menjadi flip bit tanda
  `xor rax, QWORD PTR [rip+.Lfloat_sign]`, tes regresi
  ditambah ke `scripts/bahasa-baru-test.sh` (29 -> 31
  pemeriksaan), bibit `bootstrap/dzeckc-dzeck` dibangun
  ulang gen1=gen2 identik byte-per-byte dan
  `SHA256SUMS` diperbarui; hitungan dihitung ulang dari
  tabel: 68 selesai sebagian, 25 belum, 7 butuh
  perangkat. Belum push/CI saat catatan ini ditulis.
- Bukti perangkat Termux asli (2026-12-22): pengguna
  memasang DZECK 2.2.0 dengan `pkg install dzeck` di
  perangkat Android aarch64 miliknya dan `dzeck-halo`
  mengeluarkan `fib(20) = 6765`; fase **64** naik dari
  *butuh perangkat* menjadi *selesai sebagian* (sisa:
  compiler penuh ARM64 dan bukti perangkat untuk
  website/ular/interpreter). Hitungan menjadi 69 selesai
  sebagian, 25 belum, 6 butuh perangkat.
- Batch fase-belum VM (2026-12-22 malam): 20 fase
  belum -> selesai sebagian (12,23,51,52,54,58,60,61,
  63,67,69,75,76,77,84,88,89,93,97,98) teruji
  cli-lanjut 44/44, spesifikasi 30/30,
  tanda-fuzz-audit 58/58, target-baru 17/17,
  gui-mobile 81/81. Sisa belum: 44 HTTP/2, 59 GPU,
  65 APK Android, 78 bare metal, 99 komunitas hidup.
  Hitungan 89/5/6, belum push saat catatan ditulis.
- Dukungan Android inti (2026-12-22 malam): fase **65**
  belum -> selesai sebagian. APK struktur nyata tanpa
  SDK/NDK: AXML biner, DEX loader WebView, native
  ARM64 DZECK `android-so`, tanda JAR v1; template
  android + `dzeck android`; android-test 10/10,
  paritas 39/39. Belum bukti HP asli. Sisa belum:
  44 HTTP/2, 59 GPU, 78 bare metal, 99 komunitas.
  Hitungan 90/4/6.
- Batch fase-belum terakhir + uji perangkat
  (2026-12-23 dini hari): 44 HTTP/2 h2c 26/26 lawan
  curl/nghttp2 nyata, 59 GPU OpenGL segitiga llvmpipe
  26/26, 78 bare metal Cortex-M simulasi 10/10 —
  ketiganya belum -> selesai sebagian. 99 komunitas:
  infrastruktur+showcase siap 11/11 tetapi komunitas
  belum hidup, status tetap belum. Panduan
  `docs/UJI_PERANGKAT.md` memuat langkah uji persis
  6 fase butuh perangkat (66/68/70/71/72/73) + APK 65,
  Termux 64, GPU 59, bare metal 78 untuk pengguna.
  Hitungan 93/1/6.
- Fase berstatus *butuh perangkat* tidak boleh dinaikkan
  statusnya hanya dengan mock/simulasi; buktinya harus dari
  OS/perangkat/akun asli.
