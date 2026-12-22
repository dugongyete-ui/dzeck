#!/bin/sh
# Tes login GitHub (device flow) registry DZECK dengan mock
# GitHub lokal (scripts/mock-github.py): pkg login-github ->
# device code -> polling authorization_pending -> token GitHub
# -> registry POST /login/github (verifikasi GET /user) ->
# token registry tersimpan -> publish namespace hasil login.
# Token GitHub salah ditolak 401, namespace lokal yang sudah
# diklaim ditolak 409, login ulang memutar token registry.
#
# Ini bukti alur terhadap mock yang meniru GitHub (termasuk
# respons chunked dan kewajiban User-Agent). Alur nyata ke
# github.com BELUM terbukti: butuh client id OAuth App milik
# dzeck, lihat docs/OAUTH_GITHUB.md.
#
# Semua dibangun rantai DZECK tanpa cc dari bibit bootstrap/.
# Port bebas otomatis; keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_REGISTRY=""
PID_MOCK=""
trap 'kill $PID_REGISTRY $PID_MOCK 2>/dev/null || true; rm -rf "$TMP"' EXIT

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

port_bebas() {
    python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()' 2>/dev/null || echo 18123
}
PORT_REGISTRY="$(port_bebas)"
URL="http://127.0.0.1:$PORT_REGISTRY"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/kerja" "$TMP/reg" "$TMP/home"

# --- 1. Bangun gen1 + pkg + registry lewat rantai DZECK --------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

bangun=0
rantai tools/pkg.dzeck "$TMP/run/pkg" >"$TMP/pkg.log" 2>&1 || bangun=1
rantai examples/registry.dzeck "$TMP/run/registry" \
    >"$TMP/registry.log" 2>&1 || bangun=1
catat "pkg + registry terbangun rantai DZECK" $bangun
PKG="$TMP/run/pkg"
REGISTRY="$TMP/run/registry"

# --- 2. Mock GitHub + registry diarahkan ke mock ----------------------
python3 scripts/mock-github.py 0 "$TMP/mock.log" "$TMP/mock.port" \
    >"$TMP/mock.out" 2>&1 &
PID_MOCK=$!
i=0
while [ $i -lt 40 ] && [ ! -s "$TMP/mock.port" ]; do
    i=$((i + 1))
    sleep 0.25
done
PORT_MOCK="$(cat "$TMP/mock.port" 2>/dev/null)"
MOCK="http://127.0.0.1:$PORT_MOCK"
if [ -n "$PORT_MOCK" ] && curl -sf -H 'User-Agent: tes' \
        -H 'Authorization: Bearer gho_token_uji_1234567890' \
        "$MOCK/user" >"$TMP/mock-user.json" 2>/dev/null &&
   grep -q '"login": "Dzeck-Uji"' "$TMP/mock-user.json"; then
    catat "mock GitHub hidup di $MOCK, GET /user chunked terbaca curl" 0
else
    catat "mock GitHub hidup, GET /user chunked terbaca curl" 1
    cat "$TMP/mock.out" "$TMP/mock-user.json" 2>/dev/null
fi

DZECK_REGISTRY_DB="$TMP/reg/registry.db" \
DZECK_GITHUB_API_BASE="$MOCK" \
    "$REGISTRY" "$PORT_REGISTRY" >"$TMP/reg/server.log" 2>&1 &
PID_REGISTRY=$!
ok=1
i=0
while [ $i -lt 40 ]; do
    if curl -sf "$URL/" >"$TMP/root.json" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
catat "registry hidup di $URL (API GitHub -> mock)" $ok

# --- 3. Tanpa client id harus gagal jelas -----------------------------
if HOME="$TMP/home" DZECK_GITHUB_OAUTH_BASE="$MOCK" \
        "$PKG" login-github "$URL" >"$TMP/tanpa-client.log" 2>&1; then
    catat "login-github tanpa DZECK_GITHUB_CLIENT_ID -> gagal" 1
    cat "$TMP/tanpa-client.log"
elif grep -q 'DZECK_GITHUB_CLIENT_ID belum diisi' \
        "$TMP/tanpa-client.log"; then
    catat "login-github tanpa DZECK_GITHUB_CLIENT_ID -> gagal jelas" 0
else
    catat "login-github tanpa DZECK_GITHUB_CLIENT_ID -> gagal jelas" 1
    cat "$TMP/tanpa-client.log"
fi

# --- 4. Login GitHub penuh lewat mock ---------------------------------
if HOME="$TMP/home" DZECK_GITHUB_CLIENT_ID="client-uji-dzeck" \
        DZECK_GITHUB_OAUTH_BASE="$MOCK" \
        timeout 60 "$PKG" login-github "$URL" \
        >"$TMP/login-github.log" 2>&1 &&
   grep -q "Buka $MOCK/login/device lalu masukkan kode: WDJB-MJHT" \
        "$TMP/login-github.log" &&
   grep -q 'OK: login GitHub sebagai dzeck-uji' \
        "$TMP/login-github.log" &&
   grep -q "^dzeck-uji|$URL|" "$TMP/home/.dzeck/credentials" &&
   ! grep -q 'gho_token_uji' "$TMP/login-github.log"; then
    catat "login-github: user_code tampil, polling pending, namespace dzeck-uji, token registry tersimpan, token GitHub tidak tercetak" 0
else
    catat "login-github: user_code tampil, polling pending, namespace dzeck-uji, token registry tersimpan" 1
    cat "$TMP/login-github.log" 2>/dev/null
    cat "$TMP/home/.dzeck/credentials" 2>/dev/null
fi
TOKEN1="$(cut -d'|' -f3 "$TMP/home/.dzeck/credentials" 2>/dev/null)"

# Header yang benar-benar dikirim pkg/registry ke mock.
if grep -q 'POST /login/device/code accept=application/json' \
        "$TMP/mock.log" &&
   grep -q 'POST /login/oauth/access_token accept=application/json' \
        "$TMP/mock.log" &&
   grep -q 'GET /user authorization=Bearer gho_token_uji_1234567890 user-agent=dzeck-registry' \
        "$TMP/mock.log"; then
    catat "header: Accept json (pkg) + Authorization & User-Agent dzeck-registry (registry)" 0
else
    catat "header: Accept json + Authorization & User-Agent" 1
    cat "$TMP/mock.log" 2>/dev/null
fi

# --- 5. Publish namespace hasil login GitHub ---------------------------
mkdir -p "$TMP/kerja/hitung/src"
cat >"$TMP/kerja/hitung/dzeck.toml" <<'EOF'
[paket]
pemilik = "dzeck-uji"
nama = "hitung"
versi = "1.0.0"
deskripsi = "Paket uji namespace GitHub"

[dependensi]
EOF
cat >"$TMP/kerja/hitung/src/lib.dzeck" <<'EOF'
/// Mengalikan dua bilangan bulat.
pub fn kali(a: i64, b: i64) -> i64 {
    return a * b;
}
EOF
if (cd "$TMP/kerja" && HOME="$TMP/home" \
        "$PKG" publish hitung "$URL" >publish.log 2>&1) &&
   grep -q 'registry menjawab 201' "$TMP/kerja/publish.log" &&
   grep -q 'OK: paket dzeck-uji/hitung 1.0.0 diterbitkan' \
        "$TMP/kerja/publish.log"; then
    catat "publish dzeck-uji/hitung 1.0.0 dengan token hasil login GitHub -> 201" 0
else
    catat "publish dzeck-uji/hitung 1.0.0 dengan token hasil login GitHub -> 201" 1
    cat "$TMP/kerja/publish.log" 2>/dev/null
fi

# --- 6. Token GitHub salah ditolak 401 ---------------------------------
kode="$(curl -s -o "$TMP/salah.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"token":"gho_token_salah_123456"}' \
    "$URL/login/github")"
if [ "$kode" = "401" ] && grep -q 'token GitHub ditolak' \
        "$TMP/salah.json"; then
    catat "POST /login/github token GitHub salah -> 401" 0
else
    catat "POST /login/github token GitHub salah -> 401 (dapat $kode)" 1
    cat "$TMP/salah.json" 2>/dev/null
fi

# Bentuk token jahat (injeksi header) ditolak 400 sebelum ke GitHub.
kode="$(curl -s -o "$TMP/jahat.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"token":"abc\r\nX-Jahat: 1"}' \
    "$URL/login/github")"
if [ "$kode" = "400" ]; then
    catat "POST /login/github token berisi CRLF -> 400" 0
else
    catat "POST /login/github token berisi CRLF -> 400 (dapat $kode)" 1
    cat "$TMP/jahat.json" 2>/dev/null
fi

# --- 7. Namespace lokal tidak bisa diambil alih GitHub -----------------
kode_akun="$(curl -s -o "$TMP/akun.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"nama":"squatter"}' "$URL/akun")"
kode="$(curl -s -o "$TMP/ambil-alih.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"token":"gho_token_squatter_123"}' \
    "$URL/login/github")"
if [ "$kode_akun" = "201" ] && [ "$kode" = "409" ] &&
   grep -q 'sudah didaftarkan sebagai akun lokal' \
        "$TMP/ambil-alih.json"; then
    catat "namespace lokal squatter + login GitHub Squatter -> 409 tidak diambil alih" 0
else
    catat "namespace lokal + login GitHub sama -> 409 (akun $kode_akun, github $kode)" 1
    cat "$TMP/ambil-alih.json" 2>/dev/null
fi

# --- 8. Login ulang memutar token registry -----------------------------
if HOME="$TMP/home" DZECK_GITHUB_CLIENT_ID="client-uji-dzeck" \
        DZECK_GITHUB_OAUTH_BASE="$MOCK" \
        timeout 60 "$PKG" login-github "$URL" \
        >"$TMP/login-github2.log" 2>&1 &&
   grep -q 'OK: login GitHub sebagai dzeck-uji' \
        "$TMP/login-github2.log"; then
    catat "login-github kedua berhasil (akun GitHub yang sama)" 0
else
    catat "login-github kedua berhasil" 1
    cat "$TMP/login-github2.log" 2>/dev/null
fi
TOKEN2="$(cut -d'|' -f3 "$TMP/home/.dzeck/credentials" 2>/dev/null)"
kode_lama="$(curl -s -o /dev/null -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN1" "$URL/saya")"
kode_baru="$(curl -s -o "$TMP/saya.json" -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN2" "$URL/saya")"
if [ -n "$TOKEN1" ] && [ -n "$TOKEN2" ] && [ "$TOKEN1" != "$TOKEN2" ] &&
   [ "$kode_lama" = "401" ] && [ "$kode_baru" = "200" ] &&
   grep -q '"nama":"dzeck-uji"' "$TMP/saya.json"; then
    catat "token registry berputar: lama 401, baru 200 /saya dzeck-uji" 0
else
    catat "token registry berputar: lama 401 ($kode_lama), baru 200 ($kode_baru)" 1
    cat "$TMP/saya.json" 2>/dev/null
fi

kill "$PID_REGISTRY" "$PID_MOCK" 2>/dev/null || true
PID_REGISTRY=""
PID_MOCK=""

echo "RINGKASAN OAUTH GITHUB: $LULUS/$TOTAL lulus (mock GitHub lokal, rantai DZECK tanpa cc; alur nyata butuh client id dzeck)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
