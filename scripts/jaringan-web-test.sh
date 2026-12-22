#!/bin/sh
# Tes batch jaringan/web DZECK: stdlib/dns.dzeck (klien
# DNS UDP+TCP), stdlib/ws_klien.dzeck (klien WebSocket),
# stdlib/kolam_http.dzeck (kolam koneksi HTTP keep-alive),
# dan stdlib/orm.dzeck (query builder lanjut di atas
# stdlib/db).
#
# Tidak ada server DNS/WebSocket/HTTP eksternal yang
# diandalkan: klien dites lawan mock lokal
# scripts/mock-jaringan.py (DNS A/AAAA/MX/TXT/CNAME,
# NXDOMAIN, TC->TCP; WS fragmentasi/ping/biner/close;
# HTTP keep-alive/chunked/100-Continue/close/basi).
# Contoh examples/jaringan_web.dzeck juga dijalankan
# mode demo dan mode kliennya.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PIDS=""
trap 'kill $PIDS 2>/dev/null; rm -rf "$TMP"' EXIT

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
berisi() {
    grep -qF "$2" "$1"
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

# Mock server: mulai_mock <nama> <argumen...>; port di $PORT.
PORT=""
mulai_mock() {
    nama="$1"
    shift
    rm -f "$TMP/$nama.port"
    python3 scripts/mock-jaringan.py "$@" \
        --port-file "$TMP/$nama.port" \
        >"$TMP/$nama.mock.log" 2>&1 &
    PIDS="$PIDS $!"
    i=0
    while [ ! -s "$TMP/$nama.port" ] && [ "$i" -lt 50 ]; do
        sleep 0.2
        i=$((i + 1))
    done
    PORT="$(cat "$TMP/$nama.port")"
}

# --- 2. Contoh demo ----------------------------------------------------
if rantai examples/jaringan_web.dzeck "$TMP/run/jaringan_web" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/jaringan_web.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/jaringan_web.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
"$TMP/run/jaringan_web" "$TMP/run/contoh.db" \
    >"$TMP/contoh.out" 2>&1
catat "contoh: demo jalan exit 0" $?
ada "$TMP/contoh.out" \
    "dns.query=123401000001000000000000076578616d706c6503636f6d0000010001"
catat "contoh: query DNS example.com A byte-per-byte" $?
ada "$TMP/contoh.out" "dns.jawaban=example.com A 192.0.2.1"
catat "contoh: urai respons DNS pointer kompresi" $?
ada "$TMP/contoh.out" "ws.frame=81840102030469636f6b"
catat "contoh: frame WebSocket klien bermask" $?
ada "$TMP/contoh.out" "kolam.body=Wikipedia"
catat "contoh: urai respons HTTP chunked" $?
ada "$TMP/contoh.out" "orm.gabung=Kopi Tubruk|Minuman"
catat "contoh: ORM LEFT JOIN" $?
ada "$TMP/contoh.out" "orm.jumlah=3"
catat "contoh: ORM sisip + sisip_banyak + hitung" $?

# --- 3. Probe unit + klien ---------------------------------------------
cat >"$TMP/run/probe.dzeck" <<'PROBE'
use stdlib::bytes;
use stdlib::db;
use stdlib::dns;
use stdlib::kolam_http;
use stdlib::orm;
use stdlib::ws_klien;

fn unit() {
    // DNS: nama tidak sah + pointer berputar.
    let mut q: bytes::Bytes =
        dns::buat_query(1, "nama tidak sah!.com", 1);
    println("unit.dns_nama_jahat=" + to_string(q.panjang()));
    q.bebas();
    println("unit.dns_ptr_jahat=[" + dns::ptr_nama("999.1.1.1")
        + "]");
    let hex: String = "123481800000000100000000"
        + "c00c000100010000012c0004c0000201";
    let hasil_hex: bytes::Hasil = bytes::dari_hex(&hex);
    let mut paket: bytes::Bytes = hasil_hex.data.salin();
    let hasil: dns::Hasil = dns::urai_respons(&paket);
    paket.bebas();
    println("unit.dns_pointer_putar="
        + to_string(hasil.galat.contains("berputar")));
    println("unit.dns_tipe=" + to_string(
        dns::tipe_dari_nama("mx")) + "/"
        + dns::nama_tipe(28));

    // WebSocket: frame 126-byte payload + RSV ditolak.
    let mut payload: bytes::Bytes = bytes::ulangi(65, 200);
    let mut frame: bytes::Bytes =
        ws_klien::buat_frame(2, &payload, [9, 8, 7, 6]);
    payload.bebas();
    let mut urai: ws_klien::FrameUrai =
        ws_klien::urai_frame(&frame, 0);
    println("unit.ws_frame200=" + to_string(urai.lengkap)
        + "/" + to_string(urai.payload.panjang())
        + "/" + to_string(urai.berikut)
        + "/" + to_string(frame.panjang()));
    urai.payload.bebas();
    frame.bebas();
    let daftar_rsv: Vec<i64> = [193, 0];
    let mut rsv: bytes::Bytes =
        bytes::dari_daftar(&daftar_rsv);
    let mut urai_rsv: ws_klien::FrameUrai =
        ws_klien::urai_frame(&rsv, 0);
    rsv.bebas();
    println("unit.ws_rsv="
        + to_string(urai_rsv.galat.contains("RSV")));
    urai_rsv.payload.bebas();

    // Kolam HTTP: Content-Length, 204, HEAD, close, belum
    // lengkap.
    let t1: String = "HTTP/1.1 200 OK\r\n"
        + "Content-Length: 4\r\nX-A: 1\r\n\r\nhalo";
    let mut d1: bytes::Bytes = bytes::dari_string(&t1);
    let mut u1: kolam_http::UraiRespons =
        kolam_http::urai_respons(&d1, 0, "GET");
    d1.bebas();
    println("unit.http_cl=" + u1.respons.body.clone()
        + "/" + u1.respons.header("x-a")
        + "/" + to_string(u1.tutup_koneksi));
    u1.respons.data.bebas();
    let t2: String = "HTTP/1.1 204 No Content\r\n\r\n";
    let mut d2: bytes::Bytes = bytes::dari_string(&t2);
    let mut u2: kolam_http::UraiRespons =
        kolam_http::urai_respons(&d2, 0, "GET");
    d2.bebas();
    println("unit.http_204=" + to_string(u2.lengkap)
        + "/" + to_string(u2.respons.status));
    u2.respons.data.bebas();
    let t3: String = "HTTP/1.1 200 OK\r\n"
        + "Content-Length: 100\r\nConnection: close\r\n\r\n";
    let mut d3: bytes::Bytes = bytes::dari_string(&t3);
    let mut u3: kolam_http::UraiRespons =
        kolam_http::urai_respons(&d3, 0, "HEAD");
    d3.bebas();
    println("unit.http_head=" + to_string(u3.lengkap)
        + "/" + to_string(u3.tutup_koneksi));
    u3.respons.data.bebas();
    let t4: String = "HTTP/1.1 200 OK\r\n"
        + "Content-Length: 10\r\n\r\nha";
    let mut d4: bytes::Bytes = bytes::dari_string(&t4);
    let mut u4: kolam_http::UraiRespons =
        kolam_http::urai_respons(&d4, 0, "GET");
    d4.bebas();
    println("unit.http_belum=" + to_string(u4.lengkap));
    u4.respons.data.bebas();

    // ORM: bentuk SQL + penolakan builder.
    let basis: db::Db = db::buka("/tmp/tidak-dipakai.db");
    let produk: orm::Model = orm::model(&basis, "produk",
        ["id", "nama", "harga"], "id");
    println("unit.orm_sql=" + produk.query()
        .dimana_dalam("id", [orm::nilai_angka(1),
            orm::nilai_angka(2)])
        .atau_dimana("nama", "LIKE",
            orm::nilai_teks("Kopi%"))
        .dimana_antara("harga", orm::nilai_angka(1000),
            orm::nilai_angka(2000))
        .urut("harga", "DESC").urut("nama", "ASC")
        .geser(5).sql());
    println("unit.orm_in_kosong=" + produk.query()
        .dimana_dalam("id", []).sql());
    println("unit.orm_escape=" + produk.query()
        .dimana("nama", "=",
            orm::nilai_teks("O'Brien'; DROP TABLE produk; --"))
        .sql());
    let jahat: orm::HasilQuery = produk.query()
        .dimana("nama", "= 1; DROP", orm::nilai_angka(1))
        .jalankan();
    println("unit.orm_operator_jahat="
        + to_string(jahat.galat.contains("operator")));
    let tanpa_syarat: orm::HasilTulis =
        produk.query().hapus();
    println("unit.orm_hapus_tanpa_syarat="
        + to_string(tanpa_syarat.galat
            .contains("tanpa syarat")));
}

fn klien_dns(port: i64) {
    let a: dns::Hasil = dns::tanya("127.0.0.1", port,
        "example.test", 1, 5);
    println("dns.a=" + to_string(a.jawaban.len())
        + "/" + a.jawaban[0].data.clone()
        + "/" + a.jawaban[1].data.clone()
        + "/" + to_string(a.jawaban[0].ttl));
    let aaaa: dns::Hasil = dns::tanya("127.0.0.1", port,
        "example.test", 28, 5);
    println("dns.aaaa=" + aaaa.jawaban[0].data.clone());
    let mx: dns::Hasil = dns::tanya("127.0.0.1", port,
        "example.test", 15, 5);
    println("dns.mx=" + mx.jawaban[0].data.clone());
    let txt: dns::Hasil = dns::tanya("127.0.0.1", port,
        "example.test", 16, 5);
    println("dns.txt=" + txt.jawaban[0].data.clone());
    let cname: dns::Hasil = dns::tanya("127.0.0.1", port,
        "alias.test", 5, 5);
    println("dns.cname=" + cname.jawaban[0].data.clone());
    let hilang: dns::Hasil = dns::tanya("127.0.0.1", port,
        "hilang.test", 1, 5);
    println("dns.nxdomain=" + to_string(hilang.rcode)
        + "/" + hilang.otoritas[0].tipe_nama.clone()
        + "/" + to_string(hilang.otoritas[0].data
            .contains("hostmaster.example.test")));
    let potong: dns::Hasil = dns::tanya("127.0.0.1", port,
        "potong.test", 1, 5);
    println("dns.tc_tcp=" + potong.jawaban[0].data.clone());
}

fn klien_ws(port: i64) {
    let mut klien: ws_klien::Klien = ws_klien::sambung(
        "ws://127.0.0.1:" + to_string(port) + "/chat");
    println("ws.galat=[" + klien.galat.clone() + "]");
    println("ws.kirim=[" + klien.kirim_teks("halo") + "]");
    let mut p1: ws_klien::Pesan = klien.terima();
    println("ws.fragmentasi=" + p1.jenis.clone()
        + ":" + p1.teks.clone());
    p1.data.bebas();
    klien.kirim_teks("ping-dulu");
    let mut p2: ws_klien::Pesan = klien.terima();
    println("ws.ping_otomatis=" + p2.teks.clone());
    p2.data.bebas();
    let daftar_biner: Vec<i64> = [0, 1, 255, 65];
    let mut biner: bytes::Bytes =
        bytes::dari_daftar(&daftar_biner);
    println("ws.kirim_biner=["
        + klien.kirim_biner(&biner) + "]");
    biner.bebas();
    let mut p3: ws_klien::Pesan = klien.terima();
    println("ws.biner=" + p3.jenis.clone()
        + ":" + p3.data.hex());
    p3.data.bebas();
    klien.kirim_teks("minta-tutup");
    let mut p4: ws_klien::Pesan = klien.terima();
    println("ws.tutup_server=" + p4.jenis.clone()
        + "/" + to_string(p4.kode_tutup));
    p4.data.bebas();
    klien.tutup();
    println("ws.selesai=ya");
}

fn klien_ws_salah(port: i64) {
    let mut klien: ws_klien::Klien = ws_klien::sambung(
        "ws://127.0.0.1:" + to_string(port) + "/");
    println("ws.accept_salah="
        + to_string(klien.galat.contains("Accept")));
    let wss: ws_klien::Klien =
        ws_klien::sambung("wss://127.0.0.1/");
    println("ws.wss_ditolak="
        + to_string(wss.galat.contains("wss")));
}

fn klien_http(port: i64) {
    let dasar: String = "http://127.0.0.1:"
        + to_string(port);
    let mut kolam: kolam_http::Kolam =
        kolam_http::buat_bawaan();
    let mut r1: kolam_http::Respons =
        kolam.get(dasar.clone() + "/halo");
    let x1: String = r1.header("x-koneksi");
    println("http.r1=" + to_string(r1.status)
        + "/" + r1.body.clone()
        + "/" + to_string(r1.dari_kolam));
    r1.data.bebas();
    let mut r2: kolam_http::Respons =
        kolam.get(dasar.clone() + "/halo");
    println("http.pakai_ulang="
        + to_string(r2.dari_kolam)
        + "/" + to_string(r2.header("x-koneksi") == x1));
    r2.data.bebas();
    let mut r3: kolam_http::Respons =
        kolam.get(dasar.clone() + "/chunked");
    println("http.chunked=" + r3.body.clone()
        + "/" + to_string(r3.dari_kolam));
    r3.data.bebas();
    let mut r4: kolam_http::Respons =
        kolam.get(dasar.clone() + "/sela");
    println("http.sela=" + to_string(r4.status)
        + "/" + r4.body.clone());
    r4.data.bebas();
    let mut r5: kolam_http::Respons = kolam.post(
        dasar.clone() + "/echo", "isi-post", "text/plain");
    println("http.echo=" + r5.body.clone()
        + "/" + to_string(r5.dari_kolam));
    r5.data.bebas();
    let mut r6: kolam_http::Respons =
        kolam.get(dasar.clone() + "/tutup");
    println("http.tutup=" + r6.body.clone());
    r6.data.bebas();
    let mut r7: kolam_http::Respons =
        kolam.get(dasar.clone() + "/halo");
    println("http.sesudah_tutup="
        + to_string(r7.dari_kolam)
        + "/" + to_string(r7.header("x-koneksi") != x1));
    let x7: String = r7.header("x-koneksi");
    r7.data.bebas();
    let mut r8: kolam_http::Respons =
        kolam.get(dasar.clone() + "/basi");
    println("http.basi=" + r8.body.clone()
        + "/" + to_string(r8.dari_kolam));
    r8.data.bebas();
    // Koneksi di kolam sebenarnya sudah ditutup server:
    // GET idempoten harus dicoba ulang di koneksi baru.
    let mut r9: kolam_http::Respons =
        kolam.get(dasar.clone() + "/halo");
    println("http.basi_retry=" + to_string(r9.status)
        + "/" + r9.body.clone()
        + "/" + to_string(r9.dari_kolam)
        + "/" + to_string(r9.header("x-koneksi") != x7)
        + "/galat=[" + r9.galat.clone() + "]");
    r9.data.bebas();
    let mut r10: kolam_http::Respons =
        kolam.get("https://127.0.0.1/halo");
    println("http.https_ditolak="
        + to_string(r10.galat.contains("https")));
    r10.data.bebas();
    println("http.statistik=" + to_string(kolam.dibuat)
        + "/" + to_string(kolam.dipakai_ulang)
        + "/" + to_string(kolam.jumlah_idle()));
    kolam.tutup_semua();
    println("http.idle_sesudah_tutup="
        + to_string(kolam.jumlah_idle()));
}

fn klien_orm(path: String) {
    let basis: db::Db = db::buka(path);
    db::jalankan(&basis,
        "DROP TABLE IF EXISTS produk;"
        + " DROP TABLE IF EXISTS kategori;");
    let kategori: orm::Model = orm::model(&basis,
        "kategori", ["id", "nama"], "id");
    kategori.buat_tabel([
        "id INTEGER PRIMARY KEY AUTOINCREMENT",
        "nama TEXT NOT NULL"]);
    let produk: orm::Model = orm::model(&basis, "produk",
        ["id", "nama", "harga", "stok", "kategori_id"],
        "id");
    produk.buat_tabel([
        "id INTEGER PRIMARY KEY AUTOINCREMENT",
        "nama TEXT NOT NULL",
        "harga INTEGER NOT NULL",
        "stok INTEGER NOT NULL DEFAULT 0",
        "kategori_id INTEGER"]);
    kategori.sisip(["nama"],
        [orm::nilai_teks("Minuman")]);
    let t1: orm::HasilTulis = produk.sisip(
        ["nama", "harga", "stok", "kategori_id"],
        [orm::nilai_teks("Kopi O'Brien"),
         orm::nilai_angka(15000), orm::nilai_angka(10),
         orm::nilai_angka(1)]);
    println("orm.sisip_id=" + to_string(t1.id));
    let banyak: orm::HasilTulis = produk.sisip_banyak(
        ["nama", "harga", "stok", "kategori_id"],
        [orm::nilai_teks("Teh"), orm::nilai_angka(8000),
         orm::nilai_angka(5), orm::nilai_angka(1),
         orm::nilai_teks("Gula"), orm::nilai_angka(12000),
         orm::nilai_angka(0), orm::nilai_null()]);
    println("orm.sisip_banyak="
        + to_string(banyak.terpengaruh));
    let cari: orm::HasilQuery = produk.cari_id(1);
    println("orm.cari_id=" + cari.baris[0].ambil("nama"));
    let grup: orm::HasilQuery = produk.query()
        .pilih(["kategori_id", "COUNT(*) AS jumlah",
            "SUM(harga) AS total"])
        .kelompok("kategori_id")
        .saring_agregat("COUNT(*)", ">=",
            orm::nilai_angka(2))
        .jalankan();
    println("orm.grup=" + to_string(grup.baris.len())
        + "/" + grup.baris[0].ambil("jumlah")
        + "/" + grup.baris[0].ambil("total"));
    println("orm.hitung_grup="
        + to_string(produk.query()
            .kelompok("kategori_id").hitung()));
    let upd: orm::HasilTulis = produk.query()
        .dimana("stok", "=", orm::nilai_angka(0))
        .perbarui(["stok"], [orm::nilai_angka(3)]);
    println("orm.perbarui=" + to_string(upd.terpengaruh));
    let tx_gagal: String = orm::transaksi(&basis, [
        "INSERT INTO produk (nama, harga, stok)"
            + " VALUES ('Susu', 10000, 3);",
        "INSERT INTO tidakada VALUES (1);"]);
    println("orm.tx_gagal="
        + to_string(tx_gagal.contains("dibatalkan"))
        + "/" + to_string(produk.jumlah()));
    let tx_ok: String = orm::transaksi(&basis, [
        "INSERT INTO produk (nama, harga, stok)"
            + " VALUES ('Susu', 10000, 3);"]);
    println("orm.tx_ok=[" + tx_ok + "]/"
        + to_string(produk.jumlah()));
    let hapus: orm::HasilTulis = produk.hapus_id(4);
    println("orm.hapus=" + to_string(hapus.terpengaruh)
        + "/" + to_string(produk.jumlah()));
    println("orm.ada=" + to_string(produk.query()
        .dimana("nama", "LIKE", orm::nilai_teks("Kopi%"))
        .ada()));
}

fn main() {
    let argumen: Vec<String> = args();
    let mode: String = argumen[1].clone();
    if mode == "unit" {
        unit();
    } else if mode == "dns" {
        klien_dns(parse_i64(argumen[2].clone())
            .unwrap_or(53));
    } else if mode == "ws" {
        klien_ws(parse_i64(argumen[2].clone())
            .unwrap_or(80));
    } else if mode == "ws-salah" {
        klien_ws_salah(parse_i64(argumen[2].clone())
            .unwrap_or(80));
    } else if mode == "http" {
        klien_http(parse_i64(argumen[2].clone())
            .unwrap_or(80));
    } else if mode == "orm" {
        klien_orm(argumen[2].clone());
    }
}
PROBE

if rantai "$TMP/run/probe.dzeck" "$TMP/run/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "probe: terbangun rantai DZECK" 0
else
    catat "probe: terbangun rantai DZECK" 1
    tail -n 5 "$TMP/probe.build.log"
fi

"$TMP/run/probe" unit >"$TMP/unit.out" 2>&1
catat "unit: jalan exit 0" $?
ada "$TMP/unit.out" "unit.dns_nama_jahat=0"
catat "unit: nama DNS tidak sah ditolak" $?
ada "$TMP/unit.out" "unit.dns_pointer_putar=true"
catat "unit: pointer kompresi berputar ditolak" $?
ada "$TMP/unit.out" "unit.ws_frame200=true/200/208/208"
catat "unit: frame WS payload 200 (panjang 126) roundtrip" $?
ada "$TMP/unit.out" "unit.ws_rsv=true"
catat "unit: frame WS ber-RSV ditolak" $?
ada "$TMP/unit.out" "unit.http_cl=halo/1/false"
catat "unit: urai HTTP Content-Length + header" $?
ada "$TMP/unit.out" "unit.http_head=true/true"
catat "unit: HEAD tanpa body + Connection close" $?
ada "$TMP/unit.out" "unit.http_belum=false"
catat "unit: respons HTTP belum lengkap terdeteksi" $?
berisi "$TMP/unit.out" "WHERE id IN (1, 2) OR nama LIKE 'Kopi%' AND harga BETWEEN 1000 AND 2000 ORDER BY harga DESC, nama ASC LIMIT -1 OFFSET 5;"
catat "unit: SQL ORM IN/OR/BETWEEN/ORDER majemuk/OFFSET" $?
berisi "$TMP/unit.out" "WHERE 1 = 0;"
catat "unit: ORM IN kosong jadi syarat selalu salah" $?
berisi "$TMP/unit.out" "'O''Brien''; DROP TABLE produk; --'"
catat "unit: ORM nilai teks ter-escape penuh" $?
ada "$TMP/unit.out" "unit.orm_operator_jahat=true"
catat "unit: ORM operator di luar daftar putih ditolak" $?
ada "$TMP/unit.out" "unit.orm_hapus_tanpa_syarat=true"
catat "unit: ORM hapus tanpa syarat ditolak" $?

"$TMP/run/probe" orm "$TMP/run/probe.db" >"$TMP/orm.out" 2>&1
catat "orm: jalan exit 0" $?
ada "$TMP/orm.out" "orm.sisip_id=1"
catat "orm: sisip mengembalikan last_insert_rowid" $?
ada "$TMP/orm.out" "orm.sisip_banyak=2"
catat "orm: sisip_banyak terpengaruh 2" $?
ada "$TMP/orm.out" "orm.cari_id=Kopi O'Brien"
catat "orm: cari_id + escape kutip tunggal" $?
ada "$TMP/orm.out" "orm.grup=1/2/23000"
catat "orm: GROUP BY + HAVING + SUM" $?
ada "$TMP/orm.out" "orm.hitung_grup=2"
catat "orm: hitung jumlah grup" $?
ada "$TMP/orm.out" "orm.perbarui=1"
catat "orm: perbarui bersyarat terpengaruh 1" $?
ada "$TMP/orm.out" "orm.tx_gagal=true/3"
catat "orm: transaksi gagal rollback utuh" $?
ada "$TMP/orm.out" "orm.tx_ok=[]/4"
catat "orm: transaksi berhasil ter-commit" $?
ada "$TMP/orm.out" "orm.hapus=1/3"
catat "orm: hapus_id terpengaruh 1" $?
ada "$TMP/orm.out" "orm.ada=true"
catat "orm: ada() LIKE" $?

# --- 4. Klien DNS lawan mock -------------------------------------------
mulai_mock dns dns
PORT_DNS="$PORT"
"$TMP/run/probe" dns "$PORT_DNS" >"$TMP/dns.out" 2>&1
catat "dns: probe jalan exit 0" $?
ada "$TMP/dns.out" "dns.a=2/192.0.2.1/192.0.2.2/300"
catat "dns: A dua jawaban + TTL lewat UDP" $?
ada "$TMP/dns.out" "dns.aaaa=2001:db8:0:0:0:0:0:1"
catat "dns: AAAA terurai" $?
ada "$TMP/dns.out" "dns.mx=10 mail.example.test"
catat "dns: MX preferensi + nama" $?
ada "$TMP/dns.out" "dns.txt=halodzeck"
catat "dns: TXT dua string tergabung" $?
ada "$TMP/dns.out" "dns.cname=example.test"
catat "dns: CNAME" $?
ada "$TMP/dns.out" "dns.nxdomain=3/SOA/true"
catat "dns: NXDOMAIN rcode 3 + SOA otoritas" $?
ada "$TMP/dns.out" "dns.tc_tcp=192.0.2.99"
catat "dns: TC di UDP diulang lewat TCP" $?
"$TMP/run/jaringan_web" dns 127.0.0.1 "$PORT_DNS" \
    example.test A >"$TMP/contoh-dns.out" 2>&1
catat "contoh: mode dns exit 0" $?
ada "$TMP/contoh-dns.out" \
    "dns.jawaban=example.test 300 A 192.0.2.1"
catat "contoh: mode dns jawaban A" $?

# --- 5. Klien WebSocket lawan mock --------------------------------------
mulai_mock ws ws
PORT_WS="$PORT"
"$TMP/run/probe" ws "$PORT_WS" >"$TMP/ws.out" 2>&1
catat "ws: probe jalan exit 0" $?
ada "$TMP/ws.out" "ws.galat=[]"
catat "ws: handshake 101 + accept terverifikasi" $?
ada "$TMP/ws.out" "ws.fragmentasi=teks:DZECK: HALO"
catat "ws: pesan terfragmentasi dirangkai" $?
ada "$TMP/ws.out" "ws.ping_otomatis=sesudah-ping"
catat "ws: ping server dibalas pong otomatis" $?
ada "$TMP/ws.out" "ws.biner=biner:0001ff41"
catat "ws: biner ber-NUL utuh dua arah" $?
ada "$TMP/ws.out" "ws.tutup_server=tutup/1001"
catat "ws: close server berkode 1001" $?
"$TMP/run/jaringan_web" ws "ws://127.0.0.1:$PORT_WS/chat" \
    >"$TMP/contoh-ws.out" 2>&1
catat "contoh: mode ws exit 0" $?
ada "$TMP/contoh-ws.out" "ws.terima=teks:DZECK: HALO"
catat "contoh: mode ws echo terfragmentasi" $?
ada "$TMP/contoh-ws.out" "ws.terima2=teks:DZECK: LAGI"
catat "contoh: mode ws ping lalu pesan berikutnya" $?

mulai_mock ws-salah ws --salah-accept
"$TMP/run/probe" ws-salah "$PORT" >"$TMP/ws-salah.out" 2>&1
catat "ws-salah: probe jalan exit 0" $?
ada "$TMP/ws-salah.out" "ws.accept_salah=true"
catat "ws: Sec-WebSocket-Accept salah ditolak" $?
ada "$TMP/ws-salah.out" "ws.wss_ditolak=true"
catat "ws: wss:// ditolak galat jelas" $?

# --- 6. Kolam HTTP lawan mock -------------------------------------------
mulai_mock http http
PORT_HTTP="$PORT"
"$TMP/run/probe" http "$PORT_HTTP" >"$TMP/http.out" 2>&1
catat "http: probe jalan exit 0" $?
ada "$TMP/http.out" "http.r1=200/halo/false"
catat "http: permintaan pertama koneksi baru" $?
ada "$TMP/http.out" "http.pakai_ulang=true/true"
catat "http: permintaan kedua socket yang sama" $?
ada "$TMP/http.out" "http.chunked=Wikipedia/true"
catat "http: chunked didekode di koneksi kolam" $?
ada "$TMP/http.out" "http.sela=200/sela"
catat "http: respons sela 100 Continue dilewati" $?
ada "$TMP/http.out" "http.echo=isi-post/true"
catat "http: POST echo di koneksi kolam" $?
ada "$TMP/http.out" "http.sesudah_tutup=false/true"
catat "http: Connection close tidak dipakai ulang" $?
ada "$TMP/http.out" "http.basi=basi/true"
catat "http: /basi dilayani koneksi kolam" $?
ada "$TMP/http.out" \
    "http.basi_retry=200/halo/false/true/galat=[]"
catat "http: koneksi basi GET dicoba ulang koneksi baru" $?
ada "$TMP/http.out" "http.https_ditolak=true"
catat "http: https:// ditolak galat jelas" $?
ada "$TMP/http.out" "http.statistik=3/6/1"
catat "http: statistik dibuat/pakai-ulang/idle" $?
ada "$TMP/http.out" "http.idle_sesudah_tutup=0"
catat "http: tutup_semua mengosongkan kolam" $?
"$TMP/run/jaringan_web" http \
    "http://127.0.0.1:$PORT_HTTP/halo" \
    >"$TMP/contoh-http.out" 2>&1
catat "contoh: mode http exit 0" $?
ada "$TMP/contoh-http.out" "http.dari_kolam2=true"
catat "contoh: mode http permintaan kedua dari kolam" $?
ada "$TMP/contoh-http.out" "http.dibuat=1"
catat "contoh: mode http satu socket untuk dua permintaan" $?

# --- 7. Interop server WebSocket DZECK <-> klien DZECK ------------------
if rantai examples/websocket.dzeck "$TMP/run/websocket" \
        >"$TMP/ws-server.build.log" 2>&1; then
    catat "interop: examples/websocket.dzeck terbangun" 0
else
    catat "interop: examples/websocket.dzeck terbangun" 1
    tail -n 5 "$TMP/ws-server.build.log"
fi
PORT_WS_DZECK=18099
"$TMP/run/websocket" "$PORT_WS_DZECK" \
    >"$TMP/ws-server.log" 2>&1 &
PIDS="$PIDS $!"
sleep 0.5
"$TMP/run/jaringan_web" ws \
    "ws://127.0.0.1:$PORT_WS_DZECK/chat" \
    >"$TMP/interop-ws.out" 2>&1
catat "interop: klien ws_klien ke server ws DZECK exit 0" $?
ada "$TMP/interop-ws.out" "ws.terima=teks:DZECK: HALO"
catat "interop: echo server DZECK diterima klien DZECK" $?
ada "$TMP/interop-ws.out" "ws.terima2=teks:DZECK: LAGI"
catat "interop: ping + pesan kedua + tutup bersih" $?

echo "---"
echo "LULUS $LULUS/$TOTAL"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
