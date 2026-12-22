#!/bin/sh
# Tes batch bahasa DZECK: makro sederhana, operator
# overload terbatas, atribut, Unicode/grafem.
# 1. Makro deklaratif: substitusi berkurung, makro dalam
#    makro, higiene lokal let/for, definisi sesudah pakai,
#    posisi pernyataan, galat E0219.
# 2. Operator overload: + - * / % == != < <= > >=, negasi,
#    indeks ambil/taruh, lewat impl biasa dan trait,
#    petunjuk metode pada galat E0205.
# 3. Atribut: cfg (target/bukan/semua/salah_satu),
#    turunan(Sama, Debug), usang (peringatan kompilasi),
#    sebaris/uji/izinkan, galat E0220.
# 4. Unicode: escape string/char yang dulu rusak diam-diam,
#    literal char non-ASCII, char_ke_kode/kode_ke_char,
#    klaster grafem stdlib::grafem (UAX #29 subset).
# 5. Regresi negasi uner float: -0.25/-x membalik bit tanda
#    f64 (dulu neg integer pada bit float -> -16), termasuk
#    -0.0, f32, dan negasi integer/i128 yang tidak berubah.
#
# Semua lewat rantai DZECK tanpa cc dari bibit bootstrap/
# (bisa ditimpa env DZECKC_DZECK/ASM_DZECK/LINK_DZECK).
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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

DZECKC="${DZECKC_DZECK:-$AKAR/bootstrap/dzeckc-dzeck}"
rantai() {
    DZECKC_DZECK="$DZECKC" \
    ASM_DZECK="${ASM_DZECK:-$AKAR/bootstrap/asm-dzeck}" \
    LINK_DZECK="${LINK_DZECK:-$AKAR/bootstrap/link-dzeck}" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# positif <nama> <berkas> <baris harapan...>
positif() {
    _nama="$1"; _berkas="$2"; shift 2
    printf '%s\n' "$@" >"$TMP/harap.out"
    if rantai "$_berkas" "$TMP/prog" >"$TMP/build.log" 2>&1 &&
       timeout 15 "$TMP/prog" >"$TMP/jalan.out" 2>&1 &&
       cmp -s "$TMP/harap.out" "$TMP/jalan.out"; then
        catat "$_nama" 0
    else
        catat "$_nama" 1
        cat "$TMP/build.log" "$TMP/jalan.out" 2>/dev/null
        echo "--- harapan:"; cat "$TMP/harap.out"
    fi
}

# sumber <nama>: tulis sumber dari stdin ke $TMP/<nama>.dzeck
sumber() {
    cat >"$TMP/$1.dzeck"
}

# negatif <nama> <kode>: sumber dari stdin harus ditolak
# dengan error[<kode>] dan tanpa berkas assembly.
negatif() {
    _berkas="$TMP/$1.dzeck"
    cat >"$_berkas"
    rm -f "$_berkas.s"
    "$DZECKC" "$_berkas" "$_berkas.s" >"$TMP/$1.log" 2>&1
    _rc=$?
    if [ $_rc -ne 0 ] && grep -q "error\[$2\]" "$TMP/$1.log" &&
       [ ! -f "$_berkas.s" ]; then
        catat "negatif $1: ditolak $2" 0
    else
        catat "negatif $1: ditolak $2 (exit $_rc)" 1
        cat "$TMP/$1.log"
    fi
}

# negatif_pesan <nama> <kode> <pola>: seperti negatif,
# ditambah pola pesan Indonesia yang wajib muncul.
negatif_pesan() {
    _berkas="$TMP/$1.dzeck"
    cat >"$_berkas"
    rm -f "$_berkas.s"
    "$DZECKC" "$_berkas" "$_berkas.s" >"$TMP/$1.log" 2>&1
    _rc=$?
    if [ $_rc -ne 0 ] && grep -q "error\[$2\]" "$TMP/$1.log" &&
       grep -q "$3" "$TMP/$1.log" && [ ! -f "$_berkas.s" ]; then
        catat "negatif $1: ditolak $2 + pesan" 0
    else
        catat "negatif $1: ditolak $2 + pesan (exit $_rc)" 1
        cat "$TMP/$1.log"
    fi
}

# --- 1. Contoh resmi -------------------------------------------
positif "contoh bahasa_baru" examples/bahasa_baru.dzeck \
    42 6 9 31 100 \
    "Vektor { x: 11, y: 22 }" \
    "Vektor { x: 3, y: 6 }" \
    "Vektor { x: -1, y: -2 }" \
    true true 3 \
    "Vektor { x: 6, y: 7 }" \
    139 true true \
    "Suhu { derajat: 24 }" \
    3 7 ABC AB 233 "€" true 4 "🇮🇩" "!👨‍👩‍👧🇮🇩é"

# Peringatan usang muncul saat kompilasi contoh.
if rantai examples/bahasa_baru.dzeck "$TMP/prog" \
        >"$TMP/build.log" 2>&1 &&
   grep -q "peringatan: fungsi 'fungsi_lama' sudah usang: gunakan fungsi_baru" \
        "$TMP/build.log"; then
    catat "atribut usang: peringatan kompilasi" 0
else
    catat "atribut usang: peringatan kompilasi" 1
    cat "$TMP/build.log"
fi

# --- 2. Makro ---------------------------------------------------
sumber makro <<'EOF'
makro ganda(x) { (x) + (x) }
makro kuadrat(x) { ganda!(x) * x }
makro sapa() { println("halo makro") }
makro jumlah_sampai(n) {
    {
        let mut total: i64 = 0;
        for i in 1..=n { total = total + i; }
        total
    }
}
fn main() {
    println(ganda!(21));
    println(2 * ganda!(3));
    println(kuadrat!(5));
    println(ganda!(ganda!(2),));
    sapa!();
    let i: i64 = 1000;
    println(jumlah_sampai!(10));
    println(i);
    println(jumlah_sampai!(3) + jumlah_sampai!(4));
}
makro sesudah(x) { x + 100 }
EOF
# makro sesudah didefinisikan sesudah main; dipakai di bawah
# lewat berkas kedua agar urutan definisi terbukti bebas.
sumber makro2 <<'EOF'
fn main() { println(tambah_satu!(41)); }
makro tambah_satu(x) { x + 1 }
EOF
positif "makro: substitusi, bersarang, higiene for" \
    "$TMP/makro.dzeck" 42 12 50 8 "halo makro" 55 1000 16
positif "makro: definisi sesudah pemakaian" \
    "$TMP/makro2.dzeck" 42

negatif makro_tidak_ada E0219 <<'EOF'
fn main() { println(tidak_ada!(1)); }
EOF
negatif makro_argumen E0219 <<'EOF'
makro satu(x) { x }
fn main() { println(satu!(1, 2)); }
EOF
negatif makro_ganda E0219 <<'EOF'
makro satu(x) { x }
makro satu(x) { x + 1 }
fn main() { println(satu!(1)); }
EOF
negatif makro_bayangi E0219 <<'EOF'
makro buruk(x) { { let x: i64 = 1; x } }
fn main() { println(buruk!(2)); }
EOF
negatif makro_rekursi E0219 <<'EOF'
makro putar(x) { putar!(x) }
fn main() { println(putar!(1)); }
EOF
negatif makro_kosong E0219 <<'EOF'
makro kosong() { }
fn main() { println(1); }
EOF

# --- 3. Operator overload --------------------------------------
sumber overload <<'EOF'
#[turunan(Sama, Debug)]
struct Pecahan { pembilang: i64, penyebut: i64 }
impl Pecahan {
    fn tambah(&self, lain: Pecahan) -> Pecahan {
        return Pecahan {
            pembilang: self.pembilang * lain.penyebut
                + lain.pembilang * self.penyebut,
            penyebut: self.penyebut * lain.penyebut
        };
    }
    fn kurang(&self, lain: Pecahan) -> Pecahan {
        return Pecahan {
            pembilang: self.pembilang * lain.penyebut
                - lain.pembilang * self.penyebut,
            penyebut: self.penyebut * lain.penyebut
        };
    }
    fn kali(&self, lain: Pecahan) -> Pecahan {
        return Pecahan {
            pembilang: self.pembilang * lain.pembilang,
            penyebut: self.penyebut * lain.penyebut
        };
    }
    fn bagi(&self, lain: Pecahan) -> Pecahan {
        return Pecahan {
            pembilang: self.pembilang * lain.penyebut,
            penyebut: self.penyebut * lain.pembilang
        };
    }
    fn sisa(&self, n: i64) -> i64 {
        return self.pembilang % n;
    }
    fn kurang_dari(&self, lain: Pecahan) -> bool {
        return self.pembilang * lain.penyebut
            < lain.pembilang * self.penyebut;
    }
    fn lebih_dari(&self, lain: Pecahan) -> bool {
        return lain.kurang_dari(self.clone());
    }
    fn lebih_sama(&self, lain: Pecahan) -> bool {
        return self.clone() == lain.clone()
            || self.clone() > lain;
    }
}
fn main() {
    let setengah: Pecahan = Pecahan { pembilang: 1, penyebut: 2 };
    let sepertiga: Pecahan = Pecahan { pembilang: 1, penyebut: 3 };
    println((setengah.clone() + sepertiga.clone()).debug());
    println((setengah.clone() - sepertiga.clone()).debug());
    println((setengah.clone() * sepertiga.clone()).debug());
    println((setengah.clone() / sepertiga.clone()).debug());
    println(setengah.clone() % 1);
    println(setengah.clone() < sepertiga.clone());
    println(setengah.clone() > sepertiga.clone());
    println(setengah.clone() >= setengah.clone());
    println(setengah.clone() == Pecahan { pembilang: 1, penyebut: 2 });
    println(setengah != sepertiga);
}
EOF
positif "overload: aritmetika + perbandingan Pecahan" \
    "$TMP/overload.dzeck" \
    "Pecahan { pembilang: 5, penyebut: 6 }" \
    "Pecahan { pembilang: 1, penyebut: 6 }" \
    "Pecahan { pembilang: 1, penyebut: 6 }" \
    "Pecahan { pembilang: 3, penyebut: 2 }" \
    0 false true true true true

negatif_pesan overload_tidak_ada E0205 "definisikan metode 'tambah'" <<'EOF'
struct Kotak { nilai: i64 }
fn main() {
    let a: Kotak = Kotak { nilai: 1 };
    let b: Kotak = Kotak { nilai: 2 };
    println((a + b).nilai);
}
EOF
negatif overload_tipe_salah E0205 <<'EOF'
struct Kotak { nilai: i64 }
impl Kotak {
    fn tambah(&self, lain: Kotak) -> Kotak {
        return Kotak { nilai: self.nilai + lain.nilai };
    }
}
fn main() {
    let a: Kotak = Kotak { nilai: 1 };
    println((a + 2).nilai);
}
EOF
negatif overload_banding_bukan_bool E0205 <<'EOF'
struct Kotak { nilai: i64 }
impl Kotak {
    fn kurang_dari(&self, lain: Kotak) -> i64 {
        return self.nilai - lain.nilai;
    }
}
fn main() {
    let a: Kotak = Kotak { nilai: 1 };
    let b: Kotak = Kotak { nilai: 2 };
    println(a < b);
}
EOF
negatif_pesan overload_indeks_tidak_ada E0205 "metode 'ambil'" <<'EOF'
struct Kotak { nilai: i64 }
fn main() {
    let a: Kotak = Kotak { nilai: 1 };
    println(a[0]);
}
EOF
negatif_pesan overload_taruh_tidak_ada E0205 "metode 'taruh'" <<'EOF'
struct Kotak { nilai: i64 }
impl Kotak {
    fn ambil(&self, i: i64) -> i64 { return self.nilai + i; }
}
fn main() {
    let mut a: Kotak = Kotak { nilai: 1 };
    a[0] = 5;
}
EOF

# --- 4. Atribut -------------------------------------------------
sumber atribut <<'EOF'
#[turunan(Sama, Debug)]
struct Orang { nama: String, umur: i64, aktif: bool }

#[cfg(salah_satu(target = "windows", target = "linux"))]
fn jalan() -> i64 { return 1; }

#[cfg(bukan(linux))]
fn tidak_jalan() -> i64 { return 2; }

#[cfg(target = "windows")]
struct HanyaWindows { x: i64 }

#[izinkan(nama_tidak_terpakai)]
#[sebaris]
fn kecil() -> i64 { return 3; }

fn main() {
    let o: Orang = Orang { nama: "dzeck", umur: 20, aktif: true };
    println(o.debug());
    println(o == Orang { nama: "dzeck", umur: 20, aktif: true });
    println(jalan() + kecil());
}
EOF
positif "atribut: turunan String/bool, cfg, izinkan, sebaris" \
    "$TMP/atribut.dzeck" \
    'Orang { nama: "dzeck", umur: 20, aktif: true }' \
    true 4

negatif atribut_tidak_dikenal E0220 <<'EOF'
#[ajaib]
fn main() { println(1); }
EOF
negatif atribut_turunan_fn E0220 <<'EOF'
#[turunan(Sama)]
fn main() { println(1); }
EOF
negatif atribut_turunan_asing E0220 <<'EOF'
#[turunan(Terbang)]
struct Kotak { nilai: i64 }
fn main() { println(1); }
EOF
negatif atribut_uji_param E0220 <<'EOF'
#[uji]
fn uji_salah(x: i64) { println(x); }
fn main() { println(1); }
EOF
negatif atribut_cfg_asing E0220 <<'EOF'
#[cfg(target = "plan9")]
fn main() { println(1); }
EOF
negatif atribut_metode E0220 <<'EOF'
struct Kotak { nilai: i64 }
impl Kotak {
    #[sebaris]
    fn nilai(&self) -> i64 { return self.nilai; }
}
fn main() { println(1); }
EOF
negatif atribut_usang_ganda E0220 <<'EOF'
#[usang]
#[usang("lagi")]
fn lama() -> i64 { return 1; }
fn main() { println(lama()); }
EOF

# --- 5. Unicode + grafem ---------------------------------------
sumber unicode <<'EOF'
use stdlib::grafem;
fn hitung(s: String) -> i64 { return grafem::jumlah(&s); }
fn main() {
    println("A\u{42}C");
    println("\u{1F600}");
    println("\\u{41}");
    println("\x41\x42");
    println("e\u{301}".len());
    println('é');
    println(char_ke_kode('é'));
    println(char_ke_kode('😀'));
    println(kode_ke_char(233));
    println('\u{20AC}' == '€');

    println(hitung("halo"));
    println(hitung("e\u{301}"));
    println(hitung("\u{1F1EE}\u{1F1E9}"));
    println(hitung(
        "\u{1F1EE}\u{1F1E9}\u{1F1FA}"));
    println(hitung(
        "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"));
    println(hitung("\u{1F44D}\u{1F3FD}"));
    println(hitung("1\u{FE0F}\u{20E3}"));
    println(hitung("a\r\nb"));
    println(hitung("\u{1100}\u{1161}\u{11A8}"));
    println(hitung("\u{915}\u{94D}\u{937}"));
    println(hitung("\u{915}\u{93F}"));
    println(hitung("\u{2764}\u{FE0F}"));
    println(hitung(
        "\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}"));
    let bendera: String = "a🇮🇩b";
    println(grafem::balik(&bendera));
    println(grafem::iris(&bendera, 1, 1));
    let gabung: String = "e\u{301}x";
    println(grafem::daftar(&gabung).len());
}
EOF
positif "unicode: escape, char, grafem UAX #29 subset" \
    "$TMP/unicode.dzeck" \
    ABC "😀" '\u{41}' AB 3 "é" 233 128512 "é" true \
    4 1 1 2 1 1 1 3 1 1 1 1 1 \
    "b🇮🇩a" "🇮🇩" 2

negatif unicode_surrogate E0219 <<'EOF'
fn main() { println("\u{D800}"); }
EOF
negatif unicode_terlalu_besar E0219 <<'EOF'
fn main() { println("\u{110000}"); }
EOF
negatif unicode_hex_bukan_ascii E0219 <<'EOF'
fn main() { println("\x80"); }
EOF

# kode_ke_char di luar rentang: panic exit 101.
sumber kode_panic <<'EOF'
fn main() { println(kode_ke_char(55296)); }
EOF
if rantai "$TMP/kode_panic.dzeck" "$TMP/prog" \
        >"$TMP/build.log" 2>&1; then
    timeout 15 "$TMP/prog" >"$TMP/jalan.out" 2>"$TMP/jalan.err"
    _rc=$?
    if [ $_rc -eq 101 ] &&
       grep -q "kode_ke_char: kode di luar rentang" \
            "$TMP/jalan.err"; then
        catat "panic kode_ke_char: exit 101 + pesan" 0
    else
        catat "panic kode_ke_char: exit 101 + pesan" 1
        cat "$TMP/jalan.err"
    fi
else
    catat "panic kode_ke_char: exit 101 + pesan" 1
    cat "$TMP/build.log"
fi

# --- 6. Regresi negasi uner float ------------------------------
sumber negasi_float <<'EOF'
fn negasi_f64(x: f64) -> f64 { return -x; }
fn main() {
    let x: f64 = 0.25;
    println(-0.25);
    println(-x);
    println(-(-x));
    println(negasi_f64(1.5));
    println(negasi_f64(-1.5));
    let nol: f64 = 0.0;
    println(1.0 / -nol);
    println(1.0 / nol);
    let kecil: f32 = 0.5f32;
    let kecil_neg: f64 = -kecil;
    println(kecil_neg);
    let mut y: f64 = 2.5;
    y = -y;
    println(y);
    println(-2.5 * 4.0);
    println(10.0 + -0.25);
    let bulat: i64 = 5;
    println(-bulat);
    println(-5);
    let besar: i128 =
        170141183460469231731687303715884105727i128;
    println(-besar);
    match -0.25 {
        -0.25 => println("pola-cocok"),
        _ => println("pola-salah"),
    }
}
EOF
positif "regresi: negasi uner f64/f32 bit tanda, i64/i128 utuh" \
    "$TMP/negasi_float.dzeck" \
    -0.25 -0.25 0.25 -1.5 1.5 -inf inf -0.5 -2.5 -10 9.75 \
    -5 -5 -170141183460469231731687303715884105727 pola-cocok

# Assembly negasi float wajib xor mask tanda, bukan neg rax
# pada bit float (neg rax hanya untuk integer di program ini).
if "$DZECKC" "$TMP/negasi_float.dzeck" "$TMP/negasi_float.s" \
        >"$TMP/build.log" 2>&1 &&
   grep -qF "xor rax, QWORD PTR [rip+.Lfloat_sign]" \
        "$TMP/negasi_float.s"; then
    catat "regresi: assembly negasi float xor .Lfloat_sign" 0
else
    catat "regresi: assembly negasi float xor .Lfloat_sign" 1
    cat "$TMP/build.log"
fi

echo "RINGKASAN BAHASA-BARU: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
