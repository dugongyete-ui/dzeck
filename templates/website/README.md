# Template website DZECK (struktur `app/`)

Website umum bersih berstruktur terpecah seperti Next.js,
dikompilasi menjadi satu executable oleh rantai DZECK
tanpa cc:

```
dzeck.toml               konfigurasi proyek ([web] csrf dll)
app/
  layout.dzeck           pembungkus semua halaman:
                         pub fn layout(judul, isi) -> String
  page.dzeck             GET / (beranda)
  tentang/page.dzeck     GET /tentang
  api/route.dzeck        GET /api (indeks API JSON)
  api/halo/route.dzeck   GET /api/halo
  api/sapa/route.dzeck   GET /api/sapa?nama=Budi
  kirim/route.dzeck      POST /kirim (form, CSRF)
```

Halaman baru = folder baru berisi `page.dzeck`
(`app/kontak/page.dzeck` -> `/kontak`); API baru =
`app/api/<nama>/route.dzeck`; metode ditulis komentar
`// metode: POST` di atas berkas (bawaan GET). Handler:

```dzeck
use stdlib::kerangka;

pub fn tangani(ctx: kerangka::Konteks) -> String {
    let isi: String = "<h1>Halo</h1>";
    return layout("Judul tab", isi);
}
```

`ctx` berisi metode/path/query/header/body; bantuannya:
`kerangka::html/json/teks(status, ...)`,
`kerangka::query(&ctx, "nama")`, `kerangka::form(&ctx, "nama")`,
`kerangka::escape_html(...)`, segmen dinamis
`app/produk/[id]/page.dzeck` + `kerangka::param(&ctx, "id")`.

SSE/streaming satu port tanpa `main.dzeck` kustom: buat
`app/api/aliran/route.dzeck` ber-handler aliran
(menggantikan/menemani `tangani`):

```dzeck
// metode: GET POST
use stdlib::kerangka;
use stdlib::server;

pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "pesan", "{\"ke\":1}", 1);
    server::aliran_sse(h, "selesai", "{}", 2);
    server::aliran_selesai(h);
    return true;
}
```

Generator mendaftarkannya dan entry hasil generate
melayani rute biasa + SSE di port yang sama
(`server::layani_aliran`, konkuren). Kembali `false`
tanpa `aliran_mulai` meneruskan ke `tangani`/404/405;
middleware + CSRF yang sama berlaku.

## Jalankan

```sh
dzeck dev        # Preview: http://localhost:3000
                 # hot reload + overlay galat otomatis
dzeck dev --senyap          # tanpa log request
dzeck bangun     # executable produksi ./<nama-proyek>
dzeck doctor     # periksa rantai/stdlib/port
dzeck service semua   # unit systemd + Dockerfile/compose
dzeck tunnel 3000     # bagikan preview (docs/TUNNEL.md)
dzeck deploy          # platform lokal/self-host (docs/DEPLOY.md)
```

Ubah berkas mana pun di `app/` lalu simpan: server
dibangun ulang dan browser me-refresh sendiri; galat
kompilasi tampil sebagai overlay di browser. Berkas
`rute.dzeck`/`entry.dzeck` dibangkitkan alat — jangan
disunting. Panduan lengkap: `docs/PREVIEW.md` di repo
DZECK. Proyek lama satu berkas `main.dzeck` tetap
didukung `dzeck dev`/`bangun`, template ini saja yang
kini berstruktur `app/` sebagai bawaan.

Tanpa installer, dari akar repo DZECK bangun lewat rantai
DZECK (`scripts/rantai-dzeck.sh`): bangun `tools/kerangka.dzeck`
lalu `kerangka bangun templates/website /tmp/website`
dengan env `DZECKC_DZECK`/`ASM_DZECK`/`LINK_DZECK`/
`DZECK_STDLIB` menunjuk bootstrap + stdlib repo.
