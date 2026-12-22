#!/bin/sh
# Tes tools produksi DZECK: formatter penuh tools/fmt.dzeck
# (indentasi + spasi operator/koma, idempoten, --check/-i),
# kerangka pengujian stdlib/uji.dzeck + runner
# tools/uji.dzeck, benchmark stdlib/bench.dzeck, dan saran
# perbaikan nama mirip (did-you-mean) pada pesan error
# compiler selfhost/dzeckc.dzeck.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, generasi-1 mengompilasi program
# tes dan compiler generasi-2; assembly dan binary gen1/gen2
# wajib identik byte-per-byte.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
unset DZECK_UJI_DIAM DZECK_UJI_SARING
export DZECK_BENCH_MS=5

LULUS=0
TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then
        LULUS=$((LULUS + 1))
        echo "LULUS: $1"
    else
        echo "GAGAL: $1"
    fi
}
ada() {
    grep -qxF -- "$2" "$1"
}
mengandung() {
    grep -qF -- "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

# --- 1. Compiler generasi-1 dari bibit bootstrap ---------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1 dari sumber" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- 2. Formatter: bangun + sampel berantakan ------------------------
if rantai tools/fmt.dzeck "$TMP/run/fmt" >"$TMP/fmt.build.log" 2>&1; then
    catat "fmt: tools/fmt.dzeck terbangun rantai DZECK" 0
else
    catat "fmt: tools/fmt.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/fmt.build.log"
fi
FMT="$TMP/run/fmt"

cat >"$TMP/jelek.dzeck" <<'EOF_JELEK'
//komentar tanpa spasi
use stdlib::matematika;
struct Titik{x:i64,nama_lengkap:String}
enum Bentuk{Lingkaran(i64),Kotak(i64,i64)}
fn hitung<T>(nilai:T,batas:i64)->i64{return batas*2+1;}
fn main(){
let mut total:i64=0;
let daftar:Vec<Map<String,Vec<i64> > > =Vec::new();
let p:Titik=Titik{x:1+2,nama_lengkap:"titik { } // bukan komentar"};
for i in 0..10{total+=i;}
let mentah:String=r#"isi "mentah" { }"#;
let c:char='{';
if total>=10&&!false{println(total);}else{println(0);}
let f:fn(i64)->i64=|x:i64|x+1;
println(f(total));
println(matematika::faktorial(5));
let hasil:i64=match Bentuk::Kotak(2,3){Bentuk::Lingkaran(r)=>r,Bentuk::Kotak(a,b)=>a*b};
println(hasil+p.x);
let negatif:i64=-5;
println(negatif);
}
EOF_JELEK

"$FMT" "$TMP/jelek.dzeck" >"$TMP/rapi.dzeck" 2>"$TMP/fmt.err"
catat "fmt: sampel berantakan terformat exit 0" $?
ada "$TMP/rapi.dzeck" '// komentar tanpa spasi'
catat "fmt: spasi sesudah // ditambah" $?
ada "$TMP/rapi.dzeck" 'struct Titik { x: i64, nama_lengkap: String }'
catat "fmt: spasi koma dan titik dua struct" $?
ada "$TMP/rapi.dzeck" 'fn hitung<T>(nilai: T, batas: i64) -> i64 { return batas * 2 + 1; }'
catat "fmt: generik rapat, panah dan operator berjarak" $?
ada "$TMP/rapi.dzeck" '    let daftar: Vec<Map<String, Vec<i64>>> = Vec::new();'
catat "fmt: indentasi 4 spasi + generik bersarang rapat" $?
ada "$TMP/rapi.dzeck" '    for i in 0..10 { total += i; }'
catat "fmt: rentang rapat, += berjarak" $?
ada "$TMP/rapi.dzeck" '    let mentah: String = r#"isi "mentah" { }"#;'
catat "fmt: string mentah tidak diubah" $?
ada "$TMP/rapi.dzeck" '    if total >= 10 && !false { println(total); } else { println(0); }'
catat "fmt: perbandingan/logika berjarak, uner rapat" $?
ada "$TMP/rapi.dzeck" '    let f: fn(i64) -> i64 = |x: i64| x + 1;'
catat "fmt: tipe fn dan closure" $?
ada "$TMP/rapi.dzeck" '    let hasil: i64 = match Bentuk::Kotak(2, 3) { Bentuk::Lingkaran(r) => r, Bentuk::Kotak(a, b) => a * b };'
catat "fmt: match dan => berjarak, :: rapat" $?

"$FMT" "$TMP/rapi.dzeck" >"$TMP/rapi2.dzeck" 2>/dev/null
cmp -s "$TMP/rapi.dzeck" "$TMP/rapi2.dzeck"
catat "fmt: idempoten pada sampel" $?

# Hasil format adalah program yang sama: kompilasi + jalankan.
if rantai "$TMP/rapi.dzeck" "$TMP/run/rapi-prog" \
        >"$TMP/rapi.build.log" 2>&1 \
    && "$TMP/run/rapi-prog" >"$TMP/rapi.out" 2>&1; then
    ada "$TMP/rapi.out" '45' && ada "$TMP/rapi.out" '120' \
        && ada "$TMP/rapi.out" '-5'
    catat "fmt: hasil format terkompilasi dan keluaran benar" $?
else
    catat "fmt: hasil format terkompilasi dan keluaran benar" 1
    tail -n 5 "$TMP/rapi.build.log"
fi

# --check: berantakan gagal, rapi lulus.
"$FMT" --check "$TMP/jelek.dzeck" >"$TMP/check1.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/check1.out" 'belum rapi:'
catat "fmt: --check menolak berkas belum rapi (exit 1)" $?
"$FMT" --check "$TMP/rapi.dzeck" >"$TMP/check2.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/check2.out" 'sudah rapi:'
catat "fmt: --check menerima berkas rapi (exit 0)" $?

# -i merapikan di tempat; bentuk lama masukan keluaran tetap jalan.
cp "$TMP/jelek.dzeck" "$TMP/tempat.dzeck"
"$FMT" -i "$TMP/tempat.dzeck" >"$TMP/tempat.out" 2>&1 \
    && cmp -s "$TMP/tempat.dzeck" "$TMP/rapi.dzeck"
catat "fmt: -i merapikan di tempat sama dengan stdout" $?
"$FMT" "$TMP/jelek.dzeck" "$TMP/keluaran.dzeck" >"$TMP/keluaran.out" 2>&1 \
    && cmp -s "$TMP/keluaran.dzeck" "$TMP/rapi.dzeck" \
    && mengandung "$TMP/keluaran.out" 'OK: hasil format ditulis ke'
catat "fmt: bentuk lama fmt masukan keluaran" $?

# Berkas produksi baru wajib sudah rapi (dogfood), dan format
# ulang contoh resmi idempoten + tetap terkompilasi.
"$FMT" --check stdlib/uji.dzeck stdlib/bench.dzeck \
    tools/fmt.dzeck tools/uji.dzeck examples/pengujian.dzeck \
    >"$TMP/dogfood.out" 2>&1
catat "fmt: berkas tools produksi sudah rapi (--check)" $?
"$FMT" examples/hello.dzeck >"$TMP/hello-rapi.dzeck" 2>/dev/null \
    && "$FMT" "$TMP/hello-rapi.dzeck" >"$TMP/hello-rapi2.dzeck" 2>/dev/null \
    && cmp -s "$TMP/hello-rapi.dzeck" "$TMP/hello-rapi2.dzeck"
catat "fmt: examples/hello.dzeck idempoten" $?
"$FMT" --help >"$TMP/fmt-help.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/fmt-help.out" 'fmt --check'
catat "fmt: --help exit 0 berbahasa Indonesia" $?
"$FMT" "$TMP/tidak-ada.dzeck" >"$TMP/fmt-err.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/fmt-err.out" 'tidak dapat membaca berkas'
catat "fmt: berkas hilang error Indonesia exit 1" $?

# --- 3. stdlib::uji + stdlib::bench probe ---------------------------
cat >"$TMP/probe.dzeck" <<'EOF_PROBE'
use stdlib::bench;
use stdlib::uji;

fn kuadrat(i: i64) -> i64 { return i * i; }

fn main() {
    let mut t: uji::Penguji = uji::buat("probe");
    t.kelompok("dasar");
    t.sama_bulat(2 + 3, 5, "tambah");
    t.tidak_sama_bulat(2 + 3, 6, "tambah bukan enam");
    t.sama_teks("DZECK", "DZECK", "nama sama");
    t.tidak_sama_teks("DZECK", "lain", "nama beda");
    t.sama_bool(true, true, "bool sama");
    t.dekat_angka(1.5, 1.51, 0.1, "angka dekat");
    t.berisi_teks("bahasa DZECK", "DZECK", "berisi");
    t.mulai_dengan("DZECK bahasa", "DZECK", "mulai");
    t.berakhir_dengan("berkas.dzeck", ".dzeck", "berakhir");
    t.benar(10 > 1, "benar");
    t.salah(10 < 1, "salah");
    // Kegagalan yang disengaja dihitung, bukan menghentikan.
    let mut u: uji::Penguji = uji::buat("sengaja");
    u.sama_bulat(1, 2, "satu bukan dua");
    u.benar(true, "yang ini lulus");
    t.sama_bulat(u.lulus, 1, "hitung lulus sengaja");
    t.sama_bulat(u.gagal, 1, "hitung gagal sengaja");
    t.sama_bulat(u.kode_keluar(), 1, "kode keluar gagal");
    t.berisi_teks(u.ringkasan(), "1 lulus, 1 gagal dari 2",
        "ringkasan sengaja");
    t.sama_panjang(u.pesan_gagal.len(), 1, "pesan gagal tersimpan");
    uji::pastikan(true, "pastikan benar");
    uji::pastikan_sama_bulat(7, 7, "pastikan bulat");
    uji::pastikan_sama_teks("a", "a", "pastikan teks");
    println(t.ringkasan());

    println(bench::format_durasi(950));
    println(bench::format_durasi(12345));
    println(bench::format_durasi(50331000));
    println(bench::format_durasi(2500000000));
    let h: bench::Hasil = bench::ukur_sebanyak("kuadrat", 100,
        kuadrat);
    t.sama_bulat(h.iterasi, 100, "bench iterasi persis");
    t.sama_bulat(h.ceksum, 328350, "bench ceksum kuadrat");
    t.benar(h.total_ns >= 0, "bench total ns");
    t.berisi_teks(h.teks(), "kuadrat: 100 iterasi",
        "bench teks hasil");
    let auto: bench::Hasil = bench::ukur("kuadrat-auto", kuadrat);
    t.benar(auto.iterasi > 0, "bench otomatis iterasi");
    t.benar(auto.ns_per_iterasi >= 0, "bench ns per iterasi");
    let mut rangkaian: bench::Rangkaian = bench::rangkaian_baru();
    rangkaian.tambah(h);
    rangkaian.tambah(auto);
    t.berisi_teks(rangkaian.tercepat(), "kuadrat",
        "bench tercepat");
    let lama: bench::Hasil = bench::ukur_sebanyak("lama", 10,
        kuadrat);
    t.berisi_teks(bench::banding(&lama, &lama), "sama cepat",
        "bench banding sama");
    t.selesai_atau_keluar();
}
EOF_PROBE

if rantai "$TMP/probe.dzeck" "$TMP/run/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "uji/bench: probe terbangun rantai DZECK" 0
else
    catat "uji/bench: probe terbangun rantai DZECK" 1
    tail -n 5 "$TMP/probe.build.log"
fi
"$TMP/run/probe" >"$TMP/probe.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/probe.out" 'LULUS: [probe/dasar] tambah' \
    && ada "$TMP/probe.out" 'GAGAL: [sengaja] satu bukan dua (diharapkan 2, didapat 1)' \
    && mengandung "$TMP/probe.out" 'lulus, 0 gagal dari' \
    && ada "$TMP/probe.out" '950 ns' \
    && ada "$TMP/probe.out" '12.345 us' \
    && ada "$TMP/probe.out" '50.331 ms' \
    && ada "$TMP/probe.out" '2.500 detik'
catat "uji/bench: probe lulus, format durasi persis" $?

DZECK_UJI_SARING=tambah "$TMP/run/probe" >"$TMP/probe-saring.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/probe-saring.out" 'LULUS: [probe/dasar] tambah' \
    && mengandung "$TMP/probe-saring.out" 'dilewati saringan'
catat "uji: DZECK_UJI_SARING menyaring pengujian" $?
DZECK_UJI_DIAM=1 "$TMP/run/probe" >"$TMP/probe-diam.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ! mengandung "$TMP/probe-diam.out" 'LULUS: [probe/dasar] tambah' \
    && mengandung "$TMP/probe-diam.out" 'GAGAL: [sengaja]'
catat "uji: DZECK_UJI_DIAM menyembunyikan LULUS saja" $?

cat >"$TMP/panik.dzeck" <<'EOF_PANIK'
use stdlib::uji;
fn main() {
    uji::pastikan_sama_bulat(1, 2, "satu harus dua");
}
EOF_PANIK
rantai "$TMP/panik.dzeck" "$TMP/run/panik" >"$TMP/panik.build.log" 2>&1
"$TMP/run/panik" >"$TMP/panik.out" 2>&1
kode=$?
[ "$kode" -eq 101 ] \
    && mengandung "$TMP/panik.out" 'uji gagal: satu harus dua'
catat "uji: pastikan gagal panic Indonesia exit 101" $?

# --- 4. Runner tools/uji.dzeck ---------------------------------------
if rantai tools/uji.dzeck "$TMP/run/uji" >"$TMP/uji.build.log" 2>&1; then
    catat "runner: tools/uji.dzeck terbangun rantai DZECK" 0
else
    catat "runner: tools/uji.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/uji.build.log"
fi
UJI="$TMP/run/uji"
export DZECKC_DZECK="$GEN1/dzeckc-dzeck"
export ASM_DZECK="$GEN1/asm-dzeck"
export LINK_DZECK="$GEN1/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"

mkdir -p "$TMP/kasus"
cat >"$TMP/kasus/matematika_uji.dzeck" <<'EOF_LULUS'
use stdlib::matematika;
use stdlib::uji;
fn main() {
    let mut t: uji::Penguji = uji::buat("matematika");
    t.sama_bulat(matematika::faktorial(5), 120, "faktorial lima");
    t.sama_bulat(matematika::fib(10), 55, "fib sepuluh");
    t.selesai_atau_keluar();
}
EOF_LULUS
cat >"$TMP/kasus/teks_uji.dzeck" <<'EOF_GAGAL'
use stdlib::uji;
fn main() {
    let mut t: uji::Penguji = uji::buat("teks");
    t.sama_teks("DZECK", "bukan", "nama bahasa");
    t.selesai_atau_keluar();
}
EOF_GAGAL
cat >"$TMP/kasus/bukan.dzeck" <<'EOF_BUKAN'
fn main() { println("bukan berkas uji"); }
EOF_BUKAN

"$UJI" "$TMP/kasus/matematika_uji.dzeck" >"$TMP/runner1.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/runner1.out" 'LULUS: [matematika] faktorial lima' \
    && mengandung "$TMP/runner1.out" 'Hasil: 1 dari 1 berkas uji lulus.'
catat "runner: berkas lulus exit 0 + ringkasan" $?

"$UJI" "$TMP/kasus/matematika_uji.dzeck" "$TMP/kasus/teks_uji.dzeck" \
    >"$TMP/runner2.out" 2>&1
kode=$?
[ "$kode" -eq 1 ] \
    && mengandung "$TMP/runner2.out" 'GAGAL: [teks] nama bahasa' \
    && mengandung "$TMP/runner2.out" 'Hasil: 1 dari 2 berkas uji lulus.'
catat "runner: berkas gagal exit 1, berkas lain tetap jalan" $?

"$UJI" "$TMP/kasus" >"$TMP/runner3.out" 2>&1
kode=$?
[ "$kode" -eq 1 ] \
    && mengandung "$TMP/runner3.out" 'Hasil: 1 dari 2 berkas uji lulus.' \
    && ! mengandung "$TMP/runner3.out" 'bukan berkas uji'
catat "runner: direktori menemukan *_uji.dzeck saja" $?

"$UJI" --saring fib "$TMP/kasus/matematika_uji.dzeck" \
    >"$TMP/runner4.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/runner4.out" 'LULUS: [matematika] fib sepuluh' \
    && ! ada "$TMP/runner4.out" 'LULUS: [matematika] faktorial lima'
catat "runner: --saring diteruskan ke program uji" $?

"$UJI" --diam "$TMP/kasus/matematika_uji.dzeck" \
    >"$TMP/runner5.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ! ada "$TMP/runner5.out" 'LULUS: [matematika] faktorial lima' \
    && mengandung "$TMP/runner5.out" 'Hasil: 1 dari 1 berkas uji lulus.'
catat "runner: --diam menyembunyikan baris LULUS" $?

cat >"$TMP/argumen_uji.dzeck" <<'EOF_ARG'
use stdlib::uji;
fn main() {
    let a: Vec<String> = args();
    let mut t: uji::Penguji = uji::buat("argumen");
    t.sama_panjang(a.len(), 3, "jumlah argumen");
    t.sama_teks(a[1].clone(), "halo dunia", "argumen pertama");
    t.selesai_atau_keluar();
}
EOF_ARG
"$UJI" "$TMP/argumen_uji.dzeck" -- "halo dunia" kedua \
    >"$TMP/runner6.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/runner6.out" 'LULUS: [argumen] argumen pertama'
catat "runner: argumen sesudah -- diteruskan utuh" $?

cat >"$TMP/lambat_uji.dzeck" <<'EOF_LAMBAT'
fn main() { sleep_ms(5000); println("selesai"); }
EOF_LAMBAT
"$UJI" --timeout 1 "$TMP/lambat_uji.dzeck" >"$TMP/runner7.out" 2>&1
kode=$?
[ "$kode" -eq 1 ] && mengandung "$TMP/runner7.out" '(timeout 1 detik'
catat "runner: --timeout menghentikan berkas lambat" $?

cat >"$TMP/rusak_uji.dzeck" <<'EOF_RUSAK'
fn main() { println(variabel_hilang); }
EOF_RUSAK
"$UJI" "$TMP/rusak_uji.dzeck" >"$TMP/runner8.out" 2>&1
kode=$?
[ "$kode" -eq 1 ] \
    && mengandung "$TMP/runner8.out" '(gagal kompilasi' \
    && mengandung "$TMP/runner8.out" 'error[E0201]'
catat "runner: gagal kompilasi dilaporkan per berkas" $?

"$UJI" --help >"$TMP/runner-help.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/runner-help.out" '--saring <teks>'
catat "runner: --help exit 0" $?
"$UJI" "$TMP/tidak-ada_uji.dzeck" >"$TMP/runner-err.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/runner-err.out" 'berkas tidak ditemukan'
catat "runner: berkas hilang error Indonesia exit 1" $?

# Contoh resmi pengujian + bench lewat runner.
"$UJI" examples/pengujian.dzeck >"$TMP/contoh.out" 2>&1
kode=$?
[ "$kode" -eq 0 ] \
    && ada "$TMP/contoh.out" "Hasil uji 'pengujian': 8 lulus, 0 gagal dari 8 pengujian." \
    && mengandung "$TMP/contoh.out" 'fib(15): 10000 iterasi' \
    && mengandung "$TMP/contoh.out" 'tercepat:'
catat "contoh: examples/pengujian.dzeck lulus lewat runner" $?

# --- 5. Saran nama mirip pada error compiler -------------------------
salah() {
    # salah <nama> <isi> <teks yang wajib ada>
    printf '%s\n' "$2" >"$TMP/salah-$1.dzeck"
    "$GEN1/dzeckc-dzeck" "$TMP/salah-$1.dzeck" "$TMP/salah-$1.s" \
        >"$TMP/salah-$1.out" 2>&1
    kode=$?
    [ "$kode" -eq 1 ] && mengandung "$TMP/salah-$1.out" "$3"
    catat "saran: $1" $?
}

salah fungsi \
    'fn hitung_total(a: i64) -> i64 { return a; }
fn main() { println(hitung_totl(1)); }' \
    "fungsi 'hitung_totl' tidak terdefinisi; maksud Anda 'hitung_total'?"
salah builtin \
    'fn main() { pritnln(42); }' \
    "fungsi 'pritnln' tidak terdefinisi; maksud Anda 'println'?"
salah variabel \
    'fn main() { let jumlah_total: i64 = 42; println(jumlah_totl); }' \
    "variabel 'jumlah_totl' tidak terdefinisi; maksud Anda 'jumlah_total'?"
salah field \
    'struct Titik { nama_lengkap: String }
fn main() { let p: Titik = Titik { nama_lengkap: "x" }; println(p.nama_lengka); }' \
    "tidak memiliki field 'nama_lengka'; maksud Anda 'nama_lengkap'?"
salah metode \
    'fn main() { let s: String = "halo"; println(s.leng()); }' \
    "String tidak memiliki metode 'leng'; maksud Anda 'len'?"
salah varian \
    'enum Warna { Merah, Hijau }
fn main() { let w: Warna = Warna::Mera; println(1); }' \
    "enum 'Warna' tidak memiliki varian 'Mera'; maksud Anda 'Merah'?"
salah jalur \
    'use stdlib::matematika;
fn main() { println(matematika::faktoria(5)); }' \
    "fungsi 'matematika::faktoria' tidak terdefinisi; maksud Anda 'matematika::faktorial'?"
salah struct \
    'struct Pengguna { nama: String }
fn main() { let p: Pengguna = Penggun { nama: "x" }; println(p.nama); }' \
    "struct 'Penggun' tidak terdefinisi; maksud Anda 'Pengguna'?"

printf '%s\n' 'fn main() { println(nama_yang_sama_sekali_lain); }' \
    >"$TMP/salah-jauh.dzeck"
"$GEN1/dzeckc-dzeck" "$TMP/salah-jauh.dzeck" "$TMP/salah-jauh.s" \
    >"$TMP/salah-jauh.out" 2>&1
kode=$?
[ "$kode" -eq 1 ] && ! mengandung "$TMP/salah-jauh.out" 'maksud Anda'
catat "saran: nama jauh tidak diberi saran menyesatkan" $?

# Program sah tetap terkompilasi persis seperti sebelumnya.
"$GEN1/dzeckc-dzeck" examples/hello.dzeck "$TMP/hello.s" \
    >"$TMP/hello.log" 2>&1
catat "saran: program sah tetap terkompilasi" $?

# --- 6. Generasi kedua identik (bibit dapat dibangun ulang) ----------
GEN2="$TMP/gen2"
mkdir -p "$GEN2"
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN2/dzeckc-dzeck" >"$TMP/gen2.log" 2>&1
catat "gen2: compiler generasi-1 membangun generasi-2" $?
"$GEN1/dzeckc-dzeck" selfhost/dzeckc.dzeck "$TMP/gen1.s" >/dev/null 2>&1
"$GEN2/dzeckc-dzeck" selfhost/dzeckc.dzeck "$TMP/gen2.s" >/dev/null 2>&1
cmp -s "$TMP/gen1.s" "$TMP/gen2.s"
catat "gen1=gen2: assembly compiler identik byte-per-byte" $?
cmp -s "$GEN1/dzeckc-dzeck" "$GEN2/dzeckc-dzeck"
catat "gen1=gen2: binary compiler identik byte-per-byte" $?

echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
