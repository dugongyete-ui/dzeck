#!/bin/sh
# Tes kematangan batch 3 DZECK (kematangan bahasa):
# 1. i128/u128 codegen terbungkus 16 byte: literal besar +
#    akhiran, + - * / % (bertanda/tak bertanda), negasi,
#    perbandingan, print/to_string, pelebaran int kecil,
#    parameter/kembalian, field struct, Vec, pola match.
# 2. Rentang terbuka a.., ..b, ..=b, .. pada for; slice
#    v[a..b]/v[a..]/v[..b]/v[..=b]/v[..] sebagai salinan
#    Vec/String baru (bukan view), batas luar -> panic 101.
# 3. Aritmetika pointer *mut T + n, - n, selisih pointer
#    sejenis, indeks pointer, skala ukuran pointee.
# 4. Trait metode default (disintesis ke impl, boleh ditimpa,
#    lewat bound generik) + &dyn Trait (vtable heap saat
#    koersi, dispatch dinamis).
# 5. NLL dasar: pinjaman berakhir sesudah pemakaian terakhir
#    pemegangnya; lifetime bernama fn f<'a>(&'a T) -> &'a T
#    ditegakkan dari asal parameter.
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
    fi
}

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

# panic <nama> <pesan-stderr>; sumber dari stdin.
# Program harus berhenti exit 101 dengan pesan Indonesia.
panic() {
    _berkas="$TMP/$1.dzeck"
    cat >"$_berkas"
    if rantai "$_berkas" "$TMP/prog" >"$TMP/build.log" 2>&1; then
        timeout 15 "$TMP/prog" >"$TMP/jalan.out" 2>"$TMP/jalan.err"
        _rc=$?
        if [ $_rc -eq 101 ] && grep -q "$2" "$TMP/jalan.err"; then
            catat "panic $1: exit 101 + pesan" 0
            return
        fi
    fi
    catat "panic $1: exit 101 + pesan" 1
    cat "$TMP/build.log" "$TMP/jalan.out" "$TMP/jalan.err" 2>/dev/null
}

cat >"$TMP/i128.dzeck" <<'EOF'
fn tambah(a: i128, b: i128) -> i128 { return a + b; }
struct Kotak { nilai: i128 }
fn main() {
    let x: i128 = 170141183460469231731687303715884105727;
    println(x);
    println(x + 1);
    let y: i128 = 10000000000000000000;
    println(y + y);
    println(y * 3);
    println(y * y);
    println(-y);
    println(x / 10);
    println(x % 10);
    println((0 - y) / 3);
    println((0 - y) % 3);
    let z: u128 = 340282366920938463463374607431768211455;
    println(z);
    println(z / 10);
    println(z % 10);
    println(z + 1);
    println(x > y);
    println(y < x);
    println(y == y);
    println(to_string(y) + "!");
    let kecil: i64 = 41;
    let besar: i128 = kecil;
    println(besar + 1);
    println(tambah(y, 5));
    let k: Kotak = Kotak { nilai: y };
    println(k.nilai + 2);
    let mut v: Vec<i128> = [y, 7];
    v.push(x);
    println(v[0] + v[1]);
    println(v.len());
    let salin: i128 = y;
    println(y + salin);
    let min: i128 = -170141183460469231731687303715884105728;
    println(min);
    println(0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFu128);
    println(5i128 + 6);
    match y {
        10000000000000000000 => println(1),
        _ => println(0)
    }
}
EOF
positif "i128/u128: literal, aritmetika, bagi/sisa, banding, print/to_string, struct/Vec/match" \
    "$TMP/i128.dzeck" '170141183460469231731687303715884105727' '-170141183460469231731687303715884105728' '20000000000000000000' '30000000000000000000' '100000000000000000000000000000000000000' '-10000000000000000000' '17014118346046923173168730371588410572' '7' '-3333333333333333333' '-1' '340282366920938463463374607431768211455' '34028236692093846346337460743176821145' '5' '0' 'true' 'true' 'true' '10000000000000000000!' '42' '10000000000000000005' '10000000000000000002' '10000000000000000007' '3' '20000000000000000000' '-170141183460469231731687303715884105728' '340282366920938463463374607431768211455' '11' '1'

cat >"$TMP/range_slice.dzeck" <<'EOF'
fn main() {
    for i in 0..3 { print(i); }
    println("");
    for i in ..3 { print(i); }
    println("");
    for i in ..=3 { print(i); }
    println("");
    for i in 2.. { if i > 4 { break; } print(i); }
    println("");
    for i in .. { if i > 2 { break; } print(i); }
    println("");
    let v: Vec<i64> = [10, 20, 30, 40];
    let a: Vec<i64> = v[1..3];
    println(a.len());
    println(a[0] + a[1]);
    let b: Vec<i64> = v[2..];
    println(b.len());
    println(b[1]);
    let c: Vec<i64> = v[..2];
    println(c[0] + c[1]);
    let d: Vec<i64> = v[..=1];
    println(d.len());
    let e: Vec<i64> = v[..];
    println(e.len());
    for x in v[1..] { print(x); }
    println("");
    let s: String = "halo dunia";
    println(s[0..4]);
    println(s[5..]);
    println(s[..4]);
    println(s[..]);
    let mut w: Vec<String> = ["a", "b", "c"];
    let potong: Vec<String> = w[1..];
    w.push("d");
    println(potong[0] + potong[1]);
    println(w.len());
}
EOF
positif "rentang terbuka a../..b/..=b/.. + slice Vec/String salinan" \
    "$TMP/range_slice.dzeck" '012' '012' '0123' '234' '012' '2' '50' '2' '40' '30' '2' '4' '203040' 'halo' 'dunia' 'halo' 'halo dunia' 'bc' '4'

cat >"$TMP/ptr.dzeck" <<'EOF'
fn main() {
    let mut v: Vec<i64> = [10, 20, 30, 40];
    let p: *mut i64 = &mut v[0];
    println(*p);
    println(*(p + 1));
    let q: *mut i64 = p + 3;
    println(*q);
    println(q - p);
    println(*(q - 2));
    println(p[2]);
    p[1] = 99;
    println(v[1]);
    let mut r: *mut i64 = p;
    r += 2;
    println(*r);
    println(p < q);
    println(p == p);
    let mut b: Vec<u8> = [65, 66];
    let bp: *mut u8 = &mut b[0];
    let bq: *mut u8 = bp + 1;
    println(bq - bp);
    let mut c: Vec<i32> = [1, 2];
    let cp: *mut i32 = &mut c[0];
    println((cp + 1) - cp);
}
EOF
positif "aritmetika pointer +n/-n/selisih/indeks/skala pointee" \
    "$TMP/ptr.dzeck" '10' '20' '40' '3' '20' '30' '99' '30' 'true' 'true' '1' '1'

cat >"$TMP/trait_dyn.dzeck" <<'EOF'
trait Sapa {
    fn sapa(&self) -> i64;
    fn ganda(&self) -> i64 { return self.sapa() * 2; }
    fn tambah(&self, n: i64) -> i64 { return self.ganda() + n; }
}
struct Orang { umur: i64 }
impl Sapa for Orang {
    fn sapa(&self) -> i64 { return self.umur; }
}
struct Robot { baterai: i64 }
impl Sapa for Robot {
    fn sapa(&self) -> i64 { return self.baterai * 10; }
    fn ganda(&self) -> i64 { return self.sapa() + 1; }
}
fn tampil(d: &dyn Sapa) -> i64 { return d.tambah(5); }
fn main() {
    let o: Orang = Orang { umur: 21 };
    let r: Robot = Robot { baterai: 3 };
    println(o.ganda());
    println(o.tambah(1));
    println(r.ganda());
    let d: &dyn Sapa = &o;
    println(d.sapa());
    println(d.ganda());
    println(tampil(&o));
    println(tampil(&r));
    let daftar: Vec<&dyn Sapa> = [&o, &r];
    println(daftar[0].sapa() + daftar[1].sapa());
    for item in daftar { println(item.ganda()); }
}
EOF
positif "trait metode default + &dyn Trait vtable (let/arg/Vec/for)" \
    "$TMP/trait_dyn.dzeck" '42' '43' '31' '21' '42' '47' '36' '51' '42' '31'

cat >"$TMP/nll_lt.dzeck" <<'EOF'
fn pilih<'a>(x: &'a i64, y: &i64) -> &'a i64 { return x; }
fn main() {
    let mut v: Vec<i64> = [1, 2];
    let r: &i64 = &v[0];
    println(*r);
    v.push(3);
    println(v.len());
    let mut x: i64 = 10;
    let m: &mut i64 = &mut x;
    *m = 20;
    println(x);
    x = 30;
    println(x);
    let a: i64 = 7;
    let b: i64 = 9;
    println(*pilih(&a, &b));
    let mut w: Vec<i64> = [5, 6];
    let p: &i64 = &w[0];
    let q: &i64 = p;
    println(*q);
    w.push(7);
    println(w[2]);
}
EOF
positif "NLL pemakaian terakhir + lifetime bernama cocok" \
    "$TMP/nll_lt.dzeck" '1' '3' '20' '30' '7' '5' '7'


# Metode default lewat bound generik + Map/Option i128.
cat >"$TMP/tepi.dzeck" <<'EOF'
trait Sapa {
    fn sapa(&self) -> i64;
    fn ganda(&self) -> i64 { return self.sapa() * 2; }
}
struct Orang { umur: i64 }
impl Sapa for Orang { fn sapa(&self) -> i64 { return self.umur; } }
fn tampil<T: Sapa>(x: T) -> i64 { return x.ganda(); }
fn main() {
    let o: Orang = Orang { umur: 11 };
    println(tampil(o.clone()));
    let mut m: Map<String, i128> = Map::new();
    m.insert("a", 10000000000000000000);
    println(m.get("a").unwrap_or(0));
    let opt: Option<i128> = Option::Some(10000000000000000000);
    println(opt.unwrap_or(0));
    let mut x: i128 = 5;
    x += 10000000000000000000;
    println(x);
}
EOF
positif "default via bound generik + Map/Option i128 + +=" \
    "$TMP/tepi.dzeck" 22 10000000000000000000 10000000000000000000 \
    10000000000000000005

# --- Panic runtime -------------------------------------------------------
panic div0-i128 "pembagian dengan nol" <<'EOF'
fn main() { let x: i128 = 5; let y: i128 = 0; println(x / y); }
EOF
panic slice-luar-batas "indeks di luar batas" <<'EOF'
fn main() { let v: Vec<i64> = [1, 2, 3]; let p: Vec<i64> = v[5..]; println(p.len()); }
EOF

# --- Negatif i128/u128 ----------------------------------------------------
negatif literal-luap-u128 E0205 <<'EOF'
fn main() { let x: u128 = 340282366920938463463374607431768211456; println(x); }
EOF
negatif literal-luap-i128 E0205 <<'EOF'
fn main() { let x: i128 = 170141183460469231731687303715884105728; println(x); }
EOF
negatif campur-i128-u128 E0205 <<'EOF'
fn main() { let x: i128 = 5; let y: u128 = 6; println(x + y); }
EOF
negatif i128-ke-i64 E0205 <<'EOF'
fn main() { let x: i128 = 5; let y: i64 = x; println(y); }
EOF
negatif extern-i128 E0216 <<'EOF'
extern "C" { fn foo(x: i128) -> i64; }
fn main() { println(1); }
EOF
negatif const-i128 E0212 <<'EOF'
const X: i128 = 5;
fn main() { println(1); }
EOF
negatif rentang-i128 E0205 <<'EOF'
fn main() { let a: i128 = 0; let b: i128 = 3; for i in a..b { println(i); } }
EOF
negatif kunci-map-i128 E0205 <<'EOF'
fn main() { let mut m: Map<i128, i64> = Map::new(); let k: i128 = 5; m.insert(k, 1); println(1); }
EOF

# --- Negatif pointer/slice -------------------------------------------------
negatif pointer-tambah-pointer E0205 <<'EOF'
fn main() { let mut v: Vec<i64> = [1]; let p: *mut i64 = &mut v[0]; let q: *mut i64 = p + p; println(*q); }
EOF
negatif referensi-aritmetika E0205 <<'EOF'
fn main() { let x: i64 = 1; let r: &i64 = &x; println(*(r + 1)); }
EOF
negatif slice-assign E0212 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; v[0..1] = [9]; println(v[0]); }
EOF

# --- Negatif trait/dyn ------------------------------------------------------
negatif trait-kurang-metode-wajib E0218 <<'EOF'
trait S { fn a(&self) -> i64; fn b(&self) -> i64 { return 1; } }
struct B { n: i64 }
impl S for B { }
fn main() { println(1); }
EOF
negatif dyn-tanpa-impl E0218 <<'EOF'
trait S { fn a(&self) -> i64; }
struct B { n: i64 }
fn main() { let b: B = B { n: 1 }; let d: &dyn S = &b; println(d.a()); }
EOF
negatif dyn-metode-hilang E0201 <<'EOF'
trait S { fn a(&self) -> i64; }
struct B { n: i64 }
impl S for B { fn a(&self) -> i64 { return self.n; } }
fn main() { let b: B = B { n: 1 }; let d: &dyn S = &b; println(d.terbang()); }
EOF
negatif mut-dyn E0212 <<'EOF'
trait S { fn a(&self) -> i64; }
struct B { n: i64 }
impl S for B { fn a(&self) -> i64 { return self.n; } }
fn main() { let b: B = B { n: 1 }; let d: &mut dyn S = &b; println(d.a()); }
EOF

# --- Negatif NLL/lifetime ----------------------------------------------------
negatif nll-masih-dipakai E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; println(*r); v.push(3); println(*r); }
EOF
negatif nll-salinan-masih-dipakai E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; let q: &i64 = r; println(*r); v.push(3); println(*q); }
EOF
negatif nll-di-dalam-loop E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; let mut i: i64 = 0; while i < 2 { println(*r); v.push(3); i = i + 1; } }
EOF
negatif lifetime-salah-asal E0504 <<'EOF'
fn f<'a>(x: &'a i64, y: &i64) -> &'a i64 { return y; }
fn main() { let a: i64 = 1; let b: i64 = 2; println(*f(&a, &b)); }
EOF
negatif lifetime-lokal E0504 <<'EOF'
fn f<'a>(x: &'a i64) -> &'a i64 { let y: i64 = 3; return &y; }
fn main() { let a: i64 = 1; println(*f(&a)); }
EOF

echo "RINGKASAN KEMATANGAN3: $LULUS/$TOTAL lulus"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
