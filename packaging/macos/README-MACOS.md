# DZECK di macOS — status jujur

- Binary native macOS DZECK **belum ada dan belum terbukti
  jalan di Mac asli**. Target macos saat ini assembly subset
  terakit clang menjadi objek Mach-O, belum linker/executable.
- Tarball `dzeck-2.0.0-macos.tar.gz` berisi struktur
  `bin/` (README penanda), `share/dzeck/`, formula `dzeck.rb`.
- Formula Homebrew siap struktur; `odie` dengan pesan jelas
  bila binary belum ada, sha256 placeholder wajib diganti
  dari SHA256SUMS rilis resmi.
- Jalur nyata hari ini: belum ada selain membangun dari
  sumber di Linux/WSL. Pekerjaan menuju Mac asli: backend
  ARM64/x86-64 Mach-O + linker, uji di Mac, tap Homebrew
  sendiri, notarization bila distribusi .pkg.
