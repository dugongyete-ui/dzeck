#!/bin/sh
# Tes Batch E Support All lanjutan: frontend subset TypeScript,
# Kotlin, Swift, Dart (total 12 bahasa bersama batch 4), jembatan
# runtime Ruby/PHP (stdlib/jembatan.dzeck), dan katalog
# kompatibilitas yang jujur.
#
# Bukti frontend: contoh diterjemahkan tools/frontend.dzeck
# (dibangun rantai DZECK dari bibit bootstrap/), hasil DZECK-nya
# dikompilasi rantai yang sama, dijalankan, keluaran persis.
# Konstruksi di luar subset harus ditolak exit non-nol dengan
# pesan Indonesia + nomor baris.
#
# Jembatan Ruby/PHP: bila interpreter ruby/php ada di PATH,
# hasil eval nyata wajib benar; bila tidak ada, hasil kosong +
# runtime_daftar false adalah bukti jujur "belum terbukti"
# (tidak ada instalasi besar hanya untuk tes ini).
#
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

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"

bangun() {
    sh scripts/rantai-dzeck.sh "$1" "$2" >"$TMP/bangun.log" 2>&1
}

bangun tools/frontend.dzeck "$TMP/frontend"
catat "tools/frontend.dzeck terbangun rantai DZECK dari bibit" $?

uji_frontend() {
    # $1 bahasa, $2 masukan, $3 nama, $4 berkas diharapkan
    if "$TMP/frontend" "$1" "$2" "$TMP/frontend_$3.dzeck" \
            >"$TMP/frontend.log" 2>&1 \
        && bangun "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3" \
        && "$TMP/frontend_$3" >"$TMP/frontend_$3.out" \
        && cmp -s "$4" "$TMP/frontend_$3.out"; then
        return 0
    fi
    cat "$TMP/frontend.log" "$TMP/bangun.log" 2>/dev/null
    cat "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3.out" 2>/dev/null
    return 1
}

# --- Contoh resmi empat bahasa baru ----------------------------------
printf '610\n45\n3\nhalo typescript\n' >"$TMP/ts.diharapkan"
uji_frontend ts examples/frontend/fib.ts ts "$TMP/ts.diharapkan"
catat "frontend ts fib.ts (anotasi/for/while/console.log) -> jalan" $?
printf '610\n45\n3\nhalo kotlin\n' >"$TMP/kotlin.diharapkan"
uji_frontend kotlin examples/frontend/fib.kt kotlin \
    "$TMP/kotlin.diharapkan"
catat "frontend kotlin fib.kt (fun/for until/while/println) -> jalan" $?
printf '610\n45\n3\nhalo swift\n' >"$TMP/swift.diharapkan"
uji_frontend swift examples/frontend/fib.swift swift \
    "$TMP/swift.diharapkan"
catat "frontend swift fib.swift (func _/for ..</while/print) -> jalan" $?
printf '610\n45\n3\nhalo dart\n' >"$TMP/dart.diharapkan"
uji_frontend dart examples/frontend/fib.dart dart \
    "$TMP/dart.diharapkan"
catat "frontend dart fib.dart (int/void main/for/while/print) -> jalan" $?
uji_frontend typescript examples/frontend/fib.ts ts_alias \
    "$TMP/ts.diharapkan"
catat "frontend alias typescript = ts" $?

# --- Probe positif per bahasa baru -----------------------------------
cat >"$TMP/probe.ts" <<'EOF'
function sapa(nama: string): string {
    return "halo " + nama;
}
let d: number = 1.5;
let b: boolean = true;
if (b) {
    console.log(sapa("typescript"));
} else if (d > 2.0) {
    console.log(0);
} else {
    console.log(1);
}
console.log(d);
EOF
printf 'halo typescript\n1.5\n' >"$TMP/probe_ts.diharapkan"
uji_frontend ts "$TMP/probe.ts" probe_ts "$TMP/probe_ts.diharapkan"
catat "frontend ts String/boolean/number desimal/else-if" $?

cat >"$TMP/probe.kt" <<'EOF'
fun sapa(nama: String): String {
    return "halo " + nama
}
fun main() {
    val d: Double = 1.5
    var total = 0
    for (i in 0..2) {
        total += i
    }
    if (total == 3) {
        println(sapa("kotlin"))
    } else {
        println(0)
    }
    println(total)
    println(d)
}
EOF
printf 'halo kotlin\n3\n1.5\n' >"$TMP/probe_kotlin.diharapkan"
uji_frontend kotlin "$TMP/probe.kt" probe_kotlin \
    "$TMP/probe_kotlin.diharapkan"
catat "frontend kotlin String/val Double/for inklusif .." $?

cat >"$TMP/probe.swift" <<'EOF'
func sapa(_ nama: String) -> String {
    return "halo " + nama
}
let d: Double = 1.5
var total = 0
for i in 0...2 {
    total += i
}
if total == 3 {
    print(sapa("swift"))
} else {
    print(0)
}
print(total)
print(d)
EOF
printf 'halo swift\n3\n1.5\n' >"$TMP/probe_swift.diharapkan"
uji_frontend swift "$TMP/probe.swift" probe_swift \
    "$TMP/probe_swift.diharapkan"
catat "frontend swift String/let Double/for inklusif ..." $?

cat >"$TMP/probe.dart" <<'EOF'
String sapa(String nama) {
    return "halo " + nama;
}
void main() {
    double d = 1.5;
    bool b = true;
    if (b) {
        print(sapa("dart"));
    } else {
        print(0);
    }
    print(d);
}
EOF
printf 'halo dart\n1.5\n' >"$TMP/probe_dart.diharapkan"
uji_frontend dart "$TMP/probe.dart" probe_dart \
    "$TMP/probe_dart.diharapkan"
catat "frontend dart String/double/bool bertipe" $?

# --- Di luar subset ditolak (exit non-nol, Indonesia + baris) --------
tolak() {
    # $1 bahasa, $2 berkas
    if "$TMP/frontend" "$1" "$2" "$TMP/tolak.dzeck" \
            >"$TMP/tolak.log" 2>&1; then
        return 1
    fi
    grep -q "baris [0-9]" "$TMP/tolak.log" \
        && grep -q "belum didukung\|tidak valid\|wajib" \
            "$TMP/tolak.log"
}
printf 'interface Titik { x: number }\nconsole.log(1);\n' \
    >"$TMP/buruk.ts"
tolak ts "$TMP/buruk.ts"
catat "frontend ts menolak interface (pesan Indonesia + baris)" $?
printf 'data class Titik(val x: Int)\nfun main() {}\n' \
    >"$TMP/buruk.kt"
tolak kotlin "$TMP/buruk.kt"
catat "frontend kotlin menolak data class" $?
printf 'struct Titik { var x: Int }\nprint(1)\n' >"$TMP/buruk.swift"
tolak swift "$TMP/buruk.swift"
catat "frontend swift menolak struct" $?
printf 'class Titik { int x = 1; }\nvoid main() {}\n' \
    >"$TMP/buruk.dart"
tolak dart "$TMP/buruk.dart"
catat "frontend dart menolak class" $?
printf 'fun main() {\n    val x = 1\n    println("x=$x")\n}\n' \
    >"$TMP/buruk2.kt"
tolak kotlin "$TMP/buruk2.kt"
catat "frontend kotlin menolak interpolasi string" $?
printf 'let x: Int? = 1\nprint(x)\n' >"$TMP/buruk2.swift"
tolak swift "$TMP/buruk2.swift"
catat "frontend swift menolak tipe nullable Int?" $?

# --- Jembatan runtime Ruby/PHP ---------------------------------------
if bangun examples/jembatan_runtime3.dzeck "$TMP/jembatan3" \
        && "$TMP/jembatan3" >"$TMP/jembatan3.out" 2>&1; then
    cat "$TMP/jembatan3.out"
    if command -v ruby >/dev/null 2>&1; then
        grep -qx 'ruby: 42' "$TMP/jembatan3.out" \
            && grep -qx 'ruby arg: HALO DZECK' \
                "$TMP/jembatan3.out" \
            && grep -qx 'ruby json: \[1,2,3\]' \
                "$TMP/jembatan3.out" \
            && grep -qx 'runtime_eval ruby: 9' \
                "$TMP/jembatan3.out"
        catat "jembatan ruby_eval/arg/json + runtime_eval jalan" $?
    else
        echo "CATATAN: ruby tidak ada di PATH; jembatan Ruby" \
            "belum terbukti runtime (hasil kosong jujur)"
        grep -qx 'ruby kosong: true' "$TMP/jembatan3.out" \
            && grep -q 'ruby=false' "$TMP/jembatan3.out"
        catat "jembatan ruby tanpa interpreter: kosong + false" $?
    fi
    if command -v php >/dev/null 2>&1; then
        grep -qx 'php: 42' "$TMP/jembatan3.out" \
            && grep -qx 'php arg: HALO DZECK' \
                "$TMP/jembatan3.out" \
            && grep -qx 'php json: \[1,2,3\]' \
                "$TMP/jembatan3.out" \
            && grep -qx 'runtime_eval php: 9' \
                "$TMP/jembatan3.out"
        catat "jembatan php_eval/arg/json + runtime_eval jalan" $?
    else
        echo "CATATAN: php tidak ada di PATH; jembatan PHP" \
            "belum terbukti runtime (hasil kosong jujur)"
        grep -qx 'php kosong: true' "$TMP/jembatan3.out" \
            && grep -q 'php=false' "$TMP/jembatan3.out"
        catat "jembatan php tanpa interpreter: kosong + false" $?
    fi
else
    cat "$TMP/bangun.log" "$TMP/jembatan3.out" 2>/dev/null
    catat "jembatan ruby_eval/arg/json + runtime_eval" 1
    catat "jembatan php_eval/arg/json + runtime_eval" 1
fi

# --- Katalog jujur -----------------------------------------------------
grep -q 'terbukti subset (12 bahasa)' \
        docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'TypeScript' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'Kotlin' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'Swift' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'Dart' docs/KATALOG_KOMPATIBILITAS.md \
    && grep -q 'bukan.*280 bahasa jalan\|tidak.*280.*jalan' \
        docs/KATALOG_KOMPATIBILITAS.md
catat "katalog kompatibilitas 12 frontend subset, status jujur" $?

echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
