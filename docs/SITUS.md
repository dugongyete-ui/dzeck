# Situs DZECK: Komponen, i18n, Aksesibilitas, Pencarian

Batch situs/contoh menambahkan tiga modul standard library dan satu
contoh lengkap yang menggabungkan semuanya. Semuanya kode DZECK
murni di atas kerangka yang sudah ada; compiler tidak berubah.

| Modul | Isi |
|-------|-----|
| `stdlib/komponen.dzeck` | Template komponen bernama/bersarang, pembantu HTML semantik + ARIA, pemeriksa aksesibilitas heuristik |
| `stdlib/i18n.dzeck` | Kamus terjemahan + rantai cadangan, negosiasi `Accept-Language`, jamak, arah teks, format angka |
| `stdlib/cari_dok.dzeck` | Indeks pencarian dokumentasi berperingkat, ekspor JSON, saran kata mirip |
| `tools/indeks_dok.dzeck` | Bangkitkan `docs/indeks-cari.json` dari `docs/*.md`, cari dari terminal |
| `examples/situs_lengkap/` | Blog + toko (ecommerce) + chat + pencarian docs dalam satu binary |

Tes: `scripts/situs-test.sh` (logika ketiga modul + contoh jalan
lokal diuji curl + alat indeks + pemeriksaan aksesibilitas halaman
contoh dan `docs/index.html`).

## Template komponen (`stdlib::komponen`)

```dzeck
use stdlib::komponen;

let mut reg: komponen::Registri = komponen::baru();
reg.daftar("kartu",
    "<article class=\"kartu\"><h2>{{judul}}</h2>{{slot}}</article>");
reg.daftar("halaman", "<main>{{>kartu}}</main>");
let html: String = reg.render("halaman",
    ["judul=Halo <DZECK>"], "<p>Isi mentah tepercaya.</p>");
// <main><article class="kartu"><h2>Halo &lt;DZECK&gt;</h2><p>Isi mentah tepercaya.</p></article></main>
```

Sintaks templat:

- `{{kunci}}` — prop ter-escape HTML (aman untuk teks pemakai).
- `{{{kunci}}}` — prop mentah (hanya HTML tepercaya).
- `{{slot}}` — isi anak mentah dari pemanggil.
- `{{>nama}}` — komponen lain dari registri yang sama dengan prop
  dan slot yang sama; bersarang maksimal 8 tingkat (lebih dalam
  atau nama tak dikenal menghasilkan `""`, bukan rekursi tak
  berujung).

Prop diberikan sebagai `Vec<String>` `"kunci=nilai"` (nilai boleh
mengandung `=`). Kunci tak dikenal menghasilkan `""`.
`reg.punya(nama)` memeriksa keberadaan komponen dan
`reg.render_templat(templat, prop, slot)` me-render templat lepas
yang boleh memakai `{{>komponen}}`.

Ini melengkapi template SSR kerangka (`kerangka::render`, variabel
+ perulangan daftar): komponen untuk potongan UI yang dipakai
ulang, kerangka untuk halaman utuh dengan data daftar.

## Aksesibilitas (ARIA/semantik)

Pembantu komponen menghasilkan HTML yang benar sejak awal:

- `komponen::tata_letak(bahasa, arah, judul, nama_situs, nav_html, isi, teks_footer)`
  — dokumen lengkap: `lang`/`dir`, skip link "Lewati ke konten
  utama" ke `#konten`, landmark `<header>`/`<main id="konten" tabindex="-1">`/`<footer>`,
  gaya `:focus-visible` yang terlihat.
- `komponen::navigasi(label, ["Label|/url", ...], aktif)` —
  `<nav aria-label>` + `aria-current="page"` pada tautan aktif.
- `komponen::kartu(judul, href, isi)` — `<article>` + `<h2>`.
- `komponen::formulir_cari(aksi, label, nama_param, nilai, teks_tombol)`
  — `role="search"` + `<label for>` + `input type="search"`.
- `komponen::isian(id, label, tipe, nama, nilai, bantuan, galat)`
  — label eksplisit, bantuan/galat terhubung `aria-describedby`,
  galat menyalakan `aria-invalid="true"` + `role="alert"`.
- `komponen::peringatan(pesan)` (`role="alert"`),
  `komponen::status(pesan)` (`role="status"`, `aria-live="polite"`),
  `komponen::gambar(src, alt)` (alt wajib eksplisit; kosong hanya
  untuk dekoratif).

Halaman galat/redirect kerangka (302/403/404/405/500) kini juga
semantik: satu `<h1>`, landmark `<main id="konten">`, `lang="id"`,
viewport, dan `role="alert"` pada pesan 403/500.

`komponen::periksa_html(html) -> Vec<String>` memeriksa HTML jadi
dan mengembalikan masalah berbahasa Indonesia (kosong = lulus):
`lang` hilang, `<title>` hilang/kosong, jumlah `<h1>` bukan satu,
`<main>` hilang, `<img>` tanpa `alt`, `<input>` tanpa
label/`aria-label`, `<nav>` tanpa `aria-label`, tautan/tombol
tanpa teks atau `aria-label`, `tabindex` positif. Batas jujur:
ini heuristik, **bukan** pengganti audit WCAG/pembaca layar —
kontras warna, urutan fokus nyata, dan nama aksesibel hasil
gabungan CSS/JS tidak diperiksa.

## i18n (`stdlib::i18n`)

```dzeck
use stdlib::i18n;

let mut kamus: i18n::Kamus = i18n::baru("id");
kamus.tambah_dari_teks("id", "salam=Halo, {0}!\n");
kamus.tambah_dari_teks("en", "salam=Hello, {0}!\n");
let bahasa: String = i18n::negosiasi_bahasa(
    kerangka::header(&ctx, "accept-language"), ["id", "en"], "id");
println(kamus.tf(bahasa, "salam", ["DZECK"]));
```

- Rantai cadangan `t(bahasa, kunci)`: bahasa persis (`en-US`) →
  bahasa dasar (`en`) → bahasa bawaan kamus → kunci itu sendiri
  (teks belum diterjemahkan terlihat, bukan kosong).
- `tf(...)` mengganti penanda `{0}`, `{1}`, ... dengan argumen.
- `tambah_dari_teks(bahasa, isi)` memuat format `kunci=nilai` per
  baris (`#` komentar, `\n` di nilai menjadi baris baru), cocok
  untuk berkas locale yang dibaca pemanggil dengan `read_file`.
- `negosiasi_bahasa(header, tersedia, bawaan)` memilih dari
  `Accept-Language` menurut nilai `q` tertinggi; `*` memilih
  bawaan; wilayah dicocokkan ke bahasa dasarnya.
- `arah(bahasa)` → `"rtl"` untuk ar/he/fa/ur, selain itu `"ltr"`
  (atribut `dir=`); `nama_bahasa(kode)` nama dalam bahasanya
  sendiri untuk pemilih bahasa.
- `kategori_jamak`/`bentuk_jamak`: kategori CLDR `one`/`other`
  (id/ms/zh/ja/ko/vi/th selalu `other`; en dsb. `one` hanya tepat
  1). Batas: bahasa berkategori `few`/`many` belum.
- `format_angka(bahasa, nilai)`: pemisah ribuan setempat
  (`1.234.567` untuk id, `1,234,567` untuk en). Tanggal/kalender
  ada di `stdlib::waktu`.

## Pencarian dokumentasi (`stdlib::cari_dok`)

```dzeck
use stdlib::cari_dok;

let mut indeks: cari_dok::Indeks = cari_dok::baru();
indeks.tambah_markdown("Tutorial", "TUTORIAL.md", isi_markdown);
let hasil: Vec<cari_dok::Hasil> = indeks.cari("fungsi", 10);
// hasil[0].judul / .url / .skor / .cuplikan
let json_statis: String = indeks.indeks_json();
let json_hasil: String = indeks.cari_json("fungsi", 10);
```

Peringkat: kata kueri di judul bernilai 5, di isi 1 per kemunculan
(maks 5 per kata), awalan kata (kueri ≥ 3 huruf, `fung` →
`fungsi`) bernilai setengah, frasa persis kueri multi-kata bonus
besar. Kata henti Indonesia/Inggris diabaikan kecuali kueri hanya
berisi kata henti. Urutan deterministik: skor menurun, lalu judul
menaik. `saran(kueri)` memberi kata mirip (awalan/jarak sunting 1)
untuk halaman "tidak ditemukan, maksud Anda ...?".

Batas jujur: indeks di memori (dibangun ulang tiap proses mulai;
untuk situs statis ekspor `indeks_json()` sebagai berkas), tanpa
stemming morfologi Indonesia (`mengompilasi` tidak cocok
`kompilasi` kecuali awalan).

### Indeks di situs/docs

`docs/indeks-cari.json` dibangkitkan dari Markdown sungguhan dan
dimuat `docs/index.html` untuk pencarian sisi klien (form
`role="search"` + hasil `aria-live`):

```sh
# bangun alatnya sekali lewat rantai DZECK, lalu DARI DALAM
# docs/ agar url entri relatif terhadap docs/index.html
# ("TERMUX.md", bukan "docs/TERMUX.md" yang tautannya rusak):
(cd docs && indeks_dok buat indeks-cari.json *.md)
indeks_dok cari "template komponen" docs/*.md
```

Daftar berkas diberikan pemanggil (glob shell) karena bahasa
belum punya builtin daftar direktori. Bangkitkan ulang indeks
setiap dokumentasi berubah — indeks mencakup **semua**
`docs/*.md` (32 halaman per 2026-12-22, termasuk `MEDIA`,
`MULAI`, `TERMUX`, `TERMUX_ARM64`, `KEAMANAN` yang sebelumnya
tertinggal); `scripts/audit-keamanan.sh` gagal bila ada
dokumen yang hilang dari indeks, dan `scripts/situs-test.sh`
memeriksa indeks yang ter-commit memuat halaman utama dan
JSON-nya sah.

Pencarian sisi klien di `docs/index.html` meniru peringkat
`stdlib::cari_dok`: judul > isi, awalan kata (kueri ≥ 3
huruf) setengah nilai, bonus frasa persis multi-kata, kata
henti Indonesia/Inggris diabaikan, urutan deterministik
(skor menurun lalu judul menaik), saran kata mirip
(awalan/jarak sunting 1) bila tidak ada hasil, hasil
langsung saat mengetik, dan kueri tersimpan di `?q=` agar
bisa dibagikan. Batasnya sama: tanpa stemming morfologi
Indonesia.

## Contoh lengkap: blog + toko + chat

`examples/situs_lengkap/main.dzeck` satu binary berisi:

- **Blog**: `GET /` daftar artikel SSR dari SQLite,
  `GET /artikel/[slug]`, `GET /api/artikel`.
- **Ecommerce**: `GET /toko`, `POST /toko/keranjang` (cookie
  keranjang `id:jumlah`), `GET /keranjang` (tabel semantik +
  total), `POST /checkout` mencatat pesanan, `GET /api/produk`.
  Contoh toko yang lebih dalam (session persisten, stok,
  checkout lengkap) tetap `examples/toko/`.
- **Chat**: `GET /chat` (daftar `aria-live="polite"` + form
  berlabel), `POST /chat`, `GET /api/chat`, polling 3 detik dari
  `/static/chat.js` (skrip seasal supaya lolos CSP ketat
  kerangka; bukan WebSocket — `stdlib::ws` untuk itu).
- **Pencarian docs**: `GET /cari?q=` (HTML + saran bila kosong),
  `GET /api/cari?q=`, `GET /indeks-cari.json`.
- **i18n**: `?lang=id|en` menang dan disimpan cookie `bahasa`,
  lalu cookie, lalu `Accept-Language`; `lang`/`dir`, navigasi,
  judul, dan pesan mengikuti bahasa.
- **Aksesibilitas + keamanan**: tata letak komponen (skip link,
  landmark, `aria-current`, label), CSRF kerangka pada semua form
  POST, header keamanan bawaan.

Bangun dan jalankan dari akar repo:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck DZECK_STDLIB=$PWD/stdlib \
    sh scripts/rantai-dzeck.sh examples/situs_lengkap/main.dzeck situs_lengkap
./situs_lengkap 18080   # http://127.0.0.1:18080/
```

Env: `DZECK_SITUS_DB` (bawaan `situs_lengkap.db`), `DZECK_RATE`,
`PORT`. Batas contoh: keranjang di cookie (bukan session server),
checkout tanpa pembayaran/stok, chat polling, nama/pesan tanpa
`|`/baris baru (format hasil `sqlite_exec`).
