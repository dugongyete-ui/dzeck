# DZECK di Termux (Android aarch64)

Paket `dzeck_2.2.3_aarch64.deb` berisi binary **ELF AArch64
statis nyata** hasil target DZECK (`tools/target.dzeck`
mode `arm64-exe`) dari sumber `.dzeck` di
`examples/termux/`. Binary-nya memakai syscall Linux
langsung (tanpa libc), jadi tidak ada dependensi paket
lain. Ini **bukan** paket amd64 dan tidak butuh
sudo/root.

> Batas jujur: compiler penuh DZECK untuk ARM64 **belum
> ada** (rantai compiler+assembler+linker DZECK masih
> x86-64). Paket ini berisi program subset ARM64 yang
> sudah menjadi binary — halo, website sederhana, game
> ular TUI, dan interpreter subset DZECK — bukan alat
> untuk mengompilasi program DZECK penuh di HP. Selain
> struktur ELF aarch64 + simulasi instruksi/syscall di
> mesin x86-64 (`scripts/termux-test.sh`), paket ini
> sudah terbukti di perangkat Termux asli pengguna
> (lihat "Bukti perangkat asli" di bawah); bukti itu
> mencakup pemasangan paket, `dzeck-halo`, dan
> `dzeck-ular`; `dzeck-website` 2.2.2 mati di perangkat
> dengan `Unknown signal 31` (SIGSYS seccomp Android
> memblokir syscall `accept` warisan) — diperbaiki di
> 2.2.3 dengan `accept4`, menunggu uji ulang perangkat.

## Bukti perangkat asli

Pada 2026-12-22, di perangkat Termux (Android aarch64)
asli milik pengguna, `pkg install dzeck` versi 2.2.0
berhasil terpasang dan `dzeck-halo` berjalan dengan
keluaran `fib(20) = 6765`. Ini bukti nyata jalur
pemasangan paket aarch64 + eksekusi binary ARM64 hasil
target DZECK di perangkat, bukan hanya simulasi.
Pada 2026-12-23 `dzeck-ular` terbukti jalan di perangkat
yang sama, sedangkan `dzeck-website` 2.2.2 mati sesudah
mencetak alamatnya dengan `Unknown signal 31`: seccomp
aplikasi Android memblokir syscall `accept` (202) yang
tidak dipakai Bionic. Paket 2.2.3 memakai `accept4`
(242, SOCK_CLOEXEC) di `terima()`; simulator tes kini
menolak 202 meniru seccomp agar regresi tertangkap.
Uji ulang `dzeck-website` 2.2.3 di perangkat masih
menunggu pengguna (`pkg update && pkg upgrade`, lalu
`dzeck-website` + buka `http://localhost:8080`).

## Pasang seperti python: `pkg install dzeck`

DZECK belum masuk repo resmi Termux, jadi tambahkan repo
apt DZECK sendiri **sekali**, sesudah itu persis seperti
`pkg install python`:

```bash
echo 'deb [trusted=yes] https://dugongyete-ui.github.io/dzeck/apt/termux stable main' > $PREFIX/etc/apt/sources.list.d/dzeck.list
pkg update && pkg install dzeck
```

Update berikutnya cukup `pkg update && pkg upgrade`, copot
dengan `pkg uninstall dzeck`, dan hapus sumbernya dengan
`rm $PREFIX/etc/apt/sources.list.d/dzeck.list`.

> Keamanan jujur: repo apt ini **belum ditandatangani GPG**
> (tidak ada `InRelease`/`Release.gpg`), karena itu baris
> sumbernya memakai `[trusted=yes]` — apt melewati
> verifikasi tanda tangan. Hash SHA256 paket tetap diperiksa
> apt, tetapi keaslian repo hanya dijaga HTTPS GitHub Pages.
> Tambahkan sumber ini hanya bila kamu percaya pada repo
> GitHub `dugongyete-ui/dzeck`. Pengajuan ke repo resmi
> termux-packages (agar `pkg install dzeck` tanpa sumber
> tambahan) disiapkan di `packaging/termux/packages/dzeck/`;
> sampai maintainer Termux merge, repo sendiri inilah
> jalurnya.

Alternatif tanpa menambah sumber: unduh
`dzeck_2.2.3_aarch64.deb`, lalu di Termux:

```bash
pkg install ./dzeck_2.2.3_aarch64.deb
```

Keduanya memasang ke prefix Termux
(`/data/data/com.termux/files/usr`) sebagai pengguna
biasa, tanpa sudo/root. Jangan pakai paket `*_amd64.deb`
(itu untuk Linux x86-64) dan jangan pakai `sudo`/`dpkg`
sistem Android.

## Pakai

```bash
dzeck-halo
```

```text
Halo dari DZECK di Termux aarch64!
fib(20) = 6765
argumen: 0
Coba juga: dzeck-website, dzeck-ular, dzeck-jalankan
```

Website sederhana:

```bash
dzeck-website
# DZECK website di http://localhost:8080
```

Lalu buka **http://localhost:8080** di browser HP
(rute `/`, `/tentang`, `/api/halo`). Port lain:
`dzeck-website 3000` lalu buka `http://localhost:3000`.
Berhenti dengan `Ctrl+C`. Ini server HTTP subset:
satu permintaan per koneksi, tanpa TLS/keep-alive/
berkas statis — bukan server produksi.

Game ular:

```bash
dzeck-ular
```

Bergerak dengan **WASD** atau tombol panah, keluar
dengan **q**. Terminal dibuat mentah (termios) selama
main dan dipulihkan saat keluar. Tanpa TTY:
`dzeck-ular --demo` menjalankan demo deterministik.

Interpreter subset DZECK:

```bash
dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh.dzeck
dzeck-termux contoh
```

```text
Halo dari interpreter DZECK!
fib(10) = 55
jumlah 1..=10 = 55
pangkat dua pertama >= 100: 128
semua benar
```

Tulis program subsetmu sendiri lalu jalankan:

```bash
cat > halo2.dzeck <<'EOF'
fn main() {
    for i in 1..=3 {
        print("hitung ");
        println(i);
    }
}
EOF
dzeck-jalankan halo2.dzeck
```

Subset interpreter: `fn` tingkat atas (maks 4 parameter
termasuk `self`, rekursi), `let`/`const`, penugasan
`=`/`+=`/`-=`/`*=` termasuk field struct dan indeks Vec,
`print`/`println` nilai apa pun di bawah, `if`/`else-if`/
`else`, `while`, `loop`, `for nama in a..b`/`a..=b`/Vec/
String, `break`, `continue`, `return`,
aritmetika/perbandingan/`&&`/`||`, komentar. Nilai yang
didukung: i64/bool, **String** (variabel/parameter/
kembalian, gabung `+`, `==` isi, `len`/`contains`/
`push_str`/`clone`, `to_string`), **Vec** i64/String/
struct (literal `[..]`, `Vec::new()`, `push`/`pop`/`get`/
`set`/`remove`/`insert`/`contains`/`len`/`clone`, indeks
`v[i]`), **struct** sederhana (literal `Nama { field:
nilai }`, akses/tulis field, `impl` metode `&self`/
`&mut self` dan fungsi terkait `Nama::baru()`), **enum**
sederhana (varian tanpa/dengan 1-2 payload,
`Nama::Varian(nilai)`, `match` ekspresi/pernyataan dengan
binding, `Some`/`None` + `unwrap`/`unwrap_or`/`is_some`/
`is_none`), **modul inline satu berkas** (`mod nama { pub
fn/struct/enum/impl }`, panggil `nama::fungsi()`,
`use nama::fungsi;`), **Map** subset (`Map::new()`,
`insert`/`get`/`contains_key`/`remove`/`len`/`is_empty`/
`keys`/`values`/`clear`/`clone`, indeks `m[k]` baca/tulis;
kunci String/i64/bool, maks 64 pasangan, urutan sisip),
**closure** subset (`|x| expr`, `|x: T| -> R { blok }`,
`move |x| ...`, maks 4 parameter, tangkapan snapshot yang
persisten antar-panggilan closure yang sama, sebagai
nilai/argumen/kembalian/isi Vec-Map-field, nama `fn`
sebagai nilai, `Vec.map`/`filter`), **float** subset
(literal `3.14`/`1.5e2`/`2.5f64`, `+ - * / %`, banding,
negasi, `to_string`, `parse_f64`/`sqrt_f64`/`pow_f64`/
`abs_f64`/`floor_f64`/`ceil_f64`; fixed-point 6 digit
desimal, bukan IEEE f64, campuran i64/float dipromosikan
ke float), dan **generik** subset erasure
(`fn`/`struct`/`enum`/`impl <T, U: Bound>`, `where`,
turbofish `nama::<T>(...)`, type alias dilewati; tanpa cek
tipe/bound dan tanpa monomorfisasi; deklarasi `trait` +
`impl Trait for Tipe` jalan lewat erasure ini). Contoh
lengkap: `dzeck-jalankan
$PREFIX/share/dzeck/examples/termux/contoh2.dzeck`
(String/Vec/struct/enum/modul) dan `dzeck-jalankan
$PREFIX/share/dzeck/examples/termux/contoh3.dzeck`
(closure/float/Map/generik).
Belum: modul berkas terpisah (`mod nama;`), trait sebagai
nilai/dispatch dinamis, pola struct/tuple bersarang,
async sungguhan (`async fn` jalan sinkron, `await`
identitas), float IEEE (NaN/inf), closure rekursif lewat
variabel yang bukan `let` langsung. Heap nilai tanpa GC,
String/Vec tumbuh maks kapasitas awal +64, sumber maks
131072 byte.

Bantuan:

```bash
dzeck-termux bantuan
dzeck-termux versi
```

Sumber semua program ada di
`$PREFIX/share/dzeck/examples/termux/` (`halo.dzeck`,
`website.dzeck`, `ular.dzeck`, `interpreter.dzeck`,
`contoh.dzeck`, `contoh2.dzeck`, `contoh3.dzeck`),
dokumen ini di
`$PREFIX/share/doc/dzeck/TERMUX.md`.

## Copot

```bash
pkg uninstall dzeck
```

## Membangun ulang .deb dari sumber

Di mesin x86-64 dengan repo DZECK (rantai lokal dari
bibit bootstrap):

```bash
sh packaging/termux/build-aarch64-deb.sh
# -> dist/dzeck_2.2.3_aarch64.deb
sh scripts/termux-test.sh
```

Skrip bangun mengompilasi `tools/target.dzeck` dengan
rantai DZECK, menghasilkan empat binary ARM64 dari
`examples/termux/*.dzeck`, memverifikasi ELF aarch64
tiap binary, lalu mengemas `.deb` prefix Termux.

## Membangun ulang repo apt Termux

Repo apt yang disajikan GitHub Pages ada di
`docs/apt/termux/` (`dists/stable/Release`,
`dists/stable/main/binary-aarch64/Packages` + `.gz`,
`pool/main/d/dzeck/dzeck_2.2.3_aarch64.deb`). Sesudah
.deb baru dibangun, perbarui indeksnya dengan:

```bash
sh packaging/termux/build-apt-repo.sh
```

Skrip itu menyalin .deb aarch64 terbaru dari `dist/` ke
`pool/`, menulis ulang `Packages` (control + Filename,
Size, MD5sum/SHA1/SHA256) dan `Release` (hash+ukuran
tiap berkas indeks). Commit+push hasilnya ke `main`;
GitHub Pages menyajikannya, lalu pengguna cukup
`pkg update && pkg upgrade`. Catatan: .deb di `pool/`
adalah berkas binary — push-nya butuh jalur unggah binary
(browser), bukan konektor teks.
