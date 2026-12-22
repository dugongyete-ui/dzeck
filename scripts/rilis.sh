#!/bin/sh
# Bangun semua artefak rilis DZECK ke dist/ + SHA256SUMS.
# Pakai: sh scripts/rilis.sh [versi]
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSI="${1:-2.0.0}"
DIST="$ROOT/dist"
mkdir -p "$DIST"
export DZECK_VERSI="$VERSI"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# 1. Tarball sumber (tanpa target/dist/sisa contoh).
mkdir -p "$TMP/dzeck-$VERSI"
(cd "$ROOT" && tar cf - \
    --exclude=./target --exclude=./dist --exclude=./.git \
    --exclude=./catatan.txt --exclude=./showcase-catatan.txt \
    --exclude=./out.s --exclude=./web.pid \
    --exclude='*.db' --exclude='__pycache__' \
    .) | (cd "$TMP/dzeck-$VERSI" && tar xf -)
tar czf "$DIST/dzeck-$VERSI.tar.gz" -C "$TMP" "dzeck-$VERSI"

# 2. Paket Debian/Ubuntu amd64 (fungsional, bibit x86-64).
sh "$ROOT/packaging/debian/build-deb.sh" "$DIST"

# 3. Paket Termux aarch64 STRUKTUR-SAJA (tanpa binary).
sh "$ROOT/packaging/termux/build-struktur-deb.sh" "$DIST"

# 4. Zip Windows (struktur + installer; binary .exe belum ada).
mkdir -p "$TMP/windows/bin" "$TMP/windows/share/dzeck"
cp "$ROOT/packaging/windows/install.ps1" "$ROOT/packaging/windows/install.bat" \
    "$ROOT/packaging/windows/README-WINDOWS.md" "$TMP/windows/"
printf '%s\n' "Binary native Windows DZECK belum tersedia." \
    "Lihat ../README-WINDOWS.md. Jalur hari ini: WSL2 + paket Debian." \
    > "$TMP/windows/bin/README-BELUM-ADA-EXE.txt"
cp -r "$ROOT/stdlib" "$ROOT/tools" "$ROOT/examples" "$TMP/windows/share/dzeck/"
(cd "$TMP/windows" && zip -qr "$DIST/dzeck-$VERSI-windows.zip" .)

# 5. Tarball macOS (struktur + formula; binary Mac belum ada).
mkdir -p "$TMP/macos/bin" "$TMP/macos/share/dzeck"
cp "$ROOT/packaging/macos/dzeck.rb" "$ROOT/packaging/macos/README-MACOS.md" \
    "$TMP/macos/"
printf '%s\n' "Binary native macOS DZECK belum tersedia." \
    "Lihat ../README-MACOS.md." > "$TMP/macos/bin/README-BELUM-ADA-BINARY.txt"
cp -r "$ROOT/stdlib" "$ROOT/tools" "$ROOT/examples" "$TMP/macos/share/dzeck/"
tar czf "$DIST/dzeck-$VERSI-macos.tar.gz" -C "$TMP" macos

# 6. Checksum semua artefak.
(cd "$DIST" && sha256sum dzeck-$VERSI.tar.gz dzeck_${VERSI}_amd64.deb \
    dzeck_${VERSI}_aarch64-STRUKTUR-SAJA.deb dzeck-$VERSI-windows.zip \
    dzeck-$VERSI-macos.tar.gz > SHA256SUMS)

echo "Artefak rilis DZECK $VERSI di dist/:"
ls -lh "$DIST"
cat "$DIST/SHA256SUMS"
