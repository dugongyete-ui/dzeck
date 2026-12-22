#!/bin/sh
# Tes kerangka DZECK: routing berbasis berkas (tools/kerangka.dzeck),
# contoh situs (examples/situs), bangun satu binary, rute
# aliran/SSE app/ satu port tanpa main.dzeck kustom, dan dev
# hot reload. Semua lewat rantai DZECK tanpa cc dari bibit bootstrap/:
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

# --- 3b. aliran/SSE app/: satu port, tanpa main.dzeck ---------------
# Regresi Manus: generator app/ standar dulu tidak menangani
# SSE sehingga pengguna terpaksa main.dzeck kustom + app/.
# Proyek sementara ini HANYA app/ + dzeck.toml (tanpa
# main.dzeck authored): route ber-`pub fn aliran(ctx, h)`
# harus dilayani entry hasil generate (layani_aliran) di
# port yang sama dengan rute biasa.
mkdir -p "$TMP/tanpa-handler/app"
cat >"$TMP/tanpa-handler/app/page.dzeck" <<'EOF'
use stdlib::kerangka;
fn bukan_handler(ctx: kerangka::Konteks) -> String {
    return kerangka::teks(200, "x");
}
EOF
if "$KERANGKA" buat "$TMP/tanpa-handler" >"$TMP/buat-tanpa.log" 2>&1; then
    catat "buat: berkas tanpa tangani/aliran ditolak" 1
else
    grep -q 'pub fn aliran' "$TMP/buat-tanpa.log"
    catat "buat: berkas tanpa tangani/aliran ditolak + pesan menyebut aliran" $?
fi

DIR_ALIRAN="$TMP/situs-aliran"
mkdir -p "$DIR_ALIRAN/app/api/aliran" "$DIR_ALIRAN/app/api/halo" \
    "$DIR_ALIRAN/app/api/sapa/[nama]" "$DIR_ALIRAN/app/api/campur" \
    "$DIR_ALIRAN/app/aliran-form"
cat >"$DIR_ALIRAN/dzeck.toml" <<'EOF'
[proyek]
nama = "situs-aliran"
[web]
csrf = true
header_keamanan = true
EOF
cat >"$DIR_ALIRAN/app/page.dzeck" <<'EOF'
// metode: GET
use stdlib::kerangka;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    let token: String = kerangka::csrf_token(&ctx);
    return kerangka::html(200, "<html><body><h1>Beranda Aliran</h1>"
        + "<form method=\"post\" action=\"/aliran-form\">"
        + kerangka::csrf_field(token)
        + "<button>Kirim</button></form></body></html>");
}
EOF
cat >"$DIR_ALIRAN/app/api/halo/route.dzeck" <<'EOF'
// metode: GET
use stdlib::kerangka;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    return kerangka::json(200, "{\"pesan\":\"halo\"}");
}
EOF
cat >"$DIR_ALIRAN/app/api/aliran/route.dzeck" <<'EOF'
// metode: GET POST
use stdlib::kerangka;
use stdlib::server;
pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "mulai",
        "{\"metode\":\"" + ctx.method.clone() + "\"}", 1);
    sleep_ms(250);
    server::aliran_sse(h, "potongan", "{\"teks\":\"halo\"}", 2);
    sleep_ms(250);
    server::aliran_sse(h, "selesai", "{}", 3);
    server::aliran_selesai(h);
    return true;
}
EOF
cat >"$DIR_ALIRAN/app/api/sapa/[nama]/route.dzeck" <<'EOF'
// metode: GET
use stdlib::kerangka;
use stdlib::server;
pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "sapa",
        "{\"nama\":\"" + kerangka::param(&ctx, "nama") + "\"}", 1);
    server::aliran_selesai(h);
    return true;
}
EOF
cat >"$DIR_ALIRAN/app/api/campur/route.dzeck" <<'EOF'
// metode: GET
use stdlib::kerangka;
use stdlib::server;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    return kerangka::json(200, "{\"mode\":\"biasa\"}");
}
pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    if kerangka::query(&ctx, "mode") == "biasa" {
        return false;
    }
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "campur", "{\"mode\":\"aliran\"}", 1);
    server::aliran_selesai(h);
    return true;
}
EOF
cat >"$DIR_ALIRAN/app/aliran-form/route.dzeck" <<'EOF'
// metode: POST
use stdlib::kerangka;
use stdlib::server;
pub fn aliran(ctx: kerangka::Konteks, h: i64) -> bool {
    server::aliran_mulai(h, 200,
        "text/event-stream; charset=utf-8");
    server::aliran_sse(h, "form", "{\"ok\":true}", 1);
    server::aliran_selesai(h);
    return true;
}
EOF
if [ ! -f "$DIR_ALIRAN/main.dzeck" ] &&
   "$KERANGKA" bangun "$DIR_ALIRAN" "$TMP/run/situs-aliran" \
        >"$TMP/bangun-aliran.log" 2>&1 &&
   [ -x "$TMP/run/situs-aliran" ] &&
   [ ! -f "$DIR_ALIRAN/main.dzeck" ] &&
   grep -q 'server::layani_aliran' "$DIR_ALIRAN/entry.dzeck" &&
   grep -q 'app.aliran("GET", "/api/aliran", aliran_' \
        "$DIR_ALIRAN/rute.dzeck" &&
   grep -q 'pub fn tangani_aliran_request' \
        "$DIR_ALIRAN/rute.dzeck" &&
   [ "$(grep -c '^use stdlib::server;$' \
        "$DIR_ALIRAN/rute.dzeck")" -eq 1 ] &&
   grep -q '\[aliran\]' "$TMP/bangun-aliran.log"; then
    catat "bangun aliran: app/+dzeck.toml saja (tanpa main.dzeck) -> entry layani_aliran" 0
else
    catat "bangun aliran: app/+dzeck.toml saja -> entry layani_aliran" 1
    tail -n 10 "$TMP/bangun-aliran.log" 2>/dev/null
fi

"$TMP/run/situs-aliran" "$PORT" >"$TMP/aliran-server.log" 2>&1 &
PID_SERVER=$!
ok=1
i=0
while [ $i -lt 60 ]; do
    if curl -sf "http://127.0.0.1:$PORT/api/halo" \
            >"$TMP/aliran-halo.json" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] && grep -q '"pesan":"halo"' \
        "$TMP/aliran-halo.json" &&
   curl -sf -D "$TMP/aliran-beranda.header" \
        "http://127.0.0.1:$PORT/" >"$TMP/aliran-beranda.html" \
        2>/dev/null &&
   grep -q 'Beranda Aliran' "$TMP/aliran-beranda.html" &&
   grep -qi '^X-Content-Type-Options: nosniff' \
        "$TMP/aliran-beranda.header"; then
    catat "aliran: rute biasa / + /api/halo jalan di port yang sama" 0
else
    catat "aliran: rute biasa / + /api/halo satu port" 1
    cat "$TMP/aliran-server.log" 2>/dev/null
fi

# SSE berurutan + streaming nyata + rute biasa menjawab
# selagi aliran masih terbuka (konkuren, satu port).
python3 - "$PORT" >"$TMP/aliran-sse.out" 2>&1 <<'PY'
import socket, sys, time
port = int(sys.argv[1])
s = socket.create_connection(('127.0.0.1', port), timeout=10)
s.sendall(b'GET /api/aliran HTTP/1.1\r\nHost: x\r\n'
          b'Connection: close\r\n\r\n')
mulai = time.time(); data = b''
t_mulai = t_selesai = None; halo_ok = False
while True:
    d = s.recv(4096)
    if not d: break
    data += d
    kini = time.time() - mulai
    if t_mulai is None and b'event: mulai' in data:
        t_mulai = kini
        s2 = socket.create_connection(('127.0.0.1', port), timeout=5)
        s2.sendall(b'GET /api/halo HTTP/1.1\r\nHost: x\r\n'
                   b'Connection: close\r\n\r\n')
        resp = b''
        while True:
            d2 = s2.recv(4096)
            if not d2: break
            resp += d2
        halo_ok = (b'"pesan":"halo"' in resp
                   and b'event: selesai' not in data)
    if t_selesai is None and b'event: selesai' in data:
        t_selesai = kini
teks = data.decode('utf-8', 'replace')
print(teks)
print('mulai=%s selesai=%s halo=%s' % (t_mulai, t_selesai, halo_ok))
ok = ('text/event-stream' in teks
      and 'Transfer-Encoding: chunked' in teks
      and teks.index('event: mulai') < teks.index('event: potongan')
      < teks.index('event: selesai')
      and '"metode":"GET"' in teks and halo_ok
      and t_mulai is not None and t_selesai is not None
      and t_selesai - t_mulai >= 0.4)
sys.exit(0 if ok else 1)
PY
KODE_SSE=$?
catat "aliran: SSE GET berurutan + streaming nyata + rute biasa konkuren satu port" $KODE_SSE
if [ $KODE_SSE -ne 0 ]; then cat "$TMP/aliran-sse.out" 2>/dev/null; fi

if curl -sN -m 10 -X POST -H 'Content-Type: application/json' \
        -d '{"pesan":"halo"}' "http://127.0.0.1:$PORT/api/aliran" \
        >"$TMP/aliran-post.txt" 2>/dev/null &&
   grep -qx 'data: {"metode":"POST"}' "$TMP/aliran-post.txt" &&
   grep -qx 'event: selesai' "$TMP/aliran-post.txt"; then
    catat "aliran: SSE POST /api/aliran (chat streaming, CSRF kecuali /api)" 0
else
    catat "aliran: SSE POST /api/aliran" 1
    cat "$TMP/aliran-post.txt" 2>/dev/null
fi

if curl -sN -m 10 "http://127.0.0.1:$PORT/api/sapa/budi" \
        >"$TMP/aliran-sapa.txt" 2>/dev/null &&
   grep -qx 'data: {"nama":"budi"}' "$TMP/aliran-sapa.txt"; then
    catat "aliran: param rute [nama] terbaca di handler aliran" 0
else
    catat "aliran: param rute [nama]" 1
    cat "$TMP/aliran-sapa.txt" 2>/dev/null
fi

ok=0
curl -sN -m 10 "http://127.0.0.1:$PORT/api/campur" 2>/dev/null \
    | grep -qx 'event: campur' || ok=1
curl -sf "http://127.0.0.1:$PORT/api/campur?mode=biasa" 2>/dev/null \
    | grep -q '"mode":"biasa"' || ok=1
catat "aliran: tangani+aliran satu berkas, false meneruskan ke tangani" $ok

kode="$(curl -s -o /dev/null -D "$TMP/aliran-405.header" \
    -w '%{http_code}' -X DELETE "http://127.0.0.1:$PORT/api/aliran")"
if [ "$kode" = "405" ] &&
   grep -qi '^Allow: GET, POST' "$TMP/aliran-405.header"; then
    catat "aliran: DELETE rute aliran -> 405 Allow GET, POST" 0
else
    catat "aliran: DELETE rute aliran -> 405 (dapat $kode)" 1
fi

# CSRF tidak bisa dilewati lewat rute aliran non-/api.
kode="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
    "http://127.0.0.1:$PORT/aliran-form")"
if [ "$kode" = "403" ]; then
    catat "aliran: POST non-/api tanpa token CSRF -> 403" 0
else
    catat "aliran: POST non-/api tanpa token CSRF -> 403 (dapat $kode)" 1
fi
curl -sf -c "$TMP/aliran-cookies.txt" "http://127.0.0.1:$PORT/" \
    >"$TMP/aliran-form.html" 2>/dev/null
TOKEN="$(sed -n 's/.*name="_csrf" value="\([^"]*\)".*/\1/p' \
    "$TMP/aliran-form.html" | head -n 1)"
if [ -n "$TOKEN" ] &&
   curl -sN -m 10 -b "$TMP/aliran-cookies.txt" -X POST \
        -d "_csrf=$TOKEN" "http://127.0.0.1:$PORT/aliran-form" \
        >"$TMP/aliran-form.txt" 2>/dev/null &&
   grep -qx 'event: form' "$TMP/aliran-form.txt"; then
    catat "aliran: POST non-/api dengan token CSRF -> SSE jalan" 0
else
    catat "aliran: POST non-/api dengan token CSRF -> SSE" 1
    cat "$TMP/aliran-form.txt" 2>/dev/null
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
