#!/bin/sh
# Buat .deb aarch64 STRUKTUR-SAJA (tanpa binary) untuk bukti
# format paket Termux. Bukan paket fungsional.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$ROOT/dist}"; VERSI="${DZECK_VERSI:-2.1.0}"
mkdir -p "$OUT"
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
PREF="$STAGE/data/data/com.termux/files/usr"
mkdir -p "$STAGE/DEBIAN" "$PREF/share/dzeck"
cat > "$STAGE/DEBIAN/control" <<CTRL
Package: dzeck
Version: $VERSI
Architecture: aarch64
Maintainer: dzeck <dugongyete-ui@users.noreply.github.com>
Depends: libc++, libsqlite, openssl
Homepage: https://dugongyete-ui.github.io/dzeck/
Description: DZECK (STRUKTUR SAJA, binary ARM64 belum ada)
 Paket struktur untuk membuktikan format .deb Termux.
 TIDAK berisi binary dan TIDAK membuat dzeck bisa jalan.
 Lihat packaging/termux/README.md.
CTRL
cp "$ROOT/packaging/termux/README.md" "$PREF/share/dzeck/"
cp -r "$ROOT/stdlib" "$PREF/share/dzeck/"
find "$STAGE" -type d -exec chmod 755 {} +
chmod 644 "$STAGE/DEBIAN/control"
dpkg-deb --build --root-owner-group "$STAGE" \
    "$OUT/dzeck_${VERSI}_aarch64-STRUKTUR-SAJA.deb" >/dev/null
echo "OK: $OUT/dzeck_${VERSI}_aarch64-STRUKTUR-SAJA.deb (tanpa binary)"
