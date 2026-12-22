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
  `pad_kiri`, `pad_kanan`, `ulangi`, plus padanan
  index_of/substring/replace sebagai fungsi (metodenya belum
  ada di compiler): `indeks`/`indeks_dari`/`index_of`,
  `subteks`/`substring`, `ganti`/`ganti_pertama`/`replace`,
  `panjang_karakter` — semua indeks karakter, aman unicode.
  Panduan: `docs/PREVIEW.md`.
- `grafem.dzeck` — klaster grafem Unicode subset UAX #29:
  `daftar`, `jumlah`, `pada`, `iris`, `balik`,
  `kode_poin`, `dari_kode_poin`, `sah_utf8`.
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
- `dns.dzeck` — klien DNS RFC 1035 murni DZECK (UDP, TC
  diulang lewat TCP): `tanya(server, port, nama, tipe,
  batas)`/`tanya_nama(server, nama, "A")` mengembalikan
  `Hasil{rcode, jawaban, otoritas, tambahan, galat}` dengan
  rekaman A/AAAA/NS/CNAME/PTR/MX/TXT/SOA/SRV terformat
  (tipe lain hex RDATA), pointer kompresi diurai,
  `server_bawaan()` dari `/etc/resolv.conf`,
  `cari_a(nama)`, `ptr_nama(ip)`, dan `buat_query`/
  `urai_respons` untuk tes tanpa jaringan. Tanpa
  DNSSEC/EDNS0/DoH/DoT/cache; nama ASCII/punycode saja.
- `ws_klien.dzeck` — klien WebSocket RFC 6455 pasangan
  server `ws.dzeck`: `sambung(url)`/`sambung_dengan(url,
  header_tambahan, batas)` handshake terverifikasi
  (101 + Sec-WebSocket-Accept dihitung ulang, kunci acak
  getrandom), `kirim_teks`/`kirim_biner`/`ping` frame
  selalu bermask, `terima()` merangkai fragmentasi dan
  membalas ping otomatis, close server jadi pesan
  `tutup` berkode, `tutup()`/`tutup_dengan(kode, alasan)`.
  `buat_frame`/`urai_frame` diekspos untuk tes kabel.
  ws:// polos saja (wss:// ditolak jelas), tanpa ekstensi.
- `kolam_http.dzeck` — kolam koneksi HTTP/1.1 keep-alive:
  `buat_bawaan()`/`buat(konfig)`, `get`/`post`/`minta`
  memakai ulang socket per host:port (statistik
  `dibuat`/`dipakai_ulang`/`dibuang`, `dari_kolam` per
  respons), body Content-Length + chunked didekode,
  respons sela 1xx dilewati, koneksi basi dicoba ulang
  sekali untuk metode idempoten. `urai_respons` diekspos
  untuk tes. http:// polos saja, satu kolam per thread.
- `orm.dzeck` — ORM/query builder lanjut di atas
  `db.dzeck`: `model(db, tabel, kolom, kunci)`,
  `buat_tabel`, `sisip` (id terbukti)/`sisip_banyak`
  (nilai rata per baris), `cari_id`/`perbarui_id`/
  `hapus_id`/`semua`/`jumlah`, dan `query()` berantai
  `pilih`/`dimana`/`atau_dimana`/`dimana_dalam`/
  `dimana_null`/`dimana_antara`/`gabung`/`gabung_kiri`/
  `kelompok`/`saring_agregat`/`urut`/`batas`/`geser`
  lalu `sql()`/`jalankan()`/`pertama()`/`hitung()`/
  `ada()`/`perbarui()`/`hapus()` (syarat wajib), nilai
  bertipe `nilai_teks/angka/nyata/bool/null` selalu
  ter-escape, `transaksi(db, daftar_sql)` terverifikasi
  commit/rollback. Contoh keempat modul:
  `examples/jaringan_web.dzeck`, tesnya
  `sh scripts/jaringan-web-test.sh`, dokumen
  `docs/JARINGAN_WEB.md`.

- `jembatan.dzeck` — jembatan runtime diperluas:
  `perl_eval`/`perl_eval_arg`/`perl_eval_json`,
  `python_eval_arg`/`js_eval_arg` (variabel `arg`),
  `python_eval_json`/`js_eval_json`, `shell_eval`,
  `runtime_eval(bahasa, kode)`, `runtime_daftar`. Terbukti
  Python/Node/Perl/shell; Java/.NET menunggu interpreter-nya.
  Contoh: `examples/jembatan_runtime2.dzeck`.
- `sha256.dzeck` — SHA-256 murni DZECK: `hex(teks)` 64 digit
  heksadesimal, `hex_byte(Vec<i64>)`/`byte(Vec<i64>)`
  untuk byte mentah (byte 0x00 ikut ter-hash; dipakai
  HMAC di `auth`), dan inkremental `baru()` +
  `tambah()/tambah_teks()` + `selesai()`/
  `selesai_dengan(tambahan)` (midstate: digest awalan +
  tambahan tanpa mengubah keadaan, dasar HMAC cepat).
  `baru_cepat()` memakai tabel XOR byte 65536 entri
  (dibangun sekali) untuk ribuan hash/payload besar.
  Tanpa operator bitwise: XOR lewat tabel ter-unroll,
  AND dari identitas aritmetika, rotasi konstanta.
  Tetap jauh di bawah SHA-256 native untuk payload
  megabita (~0,6 MB/detik jalur nibble di mesin ini).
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
  `hmac_sha256_byte` / `pbkdf2_hex`. Jalur PBKDF2 memakai
  midstate HMAC + tabel byte (2 kompresi per iterasi):
  4096 iterasi terukur ~0,45 detik di mesin ini (sebelum
  ~2,8 detik). Iterasi bawaan naik ke 16384 (~1,8 detik
  per hash/verifikasi): SHA-256 DZECK tetap jauh lebih
  lambat dari native, jadi angka itu masih jauh di bawah
  rekomendasi OWASP 600.000 untuk PBKDF2 native —
  naikkan bila perangkat keras sanggup (hash lama 4096
  tetap sah dan terdeteksi `perlu_hash_ulang`).
  Contoh lengkap: `examples/login_aman.dzeck`.
- `jwt.dzeck` — JWT HS256 ketat (RFC 7519/7515) di atas
  `auth`+`base64`+`json`: `buat(kunci, payload_json)` /
  `buat_byte`, `buat_dengan_exp(kunci, subjek, ttl)`,
  `verifikasi(kunci, token)` / `verifikasi_pada(...)`
  deterministik, `klaim_teks/klaim_bulat`. Hanya alg
  HS256 persis (none/HS384 ditolak), kunci minimal
  32 byte, payload wajib objek ber-`exp` bulat,
  nbf/iat diperiksa, tanda tangan waktu-konstan, kunci
  JSON ganda ditolak; galat `Hasil{token,payload,galat}`
  berbahasa Indonesia. Vektor RFC 7515 A.1 cocok.
  Belum JWK/kid/JWE/pencabutan token.
- `tanda_paket.dzeck` — tanda tangan paket + SBOM +
  provenance (fase 84): `sbom(...)` subset CycloneDX 1.5
  deterministik (hash SHA-256 per berkas + dependensi),
  `provenance(...)` subset in-toto/SLSA v1,
  `tandatangani(kunci, ...)` amplop JSON HMAC-SHA256 atas
  pesan kanonik berawalan panjang (identitas + checksum
  payload + hash SBOM/provenance), `verifikasi(...)`
  membangun ulang SBOM/provenance dari berkas yang diterima
  dan gagal bila ada yang diubah; kunci minimal 32
  karakter, perbandingan waktu-konstan. Batas jujur: HMAC
  simetris, bukan Ed25519/GPG — pemverifikasi memegang
  kunci yang sama dengan penerbit. CLI:
  `tools/tanda_paket.dzeck`, integrasi pkg/registry,
  tes `scripts/tanda-fuzz-audit-test.sh`.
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
  Keamanan opt-in: `app.pakai_csrf()` token CSRF
  double-submit (cookie `csrf` HttpOnly SameSite=Lax
  dibuat + di-Set-Cookie otomatis, form menyisipkan
  `csrf_field(csrf_token(&ctx))` atau JS
  `csrf_meta` + header `X-CSRF-Token`; POST/PUT/PATCH/
  DELETE tanpa token sah 403 sebelum handler;
  `app.csrf_kecuali("/api")` untuk API Bearer,
  `app.pakai_csrf_aman()` cookie Secure di HTTPS,
  `middleware_csrf`/`csrf_sah` manual) dan
  `app.pakai_header_keamanan()` header bawaan semua
  respons termasuk 404/500 (nosniff, X-Frame-Options
  DENY, CSP ketat tanpa skrip inline, Referrer-Policy,
  Permissions-Policy, COOP/CORP; `app.atur_csp(...)`
  override/mati, `app.pakai_hsts()` khusus HTTPS).
  Pembantu manual: `tambah_header`,
  `tambah_header_keamanan`, `respon_dengan_header`.
  Dev preview: `dev_aktif`/`dev_versi`/`dev_sisip` (sisip
  skrip EventSource ke HTML) /`dev_respons_reload`
  (endpoint SSE `/__dzeck_reload`), hanya aktif env
  `DZECK_DEV=1` dari `kerangka dev`.
  Contoh: `examples/keamanan_web.dzeck`, tesnya
  `sh scripts/keamanan2-test.sh`.
- `komponen.dzeck` — template komponen bernama/bersarang
  (`Registri.daftar/render`, `{{kunci}}` ter-escape,
  `{{{kunci}}}` mentah, `{{slot}}`, `{{>komponen}}` maks 8
  tingkat) + aksesibilitas situs: `tata_letak` (skip link,
  landmark header/main/footer, lang/dir), `navigasi`
  (aria-label + aria-current), `kartu` (article), 
  `formulir_cari` (role=search), `isian` (label +
  aria-describedby/aria-invalid), `peringatan` (role=alert),
  `status` (role=status), `gambar` (alt eksplisit), dan
  `periksa_html` pemeriksa aksesibilitas heuristik (lang,
  title, h1 tunggal, main, alt, label input, teks
  tautan/tombol, tabindex positif; bukan audit WCAG penuh).
- `i18n.dzeck` — internasionalisasi: `Kamus` terjemahan
  rantai cadangan persis -> bahasa dasar -> bawaan -> kunci,
  `tf` penanda {0}/{1}, `tambah_dari_teks` format
  kunci=nilai, `negosiasi_bahasa` Accept-Language nilai q,
  `arah` rtl/ltr, `nama_bahasa`, `kategori_jamak`/
  `bentuk_jamak` one/other, `format_angka` pemisah ribuan
  setempat.
- `cari_dok.dzeck` — indeks pencarian dokumentasi:
  `Indeks.tambah/tambah_markdown`, `cari` berperingkat
  (judul 5x isi, awalan kata, bonus frasa, kata henti
  id/en diabaikan) -> `Vec<Hasil{skor,judul,url,cuplikan}>`,
  `saran` kata mirip, `indeks_json`/`cari_json` untuk
  situs statis. Alatnya `tools/indeks_dok.dzeck`, contoh
  gabungan blog+toko+chat `examples/situs_lengkap/`,
  panduan `docs/SITUS.md`, tes `scripts/situs-test.sh` 38/38.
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
- `global.dzeck` — state global aman-thread subset: peta
  `String -> i64` ber-mutex pthread, handle `i64` (DZECK
  belum punya global mut): `buat`/`bebas`, `atur`, `ambil`/
  `ambil_opt`, `ada`, `tambah` atomik (counter: 8 thread x
  5000 = 40000 persis), `hapus`, `jumlah_kunci`,
  `kosongkan`. Nilai hanya i64, pencarian linear.
- `sse.dzeck` — Server-Sent Events streaming sungguhan di
  atas socket sendiri (handler `fn(String) -> String` tidak
  bisa mengalirkan event): `layani(port, nama, jumlah,
  jeda_ms, penghasil)` thread per koneksi, event ter-write
  satu per satu berurutan (curl terbukti), `format_event`/
  `format_komentar`/`format_retry`, `kepala_respons`,
  `kirim_teks`/`kirim_event`. Tanpa pub/sub/replay/TLS.
  Contoh ketiganya: `examples/preview.dzeck`, tes
  `sh scripts/preview-test.sh` 12/12, panduan
  `docs/PREVIEW.md`.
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
  Streaming port sama: `layani_aliran(port, handler,
  handler_aliran)` (+`_konfig`/`layani_tls_aliran*`),
  handler aliran `fn(String, i64) -> bool` (false =
  handler lama), `aliran_mulai/kirim/sse/selesai` chunked
  flush per potongan; mode dev `DZECK_DEV=1` menyisipkan
  hot-reload + overlay. Klien chunked di `http.dzeck`:
  `dekode_chunked`, normalisasi http_get/https_get,
  `http_permintaan_aliran` callback per potongan.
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

- `arsip.dzeck` — kompresi & arsip murni DZECK (fase 35)
  di atas `bytes`, tanpa libz/libarchive: `crc32/
  crc32_teks`, `adler32`, `deflate` (satu blok
  fixed-Huffman LZ77 hash-chain jendela 32 KiB, atau
  stored bila lebih kecil) / `deflate_stored`, `inflate/
  inflate_dengan_batas` (blok stored/fixed/dynamic,
  batas hasil 256 MiB), `zlib_encode/zlib_decode`
  (FCHECK + Adler diverifikasi, FDICT ditolak),
  `gzip_encode(data, nama)/gzip_decode` (multi-member,
  FEXTRA/FNAME/FCOMMENT/FHCRC dibaca, CRC32+ISIZE
  diverifikasi, MTIME 0), tar ustar `tar_pembuat()`
  (`tambah/tambah_teks/tambah_direktori/buat`, prefix
  nama > 100 byte) + `tar_baca` -> `HasilTar`
  (pax `x`, GNU longname `L`, ukuran base-256, checksum
  diverifikasi), zip `zip_pembuat()` (`tambah` otomatis
  deflate/store, `tambah_simpan/tambah_teks/
  tambah_direktori/buat`, tanggal DOS 1980) + `zip_baca`
  -> `HasilZip` lewat direktori pusat (data descriptor
  terbaca, CRC diverifikasi). Nama absolut/`..`/
  backslash ditolak. Belum: streaming (semua di memori),
  dynamic-Huffman saat menulis, Zip64/enkripsi/
  multi-disk/metode zip selain store+deflate, tar
  link/device/sparse.
- `png.dzeck` — PNG subset murni DZECK di atas `arsip`
  (zlib/CRC32) + `bytes`, tanpa libpng: `buat(lebar,
  tinggi, kanal, &piksel)` -> `bytes::Hasil` 8 bit
  kanal 1 abu/2 abu+alfa/3 RGB/4 RGBA, filter per baris
  dipilih None/Sub/Up/Average/Paeth skor terkecil, satu
  IDAT; `baca(&data)`/`baca_berkas` -> `HasilGambar
  { gambar { lebar, tinggi, kanal, piksel }, galat }`
  membaca PNG alat lain: color type 0/2/3/4/6, bit
  depth 1/2/4/8/16 (16 diambil byte tinggi, <8 diskala
  ke 0..255), palet PLTE + tRNS jadi alfa, tRNS abu/RGB,
  interlace Adam7, IDAT banyak, chunk ancillary
  dilewati, CRC tiap chunk diverifikasi, chunk critical
  asing ditolak. Batas 64 Mpx, semua di memori. Belum:
  menulis palet/interlace/16 bit/chunk teks-gamma,
  mengembalikan metadata ancillary. Contoh gabungan:
  `examples/media.dzeck`; tes dua arah lawan Python:
  `sh scripts/media-test.sh`.
- `wav.dzeck` — audio WAV baca/tulis murni DZECK di atas
  `bytes`: `Audio { laju, kanal, bit, format, sampel,
  sampel_pecahan }` (format 1 PCM 8/16/24/32 bertanda
  terpusat, format 3 float 32/64), `buat_pcm/
  buat_pecahan/nada` (sinus PCM16), metode
  `jumlah_frame/durasi_detik/nilai/nilai_pecahan/puncak`,
  `baca/baca_berkas` RIFF+RIFX, WAVE_FORMAT_EXTENSIBLE
  termasuk 24-in-32, chunk asing dilewati, data sebelum
  fmt/data ganda, ukuran streaming; `buat/
  buat_ke_berkas` WAV kanonis, sampel luar rentang galat.
  Belum: mu-law/a-law/ADPCM/MP3-dalam-WAV dan RF64
  (ditolak jelas), streaming, metadata LIST.
- `pdf.dzeck` — penulis PDF 1.4 subset di atas
  `bytes`/`arsip`/`jpeg`/`grafem`: `pembuat()` ->
  `PembuatPdf`, `atur_judul/atur_penulis` (metadata
  UTF-16BE Unicode penuh), `halaman_baru(lebar, tinggi)`
  titik asal kiri-bawah, `teks/teks_tebal/teks_warna/
  teks_dengan` font standar Type1 Helvetica/Times/
  Courier, `garis/persegi/lingkaran` (+`_warna`),
  `gambar_rgb/gambar_abu` FlateDecode, `gambar_jpeg`
  DCTDecode tanpa decode ulang, `buat()` deterministik
  + `tulis_ke_berkas`. Batas: teks halaman hanya WinAnsi
  (di luar itu `false`, tidak ditulis), tanpa font
  tertanam/metrik, enkripsi, formulir, anotasi, CMYK.
- `jpeg.dzeck` — decoder JPEG baseline subset di atas
  `bytes`, hasil `png::Gambar`: `baca/baca_berkas` SOF0/
  SOF1 Huffman 8 bit, abu/YCbCr/RGB/CMYK-YCCK Adobe,
  sampling H/V 1..4 (4:4:4/4:2:2/4:2:0/4:1:1),
  restart marker, scan non-interleaved, kuantisasi
  8/16 bit, IDCT float separabel, upsampling nearest;
  `info/info_berkas` ukuran+sampling tanpa dekode
  (progresif terbaca, `progresif=true`). Belum:
  progresif/lossless/aritmetik/12 bit (ditolak jelas),
  encoder, fancy upsampling, EXIF.
- `grafem.dzeck` — klaster grafem Unicode UAX #29
  subset: `daftar/jumlah/pada/iris/balik` (bendera RI,
  emoji ZWJ + modifier kulit, aksen gabungan, keycap,
  CRLF, Hangul jamo, SpacingMark, konjungsi Indic GB9c,
  tag subdivisi), `kode_poin/dari_kode_poin/sah_utf8`.
  Tabel Extend/SpacingMark Unicode 15.0 (Mn+Me/Mc) +
  pengecualian kurasi. Belum: tabel UAX #29 penuh
  (Extended_Pictographic per blok, Indic kurasi),
  normalisasi/case folding/lebar tampilan.
  Contoh gabungan empat modul di atas:
  `examples/media2.dzeck`; panduan `docs/MEDIA.md`;
  tes `sh scripts/media2-test.sh`.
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
  berwarna, `tampilkan`, teks font bitmap 5x7 bawaan
  `teks/teks_tengah/teks_latar` + `lebar_teks/
  tinggi_teks/pola_huruf` (63 glyph A-Z/0-9/tanda baca,
  huruf kecil jadi huruf besar, unicode jadi `?`,
  multiline/tab), `kejadian_berikutnya()` ->
  `Kejadian { jenis, tombol, x, y }` (keluar, tombol
  turun/naik dengan keysym `tombol_q/escape/atas/...`,
  gerak/klik/lepas mouse), `tunda`, `tutup` idempoten
  (+ `SDL_Quit`). Parser murni `kemas_rect`,
  `urai_versi`, `urai_kejadian`. SDL absen/gagal:
  `galat` Indonesia berisi `SDL_GetError`, fungsi lain
  false/tidak-ada. Belum tekstur gambar/SDL_ttf/GPU;
  satu jendela per proses praktisnya.
- `audio.dzeck` — sintesis + pemutaran di atas `wav`:
  gelombang `sinus/kotak/segitiga/gergaji/derau`
  (derau LCG deterministik), `sintesis[_amplop]`
  PCM16 amplop anti-klik, `nada_midi/frekuensi_nada`
  (`"C4"`, `"F#3"`, istirahat `R`), `melodi` notasi
  token (`"C4:1 E4:0.5 R:1"`), `gabung/campur/
  normalisasi/gema`, dan pemutaran SDL2 runtime
  `tersedia/putar/putar_berkas` -> `HasilPutar`
  (perangkat keluaran bawaan, antrean utuh; tanpa
  SDL/perangkat galat Indonesia, program tetap jalan;
  headless `SDL_AUDIODRIVER=dummy`). Belum: pilihan
  perangkat, capture, streaming callback, efek
  realtime. Contoh `examples/gui_audio.dzeck` +
  template `templates/gui-audio/`; tes
  `sh scripts/gui-audio-test.sh`.

Contoh GUI/game: `examples/ular.dzeck` (game ular TUI:
interaktif panah/WASD/q, `--demo` deterministik,
`--uji` logika murni) dan `examples/jendela_sdl.dzeck`
(jendela SDL interaktif, `--demo` 30 bingkai headless
`SDL_VIDEODRIVER=dummy`), tesnya
`sh scripts/tui-test.sh`, dan `examples/gui_audio.dzeck`
(HUD teks SDL + melodi sintesis diputar/ditulis WAV,
`--demo`/`--uji`/`--tulis-wav`), tesnya
`sh scripts/gui-audio-test.sh`.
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
- `graphql.dzeck` — GraphQL subset query/mutation dengan
  resolver peta `fn(json::Json) -> json::Json` per bidang
  akar (`daftar_query`/`daftar_mutasi`, argumen satu objek
  JSON, pembantu `arg_teks/arg_bulat/arg_angka/arg_bool`):
  variabel + nilai bawaan + wajib `!`, alias, fragmen
  bernama/sebaris, `@skip`/`@include`, enum/list/input
  object/block string, `__typename`, galat
  GraphQL-over-HTTP (`data`+`errors` ber-`path`, sintaks
  400 ber-`locations`), `tangani_body`/`respons_http`.
  Tanpa SDL, introspeksi `__schema`/`__type`, subscription,
  dan validasi tipe skema; resolver `fn` biasa bukan
  closure. Contoh: `examples/webapi.dzeck`, panduan
  `docs/WEB_API.md`.
- `openapi.dzeck` — generator dokumen OpenAPI 3.0.3 JSON
  dari daftar rute: pola kerangka `[id]`/`[...sisa]`
  (juga `{id}`/`:id`) menjadi `{id}`, parameter path
  otomatis, parameter query/header/cookie, badan
  permintaan, respons berskema komponen `$ref` atau JSON
  Schema mentah, `keamanan("bearer"|"apiKey")`,
  `operationId` otomatis terdedup, validasi struktural
  bergalat Indonesia terkumpul. JSON saja (tanpa YAML);
  rute didaftarkan sendiri, tidak dibaca otomatis dari
  `kerangka::Aplikasi`. Contoh: `examples/webapi.dzeck`.
- `redis.dzeck` — klien Redis RESP2 murni DZECK di atas
  socket TCP: `konfig_dari_env` (`REDIS_URL`/
  `DZECK_REDIS_*`), `urai_url`, AUTH+SELECT saat
  `sambung`, `perintah`/`perintah_bytes` (biner ber-NUL
  utuh)/`pipeline`, pembantu ping/set/get/del/exists/
  incr/expire/ttl/hash/list/set, hasil
  `Balasan`/`HasilTeks`/`HasilBulat`/`HasilDaftar`.
  RESP2 saja, tanpa TLS (`rediss://` ditolak), IPv4, satu
  koneksi tidak aman antar-thread. Tes lawan mock
  protokol lokal `scripts/mock-webapi.py`, belum server
  Redis asli.
- `postgres.dzeck` — klien PostgreSQL protokol
  frontend/backend v3 murni DZECK: `konfig_dari_env`
  (`DATABASE_URL`/`PG*`), `urai_url`, auth trust/
  cleartext/MD5/SCRAM-SHA-256 (tanda tangan server
  diverifikasi), `kueri` simple protocol,
  `kueri_param`/`kueri_param_null` extended protocol
  `$1..$n` format teks, hasil rata `kolom`/`tipe_kolom`
  OID/`baris`/`ada`/`tag`/`sqlstate`, ParameterStatus,
  CancelRequest, `kutip`/`kutip_ident`. Tanpa TLS
  (`sslmode=require` ditolak), channel binding, GSS/
  SSPI/sertifikat, COPY, prepared statement bernama, dan
  hasil biner; IPv4, satu koneksi tidak aman
  antar-thread. Tes lawan mock protokol lokal, belum
  server PostgreSQL asli.
- `mysql.dzeck` — klien MySQL/MariaDB protokol klasik
  murni DZECK: `konfig_dari_env` (`DATABASE_URL`/
  `DZECK_MYSQL_*`), `urai_url`, auth
  `mysql_native_password`, `caching_sha2_password` jalur
  cepat, auth switch; jalur penuh caching ditolak kecuali
  `izinkan_sandi_polos` untuk lokal. HandshakeV10,
  utf8mb4, `COM_QUERY`/`COM_PING`/`COM_INIT_DB`/
  `COM_QUIT`, hasil rata + `terpengaruh`/
  `id_sisip_terakhir`/`kode_galat`/`sqlstate`;
  `kueri_param` mengganti `?` di sisi klien. Tanpa TLS,
  prepared statement biner, multi-result, kompresi, dan
  `LOAD DATA`; IPv4, satu koneksi tidak aman
  antar-thread. Tes lawan mock protokol lokal, belum
  server MySQL asli. Kelima modul Web API dites
  `sh scripts/webapi-test.sh`.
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

- `regex.dzeck` — regex mesin sendiri (fase 28): parser
  DZECK -> bytecode -> VM backtracking DZECK, tanpa
  pustaka luar. `kompile(pola)`/`kompile_dengan_bendera
  (pola, "ims")` -> `Regex { galat, ... }`, metode
  `cari/cocok/cocok_awal/cocok_penuh/semua/ganti/
  ganti_sebanyak/pisah`, `Cocok { teks, awal, akhir,
  grup_n(n), grup_bernama(nama) }`. Didukung kelas,
  `\d\D\s\S\w\W` ASCII, `\b\B\A\z`, `^$`, grup tangkap/
  non-tangkap/bernama `(?P<nama>...)`, backreference
  `\1`/`(?P=nama)`, alternasi, `* + ? {n,m}` serakah
  dan malas, bendera `i/m/s` sebaris dan berlingkup
  `(?i:...)`, escape hex/unicode; pengganti `ganti`
  memakai `$1`/`${nama}`/`$&`/`$$`. VM backtracking
  dibatasi langkah (bawaan 200000 per pencarian,
  `atur_batas_langkah`): pola katastrofik `(a+)+$`
  berhenti bergalat Indonesia, bukan menggantung.
  Belum: lookahead/lookbehind/posesif/atomik (galat
  jelas), `\w`/abaikan-kasus hanya ASCII, rentang
  kelas non-ASCII tidak dijamin.
- `waktu.dzeck` — tanggal/waktu lengkap (fase 27):
  `TanggalWaktu` dinding + `offset_menit`, Gregorian
  civil-from-days, `dari_epoch_detik/ms(epoch, zona)`,
  `sekarang_utc/di(zona)`, `ke_epoch_detik/ms`,
  `format_iso/format_tanggal/format_jam`, format pola
  `format("dddd, D MMMM YYYY HH:mm")` dan
  `parse_pola(teks, pola)` (nama hari/bulan Indonesia,
  nama hari diperiksa), `parse_iso` ISO 8601,
  `tambah_detik/menit/jam/hari/bulan/tahun` (akhir
  bulan dijepit), `selisih_detik/hari`, `minggu_iso`,
  `kabisat/hari_dalam_bulan`, `Durasi` +
  `parse_durasi("1j30m")`. Zona: `utc/wib/wita/wit`,
  `zona_tetap(nama, offset)`, `zona_dari_nama` untuk
  Asia/Jakarta/Makassar/Jayapura/Singapore/Tokyo/
  Shanghai (tetap) dan Europe/London/Berlin/Paris,
  America/New_York/Chicago/Denver/Los_Angeles,
  Australia/Sydney dengan DST aturan modern.
  Bukan tzdata penuh; detik kabisat ditolak;
  presisi milidetik.
- `desimal.dzeck` — desimal presisi eksak digit-per-
  digit di atas string (0.1 + 0.2 = 0.3 tepat, 29
  digit pun eksak): `parse` menerima `1234.56`,
  format Indonesia `1.234,56`/`1.234.567`, garis
  bawah, eksponen; `parse_hasil` bentuk
  `hasil::Hasil`. Metode `tambah/kurang/kali/
  kali_bulat/bagi(lain, skala_hasil)/sisa_bagi/
  pangkat/bulatkan/potong` (setengah-menjauhi-nol),
  `banding/sama`, `ke_string/ke_string_id/
  format_skala(2)`, `dari_bulat/dari_f64/ke_bulat/
  ke_f64`, `jumlah_daftar/min/maks`. `bagi` wajib
  menyebut skala hasil; pangkat hanya eksponen
  bulat >= 0.
- `iterator.dzeck` — iterator malas + adapter:
  sumber `dari_vec(v)` (impor langsung), `rentang/
  rentang_langkah`, `ulangi(nilai, kali)`, `rantai`,
  `gabung` (zip); adapter rantai `.petakan(f)/
  .saring(f)/.ambil_n(n)/.lewati(n)/.enumerasi()`;
  konsumsi `berikutnya()` Option, `kumpulkan/hitung/
  lipat/cari/ada_yang/semua/untuk_setiap`. Satu
  tingkat adapter dari Iter/Rentang malas penuh;
  adapter di atas adapter mematerialkan sisa.
  `petakan` mempertahankan tipe (T -> T); fungsi
  generik bebas diimpor langsung per item
  (`use stdlib::iterator::dari_vec;`); closure
  predikat bool perlu bentuk blok bertipe
  `|x: i64| -> bool { return x > 0; }`.
- `hasil.dzeck` — Result + Option idiomatik:
  `Hasil<T, E>` enum `Ok/Err` dengan `is_ok/is_err/
  ambil_atau/galat_atau/ke_opsi/galat_opsi/petakan/
  petakan_galat/dan_lalu/atau`, `ambil/harapakan`
  panic Indonesia pada Err. Pembantu Option generik
  `opsi_petakan/opsi_saring/opsi_dan_lalu/opsi_atau/
  opsi_ke_hasil` diimpor langsung per item. Tidak
  ada operator `?`; propagasi lewat `dan_lalu`/
  match. Metode bernama Indonesia karena
  `unwrap_or` pada tipe pengguna bentrok builtin
  Option di compiler saat ini.

Contoh kelimanya: `examples/stdlib2.dzeck`, tesnya
`sh scripts/stdlib2-test.sh` (102/102).
