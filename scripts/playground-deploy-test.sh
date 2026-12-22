#!/bin/sh
# Tes deploy gabungan ke aplikasi playground SATU port:
# playground tetap /, /deploy/status + /api/deploy/* +
# /a/<app>/ diproksi ke platform deploy internal.
# Tanpa token: playground saja, /deploy/status 503 jelas.
# Port: GABUNG_PORT (publik), internal +6, aplikasi +1000.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
chmod 755 "$TMP"
SRV=""
trap 'if [ -n "$SRV" ]; then kill "$SRV" 2>/dev/null || true; fi; sleep 1; pkill -f "$TMP/data/apps" 2>/dev/null || true; rm -rf "$TMP"' EXIT
PORT="${GABUNG_PORT:-18490}"
INTERNAL=$((PORT + 6))
TOKEN="token-uji-gabung"
BASE="http://127.0.0.1:$PORT"

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"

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

sh scripts/rantai-dzeck.sh tools/deploy.dzeck "$TMP/deploy" \
    >"$TMP/bangun-deploy.log" 2>&1 || { cat "$TMP/bangun-deploy.log"; exit 1; }
sh scripts/rantai-dzeck.sh tools/buat.dzeck "$TMP/dzeck" \
    >"$TMP/bangun-dzeck.log" 2>&1 || { cat "$TMP/bangun-dzeck.log"; exit 1; }
chmod 755 "$TMP/deploy" "$TMP/dzeck"
# Rantai disalin ke TMP: uid playground terpisah (bila root)
# harus bisa mengeksekusinya walau folder repo tertutup.
mkdir -p "$TMP/bootstrap"
cp bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
    "$TMP/bootstrap/"
chmod 755 "$TMP/bootstrap" "$TMP/bootstrap"/*

mkdir -p "$TMP/chat"
cp scripts/fixture-chat.dzeck "$TMP/chat/main.dzeck"
printf '[proyek]\nnama = "chat-gabung"\nport = 3000\n' \
    >"$TMP/chat/dzeck.toml"

mulai_server() { # [token]
    if [ -n "${1:-}" ]; then
        DZECKC_DZECK="$TMP/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$TMP/bootstrap/asm-dzeck" \
        LINK_DZECK="$TMP/bootstrap/link-dzeck" \
        PORT="$PORT" HOST=127.0.0.1 \
        DZECK_DEPLOY_BIN="$TMP/deploy" \
        DZECK_DEPLOY_INTERNAL_PORT="$INTERNAL" \
        DZECK_DEPLOY_DATA="$TMP/data" \
        DZECK_DEPLOY_TOKEN="$TOKEN" \
        DZECK_DEPLOY_PORT_AWAL=$((PORT + 1000)) \
        DZECK_DEPLOY_URL_BASIS="$BASE" \
            python3 playground/server.py >"$TMP/server.log" 2>&1 &
    else
        DZECKC_DZECK="$TMP/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$TMP/bootstrap/asm-dzeck" \
        LINK_DZECK="$TMP/bootstrap/link-dzeck" \
        PORT="$PORT" HOST=127.0.0.1 \
            python3 playground/server.py >"$TMP/server.log" 2>&1 &
    fi
    SRV=$!
    _i=0
    while [ "$_i" -lt 75 ]; do
        curl -sf "$BASE/healthz" >/dev/null 2>&1 && return 0
        _i=$((_i + 1))
        sleep 0.2
    done
    cat "$TMP/server.log"
    return 1
}
henti_server() {
    kill "$SRV" 2>/dev/null || true
    sleep 1
    SRV=""
}

# 1. Tanpa token: playground jalan, deploy 503 jelas.
mulai_server || exit 1
OK=0
curl -sf "$BASE/" | grep -q "Playground DZECK" || OK=1
curl -sf "$BASE/healthz" | grep -q '"deploy": "nonaktif"' || OK=1
[ "$(curl -s -o "$TMP/status.json" -w '%{http_code}' \
    "$BASE/deploy/status")" = "503" ] || OK=1
grep -q "autentikasi deploy belum diatur" "$TMP/status.json" || OK=1
catat "1 tanpa token playground saja, /deploy/status 503" $OK
henti_server

# 2. Dengan token: satu port, playground + deploy aktif.
mulai_server token || exit 1
OK=0
curl -sf "$BASE/" | grep -q "Playground DZECK" || OK=1
curl -sf "$BASE/healthz" | grep -q '"deploy": "aktif"' || OK=1
curl -sf "$BASE/deploy/status" \
    | grep -q '"layanan":"deploy-dzeck"' || OK=1
curl -sf -X POST "$BASE/run" -H 'Content-Type: application/json' \
    -d '{"code":"println(6*7);"}' | grep -q '"output": "42"' || OK=1
catat "2 satu port: / + /run + /deploy/status aktif" $OK

# 3. Deploy aplikasi lewat port publik yang sama.
OK=0
DZECK_DEPLOY="$TMP/deploy" DZECK_DEPLOY_SERVER="$BASE" \
DZECK_DEPLOY_TOKEN="$TOKEN" \
    "$TMP/dzeck" deploy "$TMP/chat" --produksi \
    --env APP_VERSI=gabung1 >"$TMP/deploy.log" 2>&1 || OK=1
APP="$(sed -n 's#.*/a/\(chat-gabung-[a-f0-9]*\)/.*#\1#p' \
    "$TMP/deploy.log" | tail -n 1)"
[ -n "$APP" ] || OK=1
grep -q "URL: $BASE/a/$APP/" "$TMP/deploy.log" || OK=1
catat "3 dzeck deploy lewat URL playground ($APP)" $OK

# 4. Aplikasi di /a/<app>/ (+ redirect tanpa garis akhir).
OK=0
[ "$(curl -s -o /dev/null -w '%{http_code}' "$BASE/a/$APP")" \
    = "308" ] || OK=1
curl -sf "$BASE/a/$APP/" | grep -q "Chat Acuan DZECK gabung1" \
    || OK=1
curl -sf "$BASE/a/$APP/healthz" | grep -q '"ok":true' || OK=1
catat "4 aplikasi terdeploy di /a/$APP/" $OK

# 5. SSE streaming lewat proksi berurutan.
curl -s -N --max-time 10 "$BASE/a/$APP/events" >"$TMP/sse.txt"
URUTAN="$(grep '^event:' "$TMP/sse.txt" | tr '\n' ' ')"
[ "$URUTAN" = "event: mulai event: potongan event: potongan event: potongan event: selesai " ]
catat "5 SSE aplikasi lewat proksi satu port" $?

# 6. API deploy: token salah 401, token benar daftar berisi app.
OK=0
[ "$(curl -s -o /dev/null -w '%{http_code}' \
    -H 'Authorization: Bearer salah' \
    "$BASE/api/deploy/daftar")" = "401" ] || OK=1
curl -sf -H "Authorization: Bearer $TOKEN" \
    "$BASE/api/deploy/daftar" | grep -q "$APP" || OK=1
catat "6 /api/deploy/* terproksi + auth ditegakkan" $OK

# 7. Restart server gabungan: aplikasi dimuat lagi dari data.
henti_server
mulai_server token || exit 1
OK=0
curl -sf "$BASE/deploy/status" \
    | grep -q '"aplikasi_aktif":1' || OK=1
curl -sf "$BASE/a/$APP/" | grep -q "Chat Acuan DZECK gabung1" \
    || OK=1
catat "7 restart: aplikasi hidup lagi dari folder data" $OK
henti_server

echo "playground-deploy-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ] && [ "$TOTAL" -eq 7 ]
