# tools DZECK

Perkakas yang ditulis dalam DZECK sendiri. Kompilasi dengan
compiler DZECK (stage2), misalnya:

```sh
./target/release/dzeckc selfhost/dzeckc.dzeck -o /tmp/stage2
/tmp/stage2 tools/fmt.dzeck /tmp/fmt.s
cc /tmp/fmt.s -o /tmp/fmt -lm -lpthread -ldl
```

- `fmt.dzeck` — formatter sederhana: indentasi 4 spasi per
  tingkat kurung kurawal (kurung di string/char/komentar tidak
  dihitung), baris kosong beruntun diciutkan.
  `fmt <berkas.dzeck> [keluaran.dzeck]`; tanpa keluaran, hasil
  ke stdout.
- `pkg.dzeck` — package manager: `pkg new <nama>` membuat
  `<nama>/dzeck.toml` + `<nama>/src/main.dzeck` (format sama
  dengan pkg compiler Rust), `pkg add <nama> <versi>` menambah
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
- `pkg.dzeck` juga `publish <dir> <url-registry>` dan
  `install <nama> <versi> <url-registry>` (registry online;
  server contoh `examples/registry.dzeck`).
