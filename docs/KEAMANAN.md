# Keamanan DZECK: audit, tanda tangan apt, tag rilis

Dokumen ini mencatat keadaan keamanan distribusi DZECK apa
adanya, cara mengauditnya, dan langkah persis pemilik proyek
untuk menandatangani repo apt Termux serta membuat tag rilis.
Tidak ada klaim di sini yang belum dibuktikan perintah di
bawahnya.

## Status jujur hari ini

- Repo apt Termux (`docs/apt/termux/`, disajikan GitHub
  Pages) **belum bertanda tangan GPG**: tidak ada
  `InRelease`/`Release.gpg`, baris sumber pengguna memakai
  `[trusted=yes]` (apt melewati verifikasi tanda tangan;
  hash SHA256 paket tetap diperiksa, keaslian repo dijaga
  HTTPS GitHub Pages saja). Lihat [TERMUX.md](TERMUX.md).
- **Belum ada kunci GPG rilis.** Skrip persiapan tidak
  membuat kunci rahasia sendiri: membuat kunci adalah
  keputusan pemilik (passphrase, backup, pencabutan), dan
  kunci yang dibuat diam-diam oleh skrip di mesin bersama
  bukan kunci yang bisa dipercaya siapa pun.
- Installer `install.sh` mem-pin SHA256 tarball rilis dan
  memverifikasi `bootstrap/SHA256SUMS`; aset GitHub Release
  harus sama persis dengan pin itu sebelum perintah
  `curl | sh` diumumkan.
- Audit statis terakhir (`scripts/audit-keamanan.sh`):
  tidak ada pola rahasia penyedia, berkas kunci/.env,
  world-writable/setuid, `curl|sh` yang dieksekusi skrip
  sendiri, atau `http://` non-lokal di jalur distribusi;
  rantai hash apt dan bibit bootstrap cocok. Peringatan
  yang tersisa persis dua: apt belum bertanda tangan, dan
  pin installer belum terverifikasi terhadap aset Release
  publik. Audit ini statis dan offline — bukan pengganti
  fuzzing (fase 89) atau audit kode compiler/stdlib
  mendalam (fase 88), yang masih terbuka di
  [FASE_100.md](FASE_100.md).

## Audit keamanan

```sh
sh scripts/audit-keamanan.sh           # laporan; gagal = exit 1
sh scripts/audit-keamanan.sh --ketat   # peringatan ikut menggagalkan
sh scripts/audit-keamanan-test.sh      # tes audit + GPG + tag (tmp)
```

Yang diperiksa: pola rahasia (GitHub/AWS/Slack/kunci
privat), berkas `*.key`/`*.p12`/`id_rsa*`/`.env`, cakupan
`.gitignore` untuk rahasia, izin world-writable/setuid,
sintaks semua skrip shell, `curl|sh` dan `chmod 777` yang
dieksekusi skrip, `http://` non-lokal di
installer/packaging/deploy, rantai hash repo apt
(`Release -> Packages -> .deb`), konsistensi klaim
tanda tangan antara `InRelease` dan [TERMUX.md](TERMUX.md),
`bootstrap/SHA256SUMS`, pin hash installer, dan cakupan
`docs/indeks-cari.json` atas semua `docs/*.md`.

Perbaikan dari audit pertama (2026-12-22): `.gitignore`
sebelumnya tidak menahan `.env`/`*.key`/`*.pem` — kini
ditahan; indeks pencarian tertinggal empat dokumen
(`MEDIA`, `MULAI`, `TERMUX`, `TERMUX_ARM64`) — kini
dibangkitkan ulang mencakup semua `docs/*.md` dan audit
menjaganya; `build-apt-repo.sh` kini membuang tanda tangan
lama setiap `Release` dibangun ulang tanpa kunci, agar
repo tidak menyajikan tanda tangan basi.

## Membuat kunci GPG rilis (sekali, oleh pemilik)

Di mesin pemilik sendiri — bukan di repo, bukan di mesin
bersama:

```sh
gpg --quick-generate-key 'DZECK Rilis <EMAIL-PEMILIK>' ed25519 sign 2y
gpg --list-keys --with-fingerprint
# Backup WAJIB sebelum dipakai menandatangani apa pun:
gpg --export-secret-keys --armor <FINGERPRINT> > dzeck-rilis-rahasia.asc
gpg --gen-revoke <FINGERPRINT> > dzeck-rilis-cabut.asc
```

Simpan kedua berkas backup di luar repo (mis. pengelola
kata sandi / media offline), beri passphrase kuat pada
kunci, dan catat fingerprint-nya. Kunci rahasia tidak
pernah masuk repo: `.gitignore` menahan `*.key`/`*.pem`,
dan `apt-tandatangani.sh` menolak `GNUPGHOME` di dalam
pohon repo. Hanya kunci **publik** yang diterbitkan.

## Menandatangani repo apt

Sesudah kunci ada di keyring pemilik:

```sh
sh packaging/termux/build-apt-repo.sh   # indeks segar dari .deb terbaru
DZECK_APT_GPG_KEY=<FINGERPRINT> \
    sh packaging/termux/apt-tandatangani.sh
sh packaging/termux/apt-verifikasi.sh --ketat
```

`apt-tandatangani.sh` menghasilkan
`dists/stable/InRelease` + `Release.gpg` dan kunci publik
`dzeck-archive-keyring.gpg`/`.asc` di akar repo apt, lalu
memverifikasi tanda tangannya sendiri sebelum menerbitkan.
Tanpa `DZECK_APT_GPG_KEY` skrip berhenti dengan kode 2 dan
tidak mengubah apa pun. Setiap pembangunan ulang indeks
sesudah itu cukup:

```sh
DZECK_APT_GPG_KEY=<FINGERPRINT> sh packaging/termux/build-apt-repo.sh
```

(build menandatangani ulang otomatis; tanpa kunci, tanda
tangan lama dibuang dan peringatan dicetak.)

Urutan publikasi yang benar — jangan dibalik:

1. Commit + push `InRelease`, `Release.gpg`, dan kunci
   publik; tunggu GitHub Pages menyajikannya.
2. Verifikasi dari URL publik di Termux/VM bersih, tanpa
   `trusted=yes`:

   ```bash
   mkdir -p $PREFIX/etc/apt/keyrings
   curl -fsSL https://dugongyete-ui.github.io/dzeck/apt/termux/dzeck-archive-keyring.gpg \
       -o $PREFIX/etc/apt/keyrings/dzeck.gpg
   echo 'deb [signed-by='$PREFIX'/etc/apt/keyrings/dzeck.gpg] https://dugongyete-ui.github.io/dzeck/apt/termux stable main' \
       > $PREFIX/etc/apt/sources.list.d/dzeck.list
   pkg update && pkg install dzeck
   ```

   Cocokkan fingerprint kunci publik
   (`gpg --show-keys $PREFIX/etc/apt/keyrings/dzeck.gpg`)
   dengan fingerprint yang diumumkan pemilik lewat jalur
   lain (README/Release GitHub), bukan hanya dari URL yang
   sama — kunci yang diunduh dari server yang sama dengan
   repo hanya membuktikan konsistensi, bukan keaslian.
3. Baru sesudah langkah 2 terbukti: perbarui
   [TERMUX.md](TERMUX.md) mengganti `[trusted=yes]`
   menjadi `[signed-by=...]` dan cantumkan fingerprint.
   Audit menandai ketidakcocokan klaim ini di kedua arah.

## Tag rilis

```sh
sh scripts/tag-rilis.sh 2.2.0          # dry-run: gerbang saja
sh scripts/tag-rilis.sh 2.2.0 --buat   # buat tag lokal v2.2.0
DZECK_TAG_GPG_KEY=<FINGERPRINT> \
    sh scripts/tag-rilis.sh 2.2.0 --buat   # tag bertanda tangan
```

Gerbang: entri `CHANGELOG.md` untuk versi itu, pohon git
bersih, tag belum ada (versi tidak dipakai ulang),
`dist/SHA256SUMS` dan `bootstrap/SHA256SUMS` cocok, repo
apt lulus `apt-verifikasi.sh`. Skrip **tidak pernah push**;
ia mencetak `git push origin vX.Y.Z` untuk dijalankan
manusia sesudah `git show`.

Sesudah tag ter-push, manual berurutan:

1. Unggah aset GitHub Release `dzeck-X.Y.Z.tar.gz` yang
   SHA256-nya sama persis dengan pin di `install.sh`
   (bangun dengan `sh scripts/rilis.sh X.Y.Z`); verifikasi
   unduhan publiknya sebelum mengumumkan `curl | sh`.
2. Isi `TERMUX_PKG_SHA256` di
   `packaging/termux/packages/dzeck/build.sh` dengan
   SHA256 tarball tag itu (mengganti `SKIP_CHECKSUM`),
   lalu ajukan PR ke termux-packages
   (`packaging/termux/README.md`).
3. Tandatangani repo apt (di atas) bila kunci rilis sudah
   dibuat, dan jalankan `audit-keamanan.sh --ketat`
   sebagai gerbang akhir: sesudah apt bertanda tangan dan
   pin installer terverifikasi, `--ketat` harus hijau
   penuh.

## Melaporkan celah

Jangan membuka issue publik untuk celah yang bisa
dieksploitasi, dan jangan pernah menempel token/kunci
sungguhan di laporan. Gunakan GitHub Security Advisories
repo `dugongyete-ui/dzeck` (tab Security → Report a
vulnerability) bila aktif; bila belum, hubungi pemilik
lewat profil GitHub-nya dengan ringkasan dampak dan
langkah reproduksi tanpa rahasia. Penomoran CVE dan
kebijakan disclosure formal adalah fase 93 di
[FASE_100.md](FASE_100.md) dan belum selesai — dokumen ini
adalah proses sementaranya, bukan klaim bahwa fase itu
tuntas.
