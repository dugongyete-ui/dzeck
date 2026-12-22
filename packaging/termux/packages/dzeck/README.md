# Pengajuan DZECK ke termux-packages (repo resmi)

Folder ini siap disalin sebagai `packages/dzeck/` di fork
https://github.com/termux/termux-packages. Sesudah maintainer
Termux merge Pull Request-nya, pengguna cukup:

```bash
pkg install dzeck
```

tanpa menambah sumber apt apa pun — persis seperti
`pkg install python`. Sampai merge itu terjadi, jalur yang
hidup adalah repo apt DZECK sendiri (lihat `docs/TERMUX.md`):
tambah sumber sekali, lalu `pkg install dzeck`.

## Langkah pengajuan

1. Buat tag rilis `v2.2.2` di github.com/dugongyete-ui/dzeck
   (belum tentu ada; `TERMUX_PKG_SRCURL` menunjuk ke sana).
2. Unduh tarball tag itu, hitung SHA256-nya, ganti
   `TERMUX_PKG_SHA256=SKIP_CHECKSUM` di `build.sh` dengan
   hash sungguhan. Jangan ajukan PR dengan SKIP_CHECKSUM.
3. Fork termux/termux-packages, salin folder ini ke
   `packages/dzeck/`.
4. Uji di builder: `./build-package.sh -I dzeck`.
5. Pasang .deb hasil di Termux perangkat asli (aarch64),
   jalankan `dzeck-halo`, `dzeck-website`, `dzeck-ular`,
   `dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh.dzeck`,
   simpan bukti keluarannya.
6. Buka Pull Request dengan bukti uji perangkat itu.

## Titik peninjauan yang harus dijawab jujur

- Paket ini berisi program **subset** ARM64 DZECK, bukan
  compiler penuh ARM64 (belum ada).
- `bootstrap/` di tarball sumber berisi binary bibit x86-64
  yang dipakai builder untuk mengompilasi alat target.
  Binary blob adalah titik peninjauan terberat di
  termux-packages; siapkan penjelasan reproduksibilitas
  (`bootstrap/README.md`: bangun ulang dari sumber `.dzeck`
  identik byte-per-byte). Maintainer bisa menolak sampai
  bibit bisa dibangun dari sumber di builder — itu keputusan
  mereka, jadwal merge bukan di tangan kita.
- `build.sh` ini belum pernah dijalankan di builder
  termux-packages maupun perangkat Termux asli.
