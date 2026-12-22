# Template gui-audio DZECK

Jendela SDL2 dengan teks HUD (font bitmap 5×7 bawaan
`stdlib::sdl`, tanpa berkas font/SDL_ttf) dan bunyi
sintesis `stdlib::audio`. Salin folder ini, ubah
judul/melodi/aturan skor, bangun, jalankan.

## Bangun

Dari akar repo DZECK:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/gui-audio/main.dzeck gui-audio
```

Bila folder sudah disalin keluar repo dan DZECK terpasang
(`sh install.sh`), cukup `dzeckc main.dzeck -o gui-audio`.

## Jalankan

```sh
./gui-audio            # interaktif: spasi = skor + bunyi, q keluar
./gui-audio --demo     # gambar HUD + putar melodi, lalu keluar
./gui-audio --uji      # uji logika tanpa SDL
```

Headless (CI/server tanpa layar/speaker):

```sh
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy ./gui-audio --demo
```

Syarat jendela/suara: libSDL2 (Ubuntu/Debian:
`sudo apt install libsdl2-2.0-0`). Tanpa SDL2 program
tetap termuat; mode interaktif/`--demo` berhenti dengan
galat Bahasa Indonesia, `--uji` tetap jalan.

## Yang diubah

- Judul/label/warna: `gambar()` di `main.dzeck`
  (`sdl::teks`, `sdl::teks_tengah`, `sdl::teks_latar`;
  huruf kecil digambar huruf besar, unicode jadi `?`).
- Melodi: `melodi_saya()` — notasi token seperti
  `"C4:1 E4:0.5 R:1 G4:2"` (angka = ketuk).
- Aturan skor/tombol: loop di `main()`.

Contoh lebih lengkap (tulis WAV, HUD skor):
[`examples/gui_audio.dzeck`](../../examples/gui_audio.dzeck).
Tes: `sh scripts/gui-audio-test.sh` dan
`sh scripts/template-test.sh`.
