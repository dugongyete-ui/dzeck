#!/bin/sh
# Bangun dzeck_<versi>_amd64.deb dari bibit bootstrap + tools DZECK.
# Pakai: sh packaging/debian/build-deb.sh [dir-keluaran]
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$ROOT/dist}"
VERSI="${DZECK_VERSI:-2.0.0}"
mkdir -p "$OUT"
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/DEBIAN" "$STAGE/usr/bin" \
    "$STAGE/usr/share/dzeck/stdlib" "$STAGE/usr/share/dzeck/tools" \
    "$STAGE/usr/share/dzeck/examples" "$STAGE/usr/share/doc/dzeck"
sed "s/^Version:.*/Version: $VERSI/" "$ROOT/packaging/debian/control" \
    > "$STAGE/DEBIAN/control"
# Verifikasi bibit sebelum dikemas.
(cd "$ROOT/bootstrap" && sha256sum -c SHA256SUMS >/dev/null)
cp "$ROOT/bootstrap/dzeckc-dzeck" "$ROOT/bootstrap/asm-dzeck" \
    "$ROOT/bootstrap/link-dzeck" "$STAGE/usr/bin/"
cp "$ROOT/packaging/debian/dzeckc-wrapper.sh" "$STAGE/usr/bin/dzeckc"
# pkg + debug dibangun dari sumber .dzeck oleh rantai DZECK.
export DZECKC_DZECK="$ROOT/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$ROOT/bootstrap/asm-dzeck"
export LINK_DZECK="$ROOT/bootstrap/link-dzeck"
sh "$ROOT/scripts/rantai-dzeck.sh" "$ROOT/tools/pkg.dzeck" "$STAGE/usr/bin/pkg" >/dev/null
sh "$ROOT/scripts/rantai-dzeck.sh" "$ROOT/tools/debug.dzeck" "$STAGE/usr/bin/dzeck-debug" >/dev/null
cp "$ROOT"/stdlib/*.dzeck "$STAGE/usr/share/dzeck/stdlib/"
cp "$ROOT/stdlib/README.md" "$STAGE/usr/share/dzeck/stdlib/" 2>/dev/null || true
cp "$ROOT"/tools/*.dzeck "$STAGE/usr/share/dzeck/tools/"
cp "$ROOT/tools/README.md" "$STAGE/usr/share/dzeck/tools/" 2>/dev/null || true
cp "$ROOT"/examples/*.dzeck "$STAGE/usr/share/dzeck/examples/"
cp -r "$ROOT/examples/situs" "$ROOT/examples/modul" "$STAGE/usr/share/dzeck/examples/"
cp "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$ROOT/LICENSE" \
    "$STAGE/usr/share/doc/dzeck/"
chmod 755 "$STAGE/usr/bin/"*
find "$STAGE" -type d -exec chmod 755 {} +
chmod 644 "$STAGE/DEBIAN/control"
dpkg-deb --build --root-owner-group "$STAGE" \
    "$OUT/dzeck_${VERSI}_amd64.deb" >/dev/null
echo "OK: $OUT/dzeck_${VERSI}_amd64.deb"
