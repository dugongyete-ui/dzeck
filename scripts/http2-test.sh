#!/bin/sh
# Tes fase 44: server HTTP/2 cleartext (h2c) stdlib::http2
# + contoh examples/http2.dzeck.
#
# Lawan uji utama adalah klien HTTP/2 nyata di VM: curl
# --http2-prior-knowledge (nghttp2) untuk GET/POST/404/
# header Huffman/flow control body 200000 byte/dua URL
# satu koneksi. Kasus frame yang tidak bisa dipaksa dari
# curl (multiplexing berselang-seling, CONTINUATION,
# pseudo-header hilang, preface/HPACK rusak, PING,
# WINDOW_UPDATE, GOAWAY) diuji klien mentah
# scripts/http2-klien-uji.py yang menulis frame + HPACK
# sendiri. Bila curl tanpa dukungan HTTP/2, pemeriksaan
# curl dilaporkan GAGAL (bukan dilewati diam-diam).
#
# Dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
trap 'kill $PID 2>/dev/null; rm -rf "$TMP"' EXIT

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
berisi() {
    grep -qF "$2" "$1"
}

# --- 1. Bangun contoh --------------------------------------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh examples/http2.dzeck \
    "$TMP/http2" >"$TMP/build.log" 2>&1
catat "contoh: examples/http2.dzeck terbangun rantai DZECK" $?
if [ ! -x "$TMP/http2" ]; then
    tail -n 10 "$TMP/build.log"
    echo "hasil: $LULUS/$TOTAL lulus"
    exit 1
fi

# Port bebas dari kernel.
PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')"
"$TMP/http2" "$PORT" >"$TMP/server.log" 2>&1 &
PID=$!
i=0
while [ "$i" -lt 50 ]; do
    if curl -s --max-time 2 --http2-prior-knowledge \
            "http://127.0.0.1:$PORT/" >"$TMP/siap.out" 2>/dev/null; then
        break
    fi
    sleep 0.2
    i=$((i + 1))
done
berisi "$TMP/siap.out" "Halo HTTP/2 DZECK"
catat "server: siap menerima h2c di port $PORT" $?

CURL="curl -s --max-time 10 --http2-prior-knowledge"
DASAR="http://127.0.0.1:$PORT"

# --- 2. curl (nghttp2) klien nyata -------------------------------------
$CURL -w '\nversi=%{http_version} kode=%{http_code}\n' \
    "$DASAR/halo" >"$TMP/halo.out" 2>&1
berisi "$TMP/halo.out" '"protokol":"HTTP/2"' \
    && berisi "$TMP/halo.out" "versi=2 kode=200"
catat "curl: GET /halo 200 versi HTTP/2 isi benar" $?

$CURL -d 'isi-post-123' "$DASAR/echo" >"$TMP/echo.out" 2>&1
berisi "$TMP/echo.out" "isi-post-123"
catat "curl: POST /echo body DATA kembali utuh" $?

$CURL -H 'x-uji: nilai-dari-curl' "$DASAR/header" \
    >"$TMP/header.out" 2>&1
berisi "$TMP/header.out" "nilai-dari-curl"
catat "curl: header kustom (HPACK/Huffman nghttp2) sampai" $?

$CURL -w '\nkode=%{http_code}\n' "$DASAR/tidak-ada" \
    >"$TMP/404.out" 2>&1
berisi "$TMP/404.out" "rute tidak ditemukan" \
    && berisi "$TMP/404.out" "kode=404"
catat "curl: rute tak dikenal 404 JSON" $?

$CURL "$DASAR/besar" >"$TMP/besar.out" 2>&1
UKURAN="$(wc -c <"$TMP/besar.out" | tr -d ' ')"
[ "$UKURAN" = "200000" ]
catat "curl: GET /besar 200000 byte (flow control) ukuran=$UKURAN" $?

head -c 70000 /dev/zero | tr '\0' 'b' >"$TMP/post-besar.txt"
$CURL --data-binary @"$TMP/post-besar.txt" "$DASAR/echo" \
    >"$TMP/echo-besar.out" 2>&1
UKURAN="$(wc -c <"$TMP/echo-besar.out" | tr -d ' ')"
[ "$UKURAN" = "70000" ]
catat "curl: POST 70000 byte echo utuh ukuran=$UKURAN" $?

$CURL "$DASAR/" "$DASAR/halo" >"$TMP/dua.out" 2>&1
berisi "$TMP/dua.out" "Halo HTTP/2 DZECK" \
    && berisi "$TMP/dua.out" '"pesan":"halo"'
catat "curl: dua URL satu koneksi (stream berurutan)" $?

$CURL -I "$DASAR/" >"$TMP/head.out" 2>&1
berisi "$TMP/head.out" "HTTP/2 200" \
    && berisi "$TMP/head.out" "content-length: 18"
catat "curl: HEAD 200 content-length tanpa body" $?

# --- 3. Klien mentah frame + HPACK --------------------------------------
python3 scripts/http2-klien-uji.py "$PORT" \
    >"$TMP/mentah.out" 2>&1
STATUS_MENTAH=$?
cat "$TMP/mentah.out"
for nama in \
    "preface + SETTINGS server + SETTINGS ACK" \
    "PING dibalas ACK payload sama" \
    "GET pseudo-header + Huffman RFC sampai handler" \
    "tabel dinamis HPACK (indexed 62)" \
    "POST body DATA dua frame + WINDOW_UPDATE" \
    "dua stream multiplex satu koneksi" \
    "WINDOW_UPDATE klien diterima, GET lanjut" \
    "frame tak dikenal diabaikan" \
    "pseudo-header :path hilang -> RST_STREAM" \
    "blok header HEADERS+CONTINUATION" \
    "GOAWAY klien menutup koneksi" \
    "preface rusak -> GOAWAY PROTOCOL_ERROR" \
    "frame pertama bukan SETTINGS -> GOAWAY" \
    "HPACK rusak -> GOAWAY COMPRESSION_ERROR"
do
    berisi "$TMP/mentah.out" "LULUS: mentah: $nama"
    catat "mentah: $nama" $?
done
[ "$STATUS_MENTAH" -eq 0 ]
catat "mentah: klien uji keluar 0" $?

# Server masih hidup sesudah semua galat protokol di atas.
$CURL "$DASAR/" >"$TMP/akhir.out" 2>&1
berisi "$TMP/akhir.out" "Halo HTTP/2 DZECK"
catat "server: tetap hidup sesudah frame rusak" $?

echo "hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
