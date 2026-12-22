# Template Game Ular DZECK (terminal)

Game ular di terminal di atas `stdlib::tui`: makan `*`
skor +10 dan badan bertambah, tabrak dinding/badan sendiri
= mati. Logika permainan terpisah dari gambar/input, jadi
gampang diubah dan diuji.

## 1. Salin

Dari akar repo DZECK, salin folder ini jadi proyek Anda
(nama folder bebas):

```sh
cp -r templates/game-ular ~/proyek-saya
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
    sh scripts/rantai-dzeck.sh templates/game-ular/main.dzeck game-ular
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh` dari repo, lihat `docs/MULAI.md`)? Dari
dalam folder salinan cukup:

```sh
dzeckc main.dzeck -o game-ular
```

Belum terpasang, tapi repo DZECK ada di komputer? Arahkan
rantai ke repo itu (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck game-ular
```

## 3. Jalankan

```sh
./game-ular            # main: panah/WASD bergerak, q keluar
./game-ular --demo     # demo otomatis, tanpa terminal
./game-ular --uji      # uji logika (exit non-nol bila gagal)
./game-ular --bantuan
```

Mode main perlu terminal sungguhan (TTY) sekurang-kurangnya
20x10. `--demo` mencetak tiga bingkai teks dan ringkasan
`demo: skor=10 panjang=4 ...`, cocok untuk membuktikan game
jalan di server/CI tanpa layar.

## 4. Ubah apa

Semua di `main.dzeck`:

- Kecepatan ular: angka `150` (ms per langkah) di
  `main_interaktif()` — kecilkan supaya lebih cepat.
- Skor per makanan: `self.skor + 10` di `melangkah()`.
- Ukuran papan maksimum: `40` dan `20` di
  `main_interaktif()`.
- Warna/simbol kepala, badan, makanan: fungsi `gambar()`
  (`@`, `o`, `*`, kode warna ANSI seperti `"1;32"`).
- Aturan baru (mis. rintangan): ubah `melangkah()` lalu
  tambah kasus di `uji()` supaya tetap terbukti.

## Batas

- Terminal saja, bukan jendela grafis; untuk jendela pakai
  template `game-2d`. Versi contoh lengkap dengan uji lebih
  banyak: `examples/ular.dzeck`.
- Skor tidak disimpan sesudah permainan selesai.
