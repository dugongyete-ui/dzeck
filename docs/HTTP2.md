# HTTP/2 di DZECK (h2c)

`stdlib::http2` adalah server HTTP/2 cleartext
(prior-knowledge, "h2c") murni DZECK: frame RFC 9113 +
kompresi header HPACK RFC 7541, di atas socket TCP libc
yang sama dengan `stdlib::server`/`stdlib::ws`. Tidak ada
pustaka HTTP/2 eksternal; encoder/decoder HPACK dan
decoder Huffman ditulis dalam DZECK sendiri.

## Pakai

```dzeck
use stdlib::http;
use stdlib::http2;

fn handler(request: String) -> String {
    let req: http::Permintaan = http::parse(&request);
    return http::respon_teks(200, "halo " + req.path);
}

fn main() {
    if !http2::layani(18083, handler) {
        exit(1); // pesan galat Indonesia sudah dicetak
    }
}
```

```sh
curl --http2-prior-knowledge http://127.0.0.1:18083/
```

Contoh lengkap: `examples/http2.dzeck` (port dari argumen
pertama, atau env `PORT`, bawaan 18083) dengan rute `/`,
`/halo`, `POST /echo`, `/header`, `/besar` (200000 byte),
dan 404 JSON.

## Kontrak handler

Sama persis gayanya dengan `stdlib::server::layani` /
`http_serve`, jadi handler `http::parse` dan
`stdlib::kerangka` yang sudah ada langsung bisa dipakai.
Yang diterima handler adalah teks permintaan berbentuk
HTTP/1.1 yang disintesis dari pseudo-header, header, dan
DATA:

```
GET /path?query HTTP/2\r\n
Host: <:authority>\r\n
<header reguler huruf kecil: nilai>\r\n
\r\n
<body>
```

(`req.versi == "HTTP/2"`.) Handler mengembalikan respons
HTTP lengkap, mis. lewat `http::respon_teks` /
`http::respon_json`. Modul mengurai status + header-nya
lalu mengodekannya sebagai HEADERS (+DATA) HPACK:

- nama header respons diturunkan jadi huruf kecil;
- `connection`, `keep-alive`, `transfer-encoding`,
  `trailer`, `upgrade`, `proxy-connection`, `te`, dan
  `content-length` dari handler dibuang — content-length
  ditulis ulang yang benar;
- `server: dzeck-http2` ditambahkan bila handler tidak
  mengirim `server`;
- respons kosong/bukan HTTP/status di luar 200..599
  dijawab 500 JSON Indonesia;
- HEAD mendapat header + content-length tanpa DATA;
  204/304 tanpa content-length dan tanpa body.

## Yang diimplementasikan

- **Preface + SETTINGS.** Preface klien 24 byte
  `PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n` divalidasi; frame
  pertama klien wajib SETTINGS. Server mengumumkan
  `HEADER_TABLE_SIZE 4096`, `ENABLE_PUSH 0`,
  `MAX_CONCURRENT_STREAMS 100`,
  `INITIAL_WINDOW_SIZE 1048576`, `MAX_FRAME_SIZE 16384`,
  `MAX_HEADER_LIST_SIZE 65536`, plus `WINDOW_UPDATE`
  koneksi menaikkan jendela terima ke 1 MiB, dan membalas
  SETTINGS klien dengan SETTINGS ACK. SETTINGS klien
  `INITIAL_WINDOW_SIZE` (delta diterapkan ke stream
  terbuka), `MAX_FRAME_SIZE`, dan `ENABLE_PUSH`
  divalidasi/diterapkan; ID tak dikenal diabaikan.
- **Frame.** DATA, HEADERS, PRIORITY (diterima,
  diabaikan), RST_STREAM, SETTINGS, PING → PING ACK
  payload sama, GOAWAY, WINDOW_UPDATE (koneksi + stream),
  CONTINUATION (blok header terfragmentasi digabung,
  termasuk saat mengirim HEADERS respons besar). Frame
  tak dikenal diabaikan. PUSH_PROMISE dari klien adalah
  galat koneksi. Padding DATA/HEADERS dan field prioritas
  HEADERS diurai. Frame masuk > 16384 byte dijawab
  GOAWAY `FRAME_SIZE_ERROR`.
- **HPACK decoder.** Indexed field, literal with
  incremental indexing (tabel dinamis 4096 byte dengan
  eviksi entri tertua + dynamic table size update di awal
  blok), literal without indexing, literal never
  indexing, tabel statis 61 entri, integer prefix, dan
  string Huffman. Decoder Huffman memakai tabel RFC 7541
  Appendix B: kode dibangun kanonik dari panjang kode
  257 simbol (terverifikasi terhadap vektor RFC, mis.
  `www.example.com` = `f1e3c2e5f23a6ba0ab90f4ff`), padding
  EOS divalidasi, simbol EOS di tengah string ditolak.
- **HPACK encoder.** Indexed untuk `:status`
  200/204/206/304/400/404/500, selebihnya literal without
  indexing (nama terindeks statis bila dikenal), string
  tanpa Huffman. Itu sah menurut RFC 7541 dan diterima
  klien nyata (curl/nghttp2, Node `http2`).
- **Multiplexing.** Banyak stream dalam satu koneksi;
  HEADERS/DATA stream berbeda boleh berselang-seling.
  Handler dipanggil saat stream mencapai END_STREAM,
  sekuensial per koneksi. Koneksi berbeda dilayani thread
  terpisah — handler wajib aman dipanggil serentak
  antar-koneksi.
- **Flow control.** Kirim: DATA respons dipotong menurut
  jendela koneksi + stream + `MAX_FRAME_SIZE` klien; sisa
  ditahan dan dilanjutkan saat WINDOW_UPDATE/SETTINGS
  membuka jendela. Terima: jendela 1 MiB dan
  WINDOW_UPDATE pengisian ulang dikirim untuk tiap DATA
  yang diterima.
- **Lain-lain.** Trailer HEADERS sesudah DATA diterima
  dan isinya diabaikan (tetap didekode agar keadaan HPACK
  sinkron). `Expect: 100-continue` dijawab HEADERS
  interim `:status 100`.
- **Galat.** GOAWAY untuk galat koneksi
  (`PROTOCOL_ERROR`, `FRAME_SIZE_ERROR`,
  `FLOW_CONTROL_ERROR`, `COMPRESSION_ERROR` untuk HPACK
  rusak), RST_STREAM untuk galat stream (pseudo-header
  wajib hilang/ganda, pseudo tak dikenal, header
  connection-specific, nama header huruf besar,
  content-length tidak cocok, stream tertutup, melebihi
  100 stream terbuka → `REFUSED_STREAM`). Pesan debug
  GOAWAY berbahasa Indonesia.

## Batas jujur

- **Hanya h2c prior-knowledge.** Tidak ada upgrade
  HTTP/1.1 (`Upgrade: h2c`) dan tidak ada HTTP/2 di atas
  TLS (ALPN `h2`). Browser hanya mau HTTP/2 lewat HTTPS,
  jadi untuk browser modul ini belum cukup: langkah
  berikutnya yang paling dekat adalah ALPN di jalur TLS
  `stdlib::server` (OpenSSL via dlopen; perlu callback
  pemilihan ALPN dari DZECK), lalu frame loop modul ini
  dipakai ulang di atas transport TLS itu.
- Tanpa server push (`ENABLE_PUSH 0` diumumkan), tanpa
  penjadwalan prioritas stream.
- Handler sekuensial per koneksi: handler lambat menunda
  stream lain di koneksi yang sama (head-of-line di
  tingkat aplikasi, bukan transport). Respons dibangun
  utuh di memori, tidak ada streaming respons.
- Body permintaan maksimum 16 MiB (lebih → 413), blok
  header maksimum 1 MiB, maks 512 field header, maks 100
  stream terbuka bersamaan per koneksi, koneksi idle
  ditutup sesudah 60 detik tanpa frame, thread per
  koneksi tanpa batas jumlah (backlog listen 128).
- String DZECK berakhir NUL: body biner ber-NUL terpotong
  di handler, sama seperti `stdlib::server`. Nilai header
  ber-NUL juga terpotong.
- `layani` memblokir selamanya bila berhasil start; hanya
  kembali `false` saat gagal setup. Konstanta socket
  adalah Linux, sama seperti server/ws.

## Tes

`sh scripts/http2-test.sh` — 26 pemeriksaan, semuanya
hijau saat ditulis:

- contoh terbangun lewat rantai DZECK tanpa cc dari bibit
  `bootstrap/`;
- **klien nyata**: curl `--http2-prior-knowledge`
  (nghttp2) — GET 200 `versi=2`, POST echo, header kustom
  (HPACK/Huffman nghttp2), 404, GET 200000 byte (flow
  control), POST 70000 byte, dua URL satu koneksi, HEAD;
- **klien mentah** `scripts/http2-klien-uji.py` menulis
  frame + HPACK sendiri untuk kasus yang tidak bisa
  dipaksa dari curl: preface/SETTINGS/ACK, PING ACK,
  pseudo-header + Huffman vektor RFC, tabel dinamis
  (indexed 62), POST DATA dua frame + WINDOW_UPDATE,
  dua stream multiplex berselang-seling, WINDOW_UPDATE
  klien, frame tak dikenal, `:path` hilang →
  RST_STREAM, HEADERS+CONTINUATION, GOAWAY klien,
  preface rusak → GOAWAY, frame pertama bukan SETTINGS →
  GOAWAY, HPACK rusak → GOAWAY COMPRESSION_ERROR;
- server tetap hidup sesudah semua frame rusak itu.

Di luar skrip, contoh yang sama juga diverifikasi manual
dengan klien `http2` bawaan Node (nghttp2) di VM ini:
`GET /halo` → 200 `application/json`.

## Penilaian HTTP/3 (belum dikerjakan)

HTTP/3 bukan "HTTP/2 ganti transport": ia berjalan di
atas QUIC (RFC 9000) + TLS 1.3 yang terintegrasi ke
handshake QUIC (RFC 9001), dengan kompresi header QPACK
(RFC 9204). Penilaian jujurnya untuk DZECK saat ini:

**Yang sudah ada dan bisa dipakai ulang**

- Socket UDP libc (pola `stdlib::dns`) untuk datagram.
- SHA-256 + HMAC (`stdlib::sha256`, `stdlib::auth`) —
  bahan HKDF untuk key schedule TLS 1.3/QUIC.
- Tabel Huffman HPACK modul ini dipakai QPACK apa adanya,
  dan model handler `fn(String) -> String` yang sama bisa
  dipertahankan.
- Byte mentah tanpa batas NUL (`stdlib::bytes`) untuk
  paket/frame biner.

**Yang belum ada dan wajib dibangun**

1. **Kripto TLS 1.3**: HKDF-Extract/Expand-Label, key
   schedule handshake, dan AEAD (AES-128-GCM atau
   ChaCha20-Poly1305) + header protection QUIC. Belum ada
   AES/ChaCha/Poly1305 di stdlib; ini pekerjaan kripto
   yang harus diuji terhadap vektor RFC 9001, bukan
   ditulis asal jalan. Alternatif jalan pintas: OpenSSL
   sistem via dlopen seperti TLS `stdlib::server` —
   tetapi API QUIC OpenSSL (3.5+) belum tentu ada di
   libssl VM target, jadi itu ketergantungan versi yang
   harus dibuktikan dulu, bukan diasumsikan.
2. **Transport QUIC**: varint, packet number spaces
   (Initial/Handshake/1-RTT), frame CRYPTO/STREAM/ACK,
   loss detection + congestion control, flow control dua
   tingkat, connection ID + migrasi, Retry/version
   negotiation, PMTU. Ini jauh lebih besar dari frame
   loop HTTP/2 di atas TCP yang andal.
3. **QPACK**: tabel dinamis dua arah dengan stream
   encoder/decoder terpisah dan blocked streams — lebih
   rumit dari HPACK yang sinkron per koneksi.
4. **Penemuan**: klien menemukan HTTP/3 lewat Alt-Svc /
   HTTPS DNS record; tanpa itu server QUIC tidak akan
   dipakai browser meski jalan.

**Urutan langkah yang masuk akal**

1. HTTP/2 di atas TLS (ALPN `h2`) memakai frame loop
   modul ini — membuka browser, usaha jauh lebih kecil.
2. AEAD + HKDF murni DZECK dengan tes vektor RFC
   (berguna juga di luar QUIC).
3. QUIC subset server: Initial/Handshake/1-RTT, satu
   stream, tanpa migrasi, diuji lawan klien HTTP/3
   nyata. Catatan VM ini: curl 8.5.0 di sini hanya
   berfitur HTTP2 (`curl --version`); opsi `--http3`
   ada di help tetapi libcurl-nya menjawab tidak
   mendukung, jadi lawan uji HTTP/3 harus dicari
   terpisah (mis. ngtcp2/nghttp3 atau browser).
4. QPACK + HTTP/3 di atasnya, handler yang sama.

Sampai langkah 1–3 terbukti dengan klien nyata, klaim
"mendukung HTTP/3" tidak boleh ditulis di mana pun.
