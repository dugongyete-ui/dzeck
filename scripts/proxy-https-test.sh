#!/bin/sh
# Tes client HTTPS DZECK lewat proxy env (CONNECT tunnel +
# Proxy-Authorization Basic) ke server TLS lokal, dan tanpa proxy.
# Proxy python sederhana menuntut auth; kata sandi mengandung '@'
# yang di URL proxy ditulis ter-encode %40.
set -u
cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
trap 'kill $PID 2>/dev/null || true; rm -rf "$TMP"' EXIT
LULUS=0; TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then LULUS=$((LULUS + 1)); echo "LULUS: $1";
    else echo "GAGAL: $1"; fi
}
port_bebas() {
    python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()'
}
PORT_TLS="$(port_bebas)"
PORT_PROXY="$(port_bebas)"

openssl req -x509 -newkey rsa:2048 -keyout "$TMP/key.pem" \
    -out "$TMP/cert.pem" -days 2 -nodes -subj "/CN=localhost" \
    -addext "subjectAltName=DNS:localhost" >/dev/null 2>&1

cat >"$TMP/server.py" <<EOF
import base64, select, socket, ssl, threading
konteks = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
konteks.load_cert_chain("$TMP/cert.pem", "$TMP/key.pem")
catatan = open("$TMP/proxy.log", "a", buffering=1)

def layani_tls(conn):
    try:
        data = b""
        while b"\r\n\r\n" not in data:
            potong = conn.recv(4096)
            if not potong: return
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
        conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: " +
                     str(len(body)).encode() +
                     b"\r\nConnection: close\r\n\r\n" + body)
    except Exception:
        pass
    finally:
        conn.close()

def server_tls():
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", $PORT_TLS)); srv.listen(8)
    while True:
        mentah, _ = srv.accept()
        try:
            aman = konteks.wrap_socket(mentah, server_side=True)
        except Exception:
            mentah.close(); continue
        threading.Thread(target=layani_tls, args=(aman,), daemon=True).start()

def layani_proxy(klien):
    try:
        data = b""
        while b"\r\n\r\n" not in data:
            potong = klien.recv(4096)
            if not potong: return
            data += potong
        kepala, _, sisa = data.partition(b"\r\n\r\n")
        baris = kepala.split(b"\r\n")
        catatan.write(baris[0].decode() + "\n")
        auth = b""
        for b in baris[1:]:
            if b.lower().startswith(b"proxy-authorization:"):
                auth = b.split(b":", 1)[1].strip()
        benar = b"Basic " + base64.b64encode(b"pengguna:sandi@rahasia")
        catatan.write("auth-benar=" + str(auth == benar) + "\n")
        if auth != benar:
            klien.sendall(b"HTTP/1.1 407 Proxy Authentication Required\r\n"
                          b"Content-Length: 0\r\n\r\n")
            return
        tujuan = baris[0].split(b" ")[1].decode()
        host, port = tujuan.rsplit(":", 1)
        hulu = socket.create_connection((host, int(port)))
        klien.sendall(b"HTTP/1.1 200 Connection Established\r\n\r\n")
        if sisa: hulu.sendall(sisa)
        soket = [klien, hulu]
        while True:
            siap, _, _ = select.select(soket, [], [], 10)
            if not siap: break
            for s in siap:
                d = s.recv(16384)
                if not d: return
                (hulu if s is klien else klien).sendall(d)
    except Exception:
        pass
    finally:
        klien.close()

def server_proxy():
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", $PORT_PROXY)); srv.listen(8)
    while True:
        klien, _ = srv.accept()
        threading.Thread(target=layani_proxy, args=(klien,), daemon=True).start()

threading.Thread(target=server_tls, daemon=True).start()
server_proxy()
EOF
python3 "$TMP/server.py" >"$TMP/server.out" 2>&1 &
PID=$!
sleep 1

cat >"$TMP/uji.dzeck" <<EOF
use stdlib::http;
fn main() {
    let r1: String = http::https_get_tanpa_verifikasi(
        "https://localhost:$PORT_TLS/halo");
    println(http::status_dari_respons(&r1));
    println(http::body_dari_respons(&r1));
    let r2: String = http::https_post("https://localhost:$PORT_TLS/kirim",
        "isi=dzeck", "application/x-www-form-urlencoded");
    println(http::status_dari_respons(&r2));
    println(http::body_dari_respons(&r2));
}
EOF
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh "$TMP/uji.dzeck" "$TMP/uji" \
    >"$TMP/build.log" 2>&1
catat "program uji https terbangun rantai DZECK" $?

# 1. Tanpa proxy tetap berhasil (env proxy dikosongkan).
env -u https_proxy -u HTTPS_PROXY -u http_proxy -u HTTP_PROXY \
    SSL_CERT_FILE="$TMP/cert.pem" timeout 20 "$TMP/uji" \
    >"$TMP/langsung.out" 2>&1
if grep -q "TLS-OK GET /halo" "$TMP/langsung.out" &&
   grep -q "TLS-OK POST /kirim" "$TMP/langsung.out"; then
    catat "https_get/https_post langsung tanpa proxy" 0
else
    catat "https_get/https_post langsung tanpa proxy" 1
    cat "$TMP/langsung.out"
fi

# 2. Lewat proxy CONNECT + auth (sandi '@' ter-encode %40).
https_proxy="http://pengguna:sandi%40rahasia@127.0.0.1:$PORT_PROXY" \
HTTPS_PROXY="" http_proxy="" HTTP_PROXY="" no_proxy="" NO_PROXY="" \
    SSL_CERT_FILE="$TMP/cert.pem" timeout 20 "$TMP/uji" \
    >"$TMP/proxy.out" 2>&1
if grep -q "TLS-OK GET /halo" "$TMP/proxy.out" &&
   grep -q "TLS-OK POST /kirim" "$TMP/proxy.out" &&
   grep -qx "CONNECT localhost:$PORT_TLS HTTP/1.1" "$TMP/proxy.log" &&
   grep -qx "auth-benar=True" "$TMP/proxy.log"; then
    catat "https lewat proxy CONNECT + Proxy-Authorization Basic" 0
else
    catat "https lewat proxy CONNECT + Proxy-Authorization Basic" 1
    cat "$TMP/proxy.out" "$TMP/proxy.log" 2>/dev/null
fi

# 3. Auth proxy salah -> gagal (407), bukan diam-diam langsung.
https_proxy="http://pengguna:salah@127.0.0.1:$PORT_PROXY" \
HTTPS_PROXY="" http_proxy="" HTTP_PROXY="" no_proxy="" NO_PROXY="" \
    SSL_CERT_FILE="$TMP/cert.pem" timeout 20 "$TMP/uji" \
    >"$TMP/salah.out" 2>&1
if grep -qx "0" "$TMP/salah.out" && ! grep -q "TLS-OK" "$TMP/salah.out"; then
    catat "auth proxy salah ditolak (407)" 0
else
    catat "auth proxy salah ditolak (407)" 1
    cat "$TMP/salah.out"
fi

# 4. no_proxy melewati proxy yang salah -> langsung berhasil.
https_proxy="http://pengguna:salah@127.0.0.1:$PORT_PROXY" \
HTTPS_PROXY="" http_proxy="" HTTP_PROXY="" \
no_proxy="localhost" NO_PROXY="" \
    SSL_CERT_FILE="$TMP/cert.pem" timeout 20 "$TMP/uji" \
    >"$TMP/lewati.out" 2>&1
if grep -q "TLS-OK GET /halo" "$TMP/lewati.out"; then
    catat "no_proxy melewati proxy" 0
else
    catat "no_proxy melewati proxy" 1
    cat "$TMP/lewati.out"
fi

echo "RINGKASAN PROXY-HTTPS: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
