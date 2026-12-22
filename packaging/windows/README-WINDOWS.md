# DZECK di Windows — status jujur

- Binary native Windows (`.exe`) DZECK **belum ada dan belum
  terbukti jalan di Windows asli**. Target windows saat ini
  assembly subset yang terakit clang menjadi objek COFF
  (scripts/target-test.sh), belum linker PE/executable.
- Zip rilis `dzeck-2.0.0-windows.zip` berisi struktur
  `bin/` (README penanda, tanpa .exe), `share/dzeck/`
  (stdlib/tools/examples), `install.ps1`, `install.bat`.
- `install.ps1` menyiapkan `%LOCALAPPDATA%\DZECK` + PATH dan
  memberi pesan jelas bahwa binary belum disertakan.
- Jalur nyata hari ini di Windows: WSL2 Ubuntu, lalu paket
  Debian `dzeck_2.0.0_amd64.deb` atau `sh install.sh`.
- Pekerjaan menuju .exe asli: backend+linker PE DZECK atau
  cross-link MinGW dari assembly, lalu uji di Windows asli
  dan installer Inno/NSIS + winget manifest.
