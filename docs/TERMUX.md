# DZECK di Termux (Android aarch64)

Paket `dzeck_2.2.0_aarch64.deb` berisi binary **ELF AArch64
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
> untuk mengompilasi program DZECK penuh di HP. Binary
> belum dijalankan di perangkat Termux asli oleh
> pengembang; buktinya struktur ELF aarch64 + simulasi
> instruksi/syscall di mesin x86-64
> (`scripts/termux-test.sh`). Laporkan hasilmu bila
> mencobanya di perangkat asli.

## Pasang (tanpa sudo/root)

Unduh `dzeck_2.2.0_aarch64.deb`, lalu di Termux:

```bash
pkg install ./dzeck_2.2.0_aarch64.deb
```

`pkg install ./berkas.deb` memasang ke prefix Termux
(`/data/data/com.termux/files/usr`) sebagai pengguna
biasa. Jangan pakai paket `*_amd64.deb` (itu untuk
Linux x86-64) dan jangan pakai `sudo`/`dpkg` sistem
Android.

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
i64, rekursi), `let`/`const`, penugasan `=`/`+=`/`-=`/`*=`,
`print`/`println` (ekspresi i64 atau literal String),
`if`/`else-if`/`else`, `while`, `loop`,
`for nama in a..b`/`a..=b`, `break`, `continue`,
`return`, aritmetika/perbandingan/`&&`/`||`, komentar.
Belum: String sebagai nilai, Vec/struct/enum/modul/
closure/float/metode/indeks array. Sumber maks
131072 byte.

Bantuan:

```bash
dzeck-termux bantuan
dzeck-termux versi
```

Sumber semua program ada di
`$PREFIX/share/dzeck/examples/termux/` (`halo.dzeck`,
`website.dzeck`, `ular.dzeck`, `interpreter.dzeck`,
`contoh.dzeck`), dokumen ini di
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
# -> dist/dzeck_2.2.0_aarch64.deb
sh scripts/termux-test.sh
```

Skrip bangun mengompilasi `tools/target.dzeck` dengan
rantai DZECK, menghasilkan empat binary ARM64 dari
`examples/termux/*.dzeck`, memverifikasi ELF aarch64
tiap binary, lalu mengemas `.deb` prefix Termux.
