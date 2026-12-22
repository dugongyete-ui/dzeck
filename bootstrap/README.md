# Bootstrap DZECK — bibit binary awal

Direktori ini berisi tiga binary Linux x86-64:

| Berkas | Sumber DZECK | Peran |
|--------|--------------|-------|
| `dzeckc-dzeck` | `selfhost/dzeckc.dzeck` (9.420 baris) | compiler DZECK |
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
generasi kedua dan `scripts/bootstrap-test.sh` stage2=stage3).
Jadi tidak ada kode Rust di dalam ketiga binary ini; Rust
hanya pernah menjadi tangga pertama.

## Verifikasi hash

```sh
cd bootstrap
sha256sum -c SHA256SUMS
```

Hash yang diharapkan juga tercatat di `SHA256SUMS`:

- `dzeckc-dzeck` — `539a983489d755bbedb1a3f220bb4e6cf9c7877576de88b14776037833155dc8`
- `asm-dzeck` — `028ff5f5cfe80bc2eb82233126d89316be741dc8592425b050569391c66f07af`
- `link-dzeck` — `7ae9d9e9430fd0596c81f5619260760252a198010c093b414ce4320b82ea6ab0`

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
