#!/bin/sh
# Tes dev experience (P1): dzeck new website struktur app/
# (page/layout/route + dzeck.toml), dzeck dev output rapi
# (siap dalam X dtk, tabel rute, log request, --senyap),
# hot reload browser otomatis proyek app/ DAN satu berkas
# lama, overlay galat kompilator, dzeck bangun app/, dan
# dzeck service systemd/docker.
# Port bisa dioverride: DEV_UX_PORT.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
DEV_PID=""
trap 'if [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null; fi; rm -rf "$TMP"' EXIT

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"
export DZECK_TEMPLATES="$AKAR/templates"
export DZECK_CACHE_DIR="$TMP/cache"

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

PORT="${DEV_UX_PORT:-18461}"
PORT2=$((PORT + 1))

# --- 0. CLI dzeck ---
if sh scripts/rantai-dzeck.sh tools/buat.dzeck "$TMP/dzeck" \
        >"$TMP/bangun-cli.log" 2>&1; then
    catat "cli: dzeck terbangun dari tools/buat.dzeck" 0
else
    catat "cli: dzeck terbangun" 1
    tail -n 5 "$TMP/bangun-cli.log"
    echo "RINGKASAN DEV-UX: $LULUS/$TOTAL lulus"
    exit 1
fi
DZECK="$TMP/dzeck"
cd "$TMP" || exit 1

# --- 1. dzeck new website = struktur app/ terpecah ---
OK=0
"$DZECK" new situs-saya >new.log 2>&1 || OK=1
for f in app/page.dzeck app/layout.dzeck app/api/route.dzeck \
        app/tentang/page.dzeck dzeck.toml; do
    [ -f "situs-saya/$f" ] || OK=1
done
grep -q 'nama = "situs-saya"' situs-saya/dzeck.toml || OK=1
grep -q 'csrf = true' situs-saya/dzeck.toml || OK=1
catat "new website: app/page+layout+api/route + dzeck.toml" $OK

# --- 2. dzeck dev app/: output rapi + rute + sisipan ---
(cd situs-saya && exec "$DZECK" dev "$PORT") >dev.log 2>&1 &
DEV_PID=$!
i=0
while [ $i -lt 480 ]; do
    curl -sf "http://127.0.0.1:$PORT/api/halo" >/dev/null 2>&1 && break
    i=$((i + 1)); sleep 0.25
done
OK=0
grep -q "▲ DZECK dev" dev.log || OK=1
grep -q "Struktur: app/" dev.log || OK=1
grep -qx "Preview: http://localhost:$PORT" dev.log || OK=1
grep -qE "✓ siap dalam [0-9]+,[0-9] dtk" dev.log || OK=1
grep -q "Rute:" dev.log || OK=1
grep -qE "GET +/api/halo" dev.log || OK=1
grep -qE "POST +/kirim" dev.log || OK=1
catat "dev app: output rapi siap/rute/Preview" $OK
[ $OK -eq 0 ] || tail -n 20 dev.log

OK=0
curl -sf "http://127.0.0.1:$PORT/" >index.html || OK=1
grep -q "website DZECK saya" index.html || OK=1
grep -q '__dzeck_reload.js' index.html || OK=1
curl -sf "http://127.0.0.1:$PORT/__dzeck_reload.js" \
    | grep -q "EventSource" || OK=1
curl -sf "http://127.0.0.1:$PORT/__dzeck_reload" \
    | grep -q '"versi":"1"' || OK=1
curl -sf "http://127.0.0.1:$PORT/api" \
    | grep -q "Halo dari DZECK" || OK=1
catat "dev app: halaman layout+page, skrip reload, /api route" $OK

# Log request singkat.
OK=0
curl -sf "http://127.0.0.1:$PORT/tentang" >/dev/null || OK=1
sleep 0.3
grep -qE "GET /tentang 200 [0-9]+ms" dev.log || OK=1
catat "dev app: log request GET /tentang 200 Nms" $OK

# --- 3. Hot reload app/: ubah page -> konten + versi naik ---
sed -i 's/website DZECK saya/website DZECK Berubah/' \
    situs-saya/app/page.dzeck
i=0
BERUBAH=""
while [ $i -lt 480 ]; do
    if curl -sf "http://127.0.0.1:$PORT/" 2>/dev/null \
            | grep -q "website DZECK Berubah"; then
        BERUBAH=1; break
    fi
    i=$((i + 1)); sleep 0.25
done
OK=0
[ -n "$BERUBAH" ] || OK=1
# Anak baru bisa melayani konten baru sebelum proses dev
# mencetak "hot reload selesai" (log ditulis sesudah
# tunggu_anak_dev), jadi tunggu log + versi, jangan
# periksa sekali jalan (race terbukti audit web 2026-12-23:
# konten berubah + versi 2 ada, log belum tercetak).
i=0
SELESAI=""
while [ $i -lt 120 ]; do
    if grep -q "hot reload selesai" dev.log && \
       curl -sf "http://127.0.0.1:$PORT/__dzeck_reload" \
            2>/dev/null | grep -q '"versi":"2"'; then
        SELESAI=1; break
    fi
    i=$((i + 1)); sleep 0.25
done
[ -n "$SELESAI" ] || OK=1
catat "dev app: hot reload page.dzeck + versi naik" $OK

# --- 4. Overlay galat: rusak -> galat payload, lama tetap ---
printf '\npub fn rusak( {\n' >> situs-saya/app/page.dzeck
i=0
GALAT=""
while [ $i -lt 480 ]; do
    if curl -sf "http://127.0.0.1:$PORT/__dzeck_reload" \
            2>/dev/null | grep -q '"galat":"kerangka'; then
        GALAT=1; break
    fi
    i=$((i + 1)); sleep 0.25
done
OK=0
[ -n "$GALAT" ] || OK=1
curl -sf "http://127.0.0.1:$PORT/" \
    | grep -q "website DZECK Berubah" || OK=1
grep -q "overlay di browser" dev.log || OK=1
catat "dev app: overlay galat + server lama tetap jalan" $OK

# Perbaiki -> pulih, galat kosong.
sed -i '/pub fn rusak/d' situs-saya/app/page.dzeck
i=0
PULIH=""
while [ $i -lt 480 ]; do
    # Versi: 1 awal, 2 hot reload, rusak tetap 2,
    # pulih harus 3 dengan galat kosong.
    if curl -sf "http://127.0.0.1:$PORT/__dzeck_reload" \
            2>/dev/null \
            | grep -q '"versi":"3","galat":""'; then
        PULIH=1; break
    fi
    i=$((i + 1)); sleep 0.25
done
OK=0
[ -n "$PULIH" ] || OK=1
curl -sf "http://127.0.0.1:$PORT/api/halo" \
    | grep -q "Halo dari DZECK" || OK=1
catat "dev app: perbaiki berkas -> pulih otomatis" $OK
[ $OK -eq 0 ] || { tail -n 20 dev.log; curl -s "http://127.0.0.1:$PORT/__dzeck_reload"; echo; }
kill "$DEV_PID" 2>/dev/null; sleep 1; DEV_PID=""

# --- 5. Satu berkas lama + --senyap + hot reload ---
mkdir -p satu-berkas
cat > satu-berkas/main.dzeck <<'EOF'
// rute: GET /
// rute: POST /api/chat
fn handler(request: String) -> String {
    if request.contains("/api/chat") {
        return http_response(200, "application/json",
            "{\"ok\":true}");
    }
    return http_response(200, "text/html",
        "<html><body><h1>satu berkas v1</h1></body></html>");
}
fn main() {
    let a: Vec<String> = args();
    let mut port: i64 = 3000;
    if a.len() > 1 {
        port = parse_i64(a[1].clone()).unwrap_or(3000);
    }
    http_serve(port, handler);
}
EOF
(cd satu-berkas && exec "$DZECK" dev "$PORT2" --senyap) \
    >dev-satu.log 2>&1 &
DEV_PID=$!
i=0
while [ $i -lt 480 ]; do
    curl -sf "http://127.0.0.1:$PORT2/" >/dev/null 2>&1 && break
    i=$((i + 1)); sleep 0.25
done
OK=0
grep -q "satu berkas main.dzeck" dev-satu.log || OK=1
grep -qE "POST +/api/chat" dev-satu.log || OK=1
curl -sf "http://127.0.0.1:$PORT2/" >satu.html || OK=1
grep -q "satu berkas v1" satu.html || OK=1
grep -q '__dzeck_reload.js' satu.html || OK=1
curl -sf "http://127.0.0.1:$PORT2/__dzeck_reload" \
    | grep -q '"versi"' || OK=1
# Senyap: tidak ada baris log request.
if grep -qE "GET / 200 [0-9]+ms" dev-satu.log; then OK=1; fi
catat "dev satu berkas: hot reload sisipan + rute anotasi + senyap" $OK
[ $OK -eq 0 ] || { tail -n 25 dev-satu.log; cat satu.html; }

sed -i 's/satu berkas v1/satu berkas v2/' satu-berkas/main.dzeck
i=0
BERUBAH=""
while [ $i -lt 480 ]; do
    if curl -sf "http://127.0.0.1:$PORT2/" 2>/dev/null \
            | grep -q "satu berkas v2"; then
        BERUBAH=1; break
    fi
    i=$((i + 1)); sleep 0.25
done
OK=0
[ -n "$BERUBAH" ] || OK=1
catat "dev satu berkas: ubah main.dzeck -> konten baru" $OK
kill "$DEV_PID" 2>/dev/null; sleep 1; DEV_PID=""

# --- 6. dzeck bangun app/ + service ---
OK=0
"$DZECK" bangun situs-saya >bangun.log 2>&1 || OK=1
[ -x situs-saya/situs-saya ] || OK=1
catat "bangun app: satu executable dari struktur app/" $OK

OK=0
"$DZECK" service semua situs-saya >service.log 2>&1 || OK=1
[ -f situs-saya/situs-saya.service ] || OK=1
[ -f situs-saya/Dockerfile ] || OK=1
[ -f situs-saya/docker-compose.yml ] || OK=1
grep -q "ExecStart=.*/situs-saya" situs-saya/situs-saya.service || OK=1
grep -q "Environment=PORT=3000" situs-saya/situs-saya.service || OK=1
grep -q "FROM debian" situs-saya/Dockerfile || OK=1
grep -q "restart: unless-stopped" situs-saya/docker-compose.yml || OK=1
if command -v systemd-analyze >/dev/null 2>&1; then
    systemd-analyze verify situs-saya/situs-saya.service \
        >verify.log 2>&1 || OK=1
fi
# Tolak timpa tanpa --paksa + nama buruk.
"$DZECK" service systemd situs-saya >/dev/null 2>&1 && OK=1
"$DZECK" service systemd situs-saya --nama 'Nama Buruk!' \
    >/dev/null 2>&1 && OK=1
catat "service: systemd/docker/compose valid + tolak timpa/nama buruk" $OK

echo "RINGKASAN DEV-UX: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
