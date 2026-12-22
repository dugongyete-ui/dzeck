#!/bin/sh
# Installer DZECK satu perintah: memasang rantai bootstrap
# (compiler + assembler + linker DZECK), stdlib, contoh, dan
# tools (pkg/doc/fmt dibangun dari sumber .dzeck oleh rantai
# itu sendiri) ke ~/.local/dzeck. Tanpa Rust, tanpa cc, tanpa
# sudo. Binary bootstrap: Linux x86-64 glibc saja.
#
# Cara pakai:
#
#   # 1) Dari checkout / tarball yang sudah diekstrak:
#   sh install.sh
#
#   # 2) Satu perintah dari internet (sesudah aset rilis
#   #    dzeck-2.2.0.tar.gz terbit di GitHub Releases):
#   curl -fsSL https://raw.githubusercontent.com/dugongyete-ui/dzeck/main/install.sh | sh
#
#   # 3) Kanal main (arsip cabang main; hash tarball tidak
#   #    di-pin karena berubah tiap push, kepercayaan pada
#   #    HTTPS GitHub + verifikasi hash bibit di dalamnya):
#   curl -fsSL https://raw.githubusercontent.com/dugongyete-ui/dzeck/main/install.sh | DZECK_CHANNEL=main sh
#
#   # 4) Tarball sendiri (hash wajib, fail-closed):
#   DZECK_TARBALL_URL=https://contoh/dzeck.tar.gz \
#   DZECK_TARBALL_SHA256=<sha256> sh install.sh
#   DZECK_TARBALL_FILE=/path/dzeck.tar.gz \
#   DZECK_TARBALL_SHA256=<sha256> sh install.sh
#
# Env lain:
#   DZECK_HOME=/path/lain     tujuan pasang (bawaan ~/.local/dzeck)
#   DZECK_SOURCE_DIR=/path    pakai checkout lokal tertentu
#   DZECK_VERSION=2.2.0       versi aset rilis bawaan
#   DZECK_NO_MODIFY_PATH=1    jangan sentuh ~/.profile dkk.
#
# Keamanan:
# - Unduhan hanya https:// (curl --proto '=https' --tlsv1.2).
# - Tarball rilis bawaan diverifikasi terhadap SHA-256 yang
#   di-pin di skrip ini; tarball khusus wajib diberi
#   DZECK_TARBALL_SHA256. Hash tidak cocok = berhenti,
#   tidak ada yang dipasang.
# - Isi tarball ditolak bila ada path absolut / ".." /
#   symlink / hardlink.
# - bootstrap/SHA256SUMS selalu diverifikasi (wajib ada alat
#   sha256sum/shasum/openssl; tanpa itu installer berhenti,
#   tidak lagi diam-diam melewatkan verifikasi).
# - Pemasangan dibangun di direktori staging lalu ditukar
#   utuh; kegagalan di tengah tidak merusak instalasi lama.
# - PATH ditambah idempoten (satu baris berpenanda) ke
#   ~/.profile dan ~/.bashrc/~/.zshrc yang sudah ada.
#   Shell yang sedang berjalan tidak bisa diubah dari pipa
#   curl|sh: buka terminal baru atau jalankan export yang
#   dicetak di akhir.
set -eu
umask 022

VERSI="${DZECK_VERSION:-2.2.0}"
TUJUAN="${DZECK_HOME:-$HOME/.local/dzeck}"
# SHA-256 dzeck-2.2.0.tar.gz (dist/SHA256SUMS saat rilis
# dibangun). Perbarui bersama VERSI setiap rilis baru.
PIN_SHA256_2_2_0="369f851711d2647df075cc830d36ae5552236ac576eab1d0ee3dc2bd8d588faa"
URL_RILIS="https://github.com/dugongyete-ui/dzeck/releases/download/v$VERSI/dzeck-$VERSI.tar.gz"
URL_MAIN="https://github.com/dugongyete-ui/dzeck/archive/refs/heads/main.tar.gz"

gagal() {
    echo "error: $1" >&2
    exit 1
}

# --- Platform ---------------------------------------------------
OS="$(uname -s 2>/dev/null || echo tidak-dikenal)"
MESIN="$(uname -m 2>/dev/null || echo tidak-dikenal)"
if [ "$OS" != "Linux" ]; then
    gagal "bibit bootstrap DZECK hanya Linux x86-64 glibc (terdeteksi $OS/$MESIN). Di Windows pakai WSL2; lihat packaging/."
fi
case "$MESIN" in
    x86_64|amd64) ;;
    *) gagal "bibit bootstrap DZECK hanya x86-64 (terdeteksi $MESIN). ARM64/Termux belum terbukti di perangkat; lihat docs/TERMUX_ARM64.md." ;;
esac
case "$TUJUAN" in
    ""|"/"|"$HOME") gagal "DZECK_HOME tidak aman: '$TUJUAN'" ;;
esac

# --- SHA-256 ----------------------------------------------------
sha256_dari() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$1" | awk '{print $NF}'
    else
        return 1
    fi
}
if ! command -v sha256sum >/dev/null 2>&1 \
        && ! command -v shasum >/dev/null 2>&1 \
        && ! command -v openssl >/dev/null 2>&1; then
    gagal "tidak ada sha256sum/shasum/openssl; verifikasi hash wajib, installer berhenti."
fi

verifikasi_hash() {
    # $1 berkas, $2 hash diharapkan, $3 label
    AKTUAL="$(sha256_dari "$1")" \
        || gagal "gagal menghitung SHA-256 $3"
    if [ "$AKTUAL" != "$2" ]; then
        gagal "SHA-256 $3 tidak cocok (diharapkan $2, didapat $AKTUAL); tidak ada yang dipasang."
    fi
    echo "OK: SHA-256 $3 cocok"
}

# --- Tentukan sumber --------------------------------------------
TMP="$(mktemp -d)"
STAGE=""
trap 'rm -rf "$TMP"; if [ -n "$STAGE" ]; then rm -rf "$STAGE"; fi' EXIT
SUMBER=""

unduh() {
    # $1 url https, $2 berkas tujuan
    case "$1" in
        https://*) ;;
        *) gagal "URL unduhan harus https:// (diberi: $1)" ;;
    esac
    echo "Mengunduh $1"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --proto '=https' --tlsv1.2 \
            --retry 2 -o "$2" "$1" \
            || gagal "unduhan gagal: $1 (aset rilis mungkin belum terbit; coba DZECK_CHANNEL=main atau DZECK_TARBALL_URL + DZECK_TARBALL_SHA256)"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$2" "$1" \
            || gagal "unduhan gagal: $1"
    else
        gagal "tidak ada curl/wget untuk mengunduh tarball"
    fi
}

ekstrak_aman() {
    # $1 tarball; hasil: SUMBER menunjuk akar sumber DZECK.
    command -v tar >/dev/null 2>&1 \
        || gagal "tar tidak ditemukan"
    DAFTAR="$TMP/isi-tarball.txt"
    tar -tzf "$1" >"$DAFTAR" 2>/dev/null \
        || gagal "tarball tidak bisa dibaca sebagai .tar.gz: $1"
    if grep -Eq '(^/|(^|/)\.\.(/|$))' "$DAFTAR"; then
        gagal "tarball mengandung path absolut atau '..'; ditolak."
    fi
    if tar -tvzf "$1" 2>/dev/null | grep -Eq '^[lh]'; then
        gagal "tarball mengandung symlink/hardlink; ditolak."
    fi
    mkdir -p "$TMP/ekstrak"
    tar -xzf "$1" -C "$TMP/ekstrak"
    if [ -f "$TMP/ekstrak/bootstrap/dzeckc-dzeck" ]; then
        SUMBER="$TMP/ekstrak"
        return
    fi
    for d in "$TMP/ekstrak"/*/; do
        if [ -f "${d}bootstrap/dzeckc-dzeck" ]; then
            SUMBER="${d%/}"
            return
        fi
    done
    gagal "tarball tidak mengandung bootstrap/dzeckc-dzeck"
}

if [ -n "${DZECK_SOURCE_DIR:-}" ]; then
    SUMBER="$DZECK_SOURCE_DIR"
elif [ -n "${DZECK_TARBALL_FILE:-}" ]; then
    [ -n "${DZECK_TARBALL_SHA256:-}" ] \
        || gagal "DZECK_TARBALL_FILE wajib disertai DZECK_TARBALL_SHA256"
    [ -f "$DZECK_TARBALL_FILE" ] \
        || gagal "berkas tarball tidak ditemukan: $DZECK_TARBALL_FILE"
    verifikasi_hash "$DZECK_TARBALL_FILE" \
        "$DZECK_TARBALL_SHA256" "tarball lokal"
    ekstrak_aman "$DZECK_TARBALL_FILE"
elif [ -f "$0" ] \
        && [ -f "$(dirname "$0")/bootstrap/dzeckc-dzeck" ]; then
    # sh install.sh dari checkout/tarball terekstrak. Saat
    # dipipa curl|sh, $0 adalah nama shell (bukan berkas),
    # jadi cabang ini tidak terambil secara tidak sengaja.
    SUMBER="$(cd "$(dirname "$0")" && pwd)"
elif [ -n "${DZECK_TARBALL_URL:-}" ]; then
    [ -n "${DZECK_TARBALL_SHA256:-}" ] \
        || gagal "DZECK_TARBALL_URL wajib disertai DZECK_TARBALL_SHA256"
    unduh "$DZECK_TARBALL_URL" "$TMP/dzeck.tar.gz"
    verifikasi_hash "$TMP/dzeck.tar.gz" \
        "$DZECK_TARBALL_SHA256" "tarball unduhan"
    ekstrak_aman "$TMP/dzeck.tar.gz"
elif [ "${DZECK_CHANNEL:-}" = "main" ]; then
    echo "Peringatan: kanal main tidak di-pin hash tarballnya" \
        "(berubah tiap push); hash bibit bootstrap di dalam" \
        "arsip tetap diverifikasi."
    unduh "$URL_MAIN" "$TMP/dzeck.tar.gz"
    ekstrak_aman "$TMP/dzeck.tar.gz"
else
    if [ "$VERSI" = "2.2.0" ]; then
        HASH_DIHARAPKAN="${DZECK_TARBALL_SHA256:-$PIN_SHA256_2_2_0}"
    else
        [ -n "${DZECK_TARBALL_SHA256:-}" ] \
            || gagal "DZECK_VERSION=$VERSI belum punya hash pin di skrip ini; beri DZECK_TARBALL_SHA256."
        HASH_DIHARAPKAN="$DZECK_TARBALL_SHA256"
    fi
    unduh "$URL_RILIS" "$TMP/dzeck.tar.gz"
    verifikasi_hash "$TMP/dzeck.tar.gz" "$HASH_DIHARAPKAN" \
        "tarball rilis dzeck-$VERSI"
    ekstrak_aman "$TMP/dzeck.tar.gz"
fi

[ -f "$SUMBER/bootstrap/dzeckc-dzeck" ] \
    || gagal "bootstrap/dzeckc-dzeck tidak ditemukan di $SUMBER"
[ -d "$SUMBER/stdlib" ] && [ -d "$SUMBER/tools" ] \
    || gagal "stdlib/ atau tools/ tidak ditemukan di $SUMBER"

# Catatan: bibit di arsip GitHub/clone bisa bermode 644
# (tidak executable); itu wajar, salinan di staging diberi
# chmod +x sesudah hashnya cocok.
# --- Verifikasi hash bibit (wajib) -------------------------------
[ -f "$SUMBER/bootstrap/SHA256SUMS" ] \
    || gagal "bootstrap/SHA256SUMS tidak ada; menolak memasang bibit tanpa hash."
for alat in dzeckc-dzeck asm-dzeck link-dzeck; do
    BARIS="$(grep -E "[[:space:]]$alat\$" \
        "$SUMBER/bootstrap/SHA256SUMS" || true)"
    [ -n "$BARIS" ] \
        || gagal "bootstrap/SHA256SUMS tidak memuat $alat"
    HASH="$(printf '%s' "$BARIS" | awk '{print $1}')"
    verifikasi_hash "$SUMBER/bootstrap/$alat" "$HASH" \
        "bibit bootstrap/$alat"
done

# --- Bangun instalasi di staging ---------------------------------
INDUK="$(dirname "$TUJUAN")"
mkdir -p "$INDUK"
STAGE="$(mktemp -d "$INDUK/.dzeck-stage.XXXXXX")"
mkdir -p "$STAGE/bin" "$STAGE/stdlib" "$STAGE/tools" \
    "$STAGE/examples/toko" "$STAGE/scripts"
cp "$SUMBER/bootstrap/dzeckc-dzeck" "$SUMBER/bootstrap/asm-dzeck" \
    "$SUMBER/bootstrap/link-dzeck" "$STAGE/bin/"
cp "$SUMBER"/stdlib/*.dzeck "$STAGE/stdlib/"
cp "$SUMBER/stdlib/README.md" "$STAGE/stdlib/" 2>/dev/null || true
cp "$SUMBER"/tools/*.dzeck "$STAGE/tools/"
cp "$SUMBER/tools/README.md" "$STAGE/tools/" 2>/dev/null || true
cp "$SUMBER/examples/hello.dzeck" "$SUMBER/examples/website.dzeck" \
    "$STAGE/examples/"
if [ -f "$SUMBER/examples/toko/main.dzeck" ]; then
    cp "$SUMBER/examples/toko/main.dzeck" "$STAGE/examples/toko/"
    cp "$SUMBER/examples/toko/README.md" \
        "$STAGE/examples/toko/" 2>/dev/null || true
fi
if [ -d "$SUMBER/templates" ]; then
    cp -r "$SUMBER/templates" "$STAGE/templates"
fi
cp "$SUMBER/scripts/rantai-dzeck.sh" "$STAGE/scripts/" \
    2>/dev/null || true
if [ -d "$SUMBER/packaging/android" ]; then
    mkdir -p "$STAGE/packaging"
    cp -r "$SUMBER/packaging/android" "$STAGE/packaging/android"
fi
chmod +x "$STAGE/bin/dzeckc-dzeck" "$STAGE/bin/asm-dzeck" \
    "$STAGE/bin/link-dzeck"

# Pembungkus dzeckc: sumber -> executable lewat rantai DZECK.
cat >"$STAGE/bin/dzeckc" <<'EOF'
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
chmod +x "$STAGE/bin/dzeckc"

# Bangun tools dari sumber .dzeck dengan rantai yang baru.
for alat in pkg doc fmt kerangka tunnel deploy; do
    DZECK_STDLIB="$STAGE/stdlib" \
        "$STAGE/bin/dzeckc" "$STAGE/tools/$alat.dzeck" \
        -o "$STAGE/bin/$alat" >/dev/null
    chmod +x "$STAGE/bin/$alat"
    echo "OK: tools/$alat.dzeck dibangun -> bin/$alat"
done

# CLI dzeck (dzeck new/dev/bangun, seperti create-next-app)
# dibangun dari tools/buat.dzeck oleh rantai itu sendiri.
DZECK_STDLIB="$STAGE/stdlib" \
    "$STAGE/bin/dzeckc" "$STAGE/tools/buat.dzeck" \
    -o "$STAGE/bin/dzeck" >/dev/null
chmod +x "$STAGE/bin/dzeck"
echo "OK: tools/buat.dzeck dibangun -> bin/dzeck (dzeck new/dev/tunnel/deploy)"

# Uji asap sebelum menukar instalasi lama: hello harus jalan.
"$STAGE/bin/dzeckc" "$STAGE/examples/hello.dzeck" \
    -o "$TMP/hello-uji" >/dev/null
KELUARAN="$("$TMP/hello-uji")"
case "$KELUARAN" in
    *"Hello from DZECK"*) echo "OK: uji asap hello jalan" ;;
    *) gagal "uji asap hello gagal (keluaran: $KELUARAN)" ;;
esac

# --- Tukar staging menjadi instalasi -----------------------------
LAMA=""
if [ -e "$TUJUAN" ]; then
    LAMA="$INDUK/.dzeck-lama.$$"
    mv "$TUJUAN" "$LAMA"
fi
if ! mv "$STAGE" "$TUJUAN"; then
    if [ -n "$LAMA" ] && [ -e "$LAMA" ]; then
        mv "$LAMA" "$TUJUAN" || true
    fi
    gagal "gagal memasang ke $TUJUAN (instalasi lama dipulihkan)"
fi
STAGE=""
if [ -n "$LAMA" ]; then
    rm -rf "$LAMA"
fi
echo "OK: DZECK terpasang di $TUJUAN"

# --- PATH ---------------------------------------------------------
BARIS_PATH="export PATH=\"$TUJUAN/bin:\$PATH\" # DZECK"
tambah_path() {
    # $1 berkas profil; buat bila $2 = buat
    if [ ! -f "$1" ] && [ "$2" != "buat" ]; then
        return
    fi
    if [ -f "$1" ] && grep -Fq "$TUJUAN/bin" "$1"; then
        echo "OK: PATH sudah ada di $1"
        return
    fi
    printf '\n%s\n' "$BARIS_PATH" >>"$1"
    echo "OK: PATH ditambahkan ke $1"
}
if [ "${DZECK_NO_MODIFY_PATH:-}" = "1" ]; then
    echo "PATH tidak diubah (DZECK_NO_MODIFY_PATH=1)."
elif [ -n "${HOME:-}" ]; then
    tambah_path "$HOME/.profile" buat
    tambah_path "$HOME/.bashrc" ada
    tambah_path "$HOME/.zshrc" ada
else
    echo "Peringatan: HOME tidak diset; PATH tidak diubah."
fi

echo "Untuk shell ini jalankan (atau buka terminal baru):"
echo "  $BARIS_PATH"
echo "Coba (seperti npx create-next-app):"
echo "  dzeck new situs-saya"
echo "  cd situs-saya && dzeck dev   # Preview: http://localhost:3000"
echo "  dzeck new situs-saya website"
echo "  dzeck template              # daftar semua template"
if [ -f "$TUJUAN/examples/toko/main.dzeck" ]; then
    echo "  dzeckc $TUJUAN/examples/toko/main.dzeck -o /tmp/toko && /tmp/toko 18080"
    echo "  # lalu buka http://127.0.0.1:18080/"
fi
