#!/bin/sh
# Tes dzeck doctor + dzeck info (P1.3): rantai, hash bibit,
# stdlib, templates, pustaka sistem, port, struktur proyek.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"
export DZECK_TEMPLATES="$AKAR/templates"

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

if sh scripts/rantai-dzeck.sh tools/buat.dzeck "$TMP/dzeck" \
        >"$TMP/bangun-cli.log" 2>&1; then
    catat "cli: dzeck terbangun" 0
else
    catat "cli: dzeck terbangun" 1
    tail -n 5 "$TMP/bangun-cli.log"
    echo "RINGKASAN DOCTOR: $LULUS/$TOTAL lulus"
    exit 1
fi
DZECK="$TMP/dzeck"
cd "$TMP" || exit 1
"$DZECK" new situs-saya >/dev/null 2>&1
mkdir -p satu-berkas
printf 'fn main() { println("halo"); }\n' > satu-berkas/main.dzeck

# --- doctor proyek app/ ---
OK=0
"$DZECK" doctor situs-saya >doctor.log 2>&1 || OK=1
grep -q "✓ rantai dzeckc-dzeck" doctor.log || OK=1
grep -q "✓ rantai asm-dzeck" doctor.log || OK=1
grep -q "✓ rantai link-dzeck" doctor.log || OK=1
catat "doctor: rantai dzeckc/asm/link ketemu" $OK

OK=0
grep -q "hash bibit cocok SHA256SUMS" doctor.log || OK=1
catat "doctor: hash bibit vs SHA256SUMS" $OK

OK=0
grep -qE "✓ stdlib: .* \([0-9]+ modul\)" doctor.log || OK=1
grep -q "✓ templates:" doctor.log || OK=1
catat "doctor: stdlib + templates ketemu" $OK

OK=0
grep -q "✓ libz.so.1" doctor.log || OK=1
grep -q "✓ libssl.so.3" doctor.log || OK=1
grep -q "✓ libsqlite3.so.0" doctor.log || OK=1
catat "doctor: libz/libssl/sqlite terdeteksi" $OK

OK=0
grep -q "port 3000" doctor.log || OK=1
grep -q "struktur app/" doctor.log || OK=1
grep -q "semua pemeriksaan lulus" doctor.log || OK=1
catat "doctor: port 3000 + proyek app/ + lulus" $OK

# --- info app/ + satu berkas ---
OK=0
"$DZECK" info situs-saya >info.log 2>&1 || OK=1
grep -q "dzeck 2.2.0" info.log || OK=1
grep -q "target:" info.log || OK=1
grep -q "struktur: app/" info.log || OK=1
grep -qE "rute: [0-9]+ terdeteksi" info.log || OK=1
grep -q "GET /api/halo" info.log || OK=1
catat "info: versi/target/struktur app/rute" $OK

OK=0
"$DZECK" info satu-berkas >info-satu.log 2>&1 || OK=1
grep -q "satu berkas main.dzeck" info-satu.log || OK=1
"$DZECK" doctor satu-berkas >doctor-satu.log 2>&1 || OK=1
grep -q "satu berkas main.dzeck" doctor-satu.log || OK=1
catat "info+doctor: proyek satu berkas lama dikenali" $OK

# --- bukan proyek: peringatan, bukan crash ---
mkdir -p kosong
OK=0
"$DZECK" doctor kosong >doctor-kosong.log 2>&1 || OK=1
grep -q "bukan folder proyek" doctor-kosong.log || OK=1
"$DZECK" info kosong >info-kosong.log 2>&1 || OK=1
grep -q "bukan proyek DZECK" info-kosong.log || OK=1
catat "doctor+info: folder bukan proyek diperingatkan" $OK

echo "RINGKASAN DOCTOR: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
