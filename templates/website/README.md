# Template Website DZECK

Website satu berkas: halaman beranda + tentang, API JSON,
dan form sapaan yang dilindungi CSRF. Dibangun di atas
`stdlib::kerangka` (routing, form, cookie, header keamanan).

## 1. Salin

Dari akar repo DZECK, salin folder ini jadi proyek Anda
(nama folder bebas):

```sh
cp -r templates/website ~/proyek-saya
cd ~/proyek-saya
```

Isinya hanya `main.dzeck` (seluruh program) dan README ini.
Tidak ada dependensi lain selain stdlib DZECK.

## 2. Bangun (dari akar repo DZECK)

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/website/main.dzeck website
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh` dari repo, lihat `docs/MULAI.md`)? Dari
dalam folder salinan cukup:

```sh
dzeckc main.dzeck -o website
```

Belum terpasang, tapi repo DZECK ada di komputer? Arahkan
rantai ke repo itu (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck website
```

## 3. Jalankan

```sh
./website 8080
```

Buka http://127.0.0.1:8080/ di browser. Berhenti dengan
Ctrl+C. Port bisa diganti angka lain, atau lewat env
`PORT=9000 ./website`.

Coba API-nya dari terminal lain:

```sh
curl http://127.0.0.1:8080/api/halo
curl "http://127.0.0.1:8080/api/sapa?nama=Budi"
```

## 4. Ubah apa

Semua di `main.dzeck`, tiap fungsi satu rute:

- Teks beranda dan form: fungsi `beranda()`.
- Halaman tentang: fungsi `tentang()`.
- API baru: buat fungsi seperti `api_halo()`, lalu daftarkan
  satu baris `app.get("/api/...", fungsi_anda);` di
  `handler()` paling bawah.
- Form POST baru: buat fungsi seperti `kirim()`, daftarkan
  `app.post(...)`, dan jangan lupa `kerangka::csrf_field(token)`
  di dalam form HTML-nya (tanpa itu POST ditolak 403).
- Tampilan semua halaman: fungsi `halaman()` (CSS di sana).
- Tampilkan teks dari pengunjung selalu lewat
  `kerangka::escape_html(...)` supaya HTML mereka tidak
  dijalankan browser orang lain.

## Batas

- Form hanya menampilkan pesan kembali, belum disimpan.
  Simpan ke SQLite: lihat `examples/situs_lengkap/` dan
  `stdlib::db`. Contoh lebih besar: `examples/website.dzeck`.
- Server bawaan `http_serve` sederhana (satu request per
  koneksi); untuk produksi lihat `stdlib::server` dan
  `docs/PRODUKSI.md`.
