#!/bin/sh
# Tes streaming port-sama (P2): server::layani_aliran
# (SSE/chunked satu port dengan halaman, handler lama tetap),
# klien http/https chunked + callback per potongan, dan
# contoh chat (examples/chatgpt.dzeck) POST /api/chat/aliran
# + forwarding DZECK_AI_URL dari mock chunked lokal.
# Port bisa dioverride: STREAMING_PORT.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_CHAT=""
PID_MOCK=""
PID_TLS=""
trap 'kill $PID_CHAT $PID_MOCK $PID_TLS 2>/dev/null; rm -rf "$TMP"' EXIT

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

PORT="${STREAMING_PORT:-18451}"
MOCK_PORT=$((PORT + 1))
TLS_PORT=$((PORT + 2))
DASAR="http://127.0.0.1:$PORT"

# --- Mock chunked http/https (harness tes, bukan kode proyek) ---
cat > "$TMP/mock.py" <<'PY'
import socket, ssl, sys, time
port = int(sys.argv[1]); tls = len(sys.argv) > 2
srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(('127.0.0.1', port)); srv.listen(5)
while True:
    c, _ = srv.accept()
    try:
        if tls:
            ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ctx.load_cert_chain(sys.argv[3], sys.argv[4])
            c = ctx.wrap_socket(c, server_side=True)
        req = b''
        while b'\r\n\r\n' not in req:
            d = c.recv(4096)
            if not d: break
            req += d
        # Baca body sesuai Content-Length bila ada.
        head, _, body = req.partition(b'\r\n\r\n')
        cl = 0
        for line in head.split(b'\r\n'):
            if line.lower().startswith(b'content-length:'):
                cl = int(line.split(b':')[1])
        while len(body) < cl:
            d = c.recv(4096)
            if not d: break
            body += d
        c.sendall(b'HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n'
                  b'Transfer-Encoding: chunked\r\nConnection: close\r\n\r\n')
        for pot in [b'Halo ', b'dari ', b'chunked!']:
            c.sendall(('%x\r\n' % len(pot)).encode() + pot + b'\r\n')
            time.sleep(0.3)
        c.sendall(b'0\r\nX-Trailer: selesai\r\n\r\n')
    except Exception:
        pass
    c.close()
PY
openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 1 \
    -subj "/CN=localhost" >/dev/null 2>&1
python3 "$TMP/mock.py" "$MOCK_PORT" &
PID_MOCK=$!
python3 "$TMP/mock.py" "$TLS_PORT" tls "$TMP/cert.pem" "$TMP/key.pem" &
PID_TLS=$!

# --- 1. Chat terbangun + rute lama tetap di port sama ---
if sh scripts/rantai-dzeck.sh examples/chatgpt.dzeck \
        "$TMP/chatgpt" >"$TMP/build.log" 2>&1; then
    catat "chat: terbangun rantai DZECK (server aliran)" 0
else
    catat "chat: terbangun rantai DZECK" 1
    tail -n 5 "$TMP/build.log"
    echo "RINGKASAN STREAMING: $LULUS/$TOTAL lulus"
    exit 1
fi
DZECK_AI_URL="http://127.0.0.1:$MOCK_PORT/ai" \
    "$TMP/chatgpt" "$PORT" >"$TMP/chat.log" 2>&1 &
PID_CHAT=$!
i=0
while [ $i -lt 40 ]; do
    curl -sf "$DASAR/api/health" >/dev/null 2>&1 && break
    i=$((i + 1)); sleep 0.25
done
OK=0
curl -sf "$DASAR/" | grep -q "Chat DZECK" || OK=1
curl -sf "$DASAR/api/health" | grep -q '"status":"ok"' || OK=1
KODE="$(curl -s -o "$TMP/chat.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"pesan":"fib 10"}' "$DASAR/api/chat")"
[ "$KODE" = "200" ] && grep -q 'fib(10) = 55' "$TMP/chat.json" || OK=1
catat "chat: halaman + health + POST /api/chat lama satu port" $OK

# --- 2. SSE aliran: urutan + tiba potongan demi potongan ---
python3 - "$PORT" >"$TMP/sse.out" 2>&1 <<'PY'
import socket, sys, time
port = int(sys.argv[1])
# Chat lokal tanpa DZECK_AI_URL tidak bisa di sini (env
# forwarding aktif), jadi ukur forwarding mock: potongan
# mock berjeda 0,3 dtk harus tiba berurutan, bukan sekaligus.
s = socket.create_connection(('127.0.0.1', port), timeout=10)
body = b'{"pesan":"halo"}'
s.sendall(b'POST /api/chat/aliran HTTP/1.1\r\nHost: x\r\n'
          b'Content-Type: application/json\r\nContent-Length: '
          + str(len(body)).encode() + b'\r\nConnection: close\r\n\r\n' + body)
mulai = time.time(); data = b''; t_mulai = t_potongan = t_selesai = None
while True:
    d = s.recv(4096)
    if not d: break
    data += d
    kini = time.time() - mulai
    if t_mulai is None and b'event: mulai' in data: t_mulai = kini
    if t_potongan is None and b'Halo' in data: t_potongan = kini
    if b'event: selesai' in data: t_selesai = kini
teks = data.decode('utf-8', 'replace')
print(teks)
print('waktu mulai=%s potongan=%s selesai=%s' % (t_mulai, t_potongan, t_selesai))
ok = ('text/event-stream' in teks and 'Transfer-Encoding: chunked' in teks
      and teks.index('event: mulai') < teks.index('Halo')
      < teks.index('chunked!') < teks.index('event: selesai')
      and t_selesai is not None and t_potongan is not None
      and t_selesai - t_potongan >= 0.4)
sys.exit(0 if ok else 1)
PY
catat "chat: SSE /api/chat/aliran forwarding chunked berurutan + streaming nyata" $?

# --- 3. Keep-alive: aliran lalu health satu koneksi ---
python3 - "$PORT" >"$TMP/keepalive.out" 2>&1 <<'PY'
import socket, sys
port = int(sys.argv[1])
s = socket.create_connection(('127.0.0.1', port), timeout=10)
body = b'{"pesan":"halo"}'
s.sendall(b'POST /api/chat/aliran HTTP/1.1\r\nHost: x\r\n'
          b'Content-Type: application/json\r\nContent-Length: '
          + str(len(body)).encode() + b'\r\n\r\n' + body)
data = b''
while b'\r\n0\r\n\r\n' not in data:
    d = s.recv(4096)
    if not d: break
    data += d
s.sendall(b'GET /api/health HTTP/1.1\r\nHost: x\r\n'
          b'Connection: close\r\n\r\n')
while True:
    d = s.recv(4096)
    if not d: break
    data += d
print(data.decode('utf-8', 'replace'))
sys.exit(0 if b'"status":"ok"' in data else 1)
PY
catat "aliran: keep-alive lanjut sesudah chunk penutup" $?

# --- 4. Fallback handler lama: 405/400/404 ---
OK=0
[ "$(curl -s -o /dev/null -w '%{http_code}' "$DASAR/api/chat/aliran")" = "405" ] || OK=1
[ "$(curl -s -o /dev/null -w '%{http_code}' -X POST -d 'bukan json' "$DASAR/api/chat/aliran")" = "400" ] || OK=1
[ "$(curl -s -o /dev/null -w '%{http_code}' "$DASAR/tidak-ada")" = "404" ] || OK=1
catat "aliran: fallback 405/400/404 handler lama" $OK

# --- 5. Klien chunked callback http + https + normalisasi ---
cat > "$TMP/klien.dzeck" <<'EOF'
use stdlib::http;
fn main() {
    let a: Vec<String> = args();
    let url: String = a[1].clone();
    let cb: fn(String) -> i64 = |potongan: String| -> i64 {
        println("potongan@" + to_string(time_ms()) + ":" + potongan);
        return 0;
    };
    let status: i64 = http::http_permintaan_aliran_tanpa_verifikasi(
        url.clone(), "GET", "", "", "", cb);
    println("status=" + to_string(status));
    if url.starts_with("http://") {
        let respons: String = http::http_get(url.clone());
        println("biasa-body=" + http::body_dari_respons(&respons));
    }
    let contoh: String = "4\r\nWiki\r\n5\r\npedia\r\n0\r\n\r\n";
    println("dekode=" + http::dekode_chunked(&contoh));
}
EOF
OK=0
sh scripts/rantai-dzeck.sh "$TMP/klien.dzeck" "$TMP/klien" \
    >"$TMP/klien-build.log" 2>&1 || OK=1
"$TMP/klien" "http://127.0.0.1:$MOCK_PORT/" >"$TMP/klien-http.out" 2>&1 || OK=1
grep -q "potongan@.*:Halo " "$TMP/klien-http.out" || OK=1
grep -q "potongan@.*:chunked!" "$TMP/klien-http.out" || OK=1
grep -q "status=200" "$TMP/klien-http.out" || OK=1
grep -q "biasa-body=Halo dari chunked!" "$TMP/klien-http.out" || OK=1
grep -q "dekode=Wikipedia" "$TMP/klien-http.out" || OK=1
python3 - "$TMP/klien-http.out" <<'PY' || OK=1
import re, sys
waktu = [int(m) for m in re.findall(r'potongan@(\d+):', open(sys.argv[1]).read())]
sys.exit(0 if len(waktu) >= 3 and waktu[-1] - waktu[0] >= 400 else 1)
PY
catat "klien http: chunked callback per potongan + jeda + normalisasi" $OK

OK=0
"$TMP/klien" "https://127.0.0.1:$TLS_PORT/" >"$TMP/klien-https.out" 2>&1 || OK=1
grep -q "potongan@.*:Halo " "$TMP/klien-https.out" || OK=1
grep -q "status=200" "$TMP/klien-https.out" || OK=1
catat "klien https: chunked callback (self-signed lokal)" $OK

# --- 6. Server aliran TLS port sama ---
cat > "$TMP/aliran-tls.dzeck" <<'EOF'
use stdlib::server;
fn handler(request: String) -> String {
    return http_response(200, "text/plain", "halo-tls");
}
fn aliran(request: String, h: i64) -> bool {
    if !request.contains("/aliran") {
        return false;
    }
    server::aliran_mulai(h, 200, "text/event-stream");
    server::aliran_sse(h, "mulai", "{}", 1);
    sleep_ms(200);
    server::aliran_sse(h, "selesai", "{}", 2);
    server::aliran_selesai(h);
    return true;
}
fn main() {
    let a: Vec<String> = args();
    let port: i64 = parse_i64(a[1].clone()).unwrap_or(18454);
    if !server::layani_tls_aliran(port, a[2].clone(),
            a[3].clone(), handler, aliran) {
        exit(1);
    }
}
EOF
TLS_SRV_PORT=$((PORT + 3))
OK=0
sh scripts/rantai-dzeck.sh "$TMP/aliran-tls.dzeck" \
    "$TMP/aliran-tls" >"$TMP/tls-build.log" 2>&1 || OK=1
"$TMP/aliran-tls" "$TLS_SRV_PORT" "$TMP/cert.pem" "$TMP/key.pem" \
    >"$TMP/tls-srv.log" 2>&1 &
PID_SRV=$!
sleep 1
curl -sk -m 5 "https://127.0.0.1:$TLS_SRV_PORT/" | grep -q "halo-tls" || OK=1
curl -sk -N -m 5 "https://127.0.0.1:$TLS_SRV_PORT/aliran" \
    >"$TMP/tls-sse.out" || OK=1
grep -q "event: mulai" "$TMP/tls-sse.out" || OK=1
grep -q "event: selesai" "$TMP/tls-sse.out" || OK=1
kill $PID_SRV 2>/dev/null
catat "server: aliran SSE lewat TLS port sama" $OK

# --- 7. Kombinasi server aliran + web/session/auth -----------
# Regresi: server.dzeck dulu mendeklarasi cast extern
# wmemcpy/stpncpy dengan tanda tangan berbeda dari
# web/session/dll; compiler menggabungkan extern per nama
# sehingga kombinasi ini (dan examples/login_aman) gagal
# E0205. Cast server kini strstr/memmem.
cat > "$TMP/kombo.dzeck" <<'EOF'
use stdlib::web;
use stdlib::session;
use stdlib::auth;
use stdlib::server;
fn handler(request: String) -> String {
    return http_response(200, "text/plain",
        "kombo-" + to_string(auth::iterasi_bawaan())
        + "-" + to_string(session::cookie("x", 60, false).len()));
}
fn aliran(request: String, h: i64) -> bool {
    if !request.contains("/aliran") {
        return false;
    }
    server::aliran_mulai(h, 200, "text/event-stream");
    server::aliran_sse(h, "mulai", "{}", 1);
    server::aliran_selesai(h);
    return true;
}
fn main() {
    let a: Vec<String> = args();
    let port: i64 = parse_i64(a[1].clone()).unwrap_or(18455);
    if !server::layani_aliran(port, handler, aliran) {
        exit(1);
    }
}
EOF
KOMBO_PORT=$((PORT + 4))
OK=0
sh scripts/rantai-dzeck.sh "$TMP/kombo.dzeck" \
    "$TMP/kombo" >"$TMP/kombo-build.log" 2>&1 || OK=1
if [ $OK -eq 0 ]; then
    "$TMP/kombo" "$KOMBO_PORT" >"$TMP/kombo.log" 2>&1 &
    PID_KOMBO=$!
    sleep 1
    curl -s -m 5 "http://127.0.0.1:$KOMBO_PORT/" \
        | grep -q "kombo-16384-" || OK=1
    curl -s -N -m 5 "http://127.0.0.1:$KOMBO_PORT/aliran" \
        | grep -q "event: mulai" || OK=1
    kill $PID_KOMBO 2>/dev/null
else
    tail -n 5 "$TMP/kombo-build.log"
fi
catat "server aliran + web/session/auth satu binary (regresi extern wmemcpy)" $OK


echo "RINGKASAN STREAMING: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
