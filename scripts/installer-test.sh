#!/bin/sh
# Tes installer satu perintah (install.sh), sepenuhnya
# offline: mode checkout lokal, mode pipa stdin (simulasi
# curl|sh dengan DZECK_SOURCE_DIR), mode tarball lokal +
# hash, hash salah ditolak, PATH idempoten, dan
# DZECK_NO_MODIFY_PATH. Unduhan https sungguhan tidak diuji
# di sini (butuh aset rilis terbit; lihat docs/FASE_100.md
# fase 80).
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_DEV=""
trap 'if [ -n "$PID_DEV" ]; then kill "$PID_DEV" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

LULUS=0
TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then
        LULUS=$((LULUS + 1))
        echo "LULUS: $1"
    else
        echo "GAGAL: $1"
    fi
}

# --- 1. Mode checkout lokal -------------------------------------
mkdir -p "$TMP/home1"
if HOME="$TMP/home1" SHELL=/usr/bin/fish sh install.sh >"$TMP/install1.log" 2>&1 \
        && [ -x "$TMP/home1/.local/dzeck/bin/dzeckc" ] \
        && [ -x "$TMP/home1/.local/dzeck/bin/pkg" ] \
        && [ -x "$TMP/home1/.local/dzeck/bin/doc" ] \
        && [ -x "$TMP/home1/.local/dzeck/bin/fmt" ] \
        && [ -x "$TMP/home1/.local/dzeck/bin/dzeck" ] \
        && [ -x "$TMP/home1/.local/dzeck/bin/kerangka" ] \
        && [ -f "$TMP/home1/.local/dzeck/templates/website/app/page.dzeck" ] \
        && [ -f "$TMP/home1/.local/dzeck/examples/toko/main.dzeck" ] \
        && grep -q "SHA-256 bibit bootstrap/dzeckc-dzeck cocok" \
            "$TMP/install1.log" \
        && grep -q "uji asap hello jalan" "$TMP/install1.log" \
        && grep -q "verifikasi dzeck 2.2.0" "$TMP/install1.log" \
        && grep -q "verifikasi dzeck new" "$TMP/install1.log" \
        && grep -q "dzeck --version" "$TMP/install1.log" \
        && grep -q "http://localhost:3000" "$TMP/install1.log" \
        && [ -f "$TMP/home1/.local/dzeck/examples/chatgpt.dzeck" ] \
        && grep -q "fish_add_path" \
            "$TMP/home1/.config/fish/config.fish"; then
    catat "installer lokal: rantai+tools+contoh toko, hash bibit, uji asap" 0
else
    catat "installer lokal: rantai+tools+contoh toko, hash bibit, uji asap" 1
    tail -n 10 "$TMP/install1.log"
fi

# PATH: baris basi berpenanda diganti, pasang ulang tidak
# menggandakan (tetap tepat 1 baris DZECK, path yang benar).
printf 'export PATH="/path/basi/bin:$PATH" # DZECK\n' \
    >>"$TMP/home1/.profile"
HOME="$TMP/home1" sh install.sh >"$TMP/install1b.log" 2>&1
JUMLAH_PATH=$(grep -c ' # DZECK$' "$TMP/home1/.profile" \
    2>/dev/null || echo 0)
[ "$JUMLAH_PATH" = "1" ] \
    && grep -q "$TMP/home1/.local/dzeck/bin" "$TMP/home1/.profile" \
    && ! grep -q "/path/basi" "$TMP/home1/.profile"
catat "installer lokal: PATH idempoten, baris basi diganti (1 baris)" $?

# Verifikasi perintah hasil install persis seperti panduan.
if [ "$("$TMP/home1/.local/dzeck/bin/dzeck" --version)" = "dzeck 2.2.0" ] \
        && "$TMP/home1/.local/dzeck/bin/dzeckc" --version \
            | grep -q "dzeckc 2.2.0" \
        && "$TMP/home1/.local/dzeck/bin/dzeckc" --help \
            | grep -q "dzeck new"; then
    catat "installer lokal: dzeck/dzeckc --version + dzeckc --help" 0
else
    catat "installer lokal: dzeck/dzeckc --version" 1
fi

# Hello dari hasil install benar-benar jalan.
if "$TMP/home1/.local/dzeck/bin/dzeckc" \
        "$TMP/home1/.local/dzeck/examples/hello.dzeck" \
        -o "$TMP/hello" >"$TMP/hello.log" 2>&1 \
        && [ "$("$TMP/hello")" = "Hello from DZECKAdult" ]; then
    catat "installer lokal: hello hasil install jalan" 0
else
    catat "installer lokal: hello hasil install jalan" 1
    tail -n 5 "$TMP/hello.log"
fi

# CLI dzeck hasil install: new dari nol + bangun (tanpa env repo).
mkdir -p "$TMP/kerja-new"
if (cd "$TMP/kerja-new" \
        && "$TMP/home1/.local/dzeck/bin/dzeck" new situs-saya \
        && "$TMP/home1/.local/dzeck/bin/dzeck" bangun situs-saya) \
        >"$TMP/new-install.log" 2>&1 \
        && [ -x "$TMP/kerja-new/situs-saya/situs-saya" ] \
        && grep -q "dzeck dev" "$TMP/new-install.log"; then
    catat "installer lokal: dzeck new website + bangun dari nol" 0
else
    catat "installer lokal: dzeck new website + bangun dari nol" 1
    tail -n 10 "$TMP/new-install.log"
fi

# dzeck dev hasil install benar-benar menyajikan preview.
PORT_DEV="${INSTALLER_DEV_PORT:-18765}"
(cd "$TMP/kerja-new" && exec "$TMP/home1/.local/dzeck/bin/dzeck" \
    dev situs-saya "$PORT_DEV" --senyap) \
    >"$TMP/dev-install.log" 2>&1 &
PID_DEV=$!
dev_ok=1
i=0
while [ $i -lt 40 ]; do
    if curl -sf "http://127.0.0.1:$PORT_DEV/" \
            >"$TMP/dev.html" 2>/dev/null; then
        dev_ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
kill "$PID_DEV" 2>/dev/null || true
PID_DEV=""
if [ "$dev_ok" -eq 0 ] && grep -qi "dzeck" "$TMP/dev.html"; then
    catat "installer lokal: dzeck dev menyajikan preview HTTP" 0
else
    catat "installer lokal: dzeck dev preview" 1
    tail -n 10 "$TMP/dev-install.log"
fi

# --- 2. Mode pipa stdin (simulasi curl|sh) -----------------------
# $0 menjadi nama shell, jadi installer tidak boleh mengira
# direktori kerja sebagai checkout; sumber diberi eksplisit.
mkdir -p "$TMP/home2" "$TMP/kerja"
if (cd "$TMP/kerja" && HOME="$TMP/home2" SHELL=/bin/zsh \
        DZECK_SOURCE_DIR="$AKAR" sh <"$AKAR/install.sh") \
        >"$TMP/install2.log" 2>&1 \
        && [ -x "$TMP/home2/.local/dzeck/bin/dzeckc" ] \
        && grep -q ".local/dzeck/bin" "$TMP/home2/.zshrc"; then
    catat "installer pipa stdin (curl|sh): terpasang dari sumber eksplisit" 0
else
    catat "installer pipa stdin (curl|sh): terpasang dari sumber eksplisit" 1
    tail -n 10 "$TMP/install2.log"
fi

# --- 3. Tarball lokal + hash benar -------------------------------
mkdir -p "$TMP/paket/dzeck-uji"
(cd "$AKAR" && tar cf - bootstrap stdlib tools examples templates \
    scripts/rantai-dzeck.sh install.sh) \
    | (cd "$TMP/paket/dzeck-uji" && tar xf -)
tar czf "$TMP/dzeck-uji.tar.gz" -C "$TMP/paket" dzeck-uji
HASH_BENAR=$(sha256sum "$TMP/dzeck-uji.tar.gz" | awk '{print $1}')
mkdir -p "$TMP/home3"
if HOME="$TMP/home3" DZECK_NO_MODIFY_PATH=1 \
        DZECK_TARBALL_FILE="$TMP/dzeck-uji.tar.gz" \
        DZECK_TARBALL_SHA256="$HASH_BENAR" \
        sh install.sh >"$TMP/install3.log" 2>&1 \
        && [ -x "$TMP/home3/.local/dzeck/bin/dzeckc" ] \
        && grep -q "SHA-256 tarball lokal cocok" \
            "$TMP/install3.log" \
        && [ ! -f "$TMP/home3/.profile" ]; then
    catat "installer tarball: hash benar terpasang, PATH tidak disentuh" 0
else
    catat "installer tarball: hash benar terpasang, PATH tidak disentuh" 1
    tail -n 10 "$TMP/install3.log"
fi

# --- 4. Hash salah ditolak, tidak ada yang terpasang -------------
mkdir -p "$TMP/home4"
if HOME="$TMP/home4" \
        DZECK_TARBALL_FILE="$TMP/dzeck-uji.tar.gz" \
        DZECK_TARBALL_SHA256="0000000000000000000000000000000000000000000000000000000000000000" \
        sh install.sh >"$TMP/install4.log" 2>&1; then
    catat "installer tarball: hash salah ditolak" 1
else
    [ ! -e "$TMP/home4/.local/dzeck" ] \
        && grep -q "tidak cocok" "$TMP/install4.log"
    catat "installer tarball: hash salah ditolak, tidak terpasang" $?
fi

# --- 5. Tarball tanpa hash ditolak (fail-closed) -----------------
mkdir -p "$TMP/home5"
if HOME="$TMP/home5" \
        DZECK_TARBALL_FILE="$TMP/dzeck-uji.tar.gz" \
        sh install.sh >"$TMP/install5.log" 2>&1; then
    catat "installer tarball: tanpa hash ditolak" 1
else
    grep -q "wajib disertai DZECK_TARBALL_SHA256" \
        "$TMP/install5.log"
    catat "installer tarball: tanpa hash ditolak (fail-closed)" $?
fi

# --- 6. URL http (bukan https) ditolak sebelum unduh -------------
mkdir -p "$TMP/home6"
if (cd "$TMP/kerja" && HOME="$TMP/home6" \
        DZECK_TARBALL_URL="http://contoh.invalid/dzeck.tar.gz" \
        DZECK_TARBALL_SHA256="$HASH_BENAR" \
        sh <"$AKAR/install.sh") >"$TMP/install6.log" 2>&1; then
    catat "installer URL: http ditolak" 1
else
    grep -q "harus https" "$TMP/install6.log"
    catat "installer URL: http ditolak, hanya https" $?
fi

# --- 7. Galat jelas dari nol -------------------------------------
if env -u HOME -u DZECK_HOME sh install.sh \
        >"$TMP/install7.log" 2>&1; then
    catat "installer: HOME kosong ditolak jelas" 1
else
    grep -q "HOME tidak diset" "$TMP/install7.log"
    catat "installer: HOME kosong ditolak jelas (Indonesia)" $?
fi
mkdir -p "$TMP/sumber-kurang/bootstrap" \
    "$TMP/sumber-kurang/stdlib" "$TMP/sumber-kurang/tools"
touch "$TMP/sumber-kurang/bootstrap/dzeckc-dzeck"
mkdir -p "$TMP/home7"
if HOME="$TMP/home7" DZECK_SOURCE_DIR="$TMP/sumber-kurang" \
        sh install.sh >"$TMP/install8.log" 2>&1; then
    catat "installer: sumber tidak lengkap ditolak" 1
else
    grep -q "sumber tidak lengkap" "$TMP/install8.log" \
        && [ ! -e "$TMP/home7/.local/dzeck" ]
    catat "installer: sumber tidak lengkap ditolak, tidak terpasang" $?
fi

echo "RINGKASAN INSTALLER: $LULUS/$TOTAL lulus (offline; unduhan rilis belum diuji)"
[ "$LULUS" -eq "$TOTAL" ]
