# Changelog DZECK

Semua perubahan penting pada proyek DZECK didokumentasikan di sini.
Format mengikuti [Keep a Changelog](https://keepachangelog.com/id/1.1.0/)
dan versi mengikuti [Semantic Versioning](https://semver.org/lang/id/).

## [Belum dirilis] — backup registry streaming chunked

### Diperbaiki

- `GET /admin/backup` registry tidak lagi memuat seluruh
  basis data + base64 + JSON di memori (Vec per byte 8x
  ukuran, salinan berlapis, encode kuadratik, temporer
  String per karakter yang bocor — terukur RSS naik
  ~45 MB per backup basis data 8 MiB dan respons
  terpotong `IncompleteRead`/502 di HostKB 128 MB).
  Kini snapshot `VACUUM INTO` ke berkas sementara unik
  per koneksi di dalam mutex handler, lalu dua lintasan
  streaming per potongan 48 KiB di luar mutex: sha256
  base64 inkremental (EVP OpenSSL, cadangan sha256
  DZECK) dan pengiriman `Transfer-Encoding: chunked`
  dari buffer mentah yang dipakai ulang, tanpa String
  per potongan. Bentuk JSON sama persis
  (`format`/`dibuat_ms`/`ukuran_byte`/`sha256_base64`/
  `data_base64`), keep-alive tetap jalan. Batas ukuran
  bisa diturunkan lewat env
  `DZECK_REGISTRY_BACKUP_MAKS_BYTE` (bawaan 48 MiB,
  dijepit 1 KiB..48 MiB); di atas batas menjawab 413
  sebelum mengirim apa pun. Terukur basis data 8 MiB:
  RSS puncak 4,1 -> 12,8 MB dan plateau pada backup
  berulang, waktu 22 -> 3,6 detik. Batas jujur: restore
  masih memuat body utuh di memori. Tes
  `scripts/keandalan-registry-test.sh` menambah bukti
  chunked, backup 6 MiB utuh + kenaikan VmHWM < 32 MiB,
  keep-alive sesudah backup, dan 413 env batas.

## [Belum dirilis] — rute aliran/SSE app/ satu port

### Ditambah

- Konvensi `app/` untuk SSE/streaming tanpa `main.dzeck`
  kustom: berkas route mendefinisikan
  `pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool`
  (sendiri atau menemani `pub fn tangani`, metode dari
  `// metode:`), memakai `server::aliran_mulai`/
  `aliran_sse`/`aliran_selesai`. Generator
  `tools/kerangka.dzeck` mendaftarkannya
  (`app.aliran`, dispatcher `rute::tangani_aliran_request`)
  dan entry hasil generate memakai
  `server::layani_aliran` sehingga rute biasa + SSE satu
  port; tanpa rute aliran entry tetap `http_serve`.
  `stdlib::kerangka` mendapat `Aplikasi.aliran`/
  `tangani_aliran` (middleware + CSRF yang sama, `false`
  tanpa memulai aliran meneruskan ke handler biasa,
  405/403 mengenal rute aliran). Tes regresi proyek
  hanya `app/` + `dzeck.toml` di
  `scripts/kerangka-test.sh` (SSE berurutan + rute biasa
  konkuren satu port, param, campur tangani+aliran,
  CSRF, 405). Batas: header keamanan/Set-Cookie CSRF
  otomatis tidak diterapkan ke respons aliran; handler
  aliran konkuren wajib aman-thread; `main.dzeck` kustom
  lama wajib memakai `layani_aliran` sendiri.

## [Belum dirilis] — perbaikan dzeck-website Termux (SIGSYS)

### Diperbaiki

- `dzeck-website` di Termux HP pengguna mati dengan
  `Unknown signal 31` sesudah mencetak alamat: seccomp
  aplikasi Android memblokir syscall `accept` warisan
  (202) yang tidak dipakai Bionic. `terima()` di
  `tools/target.dzeck` (arm64-exe/android-so) kini
  memakai `accept4` (242, SOCK_CLOEXEC). Simulator
  `scripts/bukti-target-native.py` menolak 202 meniru
  seccomp. Paket Termux naik 2.2.3 + repo apt dibangun
  ulang; uji ulang di perangkat menunggu pengguna.

## [Belum dirilis] — fase belum terakhir + uji perangkat

### Ditambah

- Fase 44 HTTP/2: `stdlib/http2.dzeck` server h2c
  prior-knowledge murni DZECK (HPACK + Huffman RFC 7541,
  multiplexing, flow control), contoh
  `examples/http2.dzeck`, tes lawan curl/nghttp2 nyata
  `scripts/http2-test.sh` 26/26, `docs/HTTP2.md`
  termasuk penilaian HTTP/3. Batas: tanpa TLS/ALPN.
- Fase 59 GPU: `stdlib/gpu.dzeck` binding OpenGL
  dlopen + konteks SDL_GL, contoh segitiga ter-render
  piksel tepat di llvmpipe Xvfb, `scripts/gpu-test.sh`
  26/26, `docs/GPU.md`. Vulkan baru deteksi loader;
  GPU fisik belum.
- Fase 78 bare metal: target `cortex-m`/
  `cortex-m-stm32` firmware Thumb-2 subset DZECK +
  MMIO/semihosting, `scripts/bare-metal-test.sh` 10/10
  simulasi, `docs/BARE_METAL.md`. QEMU/papan asli belum.
- Fase 99 komunitas: infrastruktur `docs/KOMUNITAS.md`,
  `docs/showcase.html`, templat entri + issue showcase,
  `scripts/komunitas-test.sh` 11/11. Komunitas belum
  hidup (aktivasi Discussions oleh pemilik + pengguna
  asli), status fase tetap belum.
- `docs/UJI_PERANGKAT.md`: langkah uji persis untuk
  pengguna — 6 fase butuh perangkat (66 iOS, 68 API
  perangkat, 70 Play/TestFlight, 71 Windows, 72 macOS,
  73 ARM64) + APK Android, Termux, GPU, bare metal;
  ditandai mana yang bisa sekarang dari HP.
- Hitungan 100 fase: 93 selesai sebagian, 1 belum
  (99 komunitas hidup), 6 butuh perangkat.

## [Belum dirilis] — tunnel + deploy lokal/self-host (P0.1/P0.2)

### Ditambah

- Deploy gabungan ke aplikasi playground satu port
  (`playground/server.py` + `deploy/playground/Dockerfile`):
  playground tetap `/` + `/run`, platform deploy jalan internal
  dan diproksi `/deploy/status`, `/api/deploy/*`,
  `/a/<app-id>/...` (SSE streaming; WebSocket belum), supaya
  HostKB tidak perlu aplikasi ketiga. Aktif hanya bila
  `DZECK_DEPLOY_TOKEN(S)`/`DZECK_DEPLOY_REGISTRY` diatur (tanpa
  itu `/deploy/status` 503 + alasan); `DZECK_DEPLOY_URL_BASIS`
  membuat URL aplikasi `<basis>/a/<app-id>/`. Pemisahan uid
  playground (10001) vs deploy+data (10002). Tes
  `scripts/playground-deploy-test.sh` 7/7; panduan
  `docs/DEPLOY.md` seksi gabungan playground.

- `tools/tunnel.dzeck` + `dzeck tunnel|share <port>` /
  `dzeck tunnel-server`: reverse-tunnel koneksi keluar,
  subdomain acak, token hash tantangan, kuota 2/token,
  kedaluwarsa (bawaan 60 menit, maks 24 jam), reconnect
  otomatis subdomain sama, Ctrl-C membersihkan, streaming
  SSE mentah, batas bandwidth. Tes
  `scripts/tunnel-test.sh` 10/10 lawan server lokal;
  panduan `docs/TUNNEL.md`. Jujur: server koordinasi
  publik belum live (hosting/domain/DNS wildcard/TLS).
- `tools/deploy.dzeck` + `dzeck deploy [--produksi|
  --pratinjau]`, `daftar-deploy`, `hapus-deploy`,
  `log-deploy`, `rollback-deploy`, `status-deploy`,
  `deploy-server`: bangun proyek app/ (atau main.dzeck
  lama), upload chunk 16 KiB + resume + SHA-256, env
  terenkripsi sisi klien, platform menjalankan binary
  dengan `PORT`, URL `<nama>-<hash>.<domain>`, health,
  rollback, log 200 baris, `/status` publik JSON, login
  token `pkg login-github`/operator. Tes
  `scripts/deploy-test.sh` 12/12 lawan platform lokal;
  panduan `docs/DEPLOY.md`. Jujur: hosting publik belum
  live; target Linux x86-64 glibc; tanpa isolasi container.
- Installer memasang `bin/tunnel` + `bin/deploy`.
- Image deploy `deploy/tunnel/Dockerfile` +
  `deploy/deploy/Dockerfile` (pola registry: konteks akar
  repo, rantai DZECK murni, baca `PORT`, healthcheck
  `/status`, token wajib sebagai Secret). Platform deploy
  cocok proxy HTTP HostKB (aplikasi di `/a/<app-id>/`);
  tunnel butuh TCP langsung ke port koordinasi, proxy
  HTTP saja tidak cukup. Panduan `docs/TUNNEL.md` +
  `docs/DEPLOY.md`. Docker tidak tersedia di mesin
  pengembangan: tahap build disimulasikan lokal persis
  (rantai dari subset berkas Dockerfile) dan kedua server
  dijalankan + di-curl `/status` 200.

## [Belum dirilis] — dev experience + streaming port-sama

### Ditambah

- Template website bawaan berstruktur `app/` terpecah
  seperti Next.js (`app/page.dzeck`, `app/layout.dzeck`,
  `app/tentang/page.dzeck`, `app/api/route.dzeck`,
  `app/api/halo|sapa/route.dzeck`, `app/kirim/route.dzeck`,
  `dzeck.toml`); generator rute mendukung
  `page.dzeck`/`route.dzeck`. Proyek satu berkas
  `main.dzeck` lama tetap didukung penuh, bukan bawaan.
- `dzeck dev` proksi dev untuk semua proyek web (app/ utama,
  satu berkas lama): output rapi ala `next dev` (siap dalam
  X dtk, tabel rute, Preview), hot reload browser otomatis,
  overlay galat kompilator, log request `GET / 200 3ms`
  (`--senyap`), streaming diteruskan potongan demi
  potongan.
- `dzeck doctor` (rantai, hash bibit SHA256SUMS, stdlib,
  templates, libz/libssl/sqlite, port 3000, struktur
  proyek), `dzeck info`, `dzeck service systemd|docker|
  semua` (unit/Dockerfile/compose).
- Streaming satu port: `server::layani_aliran` (+ konfig/
  TLS) dengan handler aliran `fn(String, i64) -> bool`,
  `aliran_mulai/kirim/sse/selesai` chunked flush per
  potongan; handler lama `fn(String) -> String` tanpa edit.
- Klien chunked: `http::dekode_chunked`, normalisasi
  respons chunked di http_get/https_get, dan
  `http::http_permintaan_aliran` callback per potongan
  (http + https terverifikasi) untuk forwarding AI.
- Contoh chat `POST /api/chat/aliran` SSE di port sama
  (UI fetch streaming; env `DZECK_AI_URL` forwarding).
- Tes `scripts/dev-ux-test.sh`, `scripts/doctor-test.sh`,
  `scripts/streaming-test.sh`; panduan `docs/PREVIEW.md`.

## [Belum dirilis] — P0.3 bug compiler pengganjal produksi

### Diperbaiki

- Use-after-move lewat konkatenasi `+` di dalam argumen
  panggilan fungsi di dalam blok `if` tanpa `else` kini
  ditolak `E0501` (dulu lolos borrow checker dan menjadi
  double-free/use-after-free di runtime): state cabang
  `then` digabung (merge) dengan state sebelum `if`,
  kecuali cabang pasti berhenti (return/break/continue/
  exit/panic/pembungkus gagal yang pasti tidak kembali).
  Clone/reinit di cabang tetap sah. Perbaikan yang sama
  menemukan dan memperbaiki pola move-asli di
  `tools/pkg.dzeck`, `tools/buat.dzeck`, dan compiler
  sendiri. Tes baru `scripts/compiler-test.sh` 20/20.
- `dzeck dev`/`dzeck bangun`/`dzeckc-dzeck` dipanggil
  dengan nama polos lewat PATH (argv[0] tanpa `/`) kini
  menemukan stdlib dan alat rantai: direktori executable
  diselesaikan lewat `/proc/self/exe`, lalu dirname
  argv[0], lalu pencarian di PATH (sebelumnya dir_exe
  kosong -> "modul stdlib tidak ditemukan").
- Diagnostik compiler berkode E0xxx (termasuk galat
  parser `E0101` dan lexer) kini mencetak
  `berkas:baris:kolom`, cuplikan 1-3 baris sumber, tanda
  `^` di kolom galat, dan saran perbaikan singkat
  Indonesia. Token/AST membawa posisi sumber; berkas
  modul/stdlib yang beda tetap ditunjuk berkas asalnya.
- Bibit `bootstrap/dzeckc-dzeck` dibangun ulang titik
  tetap genA=genB assembly, genB=genC binary identik
  byte-per-byte (984.696 byte); asm/link identik bibit
  sebelumnya; `SHA256SUMS` diperbarui.

## [Belum dirilis] — dukungan Android inti

### Ditambah

- APK Android ARM64 tanpa SDK/NDK/Java: target DZECK
  `android-so` menghasilkan `libdzeck.so` ELF AArch64
  ET_DYN PIC (ekspor JNI_OnLoad,
  ANativeActivity_onCreate,
  Java_id_dzeck_app_MainActivity_mulai, dzeck_main);
  `packaging/android/buat_apk.py` (Python stdlib +
  OpenSSL) menulis manifest AXML biner, DEX loader
  Activity/WebView, assets, native lib sejajar 16K,
  tanda JAR v1 (debug sekali pakai atau kunci rilis
  env). Template umum `templates/android`
  (preview komputer + server native subset +
  assets pemuat), `dzeck new create-app android`,
  `dzeck dev`, `dzeck android` -> `create-app.apk`,
  panduan `docs/ANDROID.md` (build/sign/adb install).
  Tes `scripts/android-test.sh` 10/10 (struktur
  AXML/DEX/ELF/tanda + simulasi HTTP native),
  paritas 39/39, buat 7/7, template 56/56,
  target-native 14/14. Jujur: belum dipasang di HP
  Android asli; targetSdk 28 + JAR v1 untuk sideload,
  belum Signature Scheme v2/AAB/Play Store, UI
  WebView + server lokal, belum API perangkat native.

## [Belum dirilis] — dzeck new/dev seperti create-next-app

### Ditambah

- `tools/buat.dzeck` CLI `dzeck`: `dzeck new <nama>
  [template]` menyalin template (website umum bawaan/
  blog/toko/
  booking/game-ular/game-2d/gui-audio) + dzeck.toml,
  `dzeck dev` Preview http://localhost:3000 + bangun ulang
  otomatis saat main.dzeck berubah (proyek app/ ke
  kerangka dev), `dzeck bangun/jalankan/template`.
  Installer memasang
  `bin/dzeck` + `bin/kerangka` dari sumber .dzeck.
  Tes buat 7/7, installer 9/9.

## [Belum dirilis] — batch fase-belum VM 2026-12-22 malam

### Ditambah

- 20 fase belum -> selesai sebagian (12 spesifikasi+suite
  30/30, 23/89 fuzz+korpus, 51 dzeckup, 52 completion/man,
  54 REPL, 58/60/61/63 GUI, 67/69 mobile web, 75 RISC-V,
  76 musl/Alpine, 77 BSD, 84 tanda paket/SBOM, 88 audit
  7 temuan diperbaiki, 93 SECURITY, 97 docs Inggris,
  98 CONTRIBUTING). Tes: cli-lanjut 44/44, spesifikasi
  30/30, tanda-fuzz-audit 58/58, target-baru 17/17,
  gui-mobile 81/81. Status 100 fase: 89 selesai
  sebagian, 5 belum (44/59/65/78/99), 6 butuh perangkat.

## [Belum dirilis] — integrasi akhir empat batch sesudah 2.2.0

### Ditambah

- Preview website seperti Next.js + laporan
  (`docs/PREVIEW.md`, contoh `examples/preview.dzeck`, tes
  `scripts/preview-test.sh` 12/12): `kerangka dev` mencetak
  `Preview: http://localhost:<port>` (awal + tiap hot
  reload), menjalankan server anak dengan `DZECK_DEV=1` +
  `DZECK_DEV_VERSI`, rute hasil `buat` menyisipkan skrip
  EventSource ke HTML (`kerangka::dev_sisip`) dan menjawab
  `GET /__dzeck_reload` satu event SSE versi + retry
  (`dev_respons_reload`) sehingga browser me-reload sendiri;
  produksi tanpa sisipan, endpoint 404. `stdlib::sse`
  streaming SSE sungguhan di socket sendiri
  (`layani`/`format_event`/`kirim_event`, curl menerima 5
  event berurutan berjeda nyata). `stdlib::global` state
  global aman-thread subset peta String->i64 ber-mutex
  (`tambah` atomik, 8x5000=40000 persis). `stdlib::teks`
  `indeks`/`subteks`/`ganti` + alias
  `index_of`/`substring`/`replace` sebagai fungsi (metode
  String-nya belum ada; compiler/selfhost tidak disentuh).

### Diperbaiki

- Bug negasi uner float di selfhost: `-0.25` dan `-x`
  (x: f64) menghasilkan -16 karena codegen mengeluarkan
  `neg rax` integer pada bit f64. Kini negasi f32/f64
  membalik bit tanda
  (`xor rax, QWORD PTR [rip+.Lfloat_sign]`), sehingga
  -0.25, -x, -(-x), -0.0 (1.0/-0.0 = -inf), dan f32
  benar; negasi i64/i128 tidak berubah. Tes regresi
  ditambah ke `scripts/bahasa-baru-test.sh`
  (29 -> 31 pemeriksaan: program regresi + assembly
  wajib xor mask tanda).
- Bug frame `count_slots` di selfhost: slot frame tidak
  pernah dipakai ulang, tetapi hitungan lama memberi
  method/call/binary/pathcall hanya +2 padahal codegen
  mengalokasi push_str +3, insert Map heap +4, slice +6
  (dulu tidak terhitung), pola variant +1 per payload, dan
  `finish_call_args` kids-6 slot untuk argumen stack;
  slack frame +32 habis pada ~36 push_str (40 double-free,
  100 segfault). Kini `count_slots` menghitung maksimum
  alokasi tiap node hasil audit semua `g.slot =` (termasuk
  dispatch dyn/env closure +1 dan metode sintetik
  negasi/ambil/taruh/overload). Tes regresi baru
  `scripts/push-str-test.sh` (6 pemeriksaan: push_str
  x100/x500, slice x100, insert x100, panggilan 9 argumen
  x100, match variant 8 payload x500); 5/6 gagal pada
  bibit lama, 6/6 lulus pada compiler baru. Bibit
  `bootstrap/` wajib dibangun ulang koordinator dari
  sumber ini (gen2=gen3 identik) agar tes bawaan lulus.

### Diverifikasi (integrasi bahasa + media2 + jaringan + situs)

- Semua `scripts/*-test.sh` (36 skrip) +
  `scripts/lsp-test.py` dijalankan dengan
  `DZECK_TANPA_CACHE=1`, semua exit 0 tanpa regresi
  antar batch: async 4/4, backend-produksi 17/17,
  backend 12/12, backend2 15/15, bahasa-baru 31/31,
  bootstrap gen1=gen2 identik, cli 35/35, data-biner
  132/132, ekosistem 23/23, installer 8/8 (offline),
  jaringan-web 75/75 (mock lokal), keamanan 41/41,
  keamanan2 15/15, keandalan-registry 25/25,
  kematangan2 15/15, kematangan3 28/28, kerangka
  19/19, media 86/86, media2 78/78, oauth-github
  13/13 (mock lokal), paritas 39/39, produksi2 49/49,
  proxy-https 5/5, registry 15/15, situs 38/38,
  stdlib2 102/102, support-all 24/24, support-all2
  19/19, target-native 14/14, target 20/20, toko
  22/22, tools-produksi 52/52, tools2 48/48, tui
  24/24, webapi 109/109 (mock DB lokal), website OK,
  lsp 50/50 — 1.302 pemeriksaan bernama lulus,
  ditambah bukti bootstrap dan website. (Putaran
  berurutan pertama terputus restart layanan VM saat
  webapi-test; webapi/website/lsp dan skrip yang
  ringkasannya belum tercatat dijalankan ulang sampai
  exit 0, jadi tidak ada skrip yang hanya diklaim.)
- Bibit dibangun ulang karena compiler berubah:
  bibit lama mengompilasi sumber baru (gen1), gen1
  mengompilasi sumber yang sama (gen2), binary dan
  assembly gen1/gen2 identik byte-per-byte
  (`dzeckc-dzeck` 927.336 byte, `aa9ea92c...` ->
  `f0a0ff53...`, assembly 4.403.464 byte); rantai gen2
  membangun ulang `asm-dzeck`/`link-dzeck` identik
  dengan bibit sebelumnya. `bootstrap/SHA256SUMS`
  diperbarui, `sha256sum -c` cocok ketiganya.
- `docs/FASE_100.md` dihitung ulang dari tabel (grep
  baris status): 68 selesai sebagian, 25 belum, 7
  butuh perangkat dari 100 (naik dari 66/27/7 di
  2.2.0 lewat fase 9 makro + 11 operator overload);
  baris 32/33/40/41/42/96 diperbarui dengan bukti
  batch jaringan/situs dan sisa jujurnya. Belum
  push/CI/unggah saat catatan ini ditulis.

## [Belum dirilis] — batch bahasa

- Makro deklaratif sederhana `makro nama(p) { ekspresi }`
  dipanggil `nama!(arg)`: substitusi token berkurung,
  higiene nama lokal let/for di badan, makro bersarang,
  definisi bebas urutan dalam satu berkas, batas ekspansi
  64, galat E0219 berbahasa Indonesia. Batas: tidak
  diekspor antar-modul, badan satu ekspresi.
- Operator overload terbatas lewat metode bernama
  Indonesia pada impl biasa/trait (tambah/kurang/kali/
  bagi/sisa/sama/kurang_dari/kurang_sama/lebih_dari/
  lebih_sama/negasi/ambil/taruh); `!=` dari `sama`,
  `+=` dsb. lewat desugar, petunjuk metode pada galat
  E0205 bila metode belum didefinisikan.
- Atribut item `#[...]`: `cfg` (target/bukan/semua/
  salah_satu), `turunan(Sama, Debug)` pada struct,
  `usang("pesan")` (peringatan kompilasi), dan
  `sebaris`/`uji`/`izinkan` tercatat; atribut asing atau
  salah tempat ditolak E0220.
- Unicode: escape string/char dan literal char
  non-ASCII diperbaiki (sebelumnya escape rusak diam-diam
  dan char non-ASCII bernilai 0), builtin
  `char_ke_kode`/`kode_ke_char`, klaster grafem
  `stdlib::grafem` subset UAX #29.
- Contoh `examples/bahasa_baru.dzeck`, tes
  `scripts/bahasa-baru-test.sh` 29/29 saat batch ini
  (31/31 sesudah tes regresi negasi uner f64 ditambah
  pada integrasi akhir), panduan di `docs/GRAMMAR.md`
  bagian batch bahasa, bibit bootstrap dibangun ulang
  (gen1=gen2 identik byte-per-byte). Belum push/CI saat
  catatan ini ditulis.

## [Belum dirilis] — batch situs/contoh

- Situs/contoh: `stdlib/komponen.dzeck` template komponen
  bernama/bersarang + pembantu aksesibilitas ARIA/semantik
  (tata letak skip-link/landmark, navigasi aria-current,
  isian berlabel, role search/status/alert) + `periksa_html`
  heuristik; halaman galat/redirect kerangka kini semantik
  (main+h1+role=alert). `stdlib/i18n.dzeck` kamus cadangan,
  negosiasi Accept-Language, jamak, arah, format angka.
  `stdlib/cari_dok.dzeck` indeks pencarian dokumentasi
  berperingkat + JSON + saran; `tools/indeks_dok.dzeck`
  membangkitkan `docs/indeks-cari.json` (27 halaman) yang
  dimuat pencarian `docs/index.html` (landmark/skip-link/
  aria-live). Contoh `examples/situs_lengkap/` blog +
  ecommerce + chat + pencarian docs satu binary (CSRF,
  i18n id/en, SQLite). Panduan `docs/SITUS.md`, tes
  `scripts/situs-test.sh` 38/38 (30 cek logika di dalamnya).
  Compiler tidak berubah; belum push/CI saat catatan ini
  ditulis.

## [Belum dirilis] — batch jaringan/web

- `stdlib/dns.dzeck` — klien DNS RFC 1035 murni DZECK
  (UDP, respons TC diulang lewat TCP): `tanya`/
  `tanya_nama`/`cari_a`/`server_bawaan` (dari
  `/etc/resolv.conf`), rekaman A/AAAA/NS/CNAME/PTR/MX/
  TXT/SOA/SRV terformat (tipe lain hex RDATA), pointer
  kompresi diurai, NXDOMAIN sebagai rcode bukan galat
  transport. Tanpa DNSSEC/EDNS0/DoH/DoT/cache; nama
  ASCII/punycode saja, server IPv4.
- `stdlib/ws_klien.dzeck` — klien WebSocket RFC 6455
  pasangan server `stdlib::ws`: handshake terverifikasi
  (101 + `Sec-WebSocket-Accept` dihitung ulang, kunci
  acak getrandom), frame keluar selalu bermask,
  `kirim_teks`/`kirim_biner` (NUL utuh)/`ping`,
  `terima()` merangkai fragmentasi dan membalas ping
  otomatis, close server jadi pesan `tutup` berkode.
  `ws://` polos saja (`wss://` ditolak galat jelas),
  tanpa ekstensi/subprotokol, payload maks 16 MiB.
- `stdlib/kolam_http.dzeck` — kolam koneksi HTTP/1.1
  keep-alive per host:port (statistik dibuat/dipakai
  ulang/dibuang, `dari_kolam` per respons), body
  Content-Length + chunked + trailer, respons sela 1xx
  dilewati, koneksi basi dicoba ulang sekali untuk
  metode idempoten (POST/PATCH galat jelas). `http://`
  polos saja, tanpa pipelining/redirect/proxy, satu
  kolam per thread.
- `stdlib/orm.dzeck` — ORM/query builder lanjut di atas
  `stdlib::db`: model `buat_tabel`/`sisip` (id
  terbukti)/`sisip_banyak`/`cari_id`/`perbarui_id`/
  `hapus_id`, query berantai `pilih`/`dimana`/
  `dimana_dalam`/`dimana_antara`/`gabung`/`gabung_kiri`/
  `kelompok`/`saring_agregat`/`urut`/`batas`/`geser`
  lalu `jalankan`/`pertama`/`hitung`/`ada`/`perbarui`/
  `hapus` (syarat wajib), nilai bertipe selalu
  ter-escape, `transaksi` commit/rollback terverifikasi.
  Batas warisan db: hasil baris teks `kolom|kolom`.
- Contoh `examples/jaringan_web.dzeck`, panduan
  `docs/JARINGAN_WEB.md`, tes lawan mock lokal
  `scripts/mock-jaringan.py` + interop server DZECK
  `scripts/jaringan-web-test.sh` 75/75. Compiler tidak
  berubah; belum push/CI saat catatan ini ditulis.

## [Belum dirilis]

### Ditambah (media2 WAV/PDF/JPEG/grafem)

- `stdlib/wav.dzeck` — WAV baca/tulis murni DZECK: PCM
  8/16/24/32 + IEEE float 32/64, RIFF/RIFX,
  WAVE_FORMAT_EXTENSIBLE (24-in-32), chunk asing/data
  sebelum fmt/data ganda/ukuran streaming, `nada()`
  sinus, sampel luar rentang galat Indonesia. Mu-law/
  a-law/ADPCM/RF64 ditolak jelas.
- `stdlib/pdf.dzeck` — penulis PDF 1.4 subset: banyak
  halaman, teks font standar Type1 WinAnsi (di luar
  WinAnsi `false`, tidak ditulis diam-diam), warna,
  garis/persegi/lingkaran, gambar RGB/abu FlateDecode
  dan JPEG DCTDecode tertanam, metadata judul/penulis
  UTF-16BE, keluaran deterministik. Tanpa font
  tertanam, enkripsi, formulir, anotasi.
- `stdlib/jpeg.dzeck` — decoder JPEG baseline subset
  (hasil `png::Gambar`): SOF0/SOF1 Huffman 8 bit,
  abu/YCbCr/RGB/CMYK-YCCK, sampling 4:4:4/4:2:2/4:2:0/
  4:1:1, restart marker, IDCT float, upsampling
  nearest; `info()` termasuk progresif. Progresif/
  lossless/aritmetik/12 bit ditolak jelas; tanpa
  encoder.
- `stdlib/grafem.dzeck` — klaster grafem Unicode
  UAX #29 subset (`daftar/jumlah/pada/iris/balik`,
  tabel Unicode 15.0 + kurasi): bendera, emoji ZWJ,
  aksen gabungan, Hangul, konjungsi Indic. Bukan tabel
  penuh/normalisasi/case folding.
- Contoh `examples/media2.dzeck`, panduan
  `docs/MEDIA.md`, tes `scripts/media2-test.sh` 78/78
  (dua arah lawan Python stdlib, fixture JPEG PIL,
  pdfinfo/pdftotext/pdfimages). Compiler tidak berubah.

## [2.2.0] — 2026-12-22

Naik minor dari 2.1.0 karena Batch A-E menambah fitur
(backend produksi, CLI/tools, data/biner, GUI/game dasar,
support all lanjutan), dilanjutkan empat batch paralel
2026-12-22 (FASE_100+installer+toko, keamanan
auth/peran/registry, produksi2 antrean/cache/email/
webhook/metrik/migrasi, tools fmt/uji/bench/did-you-mean
+ bibit baru) dan lima batch sesudahnya (keamanan2
CSRF/header/JWT/SHA cepat, stdlib2 regex/waktu/desimal/
iterator/hasil, webapi GraphQL/OpenAPI/klien DB, tools2
lint/cakupan/profil/cache, media arsip/PNG). Artefak
`dist/` 2.2.0 dibangun lokal dengan
`scripts/rilis.sh 2.2.0`; belum diunggah ke GitHub
Releases dan belum dibuktikan CI saat catatan ini
ditulis (push/unggah adalah langkah terpisah).

### Diverifikasi (integrasi lima batch + rilis 2.2.0)

- Semua `scripts/*-test.sh` (32 skrip) +
  `scripts/lsp-test.py` dijalankan berurutan dalam satu
  putaran dengan `DZECK_TANPA_CACHE=1` (paritas/bootstrap
  tanpa tertutup cache): async 4/4, backend-produksi
  17/17, backend 12/12, backend2 15/15, bootstrap
  gen1=gen2 identik, cli 35/35, data-biner 132/132,
  ekosistem 23/23, installer 8/8 (offline), keamanan
  41/41, keamanan2 15/15, keandalan-registry 25/25,
  kematangan2 15/15, kematangan3 28/28, kerangka 19/19,
  media 86/86, oauth-github 13/13 (mock lokal), paritas
  39/39, produksi2 49/49, proxy-https 5/5, registry
  15/15, stdlib2 102/102, support-all 24/24,
  support-all2 19/19, target-native 14/14, target
  20/20, toko 22/22, tools-produksi 52/52, tools2
  48/48, tui 24/24, webapi 109/109 (mock DB lokal),
  website OK, lsp 50/50 — semua exit 0 pada putaran
  pertama, tanpa regresi antar batch dan tanpa
  perbaikan kode di integrasi ini (1.080 pemeriksaan
  bernama lulus, ditambah bukti bootstrap dan website).
- Compiler tidak berubah di lima batch terakhir, jadi
  bibit tidak dibangun ulang: `sha256sum -c SHA256SUMS`
  di `bootstrap/` cocok ketiganya (`dzeckc-dzeck`
  `02dcf4c4...` 845.400 byte, `asm-dzeck` `f19bac2b...`,
  `link-dzeck` `a25ad840...`), assembly gen1=gen2
  identik byte-per-byte (4.009.734 byte; bootstrap-test,
  paritas 39/39, tools-produksi 52/52 termasuk binary
  compiler gen1=gen2 identik).
- `docs/FASE_100.md` dihitung ulang dari tabel (grep
  baris status): 66 selesai sebagian, 27 belum, 7 butuh
  perangkat dari 100; catatan batch keamanan2/media/
  webapi ditambah, kontradiksi lama fase 39 dibetulkan,
  fase 33 mencatat klien DB lawan mock belum server
  asli, GraphQL/OpenAPI dicatat di fase 34, desimal/
  iterator di fase 26, JWT di fase 29, PNG di fase 35.
- Rilis lokal: `scripts/rilis.sh 2.2.0` membangun
  `dist/dzeck-2.2.0.tar.gz`, `dzeck_2.2.0_amd64.deb`
  (fungsional), `dzeck_2.2.0_aarch64-STRUKTUR-SAJA.deb`,
  `dzeck-2.2.0-windows.zip`, `dzeck-2.2.0-macos.tar.gz`
  (struktur saja) + `dist/SHA256SUMS`; isi deb amd64
  diverifikasi mengompilasi dan menjalankan
  `examples/hello.dzeck`. Belum push/unggah.

### Ditambah (keamanan2 CSRF/header/JWT/SHA cepat)

- `stdlib/kerangka.dzeck` — `app.pakai_csrf()`
  double-submit (cookie HttpOnly SameSite=Lax, field
  `_csrf`/header `X-CSRF-Token`, kecuali awalan API;
  POST tanpa/salah token 403) + `app.pakai_header_keamanan()`
  (nosniff, anti-framing, CSP ketat, referrer,
  permissions, COOP/CORP; HSTS opt-in HTTPS), header di
  200/403/404. Sisa: token terikat session server,
  pemeriksaan Origin, CSP nonce.
- `stdlib/sha256.dzeck` cepat (inkremental, midstate
  HMAC, tabel byte) + `stdlib/auth.dzeck` PBKDF2
  bawaan 4096 -> 16384 (tetap jauh di bawah rekomendasi
  OWASP 600.000; vektor RFC 4231/8018 tetap cocok).
- `stdlib/jwt.dzeck` — JWT HS256 ketat (alg none/HS384,
  typ, exp/nbf/iat, kunci ganda/pendek ditolak), vektor
  RFC 7515 A.1. Contoh `examples/keamanan_web.dzeck`,
  tes `scripts/keamanan2-test.sh` 15/15.

### Ditambah (stdlib2 regex/waktu/desimal/iterator/hasil)

- `stdlib/regex.dzeck` — mesin regex sendiri (parser
  -> bytecode -> VM backtracking berbatas 200.000
  langkah): kelas, `\d\w\s` ASCII, grup bernama/
  backreference, alternasi, serakah/malas, `{n,m}`,
  bendera i/m/s. Tanpa lookahead/lookbehind.
- `stdlib/waktu.dzeck` — Gregorian/ISO 8601/format-
  parse pola Indonesia, tambah hari/bulan/tahun, minggu
  ISO, zona UTC/WIB/WITA/WIT + DST aturan modern
  EU/AS/Sydney (bukan tzdata penuh).
- `stdlib/desimal.dzeck` desimal presisi eksak
  (0.1+0.2=0.3, format Indonesia), `stdlib/iterator.dzeck`
  iterator malas + adapter, `stdlib/hasil.dzeck`
  Hasil/Option idiomatik. Contoh
  `examples/stdlib2.dzeck`, tes
  `scripts/stdlib2-test.sh` 102/102.

### Ditambah (webapi GraphQL/OpenAPI/klien DB)

- `stdlib/graphql.dzeck` — GraphQL subset query/
  mutation resolver peta: variabel, alias, fragmen,
  `@skip`/`@include`, `__typename`, galat
  GraphQL-over-HTTP. Tanpa SDL, introspeksi
  `__schema`/`__type`, subscription, validasi tipe.
- `stdlib/openapi.dzeck` — generator OpenAPI 3.0.3
  JSON dari daftar rute (`[id]` -> `{id}`, `$ref`
  komponen, keamanan bearer/apiKey, validasi
  struktural). Tanpa YAML; rute didaftarkan manual.
- `stdlib/postgres.dzeck` (frontend/backend v3, auth
  trust/cleartext/MD5/SCRAM, extended `$1..$n`),
  `stdlib/mysql.dzeck` (native/caching_sha2 jalur
  cepat/auth switch), `stdlib/redis.dzeck` (RESP2,
  pipeline) — protokol kabel murni DZECK di atas
  socket. **Teruji lawan mock server protokol lokal
  `scripts/mock-webapi.py`, belum server
  PostgreSQL/MySQL/Redis asli**; tanpa TLS/pool.
  Panduan `docs/WEB_API.md`, contoh
  `examples/webapi.dzeck`, tes
  `scripts/webapi-test.sh` 109/109.

### Ditambah (tools2 lint/cakupan/profil/cache)

- `tools/lint.dzeck` aturan tidak-terpakai/bayangan/
  nama + konfigurasi tingkat + `// lint-izinkan:`;
  `tools/cakupan.dzeck` cakupan baris instrumentasi +
  ambang; `tools/profil.dzeck` profiler fn tingkat
  atas (panggilan/total/rata-rata/maks, resolusi 1 ms).
- Cache inkremental `scripts/rantai-dzeck.sh`: kunci
  SHA-256 sumber + modul transitif + hash binary
  rantai, build kedua identik dan lebih cepat,
  `DZECK_TANPA_CACHE=1` melewati cache. Tes
  `scripts/tools2-test.sh` 48/48.

### Ditambah (media arsip/PNG)

- `stdlib/arsip.dzeck` — CRC32/Adler/DEFLATE (inflate
  stored/fixed/dynamic, encoder fixed-Huffman LZ77)/
  zlib/gzip multi-member/tar ustar+pax+GNU-longname/
  zip store+deflate+data-descriptor, murni DZECK.
- `stdlib/png.dzeck` — PNG encoder 8 bit + decoder
  color type 0/2/3/4/6, bit depth 1/2/4/8/16, tRNS,
  Adam7. Sisa: streaming, Zip64, PNG tulis
  palet/interlace/16 bit. Contoh `examples/media.dzeck`,
  tes dua arah lawan Python `scripts/media-test.sh`
  86/86.

### Diverifikasi (integrasi empat batch paralel)

- Semua `scripts/*-test.sh` (27 skrip) +
  `scripts/lsp-test.py` dijalankan berurutan dalam satu
  putaran sesudah empat batch paralel: async 4/4,
  backend-produksi 17/17, backend 12/12, backend2 15/15,
  bootstrap gen1=gen2 identik, cli 35/35, data-biner
  132/132, ekosistem 23/23, installer 8/8 (offline),
  keamanan 41/41, keandalan-registry 25/25, kematangan2
  15/15, kematangan3 28/28, kerangka 19/19, oauth-github
  13/13 (mock lokal), paritas 39/39, produksi2 49/49,
  proxy-https 5/5, registry 15/15, support-all 24/24,
  support-all2 19/19, target-native 14/14, target 20/20,
  toko 22/22, tools-produksi 52/52, tui 24/24, website
  OK, lsp 50/50 — semua exit 0 pada putaran pertama,
  tanpa regresi/konflik antar batch dan tanpa perbaikan
  kode di integrasi ini (720 pemeriksaan bernama lulus,
  ditambah bukti bootstrap dan website).
- Bibit bootstrap diverifikasi: `sha256sum -c SHA256SUMS`
  di `bootstrap/` cocok ketiganya; assembly gen1=gen2
  identik byte-per-byte (4.009.734 byte, dibuktikan
  `bootstrap-test.sh`, `paritas-test.sh` 39/39, dan
  `tools-produksi-test.sh` yang juga membuktikan binary
  compiler gen1=gen2 identik). Dibanding 2.1.0 hanya
  `dzeckc-dzeck` yang berubah (824.920 -> 845.400 byte,
  hash `1357a164...` -> `02dcf4c4...`, modul bersarang
  Batch C + saran nama mirip batch tools); `asm-dzeck`
  (`f19bac2b...`) dan `link-dzeck` (`a25ad840...`)
  identik dengan 2.1.0.
- `docs/FASE_100.md` diselaraskan dengan batch lain:
  fase 17, 29, 36, 38, 40, 48, 82, 92 diperbarui
  buktinya (36 naik belum -> selesai sebagian); hitungan
  60 selesai sebagian, 33 belum, 7 butuh perangkat;
  fase 39 CSRF tetap belum.

### Ditambah (keamanan auth/peran/registry)

- `stdlib/auth.dzeck` — PBKDF2-HMAC-SHA256 murni DZECK
  di atas `stdlib/sha256.dzeck` (vektor RFC 4231/8018),
  salt acak getrandom, verifikasi waktu-konstan, hash
  samar anti-enumerasi, token acak, `perlu_hash_ulang`.
  Batas jujur: iterasi bawaan 4096, di bawah rekomendasi
  OWASP 600.000 untuk PBKDF2 native, karena SHA-256
  DZECK lambat; format menyimpan iterasi jadi bisa
  dinaikkan tanpa mematahkan hash lama.
- `stdlib/peran.dzeck` — RBAC gagal-tertutup
  (tamu < pengguna < moderator < admin < pemilik, izin
  berlevel minimum, daftar peran koma).
- `examples/login_aman.dzeck` — daftar/masuk/ganti
  sandi/keluar + halaman admin peran lewat HTTP, session
  persisten SQLite, pesan gagal masuk seragam.
- `examples/registry.dzeck` — rate limit per IP
  (429 + Retry-After, X-Forwarded-For opt-in) dan reset
  token akun (sendiri + admin, token lama langsung tidak
  sah). Sisa: verifikasi email, pencabutan token tanpa
  pengganti, reset mandiri saat token hilang.
- Tes `scripts/keamanan-test.sh` 41/41. Token CSRF
  (FASE_100 fase 39) belum dikerjakan batch ini.

### Ditambah (installer + toko + FASE_100)

- `docs/FASE_100.md` — daftar 100 fase sisa konkret
  dengan bukti selesai dan status jujur per fase.
- `install.sh` — installer satu perintah ke
  `~/.local/dzeck` tanpa sudo/cc/Rust: unduhan https
  saja, hash tarball di-pin/wajib (fail-closed), path
  traversal ditolak, staging atomik, PATH. Tes
  `scripts/installer-test.sh` 8/8 offline; kanal main
  terbukti unduh nyata, tetapi aset rilis
  `dzeck-2.1.0.tar.gz` belum terbit di GitHub Releases
  (404 saat dicek 2026-12-22) jadi perintah bawaan belum
  hidup sampai aset diunggah.
- `examples/toko/` — toko satu berkas DZECK: produk
  SQLite, keranjang session persisten, checkout form ->
  pesanan + stok berkurang. Tes `scripts/toko-test.sh`
  22/22 (curl + cookie jar). Sisa: akun, pembayaran,
  admin.

### Ditambah (tools produksi)

- `tools/fmt.dzeck` ditulis ulang jadi formatter penuh
  token-aware: indentasi 4 spasi per tingkat kurung
  (baris lanjutan ekspresi/rantai metode, kurung sebaris
  `push(Opsi {` satu tingkat), spasi operator biner
  (`a + b`, `x == y`, `a && b`, `+=`, `->`, `=>`), koma/
  titik koma/titik dua rapi, uner dan generik rapat
  (`!x`, `-1`, `&mut x`, `Vec<Map<String, i64>>`
  dibedakan dari `a < b`), `::`/`.`/rentang rapat,
  string mentah/char/lifetime/isi komentar tidak diubah,
  baris tidak digabung/dipecah. Idempoten (terbukti di
  semua berkas `.dzeck` repo; assembly
  `selfhost/dzeckc.dzeck` terformat identik dengan asli).
  CLI lama `fmt berkas [keluaran]` tetap, ditambah
  `fmt -i berkas...` dan `fmt --check berkas...`
  (exit 1 bila belum rapi), `--help`, error Indonesia.
- `stdlib/uji.dzeck` — kerangka pengujian `Penguji`
  (`benar/salah`, `sama_bulat/tidak_sama_bulat`,
  `sama_teks/tidak_sama_teks`, `sama_bool`,
  `dekat_angka`, `berisi_teks`, `mulai_dengan/
  berakhir_dengan`, `kelompok`, `ringkasan`,
  `selesai_atau_keluar` exit 0/1), env
  `DZECK_UJI_DIAM`/`DZECK_UJI_SARING`, dan
  `pastikan*` panic Indonesia exit 101.
- `tools/uji.dzeck` — runner pengujian: berkas atau
  direktori (`*_uji.dzeck`/`uji_*.dzeck`/`*_test.dzeck`
  rekursif), kompilasi rantai DZECK per berkas,
  `--saring`/`--diam`/`--timeout`, argumen sesudah `--`,
  ringkasan LULUS/GAGAL per berkas + total, exit 1 bila
  ada gagal termasuk gagal kompilasi/timeout/panic.
- `stdlib/bench.dzeck` — benchmark `ukur` otomatis
  (warmup + gandakan iterasi sampai `DZECK_BENCH_MS`,
  bawaan 50 ms) dan `ukur_sebanyak` persis untuk
  `fn(i64) -> i64`, hasil ns/iterasi + operasi/detik +
  ceksum, `format_durasi`, `Rangkaian`
  (tambah/cetak_semua/tercepat), `banding` persen;
  waktu `clock_gettime(CLOCK_MONOTONIC)` FFI.
- Pesan error compiler menyarankan perbaikan nama mirip
  ("; maksud Anda 'println'?") untuk fungsi/variabel
  tak terdefinisi, field/metode/varian tidak ada, dan
  trait/struct tak terdefinisi: jarak Damerau <= 2
  (transposisi + awalan), kandidat dari lingkup nyata
  (variabel/konstanta, fungsi + builtin, field struct,
  metode pemilik/tipe bawaan, varian enum, jalur modul
  `matematika::faktorial`). Nama jauh tidak diberi
  saran. Murni jalur error; bibit
  `bootstrap/dzeckc-dzeck` dibangun ulang gen1=gen2
  identik (asm/link tidak berubah).
- Contoh `examples/pengujian.dzeck`, tes
  `scripts/tools-produksi-test.sh` 52/52. Bibit
  `dzeckc-dzeck` 829.016 -> 845.400 byte
  (`c7857d3c...` -> `02dcf4c4...`), assembly gen1=gen2
  4.009.734 byte identik, asm/link bangun ulang identik.

### Ditambah (stdlib produksi tahap 2)

- `stdlib/antrean.dzeck` — antrean pekerjaan SQLite
  persisten: prioritas, tunda ketersediaan, klaim atomik
  flock, coba ulang jeda eksponensial, dead-letter
  sesudah percobaan habis, pulihkan terbengkalai,
  statistik + retensi riwayat; payload ter-hex utuh.
- `stdlib/cache.dzeck` — cache memori TTL per entri
  (detik/milidetik, 0 = tanpa kedaluwarsa) + eviksi LRU
  (kedaluwarsa dibuang dulu) + hit/miss.
- `stdlib/email.dzeck` — klien SMTP EHLO/HELO, AUTH
  PLAIN/LOGIN, STARTTLS + TLS implisit OpenSSL dlopen
  terverifikasi, ke/cc/balas-ke, subjek UTF-8 RFC 2047,
  MIME teks/HTML base64, konfig dari `DZECK_SMTP_*`;
  penerima ditolak membatalkan kiriman bergalat
  Indonesia. Teruji lawan server SMTP Python lokal
  (polos/LOGIN/STARTTLS/implisit/550/535/self-signed
  ditolak saat verifikasi menyala).
- `stdlib/webhook.dzeck` — HMAC-SHA256 tingkat byte
  (cocok Python `hmac`, kunci > 64 byte), verifikasi
  `t=/v1=` anti-replay waktu konstan + rotasi kunci,
  skema hex polos, contoh webhook pembayaran
  (urai + kunci idempotensi + respons 200/400/422).
- `stdlib/metrik.dzeck` — counter/gauge berlabel format
  Prometheus + health check JSON 200/503 (cek DB
  SQLite/berkas/env).
- `stdlib/migrasi.dzeck` — migrasi berversi checksum
  SHA-256, transaksi per migrasi (SQL gagal rollback
  total), status/tertunda, rollback ke target, penolakan
  isi lama berubah/basis data lebih baru dari kode.
- Contoh `examples/produksi.dzeck`, panduan
  `docs/PRODUKSI.md`, tes `scripts/produksi2-test.sh`
  49/49 (unit + SMTP lokal + integrasi HTTP
  webhook->antrean/`/metrics`/`/healthz` via curl).
  Compiler/bootstrap tidak berubah.

### Batas yang diketahui (2.2.0)

- Bibit bootstrap hanya Linux x86-64 glibc; assembler/
  linker subset Linux x86-64; builtin inti stdlib masih
  runtime assembly di compiler.
- i128: tanpa const/kunci Map/rentang/indeks/FFI, cast
  penyempitan, `parse_i128`; slice salinan bukan view;
  `&mut dyn`/metode `&mut self`/`Self` pada dyn ditolak;
  NLL konservatif, belum penuh.
- Frontend subset 12 bahasa saja; jembatan Java/.NET dan
  Ruby/PHP belum terbukti runtime (tidak ada interpreter
  java/dotnet/ruby/php di VM), runtime Go belum;
  katalog 280 entri adalah visi.
- Format subset: XML tanpa DTD/skema/entitas buatan;
  YAML anchor/alias/tag/merge key/dokumen kedua ditolak;
  TOML tanpa `[[array tabel]]`, string multi-baris, tabel
  inline, tanggal/waktu, inf/nan. String tetap berakhir
  NUL — data ber-NUL lewat `stdlib::bytes`
  (`ke_string_utuh` None bila ada 0x00; Bytes disalin
  `salin()`, bukan `clone()`).
- Server produksi: gzip/TLS lewat dlopen libz/libssl
  (bergantung library sistem itu ada); panggilan nilai
  fn 8 argumen masih rusak di compiler (gzip memakai
  `compress2` 5 argumen + bungkus manual); escape
  `\u{1b}`/`\x1b` di literal String belum menghasilkan
  byte ESC; const antar-modul belum bisa diimpor.
- TUI: satu sel = satu karakter Unicode (karakter lebar
  ganda/gabungan bisa bergeser), tata letak
  termios/winsize Linux. SDL: binding dasar saja (belum
  tekstur/font/audio/GPU), butuh libSDL2 sistem, terbukti
  headless `SDL_VIDEODRIVER=dummy`, belum jendela nyata
  di layar.
- Target Windows/macOS/ARM subset, belum dijalankan di
  OS/CPU asli; Termux belum terbukti di perangkat;
  paket Windows/macOS/Termux `dist/` struktur saja;
  artefak `dist/` 2.2.0 dibangun lokal, belum diunggah
  ke GitHub Releases/CI.
- Klien PostgreSQL/MySQL/Redis baru teruji lawan mock
  protokol lokal, belum server asli; tanpa TLS/pool.
  GraphQL tanpa SDL/introspeksi/subscription; OpenAPI
  JSON saja dari rute manual. Regex tanpa
  lookahead/lookbehind; zona waktu bukan tzdata penuh.
- Registry publik HostKB: persistensi volume saat
  redeploy/restart belum terbukti (DB pernah hilang saat
  redeploy; backup berkala + restore adalah pengaman,
  bukan bukti persistensi), handler serial satu mutex,
  belum verifikasi email dan pencabutan token tanpa
  pengganti (rate limit + reset token kini ada).
- Auth: iterasi PBKDF2 bawaan 16384 masih jauh di
  bawah rekomendasi OWASP 600.000 karena SHA-256 DZECK
  lambat; CSRF double-submit belum terikat session
  server; belum reset kata sandi via email dan
  verifikasi email.
- Installer: aset rilis belum terbit di GitHub
  Releases, perintah `curl | sh` bawaan belum hidup
  sampai aset 2.2.0 diunggah; yang terbukti kanal main
  + offline.

### Ditambah (Batch E support all lanjutan)

- `tools/frontend.dzeck` — frontend subset bertambah
  TypeScript, Kotlin, Swift, Dart (total 12 bahasa):
  fungsi/rekursi, variabel beranotasi atau tidak, if/else-if/
  else, for rentang/klasik, while, break/continue, cetak satu
  argumen. TypeScript seperti JS + anotasi (`number` bulat =
  i64, variabel desimal = f64); Kotlin `fun`/`val`/`var`/
  `for (i in a..b|a until b|a..<b)`/`println`; Swift
  `func nama(_ a: Int) -> Int`/`let`/`var`/`for i in a..<b|a...b`/
  `print`/tingkat atas; Dart fungsi bertipe/`void main`/
  `var`/`final`/`const`/deklarasi bertipe/`print`. Contoh
  `examples/frontend/fib.ts`, `fib.kt`, `fib.swift`, `fib.dart`
  diterjemahkan -> dikompilasi rantai DZECK -> jalan
  (610/45/3). Di luar subset (interface/data class/struct/
  class, nullable, generik, interpolasi string, async)
  ditolak pesan Indonesia + nomor baris. Alias `typescript`.
- `stdlib/jembatan.dzeck` — `ruby_eval`/`ruby_eval_arg`/
  `ruby_eval_json` dan `php_eval`/`php_eval_arg`/
  `php_eval_json`, dispatch `runtime_eval` untuk ruby/php.
  **Belum terbukti runtime**: tidak ada interpreter ruby/php
  di VM pengembangan; tanpa interpreter hasilnya kosong dan
  `runtime_daftar` melaporkan `ruby=false`/`php=false`
  (teruji `examples/jembatan_runtime3.dzeck`). Tes menjadi
  bukti eval nyata otomatis bila interpreter tersedia.
- `docs/KATALOG_KOMPATIBILITAS.md` — status per bahasa
  diperbarui jujur: 12 frontend terbukti subset, jembatan
  Ruby/PHP kode ada belum terbukti, sisanya belum (bukan
  280 bahasa jalan).
- Tes `scripts/support-all2-test.sh` 19/19. Compiler tidak
  berubah; bibit bootstrap sama.

### Ditambah (Batch D GUI/game dasar)

- `stdlib/tui.dzeck` — antarmuka terminal layar-penuh:
  layar alternatif + sembunyi/tampil kursor, buffer sel
  `Layar` dengan render diff (hanya sel berubah yang
  dikeluarkan, rentetan berurutan tanpa pindah kursor),
  kotak Unicode `┌─┐│└─┘` (termasuk degenerat 1xN),
  garis, teks berwarna SGR pada posisi dengan pemotongan
  tepi, ukuran terminal ioctl `TIOCGWINSZ` (cadangan
  `COLUMNS`/`LINES`, terakhir 80x24), mode mentah termios
  FFI (`cfmakeraw`, `VMIN=0`/`VTIME=1`, pulih idempoten),
  dan `baca_tombol`/`urai_tombol` panah CSI/SS3/
  berparameter + WASD + q/Esc/Ctrl-C. Bentuk murni
  `urutan_*`/`urai_*`/`termios_mentah` teruji tanpa TTY;
  interaktif teruji lewat pty (ukuran, WASD mentah,
  termios pulih). Batas: satu sel = satu karakter
  Unicode, karakter lebar ganda/gabungan bisa bergeser;
  tata letak termios/winsize Linux.
- `stdlib/sdl.dzeck` — binding SDL2 dasar lewat
  dlopen+dlsym (`libSDL2-2.0.so.0`/`libSDL2.so`, tidak
  ditautkan langsung supaya program tetap jalan tanpa
  SDL): `tersedia`/`versi`, `buka` jendela + renderer
  perangkat lunak, `kotak`/`kotak_garis`/`garis`/`titik`
  berwarna, `bersihkan`/`tampilkan`, `kejadian_berikutnya`
  (keluar/tombol/mouse), `tunda`, `tutup` idempoten;
  parser murni `kemas_rect`/`urai_versi`/`urai_kejadian`.
  Di mesin pengembangan libSDL2 2.30.0 ada (tanpa
  pkg-config/dev symlink) dan terbukti headless
  `SDL_VIDEODRIVER=dummy`: jendela 320x240 + 30 bingkai
  gambar. SDL absen -> galat Indonesia, exit jelas.
  Belum tekstur/font/audio/GPU.
- Contoh `examples/ular.dzeck` — game ular terminal:
  logika murni terpisah (gerak, makan +10/panjang +1,
  belok berbalik ditolak, tabrak dinding/diri, kejar
  ekor sah, makanan LCG tidak di badan, papan penuh),
  mode interaktif TUI, `--demo` non-interaktif
  deterministik, `--uji` probe logika.
- Contoh `examples/jendela_sdl.dzeck` — jendela SDL
  interaktif (panah bergerak, q/Esc keluar) dan `--demo`
  30 bingkai non-interaktif/headless.
- Tes `scripts/tui-test.sh` 24/24. Compiler tidak
  berubah; bibit bootstrap sama.

### Ditambah (Batch C data/biner)

- `stdlib/bytes.dzeck` — byte mentah tanpa batas NUL:
  struct `Bytes { data, len, cap }` di atas buffer heap FFI
  (calloc/realloc/memcpy/memchr/memcmp, fopen rb/wb/ab),
  dari/ke String (UTF-8, `ke_string_utuh` None bila ada
  0x00), `push/ambil/taruh/sisip/hapus/pop/potong/sama/
  cari/hex/dari_hex`, baca/tulis berkas biner; byte
  0x00/0xff utuh roundtrip berkas termasuk 200.000 byte.
  Nilai byte i64 0..255, di luar rentang ditolak false.
- `stdlib/base64.dzeck` — Base64 RFC 4648 di atas bytes:
  encode/decode byte+teks, MIME baris 76, URL-safe tanpa
  padding, whitespace diabaikan saat decode, galat
  Indonesia berposisi (karakter/panjang/padding),
  `decode_teks` menolak hasil ber-0x00. Vektor RFC 4648
  dan coreutils cocok.
- `stdlib/peta.dzeck` — hash map kunci umum String/i64/
  Bytes dalam satu peta, nilai i64/String, hash FNV-1a
  64-bit (vektor kosong/'a'/'foobar' cocok), linear
  probing + tombstone + tumbuh 2x pada beban 70%,
  insert/get/hapus/iterasi kunci; stres 1.000 kunci,
  hapus separuh, rantai probing utuh.
- `stdlib/xml.dzeck` — parser XML subset: elemen/atribut/
  teks, CDATA, komentar/PI/DOCTYPE dilewati, entitas
  bernama + referensi karakter, namespace apa adanya,
  akses anak/atribut/teks gabungan, `ke_string`, galat
  `baris N:` Indonesia. Belum DTD/skema/entitas buatan.
- `stdlib/yaml.dzeck` — parser YAML subset: peta/list/
  skalar indentasi, daftar berisi peta, flow, block scalar
  literal/folded, kutip ganda/tunggal, komentar, penanda
  dokumen, akses jalur bertitik, `ke_string`, galat
  berbaris Indonesia; anchor/alias/tag/merge key/dokumen
  kedua ditolak jelas.
- Contoh `examples/data_biner.dzeck` memakai kelimanya dan
  tes `scripts/data-biner-test.sh` 132/132.
- Compiler berubah (perbaikan modul bersarang): item modul
  yang diimpor modul lain (mis. `stdlib::base64` mengimpor
  `stdlib::bytes`) tidak lagi dimangle ulang menjadi
  `base64__bytes__Bytes` dan salinan gandanya dibuang,
  sehingga `bytes::Bytes` satu tipe yang bisa dioper
  antar-modul dalam urutan impor apa pun. Bibit
  `bootstrap/dzeckc-dzeck` dibangun ulang: compiler lama
  mengompilasi sumber baru (genA), genA mengompilasi sumber
  yang sama (genB), genA=genB identik byte-per-byte,
  asm/link hasil compiler baru identik bibit lama; binary
  compiler berubah 824.920 -> 829.016 byte, hash baru di
  `bootstrap/SHA256SUMS`.

### Ditambah (Batch B CLI/tools)

- `stdlib/argumen.dzeck` — parser argumen CLI murni
  DZECK: skema bendera bool, opsi `--nama nilai` dan
  `--nama=nilai`, pendek `-v` termasuk gabungan
  `-vnAni`/`-n=Ani`, subcommand posisi pertama,
  posisional, `--` penghenti opsi, bilangan negatif
  posisional, nilai bawaan (ulang terakhir menang),
  `--help`/`-h` otomatis berbahasa Indonesia (exit 0),
  galat opsi tak dikenal/kurang nilai/bendera diberi
  nilai/subcommand tak dikenal ke stderr exit 2 lewat
  `urai_atau_keluar()`; `urai(daftar)` bentuk murninya.
- `stdlib/terminal.dzeck` — warna ANSI (merah/hijau/
  kuning/biru/magenta/sian/hitam/putih, latar, tebal/
  redup/miring/garis bawah) hanya bila stdout TTY
  (isatty FFI), `NO_COLOR` dan `TERM=dumb` mematikan,
  `CLICOLOR_FORCE` memaksa (NO_COLOR menang); progress
  bar `[██████░░░░] 60% (3/5)` + tampil menimpa baris,
  spinner `|/-\` + pesan.
- `stdlib/toml.dzeck` — parser TOML subset: komentar,
  tabel `[a.b]`, kunci bertitik/berkutip, string dasar
  ber-escape + literal, bulat desimal/`1_000`/`0x`/
  `0o`/`0b`, pecahan, bool, array bersarang multi-baris;
  kunci/tabel ganda ditolak; galat `baris N: pesan`
  Indonesia. Belum didukung (galat jelas, bukan salah
  diam-diam): `[[array tabel]]`, string multi-baris,
  tabel inline, tanggal/waktu, inf/nan. Akses jalur
  bertitik `teks/bulat/angka/logika/daftar_teks`.
- `stdlib/log.dzeck` — logging terstruktur ke stderr:
  level debug/info/warn/error (+mati), timestamp
  ISO 8601 UTC dari `time_ms()`, format teks dan JSON
  (escape penuh), filter `DZECK_LOG_LEVEL` dan format
  `DZECK_LOG_FORMAT` dari lingkungan, pencatat eksplisit
  `dengan(...)`, bentuk murni `format_waktu`/
  `format_baris`.
- Contoh `examples/cli.dzeck` memakai keempatnya
  (subcommand sapa/info, `--konfig` berkas TOML,
  `--format json`, `--tanpa-warna`) dan tes
  `scripts/cli-test.sh` 35/35: probe unit keluaran
  persis tiap bentuk argumen + 7 galatnya, keputusan
  warna TTY/pipe/NO_COLOR/dumb/paksa + byte ANSI
  persis + TTY asli lewat pty, nilai TOML semua tipe +
  12 galat berbaris persis, timestamp/format/filter
  log persis, CLI exit 0/1/2, konfig berkas/rusak/
  hilang, log env JSON ter-parse. Compiler tidak
  berubah; bibit bootstrap tidak dibangun ulang.
- Catatan temuan: escape `\u{1b}`/`\x1b` di literal
  String DZECK saat ini tidak menghasilkan byte ESC
  (menjadi teks `1b}`/`x1b`), jadi `terminal::esc()`
  membuat byte ESC lewat strndup FFI; const antar-modul
  belum bisa diimpor, level log diakses lewat fungsi
  `level_debug()` dst.

### Ditambah (Batch A backend produksi)

- `stdlib/server.dzeck` — server HTTP/HTTPS produksi murni
  DZECK pengganti `http_serve` satu-koneksi: kolam pekerja
  + antrean koneksi (handler benar-benar concurrent),
  keep-alive + pipelining (maks 100 request/koneksi, idle
  10 detik), body Content-Length/chunked +
  Expect 100-continue, rate limit jendela tetap per IP
  (429 JSON Indonesia + Retry-After), CORS (preflight
  OPTIONS 204 + Access-Control-Allow-Origin), gzip respons
  >= 256 byte via libz dlopen, dan TLS server via libssl
  dlopen (`layani_tls*`, sertifikat/kunci PEM). Handler
  sama `fn(String) -> String` sehingga handler
  kerangka/http lama langsung jalan; kepala respons
  dinormalisasi (Connection/Content-Length ditulis ulang).
- `stdlib/session.dzeck` — session login persisten SQLite
  + kedaluwarsa mutlak (token 256-bit getrandom, nama
  ter-hex UTF-8, operasi diserialisasi flock
  antar-thread/proses, `buat/nama/perpanjang/hapus/
  bersihkan_kedaluwarsa/cookie`); login bertahan restart,
  session kedaluwarsa ditolak dan dihapus. Session memori
  `web::sesi_*` tetap ada untuk kompatibilitas.
- Contoh `examples/server_produksi.dzeck` (kerangka di atas
  server + session) dan tes
  `scripts/backend-produksi-test.sh` 17/17: keep-alive
  2 request 1 koneksi, 20 request paralel x 300 ms selesai
  ~0,4 detik, CORS preflight, gzip 5160 -> 126 byte dengan
  isi terdekode persis, login bertahan restart lalu
  kedaluwarsa 401, rate limit 5 lolos ke-6 429, HTTPS
  curl -k + client DZECK ke sertifikat self-signed openssl.
  Compiler tidak berubah; bibit bootstrap tidak dibangun
  ulang. Regresi: backend 12/12, backend2 15/15, kerangka
  19/19, registry 15/15, ekosistem 23/23.
- Catatan temuan: panggilan nilai fn 8 argumen
  (deflateInit2_) mengembalikan Z_VERSION_ERROR di compiler
  saat ini, jadi gzip memakai compress2 (5 argumen) +
  bungkus format gzip manual.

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
