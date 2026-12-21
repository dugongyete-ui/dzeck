# DZECK 1.1 — Penyempurnaan Pasca-1.0

- Operator penugasan majemuk `+= -= *= /= %=` di compiler utama.
- Optimasi backend: constant folding integer/float, identitas
  aljabar, dan eliminasi cabang konstan pada IR.
- LSP: completion (36 item kata kunci + stdlib) dan hover,
  selain diagnostik.
- Registry paket lokal: `pkg publish` ke ~/.dzeck/registry dan
  `pkg install` ke vendor/, terbukti ujung-ke-ujung.
- Target Windows dan macOS: `--target windows|macos`
  menghasilkan assembly x86-64 yang terbukti dirakit clang
  menjadi objek COFF Windows dan Mach-O macOS.

191 pengujian lulus, clippy/rustfmt bersih.
