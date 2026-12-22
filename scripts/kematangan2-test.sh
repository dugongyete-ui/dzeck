#!/bin/sh
# Tes Fase C kematangan batch 2 DZECK:
# 1. Regresi bug panggilan 8 argumen langsung di dalam
#    vec.push(...) (argumen stack ke-7/8 rusak oleh pad
#    penyelarasan sesudah argumen stack).
# 2. Borrow checker diperkuat: return referensi ke lokal
#    ditolak E0504; mutasi pemilik selagi pinjaman
#    field/indeks aktif ditolak E0502.
# 3. Trait sederhana + impl Trait for Type + bound generik
#    ditegakkan saat monomorfisasi (E0218).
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

# positif <nama> <berkas> <keluaran-diharapkan...>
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

# negatif <nama> <kode-E> ; sumber dari stdin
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

# --- 1. Bug 8 argumen di dalam push -----------------------------------
cat >"$TMP/delapan.dzeck" <<'EOF'
struct S { a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64 }
fn buat(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64) -> S {
    return S { a: a, b: b, c: c, d: d, e: e, f: f, g: g, h: h };
}
fn tujuh(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64) -> i64 {
    return a + g;
}
fn main() {
    let mut v: Vec<S> = Vec::new();
    v.push(buat(1, 2, 3, 4, 5, 6, 77, 88));
    println(v[0].a);
    println(v[0].f);
    println(v[0].g);
    println(v[0].h);
    // 7 argumen bersarang di dalam argumen panggilan lain.
    println(tujuh(1, 2, 3, 4, 5, 6, tujuh(10, 0, 0, 0, 0, 0, 32)));
    // 8 argumen bersarang di dalam push kedua.
    v.push(buat(8, 7, 6, 5, 4, 3, 22, 11));
    println(v[1].g);
    println(v[1].h);
}
EOF
positif "8 argumen di dalam vec.push: argumen 7/8 utuh" \
    "$TMP/delapan.dzeck" 1 6 77 88 43 22 11

# --- 2+3. Trait, bound, borrow aman ------------------------------------
positif "trait + bound generik + pinjam parameter/field" \
    examples/trait_generik.dzeck 83 31 7 9 5 7

# --- Negatif borrow -----------------------------------------------------
negatif return-lokal E0504 <<'EOF'
fn buruk() -> &i64 { let x: i64 = 42; return &x; }
fn main() { println(*buruk()); }
EOF
negatif return-lokal-lewat-variabel E0504 <<'EOF'
fn buruk() -> &i64 { let x: i64 = 42; let r: &i64 = &x; return r; }
fn main() { println(*buruk()); }
EOF
negatif return-lokal-ekor E0504 <<'EOF'
fn buruk() -> &i64 { let x: i64 = 42; &x }
fn main() { println(*buruk()); }
EOF
negatif return-field-lokal E0504 <<'EOF'
struct S { n: i64 }
fn buruk() -> &i64 { let s: S = S { n: 1 }; return &s.n; }
fn main() { println(*buruk()); }
EOF
negatif push-saat-pinjaman-indeks E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; v.push(3); println(*r); }
EOF
negatif pop-saat-pinjaman-indeks E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; v.pop(); println(*r); }
EOF
negatif set-saat-pinjaman-indeks E0502 <<'EOF'
fn main() { let mut v: Vec<i64> = [1, 2]; let r: &i64 = &v[0]; v.set(0, 9); println(*r); }
EOF
negatif assign-field-saat-pinjaman E0502 <<'EOF'
struct S { n: i64 }
fn main() { let mut s: S = S { n: 1 }; let r: &i64 = &s.n; s.n = 2; println(*r); }
EOF
negatif insert-saat-pinjaman-map E0502 <<'EOF'
fn main() {
    let mut m: Map<String, i64> = Map::new();
    m.insert("a", 1);
    let r: &Map<String, i64> = &m;
    m.insert("b", 2);
    println(1);
}
EOF

# --- Negatif trait -------------------------------------------------------
negatif bound-tidak-terpenuhi E0218 <<'EOF'
trait Sapa { fn sapa(&self) -> i64; }
struct Orang { umur: i64 }
impl Sapa for Orang { fn sapa(&self) -> i64 { return self.umur; } }
struct Batu { berat: i64 }
fn tampil<T: Sapa>(x: T) -> i64 { return x.sapa(); }
fn main() { let b: Batu = Batu { berat: 3 }; println(tampil(b)); }
EOF
negatif impl-trait-kurang-metode E0218 <<'EOF'
trait Sapa { fn sapa(&self) -> i64; fn lain(&self) -> i64; }
struct Orang { umur: i64 }
impl Sapa for Orang { fn sapa(&self) -> i64 { return self.umur; } }
fn main() { println(1); }
EOF
negatif impl-trait-tidak-ada E0204 <<'EOF'
struct Orang { umur: i64 }
impl Terbang for Orang { fn sapa(&self) -> i64 { return self.umur; } }
fn main() { println(1); }
EOF
negatif metode-trait-tidak-ada E0201 <<'EOF'
trait Sapa { fn sapa(&self) -> i64; }
struct Orang { umur: i64 }
impl Sapa for Orang { fn sapa(&self) -> i64 { return self.umur; } }
fn tampil<T: Sapa>(x: T) -> i64 { return x.terbang(); }
fn main() { let o: Orang = Orang { umur: 1 }; println(tampil(o)); }
EOF

echo "RINGKASAN KEMATANGAN2: $LULUS/$TOTAL lulus"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
