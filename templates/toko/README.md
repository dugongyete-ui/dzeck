# Template Toko DZECK

Toko satu berkas: daftar produk, tombol "Tambah ke
keranjang", halaman keranjang dengan total harga, dan API
JSON. Keranjang disimpan di cookie browser pengunjung
(`id:jumlah`), form dilindungi CSRF.

## 1. Salin

Dari akar repo DZECK, salin folder ini jadi proyek Anda
(nama folder bebas):

```sh
cp -r templates/toko ~/proyek-saya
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
    sh scripts/rantai-dzeck.sh templates/toko/main.dzeck toko
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh` dari repo, lihat `docs/MULAI.md`)? Dari
dalam folder salinan cukup:

```sh
dzeckc main.dzeck -o toko
```

Belum terpasang, tapi repo DZECK ada di komputer? Arahkan
rantai ke repo itu (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck toko
```

## 3. Jalankan

```sh
./toko 8080
```

Buka http://127.0.0.1:8080/, klik "Tambah ke keranjang",
lihat totalnya di halaman keranjang. Berhenti dengan Ctrl+C.

```sh
curl http://127.0.0.1:8080/api/produk
```

## 4. Ubah apa

- **Produk Anda** di fungsi `produk()` pada `main.dzeck`
  (ditandai `PRODUK ANDA DI SINI`): tambah satu blok
  `Produk { ... }` per barang. `harga` rupiah penuh tanpa
  titik/koma (`15000` tampil sebagai Rp15.000). `id` harus
  unik dan jangan diganti-ganti, karena cookie keranjang
  pengunjung menyimpannya.
- Nama toko dan tampilan: fungsi `beranda()` dan
  `halaman()` (CSS di sana).
- Format harga: fungsi `rupiah()`.

Sesudah mengubah produk, bangun ulang (langkah 2) dan
jalankan lagi.

## Batas

- Belum ada checkout/pembayaran, stok, atau akun: keranjang
  hanya di cookie, hilang bila cookie dihapus. Toko
  sungguhan dengan SQLite, stok, dan pesanan tercatat:
  `examples/toko/`; gabungan blog+toko+chat:
  `examples/situs_lengkap/`.
- Harga dihitung ulang dari daftar produk di kode, jadi
  pengunjung tidak bisa mengubah harga lewat cookie.
