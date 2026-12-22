#!/bin/sh
# Tes Tahap 3 Batch A backend DZECK: HTTP terstruktur
# (stdlib/http.dzeck), JSON penuh (stdlib/json.dzeck), HTTP client,
# dan contoh backend API JSON + SQLite (examples/backend.dzeck).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit bootstrap/:
# bibit mengompilasi compiler generasi-1 dari selfhost/dzeckc.dzeck
# (bibit lama belum mengenal perbaikan rename modul yang dipakai
# stdlib json/http), sesudah itu generasi-1 yang mengompilasi
# semua program tes. Assembler/linker memakai bibit bootstrap/.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
trap 'if [ -n "$PID_SERVER" ]; then kill "$PID_SERVER" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT="${BACKEND_PORT:-18080}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

# --- 1. Compiler generasi-1 dari bibit bootstrap ---------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1 dari sumber" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- 2. JSON penuh: parse, akses, stringify, roundtrip ---------------
cat >"$TMP/uji-json.dzeck" <<'EOF'
use stdlib::json;
fn main() {
    let teks: String = "{\"nama\":\"Ani \\\"Hebat\\\"\",\"nilai\":[90,80.5,-3e2],\"lulus\":true,\"catatan\":null,\"alamat\":{\"kota\":\"Jakarta\",\"kode\":10110},\"emoji\":\"\\uD83D\\uDE00\\u00e9\",\"besar\":1234567890123}";
    println(json::valid(&teks));
    let data: json::Json = json::parse(&teks);
    println(json::jenis(&data));
    let nama: json::Json = json::field(&data, "nama");
    println(json::sebagai_teks(nama));
    let nilai: json::Json = json::field(&data, "nilai");
    println(json::panjang(&nilai));
    println(json::sebagai_angka(json::indeks(&nilai, 1)));
    let alamat: json::Json = json::field(&data, "alamat");
    println(json::sebagai_teks(json::field(&alamat, "kota")));
    println(json::sebagai_teks(json::field(&data, "emoji")));
    println(json::sebagai_bulat(json::field(&data, "besar")));
    println(json::stringify(data.clone()));
    let rusak: String = "{\"a\":}";
    println(json::valid(&rusak));
    let mut buat: json::Json = json::objek_kosong();
    buat = json::tambah_field(buat, "id", json::dari_bulat(7));
    buat = json::tambah_field(buat, "tag",
        json::tambah_array(json::array_kosong(), json::dari_teks("baru")));
    println(json::stringify(buat));
    let rt: String = json::stringify(data.clone());
    println(json::stringify(json::parse(&rt)) == rt);
}
EOF
if rantai "$TMP/uji-json.dzeck" "$TMP/run/uji-json" >"$TMP/json.build.log" 2>&1 &&
   "$TMP/run/uji-json" >"$TMP/json.out" 2>&1 &&
   grep -qx "true" "$TMP/json.out" &&
   grep -qx "objek" "$TMP/json.out" &&
   grep -qx 'Ani "Hebat"' "$TMP/json.out" &&
   grep -qx "80.5" "$TMP/json.out" &&
   grep -qx "Jakarta" "$TMP/json.out" &&
   grep -qx "1234567890123" "$TMP/json.out" &&
   grep -qx "false" "$TMP/json.out" &&
   grep -qFx '{"id":7,"tag":["baru"]}' "$TMP/json.out"; then
    catat "json: parse bersarang, field/indeks, escape unicode, roundtrip" 0
else
    catat "json: parse bersarang, field/indeks, escape unicode, roundtrip" 1
    cat "$TMP/json.out" 2>/dev/null
    tail -n 5 "$TMP/json.build.log" 2>/dev/null
fi

# --- 3. Parser HTTP terstruktur --------------------------------------
cat >"$TMP/uji-http.dzeck" <<'EOF'
use stdlib::http;
fn main() {
    let mentah: String = "POST /api/produk?nama=kopi+susu&halaman=2 HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/x-www-form-urlencoded\r\nCookie: sesi=abc123; tema=gelap\r\n\r\nnama=Teh%20Manis&harga=5000";
    let req: http::Permintaan = http::parse(&mentah);
    println(req.method);
    println(req.path);
    println(http::query_param(&req, "nama"));
    println(http::header(&req, "Content-Type"));
    println(http::form_param(&req, "nama"));
    println(http::form_param(&req, "harga"));
    println(http::cookie(&req, "sesi"));
    println(http::cookie(&req, "tema"));
    println(http::url_encode("kopi susu & teh"));
    println(http::url_decode("kopi%20susu+%26+teh"));
}
EOF
if rantai "$TMP/uji-http.dzeck" "$TMP/run/uji-http" >"$TMP/http.build.log" 2>&1 &&
   "$TMP/run/uji-http" >"$TMP/http.out" 2>&1 &&
   grep -qx "POST" "$TMP/http.out" &&
   grep -qx "/api/produk" "$TMP/http.out" &&
   grep -qx "kopi susu" "$TMP/http.out" &&
   grep -qx "application/x-www-form-urlencoded" "$TMP/http.out" &&
   grep -qx "Teh Manis" "$TMP/http.out" &&
   grep -qx "5000" "$TMP/http.out" &&
   grep -qx "abc123" "$TMP/http.out" &&
   grep -qx "gelap" "$TMP/http.out" &&
   grep -qx "kopi%20susu%20%26%20teh" "$TMP/http.out" &&
   grep -qx "kopi susu & teh" "$TMP/http.out"; then
    catat "http parser: method/path/query/header/form/cookie/url-codec" 0
else
    catat "http parser: method/path/query/header/form/cookie/url-codec" 1
    cat "$TMP/http.out" 2>/dev/null
    tail -n 5 "$TMP/http.build.log" 2>/dev/null
fi

# --- 4. Contoh backend: API JSON + SQLite lewat curl -----------------
if rantai examples/backend.dzeck "$TMP/run/backend" >"$TMP/backend.build.log" 2>&1; then
    catat "backend: examples/backend.dzeck terbangun rantai DZECK" 0
else
    catat "backend: examples/backend.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/backend.build.log"
fi

mkdir -p "$TMP/run-backend"
(cd "$TMP/run-backend" && "$TMP/run/backend" "$PORT" >server.log 2>&1) &
PID_SERVER=$!
ok=1
i=0
while [ $i -lt 40 ]; do
    if curl -sf "http://127.0.0.1:$PORT/" >"$TMP/root.json" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] && grep -q '"status":"ok"' "$TMP/root.json"; then
    catat "backend curl GET / -> 200 status ok" 0
else
    catat "backend curl GET / -> 200 status ok" 1
    cat "$TMP/run-backend/server.log" 2>/dev/null
fi

if curl -sf "http://127.0.0.1:$PORT/api/produk" >"$TMP/daftar.json" 2>/dev/null &&
   grep -q '"nama":"Kopi Tubruk"' "$TMP/daftar.json" &&
   grep -q '"nama":"Teh Manis"' "$TMP/daftar.json"; then
    catat "backend curl GET /api/produk -> daftar dari SQLite" 0
else
    catat "backend curl GET /api/produk -> daftar dari SQLite" 1
    cat "$TMP/daftar.json" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/tambah.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"nama":"Susu Segar","harga":12000}' \
    "http://127.0.0.1:$PORT/api/produk")"
if [ "$kode" = "201" ] && grep -q '"id":3' "$TMP/tambah.json" &&
   grep -q '"nama":"Susu Segar"' "$TMP/tambah.json"; then
    catat "backend curl POST /api/produk -> 201 produk baru" 0
else
    catat "backend curl POST /api/produk -> 201 (dapat $kode)" 1
    cat "$TMP/tambah.json" 2>/dev/null
fi

if curl -sf "http://127.0.0.1:$PORT/api/produk?id=3" >"$TMP/satu.json" 2>/dev/null &&
   grep -q '"nama":"Susu Segar"' "$TMP/satu.json" &&
   grep -q '"harga":12000' "$TMP/satu.json"; then
    catat "backend curl GET /api/produk?id=3 -> produk itu" 0
else
    catat "backend curl GET /api/produk?id=3 -> produk itu" 1
    cat "$TMP/satu.json" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/tidak-ada.json" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/api/produk?id=99")"
if [ "$kode" = "404" ] && grep -q '"error"' "$TMP/tidak-ada.json"; then
    catat "backend curl GET /api/produk?id=99 -> 404 JSON" 0
else
    catat "backend curl GET /api/produk?id=99 -> 404 JSON (dapat $kode)" 1
fi

kode="$(curl -s -o "$TMP/rute.json" -w '%{http_code}' \
    "http://127.0.0.1:$PORT/tidak-ada")"
if [ "$kode" = "404" ] && grep -q '"error"' "$TMP/rute.json"; then
    catat "backend curl GET /tidak-ada -> 404 JSON" 0
else
    catat "backend curl GET /tidak-ada -> 404 JSON (dapat $kode)" 1
fi

kode="$(curl -s -o "$TMP/rusak.json" -w '%{http_code}' -X POST \
    -d 'bukan json' "http://127.0.0.1:$PORT/api/produk")"
if [ "$kode" = "400" ] && grep -q '"error"' "$TMP/rusak.json"; then
    catat "backend curl POST body rusak -> 400 JSON" 0
else
    catat "backend curl POST body rusak -> 400 JSON (dapat $kode)" 1
fi

# --- 5. HTTP client DZECK ke server DZECK sendiri --------------------
cat >"$TMP/uji-client.dzeck" <<EOF
use stdlib::http;
fn main() {
    let r1: String = http::http_get("http://localhost:$PORT/api/produk");
    println(http::status_dari_respons(&r1));
    println(http::body_dari_respons(&r1));
    let r2: String = http::http_post("http://127.0.0.1:$PORT/api/produk",
        "{\\"nama\\":\\"Roti Bakar\\",\\"harga\\":10000}",
        "application/json");
    println(http::status_dari_respons(&r2));
    println(http::body_dari_respons(&r2));
    let r3: String = http::http_get("https://127.0.0.1:$PORT/");
    println(r3 == "");
}
EOF
if rantai "$TMP/uji-client.dzeck" "$TMP/run/uji-client" >"$TMP/client.build.log" 2>&1 &&
   timeout 20 "$TMP/run/uji-client" >"$TMP/client.out" 2>&1 &&
   grep -qx "200" "$TMP/client.out" &&
   grep -q '"nama":"Susu Segar"' "$TMP/client.out" &&
   grep -qx "201" "$TMP/client.out" &&
   grep -q '"nama":"Roti Bakar"' "$TMP/client.out" &&
   grep -qx "true" "$TMP/client.out"; then
    catat "http client: GET+POST ke server DZECK, https ditolak jujur" 0
else
    catat "http client: GET+POST ke server DZECK" 1
    cat "$TMP/client.out" 2>/dev/null
    tail -n 5 "$TMP/client.build.log" 2>/dev/null
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""

echo "RINGKASAN BACKEND: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
