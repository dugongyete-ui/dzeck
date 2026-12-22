<div align="center">

# DZECK

[![CI DZECK](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml/badge.svg)](https://github.com/dugongyete-ui/dzeck/actions/workflows/ci.yml)
[![Situs resmi](https://img.shields.io/badge/situs-dzeck-6c5cff)](https://dugongyete-ui.github.io/dzeck/)
[![Registry paket](https://img.shields.io/badge/registry-paket-6c5cff)](https://dzeck-registry-iqw13u.hostkb.com)
[![Playground](https://img.shields.io/badge/playground-coba%20langsung-6c5cff)](https://dzeck-playground-z0lq45.hostkb.com)

**ONE LANGUAGE. EVERY PLATFORM. EVERY POSSIBILITY.**

Bahasa pemrograman universal multi-paradigma — performa tinggi,
keamanan memori, dan sintaks yang nyaman.

Compiler: **dzeckc** · CLI: **dzeck** · Berkas sumber: **.dzeck**

</div>

---

## Status proyek

DZECK dibangun bertahap menuju dua tujuan: **inti 100% murni**
(compiler, standard library, dan tools ditulis dalam DZECK sendiri
melalui self-hosting; bootstrap Rust awal sudah dihapus) dan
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
| 6 | Self-hosting: `selfhost/dzeckc.dzeck` mengompilasi dirinya sendiri (stage2=stage3 identik), diperluas sampai paritas bahasa inti + assembler/linker DZECK | **SELESAI paritas inti** (subset 0.6.0, paritas Tahap 2) |
| 7 | Universal tingkat 1-2: FFI lengkap dan generator binding | **SELESAI** (0.7.0) |
| 8 | Universal tingkat 3: jembatan runtime Python/JS/JVM/.NET, format data/query | **SELESAI** (0.8.0) |
| 9 | Universal tingkat 4: frontend sumber bahasa lain dan target Windows/macOS/ARM/WebAssembly | **SELESAI** (0.9.0, subset) |
| 10 | Concurrency/async, package manager, formatter, LSP, debugger | **SELESAI** (0.10.0) |
| 11 | Pengujian produksi, stabilisasi, dokumentasi, rilis DZECK 1.0 | **SELESAI** (1.0.0) |

> **Jujur soal status (2.0.0, Tahap 1-5):** compiler,
> assembler, linker, standard library lapisan atas, dan tools
> kini ditulis dalam DZECK sendiri dan rantai kompilasinya
> berjalan **tanpa `cc` dan tanpa Rust**:
> `selfhost/dzeckc.dzeck` (10.124 baris; enum/match, impl, Map,
> generik, modul, FFI, closure, async, HTTP, SQLite, cek
> semantik/type checker, ownership/borrowing, drop otomatis),
> `tools/asm.dzeck` (assembler x86-64), `tools/link.dzeck`
> (linker ELF), `stdlib/*.dzeck`, dan `tools/fmt|pkg|lsp.dzeck`.
> Buktinya `scripts/paritas-test.sh`: semua contoh resmi +
> website (curl) + 8 tes negatif berkode E + stdlib + tools +
> generasi kedua rantai membangun dirinya lagi, assembly
> generasi pertama dan kedua identik byte-per-byte.
> Ayam-telur self-hosting: satu bibit binary awal tetap perlu;
> bibitnya terlampir di [`bootstrap/`](bootstrap/README.md)
> (Linux x86-64, dibangun rantai DZECK sendiri, hash tercatat,
> bangun ulang identik byte-per-byte) dan CI memakainya tanpa
> Rust. Bootstrap Rust (`compiler/`, Cargo) sudah **DIHAPUS**
> pada 2026-12-22 sesudah paritas terbukti di CI dan fitur
> sisanya dipindahkan ke tools DZECK (frontend Python/JS/C,
> bindgen, target Wasm/ARM/Windows/macOS subset teruji,
> debugger `tools/debug.dzeck`). Sejarah jujurnya: proyek ini
> dimulai dari bootstrap compiler Rust (Fase 1-11, 0.1.0-1.3.0)
> yang dipakai membangun compiler DZECK sampai paritas, lalu
> dibuang. Sekarang seluruh kode proyek adalah **100% DZECK**,
> ditambah satu bibit binary awal di `bootstrap/` (ayam-telur
> self-hosting: binary hasil rantai DZECK sendiri, hash
> tercatat, bangun ulang identik byte-per-byte). Batas lain yang jujur:
> assembler hanya subset assembly keluaran backend DZECK
> (relokasi PC32/PLT32/GOTPCREL di `.text`); linker hanya satu
> berkas `.o`, non-PIE Linux x86-64 glibc, DT_NEEDED selalu
> libc/libm/libpthread/libdl; builtin inti stdlib (print,
> berkas, HTTP, SQLite) masih runtime assembly di compiler,
> `stdlib/*.dzeck` adalah lapisan DZECK di atasnya; target
> selain Linux x86-64 masih subset alat target: Wasm jalan di
> Node, ARM64/Windows/macOS terakit clang menjadi objek, belum
> dijalankan di CPU/OS asli; ARM64/Termux belum terbukti di
> perangkat (docs/TERMUX_ARM64.md). Backend (HTTP terstruktur,
> JSON, HTTPS, statis/upload/session, WebSocket), framework
> routing berbasis berkas + SSR + hot reload + satu binary,
> dan registry paket online sudah ada dan teruji
> (backend 12/12, backend2 15/15, kerangka 19/19,
> registry 15/15, target 20/20).

## Online publik

Sudah hidup dan terverifikasi pada 2026-12-22:

- **Situs resmi:** <https://dugongyete-ui.github.io/dzeck/>
- **Registry paket:** <https://dzeck-registry-iqw13u.hostkb.com>
  — paket pertama `dugongyete-ui/hitung` versi `0.1.0` sudah
  terbit, dan login GitHub nyata (`pkg login-github`) sudah
  berhasil.
- **Playground:** <https://dzeck-playground-z0lq45.hostkb.com>
  — coba DZECK langsung di browser tanpa install.

Login dan pasang paket dari registry publik:

```sh
pkg login-github https://dzeck-registry-iqw13u.hostkb.com
# buka https://github.com/login/device, masukkan kode yang tampil
pkg install dugongyete-ui/hitung "0.1.0" https://dzeck-registry-iqw13u.hostkb.com
```

Catatan jujur: registry publik saat ini di-host di HostKB dan
persistensi basis datanya saat redeploy/restart **belum
terbukti**; paket yang terbit bisa hilang bila container
dibangun ulang tanpa volume persisten. Detail ekosistem:
[docs/EKOSISTEM.md](docs/EKOSISTEM.md); login GitHub:
[docs/OAUTH_GITHUB.md](docs/OAUTH_GITHUB.md).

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
├── selfhost/               # compiler DZECK (dzeckc.dzeck)
├── tools/                  # assembler, linker, fmt, pkg, lsp (.dzeck)
├── stdlib/                 # standard library kode .dzeck
├── bootstrap/              # bibit binary awal + SHA256SUMS
├── scripts/                # rantai-dzeck.sh, paritas-test.sh, bootstrap-test.sh
├── examples/               # contoh program .dzeck
├── docs/                   # dokumentasi resmi
├── CHANGELOG.md
├── LICENSE                 # MIT
└── README.md
```

## Prasyarat

- Untuk rantai DZECK murni: Linux x86-64 glibc saja. Bibit
  binary di `bootstrap/` menjalankan compiler+assembler+linker
  DZECK; tidak perlu Rust dan tidak perlu `cc`.
- Tidak perlu Rust/Cargo: bootstrap Rust sudah dihapus.

## Build dan pengujian

```bash
# bukti paritas penuh rantai DZECK murni dari bibit bootstrap/
PARITAS_AWAL=bootstrap sh scripts/paritas-test.sh

# kompilasi program dengan rantai DZECK tanpa cc
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh examples/hello.dzeck hello && ./hello

# bukti self-hosting gen1=gen2 dari bibit bootstrap/
sh scripts/bootstrap-test.sh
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
