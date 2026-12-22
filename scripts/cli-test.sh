#!/bin/sh
# Tes Batch B CLI/tools DZECK: stdlib/argumen.dzeck (parser
# argumen + --help Indonesia), stdlib/terminal.dzeck (warna
# ANSI TTY/NO_COLOR, progress bar, spinner),
# stdlib/toml.dzeck (parser TOML subset), stdlib/log.dzeck
# (logging terstruktur teks/JSON + filter level env), lewat
# probe unit tertanam dan contoh examples/cli.dzeck.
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
unset NO_COLOR CLICOLOR_FORCE DZECK_LOG_LEVEL DZECK_LOG_FORMAT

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
# ada <berkas> <baris persis>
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

# --- 2. Contoh CLI terbangun ------------------------------------------
if rantai examples/cli.dzeck "$TMP/run/cli" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/cli.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/cli.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
CLI="$TMP/run/cli"

# --- 3. Probe unit: argumen/terminal/toml/log murni -------------------
cat >"$TMP/unit.dzeck" <<'EOF_UNIT'
use stdlib::argumen;
use stdlib::log;
use stdlib::terminal;
use stdlib::toml;

fn skema_uji() -> argumen::Skema {
    let mut s: argumen::Skema =
        argumen::skema("sapa", "Menyapa seseorang.");
    s.tambah_bendera("verbose", "v", "Tampilkan log rinci");
    s.tambah_opsi("nama", "n", "Nama yang disapa", "Dunia");
    s.tambah_opsi("format", "f", "Format log", "teks");
    s.tambah_sub("sapa", "Sapa sekarang");
    s.tambah_sub("info", "Ringkasan");
    return s;
}

fn bool_teks(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn main() {
    let s: argumen::Skema = skema_uji();
    let h1: argumen::Hasil = s.urai(
        ["sapa", "--nama=Ani", "-v", "halo", "dunia"]);
    println("a1.sub=" + h1.subperintah);
    println("a1.nama=" + h1.nilai("nama"));
    println("a1.verbose=" + bool_teks(h1.ada("verbose")));
    println("a1.pos=" + join(h1.posisional.clone(), ","));
    println("a1.format=" + h1.nilai("format"));
    println("a1.galat=[" + h1.galat + "]");
    let h2: argumen::Hasil = s.urai(
        ["--nama", "Budi", "sapa"]);
    println("a2.nama=" + h2.nilai("nama") + " sub="
        + h2.subperintah);
    let h3: argumen::Hasil = s.urai(["sapa", "-vnCitra"]);
    println("a3.nama=" + h3.nilai("nama") + " verbose="
        + bool_teks(h3.ada("verbose")));
    let h4: argumen::Hasil = s.urai(["sapa", "-n=Dedi"]);
    println("a4.nama=" + h4.nilai("nama"));
    let h5: argumen::Hasil = s.urai(
        ["sapa", "--nama", "Eka", "--nama=Fajar"]);
    println("a5.nama=" + h5.nilai("nama"));
    let h6: argumen::Hasil = s.urai(
        ["sapa", "--", "--bukan-opsi", "-3"]);
    println("a6.pos=" + join(h6.posisional.clone(), ","));
    let h7: argumen::Hasil = s.urai(["sapa", "-3"]);
    println("a7.pos=" + join(h7.posisional.clone(), ","));
    let h8: argumen::Hasil = s.urai(["--help"]);
    println("a8.bantuan=" + bool_teks(h8.bantuan));
    let bantuan: String = s.bantuan();
    println("a8.help-penggunaan=" + bool_teks(
        bantuan.contains(
            "Penggunaan: sapa [OPSI] <SUBPERINTAH>")));
    println("a8.help-opsi=" + bool_teks(bantuan.contains(
        "-n, --nama <NILAI>")));
    println("a8.help-bawaan=" + bool_teks(
        bantuan.contains("(bawaan: Dunia)")));
    println("a8.help-sub=" + bool_teks(
        bantuan.contains("Subperintah:")));
    let e1: argumen::Hasil = s.urai(["sapa", "--xyz"]);
    println("e1=" + e1.galat);
    let e2: argumen::Hasil = s.urai(["sapa", "-z"]);
    println("e2=" + e2.galat);
    let e3: argumen::Hasil = s.urai(["sapa", "--nama"]);
    println("e3=" + e3.galat);
    let e4: argumen::Hasil = s.urai(["sapa", "-n"]);
    println("e4=" + e4.galat);
    let e5: argumen::Hasil = s.urai(["sapa", "--verbose=ya"]);
    println("e5=" + e5.galat);
    let e6: argumen::Hasil = s.urai(["terbang"]);
    println("e6=" + e6.galat);
    let e7: argumen::Hasil = s.urai(
        ["sapa", "--nama", "--verbose"]);
    println("e7=" + e7.galat);

    println("t.warna-tty=" + bool_teks(
        terminal::tentukan_warna(true, false, "xterm", false)));
    println("t.warna-pipe=" + bool_teks(
        terminal::tentukan_warna(false, false, "xterm", false)));
    println("t.warna-nocolor=" + bool_teks(
        terminal::tentukan_warna(true, true, "xterm", true)));
    println("t.warna-dumb=" + bool_teks(
        terminal::tentukan_warna(true, false, "dumb", true)));
    println("t.warna-paksa=" + bool_teks(
        terminal::tentukan_warna(false, false, "xterm", true)));
    println("t.merah=" + terminal::merah_dengan("MERAH", true));
    println("t.tebal=" + terminal::tebal_dengan("TEBAL", true));
    println("t.polos=" + terminal::merah_dengan("POLOS", false));
    println("t.latar=" + terminal::latar_hijau_dengan("LATAR", true));
    println("t.progres0=" + terminal::bilah_progres(0, 5, 10));
    println("t.progres3=" + terminal::bilah_progres(3, 5, 10));
    println("t.progres5=" + terminal::bilah_progres(5, 5, 10));
    println("t.progres-jepit="
        + terminal::bilah_progres(9, 5, 10));
    println("t.progres-nol=" + terminal::bilah_progres(0, 0, 4));
    println("t.spinner=" + terminal::bingkai_spinner(0)
        + terminal::bingkai_spinner(1)
        + terminal::bingkai_spinner(2)
        + terminal::bingkai_spinner(3)
        + terminal::bingkai_spinner(4)
        + terminal::bingkai_spinner(0 - 1));
    println("t.spinner-pesan=" + terminal::spinner(2, "muat"));

    let teks_toml: String = "# komentar\n"
        + "judul = \"Aplikasi \\\"DZECK\\\"\" # ekor\n"
        + "literal = 'C:\\path\\baru'\n"
        + "escape = \"baris\\nbaru \\u0041\"\n"
        + "port = 8_080\n"
        + "hex = 0xFF\n"
        + "negatif = -42\n"
        + "rasio = 1.5e2\n"
        + "aktif = true\n"
        + "tags = [\"cli\", \"toml\",\n"
        + "  \"log\",] # multi-baris\n"
        + "campur = [1, \"dua\", false, [3, 4]]\n"
        + "server.host = \"localhost\"\n"
        + "\"kunci spasi\" = 7\n"
        + "[server.tls]\n"
        + "aktif = false\n"
        + "[server]\n"
        + "pekerja = 4\n"
        + "[kosong]\n";
    let dok: toml::Dokumen = toml::parse(&teks_toml);
    println("toml.galat=[" + dok.galat + "]");
    println("toml.judul=" + toml::teks(&dok, "judul", ""));
    println("toml.literal=" + toml::teks(&dok, "literal", ""));
    println("toml.escape=" + toml::teks(&dok, "escape", ""));
    println("toml.port=" + to_string(toml::bulat(&dok, "port", 0)));
    println("toml.hex=" + to_string(toml::bulat(&dok, "hex", 0)));
    println("toml.negatif="
        + to_string(toml::bulat(&dok, "negatif", 0)));
    println("toml.rasio=" + to_string(toml::angka(&dok, "rasio", 0.0)));
    println("toml.aktif=" + bool_teks(toml::logika(&dok, "aktif", false)));
    println("toml.tags=" + join(toml::daftar_teks(&dok, "tags"), ","));
    let campur: toml::Nilai = toml::ambil(&dok, "campur");
    println("toml.campur-panjang="
        + to_string(toml::panjang(&campur)));
    println("toml.campur-1="
        + toml::sebagai_teks(toml::indeks(&campur, 1)));
    let bersarang: toml::Nilai = toml::indeks(&campur, 3);
    println("toml.bersarang="
        + to_string(toml::sebagai_bulat(
            toml::indeks(&bersarang, 1))));
    println("toml.host=" + toml::teks(&dok, "server.host", ""));
    println("toml.tls=" + bool_teks(
        toml::logika(&dok, "server.tls.aktif", true)));
    println("toml.pekerja="
        + to_string(toml::bulat(&dok, "server.pekerja", 0)));
    println("toml.kosong-ada=" + bool_teks(toml::ada(&dok, "kosong")));
    println("toml.tidak-ada=" + toml::teks(&dok, "tidak.ada", "bawaan"));
    let akar: toml::Nilai = toml::ambil(&dok, "");
    println("toml.kunci-pertama=" + toml::kunci(&akar)[0]);

    let g1s: String = "judul \"tanpa sama dengan\"\n";
    println("g1=" + toml::parse(&g1s).galat);
    let g2s: String = "a = 1\nb = \"tidak ditutup\n";
    println("g2=" + toml::parse(&g2s).galat);
    let g3s: String = "a = 1\na = 2\n";
    println("g3=" + toml::parse(&g3s).galat);
    let g4s: String = "[s]\na = 1\n[s]\nb = 2\n";
    println("g4=" + toml::parse(&g4s).galat);
    let g5s: String = "a = halo\n";
    println("g5=" + toml::parse(&g5s).galat);
    let g6s: String = "a = [1, 2\n";
    println("g6=" + toml::parse(&g6s).galat);
    let g7s: String = "a = {b = 1}\n";
    println("g7=" + toml::parse(&g7s).galat);
    let g8s: String = "a = 2026-12-22\n";
    println("g8=" + toml::parse(&g8s).galat);
    let g9s: String = "[[produk]]\nnama = \"x\"\n";
    println("g9=" + toml::parse(&g9s).galat);
    let g10s: String = "a = 1 sampah\n";
    println("g10=" + toml::parse(&g10s).galat);
    let g11s: String = "a = \"escape \\q\"\n";
    println("g11=" + toml::parse(&g11s).galat);
    let g12s: String = "[s\na = 1\n";
    println("g12=" + toml::parse(&g12s).galat);

    println("log.waktu0=" + log::format_waktu(0));
    println("log.waktu=" + log::format_waktu(1700000000123));
    println("log.waktu-neg=" + log::format_waktu(0 - 1));
    println("log.teks=" + log::format_baris(
        "uji", log::level_info(), "halo dunia", 0, false));
    println("log.json=" + log::format_baris(
        "uji", log::level_warn(), "kata \"kutip\"\nbaru", 0, true));
    println("log.level=" + to_string(log::level_dari_nama("debug"))
        + "," + to_string(log::level_dari_nama("INFO"))
        + "," + to_string(log::level_dari_nama("warning"))
        + "," + to_string(log::level_dari_nama("error"))
        + "," + to_string(log::level_dari_nama("mati"))
        + "," + to_string(log::level_dari_nama("ngawur")));
    println("log.nama=" + log::nama_level(log::level_debug())
        + "," + log::nama_level(log::level_error()));
    let mut pencatat: log::Pencatat =
        log::dengan("uji", log::level_warn(), false);
    pencatat.ke_stderr = false;
    println("log.saring-debug="
        + bool_teks(pencatat.debug("tidak tampil")));
    println("log.saring-info="
        + bool_teks(pencatat.info("tidak tampil")));
    println("log.saring-warn="
        + bool_teks(pencatat.warn("tampil warn")));
    println("log.saring-error="
        + bool_teks(pencatat.error("tampil error")));
    print("t.tampil-progres=");
    terminal::tampilkan_progres(1, 2, 4);
    println("");
    print("t.tampil-spinner=");
    terminal::tampilkan_spinner(0, "muat");
    println("");
}
EOF_UNIT
if rantai "$TMP/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1 &&
   "$TMP/run/unit" >"$TMP/unit.out" 2>"$TMP/unit.err"; then
    catat "unit: probe argumen/terminal/toml/log terbangun + jalan" 0
else
    catat "unit: probe terbangun + jalan" 1
    tail -n 5 "$TMP/unit.build.log"
    cat "$TMP/unit.err" 2>/dev/null
fi
U="$TMP/unit.out"

if ada "$U" "a1.sub=sapa" && ada "$U" "a1.nama=Ani" &&
   ada "$U" "a1.verbose=true" && ada "$U" "a1.pos=halo,dunia" &&
   ada "$U" "a1.format=teks" && ada "$U" "a1.galat=[]"; then
    catat "argumen: subcommand + --nama=Ani + -v + posisional + bawaan" 0
else
    catat "argumen: bentuk dasar" 1; grep '^a1' "$U"
fi

if ada "$U" "a2.nama=Budi sub=sapa" &&
   ada "$U" "a3.nama=Citra verbose=true" &&
   ada "$U" "a4.nama=Dedi" && ada "$U" "a5.nama=Fajar"; then
    catat "argumen: --nama nilai, gabungan -vnCitra, -n=Dedi, ulang terakhir menang" 0
else
    catat "argumen: bentuk opsi lain" 1; grep '^a[2-5]' "$U"
fi

if ada "$U" "a6.pos=--bukan-opsi,-3" && ada "$U" "a7.pos=-3"; then
    catat "argumen: '--' menghentikan opsi, -3 posisional bilangan" 0
else
    catat "argumen: terminator/bilangan negatif" 1; grep '^a[67]' "$U"
fi

if ada "$U" "a8.bantuan=true" &&
   ada "$U" "a8.help-penggunaan=true" &&
   ada "$U" "a8.help-opsi=true" &&
   ada "$U" "a8.help-bawaan=true" &&
   ada "$U" "a8.help-sub=true"; then
    catat "argumen: --help otomatis Indonesia (penggunaan/sub/opsi/bawaan)" 0
else
    catat "argumen: --help otomatis" 1; grep '^a8' "$U"
fi

if ada "$U" "e1=opsi tidak dikenal: --xyz" &&
   ada "$U" "e2=opsi tidak dikenal: -z" &&
   ada "$U" "e3=opsi --nama kurang nilai" &&
   ada "$U" "e4=opsi -n (--nama) kurang nilai" &&
   ada "$U" "e5=opsi --verbose adalah bendera, tidak menerima nilai" &&
   ada "$U" "e6=subperintah tidak dikenal: terbang" &&
   ada "$U" "e7=opsi --nama kurang nilai"; then
    catat "argumen: galat tak dikenal/kurang nilai/bendera/sub persis" 0
else
    catat "argumen: pesan galat" 1; grep '^e[1-7]=' "$U"
fi

if ada "$U" "t.warna-tty=true" && ada "$U" "t.warna-pipe=false" &&
   ada "$U" "t.warna-nocolor=false" &&
   ada "$U" "t.warna-dumb=false" &&
   ada "$U" "t.warna-paksa=true"; then
    catat "terminal: keputusan warna TTY/pipe/NO_COLOR/TERM=dumb/paksa" 0
else
    catat "terminal: keputusan warna" 1; grep '^t.warna' "$U"
fi

if python3 - "$U" <<'PYEOF'
import sys
data = open(sys.argv[1], 'rb').read()
for baris in [b't.merah=\x1b[31mMERAH\x1b[0m',
              b't.tebal=\x1b[1mTEBAL\x1b[0m',
              b't.latar=\x1b[42mLATAR\x1b[0m',
              b't.polos=POLOS',
              b't.tampil-progres=\r[' +
              '██░░'.encode() + b'] 50% (1/2)',
              b't.tampil-spinner=\r| muat']:
    if baris not in data.split(b'\n'):
        print('tidak ada baris persis:', baris)
        sys.exit(1)
PYEOF
then
    catat "terminal: byte ANSI merah/tebal/latar persis, polos tanpa ESC, tampil progres/spinner" 0
else
    catat "terminal: byte ANSI persis" 1
fi

if ada "$U" "t.progres0=[░░░░░░░░░░] 0% (0/5)" &&
   ada "$U" "t.progres3=[██████░░░░] 60% (3/5)" &&
   ada "$U" "t.progres5=[██████████] 100% (5/5)" &&
   ada "$U" "t.progres-jepit=[██████████] 100% (5/5)" &&
   ada "$U" "t.progres-nol=[░░░░] 0% (0/0)" &&
   ada "$U" 't.spinner=|/-\|\' &&
   ada "$U" "t.spinner-pesan=- muat"; then
    catat "terminal: progress bar 0/60/100/jepit/nol + spinner berputar" 0
else
    catat "terminal: progress bar/spinner" 1; grep '^t\.' "$U"
fi

if ada "$U" "toml.galat=[]" &&
   ada "$U" 'toml.judul=Aplikasi "DZECK"' &&
   ada "$U" 'toml.literal=C:\path\baru' &&
   ada "$U" "toml.port=8080" && ada "$U" "toml.hex=255" &&
   ada "$U" "toml.negatif=-42" && ada "$U" "toml.rasio=150" &&
   ada "$U" "toml.aktif=true" &&
   ada "$U" "toml.tags=cli,toml,log"; then
    catat "toml: komentar, string escape/literal, bulat 1_000/0x/negatif, pecahan e, bool, array multi-baris" 0
else
    catat "toml: nilai dasar" 1; grep '^toml\.' "$U"
fi

if ada "$U" "toml.campur-panjang=4" &&
   ada "$U" "toml.campur-1=dua" &&
   ada "$U" "toml.bersarang=4" &&
   ada "$U" "toml.host=localhost" &&
   ada "$U" "toml.tls=false" &&
   ada "$U" "toml.pekerja=4" &&
   ada "$U" "toml.kosong-ada=true" &&
   ada "$U" "toml.tidak-ada=bawaan" &&
   ada "$U" "toml.kunci-pertama=judul"; then
    catat "toml: array campur/bersarang, kunci bertitik, tabel bersarang+implisit, tabel kosong" 0
else
    catat "toml: array/tabel" 1; grep '^toml\.' "$U"
fi

if ada "$U" "g1=baris 1: '=' diharapkan sesudah kunci 'judul'" &&
   ada "$U" "g2=baris 2: string tidak ditutup sebelum akhir baris" &&
   ada "$U" "g3=baris 2: kunci ganda: a" &&
   ada "$U" "g4=baris 3: tabel didefinisikan dua kali: [s]" &&
   ada "$U" "g5=baris 1: nilai tidak dikenal: halo" &&
   ada "$U" "g6=baris 2: array tidak ditutup dengan ']'" &&
   ada "$U" "g7=baris 1: tabel inline {..} belum didukung" &&
   ada "$U" "g8=baris 1: tanggal/waktu TOML belum didukung: 2026-12-22" &&
   ada "$U" "g9=baris 1: array tabel [[..]] belum didukung" &&
   ada "$U" "g10=baris 1: karakter tak terduga sesudah nilai: 's'" &&
   ada "$U" 'g11=baris 1: escape tidak dikenal: \q' &&
   ada "$U" "g12=baris 1: ']' penutup tabel diharapkan"; then
    catat "toml: 12 galat berbaris Indonesia persis (termasuk subset belum didukung)" 0
else
    catat "toml: pesan galat berbaris" 1; grep '^g[0-9]' "$U"
fi

if ada "$U" "log.waktu0=1970-01-01T00:00:00.000Z" &&
   ada "$U" "log.waktu=2023-11-14T22:13:20.123Z" &&
   ada "$U" "log.waktu-neg=1969-12-31T23:59:59.999Z" &&
   ada "$U" "log.teks=1970-01-01T00:00:00.000Z INFO  [uji] halo dunia" &&
   ada "$U" 'log.json={"waktu":"1970-01-01T00:00:00.000Z","level":"warn","pencatat":"uji","pesan":"kata \"kutip\"\nbaru"}'; then
    catat "log: timestamp ISO8601 UTC persis + format teks/JSON persis (escape kutip/baris)" 0
else
    catat "log: timestamp/format" 1; grep '^log\.' "$U"
fi

if ada "$U" "log.level=10,20,30,40,99,-1" &&
   ada "$U" "log.nama=debug,error" &&
   ada "$U" "log.saring-debug=false" &&
   ada "$U" "log.saring-info=false" &&
   ada "$U" "log.saring-warn=true" &&
   ada "$U" "log.saring-error=true" &&
   grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}\.[0-9]{3}Z WARN  \[uji\] tampil warn$' "$U" &&
   grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}\.[0-9]{3}Z ERROR \[uji\] tampil error$' "$U" &&
   ! grep -q 'tidak tampil' "$U"; then
    catat "log: level debug/info/warn/error/mati + filter batas warn" 0
else
    catat "log: level/filter" 1; grep '^log\.' "$U"
fi

# --- 4. CLI: bantuan, sapa, info ---------------------------------------
"$CLI" --help >"$TMP/help.out" 2>"$TMP/help.err"
RC=$?
if [ "$RC" -eq 0 ] && [ ! -s "$TMP/help.err" ] &&
   ada "$TMP/help.out" "Penggunaan: sapa [OPSI] <SUBPERINTAH> [ARGUMEN...]" &&
   ada "$TMP/help.out" "Subperintah:" &&
   grep -qE '^  sapa +Sapa seseorang$' "$TMP/help.out" &&
   grep -qE '^  -v, --verbose +Tampilkan log debug$' "$TMP/help.out" &&
   grep -qE '^  -n, --nama <NILAI> +Nama yang disapa' "$TMP/help.out" &&
   grep -qE '^  -h, --help +Tampilkan bantuan ini$' "$TMP/help.out"; then
    catat "cli --help: exit 0, bantuan Indonesia ke stdout" 0
else
    catat "cli --help (exit $RC)" 1; cat "$TMP/help.out" "$TMP/help.err"
fi

"$CLI" >"$TMP/tanpa.out" 2>/dev/null
RC=$?
if [ "$RC" -eq 0 ] &&
   ada "$TMP/tanpa.out" "Penggunaan: sapa [OPSI] <SUBPERINTAH> [ARGUMEN...]"; then
    catat "cli tanpa subperintah: bantuan exit 0" 0
else
    catat "cli tanpa subperintah (exit $RC)" 1
fi

TERM=xterm "$CLI" sapa --nama Ani halo dunia \
    >"$TMP/sapa.out" 2>"$TMP/sapa.err"
RC=$?
cat >"$TMP/sapa.diharapkan" <<'EOF'
subperintah: sapa
nama: Ani
verbose: false
posisional: halo,dunia
judul: Aplikasi DZECK
port: 8080
debug: true
tags: cli,toml,log
Halo, Ani!
progres: [██████░░░░] 60% (3/5)
spinner: / memproses
EOF
if [ "$RC" -eq 0 ] && cmp -s "$TMP/sapa.out" "$TMP/sapa.diharapkan" &&
   grep -qE 'Z WARN  \[sapa\] konfig bawaan dipakai$' "$TMP/sapa.err" &&
   grep -qE 'Z INFO  \[sapa\] menyapa Ani$' "$TMP/sapa.err" &&
   ! grep -q 'DEBUG' "$TMP/sapa.err"; then
    catat "cli sapa: stdout persis (tanpa ANSI di pipe), log WARN+INFO ke stderr, DEBUG tersaring" 0
else
    catat "cli sapa lengkap (exit $RC)" 1
    diff "$TMP/sapa.diharapkan" "$TMP/sapa.out"; cat "$TMP/sapa.err"
fi

"$CLI" sapa -vnAni halo >"$TMP/pendek.out" 2>"$TMP/pendek.err"
RC=$?
if [ "$RC" -eq 0 ] && ada "$TMP/pendek.out" "nama: Ani" &&
   ada "$TMP/pendek.out" "verbose: true" &&
   grep -qE 'Z DEBUG \[sapa\] memulai subperintah sapa$' "$TMP/pendek.err"; then
    catat "cli sapa -vnAni: gabungan pendek jalan, -v menampilkan DEBUG" 0
else
    catat "cli gabungan pendek/-v (exit $RC)" 1
    cat "$TMP/pendek.out" "$TMP/pendek.err"
fi

"$CLI" info >"$TMP/info.out" 2>/dev/null
RC=$?
cat >"$TMP/info.diharapkan" <<'EOF'
subperintah: info
judul: Aplikasi DZECK
port: 8080
debug: true
tags: cli,toml,log
rasio: 1.5
progres: [██████████] 100% (5/5)
spinner: | / - \
EOF
if [ "$RC" -eq 0 ] && cmp -s "$TMP/info.out" "$TMP/info.diharapkan"; then
    catat "cli info: ringkasan konfig TOML + progres 100% + spinner persis" 0
else
    catat "cli info (exit $RC)" 1; diff "$TMP/info.diharapkan" "$TMP/info.out"
fi

# --- 5. CLI: galat exit jelas -------------------------------------------
"$CLI" sapa --xyz >"$TMP/galat.out" 2>"$TMP/galat.err"
RC=$?
if [ "$RC" -eq 2 ] && [ ! -s "$TMP/galat.out" ] &&
   ada "$TMP/galat.err" "kesalahan: opsi tidak dikenal: --xyz" &&
   ada "$TMP/galat.err" "Jalankan 'sapa --help' untuk bantuan."; then
    catat "cli opsi tak dikenal: exit 2, pesan Indonesia ke stderr" 0
else
    catat "cli opsi tak dikenal (exit $RC)" 1; cat "$TMP/galat.err"
fi

"$CLI" sapa --nama >"$TMP/galat2.out" 2>"$TMP/galat2.err"
RC=$?
if [ "$RC" -eq 2 ] &&
   ada "$TMP/galat2.err" "kesalahan: opsi --nama kurang nilai"; then
    catat "cli kurang nilai: exit 2 persis" 0
else
    catat "cli kurang nilai (exit $RC)" 1; cat "$TMP/galat2.err"
fi

"$CLI" terbang >"$TMP/galat3.out" 2>"$TMP/galat3.err"
RC=$?
if [ "$RC" -eq 2 ] &&
   ada "$TMP/galat3.err" "kesalahan: subperintah tidak dikenal: terbang"; then
    catat "cli subperintah tak dikenal: exit 2 persis" 0
else
    catat "cli subperintah tak dikenal (exit $RC)" 1; cat "$TMP/galat3.err"
fi

"$CLI" sapa --format yaml >"$TMP/galat4.out" 2>"$TMP/galat4.err"
RC=$?
if [ "$RC" -eq 2 ] &&
   grep -qE 'Z ERROR \[sapa\] format tidak dikenal: yaml' "$TMP/galat4.err"; then
    catat "cli --format yaml: exit 2 + log ERROR" 0
else
    catat "cli format tidak dikenal (exit $RC)" 1; cat "$TMP/galat4.err"
fi

# --- 6. CLI: konfig TOML berkas ------------------------------------------
cat >"$TMP/aplikasi.toml" <<'EOF'
# konfig uji
judul = "Konfig Uji"
tags = ["x", "y"]
rasio = 2.5

[pesan]
sapaan = "Hai"
nama_bawaan = "Kawan"
ulangi = 2

[server]
port = 9090
debug = false
EOF
"$CLI" sapa --konfig "$TMP/aplikasi.toml" \
    >"$TMP/konfig.out" 2>"$TMP/konfig.err"
RC=$?
if [ "$RC" -eq 0 ] && ada "$TMP/konfig.out" "nama: Kawan" &&
   ada "$TMP/konfig.out" "judul: Konfig Uji" &&
   ada "$TMP/konfig.out" "port: 9090" &&
   ada "$TMP/konfig.out" "debug: false" &&
   ada "$TMP/konfig.out" "tags: x,y" &&
   [ "$(grep -cx 'Hai, Kawan!' "$TMP/konfig.out")" -eq 2 ] &&
   grep -q "konfig dimuat dari $TMP/aplikasi.toml" "$TMP/konfig.err" &&
   ! grep -q 'konfig bawaan' "$TMP/konfig.err"; then
    catat "cli --konfig: TOML berkas dipakai (nama/sapaan/ulangi/port/tags)" 0
else
    catat "cli --konfig berkas (exit $RC)" 1
    cat "$TMP/konfig.out" "$TMP/konfig.err"
fi

printf 'judul = "Rusak"\nport == 8080\n' >"$TMP/rusak.toml"
"$CLI" sapa --konfig "$TMP/rusak.toml" \
    >"$TMP/rusak.out" 2>"$TMP/rusak.err"
RC=$?
if [ "$RC" -eq 1 ] &&
   grep -qE "konfig tidak valid: baris 2: nilai tidak dikenal: =|konfig tidak valid: baris 2:" "$TMP/rusak.err"; then
    catat "cli konfig rusak: exit 1, galat TOML baris 2" 0
else
    catat "cli konfig rusak (exit $RC)" 1; cat "$TMP/rusak.err"
fi

"$CLI" sapa --konfig "$TMP/tidak-ada.toml" \
    >"$TMP/hilang.out" 2>"$TMP/hilang.err"
RC=$?
if [ "$RC" -eq 1 ] &&
   grep -qF "konfig tidak valid: berkas tidak dapat dibaca: $TMP/tidak-ada.toml" "$TMP/hilang.err"; then
    catat "cli konfig hilang: exit 1 pesan jelas" 0
else
    catat "cli konfig hilang (exit $RC)" 1; cat "$TMP/hilang.err"
fi

# --- 7. Warna: paksa, NO_COLOR, --tanpa-warna, TTY -----------------------
TERM=xterm CLICOLOR_FORCE=1 "$CLI" sapa --nama Ani \
    >"$TMP/warna.out" 2>/dev/null
if python3 - "$TMP/warna.out" <<'PYEOF'
import sys
data = open(sys.argv[1], 'rb').read()
sys.exit(0 if b'\x1b[1m\x1b[32mHalo, Ani!\x1b[0m\x1b[0m' in data else 1)
PYEOF
then
    catat "warna CLICOLOR_FORCE=1 di pipe: sapaan tebal+hijau ANSI persis" 0
else
    catat "warna paksa" 1; od -c "$TMP/warna.out" | head -5
fi

TERM=xterm CLICOLOR_FORCE=1 NO_COLOR=1 "$CLI" sapa --nama Ani \
    >"$TMP/nocolor.out" 2>/dev/null
TERM=xterm CLICOLOR_FORCE=1 "$CLI" sapa --nama Ani --tanpa-warna \
    >"$TMP/tanpawarna.out" 2>/dev/null
if ada "$TMP/nocolor.out" "Halo, Ani!" &&
   ada "$TMP/tanpawarna.out" "Halo, Ani!" &&
   python3 - "$TMP/nocolor.out" "$TMP/tanpawarna.out" <<'PYEOF'
import sys
for jalur in sys.argv[1:]:
    if b'\x1b' in open(jalur, 'rb').read():
        sys.exit(1)
PYEOF
then
    catat "warna NO_COLOR menang atas paksa; --tanpa-warna mematikan ANSI" 0
else
    catat "warna NO_COLOR/--tanpa-warna" 1
fi

if command -v script >/dev/null 2>&1; then
    TERM=xterm script -qec "$CLI sapa --nama Ani" /dev/null \
        >"$TMP/tty.out" 2>/dev/null
    TERM=xterm NO_COLOR=1 script -qec "$CLI sapa --nama Ani" /dev/null \
        >"$TMP/tty-nocolor.out" 2>/dev/null
    if python3 - "$TMP/tty.out" "$TMP/tty-nocolor.out" <<'PYEOF'
import sys
tty = open(sys.argv[1], 'rb').read()
polos = open(sys.argv[2], 'rb').read()
sys.exit(0 if b'\x1b[32mHalo, Ani!' in tty
         and b'Halo, Ani!' in polos and b'\x1b[32m' not in polos else 1)
PYEOF
    then
        catat "warna TTY asli (pty script): ANSI hidup, NO_COLOR mematikannya" 0
    else
        catat "warna TTY/NO_COLOR" 1
    fi
else
    catat "warna TTY asli (script tidak tersedia)" 1
fi

# --- 8. Log: filter + format lewat lingkungan ------------------------------
DZECK_LOG_LEVEL=error "$CLI" sapa --nama Ani \
    >"$TMP/log-error.out" 2>"$TMP/log-error.err"
if [ ! -s "$TMP/log-error.err" ] &&
   ada "$TMP/log-error.out" "Halo, Ani!"; then
    catat "log DZECK_LOG_LEVEL=error: WARN/INFO tersaring habis" 0
else
    catat "log filter env error" 1; cat "$TMP/log-error.err"
fi

DZECK_LOG_LEVEL=debug "$CLI" sapa --nama Ani \
    >"$TMP/log-debug.out" 2>"$TMP/log-debug.err"
if grep -qE 'Z DEBUG \[sapa\] memulai subperintah sapa$' "$TMP/log-debug.err" &&
   grep -qE 'Z INFO  \[sapa\] menyapa Ani$' "$TMP/log-debug.err"; then
    catat "log DZECK_LOG_LEVEL=debug: DEBUG tampil tanpa -v" 0
else
    catat "log filter env debug" 1; cat "$TMP/log-debug.err"
fi

DZECK_LOG_FORMAT=json "$CLI" sapa --nama Ani \
    >"$TMP/log-json.out" 2>"$TMP/log-json.err"
if python3 - "$TMP/log-json.err" <<'PYEOF'
import json, sys
baris = [b for b in open(sys.argv[1]).read().splitlines() if b.strip()]
data = [json.loads(b) for b in baris]
assert [d['level'] for d in data] == ['warn', 'info'], data
assert all(d['pencatat'] == 'sapa' for d in data)
assert data[1]['pesan'] == 'menyapa Ani'
assert data[0]['waktu'].endswith('Z') and 'T' in data[0]['waktu']
PYEOF
then
    catat "log DZECK_LOG_FORMAT=json: stderr JSON sah per baris (level/pencatat/pesan/waktu)" 0
else
    catat "log format json env" 1; cat "$TMP/log-json.err"
fi

"$CLI" sapa --nama Ani --format json \
    >"$TMP/log-json2.out" 2>"$TMP/log-json2.err"
if python3 - "$TMP/log-json2.err" <<'PYEOF'
import json, sys
baris = [b for b in open(sys.argv[1]).read().splitlines() if b.strip()]
data = [json.loads(b) for b in baris]
assert [d['level'] for d in data] == ['warn', 'info'], data
PYEOF
then
    catat "log --format json: opsi CLI mengalahkan format teks bawaan" 0
else
    catat "log --format json" 1; cat "$TMP/log-json2.err"
fi

echo "RINGKASAN CLI: $LULUS/$TOTAL lulus (argumen/terminal/toml/log + contoh cli, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
