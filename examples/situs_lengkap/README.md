# Situs Lengkap DZECK — Blog + Toko + Chat

Satu binary berisi blog, ecommerce, chat, dan pencarian
dokumentasi, di atas `stdlib::kerangka` + `stdlib::komponen`
(template komponen & aksesibilitas) + `stdlib::i18n`
(Indonesia/Inggris) + `stdlib::cari_dok` (indeks pencarian) +
server produksi + SQLite. Panduan lengkap: `docs/SITUS.md`.

```sh
# dari akar repo
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh examples/situs_lengkap/main.dzeck situs_lengkap
./situs_lengkap 18080   # http://127.0.0.1:18080/
```

Coba: `/` (blog), `/toko` lalu tambah keranjang dan checkout,
`/chat` kirim pesan, `/cari?q=komponen`, ganti bahasa dengan
`?lang=en` atau header `Accept-Language: en`.

Env: `DZECK_SITUS_DB` (bawaan `situs_lengkap.db`), `DZECK_RATE`,
`PORT`. Tes otomatis: `scripts/situs-test.sh`.
