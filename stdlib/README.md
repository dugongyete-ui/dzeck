# stdlib DZECK

Pustaka standar sebagai kode `.dzeck` murni di atas builtin inti.
Builtin inti (print, berkas, parse, JSON, dan kawan-kawan) tetap
runtime assembly di compiler; berkas di folder ini adalah lapisan
DZECK di atasnya, bukan penggantinya.

## Pakai

```dzeck
use stdlib::teks;
use stdlib::daftar;
use stdlib::matematika;

fn main() {
    let s: String = "DZECK";
    println(teks::balik(&s));
    let v: Vec<i64> = [10, 20, 12];
    println(daftar::jumlah(&v));
    println(matematika::faktorial(5));
}
```

Satu item juga bisa diimpor langsung: `use stdlib::teks::balik;`
lalu panggil `balik(&s)` tanpa awalan modul.

Compiler DZECK (`selfhost/dzeckc.dzeck`) mencari
`stdlib/<modul>.dzeck` berurutan di: `$DZECK_STDLIB`, `./stdlib`,
`<dir berkas sumber>/stdlib`, `<dir berkas sumber>/../stdlib`,
`<dir executable>/stdlib`, `<dir executable>/../stdlib`.
Bila tidak ketemu, kompilasi berhenti dengan pesan error yang
menyebut jalur-jalur itu.

## Modul

- `teks.dzeck` — `balik`, `hitung_kata`, `hitung_huruf`,
  `pad_kiri`, `pad_kanan`, `ulangi`.
- `daftar.dzeck` — `jumlah`, `rata_rata`, `maks`, `min`,
  `saring_genap`, `saring_ganjil`, `urutkan` untuk `Vec<i64>`.
- `matematika.dzeck` — `faktorial`, `fib`, `gcd`, `pangkat`,
  `prima`.
- `json.dzeck` — parser + serializer JSON penuh: `parse`, `valid`,
  `field`, `indeks`, `panjang`, `kunci`, `sebagai_teks/angka/
  bulat/bool`, `stringify`, konstruktor `dari_teks/dari_bulat/
  dari_angka/dari_bool`, `array_kosong/objek_kosong`,
  `tambah_array/tambah_field`. Angka disimpan sebagai teks
  literal agar bilangan bulat besar tidak kehilangan presisi.
- `http.dzeck` — HTTP terstruktur: `parse` request menjadi
  `Permintaan` (method/path/query/versi/header/body),
  `query_param`, `form_param`, `cookie`, `header`, `url_encode`,
  `url_decode`, `respon_json/teks/html`, dan client `http_get`/
  `http_post`, `https_get`/`https_post` terverifikasi, dan
  `kirim_dengan_header` (mis. Authorization Bearer) dengan
  `status_dari_respons`/`body_dari_respons`.

- `sha256.dzeck` — SHA-256 murni DZECK: `hex(teks)` 64 digit
  heksadesimal. Aritmetika per bit (tanpa operator bitwise),
  benar tetapi tidak cepat untuk payload megabita.
- `dok.dzeck` — dokumentasi HTML otomatis dari komentar `///`
  + tanda tangan `pub fn/struct/enum/const`: `html_paket`,
  `html_sumber`, `escape_html`. Dipakai `tools/doc.dzeck` dan
  registry `/dok/<pemilik>/<paket>`.
- `kerangka.dzeck` — framework web seperti Next.js: routing pola
  `/produk/[id]` dan `/api/[...sisa]`, middleware, template SSR
  `{{nama}}`/`{{#daftar}}{{.}}{{/daftar}}`, respons
  html/json/teks/alih, 404/405/500 berbahasa Indonesia.

Contoh backend lengkap: `examples/backend.dzeck` (API JSON produk
di atas SQLite). Tesnya: `sh scripts/backend-test.sh`.
Contoh situs framework: `examples/situs/` (routing berbasis
berkas `app/`, alat `tools/kerangka.dzeck` mode buat/bangun/dev).
Tutorialnya: `docs/TUTORIAL_KERANGKA.md`, tesnya:
`sh scripts/kerangka-test.sh`.
