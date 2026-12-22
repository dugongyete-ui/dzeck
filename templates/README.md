# Template DZECK siap pakai

Cara tercepat (seperti `npx create-next-app`, sesudah
`sh install.sh` memasang perintah `dzeck`):

```sh
dzeck new situs-saya
cd situs-saya
dzeck dev        # Preview: http://localhost:3000
dzeck bangun     # executable produksi
```

Atau salin satu folder manual, ubah isinya, bangun,
jalankan. Semua template 100% kode DZECK, dibangun rantai
DZECK tanpa cc, dan dibuktikan jalan oleh
`scripts/template-test.sh` + `scripts/buat-test.sh`.

| Template | Isi | Jalankan |
|---|---|---|
| [`website/`](website/) | halaman + API JSON + form (CSRF) | `./website 8080` lalu buka http://127.0.0.1:8080/ |
| [`blog/`](blog/) | daftar artikel + detail `/artikel/[slug]` + API | `./blog 8080` |
| [`toko/`](toko/) | produk + keranjang cookie + total + API | `./toko 8080` |
| [`booking/`](booking/) | SaaS mini reservasi: layanan + booking SQLite + kode/status/batal + API admin + health/metrics | `BOOKING_ADMIN_TOKEN=... ./booking 8080` |
| [`game-ular/`](game-ular/) | game ular terminal (TUI) | `./game-ular` (`--demo`/`--uji` tanpa terminal) |
| [`game-2d/`](game-2d/) | paddle + bola + skor di jendela SDL2 | `./game-2d` (`--demo` headless, `--uji` tanpa SDL) |
| [`gui-audio/`](gui-audio/) | jendela SDL2 + teks HUD + bunyi sintesis | `./gui-audio` (`--demo` headless, `--uji` tanpa SDL) |
| [`android/`](android/) | aplikasi Android ARM64 umum: preview website + WebView + server native DZECK | `dzeck new create-app android`, `dzeck dev`, `dzeck android` |

Android lengkap: [`docs/ANDROID.md`](../docs/ANDROID.md).
Panduan orang awam dari nol (install, website pertama, game
pertama): [`docs/MULAI.md`](../docs/MULAI.md). Membawa
template ke produksi (HTTPS, rahasia, backup, pantau):
[`docs/PANDUAN_PRODUKSI.md`](../docs/PANDUAN_PRODUKSI.md).

Cara bangun yang sama untuk semua template, dari akar repo:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh templates/website/main.dzeck website
./website 8080
```

Ganti `website` dengan nama template lain. Bila folder
template sudah disalin keluar repo dan DZECK sudah terpasang
(`sh install.sh`), cukup `dzeckc main.dzeck -o website`.
Rincian per template ada di README masing-masing.
