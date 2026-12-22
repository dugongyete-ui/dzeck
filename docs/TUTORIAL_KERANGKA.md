# Tutorial Kerangka DZECK — Situs Routing Berbasis Berkas

Kerangka DZECK adalah cara membuat situs/API seperti Next.js, tapi
100% bahasa DZECK: halaman adalah berkas `.dzeck` di folder `app/`,
nama berkas menjadi rute, dan hasil akhirnya **satu binary** yang
langsung bisa dijalankan di server (tanpa Node, tanpa runtime lain).

Contoh lengkap yang bisa langsung dicoba ada di `examples/situs/`
(toko kecil: SSR daftar produk dari SQLite, detail produk, API JSON,
form tambah, login + session). Tes otomatisnya:
`sh scripts/kerangka-test.sh`.

## Struktur folder

```
situsku/
  main.dzeck            titik masuk: http_serve + rute
  rute.dzeck            DIBANGKITKAN oleh `kerangka buat` (jangan disunting)
  app/
    index.dzeck         ->  GET  /
    tambah.dzeck        ->  GET/POST /tambah
    login.dzeck         ->  GET/POST /login
    profil.dzeck        ->  GET  /profil
    produk/
      [id].dzeck        ->  GET  /produk/[id]
    api/
      produk.dzeck      ->  GET/POST /api/produk
```

`main.dzeck` isinya pendek dan hampir selalu sama:

```dzeck
mod rute;

fn handler(request: String) -> String {
    return rute::tangani_request(request);
}

fn main() {
    let argumen: Vec<String> = args();
    let mut port: i64 = 18080;
    let port_env: Option<String> = env_var("PORT");
    if port_env.is_some() {
        port = parse_i64(port_env.unwrap_or("")).unwrap_or(18080);
    }
    if argumen.len() > 1 {
        port = parse_i64(argumen[1].clone()).unwrap_or(port);
    }
    println("Situs DZECK di http://127.0.0.1:" + to_string(port));
    http_serve(port, handler);
}
```

Catatan: `main.dzeck` sengaja tidak `use stdlib::...` — semua
stdlib dimuat sekali oleh `rute.dzeck` hasil bangkitan.

## Konvensi halaman

Setiap berkas halaman mendefinisikan satu handler:

```dzeck
// metode: GET
use stdlib::kerangka;

pub fn tangani(ctx: kerangka::Konteks) -> String {
    return kerangka::html(200, "<h1>Halo dari DZECK</h1>");
}
```

- Komentar `// metode: GET` atau `// metode: GET POST` menentukan
  metode HTTP yang dilayani halaman itu. Tanpa komentar, bawaannya
  `GET`. Satu halaman boleh melayani beberapa metode; bedakan di
  dalam handler lewat `ctx.method`.
- Baris `use stdlib::...;` di halaman akan dibuang generator,
  karena `rute.dzeck` sudah memuat `kerangka`, `json`, `db`, `web`,
  dan `http` sekali di atas. Jadi halaman bebas memakai
  `kerangka::`, `json::`, `db::`, `web::`, `http::` langsung.
- **Nama fungsi helper harus unik antarhalaman.** Semua halaman
  disalin ke satu berkas `rute.dzeck`, jadi dua halaman yang sama-
  sama punya `fn basis()` akan bentrok. Beri akhiran nama halaman,
  mis. `basis_index`, `basis_api`, `form_login`, `form_tambah`.
  Handler `tangani` sendiri diganti nama unik oleh generator
  (`halaman_0`, `halaman_1`, ...), jadi itu tidak bentrok.

`ctx` (`kerangka::Konteks`) berisi `method`, `path`, `query`,
`body`, serta daftar parameter rute dan header. Pembantu bacanya:

```dzeck
kerangka::param(&ctx, "id")       // parameter rute [id]
kerangka::query(&ctx, "halaman")  // ?halaman=2
kerangka::form(&ctx, "nama")      // body form nama=...
kerangka::cookie(&ctx, "sesi")    // cookie sesi=...
kerangka::header(&ctx, "host")    // header request
```

Pembantu respons (semuanya mengembalikan respons HTTP lengkap):

```dzeck
kerangka::html(200, "<h1>Halo</h1>")
kerangka::json(200, "{\"status\":\"ok\"}")
kerangka::teks(200, "halo")
kerangka::alih("/profil")          // 302 + Location
kerangka::galat500("ada masalah")  // halaman 500
kerangka::escape_html(teks)        // escape < > & " '
```

## Routing: `[id]` dan `[...sisa]`

Nama berkas/folder menentukan pola rute:

| Berkas | Rute | Arti |
|---|---|---|
| `app/index.dzeck` | `/` | `index` = folder itu sendiri |
| `app/tentang.dzeck` | `/tentang` | nama berkas = segmen |
| `app/produk/index.dzeck` | `/produk` | index di subfolder |
| `app/produk/[id].dzeck` | `/produk/[id]` | `[id]` menangkap satu segmen |
| `app/api/[...sisa].dzeck` | `/api/[...sisa]` | catch-all: menangkap sisa path |

Parameter dibaca dengan `kerangka::param(&ctx, "id")`; untuk
catch-all, `kerangka::param(&ctx, "sisa")` berisi sisa path
(mis. `a/b/c`).

Urutan pendaftaran rute diatur generator: **statis sebelum
`[param]` sebelum `[...catch-all]`**. Jadi bila ada
`app/produk/baru.dzeck` dan `app/produk/[id].dzeck`, request
`/produk/baru` masuk halaman `baru`, bukan tertangkap `[id]`.
Path yang cocok tapi metodenya tidak → 405; tidak ada rute cocok
→ 404.

## Template SSR

`kerangka::render(template, &data)` merender HTML di server:

```dzeck
let mut data: kerangka::Data = kerangka::data_baru();
data.isi("judul", "Toko DZECK");
data.daftar("produk", item);   // item: Vec<String>
let html: String = kerangka::render(
    "<h1>{{judul}}</h1><ul>{{#produk}}<li>{{{.}}}</li>{{/produk}}</ul>",
    &data);
return kerangka::html(200, html);
```

- `{{nama}}` — nilai tunggal, **ter-escape** HTML (aman untuk
  teks dari pengguna/database).
- `{{{nama}}}` — nilai mentah tanpa escape (hanya untuk HTML yang
  sudah kamu pastikan aman).
- `{{#daftar}}...{{.}}...{{/daftar}}` — perulangan daftar string;
  `{{.}}` item ter-escape, `{{{.}}}` item mentah, `{{@indeks}}`
  nomor urut mulai 0.
- Kunci/daftar yang tidak dikenal menghasilkan string kosong.

Di contoh situs, item daftar produk adalah potongan HTML tautan
yang nama produknya sudah di-`escape_html` manual, lalu disisipkan
mentah dengan `{{{.}}}`.

## Middleware

Middleware adalah fungsi `fn(kerangka::Konteks) -> String` yang
berjalan sesudah rute dicari (parameter rute sudah terisi) tetapi
sebelum handler, termasuk untuk 404/405. Mengembalikan `""`
berarti lanjut ke handler; mengembalikan respons HTTP lengkap
(mis. dari `kerangka::html(...)`) memotong rantai — cocok untuk
auth sederhana.

`rute.dzeck` hasil bangkitan memasang middleware log bawaan:

```dzeck
app.pakai_log();   // mencetak "[kerangka] GET /produk/1" per request
```

Kenapa bukan `app.pakai(kerangka::middleware_log)`? Fungsi modul
sebagai nilai belum didukung compiler DZECK (galat E0208,
terverifikasi). Bila menulis aplikasi manual (tanpa generator),
pilih salah satu: `app.pakai_log()`, impor namanya
(`use stdlib::kerangka::middleware_log;` lalu
`app.pakai(middleware_log);`), atau bungkus dengan fn lokal.
Middleware buatan sendiri yang didefinisikan sebagai fn lokal juga
dipasang dengan `app.pakai(nama_fn_lokal)`.

## API JSON

Halaman API adalah halaman biasa yang mengembalikan JSON, mis.
`app/api/produk.dzeck` dengan `// metode: GET POST`:

```dzeck
pub fn tangani(ctx: kerangka::Konteks) -> String {
    if ctx.method == "POST" {
        if !json::valid(&ctx.body) {
            return kerangka::json(400,
                "{\"error\":\"body bukan JSON yang sah\"}");
        }
        let data: json::Json = json::parse(&ctx.body);
        let nama: String = json::sebagai_teks(json::field(&data, "nama"));
        let harga: i64 = json::sebagai_bulat(json::field(&data, "harga"));
        // ... simpan ke db, balas 201 ...
    }
    // GET: daftar produk sebagai JSON
}
```

Lihat `examples/situs/app/api/produk.dzeck` untuk versi lengkapnya
(SQLite lewat `db::pilih`/`db::sisip`, JSON lewat `json::`).

## SSE / streaming satu port (`pub fn aliran`)

Route yang mengalirkan event (SSE, chat streaming, progres)
mendefinisikan handler aliran, menggantikan atau menemani
`tangani` di berkas yang sama — tanpa `main.dzeck` kustom,
entry hasil generate melayani rute biasa + SSE di satu port:

```dzeck
// app/api/aliran/route.dzeck -> GET/POST /api/aliran
// metode: GET POST
use stdlib::kerangka;
use stdlib::server;

pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "mulai", "{}", 1);
    sleep_ms(200);
    server::aliran_sse(h, "potongan",
        "{\"teks\":\"halo\"}", 2);
    server::aliran_sse(h, "selesai", "{}", 3);
    server::aliran_selesai(h);
    return true;
}
```

`ctx` sama seperti `tangani` (param/query/header/body),
`// metode:` menentukan metode, middleware + CSRF yang sama
berlaku. Kembali `false` tanpa `aliran_mulai` meneruskan ke
`tangani` rute yang sama (atau 404/405/403); `true` wajib
sudah memulai aliran. Begitu ada rute aliran, servernya
`server::layani_aliran` yang konkuren — handler wajib
aman-thread (hati-hati state bersama/`sqlite_exec` global).
Rincian + batas: `docs/PREVIEW.md` bagian 3.

## Basis data

Tiap halaman yang butuh database membuka sendiri dan menjalankan
migrasi + seed yang **idempoten** (aman dipanggil tiap request):

```dzeck
fn basis_index() -> db::Db {
    let mut path: String = "produk.db";
    let dari_env: Option<String> = env_var("DZECK_DB");
    if dari_env.is_some() {
        let isi: String = dari_env.unwrap_or("");
        if isi != "" {
            path = isi;
        }
    }
    let b: db::Db = db::buka(path);
    db::migrasi(&b, [
        "CREATE TABLE IF NOT EXISTS produk ("
        + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
        + "nama TEXT NOT NULL, harga INTEGER NOT NULL);"
    ]);
    if db::nilai_tunggal(&b, "SELECT COUNT(*) FROM produk;") == "0" {
        db::sisip(&b, "produk", ["nama", "harga"], ["Kopi Tubruk", "15000"]);
    }
    return b;
}
```

Path database dari env `DZECK_DB`, bawaan `produk.db` di direktori
kerja. Duplikasi kecil fungsi `basis_<halaman>` per halaman memang
disengaja: helper bersama antarhalaman tidak bisa, karena halaman
disalin ke satu `rute.dzeck`.

## Session (login)

Session memakai `stdlib::web` (disimpan di memori proses):

```dzeck
// app/login.dzeck, POST:
let token: String = web::sesi_buat(nama);
return web::respon(302, "text/html; charset=utf-8",
    "<p>Sudah masuk.</p>",
    ["Location: /profil", "Set-Cookie: " + web::cookie_sesi(token)]);

// app/profil.dzeck, GET:
let nama: String = web::sesi_nama(kerangka::cookie(&ctx, "sesi"));
if nama == "" {
    return kerangka::alih("/login");
}
```

Untuk produksi, pakai session persisten SQLite
(`stdlib::session`, bertahan restart + kedaluwarsa) dan
server concurrent/keep-alive/rate-limit/CORS/gzip/TLS
(`stdlib::server`) — handler-nya sama, tinggal ganti
`http_serve(port, handler)` di `main.dzeck` dengan
`server::layani(port, handler)` atau `layani_tls(...)`.
Contoh utuh: `examples/server_produksi.dzeck`, tesnya
`sh scripts/backend-produksi-test.sh`.

## Perintah: buat / bangun / dev

Alat CLI-nya ditulis dalam DZECK (`tools/kerangka.dzeck`) dan
dibangun dari bibit bootstrap lewat rantai DZECK (tanpa cc):

```sh
DZECKC_DZECK=$PWD/bootstrap/dzeckc-dzeck \
ASM_DZECK=$PWD/bootstrap/asm-dzeck \
LINK_DZECK=$PWD/bootstrap/link-dzeck \
  sh scripts/rantai-dzeck.sh tools/kerangka.dzeck ./kerangka
```

Tiga mode:

```sh
./kerangka buat   examples/situs
# Pindai app/**/*.dzeck, bangkitkan examples/situs/rute.dzeck,
# cetak daftar rute. Jalankan ulang tiap menambah/menghapus halaman.

./kerangka bangun examples/situs ./situs
# buat + rantai DZECK: main.dzeck (+ rute.dzeck) menjadi SATU binary.

./kerangka dev    examples/situs 18080
# bangun, jalankan server, pantau app/** + main.dzeck.
# Mencetak "Preview: http://localhost:18080" — buka di browser.
# Berkas berubah -> bangun ulang -> bunuh server lama ->
# jalankan server baru (hot reload) -> Preview tercetak lagi
# dan browser me-reload sendiri lewat EventSource
# /__dzeck_reload (skrip disisipkan hanya di mode dev).
# Ctrl-C berhenti. Rincian: docs/PREVIEW.md.
```

Rantai compiler untuk `bangun`/`dev` diambil dari env
`DZECKC_DZECK`, `ASM_DZECK`, `LINK_DZECK`, `DZECK_STDLIB`;
bawaannya `bootstrap/dzeckc-dzeck`, `bootstrap/asm-dzeck`,
`bootstrap/link-dzeck`, dan `stdlib/`, relatif direktori kerja
saat ini — jadi jalankan dari akar repo DZECK, atau set env-nya.

Dari akar repo, bawaan itu langsung jalan tanpa env apa pun
(terverifikasi: bibit bootstrap mengompilasi contoh situs menjadi
satu binary 210.648 byte). Env hanya perlu bila menjalankan dari
direktori lain atau ingin memakai compiler hasil bangun sendiri,
mis. compiler generasi-1 dari `selfhost/dzeckc.dzeck` seperti yang
dipakai `scripts/kerangka-test.sh` (pola sama dengan
`backend-test.sh`: bibit membangun compiler dari sumber, lalu
compiler itu yang mengompilasi situs — membuktikan rantai murni
DZECK dari sumber, bukan hanya dari bibit).

## Deploy satu binary

Hasil `kerangka bangun` adalah satu berkas executable Linux x86-64.
Deploy = salin berkas itu ke server, jalankan:

```sh
scp ./situs server:/opt/situs/situs
ssh server 'cd /opt/situs && PORT=18080 DZECK_DB=/opt/situs/produk.db ./situs'
```

Tidak ada `node_modules`, tidak ada runtime bahasa lain; yang
dibutuhkan hanya libc dan libsqlite3 di sistem tujuan (dipakai
`stdlib::db`). Database SQLite dibuat + di-seed otomatis saat
request pertama. Di belakang reverse proxy (nginx/Caddy) tinggal
arahkan ke port-nya dan HTTPS diterminasi di proxy, atau layani
HTTPS langsung dengan `server::layani_tls` (libssl sistem).

## Batas jujur

- **Helper antarhalaman harus unik namanya** (semua halaman disalin
  ke satu `rute.dzeck`); tidak ada modul bersama antarhalaman dan
  tidak ada layout/komponen bersama selain duplikasi template.
- **Fungsi modul sebagai nilai belum didukung compiler** (E0208):
  `app.pakai(kerangka::middleware_log)` tidak bisa; pakai
  `app.pakai_log()` atau impor namanya. Karena alasan yang sama
  generator menamai pintu masuk `rute::tangani_request`, bukan
  `rute::tangani` (fn lokal bernama `tangani` membuat compiler
  me-rename metode `app.tangani` menjadi `rute__tangani`, E0201).
- **Session bawaan situs di memori proses** (`stdlib::web`):
  hilang saat server restart, tanpa kedaluwarsa/rotasi.
  Pengganti produksinya `stdlib::session` (SQLite persisten +
  kedaluwarsa); halaman situs contoh belum dimigrasikan.
- **String DZECK berakhir NUL**: body biner ber-NUL terpotong;
  body chunked tidak didekode. Cocok untuk HTML/JSON/form teks.
- **Template sederhana**: variabel, daftar string satu tingkat
  nama (boleh bersarang), `{{.}}`/`{{@indeks}}`; tidak ada
  kondisi, filter, atau akses field objek.
- **Dev hot reload** memantau mtime+ukuran `app/**/*.dzeck` dan
  `main.dzeck` tiap 500 ms (bukan inotify). Reload browser
  lewat endpoint SSE `/__dzeck_reload` satu event versi +
  `retry: 500` (EventSource reconnect; versi berubah sesudah
  bangun ulang -> `location.reload()`), hanya aktif env
  `DZECK_DEV=1` yang diset alat dev; produksi tanpa sisipan
  dan endpoint itu 404. Halaman tanpa `</body>`/bukan HTML
  tidak disisipi skrip. Ctrl-C dan
  SIGINT/SIGTERM ke alat ikut membunuh server anak; SIGKILL ke
  alat tidak bisa ditangkap siapa pun — pid server ditulis ke
  `<dir_situs>/.kerangka-dev.pid` untuk dibunuh manual. Bangun
  ulang yang gagal tidak mematikan server lama.
- **Situs contoh satu proses HTTP polos** (`http_serve`);
  server produksi `stdlib::server` sudah concurrent +
  keep-alive + TLS/rate-limit/CORS/gzip, tetapi belum ada
  HTTP/2 atau berkas statis otomatis dari folder `public/`
  (pakai `web::sajikan_statis` manual bila perlu).
