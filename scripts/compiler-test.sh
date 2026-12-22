#!/bin/sh
# Tes P0.3 DZECK (bug compiler pengganjal produksi):
# 1. use-after-move lewat konkatenasi `+` di dalam argumen
#    panggilan fungsi di dalam blok `if` (tanpa else) ditolak
#    E0501; varian `let` polos juga; clone/reinit/return di
#    cabang tetap sah (tidak false-reject).
# 2. `dzeck dev`/`dzeck bangun`/`dzeckc-dzeck` dipanggil
#    dengan nama polos lewat PATH (argv[0] tanpa '/'):
#    dir_exe diselesaikan lewat /proc/self/exe lalu PATH,
#    stdlib ketemu tanpa DZECK_STDLIB.
# 3. Diagnostik E0xxx: berkas:baris:kolom + cuplikan 1-3
#    baris + tanda ^ + saran perbaikan Indonesia.
#
# Compiler generasi-1 dibangun dari bibit bootstrap tanpa
# cache, lalu dipakai untuk semua kasus. Keluar non-nol
# bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_DEV=""
trap 'if [ -n "$PID_DEV" ]; then kill "$PID_DEV" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
unset DZECK_CACHE_DIR DZECK_STDLIB DZECKC_DZECK ASM_DZECK LINK_DZECK
export DZECK_TANPA_CACHE=1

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
mengandung() {
    grep -qF -- "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/neg"
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"
DZECKC="$GEN1/dzeckc-dzeck"

bangun() {
    _sumber="$1"
    _nama="$2"
    "$DZECKC" "$_sumber" "$TMP/run/$_nama.s" \
        >"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    "$GEN1/asm-dzeck" "$TMP/run/$_nama.s" "$TMP/run/$_nama.o" \
        >>"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    "$GEN1/link-dzeck" "$TMP/run/$_nama.o" "$TMP/run/$_nama" \
        >>"$TMP/run/$_nama.compile.log" 2>&1 || return 1
    return 0
}

# negatif <nama> <kode-E> ; sumber dari stdin.
# Ditolak dengan kode itu, exit != 0, tanpa assembly.
negatif() {
    berkas="$TMP/neg/$1.dzeck"
    cat >"$berkas"
    rm -f "$berkas.s"
    "$DZECKC" "$berkas" "$berkas.s" >"$TMP/neg/$1.log" 2>&1
    rc=$?
    if [ $rc -ne 0 ] && grep -q "error\[$2\]" "$TMP/neg/$1.log" \
        && [ ! -f "$berkas.s" ]; then
        catat "negatif $1: ditolak $2 exit $rc tanpa assembly" 0
    else
        catat "negatif $1: ditolak $2 (exit $rc)" 1
        cat "$TMP/neg/$1.log"
    fi
}

# --- 1. Use-after-move konkatenasi dalam argumen di blok if ---------
# Bug P0.3.1: move di cabang if-tanpa-else, pakai sesudah if.
# Pemakaian sesudah move ada di baris 8, kolom 13 (println(a)).
negatif concat-arg-if E0501 <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let a: String = "halo";
    let b: bool = true;
    if b {
        terima(a + "!");
    }
    println(a);
}
EOF
mengandung "$TMP/neg/concat-arg-if.log" "concat-arg-if.dzeck:8:13" \
    && mengandung "$TMP/neg/concat-arg-if.log" "println(a);" \
    && mengandung "$TMP/neg/concat-arg-if.log" "^" \
    && mengandung "$TMP/neg/concat-arg-if.log" "saran:"
catat "diagnostik E0501: berkas:8:13 + cuplikan + ^ + saran" $?

# Varian let polos (sudah benar ditolak sebelum P0.3, jaga regresi).
negatif concat-let E0501 <<'EOF'
fn main() {
    let a: String = "halo";
    let b: String = a + "!";
    println(b);
    println(a);
}
EOF

# Move langsung (tanpa konkatenasi) di if-tanpa-else juga ditolak.
negatif arg-langsung-if E0501 <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let a: String = "halo";
    if true {
        terima(a);
    }
    println(a);
}
EOF

# Positif: clone di dalam if, asli dipakai sesudahnya.
cat >"$TMP/run/clone-if.dzeck" <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let a: String = "halo";
    if true {
        terima(a.clone() + "!");
    }
    println(a);
}
EOF
if bangun "$TMP/run/clone-if.dzeck" clone-if \
    && "$TMP/run/clone-if" >"$TMP/run/clone-if.out" 2>&1 \
    && grep -qx "halo!" "$TMP/run/clone-if.out" \
    && grep -qx "halo" "$TMP/run/clone-if.out"; then
    catat "positif clone dalam if: jalan, halo! lalu halo" 0
else
    catat "positif clone dalam if" 1
    cat "$TMP/run/clone-if.compile.log" "$TMP/run/clone-if.out" 2>/dev/null
fi

# Positif: move di if lalu return; sesudah if hanya jalur
# tidak-move yang sampai, jadi pemakaian sah.
cat >"$TMP/run/move-return.dzeck" <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let a: String = "halo";
    let b: bool = false;
    if b {
        terima(a + "!");
        return;
    }
    println(a);
}
EOF
if bangun "$TMP/run/move-return.dzeck" move-return \
    && "$TMP/run/move-return" >"$TMP/run/move-return.out" 2>&1 \
    && grep -qx "halo" "$TMP/run/move-return.out"; then
    catat "positif move+return dalam if: tidak false-reject" 0
else
    catat "positif move+return dalam if" 1
    cat "$TMP/run/move-return.compile.log" 2>/dev/null
fi

# Positif: move lalu isi ulang (let mut) di cabang yang sama.
cat >"$TMP/run/move-reinit.dzeck" <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let mut a: String = "halo";
    if true {
        terima(a + "!");
        a = "baru";
    }
    println(a);
}
EOF
if bangun "$TMP/run/move-reinit.dzeck" move-reinit \
    && "$TMP/run/move-reinit" >"$TMP/run/move-reinit.out" 2>&1 \
    && grep -qx "halo!" "$TMP/run/move-reinit.out" \
    && grep -qx "baru" "$TMP/run/move-reinit.out"; then
    catat "positif move+reinit dalam if: jalan, halo! lalu baru" 0
else
    catat "positif move+reinit dalam if" 1
    cat "$TMP/run/move-reinit.compile.log" 2>/dev/null
fi

# Positif: move di if lalu exit(1) (pola galat CLI); sesudah
# if hanya jalur tidak-move yang sampai.
cat >"$TMP/run/move-exit.dzeck" <<'EOF'
fn main() {
    let a: String = "halo";
    let b: bool = false;
    if b {
        println("galat: " + a);
        exit(1);
    }
    println(a);
}
EOF
if bangun "$TMP/run/move-exit.dzeck" move-exit \
    && "$TMP/run/move-exit" >"$TMP/run/move-exit.out" 2>&1 \
    && grep -qx "halo" "$TMP/run/move-exit.out"; then
    catat "positif move+exit dalam if: tidak false-reject" 0
else
    catat "positif move+exit dalam if" 1
    cat "$TMP/run/move-exit.compile.log" 2>/dev/null
fi

# Positif: move di if lalu break; pemakaian sesudah if di
# dalam loop hanya dari jalur tidak-move.
cat >"$TMP/run/move-break.dzeck" <<'EOF'
fn terima(s: String) { println(s); }
fn main() {
    let a: String = "halo";
    let b: bool = false;
    while true {
        if b {
            terima(a + "!");
            break;
        }
        println(a);
        break;
    }
}
EOF
if bangun "$TMP/run/move-break.dzeck" move-break \
    && "$TMP/run/move-break" >"$TMP/run/move-break.out" 2>&1 \
    && grep -qx "halo" "$TMP/run/move-break.out"; then
    catat "positif move+break dalam if: tidak false-reject" 0
else
    catat "positif move+break dalam if" 1
    cat "$TMP/run/move-break.compile.log" 2>/dev/null
fi

# --- 2. Diagnostik baris:kolom + cuplikan + ^ + saran ---------------
# E0206 penugasan immutable: target x di baris 4 kolom 5.
negatif let-immutable E0206 <<'EOF'
fn main() {
    let x: i64 = 1;
    println(x);
    x = 2;
}
EOF
mengandung "$TMP/neg/let-immutable.log" "let-immutable.dzeck:4:5" \
    && mengandung "$TMP/neg/let-immutable.log" "x = 2;" \
    && mengandung "$TMP/neg/let-immutable.log" "^" \
    && mengandung "$TMP/neg/let-immutable.log" "saran:" \
    && mengandung "$TMP/neg/let-immutable.log" "let mut"
catat "diagnostik E0206: berkas:4:5 + cuplikan + ^ + saran let mut" $?

# E0201 nama tak terdefinisi: baris 2, 'tidak_ada' kolom 13.
negatif nama-hilang E0201 <<'EOF'
fn main() {
    println(tidak_ada);
}
EOF
mengandung "$TMP/neg/nama-hilang.log" "nama-hilang.dzeck:2:13" \
    && mengandung "$TMP/neg/nama-hilang.log" "println(tidak_ada);" \
    && mengandung "$TMP/neg/nama-hilang.log" "saran:"
catat "diagnostik E0201: berkas:2:13 + cuplikan + saran" $?

# Galat parser (titik koma hilang) juga ber-lokasi: token
# 'let' kedua di baris 3 kolom 5.
negatif titik-koma E0101 <<'EOF'
fn main() {
    let x: i64 = 1
    let y: i64 = 2;
    println(x + y);
}
EOF
mengandung "$TMP/neg/titik-koma.log" "titik-koma.dzeck:3:5" \
    && mengandung "$TMP/neg/titik-koma.log" "let y: i64 = 2;" \
    && mengandung "$TMP/neg/titik-koma.log" "^" \
    && mengandung "$TMP/neg/titik-koma.log" "saran:"
catat "diagnostik parser E0101: berkas:3:5 + cuplikan + ^ + saran" $?

# --- 3. dir_exe fallback: nama polos lewat PATH ---------------------
# Layout pasang: bin/{dzeck,dzeckc-dzeck,asm-dzeck,link-dzeck}
# + stdlib/ + templates/ di sebelah bin/ (layout install.sh).
PASANG="$TMP/pasang"
mkdir -p "$PASANG/bin"
cp "$GEN1/dzeckc-dzeck" "$GEN1/asm-dzeck" "$GEN1/link-dzeck" "$PASANG/bin/"
ln -s "$AKAR/stdlib" "$PASANG/stdlib"
ln -s "$AKAR/templates" "$PASANG/templates"
# CLI dzeck (tools/buat.dzeck) dibangun rantai gen1.
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    sh scripts/rantai-dzeck.sh tools/buat.dzeck "$PASANG/bin/dzeck" \
    >"$TMP/buat.log" 2>&1
catat "CLI dzeck (tools/buat.dzeck) terbangun rantai gen1" $?

PROYEK="$TMP/proyek"
mkdir -p "$PROYEK"
cat >"$PROYEK/main.dzeck" <<'EOF'
use stdlib::teks;
fn handler(request: String) -> String {
    let s: String = "DZECK";
    return http_response(200, "text/plain", teks::balik(&s));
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

# dzeckc-dzeck nama polos dari cwd proyek (tanpa ./stdlib,
# tanpa DZECK_STDLIB): stdlib harus ketemu dekat executable.
if (cd "$PROYEK" && PATH="$PASANG/bin:$PATH" \
        dzeckc-dzeck main.dzeck "$TMP/run/path.s") \
        >"$TMP/run/path.log" 2>&1 \
    && [ -f "$TMP/run/path.s" ]; then
    catat "dzeckc-dzeck via PATH: stdlib ketemu (dir_exe fallback)" 0
else
    catat "dzeckc-dzeck via PATH: stdlib ketemu" 1
    cat "$TMP/run/path.log"
fi

# dzeck bangun nama polos via PATH dari cwd proyek.
if (cd "$PROYEK" && PATH="$PASANG/bin:$PATH" dzeck bangun) \
        >"$TMP/run/bangun.log" 2>&1 \
    && [ -x "$PROYEK/proyek" ]; then
    catat "dzeck bangun via PATH: executable proyek dihasilkan" 0
else
    catat "dzeck bangun via PATH" 1
    cat "$TMP/run/bangun.log"
fi

# dzeck dev nama polos via PATH: Preview hidup, isi benar.
# Polling sampai isi persis KCEZD: proksi dev mendengar
# sebelum build awal anak selesai, jadi respons pertama
# bisa halaman 502/503 transisi (bukan isi aplikasi) dan
# tidak boleh dianggap hasil akhir.
PORT=18231
(cd "$PROYEK" && PATH="$PASANG/bin:$PATH" \
    exec dzeck dev "$PORT") >"$TMP/run/dev.log" 2>&1 &
PID_DEV=$!
ISI=""
i=0
while [ $i -lt 240 ]; do
    ISI="$(curl -s -m 2 "http://127.0.0.1:$PORT/" 2>/dev/null || true)"
    [ "$ISI" = "KCEZD" ] && break
    kill -0 "$PID_DEV" 2>/dev/null || break
    sleep 0.25
    i=$((i + 1))
done
kill "$PID_DEV" 2>/dev/null || true
wait "$PID_DEV" 2>/dev/null || true
PID_DEV=""
# Server anak dev dibunuh penangan sinyal dzeck; jaga-jaga:
pkill -f "$PROYEK/.dzeck-program" 2>/dev/null || true
if [ "$ISI" = "KCEZD" ] \
    && mengandung "$TMP/run/dev.log" "Preview: http://localhost:$PORT"; then
    catat "dzeck dev via PATH: Preview $PORT menjawab KCEZD" 0
else
    catat "dzeck dev via PATH: Preview menjawab KCEZD" 1
    cat "$TMP/run/dev.log"
    echo "isi respons: $ISI"
fi

echo "RINGKASAN COMPILER P0.3: $LULUS/$TOTAL lulus"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
