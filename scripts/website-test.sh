#!/bin/sh
# Tes website: kompilasi rantai DZECK murni (bibit bootstrap/),
# jalankan, curl, periksa respons. Tanpa Rust, tanpa cc.
set -eu
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'kill "$PID" 2>/dev/null || true; rm -rf "$TMP"' EXIT

DZECKC_DZECK="$PWD/bootstrap/dzeckc-dzeck" ASM_DZECK="$PWD/bootstrap/asm-dzeck" \
LINK_DZECK="$PWD/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh examples/website.dzeck "$TMP/website"
# Contoh memakai port 8080; jalankan apa adanya.
"$TMP/website" > "$TMP/log.txt" 2>&1 &
PID=$!
i=0
while [ $i -lt 30 ]; do
    if curl -sf "http://localhost:8080/" >"$TMP/root.html" 2>/dev/null; then break; fi
    i=$((i + 1)); sleep 0.5
done
grep -q "Halo dari DZECK" "$TMP/root.html"
curl -sf "http://localhost:8080/api/halo" | grep -q "Halo dari DZECK"
curl -sf "http://localhost:8080/tentang" | grep -q "Tentang DZECK"
echo "OK: website merespons /, /api/halo, /tentang dengan benar"
