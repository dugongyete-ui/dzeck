#!/bin/sh
# Tes batch compiler2 DZECK:
# - optimasi subset compiler (--opt/-O): lipat konstanta
#   integer/bool, cabang konstan, short-circuit konstan,
#   peephole; terukur dari jumlah baris instruksi assembly,
#   keluaran program wajib sama, penolakan semantik dan
#   panic pembagian nol tidak berubah;
# - sanitizer subset (--sanitize): cek batas Vec/String
#   (indeks + panjang), dereferensi null, double-free kotak
#   heap, laporan leak alokasi dzeck_rt_alloc; laporan
#   Indonesia, pelanggaran exit 102;
# - DWARF subset tools/dwarf.dzeck: .debug_abbrev/.debug_info/
#   .debug_line (CU + main + baris fn main) ditempel ke ELF
#   hasil linker, executable tetap jalan, tempelan kedua
#   ditolak.
#
# Compiler generasi-1 dibangun dari bibit bootstrap tanpa
# cache, lalu dipakai untuk semua kasus. Keluar non-nol
# bila ada satu pun yang gagal.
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

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"
DZECKC="$GEN1/dzeckc-dzeck"

# bangun <sumber> <nama> [flag compiler...]
bangun() {
    _sumber="$1"
    _nama="$2"
    shift 2
    "$DZECKC" "$@" "$_sumber" "$TMP/run/$_nama.s" \
        >"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    "$GEN1/asm-dzeck" "$TMP/run/$_nama.s" "$TMP/run/$_nama.o" \
        >>"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    "$GEN1/link-dzeck" "$TMP/run/$_nama.o" "$TMP/run/$_nama" \
        >>"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    return 0
}

# --- 1. Optimasi terukur pada contoh ---------------------------------
bangun examples/compiler2.dzeck biasa
catat "contoh compiler2 terkompilasi tanpa flag" $?
bangun examples/compiler2.dzeck opt --opt
catat "contoh compiler2 terkompilasi dengan --opt" $?
"$TMP/run/biasa" >"$TMP/run/biasa.out" 2>&1
KODE_BIASA=$?
"$TMP/run/opt" >"$TMP/run/opt.out" 2>&1
KODE_OPT=$?
[ "$KODE_BIASA" -eq 0 ] && [ "$KODE_OPT" -eq 0 ] \
    && cmp -s "$TMP/run/biasa.out" "$TMP/run/opt.out" \
    && mengandung "$TMP/run/opt.out" "61" \
    && mengandung "$TMP/run/opt.out" "cabang konstan"
catat "keluaran --opt sama dengan biasa (61/100/20/cabang)" $?
INS_BIASA="$(grep -c '^    ' "$TMP/run/biasa.s")"
INS_OPT="$(grep -c '^    ' "$TMP/run/opt.s")"
echo "instruksi assembly: biasa=$INS_BIASA opt=$INS_OPT"
[ "$INS_OPT" -lt "$INS_BIASA" ]
catat "assembly --opt lebih sedikit instruksi (terukur)" $?
mengandung "$TMP/run/opt.s" "mov rax, 20" \
    && mengandung "$TMP/run/opt.s" "mov rax, 56"
catat "konstanta (2+3)*4 dan 20+(10-4)*(3+3) terlipat" $?

# --- 2. Semantik optimasi tidak berubah ------------------------------
cat >"$TMP/run/semantik.dzeck" <<'EOF'
fn efek() -> bool {
    println("efek samping");
    return true;
}
fn main() {
    if false && efek() {
        println("tidak boleh tercetak");
    }
    if true || efek() {
        println("short-circuit ok");
    }
    while false {
        println("loop mati");
    }
    if 2 + 3 == 5 {
        println("lipat banding ok");
    } else {
        println("salah cabang");
    }
}
EOF
bangun "$TMP/run/semantik.dzeck" semantik --opt \
    && "$TMP/run/semantik" >"$TMP/run/semantik.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] \
    && mengandung "$TMP/run/semantik.out" "short-circuit ok" \
    && mengandung "$TMP/run/semantik.out" "lipat banding ok" \
    && ! mengandung "$TMP/run/semantik.out" "efek samping" \
    && ! mengandung "$TMP/run/semantik.out" "loop mati"
catat "short-circuit/cabang/while konstan setara semantik" $?

cat >"$TMP/run/bagi-nol.dzeck" <<'EOF'
fn main() {
    println(1 / 0);
}
EOF
bangun "$TMP/run/bagi-nol.dzeck" bagi-nol --opt
catat "pembagian nol konstan tidak dilipat saat kompilasi" $?
"$TMP/run/bagi-nol" >"$TMP/run/bagi-nol.out" 2>&1
KODE=$?
[ "$KODE" -ne 0 ]
catat "pembagian nol tetap gagal di runtime (bukan 0 diam-diam)" $?
bangun "$TMP/run/bagi-nol.dzeck" bagi-nol-san --sanitize \
    && "$TMP/run/bagi-nol-san" >"$TMP/run/bagi-nol-san.out" \
        2>"$TMP/run/bagi-nol-san.err"
KODE=$?
[ "$KODE" -eq 101 ] \
    && mengandung "$TMP/run/bagi-nol-san.err" \
        "pembagian dengan nol"
catat "sanitizer: pembagi nol jadi panic Indonesia exit 101" $?

cat >"$TMP/run/ditolak.dzeck" <<'EOF'
fn main() {
    if false {
        println(variabel_tidak_ada);
    } else {
        println("ok");
    }
}
EOF
"$DZECKC" --opt "$TMP/run/ditolak.dzeck" "$TMP/run/ditolak.s" \
    >"$TMP/run/ditolak.log" 2>&1
[ $? -ne 0 ]
catat "cek semantik tetap menolak cabang mati --opt" $?

"$DZECKC" --flag-ngawur examples/compiler2.dzeck \
    "$TMP/run/ngawur.s" >"$TMP/run/ngawur.log" 2>&1
KODE=$?
[ "$KODE" -eq 2 ] \
    && mengandung "$TMP/run/ngawur.log" "flag tidak dikenal"
catat "flag tidak dikenal ditolak exit 2" $?

# --- 3. Sanitizer ------------------------------------------------------
bangun examples/compiler2.dzeck san --sanitize
catat "contoh terkompilasi dengan --sanitize" $?
"$TMP/run/san" >"$TMP/run/san.out" 2>"$TMP/run/san.err"
KODE=$?
[ "$KODE" -eq 0 ] \
    && cmp -s "$TMP/run/biasa.out" "$TMP/run/san.out" \
    && mengandung "$TMP/run/san.err" \
        "sanitizer DZECK: tidak ada leak"
catat "program bersih: keluaran sama + laporan tidak ada leak" $?

cat >"$TMP/run/batas-vec.dzeck" <<'EOF'
fn main() {
    let v: Vec<i64> = [10, 20, 30];
    println(v[5]);
}
EOF
bangun "$TMP/run/batas-vec.dzeck" batas-vec --sanitize \
    && "$TMP/run/batas-vec" >"$TMP/run/batas-vec.out" \
        2>"$TMP/run/batas-vec.err"
KODE=$?
[ "$KODE" -eq 102 ] \
    && mengandung "$TMP/run/batas-vec.err" \
        "indeks 5 di luar batas (panjang 3)"
catat "cek batas Vec: laporan indeks+panjang, exit 102" $?

cat >"$TMP/run/batas-str.dzeck" <<'EOF'
fn main() {
    let s: String = "halo";
    println(s[9]);
}
EOF
bangun "$TMP/run/batas-str.dzeck" batas-str --sanitize \
    && "$TMP/run/batas-str" >"$TMP/run/batas-str.out" \
        2>"$TMP/run/batas-str.err"
KODE=$?
[ "$KODE" -eq 102 ] \
    && mengandung "$TMP/run/batas-str.err" \
        "indeks 9 di luar batas (panjang 4)"
catat "cek batas String: laporan indeks+panjang, exit 102" $?

cat >"$TMP/run/null.dzeck" <<'EOF'
fn main() {
    let p: *mut i64 = null;
    println(*p);
}
EOF
bangun "$TMP/run/null.dzeck" null --sanitize \
    && "$TMP/run/null" >"$TMP/run/null.out" 2>"$TMP/run/null.err"
KODE=$?
[ "$KODE" -eq 102 ] \
    && mengandung "$TMP/run/null.err" \
        "dereferensi pointer null"
catat "cek null: laporan Indonesia, exit 102" $?

cat >"$TMP/run/leak.dzeck" <<'EOF'
extern "C" {
    fn dzeck_rt_alloc(n: i64) -> *mut i64;
}
fn main() {
    let p: *mut i64 = dzeck_rt_alloc(4);
    println("alokasi sengaja tidak dibebaskan");
}
EOF
bangun "$TMP/run/leak.dzeck" leak --sanitize \
    && "$TMP/run/leak" >"$TMP/run/leak.out" 2>"$TMP/run/leak.err"
KODE=$?
[ "$KODE" -eq 0 ] \
    && mengandung "$TMP/run/leak.err" \
        "laporan leak: 1 alokasi heap belum dibebaskan"
catat "laporan leak: 1 alokasi belum dibebaskan" $?

cat >"$TMP/run/ganda.dzeck" <<'EOF'
extern "C" {
    fn dzeck_rt_alloc(n: i64) -> *mut i64;
    fn dzeck_san_free(p: *mut i64);
}
fn main() {
    let p: *mut i64 = dzeck_rt_alloc(2);
    dzeck_san_free(p);
    dzeck_san_free(p);
    println("tidak boleh tercetak");
}
EOF
bangun "$TMP/run/ganda.dzeck" ganda --sanitize \
    && "$TMP/run/ganda" >"$TMP/run/ganda.out" 2>"$TMP/run/ganda.err"
KODE=$?
[ "$KODE" -eq 102 ] \
    && mengandung "$TMP/run/ganda.err" "pembebasan ganda" \
    && ! mengandung "$TMP/run/ganda.out" "tidak boleh"
catat "double-free kotak heap terdeteksi, exit 102" $?

# --- 4. DWARF ----------------------------------------------------------
DZECKC_DZECK="$DZECKC" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" \
    sh scripts/rantai-dzeck.sh tools/dwarf.dzeck "$TMP/run/dwarf" \
    >"$TMP/run/dwarf-build.log" 2>&1
catat "tools/dwarf.dzeck terkompilasi rantai DZECK" $?
"$TMP/run/dwarf" "$TMP/run/biasa" examples/compiler2.dzeck \
    "$TMP/run/biasa.dbg" >"$TMP/run/dwarf.log" 2>&1
catat "dwarf menempelkan info debug ke ELF hasil linker" $?
"$TMP/run/biasa.dbg" >"$TMP/run/dbg.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && cmp -s "$TMP/run/biasa.out" "$TMP/run/dbg.out"
catat "executable ber-DWARF tetap jalan, keluaran sama" $?

BARIS_MAIN="$(grep -n '^fn main' examples/compiler2.dzeck \
    | cut -d: -f1)"
python3 - "$TMP/run/biasa.dbg" "$BARIS_MAIN" <<'PY'
import struct, sys
data = open(sys.argv[1], "rb").read()
baris_main = int(sys.argv[2])
assert data[:4] == b"\x7fELF"
shoff, = struct.unpack_from("<Q", data, 40)
shentsize, shnum, shstrndx = struct.unpack_from("<HHH", data, 58)
assert shentsize == 64 and shnum > 0
secs = []
for i in range(shnum):
    p = shoff + i * 64
    name, typ = struct.unpack_from("<II", data, p)
    flags, addr, off, size = struct.unpack_from("<QQQQ", data, p + 8)
    secs.append((name, typ, flags, addr, off, size))
shstr = secs[shstrndx]
def nama(off):
    mulai = shstr[4] + off
    akhir = data.index(b"\0", mulai)
    return data[mulai:akhir].decode()
by_name = {nama(s[0]): s for s in secs}
for wajib in (".debug_abbrev", ".debug_info", ".debug_line"):
    assert wajib in by_name, wajib
    assert by_name[wajib][2] == 0, "section debug harus non-alloc"
    assert by_name[wajib][5] > 0
info = data[by_name[".debug_info"][4]:
            by_name[".debug_info"][4] + by_name[".debug_info"][5]]
assert b"DZECK" in info and b"compiler2.dzeck" in info
assert b"main\0" in info
assert bytes([baris_main]) in info
line = data[by_name[".debug_line"][4]:
            by_name[".debug_line"][4] + by_name[".debug_line"][5]]
assert b"compiler2.dzeck" in line
print("section DWARF lengkap, main baris", baris_main)
PY
catat "section .debug_* ada, non-alloc, memuat main+baris" $?

if command -v readelf >/dev/null 2>&1; then
    readelf --debug-dump=info "$TMP/run/biasa.dbg" \
        >"$TMP/run/readelf-info.txt" 2>&1 \
        && readelf --debug-dump=decodedline "$TMP/run/biasa.dbg" \
            >"$TMP/run/readelf-line.txt" 2>&1
    KODE=$?
    [ "$KODE" -eq 0 ] \
        && mengandung "$TMP/run/readelf-info.txt" \
            "DW_TAG_compile_unit" \
        && mengandung "$TMP/run/readelf-info.txt" \
            "DW_TAG_subprogram" \
        && mengandung "$TMP/run/readelf-info.txt" \
            "DW_AT_decl_line   : $BARIS_MAIN" \
        && mengandung "$TMP/run/readelf-line.txt" \
            "compiler2.dzeck"
    catat "readelf membaca DWARF (CU + subprogram main)" $?
else
    echo "LEWAT: readelf tidak tersedia"
fi

"$TMP/run/dwarf" "$TMP/run/biasa.dbg" examples/compiler2.dzeck \
    "$TMP/run/biasa2.dbg" >"$TMP/run/dwarf2.log" 2>&1
KODE=$?
[ "$KODE" -eq 1 ] \
    && mengandung "$TMP/run/dwarf2.log" "sudah punya .debug_info"
catat "tempelan DWARF kedua ditolak" $?

echo "compiler2: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
