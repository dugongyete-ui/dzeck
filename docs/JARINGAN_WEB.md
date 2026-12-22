# Jaringan/Web DZECK: DNS, WebSocket klien, kolam HTTP, ORM

Empat modul stdlib murni DZECK di atas socket libc,
`stdlib::bytes`, dan `stdlib::db`:

| Modul | Isi |
|---|---|
| `stdlib/dns.dzeck` | Klien DNS RFC 1035 (UDP, TC→TCP) |
| `stdlib/ws_klien.dzeck` | Klien WebSocket RFC 6455 |
| `stdlib/kolam_http.dzeck` | Kolam koneksi HTTP/1.1 keep-alive |
| `stdlib/orm.dzeck` | ORM/query builder lanjut di atas `stdlib::db` |

Contoh gabungan: `examples/jaringan_web.dzeck` (mode demo
tanpa jaringan, plus mode `dns`/`ws`/`http` melawan server
sungguhan/mock). Tes: `sh scripts/jaringan-web-test.sh`
— mock lokal `scripts/mock-jaringan.py`, tanpa server
eksternal.

## DNS (`stdlib::dns`)

```dzeck
use stdlib::dns;

fn main() {
    let hasil: dns::Hasil = dns::tanya_nama(
        dns::server_bawaan(), "example.com", "A");
    if hasil.galat != "" {
        println("gagal: " + hasil.galat);
        return;
    }
    println("rcode " + to_string(hasil.rcode));
    let mut i: usize = 0;
    while i < hasil.jawaban.len() {
        println(hasil.jawaban[i].nama.clone() + " "
            + to_string(hasil.jawaban[i].ttl) + " "
            + hasil.jawaban[i].tipe_nama.clone() + " "
            + hasil.jawaban[i].data.clone());
        i = i + 1;
    }
}
```

- `tanya(server, port, nama, tipe, batas_detik)` bentuk
  penuhnya; `tanya_nama(server, nama, "MX")` jalan pintas
  port 53. `server_bawaan()` membaca nameserver pertama
  `/etc/resolv.conf` (cadangan `8.8.8.8`).
- `Hasil{ id, rcode, terpotong, jawaban, otoritas,
  tambahan, galat }`. Rcode bukan nol (3 = NXDOMAIN)
  bukan galat transport — periksa `rcode` sendiri.
- Rekaman `A`, `AAAA`, `NS`, `CNAME`, `PTR`, `MX`, `TXT`,
  `SOA`, `SRV` diformat; tipe lain `data`-nya hex RDATA
  mentah. AAAA delapan grup hex penuh tanpa kompresi
  `::`; TXT string-stringnya digabung langsung.
- UDP dua percobaan, paket ber-ID lain diabaikan, respons
  TC=1 otomatis diulang lewat TCP. `cari_a(nama)` jalan
  pintas daftar IPv4, `ptr_nama("192.0.2.1")` membangun
  nama `in-addr.arpa`, `buat_query`/`urai_respons`
  diekspos untuk tes tanpa jaringan.
- Batas: tanpa DNSSEC/EDNS0/DoH/DoT/cache, nama ASCII
  saja (punycode dari pemanggil), server IPv4.

## WebSocket klien (`stdlib::ws_klien`)

Pasangan server `stdlib::ws` (`ws_serve`).

```dzeck
use stdlib::ws_klien;

fn main() {
    let mut klien: ws_klien::Klien =
        ws_klien::sambung("ws://127.0.0.1:18082/chat");
    if klien.galat != "" {
        println("gagal: " + klien.galat);
        return;
    }
    println(klien.kirim_teks("halo"));   // "" = terkirim
    let mut pesan: ws_klien::Pesan = klien.terima();
    println(pesan.jenis.clone() + ": " + pesan.teks.clone());
    pesan.data.bebas();
    klien.tutup();
}
```

- Handshake diverifikasi sungguhan: kunci acak
  getrandom, status wajib 101, `Sec-WebSocket-Accept`
  dihitung ulang (SHA1 `stdlib::ws`) dan dicocokkan.
  `sambung_dengan(url, header_tambahan, batas_detik)`
  untuk header mentah mis. `Authorization: Bearer ...`.
- Frame keluar selalu bermask (wajib klien) dengan mask
  acak getrandom per frame. `kirim_teks`, `kirim_biner`
  (byte NUL utuh), `ping`.
- `terima()` mengembalikan satu pesan utuh
  `Pesan{ jenis, teks, data, kode_tutup, galat }`:
  fragmentasi dirangkai, ping server dibalas pong
  otomatis, close server jadi `jenis == "tutup"` dengan
  `kode_tutup` (sudah dibalas close). `data` adalah
  `Bytes` utuh — `bebas()` sesudah dipakai; `teks`
  terpotong di NUL pertama.
- `tutup()`/`tutup_dengan(kode, alasan)` menutup bersih
  menunggu echo close. `buat_frame`/`urai_frame`
  diekspos untuk tes bentuk kabel.
- Batas: `ws://` polos saja (`wss://` ditolak galat
  jelas — TLS belum dirangkai ke WebSocket), tanpa
  ekstensi/subprotokol, payload maksimum 16 MiB, frame
  server bermask/ber-RSV ditolak, satu klien per thread.

## Kolam koneksi HTTP (`stdlib::kolam_http`)

Untuk permintaan berulang ke host yang sama; sekali
jalan tetap bisa `http::http_get`.

```dzeck
use stdlib::kolam_http;

fn main() {
    let mut kolam: kolam_http::Kolam =
        kolam_http::buat_bawaan();
    let mut r1: kolam_http::Respons =
        kolam.get("http://127.0.0.1:8080/api/halo");
    println(r1.status);
    println(r1.body);
    r1.data.bebas();
    let mut r2: kolam_http::Respons =
        kolam.get("http://127.0.0.1:8080/api/halo");
    println(r2.dari_kolam);        // true: socket sama
    println(r2.header("content-type"));
    r2.data.bebas();
    println(kolam.dibuat);         // 1
    println(kolam.dipakai_ulang);  // 1
    kolam.tutup_semua();
}
```

- `buat(konfig)` dengan `Konfig{ maks_per_host,
  batas_detik, maks_umur_detik }` (bawaan 8/30/60).
  `minta(metode, url, body, content_type,
  header_tambahan)` bentuk umumnya.
- Respons terurai lengkap: status, header (nama huruf
  kecil), body Content-Length maupun chunked (termasuk
  trailer), respons sela 1xx dilewati, 204/304/HEAD
  tanpa body, body tanpa panjang sampai koneksi tutup.
  `Respons{ status, header_nama, header_nilai, body,
  data, dari_kolam, galat }`; `data` Bytes utuh.
- Koneksi `Connection: close`/HTTP 1.0 tanpa keep-alive
  tidak disimpan. Koneksi basi (server menutup idle
  diam-diam) yang gagal sebelum byte respons apa pun:
  metode idempoten (GET/HEAD/PUT/DELETE/OPTIONS) dicoba
  sekali lagi di koneksi baru; POST/PATCH mengembalikan
  galat jelas karena permintaan mungkin sudah terproses.
- `urai_respons(data, pos, metode)` diekspos untuk tes.
- Batas: `http://` polos saja (`https://` ditolak —
  pakai `http::https_get`; sesi TLS belum dipakai
  ulang), tanpa pipelining/redirect/proxy, satu kolam
  per thread, kepala maksimum 64 KiB, body 64 MiB.

## ORM (`stdlib::orm`)

Di atas `stdlib::db`; query builder sederhana tetap
`db::pilih`, modul ini untuk kebutuhan di atasnya.

```dzeck
use stdlib::db;
use stdlib::orm;

fn main() {
    let basis: db::Db = db::buka("toko.db");
    let produk: orm::Model = orm::model(&basis, "produk",
        ["id", "nama", "harga", "stok", "kategori_id"],
        "id");
    produk.buat_tabel([
        "id INTEGER PRIMARY KEY AUTOINCREMENT",
        "nama TEXT NOT NULL",
        "harga INTEGER NOT NULL",
        "stok INTEGER NOT NULL DEFAULT 0",
        "kategori_id INTEGER"]);
    let tulis: orm::HasilTulis = produk.sisip(
        ["nama", "harga", "stok", "kategori_id"],
        [orm::nilai_teks("Kopi Tubruk"),
         orm::nilai_angka(15000), orm::nilai_angka(10),
         orm::nilai_angka(1)]);
    println(tulis.id);   // last_insert_rowid terbukti

    let hasil: orm::HasilQuery = produk.query()
        .pilih(["produk.nama AS produk",
            "kategori.nama AS kategori"])
        .gabung_kiri("kategori", "produk.kategori_id",
            "kategori.id")
        .dimana("produk.harga", ">=",
            orm::nilai_angka(10000))
        .urut("produk.harga", "DESC")
        .batas(10).geser(0)
        .jalankan();
    let mut i: usize = 0;
    while i < hasil.baris.len() {
        println(hasil.baris[i].ambil("produk") + "|"
            + hasil.baris[i].ambil("kategori"));
        i = i + 1;
    }
}
```

- Model: `buat_tabel(definisi)` (definisi kolom mentah
  dari kode tepercaya), `sisip` (id terbukti),
  `sisip_banyak` (nilai diratakan per baris: untuk kolom
  `[a, b]` dua baris nilainya `[a1, b1, a2, b2]`),
  `cari_id`, `perbarui_id`, `hapus_id`, `semua`,
  `jumlah`. Hasil tulis `HasilTulis{ id, terpengaruh,
  galat }` dibuktikan dalam panggilan `sqlite_exec` yang
  sama (`last_insert_rowid()`/`changes()`).
- Query berantai: `pilih` (boleh agregat + alias
  `expr AS nama`), `dimana`/`atau_dimana` (operator
  daftar putih `= != <> < <= > >= LIKE NOT LIKE IS
  IS NOT`), `dimana_dalam` (IN; kosong = selalu salah),
  `dimana_null`/`dimana_tidak_null`, `dimana_antara`
  (BETWEEN), `gabung`/`gabung_kiri` (JOIN … ON),
  `kelompok` (GROUP BY), `saring_agregat` (HAVING),
  `urut` majemuk, `batas`/`geser` (LIMIT/OFFSET), lalu
  `sql()`/`jalankan()`/`pertama()`/`hitung()` (dengan
  GROUP BY menghitung grup)/`ada()`, serta
  `perbarui(kolom, nilai)`/`hapus()` bersyarat — tanpa
  syarat ditolak supaya tidak ada update/delete massal
  tak sengaja.
- Nilai bertipe `nilai_teks/angka/nyata/bool/null`
  selalu dikutip/di-escape menurut tipenya; nama
  tabel/kolom divalidasi identifier (boleh
  `tabel.kolom`). Baris diakses `baris.ambil("nama")`/
  `ambil_angka("harga")`.
- `transaksi(db, daftar_sql)`: `BEGIN IMMEDIATE` …
  `COMMIT` dengan SELECT penanda; kegagalan di tengah
  membatalkan semuanya (terbukti di tes), keberhasilan
  ter-commit terbukti. Jangan membuka transaksi sendiri
  di dalam daftar.
- Batas warisan `db`: hasil baris format `kolom|kolom`
  (nilai ber-`|`/newline tidak terbedakan, NULL jadi
  teks kosong); SELECT gagal tampak seperti hasil kosong
  (galat `HasilQuery` hanya kesalahan builder); syarat
  AND/OR mengikuti presedensi SQL tanpa grup kurung
  bersarang; tanpa eager loading/mapping struct otomatis
  dan tanpa migrasi (pakai `stdlib::migrasi`).

## Tes

`sh scripts/jaringan-web-test.sh` membangun compiler
generasi-1 dari bibit bootstrap, menjalankan contoh
(demo + mode klien), probe unit (bentuk kabel DNS/WS,
urai HTTP, SQL ORM + penolakan builder), dan klien
melawan `scripts/mock-jaringan.py`:

- DNS: A/AAAA/MX/TXT/CNAME, NXDOMAIN+SOA, TC di UDP
  diulang TCP.
- WebSocket: handshake + accept salah ditolak,
  fragmentasi, ping otomatis, biner ber-NUL, close
  server 1001, `wss://` ditolak.
- Kolam HTTP: pakai ulang socket yang sama (header
  `X-Koneksi` mock), chunked, 100 Continue, POST echo,
  `Connection: close`, koneksi basi dicoba ulang,
  statistik kolam.
- ORM: sisip/id, sisip massal, JOIN, GROUP BY/HAVING,
  perbarui/hapus terpengaruh, transaksi commit/rollback.
