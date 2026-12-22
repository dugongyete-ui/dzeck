#!/bin/sh
# Bukti self-hosting sesudah bootstrap Rust DIHAPUS:
# bibit binary bootstrap/ (gen1) mengompilasi selfhost/dzeckc.dzeck,
# rantai DZECK membangun compiler generasi kedua (gen2) dari sumber
# yang sama, lalu gen1 dan gen2 mengompilasi sumber itu lagi.
# Assembly gen1 dan gen2 wajib identik byte-per-byte.
# (Skrip lama memakai dzeckc Rust sebagai stage1; jalur itu sudah
# tidak ada. Bukti penuh: scripts/paritas-test.sh.)
set -eu
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

(cd bootstrap && sha256sum -c SHA256SUMS)
echo "gen1: bibit bootstrap/ mengompilasi selfhost/dzeckc.dzeck"
bootstrap/dzeckc-dzeck selfhost/dzeckc.dzeck "$TMP/gen1.s"
echo "gen2: rantai DZECK membangun compiler generasi kedua"
DZECKC_DZECK="$PWD/bootstrap/dzeckc-dzeck" ASM_DZECK="$PWD/bootstrap/asm-dzeck" \
LINK_DZECK="$PWD/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck "$TMP/dzeckc-gen2"
"$TMP/dzeckc-gen2" selfhost/dzeckc.dzeck "$TMP/gen2.s"
if cmp -s "$TMP/gen1.s" "$TMP/gen2.s"; then
    echo "OK: assembly gen1 dan gen2 identik byte-per-byte ($(wc -c < "$TMP/gen1.s") byte)"
else
    echo "GAGAL: assembly gen1 dan gen2 berbeda" >&2
    exit 1
fi
