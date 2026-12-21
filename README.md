<div align="center">

# DZECK

[![CI DZECK](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml/badge.svg)](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml)
[![Situs resmi](https://img.shields.io/badge/situs-dzeck-6c5cff)](https://dugongyete-ui.github.io/dzeck/)

**ONE LANGUAGE. EVERY PLATFORM. EVERY POSSIBILITY.**

Bahasa pemrograman universal multi-paradigma — performa tinggi,
keamanan memori, dan sintaks yang nyaman.

Compiler: **dzeckc** · CLI: **dzeck** · Berkas sumber: **.dzeck**

</div>

---

## Status proyek

DZECK dibangun bertahap menuju dua tujuan: **inti 100% murni**
(compiler, standard library, dan tools ditulis dalam DZECK sendiri
melalui self-hosting; Rust saat ini hanya bootstrap sementara) dan
**universal** (interoperabilitas dengan semua bahasa dalam
[Katalog Kompatibilitas](docs/KATALOG_KOMPATIBILITAS.md)).
Roadmap lengkap: [docs/ROADMAP.md](docs/ROADMAP.md).

| Fase | Cakupan | Status |
|------|---------|--------|
| 1 | Fondasi bahasa: token, lexer, parser, AST | **SELESAI** (0.1.0) |
| 2 | Semantic analyzer + type checker dasar | **SELESAI** (0.2.0) |
| 3 | Codegen native: DZECK IR, backend sendiri, FFI C dasar | **SELESAI** (0.3.0) |
| 4 | Struct, enum, match, generic terbatas, koleksi, modul | **SELESAI** (0.4.2) |
| 5 | Ownership/borrowing, standard library inti, berkas, argumen CLI | **SELESAI** (0.5.0) |
| 6 | Self-hosting subset inti: `selfhost/dzeckc.dzeck` mengompilasi dirinya sendiri (stage2=stage3 identik) | **SELESAI subset** (0.6.0); paritas penuh belum |
| 7 | Universal tingkat 1-2: FFI lengkap dan generator binding | **SELESAI** (0.7.0) |
| 8 | Universal tingkat 3: jembatan runtime Python/JS/JVM/.NET, format data/query | **SELESAI** (0.8.0) |
| 9 | Universal tingkat 4: frontend sumber bahasa lain dan target Windows/macOS/ARM/WebAssembly | **SELESAI** (0.9.0, subset) |
| 10 | Concurrency/async, package manager, formatter, LSP, debugger | **SELESAI** (0.10.0) |
| 11 | Pengujian produksi, stabilisasi, dokumentasi, rilis DZECK 1.0 | **SELESAI** (1.0.0) |

> **Jujur soal status (1.3.0):** program DZECK dikompilasi menjadi
> executable native Linux x86-64 oleh backend dan assembler milik
> DZECK sendiri; `cc` masih dipakai sebagai linker libc sementara.
> Compiler DZECK di `selfhost/dzeckc.dzeck` (3.199 baris) baru
> mengompilasi **subset inti** (fn/struct/let/if/while/for/String/
> Vec/Option/borrow/stdlib dasar) dan terbukti mengompilasi dirinya
> sendiri dengan assembly stage2 dan stage3 identik byte-per-byte
> (`scripts/bootstrap-test.sh`, dijalankan di CI). Ia **belum**
> setara compiler bootstrap Rust: enum/match, impl/metode pengguna,
> generik pengguna, Map, modul, FFI extern, closure, async, HTTP,
> SQLite, cek semantik/ownership, dan drop otomatis belum ada di
> compiler DZECK. Jadi proyek **belum 100% murni DZECK**; bootstrap
> Rust masih compiler lengkap sampai paritas terbukti. Target
> selain Linux x86-64 masih subset (ARM64/Wasm/Windows/macOS).

## Contoh kode

```dzeck
fn main() {
    let name: String = "DZECK";
    let age: i32 = 22;

    print("Hello from " + name);

    if age >= 18 {
        print("Adult");
    }

    let kategori: String = if age >= 18 { "Dewasa" } else { "Anak" };

    for i in 0..10 {
        print(i);
    }
}
```

Grammar lengkap: [docs/GRAMMAR.md](docs/GRAMMAR.md).

## Struktur proyek

```
DZECK/
├── compiler/               # crate dzeckc — compiler
│   ├── src/
│   │   ├── token.rs        # sistem token + Span
│   │   ├── lexer.rs        # pemindai karakter -> token
│   │   ├── ast.rs          # AST + pretty-printer
│   │   ├── parser.rs       # recursive descent: token -> AST
│   │   ├── semantic.rs     # semantic analyzer + type checker (Fase 2)
│   │   ├── ir.rs           # DZECK IR + lowering (Fase 3)
│   │   ├── codegen.rs      # backend native x86-64 + runtime (Fase 3)
│   │   ├── diagnostics.rs  # mesin diagnostik gaya rustc
│   │   ├── lib.rs          # pipeline fase 1-3
│   │   └── main.rs         # CLI dzeckc
│   └── tests/              # pengujian integrasi
├── examples/               # contoh program .dzeck
├── docs/                   # dokumentasi resmi
├── Cargo.toml              # workspace
├── CHANGELOG.md
├── LICENSE                 # MIT
└── README.md
```

Direktori `runtime/`, `std/`, `tools/`, `package-manager/` ditambahkan
pada fase masing-masing — tidak dibuat kosong sekarang (proyek ini
tidak memakai struktur kosong tanpa isi).

## Prasyarat

- Rust stabil (≥ 1.70) + Cargo — <https://rustup.rs>
- `cc` (gcc/clang) sebagai assembler/linker sementara untuk
  executable native; backend pembangkit kode dibangun sendiri,
  bukan LLVM. Target saat ini Linux x86-64.

## Build dan pengujian

```bash
# bangun library + binary dzeckc
cargo build

# bangun versi release
cargo build --release

# jalankan seluruh pengujian (190 tes)
cargo test

# lihat semua target pengujian
cargo test -- --nocapture
```

## Penggunaan dzeckc

```bash
dzeckc --version                 # versi compiler
dzeckc contoh.dzeck              # periksa leksikal + sintaksis + semantik
dzeckc contoh.dzeck -o contoh    # kompilasi menjadi executable native
./contoh                         # jalankan
dzeckc program.dzeck --link bantuan.o -o program   # tautkan objek C
dzeckc pustaka.dzeck -c          # kompilasi menjadi berkas objek saja
dzeckc --emit-ir contoh.dzeck    # tampilkan DZECK IR
dzeckc --emit-asm contoh.dzeck   # tampilkan assembly x86-64
dzeckc --lex-only contoh.dzeck   # tampilkan daftar token
dzeckc --ast contoh.dzeck        # tampilkan AST sebagai kode DZECK
dzeckc --help                    # bantuan
```

Contoh keluaran diagnostik:

```text
error[E0102]: diduga ';' untuk menutup 'let', ditemukan 'let'
  --> contoh.dzeck:8:5
   |
 8 |     let y: i32 = 10;
   |     ^
```

## Dokumentasi

- [Roadmap murni + universal](docs/ROADMAP.md)
- [Katalog Kompatibilitas](docs/KATALOG_KOMPATIBILITAS.md)
- [Grammar resmi (EBNF) + aturan semantik](docs/GRAMMAR.md)
- [Laporan Fase 1](docs/LAPORAN_FASE1.md)
- [Laporan Fase 2](docs/LAPORAN_FASE2.md)
- [Laporan Fase 3](docs/LAPORAN_FASE3.md)
- [Changelog](CHANGELOG.md)

## Kontribusi

Proyek ini mengikuti standar kualitas ketat: tidak ada implementasi
palsu, setiap modul wajib punya pengujian, setiap fitur wajib
terdokumentasi, dan tidak ada klaim fitur sebelum benar-benar teruji.
Seluruh penjelasan pengembang ditulis dalam bahasa Indonesia.

## Lisensi

MIT — lihat [LICENSE](LICENSE).
