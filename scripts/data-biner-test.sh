#!/bin/sh
# Tes Batch C data/biner DZECK: stdlib/bytes.dzeck (byte mentah
# tanpa batas NUL), stdlib/base64.dzeck (RFC 4648 + MIME +
# URL-safe), stdlib/peta.dzeck (hash map kunci String/i64/Bytes,
# FNV-1a), stdlib/xml.dzeck dan stdlib/yaml.dzeck (parser
# subset, galat berbaris Indonesia), lewat probe unit tertanam
# dan contoh examples/data_biner.dzeck.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, sesudah itu generasi-1 yang
# mengompilasi program tes. Probe kedua memeriksa modul
# bersarang (base64/peta mengimpor bytes) diimpor sebelum
# bytes itu sendiri dan bersama http/server/saluran, supaya
# tipe bytes::Bytes tetap satu dan tanda tangan extern libc
# yang sama tidak bentrok.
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

# --- 2. Contoh data_biner terbangun dan jalan ------------------------
if rantai examples/data_biner.dzeck "$TMP/run/data_biner" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/data_biner.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/data_biner.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
mkdir -p "$TMP/contoh"
(cd "$TMP/contoh" && "$TMP/run/data_biner") \
    >"$TMP/contoh.out" 2>&1
catat "contoh: jalan exit 0" $?
ada "$TMP/contoh.out" "bytes.hex=00ff41445a45434b"
catat "contoh: hex byte 0x00 0xff utuh" $?
ada "$TMP/contoh.out" "berkas.sama=true"
catat "contoh: roundtrip berkas biner sama persis" $?
HEX_BIN="$(od -An -tx1 "$TMP/contoh/data_biner.bin" | tr -d ' \n')"
[ "$HEX_BIN" = "00ff41445a45434b" ]
catat "contoh: isi data_biner.bin persis 00 ff 41 44 5a 45 43 4b" $?
ada "$TMP/contoh.out" "base64=AP9BRFpFQ0s="
catat "contoh: base64 byte mentah" $?
[ "$(printf '\000\377ADZECK' | base64)" = "AP9BRFpFQ0s=" ]
catat "contoh: base64 cocok coreutils" $?
ada "$TMP/contoh.out" "peta.byte=99"
catat "contoh: peta kunci Bytes" $?
ada "$TMP/contoh.out" "xml.buku.teks=DZECK15000"
catat "contoh: xml teks gabungan" $?
ada "$TMP/contoh.out" "yaml.tags=cli,data"
catat "contoh: yaml daftar teks" $?

# --- 3. Probe unit -----------------------------------------------------
cat >"$TMP/unit.dzeck" <<'EOF_UNIT'
use stdlib::bytes;
use stdlib::base64;
use stdlib::peta;
use stdlib::xml;
use stdlib::yaml;

fn bt(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn urai_xml(s: String) -> xml::Dokumen {
    let t: String = s.clone();
    return xml::parse(&t);
}

fn urai_yaml(s: String) -> yaml::Dokumen {
    let t: String = s.clone();
    return yaml::parse(&t);
}

fn main() {
    let argv: Vec<String> = args();
    let dir: String = argv[1].clone();

    // --- bytes ---
    let mut b: bytes::Bytes = bytes::baru();
    println("b.push0=" + bt(b.push(0)));
    println("b.push255=" + bt(b.push(255)));
    println("b.push65=" + bt(b.push(65)));
    println("b.push256=" + bt(b.push(256)));
    println("b.pushneg=" + bt(b.push(0 - 1)));
    println("b.panjang=" + to_string(b.panjang()));
    println("b.ambil=" + to_string(b.ambil(0)) + ","
        + to_string(b.ambil(1)) + "," + to_string(b.ambil(2))
        + "," + to_string(b.ambil(3)));
    println("b.hex=" + b.hex());
    println("b.ada_nul=" + bt(b.ada_nul()));
    println("b.utuh_none=" + bt(b.ke_string_utuh().is_none()));
    println("b.cari255=" + to_string(b.cari(255)));
    println("b.cari66=" + to_string(b.cari(66)));
    let teks: String = "héllo";
    let s: bytes::Bytes = bytes::dari_string(&teks);
    println("b.utf8_panjang=" + to_string(s.panjang()));
    println("b.utf8_hex=" + s.hex());
    println("b.utf8_balik=" + s.ke_string());
    println("b.utuh_some="
        + s.ke_string_utuh().unwrap_or("?"));
    let mut salinan: bytes::Bytes = b.salin();
    salinan.taruh(2, 66);
    println("b.salin_mandiri=" + b.hex() + "/" + salinan.hex());
    println("b.potong=" + b.potong(1, 99).hex());
    println("b.potong_kosong=" + b.potong(2, 1).hex());
    let mut c: bytes::Bytes = b.salin();
    println("b.sisip=" + bt(c.sisip(1, 66)) + ":" + c.hex());
    println("b.hapus=" + to_string(c.hapus(0)) + ":" + c.hex());
    println("b.pop=" + to_string(c.pop()) + ":" + c.hex());
    let hexteks: String = "00 FF 41";
    let dari_hex: bytes::Hasil = bytes::dari_hex(&hexteks);
    println("b.dari_hex=" + dari_hex.data.hex() + ":"
        + bt(dari_hex.data.sama(&b)));
    let hexrusak: String = "0g";
    println("b.hex_galat="
        + bytes::dari_hex(&hexrusak).galat);
    let hexganjil: String = "abc";
    println("b.hex_ganjil="
        + bytes::dari_hex(&hexganjil).galat);
    let mut daftar: Vec<i64> = [1, 256, 2];
    println("b.dari_daftar_rusak="
        + to_string(bytes::dari_daftar(&daftar).panjang()));
    println("b.dari_daftar_longgar="
        + bytes::dari_daftar_longgar(&daftar).hex());
    println("b.ulangi=" + bytes::ulangi(65, 3).hex());
    // Berkas: tulis, tambah, baca lagi.
    let jalur: String = dir.clone() + "/uji.bin";
    println("b.tulis=" + bt(b.tulis_ke_berkas(jalur.clone())));
    println("b.tambah=" + bt(s.tambah_ke_berkas(jalur.clone())));
    let baca: bytes::Hasil = bytes::baca_berkas(jalur.clone());
    println("b.baca_hex=" + baca.data.hex());
    println("b.baca_galat=[" + baca.galat + "]");
    let hilang: bytes::Hasil =
        bytes::baca_berkas(dir.clone() + "/tidak-ada.bin");
    println("b.hilang_galat=" + hilang.galat);
    // Besar: 200000 byte pola, roundtrip berkas + checksum.
    let mut besar: bytes::Bytes = bytes::dengan_kapasitas(16);
    let mut i: i64 = 0;
    while i < 200000 {
        besar.push(i % 256);
        i = i + 1;
    }
    let jalur_besar: String = dir.clone() + "/besar.bin";
    besar.tulis_ke_berkas(jalur_besar.clone());
    let baca_besar: bytes::Hasil =
        bytes::baca_berkas(jalur_besar);
    println("b.besar_sama="
        + bt(baca_besar.data.sama(&besar)));
    let mut checksum: i64 = 0;
    i = 0;
    while i < baca_besar.data.panjang() {
        checksum = checksum + baca_besar.data.ambil(i);
        i = i + 1;
    }
    println("b.besar_checksum=" + to_string(checksum));

    // --- base64 ---
    let vektor: Vec<String> = ["", "f", "fo", "foo", "foob",
        "fooba", "foobar"];
    let mut j: usize = 0;
    while j < vektor.len() {
        let t: String = vektor[j].clone();
        println("b64.vektor=" + base64::encode_teks(&t));
        j = j + 1;
    }
    let mut mentah: bytes::Bytes = bytes::baru();
    mentah.push(0);
    mentah.push(255);
    mentah.push(254);
    println("b64.mentah=" + base64::encode(&mentah));
    println("b64.url=" + base64::encode_url(&mentah));
    let terkode: String = base64::encode(&mentah);
    let terdekode: bytes::Hasil = base64::decode(&terkode);
    println("b64.roundtrip=" + terdekode.data.hex() + ":"
        + bt(terdekode.data.sama(&mentah)));
    let url: String = base64::encode_url(&mentah);
    println("b64.url_roundtrip="
        + base64::decode_url(&url).data.hex());
    let halo: String = "aGFsbyBkdW5pYQ==";
    println("b64.teks=" + base64::decode_teks(&halo).teks);
    let spasi: String = "aGFs\nbyBk\r\ndW5p YQ==";
    println("b64.spasi=" + base64::decode_teks(&spasi).teks);
    let rusak1: String = "aGFs!";
    println("b64.galat1=" + base64::decode(&rusak1).galat);
    let rusak2: String = "aGF";
    println("b64.galat2=" + base64::decode(&rusak2).galat);
    let rusak3: String = "aG=sbw==";
    println("b64.galat3=" + base64::decode(&rusak3).galat);
    let rusak4: String = "aGFsbw===";
    println("b64.galat4=" + base64::decode(&rusak4).galat);
    println("b64.valid=" + bt(base64::valid(&spasi)) + "/"
        + bt(base64::valid(&rusak1)));
    let nul: String = "AA==";
    println("b64.nul_galat=" + base64::decode_teks(&nul).galat);
    println("b64.nul_hex=" + base64::decode(&nul).data.hex());
    let panjang60: bytes::Bytes = bytes::ulangi(65, 60);
    let mime: String = base64::encode_mime(&panjang60);
    let baris_mime: Vec<String> = split(mime, "\n");
    println("b64.mime_baris=" + to_string(baris_mime.len()));
    println("b64.mime_baris1=" + baris_mime[0].clone());
    println("b64.mime_baris2=" + baris_mime[1].clone());

    // --- peta ---
    let kosong: String = "";
    println("p.hash_kosong=" + to_string(peta::hash_teks(&kosong)));
    let huruf_a: String = "a";
    println("p.hash_a=" + to_string(peta::hash_teks(&huruf_a)));
    let foobar: String = "foobar";
    println("p.hash_foobar="
        + to_string(peta::hash_teks(&foobar)));
    println("p.hash_bulat0=" + to_string(peta::hash_bulat(0)));
    println("p.hash_bulat_neg="
        + to_string(peta::hash_bulat(0 - 1)));
    let mut p: peta::Peta = peta::baru();
    println("p.sisip_baru=" + bt(p.sisip_teks("apel", 3)));
    println("p.sisip_ganti=" + bt(p.sisip_teks("apel", 5)));
    p.sisip_bulat(42, 7);
    let apel: String = "apel";
    println("p.apel=" + to_string(p.ambil_teks(&apel)
        .unwrap_or(0 - 1)));
    println("p.42=" + to_string(p.ambil_bulat(42)
        .unwrap_or(0 - 1)));
    println("p.tidak_ada=" + bt(p.ambil_bulat(43).is_none()));
    let mut kunci: bytes::Bytes = bytes::baru();
    kunci.push(0);
    kunci.push(255);
    p.sisip_byte(&kunci, 99);
    println("p.byte=" + to_string(p.ambil_byte(&kunci)
        .unwrap_or(0 - 1)));
    kunci.taruh(1, 254);
    println("p.byte_berubah=" + bt(p.ambil_byte(&kunci)
        .is_none()));
    kunci.taruh(1, 255);
    println("p.byte_hapus=" + bt(p.hapus_byte(&kunci)) + "/"
        + bt(p.ada_byte(&kunci)));
    p.sisip(peta::Kunci::Teks("nama"),
        peta::Nilai::Teks("DZECK"));
    let knama: peta::Kunci = peta::Kunci::Teks("nama");
    let vnama: peta::Nilai = p.ambil(&knama)
        .unwrap_or(peta::Nilai::Bulat(0));
    println("p.nilai_teks=" + peta::jenis_nilai(&vnama) + ":"
        + peta::nilai_sebagai_teks(&vnama));
    let nama: String = "nama";
    println("p.nilai_teks_bukan_bulat="
        + bt(p.ambil_teks(&nama).is_none()));
    println("p.jumlah=" + to_string(p.jumlah()));
    println("p.kunci_teks_jumlah="
        + to_string(p.kunci_teks().len()));
    // Stres: tumbuh, hapus separuh, rantai probing utuh.
    let mut q: peta::Peta = peta::baru();
    i = 0;
    while i < 1000 {
        q.sisip_bulat(i, i * 2);
        i = i + 1;
    }
    println("p.stres_jumlah=" + to_string(q.jumlah()));
    println("p.stres_ember=" + to_string(q.kapasitas_ember()));
    let mut total: i64 = 0;
    i = 0;
    while i < 1000 {
        total = total + q.ambil_bulat(i).unwrap_or(0 - 1);
        i = i + 1;
    }
    println("p.stres_total=" + to_string(total));
    i = 0;
    while i < 1000 {
        if i % 2 == 0 { q.hapus_bulat(i); }
        i = i + 1;
    }
    println("p.stres_sisa=" + to_string(q.jumlah()) + ":"
        + to_string(q.ambil_bulat(999).unwrap_or(0 - 1)) + ":"
        + bt(q.ambil_bulat(998).is_none()));
    let ks: Vec<i64> = q.kunci_bulat();
    let mut jumlah_kunci: i64 = 0;
    let mut m: usize = 0;
    while m < ks.len() {
        jumlah_kunci = jumlah_kunci + ks[m];
        m = m + 1;
    }
    println("p.stres_kunci=" + to_string(ks.len()) + ":"
        + to_string(jumlah_kunci));
    q.sisip_bulat(998, 12345);
    println("p.stres_sisip_lagi="
        + to_string(q.ambil_bulat(998).unwrap_or(0 - 1)) + ":"
        + to_string(q.jumlah()));
    q.bersihkan();
    println("p.bersihkan=" + to_string(q.jumlah()) + ":"
        + bt(q.kosongkah()));

    // --- xml ---
    let dok: xml::Dokumen = urai_xml(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        + "<!-- katalog -->\n"
        + "<katalog xmlns:x=\"urn:x\">"
        + "<buku id=\"1\" lang='id'>"
        + "<judul>DZECK &amp; Kawan</judul>"
        + "<harga>15000</harga><kosong/></buku>"
        + "<buku id=\"2\"><judul>"
        + "<![CDATA[Byte <0x00> & mentah]]>"
        + "</judul></buku></katalog>");
    println("x.galat=[" + dok.galat + "]");
    println("x.akar=" + dok.akar.nama);
    println("x.ns=" + xml::atribut(&dok.akar, "xmlns:x"));
    println("x.anak=" + to_string(xml::jumlah_anak(&dok.akar)));
    let buku: xml::Elemen =
        xml::anak_pertama(&dok.akar, "buku")
            .unwrap_or(xml::elemen_kosong());
    println("x.buku=" + xml::atribut(&buku, "id") + "/"
        + xml::atribut(&buku, "lang") + "/"
        + bt(xml::ada_atribut(&buku, "tidak")));
    let judul: xml::Elemen =
        xml::anak_pertama(&buku, "judul")
            .unwrap_or(xml::elemen_kosong());
    println("x.judul=" + judul.teks);
    let semua_buku: Vec<xml::Elemen> =
        xml::anak_semua(&dok.akar, "buku");
    println("x.semua_buku=" + to_string(semua_buku.len())
        + ":" + xml::teks_gabung(&semua_buku[1]));
    let tulis_xml: String = xml::ke_string(&dok.akar);
    println("x.ke_string=" + tulis_xml.clone());
    let dok_lagi: xml::Dokumen = urai_xml(tulis_xml);
    println("x.roundtrip=" + dok_lagi.galat + ":"
        + xml::teks_gabung(&dok_lagi.akar));
    let ent: xml::Dokumen = urai_xml(
        "<a>&lt;x&gt; &quot;q&quot; &apos;s&apos; "
        + "&#65;&#x42;</a>");
    println("x.entitas=" + ent.akar.teks);
    let dt: xml::Dokumen = urai_xml(
        "<!DOCTYPE a [ <!ENTITY x \"y>z\"> ]><a>isi</a>");
    println("x.doctype=" + dt.galat + ":" + dt.akar.teks);
    println("x.galat_cocok=" + urai_xml("<a><b></a>").galat);
    println("x.galat_tutup=" + urai_xml("<a>").galat);
    println("x.galat_kutip=" + urai_xml("<a x=1/>").galat);
    println("x.galat_ganda="
        + urai_xml("<a x=\"1\" x=\"2\"/>").galat);
    println("x.galat_entitas="
        + urai_xml("<a>&tidak;</a>").galat);
    println("x.galat_luar=" + urai_xml("teks<a/>").galat);
    println("x.galat_akar2=" + urai_xml("<a/><b/>").galat);
    println("x.galat_baris="
        + urai_xml("<a>\n<b>\n</c>\n</a>").galat);
    let campur: xml::Dokumen =
        urai_xml("<p>Halo <b>dunia</b> lagi</p>");
    println("x.campur=" + campur.akar.teks + "|"
        + xml::teks_gabung(&campur.akar));

    // --- yaml ---
    let ydok: yaml::Dokumen = urai_yaml(
        "judul: DZECK # komentar\nversi: 3\nrasio: 1.5\n"
        + "aktif: true\nkosong:\nnothing: ~\nserver:\n"
        + "  port: 8080\n  host: \"local\\thost\"\n"
        + "tags:\n  - cli\n  - data\npengguna:\n"
        + "  - nama: Ani\n    umur: 30\n"
        + "  - nama: Budi\n    umur: 25\n"
        + "flow: [1, dua, true, [3, 4]]\n"
        + "peta_flow: {a: 1, b: dua}\nhex: 0xFF\n"
        + "besar: 1_000\n");
    println("y.galat=[" + ydok.galat + "]");
    println("y.judul=" + yaml::teks(&ydok, "judul", ""));
    println("y.versi=" + to_string(yaml::bulat(&ydok,
        "versi", 0)));
    println("y.rasio=" + to_string(yaml::angka(&ydok,
        "rasio", 0.0)));
    println("y.aktif=" + bt(yaml::logika(&ydok, "aktif",
        false)));
    let nilai_kosong: yaml::Nilai =
        yaml::ambil(&ydok, "kosong");
    println("y.kosong=" + yaml::jenis(&nilai_kosong));
    println("y.port=" + to_string(yaml::bulat(&ydok,
        "server.port", 80)));
    println("y.host=" + yaml::teks(&ydok, "server.host", ""));
    println("y.tags="
        + join(yaml::daftar_teks(&ydok, "tags"), ","));
    println("y.pengguna=" + yaml::teks(&ydok,
        "pengguna.0.nama", "") + ":"
        + to_string(yaml::bulat(&ydok, "pengguna.1.umur", 0)));
    println("y.flow=" + yaml::teks(&ydok, "flow.1", "") + ":"
        + to_string(yaml::bulat(&ydok, "flow.3.1", 0)) + ":"
        + to_string(yaml::bulat(&ydok, "peta_flow.a", 0)));
    println("y.hex_besar=" + to_string(yaml::bulat(&ydok,
        "hex", 0)) + ":" + to_string(yaml::bulat(&ydok,
        "besar", 0)));
    println("y.ada=" + bt(yaml::ada(&ydok, "server.port"))
        + "/" + bt(yaml::ada(&ydok, "server.tidak")));
    let tulis_yaml: String = yaml::ke_string(&ydok.akar);
    let ydok2: yaml::Dokumen = urai_yaml(tulis_yaml);
    println("y.roundtrip=" + ydok2.galat + ":"
        + yaml::teks(&ydok2, "pengguna.1.nama", "") + ":"
        + to_string(yaml::bulat(&ydok2, "flow.3.0", 0)) + ":"
        + yaml::teks(&ydok2, "server.host", ""));
    let blok: yaml::Dokumen = urai_yaml(
        "literal: |\n  baris satu\n  baris dua\n"
        + "strip: |-\n  tanpa akhir\n"
        + "lipat: >\n  kata satu\n  kata dua\n\n"
        + "  paragraf baru\nsesudah: ya\n");
    println("y.blok_galat=[" + blok.galat + "]");
    print("y.literal=" + yaml::teks(&blok, "literal", ""));
    println("y.strip=" + yaml::teks(&blok, "strip", ""));
    print("y.lipat=" + yaml::teks(&blok, "lipat", ""));
    println("y.sesudah=" + yaml::teks(&blok, "sesudah", ""));
    let sejajar: yaml::Dokumen =
        urai_yaml("tags:\n- a\n- b\nlain: 1\n");
    println("y.sejajar=" + sejajar.galat + ":"
        + join(yaml::daftar_teks(&sejajar, "tags"), ",")
        + ":" + to_string(yaml::bulat(&sejajar, "lain", 0)));
    let penanda: yaml::Dokumen = urai_yaml("---\na: 1\n...\n");
    println("y.penanda=" + penanda.galat + ":"
        + to_string(yaml::bulat(&penanda, "a", 0)));
    println("y.galat_ganda=" + urai_yaml("a: 1\na: 2\n").galat);
    println("y.galat_tab="
        + urai_yaml("a:\n\tb: 1\n").galat);
    println("y.galat_indent="
        + urai_yaml("a: 1\n  b: 2\n").galat);
    println("y.galat_anchor="
        + urai_yaml("a: &jangkar 1\n").galat);
    println("y.galat_merge=" + urai_yaml("<<: 1\n").galat);
    println("y.galat_kutip="
        + urai_yaml("a: \"tidak ditutup\n").galat);
    println("y.galat_dok2="
        + urai_yaml("---\na: 1\n---\nb: 2\n").galat);
    println("y.galat_flow=" + urai_yaml("a: [1, 2\n").galat);
    let kutip: yaml::Dokumen = urai_yaml(
        "a: 'it''s'\nb: \"x\\u0041y\"\n\"kunci spasi\": 7\n");
    println("y.kutip=" + kutip.galat + ":"
        + yaml::teks(&kutip, "a", "") + ":"
        + yaml::teks(&kutip, "b", "") + ":"
        + to_string(yaml::bulat(&kutip, "kunci spasi", 0)));
    let akar_daftar: yaml::Dokumen =
        urai_yaml("- satu\n- 2\n- true\n");
    println("y.akar_daftar=" + akar_daftar.galat + ":"
        + yaml::jenis(&akar_daftar.akar) + ":"
        + to_string(yaml::panjang(&akar_daftar.akar)));
}
EOF_UNIT

if rantai "$TMP/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1; then
    catat "probe unit terbangun rantai DZECK" 0
else
    catat "probe unit terbangun rantai DZECK" 1
    tail -n 5 "$TMP/unit.build.log"
fi
mkdir -p "$TMP/run/berkas"
"$TMP/run/unit" "$TMP/run/berkas" >"$TMP/unit.out" 2>&1
catat "probe unit jalan exit 0" $?
U="$TMP/unit.out"

# bytes
ada "$U" "b.push256=false"
catat "bytes: push 256 ditolak" $?
ada "$U" "b.pushneg=false"
catat "bytes: push -1 ditolak" $?
ada "$U" "b.ambil=0,255,65,-1"
catat "bytes: ambil 0x00/0xff/65 dan luar rentang -1" $?
ada "$U" "b.hex=00ff41"
catat "bytes: hex" $?
ada "$U" "b.utuh_none=true"
catat "bytes: ke_string_utuh None bila ada NUL" $?
ada "$U" "b.cari255=1"
catat "bytes: cari byte" $?
ada "$U" "b.utf8_hex=68c3a96c6c6f"
catat "bytes: dari_string byte UTF-8" $?
ada "$U" "b.salin_mandiri=00ff41/00ff42"
catat "bytes: salin mandiri dari asal" $?
ada "$U" "b.potong=ff41"
catat "bytes: potong dijepit batas" $?
ada "$U" "b.sisip=true:0042ff41"
catat "bytes: sisip menggeser" $?
ada "$U" "b.hapus=0:42ff41"
catat "bytes: hapus mengembalikan nilai" $?
ada "$U" "b.pop=65:42ff"
catat "bytes: pop" $?
ada "$U" "b.dari_hex=00ff41:true"
catat "bytes: dari_hex sama" $?
ada "$U" "b.hex_galat=karakter bukan heksadesimal 'g' pada posisi 2"
catat "bytes: galat hex berposisi Indonesia" $?
ada "$U" "b.hex_ganjil=jumlah digit heksadesimal ganjil, satu digit terakhir tidak berpasangan"
catat "bytes: galat hex ganjil" $?
ada "$U" "b.dari_daftar_rusak=0"
catat "bytes: dari_daftar nilai rusak kosong" $?
ada "$U" "b.dari_daftar_longgar=010002"
catat "bytes: dari_daftar_longgar modulo 256" $?
ada "$U" "b.baca_hex=00ff4168c3a96c6c6f"
catat "bytes: tulis+tambah+baca berkas biner utuh" $?
grep -qF "b.hilang_galat=tidak bisa membuka berkas '" "$U"
catat "bytes: galat berkas hilang Indonesia" $?
ada "$U" "b.besar_sama=true"
catat "bytes: roundtrip berkas 200000 byte" $?
ada "$U" "b.besar_checksum=25493856"
catat "bytes: checksum 200000 byte pola" $?
[ "$(od -An -tx1 "$TMP/run/berkas/uji.bin" | tr -d ' \n')" \
    = "00ff4168c3a96c6c6f" ]
catat "bytes: isi berkas di disk persis byte-nya" $?

# base64
for v in "" "Zg==" "Zm8=" "Zm9v" "Zm9vYg==" "Zm9vYmE=" "Zm9vYmFy"; do
    ada "$U" "b64.vektor=$v"
    catat "base64: vektor RFC 4648 [$v]" $?
done
ada "$U" "b64.mentah=AP/+"
catat "base64: byte 00 ff fe baku" $?
ada "$U" "b64.url=AP_-"
catat "base64: URL-safe tanpa padding" $?
ada "$U" "b64.roundtrip=00fffe:true"
catat "base64: roundtrip byte mentah" $?
ada "$U" "b64.url_roundtrip=00fffe"
catat "base64: roundtrip URL-safe" $?
ada "$U" "b64.spasi=halo dunia"
catat "base64: whitespace MIME diabaikan" $?
ada "$U" "b64.galat1=karakter bukan base64 '!' pada posisi 5"
catat "base64: galat karakter berposisi" $?
ada "$U" "b64.galat2=panjang base64 3 bukan kelipatan empat"
catat "base64: galat panjang" $?
ada "$U" "b64.galat3=karakter base64 sesudah padding '=' pada posisi 4"
catat "base64: galat sesudah padding" $?
ada "$U" "b64.galat4=padding '=' base64 lebih dari dua pada posisi 9"
catat "base64: galat padding berlebih" $?
ada "$U" "b64.valid=true/false"
catat "base64: valid" $?
grep -qF "b64.nul_galat=hasil dekode base64 memuat byte 0x00" "$U"
catat "base64: decode_teks menolak NUL" $?
ada "$U" "b64.nul_hex=00"
catat "base64: decode byte NUL utuh" $?
ada "$U" "b64.mime_baris=2"
catat "base64: MIME terpotong baris" $?
ada "$U" "b64.mime_baris1=QUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFB"
catat "base64: MIME baris pertama 76 karakter" $?
ada "$U" "b64.mime_baris2=QUFB"
catat "base64: MIME baris kedua" $?

# peta
ada "$U" "p.hash_kosong=-3750763034362895579"
catat "peta: FNV-1a kosong = offset basis" $?
ada "$U" "p.hash_a=-5808556873153909620"
catat "peta: FNV-1a 'a' vektor baku" $?
ada "$U" "p.hash_foobar=-8821353812377114648"
catat "peta: FNV-1a 'foobar' vektor baku" $?
ada "$U" "p.hash_bulat0=-6284781860667377211"
catat "peta: hash_bulat 0 delapan byte" $?
ada "$U" "p.hash_bulat_neg=-8289690350564177859"
catat "peta: hash_bulat -1 byte 255 semua" $?
ada "$U" "p.sisip_baru=true"
catat "peta: sisip kunci baru" $?
ada "$U" "p.sisip_ganti=false"
catat "peta: sisip ganti nilai lama" $?
ada "$U" "p.apel=5"
catat "peta: ambil kunci String nilai terganti" $?
ada "$U" "p.42=7"
catat "peta: ambil kunci i64" $?
ada "$U" "p.byte=99"
catat "peta: ambil kunci Bytes 00 ff" $?
ada "$U" "p.byte_berubah=true"
catat "peta: kunci Bytes disalin, ubah asal tidak berpengaruh" $?
ada "$U" "p.byte_hapus=true/false"
catat "peta: hapus kunci Bytes" $?
ada "$U" "p.nilai_teks=teks:DZECK"
catat "peta: nilai String bentuk umum" $?
ada "$U" "p.jumlah=3"
catat "peta: jumlah tiga jenis kunci" $?
ada "$U" "p.stres_jumlah=1000"
catat "peta: stres 1000 sisip tumbuh" $?
ada "$U" "p.stres_ember=2048"
catat "peta: ember tumbuh pangkat dua" $?
ada "$U" "p.stres_total=999000"
catat "peta: stres semua nilai terbaca" $?
ada "$U" "p.stres_sisa=500:1998:true"
catat "peta: hapus separuh, rantai probing utuh" $?
ada "$U" "p.stres_kunci=500:250000"
catat "peta: iterasi kunci_bulat lengkap" $?
ada "$U" "p.stres_sisip_lagi=12345:501"
catat "peta: sisip lagi memakai tombstone" $?
ada "$U" "p.bersihkan=0:true"
catat "peta: bersihkan" $?

# xml
ada "$U" "x.galat=[]"
catat "xml: dokumen lengkap sah" $?
ada "$U" "x.akar=katalog"
catat "xml: elemen akar" $?
ada "$U" "x.ns=urn:x"
catat "xml: atribut namespace apa adanya" $?
ada "$U" "x.buku=1/id/false"
catat "xml: atribut kutip ganda/tunggal" $?
ada "$U" "x.judul=DZECK & Kawan"
catat "xml: entitas amp di teks" $?
ada "$U" "x.semua_buku=2:Byte <0x00> & mentah"
catat "xml: CDATA mentah" $?
ada "$U" 'x.ke_string=<katalog xmlns:x="urn:x"><buku id="1" lang="id"><judul>DZECK &amp; Kawan</judul><harga>15000</harga><kosong/></buku><buku id="2"><judul>Byte &lt;0x00&gt; &amp; mentah</judul></buku></katalog>'
catat "xml: ke_string escape persis" $?
ada "$U" "x.roundtrip=:DZECK & Kawan15000Byte <0x00> & mentah"
catat "xml: roundtrip ke_string parse lagi" $?
ada "$U" "x.entitas=<x> \"q\" 's' AB"
catat "xml: entitas bernama dan referensi karakter" $?
ada "$U" "x.doctype=:isi"
catat "xml: DOCTYPE subset internal dilewati" $?
ada "$U" "x.galat_cocok=baris 1: tag penutup </a> tidak cocok dengan <b>"
catat "xml: galat tag tidak cocok" $?
ada "$U" "x.galat_tutup=baris 1: elemen <a> tidak ditutup"
catat "xml: galat elemen tidak ditutup" $?
ada "$U" "x.galat_kutip=baris 1: nilai atribut harus berkutip"
catat "xml: galat atribut tanpa kutip" $?
ada "$U" "x.galat_ganda=baris 1: atribut 'x' ganda pada elemen <a>"
catat "xml: galat atribut ganda" $?
ada "$U" "x.galat_entitas=baris 1: entitas tidak dikenal '&tidak;'"
catat "xml: galat entitas tak dikenal" $?
ada "$U" "x.galat_luar=baris 1: diharapkan elemen akar, ditemukan teks di luar elemen"
catat "xml: galat teks di luar akar" $?
ada "$U" "x.galat_baris=baris 3: tag penutup </c> tidak cocok dengan <b>"
catat "xml: galat nomor baris benar" $?
ada "$U" "x.campur=Halo  lagi|Halo  lagidunia"
catat "xml: teks campur gabungan langsung" $?

# yaml
ada "$U" "y.galat=[]"
catat "yaml: dokumen lengkap sah" $?
ada "$U" "y.judul=DZECK"
catat "yaml: skalar teks + komentar" $?
ada "$U" "y.versi=3"
catat "yaml: bulat" $?
ada "$U" "y.rasio=1.5"
catat "yaml: pecahan" $?
ada "$U" "y.aktif=true"
catat "yaml: bool" $?
ada "$U" "y.kosong=kosong"
catat "yaml: nilai kosong null" $?
ada "$U" "y.port=8080"
catat "yaml: peta bersarang jalur bertitik" $?
ada "$U" "y.tags=cli,data"
catat "yaml: daftar indentasi" $?
ada "$U" "y.pengguna=Ani:25"
catat "yaml: daftar berisi peta" $?
ada "$U" "y.flow=dua:4:1"
catat "yaml: flow daftar dan peta bersarang" $?
ada "$U" "y.hex_besar=255:1000"
catat "yaml: bulat hex dan garis bawah" $?
ada "$U" "y.ada=true/false"
catat "yaml: ada jalur" $?
printf 'y.roundtrip=:Budi:3:local\thost\n' >"$TMP/yaml-roundtrip.txt"
grep -qxF -f "$TMP/yaml-roundtrip.txt" "$U"
catat "yaml: roundtrip ke_string parse lagi" $?
ada "$U" "y.literal=baris satu"
catat "yaml: block scalar literal baris pertama" $?
ada "$U" "baris dua"
catat "yaml: block scalar literal baris kedua" $?
ada "$U" "y.strip=tanpa akhir"
catat "yaml: block scalar strip |-" $?
ada "$U" "y.lipat=kata satu kata dua"
catat "yaml: block scalar folded >" $?
ada "$U" "paragraf baru"
catat "yaml: folded paragraf sesudah baris kosong" $?
ada "$U" "y.sejajar=:a,b:1"
catat "yaml: daftar sejajar indentasi kunci" $?
ada "$U" "y.penanda=:1"
catat "yaml: penanda --- dan ..." $?
ada "$U" "y.galat_ganda=baris 2: kunci 'a' ganda"
catat "yaml: galat kunci ganda berbaris" $?
ada "$U" "y.galat_tab=baris 2: tab tidak diperbolehkan untuk indentasi"
catat "yaml: galat tab indentasi" $?
ada "$U" "y.galat_indent=baris 2: indentasi tidak terduga sesudah nilai sebaris"
catat "yaml: galat indentasi" $?
ada "$U" "y.galat_anchor=baris 1: anchor/alias/tag YAML ('&') tidak didukung subset ini"
catat "yaml: anchor ditolak jelas" $?
ada "$U" "y.galat_merge=baris 1: merge key '<<' tidak didukung subset ini"
catat "yaml: merge key ditolak jelas" $?
ada "$U" "y.galat_kutip=baris 1: string berkutip ganda tidak ditutup"
catat "yaml: galat kutip tidak ditutup" $?
ada "$U" "y.galat_dok2=baris 3: dokumen YAML kedua tidak didukung subset ini"
catat "yaml: dokumen kedua ditolak jelas" $?
ada "$U" "y.galat_flow=baris 1: diharapkan ',' atau ']' di daftar flow"
catat "yaml: galat flow" $?
ada "$U" "y.kutip=:it's:xAy:7"
catat "yaml: kutip tunggal/ganda dan kunci berkutip" $?
ada "$U" "y.akar_daftar=:daftar:3"
catat "yaml: akar daftar" $?

# --- 4. Modul bersarang + impor bersama modul lama ---------------------
cat >"$TMP/bersarang.dzeck" <<'EOF_BERSARANG'
use stdlib::base64;
use stdlib::peta;
use stdlib::http;
use stdlib::server;
use stdlib::saluran;
use stdlib::bytes;

fn main() {
    let mut b: bytes::Bytes = bytes::baru();
    b.push(0);
    b.push(255);
    println("n.base64=" + base64::encode(&b));
    let mut p: peta::Peta = peta::baru();
    p.sisip_byte(&b, 7);
    println("n.peta=" + to_string(p.ambil_byte(&b)
        .unwrap_or(0 - 1)));
    let terkode: String = "AP8=";
    let hasil: bytes::Hasil = base64::decode(&terkode);
    println("n.decode=" + hasil.data.hex() + ":"
        + to_string(hasil.data.panjang()));
    println("n.http=" + http::url_encode("a b"));
    if saluran::buat(2) != 0 { println("n.saluran=true"); }
}
EOF_BERSARANG
if rantai "$TMP/bersarang.dzeck" "$TMP/run/bersarang" \
        >"$TMP/bersarang.build.log" 2>&1; then
    catat "bersarang: base64/peta sebelum bytes + http/server/saluran terbangun" 0
else
    catat "bersarang: base64/peta sebelum bytes + http/server/saluran terbangun" 1
    tail -n 5 "$TMP/bersarang.build.log"
fi
"$TMP/run/bersarang" >"$TMP/bersarang.out" 2>&1
catat "bersarang: jalan exit 0" $?
ada "$TMP/bersarang.out" "n.base64=AP8="
catat "bersarang: Bytes pengguna diterima base64" $?
ada "$TMP/bersarang.out" "n.peta=7"
catat "bersarang: Bytes pengguna diterima peta" $?
ada "$TMP/bersarang.out" "n.decode=00ff:2"
catat "bersarang: Hasil decode bertipe bytes::Hasil sama" $?
ada "$TMP/bersarang.out" "n.http=a%20b"
catat "bersarang: http tetap jalan bersama bytes" $?

echo ""
echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
