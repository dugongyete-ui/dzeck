#!/bin/sh
# Suite uji kesesuaian Spesifikasi Bahasa DZECK Edisi 1
# (docs/SPESIFIKASI.md, fase 12).
#
# Setiap pemeriksaan di sini adalah klaim normatif di
# SPESIFIKASI.md: contoh positif wajib terkompilasi lewat
# rantai DZECK tanpa cc dan mengeluarkan stdout persis;
# contoh negatif wajib ditolak compiler dengan exit non-nol,
# kode diagnostik error[<kode>] yang disebut spesifikasi,
# dan tanpa berkas assembly keluaran.
#
# Mengubah perilaku yang diuji di sini berarti mengubah
# spesifikasi: perbarui docs/SPESIFIKASI.md pada perubahan
# yang sama, dan perubahan yang mematahkan program sah
# Edisi 1 wajib edisi baru (lihat SPESIFIKASI.md bagian 1).
#
# Bibit bootstrap/ dipakai secara bawaan; bisa ditimpa env
# DZECKC_DZECK/ASM_DZECK/LINK_DZECK. Keluar non-nol bila
# ada satu pun yang gagal.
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

# positif <nama>: sumber dari stdin, baris stdout harapan
# dari argumen sesudah nama.
positif() {
    _nama="$1"; shift
    cat >"$TMP/pos.dzeck"
    printf '%s\n' "$@" >"$TMP/harap.out"
    rm -f "$TMP/prog"
    if rantai "$TMP/pos.dzeck" "$TMP/prog" >"$TMP/build.log" 2>&1 &&
       timeout 15 "$TMP/prog" >"$TMP/jalan.out" 2>&1 &&
       cmp -s "$TMP/harap.out" "$TMP/jalan.out"; then
        catat "positif $_nama" 0
    else
        catat "positif $_nama" 1
        cat "$TMP/build.log" "$TMP/jalan.out" 2>/dev/null
        echo "--- harapan:"; cat "$TMP/harap.out"
    fi
}

# negatif <nama> <kode>: sumber dari stdin harus ditolak
# dengan error[<kode>] dan tanpa berkas assembly.
negatif() {
    _berkas="$TMP/neg.dzeck"
    cat >"$_berkas"
    rm -f "$_berkas.s"
    "$DZECKC" "$_berkas" "$_berkas.s" >"$TMP/neg.log" 2>&1
    _rc=$?
    if [ $_rc -ne 0 ] && grep -q "error\[$2\]" "$TMP/neg.log" &&
       [ ! -f "$_berkas.s" ]; then
        catat "negatif $1: ditolak $2" 0
    else
        catat "negatif $1: ditolak $2 (exit $_rc)" 1
        cat "$TMP/neg.log"
    fi
}

# --- Positif: leksikal, literal, aritmetika (bagian 2-4) ---

positif "komentar baris dan println" "1" <<'EOF'
// komentar baris
fn main() { println(1); }
EOF

positif "presedensi operator" "7" "3" "1" <<'EOF'
fn main() {
    println(1 + 2 * 3);
    println(7 / 2);
    println(7 % 2);
}
EOF

positif "literal basis dan pemisah digit" "21" "1001" <<'EOF'
fn main() {
    println(0x10 + 0b101);
    println(1_000 + 1);
}
EOF

positif "luapan i64 membungkus" "-9223372036854775808" <<'EOF'
fn main() {
    let x: i64 = 9223372036854775807;
    println(x + 1);
}
EOF

positif "float dan bool" "7" "true" "false" <<'EOF'
fn main() {
    let x: f64 = 3.5;
    println(x * 2.0);
    println(10 > 5);
    println(true && false);
}
EOF

positif "string gabung dan metode" "ab" "5" "true" <<'EOF'
fn main() {
    println("a" + "b");
    let s: String = "DZECK";
    println(s.len());
    println(s.contains("ZEC"));
}
EOF

# --- Positif: variabel, alur kendali, fungsi (bagian 5-6) ---

positif "let mut dan operator majemuk" "7" <<'EOF'
fn main() {
    let mut x: i64 = 5;
    x += 2;
    println(x);
}
EOF

positif "const tingkat atas" "100" <<'EOF'
const MAKS: i64 = 100;
fn main() { println(MAKS); }
EOF

positif "if sebagai ekspresi" "10" <<'EOF'
fn main() {
    let x: i64 = if 3 > 2 { 10 } else { 20 };
    println(x);
}
EOF

positif "while dan rentang for" "10" "012" "012" <<'EOF'
fn main() {
    let mut i: i64 = 0;
    let mut total: i64 = 0;
    while i < 5 { total += i; i += 1; }
    println(total);
    for j in 0..3 { print(j); }
    println("");
    for k in 0..=2 { print(k); }
    println("");
}
EOF

positif "fungsi rekursif" "55" <<'EOF'
fn fib(n: i64) -> i64 {
    if n < 2 { return n; }
    return fib(n - 1) + fib(n - 2);
}
fn main() { println(fib(10)); }
EOF

positif "closure menangkap lingkungan" "105" <<'EOF'
fn main() {
    let basis: i64 = 100;
    let geser: fn(i64) -> i64 = |x| x + basis;
    println(geser(5));
}
EOF

# --- Positif: tipe buatan pengguna dan koleksi (bagian 7-8) ---

positif "struct impl metode" "7" <<'EOF'
struct Titik { x: i64, y: i64 }
impl Titik {
    fn jumlah(self) -> i64 { return self.x + self.y; }
}
fn main() {
    let t: Titik = Titik { x: 3, y: 4 };
    println(t.jumlah());
}
EOF

positif "enum match lengkap" "3" <<'EOF'
enum Bentuk { Lingkaran(f64), Kosong }
fn main() {
    let b: Bentuk = Bentuk::Lingkaran(1.0);
    println(match b {
        Bentuk::Lingkaran(r) => 3,
        Bentuk::Kosong => 0,
    });
}
EOF

positif "Vec literal indeks len" "20" "3" <<'EOF'
fn main() {
    let v: Vec<i64> = [10, 20, 30];
    println(v[1]);
    println(v.len());
}
EOF

positif "Option dan Map" "7" "true" "1" "false" <<'EOF'
fn main() {
    let o: Option<i64> = Option::Some(7);
    println(o.unwrap_or(0));
    let p: Option<i64> = Option::None;
    println(p.is_none());
    let mut m: Map<String, i64> = Map::new();
    m.insert("a", 1);
    println(m.get("a").unwrap_or(-1));
    println(m.contains_key("b"));
}
EOF

# --- Negatif: diagnostik wajib (bagian 10) ---

negatif "variabel tak terdefinisi" E0201 <<'EOF'
fn main() { println(y); }
EOF

negatif "deklarasi ganda satu lingkup" E0203 <<'EOF'
fn main() {
    let x: i64 = 1;
    let x: i64 = 2;
    println(x);
}
EOF

negatif "tipe inisialisasi tidak cocok" E0205 <<'EOF'
fn main() { let x: i64 = "s"; }
EOF

negatif "operator pada tipe salah" E0205 <<'EOF'
fn main() { println(1 + true); }
EOF

negatif "kondisi if bukan bool" E0205 <<'EOF'
fn main() { if 1 { println(1); } }
EOF

negatif "penugasan tanpa mut" E0206 <<'EOF'
fn main() {
    let x: i64 = 1;
    x = 2;
}
EOF

negatif "dipakai sebelum diisi" E0207 <<'EOF'
fn main() {
    let x: i64;
    println(x);
}
EOF

negatif "jumlah argumen salah" E0208 <<'EOF'
fn f(a: i64) -> i64 { return a; }
fn main() { println(f()); }
EOF

negatif "break di luar perulangan" E0209 <<'EOF'
fn main() { break; }
EOF

negatif "return nilai dari main" E0210 <<'EOF'
fn main() { return 5; }
EOF

negatif "main hilang" E0214 <<'EOF'
fn bukan_main() { }
EOF

negatif "match enum tidak lengkap" E0217 <<'EOF'
enum E { A, B }
fn main() {
    let e: E = E::A;
    println(match e { E::A => 1, });
}
EOF

negatif "pakai sesudah move" E0501 <<'EOF'
fn main() {
    let s: String = "halo";
    let t: String = s;
    println(s);
}
EOF

negatif "pinjaman mut ganda" E0502 <<'EOF'
fn main() {
    let mut x: i64 = 1;
    let a: &mut i64 = &mut x;
    let b: &mut i64 = &mut x;
    println(*a + *b);
}
EOF

echo "spesifikasi-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
