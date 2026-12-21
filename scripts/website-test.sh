#!/bin/sh
# Tes website: kompilasi, jalankan, curl, periksa respons.
set -eu
DZECKC="${1:-./target/release/dzeckc}"
PORT="${2:-18080}"
TMP="$(mktemp -d)"
trap 'kill "$PID" 2>/dev/null || true; rm -rf "$TMP"' EXIT

"$DZECKC" examples/website.dzeck -o "$TMP/website"
# Contoh memakai port 8080; jalankan apa adanya.
"$TMP/website" > "$TMP/log.txt" 2>&1 &
PID=$!
i=0
while [ $i -lt 30 ]; do
    if curl -sf "http://localhost:8080/" > "$TMP/root.html" 2>/dev/null; then break; fi
    i=$((i + 1)); sleep 0.5
done
grep -q "Halo dari DZECK" "$TMP/root.html"
curl -sf "http://localhost:8080/api/halo" | grep -q "Halo dari DZECK"
curl -sf "http://localhost:8080/tentang" | grep -q "Tentang DZECK"
echo "OK: website merespons /, /api/halo, /tentang dengan benar"
