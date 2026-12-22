#!/bin/sh
# Tes Tahap 3 Batch B backend DZECK: http_serve baca request penuh
# (body >8KB, chunked), file statis + upload + session
# (stdlib/web.dzeck, examples/web.dzeck), SQLite query builder +
# migrasi (stdlib/db.dzeck), HTTPS client (stdlib/http.dzeck
# https_* via dlopen libssl), WebSocket server (stdlib/ws.dzeck,
# examples/websocket.dzeck).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit bootstrap/:
# bibit mengompilasi compiler generasi-1 dari selfhost/dzeckc.dzeck,
# sesudah itu generasi-1 yang mengompilasi semua program tes.
# Assembler/linker memakai bibit bootstrap/.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_WEB=""
PID_WS=""
PID_TLS=""
trap 'for p in "$PID_WEB" "$PID_WS" "$PID_TLS"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; rm -rf "$TMP"' EXIT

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

PORT_WEB="${BACKEND2_PORT_WEB:-18091}"
PORT_WS="${BACKEND2_PORT_WS:-18092}"
PORT_TLS="${BACKEND2_PORT_TLS:-18444}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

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

# --- 2. Contoh web: statis, session, upload, body besar --------------
mkdir -p "$TMP/statis" "$TMP/upload"
printf 'body { color: red; }\n' >"$TMP/statis/gaya.css"
printf 'RAHASIA\n' >"$TMP/rahasia.txt"
if rantai examples/web.dzeck "$TMP/run/web" >"$TMP/web.build.log" 2>&1; then
    catat "web: examples/web.dzeck terbangun rantai DZECK" 0
else
    catat "web: examples/web.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/web.build.log"
fi

DZECK_STATIS="$TMP/statis" DZECK_UPLOAD="$TMP/upload" \
    "$TMP/run/web" "$PORT_WEB" >"$TMP/web.log" 2>&1 &
PID_WEB=$!
ok=1
i=0
while [ $i -lt 40 ]; do
    if curl -sf "http://127.0.0.1:$PORT_WEB/" >"$TMP/root.html" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
catat "web curl GET / -> 200 HTML" $ok

if curl -sf -D "$TMP/statis.head" "http://127.0.0.1:$PORT_WEB/statis/gaya.css" \
        >"$TMP/statis.out" 2>/dev/null &&
   grep -qi 'content-type: text/css' "$TMP/statis.head" &&
   grep -q 'color: red' "$TMP/statis.out"; then
    catat "web statis: gaya.css 200 + content-type text/css" 0
else
    catat "web statis: gaya.css 200 + content-type text/css" 1
fi

kode="$(curl -s --path-as-is -o "$TMP/trav.out" -w '%{http_code}' \
    "http://127.0.0.1:$PORT_WEB/statis/../rahasia.txt")"
if [ "$kode" = "403" ] && ! grep -q 'RAHASIA' "$TMP/trav.out"; then
    catat "web statis: traversal ../ ditolak 403" 0
else
    catat "web statis: traversal ../ ditolak 403 (dapat $kode)" 1
fi

kode="$(curl -s -o /dev/null -w '%{http_code}' \
    "http://127.0.0.1:$PORT_WEB/profil")"
if [ "$kode" = "401" ]; then
    catat "web session: GET /profil tanpa cookie -> 401" 0
else
    catat "web session: GET /profil tanpa cookie -> 401 (dapat $kode)" 1
fi

if curl -sf -c "$TMP/cookies.txt" -X POST -d 'nama=Ani+Hebat' \
        "http://127.0.0.1:$PORT_WEB/login" >"$TMP/login.out" 2>/dev/null &&
   grep -q 'sesi' "$TMP/cookies.txt" &&
   curl -sf -b "$TMP/cookies.txt" "http://127.0.0.1:$PORT_WEB/profil" \
        >"$TMP/profil.out" 2>/dev/null &&
   grep -q '"nama":"Ani Hebat"' "$TMP/profil.out"; then
    catat "web session: POST /login Set-Cookie, /profil 200 nama" 0
else
    catat "web session: POST /login Set-Cookie, /profil 200 nama" 1
    cat "$TMP/login.out" "$TMP/profil.out" 2>/dev/null
fi

printf 'isi unggahan DZECK\nbaris kedua\n' >"$TMP/unggah.txt"
if curl -sf -F "berkas=@$TMP/unggah.txt;filename=unggah.txt" \
        "http://127.0.0.1:$PORT_WEB/upload" >"$TMP/upload.out" 2>/dev/null &&
   grep -q '"berkas":"unggah.txt"' "$TMP/upload.out" &&
   cmp -s "$TMP/unggah.txt" "$TMP/upload/unggah.txt"; then
    catat "web upload: multipart tersimpan, isi sama persis" 0
else
    catat "web upload: multipart tersimpan, isi sama persis" 1
    cat "$TMP/upload.out" 2>/dev/null
fi

python3 -c "import sys; sys.stdout.write('Z'*100000)" >"$TMP/besar.txt"
if curl -sf --data-binary "@$TMP/besar.txt" \
        "http://127.0.0.1:$PORT_WEB/besar" >"$TMP/besar.out" 2>/dev/null &&
   grep -q '"panjang":100000' "$TMP/besar.out" &&
   curl -sf -H 'Transfer-Encoding: chunked' --data-binary "@$TMP/besar.txt" \
        "http://127.0.0.1:$PORT_WEB/besar" >"$TMP/besar2.out" 2>/dev/null &&
   grep -q '"panjang":100000' "$TMP/besar2.out"; then
    catat "http_serve: body 100KB utuh (Content-Length + chunked)" 0
else
    catat "http_serve: body 100KB utuh (Content-Length + chunked)" 1
    cat "$TMP/besar.out" "$TMP/besar2.out" 2>/dev/null
fi

kill "$PID_WEB" 2>/dev/null || true
PID_WEB=""

# --- 3. db.dzeck: migrasi, query builder, escape ----------------------
cat >"$TMP/uji-db.dzeck" <<EOF
use stdlib::db;
fn main() {
    let d: db::Db = db::buka("$TMP/uji.db");
    let versi: i64 = db::migrasi(&d, [
        "CREATE TABLE produk (id INTEGER PRIMARY KEY, nama TEXT, harga INTEGER);",
        "CREATE INDEX idx_produk_nama ON produk(nama);"
    ]);
    println(versi);
    println(db::migrasi(&d, [
        "CREATE TABLE produk (id INTEGER PRIMARY KEY, nama TEXT, harga INTEGER);",
        "CREATE INDEX idx_produk_nama ON produk(nama);"
    ]));
    println(db::sisip(&d, "produk", ["nama", "harga"],
        ["Kopi O'Brien", "15000"]));
    println(db::sisip(&d, "produk", ["nama", "harga"],
        ["Teh Manis", "8000"]));
    let q: db::Query = db::pilih(&d, "produk", ["id", "nama", "harga"])
        .where_eq_teks("nama", "Kopi O'Brien")
        .urut("id", "DESC").batas(10);
    println(q.sql());
    println(q.jalankan());
    let mentah: String = "a'b";
    println(db::escape(&mentah));
}
EOF
if rantai "$TMP/uji-db.dzeck" "$TMP/run/uji-db" >"$TMP/db.build.log" 2>&1 &&
   "$TMP/run/uji-db" >"$TMP/db.out" 2>&1 &&
   grep -qx "2" "$TMP/db.out" &&
   grep -q "Kopi O''Brien" "$TMP/db.out" &&
   grep -q "1|Kopi O'Brien|15000" "$TMP/db.out" &&
   grep -qx "a''b" "$TMP/db.out"; then
    catat "db: migrasi idempoten, builder where/urut/batas, escape" 0
else
    catat "db: migrasi idempoten, builder where/urut/batas, escape" 1
    cat "$TMP/db.out" 2>/dev/null
    tail -n 5 "$TMP/db.build.log" 2>/dev/null
fi

# --- 4. WebSocket: SHA1/base64 + echo frame --------------------------
cat >"$TMP/uji-ws.dzeck" <<'EOF'
use stdlib::ws;
fn main() {
    println(ws::sha1_hex("abc"));
    println(ws::sha1_hex(""));
    println(ws::base64_encode("Man"));
    println(ws::base64_encode("Ma"));
    println(ws::base64_encode("M"));
}
EOF
if rantai "$TMP/uji-ws.dzeck" "$TMP/run/uji-ws" >"$TMP/ws.build.log" 2>&1 &&
   "$TMP/run/uji-ws" >"$TMP/ws.out" 2>&1 &&
   grep -qx "a9993e364706816aba3e25717850c26c9cd0d89d" "$TMP/ws.out" &&
   grep -qx "da39a3ee5e6b4b0d3255bfef95601890afd80709" "$TMP/ws.out" &&
   grep -qx "TWFu" "$TMP/ws.out" &&
   grep -qx "TWE=" "$TMP/ws.out" &&
   grep -qx "TQ==" "$TMP/ws.out"; then
    catat "ws: SHA1 + base64 murni DZECK vektor benar" 0
else
    catat "ws: SHA1 + base64 murni DZECK vektor benar" 1
    cat "$TMP/ws.out" 2>/dev/null
    tail -n 5 "$TMP/ws.build.log" 2>/dev/null
fi

if rantai examples/websocket.dzeck "$TMP/run/websocket" \
        >"$TMP/websocket.build.log" 2>&1; then
    catat "ws: examples/websocket.dzeck terbangun rantai DZECK" 0
else
    catat "ws: examples/websocket.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/websocket.build.log"
fi

"$TMP/run/websocket" "$PORT_WS" >"$TMP/websocket.log" 2>&1 &
PID_WS=$!
sleep 1
cat >"$TMP/ws-client.py" <<EOF
import socket, hashlib, base64, os, struct, sys
port = $PORT_WS
def terima_frame(s):
    kepala = s.recv(2)
    assert len(kepala) == 2, kepala
    fin_op, b2 = kepala[0], kepala[1]
    panjang = b2 & 127
    if panjang == 126:
        panjang = struct.unpack(">H", s.recv(2))[0]
    elif panjang == 127:
        panjang = struct.unpack(">Q", s.recv(8))[0]
    data = b""
    while len(data) < panjang:
        potong = s.recv(panjang - len(data))
        assert potong
        data += potong
    return fin_op & 15, data
def kirim_frame(s, op, payload):
    mask = os.urandom(4)
    n = len(payload)
    if n < 126:
        kepala = bytes([128 | op, 128 | n])
    elif n < 65536:
        kepala = bytes([128 | op, 128 | 126]) + struct.pack(">H", n)
    else:
        kepala = bytes([128 | op, 128 | 127]) + struct.pack(">Q", n)
    bermask = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
    s.sendall(kepala + mask + bermask)
s = socket.create_connection(("127.0.0.1", port), timeout=10)
kunci = base64.b64encode(os.urandom(16)).decode()
s.sendall(("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nUpgrade: websocket\r\n"
           "Connection: Upgrade\r\nSec-WebSocket-Key: " + kunci +
           "\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
respons = b""
while b"\r\n\r\n" not in respons:
    respons += s.recv(4096)
teks = respons.decode()
assert "101" in teks.splitlines()[0], teks
harap = base64.b64encode(hashlib.sha1(
    (kunci + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
assert harap in teks, (harap, teks)
print("handshake 101, accept cocok:", harap)
kirim_frame(s, 1, b"halo")
op, data = terima_frame(s)
assert (op, data) == (1, b"DZECK: HALO"), (op, data)
print("echo teks:", data)
kirim_frame(s, 1, b"x" * 200)
op, data = terima_frame(s)
assert op == 1 and len(data) == 207, (op, len(data))
print("echo 200 byte (panjang 126):", len(data))
kirim_frame(s, 9, b"pingdata")
op, data = terima_frame(s)
assert (op, data) == (10, b"pingdata"), (op, data)
print("ping -> pong:", data)
kirim_frame(s, 8, struct.pack(">H", 1000))
op, data = terima_frame(s)
assert op == 8, op
print("close dibalas")
s.close()
print("SEMUA LULUS")
EOF
if python3 "$TMP/ws-client.py" >"$TMP/ws-client.out" 2>&1 &&
   grep -q "SEMUA LULUS" "$TMP/ws-client.out"; then
    catat "ws server: handshake, echo, ping/pong, close (raw socket)" 0
else
    catat "ws server: handshake, echo, ping/pong, close (raw socket)" 1
    cat "$TMP/ws-client.out" "$TMP/websocket.log" 2>/dev/null
fi
kill "$PID_WS" 2>/dev/null || true
PID_WS=""

# --- 5. HTTPS client ke server TLS lokal -----------------------------
if command -v openssl >/dev/null 2>&1; then
    openssl req -x509 -newkey rsa:2048 -keyout "$TMP/tls-key.pem" \
        -out "$TMP/tls-cert.pem" -days 2 -nodes \
        -subj "/CN=localhost" \
        -addext "subjectAltName=DNS:localhost" >/dev/null 2>&1
    cat >"$TMP/tls-server.py" <<EOF
import socket, ssl, threading
konteks = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
konteks.load_cert_chain("$TMP/tls-cert.pem", "$TMP/tls-key.pem")
srv = socket.socket()
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", $PORT_TLS))
srv.listen(8)
def layani(conn):
    try:
        data = b""
        while b"\r\n\r\n" not in data:
            potong = conn.recv(4096)
            if not potong:
                return
            data += potong
        kepala, _, sisa = data.partition(b"\r\n\r\n")
        panjang = 0
        for baris in kepala.split(b"\r\n"):
            if baris.lower().startswith(b"content-length:"):
                panjang = int(baris.split(b":", 1)[1])
        while len(sisa) < panjang:
            sisa += conn.recv(4096)
        baris0 = kepala.split(b"\r\n")[0].decode()
        body = ("TLS-OK " + baris0 + " body=" + sisa[:panjang].decode()).encode()
        conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n"
                     b"Content-Length: " + str(len(body)).encode() +
                     b"\r\nConnection: close\r\n\r\n" + body)
    except Exception:
        pass
    finally:
        conn.close()
while True:
    mentah, _ = srv.accept()
    try:
        aman = konteks.wrap_socket(mentah, server_side=True)
    except Exception:
        mentah.close()
        continue
    threading.Thread(target=layani, args=(aman,), daemon=True).start()
EOF
    python3 "$TMP/tls-server.py" >"$TMP/tls-server.log" 2>&1 &
    PID_TLS=$!
    sleep 1
    cat >"$TMP/uji-https.dzeck" <<EOF
use stdlib::http;
fn main() {
    let r1: String = http::https_get_tanpa_verifikasi(
        "https://localhost:$PORT_TLS/halo");
    println(http::status_dari_respons(&r1));
    println(http::body_dari_respons(&r1));
    let r2: String = http::https_get("https://localhost:$PORT_TLS/halo");
    println(r2 == "");
    let r3: String = http::https_post("https://localhost:$PORT_TLS/kirim",
        "isi=dzeck", "application/x-www-form-urlencoded");
    println(http::status_dari_respons(&r3));
    println(http::body_dari_respons(&r3));
}
EOF
    if rantai "$TMP/uji-https.dzeck" "$TMP/run/uji-https" \
            >"$TMP/https.build.log" 2>&1 &&
       timeout 20 "$TMP/run/uji-https" >"$TMP/https.out" 2>&1 &&
       grep -qx "200" "$TMP/https.out" &&
       grep -q "TLS-OK GET /halo" "$TMP/https.out" &&
       grep -qx "true" "$TMP/https.out"; then
        catat "https client: tanpa-verifikasi lokal 200, self-signed ditolak terverifikasi" 0
    else
        catat "https client: tanpa-verifikasi lokal 200, self-signed ditolak terverifikasi" 1
        cat "$TMP/https.out" 2>/dev/null
        tail -n 5 "$TMP/https.build.log" 2>/dev/null
    fi
    if SSL_CERT_FILE="$TMP/tls-cert.pem" timeout 20 "$TMP/run/uji-https" \
            >"$TMP/https-ca.out" 2>&1 &&
       grep -q "TLS-OK POST /kirim" "$TMP/https-ca.out" &&
       grep -q "body=isi=dzeck" "$TMP/https-ca.out"; then
        catat "https client: terverifikasi CA lokal + POST body utuh" 0
    else
        catat "https client: terverifikasi CA lokal + POST body utuh" 1
        cat "$TMP/https-ca.out" 2>/dev/null
    fi
    kill "$PID_TLS" 2>/dev/null || true
    PID_TLS=""
else
    catat "https client: openssl tidak ada di sistem" 1
fi

echo "RINGKASAN BACKEND2: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
