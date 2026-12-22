#!/bin/sh
# Bangun ulang repo apt Termux DZECK sendiri di docs/apt/termux/
# (disajikan GitHub Pages sebagai
#  https://dugongyete-ui.github.io/dzeck/apt/termux ).
#
# Pakai: sh packaging/termux/build-apt-repo.sh [berkas.deb ...]
# Tanpa argumen: memakai dist/dzeck_*_aarch64.deb terbaru.
# Bila .deb belum ada, bangun dulu:
#   sh packaging/termux/build-aarch64-deb.sh
#
# Struktur yang dihasilkan (format repo Debian/apt biasa,
# suite "stable", komponen "main", arsitektur "aarch64"):
#   docs/apt/termux/dists/stable/Release
#   docs/apt/termux/dists/stable/main/binary-aarch64/Packages
#   docs/apt/termux/dists/stable/main/binary-aarch64/Packages.gz
#   docs/apt/termux/pool/main/d/dzeck/dzeck_<versi>_aarch64.deb
#
# Pengguna Termux (sekali tambah sumber, lalu seperti python):
#   echo 'deb [trusted=yes] https://dugongyete-ui.github.io/dzeck/apt/termux stable main' \
#       > $PREFIX/etc/apt/sources.list.d/dzeck.list
#   pkg update && pkg install dzeck
#
# KEAMANAN JUJUR: repo ini BELUM ditandatangani GPG
# (tidak ada InRelease/Release.gpg), karena itu baris sumber
# memakai [trusted=yes]: apt melewati verifikasi tanda tangan
# Release. Hash SHA256 di Packages/Release tetap diperiksa apt
# terhadap berkas yang diunduh, tetapi hash itu sendiri tidak
# bertanda tangan, jadi keaslian repo hanya dijaga HTTPS
# GitHub Pages. Jangan tambahkan sumber ini bila tidak percaya
# pada repo GitHub dugongyete-ui/dzeck. Langkah berikutnya
# yang benar: buat kunci GPG rilis, tandatangani InRelease,
# terbitkan kunci publiknya, lalu buang [trusted=yes].
# Persiapannya sudah ada: packaging/termux/apt-tandatangani.sh
# (tandatangani bila DZECK_APT_GPG_KEY diisi; panduan membuat
# kunci di docs/KEAMANAN.md) dan apt-verifikasi.sh (rantai
# hash + tanda tangan). Skrip ini memanggil penandatanganan
# otomatis bila DZECK_APT_GPG_KEY diisi; tanpa itu tanda
# tangan lama DIBUANG agar tidak basi/tidak cocok Release baru.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# DZECK_APT_REPO: tujuan lain (tes di salinan /tmp).
REPO="${DZECK_APT_REPO:-$ROOT/docs/apt/termux}"
POOL_REL="pool/main/d/dzeck"
BIN_REL="dists/stable/main/binary-aarch64"

if [ "$#" -gt 0 ]; then
    DEBS="$*"
else
    # .deb aarch64 versi tertinggi di dist/ (bukan STRUKTUR-SAJA).
    DEB="$(ls "$ROOT"/dist/dzeck_*_aarch64.deb 2>/dev/null | sort -V | tail -n 1 || true)"
    if [ -z "$DEB" ]; then
        echo "GAGAL: dist/dzeck_*_aarch64.deb tidak ada." >&2
        echo "Bangun dulu: sh packaging/termux/build-aarch64-deb.sh" >&2
        exit 1
    fi
    DEBS="$DEB"
fi

mkdir -p "$REPO/$POOL_REL" "$REPO/$BIN_REL" "$REPO/dists/stable"

PACKAGES="$REPO/$BIN_REL/Packages"
: > "$PACKAGES.tmp"

for deb in $DEBS; do
    case "$deb" in
        /*) ;;
        *) deb="$(pwd)/$deb" ;;
    esac
    if [ ! -f "$deb" ]; then
        echo "GAGAL: berkas tidak ada: $deb" >&2
        exit 1
    fi
    nama="$(basename "$deb")"
    arsitektur="$(dpkg-deb -f "$deb" Architecture)"
    if [ "$arsitektur" != "aarch64" ]; then
        echo "GAGAL: $nama arsitekturnya $arsitektur, repo ini aarch64 saja" >&2
        exit 1
    fi
    cp "$deb" "$REPO/$POOL_REL/$nama"
    # Stanza Packages = control .deb + Filename/Size/hash.
    {
        dpkg-deb -f "$deb"
        echo "Filename: $POOL_REL/$nama"
        echo "Size: $(stat -c %s "$deb")"
        echo "MD5sum: $(md5sum "$deb" | cut -d' ' -f1)"
        echo "SHA1: $(sha1sum "$deb" | cut -d' ' -f1)"
        echo "SHA256: $(sha256sum "$deb" | cut -d' ' -f1)"
        echo ""
    } >> "$PACKAGES.tmp"
    echo "Paket: $nama ($(stat -c %s "$deb") byte)"
done
mv "$PACKAGES.tmp" "$PACKAGES"
# gzip -n: tanpa nama berkas/timestamp agar hasil reproduksibel.
gzip -9 -n -c "$PACKAGES" > "$PACKAGES.gz"

# Release: hash tiap berkas indeks relatif ke dists/stable/.
RELEASE="$REPO/dists/stable/Release"
TANGGAL="$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S UTC')"
{
    echo "Origin: DZECK"
    echo "Label: DZECK Termux"
    echo "Suite: stable"
    echo "Codename: stable"
    echo "Architectures: aarch64"
    echo "Components: main"
    if [ -n "${DZECK_APT_GPG_KEY:-}" ]; then
        echo "Description: Repo apt DZECK untuk Termux aarch64 (bertanda tangan GPG; pakai signed-by, bukan trusted=yes)"
    else
        echo "Description: Repo apt DZECK untuk Termux aarch64 (belum bertanda tangan GPG; sumber memakai trusted=yes)"
    fi
    echo "Date: $TANGGAL"
    for algo in MD5Sum SHA1 SHA256; do
        echo "$algo:"
        for berkas in main/binary-aarch64/Packages main/binary-aarch64/Packages.gz; do
            jalur="$REPO/dists/stable/$berkas"
            case "$algo" in
                MD5Sum) hash="$(md5sum "$jalur" | cut -d' ' -f1)" ;;
                SHA1)   hash="$(sha1sum "$jalur" | cut -d' ' -f1)" ;;
                SHA256) hash="$(sha256sum "$jalur" | cut -d' ' -f1)" ;;
            esac
            printf ' %s %s %s\n' "$hash" "$(stat -c %s "$jalur")" "$berkas"
        done
    done
} > "$RELEASE.tmp"
mv "$RELEASE.tmp" "$RELEASE"

# Tanda tangan: Release baru membatalkan tanda tangan lama.
# Dengan kunci rilis (DZECK_APT_GPG_KEY) tandatangani ulang
# sekarang; tanpa kunci, buang InRelease/Release.gpg lama
# supaya repo tidak menyajikan tanda tangan yang tidak cocok
# (apt akan menolaknya dan terlihat seperti serangan).
if [ -n "${DZECK_APT_GPG_KEY:-}" ]; then
    DZECK_APT_REPO="$REPO" sh "$ROOT/packaging/termux/apt-tandatangani.sh"
else
    rm -f "$REPO/dists/stable/InRelease" "$REPO/dists/stable/Release.gpg" \
        "$REPO/dzeck-archive-keyring.gpg" "$REPO/dzeck-archive-keyring.asc"
    echo "PERINGATAN: belum bertanda tangan GPG (DZECK_APT_GPG_KEY" >&2
    echo "  kosong); sumber pengguna masih [trusted=yes]." >&2
    echo "  Panduan: docs/KEAMANAN.md" >&2
fi
DZECK_APT_REPO="$REPO" sh "$ROOT/packaging/termux/apt-verifikasi.sh"

echo "OK: repo apt Termux di $REPO"
echo "  $BIN_REL/Packages (+.gz)"
echo "  dists/stable/Release"
echo "  $POOL_REL/"
