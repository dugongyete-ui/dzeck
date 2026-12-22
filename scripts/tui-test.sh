#!/bin/sh
# Tes Batch D GUI/game dasar DZECK: stdlib/tui.dzeck (layar
# alternatif, buffer sel + render diff, kotak/teks berwarna,
# ukuran terminal ioctl, mode mentah termios, tombol
# panah/WASD/q), stdlib/sdl.dzeck (binding SDL2 dlopen:
# jendela + renderer perangkat lunak + persegi/garis/titik
# + kejadian, dibuktikan headless SDL_VIDEODRIVER=dummy
# bila libSDL2 ada; bila tidak ada, jalur galatnya yang
# diuji dan dicatat jujur), examples/ular.dzeck (logika
# murni gerak/makan/belok/tabrak/skor, --demo deterministik,
# --uji, interaktif lewat pty), examples/jendela_sdl.dzeck.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, sesudah itu generasi-1 yang
# mengompilasi program tes.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
unset NO_COLOR CLICOLOR_FORCE COLUMNS LINES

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
ada() {
    grep -qxF "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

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

# --- 2. Contoh terbangun ----------------------------------------------
if rantai examples/ular.dzeck "$TMP/run/ular" \
        >"$TMP/ular.build.log" 2>&1; then
    catat "contoh: examples/ular.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/ular.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/ular.build.log"
fi
if rantai examples/jendela_sdl.dzeck "$TMP/run/jendela_sdl" \
        >"$TMP/sdl.build.log" 2>&1; then
    catat "contoh: examples/jendela_sdl.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/jendela_sdl.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/sdl.build.log"
fi
ULAR="$TMP/run/ular"
JENDELA="$TMP/run/jendela_sdl"

# --- 3. Probe unit tui/sdl murni ---------------------------------------
cat >"$TMP/unit.dzeck" <<'EOF_UNIT'
use stdlib::sdl;
use stdlib::tui;

fn tombol_dari(byte: Vec<i64>) -> String {
    return tui::nama_tombol(tui::urai_tombol(&byte));
}

fn tulis_i32(byte: &mut Vec<i64>, offset: i64, nilai: i64) {
    let mut v: i64 = nilai % 4294967296;
    if v < 0 { v = v + 4294967296; }
    byte[offset] = v % 256;
    byte[offset + 1] = (v / 256) % 256;
    byte[offset + 2] = (v / 65536) % 256;
    byte[offset + 3] = (v / 16777216) % 256;
}

fn kejadian(tipe: i64, a: i64, b: i64, c: i64)
        -> sdl::Kejadian {
    let mut byte: Vec<i64> = Vec::new();
    let mut i: i64 = 0;
    while i < 56 {
        byte.push(0);
        i = i + 1;
    }
    tulis_i32(&mut byte, 0, tipe);
    tulis_i32(&mut byte, 16, a);
    tulis_i32(&mut byte, 20, b);
    tulis_i32(&mut byte, 24, c);
    tulis_i32(&mut byte, 28, 0 - 7);
    return sdl::urai_kejadian(&byte);
}

fn main() {
    let argumen: Vec<String> = args();
    if argumen.len() > 1 && argumen[1] == "baca" {
        println("baca=" + tui::nama_tombol(tui::baca_tombol()));
        return;
    }
    if argumen.len() > 1 && argumen[1] == "ukuran" {
        let u: tui::Ukuran = tui::ukuran_terminal();
        println("ukuran=" + to_string(u.lebar) + "x"
            + to_string(u.tinggi));
        return;
    }

    // Urutan escape persis (diperiksa byte-nya oleh python).
    println("mulai=[" + tui::urutan_mulai() + "]");
    println("selesai=[" + tui::urutan_selesai() + "]");
    println("pindah=[" + tui::urutan_pindah(2, 3) + "]");
    println("pindah-neg=[" + tui::urutan_pindah(0 - 5, 0 - 1)
        + "]");
    println("teks-posisi=["
        + tui::teks_posisi(1, 0, "Hai", "1;32") + "]");
    println("teks-polos=["
        + tui::teks_posisi(0, 0, "Hai", "") + "]");

    // Kotak + teks berwarna pada posisi, teks polos persis.
    let mut layar: tui::Layar = tui::layar_baru(10, 4);
    layar.kotak(0, 0, 10, 4);
    layar.taruh_warna(2, 1, "Halo", "1;32");
    layar.taruh(2, 2, "DZECK");
    println("---kotak---");
    println(layar.teks());
    println("---akhir-kotak---");
    println("sel=" + layar.sel_di(0, 0) + layar.sel_di(9, 3)
        + layar.sel_di(2, 1));
    println("gaya=" + layar.gaya_di(2, 1) + "|"
        + layar.gaya_di(0, 0) + "|"
        + layar.gaya_di(99, 99));
    println("baris1=[" + layar.baris(1) + "]");
    println("baris-luar=[" + layar.baris(9) + "]");

    // Potong di tepi: x negatif dan melewati kanan.
    let mut potong: tui::Layar = tui::layar_baru(5, 1);
    potong.taruh(0 - 2, 0, "abcdef");
    println("potong-kiri=[" + potong.teks() + "]");
    potong.bersihkan();
    potong.taruh(3, 0, "abcdef");
    println("potong-kanan=[" + potong.teks() + "]");
    potong.taruh(0, 5, "tidak tampil");
    println("potong-baris=[" + potong.teks() + "]");

    // Kotak degenerat.
    let mut kecil: tui::Layar = tui::layar_baru(3, 3);
    kecil.kotak(0, 0, 1, 1);
    kecil.kotak(0, 1, 3, 1);
    kecil.kotak(2, 0, 1, 3);
    kecil.kotak(0, 0, 0, 3);
    println("---kecil---");
    println(kecil.teks());
    println("---akhir-kecil---");

    // Garis mendatar/tegak.
    let mut garis: tui::Layar = tui::layar_baru(5, 3);
    garis.garis_h(0, 0, 5, "=", "");
    garis.garis_v(0, 1, 2, "|", "31");
    println("---garis---");
    println(garis.teks());
    println("---akhir-garis---");
    println("garis-gaya=" + garis.gaya_di(0, 2));

    // Render diff: pertama penuh, kedua kosong, ubah satu
    // sel berwarna hanya sel itu yang keluar.
    let mut diff: tui::Layar = tui::layar_baru(3, 2);
    diff.taruh_warna(0, 0, "AB", "31");
    diff.taruh(2, 1, "C");
    println("render1=[" + diff.render() + "]");
    println("render2-kosong=" + to_string(diff.render() == ""));
    diff.taruh_warna(1, 0, "Z", "32");
    println("render3=[" + diff.render() + "]");
    println("render4-kosong=" + to_string(diff.render() == ""));
    diff.paksa_render_ulang();
    println("render-paksa-ada="
        + to_string(diff.render() != ""));

    // Ubah ukuran mempertahankan isi tumpang tindih.
    let mut ubah: tui::Layar = tui::layar_baru(4, 2);
    ubah.taruh(0, 0, "abcd");
    ubah.taruh(0, 1, "efgh");
    ubah.ubah_ukuran(3, 3);
    println("---ubah---");
    println(ubah.teks());
    println("---akhir-ubah---");
    println("ubah-render-ada=" + to_string(ubah.render() != ""));

    // Ukuran dijepit.
    let jepit: tui::Layar = tui::layar_baru(0, 0 - 3);
    println("jepit=" + to_string(jepit.lebar) + "x"
        + to_string(jepit.tinggi));

    // Tombol: panah CSI/SS3/berparameter, WASD, keluar, lain.
    println("t.panah=" + tombol_dari([27, 91, 65]) + ","
        + tombol_dari([27, 91, 66]) + ","
        + tombol_dari([27, 91, 67]) + ","
        + tombol_dari([27, 91, 68]));
    println("t.panah-ss3=" + tombol_dari([27, 79, 66]));
    println("t.panah-param=" + tombol_dari([27, 91, 49, 59, 53, 67]));
    println("t.wasd=" + tombol_dari([119]) + ","
        + tombol_dari([97]) + "," + tombol_dari([115]) + ","
        + tombol_dari([100]));
    println("t.wasd-besar=" + tombol_dari([87]) + ","
        + tombol_dari([65]) + "," + tombol_dari([83]) + ","
        + tombol_dari([68]));
    println("t.keluar=" + tombol_dari([113]) + ","
        + tombol_dari([81]) + "," + tombol_dari([27]) + ","
        + tombol_dari([3]));
    println("t.lain=" + tombol_dari([13]) + ","
        + tombol_dari([10]) + "," + tombol_dari([32]) + ","
        + tombol_dari([9]) + "," + tombol_dari([127]) + ","
        + tombol_dari([8]));
    let huruf_x: Vec<i64> = [120];
    println("t.huruf=" + tombol_dari(huruf_x.clone()) + ","
        + to_string(tui::urai_tombol(&huruf_x)));
    let kosong: Vec<i64> = Vec::new();
    println("t.kosong=" + tui::nama_tombol(
        tui::urai_tombol(&kosong)));
    println("t.shift-tab=" + tombol_dari([27, 91, 90]));
    println("t.tempel=" + tombol_dari([27, 91, 50, 48, 48, 126]));

    // Ukuran: winsize, cadangan env, TTY pipe.
    let ws: Vec<i64> = [24, 0, 80, 0, 0, 0, 0, 0];
    let u1: tui::Ukuran = tui::urai_winsize(&ws);
    println("winsize=" + to_string(u1.lebar) + "x"
        + to_string(u1.tinggi));
    let ws_nol: Vec<i64> = [0, 0, 0, 0];
    let u2: tui::Ukuran = tui::urai_winsize(&ws_nol);
    println("winsize-nol=" + to_string(u2.lebar) + "x"
        + to_string(u2.tinggi));
    let ws_kurang: Vec<i64> = [24, 0];
    let u3: tui::Ukuran = tui::urai_winsize(&ws_kurang);
    println("winsize-kurang=" + to_string(u3.lebar));
    let c1: tui::Ukuran = tui::ukuran_cadangan("111", "33");
    let c2: tui::Ukuran = tui::ukuran_cadangan("", "");
    let c3: tui::Ukuran = tui::ukuran_cadangan("ngawur", "-5");
    println("cadangan=" + to_string(c1.lebar) + "x"
        + to_string(c1.tinggi) + "," + to_string(c2.lebar)
        + "x" + to_string(c2.tinggi) + ","
        + to_string(c3.lebar) + "x" + to_string(c3.tinggi));
    println("tty=" + to_string(tui::stdin_tty()) + ","
        + to_string(tui::stdout_tty()));

    // Bit + termios mentah dari flag sintetis.
    println("bit=" + to_string(tui::bit_terpasang(10, 2))
        + "," + to_string(tui::bit_terpasang(10, 4)) + ","
        + to_string(tui::bit_pasang(10, 4)) + ","
        + to_string(tui::bit_pasang(14, 4)) + ","
        + to_string(tui::bit_bersihkan(14, 4)) + ","
        + to_string(tui::bit_bersihkan(10, 4)));
    // iflag=1331 (IGNBRK|BRKINT|INPCK|ISTRIP|ICRNL|IXON),
    // oflag=3 (OPOST|ONLCR) di buf[0]; cflag=416
    // (CREAD|CS7|PARENB), lflag=32795
    // (ISIG|ICANON|ECHO|ECHOE|IEXTEN) di buf[1];
    // VTIME=9, VMIN=7 di buf[2].
    let mut asli: Vec<i64> = Vec::new();
    asli.push(1331 + 3 * 4294967296);
    asli.push(416 + 32795 * 4294967296);
    asli.push(9 * 281474976710656 + 7 * 72057594037927936);
    let mut i: i64 = 0;
    while i < 13 {
        asli.push(0);
        i = i + 1;
    }
    let mentah: Vec<i64> = tui::termios_mentah(&asli);
    println("mentah0=" + to_string(mentah[0]));
    println("mentah1=" + to_string(mentah[1]));
    println("mentah2=" + to_string(mentah[2]));
    println("asli-utuh=" + to_string(asli[0])
        + "," + to_string(asli[1]));

    // Mode mentah di pipe: tidak aktif, pulihkan aman.
    let mut mode: tui::ModeMentah = tui::mode_mentah_mulai();
    println("mode-pipe-aktif=" + to_string(mode.aktif));
    println("mode-pipe-pulihkan=" + to_string(mode.pulihkan()));

    // SDL murni: rect, versi, kejadian sintetis.
    let rect: Vec<i64> = sdl::kemas_rect(1, 2, 3, 4);
    println("rect=" + to_string(rect[0]) + ","
        + to_string(rect[1]));
    let rect_neg: Vec<i64> = sdl::kemas_rect(0 - 1, 0 - 1, 0, 0);
    println("rect-neg=" + to_string(rect_neg[0]) + ","
        + to_string(rect_neg[1]));
    let ver: Vec<i64> = [2, 30, 0];
    println("versi-urai=" + sdl::urai_versi(&ver));
    let k_keluar: sdl::Kejadian = kejadian(256, 0, 0, 0);
    println("k.keluar=" + sdl::nama_kejadian(k_keluar.jenis));
    let k_q: sdl::Kejadian = kejadian(768, 0, 113, 0);
    println("k.q=" + sdl::nama_kejadian(k_q.jenis) + ","
        + to_string(k_q.tombol) + ","
        + to_string(k_q.tombol == sdl::tombol_q()));
    let k_atas: sdl::Kejadian = kejadian(769, 0, 1073741906, 0);
    println("k.atas=" + sdl::nama_kejadian(k_atas.jenis) + ","
        + to_string(k_atas.tombol == sdl::tombol_atas()));
    // Gerak mouse: x di offset 24 (argumen c), y offset 28.
    let k_gerak: sdl::Kejadian = kejadian(1024, 0, 0, 0 - 3);
    println("k.gerak=" + sdl::nama_kejadian(k_gerak.jenis)
        + "," + to_string(k_gerak.x) + ","
        + to_string(k_gerak.y));
    // Klik: tombol byte 16 (argumen a), x offset 20, y 24.
    let k_klik: sdl::Kejadian = kejadian(1025, 1, 50, 60);
    println("k.klik=" + sdl::nama_kejadian(k_klik.jenis)
        + "," + to_string(k_klik.tombol) + ","
        + to_string(k_klik.x) + "," + to_string(k_klik.y));
    let k_lepas: sdl::Kejadian = kejadian(1026, 3, 1, 2);
    println("k.lepas=" + sdl::nama_kejadian(k_lepas.jenis)
        + "," + to_string(k_lepas.tombol));
    let k_lain: sdl::Kejadian = kejadian(512, 0, 0, 0);
    println("k.lain=" + sdl::nama_kejadian(k_lain.jenis)
        + "," + to_string(k_lain.tombol));
    let byte_kurang: Vec<i64> = [1, 2];
    println("k.kurang=" + sdl::nama_kejadian(
        sdl::urai_kejadian(&byte_kurang).jenis));
    println("sdl.tersedia=" + to_string(sdl::tersedia()));
    println("sdl.versi=" + sdl::versi());
    let k_awal: sdl::Kejadian = sdl::kejadian_berikutnya();
    println("sdl.kejadian-awal="
        + sdl::nama_kejadian(k_awal.jenis));
}
EOF_UNIT
if rantai "$TMP/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1 &&
   "$TMP/run/unit" </dev/null >"$TMP/unit.out" 2>"$TMP/unit.err"; then
    catat "unit: probe tui/sdl terbangun + jalan" 0
else
    catat "unit: probe tui/sdl terbangun + jalan" 1
    tail -n 5 "$TMP/unit.build.log"; cat "$TMP/unit.err"
fi
U="$TMP/unit.out"

if python3 - "$U" <<'PYEOF'
import sys
data = open(sys.argv[1], 'rb').read()
baris = data.split(b'\n')
for harap in [
    b'mulai=[\x1b[?1049h\x1b[?25l\x1b[2J\x1b[H]',
    b'selesai=[\x1b[0m\x1b[?25h\x1b[?1049l]',
    b'pindah=[\x1b[4;3H]',
    b'pindah-neg=[\x1b[1;1H]',
    b'teks-posisi=[\x1b[1;2H\x1b[1;32mHai\x1b[0m]',
    b'teks-polos=[\x1b[1;1HHai]',
    b'render1=[\x1b[1;1H\x1b[31mAB\x1b[0m \x1b[2;1H  C]',
    b'render3=[\x1b[1;2H\x1b[32mZ\x1b[0m]',
]:
    if harap not in baris:
        print('tidak ada baris persis:', harap)
        sys.exit(1)
PYEOF
then
    catat "tui: byte escape mulai/selesai/pindah/teks/render-diff persis" 0
else
    catat "tui: byte escape persis" 1; od -c "$U" | head -20
fi

cat >"$TMP/kotak.diharapkan" <<'EOF'
---kotak---
┌────────┐
│ Halo   │
│ DZECK  │
└────────┘
---akhir-kotak---
EOF
cat >"$TMP/kecil.diharapkan" <<'EOF'
---kecil---
┼ │
──│
  │
---akhir-kecil---
EOF
cat >"$TMP/garis.diharapkan" <<'EOF'
---garis---
=====
|    
|    
---akhir-garis---
EOF
cat >"$TMP/ubah.diharapkan" <<'EOF'
---ubah---
abc
efg
---
---akhir-ubah---
EOF
# Baris ubah ketiga adalah tiga spasi; tulis ulang persis.
printf -- '---ubah---\nabc\nefg\n   \n---akhir-ubah---\n' \
    >"$TMP/ubah.diharapkan"
if python3 - "$U" "$TMP/kotak.diharapkan" \
        "$TMP/kecil.diharapkan" "$TMP/garis.diharapkan" \
        "$TMP/ubah.diharapkan" <<'PYEOF'
import sys
data = open(sys.argv[1], 'rb').read()
for jalur in sys.argv[2:]:
    if open(jalur, 'rb').read() not in data:
        print('blok tidak persis:', jalur)
        sys.exit(1)
PYEOF
then
    catat "tui: render kotak/teks, degenerat, garis, ubah ukuran persis" 0
else
    catat "tui: render kotak/teks persis" 1; cat "$U"
fi

if ada "$U" "sel=┌┘H" && ada "$U" "gaya=1;32||" &&
   ada "$U" "baris1=[│ Halo   │]" && ada "$U" "baris-luar=[]" &&
   ada "$U" "potong-kiri=[cdef ]" &&
   ada "$U" "potong-kanan=[   ab]" &&
   ada "$U" "potong-baris=[   ab]" &&
   ada "$U" "garis-gaya=31" &&
   ada "$U" "render2-kosong=true" &&
   ada "$U" "render4-kosong=true" &&
   ada "$U" "render-paksa-ada=true" &&
   ada "$U" "ubah-render-ada=true" &&
   ada "$U" "jepit=1x1"; then
    catat "tui: sel/gaya/baris, potong tepi, diff kosong/paksa, jepit ukuran" 0
else
    catat "tui: sel/gaya/potong/diff" 1; grep -E '^(sel|gaya|baris|potong|garis|render|ubah|jepit)' "$U"
fi

if ada "$U" "t.panah=atas,bawah,kanan,kiri" &&
   ada "$U" "t.panah-ss3=bawah" &&
   ada "$U" "t.panah-param=kanan" &&
   ada "$U" "t.wasd=atas,kiri,bawah,kanan" &&
   ada "$U" "t.wasd-besar=atas,kiri,bawah,kanan" &&
   ada "$U" "t.keluar=keluar,keluar,keluar,keluar" &&
   ada "$U" "t.lain=masuk,masuk,spasi,tab,hapus,hapus" &&
   ada "$U" "t.huruf=x,1120" &&
   ada "$U" "t.kosong=tidak-ada" &&
   ada "$U" "t.shift-tab=tidak-ada" &&
   ada "$U" "t.tempel=tidak-ada"; then
    catat "tui: urai tombol panah CSI/SS3/param, WASD, q/Esc/Ctrl-C, masuk/spasi/tab/hapus" 0
else
    catat "tui: urai tombol" 1; grep '^t\.' "$U"
fi

if ada "$U" "winsize=80x24" && ada "$U" "winsize-nol=0x0" &&
   ada "$U" "winsize-kurang=0" &&
   ada "$U" "cadangan=111x33,80x24,80x24" &&
   ada "$U" "tty=false,false"; then
    catat "tui: urai winsize + cadangan COLUMNS/LINES + TTY pipe" 0
else
    catat "tui: winsize/cadangan" 1
    grep -E '^(winsize|cadangan|tty)' "$U"
fi

COLUMNS=111 LINES=33 "$TMP/run/unit" ukuran </dev/null \
    >"$TMP/ukuran.out" 2>/dev/null
"$TMP/run/unit" ukuran </dev/null >"$TMP/ukuran2.out" 2>/dev/null
if ada "$TMP/ukuran.out" "ukuran=111x33" &&
   ada "$TMP/ukuran2.out" "ukuran=80x24"; then
    catat "tui: ukuran_terminal pipe memakai COLUMNS/LINES lalu 80x24" 0
else
    catat "tui: ukuran_terminal cadangan" 1
    cat "$TMP/ukuran.out" "$TMP/ukuran2.out"
fi

if ada "$U" "bit=true,false,14,14,10,10" &&
   ada "$U" "mode-pipe-aktif=false" &&
   ada "$U" "mode-pipe-pulihkan=true" &&
   python3 - "$U" <<'PYEOF'
import sys
nilai = {}
for baris in open(sys.argv[1]):
    if '=' in baris:
        k, v = baris.strip().split('=', 1)
        nilai[k] = v
def u32(buf, offset):
    return (buf >> (offset * 8)) & 0xffffffff
mentah0 = int(nilai['mentah0']) % (1 << 64)
mentah1 = int(nilai['mentah1']) % (1 << 64)
mentah2 = int(nilai['mentah2']) % (1 << 64)
# iflag hanya IGNBRK tersisa, oflag hanya ONLCR.
assert u32(mentah0, 0) == 1, u32(mentah0, 0)
assert u32(mentah0, 4) == 2, u32(mentah0, 4)
# cflag CREAD|CS8 (PARENB mati), lflag hanya ECHOE.
assert u32(mentah1, 0) == 128 + 48, u32(mentah1, 0)
assert u32(mentah1, 4) == 16, u32(mentah1, 4)
# c_cc VTIME (offset 22) = 1, VMIN (offset 23) = 0.
assert (mentah2 >> 48) & 0xff == 1
assert (mentah2 >> 56) & 0xff == 0
# Masukan asli tidak diubah termios_mentah.
assert nilai['asli-utuh'] == str(1331 + 3 * 4294967296) + ',' \
    + str(416 + 32795 * 4294967296)
PYEOF
then
    catat "tui: bit + termios_mentah (ICANON/ECHO/ISIG/IXON/OPOST mati, CS8, VMIN=0/VTIME=1), mode pipe aman" 0
else
    catat "tui: termios mentah" 1; grep -E '^(bit|mentah|asli|mode)' "$U"
fi

printf 'q' | "$TMP/run/unit" baca >"$TMP/baca1.out" 2>/dev/null
printf '\033[B' | "$TMP/run/unit" baca >"$TMP/baca2.out" 2>/dev/null
printf 'd' | "$TMP/run/unit" baca >"$TMP/baca3.out" 2>/dev/null
"$TMP/run/unit" baca </dev/null >"$TMP/baca4.out" 2>/dev/null
if ada "$TMP/baca1.out" "baca=keluar" &&
   ada "$TMP/baca2.out" "baca=bawah" &&
   ada "$TMP/baca3.out" "baca=kanan" &&
   ada "$TMP/baca4.out" "baca=tidak-ada"; then
    catat "tui: baca_tombol stdin q/panah/WASD/EOF" 0
else
    catat "tui: baca_tombol" 1
    cat "$TMP/baca1.out" "$TMP/baca2.out" "$TMP/baca3.out" \
        "$TMP/baca4.out"
fi

if ada "$U" "rect=8589934593,17179869187" &&
   ada "$U" "rect-neg=-1,0" &&
   ada "$U" "versi-urai=2.30.0" &&
   ada "$U" "k.keluar=keluar" &&
   ada "$U" "k.q=tombol-turun,113,true" &&
   ada "$U" "k.atas=tombol-naik,true" &&
   ada "$U" "k.gerak=gerak-mouse,-3,-7" &&
   ada "$U" "k.klik=klik-mouse,1,50,60" &&
   ada "$U" "k.lepas=lepas-mouse,3" &&
   ada "$U" "k.lain=lain,512" &&
   ada "$U" "k.kurang=tidak-ada"; then
    catat "sdl: kemas_rect + urai_versi + urai_kejadian keluar/tombol/mouse/lain persis" 0
else
    catat "sdl: parser murni" 1; grep -E '^(rect|versi|k\.)' "$U"
fi

# --- 4. SDL: ada atau tidak, jujur --------------------------------------
if ldconfig -p 2>/dev/null | grep -q 'libSDL2-2.0.so.0'; then
    SDL_ADA=1
else
    SDL_ADA=0
fi
echo "catatan: libSDL2 di mesin ini: $([ "$SDL_ADA" -eq 1 ] && echo ada || echo tidak ada)"

if [ "$SDL_ADA" -eq 1 ]; then
    if ada "$U" "sdl.tersedia=true" &&
       grep -qE '^sdl.versi=2\.[0-9]+\.[0-9]+$' "$U" &&
       ada "$U" "sdl.kejadian-awal=tidak-ada"; then
        catat "sdl: tersedia + versi SDL2 + antrean awal kosong" 0
    else
        catat "sdl: tersedia/versi" 1; grep '^sdl\.' "$U"
    fi
    SDL_VIDEODRIVER=dummy timeout 15 "$JENDELA" --demo \
        >"$TMP/demo-sdl.out" 2>"$TMP/demo-sdl.err"
    RC=$?
    if [ "$RC" -eq 0 ] &&
       ada "$TMP/demo-sdl.out" "sdl.tersedia=true" &&
       grep -qE '^sdl.versi=2\.[0-9]+\.[0-9]+$' \
           "$TMP/demo-sdl.out" &&
       ada "$TMP/demo-sdl.out" \
           "demo: bingkai=30 gambar-ok=true jendela=320x240"; then
        catat "sdl headless dummy: jendela+renderer+kotak/garis/titik 30 bingkai" 0
    else
        catat "sdl headless dummy (exit $RC)" 1
        cat "$TMP/demo-sdl.out" "$TMP/demo-sdl.err"
    fi
else
    if ada "$U" "sdl.tersedia=false" &&
       ada "$U" "sdl.versi=" &&
       ada "$U" "sdl.kejadian-awal=tidak-ada"; then
        catat "sdl absen: tersedia=false, versi kosong, kejadian tidak-ada (tanpa crash)" 0
    else
        catat "sdl absen: jalur galat" 1; grep '^sdl\.' "$U"
    fi
    SDL_VIDEODRIVER=dummy timeout 15 "$JENDELA" --demo \
        >"$TMP/demo-sdl.out" 2>"$TMP/demo-sdl.err"
    RC=$?
    if [ "$RC" -eq 1 ] &&
       grep -q 'libSDL2 tidak ditemukan' "$TMP/demo-sdl.err"; then
        catat "sdl absen: contoh --demo exit 1 galat Indonesia" 0
    else
        catat "sdl absen: contoh --demo (exit $RC)" 1
        cat "$TMP/demo-sdl.out" "$TMP/demo-sdl.err"
    fi
fi

"$JENDELA" --bantuan >"$TMP/bantuan-sdl.out" 2>/dev/null
RC=$?
if [ "$RC" -eq 0 ] &&
   ada "$TMP/bantuan-sdl.out" \
       "Penggunaan: jendela_sdl [--demo|--bantuan]"; then
    catat "jendela_sdl --bantuan exit 0" 0
else
    catat "jendela_sdl --bantuan (exit $RC)" 1
fi
"$JENDELA" --ngawur >"$TMP/ngawur-sdl.out" 2>"$TMP/ngawur-sdl.err"
RC=$?
if [ "$RC" -eq 2 ] &&
   ada "$TMP/ngawur-sdl.err" \
       "jendela_sdl: argumen tidak dikenal: --ngawur"; then
    catat "jendela_sdl argumen tak dikenal exit 2 stderr" 0
else
    catat "jendela_sdl argumen tak dikenal (exit $RC)" 1
fi

# --- 5. Ular: uji logika, demo persis, galat ----------------------------
"$ULAR" --uji >"$TMP/uji.out" 2>"$TMP/uji.err"
RC=$?
cat >"$TMP/uji.diharapkan" <<'EOF'
uji.gerak=true
uji.makan=true
uji.belok=true
uji.tabrak-dinding=true
uji.tabrak-diri=true
uji.kejar-ekor=true
uji.makanan-aman=true
uji.papan-penuh=true
uji.gagal=0
EOF
if [ "$RC" -eq 0 ] && cmp -s "$TMP/uji.out" "$TMP/uji.diharapkan"; then
    catat "ular --uji: gerak/makan/belok/tabrak dinding+diri/kejar ekor/makanan/papan penuh" 0
else
    catat "ular --uji (exit $RC)" 1
    diff "$TMP/uji.diharapkan" "$TMP/uji.out"; cat "$TMP/uji.err"
fi

"$ULAR" --demo >"$TMP/demo-ular.out" 2>"$TMP/demo-ular.err"
RC=$?
cat >"$TMP/demo-ular.diharapkan" <<'EOF'
=== awal ===
Skor: 0  Panjang: 3   
┌────────────────────┐
│                    │
│                    │
│                    │
│                    │
│        oo@  *      │
│                    │
│                    │
│                    │
└────────────────────┘
=== sesudah makan ===
Skor: 10  Panjang: 4  
┌────────────────────┐
│                    │
│                    │
│                    │
│                    │
│          ooo@      │
│                    │
│             *      │
│                    │
└────────────────────┘
=== tabrak dinding ===
Skor: 10  MATI        
┌────────────────────┐
│             @      │
│             o      │
│             o      │
│             o      │
│                    │
│                    │
│             *      │
│                    │
└────────────────────┘
demo: skor=10 panjang=4 langkah=8 hidup=false
EOF
if [ "$RC" -eq 0 ] &&
   cmp -s "$TMP/demo-ular.out" "$TMP/demo-ular.diharapkan" &&
   [ ! -s "$TMP/demo-ular.err" ]; then
    catat "ular --demo deterministik persis (makan langkah 3, skor 10, tabrak dinding)" 0
else
    catat "ular --demo (exit $RC)" 1
    diff "$TMP/demo-ular.diharapkan" "$TMP/demo-ular.out"
    cat "$TMP/demo-ular.err"
fi

# Demo dua kali harus identik (deterministik).
"$ULAR" --demo >"$TMP/demo-ular2.out" 2>/dev/null
if cmp -s "$TMP/demo-ular.out" "$TMP/demo-ular2.out"; then
    catat "ular --demo identik pada jalan kedua" 0
else
    catat "ular --demo deterministik" 1
fi

"$ULAR" --bantuan >"$TMP/bantuan-ular.out" 2>/dev/null
RC=$?
if [ "$RC" -eq 0 ] &&
   ada "$TMP/bantuan-ular.out" \
       "Penggunaan: ular [--demo|--uji|--bantuan]"; then
    catat "ular --bantuan exit 0" 0
else
    catat "ular --bantuan (exit $RC)" 1
fi

"$ULAR" --ngawur >"$TMP/ngawur.out" 2>"$TMP/ngawur.err"
RC=$?
if [ "$RC" -eq 2 ] &&
   ada "$TMP/ngawur.err" "ular: argumen tidak dikenal: --ngawur"; then
    catat "ular argumen tak dikenal exit 2 stderr" 0
else
    catat "ular argumen tak dikenal (exit $RC)" 1
fi

"$ULAR" </dev/null >"$TMP/nontty.out" 2>"$TMP/nontty.err"
RC=$?
if [ "$RC" -eq 2 ] && [ ! -s "$TMP/nontty.out" ] &&
   grep -q 'mode interaktif perlu terminal (TTY)' \
       "$TMP/nontty.err"; then
    catat "ular interaktif tanpa TTY: exit 2 pesan jelas, tanpa escape" 0
else
    catat "ular tanpa TTY (exit $RC)" 1; cat "$TMP/nontty.err"
fi

# --- 6. Ular interaktif lewat pty ---------------------------------------
# Ukuran pty 40x15 membuktikan ioctl TIOCGWINSZ (kotak
# selebar 40), WASD tanpa Enter membuktikan mode mentah,
# q keluar, layar alternatif masuk/keluar, dan termios
# pulih (ICANON|ECHO kembali) sesudah program selesai.
if python3 - "$ULAR" <<'PYEOF'
import fcntl, os, pty, select, struct, sys, termios, time
ular = sys.argv[1]
pid, fd = pty.fork()
if pid == 0:
    os.environ['TERM'] = 'xterm'
    fcntl.ioctl(0, termios.TIOCSWINSZ,
                struct.pack('HHHH', 15, 40, 0, 0))
    os.execv(ular, ['ular'])
out = b''
def drain(det):
    global out
    akhir = time.time() + det
    while time.time() < akhir:
        r, _, _ = select.select([fd], [], [], 0.05)
        if r:
            try:
                out += os.read(fd, 65536)
            except OSError:
                break
drain(0.7)
os.write(fd, b'w')
drain(0.45)
os.write(fd, b'a')
drain(0.45)
os.write(fd, b'q')
drain(0.7)
_, status = os.waitpid(pid, 0)
kode = os.waitstatus_to_exitcode(status)
atribut = termios.tcgetattr(fd)
lflag = atribut[3]
kotak = ('┌' + '─' * 38 + '┐').encode()
cek = {
    'exit0': kode == 0,
    'alt-masuk': b'\x1b[?1049h' in out,
    'alt-keluar': b'\x1b[?1049l' in out,
    'kursor-sembunyi': b'\x1b[?25l' in out,
    'kursor-tampil': b'\x1b[?25h' in out,
    'kotak-40': kotak in out,
    'kepala': b'@' in out,
    'skor-akhir': 'Skor akhir:'.encode() in out,
    'termios-pulih': bool(lflag & termios.ICANON)
        and bool(lflag & termios.ECHO),
}
for nama, ok in cek.items():
    print(nama, ok)
sys.exit(0 if all(cek.values()) else 1)
PYEOF
then
    catat "ular pty interaktif: ioctl 40x15, WASD mentah, q keluar, layar alternatif, termios pulih" 0
else
    catat "ular pty interaktif" 1
fi

echo "RINGKASAN TUI: $LULUS/$TOTAL lulus (tui/sdl/ular/jendela_sdl, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
