# Mulai DZECK — panduan orang awam

Panduan ini untuk yang baru pertama kali memakai DZECK:
pasang di Linux, buat website pertama, buat game pertama,
lalu ubah sesuka hati. Semua perintah bisa disalin persis.
Template siap pakai ada di folder [`templates/`](../templates/).

DZECK adalah bahasa pemrograman yang compiler, standard
library, dan tools-nya ditulis dalam DZECK sendiri. Program
Anda dikompilasi menjadi satu executable oleh rantai DZECK
(compiler + assembler + linker DZECK), tanpa `cc`/gcc.

## 1. Pasang di Linux

Syarat: Linux x86-64 (glibc). Di Windows pakai WSL2
(Ubuntu); macOS/ARM64 belum terbukti — lihat
`docs/TERMUX_ARM64.md` dan `packaging/`.

Cara paling gampang, dari folder repo DZECK yang sudah
diunduh/diekstrak:

```sh
sh install.sh
```

Ini memasang DZECK ke `~/.local/dzeck` (tanpa sudo, tanpa
Rust, tanpa cc) dan menambahkan `~/.local/dzeck/bin` ke
PATH di `~/.profile`/`~/.bashrc`. Buka terminal baru, lalu
buktikan:

```sh
dzeck --help
dzeck template
```

Installer memasang dua perintah: `dzeck` (buat/dev/bangun
proyek, seperti `npx create-next-app`) dan `dzeckc`
(compiler satu berkas).

Belum punya repo? Unduh tarball rilis dari GitHub
(`dugongyete-ui/dzeck`, Releases), ekstrak, lalu
`sh install.sh` di dalamnya. Installer juga bisa jalan satu
perintah dari internet sesudah aset rilis terbit — rincian
dan pilihan kanal ada di kepala berkas `install.sh`.

Tanpa memasang apa pun pun bisa: semua template di panduan
ini dibangun langsung dari repo dengan rantai bootstrap
(`bootstrap/`), seperti perintah di langkah berikutnya.

Untuk game berjendela (template `game-2d`) pasang juga
SDL2 — Ubuntu/Debian:

```sh
sudo apt install libsdl2-2.0-0
```

## 2. Website pertama (dzeck new + dzeck dev)

Persis seperti `npx create-next-app` — tidak perlu clone
repo, template disalin dari instalasi DZECK:

```sh
dzeck new website-saya website
cd website-saya
dzeck dev
# Preview: http://localhost:3000
```

Buka URL Preview di browser: ada halaman beranda, halaman
`/tentang`, API di `/api` + `/api/halo`, dan form sapaan.
Struktur proyeknya terpecah seperti Next.js:
`app/page.dzeck` (beranda), `app/layout.dzeck` (pembungkus
semua halaman), `app/tentang/page.dzeck`,
`app/api/route.dzeck` (API), `dzeck.toml` (konfigurasi).
Ubah berkas mana pun lalu simpan — server dibangun ulang
dan browser me-refresh sendiri (hot reload); galat
kompilasi tampil sebagai overlay di browser. Berhenti
dengan Ctrl+C. Port lain: `dzeck dev 8080`, log request
dimatikan dengan `--senyap`. Produksi: `dzeck bangun`
menghasilkan executable `./website-saya`. Proyek lama satu
berkas `main.dzeck` tetap bisa `dzeck dev`/`bangun`.

Template lain tinggal diganti namanya: `blog`, `toko`,
`booking`, `game-ular`, `game-2d`, `gui-audio`, `android`
(lihat `dzeck template`).

Ubah website Anda: buka `app/page.dzeck`, ganti teksnya,
simpan — `dzeck dev` membangun ulang sendiri dan browser
me-refresh. Halaman baru = folder baru berisi `page.dzeck`
(mis. `app/kontak/page.dzeck` -> `/kontak`); API baru =
`app/api/<nama>/route.dzeck`. Penjelasan lengkap:
`templates/website/README.md`.

Template web lain, cara yang sama persis:

- `dzeck new blog-saya blog` — blog: daftar artikel +
  halaman detail per artikel + API JSON.
- `dzeck new toko-saya toko` — toko: produk + keranjang
  belanja + total harga + API JSON.
- `dzeck template` — daftar semua template.
- Android: `dzeck new create-app android`, lalu
  `dzeck dev` untuk preview dan `dzeck android` untuk
  APK ARM64. Panduan: `docs/ANDROID.md`.

## 3. Game pertama (template game-ular dan game-2d)

Game terminal, tidak perlu apa-apa selain terminal:

```sh
cp -r templates/game-ular ~/game-saya
cd ~/game-saya
dzeckc main.dzeck -o game-ular
./game-ular            # panah/WASD bergerak, q keluar
./game-ular --demo     # demo otomatis tanpa terminal
./game-ular --uji      # uji logika permainan
```

Game jendela 2D (perlu SDL2, lihat langkah 1):

```sh
cp -r templates/game-2d ~/game-2d-saya
cd ~/game-2d-saya
dzeckc main.dzeck -o game-2d
./game-2d              # panah atas/bawah, q/Esc keluar
SDL_VIDEODRIVER=dummy ./game-2d --demo   # demo tanpa layar
./game-2d --uji        # uji logika, tanpa SDL2 pun jalan
```

Ubah game Anda: kecepatan, skor, ukuran, dan warna semua
di `main.dzeck` dengan komentar penunjuknya; sesudah
mengubah aturan, jalankan `--uji` untuk membuktikan logika
tetap benar. Rincian: README di tiap folder template.

## 4. Struktur proyek

Satu template = satu folder kecil:

```text
website-saya/
├── main.dzeck    seluruh program Anda (satu berkas)
├── README.md     langkah bangun/jalan/ubah template ini
└── website       executable hasil bangun (dibuat dzeckc)
```

- `use stdlib::kerangka;` di atas `main.dzeck` artinya
  memakai library bawaan DZECK (di folder `stdlib/` repo,
  atau `~/.local/dzeck/stdlib` sesudah install). Library
  lain yang sering dipakai: `stdlib::tui` (terminal),
  `stdlib::sdl` (jendela), `stdlib::db` (SQLite),
  `stdlib::json`, `stdlib::http`. Daftar lengkap:
  `stdlib/README.md`.
- Program yang lebih besar boleh dipecah jadi beberapa
  berkas modul (`mod nama;` + `nama.dzeck` di folder yang
  sama); contohnya `examples/modul/`.
- Executable hasil bangun berdiri sendiri: salin berkas
  `website` ke komputer Linux x86-64 lain dan jalankan,
  tanpa perlu DZECK terpasang di sana (game-2d tetap perlu
  libSDL2 di komputer tujuan).

## 5. Perintah yang paling sering dipakai

```sh
# Bangun satu berkas jadi executable (DZECK terpasang)
dzeckc main.dzeck -o program
./program

# Bangun dari repo tanpa install (dari akar repo)
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/blog/main.dzeck blog
./blog 8080

# Buktikan semua template bangun + jalan (dari akar repo)
sh scripts/template-test.sh
```

## 6. Kalau mentok

- **`dzeckc: command not found`** — buka terminal baru
  sesudah `sh install.sh`, atau jalankan
  `export PATH="$HOME/.local/dzeck/bin:$PATH"`.
- **Port sudah dipakai** (server langsung berhenti) — ganti
  angka port: `./website 18080`, buka
  http://127.0.0.1:18080/.
- **Form ditolak 403** — form POST wajib memuat
  `kerangka::csrf_field(token)`; contohnya di template
  website/toko. Muat ulang halaman lalu kirim lagi.
- **Game ular menolak jalan** — mode main perlu terminal
  sungguhan minimal 20x10; untuk sekadar membuktikan jalan
  pakai `./game-ular --demo`.
- **Game 2D: "libSDL2 tidak ditemukan"** — pasang SDL2
  (langkah 1), atau pakai `./game-2d --uji` /
  `--demo` (demo jalan logika saja tanpa jendela).
- **Pesan galat compiler** — berbahasa Indonesia dan
  menunjuk barisnya; perbaiki baris itu lalu bangun ulang.

## 7. Langkah berikutnya

- Belajar bahasa: `docs/TUTORIAL.md`, contoh-contoh di
  `examples/` (mulai dari `hello.dzeck`, `fungsi.dzeck`,
  `website.dzeck`, `ular.dzeck`).
- Website lebih besar: `docs/TUTORIAL_KERANGKA.md`,
  `examples/situs_lengkap/` (blog + toko + chat + pencarian
  satu binary), `examples/toko/` (toko SQLite).
- Produksi/deploy: `docs/PRODUKSI.md`.
- Vibe coding dengan AI: tempel isi `llms.txt` ke AI
  favorit Anda dan minta ia menulis program DZECK.
