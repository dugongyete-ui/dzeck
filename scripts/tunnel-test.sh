#!/bin/sh
# Tes P0.1 dzeck tunnel lawan server koordinasi LOKAL
# (self-host): URL, GET identik, header keamanan, SSE
# streaming berurutan, POST 200/400, token salah + kuota,
# kedaluwarsa, reconnect, Ctrl-C, server lokal mati.
# Server koordinasi publik DZECK belum live; tes ini
# membuktikan protokol + klien + server lokalnya.
# Port bisa dioverride: TUNNEL_PORT (dasar).
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PIDS=""
trap 'for p in $PIDS; do kill "$p" 2>/dev/null || true; done; rm -rf "$TMP"' EXIT
PORT_SERVER="${TUNNEL_PORT:-18451}"
PORT_APP=$((PORT_SERVER + 1))
PORT_MATI=$((PORT_SERVER + 8))
TOKEN="token-uji-tunnel-0123456789"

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
bangun tools/tunnel.dzeck "$TMP/tunnel" tunnel || { cat "$TMP/bangun-tunnel.log"; exit 1; }
bangun tools/buat.dzeck "$TMP/dzeck" dzeck || { cat "$TMP/bangun-dzeck.log"; exit 1; }
bangun scripts/fixture-chat.dzeck "$TMP/chat" chat || { cat "$TMP/bangun-chat.log"; exit 1; }
export DZECK_TUNNEL="$TMP/tunnel"

# App lokal + server koordinasi.
"$TMP/chat" "$PORT_APP" >"$TMP/chat.log" 2>&1 &
PIDS="$PIDS $!"
DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel-server \
    --port "$PORT_SERVER" >"$TMP/server.log" 2>&1 &
SERVER_PID=$!
PIDS="$PIDS $SERVER_PID"

tunggu_url() { # berkas log -> cetak URL tunnel
    _coba=0
    while [ "$_coba" -lt 100 ]; do
        _url="$(sed -n 's/^Tunnel: //p' "$1" | tail -n 1)"
        if [ -n "$_url" ]; then
            echo "$_url"
            return 0
        fi
        _coba=$((_coba + 1))
        sleep 0.2
    done
    return 1
}

# curl lewat tunnel: $1 host, $2 path, sisa argumen curl.
curl_tunnel() {
    _host="$1"; _path="$2"; shift 2
    curl -s --max-time 15 \
        --resolve "$_host:$PORT_SERVER:127.0.0.1" \
        "$@" "http://$_host:$PORT_SERVER$_path"
}

DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel "$PORT_APP" \
    --server "127.0.0.1:$PORT_SERVER" --tahan \
    >"$TMP/tunnel1.log" 2>&1 &
TUNNEL1_PID=$!
PIDS="$PIDS $TUNNEL1_PID"
URL1="$(tunggu_url "$TMP/tunnel1.log" || true)"
HOST1="$(echo "$URL1" | sed -E 's#^https?://([^:/]+).*#\1#')"

# 1. Format URL.
echo "$URL1" | grep -Eq '^http://[a-z0-9-]+\.localhost:[0-9]+/$'
catat "1 tunnel mencetak URL format benar ($URL1)" $?

# 2. GET / lewat tunnel identik lokal.
curl -sf "http://127.0.0.1:$PORT_APP/" >"$TMP/lokal.html"
curl_tunnel "$HOST1" / >"$TMP/tunnel.html"
cmp -s "$TMP/lokal.html" "$TMP/tunnel.html" \
    && grep -q "Chat Acuan DZECK" "$TMP/tunnel.html"
catat "2 GET / lewat tunnel 200 identik lokal" $?

# 3. Header keamanan utuh.
curl_tunnel "$HOST1" / -D "$TMP/header.txt" -o /dev/null
grep -qi '^X-Content-Type-Options: nosniff' "$TMP/header.txt" \
    && grep -qi '^X-Frame-Options: DENY' "$TMP/header.txt"
catat "3 header keamanan tetap utuh lewat tunnel" $?

# 4. SSE streaming berurutan (bukan sekaligus di akhir).
curl_tunnel "$HOST1" /events -N >"$TMP/sse-mentah.txt" &
SSE_PID=$!
: >"$TMP/sse-waktu.txt"
_coba=0
while [ "$_coba" -lt 100 ]; do
    if grep -q 'event: selesai' "$TMP/sse-mentah.txt" 2>/dev/null; then
        break
    fi
    if [ ! -s "$TMP/sse-waktu.txt" ] \
            && grep -q 'event: mulai' "$TMP/sse-mentah.txt" 2>/dev/null; then
        date +%s%3N >"$TMP/sse-waktu.txt"
    fi
    _coba=$((_coba + 1))
    sleep 0.1
done
wait "$SSE_PID" 2>/dev/null || true
SELESAI_MS="$(date +%s%3N)"
MULAI_MS="$(cat "$TMP/sse-waktu.txt" 2>/dev/null || echo "$SELESAI_MS")"
URUTAN="$(grep '^event:' "$TMP/sse-mentah.txt" | tr '\n' ' ')"
[ "$URUTAN" = "event: mulai event: potongan event: potongan event: potongan event: selesai " ] \
    && [ $((SELESAI_MS - MULAI_MS)) -ge 800 ]
catat "4 SSE lewat tunnel berurutan + streaming nyata (${URUTAN})" $?

# 5. POST /api/chat 200; galat 400 tetap 400.
KODE_OK="$(curl_tunnel "$HOST1" /api/chat -o "$TMP/chat.json" \
    -w '%{http_code}' -H 'Content-Type: application/json' \
    -d '{"pesan":"halo"}')"
KODE_400="$(curl_tunnel "$HOST1" /api/chat -o /dev/null \
    -w '%{http_code}' -H 'Content-Type: application/json' \
    -d '{"pesan":""}')"
[ "$KODE_OK" = "200" ] && [ "$KODE_400" = "400" ] \
    && grep -q 'halo dari chat acuan' "$TMP/chat.json"
catat "5 POST /api/chat lewat tunnel 200, kosong 400" $?

# 6. Token salah ditolak; kuota maks 2 per token.
OK=0
DZECK_TUNNEL_TOKEN="token-salah" timeout 10 "$TMP/dzeck" tunnel \
    "$PORT_APP" --server "127.0.0.1:$PORT_SERVER" \
    >"$TMP/token-salah.log" 2>&1 && OK=1
grep -q "token salah" "$TMP/token-salah.log" || OK=1
DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel "$PORT_APP" \
    --server "127.0.0.1:$PORT_SERVER" >"$TMP/tunnel2.log" 2>&1 &
TUNNEL2_PID=$!
PIDS="$PIDS $TUNNEL2_PID"
tunggu_url "$TMP/tunnel2.log" >/dev/null || OK=1
DZECK_TUNNEL_TOKEN="$TOKEN" timeout 10 "$TMP/dzeck" tunnel \
    "$PORT_APP" --server "127.0.0.1:$PORT_SERVER" \
    >"$TMP/kuota.log" 2>&1 && OK=1
grep -q "kuota tunnel penuh" "$TMP/kuota.log" || OK=1
catat "6 token salah + tunnel ketiga melebihi kuota ditolak" $OK

# 7. Kedaluwarsa: bebas kuota dulu, tunnel 2 detik.
kill -INT "$TUNNEL2_PID" 2>/dev/null || true
sleep 0.5
DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel "$PORT_APP" \
    --server "127.0.0.1:$PORT_SERVER" --detik 2 \
    --sub uji-kedaluwarsa >"$TMP/kedaluwarsa.log" 2>&1 &
KEDALUWARSA_PID=$!
PIDS="$PIDS $KEDALUWARSA_PID"
tunggu_url "$TMP/kedaluwarsa.log" >/dev/null
sleep 3
KODE="$(curl_tunnel "uji-kedaluwarsa.localhost" / \
    -o "$TMP/kedaluwarsa.txt" -w '%{http_code}')"
[ "$KODE" = "410" ] && grep -q "tunnel kedaluwarsa" \
    "$TMP/kedaluwarsa.txt"
catat "7 kedaluwarsa -> URL mati pesan jelas (410)" $?

# 8. Reconnect: bunuh + hidupkan lagi server koordinasi.
kill "$SERVER_PID" 2>/dev/null || true
sleep 0.5
DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel-server \
    --port "$PORT_SERVER" >"$TMP/server2.log" 2>&1 &
SERVER_PID=$!
PIDS="$PIDS $SERVER_PID"
OK=1
_coba=0
while [ "$_coba" -lt 50 ]; do
    if curl_tunnel "$HOST1" / 2>/dev/null \
            | grep -q "Chat Acuan DZECK"; then
        OK=0
        break
    fi
    _coba=$((_coba + 1))
    sleep 0.2
done
grep -q "menyambung ulang" "$TMP/tunnel1.log" || OK=1
catat "8 reconnect otomatis <10 dtk, subdomain sama" $OK

# 9. Ctrl-C membersihkan subdomain.
kill -INT "$TUNNEL1_PID" 2>/dev/null || true
sleep 0.7
KODE="$(curl_tunnel "$HOST1" / -o "$TMP/selesai.txt" \
    -w '%{http_code}')"
[ "$KODE" = "404" ] && grep -q "tunnel selesai" "$TMP/selesai.txt"
catat "9 Ctrl-C -> subdomain bebas (tunnel selesai)" $?

# 10. Server lokal mati: 502 rapi, tunnel tetap hidup.
DZECK_TUNNEL_TOKEN="$TOKEN" "$TMP/dzeck" tunnel "$PORT_MATI" \
    --server "127.0.0.1:$PORT_SERVER" >"$TMP/tunnel-mati.log" 2>&1 &
TUNNEL_MATI_PID=$!
PIDS="$PIDS $TUNNEL_MATI_PID"
URL_MATI="$(tunggu_url "$TMP/tunnel-mati.log" || true)"
HOST_MATI="$(echo "$URL_MATI" | sed -E 's#^https?://([^:/]+).*#\1#')"
KODE="$(curl_tunnel "$HOST_MATI" / -o "$TMP/mati.txt" \
    -w '%{http_code}')"
[ "$KODE" = "502" ] && grep -q "server lokal" "$TMP/mati.txt" \
    && kill -0 "$TUNNEL_MATI_PID" 2>/dev/null
catat "10 server lokal mati -> 502 rapi, tunnel hidup" $?
kill -INT "$TUNNEL_MATI_PID" 2>/dev/null || true

echo "tunnel-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ] && [ "$TOTAL" -eq 10 ]
