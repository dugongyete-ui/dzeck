#!/bin/sh
# Tes template siap pakai DZECK (templates/): website, blog,
# toko, booking dibangun rantai DZECK tanpa cc lalu
# dibuktikan jalan lokal lewat curl (halaman, API JSON,
# form+CSRF, keranjang cookie; booking: reservasi SQLite,
# slot bentrok 409, cek/batal, API admin Bearer, health/
# metrics); game-ular, game-2d, dan gui-audio dibuktikan
# lewat --uji dan
# --demo (game-2d headless SDL_VIDEODRIVER=dummy; bila
# libSDL2 tidak ada, jalur logika-saja yang dicatat jujur).
# Juga dibuktikan template yang disalin keluar repo tetap
# bisa dibangun dengan rantai yang diarahkan ke repo ini,
# dan README tiap template + docs/MULAI.md ada.
#
# Port bisa dioverride: TEMPLATE_PORT (dasar, +0..+4).
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
trap 'if [ -n "$PID" ]; then kill "$PID" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
PORT_DASAR="${TEMPLATE_PORT:-18231}"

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

bangun() {
    DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
    ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
    LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# Jalankan server $1 di port $2, tunggu sampai menjawab.
mulai_server() {
    "$1" "$2" >"$TMP/server-$2.log" 2>&1 &
    PID=$!
    _coba=0
    while [ "$_coba" -lt 50 ]; do
        if curl -sf -o /dev/null "http://127.0.0.1:$2/"; then
            return 0
        fi
        _coba=$((_coba + 1))
        sleep 0.1
    done
    return 1
}

henti_server() {
    if [ -n "$PID" ]; then
        kill "$PID" 2>/dev/null || true
        wait "$PID" 2>/dev/null || true
        PID=""
    fi
}

# Ambil token CSRF pertama dari halaman $1 (dengan jar $2).
token_csrf() {
    curl -sf -c "$2" -b "$2" "$1" \
        | sed -n 's/.*name="_csrf" value="\([^"]*\)".*/\1/p' \
        | head -n 1
}

# --- 0. Berkas template + panduan ada --------------------------------
for t in website blog toko booking game-ular game-2d gui-audio; do
    if { [ -f "templates/$t/main.dzeck" ] \
            || { [ -f "templates/$t/app/page.dzeck" ] \
                && [ -f "templates/$t/app/layout.dzeck" ] \
                && [ -f "templates/$t/app/api/route.dzeck" ] \
                && [ -f "templates/$t/dzeck.toml" ] \
                && [ ! -e "templates/$t/main.dzeck" ]; }; } \
            && [ -f "templates/$t/README.md" ] \
            && grep -q "rantai-dzeck.sh" "templates/$t/README.md"; then
        catat "berkas: templates/$t struktur + README (perintah rantai)" 0
    else
        catat "berkas: templates/$t struktur + README (perintah rantai)" 1
    fi
done
if [ -f templates/README.md ] && [ -f docs/MULAI.md ] \
    && grep -q "templates/website" docs/MULAI.md \
    && grep -q "game-ular" docs/MULAI.md \
    && grep -q "booking" templates/README.md \
    && [ -f docs/PANDUAN_PRODUKSI.md ] \
    && grep -q "BOOKING_ADMIN_TOKEN" docs/PANDUAN_PRODUKSI.md \
    && grep -q "healthz" docs/PANDUAN_PRODUKSI.md; then
    catat "berkas: templates/README + MULAI + PANDUAN_PRODUKSI" 0
else
    catat "berkas: templates/README + MULAI + PANDUAN_PRODUKSI" 1
fi

# --- 1. Semua template terbangun rantai DZECK -------------------------
# Website struktur app/: bangun salinannya lewat kerangka
# (rute/entry hasil generate tidak mengotori repo).
bangun tools/kerangka.dzeck "$TMP/kerangka" >"$TMP/kerangka.build.log" 2>&1
cp -r templates/website "$TMP/website-src"
if DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
        LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
        DZECK_STDLIB="$AKAR/stdlib" \
        "$TMP/kerangka" bangun "$TMP/website-src" "$TMP/website" \
        >"$TMP/website.build.log" 2>&1; then
    catat "bangun: templates/website (app/ lewat kerangka)" 0
else
    catat "bangun: templates/website (app/ lewat kerangka)" 1
    tail -n 5 "$TMP/website.build.log"
fi
for t in blog toko booking game-ular game-2d gui-audio; do
    if bangun "templates/$t/main.dzeck" "$TMP/$t" \
            >"$TMP/$t.build.log" 2>&1; then
        catat "bangun: templates/$t" 0
    else
        catat "bangun: templates/$t" 1
        tail -n 5 "$TMP/$t.build.log"
    fi
done

# --- 2. Website: halaman + API + form CSRF ----------------------------
PORT=$PORT_DASAR
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/website.jar"
if mulai_server "$TMP/website" "$PORT"; then
    curl -sf "$DASAR/" >"$TMP/website-beranda.html"
    grep -q "website DZECK saya" "$TMP/website-beranda.html" \
        && grep -q 'name="_csrf"' "$TMP/website-beranda.html"
    catat "website: GET / beranda + form CSRF" $?
    curl -sf "$DASAR/tentang" | grep -q "struktur app/ terpecah"
    catat "website: GET /tentang" $?
    [ "$(curl -sf "$DASAR/api/halo")" = '{"pesan":"Halo dari DZECK"}' ]
    catat "website: GET /api/halo JSON" $?
    [ "$(curl -sf "$DASAR/api/sapa?nama=Budi+Santoso")" \
        = '{"sapaan":"Halo, Budi Santoso!"}' ]
    catat "website: GET /api/sapa?nama= JSON" $?
    TOKEN="$(token_csrf "$DASAR/" "$JAR")"
    curl -sf -b "$JAR" -c "$JAR" \
        --data-urlencode "_csrf=$TOKEN" \
        --data-urlencode "nama=Budi" \
        --data-urlencode "pesan=Halo <b>dunia</b>" \
        "$DASAR/kirim" >"$TMP/website-kirim.html"
    grep -q "Terima kasih, Budi" "$TMP/website-kirim.html" \
        && grep -q "&lt;b&gt;dunia&lt;/b&gt;" "$TMP/website-kirim.html"
    catat "website: POST /kirim form+CSRF, HTML di-escape" $?
    KODE="$(curl -s -o /dev/null -w '%{http_code}' \
        -d "nama=X&pesan=Y" "$DASAR/kirim")"
    [ "$KODE" = "403" ]
    catat "website: POST /kirim tanpa token ditolak 403" $?
    henti_server
else
    catat "website: server mulai" 1
    henti_server
fi

# --- 3. Blog: daftar + detail + 404 + API -----------------------------
PORT=$((PORT_DASAR + 1))
DASAR="http://127.0.0.1:$PORT"
if mulai_server "$TMP/blog" "$PORT"; then
    curl -sf "$DASAR/" >"$TMP/blog-daftar.html"
    grep -q "Halo, Dunia!" "$TMP/blog-daftar.html" \
        && grep -q 'href="/artikel/halo-dunia"' "$TMP/blog-daftar.html" \
        && grep -q "Kenapa Saya Pakai DZECK" "$TMP/blog-daftar.html"
    catat "blog: GET / daftar artikel" $?
    curl -sf "$DASAR/artikel/halo-dunia" \
        | grep -q "artikel pertama saya"
    catat "blog: GET /artikel/[slug] detail" $?
    KODE="$(curl -s -o /dev/null -w '%{http_code}' \
        "$DASAR/artikel/tidak-ada")"
    [ "$KODE" = "404" ]
    catat "blog: slug tak dikenal 404" $?
    curl -sf "$DASAR/api/artikel" >"$TMP/blog-api.json"
    grep -q '"slug":"halo-dunia"' "$TMP/blog-api.json" \
        && grep -q '"slug":"kenapa-dzeck"' "$TMP/blog-api.json"
    catat "blog: GET /api/artikel JSON" $?
    henti_server
else
    catat "blog: server mulai" 1
    henti_server
fi

# --- 4. Toko: produk + keranjang cookie + total + API -----------------
PORT=$((PORT_DASAR + 2))
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/toko.jar"
if mulai_server "$TMP/toko" "$PORT"; then
    curl -sf "$DASAR/" >"$TMP/toko-daftar.html"
    grep -q "Kopi Tubruk" "$TMP/toko-daftar.html" \
        && grep -q "Rp15.000" "$TMP/toko-daftar.html" \
        && grep -q "Kaos DZECK" "$TMP/toko-daftar.html"
    catat "toko: GET / daftar produk + harga rupiah" $?
    TOKEN="$(token_csrf "$DASAR/" "$JAR")"
    curl -sf -b "$JAR" -c "$JAR" -o /dev/null -D "$TMP/toko-302.txt" \
        -d "id=1&_csrf=$TOKEN" "$DASAR/keranjang"
    grep -qi "^HTTP/1.1 302" "$TMP/toko-302.txt" \
        && grep -qi "^Location: /keranjang" "$TMP/toko-302.txt"
    catat "toko: POST /keranjang id=1 alih 302 ke keranjang" $?
    curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/toko-isi.html"
    grep -q "Kopi Tubruk x 1" "$TMP/toko-isi.html" \
        && grep -q "Total: Rp15.000" "$TMP/toko-isi.html"
    catat "toko: GET /keranjang isi + total" $?
    TOKEN="$(token_csrf "$DASAR/" "$JAR")"
    curl -sf -b "$JAR" -c "$JAR" -o /dev/null \
        -d "id=3&_csrf=$TOKEN" "$DASAR/keranjang"
    curl -sf -b "$JAR" "$DASAR/keranjang" \
        | grep -q "Total: Rp114.000"
    catat "toko: tambah produk kedua, total Rp114.000" $?
    TOKEN="$(token_csrf "$DASAR/keranjang" "$JAR")"
    curl -sf -b "$JAR" -c "$JAR" -o /dev/null \
        -d "_csrf=$TOKEN" "$DASAR/keranjang/kosong"
    curl -sf -b "$JAR" "$DASAR/keranjang" \
        | grep -q "Keranjang kosong"
    catat "toko: POST /keranjang/kosong mengosongkan" $?
    curl -sf "$DASAR/api/produk" >"$TMP/toko-api.json"
    grep -q '"nama":"Kopi Tubruk","harga":15000' "$TMP/toko-api.json"
    catat "toko: GET /api/produk JSON" $?
    henti_server
else
    catat "toko: server mulai" 1
    henti_server
fi

# --- 4b. Booking: reservasi SQLite + bentrok + admin + health --------
PORT=$((PORT_DASAR + 4))
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/booking.jar"
BOOKING_DB="$TMP/booking.db"
BOOKING_ADMIN_TOKEN="token-uji-template"
export BOOKING_DB BOOKING_ADMIN_TOKEN
if mulai_server "$TMP/booking" "$PORT"; then
    curl -sf "$DASAR/" -c "$JAR" >"$TMP/booking-beranda.html"
    grep -q "Potong Rambut" "$TMP/booking-beranda.html" \
        && grep -q "Rp75.000" "$TMP/booking-beranda.html" \
        && grep -q 'name="_csrf"' "$TMP/booking-beranda.html"
    catat "booking: GET / layanan + harga + form CSRF" $?
    TOKEN="$(token_csrf "$DASAR/" "$JAR")"
    curl -sf -b "$JAR" -c "$JAR" -o /dev/null \
        -D "$TMP/booking-302.txt" \
        --data-urlencode "_csrf=$TOKEN" \
        -d "layanan_id=1&nama=Budi+Santoso&telepon=081234567890&tanggal=2027-01-10&jam=09:00" \
        "$DASAR/booking"
    grep -qi "^HTTP/1.1 302" "$TMP/booking-302.txt" \
        && grep -qi "^Location: /sukses?kode=BK-" \
            "$TMP/booking-302.txt"
    catat "booking: POST /booking alih 302 ke /sukses?kode=BK-" $?
    KODE="$(sed -n 's/^[Ll]ocation: \/sukses?kode=//p' \
        "$TMP/booking-302.txt" | tr -d '\r' | head -n 1)"
    curl -sf "$DASAR/sukses?kode=$KODE" \
        | grep -q "Reservasi Tercatat"
    catat "booking: GET /sukses bukti reservasi" $?
    KODE_HTTP="$(curl -s -o /dev/null -w '%{http_code}' \
        -b "$JAR" -c "$JAR" \
        --data-urlencode "_csrf=$TOKEN" \
        -d "layanan_id=1&nama=Ani&telepon=081234567891&tanggal=2027-01-10&jam=09:00" \
        "$DASAR/booking")"
    [ "$KODE_HTTP" = "409" ]
    catat "booking: slot sama ditolak 409" $?
    KODE_HTTP="$(curl -s -o /dev/null -w '%{http_code}' \
        -d "layanan_id=1&nama=X&telepon=081234567890&tanggal=2027-01-10&jam=10:00" \
        "$DASAR/booking")"
    [ "$KODE_HTTP" = "403" ]
    catat "booking: POST /booking tanpa token CSRF 403" $?
    curl -sf "$DASAR/api/layanan" >"$TMP/booking-api.json"
    grep -q '"nama":"Potong Rambut","harga":75000' \
        "$TMP/booking-api.json"
    catat "booking: GET /api/layanan JSON" $?
    curl -sf "$DASAR/api/reservasi?kode=$KODE" \
        >"$TMP/booking-reservasi.json"
    grep -q '"status":"menunggu"' "$TMP/booking-reservasi.json" \
        && grep -q '"nama":"Budi Santoso"' \
            "$TMP/booking-reservasi.json"
    catat "booking: GET /api/reservasi status menunggu" $?
    KODE_HTTP="$(curl -s -o /dev/null -w '%{http_code}' \
        "$DASAR/api/admin/reservasi")"
    [ "$KODE_HTTP" = "401" ]
    catat "booking: API admin tanpa Bearer 401" $?
    curl -sf -H "Authorization: Bearer token-uji-template" \
        -d "id=1&status=dikonfirmasi" \
        "$DASAR/api/admin/status" >"$TMP/booking-status.json"
    grep -q '"status":"dikonfirmasi"' \
        "$TMP/booking-status.json"
    catat "booking: admin ubah status dikonfirmasi" $?
    curl -sf "$DASAR/healthz" | grep -q '"status":"sehat"'
    catat "booking: GET /healthz sehat" $?
    curl -sf "$DASAR/metrics" \
        | grep -q "^booking_reservasi_total 1$"
    catat "booking: GET /metrics reservasi_total 1" $?
    curl -sf -b "$JAR" -c "$JAR" "$DASAR/cek?kode=$KODE" \
        >"$TMP/booking-cek.html"
    grep -q "dikonfirmasi" "$TMP/booking-cek.html"
    catat "booking: GET /cek menampilkan status" $?
    TOKEN="$(token_csrf "$DASAR/cek?kode=$KODE" "$JAR")"
    KODE_HTTP="$(curl -s -o /dev/null -w '%{http_code}' \
        -b "$JAR" -c "$JAR" \
        --data-urlencode "_csrf=$TOKEN" \
        -d "kode=$KODE&telepon=089999999999" "$DASAR/batal")"
    [ "$KODE_HTTP" = "403" ]
    catat "booking: batal telepon salah 403" $?
    curl -sf -b "$JAR" -c "$JAR" -o /dev/null \
        --data-urlencode "_csrf=$TOKEN" \
        -d "kode=$KODE&telepon=081234567890" "$DASAR/batal"
    curl -sf "$DASAR/api/reservasi?kode=$KODE" \
        | grep -q '"status":"batal"'
    catat "booking: batal telepon cocok, status batal" $?
    KODE_HTTP="$(curl -s -o /dev/null -w '%{http_code}' \
        -H "Authorization: Bearer token-uji-template" \
        -d "id=1&status=selesai" "$DASAR/api/admin/status")"
    [ "$KODE_HTTP" = "409" ]
    catat "booking: status akhir batal tidak bisa diubah 409" $?
    henti_server
    # Restart: reservasi persisten di SQLite yang sama.
    if mulai_server "$TMP/booking" "$PORT"; then
        curl -sf "$DASAR/api/reservasi?kode=$KODE" \
            | grep -q '"status":"batal"'
        catat "booking: sesudah restart reservasi tetap ada" $?
        henti_server
    else
        catat "booking: sesudah restart reservasi tetap ada" 1
        henti_server
    fi
else
    catat "booking: server mulai" 1
    henti_server
fi
unset BOOKING_DB BOOKING_ADMIN_TOKEN

# --- 5. Game ular: --uji + --demo --------------------------------------
"$TMP/game-ular" --uji >"$TMP/ular-uji.txt" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.gagal=0" "$TMP/ular-uji.txt" \
    && grep -qx "uji.makan=true" "$TMP/ular-uji.txt"
catat "game-ular: --uji logika hijau" $?
"$TMP/game-ular" --demo >"$TMP/ular-demo.txt" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] \
    && grep -qx "demo: skor=10 panjang=4 langkah=8 hidup=false" \
        "$TMP/ular-demo.txt"
catat "game-ular: --demo deterministik skor=10" $?

# --- 6. Game 2D: --uji + --demo headless -------------------------------
"$TMP/game-2d" --uji >"$TMP/2d-uji.txt" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.gagal=0" "$TMP/2d-uji.txt" \
    && grep -qx "uji.kena-paddle-skor=true" "$TMP/2d-uji.txt"
catat "game-2d: --uji logika hijau" $?
SDL_VIDEODRIVER=dummy "$TMP/game-2d" --demo >"$TMP/2d-demo.txt" 2>&1
KODE=$?
cat "$TMP/2d-demo.txt"
if grep -qx "sdl.tersedia=true" "$TMP/2d-demo.txt"; then
    [ "$KODE" -eq 0 ] \
        && grep -q "^demo: bingkai=240 skor=[1-9][0-9]* gagal=0 gambar-ok=true jendela=640x480$" \
            "$TMP/2d-demo.txt"
    catat "game-2d: --demo headless SDL dummy, gambar ok, skor>0" $?
else
    # libSDL2 tidak ada di mesin ini: demo logika-saja harus
    # tetap jalan dan mengakuinya (gambar-ok=false).
    [ "$KODE" -eq 0 ] \
        && grep -q "^demo: bingkai=240 .* gambar-ok=false " \
            "$TMP/2d-demo.txt"
    catat "game-2d: --demo tanpa libSDL2 (logika saja, jujur)" $?
fi

# --- 6b. GUI+audio: --uji + --demo headless -----------------------------
"$TMP/gui-audio" --uji >"$TMP/ga-uji.txt" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" "$TMP/ga-uji.txt"
catat "gui-audio: --uji logika hijau" $?
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
    timeout 60 "$TMP/gui-audio" --demo >"$TMP/ga-demo.txt" 2>&1
KODE=$?
cat "$TMP/ga-demo.txt"
if [ "$KODE" -eq 0 ]; then
    grep -qx "demo.ok=true" "$TMP/ga-demo.txt" \
        && grep -qx "demo.gambar=true" "$TMP/ga-demo.txt" \
        && grep -qx "demo.putar=true" "$TMP/ga-demo.txt"
    catat "gui-audio: --demo headless gambar teks + putar" $?
else
    # Tanpa libSDL2 --demo memang harus gagal jelas;
    # bukti logika ada di --uji di atas.
    grep -q "gui-audio:" "$TMP/ga-demo.txt"
    catat "gui-audio: --demo tanpa libSDL2 galat jelas (jujur)" $?
fi

# --- 7. Salin keluar repo tetap bisa dibangun ---------------------------
# Pola persis README template: rantai diarahkan ke repo ini.
cp -r templates/website "$TMP/website-saya"
cp -r templates/game-ular "$TMP/game-saya"
SALIN_OK=0
# Website app/ dibangun kerangka; game satu berkas rantai.
if ! DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
        LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
        DZECK_STDLIB="$AKAR/stdlib" \
        "$TMP/kerangka" bangun "$TMP/website-saya" \
        "$TMP/website-saya/website" >"$TMP/salin-website.log" 2>&1; then
    SALIN_OK=1
    tail -n 5 "$TMP/salin-website.log"
fi
if ! (cd "$TMP/game-saya" && \
        DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
        LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
        DZECK_STDLIB="$AKAR/stdlib" \
            sh "$AKAR/scripts/rantai-dzeck.sh" main.dzeck game-ular) \
            >"$TMP/salin-game-ular.log" 2>&1; then
    SALIN_OK=1
    tail -n 5 "$TMP/salin-game-ular.log"
fi
catat "salin: template di luar repo terbangun rantai repo" $SALIN_OK
"$TMP/game-saya/game-ular" --uji >"$TMP/salin-uji.txt" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.gagal=0" "$TMP/salin-uji.txt"
catat "salin: game hasil salinan jalan --uji" $?
PORT=$((PORT_DASAR + 3))
if mulai_server "$TMP/website-saya/website" "$PORT"; then
    [ "$(curl -sf "http://127.0.0.1:$PORT/api/halo")" \
        = '{"pesan":"Halo dari DZECK"}' ]
    catat "salin: website hasil salinan menjawab /api/halo" $?
    henti_server
else
    catat "salin: website hasil salinan menjawab /api/halo" 1
    henti_server
fi

echo "template-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
