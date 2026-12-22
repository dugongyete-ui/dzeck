#!/bin/sh
# Bukti paritas penuh DZECK: rantai compiler+assembler+linker DZECK
# mengompilasi semua contoh resmi, website, tes negatif, stdlib,
# tools, dan membangun dirinya lagi (generasi kedua).
#
# Ayam-telur bootstrap, jujur: rantai DZECK butuh satu bibit awal.
#   PARITAS_AWAL=rust      bibit dari binary dzeckc Rust yang sudah ada
#                          (dipakai SEKALI di awal, sesudah itu murni DZECK)
#   PARITAS_AWAL=bootstrap bibit dari binary terlampir di bootstrap/
#   PARITAS_AWAL=auto      rust bila target/release/dzeckc ada,
#                          selain itu bootstrap/ (bawaan)
# Sesudah bibit, TIDAK ada cc dan TIDAK ada Rust yang dipakai:
# semua kompilasi lewat scripts/rantai-dzeck.sh
# (dzeckc-dzeck -> asm-dzeck -> link-dzeck).
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_WEBSITE=""
trap 'if [ -n "$PID_WEBSITE" ]; then kill "$PID_WEBSITE" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

LULUS=0
TOTAL=0
catat() {
    # catat <nama> <0=lulus|selain itu gagal>
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then
        LULUS=$((LULUS + 1))
        echo "LULUS: $1"
    else
        echo "GAGAL: $1"
    fi
}

GEN1="$TMP/gen1"
GEN2="$TMP/gen2"
mkdir -p "$GEN1" "$GEN2" "$TMP/run" "$TMP/neg"

# --- 1. Bibit awal ---------------------------------------------------
AWAL="${PARITAS_AWAL:-auto}"
if [ "$AWAL" = "auto" ]; then
    if [ -x "./target/release/dzeckc" ]; then
        AWAL="rust"
    elif [ -x "./bootstrap/dzeckc-dzeck" ]; then
        AWAL="bootstrap"
    else
        AWAL="tidak-ada"
    fi
fi

case "$AWAL" in
    rust)
        echo "Bibit awal: binary dzeckc Rust (./target/release/dzeckc), dipakai sekali"
        ./target/release/dzeckc selfhost/dzeckc.dzeck -o "$GEN1/dzeckc-dzeck" >"$TMP/bibit.log" 2>&1 &&
        ./target/release/dzeckc tools/asm.dzeck -o "$GEN1/asm-dzeck" >>"$TMP/bibit.log" 2>&1 &&
        ./target/release/dzeckc tools/link.dzeck -o "$GEN1/link-dzeck" >>"$TMP/bibit.log" 2>&1
        catat "bibit awal dari Rust: dzeckc-dzeck+asm+link terbangun" $?
        ;;
    bootstrap)
        echo "Bibit awal: binary terlampir di bootstrap/ (tanpa Rust, tanpa cc)"
        if [ -f bootstrap/SHA256SUMS ]; then
            (cd bootstrap && sha256sum -c SHA256SUMS) >"$TMP/bibit.log" 2>&1
            catat "hash bibit bootstrap/ cocok SHA256SUMS" $?
        fi
        cp bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/" >>"$TMP/bibit.log" 2>&1 &&
        chmod +x "$GEN1/dzeckc-dzeck" "$GEN1/asm-dzeck" "$GEN1/link-dzeck"
        catat "bibit awal dari bootstrap/: dzeckc-dzeck+asm+link tersalin" $?
        ;;
    *)
        echo "GAGAL: tidak ada bibit awal (target/release/dzeckc maupun bootstrap/)" >&2
        catat "bibit awal tersedia" 1
        echo "RINGKASAN PARITAS: $LULUS/$TOTAL lulus"
        exit 1
        ;;
esac

rantai1() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- 2. Semua contoh resmi lewat rantai murni DZECK ------------------
CONTOH="alur_kendali aritmetika berkas closure_async concurrency ffi_c \
ffi_lengkap fungsi hello jembatan_runtime koleksi ownership showcase \
showcase_fase4 struct_enum target_wasm_arm tipe_dan_string"
for nama in $CONTOH; do
    if rantai1 "examples/$nama.dzeck" "$TMP/run/$nama" >"$TMP/run/$nama.build.log" 2>&1; then
        (cd "$TMP/run" && timeout 20 "./$nama" >"$nama.out" 2>&1)
        rc=$?
        if [ $rc -eq 0 ] && [ -s "$TMP/run/$nama.out" ]; then
            catat "contoh $nama: rantai DZECK + jalan (exit 0)" 0
        else
            catat "contoh $nama: rantai DZECK + jalan (exit $rc)" 1
            tail -n 5 "$TMP/run/$nama.out" 2>/dev/null
        fi
    else
        catat "contoh $nama: rantai DZECK" 1
        tail -n 5 "$TMP/run/$nama.build.log"
    fi
done

# Contoh modul multi-berkas
if rantai1 "examples/modul/utama.dzeck" "$TMP/run/utama" >"$TMP/run/utama.build.log" 2>&1 &&
   (cd "$TMP/run" && timeout 20 ./utama >utama.out 2>&1) && [ -s "$TMP/run/utama.out" ]; then
    catat "contoh modul/utama: rantai DZECK + jalan (exit 0)" 0
else
    catat "contoh modul/utama: rantai DZECK + jalan" 1
    tail -n 5 "$TMP/run/utama.build.log" 2>/dev/null
fi

# --- 3. Website lewat rantai murni + curl ----------------------------
if rantai1 "examples/website.dzeck" "$TMP/run/website" >"$TMP/run/website.build.log" 2>&1; then
    "$TMP/run/website" >"$TMP/run/website.log" 2>&1 &
    PID_WEBSITE=$!
    ok=1
    i=0
    while [ $i -lt 30 ]; do
        if curl -sf "http://localhost:8080/" >"$TMP/run/root.html" 2>/dev/null; then
            ok=0
            break
        fi
        i=$((i + 1))
        sleep 0.5
    done
    if [ $ok -eq 0 ] &&
       grep -q "Halo dari DZECK" "$TMP/run/root.html" &&
       curl -sf "http://localhost:8080/api/halo" | grep -q "Halo dari DZECK" &&
       curl -sf "http://localhost:8080/tentang" | grep -q "Tentang DZECK"; then
        catat "website: rantai DZECK + curl /, /api/halo, /tentang" 0
    else
        catat "website: rantai DZECK + curl /, /api/halo, /tentang" 1
        tail -n 5 "$TMP/run/website.log" 2>/dev/null
    fi
    kill "$PID_WEBSITE" 2>/dev/null || true
    PID_WEBSITE=""
else
    catat "website: rantai DZECK" 1
    tail -n 5 "$TMP/run/website.build.log"
fi

# --- 4. Tes negatif semantik/ownership -------------------------------
negatif() {
    # negatif <nama> <kode-E> ; sumber dari stdin
    berkas="$TMP/neg/$1.dzeck"
    cat >"$berkas"
    rm -f "$berkas.s"
    "$GEN1/dzeckc-dzeck" "$berkas" "$berkas.s" >"$TMP/neg/$1.log" 2>&1
    rc=$?
    if [ $rc -ne 0 ] && grep -q "error\[$2\]" "$TMP/neg/$1.log" && [ ! -f "$berkas.s" ]; then
        catat "negatif $1: ditolak $2 exit $rc tanpa assembly" 0
    else
        catat "negatif $1: ditolak $2 (exit $rc)" 1
        cat "$TMP/neg/$1.log"
    fi
}

negatif variabel-tidak-ada E0201 <<'EOF'
fn main() { println(tidak_ada); }
EOF
negatif let-immutable E0206 <<'EOF'
fn main() { let x: i64 = 1; x = 2; println(x); }
EOF
negatif tipe-argumen E0205 <<'EOF'
fn f(n: i64) -> i64 { return n; }
fn main() { println(f("halo")); }
EOF
negatif kondisi-bukan-bool E0205 <<'EOF'
fn main() { if 42 { println(1); } }
EOF
negatif use-after-move E0501 <<'EOF'
fn ambil(s: String) {}
fn main() { let s: String = "halo"; ambil(s); println(s); }
EOF
negatif konflik-mut E0502 <<'EOF'
fn main() { let mut s: String = "halo"; let a: &mut String = &mut s; let b: &mut String = &mut s; println(a); println(b); }
EOF
negatif match-belum-lengkap E0217 <<'EOF'
enum Warna { Merah, Hijau, Biru }
fn main() { let w: Warna = Warna::Merah; match w { Warna::Merah => println(1), } }
EOF
negatif main-hilang E0214 <<'EOF'
fn bukan_main() { println(1); }
EOF

# --- 5. Stdlib kode .dzeck -------------------------------------------
cat >"$TMP/uji-stdlib.dzeck" <<'EOF'
use stdlib::teks;
use stdlib::daftar;
use stdlib::matematika;
fn main() {
    let s: String = "DZECK";
    println(teks::balik(&s));
    let v: Vec<i64> = [10, 20, 12];
    println(daftar::jumlah(&v));
    println(matematika::faktorial(5));
    println(matematika::fib(15));
}
EOF
if rantai1 "$TMP/uji-stdlib.dzeck" "$TMP/run/uji-stdlib" >"$TMP/run/stdlib.build.log" 2>&1 &&
   "$TMP/run/uji-stdlib" >"$TMP/run/stdlib.out" 2>&1 &&
   grep -qx "KCEZD" "$TMP/run/stdlib.out" &&
   grep -qx "42" "$TMP/run/stdlib.out" &&
   grep -qx "120" "$TMP/run/stdlib.out" &&
   grep -qx "610" "$TMP/run/stdlib.out"; then
    catat "stdlib .dzeck: teks::balik, daftar::jumlah, matematika::faktorial/fib" 0
else
    catat "stdlib .dzeck: teks/daftar/matematika" 1
    cat "$TMP/run/stdlib.out" 2>/dev/null
    tail -n 5 "$TMP/run/stdlib.build.log" 2>/dev/null
fi

# --- 6. Tools fmt/pkg/lsp dalam DZECK --------------------------------
for alat in fmt pkg lsp; do
    if rantai1 "tools/$alat.dzeck" "$TMP/run/$alat-dzeck" >"$TMP/run/$alat.build.log" 2>&1; then
        catat "tools $alat.dzeck: rantai DZECK terbangun" 0
    else
        catat "tools $alat.dzeck: rantai DZECK" 1
        tail -n 5 "$TMP/run/$alat.build.log"
    fi
done

printf 'fn main() {\nprintln(42);\n}\n' >"$TMP/jelek.dzeck"
if "$TMP/run/fmt-dzeck" "$TMP/jelek.dzeck" >"$TMP/rapi.dzeck" 2>&1 &&
   grep -qx "    println(42);" "$TMP/rapi.dzeck" &&
   "$TMP/run/fmt-dzeck" "$TMP/rapi.dzeck" >"$TMP/rapi2.dzeck" 2>&1 &&
   cmp -s "$TMP/rapi.dzeck" "$TMP/rapi2.dzeck"; then
    catat "tools fmt: indentasi benar dan idempoten" 0
else
    catat "tools fmt: indentasi benar dan idempoten" 1
fi

mkdir -p "$TMP/pkgtest"
if (cd "$TMP/pkgtest" && "$TMP/run/pkg-dzeck" new uji-pkg >new.log 2>&1) &&
   [ -f "$TMP/pkgtest/uji-pkg/dzeck.toml" ] &&
   [ -f "$TMP/pkgtest/uji-pkg/src/main.dzeck" ] &&
   (cd "$TMP/pkgtest/uji-pkg" && "$TMP/run/pkg-dzeck" add matematika 1.0.0 >add.log 2>&1 &&
    "$TMP/run/pkg-dzeck" list >list.log 2>&1) &&
   grep -q 'matematika = "1.0.0"' "$TMP/pkgtest/uji-pkg/list.log"; then
    catat "tools pkg: new + add + list" 0
else
    catat "tools pkg: new + add + list" 1
fi

if python3 - "$TMP/run/lsp-dzeck" >"$TMP/lsp.out" 2>&1 <<'PYEOF'
import json, subprocess, sys
def msg(o):
    b = json.dumps(o).encode()
    return b"Content-Length: %d\r\n\r\n" % len(b) + b
data = b"".join([
    msg({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}}),
    msg({"jsonrpc": "2.0", "method": "textDocument/didOpen",
         "params": {"textDocument": {"uri": "file:///uji.dzeck",
                                      "text": "fn main() { println(42); }"}}}),
    msg({"jsonrpc": "2.0", "id": 2, "method": "shutdown", "params": None}),
    msg({"jsonrpc": "2.0", "method": "exit"}),
])
p = subprocess.run([sys.argv[1]], input=data, capture_output=True, timeout=15)
sys.stdout.write(p.stdout.decode())
sys.exit(p.returncode)
PYEOF
then
    if grep -q "capabilities" "$TMP/lsp.out" &&
       grep -q "publishDiagnostics" "$TMP/lsp.out" &&
       grep -q '"result":null' "$TMP/lsp.out"; then
        catat "tools lsp: initialize + publishDiagnostics + shutdown" 0
    else
        catat "tools lsp: initialize + publishDiagnostics + shutdown" 1
        cat "$TMP/lsp.out"
    fi
else
    catat "tools lsp: initialize + publishDiagnostics + shutdown" 1
    cat "$TMP/lsp.out" 2>/dev/null
fi

# --- 7. Generasi kedua: rantai membangun dirinya lagi -----------------
if rantai1 selfhost/dzeckc.dzeck "$GEN2/dzeckc-dzeck" >"$TMP/gen2.log" 2>&1 &&
   rantai1 tools/asm.dzeck "$GEN2/asm-dzeck" >>"$TMP/gen2.log" 2>&1 &&
   rantai1 tools/link.dzeck "$GEN2/link-dzeck" >>"$TMP/gen2.log" 2>&1; then
    catat "generasi kedua: rantai DZECK membangun dzeckc+asm+link lagi" 0
else
    catat "generasi kedua: rantai DZECK membangun dirinya" 1
    tail -n 5 "$TMP/gen2.log"
fi

"$GEN1/dzeckc-dzeck" selfhost/dzeckc.dzeck "$TMP/gen1.s" >"$TMP/gen1s.log" 2>&1
rc1=$?
"$GEN2/dzeckc-dzeck" selfhost/dzeckc.dzeck "$TMP/gen2.s" >"$TMP/gen2s.log" 2>&1
rc2=$?
if [ $rc1 -eq 0 ] && [ $rc2 -eq 0 ] && cmp -s "$TMP/gen1.s" "$TMP/gen2.s"; then
    catat "generasi kedua: assembly selfhost gen1=gen2 identik ($(wc -c <"$TMP/gen1.s") byte)" 0
else
    catat "generasi kedua: assembly selfhost gen1=gen2 identik" 1
fi

if DZECKC_DZECK="$GEN2/dzeckc-dzeck" ASM_DZECK="$GEN2/asm-dzeck" \
   LINK_DZECK="$GEN2/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
   sh scripts/rantai-dzeck.sh examples/hello.dzeck "$GEN2/hello" >"$TMP/gen2hello.log" 2>&1 &&
   "$GEN2/hello" >"$TMP/gen2hello.out" 2>&1 &&
   grep -q "Hello from DZECK" "$TMP/gen2hello.out"; then
    catat "generasi kedua: rantai gen2 mengompilasi hello dan jalan" 0
else
    catat "generasi kedua: rantai gen2 mengompilasi hello" 1
    tail -n 5 "$TMP/gen2hello.log" 2>/dev/null
fi

echo "RINGKASAN PARITAS: $LULUS/$TOTAL lulus (bibit awal: $AWAL; sesudahnya rantai DZECK murni tanpa cc/Rust)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
