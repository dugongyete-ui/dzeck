# Berkontribusi ke DZECK

Terima kasih sudah mau membantu. DZECK adalah bahasa
pemrograman yang compiler, standard library, dan tools-nya
ditulis dalam DZECK sendiri (100% kode DZECK, ditambah
bibit binary awal di `bootstrap/`). Dokumen ini menjelaskan
cara melaporkan bug, mengusulkan fitur, dan mengirim
perubahan yang bisa diterima.

Bahasa proyek adalah **Bahasa Indonesia**: pesan galat,
dokumentasi, dan diskusi utama berbahasa Indonesia.
Laporan dalam Bahasa Inggris tetap diterima; ringkasan
Inggris ada di [docs/en/README.md](docs/en/README.md).

## Sebelum mulai

- Baca status jujur proyek di [README.md](README.md) dan
  daftar pekerjaan sisa di
  [docs/FASE_100.md](docs/FASE_100.md). Banyak hal yang
  tampak "kurang" sudah tercatat di sana beserta buktinya;
  mengerjakan satu fase dari daftar itu adalah kontribusi
  yang paling berguna.
- Spesifikasi bahasa yang dibekukan ada di
  [docs/SPESIFIKASI.md](docs/SPESIFIKASI.md). Perubahan yang
  mematahkan program sah Edisi 1 wajib edisi baru — usulkan
  dulu lewat issue sebelum menulis kode.
- Kerentanan keamanan **jangan** dilaporkan sebagai issue
  publik; ikuti [SECURITY.md](SECURITY.md).
- Semua peserta wajib mengikuti
  [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Melaporkan bug

Pakai template issue **Laporan bug**. Laporan yang baik
memuat:

- versi DZECK (`dzeckc --version` bila tersedia, atau
  commit/artefak yang dipakai) dan platform
  (OS/arsitektur);
- berkas `.dzeck` **minimal** yang mereproduksi masalah;
- perintah persis yang dijalankan;
- hasil yang diharapkan vs hasil nyata (stdout/stderr dan
  kode keluar apa adanya).

## Mengusulkan fitur

Pakai template issue **Usulan fitur**. Jelaskan masalah
yang ingin diselesaikan sebelum solusinya, dan sebutkan
fase terkait di `docs/FASE_100.md` bila ada. Fitur bahasa
baru tidak diklaim sebelum ada tesnya — usulan yang
menyertakan contoh program dan perilaku yang diharapkan
jauh lebih mudah dinilai.

## Mengirim perubahan (pull request)

1. Fork repo, buat branch dari `main`.
2. Kerjakan satu perubahan terfokus per PR. Perubahan
   besar (fase baru) sebaiknya didiskusikan di issue dulu.
3. Ikuti aturan main proyek:
   - **Satu tahap selesai dan teruji dulu baru lanjut.**
     Tidak ada fitur diklaim sebelum ada tesnya.
   - Tambahkan/perbarui tes di `scripts/*-test.sh` untuk
     perilaku baru atau bug yang diperbaiki, dan jalankan
     tes terkait sampai hijau.
   - Bila mengubah perilaku bahasa yang dibekukan,
     perbarui `docs/SPESIFIKASI.md` dan
     `scripts/spesifikasi-test.sh` pada PR yang sama.
   - Dokumentasi diperbarui bersamaan dengan kode;
     CHANGELOG dicatat untuk perubahan yang terlihat
     pengguna.
   - Pesan galat baru berbahasa Indonesia.
   - Batas yang belum terbukti ditulis apa adanya —
     jangan mengklaim dukungan platform/fitur yang belum
     dijalankan di perangkat/OS aslinya.
4. Bila mengubah sumber compiler (`selfhost/dzeckc.dzeck`)
   atau assembler/linker, bibit `bootstrap/` wajib dibangun
   ulang dan hash-nya diperbarui pada urutan push yang
   sama, atau CI paritas murni akan merah. Jalankan bukti
   paritas lokal sebelum membuka PR:

   ```sh
   PARITAS_AWAL=bootstrap sh scripts/paritas-test.sh
   sh scripts/spesifikasi-test.sh
   ```
5. Isi template PR: ringkasan, fase terkait, tes yang
   dijalankan beserta hasilnya, dan batas jujur yang
   tersisa.
6. CI wajib hijau sebelum merge. Pemelihara boleh meminta
   perubahan; PR yang tidak aktif lama dapat ditutup dan
   dibuka lagi kapan pun.

## Gaya kode

- Kode DZECK mengikuti gaya berkas di sekitarnya; jalankan
  formatter resmi (`tools/fmt.dzeck`) bila tersedia untuk
  berkas yang diubah.
- Skrip shell: POSIX `sh`, `set -u` (atau `set -eu` untuk
  skrip build), komentar kepala menjelaskan yang diuji.
- Jangan memasukkan rahasia (token/kunci/.env) ke repo;
  `.gitignore` menahannya dan
  `scripts/audit-keamanan.sh` memeriksanya.

## Label issue/PR

Label berikut adalah skema resmi proyek. Label dibuat oleh
pemelihara di GitHub (berkas repo tidak dapat membuat
label); sampai label dibuat, pemelihara menandai issue/PR
secara manual dengan nama yang sama di judul bila perlu.

| Label | Arti |
|-------|------|
| `bug` | Perilaku salah yang dapat direproduksi |
| `fitur` | Usulan kemampuan baru |
| `bahasa` | Sintaks/semantik/spesifikasi bahasa |
| `compiler` | Compiler/assembler/linker/self-hosting |
| `stdlib` | Standard library |
| `web` | Backend/framework/registry/playground |
| `dokumentasi` | Dokumentasi dan contoh |
| `keamanan` | Keamanan non-rahasia (kerentanan: SECURITY.md) |
| `butuh-perangkat` | Bukti akhir perlu OS/perangkat/akun asli |
| `bantuan-dipakai` | Cocok dikerjakan kontributor baru |

## Lisensi kontribusi

DZECK berlisensi MIT ([LICENSE](LICENSE)). Dengan
mengirim kontribusi, Anda menyetujui kontribusi itu
dilisensikan dengan lisensi yang sama.
