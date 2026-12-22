#!/bin/sh
# Tes Batch Target+Frontend+Bindgen: tools/target.dzeck,
# tools/frontend.dzeck, tools/bindgen.dzeck — semuanya ditulis
# dalam DZECK dan dibangun rantai DZECK dari bibit bootstrap/
# (dzeckc-dzeck -> asm-dzeck -> link-dzeck, tanpa cc untuk alatnya).
#
# Bukti per target:
# - wasm: modul biner dijalankan Node (host env.print_i64/
#   print_str/print_newline), keluaran diperiksa persis.
# - arm64/windows/macos: assembly dirakit clang multi-target
#   menjadi objek ELF AArch64 / COFF / Mach-O (diperiksa `file`).
#   BELUM dijalankan di CPU/OS aslinya: tidak ada qemu-aarch64,
#   Windows, atau macOS di lingkungan ini. Sebagai bukti semantik
#   tambahan, assembly macos (System V) ditransformasi simbol/
#   section-nya ke Linux lalu dijalankan, dan assembly windows
#   dijalankan di Linux lewat shim printf yang menerjemahkan
#   register rcx/rdx ke rdi/rsi — keduanya simulasi ABI di Linux,
#   bukan menjalankan di macOS/Windows asli.
# - frontend: tiga contoh examples/frontend diterjemahkan,
#   dikompilasi rantai DZECK, dijalankan, keluaran diperiksa.
# - bindgen: header C -> extern -> program DZECK memanggil fungsi
#   C yang ditautkan (objek DZECK dari asm-dzeck + objek C clang,
#   ditautkan clang karena link-dzeck hanya menautkan satu .o);
#   --emit-header diperiksa isinya + clang -fsyntax-only.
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

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"

bangun() {
    sh scripts/rantai-dzeck.sh "$1" "$2" >"$TMP/bangun.log" 2>&1
}

# --- 1. Bangun tiga alat dari bibit -----------------------------------
bangun tools/target.dzeck "$TMP/target"
catat "tools/target.dzeck terbangun rantai DZECK dari bibit" $?
bangun tools/frontend.dzeck "$TMP/frontend"
catat "tools/frontend.dzeck terbangun rantai DZECK dari bibit" $?
bangun tools/bindgen.dzeck "$TMP/bindgen"
catat "tools/bindgen.dzeck terbangun rantai DZECK dari bibit" $?

# --- 2. Wasm: contoh resmi jalan di Node ------------------------------
cat >"$TMP/run_wasm.js" <<'EOF'
const fs = require("fs");
const bytes = fs.readFileSync(process.argv[2]);
let memory = null;
const env = {
  print_i64: (v) => process.stdout.write(v.toString()),
  print_str: (ptr, len) => {
    const buf = new Uint8Array(memory.buffer, ptr, len);
    process.stdout.write(Buffer.from(buf).toString("utf8"));
  },
  print_newline: () => process.stdout.write("\n"),
};
WebAssembly.instantiate(bytes, { env }).then(({ instance }) => {
  memory = instance.exports.memory;
  instance.exports.main();
}).catch((e) => { console.error(e); process.exit(1); });
EOF
printf 'Halo Wasm\n610\n45\n' >"$TMP/contoh.diharapkan"
if "$TMP/target" wasm examples/target_wasm_arm.dzeck "$TMP/program.wasm" \
        >"$TMP/target.log" 2>&1 \
    && node "$TMP/run_wasm.js" "$TMP/program.wasm" \
        >"$TMP/program.out" 2>"$TMP/node.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/program.out"; then
    catat "wasm examples/target_wasm_arm.dzeck jalan di Node: Halo Wasm/610/45" 0
else
    catat "wasm examples/target_wasm_arm.dzeck jalan di Node" 1
    cat "$TMP/target.log" "$TMP/node.log" "$TMP/program.out" 2>/dev/null
fi

# --- 3. Program stress subset untuk wasm + simulasi ABI ---------------
cat >"$TMP/stress.dzeck" <<'EOF'
fn jumlah7(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64) -> i64 {
    return a + b * 2 + c * 3 + d * 4 + e * 5 + f * 6 + g * 7;
}
fn faktorial(n: i64) -> i64 {
    if n <= 1 { return 1; }
    return n * faktorial(n - 1);
}
fn main() {
    println(jumlah7(1, 2, 3, 4, 5, 6, 7));
    println(faktorial(10));
    let mut total: i64 = 0;
    for i in 0..20 {
        if i % 3 == 0 { continue; }
        if i > 15 { break; }
        total += i;
    }
    println(total);
    let mut x: i64 = 0;
    while x < 100 {
        x += 7;
        if x > 30 { break; }
    }
    println(x);
    let mut y: i64 = 0;
    loop {
        y += 1;
        if y >= 5 { break; }
    }
    println(y);
    let kategori: i64 = if total > 100 { 1 } else if total > 50 { 2 } else { 3 };
    println(kategori);
    let mut z: i64 = 0;
    if z != 0 && 100 / z > 1 { println(999); } else { println(111); }
    if z == 0 || 100 / z > 1 { println(222); }
    println((0 - 17) / 5);
    println((0 - 17) % 5);
    println(17 % (0 - 5));
    print("tanpa");
    print(" newline ");
    println(42);
    print(1);
    print(2);
    println("");
    let mut s: i64 = 5;
    {
        let s: i64 = 9;
        println(s);
    }
    println(s);
    for i in 1..=4 { print(i); }
    println("");
}
EOF
printf '140\n3628800\n75\n35\n5\n2\n111\n222\n-3\n-2\n2\ntanpa newline 42\n12\n9\n5\n1234\n' \
    >"$TMP/stress.diharapkan"
if "$TMP/target" wasm "$TMP/stress.dzeck" "$TMP/stress.wasm" \
        >"$TMP/target.log" 2>&1 \
    && node "$TMP/run_wasm.js" "$TMP/stress.wasm" \
        >"$TMP/stress.out" 2>"$TMP/node.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "wasm stress (7 argumen, rekursi, break/continue, hubungsingkat, print) jalan di Node" 0
else
    catat "wasm stress jalan di Node" 1
    cat "$TMP/target.log" "$TMP/node.log" "$TMP/stress.out" 2>/dev/null
fi

# --- 4. Target menolak fitur di luar subset ---------------------------
cat >"$TMP/buruk_struct.dzeck" <<'EOF'
struct Titik { x: String, y: i64 }
fn main() { println(1); }
EOF
printf 'fn main() { println(1.5); }\n' >"$TMP/buruk_float.dzeck"
tolak_ok=0
for berkas in buruk_struct buruk_float; do
    rm -f "$TMP/buruk.out"
    if "$TMP/target" wasm "$TMP/$berkas.dzeck" "$TMP/buruk.out" \
            >"$TMP/tolak.log" 2>&1; then
        tolak_ok=1
    fi
    if [ -e "$TMP/buruk.out" ]; then
        tolak_ok=1
    fi
done
catat "target menolak field struct String/float (exit non-nol, tanpa keluaran)" $tolak_ok

# --- 4b. Wasm String/Vec sebagai nilai --------------------------------
printf 'halo wasm\n4\nDZECK42\n1\ntotal=210\n60\n5\n' \
    >"$TMP/sv.diharapkan"
if "$TMP/target" wasm examples/target_wasm_string.dzeck \
        "$TMP/sv.wasm" >"$TMP/target.log" 2>&1 \
    && node "$TMP/run_wasm.js" "$TMP/sv.wasm" \
        >"$TMP/sv.out" 2>"$TMP/node.log" \
    && cmp -s "$TMP/sv.diharapkan" "$TMP/sv.out"; then
    catat "wasm String/Vec contoh jalan di Node: gabung/push_str/to_string/Vec push/pop" 0
else
    catat "wasm String/Vec contoh jalan di Node" 1
    cat "$TMP/target.log" "$TMP/node.log" "$TMP/sv.out" 2>/dev/null
fi
cat >"$TMP/sv_stress.dzeck" <<'EOF'
fn main() {
    let mut v: Vec<i64> = Vec::new();
    for k in 0..10 { v.push(k * k); }
    println(v.len());
    println(v[9]);
    v[1] = 99;
    v[2] += 1;
    println(v[1] + v[2]);
    println(v.pop());
    let s: String = to_string(0 - 12345);
    println(s);
    println(s.len());
    if s != "x" && s == to_string(0 - 12345) {
        println(1);
    }
    let mut kosong: String = String::new();
    if kosong.is_empty() { println(1); }
    kosong.push_str("isi");
    println(kosong);
}
EOF
printf '10\n81\n104\n81\n-12345\n6\n1\n1\nisi\n' \
    >"$TMP/sv_stress.diharapkan"
if "$TMP/target" wasm "$TMP/sv_stress.dzeck" "$TMP/sv_stress.wasm" \
        >"$TMP/target.log" 2>&1 \
    && node "$TMP/run_wasm.js" "$TMP/sv_stress.wasm" \
        >"$TMP/sv_stress.out" 2>"$TMP/node.log" \
    && cmp -s "$TMP/sv_stress.diharapkan" "$TMP/sv_stress.out"; then
    catat "wasm String/Vec stress (tumbuh Vec, indeks dinamis, to_string negatif, is_empty) jalan di Node" 0
else
    catat "wasm String/Vec stress jalan di Node" 1
    cat "$TMP/target.log" "$TMP/node.log" "$TMP/sv_stress.out" 2>/dev/null
fi
# String/Vec ditolak di mode selain wasm + parameter String.
tolak_ok=0
"$TMP/target" arm64 examples/target_wasm_string.dzeck \
    "$TMP/buruk.out" >"$TMP/tolak.log" 2>&1 && tolak_ok=1
printf 'fn f(s: String) -> i64 { return 1; }\nfn main() { println(1); }\n' \
    >"$TMP/buruk_param.dzeck"
"$TMP/target" wasm "$TMP/buruk_param.dzeck" "$TMP/buruk.out" \
    >"$TMP/tolak.log" 2>&1 && tolak_ok=1
catat "target menolak String/Vec di arm64 + parameter String di wasm" $tolak_ok

# --- 5. arm64/windows/macos: terakit clang, diperiksa file ------------
if "$TMP/target" arm64 examples/target_wasm_arm.dzeck "$TMP/program_arm64.s" \
        >"$TMP/target.log" 2>&1 \
    && clang --target=aarch64-linux-gnu -c "$TMP/program_arm64.s" \
        -o "$TMP/program_arm64.o" 2>"$TMP/clang.log" \
    && file "$TMP/program_arm64.o" | grep -q "ELF 64-bit.*ARM aarch64"; then
    catat "arm64 terakit clang menjadi objek ELF AArch64 (belum dijalankan, tanpa qemu)" 0
else
    catat "arm64 terakit clang menjadi objek ELF AArch64" 1
    cat "$TMP/target.log" "$TMP/clang.log" 2>/dev/null
    file "$TMP/program_arm64.o" 2>/dev/null
fi

if "$TMP/target" windows examples/target_wasm_arm.dzeck "$TMP/program_windows.s" \
        >"$TMP/target.log" 2>&1 \
    && clang --target=x86_64-windows-gnu -c "$TMP/program_windows.s" \
        -o "$TMP/program_windows.o" 2>"$TMP/clang.log" \
    && file "$TMP/program_windows.o" | grep -q "COFF"; then
    catat "windows terakit clang menjadi objek COFF x86-64 (belum dijalankan di Windows)" 0
else
    catat "windows terakit clang menjadi objek COFF x86-64" 1
    cat "$TMP/target.log" "$TMP/clang.log" 2>/dev/null
    file "$TMP/program_windows.o" 2>/dev/null
fi

if "$TMP/target" macos examples/target_wasm_arm.dzeck "$TMP/program_macos.s" \
        >"$TMP/target.log" 2>&1 \
    && clang --target=x86_64-apple-darwin -c "$TMP/program_macos.s" \
        -o "$TMP/program_macos.o" 2>"$TMP/clang.log" \
    && file "$TMP/program_macos.o" | grep -q "Mach-O 64-bit x86_64"; then
    catat "macos terakit clang menjadi objek Mach-O x86-64 (belum dijalankan di macOS)" 0
else
    catat "macos terakit clang menjadi objek Mach-O x86-64" 1
    cat "$TMP/target.log" "$TMP/clang.log" 2>/dev/null
    file "$TMP/program_macos.o" 2>/dev/null
fi

# --- 6. Simulasi ABI x86-64 di Linux (bukan OS asli) ------------------
if "$TMP/target" macos "$TMP/stress.dzeck" "$TMP/stress_macos.s" \
        >"$TMP/target.log" 2>&1 \
    && sed -e 's/\.section __TEXT,__text/.text/' \
        -e 's/\.section __TEXT,__const/.section .rodata/' \
        -e 's/_main/main/g' -e 's/_printf/printf/g' \
        -e 's/_dzeck_/dzeck_/g' \
        "$TMP/stress_macos.s" >"$TMP/stress_linux.s" \
    && clang "$TMP/stress_linux.s" -o "$TMP/stress-linux" \
        2>"$TMP/clang.log" \
    && "$TMP/stress-linux" >"$TMP/stress-linux.out" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress-linux.out"; then
    catat "assembly macos (System V, argumen tumpukan ke-7) jalan sesudah transformasi simbol ke Linux" 0
else
    catat "assembly macos jalan sesudah transformasi simbol ke Linux" 1
    cat "$TMP/target.log" "$TMP/clang.log" "$TMP/stress-linux.out" 2>/dev/null
fi

if "$TMP/target" windows "$TMP/stress.dzeck" "$TMP/stress_windows.s" \
        >"$TMP/target.log" 2>&1 \
    && sed -e 's/\.section .rdata,"dr"/.section .rodata/' \
        -e 's/call printf/call printf_win/' \
        "$TMP/stress_windows.s" >"$TMP/stress_winshim.s" \
    && cat >>"$TMP/stress_winshim.s" <<'EOF'
.text
.globl printf_win
printf_win:
    mov rdi, rcx
    mov rsi, rdx
    jmp printf
.section .note.GNU-stack,"",@progbits
EOF
    clang "$TMP/stress_winshim.s" -o "$TMP/stress-winshim" \
        2>"$TMP/clang.log" \
    && "$TMP/stress-winshim" >"$TMP/stress-winshim.out" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress-winshim.out"; then
    catat "assembly windows (rcx/rdx, shadow space, argumen tumpukan) jalan lewat shim printf di Linux" 0
else
    catat "assembly windows jalan lewat shim printf di Linux" 1
    cat "$TMP/target.log" "$TMP/clang.log" "$TMP/stress-winshim.out" 2>/dev/null
fi

# --- 7. Frontend: tiga contoh diterjemahkan + dijalankan --------------
uji_frontend() {
    # $1 bahasa, $2 masukan, $3 nama, $4 berkas diharapkan
    if "$TMP/frontend" "$1" "$2" "$TMP/frontend_$3.dzeck" \
            >"$TMP/frontend.log" 2>&1 \
        && bangun "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3" \
        && "$TMP/frontend_$3" >"$TMP/frontend_$3.out" \
        && cmp -s "$4" "$TMP/frontend_$3.out"; then
        return 0
    fi
    cat "$TMP/frontend.log" "$TMP/bangun.log" 2>/dev/null
    cat "$TMP/frontend_$3.dzeck" "$TMP/frontend_$3.out" 2>/dev/null
    return 1
}
printf '610\n45\n' >"$TMP/py.diharapkan"
uji_frontend python examples/frontend/fib.py py "$TMP/py.diharapkan"
catat "frontend python examples/frontend/fib.py -> DZECK -> jalan: 610/45" $?
printf '42\n0\n1\n2\n' >"$TMP/js.diharapkan"
uji_frontend js examples/frontend/halo.js js "$TMP/js.diharapkan"
catat "frontend js examples/frontend/halo.js -> DZECK -> jalan: 42/0/1/2" $?
printf '81\n' >"$TMP/c.diharapkan"
uji_frontend c examples/frontend/halo.c c "$TMP/c.diharapkan"
catat "frontend c examples/frontend/halo.c -> DZECK -> jalan: 81" $?
printf '610\n45\nhalo lua\n1\n' >"$TMP/lua.diharapkan"
uji_frontend lua examples/frontend/fib.lua lua "$TMP/lua.diharapkan"
catat "frontend lua examples/frontend/fib.lua -> DZECK -> jalan: 610/45/halo lua/1" $?

printf 'import os\nprint(1)\n' >"$TMP/buruk.py"
printf 'class A {}\n' >"$TMP/buruk.js"
printf 'struct T { int x; };\nint main() { return 0; }\n' >"$TMP/buruk.c"
printf 'local t = {1, 2}\nprint(t)\n' >"$TMP/buruk.lua"
tolak_ok=0
"$TMP/frontend" python "$TMP/buruk.py" "$TMP/buruk.dzeck" \
    >"$TMP/tolak.log" 2>&1 && tolak_ok=1
"$TMP/frontend" js "$TMP/buruk.js" "$TMP/buruk.dzeck" \
    >"$TMP/tolak.log" 2>&1 && tolak_ok=1
"$TMP/frontend" c "$TMP/buruk.c" "$TMP/buruk.dzeck" \
    >"$TMP/tolak.log" 2>&1 && tolak_ok=1
"$TMP/frontend" lua "$TMP/buruk.lua" "$TMP/buruk.dzeck" \
    >"$TMP/tolak.log" 2>&1 && tolak_ok=1
catat "frontend menolak import Python/class JS/struct C/tabel Lua (exit non-nol)" $tolak_ok

# --- 8. Bindgen: header C -> extern -----------------------------------
cat >"$TMP/tambah.h" <<'EOF'
#pragma once
#include <stddef.h>
/* contoh header C */
typedef long long i64_c;
int tambah_c(int a, int b);
double akar_c(double x);
const char *sapa_c(void);
void cetak_c(const char *pesan);
int printf(const char *fmt, ...);
void *malloc(size_t size);
void qsort(void *base, size_t n, size_t size, int (*cmp)(const void *, const void *));
i64_c kali_c(i64_c a, i64_c b);
EOF
if "$TMP/bindgen" "$TMP/tambah.h" "$TMP/binding.dzeck" \
        >"$TMP/bindgen.log" 2>&1 \
    && grep -q 'fn tambah_c(a: i32, b: i32) -> i32;' "$TMP/binding.dzeck" \
    && grep -q 'fn sapa_c() -> String;' "$TMP/binding.dzeck" \
    && grep -q 'fn printf(fmt: String, ...) -> i32;' "$TMP/binding.dzeck" \
    && grep -q 'fn malloc(size: usize) -> \*mut unit;' "$TMP/binding.dzeck" \
    && grep -q 'cmp: fn(\*const unit, \*const unit) -> i32' "$TMP/binding.dzeck" \
    && grep -q 'fn kali_c(a: i64, b: i64) -> i64;' "$TMP/binding.dzeck"; then
    catat "bindgen header C -> blok extern (typedef, variadic, pointer fungsi)" 0
else
    catat "bindgen header C -> blok extern" 1
    cat "$TMP/bindgen.log" "$TMP/binding.dzeck" 2>/dev/null
fi

# Program DZECK memakai binding itu memanggil fungsi C tertaut.
cat >"$TMP/tambah.c" <<'EOF'
#include <stdio.h>
#include <math.h>
int tambah_c(int a, int b) { return a + b; }
double akar_c(double x) { return sqrt(x); }
const char *sapa_c(void) { return "halo dari C"; }
void cetak_c(const char *pesan) { puts(pesan); }
long long kali_c(long long a, long long b) { return a * b; }
EOF
cat "$TMP/binding.dzeck" >"$TMP/utama_bind.dzeck"
cat >>"$TMP/utama_bind.dzeck" <<'EOF'
fn main() {
    println(tambah_c(20, 22));
    println(kali_c(6, 7));
    println(sapa_c());
    cetak_c("dicetak fungsi C");
}
EOF
printf '42\n42\nhalo dari C\ndicetak fungsi C\n' >"$TMP/bind.diharapkan"
if bootstrap/dzeckc-dzeck "$TMP/utama_bind.dzeck" "$TMP/utama_bind.s" \
        >"$TMP/bindgen.log" 2>&1 \
    && bootstrap/asm-dzeck "$TMP/utama_bind.s" "$TMP/utama_bind.o" \
        >>"$TMP/bindgen.log" 2>&1 \
    && clang -c "$TMP/tambah.c" -o "$TMP/tambah.o" 2>"$TMP/clang.log" \
    && clang "$TMP/utama_bind.o" "$TMP/tambah.o" \
        -o "$TMP/utama_bind" -lm -lpthread -ldl 2>>"$TMP/clang.log" \
    && "$TMP/utama_bind" >"$TMP/utama_bind.out" \
    && cmp -s "$TMP/bind.diharapkan" "$TMP/utama_bind.out"; then
    catat "program DZECK memanggil fungsi C tertaut lewat binding hasil bindgen: 42/42/halo dari C" 0
else
    catat "program DZECK memanggil fungsi C tertaut lewat binding" 1
    cat "$TMP/bindgen.log" "$TMP/clang.log" "$TMP/utama_bind.out" 2>/dev/null
fi

# --- 9. Bindgen --emit-header -----------------------------------------
cat >"$TMP/lib.dzeck" <<'EOF'
pub fn tambah(a: i64, b: i64) -> i64 { return a + b; }
pub fn sapa(nama: String) -> String { return "halo " + nama; }
pub fn tanpa() { println("x"); }
fn rahasia(x: i32) -> i32 { return x; }
pub fn main() { println(tambah(1, 2)); }
EOF
if "$TMP/bindgen" --emit-header "$TMP/lib.dzeck" "$TMP/lib.h" \
        >"$TMP/bindgen.log" 2>&1 \
    && grep -q 'long long dzeck_tambah(long long a, long long b);' "$TMP/lib.h" \
    && grep -q 'const char \* dzeck_sapa(const char \* nama);' "$TMP/lib.h" \
    && grep -q 'void dzeck_tanpa(void);' "$TMP/lib.h" \
    && ! grep -q 'dzeck_rahasia' "$TMP/lib.h" \
    && ! grep -q 'dzeck_main' "$TMP/lib.h"; then
    catat "bindgen --emit-header: fungsi pub menjadi prototipe dzeck_<nama>" 0
else
    catat "bindgen --emit-header isi prototipe" 1
    cat "$TMP/bindgen.log" "$TMP/lib.h" 2>/dev/null
fi

if clang -fsyntax-only -x c "$TMP/lib.h" 2>"$TMP/clang.log"; then
    catat "header C hasil --emit-header lolos clang -fsyntax-only sebagai C" 0
else
    catat "header C hasil --emit-header lolos clang -fsyntax-only" 1
    cat "$TMP/clang.log" 2>/dev/null
fi

printf 'extern int errno;\n' >"$TMP/buruk.h"
if "$TMP/bindgen" "$TMP/buruk.h" "$TMP/buruk.dzeck" \
        >"$TMP/tolak.log" 2>&1; then
    catat "bindgen menolak variabel extern C (exit non-nol)" 1
else
    catat "bindgen menolak variabel extern C (exit non-nol)" 0
fi

echo "RINGKASAN TARGET: $LULUS/$TOTAL lulus (alat DZECK dari bibit bootstrap/; wasm jalan di Node, arm64/windows/macos terakit clang, belum dijalankan di OS/CPU asli)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
