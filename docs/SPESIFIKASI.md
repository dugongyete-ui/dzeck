# Spesifikasi Bahasa DZECK — Edisi 1 (dibekukan)

Dokumen ini adalah spesifikasi normatif bahasa DZECK
**Edisi 1**, dibekukan pada 2026-12-22 terhadap perilaku
compiler self-hosted yang terbit sebagai 2.2.0
(`selfhost/dzeckc.dzeck`, bibit di `bootstrap/`).
Kesesuaiannya dijaga oleh suite uji
[`scripts/spesifikasi-test.sh`](../scripts/spesifikasi-test.sh)
(30 pemeriksaan: 16 contoh positif yang wajib terkompilasi
dan mengeluarkan stdout persis, 14 contoh negatif yang
wajib ditolak dengan kode diagnostik tertentu).

Kata **wajib**, **tidak boleh**, dan **ditolak** di dokumen
ini adalah klaim normatif. Setiap klaim normatif di bagian
2–10 tercakup suite di atas, kecuali yang ditandai
*(informatif)*. Hal yang tidak disebut di sini **bukan**
bagian Edisi 1, walaupun compiler hari ini kebetulan
menerimanya; hal seperti itu boleh berubah tanpa edisi
baru. Rincian grammar historis per fase ada di
[GRAMMAR.md](GRAMMAR.md) — bila GRAMMAR.md dan dokumen ini
berselisih, dokumen ini yang berlaku untuk Edisi 1, dan
selisih yang diketahui dicatat jujur di bagian 11.

## 1. Edisi dan aturan perubahan

- Edisi adalah kontrak kompatibilitas. Program yang sah
  menurut Edisi 1 wajib tetap terkompilasi dengan makna
  yang sama pada semua rilis yang menyatakan mendukung
  Edisi 1.
- Perubahan yang mematahkan program sah Edisi 1 — menghapus
  atau mengubah makna sintaks/tipe/operator, memperketat
  aturan yang menolak program yang sebelumnya sah — wajib
  menjadi **edisi baru** (Edisi 2, dst.), bukan perubahan
  diam-diam pada rilis biasa.
- Penambahan yang tidak mematahkan (sintaks baru yang
  sebelumnya ditolak, builtin baru, kode diagnostik baru
  untuk program yang sebelumnya juga ditolak) boleh masuk
  tanpa edisi baru, asal suite kesesuaian tetap hijau dan
  penambahannya dicatat di CHANGELOG.
- Perbaikan bug yang membuat compiler sesuai dokumen ini
  bukan perubahan edisi, walaupun program yang sebelumnya
  salah diterima menjadi ditolak; kasus seperti itu wajib
  disebut eksplisit di CHANGELOG.
- Mengubah perilaku yang diuji
  `scripts/spesifikasi-test.sh` berarti mengubah
  spesifikasi: dokumen ini dan suite wajib diperbarui pada
  perubahan yang sama. Suite wajib jalan sebelum rilis;
  mengintegrasikannya ke CI adalah langkah pemilik repo
  (saat dokumen ini ditulis, CI menjalankan
  `scripts/paritas-test.sh`).
- Bahasa normatif spesifikasi adalah Bahasa Indonesia.
  Terjemahan Inggris (`docs/en/`) bersifat ringkasan
  informatif; bila berselisih, teks Indonesia yang berlaku.

## 2. Struktur leksikal

- Berkas sumber berekstensi `.dzeck`, teks UTF-8
  *(informatif)*.
- Komentar baris diawali `//` sampai akhir baris.
  Komentar blok `/* ... */` **bukan** bagian Edisi 1
  (compiler 2.2.0 menolaknya; lihat bagian 11).
- Pengidentifikasi: huruf ASCII atau `_`, diikuti huruf
  ASCII, digit, atau `_` *(informatif)*.
- Kata kunci Edisi 1 mencakup antara lain: `fn let mut
  const if else while loop for in break continue return
  true false struct enum impl trait match mod pub use
  extern async await dyn unsafe` *(informatif; daftar
  persis mengikuti compiler)*. Kata kunci tidak boleh
  dipakai sebagai nama variabel/fungsi.

## 3. Literal

- Integer desimal, heksadesimal `0x…`, oktal `0o…`, biner
  `0b…`; pemisah digit `_` boleh dipakai (`1_000`).
- Float desimal dengan digit di kedua sisi titik (`3.5`).
- `true` dan `false` bertipe `bool`.
- String dalam tanda kutip ganda; `+` menggabungkan dua
  `String`. Escape yang didukung termasuk `\n \r \t \\ \"
  \u{...} \xHH` *(informatif, lihat GRAMMAR.md)*.
- Literal tanpa akhiran menyesuaikan tipe yang diduga dari
  konteks *(informatif)*. Pemeriksaan rentang literal
  terhadap tipe sempit **bukan** jaminan Edisi 1: pada
  2.2.0 `let x: u8 = 300;` diterima dan bernilai 300
  (bagian 11). Program Edisi 1 tidak boleh mengandalkan
  penolakan maupun pemotongan nilai seperti itu.

## 4. Tipe dan operator

- Tipe primitif: `i8 i16 i32 i64 i128 isize`,
  `u8 u16 u32 u64 u128 usize`, `f32 f64`, `bool`, `char`,
  `String`, dan unit (tanpa nilai) *(informatif untuk
  lebar selain yang diuji suite)*.
- Presedensi, dari paling longgar: penugasan `=` (kanan),
  rentang `..`/`..=`, `||`, `&&`, `==`/`!=`,
  `<`/`>`/`<=`/`>=`, `+`/`-`, `*`/`/`/`%`, uner `-`/`!`,
  lalu panggilan/metode/field/indeks. Contohnya
  `1 + 2 * 3` bernilai 7.
- Pembagian dan sisa integer memotong ke arah nol:
  `7 / 2` = 3, `7 % 2` = 1.
- Luapan integer **membungkus** (wrap) pada lebar tipenya:
  `9223372036854775807i64 + 1` =
  `-9223372036854775808`. Ini perilaku terdefinisi Edisi 1,
  bukan undefined behavior.
- Pembagian integer dengan nol menghentikan program secara
  abnormal; kode keluar dan pesan persisnya **tidak**
  dijamin Edisi 1 (pada Linux x86-64 2.2.0 proses mati
  oleh SIGFPE; lihat bagian 11). Program tidak boleh
  mengandalkan kelanjutan sesudah pembagian dengan nol.
- Operator aritmetika hanya untuk numerik (dan `+` untuk
  `String + String`); `&&`/`||`/`!` hanya `bool`;
  pelanggaran ditolak E0205.
- Kondisi `if`/`while` wajib `bool`; selain itu ditolak
  E0205.
- Indeks `Vec` di luar batas menghentikan program dengan
  pesan `dzeck: indeks di luar batas` dan kode keluar 101
  *(teramati 2.2.0; informatif)*.

## 5. Variabel dan pernyataan

- `let nama: Tipe = nilai;` atau `let nama = nilai;`
  (tipe disimpulkan). `let mut` wajib untuk variabel yang
  diubah sesudah terisi; penugasan ke variabel tanpa `mut`
  ditolak E0206. Operator majemuk `+= -= *= /= %=` tersedia
  untuk variabel `mut`.
- Deklarasi ganda dalam lingkup yang sama ditolak E0203;
  lingkup dalam boleh membayangi nama luar *(informatif)*.
- Variabel wajib terisi sebelum dipakai; pemakaian sebelum
  pengisian ditolak E0207. Variabel tak terdefinisi ditolak
  E0201.
- `const NAMA: Tipe = nilai;` di tingkat atas; nilainya
  dapat dipakai di dalam fungsi.
- Pernyataan diakhiri `;`, kecuali ekspresi ekor blok dan
  ekspresi blok-seperti (`if`, blok) *(informatif)*.
- `while kondisi { ... }`, `loop { ... }`,
  `for nama in awal..akhir { ... }` (akhir eksklusif) dan
  `awal..=akhir` (inklusif). `break`/`continue` hanya di
  dalam perulangan; di luar itu ditolak E0209.
- `if` adalah ekspresi: kedua cabang wajib bertipe cocok
  bila nilainya dipakai.

## 6. Fungsi dan closure

- `fn nama(param: Tipe, ...) -> Tipe { ... }`; tanpa
  `-> Tipe` berarti mengembalikan unit. `return nilai;`
  wajib cocok dengan tipe kembalian; mengembalikan nilai
  dari fungsi unit ditolak E0210.
- Program wajib memiliki tepat `fn main()` tanpa parameter
  dan tanpa nilai kembalian; ketiadaannya ditolak E0214.
- Jumlah argumen panggilan wajib sama dengan jumlah
  parameter; selain itu ditolak E0208. Rekursi didukung.
- Closure `|param| ekspresi` menangkap variabel bebas
  lingkungannya dan bertipe `fn(A) -> B`; dapat dipanggil
  seperti fungsi.

## 7. Struct, enum, match, trait

- `struct Nama { field: Tipe, ... }`; literal
  `Nama { field: nilai, ... }` wajib mengisi field yang
  ada; field yang tidak ada ditolak (E0201 pada 2.2.0).
- `impl Nama { fn metode(self) -> Tipe { ... } }`;
  pemanggilan `nilai.metode(...)`.
- `enum Nama { Varian(Tipe), Kosong }`; nilai dibuat
  `Nama::Varian(nilai)` / `Nama::Kosong`.
- `match` adalah ekspresi. Match atas enum wajib lengkap:
  varian yang belum ditangani tanpa lengan `_` ditolak
  E0217.
- Trait, generik, makro, atribut, dan operator overload
  ada pada compiler 2.2.0 *(informatif: lihat GRAMMAR.md
  bagian kematangan/batch bahasa)*, tetapi rincian
  normatifnya belum dibekukan di Edisi 1; program yang
  mengandalkannya mengandalkan perilaku compiler, bukan
  kontrak edisi ini.

## 8. Koleksi bawaan

- `Vec<T>`: literal `[a, b, c]`, indeks `v[i]` (mulai 0),
  `v.len()`. Metode lain (`push`/`pop`/`get`/dst.)
  *(informatif)*.
- `Option<T>`: `Option::Some(x)`, `Option::None`,
  `unwrap_or(bawaan)`, `is_none()`/`is_some()`.
- `Map<K, V>`: `Map::new()` (butuh anotasi tipe),
  `insert(k, v)`, `get(k)` mengembalikan `Option<V>`,
  `contains_key(k)`.
- Metode `String`: `len()` (byte), `contains(s)`; metode
  lain *(informatif)*.

## 9. Kepemilikan dan pinjaman

- Tipe heap (`String`, `Vec`, `Map`, `Option`, struct,
  enum) dipindahkan (move) saat penugasan/argumen/return;
  memakai nilai sesudah move ditolak E0501. `.clone()`
  membuat salin dalam *(informatif)*.
- `&T` / `&mut T` adalah referensi; `&x`, `&mut x`, `*r`.
  Pinjaman `&mut` bersifat eksklusif: dua pinjaman `&mut`
  aktif atas variabel yang sama ditolak E0502.
- Rincian NLL/lifetime bernama *(informatif)*; yang
  normatif Edisi 1 hanyalah dua penolakan di atas.

## 10. Diagnostik

Pesan galat berbahasa Indonesia. Program yang ditolak
wajib menghasilkan exit non-nol dan **tidak** menghasilkan
berkas assembly keluaran. Kode yang dibekukan Edisi 1:

| Kode  | Arti yang dibekukan                              |
|-------|--------------------------------------------------|
| E0201 | variabel/field tidak terdefinisi                 |
| E0203 | deklarasi ganda dalam lingkup yang sama          |
| E0205 | tipe tidak cocok (inisialisasi, operator, kondisi) |
| E0206 | penugasan ke variabel tanpa `mut`                |
| E0207 | variabel dipakai sebelum diisi                   |
| E0208 | jumlah argumen salah                             |
| E0209 | `break`/`continue` di luar perulangan            |
| E0210 | nilai kembalian tidak cocok                      |
| E0214 | `main` hilang atau tanda tangannya salah         |
| E0217 | match enum tidak lengkap                         |
| E0501 | pemakaian sesudah move                           |
| E0502 | pinjaman `&mut` tidak eksklusif                  |

Kode lain yang dikeluarkan compiler (E0001–E0220, E0401,
E0503–E0504, peringatan W02xx) bersifat informatif pada
Edisi 1: program tetap ditolak, tetapi kode persisnya
boleh berubah tanpa edisi baru. Galat sintaks dasar pada
2.2.0 sebagian belum berkode (mis. `error: diduga ';'`);
membekukan kodenya adalah pekerjaan edisi berikutnya.

## 11. Selisih jujur dari dokumen lama dan batas

Teramati pada compiler 2.2.0 saat pembekuan, dicatat agar
tidak ada klaim yang belum terbukti:

- GRAMMAR.md menyebut komentar blok bersarang dan
  pembagian dengan nol berhenti berkode 101 dengan pesan;
  compiler self-hosted 2.2.0 menolak `/* ... */` dan mati
  SIGFPE pada pembagian integer dengan nol. Spesifikasi
  mengikuti perilaku nyata.
- GRAMMAR.md menyebut literal di luar rentang tipe sempit
  ditolak; 2.2.0 menerima `let x: u8 = 300;` bernilai 300.
  Edisi 1 tidak menjanjikan apa pun di sini (bagian 3).
- GRAMMAR.md menyebut `bool`/`char` ditolak pada FFI
  `extern "C"` (E0216); 2.2.0 menerima deklarasinya.
  FFI, modul, async, target selain Linux x86-64, dan
  seluruh standard library di luar bagian 8 adalah
  **di luar cakupan normatif Edisi 1** sampai dibekukan
  edisi berikutnya dengan suite-nya sendiri.
- Suite kesesuaian belum terintegrasi ke CI saat dokumen
  ini ditulis; ia wajib dijalankan manual sebelum rilis
  (`sh scripts/spesifikasi-test.sh`, 30/30 pada
  pembekuan).

## 12. Kesesuaian

Sebuah compiler disebut sesuai Edisi 1 bila
`scripts/spesifikasi-test.sh` lulus seluruhnya terhadapnya
(env `DZECKC_DZECK`/`ASM_DZECK`/`LINK_DZECK` dapat menunjuk
binary lain). Suite ini adalah lantai, bukan langit-langit:
lulus suite tidak membuktikan seluruh perilaku informatif
di dokumen lain, dan kegagalan satu pemeriksaan saja
berarti tidak sesuai.
