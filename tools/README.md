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
- `target.dzeck` — `wasm|arm64|windows|macos <in.dzeck> <out>`
  subset i64/String literal. Wasm jalan di Node;
  arm64/windows/macos terakit clang, belum jalan di CPU/OS asli.
- `frontend.dzeck` — `python|js|c <in> <out.dzeck>` subset.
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
