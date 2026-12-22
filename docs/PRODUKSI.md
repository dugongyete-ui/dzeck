# Stdlib produksi DZECK

Enam modul `stdlib/` untuk aplikasi yang benar-benar
dijalankan orang: antrean pekerjaan, cache TTL, email
SMTP, webhook pembayaran, metrik/health, dan migrasi
basis data. Semuanya kode `.dzeck` murni di atas builtin
inti, galat berbahasa Indonesia, dan teruji di
`scripts/produksi2-test.sh` (49/49, termasuk server SMTP
Python lokal dan integrasi HTTP lewat curl). Contoh
rangkaian lengkapnya `examples/produksi.dzeck`.

```sh
sh scripts/produksi2-test.sh
```

## Migrasi basis data — `stdlib::migrasi`

Daftar migrasi bernama berversi dengan checksum SHA-256.
Tiap migrasi jalan dalam transaksinya sendiri bersama
pencatatan riwayatnya; SQL yang gagal membatalkan seluruh
migrasi itu. Mengubah isi migrasi yang sudah diterapkan,
atau basis data yang lebih baru dari kode, ditolak dengan
galat jelas — buat migrasi baru, jangan sunting yang lama.

```dzeck
use stdlib::migrasi;

fn daftar() -> Vec<migrasi::Migrasi> {
    return [
        migrasi::buat(1, "buat_pesanan",
            "CREATE TABLE pesanan (id INTEGER PRIMARY KEY, "
            + "referensi TEXT NOT NULL, "
            + "jumlah INTEGER NOT NULL);",
            "DROP TABLE pesanan;")
    ];
}

fn main() {
    let hasil: migrasi::HasilMigrasi =
        migrasi::terapkan("aplikasi.db", daftar());
    if !hasil.berhasil {
        println("migrasi gagal: " + hasil.galat);
        exit(1);
    }
}
```

`status()` melaporkan versi tercatat/tertunda tanpa
menerapkan apa pun; `turunkan(db, daftar, target)`
menjalankan SQL turun dari versi tertinggi (SQL turun
kosong berarti berhenti jujur di versi itu). Ini pengganti
produksi `db::migrasi` sederhana; tabel riwayatnya
berbeda (`_migrasi_dzeck`), pilih satu per basis data.

## Antrean pekerjaan — `stdlib::antrean`

Pekerjaan persisten di SQLite: bertahan restart, dibagi
antar proses pekerja, prioritas + tunda ketersediaan,
coba ulang dengan jeda eksponensial, dead-letter sesudah
percobaan habis, dan pemulihan pekerjaan terbengkalai
(pekerja mati di tengah). Klaim `ambil()` atomik terhadap
pemakai modul ini lewat `flock`.

```dzeck
use stdlib::antrean;

fn main() {
    let q: antrean::Antrean = antrean::buka("kerja.db");
    antrean::tambah(&q, "kirim_email",
        "{\"ke\":\"ani@contoh.id\"}", 0, 0, 3);
    // Di proses pekerja:
    let kerja: antrean::Pekerjaan =
        antrean::ambil(&q, "kirim_email");
    if kerja.ada {
        // ... kerjakan kerja.payload ...
        antrean::selesai(&q, kerja.id);
        // atau antrean::gagal(&q, kerja.id, "SMTP menolak", 0 - 1);
    }
}
```

Status: `menunggu -> berjalan -> selesai`, atau kembali
`menunggu` sesudah gagal, `gagal` bila percobaan habis,
`batal` dari menunggu. `statistik()` untuk metrik,
`pulihkan_terbengkalai(q, batas_detik)` dipanggil berkala,
`bersihkan_riwayat(q, umur_detik)` untuk retensi.

## Cache TTL — `stdlib::cache`

Cache memori satu proses dengan TTL per entri dan eviksi
LRU (entri kedaluwarsa dibuang sebelum yang hidup).
`taruh(kunci, nilai, ttl_detik)` dengan TTL 0 berarti
tanpa kedaluwarsa; `taruh_ms` untuk TTL milidetik.
`ambil()` menghitung hit/miss dan menyegarkan posisi LRU.

```dzeck
use stdlib::cache;

fn main() {
    let mut c: cache::Cache = cache::baru(1000);
    c.taruh("produk:1", "{\"nama\":\"Kopi\"}", 60);
    let hasil: cache::Hasil = c.ambil("produk:1");
    if hasil.ada {
        println(hasil.nilai);
    }
}
```

Tidak dibagi antar proses dan tidak aman serentak tanpa
penguncian pemanggil (mis. `mutex_lock`).

## Email SMTP — `stdlib::email`

Klien SMTP: EHLO/HELO, AUTH PLAIN/LOGIN, STARTTLS dan
TLS implisit (OpenSSL sistem lewat dlopen, sertifikat
diverifikasi kecuali dimatikan untuk server lokal),
banyak penerima + Cc + Reply-To, subjek UTF-8 RFC 2047,
badan teks dan/atau HTML sebagai MIME base64. Satu
penerima ditolak server membatalkan seluruh kiriman
dengan galat yang menyebut penerima dan kode SMTP.

```dzeck
use stdlib::email;

fn main() {
    // DZECK_SMTP_HOST/PORT/PENGGUNA/KATA_SANDI/TLS
    // (polos|starttls|implisit) dari lingkungan.
    let konfig: email::Konfig = email::konfig_dari_env();
    let pesan: email::Pesan = email::Pesan {
        dari: "noreply@contoh.id",
        ke: ["ani@contoh.id"], cc: [],
        subjek: "Atur ulang kata sandi",
        isi_teks: "Halo Ani,\n...",
        isi_html: "", balas_ke: ""
    };
    let hasil: email::Hasil = email::kirim(&konfig, &pesan);
    if !hasil.terkirim {
        println("email gagal: " + hasil.galat);
    }
}
```

Mode polos hanya untuk relay tepercaya/jaringan lokal:
AUTH di mode itu tidak terenkripsi. Antrekan pengiriman
lewat `stdlib::antrean` bila email tidak boleh hilang
saat SMTP turun. Belum ada lampiran; DKIM/SPF urusan
server pengirim.

## Webhook pembayaran — `stdlib::webhook`

Verifikasi tanda tangan HMAC-SHA256 gaya Stripe:
header `t=<epoch detik>,v1=<hex>` atas
`<timestamp>.<body mentah>`, toleransi timestamp
anti-replay, banding waktu konstan, beberapa `v1=`
untuk rotasi kunci. Skema hex polos (`sha256=<hex>`)
juga didukung lewat `verifikasi_hex()`. HMAC dihitung
di tingkat byte dan cocok dengan Python `hmac`
(termasuk kunci > 64 byte).

```dzeck
use stdlib::webhook;

// Di handler HTTP: header + body MENTAH dari stdlib::http.
let hasil: webhook::HasilPembayaran =
    webhook::tangani_pembayaran(
        env_var("WEBHOOK_KUNCI").unwrap_or(""),
        tanda_tangan_header, body_mentah, 300);
return hasil.respons;  // 200 ok / 400 tanda tangan / 422 payload
```

Contoh payload: `{"id":"pay_123","event":"payment.paid",
"status":"paid","amount":150000,"currency":"IDR",
"reference":"INV-1"}` (kunci Indonesia dan bungkus
`{"data": {...}}` juga diterima; `amount` bilangan bulat
satuan terkecil). Sesudah sah aplikasi tetap wajib
idempoten — catat `kunci_idempotensi()` dan cocokkan
jumlah/referensi dengan pesanan sebelum menganggap lunas.

## Metrik + health — `stdlib::metrik`

Counter/gauge berlabel format eksposisi Prometheus dan
pemeriksaan kesehatan JSON untuk `/metrics` dan
`/healthz` (200 sehat, 503 tidak). Nama/label tidak sah,
delta counter negatif, dan nama yang sama sebagai
counter+gauge ditolak.

```dzeck
use stdlib::metrik;

fn handler(request: String) -> String {
    if request.contains("/metrics") {
        let mut m: metrik::Metrik = metrik::baru();
        m.bantuan("permintaan_total", "Total permintaan");
        m.counter_label("permintaan_total",
            ["metode", "status"], ["GET", "200"], 1);
        m.gauge_taruh("antrean_menunggu", 3);
        return metrik::respons_metrik(&m);
    }
    let mut k: metrik::Kesehatan = metrik::kesehatan_baru();
    k.tambah(metrik::periksa_db_sqlite("basis_data",
        "aplikasi.db"));
    k.tambah(metrik::periksa_env("kunci_webhook",
        "WEBHOOK_KUNCI"));
    return metrik::respons_kesehatan(&k);
}
```

Pemeriksaan bawaan: `periksa_db_sqlite`, `periksa_berkas`,
`periksa_env` (nilai variabel tidak pernah ditampilkan).
Nilai metrik bilangan bulat; belum ada histogram.
