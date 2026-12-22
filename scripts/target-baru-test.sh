#!/bin/sh
# Tes target baru DZECK fase 75-77: mode riscv-exe,
# linux-musl-exe, freebsd-exe, openbsd-exe tools/target.dzeck
# + paket Alpine packaging/alpine/build-apk.sh.
#
# Bukti (jujur soal batasnya, lihat
# docs/TARGET_RISCV_BSD_ALPINE.md):
# - riscv-exe: ELF RISC-V statis diperiksa file/readelf +
#   disassembly ecall/jal/auipc llvm-objdump bila ada;
#   semantik SIMULASI instruksi subset encoder
#   (scripts/bukti-target-baru.py). BELUM di CPU/qemu RISC-V.
# - linux-musl-exe: ELF x86-64 statis tanpa libc DIEKSEKUSI
#   langsung di Linux ini (contoh + stress persis); karena
#   tanpa PT_INTERP ia juga jalan di Alpine/musl.
# - freebsd/openbsd-exe: struktur ELF/OSABI/note + disassembly
#   syscall + byte kode sama dengan linux-musl-exe kecuali
#   immediate syscall write/exit. BELUM di BSD asli; OpenBSD
#   modern kemungkinan memblokir syscall langsung
#   (pinsyscalls).
# - Alpine: .apk dibangun, dua segmen gzip + .PKGINFO/
#   datahash diperiksa, diekstrak, binary statis tanpa
#   PT_INTERP dijalankan di Linux ini. BELUM di Alpine asli,
#   tanpa tanda tangan.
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

# --- 2. Program contoh + stress (sama dengan target-native) ----------
printf 'Halo Native\n610\n70\n-42\n' >"$TMP/contoh.diharapkan"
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

# --- 3. riscv-exe: contoh + stress simulasi instruksi ----------------
if "$TMP/target" riscv-exe examples/target_native.dzeck \
        "$TMP/contoh-riscv" >"$TMP/target.log" 2>&1 \
    && file "$TMP/contoh-riscv" | grep -q "ELF 64-bit.*RISC-V" \
    && file "$TMP/contoh-riscv" | grep -q "statically linked" \
    && python3 scripts/bukti-target-baru.py riscv "$TMP/contoh-riscv" \
        >"$TMP/contoh.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out"; then
    catat "riscv-exe contoh ELF RISC-V statis, simulasi instruksi: Halo Native/fib(15)=610/70/-42" 0
else
    catat "riscv-exe contoh ELF RISC-V simulasi" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/contoh.out" 2>/dev/null
    file "$TMP/contoh-riscv" 2>/dev/null
fi

if "$TMP/target" riscv-exe "$TMP/stress.dzeck" "$TMP/stress-riscv" \
        >"$TMP/target.log" 2>&1 \
    && python3 scripts/bukti-target-baru.py riscv "$TMP/stress-riscv" \
        >"$TMP/stress.out" 2>"$TMP/bukti.log" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out" \
    && readelf -h "$TMP/stress-riscv" >"$TMP/readelf.log" 2>&1 \
    && grep -q "Machine:.*RISC-V" "$TMP/readelf.log" \
    && grep -q "Entry point address:" "$TMP/readelf.log" \
    && readelf -l "$TMP/stress-riscv" >>"$TMP/readelf.log" 2>&1 \
    && grep -q "LOAD" "$TMP/readelf.log" \
    && ! grep -q "INTERP" "$TMP/readelf.log"; then
    catat "riscv-exe stress (8 argumen, struct/array, INT64_MIN) simulasi persis + readelf RISC-V/entry/PT_LOAD tanpa INTERP" 0
else
    catat "riscv-exe stress simulasi + readelf" 1
    cat "$TMP/target.log" "$TMP/bukti.log" "$TMP/stress.out" \
        "$TMP/readelf.log" 2>/dev/null
fi

if [ -n "$LLVM_OBJDUMP" ]; then
    if "$LLVM_OBJDUMP" -d --triple=riscv64 "$TMP/stress-riscv" \
            >"$TMP/objdump.log" 2>&1 \
        && grep -q "ecall" "$TMP/objdump.log" \
        && grep -q "jal" "$TMP/objdump.log" \
        && grep -q "auipc" "$TMP/objdump.log"; then
        catat "llvm-objdump RISC-V: disassembly ecall (syscall) + jal + auipc string" 0
    else
        catat "llvm-objdump RISC-V disassembly ecall/jal/auipc" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump tidak ada; instruksi RISC-V dibuktikan simulator Python"
    catat "instruksi RISC-V dibuktikan simulator Python (llvm-objdump tidak ada)" 0
fi

printf 'fn main() { let z: i64 = 0; println(1 / z); }\n' \
    >"$TMP/divnol.dzeck"
if "$TMP/target" riscv-exe "$TMP/divnol.dzeck" "$TMP/divnol-riscv" \
        >"$TMP/target.log" 2>&1 \
    && ! python3 scripts/bukti-target-baru.py riscv \
        "$TMP/divnol-riscv" >"$TMP/divnol.out" 2>"$TMP/bukti.log" \
    && grep -q "ebreak" "$TMP/bukti.log"; then
    catat "riscv-exe div nol trap ebreak eksplisit (simulator menolak, bukan hasil -1 RISC-V mentah)" 0
else
    catat "riscv-exe div nol trap ebreak" 1
    cat "$TMP/target.log" "$TMP/bukti.log" 2>/dev/null
fi

# --- 4. linux-musl-exe: dieksekusi langsung di Linux -----------------
if "$TMP/target" linux-musl-exe examples/target_native.dzeck \
        "$TMP/contoh-musl" >"$TMP/target.log" 2>&1 \
    && file "$TMP/contoh-musl" | grep -q "ELF 64-bit.*x86-64" \
    && file "$TMP/contoh-musl" | grep -q "statically linked" \
    && "$TMP/contoh-musl" >"$TMP/contoh.out" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out" \
    && readelf -l "$TMP/contoh-musl" >"$TMP/readelf.log" 2>&1 \
    && ! grep -q "INTERP" "$TMP/readelf.log"; then
    catat "linux-musl-exe contoh statis tanpa libc DIEKSEKUSI di Linux: Halo Native/610/70/-42, tanpa PT_INTERP" 0
else
    catat "linux-musl-exe contoh eksekusi Linux" 1
    cat "$TMP/target.log" "$TMP/contoh.out" "$TMP/readelf.log" 2>/dev/null
    file "$TMP/contoh-musl" 2>/dev/null
fi

if "$TMP/target" linux-musl-exe "$TMP/stress.dzeck" "$TMP/stress-musl" \
        >"$TMP/target.log" 2>&1 \
    && "$TMP/stress-musl" >"$TMP/stress.out" \
    && cmp -s "$TMP/stress.diharapkan" "$TMP/stress.out"; then
    catat "linux-musl-exe stress DIEKSEKUSI di Linux persis (8+ argumen tumpukan, struct/array, INT64_MIN)" 0
else
    catat "linux-musl-exe stress eksekusi Linux" 1
    cat "$TMP/target.log" "$TMP/stress.out" 2>/dev/null
fi

# --- 5. freebsd/openbsd-exe: struktur + kode = musl kecuali syscall --
for os in freebsd openbsd; do
    if "$TMP/target" "$os-exe" examples/target_native.dzeck \
            "$TMP/contoh-$os" >"$TMP/target.log" 2>&1 \
        && "$TMP/target" "$os-exe" "$TMP/stress.dzeck" \
            "$TMP/stress-$os" >>"$TMP/target.log" 2>&1 \
        && python3 scripts/bukti-target-baru.py bsd-compare \
            "$TMP/contoh-$os" "$TMP/contoh-musl" \
            >"$TMP/bukti.log" 2>&1 \
        && python3 scripts/bukti-target-baru.py bsd-compare \
            "$TMP/stress-$os" "$TMP/stress-musl" \
            >>"$TMP/bukti.log" 2>&1 \
        && grep -qi "$os" "$TMP/bukti.log"; then
        catat "$os-exe contoh+stress ELF/OSABI statis, kode sama linux-musl-exe kecuali immediate syscall write=4/exit=1" 0
    else
        catat "$os-exe struktur + bsd-compare" 1
        cat "$TMP/target.log" "$TMP/bukti.log" 2>/dev/null
        file "$TMP/contoh-$os" 2>/dev/null
    fi
done

if file "$TMP/contoh-freebsd" | grep -q "FreeBSD" \
    && file "$TMP/contoh-openbsd" | grep -q "OpenBSD" \
    && readelf -l "$TMP/contoh-freebsd" >"$TMP/readelf.log" 2>&1 \
    && grep -q "NOTE" "$TMP/readelf.log" \
    && ! grep -q "INTERP" "$TMP/readelf.log"; then
    catat "file/readelf: FreeBSD (PT_NOTE ABI tag) + OpenBSD dikenali, tanpa PT_INTERP" 0
else
    catat "file/readelf FreeBSD/OpenBSD" 1
    file "$TMP/contoh-freebsd" "$TMP/contoh-openbsd" 2>/dev/null
    cat "$TMP/readelf.log" 2>/dev/null
fi

if [ -n "$LLVM_OBJDUMP" ]; then
    if "$LLVM_OBJDUMP" -d "$TMP/stress-freebsd" \
            >"$TMP/objdump.log" 2>&1 \
        && grep -q "syscall" "$TMP/objdump.log"; then
        catat "llvm-objdump x86-64 BSD: disassembly instruksi syscall write/exit" 0
    else
        catat "llvm-objdump BSD syscall" 1
        cat "$TMP/objdump.log" 2>/dev/null
    fi
else
    echo "CATATAN: llvm-objdump tidak ada; syscall BSD dibuktikan bsd-compare"
    catat "syscall BSD dibuktikan bsd-compare (llvm-objdump tidak ada)" 0
fi

# --- 6. Penolakan di luar subset mode baru ---------------------------
printf 'fn main() { let mut a = [1, 2, 3]; let i: i64 = 1; println(a[i]); }\n' \
    >"$TMP/buruk_dinamis.dzeck"
printf 'fn main() { println(1.5); }\n' >"$TMP/buruk_float.dzeck"
printf 'fn f(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64, i: i64) -> i64 { return a; }\nfn main() { println(f(1,2,3,4,5,6,7,8,9)); }\n' \
    >"$TMP/buruk_param9.dzeck"
printf 'fn main() { keluar(0); }\n' >"$TMP/buruk_builtin.dzeck"
tolak_ok=0
for berkas in buruk_dinamis buruk_float buruk_builtin; do
    for mode in riscv-exe freebsd-exe openbsd-exe linux-musl-exe; do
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
rm -f "$TMP/buruk.out"
if "$TMP/target" riscv-exe "$TMP/buruk_param9.dzeck" \
        "$TMP/buruk.out" >"$TMP/tolak.log" 2>&1; then
    tolak_ok=1
fi
if [ -e "$TMP/buruk.out" ]; then
    tolak_ok=1
fi
if "$TMP/target" mode-ngawur examples/target_native.dzeck \
        "$TMP/buruk.out" >"$TMP/tolak.log" 2>&1; then
    tolak_ok=1
fi
catat "mode baru menolak indeks dinamis/float/builtin Termux + riscv 9 parameter + mode tak dikenal (exit non-nol, tanpa keluaran)" $tolak_ok

# --- 7. Paket Alpine .apk --------------------------------------------
mkdir -p "$TMP/apk-out" "$TMP/apk-ekstrak"
if sh packaging/alpine/build-apk.sh "$TMP/apk-out" \
        >"$TMP/apk.log" 2>&1 \
    && ls "$TMP"/apk-out/dzeck-*-r0.apk >/dev/null 2>&1; then
    APK="$(ls "$TMP"/apk-out/dzeck-*-r0.apk | head -1)"
    catat "packaging/alpine/build-apk.sh membangun $(basename "$APK") rantai statis" 0
else
    catat "packaging/alpine/build-apk.sh membangun .apk" 1
    cat "$TMP/apk.log" 2>/dev/null
    APK=""
fi

if [ -n "$APK" ] && python3 - "$APK" "$TMP" <<'PYEOF' \
        >"$TMP/apk-cek.log" 2>&1
import hashlib, io, sys, tarfile, zlib
apk, tmp = sys.argv[1], sys.argv[2]
data = open(apk, "rb").read()
d = zlib.decompressobj(31)
control_tar = d.decompress(data)
data_gz = d.unused_data
assert data_gz, "segmen data .apk kosong"
data_tar = zlib.decompress(data_gz, 31)
with tarfile.open(fileobj=io.BytesIO(control_tar)) as t:
    pkginfo = t.extractfile(".PKGINFO").read().decode()
for kunci in ("pkgname = dzeck", "arch = x86_64", "license = MIT",
              "datahash = " + hashlib.sha256(data_gz).hexdigest()):
    assert kunci in pkginfo, f".PKGINFO tanpa {kunci!r}"
with tarfile.open(fileobj=io.BytesIO(data_tar)) as t:
    nama = t.getnames()
    for wajib in ("./usr/bin/dzeckc-dzeck", "./usr/bin/asm-dzeck",
                  "./usr/bin/link-dzeck", "./usr/bin/dzeck-target",
                  "./usr/bin/dzeckc", "./usr/bin/dzeck-halo-statis"):
        assert wajib in nama, f"data .apk tanpa {wajib}"
    t.extractall(tmp + "/apk-ekstrak")
print("apk: control .PKGINFO+datahash cocok, data berisi rantai statis")
PYEOF
then
    catat ".apk dua segmen gzip: .PKGINFO (pkgname/arch/license) + datahash cocok + isi rantai" 0
else
    catat ".apk struktur segmen/.PKGINFO/datahash" 1
    cat "$TMP/apk-cek.log" 2>/dev/null
fi

BIN="$TMP/apk-ekstrak/usr/bin"
statis_ok=0
for b in dzeckc-dzeck asm-dzeck link-dzeck dzeck-target \
        dzeck-halo-statis; do
    if ! file "$BIN/$b" 2>/dev/null | grep -q "statically linked"; then
        statis_ok=1
    fi
    if readelf -l "$BIN/$b" 2>/dev/null | grep -q "INTERP"; then
        statis_ok=1
    fi
done
catat "binary .apk statis tanpa PT_INTERP (jalan Alpine/musl maupun glibc)" $statis_ok

if "$BIN/dzeck-halo-statis" >"$TMP/halo.out" 2>"$TMP/halo.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/halo.out" \
    && "$BIN/dzeckc-dzeck" examples/hello.dzeck "$TMP/hello.s" \
        >"$TMP/hello.log" 2>&1 \
    && "$BIN/asm-dzeck" "$TMP/hello.s" "$TMP/hello.o" \
        >>"$TMP/hello.log" 2>&1 \
    && file "$TMP/hello.o" | grep -q "ELF 64-bit.*x86-64"; then
    catat "hasil ekstrak .apk jalan di Linux: dzeck-halo-statis persis + rantai statis dzeckc/asm hasilkan .o x86-64" 0
else
    catat "hasil ekstrak .apk jalan di Linux" 1
    cat "$TMP/halo.log" "$TMP/halo.out" "$TMP/hello.log" 2>/dev/null
fi

if grep -q "^pkgname=dzeck" packaging/alpine/APKBUILD \
    && grep -q 'arch="x86_64"' packaging/alpine/APKBUILD \
    && grep -q "linux-musl-exe" packaging/alpine/APKBUILD \
    && grep -q "diuji di Alpine asli" \
        packaging/alpine/README.md \
    && grep -q "pinsyscalls" docs/TARGET_RISCV_BSD_ALPINE.md; then
    catat "APKBUILD kerangka abuild + dokumentasi batas Alpine/BSD jujur ada" 0
else
    catat "APKBUILD + dokumentasi batas" 1
fi

echo "RINGKASAN TARGET BARU: $LULUS/$TOTAL lulus (riscv simulasi instruksi, linux-musl-exe + .apk statis dieksekusi Linux, BSD struktur+kode; BELUM di RISC-V/Alpine/BSD asli)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
