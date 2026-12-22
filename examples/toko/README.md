# Toko DZECK — contoh proyek nyata

Website toko lengkap dalam **satu berkas DZECK**
([`main.dzeck`](main.dzeck)), dikompilasi menjadi satu
binary oleh rantai DZECK sendiri (tanpa `cc`, tanpa
framework luar):

- **Produk** dari SQLite (seed: Kopi Tubruk, Teh Manis,
  Roti Bakar), halaman SSR + detail + API JSON.
- **Keranjang** melekat pada session persisten
  (`stdlib::session`, cookie `sesi` HttpOnly): bertahan
  sesudah server restart, terpisah antar pengunjung.
  Kunci keranjang di basis data adalah SHA-256 token,
  bukan token mentahnya.
- **Checkout** form nama/alamat/telepon dengan validasi;
  pesanan + itemnya dicatat ke SQLite, stok dikurangi,
  keranjang dikosongkan, halaman konfirmasi menampilkan
  nomor pesanan dan total. Masukan pengguna di-escape
  HTML dan SQL-nya ter-escape.

## Bangun dan jalankan

Dari akar repo:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh examples/toko/main.dzeck toko
./toko 18080
# buka http://127.0.0.1:18080/
```

Sesudah memasang DZECK lewat `install.sh`, cukup:

```sh
dzeckc ~/.local/dzeck/examples/toko/main.dzeck -o /tmp/toko
/tmp/toko 18080
```

Env: `DZECK_TOKO_DB` (berkas SQLite, bawaan `toko.db`),
`DZECK_SESI_TTL` (umur session detik, bawaan 86400),
`DZECK_RATE` (batas request/menit per IP, bawaan 600),
`PORT` (port bila argumen kosong).

## Rute

| Metode | Rute | Keterangan |
|--------|------|------------|
| GET | `/` | Daftar produk + form tambah ke keranjang |
| GET | `/produk/[id]` | Detail produk (404 bila tidak ada) |
| GET | `/api/produk` | Daftar produk JSON |
| POST | `/keranjang/tambah` | Form `id`, `jumlah` → 302 `/keranjang` |
| GET | `/keranjang` | Isi keranjang session + total |
| POST | `/keranjang/hapus` | Form `id` → 302 `/keranjang` |
| GET | `/api/keranjang` | Isi keranjang JSON |
| GET | `/checkout` | Form nama/alamat/telepon + ringkasan |
| POST | `/checkout` | Simpan pesanan, kurangi stok, konfirmasi |

## Tes

```sh
sh scripts/toko-test.sh
```

Membangun toko lewat rantai DZECK, menjalankannya, lalu
menguji dengan curl + cookie jar: produk, keranjang dua
session terisolasi, validasi jumlah/stok, checkout gagal
dan berhasil, escape HTML, stok berkurang.

## Batas jujur

Contoh ini **belum** punya login/akun, pembayaran, ongkir,
atau halaman admin; checkout mencatat pesanan berstatus
`baru` saja. Handler terserialisasi satu mutex global demi
keamanan buffer hasil `sqlite_exec` (koneksi tetap diterima
concurrent oleh `stdlib::server`). Token session di tabel
`sesi` disimpan apa adanya oleh `stdlib::session` —
lindungi berkas `toko.db` seperti berkas rahasia. Ini fase
37 di [docs/FASE_100.md](../../docs/FASE_100.md).
