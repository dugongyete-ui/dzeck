# Kebijakan Keamanan DZECK

Dokumen ini menjelaskan cara melaporkan kerentanan
keamanan DZECK secara bertanggung jawab, versi yang
didukung, dan bagaimana laporan ditangani. Keadaan
keamanan distribusi apa adanya (repo apt belum
bertanda tangan, audit statis, dan batasnya) dicatat di
[docs/KEAMANAN.md](docs/KEAMANAN.md); dokumen ini tidak
mengulang klaim di sana.

## Versi yang didukung

| Versi | Didukung |
|-------|----------|
| Rilis stabil terbaru (saat ini 2.2.0) | Ya — perbaikan keamanan diterbitkan di rilis berikutnya |
| Versi lebih lama | Tidak — silakan naik ke rilis terbaru |
| Kode di branch `main` sesudah rilis | Ya — laporan diterima, perbaikan masuk `main` |

Proyek ini dikelola satu pemelihara; belum ada cabang
LTS. Bila kebijakan dukungan berubah, tabel ini
diperbarui pada rilis yang sama.

## Melaporkan kerentanan

**Jangan** membuka issue publik untuk kerentanan yang
belum diperbaiki.

Laporkan secara privat lewat GitHub Security Advisories
repo ini:

1. Buka tab **Security** di
   <https://github.com/dugongyete-ui/dzeck/security>.
2. Pilih **Report a vulnerability** (private vulnerability
   reporting). Laporan hanya terlihat pemelihara sampai
   diterbitkan sebagai advisory.
3. Sertakan: versi DZECK dan platform, langkah reproduksi
   sekecil mungkin (berkas `.dzeck` minimal bila relevan),
   dampak yang Anda amati, dan saran perbaikan bila ada.

Bila tombol laporan privat tidak tersedia, buka issue
publik yang **hanya** meminta kanal privat (tanpa rincian
kerentanan), dan pemelihara akan membuka advisory privat
untuk Anda.

Jangan sertakan rahasia asli (token, kata sandi, kunci)
dalam laporan; contoh reproduksi wajib memakai nilai
palsu. Bila Anda menemukan rahasia yang terlanjur terbit
di repo, laporkan lewat jalur privat yang sama dan jangan
memakainya.

## Cakupan

Yang termasuk laporan keamanan:

- Compiler/assembler/linker: masukan `.dzeck` yang membuat
  compiler menjalankan kode sewenang-wenang, menulis di
  luar berkas keluaran, atau menghasilkan binary yang
  melanggar jaminan bahasa (mis. lolos borrow checker
  sampai merusak memori).
- Standard library dan tools resmi (`stdlib/`, `tools/`):
  injeksi perintah/SQL, path traversal, kebocoran rahasia
  di log, kelemahan kripto/auth/session/CSRF.
- Registry paket dan playground publik: pengambilalihan
  akun/paket, bypass autentikasi, eksekusi kode di luar
  sandbox.
- Rantai pasok: installer, bibit `bootstrap/`, paket
  apt/Termux, hash yang tidak cocok dengan artefak.

Yang bukan kerentanan (laporkan sebagai issue biasa):
program DZECK yang memang ditulis untuk melakukan hal
berbahaya oleh penulisnya sendiri, crash compiler tanpa
dampak keamanan (tetap bug — laporkan sebagai bug),
dan kelemahan pada contoh/template yang dinyatakan
sebagai bahan belajar, kecuali contoh itu disajikan
sebagai siap produksi.

## Proses penanganan dan disclosure

Target waktu berikut adalah komitmen upaya terbaik satu
pemelihara, bukan SLA kontraktual:

1. **Konfirmasi**: laporan diakui paling lambat 7 hari
   sesudah diterima.
2. **Penilaian**: pemelihara mereproduksi, menilai dampak,
   dan memberi tahu pelapor apakah laporan diterima
   sebagai kerentanan.
3. **Perbaikan**: dibuat di branch/advisory privat,
   disertai tes regresi. Perbaikan tidak diumumkan
   sebelum tersedia bagi pengguna.
4. **Disclosure terkoordinasi**: advisory diterbitkan
   bersamaan dengan rilis perbaikan, atau paling lambat
   90 hari sesudah laporan diterima — mana yang lebih
   dulu — kecuali disepakati lain dengan pelapor.
   Pelapor disebut dalam advisory bila mengizinkan.
5. **Penomoran**: advisory memakai pengenal GHSA dari
   GitHub; CVE diminta lewat GitHub (CNA) untuk kerentanan
   yang berdampak pada pengguna rilis. Sampai ada advisory
   pertama, belum ada CVE/GHSA DZECK yang terbit — jangan
   mengklaim nomor apa pun di luar yang terbit di tab
   Security repo.

## Safe harbor

Penelitian keamanan beritikad baik yang mengikuti
kebijakan ini — hanya menguji sistem/artefak DZECK
sendiri, tidak mengakses data pengguna lain, tidak
merusak layanan, dan melaporkan secara privat — tidak
akan dituntut oleh proyek. Hentikan pengujian dan laporkan
segera bila Anda menjumpai data pribadi atau rahasia
orang lain.

## Batas jujur

- Belum ada audit keamanan eksternal, fuzzing
  berkelanjutan, atau tanda tangan GPG rilis; status dan
  rencana persisnya ada di
  [docs/KEAMANAN.md](docs/KEAMANAN.md) dan
  [docs/FASE_100.md](docs/FASE_100.md) (fase 88–93).
- Kebijakan ini baru berlaku sejak diterbitkan di repo;
  ia belum teruji oleh laporan nyata pertama.
