#!/bin/sh
# Tes audit keamanan + persiapan GPG apt + gerbang tag rilis.
# Semua di pohon sementara /tmp: kunci GPG yang dibuat di sini
# adalah kunci UJI sekali pakai di GNUPGHOME sementara dan
# dibuang bersama tmp — BUKAN kunci rilis, dan tidak ada
# tanda tangannya yang masuk repo sungguhan.
set -u
cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
LULUS=0; TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then LULUS=$((LULUS + 1)); echo "LULUS: $1"
    else echo "GAGAL: $1"; fi
}

# 1. Audit repo sungguhan: tanpa GAGAL (peringatan boleh:
#    apt belum bertanda tangan adalah keadaan jujur).
sh scripts/audit-keamanan.sh >"$TMP/audit.out" 2>&1
catat "audit repo sungguhan tanpa kegagalan" $?
grep -q '0 gagal' "$TMP/audit.out"
catat "audit melaporkan 0 gagal" $?

# 2. Audit menangkap rahasia + berkas kunci yang ditanam.
mkdir -p "$TMP/pohon/scripts" "$TMP/pohon/docs"
cp scripts/audit-keamanan.sh "$TMP/pohon/scripts/"
printf '.env\n*.key\n*.pem\n' > "$TMP/pohon/.gitignore"
printf 'token = "gh''p_0123456789abcdefghij0123456789"\n' \
    > "$TMP/pohon/bocor.txt"
DZECK_ROOT="$TMP/pohon" sh scripts/audit-keamanan.sh \
    >"$TMP/audit-bocor.out" 2>&1
[ $? -ne 0 ] && grep -q 'pola rahasia' "$TMP/audit-bocor.out"
catat "audit gagal pada token yang ditanam" $?
rm "$TMP/pohon/bocor.txt"
touch "$TMP/pohon/rahasia.key"
DZECK_ROOT="$TMP/pohon" sh scripts/audit-keamanan.sh \
    >"$TMP/audit-kunci.out" 2>&1
[ $? -ne 0 ] && grep -q 'berkas kunci' "$TMP/audit-kunci.out"
catat "audit gagal pada berkas .key yang ditanam" $?

# 3. apt-verifikasi: repo sungguhan cocok; --ketat gagal
#    selama belum bertanda tangan (gerbang rilis nanti).
sh packaging/termux/apt-verifikasi.sh >"$TMP/apt.out" 2>&1
catat "apt-verifikasi repo sungguhan (hash cocok)" $?
sh packaging/termux/apt-verifikasi.sh --ketat >"$TMP/apt-ketat.out" 2>&1
RC_KETAT=$?
if [ -f docs/apt/termux/dists/stable/InRelease ]; then
    catat "apt-verifikasi --ketat (sudah bertanda tangan)" "$RC_KETAT"
else
    [ "$RC_KETAT" -ne 0 ]
    catat "apt-verifikasi --ketat gagal selama belum bertanda tangan" $?
fi

# 4. apt-tandatangani tanpa kunci: berhenti kode 2, tidak
#    membuat kunci, tidak mengubah repo.
cp -r docs/apt/termux "$TMP/repo-apt"
DZECK_APT_REPO="$TMP/repo-apt" sh packaging/termux/apt-tandatangani.sh \
    >"$TMP/tanda-tanpa.out" 2>&1
[ $? -eq 2 ] && [ ! -f "$TMP/repo-apt/dists/stable/InRelease" ]
catat "tandatangani tanpa kunci: kode 2, repo tidak berubah" $?

# 5. Tandatangani salinan repo dengan kunci UJI sementara,
#    lalu verifikasi rantai + tanda tangan, dan apt asli
#    menerima sumber signed-by (tanpa trusted=yes).
export GNUPGHOME="$TMP/gnupg"
mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
if command -v gpg >/dev/null 2>&1 \
    && gpg --batch --pinentry-mode loopback --passphrase '' \
        --quick-generate-key 'DZECK Uji <uji@dzeck.invalid>' \
        ed25519 sign never >"$TMP/gpg-buat.out" 2>&1; then
    FPR="$(gpg --batch --with-colons --list-keys \
        | awk -F: '$1=="fpr"{print $10; exit}')"
    DZECK_APT_GPG_KEY="$FPR" DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/apt-tandatangani.sh \
        >"$TMP/tanda.out" 2>&1
    catat "tandatangani salinan repo dengan kunci uji" $?
    [ -f "$TMP/repo-apt/dists/stable/InRelease" ] \
        && [ -f "$TMP/repo-apt/dzeck-archive-keyring.gpg" ]
    catat "InRelease + kunci publik terbit di salinan" $?
    DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/apt-verifikasi.sh --ketat \
        >"$TMP/apt-tanda.out" 2>&1
    catat "apt-verifikasi --ketat lulus sesudah ditandatangani" $?
    # Rusak Release: verifikasi harus gagal (tanda tangan basi).
    printf 'X' >> "$TMP/repo-apt/dists/stable/Release"
    DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/apt-verifikasi.sh --ketat \
        >"$TMP/apt-rusak.out" 2>&1
    [ $? -ne 0 ]
    catat "apt-verifikasi gagal pada Release yang dirusak" $?
    # Bangun ulang indeks DENGAN kunci: tanda tangan segar.
    # .deb diambil dari pool apa adanya (versi berubah tiap
    # rilis; jangan hardcode nomor versi di sini).
    DEB_POOL="$(ls docs/apt/termux/pool/main/d/dzeck/*.deb \
        2>/dev/null | head -n 1)"
    DZECK_APT_GPG_KEY="$FPR" DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/build-apt-repo.sh \
        "$DEB_POOL" \
        >"$TMP/build-tanda.out" 2>&1
    catat "build-apt-repo dengan kunci menandatangani ulang" $?
    DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/apt-verifikasi.sh --ketat \
        >"$TMP/apt-build-tanda.out" 2>&1
    catat "hasil build bertanda tangan lulus --ketat" $?
    # Bangun ulang TANPA kunci: tanda tangan lama dibuang,
    # bukan disajikan basi.
    DZECK_APT_REPO="$TMP/repo-apt" \
        sh packaging/termux/build-apt-repo.sh \
        "$DEB_POOL" \
        >"$TMP/build-tanpa.out" 2>&1 \
        && [ ! -f "$TMP/repo-apt/dists/stable/InRelease" ] \
        && [ ! -f "$TMP/repo-apt/dists/stable/Release.gpg" ]
    catat "build-apt-repo tanpa kunci membuang tanda tangan lama" $?
else
    echo "LEWAT: gpg tidak tersedia untuk tes tanda tangan"
fi
unset GNUPGHOME

# 6. Gerbang tag rilis di pohon git sementara.
mkdir -p "$TMP/rilis/scripts" "$TMP/rilis/packaging/termux" \
    "$TMP/rilis/docs/apt/termux" "$TMP/rilis/bootstrap"
cp scripts/tag-rilis.sh "$TMP/rilis/scripts/"
cp packaging/termux/apt-verifikasi.sh "$TMP/rilis/packaging/termux/"
cp -r docs/apt/termux/* "$TMP/rilis/docs/apt/termux/"
cp bootstrap/SHA256SUMS "$TMP/rilis/bootstrap/"
# Bibit asli tidak disalin (besar); SHA256SUMS pohon uji
# menunjuk berkas dummy agar gerbangnya tetap teruji.
printf 'dummy\n' > "$TMP/rilis/bootstrap/dzeckc-dzeck"
(cd "$TMP/rilis/bootstrap" && sha256sum dzeckc-dzeck > SHA256SUMS)
printf '# Changelog\n\n## [9.9.9]\n\n- uji\n' > "$TMP/rilis/CHANGELOG.md"
(cd "$TMP/rilis" && git init -q \
    && git config user.email uji@dzeck.invalid \
    && git config user.name Uji \
    && git add -A && git commit -qm uji)
DZECK_ROOT="$TMP/rilis" sh scripts/tag-rilis.sh 9.9.9 \
    >"$TMP/tag-dry.out" 2>&1
catat "tag-rilis dry-run lulus di pohon uji" $?
DZECK_ROOT="$TMP/rilis" sh scripts/tag-rilis.sh 9.9.9 --buat \
    >"$TMP/tag-buat.out" 2>&1 \
    && (cd "$TMP/rilis" && git rev-parse v9.9.9 >/dev/null 2>&1)
catat "tag-rilis --buat membuat tag lokal v9.9.9" $?
DZECK_ROOT="$TMP/rilis" sh scripts/tag-rilis.sh 9.9.9 --buat \
    >"$TMP/tag-ulang.out" 2>&1
[ $? -ne 0 ]
catat "tag-rilis menolak versi yang sudah bertag" $?
DZECK_ROOT="$TMP/rilis" sh scripts/tag-rilis.sh 8.8.8 \
    >"$TMP/tag-tanpa-changelog.out" 2>&1
[ $? -ne 0 ]
catat "tag-rilis menolak versi tanpa entri CHANGELOG" $?

echo "audit-keamanan-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
