# Preview website, SSE, state global, dan teks

Panduan dev experience seperti Next.js: struktur proyek
`app/` terpecah (bawaan `dzeck new website`), `dzeck dev`
dengan hot reload browser otomatis + overlay galat,
streaming SSE/chunked di port yang sama, state global
aman-thread, dan fungsi teks padanan
`replace`/`index_of`/`substring`. Tes:
`sh scripts/dev-ux-test.sh`, `sh scripts/doctor-test.sh`,
`sh scripts/streaming-test.sh`, `sh scripts/preview-test.sh`.

## 1. Struktur proyek: `app/` terpecah (bawaan)

`dzeck new situs-saya` membuat proyek seperti Next.js:

```
situs-saya/
  dzeck.toml               konfigurasi proyek
  app/
    layout.dzeck           pembungkus semua halaman:
                           pub fn layout(judul, isi)
    page.dzeck             GET /
    tentang/page.dzeck     GET /tentang
    api/route.dzeck        GET /api
    api/halo/route.dzeck   GET /api/halo
    kirim/route.dzeck      POST /kirim (// metode: POST)
```

Konvensi routing berkas (generator `kerangka buat`):
`page.dzeck` = halaman folder itu, `route.dzeck` = handler
API folder itu, `layout.dzeck` (hanya `app/layout.dzeck`)
membungkus halaman yang memanggil `layout("Judul", isi)`,
`[id]/page.dzeck` menangkap segmen, `[...sisa]` catch-all.
Konvensi lama `app/index.dzeck`, `app/tentang.dzeck`,
`app/api/produk.dzeck` tetap sah. Opsi `dzeck.toml`:
`[web] csrf = true` / `header_keamanan = true` menyalakan
CSRF + header keamanan di rute hasil bangkitan. Berkas
`rute.dzeck` + `entry.dzeck` dibangkitkan alat (jangan
disunting, masuk .gitignore); hasil akhir tetap satu binary.

Proyek satu berkas `main.dzeck` lama tetap didukung penuh
oleh `dzeck dev`/`bangun` (kompatibilitas), hanya bukan
bawaan lagi. Tabel rute dev untuk satu berkas dipindai dari
pola `app.get("/x")`/`req.path == "/x"` atau anotasi
komentar `// rute: POST /api/chat`.

## 2. `dzeck dev`: hot reload + overlay + log

```sh
cd situs-saya
dzeck dev            # atau: dzeck dev <dir> <port> [--senyap]
#   ▲ DZECK dev — situs-saya
#   - Struktur: app/ (page/layout/route)
#   - Preview: http://localhost:3000
# Preview: http://localhost:3000
#   ✓ siap dalam 1,2 dtk
#   Rute:
#     GET   /
#     GET   /api/halo
#     POST  /kirim
#   Hot reload aktif: ubah berkas, browser me-refresh sendiri.
#   GET / 200 3ms
```

Cara kerjanya: `dzeck dev` menjalankan proksi dev di port
publik dan server anak di port internal (argumen port +
env `PORT` diteruskan; aplikasi wajib menerima salah
satunya). Proksi menyisipkan
`<script src="/__dzeck_reload.js"></script>` ke respons
`text/html` (same-origin, lolos CSP `script-src 'self'`),
menjawab `GET /__dzeck_reload` dengan satu event SSE
`data: {"versi":"N","galat":"..."}` + `retry: 500`, dan
meneruskan streaming SSE/chunked apa adanya potongan demi
potongan. Berkas `app/**`, `main.dzeck`, modul `.dzeck`
lain, atau `dzeck.toml` berubah -> bangun ulang -> restart
anak -> versi naik -> browser `location.reload()` sendiri.

Bangun ulang gagal: server lama tetap jalan, pesan
kompilator (dengan lokasi dari compiler) tampil sebagai
overlay galat di semua halaman browser dan di terminal;
perbaiki berkas lalu simpan, overlay hilang dan halaman
me-reload. Bangun awal gagal pun proksi tetap hidup
menyajikan halaman overlay sampai berkas diperbaiki.
Log request singkat `GET / 200 3ms` (endpoint reload tidak
dilog); `--senyap` mematikannya. Produksi (`dzeck bangun`)
bersih: tidak ada sisipan/endpoint reload.

`kerangka dev <dir> <port>` tetap ada sebagai alat tingkat
rendah proyek `app/` (sisipan lewat `kerangka::dev_sisip`
di rute hasil bangkitan, env `DZECK_DEV=1` +
`DZECK_DEV_VERSI`); `stdlib::server` juga menyisipkan
skrip yang sama bila `DZECK_DEV=1` tanpa proksi. Env
internal `DZECK_DEV_PROKSI=1` mematikan sisipan di
server/rute karena proksi `dzeck dev` yang menyisipkan
(supaya tidak dobel). Jangan set `DZECK_DEV=1` di produksi.

`dzeck doctor [dir]`: periksa rantai dzeckc/asm/link, hash
bibit vs `SHA256SUMS`, stdlib, templates,
libz/libssl/sqlite, port 3000 bebas, struktur proyek —
✓/✗/⚠ per item + saran, exit 1 bila ada yang gagal.
`dzeck info [dir]`: versi, target, rantai, jumlah modul
stdlib, struktur + tabel rute proyek.
`dzeck service systemd|docker|semua [dir] [--nama X]
[--port N] [--paksa]`: generate `<nama>.service` /
`Dockerfile` + `docker-compose.yml` untuk binary produksi
(bangun dulu dengan `dzeck bangun`).

Batas jujur dev: pemantauan berkas polling 400 ms (bukan
inotify); respons HTML chunked dari anak tidak disisipi
skrip (anak DZECK mengirim Content-Length); proksi dev
memaksa `Connection: close` ke browser dan membuang
`Accept-Encoding` ke anak (dev saja); body request
> 16 MiB tidak diteruskan utuh; aplikasi yang menghardcode
port tanpa membaca argumen/env `PORT` tidak terjangkau
proksi (halaman galat 502 menjelaskan).

## 3. Streaming port yang sama — `server::layani_aliran`

Di proyek `app/` tidak perlu `main.dzeck` kustom untuk
SSE: berkas route mendefinisikan handler aliran
(menggantikan atau menemani `pub fn tangani` di berkas
yang sama), generator mendaftarkannya dan entry hasil
generate memakai `server::layani_aliran` — rute biasa +
SSE satu port:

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

`ctx` sama seperti handler `tangani` (param `[id]`/
`[...sisa]`, query, header, body), komentar
`// metode:` menentukan metodenya (bawaan GET, mis.
`// metode: POST` untuk chat streaming), dan middleware
+ CSRF yang sama berlaku sebelum handler aliran (POST
non-`/api` tanpa token sah dijawab 403, bukan dilewati).
Handler aliran dipanggil lebih dulu untuk rute+metode
itu; kembali `false` TANPA `aliran_mulai` meneruskan
request ke `tangani` rute yang sama (atau 404/405),
`true` wajib sudah memulai aliran. Tanpa rute aliran,
entry tetap `http_serve` seperti lama; dengan rute
aliran, servernya konkuren (`layani_aliran`: kolam
pekerja, keep-alive, rate limit) jadi handler wajib
aman-thread. Header keamanan + Set-Cookie token CSRF
otomatis tidak diterapkan ke respons aliran (kepalanya
dari `aliran_mulai`). Proyek lama ber-`main.dzeck`
kustom yang ingin rute aliran memakai
`server::layani_aliran(port, handler,
rute::tangani_aliran_request)` sendiri. Tes:
`scripts/kerangka-test.sh` bagian aliran (proyek hanya
`app/` + `dzeck.toml`, SSE berurutan + rute biasa
konkuren di port yang sama).

Di luar proyek `app/` (satu berkas/manual), handler lama
`fn(String) -> String` tetap jalan tanpa edit. Untuk
streaming, daftarkan handler aliran kedua; ia dipanggil
lebih dulu, kembalikan `false` untuk meneruskan ke
handler lama:

```dzeck
use stdlib::server;

fn aliran(request: String, h: i64) -> bool {
    if !request.contains("/api/aliran") {
        return false;
    }
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "mulai", "{}", 1);
    sleep_ms(200);
    server::aliran_sse(h, "potongan", "{\"teks\":\"halo\"}", 2);
    server::aliran_sse(h, "selesai", "{}", 3);
    server::aliran_selesai(h);
    return true;
}

fn main() {
    server::layani_aliran(8080, handler, aliran);
}
```

Tiap `aliran_kirim`/`aliran_sse` adalah satu chunk HTTP
yang ditulis (flush) saat itu juga di port yang sama
dengan halaman — EventSource/fetch streaming langsung
jalan di balik proksi/reverse-proxy satu port, tanpa port
kedua. Varian `layani_aliran_konfig`, `layani_tls_aliran`,
`layani_tls_aliran_konfig`; rate limit, CORS, keep-alive
(lanjut sesudah chunk penutup), dan TLS berlaku juga ke
aliran; gzip tidak diterapkan ke aliran. Contoh nyata:
`examples/chatgpt.dzeck` `POST /api/chat/aliran` (SSE
mulai/potongan/selesai; env `DZECK_AI_URL` meneruskan
streaming API eksternal). Batas: handler aliran fungsi
polos (tanpa capture closure, sama seperti handler lama),
handle hanya sah selama handler berjalan, `true` tanpa
`aliran_mulai` dijawab 500.

Klien: `http::http_permintaan_aliran(url, method, body,
content_type, header_tambahan, callback)` meneruskan body
respons (chunked didekode, http maupun https terverifikasi)
ke callback potongan demi potongan begitu tiba; callback
kembali 0 = lanjut, selain itu berhenti. Closure boleh
menangkap handle aliran server untuk forwarding. Respons
chunked juga didekode transparan di `http_get`/`https_get`
dan `body_dari_respons`; `http::dekode_chunked` tersedia
langsung. Varian `..._tanpa_verifikasi` hanya untuk
self-signed lokal.

## 4. SSE port terpisah — `stdlib::sse` (lama)

`stdlib::sse::layani(port, nama, jumlah, jeda_ms,
penghasil)` tetap ada untuk server SSE mandiri di port
sendiri; untuk aplikasi web pakai aliran port-sama di
atas. API format: `format_event`, `format_komentar`,
`format_retry`, `kepala_respons`, `kirim_teks`,
`kirim_event`. Batas: penghasil `fn(i64) -> String` bukan
closure, semua koneksi urutan sama, tanpa pub/sub/replay/
autentikasi/TLS (taruh di belakang reverse proxy HTTPS).

## 5. State global aman-thread — `stdlib::global`

DZECK belum punya global mut, jadi state bersama antar-thread
(mis. handler `server::layani` yang serentak) disimpan di blok
heap ber-mutex pthread dan dipegang lewat handle `i64` (pola
`stdlib::saluran`): peta `String -> i64`.

```dzeck
use stdlib::global;

fn pekerja(g: i64) -> i64 {
    let mut i: i64 = 0;
    while i < 5000 {
        global::tambah(g, "permintaan", 1); // atomik
        i = i + 1;
    }
    return 1;
}

fn main() {
    let g: i64 = global::buat();
    let t1: i64 = thread_spawn(pekerja, g);
    let t2: i64 = thread_spawn(pekerja, g);
    thread_join(t1);
    thread_join(t2);
    println(global::ambil(g, "permintaan")); // tepat 10000
    global::bebas(g);
}
```

API: `buat`/`bebas`, `atur`, `ambil` (0 bila tidak ada),
`ambil_opt` (`Option`, membedakan tidak ada dari nilai 0),
`ada`, `tambah` (atomik, kembalikan nilai baru — inilah
counter aman-thread; terbukti 8 thread x 5000 = 40000 persis),
`hapus`, `jumlah_kunci`, `kosongkan`. Handle 0 (alokasi gagal)
aman dipanggil.

Batas jujur: nilai hanya `i64`, kunci String berakhir NUL;
pencarian linear O(n) per operasi (counter/flag/konfigurasi
kecil, bukan cache besar); satu mutex untuk seluruh peta;
`bebas` hanya sesudah semua thread pemakai join; ukuran
`pthread_mutex_t` glibc x86-64.

## 6. Teks: indeks / subteks / ganti — `stdlib::teks`

Metode String bawaan compiler saat ini `starts_with`,
`contains`, `ends_with`, `push_str`, `clone`, `len`.
`replace`/`index_of`/`substring` **belum ada sebagai metode**
(itu perlu mengubah compiler di `selfhost/`); padanannya
tersedia sebagai fungsi stdlib murni DZECK, nama Indonesia
plus alias Inggris. Semua indeks adalah indeks **karakter**
(bukan byte), aman unicode:

```dzeck
use stdlib::teks;

let s: String = "halo dunia, halo DZECK";
teks::indeks(&s, "dunia")          // 5   (index_of)
teks::indeks_dari(&s, "halo", 1)   // 12
teks::indeks(&s, "tidak-ada")      // -1
teks::subteks(&s, 5, 10)           // "dunia" (substring)
teks::ganti(&s, "halo", "hai")     // "hai dunia, hai DZECK" (replace)
teks::ganti_pertama(&s, "halo", "hai")
teks::panjang_karakter(&s)         // karakter, bukan byte
```

Semantik tepi: pola kosong — `indeks` cocok di posisi jepit
0..panjang, `ganti` mengembalikan teks apa adanya;
`subteks` menjepit indeks ke 0..panjang dan `akhir <= mulai`
menghasilkan `""`; `ganti` mengganti semua kemunculan tidak
tumpang tindih kiri-ke-kanan (`"aaa"` ganti `"aa"->"b"` =
`"ba"`).
