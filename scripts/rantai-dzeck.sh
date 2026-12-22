#!/bin/sh
# Rantai penuh tanpa cc: sumber .dzeck -> assembly -> .o -> executable.
# Semua alatnya DZECK: dzeckc-dzeck (compiler), asm, link.
# Pemakaian: DZECKC_DZECK=... ASM_DZECK=... LINK_DZECK=... \
#   sh scripts/rantai-dzeck.sh masukan.dzeck keluaran
set -eu
DZECKC_DZECK="${DZECKC_DZECK:-./dzeckc-dzeck}"
ASM_DZECK="${ASM_DZECK:-./asm-dzeck}"
LINK_DZECK="${LINK_DZECK:-./link-dzeck}"
MASUKAN="$1"
KELUARAN="$2"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$DZECKC_DZECK" "$MASUKAN" "$TMP/program.s"
"$ASM_DZECK" "$TMP/program.s" "$TMP/program.o"
"$LINK_DZECK" "$TMP/program.o" "$KELUARAN"
echo "OK: executable '$KELUARAN' dihasilkan tanpa cc"
