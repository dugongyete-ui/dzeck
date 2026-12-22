# DZECK di Termux — status dan pengajuan

## Status jujur
- Binary bootstrap DZECK baru Linux x86-64 glibc.
- Belum ada bibit ARM64/aarch64, jadi `pkg install dzeck`
  di Termux Android BELUM bisa. Backend+assembler+linker
  ARM64 DZECK adalah pekerjaan tersendiri
  (docs/TERMUX_ARM64.md).
- `build.sh` di folder ini struktur ala termux-packages;
  build aarch64 sengaja gagal dengan pesan jelas, bukan
  paket kosong yang pura-pura jalan.
- `dzeck_2.0.0_aarch64-STRUKTUR-SAJA.deb` di dist/ hanya
  membuktikan struktur control/data .deb Termux
  (prefix /data/data/com.termux/files/usr), TANPA binary,
  jangan dipasang mengharap dzeck jalan.

## Langkah pengajuan ke termux-packages (sesudah bibit ARM64 ada)
1. Fork https://github.com/termux/termux-packages
2. Salin folder ini ke `packages/dzeck/` (build.sh di atas),
   sesuaikan TERMUX_PKG_SRCURL/SHA256 ke tag rilis DZECK.
3. Uji lokal: `./build-package.sh -I dzeck` dan pasang
   .deb hasil di Termux perangkat asli, jalankan hello+website.
4. Buka Pull Request ke termux/termux-packages dengan bukti
   uji perangkat; maintainer meninjau (lisensi, sumber,
   tidak ada binary blob tanpa sumber). Bibit bootstrap
   adalah binary blob — ini titik peninjauan terberat;
   siapkan penjelasan reproduksibilitas (bangun ulang dari
   sumber .dzeck identik byte-per-byte, bootstrap/README.md).
5. Sesudah merge, paket muncul di repo Termux dan pengguna
   bisa `pkg install dzeck`. Jadwal merge di tangan
   maintainer Termux, bukan kita.
