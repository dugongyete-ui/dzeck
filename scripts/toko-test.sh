#!/bin/sh
# Tes contoh proyek nyata examples/toko/: website toko
# lengkap (produk SQLite, keranjang session persisten,
# checkout form -> pesanan + stok berkurang) dibangun lewat
# rantai DZECK tanpa cc dari bibit bootstrap/, dijalankan,
# lalu diuji dengan curl + cookie jar seperti browser.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
trap 'if [ -n "$PID" ]; then kill "$PID" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT="${TOKO_PORT:-18231}"
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/cookies.txt"
JAR2="$TMP/cookies2.txt"

# --- Bangun toko lewat rantai DZECK tanpa cc -------------------
if DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
        ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
        LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
        DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh examples/toko/main.dzeck \
        "$TMP/toko" >"$TMP/build.log" 2>&1; then
    catat "toko: examples/toko/main.dzeck terbangun rantai DZECK" 0
else
    catat "toko: examples/toko/main.dzeck terbangun rantai DZECK" 1
    tail -n 10 "$TMP/build.log"
    echo "RINGKASAN TOKO: $LULUS/$TOTAL lulus"
    exit 1
fi

DZECK_TOKO_DB="$TMP/toko.db" "$TMP/toko" "$PORT" \
    >"$TMP/server.log" 2>&1 &
PID=$!
i=0
siap=1
while [ $i -lt 60 ]; do
    if curl -sf "$DASAR/" >"$TMP/beranda.html" 2>/dev/null; then
        siap=0
        break
    fi
    i=$((i + 1))
    sleep 0.25
done
catat "toko: server menjawab di $DASAR" $siap
if [ $siap -ne 0 ]; then
    cat "$TMP/server.log"
    echo "RINGKASAN TOKO: $LULUS/$TOTAL lulus"
    exit 1
fi

# --- Produk -----------------------------------------------------
grep -q "Kopi Tubruk" "$TMP/beranda.html" \
    && grep -q "Rp15.000" "$TMP/beranda.html" \
    && grep -q "Teh Manis" "$TMP/beranda.html" \
    && grep -q 'action="/keranjang/tambah"' "$TMP/beranda.html"
catat "produk: beranda SSR daftar produk + harga + form tambah" $?

kode=$(curl -s -o "$TMP/detail.html" -w "%{http_code}" \
    "$DASAR/produk/1")
[ "$kode" = "200" ] && grep -q "Kopi Tubruk" "$TMP/detail.html" \
    && grep -q "Stok: 10" "$TMP/detail.html"
catat "produk: detail /produk/1 200 + stok awal" $?

kode=$(curl -s -o /dev/null -w "%{http_code}" "$DASAR/produk/999")
[ "$kode" = "404" ]
catat "produk: /produk/999 -> 404" $?

curl -sf "$DASAR/api/produk" >"$TMP/api.json" \
    && grep -q '"nama":"Kopi Tubruk"' "$TMP/api.json" \
    && grep -q '"harga":15000' "$TMP/api.json"
catat "produk: /api/produk JSON dari SQLite" $?

# --- Keranjang session ------------------------------------------
curl -sf -c "$JAR" -b "$JAR" "$DASAR/keranjang" \
    >"$TMP/keranjang0.html" \
    && grep -q "Keranjang kosong" "$TMP/keranjang0.html"
catat "keranjang: pengunjung baru kosong" $?

kode=$(curl -s -c "$JAR" -b "$JAR" -D "$TMP/tambah.hdr" \
    -o /dev/null -w "%{http_code}" \
    -d "id=1&jumlah=2" "$DASAR/keranjang/tambah")
[ "$kode" = "302" ] \
    && grep -qi "^Location: /keranjang" "$TMP/tambah.hdr" \
    && grep -qi "^Set-Cookie: sesi=.*HttpOnly" "$TMP/tambah.hdr"
catat "keranjang: tambah pertama 302 + Set-Cookie sesi HttpOnly" $?

kode=$(curl -s -c "$JAR" -b "$JAR" -o /dev/null \
    -w "%{http_code}" -d "id=2&jumlah=1" \
    "$DASAR/keranjang/tambah")
[ "$kode" = "302" ]
catat "keranjang: tambah produk kedua dengan session sama" $?

curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/keranjang.html" \
    && grep -q "Kopi Tubruk" "$TMP/keranjang.html" \
    && grep -q "Teh Manis" "$TMP/keranjang.html" \
    && grep -q "Total: Rp38.000" "$TMP/keranjang.html"
catat "keranjang: isi 2xKopi + 1xTeh, total Rp38.000" $?

curl -sf -b "$JAR" "$DASAR/api/keranjang" >"$TMP/api-keranjang.json" \
    && grep -q '"total":38000' "$TMP/api-keranjang.json"
catat "keranjang: /api/keranjang total 38000" $?

curl -sf -c "$JAR2" -b "$JAR2" "$DASAR/keranjang" \
    >"$TMP/keranjang-lain.html" \
    && grep -q "Keranjang kosong" "$TMP/keranjang-lain.html"
catat "keranjang: session pengunjung lain terisolasi (kosong)" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=999&jumlah=1" "$DASAR/keranjang/tambah")
[ "$kode" = "400" ]
catat "keranjang: produk tidak ada -> 400" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=1&jumlah=0" "$DASAR/keranjang/tambah")
[ "$kode" = "400" ]
catat "keranjang: jumlah 0 -> 400" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=3&jumlah=99" "$DASAR/keranjang/tambah")
[ "$kode" = "400" ]
catat "keranjang: jumlah melebihi stok -> 400" $?

# --- Checkout ----------------------------------------------------
curl -sf -b "$JAR" "$DASAR/checkout" >"$TMP/checkout.html" \
    && grep -q 'name="nama"' "$TMP/checkout.html" \
    && grep -q 'name="alamat"' "$TMP/checkout.html" \
    && grep -q 'name="telepon"' "$TMP/checkout.html" \
    && grep -q "Total: Rp38.000" "$TMP/checkout.html"
catat "checkout: form nama/alamat/telepon + ringkasan total" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    --data-urlencode "nama=Budi" \
    --data-urlencode "telepon=081234567890" \
    "$DASAR/checkout")
[ "$kode" = "400" ]
catat "checkout: alamat kosong -> 400" $?

curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/masih.html" \
    && grep -q "Total: Rp38.000" "$TMP/masih.html"
catat "checkout: gagal validasi, keranjang utuh" $?

kode=$(curl -s -b "$JAR" -o "$TMP/sukses.html" \
    -w "%{http_code}" \
    --data-urlencode "nama=Budi <b>Uji</b>" \
    --data-urlencode "alamat=Jl. Merdeka 1, Jakarta" \
    --data-urlencode "telepon=081234567890" \
    "$DASAR/checkout")
[ "$kode" = "200" ] \
    && grep -q "Pesanan berhasil" "$TMP/sukses.html" \
    && grep -q "Pesanan #1" "$TMP/sukses.html" \
    && grep -q "Total: Rp38.000" "$TMP/sukses.html" \
    && grep -q "Budi &lt;b&gt;Uji&lt;/b&gt;" "$TMP/sukses.html" \
    && ! grep -q "Budi <b>Uji</b>" "$TMP/sukses.html"
catat "checkout: pesanan #1 tercatat, nama ter-escape HTML" $?

curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/sesudah.html" \
    && grep -q "Keranjang kosong" "$TMP/sesudah.html"
catat "checkout: keranjang dikosongkan sesudah pesanan" $?

curl -sf "$DASAR/produk/1" >"$TMP/detail2.html" \
    && grep -q "Stok: 8" "$TMP/detail2.html"
catat "checkout: stok Kopi berkurang 10 -> 8" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    --data-urlencode "nama=Budi" \
    --data-urlencode "alamat=Jl. Merdeka 1" \
    --data-urlencode "telepon=081234567890" \
    "$DASAR/checkout")
[ "$kode" = "400" ]
catat "checkout: keranjang kosong -> 400" $?

echo "RINGKASAN TOKO: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, curl + cookie jar)"
[ "$LULUS" -eq "$TOTAL" ]
