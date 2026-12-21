#!/bin/sh
# Bukti self-hosting tiga tahap:
# stage1 = dzeckc bootstrap (Rust) mengompilasi selfhost/dzeckc.dzeck
# stage2 = compiler DZECK hasil stage1 mengompilasi sumber yang sama
# stage3 = compiler DZECK hasil stage2 mengompilasi sumber yang sama
# Assembly stage2 dan stage3 wajib identik byte-per-byte.
set -eu
DZECKC="${1:-./target/release/dzeckc}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "stage1: bootstrap Rust mengompilasi selfhost/dzeckc.dzeck"
"$DZECKC" selfhost/dzeckc.dzeck -o "$TMP/stage2"
echo "stage2: compiler DZECK mengompilasi dirinya sendiri"
"$TMP/stage2" selfhost/dzeckc.dzeck "$TMP/stage2.s"
echo "stage3: hasil stage2 mengompilasi lagi"
cc "$TMP/stage2.s" -o "$TMP/stage3" -lm -lpthread -ldl
"$TMP/stage3" selfhost/dzeckc.dzeck "$TMP/stage3.s"
if cmp -s "$TMP/stage2.s" "$TMP/stage3.s"; then
    echo "OK: assembly stage2 dan stage3 identik byte-per-byte ($(wc -c < "$TMP/stage2.s") byte)"
else
    echo "GAGAL: assembly stage2 dan stage3 berbeda" >&2
    exit 1
fi
