# Template Game 2D DZECK (jendela SDL2)

Game paddle + bola memantul di jendela SDL2: gerakkan
paddle dengan panah atas/bawah, pantulkan bola untuk skor
+1, bola lewat paddle berarti gagal +1. Skor digambar
sebagai deretan kotak putih di atas (stdlib SDL belum
punya teks). Logika terpisah dari gambar, jadi bisa diuji
tanpa jendela.

Syarat mode main/demo berjendela: libSDL2 terpasang.
Ubuntu/Debian: `sudo apt install libsdl2-2.0-0`.
`--uji` tidak perlu SDL2 sama sekali.

## 1. Salin

Dari akar repo DZECK, salin folder ini jadi proyek Anda
(nama folder bebas):

```sh
cp -r templates/game-2d ~/proyek-saya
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
    sh scripts/rantai-dzeck.sh templates/game-2d/main.dzeck game-2d
```

Sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh` dari repo, lihat `docs/MULAI.md`)? Dari
dalam folder salinan cukup:

```sh
dzeckc main.dzeck -o game-2d
```

Belum terpasang, tapi repo DZECK ada di komputer? Arahkan
rantai ke repo itu (ganti path-nya):

```sh
DZECK_REPO=$HOME/dzeck
DZECKC_DZECK=$DZECK_REPO/bootstrap/dzeckc-dzeck \
ASM_DZECK=$DZECK_REPO/bootstrap/asm-dzeck \
LINK_DZECK=$DZECK_REPO/bootstrap/link-dzeck \
DZECK_STDLIB=$DZECK_REPO/stdlib \
    sh $DZECK_REPO/scripts/rantai-dzeck.sh main.dzeck game-2d
```

## 3. Jalankan

```sh
./game-2d            # main: panah atas/bawah, q/Esc keluar
./game-2d --demo     # 240 bingkai otomatis, paddle sendiri
./game-2d --uji      # uji logika (exit non-nol bila gagal)
./game-2d --bantuan
```

Tanpa layar (server/CI) demo tetap jalan headless:

```sh
SDL_VIDEODRIVER=dummy ./game-2d --demo
# demo: bingkai=240 skor=1 gagal=0 gambar-ok=true jendela=640x480
```

Tanpa libSDL2, `--demo` menjalankan logikanya saja dan
mencetak peringatan (`gambar-ok=false`); mode main berhenti
dengan pesan galat yang menjelaskan cara memasang SDL2.

## 4. Ubah apa

Semua di `main.dzeck`:

- Ukuran jendela, paddle, bola, kecepatan awal: fungsi
  `permainan_baru()`.
- Aturan pantul/skor/gagal: fungsi `langkah()`.
- Kecepatan paddle pemain: angka `8` di `interaktif()`;
  kepintaran paddle otomatis demo: `paddle_otomatis()`.
- Warna latar/paddle/bola: fungsi `gambar()`.
- Aturan baru: ubah logika lalu tambah kasus di `uji()`.

## Batas

- Gambar kotak/garis/titik saja (belum ada gambar sprite
  atau teks di jendela; skor akhir dicetak di terminal).
  Contoh jendela dasar: `examples/jendela_sdl.dzeck`.
- Satu pemain, satu bola; belum ada suara.
