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
  publik. Audit statis ini dilengkapi audit kode
  compiler/stdlib (fase 88), tanda tangan paket/SBOM
  (fase 84), dan fuzzing terbatas (fase 89/23) di bawah;
  ketiganya selesai sebagian dengan batas persisnya,
  bukan selesai penuh.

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

## Tanda tangan paket + SBOM/provenance (fase 84)

`stdlib/tanda_paket.dzeck` + `tools/tanda_paket.dzeck`
menandatangani paket registry beserta SBOM subset
CycloneDX 1.5 (hash SHA-256 per berkas + dependensi,
deterministik tanpa cap waktu) dan provenance subset
in-toto/SLSA v1 (subject = identitas paket + checksum
payload, builder, sumber klaim penerbit). Yang
ditandatangani adalah pesan kanonik berawalan panjang
berisi identitas, checksum payload kanonik registry, dan
SHA-256 SBOM serta provenance; verifikasi membangun ulang
SBOM/provenance dari berkas yang benar-benar diterima dan
membandingkan persis, jadi mengubah berkas, SBOM,
provenance, identitas, checksum, atau tanda membuat
verifikasi gagal dengan pesan Indonesia.

```sh
tanda_paket buat-kunci ~/.dzeck/kunci-tanda.txt   # chmod 600
tanda_paket tandatangani ./paket-saya ~/.dzeck/kunci-tanda.txt ./keluar
tanda_paket verifikasi ./paket-saya ~/.dzeck/kunci-tanda.txt \
    ./keluar/nama-1.0.0.tanda.json

# Lewat registry: publish menandatangani, install memverifikasi
DZECK_KUNCI_TANDA=~/.dzeck/kunci-tanda.txt \
    pkg publish ./paket-saya https://registry.contoh
DZECK_KUNCI_VERIFIKASI=~/.dzeck/kunci-tanda.txt \
DZECK_WAJIB_TANDA=1 \
    pkg install alice/hitung 1.0.0 https://registry.contoh
```

Registry menyimpan amplop `tanda_paket` bersama payload
dan menolak amplop yang tidak konsisten (format/
algoritma/identitas/checksum/hash SBOM-provenance tidak
cocok), tetapi registry tidak memegang kunci penerbit
sehingga tidak memverifikasi tanda tangannya sendiri;
verifikasi kriptografis ada di klien `pkg install` sebelum
berkas apa pun ditulis. Tanpa `DZECK_KUNCI_VERIFIKASI`,
paket bertanda tangan hanya memicu peringatan;
`DZECK_WAJIB_TANDA=1` menolak paket tanpa amplop dan
install tanpa kunci verifikasi.

Batas jujur: tanda tangannya **HMAC-SHA256 simetris**,
bukan Ed25519/GPG. Pemverifikasi harus memegang kunci
yang sama dengan penerbit (dibagikan lewat jalur aman),
jadi ini membuktikan keutuhan dan asal dari pemegang
kunci bersama, bukan non-repudiasi publik dan bukan
pengganti tanda tangan GPG repo apt di atas. `kunci_id`
di amplop hanya sidik SHA-256 kunci untuk mengenali kunci
mana yang dipakai. SBOM/provenance adalah subset
CycloneDX/SLSA (bukan validasi skema penuh), dan medan
sumber/pembangun provenance adalah klaim penerbit yang
ikut ditandatangani, bukan bukti mandiri. Paket lama
tanpa amplop tetap bisa dipasang selama kebijakan
wajib-tanda tidak diaktifkan.

## Audit keamanan compiler/stdlib (fase 88)

Audit manual 2026-12-22 atas permukaan yang menerima
masukan tidak tepercaya: parser compiler
(`selfhost/dzeckc.dzeck`), `stdlib/json`, `stdlib/http` +
`stdlib/server`, `tools/pkg`, `examples/registry`, serta
jalur auth/JWT/CSRF/berkas statis yang sudah ada. Temuan
nyata, perbaikan, dan tes regresinya (semua di
`scripts/tanda-fuzz-audit-test.sh` kecuali disebut lain):

| # | Temuan | Dampak | Perbaikan |
|---|--------|--------|-----------|
| 1 | Parser compiler rekursi tanpa batas: 50.000 kurung/unary/blok bersarang atau rantai `1+1+...` 50.000 membuat compiler **segfault** (terukur: crash mulai ~500–1.000 tingkat) | DoS/crash saat mengompilasi sumber tidak tepercaya (playground/CI) | Penjaga kedalaman 256 (ekspresi/blok/unary/pola) + rantai operator/postfix maks 200 per tingkat presedensi, diagnostik `E0221` Indonesia; korpus regresi `tests/fuzz/korpus/compiler/tolak-*.dzeck` |
| 2 | Parser JSON rekursi tanpa batas kedalaman | Body registry/server bersarang dalam bisa menghabiskan stack proses | Kedalaman array/objek maks 128, lebih dalam = JSON tidak sah |
| 3 | Angka JSON longgar: `01`, `1.`, `1+2` diterima | Beda tafsir antar-parser (differential) pada payload registry/JWT | Tata bahasa angka RFC 8259 persis |
| 4 | Escape `\u0000` diterima lalu terpotong diam-diam (String DZECK berakhir NUL); surrogate tunggal di-encode CESU tidak sah | Nilai berubah diam-diam antara pengirim dan penerima | Keduanya ditolak sebagai JSON tidak sah; pasangan surrogate sah tetap bekerja |
| 5 | `pkg install` melewati verifikasi checksum bila field `checksum` kosong/hilang | Registry/proksi jahat menurunkan verifikasi jadi tanpa pemeriksaan | Checksum SHA-256 64 hex wajib ada dan cocok, selain itu install ditolak |
| 6 | Checksum payload yang berbeda dari `dzeck.lock` untuk versi yang sama diterima | Payload versi terkunci bisa diganti diam-diam | Ditolak sebagai payload berubah |
| 7 | Path berkas ganda di payload diterima registry dan install | Isi akhir bergantung urutan tulis; SBOM ambigu | Registry publish dan `pkg install` menolak path ganda |

Area yang diperiksa dan **tidak** ditemukan celah baru
pada audit ini (bukan jaminan tidak ada): berkas statis
(`sajikan_statis` menolak `..`/absolut/backslash dan
memeriksa realpath symlink), path berkas paket
(allowlist `dzeck.toml`/`README.md`/`src/<modul>.dzeck`),
JWT HS256 (alg persis, kunci >= 32 byte, exp wajib,
kunci JSON ganda ditolak, banding waktu-konstan), CSRF
double-submit waktu-konstan, token registry/admin
waktu-konstan + hash di DB, PBKDF2 dengan batas iterasi
terima, batas body publish 8 MiB, dan audit statis
rahasia/izin di atas.

Sisa risiko yang diketahui dan belum ditutup audit ini:
belum ada audit
eksternal/fuzzing coverage-guided jangka panjang;
`run_command` di stdlib/tools adalah shell apa adanya
(pemanggil wajib memvalidasi masukan, pola `dir_aman`/
`kutip_shell` yang sudah ada); PBKDF2 masih di bawah
rekomendasi OWASP (lihat `stdlib/auth.dzeck`); tanda
tangan paket masih HMAC simetris (di atas).

## Fuzzing terbatas + korpus regresi (fase 89 + 23)

`scripts/fuzz-dzeck.py` adalah harness fuzz mutasi
**deterministik dan terbatas**: semua acak dari
`--seed` (bawaan 20261222), `--iterasi` kasus per target,
`--timeout` per kasus. Targetnya: `korpus` (regresi
`tests/fuzz/korpus` + `manifest.json`: compiler ok/tolak,
JSON sah/tidak, HTTP parser), `compiler` (mutasi sumber +
generator sarang dalam; temuan = sinyal/timeout), `json`
(mutasi + oracle Python, dengan pengecualian
terdokumentasi `\u0000`/kedalaman > 128/surrogate
tunggal yang memang ditolak DZECK), `http` (mutasi request
ke `stdlib::http::parse`), `registry` (request mentah +
`POST /publish` JSON termutasi ke server hidup; temuan =
server mati/tidak menjawab), dan `sanitizer` (program
korpus ok + generator aritmetika dikompilasi
`--sanitize` lalu dijalankan; temuan = sinyal/laporan
sanitizer selain "tidak ada leak"). Temuan disimpan
sebagai berkas reproduksi di `--simpan-temuan`; temuan
nyata wajib disalin ke `tests/fuzz/korpus` + manifest
sebagai regresi permanen.

```sh
python3 scripts/fuzz-dzeck.py --iterasi 60
sh scripts/tanda-fuzz-audit-test.sh   # termasuk fuzz di atas
```

Batas jujur: ini fuzz regresi untuk dijalankan manual/CI
per perubahan, **belum** fuzzing berkelanjutan terjadwal
dan bukan coverage-guided (tanpa instrumentasi cakupan);
mode sanitizer adalah subset `--sanitize` compiler DZECK
(cek batas/null/double-free/leak), bukan ASan/UBSan
native. Menaikkan `--iterasi`/`--seed` lain adalah cara
memperluas cakupannya sebelum rilis.
