# Packaging DZECK — status per platform

| Platform | Artefak | Status jujur |
|---|---|---|
| Debian/Ubuntu amd64 | `dist/dzeck_2.0.0_amd64.deb` | Fungsional (bibit x86-64 + pkg/debug DZECK); **belum** repo apt resmi, pasang manual `apt install ./dzeck_2.0.0_amd64.deb` |
| Termux aarch64 | `dist/dzeck_2.0.0_aarch64-STRUKTUR-SAJA.deb` | Struktur saja, **tanpa binary**; `pkg install dzeck` belum bisa, lihat termux/README.md |
| Android ARM64 | APK dari `templates/android` | Builder tanpa SDK: manifest biner + DEX WebView + `libdzeck.so` DZECK + tanda v1; struktur/simulasi teruji, **belum HP asli**, lihat `android/README.md` |
| Windows | `dist/dzeck-2.0.0-windows.zip` | Struktur + installer ps1/bat; **.exe belum ada**, jalur hari ini WSL2 |
| macOS | `dist/dzeck-2.0.0-macos.tar.gz` + `macos/dzeck.rb` | Struktur + formula Homebrew; **binary Mac belum ada** |

Bangun semua: `sh scripts/rilis.sh 2.0.0` → `dist/` + `SHA256SUMS`.
