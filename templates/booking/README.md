# Template Booking DZECK (SaaS mini reservasi)

Reservasi layanan satu berkas: daftar layanan + harga,
form booking dengan CSRF, kode reservasi (`BK-...`), cek
status, pembatalan dengan verifikasi telepon, API JSON,
API admin ber-token Bearer, `/healthz`, dan `/metrics`.
Data persisten di SQLite dengan migrasi berversi
(`stdlib::migrasi`); slot layanan+tanggal+jam yang sama
tidak bisa dibooking dua kali (indeks unik parsial —
pembatalan membebaskan slot lagi).

Cocok untuk salon, klinik, konsultasi, kursus, atau
layanan janji-temu lain. Panduan produksi lengkap
(deploy, HTTPS, backup, token): `docs/PANDUAN_PRODUKSI.md`.

## 1. Salin

```sh
cp -r templates/booking ~/proyek-saya
cd ~/proyek-saya
```

Isinya hanya `main.dzeck` dan README ini.

## 2. Bangun (dari akar repo DZECK)

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/booking/main.dzeck booking
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh`)? Dari dalam folder salinan cukup
`dzeckc main.dzeck -o booking`. Belum terpasang, arahkan
rantai ke repo (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck booking
```

## 3. Jalankan

```sh
BOOKING_ADMIN_TOKEN=ganti-dengan-token-kuat-acak \
BOOKING_DB=booking.db \
    ./booking 8080
```

Buka http://127.0.0.1:8080/, buat reservasi, simpan
kodenya. Tanpa `BOOKING_ADMIN_TOKEN` API admin mati
(503) — itu disengaja, bukan rusak. Berhenti: Ctrl+C.
Basis data dibuat + dimigrasi otomatis saat mulai;
gagal migrasi = proses berhenti dengan pesan jelas.

```sh
curl http://127.0.0.1:8080/api/layanan
curl "http://127.0.0.1:8080/api/reservasi?kode=BK-XXXX"
curl http://127.0.0.1:8080/healthz
curl -H "Authorization: Bearer ganti-dengan-token-kuat-acak" \
    http://127.0.0.1:8080/api/admin/reservasi
curl -H "Authorization: Bearer ganti-dengan-token-kuat-acak" \
    -d "id=1&status=dikonfirmasi" \
    http://127.0.0.1:8080/api/admin/status
```

Status: `menunggu` → `dikonfirmasi` → `selesai`, atau
`batal` dari menunggu/dikonfirmasi. `batal`/`selesai`
adalah status akhir (perubahan ditolak 409).

## 4. Ubah apa

- **Layanan Anda** di fungsi `layanan()` pada
  `main.dzeck` (ditandai `LAYANAN ANDA DI SINI`): `id`
  unik dan jangan diganti-ganti (reservasi lama
  menyimpannya), `harga` rupiah penuh.
- **Jam operasional** di `jam_sah()` dan pilihan jam di
  `beranda()` (bawaan 09:00–16:30 tiap 30 menit).
- Nama/tampilan: `halaman()` dan `beranda()`.

Skema basis data berubah? Tambah migrasi baru di
`daftar_migrasi()` (versi berikutnya), jangan sunting
migrasi lama — checksum-nya diperiksa.

## Batas

- Server template ini `http_serve` serial (satu request
  bergantian): benar untuk beban kecil, antre untuk
  beban besar. `stdlib::server` concurrent ada
  (`examples/server_produksi.dzeck`), tetapi handler
  yang menyentuh SQLite belum terbukti aman concurrent —
  uji beban paralel POST booking pada template ini
  membuat proses crash (GET paralel aman). Jangan
  pindah sebelum uji beban Anda sendiri lolos; untuk
  HTTPS/rate-limit pakai reverse proxy di depan
  (panduan produksi).
- Satu slot = satu reservasi per layanan; belum ada
  kapasitas >1, staf/ruangan, hari libur, pengingat
  email/WA, atau pembayaran (gabungkan
  `stdlib::antrean` + `stdlib::email` +
  `stdlib::webhook`, lihat `docs/PRODUKSI.md`).
- Validasi tanggal memeriksa format + rentang bulan/
  hari, belum hari-per-bulan (31 Feb lolos) dan belum
  menolak tanggal lampau.
- Kode reservasi adalah bukti kepemilikan untuk cek
  status; pembatalan juga menuntut telepon yang sama.
  Jangan tampilkan daftar reservasi ke publik.
- SQLite satu berkas: cocok satu server; backup berkas
  `BOOKING_DB` berkala (lihat panduan produksi).
