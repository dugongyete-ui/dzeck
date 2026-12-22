#!/bin/sh
# Tes preview website + laporan: dev server kerangka (Preview
# URL + hot reload browser /__dzeck_reload), SSE streaming
# (stdlib::sse), state global aman-thread (stdlib::global),
# dan teks indeks/subteks/ganti (stdlib::teks). Semua lewat
# rantai DZECK tanpa cc dari bibit bootstrap/.
# Port override: PREVIEW_PORT_SSE, PREVIEW_PORT_DEV,
# PREVIEW_PORT_PROD. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SSE=""
PID_DEV=""
PID_PROD=""
DIR_DEV="$TMP/mini"
trap 'for p in "$PID_SSE" "$PID_DEV" "$PID_PROD"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; if [ -f "$DIR_DEV/.kerangka-dev.pid" ]; then kill "$(cat "$DIR_DEV/.kerangka-dev.pid")" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT_SSE="${PREVIEW_PORT_SSE:-18101}"
PORT_DEV="${PREVIEW_PORT_DEV:-18102}"
PORT_PROD="${PREVIEW_PORT_PROD:-18103}"
export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"

# --- 1. Contoh preview: teks / format / global -----------------------
sh scripts/rantai-dzeck.sh examples/preview.dzeck \
    "$TMP/preview" >"$TMP/bangun.log" 2>&1
catat "examples/preview.dzeck terbangun rantai DZECK dari bibit" $?

"$TMP/preview" teks >"$TMP/teks.txt" 2>&1
if grep -qx '5' "$TMP/teks.txt" && grep -qx '12' "$TMP/teks.txt" \
   && grep -qx -- '-1' "$TMP/teks.txt" \
   && grep -qx 'dunia' "$TMP/teks.txt" \
   && grep -qx 'hai dunia, hai DZECK' "$TMP/teks.txt" \
   && grep -qx 'é' "$TMP/teks.txt"; then
    catat "teks: indeks/index_of/subteks/substring/ganti/replace" 0
else
    catat "teks: indeks/subteks/ganti" 1
    cat "$TMP/teks.txt"
fi

"$TMP/preview" format >"$TMP/format.txt" 2>&1
if grep -qx 'retry: 500' "$TMP/format.txt" \
   && grep -qx ': heartbeat' "$TMP/format.txt" \
   && grep -qx 'id: 7' "$TMP/format.txt" \
   && grep -qx 'data: baris satu' "$TMP/format.txt" \
   && grep -qx 'data: baris dua' "$TMP/format.txt"; then
    catat "sse format: retry/komentar/event multi-baris" 0
else
    catat "sse format" 1
    cat "$TMP/format.txt"
fi

"$TMP/preview" global >"$TMP/global.txt" 2>&1
if grep -qx '40000' "$TMP/global.txt" \
   && grep -qx '3' "$TMP/global.txt" \
   && grep -qx '2' "$TMP/global.txt"; then
    catat "global: 8 thread x 5000 tambah atomik = 40000 persis" 0
else
    catat "global: counter aman-thread" 1
    cat "$TMP/global.txt"
fi

# --- 2. Kasus tepi teks/global/sse -----------------------------------
cat >"$TMP/uji_tepi.dzeck" <<'EOF'
use stdlib::teks;
use stdlib::global;
use stdlib::sse;
fn main() {
    let s: String = "aaa";
    assert(teks::ganti(&s, "aa", "b") == "ba", "ganti tumpang tindih");
    assert(teks::ganti(&s, "", "x") == "aaa", "ganti pola kosong");
    assert(teks::indeks(&s, "") == 0, "indeks pola kosong");
    assert(teks::indeks_dari(&s, "", 99) == 3, "indeks kosong jepit");
    assert(teks::subteks(&s, 0 - 5, 99) == "aaa", "subteks jepit");
    assert(teks::subteks(&s, 2, 1) == "", "subteks terbalik");
    assert(teks::ganti_pertama(&s, "a", "x") == "xaa", "ganti pertama");
    let g: i64 = global::buat();
    assert(g != 0, "global buat");
    assert(global::ambil_opt(g, "x").is_none(), "ambil_opt kosong");
    assert(global::atur(g, "x", 0), "atur nol");
    assert(global::ada(g, "x"), "ada nol tersimpan");
    assert(global::ambil_opt(g, "x").unwrap_or(9) == 0, "ambil_opt nol");
    assert(global::tambah(g, "x", 0 - 3) == 0 - 3, "tambah negatif");
    assert(global::hapus(g, "x"), "hapus ada");
    assert(!global::hapus(g, "x"), "hapus lagi false");
    global::atur(g, "a", 1);
    global::kosongkan(g);
    assert(global::jumlah_kunci(g) == 0, "kosongkan");
    global::bebas(g);
    assert(global::ambil(0, "x") == 0, "handle 0 aman");
    let ev: String = sse::format_event("jahat\ninjeksi", "isi", 1);
    assert(ev == "id: 1\nevent: jahatinjeksi\ndata: isi\n\n",
        "nama event dibersihkan");
    println("TEPI-OK");
}
EOF
if sh scripts/rantai-dzeck.sh "$TMP/uji_tepi.dzeck" \
        "$TMP/uji_tepi" >"$TMP/tepi.log" 2>&1 \
   && "$TMP/uji_tepi" | grep -qx 'TEPI-OK'; then
    catat "kasus tepi teks/global/sse (assert)" 0
else
    catat "kasus tepi teks/global/sse" 1
    cat "$TMP/tepi.log"
fi

# --- 3. SSE streaming: curl menerima event berurutan ------------------
"$TMP/preview" sse "$PORT_SSE" >"$TMP/sse.log" 2>&1 &
PID_SSE=$!
sleep 1
MULAI="$(date +%s%N)"
curl -sN -m 10 -D "$TMP/sse.header" \
    "http://127.0.0.1:$PORT_SSE/events" >"$TMP/sse.txt" 2>/dev/null
KODE_CURL=$?
SELESAI="$(date +%s%N)"
ELAPSED_MS=$(( (SELESAI - MULAI) / 1000000 ))
URUT=0
SEBELUM=0
for n in 1 2 3 4 5; do
    BARIS="$(grep -n "^id: $n\$" "$TMP/sse.txt" | cut -d: -f1)"
    if [ -z "$BARIS" ] || [ "$BARIS" -le "$SEBELUM" ]; then
        URUT=1
    else
        SEBELUM="$BARIS"
    fi
done
if [ "$KODE_CURL" -eq 0 ] && [ "$URUT" -eq 0 ] \
   && grep -qi '^Content-Type: text/event-stream' "$TMP/sse.header" \
   && grep -qx 'data: {"ke":5,"pesan":"event 5"}' "$TMP/sse.txt" \
   && [ "$ELAPSED_MS" -ge 600 ]; then
    catat "sse curl: 5 event berurutan id 1..5, streaming ${ELAPSED_MS}ms (jeda nyata)" 0
else
    catat "sse curl berurutan (curl=$KODE_CURL ${ELAPSED_MS}ms)" 1
    cat "$TMP/sse.txt" "$TMP/sse.log" 2>/dev/null
fi
# Koneksi kedua dilayani juga (thread per koneksi).
if curl -sN -m 10 "http://127.0.0.1:$PORT_SSE/events" 2>/dev/null \
        | grep -qx 'id: 5'; then
    catat "sse: koneksi kedua menerima aliran yang sama" 0
else
    catat "sse: koneksi kedua" 1
fi
kill "$PID_SSE" 2>/dev/null || true
PID_SSE=""

# --- 4. Dev preview: Preview URL + injeksi + endpoint reload ----------
sh scripts/rantai-dzeck.sh tools/kerangka.dzeck \
    "$TMP/kerangka" >"$TMP/alat.log" 2>&1
catat "alat tools/kerangka.dzeck terbangun dari bibit" $?
KERANGKA="$TMP/kerangka"

mkdir -p "$DIR_DEV/app"
cat >"$DIR_DEV/app/index.dzeck" <<'EOF'
use stdlib::kerangka;
pub fn tangani(ctx: kerangka::Konteks) -> String {
    return kerangka::html(200, "<html><body><h1>Halo Preview</h1></body></html>");
}
EOF
cat >"$DIR_DEV/main.dzeck" <<'EOF'
mod rute;
fn handler(request: String) -> String {
    return rute::tangani_request(request);
}
fn main() {
    let a: Vec<String> = args();
    let mut port: i64 = 18102;
    if a.len() > 1 {
        port = parse_i64(a[1].clone()).unwrap_or(18102);
    }
    http_serve(port, handler);
}
EOF

"$KERANGKA" dev "$DIR_DEV" "$PORT_DEV" >"$TMP/dev.log" 2>&1 &
PID_DEV=$!
ok=1
i=0
while [ $i -lt 60 ]; do
    if curl -sf "http://127.0.0.1:$PORT_DEV/" \
            >"$TMP/awal.html" 2>/dev/null; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
# Server bisa menjawab curl sebelum alat mencetak Preview
# (jeda cek hidup 300ms); tunggu barisnya sebentar.
i=0
while [ $i -lt 20 ] \
        && ! grep -qx "Preview: http://localhost:$PORT_DEV" \
            "$TMP/dev.log"; do
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] \
   && grep -qx "Preview: http://localhost:$PORT_DEV" "$TMP/dev.log" \
   && grep -q 'Halo Preview' "$TMP/awal.html" \
   && grep -q '__dzeck_reload.js' "$TMP/awal.html"; then
    catat "dev: Preview URL tercetak + skrip hot-reload tersisip" 0
else
    catat "dev: Preview URL + injeksi" 1
    cat "$TMP/dev.log" "$TMP/awal.html" 2>/dev/null
fi

if curl -si -m 5 "http://127.0.0.1:$PORT_DEV/__dzeck_reload" \
        >"$TMP/reload0.txt" 2>/dev/null \
   && grep -qi '^Content-Type: text/event-stream' "$TMP/reload0.txt" \
   && grep -qx 'retry: 500' "$TMP/reload0.txt" \
   && grep -qx 'data: {"versi":"0","galat":""}' "$TMP/reload0.txt"; then
    catat "dev: /__dzeck_reload SSE versi 0 + retry" 0
else
    catat "dev: /__dzeck_reload versi 0" 1
    cat "$TMP/reload0.txt" 2>/dev/null
fi

# Ubah halaman: hot reload + versi naik + Preview tercetak lagi.
sed -i 's/Halo Preview/Halo Preview Baru/' "$DIR_DEV/app/index.dzeck"
ok=1
i=0
while [ $i -lt 90 ]; do
    if curl -sf "http://127.0.0.1:$PORT_DEV/" 2>/dev/null \
            | grep -q 'Halo Preview Baru'; then
        ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
# Tunggu baris Preview kedua + versi SSE 1 (server baru bisa
# menjawab sebelum alat selesai mencetak, jeda cek 300ms).
JUMLAH_PREVIEW=0
VERSI_OK=1
i=0
while [ $i -lt 30 ]; do
    JUMLAH_PREVIEW="$(grep -c "^Preview: http://localhost:$PORT_DEV\$" \
        "$TMP/dev.log")"
    if curl -s -m 5 "http://127.0.0.1:$PORT_DEV/__dzeck_reload" \
            2>/dev/null | grep -qx 'data: {"versi":"1","galat":""}'; then
        VERSI_OK=0
    fi
    if [ "$JUMLAH_PREVIEW" -ge 2 ] && [ "$VERSI_OK" -eq 0 ]; then
        break
    fi
    i=$((i + 1))
    sleep 0.5
done
if [ $ok -eq 0 ] && [ "$JUMLAH_PREVIEW" -ge 2 ] \
   && [ "$VERSI_OK" -eq 0 ]; then
    catat "dev: hot reload teks baru + versi SSE naik ke 1 + Preview lagi" 0
else
    catat "dev: hot reload + versi naik" 1
    tail -n 15 "$TMP/dev.log" 2>/dev/null
fi

kill "$PID_DEV" 2>/dev/null || true
PID_DEV=""
sleep 1

# --- 5. Produksi: tanpa injeksi, endpoint reload 404 ------------------
if "$KERANGKA" bangun "$DIR_DEV" "$TMP/mini-prod" \
        >"$TMP/prod-bangun.log" 2>&1; then
    "$TMP/mini-prod" "$PORT_PROD" >"$TMP/prod.log" 2>&1 &
    PID_PROD=$!
    sleep 1
    curl -s -m 5 "http://127.0.0.1:$PORT_PROD/" >"$TMP/prod.html"
    KODE="$(curl -s -o /dev/null -w '%{http_code}' -m 5 \
        "http://127.0.0.1:$PORT_PROD/__dzeck_reload")"
    if grep -q 'Halo Preview Baru' "$TMP/prod.html" \
       && ! grep -q '__dzeck_reload' "$TMP/prod.html" \
       && [ "$KODE" = "404" ]; then
        catat "produksi: tanpa sisipan dev, /__dzeck_reload 404" 0
    else
        catat "produksi bersih (reload=$KODE)" 1
        cat "$TMP/prod.html"
    fi
    kill "$PID_PROD" 2>/dev/null || true
    PID_PROD=""
else
    catat "produksi: bangun mini" 1
    cat "$TMP/prod-bangun.log"
fi

echo "RINGKASAN PREVIEW: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
