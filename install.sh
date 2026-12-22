#!/bin/sh
# Installer DZECK satu perintah: memasang rantai bootstrap
# (compiler + assembler + linker DZECK), stdlib, dan tools
# (pkg/doc/fmt dibangun dari sumber .dzeck oleh rantai itu
# sendiri) ke ~/.local/dzeck. Tanpa Rust, tanpa cc.
#
#   sh install.sh
#   export PATH="$HOME/.local/dzeck/bin:$PATH"
#   dzeckc hello.dzeck -o hello && ./hello
#
# Tujuan bisa diganti: DZECK_HOME=/path/lain sh install.sh
# Batas: binary bootstrap Linux x86-64 glibc (lihat
# bootstrap/README.md dan docs/TERMUX_ARM64.md).
set -eu

SUMBER="$(cd "$(dirname "$0")" && pwd)"
TUJUAN="${DZECK_HOME:-$HOME/.local/dzeck}"

if [ ! -x "$SUMBER/bootstrap/dzeckc-dzeck" ]; then
    echo "error: bootstrap/dzeckc-dzeck tidak ditemukan di $SUMBER" >&2
    exit 1
fi

# Verifikasi hash bibit sebelum memasang apa pun.
if command -v sha256sum >/dev/null 2>&1; then
    (cd "$SUMBER/bootstrap" && sha256sum -c SHA256SUMS >/dev/null)
    echo "OK: hash bibit bootstrap cocok (SHA256SUMS)"
fi

mkdir -p "$TUJUAN/bin" "$TUJUAN/stdlib" "$TUJUAN/tools" \
    "$TUJUAN/examples" "$TUJUAN/scripts"
cp "$SUMBER/bootstrap/dzeckc-dzeck" "$SUMBER/bootstrap/asm-dzeck" \
    "$SUMBER/bootstrap/link-dzeck" "$TUJUAN/bin/"
cp "$SUMBER"/stdlib/*.dzeck "$TUJUAN/stdlib/"
cp "$SUMBER/stdlib/README.md" "$TUJUAN/stdlib/" 2>/dev/null || true
cp "$SUMBER"/tools/*.dzeck "$TUJUAN/tools/"
cp "$SUMBER/tools/README.md" "$TUJUAN/tools/" 2>/dev/null || true
cp "$SUMBER/examples/hello.dzeck" "$SUMBER/examples/website.dzeck" \
    "$TUJUAN/examples/"
cp "$SUMBER/scripts/rantai-dzeck.sh" "$TUJUAN/scripts/"
chmod +x "$TUJUAN/bin/dzeckc-dzeck" "$TUJUAN/bin/asm-dzeck" \
    "$TUJUAN/bin/link-dzeck"

# Pembungkus dzeckc: sumber -> executable lewat rantai DZECK.
cat >"$TUJUAN/bin/dzeckc" <<'EOF'
#!/bin/sh
# dzeckc <sumber.dzeck> -o <executable>
# dzeckc <sumber.dzeck> [keluaran.s]   (assembly saja)
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
export DZECK_STDLIB="${DZECK_STDLIB:-$DIR/stdlib}"
if [ "${2:-}" = "-o" ] && [ -n "${3:-}" ]; then
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    "$DIR/bin/dzeckc-dzeck" "$1" "$TMP/program.s"
    "$DIR/bin/asm-dzeck" "$TMP/program.s" "$TMP/program.o"
    "$DIR/bin/link-dzeck" "$TMP/program.o" "$3"
    chmod +x "$3"
    echo "OK: executable '$3' dihasilkan tanpa cc"
else
    exec "$DIR/bin/dzeckc-dzeck" "$@"
fi
EOF
chmod +x "$TUJUAN/bin/dzeckc"
cp "$TUJUAN/bin/dzeckc" "$TUJUAN/bin/dzeck"

# Bangun tools dari sumber .dzeck dengan rantai yang baru dipasang.
for alat in pkg doc fmt; do
    DZECK_STDLIB="$TUJUAN/stdlib" \
        "$TUJUAN/bin/dzeckc" "$TUJUAN/tools/$alat.dzeck" \
        -o "$TUJUAN/bin/$alat" >/dev/null
    chmod +x "$TUJUAN/bin/$alat"
    echo "OK: tools/$alat.dzeck dibangun -> bin/$alat"
done

echo "OK: DZECK terpasang di $TUJUAN"
echo "Tambahkan ke PATH:"
echo "  export PATH=\"$TUJUAN/bin:\$PATH\""
echo "Coba:"
echo "  dzeckc $TUJUAN/examples/hello.dzeck -o /tmp/hello && /tmp/hello"
echo "  dzeckc $TUJUAN/examples/website.dzeck -o /tmp/website && /tmp/website"
