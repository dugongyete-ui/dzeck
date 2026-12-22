# Web API DZECK: streaming port-sama, GraphQL, OpenAPI, Redis, PostgreSQL, MySQL

## Streaming SSE/chunked satu port (server + klien)

Desain terpilih: handler aliran (opsi b) di
`stdlib::server`, additive di atas handler lama
`fn(String) -> String` yang tetap jalan tanpa edit:

```dzeck
use stdlib::server;
use stdlib::http;

fn aliran(request: String, h: i64) -> bool {
    if !request.contains("/api/aliran") {
        return false; // handler lama menjawab
    }
    server::aliran_mulai(h, 200, "text/event-stream");
    server::aliran_sse(h, "mulai", "{}", 1);
    // Forwarding API eksternal chunked, potongan demi
    // potongan begitu tiba (closure menangkap handle):
    let cb: fn(String) -> i64 = |potongan: String| -> i64 {
        if server::aliran_kirim(h, potongan) { return 0; }
        return 1;
    };
    http::http_permintaan_aliran(url_ai, "POST", body,
        "application/json", "", cb);
    server::aliran_selesai(h);
    return true;
}
// server::layani_aliran(port, handler, aliran);
// varian: layani_aliran_konfig / layani_tls_aliran /
// layani_tls_aliran_konfig
```

`aliran_mulai(handle, status, tipe)` mengirim kepala
`Transfer-Encoding: chunked` (+ CORS bila dikonfigurasi);
`aliran_kirim`/`aliran_sse(handle, nama, data, id)` satu
chunk per panggilan, flush langsung; `aliran_selesai`
chunk penutup (otomatis bila handler kembali). Respons
sekali-kirim handler lama tetap `Content-Length` otomatis.
Rate limit/keep-alive/TLS `layani_konfig` berlaku juga ke
aliran; gzip tidak diterapkan ke aliran.

Klien `stdlib::http`: respons chunked didekode transparan
(`http_get`/`https_get`/`body_dari_respons`,
`dekode_chunked` langsung) dan
`http_permintaan_aliran(url, method, body, content_type,
header_tambahan, callback) -> status` mengalirkan body
(chunked/Content-Length/tutup-koneksi, http + https
terverifikasi + proxy env) ke callback per potongan;
`http_permintaan_aliran_tanpa_verifikasi` untuk
self-signed lokal. Contoh: `examples/chatgpt.dzeck`
`POST /api/chat/aliran` + env `DZECK_AI_URL`; tes
`scripts/streaming-test.sh`. Panduan dev:
[PREVIEW.md](PREVIEW.md).

Batch Web API menambah lima modul stdlib murni DZECK:

| Modul | Isi |
| --- | --- |
| `stdlib/graphql.dzeck` | GraphQL subset: query/mutation dengan resolver peta |
| `stdlib/openapi.dzeck` | Generator dokumen OpenAPI 3.0.3 (JSON) dari daftar rute |
| `stdlib/redis.dzeck` | Klien Redis RESP2 di atas socket TCP |
| `stdlib/postgres.dzeck` | Klien PostgreSQL protokol frontend/backend v3 |
| `stdlib/mysql.dzeck` | Klien MySQL/MariaDB protokol klasik |

Tidak ada library klien `libpq`, `libmysqlclient`, atau
`hiredis` di mesin pengembangan, jadi ketiga klien
menulis protokol kabelnya sendiri dalam DZECK di atas
socket libc (pola yang sama dengan `stdlib/email.dzeck`).
Semua pesan galat berbahasa Indonesia; kunci JSON
GraphQL/OpenAPI dan pesan galat dari server tetap baku.

Contoh utuh ada di `examples/webapi.dzeck`, tesnya di
`scripts/webapi-test.sh`.

## GraphQL subset

Resolver adalah fungsi biasa `fn(json::Json) ->
json::Json` yang didaftarkan per nama bidang akar;
argumen bidang diberikan sebagai satu objek JSON.

```dzeck
use stdlib::graphql;
use stdlib::json;

fn sapa(argumen: json::Json) -> json::Json {
    return json::dari_teks("halo "
        + graphql::arg_teks(&argumen, "nama", "dunia"));
}

fn pengguna(argumen: json::Json) -> json::Json {
    let mut u: json::Json = json::objek_kosong();
    u = json::tambah_field(u, "id", json::dari_bulat(
        graphql::arg_bulat(&argumen, "id", 1)));
    u = json::tambah_field(u, "nama",
        json::dari_teks("Ani"));
    return u;
}

fn main() {
    let mut skema: graphql::Skema = graphql::baru();
    skema.daftar_query("sapa", sapa);
    skema.daftar_query("pengguna", pengguna);
    println(skema.eksekusi_sederhana(
        "{ sapa(nama: \"DZECK\") pengguna(id: 7) { id nama } }"));
    // {"data":{"sapa":"halo DZECK",
    //  "pengguna":{"id":7,"nama":"Ani"}}}
}
```

Pembantu argumen: `ada_arg`, `arg_teks`, `arg_bulat`,
`arg_angka`, `arg_bool` (semua menerima `&argumen`, nama,
dan nilai bawaan).

Yang didukung:

- Query dan mutation, bernama atau tanpa nama, bentuk
  singkat `{ ... }`, pemilihan operasi lewat
  `operationName`.
- Variabel `$nama` dengan definisi, nilai bawaan, dan
  tanda wajib `!`.
- Argumen integer, float, string, block string
  `"""..."""`, boolean, null, enum (diberikan ke resolver
  sebagai teks), list, input object, dan variabel
  bersarang.
- Alias, bidang bersarang, array objek, penggabungan
  bidang beralias sama (termasuk lewat fragmen).
- Fragmen bernama dan fragmen inline `... on Tipe`
  (kondisi tipe diabaikan; tidak ada skema tipe).
- Direktif `@skip(if:)` dan `@include(if:)`.
- `__typename`: `"Query"`/`"Mutation"` di akar, `"Objek"`
  untuk objek bersarang.
- Galat mengikuti GraphQL-over-HTTP: galat sintaks/
  permintaan menghasilkan `{"errors":[...]}` ber-`locations`
  dengan status 400; galat bidang menjadikan bidang itu
  `null`, bidang lain tetap berjalan, respons berisi
  `data` + `errors` ber-`path` dengan status 200.

Badan HTTP ditangani langsung:

```dzeck
let hasil: graphql::Hasil = skema.tangani_body(body);
// hasil.status (200/400), hasil.json
let respons: String = skema.respons_http(body);
// respons HTTP/1.1 lengkap siap kirim
```

Batas jujur:

- Tanpa SDL: definisi `type`, `schema`, `scalar`,
  `enum`, `input`, `interface`, `union`, `extend`, dan
  `directive` ditolak dengan galat jelas.
- Tidak ada validasi tipe argumen/variabel terhadap
  skema (resolver menerima apa yang dikirim klien).
- Tidak ada introspeksi `__schema`/`__type`, hanya
  `__typename`.
- Subscription tidak didukung.
- Resolver adalah `fn` biasa, bukan closure penangkap
  konteks per permintaan; panic resolver tidak tertangkap.
- Kunci bersarang yang tidak ada pada objek hasil
  resolver menjadi galat + `null`; objek tanpa
  sub-pilihan dan skalar dengan sub-pilihan juga galat.
- Kedalaman sub-pilihan/sebaran fragmen dibatasi 64;
  fragmen melingkar ditolak.

## OpenAPI dari rute

```dzeck
use stdlib::openapi;

fn main() {
    let mut dok: openapi::Dokumen =
        openapi::baru("API Toko DZECK", "1.0.0");
    dok.tambah_server("https://api.contoh.id", "Produksi");
    dok.tambah_skema("Produk",
        "{\"type\":\"object\",\"properties\":"
        + "{\"id\":{\"type\":\"integer\"},"
        + "\"nama\":{\"type\":\"string\"}}}");
    let mut rute: openapi::Rute = openapi::rute_baru(
        "GET", "/produk/[id]", "Ambil satu produk");
    rute.tag("produk");
    rute.parameter_path("id", "integer", "ID produk");
    rute.respons_skema(200, "Produk ditemukan", "Produk");
    rute.respons(404, "Produk tidak ditemukan");
    dok.tambah(rute);
    let hasil: openapi::Hasil = dok.hasilkan();
    if hasil.galat != "" {
        println("galat: " + hasil.galat);
    } else {
        println(hasil.json);
    }
}
```

- Keluaran OpenAPI **3.0.3** sebagai JSON.
- Pola rute kerangka diubah: `/produk/[id]` menjadi
  `/produk/{id}`, `/arsip/[...sisa]` menjadi
  `/arsip/{sisa}`; bentuk `{id}` dan `:id` juga diterima.
- Parameter path dibuatkan otomatis (tipe `string`,
  wajib) kecuali sudah didaftarkan lewat
  `parameter_path()`.
- Metode `Rute`: `tag`, `keterangan_panjang`,
  `id_operasi`, `parameter_path/query/header/cookie`,
  `body_json`, `body`, `respons`, `respons_skema`,
  `respons_tipe`, `keamanan("bearer" | "apiKey")`.
- Skema boleh nama komponen terdaftar (menjadi `$ref`
  `#/components/schemas/<nama>`) atau JSON Schema mentah
  (divalidasi sebagai JSON objek).
- `keamanan("bearer")` membuat skema `bearerAuth` (HTTP
  bearer JWT); `keamanan("apiKey")` membuat `apiKeyAuth`
  (header `X-API-Key`).
- `operationId` dibuat otomatis dari method + path dan
  dideduplikasi (`_2`, `_3`, ...).
- Validasi struktural: judul/versi wajib, method dikenal,
  pola diawali `/`, tidak ada duplikat method+path, tiap
  rute minimal satu respons, lokasi/tipe parameter
  dikenal, parameter path harus ada di pola, contoh
  parameter harus JSON sah, kode respons 100-599, skema
  harus nama komponen atau JSON Schema objek sah, jenis
  keamanan hanya `bearer`/`apiKey`. Semua galat
  dikumpulkan sekaligus di `hasil.galat`.

Batas jujur:

- Keluaran JSON saja, tidak ada YAML.
- Rute tidak dibaca otomatis dari `kerangka::Aplikasi`
  (field rutenya privat); daftarkan pola yang sama ke
  `openapi::Dokumen`, idealnya dari satu daftar rute
  bersama di program.
- JSON Schema tidak divalidasi terhadap metaschema.
- Callback, webhook, link, dan encoding multipart
  per-field tidak dihasilkan; badan permintaan hanya satu
  content type dan satu skema.

## Redis (RESP2)

```dzeck
use stdlib::redis;

fn main() {
    let mut klien: redis::Klien = redis::sambung(
        redis::konfig_dari_env());
    if klien.galat != "" {
        println(klien.galat);
        return;
    }
    println(klien.set("kunci", "nilai"));
    println(klien.get("kunci").nilai);
    klien.tutup();
}
```

- Konfigurasi: `konfig_bawaan()`, `konfig_dari_env()`
  (`REDIS_URL` atau `DZECK_REDIS_HOST/PORT/PENGGUNA/
  KATA_SANDI/DB`), `urai_url()` untuk
  `redis://[pengguna[:sandi]@]host[:port][/db]` dengan
  percent-decode.
- `sambung()` menjalankan AUTH (bila kata sandi terisi)
  dan SELECT (bila `basis_data >= 0`); kegagalan ada di
  `klien.galat`.
- Perintah umum: `perintah(Vec<String>)`,
  `perintah_bytes(Vec<bytes::Bytes>)` (biner ber-NUL
  utuh), `pipeline(Vec<redis::Perintah>)`,
  `baca_balasan()` untuk balasan tak diminta (mis.
  pub/sub manual pada koneksi terpisah).
- Pembantu: `ping`, `set`, `set_ex`, `get`, `del`,
  `exists`, `incr`, `expire`, `ttl`, `hset`, `hget`,
  `hgetall`, `lpush`, `rpush`, `lrange`, `sadd`,
  `smembers`, `select`.
- Hasil `Balasan { jenis, teks, bulat, data, item,
  galat }`: `jenis` adalah `status`, `galat`, `bulat`,
  `bulk`, `array`, atau `null`; `data` menyimpan byte
  bulk utuh termasuk NUL; galat server `-ERR` menjadi
  `jenis == "galat"` dengan pesan di `teks`, sedangkan
  `galat` hanya untuk kegagalan transport/protokol.
  Pembantu mengembalikan `HasilTeks { ada, nilai, galat }`,
  `HasilBulat { nilai, galat }`, atau
  `HasilDaftar { item, ada, galat }`.

Batas jujur:

- RESP2 saja; tidak ada HELLO 3/RESP3.
- TCP polos tanpa TLS (`rediss://` ditolak jelas).
- IPv4 lewat `gethostbyname`; satu `Klien` satu koneksi
  dan tidak aman dipakai serentak antar-thread.
- Pub/sub tidak dibungkus khusus; MULTI/EXEC lewat
  `perintah()` biasa.
- Timeout per operasi socket (bawaan 30 detik); bulk
  string dibatasi 512 MiB; kedalaman array dibatasi 128.
  Buffer sisa balasan disimpan agar pipeline dan balasan
  parsial tidak kehilangan byte.

## PostgreSQL

```dzeck
use stdlib::postgres;

fn main() {
    let mut klien: postgres::Klien = postgres::sambung(
        postgres::konfig_dari_env());
    if klien.galat != "" {
        println(klien.galat);
        return;
    }
    let mut param: Vec<String> = Vec::new();
    param.push("7");
    let hasil: postgres::Hasil = klien.kueri_param(
        "SELECT id, nama FROM pengguna WHERE id = $1",
        param);
    println(hasil.nilai(0, 1));
    klien.tutup();
}
```

- Konfigurasi: `konfig_bawaan()`, `konfig_dari_env()`
  (`DATABASE_URL` bila `postgres://`/`postgresql://`,
  atau `PGHOST/PGPORT/PGUSER/PGPASSWORD/PGDATABASE`),
  `urai_url()` dengan query `sslmode` dan
  `application_name`.
- Autentikasi: trust, cleartext, MD5 (MD5 murni DZECK),
  dan SASL SCRAM-SHA-256 (PBKDF2 dari `auth`, HMAC-SHA256
  byte di modul, nonce `getrandom`, tanda tangan server
  diverifikasi).
- Kueri: `kueri()` (simple query protocol),
  `kueri_param()` (extended protocol
  Parse/Bind/Describe/Execute/Sync, parameter `$1..$n`
  format teks), `kueri_param_null()` untuk parameter
  NULL.
- `Hasil` menyimpan `kolom`, `tipe_kolom` (OID
  PostgreSQL), `baris` rata + `ada` rata (membedakan
  NULL) + `lebar_baris`, `tag` CommandComplete,
  `galat`, dan `sqlstate`. Akses sel lewat
  `nilai(baris, kolom)`, `ada_nilai(baris, kolom)`,
  `jumlah_baris()`. Galat server dibaca sampai
  `ReadyForQuery` sehingga koneksi bisa dipakai lagi.
- `parameter(nama)` membaca ParameterStatus
  (`server_version`, `client_encoding`, ...);
  `postgres::batalkan(konfig, pid_backend, kunci_backend)`
  mengirim CancelRequest; `kutip()`/`kutip_ident()` untuk
  literal/identifier manual.

Batas jujur:

- TCP polos tanpa TLS (`sslmode=require`, `verify-ca`,
  `verify-full` ditolak jelas; `disable`/`prefer`/`allow`
  berjalan polos).
- IPv4 lewat `gethostbyname`; satu koneksi tidak aman
  serentak antar-thread.
- SCRAM channel binding (`SCRAM-SHA-256-PLUS`), GSSAPI,
  SSPI, dan sertifikat klien tidak didukung.
- Hasil format teks saja, bukan format biner per tipe.
- Banyak statement dalam satu `kueri()` digabung
  barisnya; kolom/tag dari statement terakhir yang
  relevan.
- COPY tidak didukung; LISTEN/NOTIFY tidak dibungkus
  (notice asinkron hanya disimpan terakhir); prepared
  statement bernama tidak dibungkus (`kueri_param`
  memakai statement tanpa nama).
- PBKDF2 SCRAM memakai SHA-256 DZECK murni sehingga
  iterasi server bawaan 4096 terasa kisaran detik.
- Pesan server dibatasi 256 MiB; timeout per operasi
  socket bawaan 30 detik.

## MySQL / MariaDB

```dzeck
use stdlib::mysql;

fn main() {
    let mut klien: mysql::Klien = mysql::sambung(
        mysql::konfig_dari_env());
    if klien.galat != "" {
        println(klien.galat);
        return;
    }
    let mut param: Vec<String> = Vec::new();
    param.push("7");
    let hasil: mysql::Hasil = klien.kueri_param(
        "SELECT id, nama FROM pengguna WHERE id = ?",
        param);
    println(hasil.nilai(0, 1));
    klien.tutup();
}
```

- Konfigurasi: `konfig_bawaan()`, `konfig_dari_env()`
  (`DATABASE_URL` bila `mysql://`, atau
  `DZECK_MYSQL_HOST/PORT/PENGGUNA/KATA_SANDI/BASIS_DATA`),
  `urai_url()`.
- Autentikasi: `mysql_native_password` (SHA1 murni
  DZECK), `caching_sha2_password` jalur cepat, dan auth
  switch request. Jalur penuh `caching_sha2_password`
  (cache server dingin) secara bawaan ditolak dengan
  galat jelas karena membutuhkan RSA/TLS; hanya bila
  `konfig.izinkan_sandi_polos = true` kata sandi polos
  dikirim pada koneksi polos, untuk server lokal
  pengembangan saja.
- Protokol: HandshakeV10, capability flags dipotong
  dengan capability server, charset utf8mb4, paket logis
  dengan penggabungan potongan `0xffffff`, `COM_QUERY`
  (resultset teks), `COM_PING`, `COM_INIT_DB`,
  `COM_QUIT`.
- `Hasil` rata seperti PostgreSQL (`kolom`, `tipe_kolom`
  kode tipe MySQL, `baris`, `ada`, `lebar_baris`) plus
  `terpengaruh`, `id_sisip_terakhir`, `galat`,
  `kode_galat`, dan `sqlstate` dari paket OK/ERR.

Batas jujur:

- TCP polos tanpa TLS (`mysqls://` ditolak jelas).
- IPv4 lewat `gethostbyname`; satu koneksi tidak aman
  serentak antar-thread.
- Plugin `sha256_password`, `ed25519`, PAM, dan plugin
  lain tidak didukung.
- Tanpa prepared statement biner server:
  `kueri_param()` mengganti `?` di sisi klien dengan
  literal terkutip-terescape (bukan `COM_STMT_PREPARE`),
  dan `?` di dalam string/komentar SQL tidak dikenali
  khusus.
- Satu resultset per kueri; multi-result/CALL banyak
  output tidak ditangani.
- `LOAD DATA LOCAL INFILE` tidak didukung; tanpa
  kompresi protokol.
- Paket dibatasi 256 MiB; timeout per operasi socket
  bawaan 30 detik.

## Contoh dan tes

```sh
# Demo GraphQL + OpenAPI tanpa server
./webapi

# Mode klien contoh
./webapi redis 127.0.0.1 6379 [kata_sandi] [db]
./webapi postgres 127.0.0.1 5432 pengguna sandi db
./webapi mysql 127.0.0.1 3306 pengguna sandi db [polos]

# Seluruh tes batch ini
sh scripts/webapi-test.sh
```

`scripts/webapi-test.sh` membangun compiler generasi-1
dari bibit bootstrap, membangun contoh dan probe unit,
memvalidasi JSON GraphQL/OpenAPI, lalu menjalankan
ketiga klien melawan mock server protokol lokal
`scripts/mock-webapi.py`:

```sh
python3 scripts/mock-webapi.py redis --port-file F [--sandi S]
python3 scripts/mock-webapi.py postgres --port-file F \
  [--auth trust|cleartext|md5|scram] [--pengguna U] [--sandi S]
python3 scripts/mock-webapi.py mysql --port-file F \
  [--plugin native|caching|switch] [--sandi S] [--cache-dingin]
```

Mock itu memverifikasi token autentikasi sungguhan
(termasuk bukti SCRAM-SHA-256) dan membalas sesuai
protokol kabel, tetapi datanya di memori dan SQL-nya
dikenali dari kata kunci. Jadi tes membuktikan klien
berbicara protokol yang benar melawan mock lokal,
**belum** membuktikan melawan server Redis/PostgreSQL/
MySQL asli; itu masih harus diuji di mesin yang punya
servernya.
