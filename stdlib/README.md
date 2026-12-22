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
  `status_dari_respons`/`body_dari_respons`. Client HTTPS
  menghormati proxy env `https_proxy`/`HTTPS_PROXY` (lalu
  `http_proxy`/`HTTP_PROXY`) format `http://user:pass@host:port`
  lewat CONNECT tunnel + Proxy-Authorization Basic, dengan
  `no_proxy`/`NO_PROXY` untuk melewati proxy.

- `jembatan.dzeck` — jembatan runtime diperluas:
  `perl_eval`/`perl_eval_arg`/`perl_eval_json`,
  `python_eval_arg`/`js_eval_arg` (variabel `arg`),
  `python_eval_json`/`js_eval_json`, `shell_eval`,
  `runtime_eval(bahasa, kode)`, `runtime_daftar`. Terbukti
  Python/Node/Perl/shell; Java/.NET menunggu interpreter-nya.
  Contoh: `examples/jembatan_runtime2.dzeck`.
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
- `saluran.dzeck` — channel antar-thread nilai `i64` dengan
  pthread mutex/cond per saluran lewat FFI (mutex global
  builtin tidak cukup): `buat(kapasitas)` (kapasitas > 0
  terbatas dan `kirim` memblokir bila penuh; <= 0 tidak
  terbatas dan tumbuh), `kirim`/`coba_kirim`,
  `terima`/`coba_terima` (`Option<i64>`, `None` = ditutup dan
  kosong), `tutup` (idempoten, membangunkan yang terblokir,
  sisa antrean tetap dikuras), `panjang`/`kapasitas`/
  `tertutup`, `bebas`, dan `paket_*` untuk membungkus
  (saluran, nilai) jadi satu argumen `i64` thread. Handle
  saluran adalah `i64`. Contoh: `examples/saluran.dzeck`
  (4 produsen, total 500500).
- `kolam.dzeck` — thread pool di atas `saluran`:
  `buat(jumlah_pekerja, kapasitas_antrean, fungsi)` dengan
  fungsi `fn(i64) -> i64`, `kirim_tugas`, `ambil_hasil`/
  `coba_ambil_hasil` (urutan hasil = urutan selesai, bukan
  urutan kirim), `jumlah_pekerja`, `tutup` (menunggu antrean
  habis dan pekerja selesai), `bebas`. Saluran hasil tidak
  terbatas supaya pekerja tidak terblokir mengirim hasil.
  Contoh: `examples/kolam.dzeck` (kuadrat 1..100, total
  338350). Tes saluran+kolam+async: `sh scripts/async-test.sh`.

Contoh backend lengkap: `examples/backend.dzeck` (API JSON produk
di atas SQLite). Tesnya: `sh scripts/backend-test.sh`.
Contoh situs framework: `examples/situs/` (routing berbasis
berkas `app/`, alat `tools/kerangka.dzeck` mode buat/bangun/dev).
Tutorialnya: `docs/TUTORIAL_KERANGKA.md`, tesnya:
`sh scripts/kerangka-test.sh`.
