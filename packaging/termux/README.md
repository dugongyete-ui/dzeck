# DZECK di Termux — status dan pengajuan

## Status jujur
- Binary bootstrap DZECK (compiler penuh) baru Linux
  x86-64 glibc; compiler penuh ARM64 belum ada.
- BARU 2.2.2: `dist/dzeck_2.2.2_aarch64.deb` adalah
  paket Termux NYATA berisi binary ELF AArch64 statis
  subset (dzeck-halo, dzeck-website, dzeck-ular,
  dzeck-jalankan/interpreter subset, dzeck-termux)
  hasil `tools/target.dzeck arm64-exe` dari
  `examples/termux/*.dzeck`. Interpreter 2.2.2 menambah
  closure/float (fixed-point)/Map/generik erasure
  (contoh: `examples/termux/contoh3.dzeck`). Pasang tanpa
  sudo: `pkg install ./dzeck_2.2.2_aarch64.deb`
  (panduan: docs/TERMUX.md; bangun ulang:
  `sh packaging/termux/build-aarch64-deb.sh`; tes:
  `sh scripts/termux-test.sh`). Jalur pasang + dzeck-halo
  terbukti di perangkat Termux asli pada 2.2.0
  (docs/TERMUX.md); 2.2.2 sendiri bukti ELF + simulasi
  instruksi/syscall host, belum di perangkat.
- BARU: repo apt Termux SENDIRI di `docs/apt/termux/`
  (disajikan GitHub Pages). Pengguna tambah sumber sekali
  lalu `pkg install dzeck` seperti `pkg install python`
  (perintah persis + catatan keamanan `trusted=yes` tanpa
  GPG: docs/TERMUX.md). Bangun ulang indeks:
  `sh packaging/termux/build-apt-repo.sh`. Terverifikasi
  lokal dengan apt asli (update/policy/download aarch64,
  SHA256 cocok); belum terverifikasi dari URL publik
  karena belum di-push, dan .deb di pool/ butuh unggah
  binary via browser.
- Pengajuan repo resmi: `packages/dzeck/build.sh` +
  README di folder ini siap disalin ke fork
  termux-packages (membangun subset ARM64 yang sama).
  `build.sh` lama di folder ini struktur compiler PENUH
  yang sengaja gagal di aarch64; yang di `packages/dzeck/`
  adalah berkas pengajuan yang berlaku.
- Paket `*_aarch64-STRUKTUR-SAJA.deb` lama (2.0.0/2.1.0)
  hanya bukti struktur tanpa binary; sejak 2.2.0 sudah
  diganti paket nyata (kini 2.2.2) di atas.

## Langkah pengajuan ke termux-packages
Detail + titik peninjauan: `packages/dzeck/README.md`.
Ringkasnya:
1. Buat tag rilis v2.2.2, isi TERMUX_PKG_SHA256 sungguhan
   (sekarang masih SKIP_CHECKSUM).
2. Fork https://github.com/termux/termux-packages, salin
   `packages/dzeck/` dari folder ini ke `packages/dzeck/`.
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
