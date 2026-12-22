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

## Pasang DZECK

```sh
sh install.sh
export PATH="$HOME/.local/dzeck/bin:$PATH"
dzeckc contoh.dzeck -o contoh && ./contoh
```

`install.sh` memasang rantai bootstrap + `stdlib/` + tools
(`pkg`, `doc`, `fmt` dibangun dari sumber `.dzeck`) ke
`~/.local/dzeck` (ganti dengan `DZECK_HOME=/path/lain`).
Binary bootstrap Linux x86-64 glibc; hash diverifikasi dari
`bootstrap/SHA256SUMS`.

## Jalankan registry sendiri (lokal)

```sh
# bangun examples/registry.dzeck dengan rantai DZECK, lalu:
./registry 18090
```

Buka `http://127.0.0.1:18090/` untuk halaman paket terbaru +
trending + pencarian. Basis data SQLite di `registry.db`
(atau `$DZECK_REGISTRY_DB`).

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
- Paket lama tanpa namespace masih bisa diterbitkan tanpa token
  (kompatibilitas v1) dan tidak dimiliki siapa pun.
- Nama modul adalah nama paket saja: dua pemilik dengan nama
  paket sama tidak bisa dipasang bersamaan.
- Berkas paket hanya teks datar (`dzeck.toml`, `README.md`,
  `src/*.dzeck`), body publish ≤ 8 MiB.
- SHA256 murni DZECK aritmetika per bit: benar, tidak cepat
  untuk payload megabita.
- Registry melayani request berurutan satu per satu; unduhan
  dihitung per GET payload (termasuk install ulang).

Tes ujung-ke-ujung: `sh scripts/ekosistem-test.sh` (23/23).
