#!/bin/sh
# Tandatangani repo apt Termux DZECK dengan kunci GPG rilis,
# BILA kunci itu sudah ada di keyring lokal penandatangan.
#
# Pakai:
#   DZECK_APT_GPG_KEY=<fingerprint|key-id|email> \
#       sh packaging/termux/apt-tandatangani.sh
#
# Env opsional:
#   DZECK_APT_GNUPGHOME=/path/di/luar/repo   (default: ~/.gnupg)
#   DZECK_APT_REPO=/path/repo-apt            (default: docs/apt/termux;
#                                             untuk tes di salinan)
#
# Hasil di akar repo apt:
#   dists/stable/InRelease        (Release clearsign; yang dibaca apt)
#   dists/stable/Release.gpg      (tanda tangan lepas, cadangan)
#   dzeck-archive-keyring.gpg     (kunci PUBLIK biner, untuk signed-by)
#   dzeck-archive-keyring.asc     (kunci publik armor, untuk manusia)
#
# KEAMANAN:
# - Skrip ini TIDAK membuat kunci rahasia baru. Membuat kunci
#   rilis adalah keputusan pemilik proyek (passphrase, backup,
#   sertifikat pencabutan) — panduannya di docs/KEAMANAN.md.
#   Tanpa DZECK_APT_GPG_KEY skrip berhenti dengan kode 2 dan
#   repo tetap jujur belum bertanda tangan ([trusted=yes]).
# - Kunci rahasia tidak boleh berada di dalam pohon repo:
#   GNUPGHOME di dalam repo ditolak, dan hanya kunci publik
#   yang diekspor ke repo.
# - Passphrase diminta gpg-agent seperti biasa; skrip tidak
#   pernah membaca/menyimpan passphrase.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REPO="${DZECK_APT_REPO:-$ROOT/docs/apt/termux}"
RELEASE="$REPO/dists/stable/Release"
KEY="${DZECK_APT_GPG_KEY:-}"

if [ -n "${DZECK_APT_GNUPGHOME:-}" ]; then
    GNUPGHOME="$DZECK_APT_GNUPGHOME"
    export GNUPGHOME
fi

if [ -z "$KEY" ]; then
    cat >&2 <<'EOF'
BELUM DITANDATANGANI: DZECK_APT_GPG_KEY tidak diisi.

Repo apt tetap tanpa tanda tangan GPG; pengguna masih perlu
[trusted=yes] (lihat docs/TERMUX.md). Skrip ini sengaja tidak
membuat kunci rahasia baru sendiri.

Pemilik proyek membuat kunci rilis SEKALI di mesinnya sendiri
(di luar repo, dengan passphrase + backup + sertifikat
pencabutan; panduan lengkap docs/KEAMANAN.md), lalu:

  DZECK_APT_GPG_KEY=<fingerprint> \
      sh packaging/termux/apt-tandatangani.sh
EOF
    exit 2
fi

command -v gpg >/dev/null 2>&1 || {
    echo "GAGAL: gpg tidak ditemukan di PATH." >&2; exit 1; }
[ -f "$RELEASE" ] || {
    echo "GAGAL: $RELEASE tidak ada. Bangun repo dulu:" >&2
    echo "  sh packaging/termux/build-apt-repo.sh" >&2; exit 1; }

# Kunci rahasia tidak boleh tinggal di pohon repo (risiko
# ter-commit/terunggah). GNUPGHOME bawaan ~/.gnupg aman.
GH="${GNUPGHOME:-$HOME/.gnupg}"
case "$(cd "$GH" 2>/dev/null && pwd || echo "$GH")" in
    "$ROOT"|"$ROOT"/*)
        echo "GAGAL: GNUPGHOME ($GH) di dalam repo. Pindahkan kunci" >&2
        echo "rahasia ke luar repo; hanya kunci publik yang masuk repo." >&2
        exit 1 ;;
esac

if ! gpg --batch --list-secret-keys "$KEY" >/dev/null 2>&1; then
    echo "GAGAL: kunci rahasia '$KEY' tidak ada di keyring $GH." >&2
    echo "Buat/impor kunci rilis dulu (docs/KEAMANAN.md), atau" >&2
    echo "periksa DZECK_APT_GNUPGHOME." >&2
    exit 1
fi

FPR="$(gpg --batch --with-colons --list-keys "$KEY" \
    | awk -F: '$1=="fpr"{print $10; exit}')"
echo "Menandatangani $RELEASE"
echo "  kunci: $FPR"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# InRelease (clearsign) + Release.gpg (lepas). Ditulis ke tmp
# dulu agar kegagalan di tengah tidak meninggalkan tanda
# tangan setengah jadi yang tidak cocok dengan Release.
gpg --batch --yes --local-user "$KEY" --digest-algo SHA256 \
    --clearsign --output "$TMP/InRelease" "$RELEASE"
gpg --batch --yes --local-user "$KEY" --digest-algo SHA256 \
    --armor --detach-sign --output "$TMP/Release.gpg" "$RELEASE"
gpg --batch --export "$KEY" > "$TMP/dzeck-archive-keyring.gpg"
gpg --batch --armor --export "$KEY" > "$TMP/dzeck-archive-keyring.asc"

# Verifikasi sendiri sebelum menerbitkan apa pun.
gpg --batch --verify "$TMP/InRelease" >/dev/null 2>&1 || {
    echo "GAGAL: verifikasi InRelease hasil tanda tangan gagal." >&2
    exit 1; }
gpg --batch --verify "$TMP/Release.gpg" "$RELEASE" >/dev/null 2>&1 || {
    echo "GAGAL: verifikasi Release.gpg hasil tanda tangan gagal." >&2
    exit 1; }

mv "$TMP/InRelease" "$REPO/dists/stable/InRelease"
mv "$TMP/Release.gpg" "$REPO/dists/stable/Release.gpg"
mv "$TMP/dzeck-archive-keyring.gpg" "$REPO/dzeck-archive-keyring.gpg"
mv "$TMP/dzeck-archive-keyring.asc" "$REPO/dzeck-archive-keyring.asc"

cat <<EOF
OK: repo apt bertanda tangan dan terverifikasi lokal.
  dists/stable/InRelease + Release.gpg
  dzeck-archive-keyring.gpg/.asc (kunci publik $FPR)

Langkah berikutnya (manual, urut):
1. Commit + push berkas di atas; tunggu GitHub Pages menyajikannya.
2. Verifikasi dari URL publik (apt update dengan signed-by,
   tanpa trusted=yes) — perintah persis di docs/KEAMANAN.md.
3. BARU sesudah itu perbarui docs/TERMUX.md: ganti
   [trusted=yes] menjadi [signed-by=\$PREFIX/etc/apt/keyrings/dzeck.gpg]
   dan cantumkan fingerprint di atas agar pengguna bisa
   mencocokkannya lewat jalur lain.
Jangan membalik urutan 2-3: dokumentasi tidak boleh mengklaim
bertanda tangan sebelum URL publik membuktikannya.
EOF
