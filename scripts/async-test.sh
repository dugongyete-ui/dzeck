#!/bin/sh
# Tes async Fase C DZECK: saluran antar-thread
# (stdlib/saluran.dzeck, pthread mutex/cond per saluran lewat
# FFI), kolam thread (stdlib/kolam.dzeck di atas saluran),
# contoh examples/saluran.dzeck + examples/kolam.dzeck, dan
# async fn/await yang jalan bersama saluran.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/ (bisa ditimpa lewat env DZECKC_DZECK/ASM_DZECK/
# LINK_DZECK seperti scripts/rantai-dzeck.sh). Tiap program
# dijalankan berulang dengan timeout dan keluarannya wajib
# persis sama setiap kali: deadlock atau hasil balapan yang
# salah akan membuat tes ini gagal, bukan menggantung.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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

rantai() {
    DZECKC_DZECK="${DZECKC_DZECK:-$AKAR/bootstrap/dzeckc-dzeck}" \
    ASM_DZECK="${ASM_DZECK:-$AKAR/bootstrap/asm-dzeck}" \
    LINK_DZECK="${LINK_DZECK:-$AKAR/bootstrap/link-dzeck}" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# Jalankan $1 sebanyak $2 kali (timeout 15 dtk per jalan);
# keluaran tiap jalan wajib persis berkas harapan $3.
jalan_berulang() {
    _prog="$1"
    _kali="$2"
    _harap="$3"
    _i=1
    while [ "$_i" -le "$_kali" ]; do
        if ! timeout 15 "$_prog" >"$TMP/jalan.out" 2>&1; then
            echo "jalan ke-$_i gagal/timeout (deadlock?):"
            cat "$TMP/jalan.out"
            return 1
        fi
        if ! cmp -s "$_harap" "$TMP/jalan.out"; then
            echo "jalan ke-$_i keluaran tidak persis, diharapkan:"
            cat "$_harap"
            echo "didapat:"
            cat "$TMP/jalan.out"
            return 1
        fi
        _i=$((_i + 1))
    done
    return 0
}

# --- 1. Contoh saluran: 4 produsen, 1 konsumen, total pasti --
cat >"$TMP/harap-saluran.txt" <<'EOF'
diterima: 1000
total: 500500
terkirim: 1000
setelah tutup: kosong, kirim ditolak
EOF
if rantai examples/saluran.dzeck "$TMP/saluran" \
        >"$TMP/saluran.build.log" 2>&1 &&
   jalan_berulang "$TMP/saluran" 5 "$TMP/harap-saluran.txt"; then
    catat "saluran: contoh 4 produsen -> total 500500, 5x persis" 0
else
    catat "saluran: contoh 4 produsen -> total 500500, 5x persis" 1
    tail -n 5 "$TMP/saluran.build.log" 2>/dev/null
fi

# --- 2. Contoh kolam: 4 pekerja kuadrat 1..100 ---------------
cat >"$TMP/harap-kolam.txt" <<'EOF'
pekerja: 4
hasil: 100
total kuadrat: 338350
EOF
if rantai examples/kolam.dzeck "$TMP/kolam" \
        >"$TMP/kolam.build.log" 2>&1 &&
   jalan_berulang "$TMP/kolam" 5 "$TMP/harap-kolam.txt"; then
    catat "kolam: contoh 4 pekerja kuadrat -> 338350, 5x persis" 0
else
    catat "kolam: contoh 4 pekerja kuadrat -> 338350, 5x persis" 1
    tail -n 5 "$TMP/kolam.build.log" 2>/dev/null
fi

# --- 3. Tepi saluran + kolam ----------------------------------
# FIFO dan coba_kirim/coba_terima, saluran tidak terbatas
# tumbuh sampai 10000 nilai, tutup() membangunkan pengirim
# dan penerima yang terblokir, handle 0 aman, kolam 8 pekerja
# antrean 4 mengerjakan 10000 tugas closure, kirim sesudah
# tutup ditolak, penjepitan jumlah pekerja, bebas tanpa
# tutup eksplisit.
cat >"$TMP/uji-tepi.dzeck" <<'EOF'
use stdlib::saluran;
use stdlib::kolam;

fn pengirim_terblokir(arg: i64) -> i64 {
    let s: i64 = saluran::paket_saluran(arg);
    saluran::paket_bebas(arg);
    if saluran::kirim(s, 99) { return 1; }
    return 0;
}
fn penerima_terblokir(arg: i64) -> i64 {
    let s: i64 = saluran::paket_saluran(arg);
    saluran::paket_bebas(arg);
    return saluran::terima(s).unwrap_or(0 - 1);
}
fn main() {
    let a: i64 = saluran::buat(2);
    println(saluran::coba_terima(a).is_none());
    println(saluran::coba_kirim(a, 10));
    println(saluran::coba_kirim(a, 20));
    println(saluran::coba_kirim(a, 30));
    println(saluran::panjang(a));
    println(saluran::terima(a).unwrap_or(0 - 1));
    println(saluran::terima(a).unwrap_or(0 - 1));
    saluran::tutup(a);
    println(saluran::tertutup(a));
    saluran::bebas(a);

    let b: i64 = saluran::buat(0);
    let mut i: i64 = 1;
    let mut ok: bool = true;
    while i <= 10000 {
        if !saluran::kirim(b, i) { ok = false; }
        i = i + 1;
    }
    println(ok);
    println(saluran::panjang(b));
    println(saluran::kapasitas(b) >= 10000);
    saluran::tutup(b);
    let mut total: i64 = 0;
    let mut jalan: bool = true;
    while jalan {
        let v: Option<i64> = saluran::terima(b);
        if v.is_none() { jalan = false; }
        else { total = total + v.unwrap_or(0); }
    }
    println(total);
    saluran::bebas(b);

    let c: i64 = saluran::buat(1);
    saluran::kirim(c, 1);
    let t1: i64 = thread_spawn(pengirim_terblokir,
        saluran::paket_buat(c, 0));
    sleep_ms(100);
    saluran::tutup(c);
    println(thread_join(t1));
    println(saluran::terima(c).unwrap_or(0 - 1));
    println(saluran::terima(c).is_none());
    saluran::bebas(c);

    let d: i64 = saluran::buat(4);
    let t2: i64 = thread_spawn(penerima_terblokir,
        saluran::paket_buat(d, 0));
    sleep_ms(100);
    saluran::tutup(d);
    println(thread_join(t2));
    saluran::bebas(d);

    println(saluran::kirim(0, 1));
    println(saluran::terima(0).is_none());
    saluran::tutup(0);
    saluran::bebas(0);
    println("handle 0 aman");

    let basis: i64 = 1000;
    let tambah_basis: fn(i64) -> i64 =
        |x: i64| -> i64 { return x + basis; };
    let k: i64 = kolam::buat(8, 4, tambah_basis);
    let mut j: i64 = 1;
    while j <= 10000 {
        kolam::kirim_tugas(k, j);
        j = j + 1;
    }
    kolam::tutup(k);
    println(kolam::kirim_tugas(k, 1));
    let mut jumlah: i64 = 0;
    let mut n: i64 = 0;
    let mut jalan2: bool = true;
    while jalan2 {
        let h: Option<i64> = kolam::ambil_hasil(k);
        if h.is_none() { jalan2 = false; }
        else { jumlah = jumlah + h.unwrap_or(0); n = n + 1; }
    }
    println(n);
    println(jumlah);
    kolam::bebas(k);

    let k2: i64 = kolam::buat(0, 0, tambah_basis);
    println(kolam::jumlah_pekerja(k2));
    kolam::kirim_tugas(k2, 5);
    kolam::bebas(k2);
    println("selesai");
}
EOF
cat >"$TMP/harap-tepi.txt" <<'EOF'
true
true
true
false
2
10
20
true
true
10000
true
50005000
0
1
true
-1
false
true
handle 0 aman
false
10000
60005000
1
selesai
EOF
if rantai "$TMP/uji-tepi.dzeck" "$TMP/uji-tepi" \
        >"$TMP/tepi.build.log" 2>&1 &&
   jalan_berulang "$TMP/uji-tepi" 3 "$TMP/harap-tepi.txt"; then
    catat "tepi: FIFO/coba_*/tumbuh 10000/tutup bangunkan terblokir/kolam 8x10000, 3x persis" 0
else
    catat "tepi: FIFO/coba_*/tumbuh 10000/tutup bangunkan terblokir/kolam 8x10000, 3x persis" 1
    tail -n 5 "$TMP/tepi.build.log" 2>/dev/null
fi

# --- 4. async fn/await bersama saluran ------------------------
cat >"$TMP/uji-async.dzeck" <<'EOF'
use stdlib::saluran;

async fn hitung(n: i64) -> i64 {
    let mut total: i64 = 0;
    for i in 0..n { total += i; }
    return total;
}
fn pengirim(arg: i64) -> i64 {
    let s: i64 = saluran::paket_saluran(arg);
    saluran::paket_bebas(arg);
    saluran::kirim(s, await hitung(100));
    return 1;
}
fn main() {
    let s: i64 = saluran::buat(1);
    let t: i64 = thread_spawn(pengirim, saluran::paket_buat(s, 0));
    println(saluran::terima(s).unwrap_or(0 - 1));
    println(thread_join(t));
    println(await hitung(200));
    saluran::tutup(s);
    saluran::bebas(s);
}
EOF
cat >"$TMP/harap-async.txt" <<'EOF'
4950
1
19900
EOF
if rantai "$TMP/uji-async.dzeck" "$TMP/uji-async" \
        >"$TMP/async.build.log" 2>&1 &&
   jalan_berulang "$TMP/uji-async" 3 "$TMP/harap-async.txt"; then
    catat "async: await di thread pengirim + saluran + await utama, 3x persis" 0
else
    catat "async: await di thread pengirim + saluran + await utama, 3x persis" 1
    tail -n 5 "$TMP/async.build.log" 2>/dev/null
fi

echo "RINGKASAN ASYNC: $LULUS/$TOTAL lulus (rantai DZECK tanpa cc, bibit bootstrap/)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
