# DZECK glossary — Indonesian ↔ English

DZECK's normative language is Indonesian: error messages,
the specification, and most identifiers in the standard
library are Indonesian. This glossary maps the terms an
English reader will meet in docs, diagnostics, and code to
their English equivalents. It is informative only; the
Indonesian term is the one the compiler prints.

## Language and diagnostics

| Indonesian | English | Notes |
|------------|---------|-------|
| bahasa pemrograman | programming language | |
| berkas | file | e.g. `berkas sumber` = source file |
| bibit (bootstrap) | seed binary | the one prebuilt binary that starts self-hosting |
| cabang | branch | `if`/`else` branch |
| diduga | expected | diagnostics: `diduga i64, ditemukan String` = expected i64, found String |
| ditemukan | found | see above |
| edisi | edition | frozen language edition (SPESIFIKASI.md) |
| ekspresi ekor | tail expression | last expression of a block |
| galat | error | |
| gelang / perulangan | loop / iteration | `for`/`while`/`loop` |
| kembalian (nilai) | return value | `tipe kembalian` = return type |
| kesesuaian (suite uji) | conformance (test suite) | `scripts/spesifikasi-test.sh` |
| lingkup | scope | |
| membayangi | to shadow | inner scope shadowing an outer name |
| membungkus (luapan) | wraps (overflow) | defined integer-overflow behavior |
| memindahkan / dipindahkan | to move / moved | ownership move; E0501 |
| paksaan / koersi | coercion | |
| pengidentifikasi | identifier | |
| penugasan | assignment | |
| pernyataan | statement | |
| pinjaman | borrow | `&mut` borrow; E0502 |
| rentang | range | `0..3`, `0..=3` |
| sisa (operator) | remainder | `%` |
| spesifikasi dibekukan | frozen specification | Edition 1 contract |
| tak terdefinisi | undefined | E0201 |
| tipe | type | `tipe tidak cocok` = type mismatch (E0205) |
| usang | deprecated | `#[usang("...")]` attribute |

## Standard library and tools (identifiers stay Indonesian)

| Identifier | Meaning |
|------------|---------|
| `cetak` / `println` | print (builtin `print`/`println` keep English names) |
| `daftar` | list |
| `teks` | text/string module |
| `berkas` | file module |
| `jaringan` | network |
| `kerangka` | (web) framework |
| `kolam` | pool (connection pool) |
| `antrean` | queue |
| `sandi` / `kata sandi` | password |
| `pengguna` | user |
| `peran` | role (RBAC) |
| `toko` | shop/store (example project) |
| `ular` | snake (game example) |
| `halo` | hello |
| `mulai` | get started |
| `panduan` | guide |
| `keamanan` | security |
| `kemantangan` / `kematangan` | maturity (language-maturity batches) |
| `paritas` | parity (self-hosting proof) |
| `rantai` | chain (compiler → assembler → linker pipeline) |
| `situs` | website |
| `contoh` | example |
| `uji` | test |
| `lulus` / `gagal` | pass / fail (test output) |
| `harapan` | expected (test expectation) |

## Operator-overloading method names

User types overload operators by defining methods with
these Indonesian names (see GRAMMAR.md):

| Method | Operator |
|--------|----------|
| `tambah` | `+` |
| `kurang` | `-` |
| `kali` | `*` |
| `bagi` | `/` |
| `sisa` | `%` |
| `sama` | `==` (`!=` is its negation) |
| `kurang_dari` | `<` |
| `kurang_sama` | `<=` |
| `lebih_dari` | `>` |
| `lebih_sama` | `>=` |
| `negasi` | unary `-` |
| `ambil` | `x[i]` read |
| `taruh` | `x[i] = v` write |
