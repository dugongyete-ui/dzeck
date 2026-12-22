#!/bin/sh
# Tes target native DZECK: mode windows-exe/macos-exe/arm64-exe
# tools/target.dzeck menulis executable langsung dari kode
# DZECK (encoder x86-64/AArch64 + penulis PE32+/Mach-O/ELF,
# tanpa clang/cc untuk executable-nya), plus subset struct
# sederhana + array tetap i64 lokal di semua mode target.
#
# Bukti (jujur soal batasnya):
# - windows-exe: struktur PE32+ diperiksa `file` + parser
#   Python (entry, section, impor KERNEL32 GetStdHandle/
#   WriteFile/ExitProcess) dan llvm-objdump bila ada; kode
#   mesin x86-64-nya DIEKSEKUSI di Linux dengan mock KERNEL32.
#   BELUM dijalankan di Windows asli.
# - macos-exe: struktur Mach-O diperiksa `file` + parser
#   Python (LC_MAIN, LC_LOAD_DYLIB libSystem, bind opcode
#   _write/_exit ke __got, symtab) dan llvm-objdump --bind
#   bila ada; kode mesinnya DIEKSEKUSI di Linux dengan mock
#   libSystem. BELUM dijalankan di macOS asli.
# - arm64-exe: ELF AArch64 statis diperiksa `file`/`readelf`
#   (entry, PT_LOAD, tanpa PT_INTERP) + disassembly svc/bl
#   bila llvm-objdump ada; semantiknya dibuktikan SIMULASI
#   instruksi subset encoder (syscall write/exit ditangkap).
#   BELUM dijalankan di CPU ARM asli/qemu-aarch64 (tidak ada
#   qemu di lingkungan ini).
# - struct/array: program stress yang sama jalan di wasm
#   (Node), assembly macos ditransformasi ke Linux, dan
#   assembly arm64 terakit clang.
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

LLVM_OBJDUMP=""
for kandidat in llvm-objdump-23 llvm-objdump; do
    if command -v "$kandidat" >/dev/null 2>&1; then
        LLVM_OBJDUMP="$kandidat"
        break
    fi
done

# --- 1. Bangun alat target dari bibit --------------------------------
sh scripts/rantai-dzeck.sh tools/target.dzeck "$TMP/target" \
    >"$TMP/bangun.log" 2>&1
catat "tools/target.dzeck terbangun rantai DZECK dari bibit" $?

# --- 2. Program stress subset (struct/array/8 argumen/rekursi) -------
cat >"$TMP/stress.dzeck" <<'EOF'
struct Titik { x: i64, y: i64 }
fn jumlah8(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64) -> i64 {
    return a + b * 2 + c * 3 + d * 4 + e * 5 + f * 6 + g * 7 + h * 8;
}
fn faktorial(n: i64) -> i64 {
    if n <= 1 { return 1; }
    return n * faktorial(n - 1);
}
fn main() {
    println("Stress Native");
    println(jumlah8(1, 2, 3, 4, 5, 6, 7, 8));
    println(faktorial(12));
    let t: Titik = Titik { y: 4, x: 3 };
    let mut a: [i64; 5] = [5, 10, 15, 20, 25];
    a[2] += t.x;
    t.y *= 10;
    let mut total: i64 = 0;
    for i in 0..a.len() {
        total += a[0] + i;
    }
    println(t.x + t.y + a[2] + total);
    let mut x: i64 = 0;
    while x < 100 {
        x += 7;
        if x > 30 { break; }
    }
    println(x);
    println((0 - 17) / 5);
    println((0 - 17) % 5);
    println(0 - 9223372036854775807 - 1);
    println(9223372036854775807);
    let mut z: i64 = 0;
    if z != 0 && 100 / z > 1 { println(999); } else { println(111); }
    print("tanpa");
    print(" newline ");
    println(42);
    {
        let t: i64 = 9;
        println(t);
    }
    println(t.x);
}
EOF
printf 'Stress Native\n204\n479001600\n96\n35\n-3\n-2\n-9223372036854775808\n9223372036854775807\n111\ntanpa newline 42\n9\n3\n' \
    >"$TMP/stress.diharapkan"
printf 'Halo Native\n610\n70\n-42\n' >"$TMP/contoh.diharapkan"

# --- 3. windows-exe: contoh + stress, mock KERNEL32 di Linux ---------
if "$TMP/target" windows-exe examples/target_native.dzeck \
        "$TMP/contoh.exe" >"$TMP/target.log" 2>&1 \
    && file "$TMP/contoh.exe" | grep -q "PE32+ executable.*x86-64" \
    && python3 scripts/bukti-target-native.py pe "$TMP/contoh.exe" \
        >"$TMP/contoh.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out" \
    && grep -q "impor KERNEL32.dll" "$TMP/bukti.log"; then
    catat "windows-exe contoh PE32+ x86-64, kode mesin jalan mock KERNEL32 di Linux: Halo Native/610/70/-42" 0
else
    catat "windows-exe contoh PE32+ mock KERNEL32" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/contoh.out" 2>/dev/null
    file "$TMP/contoh.exe" 2>/dev/null
fi

if "$TMP/target" windows-exe "$TMP/stress.dzeck" "$TMP/stress.exe" \
        >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-target-native.py pe "$TMP/stress.exe" \
        >"$TMP/stress.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "windows-exe stress (8 argumen tumpukan, struct/array, INT64_MIN) mock KERNEL32 persis" 0
else
    catat "windows-exe stress mock KERNEL32" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/stress.out" 2>/dev/null
fi

if [ -n "$LLVM_OBJDUMP" ]; then
    if "$LLVM_OBJDUMP" -p "$TMP/stress.exe" >"$TMP/objdump.log" 2>&1 \
        && grep -q "DLL Name: KERNEL32.dll" "$TMP/objdump.log" \
        && grep -q "GetStdHandle" "$TMP/objdump.log" \
        && grep -q "WriteFile" "$TMP/objdump.log" \
        && grep -q "ExitProcess" "$TMP/objdump.log" \
        && grep -q "AddressOfEntryPoint" "$TMP/objdump.log"; then
        catat "llvm-objdump PE: impor KERNEL32 GetStdHandle/WriteFile/ExitProcess + entry" 0
    else
        catat "llvm-objdump PE impor KERNEL32" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump tidak ada; impor PE dibuktikan parser Python di tes mock"
    catat "impor PE KERNEL32 dibuktikan parser Python (llvm-objdump tidak ada)" 0
fi

# --- 4. macos-exe: contoh + stress, mock libSystem di Linux ----------
if "$TMP/target" macos-exe examples/target_native.dzeck \
        "$TMP/contoh-macos" >"$TMP/target.log" 2>&1 \
    && file "$TMP/contoh-macos" | grep -q "Mach-O 64-bit x86_64 executable" \
    && python3 scripts/bukti-target-native.py macho "$TMP/contoh-macos" \
        >"$TMP/contoh.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out" \
    && grep -q "libSystem" "$TMP/bukti.log"; then
    catat "macos-exe contoh Mach-O x86-64, kode mesin jalan mock libSystem di Linux: Halo Native/610/70/-42" 0
else
    catat "macos-exe contoh Mach-O mock libSystem" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/contoh.out" 2>/dev/null
    file "$TMP/contoh-macos" 2>/dev/null
fi

if "$TMP/target" macos-exe "$TMP/stress.dzeck" "$TMP/stress-macos" \
        >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-target-native.py macho "$TMP/stress-macos" \
        >"$TMP/stress.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "macos-exe stress (8 argumen, struct/array, INT64_MIN) mock libSystem persis" 0
else
    catat "macos-exe stress mock libSystem" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/stress.out" 2>/dev/null
fi

if [ -n "$LLVM_OBJDUMP" ]; then
    if "$LLVM_OBJDUMP" --macho --bind "$TMP/stress-macos" \
            >"$TMP/objdump.log" 2>&1 \
        && grep -q "_write" "$TMP/objdump.log" \
        && grep -q "_exit" "$TMP/objdump.log" \
        && grep -q "libSystem" "$TMP/objdump.log"; then
        catat "llvm-objdump Mach-O bind table: _write/_exit dari libSystem ke __got" 0
    else
        catat "llvm-objdump Mach-O bind table libSystem" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump tidak ada; bind Mach-O dibuktikan parser Python di tes mock"
    catat "bind Mach-O libSystem dibuktikan parser Python (llvm-objdump tidak ada)" 0
fi

# --- 5. arm64-exe: contoh + stress, simulasi instruksi ---------------
if "$TMP/target" arm64-exe examples/target_native.dzeck \
        "$TMP/contoh-arm64" >"$TMP/target.log" 2>&1 \
    && file "$TMP/contoh-arm64" | grep -q "ELF 64-bit.*ARM aarch64" \
    && python3 scripts/bukti-target-native.py arm "$TMP/contoh-arm64" \
        >"$TMP/contoh.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out"; then
    catat "arm64-exe contoh ELF AArch64 statis, simulasi instruksi: Halo Native/610/70/-42" 0
else
    catat "arm64-exe contoh ELF AArch64 simulasi" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/contoh.out" 2>/dev/null
    file "$TMP/contoh-arm64" 2>/dev/null
fi

if "$TMP/target" arm64-exe "$TMP/stress.dzeck" "$TMP/stress-arm64" \
        >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-target-native.py arm "$TMP/stress-arm64" \
        >"$TMP/stress.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out" \
    && readelf -h "$TMP/stress-arm64" >"$TMP/readelf.log" 2>&1 \
    && grep -q "Machine:.*AArch64" "$TMP/readelf.log" \
    && grep -q "Entry point address:" "$TMP/readelf.log" \
    && readelf -l "$TMP/stress-arm64" >>"$TMP/readelf.log" 2>&1 \
    && grep -q "LOAD" "$TMP/readelf.log" \
    && ! grep -q "INTERP" "$TMP/readelf.log"; then
    catat "arm64-exe stress simulasi persis + readelf AArch64/entry/PT_LOAD tanpa INTERP (statis)" 0
else
    catat "arm64-exe stress simulasi + readelf" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/stress.out" \
        "$TMP/readelf.log" 2>/dev/null
fi

if [ -n "$LLVM_OBJDUMP" ]; then
    if "$LLVM_OBJDUMP" -d --triple=aarch64 "$TMP/stress-arm64" \
            >"$TMP/objdump.log" 2>&1 \
        && grep -q "svc" "$TMP/objdump.log" \
        && grep -q "adr" "$TMP/objdump.log"; then
        catat "llvm-objdump AArch64: disassembly svc (syscall write/exit) + adr string" 0
    else
        catat "llvm-objdump AArch64 disassembly svc/adr" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump tidak ada; instruksi ARM dibuktikan simulator Python"
    catat "instruksi ARM dibuktikan simulator Python (llvm-objdump tidak ada)" 0
fi

# --- 6. Subset struct/array di mode lama: wasm + assembly ------------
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
if "$TMP/target" wasm "$TMP/stress.dzeck" "$TMP/stress.wasm" \
        >"$TMP/target.log" 2>&1 \
    && node "$TMP/run_wasm.js" "$TMP/stress.wasm" \
        >"$TMP/stress.out" 2>"$TMP/node.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "wasm stress struct/array jalan di Node persis" 0
else
    catat "wasm stress struct/array jalan di Node" 1
    cat "$TMP/target.log" "$TMP/node.log" "$TMP/stress.out" 2>/dev/null
fi

if "$TMP/target" macos "$TMP/stress.dzeck" "$TMP/stress_macos.s" \
        >"$TMP/target.log" 2>&1 \
    && sed -e 's/\.section __TEXT,__text/.text/' \
        -e 's/\.section __TEXT,__const/.section .rodata/' \
        -e 's/_main/main/g' -e 's/_printf/printf/g' \
        -e 's/_dzeck_/dzeck_/g' \
        "$TMP/stress_macos.s" >"$TMP/stress_linux.s" \
    && clang "$TMP/stress_linux.s" -o "$TMP/stress-linux" \
        2>"$TMP/clang.log" \
    && "$TMP/stress-linux" >"$TMP/stress.out" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "assembly macos stress struct/array jalan sesudah transformasi simbol ke Linux" 0
else
    catat "assembly macos stress struct/array ke Linux" 1
    cat "$TMP/target.log" "$TMP/clang.log" "$TMP/stress.out" 2>/dev/null
fi

if "$TMP/target" arm64 "$TMP/stress.dzeck" "$TMP/stress_arm64.s" \
        >"$TMP/target.log" 2>&1 \
    && grep -q "\[x29, #" "$TMP/stress_arm64.s" \
    && clang --target=aarch64-linux-gnu -c "$TMP/stress_arm64.s" \
        -o "$TMP/stress_arm64.o" 2>"$TMP/clang.log" \
    && file "$TMP/stress_arm64.o" | grep -q "ELF 64-bit.*ARM aarch64"; then
    catat "assembly arm64 stress struct/array terakit clang, slot via frame pointer x29" 0
else
    catat "assembly arm64 stress struct/array terakit clang" 1
    cat "$TMP/target.log" "$TMP/clang.log" 2>/dev/null
fi

# --- 7. Penolakan di luar subset native ------------------------------
cat >"$TMP/buruk_param.dzeck" <<'EOF'
struct Titik { x: i64, y: i64 }
fn f(t: Titik) -> i64 { return t.x; }
fn main() { println(1); }
EOF
printf 'fn main() { let mut a = [1, 2, 3]; let i: i64 = 1; println(a[i]); }\n' \
    >"$TMP/buruk_dinamis.dzeck"
printf 'fn main() { let mut a = [1, 2, 3]; println(a[3]); }\n' \
    >"$TMP/buruk_batas.dzeck"
printf 'struct T { x: i64, y: i64 }\nfn main() { let t = T { x: 1 }; println(t.x); }\n' \
    >"$TMP/buruk_field.dzeck"
printf 'fn main() { println(1.5); }\n' >"$TMP/buruk_float.dzeck"
tolak_ok=0
# Indeks dinamis kini sah khusus arm64-exe (Termux, diuji
# scripts/termux-test.sh); mode lain tetap menolak.
for berkas in buruk_param buruk_batas buruk_field \
        buruk_float; do
    for mode in windows-exe macos-exe arm64-exe; do
        rm -f "$TMP/buruk.out"
        if "$TMP/target" "$mode" "$TMP/$berkas.dzeck" \
                "$TMP/buruk.out" >"$TMP/tolak.log" 2>&1; then
            tolak_ok=1
        fi
        if [ -e "$TMP/buruk.out" ]; then
            tolak_ok=1
        fi
    done
done
for mode in windows-exe macos-exe; do
    rm -f "$TMP/buruk.out"
    if "$TMP/target" "$mode" "$TMP/buruk_dinamis.dzeck" \
            "$TMP/buruk.out" >"$TMP/tolak.log" 2>&1; then
        tolak_ok=1
    fi
    if [ -e "$TMP/buruk.out" ]; then
        tolak_ok=1
    fi
done
catat "target native menolak struct parameter/di luar batas/field kurang/float di semua mode + indeks dinamis di windows/macos-exe (exit non-nol, tanpa keluaran)" $tolak_ok

echo "RINGKASAN TARGET NATIVE: $LULUS/$TOTAL lulus (PE/Mach-O kode mesin mock di Linux, ARM64 ELF simulasi instruksi; BELUM dijalankan di Windows/macOS/ARM asli)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
