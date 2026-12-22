# Master Language Compatibility Catalog DZECK

Dicatat 2026-12-21 dari visi pemilik proyek. Status diperbarui
Batch F integrasi (Batch A-E menuju 2.2.0 belum dirilis),
2026-12-22.

> **Jujur soal angka:** katalog ini berisi 280 entri visi dalam
> 15 kategori. Itu **bukan** 280 bahasa jalan. Yang terbukti hari
> ini jauh lebih kecil dan dirinci di bawah per bahasa/kategori
> dengan status: **terbukti subset**, **jembatan runtime
> terbukti**, **FFI C**, **format parser**, atau **belum**.
> Entri tanpa status terbukti berarti belum ada buktinya,
> betapapun masuk akal jalurnya.

## Visi

DZECK adalah bahasa universal: inti DZECK 100% murni (compiler,
standard library, dan tools ditulis dalam DZECK sendiri melalui
self-hosting), dikelilingi lapisan kompatibilitas yang membuat
program DZECK dapat bekerja sama dengan bahasa dan teknologi lain.

- Interoperabilitas dengan berbagai bahasa.
- Integrasi dengan compiler dan runtime lain.
- FFI untuk komunikasi antarbahasa.
- Dukungan library dari ekosistem lain.
- Kompatibilitas lintas sistem operasi dan arsitektur.
- Dokumentasi integrasi untuk pengembang global.

## Empat tingkat kompatibilitas dan buktinya

1. **Native FFI** — ABI C: `extern "C"` + `tools/bindgen.dzeck`
   (header C menjadi binding, `--emit-header` sebaliknya).
   Terbukti untuk C (tes bindgen di `scripts/target-test.sh`).
   Bahasa lain yang dapat mengekspor simbol C ABI (mis. C++
   `extern "C"`, Rust `extern "C"`, Zig, D, Nim, Go lewat cgo)
   punya jalur yang sama, tetapi **belum diuji satu per satu**;
   statusnya "FFI C (jalur ada, belum diuji per bahasa)".
2. **Library interoperability** — lewat binding FFI C di atas;
   binding teruji: libc/libm/libpthread/libdl, SQLite
   (`sqlite_exec`), libz (gzip server), libssl (TLS server),
   dan libSDL2 dasar (`stdlib/sdl.dzeck`, dlopen, terbukti
   headless dummy; belum tekstur/font/audio/GPU). Binding
   library ekosistem lain belum teruji.
3. **Runtime interoperability** — lihat tabel jembatan runtime.
4. **Source interoperability** — frontend subset per bahasa di
   `tools/frontend.dzeck`; lihat tabel frontend. Ini penerjemah
   subset (fungsi/variabel/if/for/while/cetak/rekursi), bukan
   kompiler penuh bahasa-bahasa itu.

## Frontend sumber: terbukti subset (14 bahasa)

Bukti: `scripts/support-all-test.sh`,
`scripts/support-all2-test.sh`, dan
`scripts/support-all3-test.sh` (contoh diterjemahkan ke
DZECK, dikompilasi rantai bootstrap, dijalankan, keluaran persis;
konstruksi di luar subset ditolak pesan Indonesia + nomor baris).

| Bahasa | Contoh | Subset yang terbukti | Di luar subset (ditolak) |
|---|---|---|---|
| Python | `examples/frontend/fib.py` | def, if/elif/else, for in range, while, print, anotasi tipe parameter/kembali | import, class, lambda, list/dict, f-string |
| JavaScript | `examples/frontend/halo.js` | function, let/const/var, for klasik, if/else, console.log | class, arrow function, template literal, array/objek |
| C | `examples/frontend/halo.c` | fungsi bertipe, if/else, for/while, printf satu konversi, puts, `char*` | struct, array, pointer selain `char*`, typedef |
| Go | `examples/frontend/fib.go` | package/import dilewati, func (parameter berkelompok), var/const/`:=`, if/for tanpa kurung, for kondisi, fmt.Print/Println/Printf | metode, generik, goroutine, channel, slice/map/struct, for-range, multi-return |
| Rust | `examples/frontend/fib.rs` | `[pub] fn`, let/let mut beranotasi, if/while, for in `a..b`/`a..=b`, loop, `println!`/`print!` satu `{}`, use dilewati | impl/struct/enum/match, closure, iterator, makro lain, generik, lifetime |
| Java | `examples/frontend/Fib.java` | satu class, metode static, `main(String[] args)`, System.out.print/println/printf | field, konstruktor, pewarisan, interface, generik, array |
| PHP | `examples/frontend/fib.php` | `<?php`, function beranotasi, `$variabel`, if/elseif/else, for/while, echo/print/printf, gabung `.` | class, namespace, array, closure, heredoc |
| Ruby | `examples/frontend/fib.rb` | def/end, if/elsif/else/end, while/end, for in `a..b`/`a...b`, puts/print, next | class/module, blok do/each/times/map, modifier if, interpolasi `#{}` |
| TypeScript | `examples/frontend/fib.ts` | function beranotasi (`number` bulat/string/boolean/void), let/const/var beranotasi, for klasik, if/else-if/else, while, console.log | interface/type/enum/namespace/class, generik, any, `as`, arrow function, template literal, optional `?` |
| Kotlin | `examples/frontend/fib.kt` | fun beranotasi, val/var, if/else-if/else, for `a..b`/`a until b`/`a..<b`, while, println/print, package/import dilewati | class/object/interface/when/data, nullable `Int?`, generik, interpolasi `$` |
| Swift | `examples/frontend/fib.swift` | func (`_ nama: Int -> Int`), let/var, if/else-if/else tanpa kurung, for `a..<b`/`a...b`, while, print, tingkat atas atau func main, import dilewati | class/struct/enum/protocol/extension, guard, optional (`if let`, `Int?`), generik, interpolasi `\(..)`, `++` |
| Dart | `examples/frontend/fib.dart` | fungsi bertipe int/double/bool/String/void, var/final/const + deklarasi bertipe, for klasik, if/else-if/else, while, print, import dilewati | class/mixin/extension/enum, async/await/Future, num/dynamic, interpolasi `$`, arrow `=>` |
| Lua | `examples/frontend/fib.lua` | `[local] function`, local/penugasan pertama, if/elseif/while/for numerik inklusif, print, and/or/not, `~=`, gabung `..`, komentar `--` | tabel/{}/indeks, for generik in/pairs/ipairs, repeat/until, goto, metatable, korutin, multi-return, vararg, `^`/`#`/`//`, pustaka standar |
| C# | `examples/frontend/fib.cs` | using/direktif `#` dilewati, namespace `{ }`/`;` opsional, satu class, metode static, `Main([string[] args])` void/int, var/const bertipe, for klasik, Console.Write/WriteLine satu argumen | top-level statements, field/properti/event, konstruktor, pewarisan/interface/generik/array, foreach/switch/try/using-statement, async/await/LINQ/lambda, interpolasi `$".."`, verbatim `@".."`, decimal |

Catatan semantik subset: bilangan bulat dipetakan ke i64/u64,
string ke String, parameter tanpa anotasi i64 (String bila
digabung literal string di badan fungsi), `let` Rust tanpa `mut`
menjadi `let mut` DZECK, pembagian mengikuti i64/f64 DZECK.
TypeScript `number` dipetakan i64 (variabel berliteral desimal
menjadi f64). `val` Kotlin, `let` Swift, dan `final`/`const`
Dart dan `const` C# menjadi `let mut` DZECK (immutability
tidak ditegakkan frontend). Program di luar subset ditolak, bukan diterjemahkan
salah.

Bahasa katalog lain: **belum** ada frontend-nya (termasuk
C++, Scala, Haskell, dan sisanya).

## Jembatan runtime

Bukti: `examples/jembatan_runtime.dzeck`,
`examples/jembatan_runtime2.dzeck`, `scripts/support-all-test.sh`,
`examples/jembatan_runtime3.dzeck`,
`scripts/support-all2-test.sh`.
Interpreter yang ada di VM pengembangan saat batch E:
python3, node, perl, sh/bash, gcc/cc. Tidak ada: java, dotnet,
ruby, php, go, rustc, lua.

| Runtime | Jalur | Status |
|---|---|---|
| Python | builtin `python_eval` (libpython tertanam via dlopen) + `stdlib::jembatan::python_eval_arg` (variabel `arg`) + `python_eval_json` | terbukti jalan |
| JavaScript/Node | builtin `js_eval` (proses node) + `js_eval_arg` + `js_eval_json` | terbukti jalan |
| Perl | `stdlib::jembatan::perl_eval` / `perl_eval_arg` (`$arg`) / `perl_eval_json` (JSON::PP) | terbukti jalan |
| Shell | builtin `run_command` + `jembatan::shell_eval` | terbukti jalan |
| Java/JVM | builtin `java_eval` (jshell) | kode ada, **belum terbukti** — tidak ada java/jshell di VM |
| .NET | builtin `dotnet_eval` (dotnet fsi) | kode ada, **belum terbukti** — tidak ada dotnet di VM |
| Ruby | `stdlib::jembatan::ruby_eval` / `ruby_eval_arg` (`arg`) / `ruby_eval_json` | kode ada, **belum terbukti** — tidak ada ruby di VM; hasil kosong + `ruby=false` teruji |
| PHP | `stdlib::jembatan::php_eval` / `php_eval_arg` (`$arg`) / `php_eval_json` (kode ekspresi dibungkus `return ...;`) | kode ada, **belum terbukti** — tidak ada php di VM; hasil kosong + `php=false` teruji |
| Go/lainnya | — | belum (tidak ada interpreter di VM; `runtime_daftar` melaporkan ketersediaan) |

`jembatan::runtime_eval(bahasa, kode)` men-dispatch ke jalur di
atas; bahasa tak dikenal mengembalikan string kosong.

## Format data: parser/penulis yang terbukti

| Format | Status |
|---|---|
| JSON | parser + serializer penuh `stdlib/json.dzeck`; `json_get`/`json_escape` builtin |
| CSV | `csv_field`/`csv_count` builtin (baris sederhana) |
| SQL (SQLite) | `sqlite_exec` builtin; query builder `stdlib/db.dzeck` |
| HTTP | server `http_serve`, parser/client `stdlib/http.dzeck` (termasuk HTTPS) |
| TOML | parser subset `stdlib/toml.dzeck` (tabel, kunci bertitik/berkutip, string, bulat 0x/0o/0b, pecahan, bool, array; galat berbaris). Belum: `[[array tabel]]`, string multi-baris, tabel inline, tanggal/waktu, inf/nan. Tes `scripts/cli-test.sh` 35/35 |
| XML | parser subset `stdlib/xml.dzeck` (elemen/atribut/teks, CDATA, komentar/PI/DOCTYPE dilewati, entitas bernama + referensi karakter, namespace apa adanya, `ke_string`, galat berbaris). Belum DTD/skema/entitas buatan. Tes `scripts/data-biner-test.sh` 132/132 |
| YAML | parser subset `stdlib/yaml.dzeck` (peta/list/skalar indentasi, daftar berisi peta, flow, block scalar literal/folded, kutip, komentar, akses jalur bertitik, `ke_string`). Anchor/alias/tag/merge key/dokumen kedua ditolak jelas. Tes `scripts/data-biner-test.sh` 132/132 |
| Base64 | RFC 4648 `stdlib/base64.dzeck` di atas `stdlib/bytes.dzeck` (byte mentah tanpa batas NUL + berkas biner): MIME 76, URL-safe tanpa padding, galat berposisi |
| HTML/CSS | dihasilkan website/kerangka (penulis, bukan parser umum) |
| GraphQL, Protobuf, dan format katalog lain | belum |

## Status per kategori katalog

- **1. Sistem/native (30):** C terbukti subset (frontend + FFI C).
  Rust terbukti subset (frontend). C++, Zig, D, Nim, Odin, V,
  Hare, Mojo, Fortran, Ada, Pascal, dan lain-lain: jalur FFI C
  bila mengekspor C ABI, belum diuji per bahasa; frontend belum.
  Assembly: assembler DZECK sendiri untuk subset keluaran
  backend DZECK (`tools/asm.dzeck`), bukan frontend assembly umum.
- **2. Backend/enterprise (20):** Java, Go, Kotlin terbukti
  subset (frontend). C#/.NET: jembatan `dotnet_eval` belum
  terbukti. Scala, Groovy, F#, Clojure, ABAP, Apex, dan
  lain-lain: belum.
- **3. Web/frontend (19):** JavaScript, TypeScript, Dart, PHP,
  Ruby terbukti subset (frontend). Elm, Haxe, JSX/TSX, dan
  lain-lain: belum. WAT: target Wasm DZECK menghasilkan modul
  biner (bukan frontend WAT).
- **4. AI/data science (21):** Python terbukti subset + jembatan
  runtime. R, Julia, MATLAB, SAS, CUDA, dan lain-lain: belum.
- **5. Functional (23):** belum ada frontend/jembatan terbukti
  (Haskell, OCaml, Erlang, Elixir, Lisp, dan lain-lain: belum).
- **6. Scripting/automation (19):** Perl jembatan runtime
  terbukti; Bash/sh lewat `run_command` terbukti; Ruby/PHP
  frontend subset terbukti, jembatan runtime kode ada belum
  terbukti (tidak ada interpreter di VM). Lua, PowerShell,
  AWK, Tcl, dan lain-lain: belum.
- **7. Database/query (16):** SQLite SQL terbukti (`sqlite_exec`).
  SQL umum lain, GraphQL, Cypher, SPARQL, dan lain-lain: belum.
- **8. Mobile (11):** Swift, Kotlin, Dart, Java, JavaScript,
  TypeScript terbukti subset (frontend, bukan aplikasi mobile).
  GDScript dan lain-lain: belum.
- **9. Game (16):** dasar terbukti subset — TUI terminal
  layar-penuh `stdlib/tui.dzeck` + game ular
  `examples/ular.dzeck`, binding SDL2 dasar
  `stdlib/sdl.dzeck` + `examples/jendela_sdl.dzeck`
  (headless dummy; belum tekstur/font/audio/GPU, tes
  `scripts/tui-test.sh` 24/24). C++/C#/Lua/shader: belum;
  C hanya subset frontend + FFI C.
- **10. Blockchain (13):** Rust terbukti subset (frontend, bukan
  smart contract). Solidity, Move, Cairo, dan lain-lain: belum.
- **11. Embedded/hardware (15):** belum (Verilog, VHDL, Forth,
  dan lain-lain). Target ARM64 DZECK subset terakit, belum jalan
  di perangkat.
- **12. Legacy/mainframe (19):** belum (COBOL, RPG, Fortran,
  Pascal, BASIC, dan lain-lain; jalur FFI C saja bila relevan).
- **13. Logika/simbolik/matematika (14):** belum (Prolog, Coq,
  Lean, Mathematica, dan lain-lain).
- **14. Akademik/eksperimental (24):** belum (Smalltalk, Eiffel,
  Idris, Agda, dan lain-lain).
- **15. Konfigurasi/markup/definisi (20):** JSON terbukti penuh,
  TOML/XML/YAML subset terbukti (lihat tabel format),
  HTML/CSS dihasilkan (penulis). HCL, Nix, Protobuf, LaTeX,
  dan lain-lain: belum.

## Katalog awal (visi, 280 entri)

Target besar: 280+ bahasa dan teknologi. Angka ini bukan jumlah
bahasa pemrograman murni — katalog juga memasukkan bahasa query,
markup, konfigurasi, shader, dan deskripsi hardware. Entri yang
sama dapat muncul di beberapa kategori (misalnya Rust, Kotlin,
Chapel), sehingga jumlah nama unik lebih kecil dari jumlah entri.

- **1. Bahasa sistem dan native (30):** C, C++, Rust, Zig, Assembly, D, Objective-C, Objective-C++, Carbon, V, Nim, Odin, Hare, Jai, Mojo, Fortran, Ada, Modula-2, Modula-3, Pascal, Delphi, Free Pascal, BASIC, FreeBASIC, QB64, PL/I, BCPL, B, ALGOL, CPL
- **2. Bahasa backend dan enterprise (20):** Java, C#, Go, Kotlin, Scala, Groovy, Visual Basic .NET, F#, Clojure, JRuby, Jython, Gosu, Xtend, Fantom, X10, Chapel, X++, ABAP, Apex, Progress OpenEdge ABL
- **3. Bahasa web dan frontend (19):** JavaScript, TypeScript, Dart, PHP, Ruby, Elm, PureScript, ReScript, Reason, CoffeeScript, LiveScript, ClojureScript, Haxe, ActionScript, WebAssembly Text Format (WAT), AssemblyScript, QML, JSX, TSX
- **4. Bahasa AI, machine learning, dan data science (21):** Python, R, Julia, MATLAB, Octave, Wolfram Language, SAS, Stata, GNU Octave, Scilab, Maple, Mathematica, Modelica, Stan, Chapel, Mojo, Halide, Triton, CUDA, OpenCL C, SYCL
- **5. Bahasa functional programming (23):** Haskell, OCaml, Standard ML, ReasonML, Elm, Erlang, Elixir, F#, Clojure, Common Lisp, Scheme, Racket, PureScript, Idris, Agda, Coq, Lean, Miranda, Clean, Unison, Koka, Roc, Gleam
- **6. Bahasa scripting dan automation (19):** Lua, Perl, Bash, Zsh, Fish, PowerShell, AWK, Tcl, AutoHotkey, AutoIt, AppleScript, VBScript, JScript, Groovy, Rexx, BeanShell, Nushell, sed, Batch
- **7. Bahasa database dan query (16):** SQL, PL/SQL, T-SQL, PL/pgSQL, MySQL SQL, SQLite SQL, GraphQL, Cypher, SPARQL, XQuery, XPath, LINQ, PartiQL, Gremlin, PromQL, Flux
- **8. Bahasa mobile dan aplikasi (11):** Swift, Kotlin, Dart, Java, Objective-C, C#, JavaScript, TypeScript, QML, GDScript, ActionScript
- **9. Bahasa game development (16):** C++, C#, Lua, GDScript, AngelScript, HLSL, GLSL, WGSL, Metal Shading Language, CUDA, OpenCL C, RenderScript, ShaderLab, Verse, Squirrel, GameMonkey
- **10. Bahasa blockchain dan smart contract (13):** Solidity, Vyper, Rust, Move, Cairo, Yul, Michelson, Plutus, Scilla, Clarity, Pact, Cadence, Simplicity
- **11. Bahasa embedded, hardware, dan elektronik (15):** Verilog, SystemVerilog, VHDL, Chisel, Bluespec, SpinalHDL, eBPF C, nesC, Embedded C, Forth, M, Ladder Logic, Structured Text, Instruction List, Function Block Diagram
- **12. Bahasa legacy dan mainframe (19):** COBOL, RPG, PL/I, Fortran, ALGOL, Pascal, BASIC, MUMPS, JCL, Natural, CLIST, REXX, Smalltalk, Simula, SNOBOL, APL, J, K, Q
- **13. Bahasa logika, simbolik, dan matematika (14):** Prolog, Mercury, Datalog, MiniZinc, SMT-LIB, Mathematica, Wolfram Language, Maple, Maxima, GAP, PARI/GP, Magma, Singular, Metamath
- **14. Bahasa akademik dan eksperimental (24):** Smalltalk, Self, Io, Newspeak, Oberon, Component Pascal, Eiffel, BETA, Dylan, Eu, Icon, Unicon, SETL, Oz, Alice, Curry, ATS, Shen, Futhark, Grain, Janet, Red, Rebol, Factor
- **15. Bahasa konfigurasi, markup, dan definisi (20):** HTML, CSS, XML, JSON, YAML, TOML, HCL, Nix, Dhall, Jsonnet, Cue, Terraform Configuration Language, Make, CMake, Bazel Starlark, Protocol Buffers, ASN.1, XAML, Markdown, LaTeX

Total entri katalog awal: 280 entri dalam 15 kategori.
