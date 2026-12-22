# Komunitas DZECK — infrastruktur dan cara ikut serta

Dokumen ini adalah infrastruktur komunitas DZECK di dalam
repo: kanal yang diusulkan, aturan main, cara memamerkan
proyek (showcase), moderasi, dan langkah aktivasi yang
hanya bisa dilakukan pemilik repo. Ini fase **99** di
[FASE_100.md](FASE_100.md).

## Status jujur (baca dulu)

- **Infrastruktur siap**: dokumen ini, halaman
  [showcase.html](showcase.html), templat entri showcase
  di [`examples/komunitas/TEMPLATE_SHOWCASE.md`](../examples/komunitas/TEMPLATE_SHOWCASE.md),
  contoh entri di
  [`examples/komunitas/CONTOH_ENTRI_SHOWCASE.md`](../examples/komunitas/CONTOH_ENTRI_SHOWCASE.md),
  templat issue showcase di
  [`.github/ISSUE_TEMPLATE/showcase.yml`](../.github/ISSUE_TEMPLATE/showcase.yml),
  dan tes `scripts/komunitas-test.sh`.
- **Komunitasnya belum hidup.** Belum ada pengguna luar
  yang terbukti memakai kanal-kanal di bawah, belum ada
  entri showcase dari pengguna asli (isi showcase saat ini
  proyek nyata dari repo ini sendiri), dan GitHub
  Discussions **belum diaktifkan** — mengaktifkannya butuh
  akun pemilik repo, tidak bisa dilakukan dari berkas.
- Fase 99 karena itu **belum selesai**: bukti selesainya
  adalah "komunitas hidup, showcase terisi" oleh orang
  sungguhan. Yang selesai di sini adalah kesiapan
  infrastrukturnya, supaya begitu pemilik mengaktifkan
  kanal dan pengguna pertama datang, jalurnya sudah ada
  dan teruji.

Jangan mengutip dokumen ini sebagai bukti DZECK sudah
punya komunitas pengguna. Belum.

## Kanal yang diusulkan

Urutan prioritas: mulai dari yang sudah ada di GitHub,
jangan membuka kanal baru sebelum yang lama ramai.

| Kanal | Untuk apa | Status |
|-------|-----------|--------|
| GitHub Issues (repo `dugongyete-ui/dzeck`) | Bug, usulan fitur, pengajuan showcase | Siap: templat bug/fitur/showcase ada di `.github/ISSUE_TEMPLATE/` |
| GitHub Discussions (repo yang sama) | Tanya-jawab, pengumuman, pamer proyek, ide | **Belum diaktifkan** — langkah pemilik di bawah |
| Situs <https://dugongyete-ui.github.io/dzeck/> + [showcase.html](showcase.html) | Wajah publik + daftar proyek | Hidup; showcase terisi proyek repo sendiri |
| Playground <https://dzeck-playground-z0lq45.hostkb.com/> | Coba DZECK tanpa pasang | Hidup |
| Registry <https://dzeck-registry-iqw13u.hostkb.com/> | Terbit/pasang paket | Hidup; paket pertama `dugongyete-ui/hitung` 0.1.0 terbit |
| Kanal chat (Discord/Telegram/dll.) | Obrolan santai | **Tidak diusulkan sekarang** — kanal kosong lebih buruk daripada tidak ada; nilai lagi sesudah Discussions ramai |

Alasan tidak langsung membuka Discord/Telegram: tiap
kanal butuh moderasi dan kehadiran pemelihara. Satu kanal
diskusi yang dijawab (Discussions) lebih berguna daripada
lima kanal kosong. Keputusan membuka kanal chat adalah
keputusan pemilik, sesudah ada pengguna nyata yang
memintanya.

## Aturan main

1. **Bahasa Indonesia adalah bahasa utama** proyek:
   pesan galat, dokumentasi, dan diskusi. Bahasa Inggris
   tetap diterima; ringkasan Inggris ada di
   [docs/en/README.md](en/README.md).
2. **Kode etik berlaku di semua ruang**:
   [CODE_OF_CONDUCT.md](../CODE_OF_CONDUCT.md). Pelanggaran
   dilaporkan privat lewat jalur di dokumen itu
   (tab Security → Report a vulnerability, judul diawali
   `[kode-etik]`), bukan di utas publik.
3. **Kerentanan keamanan bukan issue publik**: ikuti
   [SECURITY.md](../SECURITY.md).
4. **Jujur soal status**: jangan mengklaim fitur/platform
   yang belum teruji di perangkat aslinya. Status resmi
   ada di [FASE_100.md](FASE_100.md); batas yang belum
   terbukti ditulis apa adanya. Aturan yang sama berlaku
   untuk proyek showcase (lihat di bawah).
5. **Satu topik satu utas**: bug → templat bug dengan
   reproduksi minimal; fitur → templat fitur; pertanyaan
   pemakaian → Discussions kategori Tanya Jawab (sesudah
   aktif) atau issue sampai saat itu.
6. **Jangan menempel rahasia** (token, kata sandi, kunci)
   di issue/diskusi/showcase. Yang sudah terlanjur
   tertempel dianggap bocor: cabut/rotasi segera, lalu
   minta pemelihara menghapusnya.
7. Kontribusi kode mengikuti
   [CONTRIBUTING.md](../CONTRIBUTING.md): satu perubahan
   terfokus per PR, tes hijau, dokumentasi diperbarui
   bersamaan.

## Cara showcase proyekmu

Showcase adalah daftar proyek nyata yang dibangun dengan
DZECK, di [showcase.html](showcase.html). Syarat masuk:

- Proyeknya **nyata dan bisa dicoba**: ada tautan repo
  publik atau demo yang hidup, dan perintah persis untuk
  membangun/menjalankannya.
- **Bukti jalan**: keluaran persis, tangkapan layar, atau
  URL demo — bukan hanya klaim "sudah jalan".
- **Batas jujur disebut**: bagian yang belum selesai,
  platform yang belum diuji, data contoh vs data asli.
- Lisensi jelas (MIT dianjurkan, sama seperti DZECK).
- Bukan spam, bukan tiruan proyek orang lain tanpa
  atribusi, tidak melanggar kode etik.

Langkah mengajukan:

1. Salin
   [`examples/komunitas/TEMPLATE_SHOWCASE.md`](../examples/komunitas/TEMPLATE_SHOWCASE.md),
   isi semua kolomnya. Contoh terisi:
   [`examples/komunitas/CONTOH_ENTRI_SHOWCASE.md`](../examples/komunitas/CONTOH_ENTRI_SHOWCASE.md).
2. Buka issue dengan templat **Showcase proyek**
   (`.github/ISSUE_TEMPLATE/showcase.yml`) dan tempel
   entri yang sudah diisi, **atau** kirim PR yang
   menambahkan entri yang sama sebagai kartu baru di
   `docs/showcase.html`.
3. Pemelihara memeriksa tautan + bukti jalan + batas
   jujur. Entri yang lolos digabung; yang belum, diminta
   dilengkapi di utas yang sama.
4. Proyek berubah besar atau tautannya mati? Perbarui
   entri lewat PR/issue yang sama. Entri bertautan mati
   yang tidak diperbaiki dapat dihapus pemelihara.

Paket untuk registry adalah jalur terpisah dari showcase:
lihat contoh paket
[`examples/komunitas/hitung-uang/`](../examples/komunitas/hitung-uang/README.md)
dan [EKOSISTEM.md](EKOSISTEM.md). Paket yang terbit boleh
sekalian diajukan ke showcase.

## Moderasi

- Pemelihara (pemilik repo) adalah moderator sampai ada
  moderator komunitas yang ditunjuk tertulis di dokumen
  ini. Belum ada moderator lain — jangan mengklaim ada.
- Tindakan mengikuti tangga penegakan di
  [CODE_OF_CONDUCT.md](../CODE_OF_CONDUCT.md): koreksi
  privat → peringatan resmi → larangan sementara →
  larangan permanen untuk pelanggaran berat/berulang.
- Spam, tautan berbahaya, dan rahasia yang tertempel
  dihapus secepatnya tanpa menunggu tangga di atas;
  pemilik rahasia diminta merotasinya.
- Keputusan moderasi disampaikan alasannya bila pantas;
  banding lewat jalur privat yang sama seperti laporan
  kode etik.
- Showcase: pemelihara boleh menolak/menurunkan entri
  yang buktinya tidak bisa diverifikasi, tautannya mati,
  atau batas jujurnya menyesatkan. Penolakan bukan vonis
  atas proyeknya — lengkapi buktinya lalu ajukan lagi.

## Langkah aktivasi oleh pemilik repo

Bagian ini **hanya bisa dilakukan pemilik** (`dugongyete-ui`)
dengan akun GitHub-nya; tidak ada berkas di repo yang bisa
melakukannya. Urutannya:

1. **Aktifkan Discussions**: repo `dugongyete-ui/dzeck` →
   Settings → General → Features → centang
   **Discussions** → Set up discussions.
2. **Buat kategori Discussions** persis ini (nama +
   format):
   - `Pengumuman` (Announcement) — rilis dan kabar resmi,
     hanya pemelihara yang membuka utas.
   - `Tanya Jawab` (Q&A) — pertanyaan pemakaian, jawaban
     bisa ditandai sebagai jawaban.
   - `Showcase` (Show and tell) — pamer proyek; entri
     yang lolos kurasi masuk `docs/showcase.html`.
   - `Ide` (Ideas) — usulan arah sebelum jadi issue fitur.
3. **Buat label** `showcase` (dan label lain di skema
   [CONTRIBUTING.md](../CONTRIBUTING.md) bila belum ada):
   repo → Issues → Labels → New label. Templat issue
   showcase sudah memakai label `showcase`; sebelum label
   dibuat, GitHub tidak menerapkannya.
4. **Aktifkan pelaporan privat** bila belum: Settings →
   Security → Private vulnerability reporting → Enable.
   Jalur laporan kode etik dan keamanan bergantung ini.
5. **Utas pembuka**: buka satu utas di `Pengumuman`
   ("Selamat datang — kanal ini baru dibuka, ini status
   jujur DZECK") dan satu di `Showcase` yang menautkan
   [showcase.html](showcase.html) + templat entri. Jangan
   mengklaim ramai; tulis apa adanya bahwa kanal baru
   dibuka.
6. **Sesudah aktif**, perbarui dokumen ini: ganti status
   Discussions dari "belum diaktifkan" menjadi tautan
   aslinya, dan catat tanggal aktivasinya. Sampai itu
   terjadi, status di atas adalah yang benar.

Sesudah langkah 1–5, yang masih kurang untuk fase 99
selesai adalah **pengguna asli**: pertanyaan nyata di
Discussions/Issues dan minimal satu entri showcase dari
orang selain pemelihara. Itu tidak bisa dibuat dari repo;
itu hasil orang menemukan dan memakai DZECK.

## Tes

```sh
sh scripts/komunitas-test.sh
```

Memverifikasi keberadaan dan isi berkas komunitas +
showcase + templat, tautan lokal antarberkas, dan
keberadaan enam fase butuh-perangkat di
[UJI_PERANGKAT.md](UJI_PERANGKAT.md). Tes hijau membuktikan
infrastruktur ada dan konsisten — **bukan** membuktikan
komunitas hidup.
