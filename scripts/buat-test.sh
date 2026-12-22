#!/bin/sh
# Tes pengalaman create-next-app DZECK: dzeck new/dev/bangun.
# Dari nol di folder sementara: bangun CLI dzeck dari
# tools/buat.dzeck lewat rantai bootstrap, buat proyek
# website/blog/toko/game-ular (bawaan website umum bersih),
# tolak nama/template salah + folder yang sudah ada,
# dzeck dev website ->
# Preview URL tercetak + curl UI/API, ubah main.dzeck ->
# bangun ulang otomatis, dzeck bangun website -> curl.
# Port bisa dioverride: BUAT_PORT.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
DEV_PID=""
trap 'if [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
PORT="${BUAT_PORT:-18331}"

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

# --- 0. CLI dzeck dibangun dari tools/buat.dzeck ------------------
if sh scripts/rantai-dzeck.sh tools/buat.dzeck "$TMP/dzeck" \
        >"$TMP/bangun-cli.log" 2>&1 \
        && "$TMP/dzeck" --help | grep -q "dzeck new" \
        && "$TMP/dzeck" template | grep -q "website"; then
    catat "cli: dzeck --help + daftar template" 0
else
    catat "cli: dzeck --help + daftar template" 1
    tail -n 5 "$TMP/bangun-cli.log"
fi
DZECK="$TMP/dzeck"
# Proyek app/ butuh alat kerangka di samping dzeck.
sh "$AKAR/scripts/rantai-dzeck.sh" "$AKAR/tools/kerangka.dzeck" \
    "$TMP/kerangka" >"$TMP/bangun-kerangka.log" 2>&1 \
    || { cat "$TMP/bangun-kerangka.log"; exit 1; }
cd "$TMP" || exit 1

# --- 1. dzeck new semua template utama ----------------------------
OK=0
for t in website blog toko game-ular; do
    if "$DZECK" new "proyek-$t" "$t" >"new-$t.log" 2>&1 \
            && { [ -f "proyek-$t/main.dzeck" ] \
                || [ -f "proyek-$t/app/page.dzeck" ]; } \
            && [ -f "proyek-$t/README.md" ] \
            && grep -q "template = \"$t\"" "proyek-$t/dzeck.toml"; then
        :
    else
        OK=1
        echo "  new $t gagal:"; tail -n 3 "new-$t.log"
    fi
done
# Bawaan tanpa template = website struktur app/ terpecah
# seperti Next.js (page/layout/api-route + dzeck.toml,
# TANPA main.dzeck); alias game = game-ular.
"$DZECK" new proyek-bawaan >new-bawaan.log 2>&1 \
    && grep -q 'template = "website"' proyek-bawaan/dzeck.toml \
    && [ -f proyek-bawaan/app/page.dzeck ] \
    && [ -f proyek-bawaan/app/layout.dzeck ] \
    && [ -f proyek-bawaan/app/api/route.dzeck ] \
    && [ ! -e proyek-bawaan/main.dzeck ] \
    || OK=1
catat "new: website app/ terpecah + blog/toko/game + bawaan" $OK

# --- 2. Penolakan --------------------------------------------------
OK=0
"$DZECK" new proyek-website website >tolak1.log 2>&1 && OK=1
grep -q "sudah ada" tolak1.log || OK=1
"$DZECK" new proyek-x template-ngawur >tolak2.log 2>&1 && OK=1
grep -q "tidak dikenal" tolak2.log || OK=1
"$DZECK" new "../jahat" website >tolak3.log 2>&1 && OK=1
grep -q "tidak valid" tolak3.log || OK=1
[ ! -e proyek-x ] || OK=1
catat "new: folder ada/template salah/nama jahat ditolak" $OK

# --- 3. dzeck dev website: Preview + curl --------------------------
(cd proyek-website && exec "$DZECK" dev "$PORT") \
    >dev.log 2>&1 &
DEV_PID=$!
COBA=0
SEHAT=""
while [ "$COBA" -lt 100 ]; do
    SEHAT="$(curl -sf "http://127.0.0.1:$PORT/api/halo" 2>/dev/null || true)"
    [ -n "$SEHAT" ] && break
    COBA=$((COBA + 1))
    sleep 0.2
done
COBA=0
while [ "$COBA" -lt 50 ] \
        && ! grep -qx "Preview: http://localhost:$PORT" dev.log; do
    COBA=$((COBA + 1))
    sleep 0.2
done
UI="$(curl -sf "http://127.0.0.1:$PORT/" || true)"
JAWAB="$(curl -sf "http://127.0.0.1:$PORT/api/sapa?nama=Budi" || true)"
if grep -qx "Preview: http://localhost:$PORT" dev.log \
        && echo "$SEHAT" | grep -q "Halo dari DZECK" \
        && echo "$UI" | grep -q "website DZECK" \
        && echo "$JAWAB" | grep -q "Budi"; then
    catat "dev website: Preview URL + halaman + API" 0
else
    catat "dev website: Preview URL + halaman + API" 1
    tail -n 5 dev.log; echo "health=$SEHAT jawab=$JAWAB"
fi

# --- 4. Ubah app/page.dzeck -> bangun ulang otomatis -------------------
sed -i 's/website DZECK saya/website DZECK Berubah/' proyek-website/app/page.dzeck
COBA=0
BERUBAH=""
while [ "$COBA" -lt 300 ]; do
    BERUBAH="$(curl -sf "http://127.0.0.1:$PORT/" 2>/dev/null || true)"
    if echo "$BERUBAH" | grep -q "website DZECK Berubah" \
            && grep -q "hot reload selesai" dev.log; then
        break
    fi
    COBA=$((COBA + 1))
    sleep 0.2
done
if echo "$BERUBAH" | grep -q "website DZECK Berubah" \
        && grep -q "hot reload selesai" dev.log; then
    catat "dev: ubah app/page.dzeck -> bangun ulang + hot reload" 0
else
    catat "dev: ubah app/page.dzeck -> bangun ulang + hot reload" 1
    tail -n 5 dev.log
fi
kill "$DEV_PID" 2>/dev/null || true
sleep 1
DEV_PID=""
if curl -sf -m 2 "http://127.0.0.1:$PORT/api/halo" >/dev/null 2>&1; then
    catat "dev: Ctrl-C/kill menghentikan server anak" 1
else
    catat "dev: Ctrl-C/kill menghentikan server anak" 0
fi

# --- 5. dzeck bangun blog -> executable + curl ------------------
PORT2=$((PORT + 1))
if "$DZECK" bangun proyek-blog >bangun.log 2>&1 \
        && [ -x proyek-blog/proyek-blog ]; then
    ./proyek-blog/proyek-blog "$PORT2" >website.log 2>&1 &
    DEV_PID=$!
    COBA=0
    HALAMAN=""
    while [ "$COBA" -lt 50 ]; do
        HALAMAN="$(curl -sf "http://127.0.0.1:$PORT2/" 2>/dev/null || true)"
        [ -n "$HALAMAN" ] && break
        COBA=$((COBA + 1))
        sleep 0.2
    done
    API="$(curl -sf "http://127.0.0.1:$PORT2/api/artikel" || true)"
    kill "$DEV_PID" 2>/dev/null || true
    DEV_PID=""
    if echo "$HALAMAN" | grep -qi "blog" \
            && [ -n "$API" ]; then
        catat "bangun blog: executable jalan, halaman + API" 0
    else
        catat "bangun blog: executable jalan, halaman + API" 1
        tail -n 5 website.log
    fi
else
    catat "bangun blog: executable jalan, halaman + API" 1
    tail -n 5 bangun.log
fi

echo "RINGKASAN BUAT: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
