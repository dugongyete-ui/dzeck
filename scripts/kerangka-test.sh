#!/bin/sh
# Tes kerangka DZECK: routing berbasis berkas (tools/kerangka.dzeck),
# contoh situs (examples/situs), bangun satu binary, dan dev hot
# reload. Semua lewat rantai DZECK tanpa cc dari bibit bootstrap/:
# bibit membangun compiler generasi-1 dari selfhost/dzeckc.dzeck
# (pola backend-test.sh, membuktikan compiler dari sumber) dan
# alat kerangka (alat tidak memakai stdlib, langsung dari bibit);
# sesudah itu generasi-1 yang mengompilasi situs lewat
# `kerangka bangun`. Bibit langsung pun bisa mengompilasi situs
# (terverifikasi manual), generasi-1 di sini untuk bukti rantai.
#
# Port bisa dioverride: KERANGKA_PORT, KERANGKA_PORT_DEV.
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
PID_DEV=""
DIR_DEV="$TMP/situs-dev"
trap 'if [ -n "$PID_SERVER" ]; then kill "$PID_SERVER" 2>/dev/null || true; fi; if [ -n "$PID_DEV" ]; then kill "$PID_DEV" 2>/dev/null || true; fi; if [ -f "$DIR_DEV/.kerangka-dev.pid" ]; then kill "$(cat "$DIR_DEV/.kerangka-dev.pid")" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT="${KERANGKA_PORT:-18093}"
PORT_DEV="${KERANGKA_PORT_DEV:-18094}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

# --- 1. Compiler generasi-1 + alat kerangka dari bibit ---------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1 dari sumber" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh tools/kerangka.dzeck \
    "$TMP/run/kerangka" >"$TMP/alat.log" 2>&1
catat "alat tools/kerangka.dzeck terbangun rantai DZECK dari bibit" $?
KERANGKA="$TMP/run/kerangka"

# Env rantai generasi-1 untuk kerangka bangun/dev.
DZECKC_DZECK="$GEN1/dzeckc-dzeck"
ASM_DZECK="$GEN1/asm-dzeck"
LINK_DZECK="$GEN1/link-dzeck"
DZECK_STDLIB="$AKAR/stdlib"
export DZECKC_DZECK ASM_DZECK LINK_DZECK DZECK_STDLIB

# --- 2. buat: pemetaan berkas + urutan statis/[param]/catch-all ------
mkdir -p "$TMP/mini/app/produk" "$TMP/mini/app/api"
for f in "index" "produk/baru" "produk/[id]" "api/[...sisa]"; do
    cat >"$TMP/mini/app/$f.dzeck" <<'EOF'
use stdlib::kerangka;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    return kerangka::teks(200, "halo");
}
EOF
done
if "$KERANGKA" buat "$TMP/mini" >"$TMP/buat.log" 2>&1 &&
   grep -q 'app.get("/", halaman_' "$TMP/mini/rute.dzeck" &&
   grep -q 'app.pakai_log();' "$TMP/mini/rute.dzeck" &&
   grep -q 'pub fn tangani_request' "$TMP/mini/rute.dzeck"; then
    catat "buat: rute.dzeck dibangkitkan (pakai_log + tangani_request)" 0
else
    catat "buat: rute.dzeck dibangkitkan" 1
    cat "$TMP/buat.log" 2>/dev/null
fi
baris_baru="$(grep -n 'app.get("/produk/baru"' "$TMP/mini/rute.dzeck" | cut -d: -f1)"
baris_id="$(grep -n 'app.get("/produk/\[id\]"' "$TMP/mini/rute.dzeck" | cut -d: -f1)"
baris_sisa="$(grep -n 'app.get("/api/\[...sisa\]"' "$TMP/mini/rute.dzeck" | cut -d: -f1)"
if [ -n "$baris_baru" ] && [ -n "$baris_id" ] && [ -n "$baris_sisa" ] &&
   [ "$baris_baru" -lt "$baris_id" ] && [ "$baris_id" -lt "$baris_sisa" ]; then
    catat "buat: urutan rute statis < [param] < [...catch-all]" 0
else
    catat "buat: urutan rute statis < [param] < [...catch-all]" 1
    grep -n 'app\.' "$TMP/mini/rute.dzeck" 2>/dev/null
fi

# --- 2b. stdlib tambahan halaman (auth/session) ikut dimuat ---------
# Regresi: generator dulu membuang semua `use stdlib::...;`
# halaman tetapi hanya memuat kerangka/json/db/web/http di
# rute.dzeck, jadi halaman ber-stdlib::auth gagal E0202.
mkdir -p "$TMP/mini-auth/app/api/hash"
cat >"$TMP/mini-auth/app/api/hash/route.dzeck" <<'EOF'
// metode: GET
use stdlib::kerangka;
use stdlib::auth;
use stdlib::session;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    let c: String = session::cookie("x", 60, false);
    return kerangka::json(200, "{\"iterasi\":"
        + to_string(auth::iterasi_bawaan())
        + ",\"cookie\":" + to_string(c.len()) + "}");
}
EOF
if "$KERANGKA" buat "$TMP/mini-auth" >"$TMP/buat-auth.log" 2>&1 &&
   grep -q '^use stdlib::auth;$' "$TMP/mini-auth/rute.dzeck" &&
   grep -q '^use stdlib::session;$' "$TMP/mini-auth/rute.dzeck" &&
   [ "$(grep -c '^use stdlib::auth;$' "$TMP/mini-auth/rute.dzeck")" -eq 1 ]; then
    catat "buat: stdlib tambahan halaman (auth/session) dimuat sekali di rute.dzeck" 0
else
    catat "buat: stdlib tambahan halaman (auth/session) dimuat sekali di rute.dzeck" 1
    cat "$TMP/buat-auth.log" 2>/dev/null
    head -n 12 "$TMP/mini-auth/rute.dzeck" 2>/dev/null
fi
if "$KERANGKA" bangun "$TMP/mini-auth" "$TMP/run/mini-auth" \
        >"$TMP/bangun-auth.log" 2>&1 && [ -x "$TMP/run/mini-auth" ]; then
    catat "bangun: halaman ber-stdlib::auth/session menjadi satu binary" 0
else
    catat "bangun: halaman ber-stdlib::auth/session menjadi satu binary" 1
    tail -n 10 "$TMP/bangun-auth.log" 2>/dev/null
fi

# --- 3. bangun: contoh situs menjadi SATU binary ----------------------
if "$KERANGKA" bangun examples/situs "$TMP/run/situs" \
        >"$TMP/bangun.log" 2>&1 && [ -x "$TMP/run/situs" ]; then
    catat "bangun: examples/situs -> satu binary ($(wc -c <"$TMP/run/situs") byte)" 0
else
    catat "bangun: examples/situs -> satu binary" 1
    tail -n 10 "$TMP/bangun.log" 2>/dev/null
fi

# Jalankan binary di folder kosong sementara; DB di sana.
mkdir -p "$TMP/kosong"
(cd "$TMP/kosong" && DZECK_DB="$TMP/kosong/produk.db" \
    "$TMP/run/situs" "$PORT" >server.log 2>&1) &
PID_SERVER=$!
ok=1
i=0
while [ $i -lt 60 ]; do
    if curl -sf "http://127.0.0.1:$PORT/" >"$TMP/beranda.html" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] && grep -q 'Toko DZECK' "$TMP/beranda.html" &&
   grep -q 'Kopi Tubruk' "$TMP/beranda.html" &&
   grep -q 'href="/produk/1"' "$TMP/beranda.html" &&
   grep -q 'Teh Manis' "$TMP/beranda.html"; then
    catat "curl GET / -> SSR produk seed + tautan detail" 0
else
    catat "curl GET / -> SSR produk seed + tautan detail" 1
    cat "$TMP/beranda.html" "$TMP/kosong/server.log" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/detail.html" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/produk/1")"
if [ "$kode" = "200" ] && grep -q 'Kopi Tubruk' "$TMP/detail.html" &&
   grep -q 'Rp15000' "$TMP/detail.html"; then
    catat "curl GET /produk/1 -> detail produk" 0
else
    catat "curl GET /produk/1 -> detail produk (dapat $kode)" 1
    cat "$TMP/detail.html" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/detail404.html" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/produk/99")"
if [ "$kode" = "404" ] && grep -q 'produk tidak ditemukan' "$TMP/detail404.html"; then
    catat "curl GET /produk/99 -> 404 produk" 0
else
    catat "curl GET /produk/99 -> 404 produk (dapat $kode)" 1
fi

if curl -sf "http://127.0.0.1:$PORT/api/produk" >"$TMP/api.json" 2>/dev/null &&
   grep -q '"nama":"Kopi Tubruk"' "$TMP/api.json"; then
    catat "curl GET /api/produk -> daftar JSON" 0
else
    catat "curl GET /api/produk -> daftar JSON" 1
    cat "$TMP/api.json" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/api-post.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"nama":"Susu Segar","harga":12000}' \
    "http://127.0.0.1:$PORT/api/produk")"
if [ "$kode" = "201" ] && grep -q '"nama":"Susu Segar"' "$TMP/api-post.json" &&
   curl -sf "http://127.0.0.1:$PORT/api/produk" 2>/dev/null |
       grep -q '"nama":"Susu Segar"'; then
    catat "curl POST /api/produk -> 201 + tersimpan" 0
else
    catat "curl POST /api/produk -> 201 (dapat $kode)" 1
    cat "$TMP/api-post.json" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/form.html" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/tambah")"
if [ "$kode" = "200" ] && grep -q '<form method="post" action="/tambah">' \
        "$TMP/form.html"; then
    catat "curl GET /tambah -> form HTML" 0
else
    catat "curl GET /tambah -> form HTML (dapat $kode)" 1
fi

kode="$(curl -s -o /dev/null -D "$TMP/tambah.header" -w '%{http_code}' \
    -X POST -d 'nama=Roti+Bakar&harga=10000' \
    "http://127.0.0.1:$PORT/tambah")"
if [ "$kode" = "302" ] && grep -qi '^Location: /' "$TMP/tambah.header" &&
   curl -sf "http://127.0.0.1:$PORT/" 2>/dev/null | grep -q 'Roti Bakar'; then
    catat "curl POST /tambah -> 302 alih / + produk tampil" 0
else
    catat "curl POST /tambah -> 302 alih / (dapat $kode)" 1
    cat "$TMP/tambah.header" 2>/dev/null
fi

kode="$(curl -s -o /dev/null -D "$TMP/profil.header" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/profil")"
if [ "$kode" = "302" ] && grep -qi '^Location: /login' "$TMP/profil.header"; then
    catat "curl GET /profil tanpa login -> 302 /login" 0
else
    catat "curl GET /profil tanpa login -> 302 /login (dapat $kode)" 1
fi

kode="$(curl -s -o /dev/null -D "$TMP/login.header" -c "$TMP/cookies.txt" \
    -w '%{http_code}' -X POST -d 'nama=Budi' \
    "http://127.0.0.1:$PORT/login")"
if [ "$kode" = "302" ] && grep -qi '^Location: /profil' "$TMP/login.header" &&
   grep -qi '^Set-Cookie: sesi=' "$TMP/login.header"; then
    catat "curl POST /login -> 302 /profil + Set-Cookie sesi" 0
else
    catat "curl POST /login -> 302 + cookie (dapat $kode)" 1
    cat "$TMP/login.header" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/profil.html" -b "$TMP/cookies.txt" \
    -w '%{http_code}' "http://127.0.0.1:$PORT/profil")"
if [ "$kode" = "200" ] && grep -q 'Halo, Budi!' "$TMP/profil.html"; then
    catat "curl GET /profil dengan cookie -> nama pengguna" 0
else
    catat "curl GET /profil dengan cookie (dapat $kode)" 1
    cat "$TMP/profil.html" 2>/dev/null
fi

kode="$(curl -s -o /dev/null -w '%{http_code}' \
    "http://127.0.0.1:$PORT/tidak-ada")"
if [ "$kode" = "404" ]; then
    catat "curl GET /tidak-ada -> 404" 0
else
    catat "curl GET /tidak-ada -> 404 (dapat $kode)" 1
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""

# --- 4. dev: hot reload tanpa restart manual --------------------------
cp -r examples/situs "$DIR_DEV"
rm -f "$DIR_DEV/rute.dzeck" "$DIR_DEV/.kerangka-dev.pid"
DZECK_DB="$DIR_DEV/produk.db" \
    "$KERANGKA" dev "$DIR_DEV" "$PORT_DEV" >"$TMP/dev.log" 2>&1 &
PID_DEV=$!
ok=1
i=0
while [ $i -lt 120 ]; do
    if curl -sf "http://127.0.0.1:$PORT_DEV/" >"$TMP/dev-awal.html" 2>/dev/null &&
       grep -q 'Toko DZECK' "$TMP/dev-awal.html"; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
catat "dev: server awal jalan di port $PORT_DEV" $ok
if [ $ok -ne 0 ]; then
    tail -n 10 "$TMP/dev.log" 2>/dev/null
fi

# Ubah teks halaman index; dev harus bangun ulang sendiri.
sed -i 's/Toko DZECK/Toko DZECK Baru/' "$DIR_DEV/app/index.dzeck"
ok=1
i=0
while [ $i -lt 180 ]; do
    if curl -sf "http://127.0.0.1:$PORT_DEV/" 2>/dev/null |
           grep -q 'Toko DZECK Baru'; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
catat "dev: hot reload menampilkan teks baru tanpa restart manual" $ok
if [ $ok -ne 0 ]; then
    tail -n 15 "$TMP/dev.log" 2>/dev/null
fi

# Matikan dev (SIGTERM); server anak harus ikut mati.
ANAK=""
if [ -f "$DIR_DEV/.kerangka-dev.pid" ]; then
    ANAK="$(cat "$DIR_DEV/.kerangka-dev.pid")"
fi
kill "$PID_DEV" 2>/dev/null || true
sleep 1
ok=0
if curl -sf -m 2 "http://127.0.0.1:$PORT_DEV/" >/dev/null 2>&1; then
    ok=1
fi
if [ -n "$ANAK" ] && kill -0 "$ANAK" 2>/dev/null; then
    ok=1
fi
catat "dev: SIGTERM ke alat ikut membunuh server anak" $ok
PID_DEV=""

echo "RINGKASAN KERANGKA: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
