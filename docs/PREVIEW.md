# Preview website, SSE, state global, dan teks

Panduan fitur preview seperti Next.js + laporan: dev server
dengan Preview URL dan hot reload browser, Server-Sent Events
(SSE) streaming, state global aman-thread, dan fungsi teks
padanan `replace`/`index_of`/`substring`. Contoh gabungan:
`examples/preview.dzeck`; tesnya `sh scripts/preview-test.sh`
(12/12).

## 1. Dev server + Preview URL + hot reload browser

```sh
./kerangka dev examples/situs 18080
# [dev] membangun examples/situs ...
# Preview: http://localhost:18080
# [dev] server jalan di http://127.0.0.1:18080 (pid ...); ...
```

Buka URL Preview di browser. Setiap berkas `app/**` atau
`main.dzeck` berubah, alat membangkitkan ulang `rute.dzeck`,
membangun binary baru, mengganti server, mencetak lagi
`Preview: http://localhost:<port>`, dan browser me-reload
dirinya sendiri — tanpa refresh manual.

Cara kerjanya:

- `kerangka dev` menjalankan server anak dengan env
  `DZECK_DEV=1` dan `DZECK_DEV_VERSI=<nomor bangun>` (naik
  tiap hot reload).
- `rute.dzeck` hasil `kerangka buat` memanggil
  `kerangka::dev_respons_reload(request)` sebelum routing dan
  `kerangka::dev_sisip(respons)` sesudahnya.
- `dev_sisip` menyisipkan skrip kecil sebelum `</body>` pada
  respons `text/html` (Content-Length dihitung ulang). Skrip
  membuka `EventSource('/__dzeck_reload')`.
- `GET /__dzeck_reload` menjawab satu event SSE:

  ```http
  HTTP/1.1 200 OK
  Content-Type: text/event-stream; charset=utf-8
  Cache-Control: no-cache

  retry: 500
  data: 0
  ```

  Lalu koneksi tutup; EventSource reconnect sendiri tiap
  ~500 ms. Sesudah hot reload, server baru menjawab versi
  berbeda (`data: 1`, dst.) dan skrip memanggil
  `location.reload()`. Model satu event + retry ini sengaja:
  handler situs berbentuk `fn(String) -> String` di satu port
  yang sama dengan halaman, jadi menahan aliran terbuka akan
  memblokir server halaman. Aliran SSE yang ditahan terbuka
  sungguhan ada di `stdlib::sse` (port sendiri, bagian 2).

Di produksi (`kerangka bangun`, env dev tidak diset) tidak ada
sisipan skrip dan `/__dzeck_reload` menjawab 404 seperti rute
tidak dikenal lain. Jangan set `DZECK_DEV=1` di produksi:
endpoint versi dan skrip reload akan ikut aktif.

Batas: halaman tanpa `</body>` atau bukan `text/html` tidak
disisipi; polling EventSource tiap 500 ms per tab terbuka;
pemantauan berkas tetap polling mtime+ukuran 500 ms (bukan
inotify), seperti sebelumnya.

## 2. SSE streaming — `stdlib::sse`

Handler `fn(String) -> String` tidak bisa mengalirkan event
satu per satu (respons terkirim sesudah handler kembali), jadi
`stdlib::sse` memegang socket-nya sendiri dan men-`write`
tiap event begitu dibuat:

```dzeck
use stdlib::sse;

fn data_ke(i: i64) -> String {
    return "{\"ke\":" + to_string(i + 1) + "}";
}

fn main() {
    // 5 event "pesan", jeda 200 ms antar-event, lalu tutup.
    sse::layani(18081, "pesan", 5, 200, data_ke);
}
```

```sh
curl -N http://127.0.0.1:18081/events
# id: 1
# event: pesan
# data: {"ke":1}
#
# id: 2
# ... berurutan sampai id: 5 (terbukti ~0,8 detik untuk
# 5 event berjeda 200 ms: event sampai satu per satu,
# bukan dibuffer lalu dikirim sekaligus)
```

API:

- `layani(port, nama, jumlah, jeda_ms, penghasil)` — server
  SSE, thread per koneksi. `jumlah > 0`: kirim sejumlah itu
  event (`id` 1..jumlah, `penghasil(0..jumlah-1)`), lalu
  tutup. `jumlah <= 0`: mengalir tanpa batas sampai klien
  putus. Memblokir selamanya bila start berhasil; `false` +
  pesan Indonesia bila port/bind/listen gagal.
- `format_event(nama, data, id)` — satu blok event; data
  multi-baris menjadi beberapa baris `data:`; nama kosong =
  event tanpa nama (`onmessage`); `id < 0` tanpa baris id;
  CR/LF di nama dibuang (anti injeksi baris event).
- `format_komentar(teks)` — `: teks` (heartbeat).
- `format_retry(ms)` — jeda reconnect EventSource.
- `kepala_respons()`, `kirim_teks(fd, teks)`,
  `kirim_event(fd, nama, data, id)` — primitif untuk server
  socket buatan sendiri.

Batas jujur: penghasil `fn(i64) -> String` bukan closure —
keadaan per-koneksi lewat state global (bagian 3) atau
dihitung dari indeks; semua koneksi menerima urutan yang sama;
tidak ada pub/sub per topik, replay `Last-Event-ID`, atau
autentikasi; data ber-NUL terpotong; HTTP polos tanpa TLS
(taruh di belakang reverse proxy HTTPS di produksi).

## 3. State global aman-thread — `stdlib::global`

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

## 4. Teks: indeks / subteks / ganti — `stdlib::teks`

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
