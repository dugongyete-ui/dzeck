#!/bin/sh
# Tes regresi bug frame count_slots di selfhost/dzeckc.dzeck.
#
# Slot frame (g.slot) tidak pernah dipakai ulang selama satu
# fungsi, tetapi count_slots dulu memberi k_method/k_call/
# k_binary/k_pathcall hanya +2, padahal codegen mengalokasi
# push_str +3, insert Map heap +4, slice +6, pola variant
# +1 per payload, dan finish_call_args kids-6 slot untuk
# argumen stack (>6 argumen). Slack frame +32 menutup
# kekurangan itu hanya sampai ~36 push_str; 40 push_str
# double-free dan 100 push_str segfault.
#
# Program di bawah mengulang tiap bentuk alokasi yang dulu
# kurang terhitung jauh melewati slack, lalu memeriksa hasil
# persisnya (bukan hanya exit 0).
#
# Semua lewat rantai DZECK tanpa cc dari bibit bootstrap/
# (bisa ditimpa env DZECKC_DZECK/ASM_DZECK/LINK_DZECK, mis.
# compiler baru hasil bibit lama sebelum bibit diperbarui).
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
        echo "--- build.log ---"; cat "$TMP/build.log"
        echo "--- jalan.out ---"; cat "$TMP/jalan.out" 2>/dev/null
        echo "--- harap.out ---"; cat "$TMP/harap.out"
    fi
}

# ulang <berkas> <jumlah> <baris>: tambahkan baris sebanyak jumlah.
ulang() {
    _i=0
    while [ "$_i" -lt "$2" ]; do
        printf '%s\n' "$3" >>"$1"
        _i=$((_i + 1))
    done
}

# --- push_str: kasus reproduksi asli (100 segfault, 500 jauh) ---
for n in 100 500; do
    berkas="$TMP/push$n.dzeck"
    {
        echo 'fn main() {'
        echo '    let mut s: String = "";'
    } >"$berkas"
    ulang "$berkas" "$n" '    s.push_str("x");'
    {
        echo '    println(s.len());'
        echo '    println(s);'
        echo '}'
    } >>"$berkas"
    isi="$(printf '%*s' "$n" '' | tr ' ' 'x')"
    positif "push_str x$n dalam satu fungsi" "$berkas" "$n" "$isi"
done

# --- slice +6 slot per kemunculan (dulu tidak terhitung) ---
berkas="$TMP/slice100.dzeck"
{
    echo 'fn main() {'
    echo '    let v: Vec<i64> = [10, 20, 30, 40];'
    echo '    let mut total: i64 = 0;'
} >"$berkas"
ulang "$berkas" 100 '    total = total + v[1..3][0];'
{
    echo '    println(total);'
    echo '}'
} >>"$berkas"
positif "slice x100 dalam satu fungsi" "$berkas" "2000"

# --- insert Map heap +4 slot per kemunculan (dulu +2) ---
berkas="$TMP/insert100.dzeck"
{
    echo 'fn main() {'
    echo '    let mut m: Map<String, i64> = Map::new();'
} >"$berkas"
ulang "$berkas" 100 '    m.insert("kunci", 7);'
{
    echo '    println(m.get("kunci").unwrap_or(0));'
    echo '    println(m.len());'
    echo '}'
} >>"$berkas"
positif "insert Map heap x100 dalam satu fungsi" "$berkas" "7" "1"

# --- panggilan 9 argumen: finish_call_args +3 slot stack ---
berkas="$TMP/call100.dzeck"
{
    echo 'fn jumlah9(a: i64, b: i64, c: i64, d: i64, e: i64,'
    echo '           f: i64, g: i64, h: i64, i: i64) -> i64 {'
    echo '    return a + b + c + d + e + f + g + h + i;'
    echo '}'
    echo 'fn main() {'
    echo '    let mut total: i64 = 0;'
} >"$berkas"
ulang "$berkas" 100 '    total = jumlah9(total, 1, 1, 1, 1, 1, 1, 1, 1);'
{
    echo '    println(total);'
    echo '}'
} >>"$berkas"
positif "panggilan 9 argumen x100 dalam satu fungsi" "$berkas" "800"

# --- pola variant 8 payload: +1 slot per payload + binding ---
berkas="$TMP/match500.dzeck"
{
    echo 'enum Kotak { Isi(i64, i64, i64, i64, i64, i64, i64, i64), Kosong }'
    echo 'fn buat() -> Kotak { return Kotak::Isi(1, 2, 3, 4, 5, 6, 7, 8); }'
    echo 'fn main() {'
} >"$berkas"
ulang "$berkas" 500 \
    '    match buat() { Kotak::Isi(a, b, c, d, e, f, g, h) => println(h), Kotak::Kosong => println(0), };'
echo '}' >>"$berkas"
set --
_i=0
while [ "$_i" -lt 500 ]; do
    set -- "$@" "8"
    _i=$((_i + 1))
done
positif "match variant 8 payload x500 dalam satu fungsi" "$berkas" "$@"

echo "RINGKASAN PUSH-STR/FRAME: $LULUS/$TOTAL lulus"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
