#!/bin/sh
# Tes jalur Termux aarch64 DZECK: builtin syscall ARM64
# (socket/bind/listen/accept4/read/write/close, termios,
# tidur, argumen, buffer BSS), indeks array dinamis,
# contoh halo/website/ular/interpreter menjadi ELF
# AArch64 statis, dan paket .deb aarch64 nyata.
#
# Bukti (jujur): binary diperiksa file/readelf (ELF
# AArch64, PT_LOAD R+X + RW BSS, tanpa PT_INTERP) dan
# DISIMULASI instruksi per instruksi dengan syscall
# diteruskan ke host (website sungguhan melayani curl
# lewat soket host; ular/interpreter membaca stdin/
# berkas host). BELUM dijalankan di CPU ARM/Termux asli
# (tidak ada qemu-aarch64/perangkat di lingkungan ini).
set -u
cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
WEB_PID=""
trap 'rm -rf "$TMP"; [ -n "$WEB_PID" ] && kill "$WEB_PID" 2>/dev/null' EXIT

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

# --- 1. Alat target + empat binary contoh ---------------------------
sh scripts/rantai-dzeck.sh tools/target.dzeck "$TMP/target" \
    >"$TMP/bangun.log" 2>&1
catat "tools/target.dzeck terbangun rantai DZECK dari bibit" $?

bangun_ok=0
for nama in halo website ular interpreter; do
    "$TMP/target" arm64-exe "examples/termux/$nama.dzeck" \
        "$TMP/dzeck-$nama" >"$TMP/target.log" 2>&1 || bangun_ok=1
done
catat "examples/termux halo/website/ular/interpreter menjadi arm64-exe" $bangun_ok

elf_ok=0
for nama in halo website ular interpreter; do
    file "$TMP/dzeck-$nama" | grep -q "ELF 64-bit.*ARM aarch64" \
        || elf_ok=1
    readelf -h "$TMP/dzeck-$nama" 2>/dev/null \
        | grep -q "Machine:.*AArch64" || elf_ok=1
    readelf -l "$TMP/dzeck-$nama" >"$TMP/readelf.log" 2>&1 || elf_ok=1
    grep -q "INTERP" "$TMP/readelf.log" && elf_ok=1
    # PT_LOAD RW BSS 256KiB (0x40000) untuk buffer global.
    grep -q "0x0000000000040000" "$TMP/readelf.log" || elf_ok=1
done
catat "keempat binary ELF AArch64 statis (file/readelf, PT_LOAD RW BSS, tanpa INTERP)" $elf_ok

# --- 2. Halo + builtin/indeks dinamis simulasi ----------------------
printf 'Halo dari DZECK di Termux aarch64!\nfib(20) = 6765\nargumen: 0\nCoba juga: dzeck-website, dzeck-ular, dzeck-jalankan\n' \
    >"$TMP/halo.diharapkan"
if python3 scripts/bukti-target-native.py arm "$TMP/dzeck-halo" \
        >"$TMP/halo.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/halo.diharapkan" "$TMP/halo.out"; then
    catat "dzeck-halo simulasi persis (Halo/fib(20)=6765)" 0
else
    catat "dzeck-halo simulasi" 1
    cat "$TMP/sim.log" "$TMP/halo.out" 2>/dev/null
fi

cat >"$TMP/builtin.dzeck" <<'EOF'
fn main() {
    let mut a: [i64; 5] = [10, 20, 30, 40, 50];
    let mut i: i64 = 0;
    let mut total: i64 = 0;
    while i < 5 { a[i] += i; total += a[i]; i += 1; }
    println(total);
    println(arg_jumlah());
    println(arg_panjang(1));
    println(arg_byte(1, 0));
    tulis_teks(1, "teks-fd\n");
    atur_byte_buf(0, 65);
    atur_byte_buf(1, 66);
    atur_byte_buf(2, 10);
    tulis_buf(1, 0, 3);
    simpan64_buf(100, 123456789);
    println(muat64_buf(100));
    println(ukuran_buf());
    tidur_ms(1);
    let fd: i64 = buka_arg(2);
    let n: i64 = baca(fd, 1000, 100);
    tulis_buf(1, 1000, n);
    tutup(fd);
    println(baca_byte(0));
}
EOF
printf 'isi berkas\n' >"$TMP/isi.txt"
printf '160\n3\n4\n104\nteks-fd\nAB\n123456789\n258048\nisi berkas\n90\n' \
    >"$TMP/builtin.diharapkan"
if "$TMP/target" arm64-exe "$TMP/builtin.dzeck" "$TMP/builtin" \
        >"$TMP/target.log" 2>&1 \
    && printf 'Z' | python3 scripts/bukti-target-native.py arm \
        "$TMP/builtin" halo "$TMP/isi.txt" \
        >"$TMP/builtin.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/builtin.diharapkan" "$TMP/builtin.out"; then
    catat "builtin arm64-exe simulasi: indeks dinamis/argumen/tulis_teks/buffer BSS/buka+baca+tutup berkas/baca_byte/tidur_ms" 0
else
    catat "builtin arm64-exe simulasi" 1
    cat "$TMP/target.log" "$TMP/sim.log" "$TMP/builtin.out" 2>/dev/null
fi

# Penolakan: builtin + indeks dinamis di mode lain.
tolak_ok=0
for mode in windows-exe macos-exe wasm arm64; do
    rm -f "$TMP/tolak.out"
    if "$TMP/target" "$mode" "$TMP/builtin.dzeck" "$TMP/tolak.out" \
            >"$TMP/tolak.log" 2>&1; then
        tolak_ok=1
    fi
    [ -e "$TMP/tolak.out" ] && tolak_ok=1
done
catat "builtin Termux/indeks dinamis ditolak mode windows/macos/wasm/arm64-asm (exit non-nol, tanpa keluaran)" $tolak_ok

# --- 3. Website simulasi melayani curl sungguhan --------------------
PORT=18099
python3 scripts/bukti-target-native.py arm "$TMP/dzeck-website" \
    "$PORT" >"$TMP/web.log" 2>"$TMP/web.err" &
WEB_PID=$!
web_ok=1
i=0
while [ $i -lt 50 ]; do
    if curl -s -o "$TMP/index.html" "http://127.0.0.1:$PORT/" \
            2>/dev/null; then
        web_ok=0
        break
    fi
    i=$((i + 1))
    sleep 0.2
done
if [ $web_ok -eq 0 ]; then
    grep -q "Halo dari DZECK di Termux aarch64" "$TMP/index.html" \
        || web_ok=1
    curl -s "http://127.0.0.1:$PORT/api/halo" >"$TMP/api.json" \
        || web_ok=1
    grep -q '"target":"termux-aarch64"' "$TMP/api.json" || web_ok=1
    kode=$(curl -s -o "$TMP/tentang.html" -w '%{http_code}' \
        "http://127.0.0.1:$PORT/tentang")
    [ "$kode" = "200" ] || web_ok=1
    grep -q "Tentang DZECK" "$TMP/tentang.html" || web_ok=1
    kode=$(curl -s -o /dev/null -w '%{http_code}' \
        "http://127.0.0.1:$PORT/tidak-ada")
    [ "$kode" = "404" ] || web_ok=1
    grep -q "DZECK website di http://localhost:$PORT" "$TMP/web.log" \
        || web_ok=1
fi
kill "$WEB_PID" 2>/dev/null
wait "$WEB_PID" 2>/dev/null
WEB_PID=""
catat "dzeck-website simulasi socket/bind/listen/accept4 (bukan accept 202 yang diblokir seccomp Android) melayani curl /, /tentang, /api/halo, 404" $web_ok
[ $web_ok -ne 0 ] && cat "$TMP/web.log" "$TMP/web.err" 2>/dev/null

# --- 4. Ular demo + stdin q -----------------------------------------
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-ular" --demo >"$TMP/ular.out" 2>"$TMP/sim.log" \
    && grep -q "Demo selesai. Skor: 50 Langkah: 80" "$TMP/ular.out" \
    && grep -q "Ular DZECK" "$TMP/ular.out"; then
    catat "dzeck-ular --demo simulasi deterministik (makan 5x, Skor 50, 80 langkah)" 0
else
    catat "dzeck-ular --demo simulasi" 1
    cat "$TMP/sim.log" 2>/dev/null
    tail -n 5 "$TMP/ular.out" 2>/dev/null
fi

if printf 'q' | timeout 30 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-ular" >"$TMP/ular-q.out" 2>"$TMP/sim.log" \
    && grep -q "Skor akhir: 0" "$TMP/ular-q.out"; then
    catat "dzeck-ular interaktif simulasi: baca stdin q, termios ioctl, keluar bersih" 0
else
    catat "dzeck-ular stdin q simulasi" 1
    cat "$TMP/sim.log" 2>/dev/null
fi

# --- 5. Interpreter subset ------------------------------------------
printf 'Halo dari interpreter DZECK!\nfib(10) = 55\njumlah 1..=10 = 55\npangkat dua pertama >= 100: 128\nsemua benar\n' \
    >"$TMP/contoh.diharapkan"
if timeout 120 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" examples/termux/contoh.dzeck \
        >"$TMP/contoh.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/contoh.diharapkan" "$TMP/contoh.out"; then
    catat "dzeck-jalankan contoh.dzeck simulasi persis (fn rekursi/for/while/if/println)" 0
else
    catat "dzeck-jalankan contoh.dzeck simulasi" 1
    cat "$TMP/sim.log" "$TMP/contoh.out" 2>/dev/null
fi

cat >"$TMP/tepi.dzeck" <<'EOF'
fn nilai(x: i64) -> i64 {
    if x < 0 { return 0 - 1; }
    else if x == 0 { return 0; }
    else { return 2; }
}
println(nilai(0 - 5));
println(nilai(0));
println(nilai(50));
let mut i: i64 = 0;
let mut t: i64 = 0;
while true {
    i += 1;
    if i % 2 == 0 { continue; }
    if i > 9 { break; }
    t += i;
}
println(t);
let z: i64 = 0;
if z != 0 && 100 / z > 1 { println(999); } else { println(111); }
EOF
printf -- '-1\n0\n2\n25\n111\n' >"$TMP/tepi.diharapkan"
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/tepi.dzeck" \
        >"$TMP/tepi.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/tepi.diharapkan" "$TMP/tepi.out"; then
    catat "interpreter else-if/while/break/continue/hubungsingkat/tanpa-main persis" 0
else
    catat "interpreter uji tepi" 1
    cat "$TMP/sim.log" "$TMP/tepi.out" 2>/dev/null
fi

printf 'Halo, DZECK!\n12\n1\n1\nTermux aarch64\nskor=81\n[10, 2, 3, 4]\n4\n4\n-1\n15\nAni\nBudi\n1\nSiswa { nama: Citra, nilai: 80 }\nCitra\nlulus: Citra\nhijau\n25\n25\n43\nab\n' \
    >"$TMP/contoh2.diharapkan"
if timeout 120 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" examples/termux/contoh2.dzeck \
        >"$TMP/contoh2.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/contoh2.diharapkan" "$TMP/contoh2.out"; then
    catat "dzeck-jalankan contoh2.dzeck persis (String/Vec/struct/enum/impl/modul inline/match/for-in)" 0
else
    catat "dzeck-jalankan contoh2.dzeck" 1
    cat "$TMP/sim.log" "$TMP/contoh2.out" 2>/dev/null
fi

cat >"$TMP/tepi2.dzeck" <<'EOF'
struct Kotak { isi: Vec<String> }
enum Hasil { Ok(i64, String), Gagal }
fn main() {
    let mut k: Kotak = Kotak { isi: ["a", "b"] };
    k.isi.push("c");
    k.isi[0] += "z";
    println(k.isi);
    println(k.clone().isi.len());
    let h: Hasil = Hasil::Ok(7, "tujuh");
    println(h);
    let teks: String = match h {
        Hasil::Ok(n, kata) => kata + "=" + to_string(n),
        Hasil::Gagal => "gagal",
        _ => "lain",
    };
    println(teks);
    let mut v: Vec<i64> = [5, 6, 7];
    v.insert(1, 99);
    println(v.remove(0));
    println(v);
    v.set(0, 1);
    println(v.contains(7));
    println("abc" < "abd");
    println(String::new().is_empty());
}
EOF
printf '[az, b, c]\n3\nOk(7, tujuh)\ntujuh=7\n5\n[99, 6, 7]\n1\n1\n1\n' \
    >"$TMP/tepi2.diharapkan"
if timeout 120 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/tepi2.dzeck" \
        >"$TMP/tepi2.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/tepi2.diharapkan" "$TMP/tepi2.out"; then
    catat "interpreter field Vec/payload ganda/insert/remove/set/banding String persis" 0
else
    catat "interpreter uji tepi 2" 1
    cat "$TMP/sim.log" "$TMP/tepi2.out" 2>/dev/null
fi

printf 'fn main() { let v: Vec<i64> = [1]; println(v[5]); }\n' >"$TMP/rusak2.dzeck"
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/rusak2.dzeck" \
        >"$TMP/rusak2.out" 2>"$TMP/rusak2.err"; then
    catat "interpreter menolak indeks Vec di luar batas (exit non-nol)" 1
else
    catat "interpreter menolak indeks Vec di luar batas (exit non-nol)" 0
fi


printf '42\n123\n142\n81\n49\n42\n1023\n81\n155.64\n3\n10\n1.5\n9.5\n12\n1024\n2.5\nparse gagal\npi kira-kira 3.14\n7.5\n95\n2\nada Budi\n1\n-1\ntidak kosong\n42\nDZECK\nTrofi\n123\n8\n83\n31\n' \
    >"$TMP/contoh3.diharapkan"
if timeout 120 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" examples/termux/contoh3.dzeck \
        >"$TMP/contoh3.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/contoh3.diharapkan" "$TMP/contoh3.out"; then
    catat "dzeck-jalankan contoh3.dzeck persis (closure/float/Map/generik)" 0
else
    catat "dzeck-jalankan contoh3.dzeck" 1
    cat "$TMP/sim.log" "$TMP/contoh3.out" 2>/dev/null
fi

cat >"$TMP/tepi3.dzeck" <<'EOF'
type Skor = Map<String, i64>;
struct Kotak<T> { isi: T }
struct Mesin { f: fn(i64) -> i64 }
fn identitas<T>(x: T) -> T { return x; }
fn sapa_generik<T>(x: T) where T: Clone { println(x); }
fn main() {
    let mut n: i64 = 0;
    let naik = || { n += 1; return n; };
    println(naik());
    println(naik());
    let faktorial = |x| {
        if x <= 1 { return 1; }
        return x * faktorial(x - 1);
    };
    println(faktorial(5));
    let basis: i64 = 10;
    let geser = move |x| x + basis;
    println(geser(5));
    let v: Vec<i64> = [1, 2, 3, 4];
    println(v.map(|x| x * x));
    println(v.filter(|x| x % 2 == 0));
    let fs: Vec<fn(i64) -> i64> = [|x| x + 1, |x| x + 2];
    println(fs[1](40));
    let m: Mesin = Mesin { f: |x| x + 3 };
    println(m.f(4));
    let mut skor: Skor = Map::new();
    println(skor.insert("Ani", 90).unwrap_or(-1));
    println(skor.insert("Ani", 95).unwrap_or(-1));
    skor["Budi"] = 60;
    skor["Ani"] += 5;
    println(skor["Ani"]);
    println(skor.keys());
    println(skor.values());
    println(skor.remove("Budi").unwrap_or(-1));
    skor.clear();
    println(skor.len());
    println(skor);
    let mut nama: Map<i64, String> = Map::new();
    nama.insert(1, "satu");
    println(nama.get(1).unwrap_or("?"));
    println(-2.5);
    println(1 + 2.5);
    println(10.0 / 4);
    println(0.1 + 0.2);
    println(abs_f64(0.0 - 3.5));
    println(floor_f64(2.75));
    println(ceil_f64(2.25));
    println(to_string(4.0));
    if 2.5 > 2 { println("float besar"); }
    println(identitas::<i64>(5));
    let k: Kotak<String> = Kotak::<String> { isi: "x" };
    println(k.isi);
    sapa_generik("halo");
}
EOF
printf '1\n2\n120\n15\n[1, 4, 9, 16]\n[2, 4]\n42\n7\n-1\n90\n100\n[Ani, Budi]\n[100, 60]\n60\n0\n{}\nsatu\n-2.5\n3.5\n2.5\n0.3\n3.5\n2\n3\n4\nfloat besar\n5\nx\nhalo\n' \
    >"$TMP/tepi3.diharapkan"
if timeout 120 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/tepi3.dzeck" \
        >"$TMP/tepi3.out" 2>"$TMP/sim.log" \
    && cmp -s "$TMP/tepi3.diharapkan" "$TMP/tepi3.out"; then
    catat "interpreter closure counter/rekursif/map/filter, Map indeks/keys/values, float promosi, generik where/turbofish/type-alias persis" 0
else
    catat "interpreter uji tepi 3" 1
    cat "$TMP/sim.log" "$TMP/tepi3.out" 2>/dev/null
fi

printf 'fn main() { let f = |x| x + 1; println(f(1, 2)); }\n' >"$TMP/rusak3.dzeck"
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/rusak3.dzeck" \
        >"$TMP/rusak3.out" 2>"$TMP/rusak3.err"; then
    catat "interpreter menolak closure jumlah argumen salah (exit non-nol)" 1
else
    catat "interpreter menolak closure jumlah argumen salah (exit non-nol)" 0
fi

printf 'fn main() { let mut m: Map<String, i64> = Map::new(); m.insert(1.5, 1); }\n' >"$TMP/rusak4.dzeck"
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/rusak4.dzeck" \
        >"$TMP/rusak4.out" 2>"$TMP/rusak4.err"; then
    catat "interpreter menolak kunci Map float (exit non-nol)" 1
else
    catat "interpreter menolak kunci Map float (exit non-nol)" 0
fi

printf 'fn main() { println(1.0 / 0.0); }\n' >"$TMP/rusak5.dzeck"
if timeout 60 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/rusak5.dzeck" \
        >"$TMP/rusak5.out" 2>"$TMP/rusak5.err"; then
    catat "interpreter menolak bagi float nol (exit non-nol)" 1
else
    catat "interpreter menolak bagi float nol (exit non-nol)" 0
fi

printf 'fn main() { println(tidak_ada); }\n' >"$TMP/rusak.dzeck"
if timeout 30 python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-interpreter" "$TMP/rusak.dzeck" \
        >"$TMP/rusak.out" 2>"$TMP/rusak.err"; then
    catat "interpreter menolak variabel tak dikenal (exit non-nol)" 1
else
    catat "interpreter menolak variabel tak dikenal (exit non-nol)" 0
fi

# --- 6. Paket .deb aarch64 nyata ------------------------------------
if sh packaging/termux/build-aarch64-deb.sh "$TMP/dist" \
        >"$TMP/deb.log" 2>&1 \
    && [ -f "$TMP/dist/dzeck_2.2.3_aarch64.deb" ]; then
    catat "build-aarch64-deb.sh mereproduksi dzeck_2.2.3_aarch64.deb dari sumber" 0
else
    catat "build-aarch64-deb.sh" 1
    cat "$TMP/deb.log" 2>/dev/null
fi

DEB="$TMP/dist/dzeck_2.2.3_aarch64.deb"
deb_ok=0
ar t "$DEB" >"$TMP/ar.log" 2>&1 || deb_ok=1
grep -qx "debian-binary" "$TMP/ar.log" || deb_ok=1
grep -qx "control.tar.gz" "$TMP/ar.log" || deb_ok=1
grep -qx "data.tar.gz" "$TMP/ar.log" || deb_ok=1
[ "$(dpkg-deb -f "$DEB" Architecture 2>/dev/null)" = "aarch64" ] \
    || deb_ok=1
[ "$(dpkg-deb -f "$DEB" Version 2>/dev/null)" = "2.2.3" ] || deb_ok=1
dpkg-deb -f "$DEB" Description 2>/dev/null | grep -q "STRUKTUR" \
    && deb_ok=1
dpkg-deb -c "$DEB" >"$TMP/isi.log" 2>&1 || deb_ok=1
for jalur in \
    "data/data/com.termux/files/usr/bin/dzeck-halo" \
    "data/data/com.termux/files/usr/bin/dzeck-website" \
    "data/data/com.termux/files/usr/bin/dzeck-ular" \
    "data/data/com.termux/files/usr/bin/dzeck-jalankan" \
    "data/data/com.termux/files/usr/bin/dzeck-termux" \
    "data/data/com.termux/files/usr/share/dzeck/examples/termux/contoh.dzeck" \
    "data/data/com.termux/files/usr/share/dzeck/examples/termux/contoh2.dzeck" \
    "data/data/com.termux/files/usr/share/dzeck/examples/termux/contoh3.dzeck" \
    "data/data/com.termux/files/usr/share/doc/dzeck/TERMUX.md"; do
    grep -q "$jalur" "$TMP/isi.log" || deb_ok=1
done
mkdir -p "$TMP/ekstrak"
dpkg-deb -x "$DEB" "$TMP/ekstrak" 2>/dev/null || deb_ok=1
for b in dzeck-halo dzeck-website dzeck-ular dzeck-jalankan; do
    file "$TMP/ekstrak/data/data/com.termux/files/usr/bin/$b" \
        | grep -q "ELF 64-bit.*ARM aarch64" || deb_ok=1
    [ -x "$TMP/ekstrak/data/data/com.termux/files/usr/bin/$b" ] \
        || deb_ok=1
done
head -n 1 "$TMP/ekstrak/data/data/com.termux/files/usr/bin/dzeck-termux" \
    | grep -qx "#!/data/data/com.termux/files/usr/bin/sh" || deb_ok=1
catat ".deb: ar/control Architecture aarch64/isi prefix Termux/binary ELF aarch64 terekstrak, tanpa STRUKTUR" $deb_ok

# dzeck-termux bantuan jalan dengan sh biasa.
if PREFIX="$TMP/ekstrak/data/data/com.termux/files/usr" \
        sh packaging/termux/dzeck-termux.sh bantuan \
        >"$TMP/bantuan.out" 2>&1 \
    && grep -q "dzeck-website" "$TMP/bantuan.out" \
    && grep -q "dzeck-jalankan" "$TMP/bantuan.out"; then
    catat "dzeck-termux bantuan memuat perintah halo/website/ular/jalankan" 0
else
    catat "dzeck-termux bantuan" 1
fi

# --- 7. Dokumentasi persis ------------------------------------------
dok_ok=0
grep -q "pkg install ./dzeck_2.2.3_aarch64.deb" docs/TERMUX.md \
    || dok_ok=1
grep -q "dzeck-halo" docs/TERMUX.md || dok_ok=1
grep -q "http://localhost:8080" docs/TERMUX.md || dok_ok=1
grep -q "dzeck-ular" docs/TERMUX.md || dok_ok=1
grep -q "dzeck-termux bantuan" docs/TERMUX.md || dok_ok=1
grep -q "compiler penuh DZECK untuk ARM64 \*\*belum" docs/TERMUX.md \
    || dok_ok=1
grep -q "contoh3.dzeck" docs/TERMUX.md || dok_ok=1
grep -q "closure" docs/TERMUX.md || dok_ok=1
grep -q "fixed-point" docs/TERMUX.md || dok_ok=1
catat "docs/TERMUX.md: pkg install tanpa sudo + perintah persis + batas jujur compiler ARM64" $dok_ok

echo "RINGKASAN TERMUX: $LULUS/$TOTAL lulus (ELF aarch64 statis + simulasi instruksi/syscall host + .deb nyata; BELUM dijalankan di Termux/CPU ARM asli)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
