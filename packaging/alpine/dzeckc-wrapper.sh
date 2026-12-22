#!/bin/sh
# dzeckc <sumber.dzeck> -o <executable>  |  dzeckc <sumber.dzeck> [keluaran.s]
# Sama dengan packaging/debian/dzeckc-wrapper.sh; di Alpine
# executable hasil link-dzeck masih dinamis glibc (lihat
# packaging/alpine/README.md), program subset statis dibuat
# dengan dzeck-target linux-musl-exe.
set -eu
export DZECK_STDLIB="${DZECK_STDLIB:-/usr/share/dzeck/stdlib}"
if [ "${2:-}" = "-o" ] && [ -n "${3:-}" ]; then
    TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
    /usr/bin/dzeckc-dzeck "$1" "$TMP/program.s"
    /usr/bin/asm-dzeck "$TMP/program.s" "$TMP/program.o"
    /usr/bin/link-dzeck "$TMP/program.o" "$3"
    chmod +x "$3"
    echo "OK: executable '$3' dihasilkan tanpa cc"
else
    exec /usr/bin/dzeckc-dzeck "$@"
fi
