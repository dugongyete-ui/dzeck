#!/bin/sh
# Tes P0.2 dzeck deploy lawan platform LOKAL/self-host:
# deploy app acuan (chunk+resume) -> URL -> health -> SSE
# -> redeploy v2 -> rollback -> pratinjau+daftar -> hapus
# 404 -> token salah -> nama buruk -> env terbaca tanpa
# bocor log -> dua app bersamaan (kedua struktur app/
# website) -> log-deploy + status publik.
# Hosting publik DZECK belum live; tes ini membuktikan
# klien + platform lokalnya. Port: DEPLOY_PORT (dasar).
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
SERVER_PID=""
trap 'if [ -n "$SERVER_PID" ]; then kill "$SERVER_PID" 2>/dev/null || true; fi; pkill -f "$TMP/data/apps" 2>/dev/null || true; rm -rf "$TMP"' EXIT
PORT="${DEPLOY_PORT:-18461}"
TOKEN="token-uji-deploy-0123456789"
SERVER="http://127.0.0.1:$PORT"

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

bangun() {
    sh scripts/rantai-dzeck.sh "$1" "$2" >"$TMP/bangun-$3.log" 2>&1
}
bangun tools/deploy.dzeck "$TMP/deploy" deploy || { cat "$TMP/bangun-deploy.log"; exit 1; }
bangun tools/buat.dzeck "$TMP/dzeck" dzeck || { cat "$TMP/bangun-dzeck.log"; exit 1; }
bangun tools/kerangka.dzeck "$TMP/kerangka" kerangka || { cat "$TMP/bangun-kerangka.log"; exit 1; }
export DZECK_DEPLOY="$TMP/deploy"
export DZECK_KERANGKA="$TMP/kerangka"
export DZECK_DEPLOY_SERVER="$SERVER"
export DZECK_DEPLOY_TOKEN="$TOKEN"

# Platform lokal.
DZECK_DEPLOY_TOKEN="$TOKEN" DZECK_DEPLOY_PORT_AWAL=19100 \
    "$TMP/dzeck" deploy-server --port "$PORT" \
    --data "$TMP/data" >"$TMP/server.log" 2>&1 &
SERVER_PID=$!
_coba=0
while [ "$_coba" -lt 100 ]; do
    curl -sf "$SERVER/status" >/dev/null 2>&1 && break
    _coba=$((_coba + 1))
    sleep 0.2
done

# Proyek app acuan (main.dzeck lama kompatibel) + dzeck.toml.
mkdir -p "$TMP/chat-acuan"
cp scripts/fixture-chat.dzeck "$TMP/chat-acuan/main.dzeck"
cat >"$TMP/chat-acuan/dzeck.toml" <<'EOF'
[proyek]
nama = "chat-acuan"
port = 3000
EOF

curl_app() { # host path [argumen curl...]
    _host="$1"; _path="$2"; shift 2
    curl -s --max-time 15 \
        --resolve "$_host:$PORT:127.0.0.1" \
        "$@" "http://$_host:$PORT$_path"
}
host_dari_url() {
    echo "$1" | sed -E 's#^https?://([^:/]+).*#\1#'
}

# 1. Deploy dari nol: simulasi putus sesudah 1 chunk,
#    lalu resume sampai URL hidup.
OK=0
"$TMP/dzeck" deploy "$TMP/chat-acuan" --produksi \
    --env APP_VERSI=v1 \
    --env DZECK_AI_URL=https://ai.contoh.invalid/v1 \
    --simulasi-putus 1 >"$TMP/deploy-putus.log" 2>&1
[ "$?" -eq 3 ] || OK=1
grep -q "simulasi putus" "$TMP/deploy-putus.log" || OK=1
"$TMP/dzeck" deploy "$TMP/chat-acuan" --produksi \
    --env APP_VERSI=v1 \
    --env DZECK_AI_URL=https://ai.contoh.invalid/v1 \
    >"$TMP/deploy1.log" 2>&1 || OK=1
grep -q "resume:" "$TMP/deploy1.log" || OK=1
URL1="$(sed -n 's/^URL: //p' "$TMP/deploy1.log" | tail -n 1)"
HOST1="$(host_dari_url "$URL1")"
echo "$URL1" | grep -Eq '^http://chat-acuan-[a-f0-9]{6}\.localhost:[0-9]+/$' || OK=1
curl_app "$HOST1" / | grep -q "Chat Acuan DZECK v1" || OK=1
catat "1 deploy dari nol chunk+resume -> URL hidup ($URL1)" $OK

# 2. Health 200 lewat URL.
[ "$(curl_app "$HOST1" /healthz)" = '{"ok":true}' ]
catat "2 health 200 lewat URL deploy" $?

# 3. SSE streaming lewat URL (berurutan + jeda nyata).
curl_app "$HOST1" /events -N >"$TMP/sse.txt" &
SSE_PID=$!
: >"$TMP/sse-mulai.txt"
_coba=0
while [ "$_coba" -lt 100 ]; do
    grep -q 'event: selesai' "$TMP/sse.txt" 2>/dev/null && break
    if [ ! -s "$TMP/sse-mulai.txt" ] \
            && grep -q 'event: mulai' "$TMP/sse.txt" 2>/dev/null; then
        date +%s%3N >"$TMP/sse-mulai.txt"
    fi
    _coba=$((_coba + 1))
    sleep 0.1
done
wait "$SSE_PID" 2>/dev/null || true
SELESAI_MS="$(date +%s%3N)"
MULAI_MS="$(cat "$TMP/sse-mulai.txt" 2>/dev/null || echo "$SELESAI_MS")"
URUTAN="$(grep '^event:' "$TMP/sse.txt" | tr '\n' ' ')"
[ "$URUTAN" = "event: mulai event: potongan event: potongan event: potongan event: selesai " ] \
    && [ $((SELESAI_MS - MULAI_MS)) -ge 800 ]
catat "3 SSE streaming lewat URL deploy berurutan" $?

# 4. Redeploy versi kedua -> versi baru aktif.
"$TMP/dzeck" deploy "$TMP/chat-acuan" --produksi \
    --env APP_VERSI=v2 \
    --env DZECK_AI_URL=https://ai.contoh.invalid/v1 \
    >"$TMP/deploy2.log" 2>&1
OK=$?
curl_app "$HOST1" / | grep -q "Chat Acuan DZECK v2" || OK=1
catat "4 redeploy v2 -> versi baru aktif di URL sama" $OK

# 5. Rollback -> versi lama aktif.
"$TMP/dzeck" rollback-deploy chat-acuan >"$TMP/rollback.log" 2>&1
OK=$?
curl_app "$HOST1" / | grep -q "Chat Acuan DZECK v1" || OK=1
catat "5 rollback -> versi lama (v1) aktif lagi" $OK

# 6. Pratinjau URL per rilis + daftar-deploy.
"$TMP/dzeck" deploy "$TMP/chat-acuan" --pratinjau \
    --env APP_VERSI=pratinjau >"$TMP/pratinjau.log" 2>&1
OK=$?
URL_P="$(sed -n 's/^URL: //p' "$TMP/pratinjau.log" | tail -n 1)"
HOST_P="$(host_dari_url "$URL_P")"
[ "$HOST_P" != "$HOST1" ] || OK=1
curl_app "$HOST_P" / | grep -q "Chat Acuan DZECK pratinjau" || OK=1
curl_app "$HOST1" / | grep -q "Chat Acuan DZECK v1" || OK=1
"$TMP/dzeck" daftar-deploy >"$TMP/daftar.log" 2>&1 || OK=1
grep -q "produksi" "$TMP/daftar.log" \
    && grep -q "pratinjau" "$TMP/daftar.log" || OK=1
catat "6 pratinjau URL sendiri + daftar-deploy" $OK

# 7. Hapus -> 404 rapi (sesudah cek env/log di bawah? tidak:
#    hapus app pratinjau saja tidak bisa per rilis, jadi
#    uji hapus memakai app sekali pakai).
mkdir -p "$TMP/sekali"
cp scripts/fixture-chat.dzeck "$TMP/sekali/main.dzeck"
printf '[proyek]\nnama = "sekali-pakai"\n' >"$TMP/sekali/dzeck.toml"
"$TMP/dzeck" deploy "$TMP/sekali" >"$TMP/sekali.log" 2>&1
OK=$?
URL_S="$(sed -n 's/^URL: //p' "$TMP/sekali.log" | tail -n 1)"
HOST_S="$(host_dari_url "$URL_S")"
"$TMP/dzeck" hapus-deploy sekali-pakai >"$TMP/hapus.log" 2>&1 || OK=1
KODE="$(curl_app "$HOST_S" / -o "$TMP/hapus.txt" -w '%{http_code}')"
[ "$KODE" = "404" ] && grep -q "sudah dihapus" "$TMP/hapus.txt" || OK=1
catat "7 hapus-deploy -> 404 rapi" $OK

# 8. Token salah ditolak.
OK=0
DZECK_DEPLOY_TOKEN="token-salah" "$TMP/dzeck" daftar-deploy \
    >"$TMP/token-salah.log" 2>&1 && OK=1
grep -q "token salah" "$TMP/token-salah.log" || OK=1
catat "8 token salah ditolak" $OK

# 9. Nama buruk ditolak.
OK=0
"$TMP/dzeck" deploy "$TMP/chat-acuan" --nama 'Nama_Buruk!' \
    >"$TMP/nama-buruk.log" 2>&1 && OK=1
grep -q "tidak sah" "$TMP/nama-buruk.log" || OK=1
catat "9 nama buruk ditolak" $OK

# 10. Env terbaca runtime, tidak bocor di log platform.
OK=0
[ "$(curl_app "$HOST1" /api/env)" = \
    "https://ai.contoh.invalid/v1" ] || OK=1
"$TMP/dzeck" log-deploy chat-acuan >"$TMP/log.txt" 2>&1 || OK=1
grep -q "ai.contoh.invalid" "$TMP/log.txt" && OK=1
grep -rq "ai.contoh.invalid" "$TMP/data/apps"/*/log.txt \
    2>/dev/null && OK=1
catat "10 env DZECK_AI_URL terbaca, tidak bocor di log" $OK

# 11. Dua app bersamaan: app kedua struktur app/ website.
cp -r templates/website "$TMP/situs-uji"
"$TMP/dzeck" deploy "$TMP/situs-uji" --nama situs-uji \
    >"$TMP/deploy-situs.log" 2>&1
OK=$?
URL2="$(sed -n 's/^URL: //p' "$TMP/deploy-situs.log" | tail -n 1)"
HOST2="$(host_dari_url "$URL2")"
curl_app "$HOST2" / | grep -q "website DZECK saya" || OK=1
curl_app "$HOST2" /api | grep -q "Halo dari DZECK" || OK=1
curl_app "$HOST1" /healthz | grep -q '"ok":true' || OK=1
catat "11 dua app bersamaan (kedua struktur app/ website)" $OK

# 12. log-deploy menampilkan request + status publik JSON.
OK=0
curl_app "$HOST1" / >/dev/null
"$TMP/dzeck" log-deploy chat-acuan >"$TMP/log2.txt" 2>&1 || OK=1
grep -q "GET /" "$TMP/log2.txt" || OK=1
curl -sf "$SERVER/status" >"$TMP/status.json" || OK=1
grep -q '"ok":true' "$TMP/status.json" \
    && grep -q '"aplikasi_aktif"' "$TMP/status.json" || OK=1
"$TMP/dzeck" status-deploy >"$TMP/status-cli.txt" 2>&1 || OK=1
grep -q '"ok":true' "$TMP/status-cli.txt" || OK=1
catat "12 log-deploy request + /status publik JSON" $OK

echo "deploy-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ] && [ "$TOTAL" -eq 12 ]
