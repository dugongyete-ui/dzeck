#!/bin/sh
# Tes batch tools DZECK: linter tools/lint.dzeck (aturan
# tidak-terpakai/bayangan/nama + konfigurasi berkas/CLI/
# komentar izin), cakupan baris tools/cakupan.dzeck
# (instrumentasi pernyataan), profiler tools/profil.dzeck
# (pembungkus fn tingkat atas), dan cache inkremental
# scripts/rantai-dzeck.sh (hash sumber + modul transitif +
# binary rantai; build kedua dari cache, identik, lebih
# cepat; ubah modul/binary = build ulang).
#
# Compiler generasi-1 dibangun dari bibit bootstrap tanpa
# cache; ketiga alat dibangun generasi-1 tanpa cache.
# Bagian cache memakai DZECK_CACHE_DIR sementara.
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
unset DZECK_CACHE_DIR
export DZECK_TANPA_CACHE=1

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
mengandung() {
    grep -qF -- "$2" "$1"
}
tidak_mengandung() {
    ! grep -qF -- "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/sampel"

# --- 1. Compiler generasi-1 dari bibit bootstrap ---------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}
# Env rantai untuk alat yang mengompilasi program pengguna.
alat_env() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        "$@"
}

for alat in lint cakupan profil; do
    if rantai "tools/$alat.dzeck" "$TMP/run/$alat" \
            >"$TMP/$alat.build.log" 2>&1; then
        catat "$alat: tools/$alat.dzeck terbangun rantai DZECK" 0
    else
        catat "$alat: tools/$alat.dzeck terbangun rantai DZECK" 1
        tail -n 5 "$TMP/$alat.build.log"
    fi
done
LINT="$TMP/run/lint"
CAKUPAN="$TMP/run/cakupan"
PROFIL="$TMP/run/profil"

# --- 2. Lint: sampel kotor dan bersih --------------------------------
cat >"$TMP/sampel/kotor.dzeck" <<'EOF_KOTOR'
struct titik_buruk { x: i64 }
const batasMaks: i64 = 10;

fn HitungTotal(nilaiAwal: i64, pengali: i64) -> i64 {
    let hasilSementara: i64 = nilaiAwal * 2;
    let tidakDipakai: i64 = 99;
    let _cadangan: i64 = 1;
    if hasilSementara > 0 {
        let hasilSementara: i64 = hasilSementara + 1;
        println(hasilSementara);
    }
    for indeks in 0..3 {
        println("putaran");
    }
    // lint-izinkan: tidak-terpakai
    let dikecualikan: i64 = 5;
    return hasilSementara;
}

fn main() {
    println(HitungTotal(3, 4));
    println(batasMaks);
}
EOF_KOTOR
cat >"$TMP/sampel/bersih.dzeck" <<'EOF_BERSIH'
struct Titik { x: i64 }
const BATAS_MAKS: i64 = 10;

fn hitung_total(nilai_awal: i64, pengali: i64) -> i64 {
    let hasil: i64 = nilai_awal * pengali;
    if hasil > BATAS_MAKS {
        let lebih: i64 = hasil - BATAS_MAKS;
        println(lebih);
    }
    for indeks in 0..3 {
        println(indeks);
    }
    return hasil;
}

fn main() {
    let titik: Titik = Titik { x: hitung_total(3, 4) };
    println(titik.x);
}
EOF_BERSIH

"$LINT" "$TMP/sampel/kotor.dzeck" >"$TMP/kotor.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/kotor.out" '11 temuan (0 galat, 11 peringatan)'
catat "lint: kotor exit 0 dengan 11 peringatan bawaan" $?
mengandung "$TMP/kotor.out" "kotor.dzeck:1:8: peringatan [nama] struct 'titik_buruk' sebaiknya PascalCase" \
    && mengandung "$TMP/kotor.out" "[nama] const 'batasMaks' sebaiknya UPPER_SNAKE_CASE" \
    && mengandung "$TMP/kotor.out" "[nama] fungsi 'HitungTotal' sebaiknya snake_case" \
    && mengandung "$TMP/kotor.out" "[nama] parameter 'nilaiAwal' sebaiknya snake_case" \
    && mengandung "$TMP/kotor.out" "[nama] variabel 'tidakDipakai' sebaiknya snake_case"
catat "lint: aturan nama struct/const/fn/parameter/variabel" $?
mengandung "$TMP/kotor.out" "[tidak-terpakai] parameter 'pengali'" \
    && mengandung "$TMP/kotor.out" "[tidak-terpakai] variabel 'tidakDipakai'" \
    && mengandung "$TMP/kotor.out" "[tidak-terpakai] variabel for 'indeks'"
catat "lint: aturan tidak-terpakai parameter/let/for" $?
mengandung "$TMP/kotor.out" "kotor.dzeck:9:13: peringatan [bayangan] 'hasilSementara' menutupi deklarasi variabel di baris 5"
catat "lint: aturan bayangan menunjuk deklarasi asal" $?
tidak_mengandung "$TMP/kotor.out" '_cadangan' \
    && tidak_mengandung "$TMP/kotor.out" 'dikecualikan'
catat "lint: awalan _ dan // lint-izinkan dikecualikan" $?

"$LINT" "$TMP/sampel/bersih.dzeck" >"$TMP/bersih.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/bersih.out" 'OK: tidak ada temuan lint di 1 berkas'
catat "lint: sampel bersih tanpa temuan" $?

# Bayangan parameter terdeteksi; nama sama di blok saudara
# sesudah scope tertutup bukan bayangan.
cat >"$TMP/sampel/ruang.dzeck" <<'EOF_RUANG'
fn contoh(nilai: i64) -> i64 {
    let nilai: i64 = nilai + 1;
    if nilai > 0 {
        let sementara: i64 = nilai;
        println(sementara);
    }
    if nilai > 1 {
        let sementara: i64 = nilai * 2;
        println(sementara);
    }
    return nilai;
}

fn main() {
    println(contoh(1));
}
EOF_RUANG
"$LINT" "$TMP/sampel/ruang.dzeck" >"$TMP/ruang.out" 2>&1
mengandung "$TMP/ruang.out" "[bayangan] 'nilai' menutupi deklarasi parameter di baris 1" \
    && tidak_mengandung "$TMP/ruang.out" "'sementara' menutupi"
catat "lint: bayangan parameter ya, blok saudara tidak" $?

# --- 3. Lint: konfigurasi CLI dan berkas -----------------------------
"$LINT" --tolak tidak-terpakai "$TMP/sampel/kotor.dzeck" \
    >"$TMP/tolak.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/tolak.out" 'galat [tidak-terpakai]' \
    && mengandung "$TMP/tolak.out" '(3 galat, 8 peringatan)'
catat "lint: --tolak menjadikan galat exit 1" $?
"$LINT" --izinkan semua "$TMP/sampel/kotor.dzeck" \
    >"$TMP/izinkan.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/izinkan.out" 'OK: tidak ada temuan'
catat "lint: --izinkan semua mematikan semua aturan" $?
"$LINT" --allow naming --deny shadow "$TMP/sampel/kotor.dzeck" \
    >"$TMP/alias.out" 2>&1
[ $? -eq 1 ] && tidak_mengandung "$TMP/alias.out" '[nama]' \
    && mengandung "$TMP/alias.out" 'galat [bayangan]'
catat "lint: alias Inggris --allow/--deny" $?

cat >"$TMP/sampel/dzeck-lint.toml" <<'EOF_KONFIG'
# konfigurasi uji
tidak-terpakai = "tolak"
bayangan = "izinkan"
nama = "izinkan"
EOF_KONFIG
"$LINT" --config "$TMP/sampel/dzeck-lint.toml" \
    "$TMP/sampel/kotor.dzeck" >"$TMP/konfig.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/konfig.out" '3 temuan (3 galat, 0 peringatan)' \
    && tidak_mengandung "$TMP/konfig.out" '[nama]'
catat "lint: berkas konfigurasi --config diterapkan" $?
"$LINT" --config "$TMP/sampel/dzeck-lint.toml" \
    --peringatan tidak-terpakai "$TMP/sampel/kotor.dzeck" \
    >"$TMP/konfig2.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/konfig2.out" '(0 galat, 3 peringatan)'
catat "lint: CLI menimpa berkas konfigurasi" $?
# Konfigurasi otomatis ./dzeck-lint.toml dari cwd.
mkdir -p "$TMP/otomatis"
cp "$TMP/sampel/kotor.dzeck" "$TMP/otomatis/"
printf 'nama = "tolak"\n' >"$TMP/otomatis/dzeck-lint.toml"
(cd "$TMP/otomatis" && "$LINT" kotor.dzeck) >"$TMP/otomatis.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/otomatis.out" 'galat [nama]'
catat "lint: ./dzeck-lint.toml dibaca otomatis" $?

printf 'aturan-aneh = "tolak"\n' >"$TMP/sampel/konfig-jelek.toml"
"$LINT" --config "$TMP/sampel/konfig-jelek.toml" \
    "$TMP/sampel/bersih.dzeck" >"$TMP/konfig-jelek.out" 2>&1
[ $? -eq 2 ] && mengandung "$TMP/konfig-jelek.out" 'aturan/tingkat tidak dikenal'
catat "lint: konfigurasi tidak sah exit 2 Indonesia" $?
"$LINT" --tolak aturan-aneh "$TMP/sampel/bersih.dzeck" \
    >"$TMP/aturan-jelek.out" 2>&1
[ $? -eq 2 ] && mengandung "$TMP/aturan-jelek.out" 'aturan tidak dikenal'
catat "lint: aturan CLI tidak dikenal exit 2" $?
"$LINT" "$TMP/sampel/tidak-ada.dzeck" >"$TMP/hilang.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/hilang.out" 'berkas tidak ditemukan'
catat "lint: berkas hilang exit 1" $?
"$LINT" --help >"$TMP/lint-help.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/lint-help.out" 'tidak-terpakai (unused)'
catat "lint: --help exit 0" $?
"$LINT" tools/lint.dzeck tools/cakupan.dzeck tools/profil.dzeck \
    >"$TMP/dogfood.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/dogfood.out" 'OK: tidak ada temuan lint di 3 berkas'
catat "lint: ketiga alat batch ini bersih dari lint sendiri" $?

# --- 4. Cakupan baris --------------------------------------------------
cat >"$TMP/sampel/cakup.dzeck" <<'EOF_CAKUP'
fn nilai(n: i64) -> i64 {
    if n > 10 {
        println("besar");
        return 1;
    }
    println("kecil");
    return 0;
}

fn main() {
    let hasil: i64 = nilai(5);
    println(hasil);
    let mut total: i64 = 0;
    for i in 0..3 {
        total = total + i;
    }
    println(total);
}
EOF_CAKUP
alat_env "$CAKUPAN" "$TMP/sampel/cakup.dzeck" >"$TMP/cakup.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cakup.out" 'cakupan: 9 dari 11 baris pernyataan tercakup (81.8%)'
catat "cakupan: 9 dari 11 baris (81.8%)" $?
mengandung "$TMP/cakup.out" 'belum tercakup: baris 3: println("besar");' \
    && mengandung "$TMP/cakup.out" 'belum tercakup: baris 4: return 1;' \
    && tidak_mengandung "$TMP/cakup.out" 'belum tercakup: baris 6'
catat "cakupan: baris belum tercakup persis cabang mati" $?
mengandung "$TMP/cakup.out" 'kecil' \
    && tidak_mengandung "$TMP/cakup.out" '__DZECK_CAKUPAN__'
catat "cakupan: keluaran program utuh, penanda disaring" $?
alat_env "$CAKUPAN" "$TMP/sampel/cakup.dzeck" \
    --gagal-di-bawah 90 >"$TMP/cakup-ambang.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/cakup-ambang.out" 'di bawah ambang 90%'
catat "cakupan: --gagal-di-bawah 90 exit 1" $?
alat_env "$CAKUPAN" "$TMP/sampel/cakup.dzeck" \
    --gagal-di-bawah 80 >"$TMP/cakup-ambang2.out" 2>&1
catat "cakupan: --gagal-di-bawah 80 lulus" $?

cat >"$TMP/sampel/cakup-stdlib.dzeck" <<'EOF_CAKUP_STDLIB'
use stdlib::matematika;

fn main() {
    let hasil: i64 = matematika::faktorial(5);
    println(hasil);
}
EOF_CAKUP_STDLIB
alat_env "$CAKUPAN" "$TMP/sampel/cakup-stdlib.dzeck" \
    >"$TMP/cakup-stdlib.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cakup-stdlib.out" '120' \
    && mengandung "$TMP/cakup-stdlib.out" 'cakupan: 2 dari 2 baris pernyataan tercakup (100.0%)'
catat "cakupan: program use stdlib 100%" $?

cat >"$TMP/sampel/keluar.dzeck" <<'EOF_KELUAR'
fn main() {
    let a: Vec<String> = args();
    println(a[1].clone());
    exit(3);
}
EOF_KELUAR
alat_env "$CAKUPAN" "$TMP/sampel/keluar.dzeck" -- halo \
    >"$TMP/cakup-keluar.out" 2>&1
[ $? -eq 3 ] && mengandung "$TMP/cakup-keluar.out" 'halo' \
    && mengandung "$TMP/cakup-keluar.out" 'program selesai dengan exit code 3' \
    && mengandung "$TMP/cakup-keluar.out" 'cakupan: 3 dari 3'
catat "cakupan: argumen diteruskan, exit program diteruskan" $?
"$CAKUPAN" --help >"$TMP/cakup-help.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cakup-help.out" '--gagal-di-bawah'
catat "cakupan: --help exit 0" $?

# --- 5. Profiler -------------------------------------------------------
cat >"$TMP/sampel/prof.dzeck" <<'EOF_PROF'
fn kerja_berat(n: i64) -> i64 {
    let mut total: i64 = 0;
    let mut i: i64 = 0;
    while i < n {
        total = total + i;
        i = i + 1;
    }
    return total;
}

fn sapa(nama: String) {
    println("halo " + nama);
}

fn fib(n: i64) -> i64 {
    if n < 2 {
        return n;
    }
    return fib(n - 1) + fib(n - 2);
}

struct Kotak { sisi: i64 }

impl Kotak {
    fn luas(self) -> i64 {
        return self.sisi * self.sisi;
    }
}

fn main() {
    sapa("DZECK");
    println(kerja_berat(20000000));
    println(kerja_berat(1000));
    println(fib(15));
    let k: Kotak = Kotak { sisi: 7 };
    println(k.luas());
}
EOF_PROF
alat_env "$PROFIL" "$TMP/sampel/prof.dzeck" >"$TMP/prof.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/prof.out" 'profil (waktu inklusif per fungsi, resolusi 1 ms):'
catat "profil: laporan terbit exit 0" $?
mengandung "$TMP/prof.out" 'halo DZECK' \
    && mengandung "$TMP/prof.out" '610' \
    && tidak_mengandung "$TMP/prof.out" '__DZECK_PROFIL__'
catat "profil: keluaran program utuh, penanda disaring" $?
mengandung "$TMP/prof.out" 'kerja_berat: 2 panggilan' \
    && mengandung "$TMP/prof.out" 'fib: 1973 panggilan' \
    && mengandung "$TMP/prof.out" 'sapa: 1 panggilan' \
    && mengandung "$TMP/prof.out" 'main: 1 panggilan'
catat "profil: hitungan panggilan termasuk rekursi" $?
TOTAL_BERAT="$(sed -n 's/.*kerja_berat: 2 panggilan, total \([0-9]*\) ms.*/\1/p' "$TMP/prof.out")"
[ -n "$TOTAL_BERAT" ] && [ "$TOTAL_BERAT" -ge 1 ]
catat "profil: kerja_berat total terukur >= 1 ms ($TOTAL_BERAT ms)" $?
mengandung "$TMP/prof.out" 'catatan: 1 metode/fn bersarang/pola parameter tidak diprofil'
catat "profil: metode impl dilewati dan dilaporkan" $?

cat >"$TMP/sampel/prof-generik.dzeck" <<'EOF_PROF_GEN'
pub fn identitas<T>(nilai: T) -> T {
    return nilai;
}

fn main() {
    println(identitas(41) + 1);
}
EOF_PROF_GEN
alat_env "$PROFIL" "$TMP/sampel/prof-generik.dzeck" \
    >"$TMP/prof-gen.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/prof-gen.out" '42' \
    && mengandung "$TMP/prof-gen.out" 'identitas: 1 panggilan'
catat "profil: fn pub generik terbungkus benar" $?

cat >"$TMP/sampel/prof-bentrok.dzeck" <<'EOF_PROF_BENTROK'
fn __profil_saya() -> i64 {
    return 1;
}

fn main() {
    println(__profil_saya());
}
EOF_PROF_BENTROK
alat_env "$PROFIL" "$TMP/sampel/prof-bentrok.dzeck" \
    >"$TMP/prof-bentrok.out" 2>&1
[ $? -eq 1 ] && mengandung "$TMP/prof-bentrok.out" 'sudah memakai nama berawalan __profil_'
catat "profil: nama __profil_ pengguna ditolak jelas" $?
cat >"$TMP/sampel/prof-keluar.dzeck" <<'EOF_PROF_KELUAR'
fn kerja() -> i64 {
    return 7;
}

fn main() {
    let a: Vec<String> = args();
    println(a[1].clone());
    println(kerja());
    exit(3);
}
EOF_PROF_KELUAR
alat_env "$PROFIL" "$TMP/sampel/prof-keluar.dzeck" -- dunia \
    >"$TMP/prof-keluar.out" 2>&1
# exit(3) di main melewati pembungkus main (tidak tercatat),
# tetapi kerja yang sudah kembali tetap tercatat.
[ $? -eq 3 ] && mengandung "$TMP/prof-keluar.out" 'dunia' \
    && mengandung "$TMP/prof-keluar.out" 'kerja: 1 panggilan' \
    && tidak_mengandung "$TMP/prof-keluar.out" 'main: 1 panggilan'
catat "profil: argumen/exit diteruskan, exit melewati pencatat" $?
"$PROFIL" --help >"$TMP/profil-help.out" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/profil-help.out" 'pakai: profil'
catat "profil: --help exit 0" $?

# --- 6. Cache inkremental rantai --------------------------------------
mkdir -p "$TMP/cache-modul" "$TMP/cache-dir"
cat >"$TMP/cache-modul/dasar.dzeck" <<'EOF_DASAR'
pub fn nilai() -> i64 {
    return 40;
}
EOF_DASAR
cat >"$TMP/cache-modul/hitung.dzeck" <<'EOF_HITUNG'
mod dasar;
use stdlib::matematika;

pub fn tambah(a: i64, b: i64) -> i64 {
    return dasar::nilai() + a + b + matematika::faktorial(3);
}
EOF_HITUNG
cat >"$TMP/cache-modul/utama.dzeck" <<'EOF_UTAMA'
mod hitung;

fn main() {
    println(hitung::tambah(1, 1));
}
EOF_UTAMA

cache_rantai() {
    DZECK_TANPA_CACHE= DZECK_CACHE_DIR="$TMP/cache-dir" \
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}
cache_rantai "$TMP/cache-modul/utama.dzeck" "$TMP/run/cache1" \
    >"$TMP/cache1.log" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cache1.log" 'dihasilkan tanpa cc' \
    && [ "$("$TMP/run/cache1")" = "48" ]
catat "cache: build pertama penuh, keluaran 48" $?
cache_rantai "$TMP/cache-modul/utama.dzeck" "$TMP/run/cache2" \
    >"$TMP/cache2.log" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cache2.log" 'dari cache rantai' \
    && cmp -s "$TMP/run/cache1" "$TMP/run/cache2"
catat "cache: build kedua dari cache, identik byte-per-byte" $?

# Ubah modul transitif terdalam (dasar) saja: wajib miss.
sed -i 's/return 40;/return 41;/' "$TMP/cache-modul/dasar.dzeck"
cache_rantai "$TMP/cache-modul/utama.dzeck" "$TMP/run/cache3" \
    >"$TMP/cache3.log" 2>&1
[ $? -eq 0 ] && mengandung "$TMP/cache3.log" 'dihasilkan tanpa cc' \
    && [ "$("$TMP/run/cache3")" = "49" ]
catat "cache: ubah modul transitif menginvalidasi" $?
cache_rantai "$TMP/cache-modul/utama.dzeck" "$TMP/run/cache4" \
    >"$TMP/cache4.log" 2>&1
mengandung "$TMP/cache4.log" 'dari cache rantai' \
    && cmp -s "$TMP/run/cache3" "$TMP/run/cache4"
catat "cache: build sesudah ubah modul ter-cache lagi" $?

# Binary rantai berbeda (bibit vs generasi-1) = kunci beda.
DZECK_TANPA_CACHE= DZECK_CACHE_DIR="$TMP/cache-dir" \
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$GEN1/asm-dzeck" LINK_DZECK="$GEN1/link-dzeck" \
DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh "$TMP/cache-modul/utama.dzeck" \
    "$TMP/run/cache5" >"$TMP/cache5.log" 2>&1
mengandung "$TMP/cache5.log" 'dihasilkan tanpa cc'
catat "cache: binary compiler berbeda tidak memakai cache lama" $?

# DZECK_TANPA_CACHE=1 selalu build penuh.
DZECK_CACHE_DIR="$TMP/cache-dir" rantai \
    "$TMP/cache-modul/utama.dzeck" "$TMP/run/cache6" \
    >"$TMP/cache6.log" 2>&1
mengandung "$TMP/cache6.log" 'dihasilkan tanpa cc'
catat "cache: DZECK_TANPA_CACHE=1 melewati cache" $?

# Waktu: build besar (lint.dzeck) kedua jauh lebih cepat.
waktu_ms() {
    _mulai="$(date +%s%N)"
    "$@" >/dev/null 2>&1
    _kode=$?
    _selesai="$(date +%s%N)"
    echo $(( (_selesai - _mulai) / 1000000 ))
    return $_kode
}
mkdir -p "$TMP/cache-waktu"
DZECK_TANPA_CACHE= DZECK_CACHE_DIR="$TMP/cache-waktu" \
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh tools/lint.dzeck \
    "$TMP/run/lint-cache1" >"$TMP/lint-cache1.log" 2>&1
catat "cache: build lint.dzeck pertama (penghangat)" $?
WAKTU_PENUH="$(waktu_ms env DZECK_TANPA_CACHE=1 \
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh tools/lint.dzeck \
    "$TMP/run/lint-penuh")"
WAKTU_CACHE="$(waktu_ms env DZECK_TANPA_CACHE= \
    DZECK_CACHE_DIR="$TMP/cache-waktu" \
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh tools/lint.dzeck \
    "$TMP/run/lint-cache2")"
cmp -s "$TMP/run/lint-cache1" "$TMP/run/lint-cache2" \
    && [ "$WAKTU_CACHE" -lt "$WAKTU_PENUH" ]
catat "cache: build kedua identik dan lebih cepat (${WAKTU_CACHE}ms < ${WAKTU_PENUH}ms)" $?

# Folder cache bawaan dari XDG_CACHE_HOME.
mkdir -p "$TMP/xdg"
DZECK_TANPA_CACHE= XDG_CACHE_HOME="$TMP/xdg" \
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh examples/hello.dzeck \
    "$TMP/run/hello-cache" >"$TMP/hello-cache.log" 2>&1
[ $? -eq 0 ] && ls "$TMP/xdg/dzeck-rantai"/*.program >/dev/null 2>&1
catat "cache: folder bawaan XDG_CACHE_HOME/dzeck-rantai" $?

echo "Hasil: $LULUS dari $TOTAL tes lulus."
[ "$LULUS" -eq "$TOTAL" ]
