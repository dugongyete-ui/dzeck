#!/bin/sh
# Tes Batch A backend produksi DZECK: session persisten
# SQLite + kedaluwarsa (stdlib/session.dzeck), server
# concurrent + keep-alive + rate limit per IP + CORS + gzip
# + HTTPS TLS (stdlib/server.dzeck), lewat contoh
# examples/server_produksi.dzeck (kerangka di atas server).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, sesudah itu generasi-1 yang
# mengompilasi program tes. Sertifikat TLS uji self-signed
# dibuat openssl; klien ujinya curl (+ client HTTPS DZECK).
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
PID_RATE=""
PID_TLS=""
trap 'for p in "$PID_SERVER" "$PID_RATE" "$PID_TLS"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; rm -rf "$TMP"' EXIT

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

PORT="${BACKEND_PRODUKSI_PORT:-18111}"
PORT_RATE="${BACKEND_PRODUKSI_PORT_RATE:-18112}"
PORT_TLS="${BACKEND_PRODUKSI_PORT_TLS:-18113}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

# Tunggu port menerima koneksi TCP tanpa mengirim request
# HTTP (supaya tidak menghabiskan jatah rate limit).
tunggu_port() {
    i=0
    while [ $i -lt 60 ]; do
        if python3 -c "import socket,sys; s=socket.create_connection(('127.0.0.1',$1),1); s.close()" 2>/dev/null; then
            return 0
        fi
        i=$((i + 1))
        sleep 0.25
    done
    return 1
}

# --- 1. Compiler generasi-1 dari bibit bootstrap ---------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1 dari sumber" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- 2. Contoh server produksi terbangun -----------------------------
if rantai examples/server_produksi.dzeck "$TMP/run/server_produksi" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/server_produksi.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/server_produksi.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi

mulai_server() {
    # $1 = ttl session detik
    DZECK_SESI_DB="$TMP/sesi.db" DZECK_SESI_TTL="$1" \
        "$TMP/run/server_produksi" "$PORT" \
        >"$TMP/server.log" 2>&1 &
    PID_SERVER=$!
    tunggu_port "$PORT"
}

berhenti_server() {
    kill "$PID_SERVER" 2>/dev/null || true
    wait "$PID_SERVER" 2>/dev/null || true
    PID_SERVER=""
    sleep 0.3
}

# --- 3. Server utama: routing kerangka di atas server baru -----------
mulai_server 3600
if curl -m 5 -sf "http://127.0.0.1:$PORT/api/halo" \
        >"$TMP/halo.json" 2>/dev/null &&
   grep -q '"pesan":"Halo dari DZECK"' "$TMP/halo.json"; then
    catat "server curl GET /api/halo -> 200 JSON" 0
else
    catat "server curl GET /api/halo -> 200 JSON" 1
    cat "$TMP/server.log" 2>/dev/null
fi

if curl -m 5 -sf "http://127.0.0.1:$PORT/sapa/Dunia" \
        >"$TMP/sapa.txt" 2>/dev/null &&
   grep -qx 'Halo, Dunia!' "$TMP/sapa.txt"; then
    catat "kerangka: rute /sapa/[nama] jalan di server produksi" 0
else
    catat "kerangka: rute /sapa/[nama] jalan di server produksi" 1
    cat "$TMP/sapa.txt" 2>/dev/null
fi

# --- 4. Keep-alive: 2 request, 1 koneksi ------------------------------
curl -m 5 -s -w '%{http_code} %{num_connects}\n' \
    -o /dev/null "http://127.0.0.1:$PORT/api/halo" \
    -o /dev/null "http://127.0.0.1:$PORT/api/halo" \
    >"$TMP/keepalive.txt" 2>/dev/null
if grep -qx '200 1' "$TMP/keepalive.txt" &&
   grep -qx '200 0' "$TMP/keepalive.txt" &&
   curl -m 5 -si "http://127.0.0.1:$PORT/api/halo" 2>/dev/null |
       grep -qi '^Connection: keep-alive'; then
    catat "keep-alive: 2 request satu koneksi (num_connects 1 lalu 0)" 0
else
    catat "keep-alive: 2 request satu koneksi" 1
    cat "$TMP/keepalive.txt" 2>/dev/null
fi

# --- 5. Concurrent: 20 request paralel x tidur 300 ms -----------------
# Serial akan memakan >= 6 detik; concurrent harus jauh di bawah 3.
MULAI="$(date +%s%N)"
PID_PARALEL=""
i=1
while [ $i -le 20 ]; do
    curl -m 10 -s "http://127.0.0.1:$PORT/lambat?ms=300" \
        >"$TMP/paralel-$i.txt" 2>/dev/null &
    PID_PARALEL="$PID_PARALEL $!"
    i=$((i + 1))
done
# Tunggu hanya curl paralelnya; `wait` polos akan ikut
# menunggu job server latar yang memang tidak pernah selesai.
for p in $PID_PARALEL; do
    wait "$p" 2>/dev/null || true
done
SELESAI="$(date +%s%N)"
ELAPSED_MS=$(( (SELESAI - MULAI) / 1000000 ))
BERHASIL=0
i=1
while [ $i -le 20 ]; do
    if grep -q 'lambat selesai' "$TMP/paralel-$i.txt" 2>/dev/null; then
        BERHASIL=$((BERHASIL + 1))
    fi
    i=$((i + 1))
done
echo "info: 20 request paralel selesai dalam ${ELAPSED_MS} ms, $BERHASIL/20 benar"
if [ "$BERHASIL" -eq 20 ] && [ "$ELAPSED_MS" -lt 3000 ]; then
    catat "concurrent: 20 request paralel benar dalam ${ELAPSED_MS} ms (< 3000)" 0
else
    catat "concurrent: 20 request paralel (dapat $BERHASIL benar, ${ELAPSED_MS} ms)" 1
fi

# --- 6. CORS preflight + header pada request biasa --------------------
curl -m 5 -si -X OPTIONS \
    -H 'Origin: https://contoh.id' \
    -H 'Access-Control-Request-Method: POST' \
    -H 'Access-Control-Request-Headers: content-type' \
    "http://127.0.0.1:$PORT/login" >"$TMP/preflight.txt" 2>/dev/null
if grep -q '^HTTP/1.1 204' "$TMP/preflight.txt" &&
   grep -qi '^Access-Control-Allow-Origin: \*' "$TMP/preflight.txt" &&
   grep -qi '^Access-Control-Allow-Methods:.*POST' "$TMP/preflight.txt" &&
   grep -qi '^Access-Control-Allow-Headers: content-type' \
       "$TMP/preflight.txt"; then
    catat "CORS preflight OPTIONS -> 204 + Allow-Origin/Methods/Headers" 0
else
    catat "CORS preflight OPTIONS -> 204 + header CORS" 1
    cat "$TMP/preflight.txt" 2>/dev/null
fi

if curl -m 5 -si -H 'Origin: https://contoh.id' \
        "http://127.0.0.1:$PORT/api/halo" 2>/dev/null |
   grep -qi '^Access-Control-Allow-Origin: \*'; then
    catat "CORS request biasa -> header Access-Control-Allow-Origin" 0
else
    catat "CORS request biasa -> header Access-Control-Allow-Origin" 1
fi

# --- 7. gzip: header, isi terdekode benar, lebih kecil ----------------
curl -m 5 -s -H 'Accept-Encoding: gzip' -D "$TMP/gzip.hdr" \
    -o "$TMP/gzip.body" "http://127.0.0.1:$PORT/besar" 2>/dev/null
curl -m 5 -s -o "$TMP/besar.txt" \
    "http://127.0.0.1:$PORT/besar" 2>/dev/null
curl -m 5 -s --compressed -o "$TMP/besar-dekode.txt" \
    "http://127.0.0.1:$PORT/besar" 2>/dev/null
UKURAN_GZIP="$(wc -c <"$TMP/gzip.body")"
UKURAN_ASLI="$(wc -c <"$TMP/besar.txt")"
echo "info: /besar $UKURAN_ASLI byte -> gzip $UKURAN_GZIP byte"
if grep -qi '^Content-Encoding: gzip' "$TMP/gzip.hdr" &&
   gzip -dc "$TMP/gzip.body" 2>/dev/null | cmp -s - "$TMP/besar.txt" &&
   cmp -s "$TMP/besar-dekode.txt" "$TMP/besar.txt" &&
   [ "$UKURAN_GZIP" -lt "$UKURAN_ASLI" ]; then
    catat "gzip: Content-Encoding gzip, curl --compressed isi benar, lebih kecil" 0
else
    catat "gzip: Content-Encoding + isi terdekode benar" 1
    cat "$TMP/gzip.hdr" 2>/dev/null
fi

# --- 8. Session persisten: login, restart, tetap masuk ----------------
curl -m 5 -s -c "$TMP/cookie.txt" -d 'nama=Ani' \
    "http://127.0.0.1:$PORT/login" >"$TMP/login.json" 2>/dev/null
if grep -q '"status":"ok"' "$TMP/login.json" &&
   grep -q 'sesi' "$TMP/cookie.txt" &&
   curl -m 5 -sf -b "$TMP/cookie.txt" \
       "http://127.0.0.1:$PORT/profil" 2>/dev/null |
       grep -q '"nama":"Ani"'; then
    catat "session: POST /login -> cookie, GET /profil -> nama Ani" 0
else
    catat "session: POST /login + GET /profil" 1
    cat "$TMP/login.json" 2>/dev/null
fi

berhenti_server
mulai_server 3600
if curl -m 5 -sf -b "$TMP/cookie.txt" \
        "http://127.0.0.1:$PORT/profil" 2>/dev/null |
   grep -q '"nama":"Ani"'; then
    catat "session persisten: login bertahan sesudah restart proses" 0
else
    catat "session persisten: login bertahan sesudah restart proses" 1
    cat "$TMP/server.log" 2>/dev/null
fi

curl -m 5 -s -b "$TMP/cookie.txt" -X POST \
    "http://127.0.0.1:$PORT/keluar" >/dev/null 2>&1
KODE="$(curl -m 5 -s -o /dev/null -w '%{http_code}' \
    -b "$TMP/cookie.txt" "http://127.0.0.1:$PORT/profil" 2>/dev/null)"
if [ "$KODE" = "401" ]; then
    catat "session: POST /keluar -> /profil berikutnya 401" 0
else
    catat "session: POST /keluar -> /profil 401 (dapat $KODE)" 1
fi

# --- 9. Session kedaluwarsa ditolak ------------------------------------
berhenti_server
mulai_server 1
curl -m 5 -s -c "$TMP/cookie-ttl.txt" -d 'nama=Budi' \
    "http://127.0.0.1:$PORT/login" >/dev/null 2>&1
KODE_AWAL="$(curl -m 5 -s -o /dev/null -w '%{http_code}' \
    -b "$TMP/cookie-ttl.txt" "http://127.0.0.1:$PORT/profil" 2>/dev/null)"
sleep 2
KODE_AKHIR="$(curl -m 5 -s -o "$TMP/kedaluwarsa.json" \
    -w '%{http_code}' -b "$TMP/cookie-ttl.txt" \
    "http://127.0.0.1:$PORT/profil" 2>/dev/null)"
if [ "$KODE_AWAL" = "200" ] && [ "$KODE_AKHIR" = "401" ] &&
   grep -q 'kedaluwarsa' "$TMP/kedaluwarsa.json"; then
    catat "session kedaluwarsa: ttl 1 detik, sesudahnya 401" 0
else
    catat "session kedaluwarsa: 200 lalu 401 (dapat $KODE_AWAL/$KODE_AKHIR)" 1
fi
berhenti_server

# --- 10. Rate limit per IP: batas 5/menit, ke-6 -> 429 -----------------
DZECK_SESI_DB="$TMP/sesi-rate.db" DZECK_RATE=5 \
    "$TMP/run/server_produksi" "$PORT_RATE" \
    >"$TMP/server-rate.log" 2>&1 &
PID_RATE=$!
tunggu_port "$PORT_RATE"
OK_RATE=0
i=1
while [ $i -le 5 ]; do
    KODE="$(curl -m 5 -s -o /dev/null -w '%{http_code}' \
        "http://127.0.0.1:$PORT_RATE/api/halo" 2>/dev/null)"
    if [ "$KODE" = "200" ]; then
        OK_RATE=$((OK_RATE + 1))
    fi
    i=$((i + 1))
done
KODE="$(curl -m 5 -s -D "$TMP/rate.hdr" -o "$TMP/rate.json" \
    -w '%{http_code}' "http://127.0.0.1:$PORT_RATE/api/halo" 2>/dev/null)"
if [ "$OK_RATE" -eq 5 ] && [ "$KODE" = "429" ] &&
   grep -qi '^Retry-After: [0-9]' "$TMP/rate.hdr" &&
   grep -q 'terlalu banyak permintaan' "$TMP/rate.json"; then
    catat "rate limit: 5 request lolos, ke-6 -> 429 + Retry-After" 0
else
    catat "rate limit: 5 lolos lalu 429 (dapat $OK_RATE lolos, kode $KODE)" 1
    cat "$TMP/rate.hdr" "$TMP/rate.json" 2>/dev/null
fi
kill "$PID_RATE" 2>/dev/null || true
wait "$PID_RATE" 2>/dev/null || true
PID_RATE=""

# --- 11. HTTPS server: sertifikat self-signed openssl ------------------
openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$TMP/kunci.pem" -out "$TMP/sertifikat.pem" \
    -days 1 -subj "/CN=localhost" >"$TMP/openssl.log" 2>&1
DZECK_SESI_DB="$TMP/sesi-tls.db" \
DZECK_TLS_SERTIFIKAT="$TMP/sertifikat.pem" \
DZECK_TLS_KUNCI="$TMP/kunci.pem" \
    "$TMP/run/server_produksi" "$PORT_TLS" \
    >"$TMP/server-tls.log" 2>&1 &
PID_TLS=$!
tunggu_port "$PORT_TLS"
if curl -m 5 -sk "https://127.0.0.1:$PORT_TLS/api/halo" \
        >"$TMP/halo-tls.json" 2>/dev/null &&
   grep -q '"pesan":"Halo dari DZECK"' "$TMP/halo-tls.json"; then
    catat "HTTPS: curl -k ke server TLS DZECK -> 200 JSON" 0
else
    catat "HTTPS: curl -k ke server TLS DZECK -> 200 JSON" 1
    cat "$TMP/server-tls.log" 2>/dev/null
fi

# Client HTTPS DZECK sendiri ke server TLS DZECK.
cat >"$TMP/uji-https-client.dzeck" <<EOF
use stdlib::http;
fn main() {
    let r: String = http::https_get_tanpa_verifikasi(
        "https://127.0.0.1:$PORT_TLS/api/halo");
    println(http::status_dari_respons(&r));
    println(http::body_dari_respons(&r));
}
EOF
if rantai "$TMP/uji-https-client.dzeck" "$TMP/run/uji-https-client" \
        >"$TMP/https-client.build.log" 2>&1 &&
   timeout 20 "$TMP/run/uji-https-client" \
        >"$TMP/https-client.out" 2>&1 &&
   grep -qx '200' "$TMP/https-client.out" &&
   grep -q '"pesan":"Halo dari DZECK"' "$TMP/https-client.out"; then
    catat "HTTPS: client DZECK https_get_tanpa_verifikasi -> 200" 0
else
    catat "HTTPS: client DZECK ke server TLS DZECK" 1
    cat "$TMP/https-client.out" 2>/dev/null
    tail -n 5 "$TMP/https-client.build.log" 2>/dev/null
fi

# HTTP polos ke port TLS harus gagal, bukan dilayani.
if curl -m 5 -s "http://127.0.0.1:$PORT_TLS/api/halo" \
        >/dev/null 2>&1; then
    catat "HTTPS: HTTP polos ke port TLS ditolak" 1
else
    catat "HTTPS: HTTP polos ke port TLS ditolak" 0
fi
kill "$PID_TLS" 2>/dev/null || true
wait "$PID_TLS" 2>/dev/null || true
PID_TLS=""

echo "RINGKASAN BACKEND-PRODUKSI: $LULUS/$TOTAL lulus (session SQLite + server concurrent/keep-alive/rate/CORS/gzip/TLS, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
