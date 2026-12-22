#!/bin/sh
# Tes ekosistem DZECK ala mooncakes.io: registry v2 (akun/token
# hash, namespace, semver wajib naik, dependensi, checksum
# SHA256, deprecate, search, homepage, docs), pkg v2 (login,
# publish/install MVS transitif + dzeck.lock, update, remove,
# search, view, tree), tools/doc.dzeck, dan install.sh satu
# perintah di HOME sementara.
#
# Semua dibangun rantai DZECK tanpa cc dari bibit bootstrap/.
# Port registry bebas otomatis; override EKOSISTEM_PORT.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
PID_WEB=""
trap 'kill $PID_SERVER $PID_WEB 2>/dev/null || true; rm -rf "$TMP"' EXIT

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

PORT="${EKOSISTEM_PORT:-}"
if [ -z "$PORT" ]; then
    PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()' 2>/dev/null || echo 18119)"
fi
URL="http://127.0.0.1:$PORT"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/kerja" "$TMP/reg" \
    "$TMP/home-alice" "$TMP/home-bob" "$TMP/home-konsumen"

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
rantai tools/doc.dzeck "$TMP/run/doc" >"$TMP/doc.log" 2>&1 || bangun=1
catat "pkg + registry v2 + doc terbangun rantai DZECK" $bangun
PKG="$TMP/run/pkg"
REGISTRY="$TMP/run/registry"
DOC="$TMP/run/doc"

# SHA256 murni DZECK terhadap vektor baku.
cat >"$TMP/kerja/sha.dzeck" <<'EOF'
use stdlib::sha256;
fn main() { println(sha256::hex("abc")); }
EOF
if rantai "$TMP/kerja/sha.dzeck" "$TMP/run/sha" >"$TMP/sha.log" 2>&1 &&
   [ "$("$TMP/run/sha")" = \
     "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" ]; then
    catat "sha256 DZECK: hex(abc) cocok vektor baku" 0
else
    catat "sha256 DZECK: hex(abc) cocok vektor baku" 1
fi

# --- Paket bob/bantu dan alice/hitung (bergantung bantu) --------------
mkdir -p "$TMP/kerja/bantu/src" "$TMP/kerja/hitung/src"
cat >"$TMP/kerja/bantu/dzeck.toml" <<'EOF'
[paket]
pemilik = "bob"
nama = "bantu"
versi = "1.0.0"
deskripsi = "Pembantu aritmetika"

[dependensi]
EOF
cat >"$TMP/kerja/bantu/src/lib.dzeck" <<'EOF'
/// Mengalikan dua bilangan bulat.
pub fn kali(a: i64, b: i64) -> i64 {
    return a * b;
}
EOF
cat >"$TMP/kerja/bantu/README.md" <<'EOF'
# bantu
Paket pembantu aritmetika DZECK.
EOF
cat >"$TMP/kerja/hitung/dzeck.toml" <<'EOF'
[paket]
pemilik = "alice"
nama = "hitung"
versi = "1.0.0"
deskripsi = "Kalkulator sederhana"

[dependensi]
bob/bantu = ">=1.0.0"
EOF
cat >"$TMP/kerja/hitung/src/lib.dzeck" <<'EOF'
mod bantu;

/// Mengalikan dua bilangan lewat paket bantu.
pub fn kali(a: i64, b: i64) -> i64 {
    return bantu::kali(a, b);
}

/// Kuadrat satu bilangan.
pub fn kuadrat(a: i64) -> i64 {
    return bantu::kali(a, a);
}
EOF
cat >"$TMP/kerja/hitung/README.md" <<'EOF'
# hitung
Kalkulator sederhana DZECK.
EOF

DZECK_REGISTRY_DB="$TMP/reg/registry.db" \
    "$REGISTRY" "$PORT" >"$TMP/reg/server.log" 2>&1 &
PID_SERVER=$!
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
catat "registry v2 jalan di port $PORT" $ok

# --- Login dua pemilik ---------------------------------------------------
if HOME="$TMP/home-alice" "$PKG" login alice "$URL" \
        >"$TMP/login-alice.log" 2>&1 &&
   HOME="$TMP/home-bob" "$PKG" login bob "$URL" \
        >"$TMP/login-bob.log" 2>&1 &&
   [ -f "$TMP/home-alice/.dzeck/credentials" ] &&
   [ -f "$TMP/home-bob/.dzeck/credentials" ]; then
    catat "login: alice + bob daftar, token tersimpan lokal" 0
else
    catat "login: alice + bob daftar, token tersimpan lokal" 1
    cat "$TMP/login-alice.log" "$TMP/login-bob.log" 2>/dev/null
fi

TOKEN_ALICE="$(cut -d'|' -f3 "$TMP/home-alice/.dzeck/credentials")"
TOKEN_BOB="$(cut -d'|' -f3 "$TMP/home-bob/.dzeck/credentials")"
# Token tidak boleh tersimpan mentah di basis data registry.
if [ -n "$TOKEN_ALICE" ] &&
   ! grep -a -q "$TOKEN_ALICE" "$TMP/reg/registry.db" &&
   ! grep -a -q "$TOKEN_BOB" "$TMP/reg/registry.db"; then
    catat "auth: token mentah tidak ada di SQLite (hash saja)" 0
else
    catat "auth: token mentah tidak ada di SQLite (hash saja)" 1
fi

# Token salah -> 401; token bob ke namespace alice -> 403.
kode="$(curl -s -o "$TMP/401.json" -w '%{http_code}' -X POST \
    -H 'Authorization: Bearer token-salah' \
    -H 'Content-Type: application/json' \
    -d '{"pemilik":"alice","nama":"hitung","versi":"9.0.0","berkas":[]}' \
    "$URL/publish")"
if [ "$kode" = "401" ]; then
    catat "auth: publish token salah -> 401" 0
else
    catat "auth: publish token salah -> 401 (dapat $kode)" 1
fi
kode="$(curl -s -o "$TMP/403.json" -w '%{http_code}' -X POST \
    -H "Authorization: Bearer $TOKEN_BOB" \
    -H 'Content-Type: application/json' \
    -d '{"pemilik":"alice","nama":"hitung","versi":"9.0.0","berkas":[]}' \
    "$URL/publish")"
if [ "$kode" = "403" ]; then
    catat "auth: token bob publish namespace alice -> 403" 0
else
    catat "auth: token bob publish namespace alice -> 403 (dapat $kode)" 1
fi

# --- Publish bantu lalu hitung --------------------------------------------
if HOME="$TMP/home-bob" "$PKG" publish "$TMP/kerja/bantu" "$URL" \
        >"$TMP/publish-bantu.log" 2>&1 &&
   grep -q 'OK: paket bob/bantu 1.0.0 diterbitkan' \
       "$TMP/publish-bantu.log" &&
   HOME="$TMP/home-alice" "$PKG" publish "$TMP/kerja/hitung" "$URL" \
        >"$TMP/publish-hitung.log" 2>&1 &&
   grep -q 'OK: paket alice/hitung 1.0.0 diterbitkan' \
       "$TMP/publish-hitung.log"; then
    catat "publish: bob/bantu + alice/hitung (dependensi) 201" 0
else
    catat "publish: bob/bantu + alice/hitung (dependensi) 201" 1
    cat "$TMP/publish-bantu.log" "$TMP/publish-hitung.log" 2>/dev/null
fi

# Semver wajib naik: versi sama dan lebih rendah ditolak.
if HOME="$TMP/home-alice" "$PKG" publish "$TMP/kerja/hitung" "$URL" \
        >"$TMP/publish-ulang.log" 2>&1; then
    catat "semver: publish versi sama -> ditolak" 1
elif grep -q 'semver wajib naik' "$TMP/publish-ulang.log"; then
    catat "semver: publish versi sama -> ditolak" 0
else
    catat "semver: publish versi sama -> ditolak" 1
    cat "$TMP/publish-ulang.log"
fi

# --- Search / view / homepage / docs --------------------------------------
if HOME="$TMP/home-konsumen" "$PKG" search hitung "$URL" \
        >"$TMP/search.log" 2>&1 &&
   grep -q 'alice/hitung 1.0.0' "$TMP/search.log" &&
   HOME="$TMP/home-konsumen" "$PKG" view alice/hitung "$URL" \
        >"$TMP/view.log" 2>&1 &&
   grep -q 'terbaru: 1.0.0' "$TMP/view.log" &&
   grep -q 'bergantung: bob/bantu >=1.0.0' "$TMP/view.log"; then
    catat "pkg search + view menampilkan alice/hitung + dependensi" 0
else
    catat "pkg search + view menampilkan alice/hitung + dependensi" 1
    cat "$TMP/search.log" "$TMP/view.log" 2>/dev/null
fi

if curl -sf -H 'Accept: text/html' "$URL/" >"$TMP/home.html" &&
   grep -q 'Terbaru' "$TMP/home.html" &&
   grep -q 'Trending' "$TMP/home.html" &&
   grep -q 'alice/hitung' "$TMP/home.html" &&
   curl -sf "$URL/?q=bantu" >"$TMP/cari.html" &&
   grep -q 'bob/bantu' "$TMP/cari.html" &&
   ! grep -q 'alice/hitung' "$TMP/cari.html"; then
    catat "homepage HTML: terbaru + trending + pencarian ?q=" 0
else
    catat "homepage HTML: terbaru + trending + pencarian ?q=" 1
fi

if curl -sf "$URL/dok/alice/hitung" >"$TMP/dok.html" &&
   grep -q 'Mengalikan dua bilangan lewat paket bantu' \
       "$TMP/dok.html" &&
   grep -q 'pub fn kali' "$TMP/dok.html" &&
   "$DOC" "$TMP/kerja/hitung" "$TMP/dok-lokal.html" \
       >"$TMP/doc.log" 2>&1 &&
   grep -q 'Kuadrat satu bilangan' "$TMP/dok-lokal.html"; then
    catat "docs: /dok/alice/hitung + tools/doc dari /// + pub fn" 0
else
    catat "docs: /dok/alice/hitung + tools/doc dari /// + pub fn" 1
    cat "$TMP/doc.log" 2>/dev/null
fi

# --- Konsumen: install transitif + lock + jalan ---------------------------
(cd "$TMP/kerja" && HOME="$TMP/home-konsumen" "$PKG" new aplikasi \
    >new.log 2>&1)
cat >"$TMP/kerja/aplikasi/src/main.dzeck" <<'EOF'
mod hitung;

fn main() {
    println(hitung::kali(6, 7));
    println(hitung::kuadrat(9));
}
EOF
if (cd "$TMP/kerja/aplikasi" && HOME="$TMP/home-konsumen" \
        "$PKG" install alice/hitung ">=1.0.0" "$URL" \
        >install.log 2>&1) &&
   [ -f "$TMP/kerja/aplikasi/vendor/alice/hitung/src/lib.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/vendor/bob/bantu/src/lib.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/src/hitung.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/src/bantu.dzeck" ] &&
   grep -q 'nama = "alice/hitung"' \
       "$TMP/kerja/aplikasi/dzeck.lock" &&
   grep -q 'nama = "bob/bantu"' "$TMP/kerja/aplikasi/dzeck.lock" &&
   grep -Eq 'checksum = "[0-9a-f]{64}"' \
       "$TMP/kerja/aplikasi/dzeck.lock" &&
   grep -qx 'alice/hitung = ">=1.0.0"' \
       "$TMP/kerja/aplikasi/dzeck.toml"; then
    catat "install: transitif bob/bantu + vendor namespace + lock" 0
else
    catat "install: transitif bob/bantu + vendor namespace + lock" 1
    cat "$TMP/kerja/aplikasi/install.log" 2>/dev/null
    cat "$TMP/kerja/aplikasi/dzeck.lock" 2>/dev/null
fi

printf '42\n81\n' >"$TMP/diharapkan.txt"
if rantai "$TMP/kerja/aplikasi/src/main.dzeck" "$TMP/run/aplikasi" \
        >"$TMP/aplikasi.log" 2>&1 &&
   timeout 20 "$TMP/run/aplikasi" >"$TMP/aplikasi.out" 2>&1 &&
   cmp -s "$TMP/diharapkan.txt" "$TMP/aplikasi.out"; then
    catat "konsumen: mod hitung (transitif bantu) keluaran 42/81" 0
else
    catat "konsumen: mod hitung (transitif bantu) keluaran 42/81" 1
    cat "$TMP/aplikasi.out" 2>/dev/null
fi

if (cd "$TMP/kerja/aplikasi" && HOME="$TMP/home-konsumen" \
        "$PKG" tree >tree.log 2>&1) &&
   grep -q 'alice/hitung 1.0.0' "$TMP/kerja/aplikasi/tree.log" &&
   grep -q 'bob/bantu 1.0.0' "$TMP/kerja/aplikasi/tree.log"; then
    catat "pkg tree: alice/hitung -> bob/bantu dari lock" 0
else
    catat "pkg tree: alice/hitung -> bob/bantu dari lock" 1
    cat "$TMP/kerja/aplikasi/tree.log" 2>/dev/null
fi

# --- Bantu 1.1.0: lock dihormati, update menaikkan -------------------------
sed -i 's/versi = "1.0.0"/versi = "1.1.0"/' \
    "$TMP/kerja/bantu/dzeck.toml"
cat >>"$TMP/kerja/bantu/src/lib.dzeck" <<'EOF'

/// Menambah dua bilangan bulat.
pub fn tambah(a: i64, b: i64) -> i64 {
    return a + b;
}
EOF
HOME="$TMP/home-bob" "$PKG" publish "$TMP/kerja/bantu" "$URL" \
    >"$TMP/publish-bantu11.log" 2>&1
if (cd "$TMP/kerja/aplikasi" && HOME="$TMP/home-konsumen" \
        "$PKG" install "$URL" >install-lock.log 2>&1) &&
   grep -A1 'nama = "bob/bantu"' "$TMP/kerja/aplikasi/dzeck.lock" \
       | grep -q 'versi = "1.0.0"'; then
    catat "lock: install ulang tetap bob/bantu 1.0.0 sesuai lock" 0
else
    catat "lock: install ulang tetap bob/bantu 1.0.0 sesuai lock" 1
    cat "$TMP/kerja/aplikasi/install-lock.log" 2>/dev/null
    cat "$TMP/kerja/aplikasi/dzeck.lock" 2>/dev/null
fi

if (cd "$TMP/kerja/aplikasi" && HOME="$TMP/home-konsumen" \
        "$PKG" update "$URL" >update.log 2>&1) &&
   grep -A1 'nama = "bob/bantu"' "$TMP/kerja/aplikasi/dzeck.lock" \
       | grep -q 'versi = "1.1.0"'; then
    catat "update: bob/bantu naik ke 1.1.0, lock diperbarui" 0
else
    catat "update: bob/bantu naik ke 1.1.0, lock diperbarui" 1
    cat "$TMP/kerja/aplikasi/update.log" 2>/dev/null
fi

# --- Checksum rusak ditolak -------------------------------------------------
sqlite3 "$TMP/reg/registry.db" \
    "UPDATE paket_v2 SET payload = replace(payload, 'a * b', 'a + b') WHERE pemilik='bob' AND versi='1.1.0';"
(cd "$TMP/kerja" && HOME="$TMP/home-konsumen" "$PKG" new aplikasi2 \
    >new2.log 2>&1)
# MVS memilih bantu 1.0.0 dulu; update menuntut 1.1.0 yang rusak.
(cd "$TMP/kerja/aplikasi2" && HOME="$TMP/home-konsumen" \
    "$PKG" install alice/hitung ">=1.0.0" "$URL" \
    >install-awal.log 2>&1)
if (cd "$TMP/kerja/aplikasi2" && HOME="$TMP/home-konsumen" \
        "$PKG" update "$URL" >install-rusak.log 2>&1); then
    catat "checksum: payload diubah di DB -> install ditolak" 1
    cat "$TMP/kerja/aplikasi2/install-rusak.log"
elif grep -q 'checksum payload bob/bantu 1.1.0 tidak cocok' \
        "$TMP/kerja/aplikasi2/install-rusak.log"; then
    catat "checksum: payload diubah di DB -> install ditolak" 0
else
    catat "checksum: payload diubah di DB -> install ditolak" 1
    cat "$TMP/kerja/aplikasi2/install-rusak.log"
fi
sqlite3 "$TMP/reg/registry.db" \
    "UPDATE paket_v2 SET payload = replace(payload, 'a + b', 'a * b') WHERE pemilik='bob' AND versi='1.1.0';"

# --- Deprecate: resolver melewati versi deprecated ---------------------------
if HOME="$TMP/home-bob" "$PKG" deprecate bob/bantu 1.1.0 "$URL" \
        "pakai 1.0.0 dulu" >"$TMP/deprecate.log" 2>&1 &&
   HOME="$TMP/home-konsumen" "$PKG" view bob/bantu "$URL" \
        >"$TMP/view-bantu.log" 2>&1 &&
   grep -q '1.1.0.*deprecated' "$TMP/view-bantu.log" &&
   (cd "$TMP/kerja/aplikasi2" && HOME="$TMP/home-konsumen" \
        "$PKG" install alice/hitung ">=1.0.0" "$URL" \
        >install-dep.log 2>&1) &&
   grep -A1 'nama = "bob/bantu"' \
       "$TMP/kerja/aplikasi2/dzeck.lock" | grep -q 'versi = "1.0.0"'; then
    catat "deprecate: view menandai, resolver pilih 1.0.0" 0
else
    catat "deprecate: view menandai, resolver pilih 1.0.0" 1
    cat "$TMP/deprecate.log" "$TMP/view-bantu.log" 2>/dev/null
fi

# --- Remove -------------------------------------------------------------------
if (cd "$TMP/kerja/aplikasi" && HOME="$TMP/home-konsumen" \
        "$PKG" remove alice/hitung >remove.log 2>&1) &&
   ! grep -q 'alice/hitung' "$TMP/kerja/aplikasi/dzeck.toml" &&
   [ ! -d "$TMP/kerja/aplikasi/vendor/alice/hitung" ] &&
   ! grep -q 'alice/hitung' "$TMP/kerja/aplikasi/dzeck.lock"; then
    catat "remove: dependensi + vendor + entri lock terhapus" 0
else
    catat "remove: dependensi + vendor + entri lock terhapus" 1
    cat "$TMP/kerja/aplikasi/remove.log" 2>/dev/null
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""

# --- Installer satu perintah di HOME sementara --------------------------------
mkdir -p "$TMP/home-install"
if HOME="$TMP/home-install" sh install.sh >"$TMP/install.log" 2>&1 &&
   [ -x "$TMP/home-install/.local/dzeck/bin/dzeckc-dzeck" ] &&
   [ -x "$TMP/home-install/.local/dzeck/bin/pkg" ] &&
   [ -x "$TMP/home-install/.local/dzeck/bin/doc" ] &&
   HOME="$TMP/home-install" \
       "$TMP/home-install/.local/dzeck/bin/dzeckc" \
       "$TMP/home-install/.local/dzeck/examples/hello.dzeck" \
       -o "$TMP/run/hello-install" >"$TMP/hello-install.log" 2>&1 &&
   [ "$("$TMP/run/hello-install")" = "Hello from DZECKAdult" ]; then
    catat "installer: ~/.local/dzeck + hello jalan dari hasil install" 0
else
    catat "installer: ~/.local/dzeck + hello jalan dari hasil install" 1
    cat "$TMP/install.log" "$TMP/hello-install.log" 2>/dev/null
fi

# Website contoh dari hasil install (port 8080 bawaan contoh).
web_ok=1
if HOME="$TMP/home-install" \
       "$TMP/home-install/.local/dzeck/bin/dzeckc" \
       "$TMP/home-install/.local/dzeck/examples/website.dzeck" \
       -o "$TMP/run/website-install" >"$TMP/website-build.log" 2>&1; then
    "$TMP/run/website-install" >"$TMP/website.log" 2>&1 &
    PID_WEB=$!
    i=0
    while [ $i -lt 40 ]; do
        if curl -sf "http://127.0.0.1:8080/api/halo" \
                >"$TMP/website.json" 2>/dev/null; then
            web_ok=0
            break
        fi
        i=$((i + 1))
        sleep 0.5
    done
    kill "$PID_WEB" 2>/dev/null || true
    PID_WEB=""
fi
if [ $web_ok -eq 0 ] &&
   grep -q '"pesan":"Halo dari DZECK"' "$TMP/website.json"; then
    catat "installer: website contoh jalan, /api/halo benar" 0
else
    catat "installer: website contoh jalan, /api/halo benar" 1
    cat "$TMP/website.log" 2>/dev/null
fi

echo "RINGKASAN EKOSISTEM: $LULUS/$TOTAL lulus (registry v2 + pkg v2 + doc + installer, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
