# DZECK di Termux — status dan pengajuan

## Status jujur
- Binary bootstrap DZECK (compiler penuh) baru Linux
  x86-64 glibc; compiler penuh ARM64 belum ada.
- BARU 2.2.0: `dist/dzeck_2.2.0_aarch64.deb` adalah
  paket Termux NYATA berisi binary ELF AArch64 statis
  subset (dzeck-halo, dzeck-website, dzeck-ular,
  dzeck-jalankan/interpreter subset, dzeck-termux)
  hasil `tools/target.dzeck arm64-exe` dari
  `examples/termux/*.dzeck`. Pasang tanpa sudo:
  `pkg install ./dzeck_2.2.0_aarch64.deb`
  (panduan: docs/TERMUX.md; bangun ulang:
  `sh packaging/termux/build-aarch64-deb.sh`; tes:
  `sh scripts/termux-test.sh`). Belum dijalankan di
  perangkat Termux asli; bukti ELF + simulasi syscall.
- `build.sh` di folder ini struktur ala termux-packages
  untuk compiler PENUH; build aarch64-nya sengaja gagal
  dengan pesan jelas sampai backend+assembler+linker
  ARM64 DZECK ada, bukan paket kosong pura-pura jalan.
- Paket `*_aarch64-STRUKTUR-SAJA.deb` lama (2.0.0/2.1.0)
  hanya bukti struktur tanpa binary; yang 2.2.0 sudah
  diganti paket nyata di atas.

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
