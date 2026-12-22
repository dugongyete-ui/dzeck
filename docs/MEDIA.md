# Media DZECK: WAV, PDF, JPEG, Grafem

Batch media 2 menambah empat modul stdlib murni DZECK di
atas `bytes` (dan `arsip`/`png` dari batch media 1).
Semua tanpa pustaka luar: chunk RIFF, objek PDF, Huffman/
IDCT JPEG, dan tabel grafem adalah kode `.dzeck` di
`stdlib/`. Contoh gabungan: `examples/media2.dzeck`.
Tes: `sh scripts/media2-test.sh` (dua arah lawan Python
stdlib; fixture JPEG tertanam dibuat PIL, piksel
dibandingkan hasil PIL; PDF juga diverifikasi
pdfinfo/pdftotext/pdfimages bila alatnya ada).

## WAV — `stdlib/wav.dzeck`

```dzeck
use stdlib::wav;
fn main() {
    let nada: wav::Audio = wav::nada(44100, 2, 440.0, 1.0, 0.5);
    wav::buat_ke_berkas("nada.wav", &nada);
    let baca: wav::HasilAudio = wav::baca_berkas("nada.wav");
    println(baca.audio.durasi_detik());
    println(baca.audio.nilai_pecahan(100, 0));
}
```

- `Audio { laju, kanal, bit, format, sampel,
  sampel_pecahan }`: format 1 PCM bulat (sampel bertanda
  terpusat nol, 8 bit berkas tak bertanda disimpan
  -128..127), format 3 IEEE float 32/64.
- `buat_pcm(laju, kanal, bit, &sampel)`,
  `buat_pecahan(laju, kanal, &sampel)` (float32),
  `nada(laju, kanal, frekuensi, durasi, amplitudo)`
  sinus PCM16.
- Metode: `jumlah_frame()`, `durasi_detik()`,
  `nilai(frame, kanal)`, `nilai_pecahan(frame, kanal)`
  (ternormalisasi ±1), `puncak()`.
- `baca(&bytes)`/`baca_berkas(jalur)` membaca RIFF dan
  RIFX, PCM 8/16/24/32, float 32/64, WAVE_FORMAT_
  EXTENSIBLE (termasuk 24-in-32), chunk asing dilewati,
  data sebelum fmt dan data ganda digabung, ukuran
  streaming `0xffffffff` dibaca sampai ujung.
- `buat(&audio)`/`buat_ke_berkas(jalur, &audio)` menulis
  WAV kanonis 44 byte header. Sampel di luar rentang bit
  depth adalah galat, bukan dipotong diam-diam.
- Batas: mu-law/a-law/ADPCM/MP3-dalam-WAV dan RF64
  ditolak galat jelas; semua di memori (maks 268.435.456
  sampel); metadata LIST INFO tidak dipertahankan.

## PDF — `stdlib/pdf.dzeck`

Penulis PDF 1.4 (bukan pembaca). Koordinat titik,
asal kiri-bawah, y ke atas; A4 595x842, Letter 612x792.

```dzeck
use stdlib::pdf;
fn main() {
    let mut dok: pdf::PembuatPdf = pdf::pembuat();
    dok.atur_judul("Laporan 🇮🇩");   // metadata Unicode penuh
    let hal: i64 = dok.halaman_baru(595.0, 842.0);
    dok.teks_tebal(hal, 56.0, 780.0, 20.0, "Judul");
    dok.teks(hal, 56.0, 750.0, 12.0, "Baris 1.\nBaris 2.");
    dok.persegi_warna(hal, 56.0, 690.0, 160.0, 36.0,
        0.2, 0.4, 0.9, true);
    dok.tulis_ke_berkas("laporan.pdf");
}
```

- Banyak halaman, teks font standar Type1
  (Helvetica/Times/Courier + tebal/miring lewat
  `teks_dengan`), warna RGB, `garis`, `persegi`,
  `lingkaran`, `gambar_rgb`/`gambar_abu` (FlateDecode),
  `gambar_jpeg` (JPEG disemat apa adanya, DCTDecode).
- `buat()` deterministik (tanpa tanggal/ID acak),
  content stream FlateDecode, xref klasik, metadata
  judul/penulis UTF-16BE.
- Batas: teks halaman hanya WinAnsi (Latin-1 +
  Windows-1252); karakter di luar itu membuat `teks()`
  mengembalikan `false` tanpa menulis apa pun. Tanpa
  font tertanam, metrik teks, enkripsi, formulir,
  anotasi, transparansi, gambar CMYK.

## JPEG — `stdlib/jpeg.dzeck`

Decoder baseline subset; hasil `png::Gambar` supaya bisa
langsung ditulis ulang PNG.

```dzeck
use stdlib::jpeg;
use stdlib::png;
fn main() {
    let inf: jpeg::HasilInfo = jpeg::info_berkas("foto.jpg");
    println(to_string(inf.lebar) + "x" + to_string(inf.tinggi)
        + " " + inf.sampling.clone());
    let hasil: png::HasilGambar = jpeg::baca_berkas("foto.jpg");
    if hasil.galat == "" {
        png::buat_ke_berkas("foto.png", hasil.gambar.lebar,
            hasil.gambar.tinggi, hasil.gambar.kanal,
            &hasil.gambar.piksel);
    }
}
```

- SOF0/SOF1 Huffman 8 bit: abu, YCbCr, RGB (Adobe
  transform 0 / id R,G,B), CMYK/YCCK Adobe; sampling
  H/V 1..4 (4:4:4, 4:2:2, 4:2:0, 4:1:1, ...), scan
  interleaved/non-interleaved, restart marker, tabel
  kuantisasi 8/16 bit.
- `info()` membaca ukuran/sampling tanpa dekode,
  termasuk JPEG progresif (`progresif=true`).
- Batas: progresif (SOF2), lossless, aritmetik, 12 bit
  ditolak galat jelas; tidak ada encoder. Upsampling
  chroma nearest-neighbor (bukan fancy libjpeg), IDCT
  float separabel — piksel bisa beda beberapa nilai
  dari libjpeg/PIL di tepi warna tajam. Maks 64 Mpx,
  EXIF dilewati (orientasi tidak diterapkan).

## Grafem — `stdlib/grafem.dzeck`

Klaster grafem Unicode (UAX #29 extended grapheme
cluster) subset: yang dilihat pengguna sebagai satu
karakter, bukan byte/code point.

```dzeck
use stdlib::grafem;
fn main() {
    let s: String = "Halo 🇮🇩! e\u{301}";
    println(grafem::jumlah(&s));     // 9, bukan 11 code point
    println(grafem::balik(&s));      // klaster utuh
    println(grafem::iris(&s, 5, 1)); // 🇮🇩
}
```

- `daftar(&s) -> Vec<String>`, `jumlah`, `pada(&s, i)`,
  `iris(&s, mulai, banyak)` (banyak < 0 = sampai akhir),
  `balik`, plus `kode_poin`, `dari_kode_poin`,
  `sah_utf8`.
- Aturan GB3–GB13: CRLF, Control, Hangul, Extend/ZWJ,
  SpacingMark, Prepend, konjungsi Indic (GB9c subset
  skrip utama), emoji ZWJ (GB11), pasangan Regional
  Indicator. Tabel Extend/SpacingMark dari Unicode 15.0
  (kategori Mn+Me/Mc) + pengecualian kurasi.
- Batas: Extended_Pictographic didekati per blok,
  Prepend/konsonan Indic daftar kurasi — bukan tabel
  UAX #29 penuh; bukan normalisasi/case folding/lebar
  tampilan. Byte UTF-8 tidak sah = satu grafem per byte,
  dipertahankan apa adanya.
