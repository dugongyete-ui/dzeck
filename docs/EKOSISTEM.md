# Ekosistem DZECK (registry ala mooncakes.io)

Registry paket DZECK v2 + package manager `pkg` v2 + dokumentasi
otomatis + installer satu perintah. Semuanya kode DZECK di atas
rantai compiler/assembler/linker DZECK sendiri.

## Registry publik

Sudah hidup dan terverifikasi pada 2026-12-22:

- **Registry:** <https://dzeck-registry-iqw13u.hostkb.com>
- **Playground:** <https://dzeck-playground-z0lq45.hostkb.com>
- **Situs resmi:** <https://dugongyete-ui.github.io/dzeck/>

Paket pertama `dugongyete-ui/hitung` versi `0.1.0` sudah terbit
di registry publik, dan login GitHub nyata sudah berhasil.
Contoh memakai registry publik:

```sh
pkg login-github https://dzeck-registry-iqw13u.hostkb.com
# buka https://github.com/login/device, masukkan kode yang tampil
pkg search hitung https://dzeck-registry-iqw13u.hostkb.com
pkg install dugongyete-ui/hitung "0.1.0" https://dzeck-registry-iqw13u.hostkb.com
```

Catatan jujur: registry publik di-host di HostKB dan
persistensi basis datanya saat redeploy/restart **belum
terbukti**; tanpa volume persisten yang terkonfirmasi, paket
yang terbit bisa hilang saat container dibangun ulang.
Mitigasinya sekarang ada di registry sendiri: endpoint admin
backup/restore (lihat "Backup & restore registry" di bawah)
untuk mengambil snapshot SQLite dari luar secara berkala dan
memulihkannya sesudah redeploy. Itu terbukti lokal
(`scripts/keandalan-registry-test.sh`), tetapi belum
dijalankan terhadap registry publik HostKB; sampai backup
berkala benar-benar terpasang dan volume persisten
terkonfirmasi, catatan di atas tetap berlaku.

## Pasang DZECK

Dari checkout/tarball terekstrak:

```sh
sh install.sh
dzeckc contoh.dzeck -o contoh && ./contoh
```

Satu perintah dari internet (kanal main, terbukti bekerja;
hash tarball tidak di-pin karena berubah tiap push,
kepercayaan pada HTTPS GitHub + hash bibit di dalam arsip):

```sh
curl -fsSL https://raw.githubusercontent.com/dugongyete-ui/dzeck/main/install.sh | DZECK_CHANNEL=main sh
```

Perintah bawaan tanpa `DZECK_CHANNEL` mengunduh aset rilis
`dzeck-2.1.0.tar.gz` dari GitHub Releases dan memverifikasi
SHA-256 yang di-pin di `install.sh`; aset itu **belum
terbit** (404 saat dicek 2026-12-22), jadi jalur bawaan baru
hidup sesudah aset diunggah. Tarball sendiri bisa dipasang
dengan `DZECK_TARBALL_URL`/`DZECK_TARBALL_FILE` yang wajib
disertai `DZECK_TARBALL_SHA256` (fail-closed).

`install.sh` memasang rantai bootstrap + `stdlib/` + contoh
(termasuk `examples/toko/`) + tools (`pkg`, `doc`, `fmt`
dibangun dari sumber `.dzeck`) ke `~/.local/dzeck` (ganti
dengan `DZECK_HOME=/path/lain`), dibangun di staging lalu
ditukar utuh, dengan uji asap hello sebelum tukar. Binary
bootstrap Linux x86-64 glibc; hash bibit selalu
diverifikasi dari `bootstrap/SHA256SUMS` (installer
berhenti bila tidak ada alat SHA-256). PATH ditambah
idempoten ke `~/.profile` (dan `~/.bashrc`/`~/.zshrc` yang
ada); matikan dengan `DZECK_NO_MODIFY_PATH=1`. Tes offline:
`sh scripts/installer-test.sh`. Ini fase 80 di
[FASE_100.md](FASE_100.md).

## Jalankan registry sendiri (lokal)

```sh
# bangun examples/registry.dzeck dengan rantai DZECK, lalu:
./registry 18090
```

Buka `http://127.0.0.1:18090/` untuk halaman paket terbaru +
trending + pencarian. Basis data SQLite di `registry.db`
(atau `$DZECK_REGISTRY_DB`).

Server registry mendukung HTTP keep-alive (maks 100 request
per koneksi, idle 10 detik) dan banyak koneksi sekaligus
(kolam 16 thread pekerja): klien yang lambat/diam tidak
memblokir klien lain. Eksekusi handler tetap terserialisasi
satu mutex demi keamanan SQLite (koneksi baru per
`sqlite_exec` tanpa busy-timeout, pola cek-lalu-sisip untuk
semver/akun), jadi yang paralel adalah penerimaan dan
pembacaan koneksi, bukan throughput handler.

## Backup & restore registry

Aktifkan endpoint admin dengan env token panjang acak
(jangan dicetak/dicatat di log; perlakukan seperti kata
sandi root registry):

```sh
export DZECK_REGISTRY_ADMIN_TOKEN='<token panjang acak>'
./registry 18090
```

Tanpa env itu (kosong/tidak diset) kedua endpoint nonaktif
dan menjawab 404. Dengan env terisi, wajib header
`Authorization: Bearer <token>`; token salah/tidak ada
dijawab 401.

```sh
# Backup: snapshot SQLite konsisten (VACUUM INTO) sebagai
# JSON base64 + sha256_base64, simpan di luar server.
curl -sf -H "Authorization: Bearer $DZECK_REGISTRY_ADMIN_TOKEN" \
    https://registry.example/admin/backup > backup-registry.json

# Restore: verifikasi sha/header/integrity_check/skema dulu,
# basis data lama disimpan sebagai <db>.sebelum-restore.
curl -sf -X POST -H "Authorization: Bearer $DZECK_REGISTRY_ADMIN_TOKEN" \
    -H 'Content-Type: application/json' \
    --data-binary @backup-registry.json \
    https://registry.example/admin/restore
```

Alur selamat redeploy tanpa volume persisten: pasang cron
di mesin lain yang mengambil `/admin/backup` berkala
(mis. tiap jam) dan menyimpan beberapa salinan terakhir;
sesudah redeploy, restore backup terakhir ke instance baru
sebelum mengumumkan registry siap. Respons backup
di-streaming `Transfer-Encoding: chunked` per potongan
dari berkas snapshot (sha256 dihitung inkremental), jadi
memori server tetap kecil berapa pun ukuran basis data —
aman di platform memori kecil seperti HostKB 128 MB.
Batas ukuran basis data lewat endpoint ini 48 MiB, bisa
diturunkan operator lewat env
`DZECK_REGISTRY_BACKUP_MAKS_BYTE` (dijepit 1 KiB..48 MiB;
di atas batas backup menjawab 413 sebelum mengirim apa
pun); di atas itu salin berkas SQLite langsung dari
volume. Restore masih memuat body utuh di memori (batas
request server 64 MiB). Restore sebaiknya dari backup versi
registry yang sama atau lebih lama (migrasi skema dijalankan
sesudah restore).

## Terbitkan paket

```sh
pkg login alice http://127.0.0.1:18090
```

Login pertama mendaftarkan akun dan menyimpan token di
`~/.dzeck/credentials` (registry hanya menyimpan hash SHA256
token). Login berikutnya dengan token yang sama:
`pkg login alice <url> <token>`.

`dzeck.toml` paket:

```toml
[paket]
pemilik = "alice"
nama = "hitung"
versi = "1.0.0"
deskripsi = "Kalkulator sederhana"

[dependensi]
bob/bantu = ">=1.0.0"
```

`src/lib.dzeck` adalah titik masuk; komentar `///` di atas item
`pub` menjadi dokumentasi:

```dzeck
/// Mengalikan dua bilangan bulat.
pub fn kali(a: i64, b: i64) -> i64 {
    return a * b;
}
```

```sh
pkg publish ./hitung http://127.0.0.1:18090
```

Aturan publish: namespace `pemilik/nama` hanya boleh diterbitkan
pemiliknya (token salah 401, token pemilik lain 403), versi
semver `MAJOR.MINOR.PATCH` wajib naik dari versi tertinggi,
payload disimpan dengan checksum SHA256, dokumentasi HTML
dibangkitkan otomatis di `/dok/alice/hitung`.

## Pakai paket

```sh
pkg search hitung http://127.0.0.1:18090
pkg view alice/hitung http://127.0.0.1:18090
pkg install alice/hitung ">=1.0.0" http://127.0.0.1:18090
pkg tree
```

Install menyelesaikan dependensi transitif dengan MVS sederhana
(versi terendah yang memenuhi semua syarat; `^`, `~`, `>=`, `>`,
`<=`, `<`, persis, `*`, gabungan koma), memverifikasi checksum
SHA256 tiap payload sebelum menulis berkas, menulis
`vendor/<pemilik>/<nama>/`, menyalin modul ke `src/<nama>.dzeck`
agar `mod hitung;` bekerja, dan mencatat versi persis +
checksum di `dzeck.lock`. Install berikutnya menghormati lock;
`pkg update <url>` menyelesaikan ulang ke versi tertinggi yang
cocok. `pkg install <url>` memasang dari `[dependensi]`
`dzeck.toml`. `pkg remove alice/hitung` menghapus dependensi,
vendor, modul, dan entri lock.

Versi deprecated (`pkg deprecate alice/hitung 1.0.0 <url>
alasan`) dilewati resolver kecuali sudah terkunci di lock.

Keandalan koneksi `pkg`: publish, install, search, view, dan
deprecate dicoba ulang otomatis sampai 4 kali (jeda backoff
250/500/1000 ms, jeda dasar bisa diganti env
`DZECK_PKG_RETRY_JEDA_MS`) bila koneksi gagal, respons tidak
terbaca, atau registry menjawab 5xx. Jawaban 4xx tidak
dicoba ulang. Login tidak dicoba ulang karena token hanya
ditampilkan sekali. Socket client juga diberi batas tunggu
30 detik per operasi, jadi server yang menerima koneksi
lalu diam membuat `pkg` gagal lalu retry, bukan menggantung
selamanya. Batas jujur retry publish: bila percobaan pertama
sebenarnya sampai server tetapi responsnya hilang, percobaan
berikutnya bisa ditolak 409 semver walaupun paket sudah
terbit; periksa dengan `pkg view` sebelum menaikkan versi.

## Dokumentasi lokal

```sh
doc ./hitung dokumentasi.html
doc src/lib.dzeck
```

## Batas jujur

- Auth: akun lokal nama+token dan login GitHub OAuth device
  flow (`pkg login-github`, lihat
  [OAUTH_GITHUB.md](OAUTH_GITHUB.md); login nyata ke registry
  publik terverifikasi 2026-12-22). Belum verifikasi email,
  reset token, atau rate-limit. Siapa pun bisa mendaftarkan
  nama lokal yang belum dipakai.
- Persistensi basis data registry publik di HostKB saat
  redeploy/restart belum terbukti (lihat "Registry publik").
  Endpoint admin backup/restore sudah ada dan terbukti lokal,
  tetapi backup berkala ke registry publik belum terpasang
  dan volume persisten HostKB belum terkonfirmasi; jangan
  anggap data publik aman sebelum keduanya beres. Token
  admin adalah kredensial penuh atas isi registry: siapa pun
  yang memegangnya bisa menimpa seluruh basis data lewat
  restore, jadi hanya pasang lewat env platform dan hanya
  pakai lewat https.
- Paket lama tanpa namespace masih bisa diterbitkan tanpa token
  (kompatibilitas v1) dan tidak dimiliki siapa pun.
- Nama modul adalah nama paket saja: dua pemilik dengan nama
  paket sama tidak bisa dipasang bersamaan.
- Berkas paket hanya teks datar (`dzeck.toml`, `README.md`,
  `src/*.dzeck`), body publish ≤ 8 MiB.
- SHA256 murni DZECK aritmetika per bit: benar, tidak cepat
  untuk payload megabita.
- Registry menerima banyak koneksi sekaligus dengan
  keep-alive, tetapi eksekusi handler terserialisasi satu
  mutex demi keamanan SQLite; throughput handler tetap satu
  per satu (termasuk verifikasi GitHub saat login).
  Unduhan dihitung per GET payload (termasuk install ulang).

Tes ujung-ke-ujung: `sh scripts/ekosistem-test.sh` (23/23).
Tes keandalan (backup/restore admin, keep-alive/
multi-koneksi, retry pkg lawan server flaky):
`sh scripts/keandalan-registry-test.sh` (25/25).
