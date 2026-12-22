# Panduan Produksi DZECK

Cara membawa aplikasi DZECK (template `website`, `blog`,
`toko`, `booking`, atau program sendiri) dari laptop ke
server yang benar-benar melayani orang: bangun, rahasia,
HTTPS, proses yang hidup terus, basis data, backup,
pantau, dan daftar periksa sebelum diumumkan. Modul
produksinya sendiri (antrean, cache, email, webhook,
metrik, migrasi) didokumentasikan di
[PRODUKSI.md](PRODUKSI.md); panduan ini soal
menjalankannya.

Contoh berjalan yang dirujuk: `templates/booking/`
(SaaS mini reservasi: SQLite + migrasi, CSRF, API admin
ber-token, `/healthz`, `/metrics`, teruji
`scripts/template-test.sh`).

## 1. Bangun satu binary

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/booking/main.dzeck booking
```

Hasilnya satu executable Linux x86-64 glibc tanpa cc.
Salin binary itu saja ke server (plus berkas data);
tidak perlu repo DZECK di server. Bangun di mesin yang
sama arsitekturnya dengan server; target lain
(Windows/macOS/ARM) belum terbukti jalan di perangkat
asli — jangan janjikan ke pengguna sebelum diuji di
mesin tujuan.

Sebelum deploy, jalankan tes yang relevan dan jangan
deploy dari keadaan merah:

```sh
sh scripts/template-test.sh      # semua template + booking
sh scripts/produksi2-test.sh     # modul stdlib produksi
```

## 2. Konfigurasi & rahasia lewat lingkungan

Semua yang berbeda per lingkungan masuk variabel
lingkungan, bukan kode: `PORT`, path basis data
(`BOOKING_DB`), token admin (`BOOKING_ADMIN_TOKEN`),
kunci webhook (`WEBHOOK_KUNCI`), SMTP (`DZECK_SMTP_*`).

- Token/kunci: acak panjang (mis. `openssl rand -hex 32`),
  jangan pakai contoh di README, jangan commit ke git.
  Token yang pernah muncul di chat/screenshot/log
  dianggap bocor: ganti.
- API admin template booking mati (503) bila token
  kosong — itu pola yang benar: fitur berbahaya tidak
  menyala diam-diam.
- Di server, simpan rahasia di berkas lingkungan milik
  user layanan saja (`chmod 600`), dibaca systemd
  `EnvironmentFile=` atau platform deploy Anda.

## 3. HTTPS & reverse proxy

Template memakai `http_serve` serial di HTTP polos.
Untuk publik, taruh reverse proxy TLS di depannya
(Caddy/Nginx/platform): proxy yang mengurus sertifikat
(Let's Encrypt), redirect HTTP→HTTPS, dan rate limit
kasar; aplikasi dengar di `127.0.0.1:<port>` saja,
tidak diekspos langsung.

- Cookie CSRF template belum `Secure` secara bawaan
  (`pakai_csrf_aman()` menyalakannya): nyalakan hanya
  sesudah HTTPS benar-benar jalan, kalau tidak browser
  menolak mengirim cookie dan semua POST gagal 403.
- Header keamanan bawaan kerangka sudah aktif di
  template (`pakai_header_keamanan()`); HSTS
  (`pakai_hsts()`) hanya sesudah HTTPS stabil, karena
  browser akan menolak HTTP sesudahnya.
- `stdlib::server` menyediakan HTTPS langsung +
  concurrent + rate limit + gzip (pola
  `examples/server_produksi.dzeck`, env
  `DZECK_TLS_SERTIFIKAT`/`DZECK_TLS_KUNCI`). Batas
  jujur: handler yang menyentuh SQLite belum terbukti
  aman concurrent — uji beban paralel POST booking
  membuat proses crash (GET paralel aman). Uji beban
  program Anda sendiri sebelum pindah dari serial.

## 4. Proses yang hidup terus (systemd)

```ini
# /etc/systemd/system/booking.service
[Unit]
Description=Booking DZECK
After=network.target

[Service]
User=booking
WorkingDirectory=/srv/booking
EnvironmentFile=/srv/booking/booking.env
ExecStart=/srv/booking/booking 8080
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
```

```sh
# /srv/booking/booking.env  (chmod 600, milik user booking)
BOOKING_DB=/srv/booking/data/booking.db
BOOKING_ADMIN_TOKEN=<token acak panjang>
```

`systemctl enable --now booking`, log di
`journalctl -u booking -f`. Jalankan sebagai user
khusus tanpa shell, direktori data hanya bisa ditulis
user itu. Platform container (Docker/RunxBuild/dll.)
setara: satu proses, `PORT` dari platform, volume
persisten untuk basis data — tanpa volume, data hilang
tiap redeploy (pelajaran registry DZECK di HostKB:
backup otomatis adalah penyelamat, bukan volume yang
diasumsikan).

## 5. Basis data: migrasi & backup

- Skema lewat `stdlib::migrasi`: migrasi berversi +
  checksum, jalan saat proses mulai, gagal = proses
  berhenti (jangan melayani setengah jadi). Ubah skema
  = migrasi baru; menyunting migrasi lama ditolak.
- Backup SQLite: salin berkas saat proses berhenti,
  atau `sqlite3 booking.db ".backup backup.db"` saat
  jalan. Jadwalkan harian + simpan di luar server.
  Backup yang belum pernah direstore bukan backup:
  uji restore ke berkas lain dan jalankan aplikasi
  menunjuk ke sana (`BOOKING_DB=...`) secara berkala.
- Satu berkas SQLite = satu server penulis. Trafik
  atau tim yang lebih besar: pindah ke
  Postgres/MySQL (`stdlib::postgres`/`stdlib::mysql`)
  adalah proyek tersendiri, bukan ganti satu baris.

## 6. Pantau: health, metrik, log

- `GET /healthz` (JSON, 200 sehat/503 tidak, termasuk
  cek basis data) untuk load balancer/uptime monitor.
- `GET /metrics` format Prometheus
  (`stdlib::metrik`): scrape berkala, alert pada
  antrean menunggu yang menumpuk / health gagal.
  Jangan ekspos `/metrics` ke publik tanpa proxy
  membatasinya — isinya peta bisnis Anda.
- Log aplikasi ke stdout (middleware log kerangka),
  ditangkap journal/platform. Jangan log token, kata
  sandi, atau isi form pribadi.

## 7. Pekerjaan latar & pembayaran

Email/pengingat jangan dikirim di dalam request:
masukkan ke `stdlib::antrean` (persisten, coba ulang
eksponensial, dead-letter), proses pekerja terpisah
mengambilnya. Webhook pembayaran verifikasi
`stdlib::webhook` atas body mentah + kunci lingkungan,
lalu tetap idempoten (catat kunci idempotensi, cocokkan
jumlah/referensi) — detail di [PRODUKSI.md](PRODUKSI.md)
dan contoh rangkaian `examples/produksi.dzeck`.

## 8. Daftar periksa sebelum diumumkan

- [ ] Tes hijau di commit yang dideploy
      (`template-test.sh` + tes program Anda).
- [ ] Token/kunci produksi acak, bukan contoh;
      rahasia tidak ada di git/log/chat.
- [ ] HTTPS jalan, HTTP mengalih ke HTTPS,
      `pakai_csrf_aman()` menyala sesudahnya.
- [ ] Proses restart otomatis (systemd/platform),
      jalan sebagai user terbatas.
- [ ] Basis data di volume/direktori persisten,
      backup terjadwal + restore pernah diuji.
- [ ] `/healthz` dipantau dari luar; alert sampai ke
      manusia.
- [ ] Uji beban sederhana (request paralel) lolos
      tanpa crash; tahu batas serial template.
- [ ] Rollback jelas: binary + basis data versi
      sebelumnya bisa dipasang lagi dalam hitungan
      menit.

## Batas jujur panduan ini

Belum ada: deploy satu perintah resmi DZECK, orkestrasi
multi-server, session/cache terdistribusi, atau bukti
jalan di Windows/macOS/ARM asli. Yang ada dan teruji:
satu binary Linux x86-64, SQLite satu server, modul
produksi di [PRODUKSI.md](PRODUKSI.md), dan template
yang dibuktikan `scripts/template-test.sh`. Di luar itu
adalah pekerjaan berikutnya, bukan klaim.
