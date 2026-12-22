# Grammar DZECK — 2.1.0 (belum dirilis)

Dokumen ini adalah spesifikasi grammar resmi DZECK untuk Fase 1
(lexing + parsing), aturan semantik Fase 2 (bagian 9), dan FFI C
Fase 3 (bagian 10). Spesifikasi inilah yang diimplementasikan oleh
`compiler/src/lexer.rs`, `compiler/src/parser.rs`,
`compiler/src/semantic.rs`, `compiler/src/ir.rs`, dan
`compiler/src/codegen.rs`, dan dijaga kebenarannya oleh pengujian
compiler.

## 1. Program

```
Program     ::= Item*
Item        ::= FnDef | ExternBlock
FnDef       ::= "fn" Ident "(" [ ParamList ] ")" [ "->" Type ] Block
ExternBlock ::= "extern" StringLit "{" ExternFn* "}"
ExternFn    ::= "fn" Ident "(" [ ParamList ] ")" [ "->" Type ] ";"
ParamList   ::= Param ( "," Param )* [ "," ]
Param       ::= Ident ":" Type
Type        ::= Ident                (* tipe generik: Fase 4 *)
```

- Item tingkat atas adalah fungsi dan blok `extern` (Fase 3).
  `struct`, `enum`, `trait`, `impl` adalah kata kunci cadangan.
- Trait sederhana (Fase C batch 2): `trait Nama { fn m(&self) -> T; }`,
  `impl Nama for Tipe { fn m(&self) -> T { ... } }`, bound generik
  `fn f<T: Nama>(x: T)` ditegakkan saat monomorfisasi (E0218).
  Borrow: return referensi ke variabel lokal ditolak E0504;
  mutasi pemilik selagi pinjaman field/indeks aktif ditolak E0502.
- Kematangan batch 3: metode default trait, `&dyn Trait`, NLL
  dasar, lifetime bernama, `i128`/`u128` codegen, rentang
  terbuka, slice salinan, aritmetika pointer. Detail dan batas
  jujurnya di bagian "Kematangan bahasa (batch 3)" di akhir.
- Fungsi bersarang belum didukung.

## 2. Blok dan pernyataan

```
Block       ::= "{" Stmt* "}"

Stmt        ::= LetStmt | ConstStmt | WhileStmt | LoopStmt | ForStmt
              | BreakStmt | ContinueStmt | ReturnStmt | ExprStmt

LetStmt     ::= "let" [ "mut" ] Ident [ ":" Type ] [ "=" Expr ] ";"
ConstStmt   ::= "const" Ident ":" Type "=" Expr ";"
WhileStmt   ::= "while" Expr Block
LoopStmt    ::= "loop" Block
ForStmt     ::= "for" Ident "in" Expr Block
BreakStmt   ::= "break" [ ";" ]
ContinueStmt::= "continue" [ ";" ]
ReturnStmt  ::= "return" [ Expr ] [ ";" ]
ExprStmt    ::= Expr [ ";" ]
```

- `;` pada `ExprStmt` **wajib**, kecuali:
  1. ekspresinya blok-seperti (`if`, blok), atau
  2. ekspresi tersebut adalah **ekspresi ekor** (pernyataan terakhir
     dalam blok, tepat sebelum `}`).
- `let` tanpa nilai awal (`let x: i32;`) valid secara sintaksis;
  keharusan pengisian sebelum pemakaian diperiksa fase semantic.
- `const` mewajibkan anotasi tipe.

## 3. Ekspresi

Presedensi dari yang paling longgar ke paling rapat:

| Tingkat | Operator                           | Asosiatif |
|---------|------------------------------------|-----------|
| 1       | `=`  (penugasan)                   | kanan     |
| 2       | `..`  `..=`  (rentang)             | —         |
| 3       | `||`                               | kiri      |
| 4       | `&&`                               | kiri      |
| 5       | `==`  `!=`                         | kiri      |
| 6       | `<`  `>`  `<=`  `>=`              | kiri      |
| 7       | `+`  `-`                           | kiri      |
| 8       | `*`  `/`  `%`                      | kiri      |
| 9       | `-`  `!` (uner)                    | kanan     |
| 10      | `()` `.` `[]` (pascapes)          | kiri      |
| 11      | literal, ident, `if`, blok         | —         |

```
Expr        ::= AssignExpr
AssignExpr  ::= RangeExpr [ "=" AssignExpr ]
RangeExpr   ::= OrExpr [ ( ".." | "..=" ) [ OrExpr ] ]
OrExpr      ::= AndExpr  { "||" AndExpr }
AndExpr     ::= EqExpr   { "&&" EqExpr }
EqExpr      ::= CmpExpr  { ( "==" | "!=" ) CmpExpr }
CmpExpr     ::= AddExpr  { ( "<" | ">" | "<=" | ">=" ) AddExpr }
AddExpr     ::= MulExpr  { ( "+" | "-" ) MulExpr }
MulExpr     ::= UnaryExpr{ ( "*" | "/" | "%" ) UnaryExpr }
UnaryExpr   ::= ( "-" | "!" ) UnaryExpr | PostfixExpr
PostfixExpr ::= PrimaryExpr { Call | Method | Field | Index }
Call        ::= "(" [ ArgList ] ")"
Method      ::= "." Ident "(" [ ArgList ] ")"
Field       ::= "." Ident
Index       ::= "[" Expr "]"
ArgList     ::= Expr ( "," Expr )* [ "," ]
PrimaryExpr ::= Literal | Ident | "(" Expr ")" | Block | IfExpr
IfExpr      ::= "if" Expr Block [ "else" ( IfExpr | Block ) ]
Block       ::= "{" Stmt* "}"
```

Catatan: batas kanan rentang (`a..`) **tidak** boleh berupa blok —
agar `for i in x.. { ... }` tidak ambigu.

## 4. Literal

```
Literal     ::= IntLit | FloatLit | StrLit | RawStrLit | CharLit
              | "true" | "false"

IntLit      ::= DEC | "0x" HEX | "0o" OCT | "0b" BIN   [ IntSuffix ]
FloatLit    ::= DEC "." DEC [ Exp ] [ "f32" | "f64" ]
              | DEC Exp [ "f32" | "f64" ]
              | DEC ( "f32" | "f64" )
IntSuffix   ::= "i8" | "i16" | "i32" | "i64" | "i128"
              | "u8" | "u16" | "u32" | "u64" | "u128"
              | "isize" | "usize"
Exp         ::= ( "e" | "E" ) [ "+" | "-" ] DEC
DEC/HEX/OCT/BIN ::= digit dengan pemisah "_" opsional

StrLit      ::= '"' { KarakterUmum | Escape } '"'
Escape      ::= "\\" | "\"" | "\n" | "\r" | "\t" | "\0"
              | "\'" | "\u{" HEX{1..6} "}"
RawStrLit   ::= "r" { "#" }0..n '"' ... '"' { "#" }n
CharLit     ::= "'" ( KarakterUmum | Escape ) "'"
```

- String biasa tidak boleh memuat baris baru tanpa escape.
- String mentah tidak memproses escape; jumlah `#` pembuka dan
  penutup harus sama.
- Angka pecahan harus memiliki digit di kedua sisi titik:
  `1.5` valid, `1.` dan `.5` tidak (menghindari ambiguitas dengan
  operator `.` dan rentang `..`).

## 5. Komentar

```
Komentar    ::= "//" { karakter apa pun kecuali baris-baru }
              | "/*" ... "*/"     (* dapat bersarang *)
```

Komentar blok dapat bersarang dan jumlah pembuka/penutup harus
seimbang.

## 6. Pengidentifikasi

```
Ident       ::= ( "a".."z" | "A".."Z" | "_" )
                { "a".."z" | "A".."Z" | "0".."9" | "_" }
```

Hanya ASCII pada fase 1 (pesan E0009 menjelaskan hal ini; dukungan
Unicode dapat ditinjau pada fase berikutnya).

### 6.1 Kata kunci aktif (15)

```
fn  let  mut  const  if  else  while  loop  for  in
break  continue  return  true  false
```

### 6.2 Kata kunci cadangan (23)

Dicadangkan agar penambahan fitur pada fase berikutnya tidak
merusak kode yang ada. Penggunaannya menghasilkan E0103 dengan
penjelasan fase mana yang akan memakainya.

```
as  async  await  box  crate  dyn  enum  impl  match  mod  move
pub  ref  self  Self  struct  super  trait  type  union  unsafe
use  where
```

Rencana pemakaian: `struct`/`enum`/`trait`/`impl` (Fase 4),
`match` (Fase 4, pattern matching), `self` (Fase 4, metode),
`ref`/`move` (Fase 5, ownership), `async`/`await` (Fase 10),
`use`/`mod`/`pub`/`crate` (Fase 4 modul, Fase 10 paket), `type`
(tipe alias), `where` (batasan generik), `unsafe` (FFI Fase 3/7).
Nomor fase mengikuti roadmap murni + universal (docs/ROADMAP.md).

## 7. Operator yang belum tersedia (ditolak dengan E0001)

Operator bitwise tunggal (`|`, `^`, `~`, `<<`, `>>`), operator
majemuk (`+=`, dll.), dan `?` (error handling) belum termasuk
grammar fase 1; karakternya ditolak lexer dengan pesan khusus.
Lifetime (`'a`) menyusul bersama borrow checker (Fase 5).

## 8. Kode diagnostik

| Kode  | Tahap  | Arti                                            |
|-------|--------|-------------------------------------------------|
| E0001 | lexer  | karakter tidak dikenal                          |
| E0002 | lexer  | string tidak ditutup                            |
| E0003 | lexer  | escape tidak valid                               |
| E0004 | lexer  | literal integer melebihi 64-bit                  |
| E0005 | lexer  | akhiran literal tidak dikenal                    |
| E0006 | lexer  | komentar blok tidak ditutup                      |
| E0007 | lexer  | literal karakter tidak valid                      |
| E0008 | lexer  | literal float tidak valid / terlalu besar        |
| E0009 | lexer  | pengidentifikasi non-ASCII                       |
| E0010 | lexer  | digit basis tidak ditemukan (`0x` tanpa digit)   |
| E0011 | lexer  | digit tidak valid untuk basis                    |
| E0101 | parser | token tidak terduga                              |
| E0102 | parser | token yang diduga tidak ditemukan                |
| E0103 | parser | kata kunci cadangan digunakan                    |
| E0104 | parser | kode bersarang/rantai operator terlalu dalam     |

## 9. Aturan semantik (Fase 2)

Tahap semantik berjalan setelah parsing bersih dan menolak program
yang sintaksnya sah tetapi maknanya salah:

- **Tipe primitif:** `i8` `i16` `i32` `i64` `i128` `isize`,
  `u8` `u16` `u32` `u64` `u128` `usize`, `f32` `f64`, `bool`,
  `char`, `String`, dan unit (tanpa nilai). Nama tipe lain ditolak.
- **Inferensi:** `let x = 42;` menyimpulkan tipe dari nilai awal;
  `let x;` tanpa anotasi maupun nilai awal ditolak.
- **Pelebaran aman:** nilai boleh dipakai di tempat bertipe lebih
  lebar tanpa kehilangan nilai (`i32 -> i64`, `u8 -> i16`,
  `f32 -> f64`, dan sejenisnya). Penyempitan dan pencampuran
  integer–float variabel ditolak. Literal tanpa akhiran
  menyesuaikan tipe yang diduga dan diperiksa rentangnya
  (`let x: u8 = 300;` dan `let x: i8 = -129;` ditolak).
- **Operator:** aritmetika untuk numerik; `+` juga untuk
  `String + String`, `String + char`, `char + String`;
  `&&`/`||`/`!` hanya `bool`; perbandingan untuk numerik, `char`,
  `String` (kesetaraan juga `bool`). Kondisi `if`/`while` wajib
  `bool`. Cabang `if`/`else` sebagai nilai wajib bertipe cocok.
- **Lingkup:** deklarasi ganda dalam lingkup yang sama ditolak;
  lingkup dalam boleh membayangi (shadow) nama luar. Variabel dan
  fungsi tak terdefinisi ditolak.
- **Mutabilitas:** hanya `let mut` yang boleh diubah sesudah terisi.
  Pengisian pertama variabel yang belum terisi (`let x: i32; x = 42;`)
  selalu boleh. Parameter, variabel `for`, dan `const` tidak dapat
  diubah. Inisialisasi `const` wajib ekspresi konstanta.
- **Definite assignment:** variabel wajib terisi sebelum dipakai.
  Pengisian di kedua cabang `if`/`else` menjamin terisi sesudahnya;
  pengisian di satu cabang atau di dalam perulangan tidak menjamin.
- **Fungsi:** jumlah dan tipe argumen diperiksa; `return` dan
  ekspresi ekor blok wajib cocok dengan tipe kembalian; fungsi
  bertipe kembalian wajib mengembalikan nilai di semua jalur.
  Program wajib memiliki `fn main()` tanpa parameter dan tanpa
  nilai kembalian.
- **Builtin:** `print(x)` dan `println(x)` menerima tepat satu
  argumen bertipe primitif/`String` dan tidak dapat didefinisikan
  ulang atau dipakai sebagai nama variabel.
- **Perulangan:** `break`/`continue` hanya di dalam perulangan;
  `for` Fase 2 hanya mengiterasi rentang bilangan bulat.
- **Belum didukung** (ditolak E0212, bukan diterima diam-diam):
  metode, field, indeks, memanggil nilai fungsi, target penugasan
  bukan variabel, dan iterasi bukan rentang. Semuanya menyusul
  bersama struct/koleksi pada Fase 4.
- **Peringatan:** variabel/parameter/konstanta yang tidak pernah
  dipakai (W0201) dan fungsi yang tidak pernah dipanggil (W0202)
  menghasilkan peringatan; nama berawalan `_` dikecualikan.

Kode diagnostik semantik:

| Kode  | Arti                                                       |
|-------|------------------------------------------------------------|
| E0201 | variabel tidak terdefinisi                                 |
| E0202 | fungsi tidak terdefinisi / bukan fungsi / fungsi sebagai nilai |
| E0203 | deklarasi ganda / memakai nama builtin                     |
| E0204 | tipe tidak dikenal                                         |
| E0205 | tipe tidak cocok                                           |
| E0206 | penugasan ke yang tidak dapat diubah                       |
| E0207 | variabel dipakai sebelum diisi                             |
| E0208 | jumlah argumen salah                                       |
| E0209 | `break`/`continue` di luar perulangan                      |
| E0210 | nilai kembalian tidak cocok / tidak mengembalikan nilai    |
| E0211 | literal di luar rentang tipenya                            |
| E0212 | fitur belum didukung pada fase ini                         |
| E0213 | tipe variabel tidak dapat disimpulkan                      |
| E0214 | `main` hilang atau tanda tangannya salah                   |
| E0215 | inisialisasi `const` bukan ekspresi konstanta              |
| E0216 | ABI/tipe FFI belum didukung                                |
| E0301 | fitur belum dapat dibangkitkan kodenya (codegen Fase 3)    |
| W0201 | variabel/parameter/konstanta tidak pernah dipakai          |
| W0202 | fungsi tidak pernah dipanggil                              |

## 10. FFI C dan codegen native (Fase 3)

Program dikompilasi melalui DZECK IR menjadi assembly x86-64
(ABI System V AMD64, sama dengan C di Linux), lalu assembler/linker
sistem (`cc`) mengubahnya menjadi executable. Backend pembangkit
kode adalah milik DZECK sendiri, bukan LLVM.

```dzeck
extern "C" {
    fn puts(s: String) -> i32;
    fn abs(x: i32) -> i32;
    fn sqrt(x: f64) -> f64;
}

fn main() {
    puts("Halo dari C");
    println(abs(-42));
    println(sqrt(144.0));
}
```

Aturan ABI DZECK Fase 3:

- Hanya `extern "C"` yang didukung (ABI lain ditolak E0216).
- Tipe yang boleh melintasi FFI: integer (≤64-bit untuk codegen),
  `f32`/`f64`, `String`, dan `unit` sebagai nilai kembalian.
  `bool`/`char` ditolak E0216 pada fase ini.
- `String` di batas FFI adalah pointer byte UTF-8 berakhiran NUL,
  sama seperti `const char*` C. String hasil penggabungan
  dialokasikan dengan `malloc` dan belum dibebaskan (manajemen
  memori Fase 5).
- Simbol: `fn main` menjadi `main`, fungsi DZECK lain `fn tambah`
  menjadi `dzeck_tambah` (dapat dipanggil dari C dengan nama itu),
  fungsi extern memakai namanya persis.
- Argumen integer/pointer lewat `rdi rsi rdx rcx r8 r9`, float
  lewat `xmm0`–`xmm7`, sisanya lewat stack; nilai kembalian di
  `rax`/`xmm0`. Fungsi variadik C dapat dideklarasikan dengan
  tanda tangan tetap yang dipakai.
- Objek/library C tambahan ditautkan dengan `--link <arg>`.
- `print` tidak menambah baris baru; `println` menambahkannya.
  Float dicetak dengan format `%g`. Pembagian integer dengan nol
  berhenti dengan pesan `dzeck: pembagian dengan nol` dan kode
  keluar 101. Luapan integer membungkus (wrap) pada lebar tipenya.
- Tipe `i128`/`u128` didukung codegen sejak kematangan batch 3
  (terbungkus 16 byte di heap), tetapi tetap tidak boleh
  melintasi FFI `extern "C"` (ditolak E0216).

## Struct, enum, match, generik, koleksi, modul (Fase 4)

```dzeck
struct Titik { x: i32, y: i32 }
impl Titik {
    fn baru(x: i32, y: i32) -> Titik { return Titik { x: x, y: y }; }
    fn jarak2(self) -> i32 { return self.x * self.x + self.y * self.y; }
}
enum Bentuk { Lingkaran(f64), Kosong }
struct Kotak<T> { isi: T }
fn identitas<T>(x: T) -> T { return x; }
```

- Literal struct wajib mengisi semua field tepat sekali; akses
  `t.x`, penugasan `t.x = ...` (butuh `let mut`), metode `t.jarak2()`,
  fungsi terkait `Titik::baru(...)`.
- `match` adalah ekspresi; pola: varian `Bentuk::Lingkaran(r)`
  (termasuk bersarang, mis. `Option::Some(Option::Some(n))`),
  literal (termasuk negatif), pengikatan nama, `_`. Match enum/Option wajib lengkap
  (E0217); match literal wajib punya lengan penangkap semua.
- Generik terbatas pada struct/enum/fungsi/impl; argumen generik
  disimpulkan dari nilai/argumen atau anotasi. Instansiasi
  dimonomorfisasi per kombinasi tipe.
- `Vec<T>`: literal `[1, 2, 3]`, `Vec::new()` (butuh anotasi),
  `push`/`pop`/`get`/`set`/`len`/`is_empty`/`contains`, indeks
  `v[i]` (di luar batas: pesan + kode keluar 101), `for x in v` (atau `for mut p in v` bila field elemen diubah).
  Metode pengubah butuh `let mut`.
- `Map<K, V>`: `Map::new()` (butuh anotasi), `insert`/`get`/
  `contains_key`/`remove`/`len`/`is_empty`. Kunci: integer, bool,
  char, String (bukan float). `get`/`pop` mengembalikan `Option<T>`.
- `Option<T>`: `Option::Some(x)`, `Option::None`, `is_some()`,
  `is_none()`, `unwrap_or(default)`, dan `match`.
- Metode String: `len()` (byte), `is_empty()`, `contains(s)`,
  `starts_with(s)`, `push_str(s)` (butuh `let mut`), indeks
  karakter `s[i]` -> `char`, `for c in s`.
- Modul: `mod matematika;` memuat `matematika.dzeck` di direktori
  sama; `use matematika::tambah;` dan jalur `matematika::tambah(...)`
  / `matematika::Titik`. Hanya item, field, dan metode `pub` yang dapat
  diakses dari berkas lain (E0402); berkas modul hilang/melingkar E0401.
- Nilai struct/enum/Vec/Map/Option dialokasikan di heap dan
  ber-semantik referensi (penugasan menyalin pointer); belum ada
  pembebasan otomatis sampai manajemen memori Fase 5.

## Ownership dan stdlib inti (Fase 5)

- Tipe heap (`String`, `Vec`, `Map`, `Option`, struct, enum)
  dipindahkan (move) saat penugasan/argumen/return; memakai sesudah
  move ditolak E0501. `.clone()` membuat salin dalam.
- `&T` / `&mut T` adalah tipe referensi; `&x`, `&mut x`, `*r`.
  Pinjaman `&mut` eksklusif (E0502). Move keluar field/indeks/
  referensi ditolak E0503. Nilai heap dibebaskan otomatis (drop)
  di akhir lingkup.
- Fungsi stdlib: `args()`, `read_file`, `write_file`,
  `append_file`, `file_exists`, `read_line`, `parse_i64`,
  `parse_f64`, `to_string`, `env_var`, `exit`, `chars`, `join`, `abs_i64`,
  `min_i64`, `max_i64`, `sqrt_f64`, `pow_f64`.

## FFI lengkap dan binding (Fase 7)

- `extern "C" { fn printf(fmt: String, ...) -> i32; }` variadic.
- Tipe pointer fungsi `fn(A, B) -> C`; nama fungsi sebagai nilai
  callback; variabel pointer fungsi dapat dipanggil.
- Pointer mentah `*mut T` / `*const T`, literal `null`, `*p`
  baca/tulis. `&mut T` dapat diteruskan sebagai `*mut T`.
- `dzeckc --bindgen berkas.h` dan `dzeckc --emit-header berkas.dzeck`.

## Stdlib jembatan runtime dan format data (Fase 8)

`python_eval`, `js_eval`, `java_eval`, `dotnet_eval`,
`runtime_available`, `run_command`, `json_get`, `json_escape`,
`csv_field`, `csv_count`, `split`, `trim`, `upper`, `lower` —
semuanya mengembalikan String (kecuali `csv_count` -> i64,
`split` -> Vec<String>, `runtime_available` -> bool).

Diperluas batch 4 lewat `use stdlib::jembatan;` (kode DZECK di
atas builtin): `jembatan::perl_eval(kode)`,
`perl_eval_arg(kode, arg)` (`$arg`), `perl_eval_json(kode)`,
`python_eval_arg`/`js_eval_arg` (variabel `arg`),
`python_eval_json`/`js_eval_json` (hasil teks JSON),
`shell_eval`, `runtime_eval(bahasa, kode)`, `runtime_daftar()`.
Terbukti jalan untuk Python/Node/Perl/shell di VM pengembangan;
`java_eval`/`dotnet_eval` butuh jshell/dotnet di PATH dan belum
terbukti (tidak ada di VM). Contoh:
`examples/jembatan_runtime2.dzeck`.


## Closure, async, concurrency (Fase 10 + 1.2)

```dzeck
let basis: i64 = 100;
let geser: fn(i64) -> i64 = |x| x + basis;
let kali: fn(i64) -> i64 = |x: i64| -> i64 { return x * 2; };
async fn hitung(n: i64) -> i64 { return n * n; }
let tugas: i64 = hitung(7);
println(await tugas); // 49
```

- Closure `|param| expr` atau `|param: T| -> R { ... }` menangkap
  variabel bebas lingkungannya; nilainya bertipe `fn(A) -> B` dan
  dapat dipanggil serta diteruskan sebagai callback.
- `async fn` berjalan di thread; `await` menunggu hasilnya (i64).
- `thread_spawn(fn(i64) -> i64, i64)`, `thread_join`,
  `mutex_lock`/`mutex_unlock`, `sleep_ms`, `time_ms`, `assert`,
  `panic`.
- Operator majemuk `+= -= *= /= %=` tersedia.
- Blok `unsafe { ... }` untuk operasi pointer mentah FFI.

## HTTP, SQLite, stdlib kode .dzeck (1.3 + Tahap 3-4)

- Builtin: `http_serve(port, handler)`, `http_response(status,
  content_type, body)`, `sqlite_exec(db, sql)`.
- `use stdlib::<modul>;` memuat `stdlib/<modul>.dzeck`:
  teks, daftar, matematika, json (parser+serializer penuh),
  http (parser request terstruktur, client http/https),
  web (statis, upload, session), db (query builder + migrasi),
  ws (WebSocket), kerangka (framework routing/SSR/middleware).
- Batas jujur: String berakhir NUL sehingga data biner ber-NUL
  terpotong; builtin inti masih runtime assembly di compiler,
  stdlib `.dzeck` adalah lapisan di atasnya.

## Tools dan target (Tahap 5, 2.0.0)

Semua tools ditulis dalam DZECK dan dibangun rantai DZECK:

- `tools/fmt.dzeck`, `tools/pkg.dzeck` (new/add/list +
  publish/install registry online lewat HTTP),
  `tools/lsp.dzeck`, `tools/kerangka.dzeck` (routing berbasis
  berkas, hot reload, bangun satu binary),
  `tools/asm.dzeck`, `tools/link.dzeck`.
- `tools/target.dzeck wasm|arm64|windows|macos in.dzeck out` —
  subset i64/String literal/fungsi/alur kendali. Wasm terbukti
  jalan di Node; arm64/windows/macos terbukti terakit clang
  menjadi objek ELF AArch64/COFF/Mach-O, belum dijalankan di
  CPU/OS asli. Fitur di luar subset ditolak exit non-nol.
- `tools/frontend.dzeck python|js|c|go|rust|java|php|ruby in
  out.dzeck` — subset delapan bahasa diterjemahkan ke DZECK
  (fungsi/rekursi, variabel, if/else, for rentang, while, cetak
  satu argumen; rincian per bahasa di kepala
  `tools/frontend.dzeck` dan `docs/KATALOG_KOMPATIBILITAS.md`).
  Di luar subset ditolak pesan Indonesia + nomor baris.
- `tools/bindgen.dzeck header.h out.dzeck` dan
  `tools/bindgen.dzeck --emit-header in.dzeck out.h`.

## Kematangan bahasa (batch 3)

Bukti: `scripts/kematangan3-test.sh` 28/28, contoh
`examples/kematangan_bahasa.dzeck`.

- **`i128`/`u128`**: nilai 128-bit terbungkus kotak heap 16 byte
  `[lo, hi]`, bersifat Copy (kotak disalin dalam pada konteks
  owned, bukan move). Literal desimal/heksadesimal/oktal/biner
  penuh 128-bit, akhiran `i128`/`u128`, literal besar tanpa
  konteks menjadi `i128` (atau `u128` bila melebihi i128),
  luapan literal ditolak E0205. Operator `+ - * / %`, negasi,
  perbandingan, `print`/`println`/`to_string`, pelebaran implisit
  integer ≤64-bit, parameter/kembalian, field struct, elemen
  Vec/Map (nilai)/Option, pola match literal. Pembagian dengan
  nol berhenti exit 101. Luapan membungkus modulo 2^128.
  Batas jujur: belum ada cast eksplisit (penyempitan ke i64
  ditolak E0205), `const i128`, kunci Map i128, rentang/indeks
  i128, dan FFI i128 ditolak dengan pesan Indonesia; belum ada
  `parse_i128`; operasi bitwise/shift memang belum ada di bahasa.
- **Rentang terbuka**: `for i in a..`, `..b`, `..=b`, dan `..`
  (mulai 0 tanpa batas akhir, berhenti dengan `break`; berbeda
  dari Rust yang tidak mengiterasi `..`). Batas kanan blok tetap
  tidak boleh ambigu: `a.. { ... }` adalah rentang terbuka.
- **Slice**: `v[a..b]`, `v[a..]`, `v[..b]`, `v[..=b]`, `v[..]`
  pada Vec menghasilkan **salinan Vec baru** (elemen heap
  di-clone), pada String salinan substring berindeks char.
  Bukan view: mutasi sumber sesudahnya tidak mengubah slice dan
  sebaliknya. Batas di luar rentang panic exit 101. Penugasan
  ke slice ditolak E0212.
- **Aritmetika pointer**: `*mut T`/`*const T` `+ n`, `- n`,
  selisih pointer sejenis (`i64`), perbandingan pointer, indeks
  `p[i]` baca/tulis (`*mut`), `p += n`. Skala mengikuti ukuran
  pointee layout C untuk primitif kecil (u8/i8/bool/unit 1,
  u16/i16 2, u32/i32/f32/char 4, selain itu slot 8 byte).
  Pointer tambah pointer dan aritmetika referensi `&T` ditolak
  E0205.
- **Trait metode default**: `fn m(&self) -> T { ... }` di dalam
  trait disintesis ke setiap `impl` yang tidak menimpanya;
  boleh memanggil metode trait lain, boleh ditimpa impl, dan
  dapat dipanggil lewat bound generik `T: Trait`.
- **`&dyn Trait`**: fat pointer terbungkus `[data, vtable]`;
  koersi dari `&T`/`&mut T` bila `T` mengimpl trait (E0218 bila
  tidak), dispatch dinamis lewat vtable yang dibangun di heap
  saat koersi (assembler belum mendukung relokasi `.quad`
  label, jadi vtable bukan statis dan tidak dibebaskan).
  Berlaku pada `let`, argumen, kembalian, elemen Vec, iterasi.
  Batas jujur: `&mut dyn` ditolak E0212; metode `&mut self`,
  menerima/mengembalikan `Self`, dan tipe generik ditolak untuk
  dyn (object safety); `Box<dyn Trait>` belum ada.
- **NLL dasar**: pinjaman yang dipegang variabel berakhir
  sesudah pemakaian terakhir pemegangnya pada sisa blok yang
  sama, bukan akhir lingkup; salinan referensi ikut tercatat
  sebagai pemegang. Konservatif: pinjaman di dalam perulangan,
  dari blok luar, tersimpan ke field/indeks/koleksi, atau tanpa
  pemegang diketahui tetap hidup sampai akhir lingkup.
- **Lifetime bernama**: `fn f<'a>(x: &'a T) -> &'a T` diterima
  dan ditegakkan: referensi kembalian berlifetime `'a` harus
  terbukti berasal dari parameter berlifetime `'a` yang sama
  (atau `'static`), selain itu E0504. Deklarasi `<'a>` diterima;
  pencocokan berdasarkan nama lifetime pada tipe. Batas jujur:
  belum ada relasi outlives antar-lifetime, lifetime pada
  struct/impl tidak ditegakkan, dan asal referensi dari hasil
  panggilan fungsi lain tidak dapat dibuktikan sehingga
  ditolak untuk kembalian berlifetime.

## Support all (batch 4)

Bukti: `scripts/support-all-test.sh` 24/24, contoh
`examples/frontend/fib.go`, `fib.rs`, `Fib.java`, `fib.php`,
`fib.rb` (di atas `fib.py`, `halo.js`, `halo.c` lama) dan
`examples/jembatan_runtime2.dzeck`.

- Frontend subset bertambah Go, Rust, Java, PHP, Ruby (total 8
  bahasa). Ini penerjemah subset, bukan kompiler penuh:
  konstruksi di luar subset (struct/class/impl/metode/generik/
  koleksi/closure dan sejenisnya per bahasa) ditolak exit
  non-nol dengan pesan Indonesia.
- Jembatan runtime: Perl terbukti, argumen + hasil JSON untuk
  Python/JS, dispatch `runtime_eval`. Java/.NET belum terbukti
  karena interpreter-nya tidak ada di VM pengembangan.
- `docs/KATALOG_KOMPATIBILITAS.md` diperbarui berstatus jujur
  per bahasa/kategori: 280 entri adalah katalog visi, bukan
  280 bahasa jalan.

## Batch bahasa: makro, overload, atribut, Unicode

Bukti: `scripts/bahasa-baru-test.sh` 31/31, contoh
`examples/bahasa_baru.dzeck`.

- **Makro deklaratif sederhana**:
  `makro nama(p1, p2) { ekspresi }` di tingkat atas berkas
  yang sama (boleh sesudah pemakaian), dipanggil
  `nama!(argumen)` di posisi ekspresi/pernyataan. Parameter
  adalah ekspresi yang disubstitusi sebagai token berkurung
  (presedensi argumen tidak bocor, argumen dievaluasi di
  tempat parameter dipakai di badan). Nama lokal yang
  diperkenalkan badan lewat `let`/`for` diganti nama unik
  per ekspansi (higiene lokal); nama bebas lain diselesaikan
  di tempat pemanggilan. Batas jujur: makro tidak diekspor
  antar-modul, badan satu ekspresi (tidak menghasilkan item
  atau pernyataan `let`), parameter tidak boleh dibayangi
  `let`/`for` di badan, binding pola match/parameter closure
  di badan tidak diganti namanya, ekspansi maksimum 64
  tingkat. Galat makro berkode E0219 berbahasa Indonesia.
- **Operator overload terbatas**: tipe buatan pengguna
  (struct/enum) memakai operator bila impl-nya (biasa atau
  trait) mendefinisikan metode bernama Indonesia:
  `+ tambah`, `- kurang`, `* kali`, `/ bagi`, `% sisa`,
  `== sama` (`!=` adalah negasinya), `< kurang_dari`,
  `<= kurang_sama`, `> lebih_dari`, `>= lebih_sama`,
  `-x negasi`, `x[i] ambil`, `x[i] = v taruh`. Desugar
  persis panggilan metode itu, termasuk kepemilikan
  argumen (argumen by-value berpindah; tulis
  `fn tambah(&self, lain: &Vektor)` dan `a + &b` bila tidak
  ingin memindahkan). Metode perbandingan wajib
  mengembalikan `bool`. `+=` dan kawan-kawannya bekerja
  lewat desugar operator dasarnya. Bila metode belum ada,
  galat E0205 menyebut metode yang harus didefinisikan.
  `&&`/`||` tidak dapat di-overload.
- **Atribut item** `#[...]` sebelum item tingkat atas.
  Yang dikenal: `cfg` (item hanya dikompilasi bila syarat
  terpenuhi: `cfg(target = "linux")`, `cfg(linux)`,
  `cfg(bukan(...))`, `cfg(semua(...))`,
  `cfg(salah_satu(...))`; nilai dikenal linux/x86_64/unix/
  debug benar, windows/macos/wasm/arm64/aarch64/rilis
  salah), `turunan(Sama, Debug)` pada struct non-generik
  (mensintesis metode `sama()`/`debug()`; `sama()` juga
  mengaktifkan `==`/`!=`; Debug mendukung field
  numerik/bool/char/String), `usang("pesan")` pada fn
  (peringatan kompilasi saat dipanggil), serta
  `sebaris`/`uji`/`izinkan(nama)` yang dicatat compiler
  (`uji` wajib fn tanpa parameter tanpa kembalian) tetapi
  belum mengubah codegen/runner. Atribut lain, atribut pada
  item yang salah, dan atribut pada metode impl/trait
  ditolak E0220 beserta daftar yang dikenal.
- **Unicode**: escape string `\u{...}` (1-6 digit heks,
  maksimum U+10FFFF, bukan surrogate) dan `\xHH` (ASCII
  saja) kini di-decode lexer menjadi karakter aslinya —
  sebelumnya rusak diam-diam (yang tersisa hanya digitnya)
  karena literal penanda escape di sumber compiler sendiri
  ter-decode generasi sebelumnya menjadi byte NUL. Literal
  char non-ASCII (`'é'`, `'😀'`) bernilai codepoint
  sungguhan, bukan 0. Builtin baru `char_ke_kode(c) -> i64`
  dan `kode_ke_char(k) -> char` (di luar rentang sah:
  panic exit 101 berbahasa Indonesia). Klaster grafem ada
  di `stdlib::grafem` (`daftar`/`jumlah`/`pada`/`iris`/
  `balik`, subset UAX #29; batasnya di kepala modul itu).
  Normalisasi dan case folding Unicode belum ada.
