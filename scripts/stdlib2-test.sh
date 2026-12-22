#!/bin/sh
# Tes Batch Stdlib 2 DZECK: stdlib/regex.dzeck (mesin
# regex sendiri: parser -> bytecode -> VM backtracking
# berbatas langkah, fase 28), stdlib/waktu.dzeck
# (tanggal/waktu: zona WIB/WITA/WIT + DST EU/AS/Sydney,
# format/parse pola + ISO 8601, fase 27),
# stdlib/desimal.dzeck (desimal presisi eksak digit
# string), stdlib/iterator.dzeck (iterator malas +
# adapter) dan stdlib/hasil.dzeck (Hasil<T,E> + Option
# idiomatik), lewat probe unit tertanam dan contoh
# examples/stdlib2.dzeck.
#
# Nilai acuan diverifikasi terhadap Python re/datetime/
# zoneinfo/Decimal saat batch ini dikerjakan (DST
# London/New York/Sydney 2025, 0.1+0.2=0.3, minggu ISO).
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

# --- 2. Contoh stdlib2 terbangun dan jalan ---------------------------
if rantai examples/stdlib2.dzeck "$TMP/run/stdlib2" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/stdlib2.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/stdlib2.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
"$TMP/run/stdlib2" >"$TMP/contoh.out" 2>&1
catat "contoh: jalan exit 0" $?
ada "$TMP/contoh.out" "regex.teks=ani@123"
catat "contoh: regex grup bernama" $?
ada "$TMP/contoh.out" "regex.ganti=ani#123 budi#45"
catat "contoh: regex ganti \$kata/\$2" $?
ada "$TMP/contoh.out" "waktu.iso=2025-12-22T17:00:00+07:00"
catat "contoh: epoch ke WIB" $?
ada "$TMP/contoh.out" "waktu.panjang=Senin, 22 Desember 2025 17:00"
catat "contoh: format nama hari/bulan Indonesia" $?
ada "$TMP/contoh.out" "waktu.dst_london=2025-03-30T02:00:00+01:00"
catat "contoh: DST London mulai" $?
ada "$TMP/contoh.out" "desimal.jumlah=0.3"
catat "contoh: desimal 0.1+0.2 tepat 0.3" $?
ada "$TMP/contoh.out" "desimal.harga3=3703.68"
catat "contoh: desimal format Indonesia kali" $?
ada "$TMP/contoh.out" "iterator.jumlah_1_100=5050"
catat "contoh: iterator rentang lipat" $?
ada "$TMP/contoh.out" "hasil.err=pembagi tidak boleh nol"
catat "contoh: Hasil Err galat Indonesia" $?

# --- 3. Probe unit ----------------------------------------------------
cat >"$TMP/unit.dzeck" <<'EOF_UNIT'
use stdlib::regex;
use stdlib::waktu;
use stdlib::desimal;
use stdlib::iterator;
use stdlib::hasil;
use stdlib::iterator::dari_vec;
use stdlib::iterator::ulangi;
use stdlib::iterator::gabung;
use stdlib::hasil::opsi_petakan;
use stdlib::hasil::opsi_ke_hasil;

fn cari(pola: String, teks: String) -> String {
    let re: regex::Regex = regex::kompile(pola.clone());
    if re.galat != "" { return "GALAT"; }
    let h: regex::HasilCari = re.cari(teks.clone());
    if h.galat != "" { return "GALAT-CARI"; }
    if !h.ada { return "TIDAK"; }
    return "[" + h.cocok.teks + "]@"
        + to_string(h.cocok.awal) + "-"
        + to_string(h.cocok.akhir);
}

fn d(s: String) -> desimal::Desimal {
    return desimal::parse(s.clone()).nilai.clone();
}

fn gabung_teks(v: Vec<i64>) -> String {
    let mut s: String = "";
    let mut i: usize = 0;
    while i < v.len() {
        if i > 0 { s.push_str(","); }
        s.push_str(to_string(v[i]));
        i = i + 1;
    }
    return s;
}

fn bagi(a: i64, b: i64) -> hasil::Hasil<i64, String> {
    if b == 0 {
        return hasil::Hasil::Err(
            "pembagi tidak boleh nol");
    }
    return hasil::Hasil::Ok(a / b);
}

fn main() {
    // --- regex ---
    println("r.digit=" + cari("\\d+", "abc123def"));
    println("r.kelas=" + cari("[^a-z]+", "abc123def"));
    println("r.kelas_pre=" + cari("[\\w-]+", "a-b c"));
    println("r.alt=" + cari("a|ab", "ab"));
    println("r.malas=" + cari("<.*?>", "<a><b>"));
    println("r.serakah=" + cari("<.*>", "<a><b>"));
    println("r.kurung=" + cari("a{2,3}?", "aaaa"));
    println("r.grup_ulang=" + cari("(ab)+", "xabababx"));
    println("r.jangkar=" + cari("^abc", "xabc"));
    println("r.dolar=" + cari("abc$", "abc\n"));
    println("r.batas_kata=" + cari("\\bhalo\\b",
        "kata halo dunia"));
    println("r.backref=" + cari("(\\w+) \\1",
        "halo halo dunia"));
    println("r.backref_nama=" + cari(
        "(?P<k>\\w+) (?P=k)", "halo halo"));
    println("r.kasus=" + cari("(?i)halo", "HALO"));
    println("r.dotall=" + cari("(?s)a.c", "a\nc"));
    println("r.multibaris=" + cari("(?m)^b", "a\nb"));
    println("r.hex=" + cari("\\x41\\u0042", "xABx"));
    println("r.kosong_loop=" + cari("(a*)*", "aaa"));
    println("r.unicode=" + cari("🎉+", "x🎉🎉y"));
    println("r.galat_grup=" + regex::kompile("(a").galat);
    println("r.galat_lookahead="
        + regex::kompile("(?=a)b").galat);
    println("r.galat_escape=" + regex::kompile("\\q").galat);
    let jahat: regex::Regex = regex::kompile("(a+)+$");
    let hj: regex::HasilCari = jahat.cari(
        "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa!");
    println("r.katastrofik_ada=" + to_string(hj.ada));
    println("r.katastrofik_batas="
        + to_string(hj.galat.contains("batas langkah")));
    let semua: regex::HasilSemua =
        regex::kompile("\\d+").semua("a1 b22 c333");
    println("r.semua_jumlah=" + to_string(semua.daftar.len()));
    println("r.semua_kedua=" + semua.daftar[1].teks);
    println("r.pisah=" + join(
        regex::kompile("\\s+").pisah("a  b c").bagian.clone(),
        "|"));
    println("r.penuh=" + regex::kompile("a|ab")
        .cocok_penuh("ab").cocok.teks);
    println("r.escape=" + regex::escape_pola("a.b+c"));

    // --- waktu ---
    println("w.epoch=" + waktu::dari_epoch_detik(0,
        waktu::utc()).format_iso());
    println("w.wib=" + waktu::dari_epoch_detik(0,
        waktu::wib()).format_iso());
    println("w.negatif=" + waktu::dari_epoch_detik(0 - 1,
        waktu::utc()).format_iso());
    println("w.kabisat2000=" + to_string(waktu::kabisat(2000)));
    println("w.kabisat1900=" + to_string(waktu::kabisat(1900)));
    println("w.valid2023=" + to_string(
        waktu::valid_tanggal(2023, 2, 29)));
    let p: waktu::HasilParse =
        waktu::parse_iso("2024-02-29T23:59:58.5Z");
    println("w.iso_ms=" + to_string(p.nilai.ke_epoch_ms()));
    println("w.iso_galat=" + waktu::parse_iso("2023-02-29").galat);
    println("w.detik_kabisat="
        + waktu::parse_iso("2025-12-22T23:59:60Z").galat);
    println("w.pola=" + waktu::parse_pola(
        "Senin, 22 Desember 2025 17:00",
        "dddd, D MMMM YYYY HH:mm").nilai.format_iso());
    println("w.pola_hari_salah=" + waktu::parse_pola(
        "Selasa, 22 Desember 2025",
        "dddd, D MMMM YYYY").galat);
    println("w.minggu_iso=" + to_string(
        waktu::parse_iso("2025-12-29").nilai.minggu_iso()));
    println("w.tahun_iso=" + to_string(
        waktu::parse_iso("2025-12-29").nilai
            .tahun_minggu_iso()));
    println("w.tambah_tahun=" + waktu::parse_iso("2024-02-29")
        .nilai.tambah_tahun(1).format_tanggal());
    println("w.selisih_hari=" + to_string(waktu::selisih_hari(
        waktu::parse_iso("2025-01-01").nilai.clone(),
        waktu::parse_iso("2025-12-31").nilai.clone())));
    let ny: waktu::Zona =
        waktu::zona_dari_nama("America/New_York").nilai.clone();
    println("w.dst_ny_mulai=" + waktu::dari_epoch_detik(
        1741503600, ny.clone()).format_iso());
    println("w.dst_ny_akhir=" + waktu::dari_epoch_detik(
        1762063200, ny.clone()).format_iso());
    let syd: waktu::Zona =
        waktu::zona_dari_nama("Australia/Sydney").nilai.clone();
    println("w.dst_syd=" + waktu::dari_epoch_detik(
        1759593600, syd.clone()).format_iso());
    println("w.zona_galat="
        + to_string(waktu::zona_dari_nama("Mars/Olympus").galat
            .contains("tidak dikenal")));
    println("w.durasi=" + waktu::durasi_ms(3723000).ke_string());
    println("w.parse_durasi=" + to_string(
        waktu::parse_durasi("1j30m").nilai.total_ms));

    // --- desimal ---
    println("d.jumlah=" + d("0.1").tambah(d("0.2")).ke_string());
    println("d.id=" + d("1.234.567,89").ke_string());
    println("d.ribuan=" + d("1.234.567").ke_string());
    println("d.eksponen=" + d("1.5e3").ke_string());
    println("d.besar=" + d("12345678901234567890.123456789")
        .tambah(d("0.000000001")).ke_string());
    println("d.kali=" + d("123456789").kali(d("987654321"))
        .ke_string());
    println("d.bagi=" + d("2").bagi(d("3"), 10).nilai
        .ke_string());
    println("d.bagi_nol=" + d("1").bagi(d("0"), 2).galat);
    println("d.sisa=" + d("-7").sisa_bagi(d("3")).nilai
        .ke_string());
    println("d.bulat=" + d("1.005").bulatkan(2).ke_string());
    println("d.bulat_neg=" + d("-2.5").bulatkan(0).ke_string());
    println("d.pangkat=" + d("1.1").pangkat(3).ke_string());
    println("d.format=" + d("3.1").format_skala(2));
    println("d.format_id=" + d("1234567.89").ke_string_id());
    println("d.banding=" + to_string(d("0.001")
        .banding(d("0.0009"))));
    println("d.galat=" + desimal::parse("12a").galat);
    println("d.jumlah_daftar=" + desimal::jumlah_daftar(
        [d("0.1"), d("0.2"), d("0.3")]).ke_string());

    // --- iterator ---
    let v: Vec<i64> = [1, 2, 3, 4, 5, 6];
    let mut s: iterator::Saring<i64> = dari_vec(v.clone())
        .saring(|x: i64| -> bool { return x % 2 == 0; });
    println("i.saring=" + gabung_teks(s.kumpulkan()));
    let mut pt: iterator::Petakan<i64> =
        dari_vec(v.clone()).petakan(|x| x * 10);
    println("i.petakan=" + gabung_teks(pt.kumpulkan()));
    let mut rantai2: iterator::Petakan<i64> =
        dari_vec(v.clone())
            .saring(|x: i64| -> bool { return x > 2; })
            .petakan(|x| x * 100);
    println("i.rantai=" + gabung_teks(rantai2.kumpulkan()));
    let mut amb: iterator::Ambil<i64> =
        dari_vec(v.clone()).ambil_n(2);
    println("i.ambil=" + gabung_teks(amb.kumpulkan()));
    let mut lwt: iterator::Lewati<i64> =
        dari_vec(v.clone()).lewati(4);
    println("i.lewati=" + gabung_teks(lwt.kumpulkan()));
    let mut rg: iterator::Rentang =
        iterator::rentang_langkah(10, 0, 0 - 3);
    println("i.rentang_neg=" + gabung_teks(rg.kumpulkan()));
    let mut u: iterator::Ulangi<String> = ulangi("ha", 3);
    println("i.ulangi=" + join(u.kumpulkan(), "-"));
    let kata: Vec<String> = ["a", "b", "c"];
    let mut e: iterator::Enumerasi<String> =
        dari_vec(kata.clone()).enumerasi();
    e.berikutnya();
    let oe: Option<iterator::Pasangan<String>> =
        e.berikutnya();
    println("i.enumerasi=" + match oe {
        Option::Some(psg) => to_string(psg.indeks) + ":"
            + psg.nilai.clone(),
        Option::None => "?",
    });
    let kiri: Vec<i64> = [1, 2, 3];
    let kanan: Vec<i64> = [10, 20];
    let mut z: iterator::Gabungan<i64> =
        gabung(kiri.clone(), kanan.clone());
    println("i.gabung_hitung=" + to_string(z.hitung()));
    let mut c: iterator::Iter<i64> = dari_vec(v.clone());
    println("i.cari=" + to_string(c.cari(
        |x: i64| -> bool { return x > 3; }).unwrap_or(0 - 1)));
    println("i.lanjut=" + to_string(
        c.berikutnya().unwrap_or(0 - 1)));

    // --- hasil ---
    println("h.ok=" + to_string(bagi(84, 2).ambil_atau(0)));
    println("h.err=" + bagi(1, 0).galat_atau(""));
    println("h.petakan=" + to_string(
        bagi(84, 2).petakan(|x| x + 1).ambil_atau(0)));
    println("h.dan_lalu=" + to_string(bagi(84, 2).dan_lalu(
        |x: i64| -> hasil::Hasil<i64, String> {
            return bagi(x, 7);
        }).ambil_atau(0)));
    println("h.atau=" + to_string(
        bagi(1, 0).atau(bagi(10, 2)).ambil_atau(0)));
    println("h.ke_opsi=" + to_string(
        bagi(84, 2).ke_opsi().unwrap_or(0)));
    let o: Option<i64> = Option::Some(5);
    println("h.opsi_petakan=" + to_string(
        opsi_petakan(o.clone(), |x| x * 3).unwrap_or(0)));
    let kosong: Option<i64> = Option::None;
    println("h.opsi_ke_hasil=" + opsi_ke_hasil(
        kosong.clone(), "nilai kosong").galat_atau(""));
}
EOF_UNIT
if rantai "$TMP/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1; then
    catat "unit: probe terbangun rantai DZECK" 0
else
    catat "unit: probe terbangun rantai DZECK" 1
    tail -n 5 "$TMP/unit.build.log"
fi
timeout 60 "$TMP/run/unit" >"$TMP/unit.out" 2>&1
catat "unit: jalan exit 0" $?
U="$TMP/unit.out"

ada "$U" "r.digit=[123]@3-6"; catat "regex: \\d+" $?
ada "$U" "r.kelas=[123]@3-6"; catat "regex: kelas negasi" $?
ada "$U" "r.kelas_pre=[a-b]@0-3"; catat "regex: [\\w-] predefined+literal" $?
ada "$U" "r.alt=[a]@0-1"; catat "regex: alternasi urutan" $?
ada "$U" "r.malas=[<a>]@0-3"; catat "regex: malas .*?" $?
ada "$U" "r.serakah=[<a><b>]@0-6"; catat "regex: serakah .*" $?
ada "$U" "r.kurung=[aa]@0-2"; catat "regex: {2,3}?" $?
ada "$U" "r.grup_ulang=[ababab]@1-7"; catat "regex: grup berulang" $?
ada "$U" "r.jangkar=TIDAK"; catat "regex: ^ jangkar" $?
ada "$U" "r.dolar=[abc]@0-3"; catat "regex: \$ sebelum baris baru akhir" $?
ada "$U" "r.batas_kata=[halo]@5-9"; catat "regex: \\b batas kata" $?
ada "$U" "r.backref=[halo halo]@0-9"; catat "regex: backreference nomor" $?
ada "$U" "r.backref_nama=[halo halo]@0-9"; catat "regex: backreference (?P=nama)" $?
ada "$U" "r.kasus=[HALO]@0-4"; catat "regex: bendera i sebaris" $?
ada "$U" "r.dotall=[a"; catat "regex: bendera s titik semua" $?
ada "$U" "r.multibaris=[b]@2-3"; catat "regex: bendera m" $?
ada "$U" "r.hex=[AB]@1-3"; catat "regex: escape hex/unicode" $?
ada "$U" "r.kosong_loop=[aaa]@0-3"; catat "regex: (a*)* tidak menggantung" $?
ada "$U" "r.unicode=[🎉🎉]@1-3"; catat "regex: literal unicode" $?
grep -q "^r.galat_grup=grup '(' tidak ditutup" "$U"
catat "regex: galat grup Indonesia" $?
grep -q "^r.galat_lookahead=lookahead" "$U"
catat "regex: lookahead ditolak jelas" $?
grep -q "^r.galat_escape=escape tidak dikenal" "$U"
catat "regex: escape tak dikenal ditolak" $?
ada "$U" "r.katastrofik_ada=false"
catat "regex: pola katastrofik tidak cocok" $?
ada "$U" "r.katastrofik_batas=true"
catat "regex: batas langkah menghentikan backtracking" $?
ada "$U" "r.semua_jumlah=3"; catat "regex: semua()" $?
ada "$U" "r.semua_kedua=22"; catat "regex: semua() isi" $?
ada "$U" "r.pisah=a|b|c"; catat "regex: pisah()" $?
ada "$U" "r.penuh=ab"; catat "regex: cocok_penuh backtrack" $?
ada "$U" 'r.escape=a\.b\+c'; catat "regex: escape_pola" $?

ada "$U" "w.epoch=1970-01-01T00:00:00Z"; catat "waktu: epoch UTC" $?
ada "$U" "w.wib=1970-01-01T07:00:00+07:00"; catat "waktu: epoch WIB" $?
ada "$U" "w.negatif=1969-12-31T23:59:59Z"; catat "waktu: epoch negatif" $?
ada "$U" "w.kabisat2000=true"; catat "waktu: 2000 kabisat" $?
ada "$U" "w.kabisat1900=false"; catat "waktu: 1900 bukan kabisat" $?
ada "$U" "w.valid2023=false"; catat "waktu: 29 Feb 2023 tidak sah" $?
ada "$U" "w.iso_ms=1709251198500"; catat "waktu: parse ISO milidetik" $?
grep -q "^w.iso_galat=tanggal harus 1-28" "$U"
catat "waktu: galat tanggal Indonesia" $?
grep -q "^w.detik_kabisat=detik harus 0-59" "$U"
catat "waktu: detik kabisat ditolak" $?
ada "$U" "w.pola=2025-12-22T17:00:00Z"; catat "waktu: parse pola nama Indonesia" $?
grep -q "^w.pola_hari_salah=nama hari tidak cocok" "$U"
catat "waktu: nama hari diperiksa" $?
ada "$U" "w.minggu_iso=1"; catat "waktu: minggu ISO tepi tahun" $?
ada "$U" "w.tahun_iso=2026"; catat "waktu: tahun ISO tepi tahun" $?
ada "$U" "w.tambah_tahun=2025-02-28"; catat "waktu: tambah tahun jepit kabisat" $?
ada "$U" "w.selisih_hari=364"; catat "waktu: selisih hari" $?
ada "$U" "w.dst_ny_mulai=2025-03-09T03:00:00-04:00"
catat "waktu: DST New York mulai" $?
ada "$U" "w.dst_ny_akhir=2025-11-02T01:00:00-05:00"
catat "waktu: DST New York akhir" $?
ada "$U" "w.dst_syd=2025-10-05T03:00:00+11:00"
catat "waktu: DST Sydney mulai" $?
ada "$U" "w.zona_galat=true"; catat "waktu: zona tak dikenal galat" $?
ada "$U" "w.durasi=1 jam 2 menit 3 detik"; catat "waktu: durasi teks" $?
ada "$U" "w.parse_durasi=5400000"; catat "waktu: parse durasi" $?

ada "$U" "d.jumlah=0.3"; catat "desimal: 0.1+0.2=0.3" $?
ada "$U" "d.id=1234567.89"; catat "desimal: parse format Indonesia" $?
ada "$U" "d.ribuan=1234567"; catat "desimal: titik ribuan berulang" $?
ada "$U" "d.eksponen=1500"; catat "desimal: eksponen" $?
ada "$U" "d.besar=12345678901234567890.12345679"
catat "desimal: presisi 29 digit" $?
ada "$U" "d.kali=121932631112635269"; catat "desimal: kali besar eksak" $?
ada "$U" "d.bagi=0.6666666667"; catat "desimal: bagi skala+bulat" $?
grep -q "^d.bagi_nol=pembagian desimal dengan nol" "$U"
catat "desimal: bagi nol galat Indonesia" $?
ada "$U" "d.sisa=-1"; catat "desimal: sisa bagi tanda" $?
ada "$U" "d.bulat=1.01"; catat "desimal: 1.005 bulat skala 2" $?
ada "$U" "d.bulat_neg=-3"; catat "desimal: -2.5 menjauhi nol" $?
ada "$U" "d.pangkat=1.331"; catat "desimal: pangkat eksak" $?
ada "$U" "d.format=3.10"; catat "desimal: format skala tetap" $?
ada "$U" "d.format_id=1.234.567,89"; catat "desimal: format Indonesia" $?
ada "$U" "d.banding=1"; catat "desimal: banding skala beda" $?
grep -q "^d.galat=karakter tidak sah" "$U"
catat "desimal: galat parse Indonesia berposisi" $?
ada "$U" "d.jumlah_daftar=0.6"; catat "desimal: jumlah daftar" $?

ada "$U" "i.saring=2,4,6"; catat "iterator: saring malas" $?
ada "$U" "i.petakan=10,20,30,40,50,60"; catat "iterator: petakan" $?
ada "$U" "i.rantai=300,400,500,600"; catat "iterator: adapter berantai" $?
ada "$U" "i.ambil=1,2"; catat "iterator: ambil_n" $?
ada "$U" "i.lewati=5,6"; catat "iterator: lewati" $?
ada "$U" "i.rentang_neg=10,7,4,1"; catat "iterator: rentang langkah negatif" $?
ada "$U" "i.ulangi=ha-ha-ha"; catat "iterator: ulangi" $?
ada "$U" "i.enumerasi=1:b"; catat "iterator: enumerasi" $?
ada "$U" "i.gabung_hitung=2"; catat "iterator: gabung zip terpendek" $?
ada "$U" "i.cari=4"; catat "iterator: cari berhenti di temuan" $?
ada "$U" "i.lanjut=5"; catat "iterator: lanjut sesudah cari" $?

ada "$U" "h.ok=42"; catat "hasil: Ok ambil_atau" $?
ada "$U" "h.err=pembagi tidak boleh nol"; catat "hasil: Err galat" $?
ada "$U" "h.petakan=43"; catat "hasil: petakan" $?
ada "$U" "h.dan_lalu=6"; catat "hasil: dan_lalu propagasi" $?
ada "$U" "h.atau=5"; catat "hasil: atau cadangan" $?
ada "$U" "h.ke_opsi=42"; catat "hasil: ke_opsi" $?
ada "$U" "h.opsi_petakan=15"; catat "hasil: opsi_petakan" $?
ada "$U" "h.opsi_ke_hasil=nilai kosong"; catat "hasil: opsi_ke_hasil" $?

# --- 4. Panic Hasil::ambil pada Err ----------------------------------
cat >"$TMP/panik.dzeck" <<'EOF_PANIK'
use stdlib::hasil;
fn main() {
    let g: hasil::Hasil<i64, String> =
        hasil::Hasil::Err("rusak");
    println(g.ambil());
}
EOF_PANIK
if rantai "$TMP/panik.dzeck" "$TMP/run/panik" \
        >"$TMP/panik.build.log" 2>&1; then
    "$TMP/run/panik" >"$TMP/panik.out" 2>&1
    KODE=$?
    [ "$KODE" -eq 101 ]
    catat "hasil: ambil pada Err panic exit 101" $?
    grep -q "Hasil::ambil dipanggil pada Err" "$TMP/panik.out"
    catat "hasil: pesan panic Indonesia" $?
else
    catat "hasil: ambil pada Err panic exit 101" 1
    catat "hasil: pesan panic Indonesia" 1
    tail -n 5 "$TMP/panik.build.log"
fi

echo "Hasil stdlib2-test: $LULUS/$TOTAL lulus."
[ "$LULUS" -eq "$TOTAL" ]
