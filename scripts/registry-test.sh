#!/bin/sh
# Tes Batch Registry Online DZECK: tools/pkg.dzeck publish/install
# lewat HTTP dan examples/registry.dzeck (POST /publish,
# GET /paket/<nama>/<versi>, GET /daftar, simpan SQLite).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit bootstrap/:
# bibit mengompilasi compiler generasi-1 dari selfhost/dzeckc.dzeck
# (pkg/registry memakai stdlib http/json/db, bibit lama belum
# mengenal perbaikan rename modul stdlib), sesudah itu generasi-1
# yang mengompilasi pkg, registry, dan program konsumen.
# Assembler/linker memakai bibit bootstrap/.
#
# Alur bukti: buat paket contoh hitung (src/lib.dzeck + modul
# src/bantu.dzeck), publish ke registry lokal, buat proyek lain
# dengan pkg new, install dari registry, kompilasi program yang
# `mod hitung;`, jalankan, keluaran diperiksa persis.
#
# Port bebas dipilih otomatis; override dengan REGISTRY_PORT.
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

PORT="${REGISTRY_PORT:-}"
if [ -z "$PORT" ]; then
    PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()' 2>/dev/null || echo 18117)"
fi
URL="http://127.0.0.1:$PORT"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/kerja" "$TMP/reg"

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

# --- 2. Bangun pkg + registry lewat rantai DZECK ---------------------
if rantai tools/pkg.dzeck "$TMP/run/pkg" >"$TMP/pkg.build.log" 2>&1; then
    catat "pkg: tools/pkg.dzeck terbangun rantai DZECK" 0
else
    catat "pkg: tools/pkg.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/pkg.build.log"
fi
PKG="$TMP/run/pkg"

if rantai examples/registry.dzeck "$TMP/run/registry" \
        >"$TMP/registry.build.log" 2>&1; then
    catat "registry: examples/registry.dzeck terbangun rantai DZECK" 0
else
    catat "registry: examples/registry.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/registry.build.log"
fi
REGISTRY="$TMP/run/registry"

# --- 3. Perintah lama pkg new/add/list tetap jalan -------------------
if (cd "$TMP/kerja" && "$PKG" new proyek-lama >new.log 2>&1 &&
    cd proyek-lama && "$PKG" add teks 0.2.0 >add.log 2>&1 &&
    "$PKG" list >list.log 2>&1) &&
   grep -qx 'teks = "0.2.0"' "$TMP/kerja/proyek-lama/list.log" &&
   grep -q 'nama = "proyek-lama"' "$TMP/kerja/proyek-lama/dzeck.toml"; then
    catat "pkg lama: new + add + list tetap jalan" 0
else
    catat "pkg lama: new + add + list tetap jalan" 1
    cat "$TMP/kerja/proyek-lama/list.log" 2>/dev/null
fi

# --- 4. Paket contoh hitung: lib + modul bantu + README ---------------
mkdir -p "$TMP/kerja/hitung/src"
cat >"$TMP/kerja/hitung/dzeck.toml" <<'EOF'
[paket]
nama = "hitung"
versi = "0.1.0"

[dependensi]
EOF
cat >"$TMP/kerja/hitung/src/bantu.dzeck" <<'EOF'
pub fn kali(a: i64, b: i64) -> i64 {
    return a * b;
}
EOF
cat >"$TMP/kerja/hitung/src/lib.dzeck" <<'EOF'
mod bantu;

pub fn kali(a: i64, b: i64) -> i64 {
    return bantu::kali(a, b);
}

pub fn kuadrat(a: i64) -> i64 {
    return bantu::kali(a, a);
}

pub fn sapa() -> String {
    return "halo \"dunia\" | é";
}
EOF
cat >"$TMP/kerja/hitung/README.md" <<'EOF'
# hitung
Paket contoh registry DZECK.
EOF

# --- 5. Jalankan registry di port bebas ------------------------------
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
if [ $ok -eq 0 ] && grep -q '"layanan":"registry DZECK"' "$TMP/root.json"; then
    catat "registry curl GET / -> 200 status ok (port $PORT)" 0
else
    catat "registry curl GET / -> 200 status ok (port $PORT)" 1
    cat "$TMP/reg/server.log" 2>/dev/null
fi

# --- 6. Publish paket hitung ------------------------------------------
if (cd "$TMP/kerja" && "$PKG" publish hitung "$URL" >publish.log 2>&1) &&
   grep -q 'registry menjawab 201' "$TMP/kerja/publish.log" &&
   grep -q 'OK: paket hitung 0.1.0 diterbitkan' "$TMP/kerja/publish.log"; then
    catat "publish: pkg publish hitung -> 201 diterbitkan" 0
else
    catat "publish: pkg publish hitung -> 201 diterbitkan" 1
    cat "$TMP/kerja/publish.log" 2>/dev/null
fi

# Publish ulang nama+versi sama harus ditolak 409 (tidak ditimpa).
if (cd "$TMP/kerja" && "$PKG" publish hitung "$URL" >publish2.log 2>&1); then
    catat "publish ulang versi sama -> ditolak 409" 1
    cat "$TMP/kerja/publish2.log"
elif grep -q 'registry menjawab 409' "$TMP/kerja/publish2.log"; then
    catat "publish ulang versi sama -> ditolak 409" 0
else
    catat "publish ulang versi sama -> ditolak 409" 1
    cat "$TMP/kerja/publish2.log"
fi

# Payload jahat (path keluar paket) ditolak registry 400.
kode="$(curl -s -o "$TMP/jahat.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -d '{"nama":"jahat","versi":"0.1.0","berkas":[{"path":"../evil.dzeck","isi":"x"},{"path":"dzeck.toml","isi":"x"},{"path":"src/lib.dzeck","isi":"x"}]}' \
    "$URL/publish")"
if [ "$kode" = "400" ] && grep -q 'path berkas tidak sah' "$TMP/jahat.json"; then
    catat "publish payload path ../ -> 400 ditolak registry" 0
else
    catat "publish payload path ../ -> 400 (dapat $kode)" 1
    cat "$TMP/jahat.json" 2>/dev/null
fi

# --- 7. Daftar + ambil payload lewat curl -----------------------------
if curl -sf "$URL/daftar" >"$TMP/daftar.json" 2>/dev/null &&
   grep -qFx '{"paket":[{"nama":"hitung","versi":"0.1.0"}]}' \
       "$TMP/daftar.json"; then
    catat "registry curl GET /daftar -> hitung 0.1.0 persis" 0
else
    catat "registry curl GET /daftar -> hitung 0.1.0 persis" 1
    cat "$TMP/daftar.json" 2>/dev/null
fi

if curl -sf "$URL/paket/hitung/0.1.0" >"$TMP/payload.json" 2>/dev/null &&
   grep -q '"path":"src/lib.dzeck"' "$TMP/payload.json" &&
   grep -q '"path":"src/bantu.dzeck"' "$TMP/payload.json" &&
   grep -q '"path":"dzeck.toml"' "$TMP/payload.json"; then
    catat "registry curl GET /paket/hitung/0.1.0 -> payload berkas" 0
else
    catat "registry curl GET /paket/hitung/0.1.0 -> payload berkas" 1
    cat "$TMP/payload.json" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/tidak-ada.json" -w '%{http_code}' \
    "$URL/paket/hitung/9.9.9")"
if [ "$kode" = "404" ] && grep -q '"error"' "$TMP/tidak-ada.json"; then
    catat "registry curl GET /paket/hitung/9.9.9 -> 404 JSON" 0
else
    catat "registry curl GET /paket/hitung/9.9.9 -> 404 (dapat $kode)" 1
fi

# --- 8. Proyek konsumen: pkg new + install dari registry -------------
(cd "$TMP/kerja" && "$PKG" new aplikasi >new-aplikasi.log 2>&1)
cat >"$TMP/kerja/aplikasi/src/main.dzeck" <<'EOF'
mod hitung;

fn main() {
    println(hitung::kali(6, 7));
    println(hitung::kuadrat(9));
    println(hitung::sapa());
}
EOF
if (cd "$TMP/kerja/aplikasi" &&
    "$PKG" install hitung 0.1.0 "$URL" >install.log 2>&1) &&
   grep -q 'OK: paket hitung 0.1.0 terpasang di vendor/hitung' \
       "$TMP/kerja/aplikasi/install.log" &&
   [ -f "$TMP/kerja/aplikasi/vendor/hitung/dzeck.toml" ] &&
   [ -f "$TMP/kerja/aplikasi/vendor/hitung/README.md" ] &&
   [ -f "$TMP/kerja/aplikasi/vendor/hitung/src/lib.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/vendor/hitung/src/bantu.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/src/hitung.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/src/bantu.dzeck" ] &&
   cmp -s "$TMP/kerja/hitung/src/lib.dzeck" \
       "$TMP/kerja/aplikasi/vendor/hitung/src/lib.dzeck" &&
   cmp -s "$TMP/kerja/hitung/src/lib.dzeck" \
       "$TMP/kerja/aplikasi/src/hitung.dzeck" &&
   grep -qx 'hitung = "0.1.0"' "$TMP/kerja/aplikasi/dzeck.toml"; then
    catat "install: vendor/hitung + src/hitung.dzeck + dependensi tercatat" 0
else
    catat "install: vendor/hitung + src/hitung.dzeck + dependensi tercatat" 1
    cat "$TMP/kerja/aplikasi/install.log" 2>/dev/null
    find "$TMP/kerja/aplikasi" -type f 2>/dev/null
fi

if (cd "$TMP/kerja/aplikasi" && "$PKG" list >list.log 2>&1) &&
   grep -qx 'hitung = "0.1.0"' "$TMP/kerja/aplikasi/list.log"; then
    catat "install: pkg list menampilkan hitung 0.1.0" 0
else
    catat "install: pkg list menampilkan hitung 0.1.0" 1
    cat "$TMP/kerja/aplikasi/list.log" 2>/dev/null
fi

# --- 9. Kompilasi + jalankan program pemakai paket, keluaran persis --
printf '42\n81\nhalo "dunia" | é\n' >"$TMP/diharapkan.txt"
if rantai "$TMP/kerja/aplikasi/src/main.dzeck" "$TMP/run/aplikasi" \
        >"$TMP/aplikasi.build.log" 2>&1 &&
   timeout 20 "$TMP/run/aplikasi" >"$TMP/aplikasi.out" 2>&1 &&
   cmp -s "$TMP/diharapkan.txt" "$TMP/aplikasi.out"; then
    catat "konsumen: mod hitung; keluaran persis 42/81/halo \"dunia\" | é" 0
else
    catat "konsumen: mod hitung; keluaran persis 42/81/halo \"dunia\" | é" 1
    cat "$TMP/aplikasi.out" 2>/dev/null
    tail -n 5 "$TMP/aplikasi.build.log" 2>/dev/null
fi

# --- 10. Install versi tidak ada harus gagal --------------------------
if (cd "$TMP/kerja/aplikasi" &&
    "$PKG" install hitung 9.9.9 "$URL" >install404.log 2>&1); then
    catat "install versi tidak ada -> gagal non-nol" 1
    cat "$TMP/kerja/aplikasi/install404.log"
elif grep -q 'registry menjawab 404' "$TMP/kerja/aplikasi/install404.log"; then
    catat "install versi tidak ada -> gagal non-nol (404)" 0
else
    catat "install versi tidak ada -> gagal non-nol (404)" 1
    cat "$TMP/kerja/aplikasi/install404.log"
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""

echo "RINGKASAN REGISTRY: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
