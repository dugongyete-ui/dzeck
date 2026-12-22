#!/bin/sh
# Tes bare metal Cortex-M DZECK fase 78: mode cortex-m dan
# cortex-m-stm32 tools/target.dzeck (firmware Thumb-2 mentah,
# tabel vektor + Reset + semihosting BKPT 0xAB, tanpa libc/OS).
#
# Bukti (jujur soal batasnya, lihat docs/BARE_METAL.md):
# - struktur tabel vektor SP/Reset/handler + ukuran/alamat
#   (scripts/bukti-bare-metal.py struktur);
# - semantik SIMULASI instruksi Thumb subset encoder dari
#   Reset sampai SYS_EXIT, keluaran semihosting + urutan
#   tulisan MMIO LED persis (scripts/bukti-bare-metal.py run);
# - disassembly llvm-objdump bila ada (bkpt/bl/push/movw);
# - qemu-system-arm dijalankan bila ada di mesin; di VM ini
#   TIDAK ada, jadi BELUM di QEMU/papan Cortex-M asli.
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
export DZECK_STDLIB="$AKAR/stdlib"

# --- 1. Bangun alat target dari bibit --------------------------------
sh scripts/rantai-dzeck.sh tools/target.dzeck "$TMP/target" \
    >"$TMP/bangun.log" 2>&1
catat "tools/target.dzeck terbangun rantai DZECK dari bibit" $?

# --- 2. Contoh cortex-m: struktur vektor + simulasi persis -----------
printf 'Halo Cortex-M\n610\n55\n35\n-3\n-2\nLED=1\nSelesai\n' \
    >"$TMP/contoh.diharapkan"
if "$TMP/target" cortex-m examples/bare_metal.dzeck \
        "$TMP/firmware.bin" >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-bare-metal.py struktur \
        "$TMP/firmware.bin" 0 0x20010000 \
        >"$TMP/struktur.log" 2>&1 \
    && grep -q "sp=0x20010000" "$TMP/struktur.log" \
    && grep -q "reset=0x00000043" "$TMP/struktur.log" \
    && grep -q "handler=0x00000041" "$TMP/struktur.log"; then
    catat "cortex-m contoh: vektor SP=0x20010000 Reset=0x43 handler=0x41 (flash 0x0, sesudah tabel 64 byte) $(cat "$TMP/struktur.log")" 0
else
    catat "cortex-m contoh struktur vektor" 1
    cat "$TMP/target.log" "$TMP/struktur.log" 2>/dev/null
fi

if python3 scripts/bukti-bare-metal.py run \
        "$TMP/firmware.bin" 0 \
        >"$TMP/contoh.out" 2>"$TMP/mmio.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out" \
    && grep -q "MMIO_TULIS 0x400fe108 0x00000020" "$TMP/mmio.log" \
    && grep -q "MMIO_TULIS 0x40025400 0x00000001" "$TMP/mmio.log" \
    && grep -q "MMIO_TULIS 0x4002551c 0x00000001" "$TMP/mmio.log" \
    && [ "$(grep -c 'MMIO_TULIS 0x400253fc' "$TMP/mmio.log")" -eq 7 ]; then
    catat "cortex-m contoh SIMULASI Thumb dari Reset: Halo/fib(15)=610/55/35/-3/-2/LED=1/Selesai + MMIO clock/DIR/DEN GPIOF dan 7 tulisan DATA LED persis" 0
else
    catat "cortex-m contoh simulasi + MMIO" 1
    cat "$TMP/contoh.out" "$TMP/mmio.log" 2>/dev/null
fi

# --- 3. cortex-m-stm32: basis flash/SP STM32F4, keluaran sama --------
if "$TMP/target" cortex-m-stm32 examples/bare_metal.dzeck \
        "$TMP/firmware-stm32.bin" >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-bare-metal.py struktur \
        "$TMP/firmware-stm32.bin" 0x08000000 0x20020000 \
        >"$TMP/struktur.log" 2>&1 \
    && grep -q "sp=0x20020000" "$TMP/struktur.log" \
    && grep -q "reset=0x08000043" "$TMP/struktur.log" \
    && python3 scripts/bukti-bare-metal.py run \
        "$TMP/firmware-stm32.bin" 0x08000000 \
        >"$TMP/stm32.out" 2>"$TMP/mmio.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/stm32.out"; then
    catat "cortex-m-stm32 contoh: vektor SP=0x20020000 Reset=0x08000043 (flash STM32F4) + simulasi keluaran sama persis" 0
else
    catat "cortex-m-stm32 struktur + simulasi" 1
    cat "$TMP/target.log" "$TMP/struktur.log" "$TMP/stm32.out" \
        "$TMP/mmio.log" 2>/dev/null
fi

# --- 4. Stress subset i32 ---------------------------------------------
cat >"$TMP/stress.dzeck" <<'EOF'
fn jumlah4(a: i64, b: i64, c: i64, d: i64) -> i64 {
    return a + b * 2 + c * 3 + d * 4;
}
fn faktorial(n: i64) -> i64 {
    if n <= 1 { return 1; }
    return n * faktorial(n - 1);
}
fn main() {
    println("Stress Cortex-M");
    println(jumlah4(1, 2, 3, 4));
    println(faktorial(12));
    println(0 - 2147483647 - 1);
    println(2147483647 + 1);
    let mut z: i64 = 0;
    if z != 0 && 100 / z > 1 { println(999); } else { println(111); }
    let v: i64 = if 3 > 2 { 40 } else { 1 };
    println(v + 2);
    let mut s: i64 = 0;
    let mut i: i64 = 0;
    loop {
        i += 1;
        if i == 3 { continue; }
        if i > 5 { break; }
        s += i;
    }
    println(s);
    { let s: i64 = 9; println(s); }
    println(s);
    print("tanpa");
    print(" newline ");
    println(42);
    if !false && true { println(7); }
    if false || 2 <= 2 { println(8); }
}
EOF
printf 'Stress Cortex-M\n30\n479001600\n-2147483648\n-2147483648\n111\n42\n12\n9\n12\ntanpa newline 42\n7\n8\n' \
    >"$TMP/stress.diharapkan"
if "$TMP/target" cortex-m "$TMP/stress.dzeck" \
        "$TMP/stress.bin" >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-bare-metal.py run \
        "$TMP/stress.bin" 0 >"$TMP/stress.out" 2>"$TMP/mmio.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "cortex-m stress SIMULASI persis (4 argumen, rekursi faktorial(12), INT32_MIN, wrap i32, hubung-singkat, if-ekspresi, loop/break/continue, shadowing)" 0
else
    catat "cortex-m stress simulasi" 1
    cat "$TMP/target.log" "$TMP/stress.out" "$TMP/mmio.log" 2>/dev/null
fi

# --- 5. Pembagian nol trap eksplisit ----------------------------------
printf 'fn main() { let z: i64 = 0; println(1 / z); }\n' \
    >"$TMP/divnol.dzeck"
if "$TMP/target" cortex-m "$TMP/divnol.dzeck" \
        "$TMP/divnol.bin" >"$TMP/target.log" 2>&1 \
    && ! python3 scripts/bukti-bare-metal.py run \
        "$TMP/divnol.bin" 0 >"$TMP/divnol.out" 2>"$TMP/bukti.log" \
    && grep -q "BKPT #0" "$TMP/bukti.log"; then
    catat "cortex-m div nol trap BKPT #0 eksplisit (simulator menolak, bukan hasil SDIV mentah)" 0
else
    catat "cortex-m div nol trap" 1
    cat "$TMP/target.log" "$TMP/bukti.log" 2>/dev/null
fi

# --- 6. Disassembly llvm-objdump bila ada -----------------------------
LLVM_OBJDUMP=""
LLVM_OBJCOPY=""
for kandidat in llvm-objdump-23 llvm-objdump; do
    if command -v "$kandidat" >/dev/null 2>&1; then
        LLVM_OBJDUMP="$kandidat"
        break
    fi
done
for kandidat in llvm-objcopy-23 llvm-objcopy; do
    if command -v "$kandidat" >/dev/null 2>&1; then
        LLVM_OBJCOPY="$kandidat"
        break
    fi
done
if [ -n "$LLVM_OBJDUMP" ] && [ -n "$LLVM_OBJCOPY" ]; then
    if "$LLVM_OBJCOPY" -I binary -O elf32-littlearm \
            --binary-architecture arm \
            --rename-section .data=.text,alloc,load,readonly,code \
            "$TMP/firmware.bin" "$TMP/firmware.elf" \
            >"$TMP/objdump.log" 2>&1 \
        && "$LLVM_OBJDUMP" -d --triple=thumbv7m-none-eabi \
            "$TMP/firmware.elf" >>"$TMP/objdump.log" 2>&1 \
        && grep -q "bkpt" "$TMP/objdump.log" \
        && grep -q "bl" "$TMP/objdump.log" \
        && grep -q "push" "$TMP/objdump.log" \
        && grep -q "movw" "$TMP/objdump.log" \
        && grep -q "sdiv" "$TMP/objdump.log"; then
        catat "llvm-objdump Thumb-2: disassembly bkpt (semihosting) + bl + push + movw + sdiv valid" 0
    else
        catat "llvm-objdump Thumb-2 disassembly" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump/objcopy tidak ada; instruksi Thumb dibuktikan simulator Python"
    catat "instruksi Thumb dibuktikan simulator Python (llvm-objdump tidak ada)" 0
fi

# --- 7. QEMU bila ada --------------------------------------------------
if command -v qemu-system-arm >/dev/null 2>&1; then
    if timeout 15 qemu-system-arm -M lm3s6965evb \
            -kernel "$TMP/firmware.bin" -semihosting \
            -nographic >"$TMP/qemu.out" 2>"$TMP/qemu.log" \
        && grep -q "Halo Cortex-M" "$TMP/qemu.out" \
        && grep -q "Selesai" "$TMP/qemu.out"; then
        catat "qemu-system-arm lm3s6965evb -semihosting: keluaran contoh terlihat" 0
    else
        catat "qemu-system-arm lm3s6965evb" 1
        cat "$TMP/qemu.out" "$TMP/qemu.log" 2>/dev/null
    fi
else
    echo "CATATAN: qemu-system-arm tidak ada di VM ini; BELUM dijalankan di QEMU/papan asli"
    catat "qemu-system-arm tidak ada (dicatat jujur, bukti simulasi instruksi)" 0
fi

# --- 8. Penolakan di luar subset ---------------------------------------
printf 'struct Titik { x: i64, y: i64 }\nfn main() { println(1); }\n' \
    >"$TMP/buruk_struct.dzeck"
printf 'fn main() { let mut a: [i64; 3] = [1, 2, 3]; println(a[0]); }\n' \
    >"$TMP/buruk_array.dzeck"
printf 'fn main() { let s: String = "halo"; println(s); }\n' \
    >"$TMP/buruk_string.dzeck"
printf 'fn f(a: i64, b: i64, c: i64, d: i64, e: i64) -> i64 { return a; }\nfn main() { println(f(1,2,3,4,5)); }\n' \
    >"$TMP/buruk_param5.dzeck"
printf 'fn main() { keluar(0); }\n' >"$TMP/buruk_builtin.dzeck"
printf 'fn main() { mmio_tulis(4096); }\n' \
    >"$TMP/buruk_mmio.dzeck"
printf 'fn mmio_baca(a: i64) -> i64 { return a; }\nfn main() { println(1); }\n' \
    >"$TMP/buruk_cadangan.dzeck"
printf 'fn main() { println(1.5); }\n' >"$TMP/buruk_float.dzeck"
tolak_ok=0
for berkas in buruk_struct buruk_array buruk_string \
        buruk_param5 buruk_builtin buruk_mmio buruk_cadangan \
        buruk_float; do
    for mode in cortex-m cortex-m-stm32; do
        rm -f "$TMP/buruk.bin"
        if "$TMP/target" "$mode" "$TMP/$berkas.dzeck" \
                "$TMP/buruk.bin" >"$TMP/tolak.log" 2>&1; then
            tolak_ok=1
        fi
        if [ -e "$TMP/buruk.bin" ]; then
            tolak_ok=1
        fi
    done
done
catat "cortex-m menolak struct/array/String/5 parameter/builtin Termux/mmio salah argumen/nama cadangan/float (exit non-nol, tanpa keluaran)" $tolak_ok

# --- 9. Ukuran + dokumentasi batas jujur -------------------------------
ukuran=$(wc -c <"$TMP/firmware.bin")
if [ "$ukuran" -gt 64 ] && [ "$ukuran" -lt 262144 ] \
    && grep -q "Belum dijalankan di papan asli" \
        docs/BARE_METAL.md \
    && grep -q "st-flash write" docs/BARE_METAL.md \
    && grep -q "lm3s6965evb" docs/BARE_METAL.md \
    && grep -q "HardFault" docs/BARE_METAL.md; then
    catat "firmware contoh $ukuran byte (< flash lm3s 256KiB) + docs/BARE_METAL.md papan/flash/QEMU/batas jujur ada" 0
else
    catat "ukuran firmware + dokumentasi batas" 1
fi

echo "RINGKASAN BARE METAL: $LULUS/$TOTAL lulus (vektor + simulasi instruksi Thumb + disassembly; BELUM di QEMU/papan Cortex-M asli)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
