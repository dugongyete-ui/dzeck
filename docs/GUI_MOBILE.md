# GUI, Text Shaping, Builder, dan Mobile DZECK

Panduan fase 58 (widget GUI SDL), 60 (text shaping
subset), 61 (aksesibilitas keyboard/fokus), 63 (GUI
builder visual), 67 (UI mobile responsif/sentuh web),
dan 69 (toko mobile backend sama). Semua murni DZECK di
atas modul yang sudah ada (`sdl`, `grafem`, `komponen`,
`kerangka`, `server`); compiler/bootstrap tidak berubah.

Tes semuanya: `sh scripts/gui-mobile-test.sh`
(81 pemeriksaan: probe pustaka, contoh, builder
spesifikasi→kode→kompilasi→jalan, server UI mobile dan
toko mobile lewat curl dua arah desktop↔mobile).

## 58 — Widget GUI SDL: `stdlib::gui`

Widget datar label/tombol/input/centang dengan posisi
eksplisit atau layout, digambar ke jendela SDL
(`SDL_VIDEODRIVER=dummy` untuk headless):

```dzeck
use stdlib::gui;
use stdlib::sdl;

let mut ui: gui::Antarmuka = gui::baru(480, 360);
gui::tambah_label(&mut ui, "judul", "Formulir");
gui::tambah_input(&mut ui, "nama", "Nama Anda");
gui::tambah_centang(&mut ui, "setuju", "Saya setuju");
gui::tambah_tombol(&mut ui, "kirim", "Kirim");
gui::tata_vertikal(&mut ui, 24, 24, 340, 14);
// di loop kejadian:
let aksi: String = gui::tangani_kejadian(&mut ui, &ev, shift);
gui::gambar(&ui, &jendela);
```

Layout: `tata_vertikal`, `tata_horizontal`, `tata_grid`
(widget tersembunyi dilewati). Klik/sentuh:
`tangani_klik` (widget teratas menang, klik kosong
melepas fokus). Aksi yang dikembalikan berbentuk
`tombol:<id>`, `centang:<id>:true/false`, `fokus:<id>`,
`ubah:<id>`.

Contoh: `examples/gui_widget.dzeck` (`--uji` logika,
`--demo` headless, tanpa argumen interaktif).

## 61 — Keyboard, fokus, aksesibilitas

Di modul yang sama: Tab/Shift-Tab dan panah atas/bawah
memindah fokus (membungkus, melewati label/nonaktif/
tersembunyi), Enter/Spasi mengaktifkan tombol/centang,
panah kiri/kanan/Home/End menggerakkan kursor input,
Backspace/Delete menyunting per grafem (klaster emoji
dan aksen gabung tidak rusak), Esc melepas fokus,
karakter cetak keysym SDL subset masuk ke input fokus
(`karakter_dari_tombol`, termasuk Shift).

Aksesibilitas subset:

- `peran()` — button/textbox/checkbox/text.
- `pohon_akses()` — satu baris per widget: peran, nama
  aksesibel, keadaan fokus/aktif/dipilih/nilai.
- `periksa_akses()` — label kosong, id duplikat/kosong,
  target di bawah 24px, fokus tidak sah.
- `rasio_kontras()` / `kontras_cukup_aa()` — WCAG 2.x
  (hitam-putih 21, `#777` pada putih 4,478 gagal AA,
  `#767676` lulus).

Batas: belum ada jembatan pembaca layar asli
(AT-SPI/UIA/VoiceOver), widget majemuk (daftar/menu/
slider) belum ada, teks widget font bitmap ASCII
`stdlib::sdl` (unicode tampil `?`).

## 60 — Text shaping subset: `stdlib::bentuk_teks`

Lapisan logika shaping tanpa berkas font:

- `deteksi_arah()` — arah kuat pertama ltr/rtl/netral.
- `urutan_visual()` — bidi sederhana: run RTL dibalik
  per grafem, urutan run dibalik untuk dasar RTL,
  netral di perbatasan arah tidak ikut terbalik, angka
  Eropa run lemah yang tidak dibalik isinya.
- `bentuk_arab()` — huruf Arab subset U+0622..U+064A +
  tatweel dipilihkan bentuk terpisah/akhir/awal/tengah
  (Presentation Forms-B) menurut tetangga penyambung,
  termasuk ligatur lam-alef; harakat transparan.
  Contoh teruji: `سلام` → U+FEB3 U+FEFC U+FEE1.
- `bentuk_ligatur()` — ff/fi/fl/ffi/ffl/st → U+FB00..
  U+FB06. `bentuk()` menggabungkan keduanya,
  `bentuk_visual()` menambah urutan visual.
- `satuan_lebar()` / `lebar_grafem()` — lebar sel 0/1/2
  (gabung/ZWJ 0, CJK/emoji/bendera 2);
  `potong_lebar()` berelipsis dan `bungkus()` per kata,
  keduanya tidak memotong klaster grafem.
- `KomposisiIme` — buffer praedit IME:
  `ime_perbarui` → `ime_selesai` (commit) / `ime_batal`.

Batas: bukan HarfBuzz — tidak ada kerning/tabel
OpenType/font sungguhan, bidi tanpa embedding/isolate
eksplisit, huruf Arab di luar subset (Persia/Urdu)
dibiarkan, lebar subset East Asian Width. Hasil
`bentuk_arab` untuk renderer sederhana; renderer yang
sudah shaping sendiri (peramban) harus diberi teks
logis asli. Sumber kejadian IME platform
(SDL_TEXTEDITING) belum dirangkai; pemanggil menyuapkan
teks praedit ke `KomposisiIme`.

Contoh: `examples/bentuk_teks.dzeck --uji`.

## 63 — GUI builder visual: `stdlib::builder_gui` + alat

`tools/gui_builder.dzeck`:

```sh
gui_builder --contoh-html editor.html   # editor visual
gui_builder --dari desain.txt --ke hasil.dzeck
gui_builder --contoh-kode
gui_builder --uji
```

Editor HTML mandiri hasil `hasilkan_html()`: kanvas
dengan widget yang bisa diseret (pointer events, jalan
juga sentuh), palet tambah label/input/tombol/centang,
panel properti teks, hapus terpilih, ekspor/unduh
spesifikasi. Format spesifikasi satu widget per baris:

```text
judul|Formulir Uji
ukuran|480|320
label|judul|Halo Builder|24|24|300|24
input|nama|Nama Anda|24|60|300|40
tombol|kirim|Kirim|24|156|160|44
```

`urai_spesifikasi()` memvalidasi id `[a-z_][a-z0-9_]*`
unik dan angka, galat Indonesia bernomor baris.
`hasilkan_kode()` membuat program DZECK utuh
(`buat_ui()` + `--uji` + jendela interaktif) — di tes,
kode hasil builder dikompilasi lewat rantai DZECK dan
dijalankan.

Batas: editor berkas statis (ekspor salin/unduh, belum
sinkron dua arah ke server), empat jenis widget
`stdlib::gui`, posisi absolut.

## 67 — UI mobile web: `stdlib::mobile`

Halaman mobile responsif/sentuh untuk web:

- `halaman()` — viewport-fit=cover, theme-color, skip
  link, header, main, navigasi bawah tetap dengan
  `safe-area-inset-bottom`, `aria-current`.
- `kartu()`, `tombol_tautan()`, `tombol_kirim()`,
  `isian()` (label + autocomplete + inputmode),
  `pemilih_jumlah()` (number/inputmode numeric),
  `lencana()`.
- Target sentuh ≥48px, `touch-action:manipulation`,
  huruf isian 16px (anti-zoom iOS), grid kartu
  1/2/3 kolom pada <600/600–899/≥900px,
  `prefers-reduced-motion`, `:focus-visible`.
- `titik_putus()`/`kolom_grid()` padanan murni media
  query; `periksa_sentuh()` pemeriksa heuristik.

Contoh server: `examples/ui_mobile.dzeck [port]`
(katalog, detail, formulir pesan) dan `--uji`.

Batas: web mobile, bukan aplikasi native (fase 65/66);
tanpa JavaScript/gestur; pemeriksa heuristik teks.

## 69 — Toko mobile, backend sama

`examples/toko/main.dzeck` kini juga melayani antarmuka
mobile di binary yang sama:

| Rute | Isi |
|---|---|
| `GET /mobile` | grid kartu produk + form tambah sentuh |
| `GET /mobile/produk/[id]` | detail produk |
| `POST /mobile/keranjang/tambah` | tambah → 302 keranjang mobile |
| `GET /mobile/keranjang` | kartu item + total + hapus |
| `POST /mobile/keranjang/hapus` | hapus item |
| `GET/POST /mobile/checkout` | form isian sentuh → pesanan |

Backendnya sama persis, bukan salinan: basis data
SQLite, cookie session `sesi`, dan fungsi
`proses_tambah`/`proses_hapus`/`proses_checkout` yang
sama dipakai handler desktop dan mobile (refactor dari
handler lama; perilaku desktop tidak berubah dan
`scripts/toko-test.sh` tetap hijau). Tes membuktikan
dua arah: tambah dari mobile terlihat di
`/api/keranjang` desktop, checkout mobile mengurangi
stok yang terlihat di desktop, tambah dari desktop
terlihat di keranjang mobile, hapus dari mobile
mengosongkan API desktop.
