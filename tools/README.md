# tools DZECK

Perkakas yang ditulis dalam DZECK sendiri. Kompilasi dengan
compiler DZECK (stage2), misalnya:

```sh
# bootstrap Rust sudah dihapus; pakai bibit bootstrap/ + rantai DZECK
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh tools/fmt.dzeck /tmp/fmt
```

- `fmt.dzeck` — formatter sederhana: indentasi 4 spasi per
  tingkat kurung kurawal (kurung di string/char/komentar tidak
  dihitung), baris kosong beruntun diciutkan.
  `fmt <berkas.dzeck> [keluaran.dzeck]`; tanpa keluaran, hasil
  ke stdout.
- `pkg.dzeck` — package manager: `pkg new <nama>` membuat
  `<nama>/dzeck.toml` + `<nama>/src/main.dzeck` (format dzeck.toml), `pkg add <nama> <versi>` menambah
  dependensi ke `./dzeck.toml`, `pkg list` mendaftarnya.
  Direktori dibuat lewat builtin `run_command` (`mkdir -p`).
- `lsp.dzeck` — server LSP stdio dasar: header
  `Content-Length` + JSON. Menangani `initialize` (balas
  capabilities), `textDocument/didOpen`/`didChange` (kirim
  `publishDiagnostics`: kurung tidak seimbang dan kata kunci
  salah ketik; kosong bila bersih), `shutdown`, dan `exit`.
  Stdin dibaca byte demi byte lewat `getchar` (FFI C) karena
  badan JSON tidak diakhiri newline.
- `kerangka.dzeck` — framework: `buat` (routing berbasis
  berkas app/), `bangun` (satu binary), `dev` (hot reload).
- `target.dzeck` — `wasm|arm64|windows|macos|windows-exe|
  macos-exe|arm64-exe <in.dzeck> <out>` subset i64/String
  literal + struct sederhana/array tetap lokal. Wasm jalan di
  Node; arm64/windows/macos assembly terakit clang;
  windows-exe/macos-exe/arm64-exe menulis executable native
  langsung (PE32+ KERNEL32 / Mach-O libSystem / ELF AArch64
  statis syscall) tanpa clang/cc. Belum jalan di Windows/
  macOS/ARM asli: bukti mock KERNEL32/libSystem di Linux +
  simulasi instruksi ARM, `scripts/target-native-test.sh`
  14/14. Contoh: `examples/target_native.dzeck`.
- `frontend.dzeck` —
  `python|js|c|go|rust|java|php|ruby|ts|kotlin|swift|dart <in>
  <out.dzeck>` subset dua belas bahasa (fungsi/rekursi,
  variabel, if/else, for rentang, while, cetak; alias
  `typescript` = `ts`); di luar subset ditolak pesan Indonesia
  + nomor baris. Contoh `examples/frontend/`, tes
  `scripts/support-all-test.sh` + `scripts/support-all2-test.sh`.
- `bindgen.dzeck` — `<header.h> <out.dzeck>` dan
  `--emit-header <in.dzeck> <out.h>`.
- `pkg.dzeck` v2 (ala mooncakes.io): `login`, `publish`,
  `install <pemilik/nama> <syarat> <url>` (resolver MVS
  transitif + `dzeck.lock` + verifikasi checksum SHA256),
  `update`, `remove`, `search`, `view`, `tree`, `deprecate`.
  Server registry `examples/registry.dzeck` (akun/token hash,
  namespace, semver wajib naik, homepage, docs). Panduan:
  `docs/EKOSISTEM.md`, tes `scripts/ekosistem-test.sh`.
- `doc.dzeck` — dokumentasi HTML dari `///` + item `pub`:
  `doc <dir-paket|berkas.dzeck> [keluaran.html]`.
- `debug.dzeck` — debugger DZECK: `debug <berkas.dzeck>
  [--jejak] [--break <baris>]...` kompilasi rantai DZECK,
  jalankan, laporan exit/panic(101)/sinyal; jejak/breakpoint
  lewat instrumentasi sumber (bukan ptrace/inspect variabel).
