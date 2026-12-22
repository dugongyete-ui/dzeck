#!/bin/sh
# Persiapan tag rilis DZECK: periksa gerbang rilis, lalu
# (hanya dengan --buat) buat tag git beranotasi vX.Y.Z.
# Skrip ini TIDAK PERNAH push; perintah push dicetak untuk
# dijalankan manusia sesudah memeriksa hasilnya.
#
# Pakai:
#   sh scripts/tag-rilis.sh 2.2.0           # dry-run: periksa saja
#   sh scripts/tag-rilis.sh 2.2.0 --buat    # buat tag lokal
#   DZECK_TAG_GPG_KEY=<fpr> sh scripts/tag-rilis.sh 2.2.0 --buat
#                                           # tag bertanda tangan
#
# Gerbang yang diperiksa (gagal = berhenti, tidak ada tag):
# 1. Versi semver X.Y.Z dan CHANGELOG.md punya entri versi itu
#    (## [X.Y.Z] atau ## X.Y.Z) — rilis tanpa catatan ditolak.
# 2. Pohon git bersih (tidak ada perubahan belum commit) dan
#    tag vX.Y.Z belum ada lokal.
# 3. Bila dist/SHA256SUMS ada: sha256sum -c lulus di dist/.
# 4. Repo apt Termux lulus apt-verifikasi.sh (rantai hash;
#    tanda tangan GPG masih peringatan sampai kunci rilis ada,
#    lihat docs/KEAMANAN.md).
# 5. bootstrap/SHA256SUMS cocok dengan bibit di bootstrap/.
#
# Sesudah tag ter-push, langkah manual berikutnya (docs/
# KEAMANAN.md): unggah aset GitHub Release dzeck-X.Y.Z.tar.gz
# (hash harus sama dengan pin di install.sh), isi
# TERMUX_PKG_SHA256 di packaging/termux/packages/dzeck/build.sh
# dari tarball tag itu (ganti SKIP_CHECKSUM), baru ajukan PR
# ke termux-packages.
set -eu
ROOT="${DZECK_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT"

VERSI="${1:-}"
BUAT=0
[ "${2:-}" = "--buat" ] && BUAT=1
case "$VERSI" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) echo "pakai: sh scripts/tag-rilis.sh X.Y.Z [--buat]" >&2
       exit 2 ;;
esac
TAG="v$VERSI"
GAGAL=0
gagal() { echo "GAGAL: $1" >&2; GAGAL=1; }
ok() { echo "OK: $1"; }

# 1. CHANGELOG memuat versi ini.
if grep -qE "^## \[?$VERSI\]?" CHANGELOG.md 2>/dev/null; then
    ok "CHANGELOG.md memuat entri $VERSI"
else
    gagal "CHANGELOG.md belum punya entri '## [$VERSI]' — tulis catatan rilis dulu"
fi

# 2. Git bersih + tag belum ada. Di salinan tanpa .git
# (mis. tarball) gerbang ini dilewati dengan peringatan,
# tetapi --buat tetap butuh git sungguhan.
if git rev-parse --git-dir >/dev/null 2>&1; then
    if [ -z "$(git status --porcelain)" ]; then
        ok "pohon git bersih"
    else
        gagal "pohon git kotor; commit/stash dulu (tag harus menunjuk commit persis)"
        git status --short >&2 || true
    fi
    if git rev-parse "$TAG" >/dev/null 2>&1; then
        gagal "tag $TAG sudah ada lokal; versi tidak dipakai ulang"
    else
        ok "tag $TAG belum ada"
    fi
    if [ "$BUAT" -eq 1 ] \
        && ! git config user.email >/dev/null 2>&1; then
        gagal "identitas git belum diatur (tag beranotasi butuh user.name/user.email); atur: git config user.name '...' && git config user.email '...'"
    fi
else
    echo "PERINGATAN: bukan pohon git; gerbang git dilewati" >&2
    [ "$BUAT" -eq 1 ] && gagal "--buat butuh pohon git sungguhan"
fi

# 3. Artefak dist + checksum (bila sudah dibangun).
if [ -f dist/SHA256SUMS ]; then
    if (cd dist && sha256sum -c SHA256SUMS >/dev/null 2>&1); then
        ok "dist/SHA256SUMS cocok"
    else
        gagal "dist/SHA256SUMS tidak cocok; bangun ulang: sh scripts/rilis.sh $VERSI"
    fi
else
    echo "PERINGATAN: dist/SHA256SUMS belum ada; bangun artefak:" >&2
    echo "  sh scripts/rilis.sh $VERSI" >&2
fi

# 4. Repo apt Termux: rantai hash wajib cocok.
if [ -f packaging/termux/apt-verifikasi.sh ]; then
    if sh packaging/termux/apt-verifikasi.sh >/dev/null 2>&1; then
        ok "repo apt Termux lulus apt-verifikasi.sh"
    else
        gagal "repo apt Termux gagal apt-verifikasi.sh; jalankan untuk detail"
    fi
fi

# 5. Bibit bootstrap cocok dengan SHA256SUMS-nya.
if [ -f bootstrap/SHA256SUMS ]; then
    if (cd bootstrap && sha256sum -c SHA256SUMS >/dev/null 2>&1); then
        ok "bootstrap/SHA256SUMS cocok"
    else
        gagal "bibit bootstrap tidak cocok dengan SHA256SUMS"
    fi
fi

if [ "$GAGAL" -ne 0 ]; then
    echo "tag-rilis: gerbang GAGAL, tag $TAG tidak dibuat." >&2
    exit 1
fi

if [ "$BUAT" -eq 0 ]; then
    cat <<EOF
tag-rilis: semua gerbang lulus (dry-run, belum ada tag).
Buat tag lokal:  sh scripts/tag-rilis.sh $VERSI --buat
EOF
    exit 0
fi

PESAN="DZECK $VERSI"
if [ -n "${DZECK_TAG_GPG_KEY:-}" ]; then
    git tag -s -u "$DZECK_TAG_GPG_KEY" -m "$PESAN" "$TAG"
    echo "OK: tag bertanda tangan $TAG dibuat lokal."
else
    git tag -a -m "$PESAN" "$TAG"
    echo "OK: tag beranotasi $TAG dibuat lokal (tanpa tanda tangan;"
    echo "    DZECK_TAG_GPG_KEY kosong — lihat docs/KEAMANAN.md)."
fi
cat <<EOF
Skrip ini tidak push. Periksa lalu push manual:
  git show $TAG
  git push origin $TAG
Sesudah push: unggah aset Release + isi TERMUX_PKG_SHA256
(panduan docs/KEAMANAN.md bagian Tag rilis).
EOF
