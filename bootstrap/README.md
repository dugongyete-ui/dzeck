# Bootstrap DZECK — bibit binary awal

Direktori ini berisi tiga binary Linux x86-64:

| Berkas | Sumber DZECK | Peran |
|--------|--------------|-------|
| `dzeckc-dzeck` | `selfhost/dzeckc.dzeck` (10.124 baris) | compiler DZECK |
| `asm-dzeck` | `tools/asm.dzeck` (2.574 baris) | assembler x86-64 DZECK |
| `link-dzeck` | `tools/link.dzeck` (1.239 baris) | linker ELF DZECK |

## Kenapa binary terlampir? (ayam-telur)

Compiler yang ditulis dalam bahasanya sendiri tetap butuh satu
binary awal untuk pertama kali membangun dirinya — sama seperti
semua bahasa self-hosting. Bibit ini adalah binary awal itu.
Sesudah bibit, seluruh rantai berjalan murni DZECK tanpa Rust
dan tanpa `cc`:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh examples/hello.dzeck hello
./hello
```

CI (`.github/workflows/ci.yml`) memakai bibit ini, bukan Rust:
memverifikasi hash, menjalankan `scripts/paritas-test.sh`
dengan `PARITAS_AWAL=bootstrap`, lalu membangun ulang ketiga
binary dari sumber `.dzeck` dan membandingkannya byte-per-byte
dengan bibit di sini. Bila sumber berubah, bibit wajib
diperbarui dengan cara yang sama dan hash di bawah diperbarui,
kalau tidak CI gagal pada langkah perbandingan.

## Asal-usul

Ketiga binary dibangun oleh rantai DZECK sendiri
(`scripts/rantai-dzeck.sh`: dzeckc-dzeck -> asm-dzeck ->
link-dzeck, tanpa `cc`) dari sumber `.dzeck` di repo ini.
Generasi pertama rantai itu sendiri awalnya dibibit sekali
dari compiler bootstrap Rust (`target/release/dzeckc`);
sesudahnya rantai DZECK membangun dirinya lagi dan hasilnya
identik byte-per-byte (dibuktikan `scripts/paritas-test.sh`
generasi kedua dan `scripts/bootstrap-test.sh` gen1=gen2).
Bootstrap Rust itu sendiri sudah dihapus dari proyek
(2026-12-22); bibit di sini adalah satu-satunya binary awal.
Jadi tidak ada kode Rust di dalam ketiga binary ini; Rust
hanya pernah menjadi tangga pertama.

## Verifikasi hash

```sh
cd bootstrap
sha256sum -c SHA256SUMS
```

Hash yang diharapkan juga tercatat di `SHA256SUMS`:

- `dzeckc-dzeck` — `7262794627702e4299188c17d8b3d7b79c9163bcbb90ed029b74760307a72d82`
- `asm-dzeck` — `36a86d49b3f5f228619bf327d8c5f669ef25bbf80fef18276957d024f8085b98`
- `link-dzeck` — `4ebad6c00f172ac92ac900ebd60f23be19efa7348366fe1efd42914d00b2d5e0`

Verifikasi terkuat bukan hash, melainkan membangun ulang:
rantai dari bibit ini mengompilasi `selfhost/dzeckc.dzeck`,
`tools/asm.dzeck`, dan `tools/link.dzeck` menjadi binary yang
identik byte-per-byte dengan bibitnya (reproduksibel, sudah
dibuktikan lokal dan dijalankan di CI).

## Batas jujur

- Bibit hanya untuk Linux x86-64 glibc (interpreter
  `/lib64/ld-linux-x86-64.so.2`). Platform lain masih butuh
  bibitnya sendiri; target ARM/Wasm/Windows/macOS dari
  compiler DZECK belum ada.
- Binary terlampir adalah kepercayaan awal yang tidak bisa
  dihilangkan dari self-hosting mana pun; mitigasinya adalah
  reproduksibilitas byte-per-byte di atas, bukan klaim.
- Compiler Rust di `compiler/` belum dihapus pada tahap ini.
  Ia masih menyimpan fitur CLI yang belum ada di compiler
  DZECK (frontend Python/JS/C, bindgen, target
  Wasm/ARM/Windows/macOS, debugger). Penghapusan menunggu
  keputusan dan pemindahan fitur itu, bukan sekadar paritas
  bahasa inti yang sudah terbukti di sini.
