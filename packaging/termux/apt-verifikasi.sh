#!/bin/sh
# Verifikasi rantai hash repo apt Termux DZECK (lokal, offline):
#   Release --SHA256--> Packages(.gz) --SHA256/Size--> pool/*.deb
# dan, bila ada, tanda tangan GPG InRelease/Release.gpg
# terhadap kunci publik dzeck-archive-keyring.gpg.
#
# Pakai: sh packaging/termux/apt-verifikasi.sh [--ketat]
#   DZECK_APT_REPO=/path  repo lain (default docs/apt/termux)
# Tanpa --ketat, repo belum bertanda tangan hanya PERINGATAN
# (keadaan jujur hari ini, sumber memakai [trusted=yes]).
# Dengan --ketat, belum bertanda tangan = GAGAL (untuk gerbang
# rilis sesudah kunci GPG rilis dibuat).
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REPO="${DZECK_APT_REPO:-$ROOT/docs/apt/termux}"
KETAT=0
[ "${1:-}" = "--ketat" ] && KETAT=1

GAGAL=0
gagal() { echo "GAGAL: $1" >&2; GAGAL=1; }

RELEASE="$REPO/dists/stable/Release"
PACKAGES="$REPO/dists/stable/main/binary-aarch64/Packages"
[ -f "$RELEASE" ] || gagal "Release tidak ada: $RELEASE"
[ -f "$PACKAGES" ] || gagal "Packages tidak ada: $PACKAGES"
[ "$GAGAL" -eq 0 ] || exit 1

sha256_dari() { sha256sum "$1" | cut -d' ' -f1; }

# 1. Release -> Packages + Packages.gz (bagian SHA256 saja).
awk '/^SHA256:/{di=1;next} /^[A-Za-z]/{di=0} di&&NF==3{print $1, $2, $3}' \
    "$RELEASE" > "${TMPDIR:-/tmp}/dzeck-apt-release.$$"
trap 'rm -f "${TMPDIR:-/tmp}/dzeck-apt-release.$$"' EXIT
while read -r hash ukuran berkas; do
    jalur="$REPO/dists/stable/$berkas"
    if [ ! -f "$jalur" ]; then
        gagal "berkas indeks di Release hilang: $berkas"; continue
    fi
    [ "$(sha256_dari "$jalur")" = "$hash" ] \
        || gagal "SHA256 $berkas tidak cocok dengan Release"
    [ "$(stat -c %s "$jalur")" = "$ukuran" ] \
        || gagal "ukuran $berkas tidak cocok dengan Release"
done < "${TMPDIR:-/tmp}/dzeck-apt-release.$$"
echo "OK: Release -> Packages/Packages.gz hash+ukuran cocok"

# Packages.gz harus persis gzip dari Packages.
if gzip -dc "$PACKAGES.gz" | cmp -s - "$PACKAGES"; then
    echo "OK: Packages.gz adalah gzip persis dari Packages"
else
    gagal "Packages.gz bukan gzip persis dari Packages"
fi

# 2. Packages -> pool/*.deb (Filename/Size/SHA256 tiap stanza).
awk '
    /^Filename:/{f=$2} /^Size:/{s=$2} /^SHA256:/{h=$2}
    /^$/{if(f)print f, s, h; f=s=h=""}
    END{if(f)print f, s, h}' "$PACKAGES" \
    > "${TMPDIR:-/tmp}/dzeck-apt-packages.$$"
trap 'rm -f "${TMPDIR:-/tmp}/dzeck-apt-release.$$" "${TMPDIR:-/tmp}/dzeck-apt-packages.$$"' EXIT
[ -s "${TMPDIR:-/tmp}/dzeck-apt-packages.$$" ] \
    || gagal "Packages kosong/tidak terbaca"
while read -r berkas ukuran hash; do
    jalur="$REPO/$berkas"
    if [ ! -f "$jalur" ]; then
        gagal "paket di Packages hilang dari pool: $berkas"; continue
    fi
    [ "$(sha256_dari "$jalur")" = "$hash" ] \
        || gagal "SHA256 $berkas tidak cocok dengan Packages"
    [ "$(stat -c %s "$jalur")" = "$ukuran" ] \
        || gagal "ukuran $berkas tidak cocok dengan Packages"
    echo "OK: $berkas hash+ukuran cocok"
done < "${TMPDIR:-/tmp}/dzeck-apt-packages.$$"

# 3. Tanda tangan GPG (bila ada).
INRELEASE="$REPO/dists/stable/InRelease"
KEYRING="$REPO/dzeck-archive-keyring.gpg"
if [ -f "$INRELEASE" ]; then
    if [ ! -f "$KEYRING" ]; then
        gagal "InRelease ada tetapi dzeck-archive-keyring.gpg hilang"
    elif command -v gpgv >/dev/null 2>&1; then
        if gpgv --keyring "$KEYRING" "$INRELEASE" >/dev/null 2>&1; then
            echo "OK: InRelease terverifikasi gpgv dengan kunci publik repo"
        else
            gagal "InRelease TIDAK terverifikasi dengan kunci publik repo"
        fi
        # Isi clearsign InRelease harus sama persis dengan
        # Release polos; kalau tidak, salah satunya basi.
        awk '
            /^-----BEGIN PGP SIGNED MESSAGE-----/{di=1; next}
            di && /^Hash:/{next}
            di && !mulai && /^$/{mulai=1; next}
            /^-----BEGIN PGP SIGNATURE-----/{exit}
            mulai{sub(/^- /,""); print}' "$INRELEASE" \
            > "${TMPDIR:-/tmp}/dzeck-apt-inrelease.$$"
        if cmp -s "${TMPDIR:-/tmp}/dzeck-apt-inrelease.$$" "$RELEASE"; then
            echo "OK: isi InRelease sama persis dengan Release"
        else
            gagal "isi InRelease berbeda dari Release (tanda tangan basi; tandatangani ulang)"
        fi
        rm -f "${TMPDIR:-/tmp}/dzeck-apt-inrelease.$$"
    else
        echo "PERINGATAN: gpgv tidak ada; tanda tangan tidak diperiksa" >&2
        [ "$KETAT" -eq 1 ] && GAGAL=1
    fi
else
    echo "PERINGATAN: repo BELUM bertanda tangan GPG (tidak ada" >&2
    echo "  InRelease); sumber apt masih butuh [trusted=yes]." >&2
    echo "  Tandatangani: docs/KEAMANAN.md + apt-tandatangani.sh" >&2
    [ "$KETAT" -eq 1 ] && GAGAL=1
    # Tanda tangan lepas yatim tanpa InRelease = sisa basi.
    [ -f "$REPO/dists/stable/Release.gpg" ] \
        && gagal "Release.gpg ada tanpa InRelease (sisa tanda tangan basi)"
fi

if [ "$GAGAL" -ne 0 ]; then
    echo "apt-verifikasi: GAGAL" >&2
    exit 1
fi
echo "apt-verifikasi: OK"
