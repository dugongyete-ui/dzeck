# stdlib DZECK

Pustaka standar sebagai kode `.dzeck` murni di atas builtin inti.
Builtin inti (print, berkas, parse, JSON, dan kawan-kawan) tetap
runtime assembly di compiler; berkas di folder ini adalah lapisan
DZECK di atasnya, bukan penggantinya.

## Pakai

```dzeck
use stdlib::teks;
use stdlib::daftar;
use stdlib::matematika;

fn main() {
    let s: String = "DZECK";
    println(teks::balik(&s));
    let v: Vec<i64> = [10, 20, 12];
    println(daftar::jumlah(&v));
    println(matematika::faktorial(5));
}
```

Satu item juga bisa diimpor langsung: `use stdlib::teks::balik;`
lalu panggil `balik(&s)` tanpa awalan modul.

Compiler DZECK (`selfhost/dzeckc.dzeck`) mencari
`stdlib/<modul>.dzeck` berurutan di: `$DZECK_STDLIB`, `./stdlib`,
`<dir berkas sumber>/stdlib`, `<dir berkas sumber>/../stdlib`,
`<dir executable>/stdlib`, `<dir executable>/../stdlib`.
Bila tidak ketemu, kompilasi berhenti dengan pesan error yang
menyebut jalur-jalur itu.

## Modul

- `teks.dzeck` — `balik`, `hitung_kata`, `hitung_huruf`,
  `pad_kiri`, `pad_kanan`, `ulangi`.
- `daftar.dzeck` — `jumlah`, `rata_rata`, `maks`, `min`,
  `saring_genap`, `saring_ganjil`, `urutkan` untuk `Vec<i64>`.
- `matematika.dzeck` — `faktorial`, `fib`, `gcd`, `pangkat`,
  `prima`.
- `json.dzeck` — parser + serializer JSON penuh: `parse`, `valid`,
  `field`, `indeks`, `panjang`, `kunci`, `sebagai_teks/angka/
  bulat/bool`, `stringify`, konstruktor `dari_teks/dari_bulat/
  dari_angka/dari_bool`, `array_kosong/objek_kosong`,
  `tambah_array/tambah_field`. Angka disimpan sebagai teks
  literal agar bilangan bulat besar tidak kehilangan presisi.
- `http.dzeck` — HTTP terstruktur: `parse` request menjadi
  `Permintaan` (method/path/query/versi/header/body),
  `query_param`, `form_param`, `cookie`, `header`, `url_encode`,
  `url_decode`, `respon_json/teks/html`, dan client `http_get`/
  `http_post`, `https_get`/`https_post` terverifikasi, dan
  `kirim_dengan_header` (mis. Authorization Bearer) dengan
  `status_dari_respons`/`body_dari_respons`. Client HTTPS
  menghormati proxy env `https_proxy`/`HTTPS_PROXY` (lalu
  `http_proxy`/`HTTP_PROXY`) format `http://user:pass@host:port`
  lewat CONNECT tunnel + Proxy-Authorization Basic, dengan
  `no_proxy`/`NO_PROXY` untuk melewati proxy.

- `jembatan.dzeck` — jembatan runtime diperluas:
  `perl_eval`/`perl_eval_arg`/`perl_eval_json`,
  `python_eval_arg`/`js_eval_arg` (variabel `arg`),
  `python_eval_json`/`js_eval_json`, `shell_eval`,
  `runtime_eval(bahasa, kode)`, `runtime_daftar`. Terbukti
  Python/Node/Perl/shell; Java/.NET menunggu interpreter-nya.
  Contoh: `examples/jembatan_runtime2.dzeck`.
- `sha256.dzeck` — SHA-256 murni DZECK: `hex(teks)` 64 digit
  heksadesimal, `hex_byte(Vec<i64>)` untuk byte mentah
  (byte 0x00 ikut ter-hash; dipakai HMAC di `auth`).
  Tanpa operator bitwise: XOR 32-bit lewat tabel nibble,
  AND dari identitas aritmetika. Benar tetapi tidak cepat
  untuk payload megabita.
- `auth.dzeck` — autentikasi kata sandi produksi:
  PBKDF2-HMAC-SHA256 murni DZECK di atas `sha256`
  (vektor RFC 4231/8018 cocok), salt acak 16 byte
  getrandom, format simpan
  `pbkdf2-sha256$<iterasi>$<salt hex>$<hash hex>`.
  `hash_password(sandi)` / `hash_password_dengan_iterasi`,
  `verifikasi(sandi, tersimpan)` waktu-konstan,
  `perlu_hash_ulang` untuk naik iterasi, `hash_samar`
  menyamakan waktu login nama tak dikenal,
  `galat_password` (pesan Indonesia, minimal 12
  karakter), `sama_konstan` untuk token, `token_acak(n)`
  hex getrandom, mentahnya `hmac_sha256_hex` /
  `pbkdf2_hex`. Iterasi bawaan 4096: SHA-256 DZECK jauh
  lebih lambat dari native, jadi angka itu dipilih agar
  satu login tetap kisaran detik di mesin ini (terukur
  ~2,6-3,8 detik), bukan rekomendasi OWASP 600.000 untuk
  PBKDF2 native — naikkan bila perangkat keras sanggup.
  Contoh lengkap: `examples/login_aman.dzeck`.
- `peran.dzeck` — otorisasi peran (RBAC) gagal-tertutup:
  hierarki `tamu < pengguna < moderator < admin <
  pemilik`, izin `baca/tulis/moderasi/hapus/
  kelola_pengguna/kelola_sistem` mewarisi ke atas.
  `boleh(peran, izin)`, `punya_peran`, `daftar_izin`,
  daftar koma `boleh_dari_daftar("pengguna,moderator",
  izin)` / `peran_tertinggi`, `boleh_atau_pemilik` untuk
  milik sendiri, `tolak(peran, izin)` pesan 403
  Indonesia ("" bila boleh), `status_akses` 0/401/403.
  Peran/izin tidak dikenal selalu ditolak.
- `dok.dzeck` — dokumentasi HTML otomatis dari komentar `///`
  + tanda tangan `pub fn/struct/enum/const`: `html_paket`,
  `html_sumber`, `escape_html`. Dipakai `tools/doc.dzeck` dan
  registry `/dok/<pemilik>/<paket>`.
- `kerangka.dzeck` — framework web seperti Next.js: routing pola
  `/produk/[id]` dan `/api/[...sisa]`, middleware, template SSR
  `{{nama}}`/`{{#daftar}}{{.}}{{/daftar}}`, respons
  html/json/teks/alih, 404/405/500 berbahasa Indonesia.
- `saluran.dzeck` — channel antar-thread nilai `i64` dengan
  pthread mutex/cond per saluran lewat FFI (mutex global
  builtin tidak cukup): `buat(kapasitas)` (kapasitas > 0
  terbatas dan `kirim` memblokir bila penuh; <= 0 tidak
  terbatas dan tumbuh), `kirim`/`coba_kirim`,
  `terima`/`coba_terima` (`Option<i64>`, `None` = ditutup dan
  kosong), `tutup` (idempoten, membangunkan yang terblokir,
  sisa antrean tetap dikuras), `panjang`/`kapasitas`/
  `tertutup`, `bebas`, dan `paket_*` untuk membungkus
  (saluran, nilai) jadi satu argumen `i64` thread. Handle
  saluran adalah `i64`. Contoh: `examples/saluran.dzeck`
  (4 produsen, total 500500).
- `kolam.dzeck` — thread pool di atas `saluran`:
  `buat(jumlah_pekerja, kapasitas_antrean, fungsi)` dengan
  fungsi `fn(i64) -> i64`, `kirim_tugas`, `ambil_hasil`/
  `coba_ambil_hasil` (urutan hasil = urutan selesai, bukan
  urutan kirim), `jumlah_pekerja`, `tutup` (menunggu antrean
  habis dan pekerja selesai), `bebas`. Saluran hasil tidak
  terbatas supaya pekerja tidak terblokir mengirim hasil.
  Contoh: `examples/kolam.dzeck` (kuadrat 1..100, total
  338350). Tes saluran+kolam+async: `sh scripts/async-test.sh`.

- `server.dzeck` — server HTTP/HTTPS produksi pengganti
  `http_serve`: concurrent (kolam pekerja + antrean koneksi,
  handler benar-benar serentak), keep-alive + pipelining,
  body Content-Length/chunked, rate limit per IP (429 +
  Retry-After), CORS (preflight OPTIONS 204 + header),
  gzip respons via libz dlopen, TLS server via libssl
  dlopen (`layani_tls*` sertifikat/kunci PEM). Handler sama
  `fn(String) -> String`, jadi handler kerangka/http lama
  langsung jalan. `konfig_bawaan(port)` lalu ubah field
  `Konfig` (pekerja, batas_rate, cors_origin, gzip, ...).
- `session.dzeck` — session login persisten SQLite +
  kedaluwarsa (pengganti session memori `web::sesi_*`):
  `buat(db, nama, ttl_detik)` token 256-bit, `nama(db,
  token)` (kedaluwarsa ditolak + dihapus), `perpanjang`,
  `hapus`, `bersihkan_kedaluwarsa`, `cookie`/`cookie_hapus`
  (HttpOnly + SameSite=Lax, Secure opsional). Operasi
  diserialisasi flock antar-thread/proses; login bertahan
  restart.

- `argumen.dzeck` — parser argumen CLI: `skema(program,
  keterangan)` lalu `tambah_bendera(nama, pendek, bantuan)`,
  `tambah_opsi(nama, pendek, bantuan, bawaan)`,
  `tambah_sub(nama, bantuan)`; `urai(daftar)` murni atau
  `urai_atau_keluar()` dari `args()` (--help Indonesia
  exit 0, galat exit 2 ke stderr). Bentuk: `--verbose`,
  `--nama Ani`, `--nama=Ani`, `-v`, gabungan `-vnAni`,
  `-n=Ani`, subcommand posisi pertama, posisional, `--`
  penghenti opsi, bilangan negatif posisional. Hasil:
  `subperintah`, `ada(nama)`, `nilai(nama)` (bawaan bila
  tak diberikan, ulang terakhir menang), `posisional`,
  `bantuan`, `galat` (tak dikenal/kurang nilai/bendera
  diberi nilai/sub tak dikenal, berbahasa Indonesia).
- `terminal.dzeck` — warna ANSI + gaya: `merah/hijau/
  kuning/biru/magenta/sian/hitam/putih`, `latar_merah/
  latar_hijau`, `tebal/redup/miring/garis_bawah` (bentuk
  `*_dengan(teks, aktif)` murni, `bungkus(kode, teks,
  aktif)`), hanya hidup bila stdout TTY; `NO_COLOR`
  (nilai apa pun) dan `TERM=dumb` mematikan,
  `CLICOLOR_FORCE` bukan "0" memaksa (NO_COLOR menang).
  `bilah_progres(selesai, total, lebar)` ->
  `[██████░░░░] 60% (3/5)`, `tampilkan_progres` menimpa
  baris; `bingkai_spinner(langkah)` `|/-\`,
  `spinner(langkah, pesan)`, `tampilkan_spinner`,
  `bersihkan_baris`, `kursor_sembunyi/tampil`.
- `toml.dzeck` — parser TOML subset: `parse(&teks)` /
  `parse_berkas(jalur)` -> `Dokumen { akar, galat }`
  (galat `baris N: pesan` Indonesia, kosong = sah).
  Didukung: komentar, tabel `[a.b]`, kunci bertitik dan
  berkutip, string dasar ber-escape (`\uXXXX` termasuk)
  dan literal, bulat desimal/`1_000`/`0x`/`0o`/`0b`,
  pecahan, bool, array bersarang multi-baris koma ekor;
  kunci/tabel ganda ditolak. Belum: `[[array tabel]]`,
  string multi-baris, tabel inline, tanggal/waktu,
  inf/nan (galat jelas). Akses jalur bertitik:
  `teks/bulat/angka/logika/daftar_teks(dok, jalur,
  bawaan)`, `ambil`, `ada`, `jenis`, `panjang`,
  `indeks`, `kunci`, `sebagai_*`.
- `log.dzeck` — logging terstruktur ke stderr:
  `buat(nama)` membaca `DZECK_LOG_LEVEL`
  (debug/info/warn/error/mati, bawaan info) dan
  `DZECK_LOG_FORMAT` (teks/json); `dengan(nama,
  level_min, json)` eksplisit. Metode `debug/info/warn/
  error(pesan)` mengembalikan true bila dicetak (filter
  level), `ke_stderr` bisa dimatikan. Format teks
  `2026-12-22T07:58:33.123Z INFO  [nama] pesan`, JSON
  `{"waktu":...,"level":...,"pencatat":...,"pesan":...}`;
  `format_waktu(ms)` ISO 8601 UTC murni dari `time_ms()`,
  `format_baris(...)` murni, `level_dari_nama`,
  `nama_level`, `level_debug()` dst.

- `bytes.dzeck` — byte mentah tanpa batas NUL (String DZECK
  char* berakhir NUL): `Bytes { data, len, cap }` buffer heap
  FFI calloc/realloc/memcpy, `baru/dengan_kapasitas/ulangi/
  dari_string/dari_daftar/dari_hex`, metode `push` (nilai di
  luar 0..255 ditolak false), `push_bytes/push_string`,
  `ambil/taruh/sisip/hapus/pop`, `potong` (salinan, batas
  dijepit), `sama/cari/ada_nul/isi`, `salin` (salinan dalam;
  bukan `clone()` yang menyalin penunjuk), `hex`,
  `ke_string` (berhenti di 0x00) / `ke_string_utuh`
  (None bila ada 0x00), `baca_berkas` (fopen rb) ->
  `Hasil { data, galat }`, `tulis_ke_berkas` (wb) /
  `tambah_ke_berkas` (ab), `bebas` idempoten. Byte 0x00/0xff
  utuh roundtrip berkas, terbukti 200.000 byte.
- `base64.dzeck` — Base64 RFC 4648 di atas `bytes`:
  `encode/encode_teks`, `encode_mime` (baris 76),
  `encode_url` (-_ tanpa padding), `decode/decode_url`
  -> `bytes::Hasil` (whitespace diabaikan; karakter/panjang/
  padding rusak = galat Indonesia berposisi),
  `decode_teks` (menolak hasil ber-0x00), `valid`.
- `peta.dzeck` — hash map kunci umum: satu `Peta` menerima
  kunci String, i64, dan `bytes::Bytes` sekaligus
  (`Kunci::Teks/Bulat/Byte`), nilai i64/String
  (`Nilai::Bulat/Teks`). Hash FNV-1a 64-bit
  (`hash_teks/hash_bulat/hash_byte`, vektor baku cocok),
  ember pangkat dua + linear probing + tombstone, tumbuh
  2x pada beban 70%. Bentuk umum `sisip/ambil/ada/hapus/
  kunci_semua`, ringkas nilai i64 `sisip_teks/ambil_teks`,
  `sisip_bulat/...`, `sisip_byte/...` (kunci Byte disalin
  dalam), iterasi `kunci_teks/kunci_bulat/kunci_byte`
  (urutan ember, tidak dijamin), `bersihkan`.
- `xml.dzeck` — parser XML subset: `parse/parse_berkas` ->
  `Dokumen { akar, galat }` (`baris N: pesan` Indonesia).
  Deklarasi/PI/komentar/DOCTYPE (subset internal dilewati),
  elemen/self-closing, atribut kutip ganda/tunggal, teks
  campur, CDATA, entitas amp/lt/gt/quot/apos + `&#NN;`/
  `&#xNN;`; namespace apa adanya. Akses `atribut/
  ada_atribut/anak_pertama/anak_semua/jumlah_anak/
  teks_gabung`, tulis ulang `ke_string`. Belum: validasi
  DTD/skema, entitas buatan DOCTYPE, urutan teks vs anak
  (teks = gabungan teks langsung), kedalaman > 256.
- `yaml.dzeck` — parser YAML subset: `parse/parse_berkas`
  -> `Dokumen { akar, galat }` berbaris Indonesia. Peta
  indentasi bersarang, daftar `- item` termasuk berisi peta
  dan sejajar kunci induk, skalar polos/kutip ganda (escape
  termasuk `\uXXXX`)/tunggal, bulat desimal/0x/0o/garis
  bawah, pecahan (teks literal), bool, null, komentar,
  `---`/`...`, flow `[a, b]`/`{k: v}`, block scalar
  `|`/`>` + `|-`/`|+`; kunci ganda dan tab indentasi
  ditolak. Akses jalur bertitik cermin toml:
  `teks/bulat/angka/logika/daftar_teks(dok, "a.b.0",
  bawaan)`, `ambil/ada/jenis/panjang/indeks/kunci`,
  tulis ulang `ke_string`. Belum: anchor/alias/tag/merge
  key/dokumen kedua (galat jelas), skalar polos multi-baris,
  timestamp (dibaca teks).

- `tui.dzeck` — antarmuka terminal layar-penuh di atas
  `terminal`: `mulai()`/`selesai()` layar alternatif +
  sembunyi/tampil kursor (bentuk murni `urutan_*`),
  buffer sel `layar_baru(lebar, tinggi)` -> `Layar`
  dengan `kotak/kotak_warna` Unicode `┌─┐│└─┘`
  (degenerat 1xN jadi garis/titik), `garis_h/garis_v`,
  `taruh/taruh_warna(x, y, teks, kode_sgr)` terpotong
  di tepi, `teks()` polos untuk demo/tes, `render()`
  diff sederhana (hanya sel berubah, gaya diganti saat
  perlu) + `tampilkan()`, `ubah_ukuran` mempertahankan
  isi. `ukuran_terminal()` ioctl `TIOCGWINSZ` fd
  1/0/2, cadangan `COLUMNS`/`LINES`, terakhir 80x24
  (`urai_winsize`/`ukuran_cadangan` murni).
  `mode_mentah_mulai()` termios FFI ala `cfmakeraw`
  dengan `VMIN=0`/`VTIME=1` (read kembali ~0,1 detik),
  `ModeMentah.pulihkan()` idempoten, tidak aktif aman
  di pipe; transformasi murninya `termios_mentah`.
  `baca_tombol()`/`urai_tombol(&byte)`: panah
  CSI/SS3/berparameter, WASD besar/kecil, q/Q/Esc/
  Ctrl-C = `tombol_keluar()`, masuk/spasi/tab/hapus,
  karakter lain `1000+byte`; `nama_tombol`. Batas:
  satu sel satu karakter Unicode (lebar ganda/
  gabungan bisa bergeser), tata letak termios/winsize
  Linux, tidak memeriksa `NO_COLOR` (pemanggil
  memutuskan lewat `stdin_tty()`/`stdout_tty()`).
- `sdl.dzeck` — binding SDL2 dasar lewat dlopen+dlsym
  `libSDL2-2.0.so.0`/`libSDL2.so` (tidak ditautkan
  langsung: program tetap muat tanpa SDL).
  `tersedia()`, `versi()`, `buka(judul, lebar, tinggi)`
  -> `Jendela { handle, renderer, lebar, tinggi, galat }`
  (renderer perangkat lunak `SDL_RENDERER_SOFTWARE`,
  jalan di driver dummy headless), `atur_warna`,
  `bersihkan`, `kotak`/`kotak_garis`/`garis`/`titik`
  berwarna, `tampilkan`, `kejadian_berikutnya()` ->
  `Kejadian { jenis, tombol, x, y }` (keluar, tombol
  turun/naik dengan keysym `tombol_q/escape/atas/...`,
  gerak/klik/lepas mouse), `tunda`, `tutup` idempoten
  (+ `SDL_Quit`). Parser murni `kemas_rect`,
  `urai_versi`, `urai_kejadian`. SDL absen/gagal:
  `galat` Indonesia berisi `SDL_GetError`, fungsi lain
  false/tidak-ada. Belum tekstur/font/audio/GPU;
  satu jendela per proses praktisnya.

Contoh GUI/game: `examples/ular.dzeck` (game ular TUI:
interaktif panah/WASD/q, `--demo` deterministik,
`--uji` logika murni) dan `examples/jendela_sdl.dzeck`
(jendela SDL interaktif, `--demo` 30 bingkai headless
`SDL_VIDEODRIVER=dummy`), tesnya
`sh scripts/tui-test.sh`.
Contoh data/biner lengkap: `examples/data_biner.dzeck`
(bytes+base64+peta+xml+yaml, menulis `data_biner.bin`),
tesnya `sh scripts/data-biner-test.sh`.
Contoh CLI lengkap (keempatnya): `examples/cli.dzeck`
(subcommand sapa/info, `--konfig` TOML, log env),
tesnya `sh scripts/cli-test.sh`.
Contoh backend lengkap: `examples/backend.dzeck` (API JSON produk
di atas SQLite). Tesnya: `sh scripts/backend-test.sh`.
Contoh server produksi (kerangka + server + session):
`examples/server_produksi.dzeck`, tesnya
`sh scripts/backend-produksi-test.sh`.
Contoh login aman (auth PBKDF2 + session + peran +
server rate-limit): `examples/login_aman.dzeck` (daftar,
masuk, ganti sandi, admin kelola peran; admin awal dari
env `DZECK_ADMIN_NAMA`/`DZECK_ADMIN_SANDI`). Registry
`examples/registry.dzeck` memakai auth/peran yang sama
untuk reset token akun dan rate limit per IP. Tes
keamanan keduanya: `sh scripts/keamanan-test.sh`.
Contoh situs framework: `examples/situs/` (routing berbasis
berkas `app/`, alat `tools/kerangka.dzeck` mode buat/bangun/dev).
Tutorialnya: `docs/TUTORIAL_KERANGKA.md`, tesnya:
`sh scripts/kerangka-test.sh`.

- `antrean.dzeck` — antrean pekerjaan SQLite persisten:
  `buka(db)` (galat Indonesia bila path jelek),
  `tambah(&q, jenis, payload, prioritas, tunda_detik,
  maks_percobaan)` -> `Hasil{id, galat}`,
  `ambil(&q, jenis_filter)` klaim atomik flock
  (prioritas tertinggi yang siap dulu) -> `Pekerjaan`,
  `selesai`/`gagal(id, pesan, tunda_ulang)` (negatif =
  jeda eksponensial 5..3600 detik; percobaan habis =
  status `gagal` dead-letter), `batalkan`, `pekerjaan`,
  `pulihkan_terbengkalai(batas_detik)`, `jumlah(status)`,
  `statistik()` (field `jumlah_*`), `bersihkan_riwayat`.
  Jenis/payload/galat ter-hex (utuh walau ada `|`/baris
  baru); tulis diverifikasi SELECT.
- `cache.dzeck` — cache memori TTL + eviksi LRU:
  `baru(maks_entri)` (<= 0 tanpa batas),
  `taruh(kunci, nilai, ttl_detik)` (0 = tanpa
  kedaluwarsa, negatif ditolak), `taruh_ms`,
  `ambil(kunci)` -> `Hasil{ada, nilai}` (hit/miss +
  segarkan LRU), `ada`, `sisa_ttl_ms`, `hapus`,
  `bersihkan_kedaluwarsa`, `bersihkan_semua`, `jumlah`,
  `hit`/`miss`/`reset_statistik`. Satu proses, pencarian
  linear, kunci pemanggil untuk thread.
- `email.dzeck` — klien SMTP: `konfig_bawaan(host, port)`
  / `konfig_dari_env()` (`DZECK_SMTP_HOST/PORT/PENGGUNA/
  KATA_SANDI/TLS=polos|starttls|implisit/NAMA_LOKAL`),
  `kirim(&konfig, &pesan)` -> `Hasil{terkirim, kode,
  galat, respons}`. EHLO/HELO, STARTTLS + TLS implisit
  OpenSSL dlopen (verifikasi CA+host, bisa dimatikan
  untuk lokal), AUTH PLAIN/LOGIN, ke/cc/balas_ke, subjek
  UTF-8 RFC 2047, MIME teks/HTML base64
  multipart/alternative, `pesan_mentah` pratinjau,
  `alamat_sah`/`validasi` anti injeksi header. Penerima
  ditolak = seluruh kiriman batal bergalat Indonesia.
  Belum lampiran; IPv4 gethostbyname.
- `webhook.dzeck` — verifikasi HMAC-SHA256 tingkat byte
  (cocok Python `hmac`, termasuk kunci > 64 byte dan
  ipad berbyte 0x00): `hmac_sha256_hex(kunci, pesan)`,
  `tanda_tangan(kunci, timestamp, body)` ->
  `t=...,v1=...`, `verifikasi`/`verifikasi_pada`
  (toleransi anti-replay, banding waktu konstan, v1
  ganda rotasi kunci, kunci kosong ditolak),
  `verifikasi_hex` skema `sha256=<hex>`, contoh
  pembayaran `urai_pembayaran` (kunci Inggris/Indonesia,
  bungkus `data`, jumlah satuan terkecil positif, mata
  uang 3 huruf), `kunci_idempotensi`,
  `tangani_pembayaran` -> respons HTTP 200/400/422 JSON
  Indonesia siap kirim.
- `metrik.dzeck` — observability: `baru()` ->
  `Metrik` dengan `bantuan(nama, teks)`,
  `counter`/`counter_label` (delta negatif ditolak),
  `gauge_taruh`/`gauge_label`/`gauge_tambah`,
  `ambil`/`ada`/`jumlah_sampel`/`uptime_detik`/`reset`,
  `teks_prometheus`/`respons_metrik` format eksposisi
  0.0.4 (HELP/TYPE sekali per nama, label ter-escape);
  kesehatan `kesehatan_baru()` + `tambah(Pemeriksaan)`,
  `periksa_db_sqlite`/`periksa_berkas`/`periksa_env`
  (nilai env tidak ditampilkan), `json_kesehatan`,
  `respons_kesehatan` 200/503. Nilai i64, belum
  histogram.
- `migrasi.dzeck` — migrasi SQLite berversi produksi:
  `buat(versi, nama, sql, sql_turun)`,
  `terapkan(db, daftar)` -> `HasilMigrasi` (transaksi
  per migrasi + catatan riwayat `_migrasi_dzeck`,
  checksum SHA-256 nama/SQL, ulang no-op),
  `status(db, daftar)` -> `StatusMigrasi{versi_tercatat,
  diterapkan, tertunda, galat}`,
  `turunkan(db, daftar, target)` (SQL turun kosong =
  berhenti jujur), `versi_saat_ini`, `checksum`.
  Isi migrasi lama berubah / basis data lebih baru dari
  kode / daftar tidak menaik ditolak Indonesia; SQL
  gagal rollback total. Pengganti produksi
  `db::migrasi` (tabel riwayat berbeda).

Contoh stdlib produksi lengkap (migrasi + antrean +
cache + webhook + metrik/health, mode `email` untuk
SMTP dari env): `examples/produksi.dzeck`, panduan
`docs/PRODUKSI.md`, tesnya `sh scripts/produksi2-test.sh`
(49/49, server SMTP Python lokal + integrasi HTTP curl).

- `uji.dzeck` — kerangka pengujian: `buat(nama)` ->
  `Penguji` dengan `benar/salah`, `sama_bulat/sama_panjang(usize)/
  tidak_sama_bulat`, `sama_teks/tidak_sama_teks`,
  `sama_bool`, `dekat_angka` (toleransi), `berisi_teks`,
  `mulai_dengan/berakhir_dengan`, `kelompok(nama)` awalan
  label, `ringkasan()`, `kode_keluar()`, dan
  `selesai_atau_keluar()` (cetak ringkasan, exit 0/1).
  Satu baris `LULUS:`/`GAGAL:` per pengujian beserta
  diharapkan/didapat. Env `DZECK_UJI_DIAM=1` menyembunyikan
  LULUS, `DZECK_UJI_SARING=<teks>` hanya menjalankan
  pengujian berpesan itu (sisanya dilewati). Pemeriksaan
  cepat `pastikan/pastikan_sama_bulat/pastikan_sama_teks`
  panic Indonesia (exit 101) bila gagal. Runner-nya
  `tools/uji.dzeck`.
- `bench.dzeck` — benchmark: `ukur(nama, fungsi)` otomatis
  (warmup + gandakan iterasi sampai sasaran
  `DZECK_BENCH_MS`, bawaan 50 ms) dan
  `ukur_sebanyak(nama, iterasi, fungsi)` persis, untuk
  fungsi `fn(i64) -> i64` (nilai kembali dijumlahkan ke
  `ceksum`). `Hasil { iterasi, total_ns, ns_per_iterasi,
  operasi_per_detik, ceksum }` dengan `teks()`/`cetak()`;
  waktu `clock_gettime(CLOCK_MONOTONIC)` FFI nanodetik
  (cadangan `time_ms()`), `sekarang_ns()`,
  `format_durasi(ns)` (`950 ns`, `12.345 us`, `50.331 ms`),
  `rangkaian_baru()` + `tambah/ukur/cetak_semua/tercepat`,
  dan `banding(lama, baru)` persen lebih cepat/lambat.
  Batas: satu thread, tanpa statistik sebaran.

Contoh pengujian + benchmark: `examples/pengujian.dzeck`,
tesnya `sh scripts/tools-produksi-test.sh`.
