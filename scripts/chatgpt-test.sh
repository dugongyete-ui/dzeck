#!/bin/sh
# Tes contoh ChatGPT sederhana 100% DZECK
# (examples/chatgpt.dzeck): UI chat gelap di GET /, API
# POST /api/chat dengan jawaban lokal (sapaan, fib, jam
# WIB, riwayat dari request, fallback), dan server tetap
# hidup sesudah 10 request beruntun.
#
# Dibangun lewat rantai DZECK tanpa cc langsung dari bibit
# bootstrap/ (bibit terbukti mengompilasi stdlib
# http/json/waktu yang dipakai contoh ini).
# Port tes: env CHATGPT_PORT (bawaan 18082).
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
trap 'if [ -n "$PID_SERVER" ]; then kill "$PID_SERVER" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT="${CHATGPT_PORT:-18082}"
DASAR="http://127.0.0.1:$PORT"

# --- 1. Bangun contoh lewat rantai DZECK ------------------------------
if DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
   ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
   LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
   DZECK_STDLIB="$AKAR/stdlib" \
   sh scripts/rantai-dzeck.sh examples/chatgpt.dzeck \
   "$TMP/chatgpt" >"$TMP/build.log" 2>&1; then
    catat "chatgpt: examples/chatgpt.dzeck terbangun rantai DZECK" 0
else
    catat "chatgpt: examples/chatgpt.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/build.log"
    echo "RINGKASAN CHATGPT: $LULUS/$TOTAL lulus"
    exit 1
fi

# --- 2. Jalankan server, tunggu siap ----------------------------------
"$TMP/chatgpt" "$PORT" >"$TMP/server.log" 2>&1 &
PID_SERVER=$!
ok=1
i=0
while [ $i -lt 40 ]; do
    if curl -sf "$DASAR/api/health" >"$TMP/health.json" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] && grep -q '"status":"ok"' "$TMP/health.json" &&
   grep -q '"model":"dzeck-lokal"' "$TMP/health.json"; then
    catat "chatgpt curl GET /api/health -> 200 status ok" 0
else
    catat "chatgpt curl GET /api/health -> 200 status ok" 1
    cat "$TMP/server.log" 2>/dev/null
fi

# --- 3. GET / -> UI chat gelap -----------------------------------------
kode="$(curl -s -o "$TMP/index.html" -w '%{http_code}' "$DASAR/")"
if [ "$kode" = "200" ] &&
   grep -q '<title>Chat DZECK</title>' "$TMP/index.html" &&
   grep -q 'background:#212121' "$TMP/index.html" &&
   grep -q "/api/chat" "$TMP/index.html" &&
   grep -q 'id="masukan"' "$TMP/index.html"; then
    catat "chatgpt curl GET / -> 200 UI chat gelap + form + fetch /api/chat" 0
else
    catat "chatgpt curl GET / -> 200 UI chat (dapat $kode)" 1
    head -c 400 "$TMP/index.html" 2>/dev/null
    echo
fi

# chat <pesan-json> <berkas-keluaran>; mencetak kode HTTP.
chat() {
    curl -s -o "$2" -w '%{http_code}' -X POST \
        -H 'Content-Type: application/json' -d "$1" \
        "$DASAR/api/chat"
}

# --- 4. POST /api/chat: sapaan, fib, jam, bantuan, fallback ------------
kode="$(chat '{"pesan":"halo"}' "$TMP/halo.json")"
if [ "$kode" = "200" ] && grep -q '"jawaban":"Halo!' "$TMP/halo.json" &&
   grep -q '"model":"dzeck-lokal"' "$TMP/halo.json"; then
    catat "chatgpt curl POST halo -> jawaban sapaan" 0
else
    catat "chatgpt curl POST halo -> jawaban sapaan (dapat $kode)" 1
    cat "$TMP/halo.json" 2>/dev/null; echo
fi

kode="$(chat '{"pesan":"fib 10"}' "$TMP/fib.json")"
if [ "$kode" = "200" ] && grep -qF 'fib(10) = 55' "$TMP/fib.json"; then
    catat "chatgpt curl POST fib 10 -> fib(10) = 55" 0
else
    catat "chatgpt curl POST fib 10 -> 55 (dapat $kode)" 1
    cat "$TMP/fib.json" 2>/dev/null; echo
fi

kode="$(chat '{"pesan":"jam berapa sekarang?"}' "$TMP/jam.json")"
if [ "$kode" = "200" ] && grep -q 'Sekarang ' "$TMP/jam.json" &&
   grep -q 'WIB' "$TMP/jam.json"; then
    catat "chatgpt curl POST jam berapa -> jam WIB sekarang" 0
else
    catat "chatgpt curl POST jam berapa -> WIB (dapat $kode)" 1
    cat "$TMP/jam.json" 2>/dev/null; echo
fi

kode="$(chat '{"pesan":"ceritakan dongeng"}' "$TMP/fallback.json")"
if [ "$kode" = "200" ] && grep -q 'belum paham' "$TMP/fallback.json"; then
    catat "chatgpt curl POST di luar aturan -> fallback jujur" 0
else
    catat "chatgpt curl POST fallback (dapat $kode)" 1
    cat "$TMP/fallback.json" 2>/dev/null; echo
fi

# --- 5. Riwayat dari request -------------------------------------------
kode="$(chat '{"pesan":"tadi saya bilang apa?","riwayat":[{"peran":"pengguna","teks":"halo dzeck"},{"peran":"asisten","teks":"Halo!"}]}' "$TMP/riwayat.json")"
if [ "$kode" = "200" ] && grep -q 'halo dzeck' "$TMP/riwayat.json" &&
   grep -q '"riwayat":2' "$TMP/riwayat.json"; then
    catat "chatgpt curl POST riwayat -> ingat pesan pengguna terakhir" 0
else
    catat "chatgpt curl POST riwayat (dapat $kode)" 1
    cat "$TMP/riwayat.json" 2>/dev/null; echo
fi

# --- 6. Galat: JSON rusak 400, pesan kosong 400, metode 405, rute 404 --
kode="$(curl -s -o "$TMP/rusak.json" -w '%{http_code}' -X POST \
    -d 'bukan json' "$DASAR/api/chat")"
kode2="$(chat '{"pesan":"  "}' "$TMP/kosong.json")"
if [ "$kode" = "400" ] && [ "$kode2" = "400" ] &&
   grep -q '"error"' "$TMP/rusak.json" &&
   grep -q '"error"' "$TMP/kosong.json"; then
    catat "chatgpt curl POST JSON rusak/pesan kosong -> 400 JSON" 0
else
    catat "chatgpt curl POST galat -> 400 (dapat $kode/$kode2)" 1
fi

kode="$(curl -s -o "$TMP/metode.json" -w '%{http_code}' "$DASAR/api/chat")"
kode2="$(curl -s -o "$TMP/rute.json" -w '%{http_code}' "$DASAR/tidak-ada")"
if [ "$kode" = "405" ] && [ "$kode2" = "404" ]; then
    catat "chatgpt curl GET /api/chat -> 405, GET /tidak-ada -> 404" 0
else
    catat "chatgpt curl 405/404 (dapat $kode/$kode2)" 1
fi

# --- 7. Sepuluh request beruntun, server tetap hidup -------------------
berhasil=0
i=1
while [ $i -le 10 ]; do
    kode="$(chat "{\"pesan\":\"fib $i\"}" "$TMP/beruntun.json")"
    if [ "$kode" = "200" ] && grep -q '"jawaban":"fib(' "$TMP/beruntun.json"; then
        berhasil=$((berhasil + 1))
    fi
    i=$((i + 1))
done
if [ "$berhasil" -eq 10 ] &&
   curl -sf "$DASAR/api/health" >"$TMP/health2.json" 2>/dev/null &&
   grep -q '"status":"ok"' "$TMP/health2.json"; then
    catat "chatgpt 10 request beruntun semua 200, server tetap hidup" 0
else
    catat "chatgpt 10 request beruntun (berhasil $berhasil/10)" 1
    cat "$TMP/server.log" 2>/dev/null
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""

echo "RINGKASAN CHATGPT: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
