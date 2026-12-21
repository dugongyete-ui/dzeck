# Master Language Compatibility Catalog DZECK

Dicatat 2026-12-21 dari visi pemilik proyek. Status: **visi jangka
panjang, belum terimplementasi** — Fase 1 belum memiliki FFI,
interoperabilitas runtime, maupun frontend bahasa lain.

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

## Empat tingkat kompatibilitas

1. **Native FFI** — berkomunikasi melalui ABI, antarmuka C, dan
   binding. Pintu pertama yang paling realistis: sekali ABI C
   beres, banyak bahasa native dapat dihubungi lewat shared library.
2. **Library interoperability** — memakai library yang dibangun
   dengan bahasa lain melalui binding.
3. **Runtime interoperability** — berintegrasi dengan runtime
   seperti JVM, .NET, Python, dan JavaScript.
4. **Source interoperability** — membaca atau mengompilasi kode
   bahasa lain melalui frontend atau compiler khusus, satu frontend
   per bahasa, diprioritaskan dari yang paling populer.

## Katalog awal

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
