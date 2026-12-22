#!/bin/sh
# Bangun APK Android DZECK tanpa Java/Android SDK/NDK.
#
# Pakai:
#   sh packaging/android/build-apk.sh [dir-proyek] [keluaran.apk]
#   DZECK_ANDROID_PACKAGE=id.contoh.app \
#   DZECK_ANDROID_LABEL="Aplikasi Saya" \
#       sh packaging/android/build-apk.sh create-app create-app.apk
#
# Alur:
#   android/main.dzeck
#     -> tools/target.dzeck android-so -> libdzeck.so ARM64
#     -> packaging/android/buat_apk.py -> APK bertanda tangan
#
# Konfigurasi dibaca dari <proyek>/android.toml bila ada;
# env DZECK_ANDROID_* menimpanya. Kunci rilis:
#   DZECK_ANDROID_KEY=kunci.pem DZECK_ANDROID_CERT=sertifikat.pem
# Tanpa keduanya dibuat tanda tangan debug sementara.
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO="$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)"
PROYEK="${1:-$REPO/templates/android}"
KELUARAN="${2:-}"
case "$PROYEK" in
    /*) ;;
    *) PROYEK="$(pwd)/$PROYEK" ;;
esac
if [ -z "$KELUARAN" ]; then
    KELUARAN="$(pwd)/$(basename "$PROYEK").apk"
fi
case "$KELUARAN" in
    /*) ;;
    *) KELUARAN="$(pwd)/$KELUARAN" ;;
esac

if [ -f "$PROYEK/android/main.dzeck" ]; then
    SUMBER="$PROYEK/android/main.dzeck"
elif [ -f "$PROYEK/main.dzeck" ]; then
    SUMBER="$PROYEK/main.dzeck"
else
    echo "error: android/main.dzeck tidak ditemukan di $PROYEK" >&2
    echo "buat proyek dulu: dzeck new create-app android" >&2
    exit 1
fi
if [ ! -f "$PROYEK/assets/index.html" ]; then
    echo "error: assets/index.html tidak ditemukan di $PROYEK" >&2
    exit 1
fi

# Baca konfigurasi sederhana key = "nilai" / key = angka.
baca_toml() {
    kunci="$1"
    bawaan="$2"
    if [ -f "$PROYEK/android.toml" ]; then
        nilai="$(sed -n "s/^[[:space:]]*$kunci[[:space:]]*=[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p; s/^[[:space:]]*$kunci[[:space:]]*=[[:space:]]*\\([0-9][0-9]*\\).*/\\1/p" "$PROYEK/android.toml" | head -n 1)"
        if [ -n "$nilai" ]; then
            printf '%s' "$nilai"
            return
        fi
    fi
    printf '%s' "$bawaan"
}

PACKAGE="${DZECK_ANDROID_PACKAGE:-$(baca_toml package id.dzeck.app)}"
LABEL="${DZECK_ANDROID_LABEL:-$(baca_toml label 'Aplikasi DZECK')}"
VERSION_CODE="${DZECK_ANDROID_VERSION_CODE:-$(baca_toml version_code 1)}"
VERSION_NAME="${DZECK_ANDROID_VERSION_NAME:-$(baca_toml version_name 1.0.0)}"
MIN_SDK="${DZECK_ANDROID_MIN_SDK:-$(baca_toml min_sdk 26)}"
TARGET_SDK="${DZECK_ANDROID_TARGET_SDK:-$(baca_toml target_sdk 28)}"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM

# Alat target dibangun rantai DZECK dari bibit bootstrap.
# Layout install: packaging/android di bawah akar install,
# bootstrap di akar yang sama; layout repo juga sama.
# Layout repo: bootstrap/; layout install.sh: bin/.
if [ -x "$REPO/bootstrap/dzeckc-dzeck" ]; then
    RANTAI_DIR="$REPO/bootstrap"
else
    RANTAI_DIR="$REPO/bin"
fi
export DZECKC_DZECK="${DZECKC_DZECK:-$RANTAI_DIR/dzeckc-dzeck}"
export ASM_DZECK="${ASM_DZECK:-$RANTAI_DIR/asm-dzeck}"
export LINK_DZECK="${LINK_DZECK:-$RANTAI_DIR/link-dzeck}"
export DZECK_STDLIB="${DZECK_STDLIB:-$REPO/stdlib}"

if [ ! -x "$DZECKC_DZECK" ] || [ ! -f "$REPO/tools/target.dzeck" ]; then
    echo "error: rantai DZECK tidak ditemukan di $REPO" >&2
    echo "pasang DZECK dulu (sh install.sh) atau jalankan dari repo" >&2
    exit 1
fi

echo "[android] membangun alat target DZECK ..."
sh "$REPO/scripts/rantai-dzeck.sh" "$REPO/tools/target.dzeck" \
    "$TMP/target-dzeck" >"$TMP/target-build.log" 2>&1 || {
        cat "$TMP/target-build.log" >&2
        exit 1
    }

echo "[android] $SUMBER -> libdzeck.so (ARM64 android-so)"
"$TMP/target-dzeck" android-so "$SUMBER" "$TMP/libdzeck.so"

set -- \
    --native "$TMP/libdzeck.so" \
    --assets-dir "$PROYEK/assets" \
    --output "$KELUARAN" \
    --package "$PACKAGE" \
    --label "$LABEL" \
    --version-code "$VERSION_CODE" \
    --version-name "$VERSION_NAME" \
    --min-sdk "$MIN_SDK" \
    --target-sdk "$TARGET_SDK"

if [ -n "${DZECK_ANDROID_KEY:-}" ] || [ -n "${DZECK_ANDROID_CERT:-}" ]; then
    if [ -z "${DZECK_ANDROID_KEY:-}" ] || [ -z "${DZECK_ANDROID_CERT:-}" ]; then
        echo "error: DZECK_ANDROID_KEY dan DZECK_ANDROID_CERT wajib berpasangan" >&2
        exit 1
    fi
    set -- "$@" --key "$DZECK_ANDROID_KEY" --cert "$DZECK_ANDROID_CERT"
fi
if [ -n "${DZECK_ANDROID_DEBUG_KEY_OUT:-}" ]; then
    set -- "$@" --debug-key-out "$DZECK_ANDROID_DEBUG_KEY_OUT"
fi

echo "[android] mengemas APK $PACKAGE -> $KELUARAN"
python3 "$SCRIPT_DIR/buat_apk.py" "$@"
echo "OK: APK Android dihasilkan: $KELUARAN"
echo "Pasang: adb install -r \"$KELUARAN\""
