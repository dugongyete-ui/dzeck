# DZECK di ARM64 / Termux Android

## Status jujur

> Pembaruan 2.2.0: paket Termux aarch64 nyata berisi
> program subset ARM64 (halo/website/ular/interpreter)
> sudah ada — lihat [TERMUX.md](TERMUX.md). Dokumen ini
> membahas compiler penuh ARM64 yang masih belum ada.

- Bibit binary rantai DZECK yang terlampir di `bootstrap/` hanya
  **Linux x86-64 glibc**. Binary itu tidak jalan di Android/ARM64.
- Di mesin pengembangan x86-64, assembly AArch64 hasil
  `tools/target.dzeck` terbukti **terakit** menjadi objek ELF ARM
  aarch64 dengan clang. Belum terbukti **dijalankan** di perangkat
  ARM/Termux, karena tidak ada qemu-aarch64 maupun sysroot
  aarch64/Android di mesin pengembangan.
- Jadi jalur Termux di bawah adalah instruksi membangun dari
  sumber di perangkat itu sendiri. Jalur ini belum diverifikasi
  di perangkat asli; laporkan hasilmu bila mencobanya.

## Membangun di Termux

Prasyarat: Termux dari F-Droid (bukan Play Store lama), koneksi
internet untuk paket.

```bash
pkg update
pkg install git clang binutils sqlite
git clone https://github.com/dugongyete-ui/dzeck.git
cd dzeck
```

1. Bootstrap Rust sudah dihapus dari proyek (2026-12-22);
   tidak ada lagi langkah cargo. Rantai DZECK saat ini
   menargetkan Linux x86-64, jadi di ARM64 belum ada bibit
   binary yang jalan; jalur yang terbukti adalah menghasilkan
   assembly AArch64 subset di mesin x86-64 lalu merakitnya
   di Termux (langkah 2).

2. Hasilkan assembly AArch64 dari program DZECK subset dengan
   alat target (dibangun di x86-64 atau di Termux bila rantai
   DZECK sudah jalan):

   ```bash
   # di mesin x86-64 dengan rantai DZECK:
   ./target-dzeck arm64 examples/target_wasm_arm.dzeck program.s
   # pindahkan program.s ke Termux, lalu:
   clang program.s -o program
   ./program
   ```

   Keluaran yang diharapkan untuk contoh itu:

   ```text
   Halo Wasm
   610
   45
   ```

3. Rantai penuh DZECK di ARM64 (compiler+assembler+linker
   ARM64) belum ada: assembler/linker DZECK saat ini khusus
   x86-64 ELF glibc. Itu pekerjaan lanjutan, bukan klaim
   selesai.

## Yang masih kurang untuk ARM64 penuh

- Backend AArch64 penuh di compiler DZECK (bukan subset alat
  target), termasuk runtime heap/String/Vec/Map/HTTP/SQLite.
- Assembler + linker ELF AArch64 dalam DZECK.
- Bibit binary ARM64 yang dibangun dan dibuktikan di perangkat.
