#!/bin/sh
# Tes Batch Web API DZECK: stdlib/graphql.dzeck (query/
# mutation resolver peta), stdlib/openapi.dzeck (generator
# OpenAPI 3.0.3 dari rute), dan klien protokol murni
# stdlib/redis.dzeck (RESP2), stdlib/postgres.dzeck
# (frontend/backend v3, auth trust/cleartext/MD5/SCRAM),
# stdlib/mysql.dzeck (native/caching_sha2/auth switch).
#
# Tidak ada server Redis/PostgreSQL/MySQL nyata di mesin
# ini, jadi klien dites lawan mock server protokol lokal
# scripts/mock-webapi.py yang memverifikasi token auth
# dan membalas sesuai protokol kabelnya. Contoh
# examples/webapi.dzeck juga dijalankan mode demo dan
# mode kliennya.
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
    python3 scripts/mock-webapi.py "$@" \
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

# --- 2. Contoh demo GraphQL + OpenAPI --------------------------------
if rantai examples/webapi.dzeck "$TMP/run/webapi" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/webapi.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/webapi.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
"$TMP/run/webapi" >"$TMP/contoh.out" 2>&1
catat "contoh: demo jalan exit 0" $?
ada "$TMP/contoh.out" 'graphql.query={"data":{"sapa":"halo DZECK","pengguna":{"id":7,"nama":"Ani"},"produk":[{"nama":"Kopi","harga":15000},{"nama":"Teh","harga":8000}]}}'
catat "contoh: GraphQL query resolver peta + sub-pilihan array" $?
ada "$TMP/contoh.out" 'graphql.mutation={"data":{"tambahProduk":{"id":3,"nama":"Gula","harga":12000}}}'
catat "contoh: GraphQL mutation bervariabel" $?
ada "$TMP/contoh.out" "openapi.galat=[]"
catat "contoh: OpenAPI tanpa galat" $?
python3 - "$TMP/contoh.out" <<'PYEOF'
import json, sys
baris = open(sys.argv[1]).read().splitlines()
dok = json.loads([b for b in baris
                  if b.startswith("openapi.json=")][0][13:])
assert dok["openapi"] == "3.0.3"
assert dok["info"]["title"] == "API Toko DZECK"
assert set(dok["paths"]) == {"/produk", "/produk/{id}",
                              "/graphql"}
post = dok["paths"]["/produk"]["post"]
assert post["security"] == [{"bearerAuth": []}]
assert post["requestBody"]["content"]["application/json"][
    "schema"] == {"$ref": "#/components/schemas/Produk"}
assert dok["components"]["securitySchemes"]["bearerAuth"][
    "scheme"] == "bearer"
param = dok["paths"]["/produk/{id}"]["get"]["parameters"][0]
assert param["name"] == "id" and param["in"] == "path"
assert param["required"] is True
assert param["schema"]["type"] == "integer"
print("openapi contoh sah")
PYEOF
catat "contoh: dokumen OpenAPI sah secara struktur" $?

# --- 3. Probe unit GraphQL + OpenAPI + klien --------------------------
cat >"$TMP/probe.dzeck" <<'EOF_PROBE'
use stdlib::graphql;
use stdlib::openapi;
use stdlib::redis;
use stdlib::postgres;
use stdlib::mysql;
use stdlib::json;
use stdlib::bytes;
use stdlib::kerangka;
use stdlib::http;
use stdlib::server;
use stdlib::email;

fn bt(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn r_sapa(argumen: json::Json) -> json::Json {
    return json::dari_teks("halo "
        + graphql::arg_teks(&argumen, "nama", "dunia"));
}

fn r_pengguna(argumen: json::Json) -> json::Json {
    let mut u: json::Json = json::objek_kosong();
    u = json::tambah_field(u, "id",
        json::dari_bulat(graphql::arg_bulat(&argumen, "id", 1)));
    u = json::tambah_field(u, "nama", json::dari_teks("Ani"));
    u = json::tambah_field(u, "peran",
        json::dari_teks("admin"));
    return u;
}

fn r_echo(argumen: json::Json) -> json::Json {
    return json::dari_teks(json::stringify(argumen));
}

fn r_tambah(argumen: json::Json) -> json::Json {
    let mut u: json::Json = json::objek_kosong();
    u = json::tambah_field(u, "nama",
        json::dari_teks(graphql::arg_teks(&argumen, "nama",
            "")));
    return u;
}

fn buat_skema() -> graphql::Skema {
    let mut skema: graphql::Skema = graphql::baru();
    skema.daftar_query("sapa", r_sapa);
    skema.daftar_query("pengguna", r_pengguna);
    skema.daftar_query("echo", r_echo);
    skema.daftar_mutasi("tambah", r_tambah);
    return skema;
}

fn unit_graphql() {
    let skema: graphql::Skema = buat_skema();
    println("g.alias=" + skema.eksekusi_sederhana(
        "{ salam: sapa(nama: \"Ani\") }"));
    println("g.variabel_bawaan=" + skema.eksekusi(
        "query Q($nama: String = \"bawaan\") "
        + "{ sapa(nama: $nama) }", json::kosong(), "Q").json.clone());
    println("g.fragmen=" + skema.eksekusi_sederhana(
        "{ pengguna(id: 2) { ...Isi ... on Pengguna "
        + "{ peran } nama @skip(if: true) "
        + "id @include(if: false) } } "
        + "fragment Isi on Pengguna { id nama }"));
    println("g.argumen=" + skema.eksekusi_sederhana(
        "{ echo(peran: ADMIN, daftar: [1, 2.5, \"tiga\"], "
        + "objek: {aktif: true, kosong: null}) }"));
    println("g.block=" + skema.eksekusi_sederhana(
        "{ echo(teks: \"\"\"baris satu\n  baris dua\"\"\") }"));
    println("g.tidak_dikenal=" + skema.eksekusi_sederhana(
        "{ tidakada sapa }"));
    println("g.kunci_hilang=" + skema.eksekusi_sederhana(
        "{ pengguna { alamat } }"));
    println("g.skalar_sub=" + skema.eksekusi_sederhana(
        "{ sapa { panjang } }"));
    println("g.objek_tanpa_sub=" + skema.eksekusi_sederhana(
        "{ pengguna }"));
    let sintaks: graphql::Hasil = skema.eksekusi(
        "{ sapa( }", json::kosong(), "");
    println("g.sintaks=" + to_string(sintaks.status) + ":"
        + sintaks.json.clone());
    let ganda: graphql::Hasil = skema.eksekusi(
        "query A { sapa } query B { sapa(nama: \"B\") }",
        json::kosong(), "");
    println("g.operasi_ganda=" + to_string(ganda.status)
        + ":" + ganda.json.clone());
    println("g.operasi_bernama=" + skema.eksekusi(
        "query A { sapa } query B { sapa(nama: \"B\") }",
        json::kosong(), "B").json.clone());
    println("g.subscription=" + skema.eksekusi(
        "subscription { sapa }", json::kosong(), "").json.clone());
    println("g.sdl=" + skema.eksekusi(
        "type Pengguna { id: ID }", json::kosong(),
        "").json.clone());
    println("g.variabel_wajib=" + skema.eksekusi(
        "query Q($id: ID!) { pengguna(id: $id) { id } }",
        json::kosong(), "Q").json.clone());
    println("g.typename=" + skema.eksekusi_sederhana(
        "{ __typename pengguna { __typename } }"));
    println("g.direktif_asing=" + skema.eksekusi_sederhana(
        "{ sapa @cache }"));
    println("g.fragmen_melingkar=" + skema.eksekusi_sederhana(
        "{ pengguna { ...A } } fragment A on Pengguna "
        + "{ ...B } fragment B on Pengguna { ...A }"));
    let http_buruk: graphql::Hasil =
        skema.tangani_body("bukan json");
    println("g.http_buruk=" + to_string(http_buruk.status)
        + ":" + http_buruk.json.clone());
    let http_tanpa: graphql::Hasil =
        skema.tangani_body("{\"variables\":{}}");
    println("g.http_tanpa_query="
        + to_string(http_tanpa.status) + ":"
        + http_tanpa.json.clone());
    let respons: String = skema.respons_http(
        "{\"query\":\"{ sapa }\"}");
    let baris: Vec<String> = split(respons, "\r\n");
    println("g.respons_http=" + baris[0].clone());
    println("g.urai_sah=[" + graphql::urai("{ sapa }") + "]");
    println("g.urai_rusak=" + graphql::urai("{ sapa "));
}

fn unit_openapi() {
    let mut dok: openapi::Dokumen =
        openapi::baru("API Uji", "2.0.0");
    dok.tambah_server("http://localhost:8080", "Lokal");
    dok.tambah_skema("Produk",
        "{\"type\":\"object\",\"properties\":"
        + "{\"id\":{\"type\":\"integer\"}}}");
    let mut rute: openapi::Rute = openapi::rute_baru(
        "GET", "/produk/[id]/ulasan/[...sisa]", "Ulasan");
    rute.tag("produk");
    rute.parameter_query("halaman", "integer", false,
        "Nomor halaman");
    rute.parameter_header("X-Jejak", "string", false, "");
    rute.respons_skema(200, "OK", "Produk");
    dok.tambah(rute);
    let mut buat: openapi::Rute = openapi::rute_baru(
        "POST", "/produk", "Buat");
    buat.keamanan("apiKey");
    buat.body_json("Produk", true, "");
    buat.respons_skema(201, "Dibuat", "Produk");
    dok.tambah(buat);
    dok.rute_sederhana("GET", "/produk", "Daftar", 200, "OK");
    let hasil: openapi::Hasil = dok.hasilkan();
    println("o.galat=[" + hasil.galat + "]");
    println("o.json=" + hasil.json.clone());
    println("o.path=" + openapi::path_openapi(
        "/a/[id]/[...sisa]/:slug/{tetap}/[...]"));
    println("o.param_pola=" + join(
        openapi::parameter_dari_pola("/a/[id]/[...sisa]"),
        ","));
    let mut duplikat: openapi::Dokumen =
        openapi::baru("X", "1");
    duplikat.rute_sederhana("GET", "/a", "A", 200, "OK");
    duplikat.rute_sederhana("GET", "/a", "A lagi", 200, "OK");
    println("o.galat_duplikat=" + duplikat.hasilkan().galat.clone());
    let mut jelek: openapi::Dokumen = openapi::baru("", "");
    let mut rute_jelek: openapi::Rute = openapi::rute_baru(
        "TERBANG", "tanpa-garis", "Jelek");
    rute_jelek.parameter_path("tidakada", "aneh", "");
    rute_jelek.respons_skema(999, "Aneh", "TidakTerdaftar");
    jelek.tambah(rute_jelek);
    println("o.galat_jelek=" + jelek.hasilkan().galat.clone());
    let mut tanpa_respons: openapi::Dokumen =
        openapi::baru("X", "1");
    tanpa_respons.tambah(openapi::rute_baru("GET", "/a", "A"));
    println("o.galat_tanpa_respons="
        + tanpa_respons.hasilkan().galat.clone());
}

fn argumen_ke(argv: &Vec<String>, indeks: i64,
        bawaan: String) -> String {
    let mut i: usize = 0;
    let mut n: i64 = 0;
    while i < argv.len() {
        if n == indeks {
            return argv[i].clone();
        }
        i = i + 1;
        n = n + 1;
    }
    return bawaan;
}

fn unit_redis(argv: Vec<String>) {
    let mut konfig: redis::Konfig = redis::konfig_bawaan();
    konfig.host = argumen_ke(&argv, 2, "127.0.0.1");
    konfig.port = parse_i64(argumen_ke(&argv, 3, "6379"))
        .unwrap_or(6379);
    konfig.kata_sandi = argumen_ke(&argv, 4, "");
    konfig.basis_data = 2;
    let mut klien: redis::Klien = redis::sambung(konfig);
    println("r.galat_sambung=[" + klien.galat.clone() + "]");
    if klien.galat.clone() != "" {
        return;
    }
    println("r.ping=" + klien.ping().nilai.clone());
    println("r.set=[" + klien.set("kunci", "nilai") + "]");
    let dapat: redis::HasilTeks = klien.get("kunci");
    println("r.get=" + bt(dapat.ada) + ":" + dapat.nilai.clone());
    println("r.get_hilang=" + bt(klien.get("tidakada").ada));
    klien.incr("hitung");
    println("r.incr=" + to_string(klien.incr("hitung").nilai));
    klien.hset("pengguna:1", "nama", "Ani");
    klien.hset("pengguna:1", "peran", "admin");
    println("r.hget=" + klien.hget("pengguna:1", "nama")
        .nilai.clone());
    println("r.hgetall=" + join(
        klien.hgetall("pengguna:1").item, ","));
    klien.rpush("antre", "satu");
    klien.lpush("antre", "nol");
    klien.rpush("antre", "dua");
    println("r.lrange=" + join(
        klien.lrange("antre", 0, 0 - 1).item, ","));
    klien.sadd("tag", "merah");
    klien.sadd("tag", "biru");
    klien.sadd("tag", "merah");
    println("r.smembers=" + join(
        klien.smembers("tag").item, ","));
    let mut pipeline: Vec<redis::Perintah> = Vec::new();
    pipeline.push(redis::perintah_baru(["SET", "p1", "satu"]));
    pipeline.push(redis::perintah_baru(["INCR", "hitung"]));
    pipeline.push(redis::perintah_baru(["GET", "p1"]));
    let balasan: Vec<redis::Balasan> = klien.pipeline(pipeline);
    println("r.pipeline=" + to_string(balasan.len()) + ":"
        + balasan[0].jenis.clone() + ":"
        + to_string(balasan[1].bulat) + ":"
        + balasan[2].teks.clone());
    // Biner ber-NUL lewat perintah_bytes.
    let mut nilai_biner: bytes::Bytes = bytes::baru();
    nilai_biner.push(0);
    nilai_biner.push(255);
    nilai_biner.push(65);
    nilai_biner.push(0);
    let mut perintah_biner: Vec<bytes::Bytes> = Vec::new();
    let kata_set: String = "SET";
    let kata_biner: String = "biner";
    perintah_biner.push(bytes::dari_string(&kata_set));
    perintah_biner.push(bytes::dari_string(&kata_biner));
    perintah_biner.push(nilai_biner);
    let set_biner: redis::Balasan =
        klien.perintah_bytes(perintah_biner);
    println("r.set_biner=" + set_biner.jenis.clone() + ":"
        + set_biner.teks.clone());
    let ambil_biner: redis::Balasan =
        klien.perintah(["GET", "biner"]);
    println("r.get_biner=" + ambil_biner.data.hex());
    let asing: redis::Balasan =
        klien.perintah(["PERINTAHTIDAKADA"]);
    println("r.perintah_asing=" + asing.jenis.clone() + ":"
        + asing.teks.clone());
    println("r.wrongtype=" + klien.get("antre").galat.clone());
    println("r.expire=" + to_string(
        klien.expire("kunci", 60).nilai));
    println("r.ttl_ada=" + bt(klien.ttl("kunci").nilai > 0));
    let mut hapus: Vec<String> = Vec::new();
    hapus.push("kunci");
    hapus.push("tidakada");
    println("r.del=" + to_string(klien.del(hapus).nilai));
    println("r.exists=" + to_string(
        klien.exists("kunci").nilai));
    let set_nx: redis::Balasan =
        klien.perintah(["SET", "nx", "satu", "NX"]);
    let set_nx2: redis::Balasan =
        klien.perintah(["SET", "nx", "dua", "NX"]);
    println("r.set_nx=" + set_nx.teks.clone() + ":"
        + set_nx2.jenis.clone() + ":"
        + klien.get("nx").nilai.clone());
    println("r.type=" + klien.perintah(["TYPE", "antre"])
        .teks.clone());
    println("r.incrby=" + to_string(
        klien.perintah(["INCRBY", "hitung", "10"]).bulat));
    klien.tutup();
    let url: redis::HasilKonfig = redis::urai_url(
        "redis://ani:sandi%40x@db.contoh.id:6380/3");
    println("r.url=" + url.konfig.pengguna.clone() + "/"
        + url.konfig.kata_sandi.clone() + "/"
        + url.konfig.host.clone() + ":"
        + to_string(url.konfig.port) + "/"
        + to_string(url.konfig.basis_data));
    println("r.rediss=" + redis::urai_url(
        "rediss://127.0.0.1:6380").galat.clone());
    let mut gagal_konfig: redis::Konfig =
        redis::konfig_bawaan();
    gagal_konfig.port = 1;
    gagal_konfig.batas_detik = 2;
    let gagal: redis::Klien = redis::sambung(gagal_konfig);
    println("r.sambung_gagal=" + gagal.galat.clone());
    println("r.kodekan=" + redis::kodekan(["PING"]));
}

fn unit_postgres(argv: Vec<String>) {
    let mut konfig: postgres::Konfig =
        postgres::konfig_bawaan();
    konfig.host = argumen_ke(&argv, 2, "127.0.0.1");
    konfig.port = parse_i64(argumen_ke(&argv, 3, "5432"))
        .unwrap_or(5432);
    konfig.pengguna = argumen_ke(&argv, 4, "ani");
    konfig.kata_sandi = argumen_ke(&argv, 5, "");
    konfig.basis_data = "toko";
    let mut klien: postgres::Klien = postgres::sambung(konfig);
    println("p.galat_sambung=[" + klien.galat.clone() + "]");
    if klien.galat.clone() != "" {
        return;
    }
    println("p.versi=" + klien.parameter("server_version"));
    println("p.pid=" + to_string(klien.pid_backend));
    let hasil: postgres::Hasil = klien.kueri(
        "SELECT id, nama, catatan FROM pengguna");
    println("p.kolom=" + join(hasil.kolom, ","));
    println("p.tipe=" + to_string(hasil.tipe_kolom[0]) + ","
        + to_string(hasil.tipe_kolom[1]));
    println("p.baris=" + to_string(hasil.jumlah_baris())
        + ":" + hasil.nilai(0, 0) + "," + hasil.nilai(0, 1)
        + "," + bt(hasil.ada_nilai(0, 2)) + ";"
        + hasil.nilai(1, 1) + "," + hasil.nilai(1, 2));
    println("p.tag=" + hasil.tag.clone());
    let mut param: Vec<String> = Vec::new();
    param.push("1");
    let berparam: postgres::Hasil = klien.kueri_param(
        "SELECT id, nama, catatan FROM pengguna WHERE id = $1",
        param);
    println("p.param=" + berparam.nilai(0, 0) + ","
        + berparam.nilai(0, 1) + ":"
        + berparam.tag.clone());
    let mut param_null: Vec<String> = Vec::new();
    param_null.push("");
    let mut ada_null: Vec<bool> = Vec::new();
    ada_null.push(false);
    let hasil_null: postgres::Hasil = klien.kueri_param_null(
        "SELECT $1", param_null, ada_null);
    println("p.param_null=" + bt(hasil_null.ada_nilai(0, 0))
        + ":[" + hasil_null.nilai(0, 0) + "]");
    let sisip: postgres::Hasil = klien.kueri(
        "INSERT INTO pengguna (nama) VALUES ('Citra')");
    println("p.insert_tag=" + sisip.tag.clone());
    // Mock stateful: sisipan sungguhan terbaca lagi,
    // UPDATE/COUNT/transaksi rollback bekerja.
    let sesudah_sisip: postgres::Hasil = klien.kueri(
        "SELECT nama FROM pengguna WHERE nama = 'Citra'");
    println("p.sisip_terbaca=" + sesudah_sisip.nilai(0, 0)
        + ":" + sesudah_sisip.tag.clone());
    klien.kueri("UPDATE pengguna SET catatan = 'aktif' "
        + "WHERE nama = 'Citra'");
    let hitung: postgres::Hasil = klien.kueri(
        "SELECT COUNT(*) FROM pengguna "
        + "WHERE catatan IS NOT NULL");
    println("p.count_aktif=" + hitung.nilai(0, 0));
    klien.kueri("BEGIN");
    klien.kueri("DELETE FROM pengguna WHERE id = 1");
    let dalam_tx: postgres::Hasil = klien.kueri(
        "SELECT COUNT(*) FROM pengguna");
    klien.kueri("ROLLBACK");
    let sesudah_tx: postgres::Hasil = klien.kueri(
        "SELECT COUNT(*) FROM pengguna");
    println("p.tx=" + dalam_tx.nilai(0, 0) + "->"
        + sesudah_tx.nilai(0, 0));
    let galat: postgres::Hasil = klien.kueri(
        "SELECT * FROM tidak_ada");
    println("p.galat=" + galat.sqlstate.clone() + ":"
        + galat.galat.clone());
    let sesudah: postgres::Hasil = klien.kueri("SELECT 1");
    println("p.sesudah_galat=" + sesudah.nilai(0, 0));
    klien.tutup();
    println("p.kutip=" + postgres::kutip("a'b\\c"));
    println("p.kutip_ident=" + postgres::kutip_ident(
        "nama\"tabel"));
    println("p.md5=" + postgres::md5_hex("abc"));
    println("p.url_sslmode=" + postgres::urai_url(
        "postgres://ani@db/toko?sslmode=require")
        .galat.clone());
}

fn unit_mysql(argv: Vec<String>) {
    let mut konfig: mysql::Konfig = mysql::konfig_bawaan();
    konfig.host = argumen_ke(&argv, 2, "127.0.0.1");
    konfig.port = parse_i64(argumen_ke(&argv, 3, "3306"))
        .unwrap_or(3306);
    konfig.pengguna = argumen_ke(&argv, 4, "ani");
    konfig.kata_sandi = argumen_ke(&argv, 5, "");
    konfig.basis_data = "toko";
    if argumen_ke(&argv, 6, "") == "polos" {
        konfig.izinkan_sandi_polos = true;
    }
    let mut klien: mysql::Klien = mysql::sambung(konfig);
    println("m.galat_sambung=[" + klien.galat.clone() + "]");
    if klien.galat.clone() != "" {
        return;
    }
    println("m.versi=" + klien.versi_server.clone());
    println("m.ping=[" + klien.ping() + "]");
    let hasil: mysql::Hasil = klien.kueri(
        "SELECT id, nama, catatan FROM pengguna");
    println("m.kolom=" + join(hasil.kolom, ","));
    println("m.tipe=" + to_string(hasil.tipe_kolom[0]) + ","
        + to_string(hasil.tipe_kolom[1]));
    println("m.baris=" + to_string(hasil.jumlah_baris())
        + ":" + hasil.nilai(0, 0) + "," + hasil.nilai(0, 1)
        + "," + bt(hasil.ada_nilai(0, 2)) + ";"
        + hasil.nilai(1, 1) + "," + hasil.nilai(1, 2));
    let mut param: Vec<String> = Vec::new();
    param.push("1");
    let berparam: mysql::Hasil = klien.kueri_param(
        "SELECT id, nama, catatan FROM pengguna WHERE id = ?",
        param);
    println("m.param=" + berparam.nilai(0, 0) + ","
        + berparam.nilai(0, 1));
    let mut param_kurang: Vec<String> = Vec::new();
    let salah_jumlah: mysql::Hasil = klien.kueri_param(
        "SELECT ? + ?", param_kurang);
    println("m.param_salah_jumlah=" + salah_jumlah.galat.clone());
    let sisip: mysql::Hasil = klien.kueri(
        "INSERT INTO pengguna (nama) VALUES ('Citra')");
    println("m.insert=" + to_string(sisip.terpengaruh)
        + ":" + to_string(sisip.id_sisip_terakhir));
    let sesudah_sisip: mysql::Hasil = klien.kueri(
        "SELECT nama FROM pengguna WHERE id = 3");
    println("m.sisip_terbaca=" + sesudah_sisip.nilai(0, 0));
    klien.kueri("UPDATE pengguna SET catatan = 'aktif' "
        + "WHERE nama = 'Citra'");
    let hitung: mysql::Hasil = klien.kueri(
        "SELECT COUNT(*) FROM pengguna "
        + "WHERE catatan IS NOT NULL");
    println("m.count_aktif=" + hitung.nilai(0, 0));
    let galat: mysql::Hasil = klien.kueri(
        "SELECT * FROM tidak_ada");
    println("m.galat=" + to_string(galat.kode_galat) + ":"
        + galat.sqlstate.clone() + ":" + galat.galat.clone());
    println("m.init_db=[" + klien.pakai_basis_data("lain")
        + "]");
    klien.tutup();
    println("m.kutip=" + mysql::kutip("a'b\\c\nd"));
    println("m.sha1=" + mysql::sha1_hex("abc"));
    println("m.url=" + mysql::urai_url(
        "mysql://ani:sandi@db.contoh.id:3307/toko")
        .konfig.basis_data.clone());
}

fn main() {
    let argv: Vec<String> = args();
    let mode: String = argumen_ke(&argv, 1, "unit");
    if mode == "redis" {
        unit_redis(argv);
    } else if mode == "postgres" {
        unit_postgres(argv);
    } else if mode == "mysql" {
        unit_mysql(argv);
    } else {
        unit_graphql();
        unit_openapi();
        println("bersarang.http=" + http::url_encode("a b"));
    }
}
EOF_PROBE

if rantai "$TMP/probe.dzeck" "$TMP/run/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "probe terbangun (modul baru + kerangka/http/server/email bersama)" 0
else
    catat "probe terbangun (modul baru + kerangka/http/server/email bersama)" 1
    tail -n 5 "$TMP/probe.build.log"
fi
"$TMP/run/probe" unit >"$TMP/unit.out" 2>&1
catat "probe unit jalan exit 0" $?
U="$TMP/unit.out"

ada "$U" 'g.alias={"data":{"salam":"halo Ani"}}'
catat "graphql: alias" $?
ada "$U" 'g.variabel_bawaan={"data":{"sapa":"halo bawaan"}}'
catat "graphql: variabel nilai bawaan" $?
ada "$U" 'g.fragmen={"data":{"pengguna":{"id":2,"nama":"Ani","peran":"admin"}}}'
catat "graphql: fragmen bernama/sebaris + skip/include + gabung alias" $?
ada "$U" 'g.argumen={"data":{"echo":"{\"peran\":\"ADMIN\",\"daftar\":[1,2.5,\"tiga\"],\"objek\":{\"aktif\":true,\"kosong\":null}}"}}'
catat "graphql: argumen enum/daftar/objek" $?
berisi "$U" 'g.block={"data":{"echo":"{\"teks\":\"baris satu'
catat "graphql: block string" $?
ada "$U" 'g.tidak_dikenal={"data":{"tidakada":null,"sapa":"halo dunia"},"errors":[{"message":"bidang '"'"'tidakada'"'"' tidak dikenal pada Query (resolver belum didaftarkan)","path":["tidakada"]}]}'
catat "graphql: bidang tidak dikenal null + errors berpath" $?
berisi "$U" "tidak ada pada objek hasil resolver"
catat "graphql: kunci objek hilang galat" $?
berisi "$U" "adalah skalar dan tidak punya sub-pilihan"
catat "graphql: sub-pilihan pada skalar galat" $?
berisi "$U" "butuh sub-pilihan"
catat "graphql: objek tanpa sub-pilihan galat" $?
berisi "$U" 'g.sintaks=400:{"errors":[{"message":"diharapkan nama argumen","locations":[{"line":1,"column":9}]}]}'
catat "graphql: galat sintaks 400 berlocations" $?
berisi "$U" "sebutkan operationName"
catat "graphql: banyak operasi tanpa nama ditolak" $?
ada "$U" 'g.operasi_bernama={"data":{"sapa":"halo B"}}'
catat "graphql: memilih operasi bernama" $?
berisi "$U" "subscription tidak didukung"
catat "graphql: subscription ditolak jelas" $?
berisi "$U" "tanpa SDL"
catat "graphql: definisi SDL ditolak jelas" $?
berisi "$U" "variabel wajib '\$id' tidak diberikan"
catat "graphql: variabel wajib hilang galat permintaan" $?
ada "$U" 'g.typename={"data":{"__typename":"Query","pengguna":{"__typename":"Objek"}}}'
catat "graphql: __typename akar dan bersarang" $?
berisi "$U" "direktif '@cache' tidak didukung"
catat "graphql: direktif asing ditolak" $?
berisi "$U" "fragmen 'A' melingkar"
catat "graphql: fragmen melingkar ditolak" $?
berisi "$U" 'g.http_buruk=400:'
catat "graphql: badan HTTP bukan JSON 400" $?
berisi "$U" "field 'query' wajib berupa teks"
catat "graphql: badan HTTP tanpa query 400" $?
ada "$U" "g.respons_http=HTTP/1.1 200 OK"
catat "graphql: respons HTTP lengkap" $?
ada "$U" "g.urai_sah=[]"
catat "graphql: urai dokumen sah" $?
berisi "$U" "g.urai_rusak=baris 1 kolom"
catat "graphql: urai dokumen rusak berposisi" $?

ada "$U" "o.galat=[]"
catat "openapi: dokumen uji tanpa galat" $?
python3 - "$U" <<'PYEOF'
import json, sys
baris = open(sys.argv[1]).read().splitlines()
dok = json.loads([b for b in baris
                  if b.startswith("o.json=")][0][7:])
assert dok["openapi"] == "3.0.3"
jalur = dok["paths"]["/produk/{id}/ulasan/{sisa}"]["get"]
nama_param = [(p["name"], p["in"], p["required"])
              for p in jalur["parameters"]]
assert ("halaman", "query", False) in nama_param
assert ("X-Jejak", "header", False) in nama_param
assert ("id", "path", True) in nama_param
assert ("sisa", "path", True) in nama_param
post = dok["paths"]["/produk"]["post"]
assert post["security"] == [{"apiKeyAuth": []}]
assert dok["components"]["securitySchemes"]["apiKeyAuth"] == {
    "type": "apiKey", "in": "header", "name": "X-API-Key"}
assert dok["paths"]["/produk"]["get"]["operationId"] \
    == "get_produk"
print("openapi probe sah")
PYEOF
catat "openapi: path/parameter otomatis/keamanan apiKey sah" $?
ada "$U" "o.path=/a/{id}/{sisa}/{slug}/{tetap}/{sisa}"
catat "openapi: pola kerangka/:param/{param} diubah" $?
ada "$U" "o.param_pola=id,sisa"
catat "openapi: parameter dari pola" $?
berisi "$U" "rute duplikat 'GET /a'"
catat "openapi: rute duplikat ditolak" $?
berisi "$U" "judul dokumen OpenAPI wajib diisi"
catat "openapi: judul kosong ditolak" $?
berisi "$U" "method rute 'TERBANG tanpa-garis' tidak dikenal"
catat "openapi: method asing ditolak" $?
berisi "$U" "bukan nama komponen terdaftar"
catat "openapi: skema asing ditolak" $?
berisi "$U" "belum punya respons"
catat "openapi: rute tanpa respons ditolak" $?
ada "$U" "bersarang.http=a%20b"
catat "bersarang: http tetap jalan bersama modul baru" $?

# --- 4. Redis lawan mock (AUTH + SELECT + biner) ----------------------
mulai_mock redis redis --sandi rahasia
timeout 30 "$TMP/run/webapi" redis 127.0.0.1 "$PORT" \
    rahasia 2 >"$TMP/redis.contoh.out" 2>&1
catat "redis contoh: jalan exit 0" $?
ada "$TMP/redis.contoh.out" "redis.ping=PONG"
catat "redis contoh: PING sesudah AUTH/SELECT" $?
ada "$TMP/redis.contoh.out" "redis.get=halo DZECK"
catat "redis contoh: SET/GET" $?
timeout 30 "$TMP/run/probe" redis 127.0.0.1 "$PORT" \
    rahasia >"$TMP/redis.out" 2>&1
catat "redis probe: jalan exit 0" $?
R="$TMP/redis.out"
ada "$R" "r.galat_sambung=[]"
catat "redis: sambung AUTH+SELECT" $?
ada "$R" "r.get=true:nilai"
catat "redis: GET ada" $?
ada "$R" "r.get_hilang=false"
catat "redis: GET hilang null" $?
ada "$R" "r.incr=2"
catat "redis: INCR" $?
ada "$R" "r.hgetall=nama,Ani,peran,admin"
catat "redis: HSET/HGET/HGETALL" $?
ada "$R" "r.lrange=nol,satu,dua"
catat "redis: LPUSH/RPUSH/LRANGE" $?
ada "$R" "r.smembers=merah,biru"
catat "redis: SADD/SMEMBERS" $?
ada "$R" "r.pipeline=3:status:3:satu"
catat "redis: pipeline tiga perintah" $?
ada "$R" "r.set_biner=status:OK"
catat "redis: SET biner ber-NUL" $?
ada "$R" "r.get_biner=00ff4100"
catat "redis: GET biner utuh 00 ff 41 00" $?
berisi "$R" "r.perintah_asing=galat:ERR unknown command"
catat "redis: galat server -ERR terbawa" $?
berisi "$R" "WRONGTYPE"
catat "redis: WRONGTYPE terbawa" $?
ada "$R" "r.ttl_ada=true"
catat "redis: EXPIRE/TTL" $?
ada "$R" "r.del=1"
catat "redis: DEL" $?
ada "$R" "r.set_nx=OK:null:satu"
catat "redis: SET NX kedua ditolak, nilai lama utuh" $?
ada "$R" "r.type=list"
catat "redis: TYPE" $?
ada "$R" "r.incrby=13"
catat "redis: INCRBY" $?
ada "$R" "r.url=ani/sandi@x/db.contoh.id:6380/3"
catat "redis: urai URL percent-decode" $?
berisi "$R" "rediss:// (TLS) belum didukung"
catat "redis: rediss ditolak jelas" $?
berisi "$R" "tidak bisa menyambung ke Redis"
catat "redis: sambung gagal bergalat Indonesia" $?
timeout 30 "$TMP/run/webapi" redis 127.0.0.1 "$PORT" \
    salah 2 >"$TMP/redis.salah.out" 2>&1
berisi "$TMP/redis.salah.out" "AUTH Redis ditolak server"
catat "redis: kata sandi salah ditolak" $?

# --- 5. PostgreSQL lawan mock (semua auth) ----------------------------
for auth in trust cleartext md5 scram; do
    mulai_mock "pg-$auth" postgres --auth "$auth" \
        --pengguna ani --sandi rahasia
    timeout 60 "$TMP/run/probe" postgres 127.0.0.1 "$PORT" \
        ani rahasia >"$TMP/pg-$auth.out" 2>&1
    catat "postgres $auth: probe jalan exit 0" $?
    ada "$TMP/pg-$auth.out" "p.galat_sambung=[]"
    catat "postgres $auth: sambung + autentikasi" $?
    ada "$TMP/pg-$auth.out" "p.baris=2:1,Ani,false;Budi,aktif"
    catat "postgres $auth: baris + NULL terbaca" $?
done
P="$TMP/pg-scram.out"
ada "$P" "p.versi=16.0-mock"
catat "postgres: ParameterStatus server_version" $?
ada "$P" "p.kolom=id,nama,catatan"
catat "postgres: nama kolom RowDescription" $?
ada "$P" "p.tipe=23,25"
catat "postgres: OID tipe kolom" $?
ada "$P" "p.tag=SELECT 2"
catat "postgres: tag CommandComplete" $?
ada "$P" "p.param=1,Ani:SELECT 1"
catat "postgres: kueri berparameter extended protocol" $?
ada "$P" "p.param_null=false:[]"
catat "postgres: parameter NULL" $?
ada "$P" "p.insert_tag=INSERT 0 1"
catat "postgres: tag INSERT" $?
ada "$P" "p.sisip_terbaca=Citra:SELECT 1"
catat "postgres: mock stateful sisipan terbaca lagi" $?
ada "$P" "p.count_aktif=2"
catat "postgres: mock UPDATE + COUNT + WHERE IS NOT NULL" $?
ada "$P" "p.tx=2->3"
catat "postgres: mock BEGIN/DELETE/ROLLBACK" $?
berisi "$P" "p.galat=42P01:PostgreSQL menolak kueri"
catat "postgres: ErrorResponse + SQLSTATE" $?
ada "$P" "p.sesudah_galat=1"
catat "postgres: koneksi bisa dipakai sesudah galat" $?
ada "$P" "p.md5=900150983cd24fb0d6963f7d28e17f72"
catat "postgres: MD5 vektor baku" $?
berisi "$P" "sslmode=require butuh TLS"
catat "postgres: sslmode=require ditolak jelas" $?
mulai_mock pg-salah postgres --auth scram \
    --pengguna ani --sandi rahasia
timeout 60 "$TMP/run/webapi" postgres 127.0.0.1 "$PORT" \
    ani salah toko >"$TMP/pg-salah.out" 2>&1
berisi "$TMP/pg-salah.out" "password authentication failed"
catat "postgres: kata sandi SCRAM salah ditolak server" $?

# --- 6. MySQL lawan mock (plugin + switch + cache) --------------------
for plugin in native caching switch; do
    mulai_mock "my-$plugin" mysql --plugin "$plugin" \
        --sandi rahasia
    timeout 30 "$TMP/run/probe" mysql 127.0.0.1 "$PORT" \
        ani rahasia >"$TMP/my-$plugin.out" 2>&1
    catat "mysql $plugin: probe jalan exit 0" $?
    ada "$TMP/my-$plugin.out" "m.galat_sambung=[]"
    catat "mysql $plugin: handshake + autentikasi" $?
    ada "$TMP/my-$plugin.out" "m.baris=2:1,Ani,false;Budi,aktif"
    catat "mysql $plugin: resultset + NULL terbaca" $?
done
M="$TMP/my-caching.out"
ada "$M" "m.versi=8.0.0-mock"
catat "mysql: versi server handshake" $?
ada "$M" "m.ping=[]"
catat "mysql: COM_PING" $?
ada "$M" "m.kolom=id,nama,catatan"
catat "mysql: definisi kolom" $?
ada "$M" "m.param=1,Ani"
catat "mysql: kueri berparameter ? sisi klien" $?
berisi "$M" "parameter '?' pada SQL lebih banyak"
catat "mysql: jumlah parameter salah ditolak" $?
ada "$M" "m.insert=1:3"
catat "mysql: OK packet terpengaruh + id sisip otomatis" $?
ada "$M" "m.sisip_terbaca=Citra"
catat "mysql: mock stateful sisipan terbaca lagi" $?
ada "$M" "m.count_aktif=2"
catat "mysql: mock UPDATE + COUNT + WHERE IS NOT NULL" $?
berisi "$M" "m.galat=1146:42S02:MySQL menolak kueri"
catat "mysql: ERR packet kode + SQLSTATE" $?
ada "$M" "m.init_db=[]"
catat "mysql: COM_INIT_DB" $?
ada "$M" "m.sha1=a9993e364706816aba3e25717850c26c9cd0d89d"
catat "mysql: SHA1 vektor baku" $?
mulai_mock my-dingin mysql --plugin caching \
    --sandi rahasia --cache-dingin
timeout 30 "$TMP/run/probe" mysql 127.0.0.1 "$PORT" \
    ani rahasia >"$TMP/my-dingin.out" 2>&1
berisi "$TMP/my-dingin.out" "autentikasi penuh"
catat "mysql: caching jalur penuh ditolak tanpa izin polos" $?
timeout 30 "$TMP/run/probe" mysql 127.0.0.1 "$PORT" \
    ani rahasia polos >"$TMP/my-dingin-polos.out" 2>&1
ada "$TMP/my-dingin-polos.out" "m.galat_sambung=[]"
catat "mysql: caching jalur penuh dengan izin sandi polos lokal" $?
mulai_mock my-salah mysql --plugin native --sandi rahasia
timeout 30 "$TMP/run/webapi" mysql 127.0.0.1 "$PORT" \
    ani salah toko >"$TMP/my-salah.out" 2>&1
berisi "$TMP/my-salah.out" "Access denied"
catat "mysql: kata sandi salah ditolak server" $?

echo ""
echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
