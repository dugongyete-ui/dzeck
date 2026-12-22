# Template Blog DZECK

Blog satu berkas: daftar artikel di `/`, isi artikel di
`/artikel/[slug]`, dan daftar artikel sebagai JSON di
`/api/artikel`. Artikel disimpan di kode, jadi langsung
jalan tanpa database.

## 1. Salin

Dari akar repo DZECK, salin folder ini jadi proyek Anda
(nama folder bebas):

```sh
cp -r templates/blog ~/proyek-saya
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
    sh scripts/rantai-dzeck.sh templates/blog/main.dzeck blog
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh` dari repo, lihat `docs/MULAI.md`)? Dari
dalam folder salinan cukup:

```sh
dzeckc main.dzeck -o blog
```

Belum terpasang, tapi repo DZECK ada di komputer? Arahkan
rantai ke repo itu (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck blog
```

## 3. Jalankan

```sh
./blog 8080
```

Buka http://127.0.0.1:8080/, klik judul artikel untuk
membaca isinya. Berhenti dengan Ctrl+C.

```sh
curl http://127.0.0.1:8080/api/artikel
curl http://127.0.0.1:8080/artikel/halo-dunia
```

## 4. Ubah apa

- **Tulis artikel Anda** di fungsi `artikel()` pada
  `main.dzeck` (ditandai `TULISAN ANDA DI SINI`): tambah
  satu blok `Artikel { ... }` per tulisan. `slug` adalah
  alamatnya (`/artikel/<slug>`): huruf kecil dan tanda
  hubung saja, tanpa spasi, dan jangan diganti sesudah
  dibagikan. Artikel tampil sesuai urutan daftar.
- Nama blog dan tampilan: fungsi `beranda()` dan
  `halaman()` (CSS di sana).
- Halaman tambahan (mis. `/tentang`): buat fungsi handler
  baru lalu daftarkan `app.get("/tentang", tentang);` di
  `handler()`.

Sesudah mengubah artikel, bangun ulang (langkah 2) dan
jalankan lagi — artikel ikut terkompilasi ke executable.

## Batas

- Artikel di kode: mengubah tulisan = bangun ulang, dan
  belum ada editor/komentar/pencarian. Blog dengan database
  SQLite, chat, dan pencarian: `examples/situs_lengkap/`.
- Isi artikel teks polos (satu paragraf); HTML di isi
  ditampilkan apa adanya sebagai teks (di-escape), bukan
  dijalankan.
