#!/bin/sh
# Bangun dzeck_<versi>_aarch64.deb NYATA untuk Termux:
# binary ELF AArch64 statis hasil target DZECK
# (tools/target.dzeck arm64-exe) dari sumber
# examples/termux/*.dzeck, dibangun rantai DZECK lokal
# dari bibit bootstrap x86-64. Tanpa sudo/root, tanpa
# clang/cc untuk binary ARM64-nya.
#
# Pakai: sh packaging/termux/build-aarch64-deb.sh [dir-keluaran]
# Versi: DZECK_VERSI (default 2.2.3).
#
# Isi paket (prefix Termux):
#   .../usr/bin/dzeck-halo dzeck-website dzeck-ular
#   .../usr/bin/dzeck-jalankan dzeck-termux (skrip sh)
#   .../usr/share/dzeck/examples/termux/*.dzeck
#   .../usr/share/doc/dzeck/TERMUX.md + LICENSE
# Batas jujur: ini program subset ARM64 + interpreter
# subset, BUKAN compiler penuh DZECK untuk ARM64.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$ROOT/dist}"
VERSI="${DZECK_VERSI:-2.2.3}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
PREF="$STAGE/data/data/com.termux/files/usr"
mkdir -p "$STAGE/DEBIAN" "$PREF/bin" \
    "$PREF/share/dzeck/examples/termux" \
    "$PREF/share/doc/dzeck"

# 1. Alat target dari rantai DZECK lokal (bibit bootstrap).
export DZECKC_DZECK="$ROOT/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$ROOT/bootstrap/asm-dzeck"
export LINK_DZECK="$ROOT/bootstrap/link-dzeck"
sh "$ROOT/scripts/rantai-dzeck.sh" "$ROOT/tools/target.dzeck" \
    "$STAGE/target-dzeck" >/dev/null

# 2. Binary ARM64 dari sumber .dzeck.
"$STAGE/target-dzeck" arm64-exe \
    "$ROOT/examples/termux/halo.dzeck" "$PREF/bin/dzeck-halo" >/dev/null
"$STAGE/target-dzeck" arm64-exe \
    "$ROOT/examples/termux/website.dzeck" "$PREF/bin/dzeck-website" >/dev/null
"$STAGE/target-dzeck" arm64-exe \
    "$ROOT/examples/termux/ular.dzeck" "$PREF/bin/dzeck-ular" >/dev/null
"$STAGE/target-dzeck" arm64-exe \
    "$ROOT/examples/termux/interpreter.dzeck" "$PREF/bin/dzeck-jalankan" >/dev/null

# 3. Verifikasi tiap binary benar ELF AArch64 statis.
for b in dzeck-halo dzeck-website dzeck-ular dzeck-jalankan; do
    if ! file "$PREF/bin/$b" | grep -q "ELF 64-bit.*ARM aarch64"; then
        echo "GAGAL: $b bukan ELF ARM aarch64:" >&2
        file "$PREF/bin/$b" >&2
        exit 1
    fi
    if command -v readelf >/dev/null 2>&1; then
        if ! readelf -h "$PREF/bin/$b" | grep -q "Machine:.*AArch64"; then
            echo "GAGAL: readelf $b bukan AArch64" >&2
            exit 1
        fi
        if readelf -l "$PREF/bin/$b" | grep -q "INTERP"; then
            echo "GAGAL: $b punya PT_INTERP (tidak statis)" >&2
            exit 1
        fi
    fi
done

# 4. Skrip peluncur + contoh + dokumen.
cp "$ROOT/packaging/termux/dzeck-termux.sh" "$PREF/bin/dzeck-termux"
cp "$ROOT"/examples/termux/*.dzeck \
    "$PREF/share/dzeck/examples/termux/"
cp "$ROOT/docs/TERMUX.md" "$PREF/share/doc/dzeck/"
cp "$ROOT/LICENSE" "$PREF/share/doc/dzeck/"

cat > "$STAGE/DEBIAN/control" <<CTRL
Package: dzeck
Version: $VERSI
Architecture: aarch64
Maintainer: dzeck <dugongyete-ui@users.noreply.github.com>
Homepage: https://dugongyete-ui.github.io/dzeck/
Description: DZECK subset ARM64 untuk Termux (halo, website, ular, interpreter)
 Binary ELF AArch64 statis hasil target DZECK dari sumber
 .dzeck: dzeck-halo, dzeck-website (server HTTP sederhana
 di localhost), dzeck-ular (game ular TUI), dzeck-jalankan
 (interpreter subset DZECK: String/Vec/struct/enum/
 impl/modul inline/match/closure/float/Map/generik), dan dzeck-termux (bantuan).
 Tanpa dependensi libc; pasang tanpa sudo/root dengan
 pkg install ./dzeck_${VERSI}_aarch64.deb
 .
 Batas jujur: compiler penuh DZECK untuk ARM64 belum ada;
 paket ini berisi program subset ARM64 yang sudah menjadi
 binary, bukan rantai compiler/assembler/linker ARM64.
CTRL

chmod 755 "$PREF/bin/"*
find "$STAGE" -type d -exec chmod 755 {} +
chmod 644 "$STAGE/DEBIAN/control" \
    "$PREF/share/dzeck/examples/termux/"*.dzeck \
    "$PREF/share/doc/dzeck/"*
rm -f "$STAGE/target-dzeck"
dpkg-deb --build -Zgzip --root-owner-group "$STAGE" \
    "$OUT/dzeck_${VERSI}_aarch64.deb" >/dev/null
echo "OK: $OUT/dzeck_${VERSI}_aarch64.deb"
