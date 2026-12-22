#!/bin/sh
# Tes fase 84 (tanda tangan paket + SBOM/provenance),
# fase 88 (audit keamanan compiler/stdlib + regresi temuan),
# fase 89 + 23 (fuzzing terbatas deterministik parser/
# server/registry/compiler + korpus regresi + sanitizer).
#
# Semua dibangun lewat rantai DZECK tanpa cc: bibit bootstrap
# membangun compiler generasi-1 dari selfhost/dzeckc.dzeck
# (guard kedalaman parser ada di sumber; bibit lama belum
# memuatnya sampai dibangun ulang saat integrasi), lalu
# gen1 membangun pkg/registry/tanda_paket/unit.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_REG=""
PID_MOCK=""
trap 'for p in "$PID_REG" "$PID_MOCK"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; rm -rf "$TMP"' EXIT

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

PORT_REG="${TANDA_PORT_REGISTRY:-18241}"
PORT_MOCK="${TANDA_PORT_MOCK:-18242}"
URL_REG="http://127.0.0.1:$PORT_REG"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/home"

tunggu_port() {
    i=0
    while [ $i -lt 60 ]; do
        if python3 -c "import socket,sys; s=socket.create_connection(('127.0.0.1',$1),1); s.close()" 2>/dev/null; then
            return 0
        fi
        i=$((i + 1))
        sleep 0.25
    done
    return 1
}

# --- 1. Compiler generasi-1 dari bibit bootstrap ---------------------
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

rantai tools/pkg.dzeck "$TMP/pkg" >"$TMP/pkg.log" 2>&1
catat "pkg terbangun (integrasi tanda_paket)" $?
rantai examples/registry.dzeck "$TMP/registry" \
    >"$TMP/registry-build.log" 2>&1
catat "registry terbangun (amplop tanda_paket)" $?
rantai tools/tanda_paket.dzeck "$TMP/tanda_paket" \
    >"$TMP/tanda-build.log" 2>&1
catat "tools/tanda_paket terbangun" $?

# --- 2. Unit stdlib tanda_paket + json (regresi audit) ----------------
cat > "$TMP/run/unit.dzeck" <<'EOF'
use stdlib::json;
use stdlib::sha256;
use stdlib::tanda_paket;

fn sah_json(teks: String) -> bool {
    return json::valid(&teks);
}

fn bt(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn main() {
    let kunci: String =
        "kunci-uji-tanda-paket-0123456789abcdef";
    let paths: Vec<String> = ["src/lib.dzeck", "dzeck.toml"];
    let isi: Vec<String> = [
        "pub fn kali(a: i64, b: i64) -> i64 { return a * b; }\n",
        "[paket]\nnama = \"hitung\"\n"];
    let dep: Vec<String> = ["bob/bantu >=1.0.0"];
    let checksum: String = sha256::hex("payload-uji");
    let sbom_teks: String = tanda_paket::sbom("alice",
        "hitung", "1.0.0", paths.clone(), isi.clone(),
        dep.clone());
    println("sbom.cyclonedx=" + bt(
        sbom_teks.contains("\"bomFormat\":\"CycloneDX\"")));
    println("sbom.hash_berkas=" + bt(sbom_teks.contains(
        sha256::hex(isi[0].clone()))));
    println("sbom.dependensi=" + bt(
        sbom_teks.contains("bob/bantu")));
    println("sbom.json_sah=" + bt(json::valid(&sbom_teks)));
    let prov: String = tanda_paket::provenance("alice",
        "hitung", "1.0.0", checksum.clone(), sbom_teks.clone(),
        "pkg-dzeck", "registry:uji");
    println("prov.slsa=" + bt(
        prov.contains("https://slsa.dev/provenance/v1")));
    println("prov.subjek=" + bt(
        prov.contains(checksum.clone())));
    let amplop: String = tanda_paket::tandatangani(kunci.clone(),
        "alice", "hitung", "1.0.0", checksum.clone(),
        paths.clone(), isi.clone(), dep.clone(), "pkg-dzeck",
        "registry:uji");
    println("tanda.amplop_ada=" + bt(amplop.clone() != ""));
    let sah: tanda_paket::Hasil = tanda_paket::verifikasi(
        kunci.clone(), "alice", "hitung", "1.0.0",
        checksum.clone(), paths.clone(), isi.clone(),
        dep.clone(), amplop.clone());
    println("tanda.verifikasi_sah=" + bt(sah.sah));
    let kunci_salah: tanda_paket::Hasil =
        tanda_paket::verifikasi(
            "kunci-lain-yang-panjangnya-cukup-0123456789",
            "alice", "hitung", "1.0.0", checksum.clone(),
            paths.clone(), isi.clone(), dep.clone(),
            amplop.clone());
    println("tanda.kunci_salah_ditolak=" + bt(!kunci_salah.sah));
    let isi_rusak: Vec<String> = [
        "pub fn kali(a: i64, b: i64) -> i64 { return a + b; }\n",
        isi[1].clone()];
    let berkas_rusak: tanda_paket::Hasil =
        tanda_paket::verifikasi(kunci.clone(), "alice",
            "hitung", "1.0.0", checksum.clone(), paths.clone(),
            isi_rusak, dep.clone(), amplop.clone());
    println("tanda.berkas_rusak_ditolak=" + bt(
        !berkas_rusak.sah));
    let versi_rusak: tanda_paket::Hasil =
        tanda_paket::verifikasi(kunci.clone(), "alice",
            "hitung", "9.9.9", checksum.clone(), paths.clone(),
            isi.clone(), dep.clone(), amplop.clone());
    println("tanda.versi_rusak_ditolak=" + bt(
        !versi_rusak.sah));
    let checksum_rusak: tanda_paket::Hasil =
        tanda_paket::verifikasi(kunci.clone(), "alice",
            "hitung", "1.0.0", sha256::hex("lain"),
            paths.clone(), isi.clone(), dep.clone(),
            amplop.clone());
    println("tanda.checksum_rusak_ditolak=" + bt(
        !checksum_rusak.sah));
    println("tanda.kunci_pendek=" + bt(
        tanda_paket::tandatangani("pendek", "alice", "hitung",
            "1.0.0", checksum.clone(), paths.clone(),
            isi.clone(), dep.clone(), "pkg-dzeck",
            "registry:uji") == ""));
    // Regresi audit JSON: kedalaman, angka, surrogate, NUL.
    let mut dalam: String = "";
    let mut i: i64 = 0;
    while i < 5000 {
        dalam.push_str("[");
        i = i + 1;
    }
    dalam.push_str("1");
    i = 0;
    while i < 5000 {
        dalam.push_str("]");
        i = i + 1;
    }
    println("json.dalam_ditolak=" + bt(!json::valid(&dalam)));
    println("json.angka_01=" + bt(
        !sah_json("{\"a\":01}")));
    println("json.angka_titik=" + bt(
        !sah_json("{\"a\":1.}")));
    println("json.angka_plus=" + bt(
        !sah_json("{\"a\":1+2}")));
    println("json.surrogate_tunggal=" + bt(
        !sah_json("{\"a\":\"\\ud800\"}")));
    println("json.nul=" + bt(
        !sah_json("{\"a\":\"x\\u0000y\"}")));
    println("json.surrogate_pasangan=" + bt(
        sah_json("{\"a\":\"\\ud83d\\ude00\"}")));
    println("json.normal=" + bt(sah_json(
        "{\"a\":[1,-0.5e-2,true,null]}")));
}
EOF
rantai "$TMP/run/unit.dzeck" "$TMP/run/unit" \
    >"$TMP/unit-build.log" 2>&1 \
    && "$TMP/run/unit" > "$TMP/unit.out" 2>&1
UNIT_RC=$?
[ "$UNIT_RC" -ne 0 ] && cat "$TMP/unit-build.log" "$TMP/unit.out" 2>/dev/null
catat "unit tanda_paket+json jalan" "$UNIT_RC"
for kunci in sbom.cyclonedx sbom.hash_berkas sbom.dependensi \
    sbom.json_sah prov.slsa prov.subjek tanda.amplop_ada \
    tanda.verifikasi_sah tanda.kunci_salah_ditolak \
    tanda.berkas_rusak_ditolak tanda.versi_rusak_ditolak \
    tanda.checksum_rusak_ditolak tanda.kunci_pendek \
    json.dalam_ditolak json.angka_01 json.angka_titik \
    json.angka_plus json.surrogate_tunggal json.nul \
    json.surrogate_pasangan json.normal; do
    grep -qx "$kunci=true" "$TMP/unit.out"
    catat "unit $kunci" $?
done

# --- 3. Tool CLI tanda_paket -------------------------------------------
PAKET="$TMP/paket"
mkdir -p "$PAKET/src"
cat > "$PAKET/dzeck.toml" <<'EOF'
[paket]
pemilik = "alice"
nama = "hitung"
versi = "1.0.0"
deskripsi = "Kalkulator | sederhana"
EOF
printf 'pub fn kali(a: i64, b: i64) -> i64 { return a * b; }\n' \
    > "$PAKET/src/lib.dzeck"

"$TMP/tanda_paket" buat-kunci "$TMP/kunci.txt" \
    >"$TMP/buat-kunci.out" 2>&1
catat "buat-kunci" $?
[ "$(stat -c %a "$TMP/kunci.txt" 2>/dev/null)" = "600" ]
catat "berkas kunci chmod 600" $?
"$TMP/tanda_paket" buat-kunci "$TMP/kunci.txt" \
    >"$TMP/buat-kunci2.out" 2>&1
[ $? -ne 0 ]
catat "buat-kunci menolak menimpa" $?
"$TMP/tanda_paket" buat-kunci "$TMP/kunci-lain.txt" \
    >"$TMP/buat-kunci3.out" 2>&1
catat "buat-kunci kedua (kunci salah untuk tes)" $?

"$TMP/tanda_paket" tandatangani "$PAKET" "$TMP/kunci.txt" \
    "$TMP/keluar" >"$TMP/tandatangani.out" 2>&1
catat "tandatangani dir paket" $?
[ -f "$TMP/keluar/hitung-1.0.0.sbom.json" ] \
    && [ -f "$TMP/keluar/hitung-1.0.0.provenance.json" ] \
    && [ -f "$TMP/keluar/hitung-1.0.0.tanda.json" ]
catat "SBOM+provenance+tanda tertulis" $?
python3 -c "import json,sys; d=json.load(open('$TMP/keluar/hitung-1.0.0.sbom.json')); assert d['bomFormat']=='CycloneDX'; p=json.load(open('$TMP/keluar/hitung-1.0.0.provenance.json')); assert p['predicateType']=='https://slsa.dev/provenance/v1'"
catat "SBOM/provenance JSON sah bentuk CycloneDX/SLSA" $?
"$TMP/tanda_paket" verifikasi "$PAKET" "$TMP/kunci.txt" \
    "$TMP/keluar/hitung-1.0.0.tanda.json" \
    >"$TMP/verifikasi.out" 2>&1
catat "verifikasi paket utuh sah" $?
"$TMP/tanda_paket" verifikasi "$PAKET" "$TMP/kunci-lain.txt" \
    "$TMP/keluar/hitung-1.0.0.tanda.json" \
    >"$TMP/verifikasi-salah.out" 2>&1
[ $? -ne 0 ] && grep -q "gagal" "$TMP/verifikasi-salah.out"
catat "verifikasi kunci salah gagal" $?

cp "$PAKET/src/lib.dzeck" "$TMP/lib-asli.dzeck"
printf 'pub fn kali(a: i64, b: i64) -> i64 { return a + b; }\n' \
    > "$PAKET/src/lib.dzeck"
"$TMP/tanda_paket" verifikasi "$PAKET" "$TMP/kunci.txt" \
    "$TMP/keluar/hitung-1.0.0.tanda.json" \
    >"$TMP/verifikasi-rusak.out" 2>&1
[ $? -ne 0 ]
catat "verifikasi berkas diubah gagal" $?
cp "$TMP/lib-asli.dzeck" "$PAKET/src/lib.dzeck"

printf 'X' >> "$TMP/keluar/hitung-1.0.0.sbom.json"
"$TMP/tanda_paket" verifikasi "$PAKET" "$TMP/kunci.txt" \
    "$TMP/keluar/hitung-1.0.0.tanda.json" \
    >"$TMP/verifikasi-sbom.out" 2>&1
[ $? -ne 0 ] && grep -q "SBOM pendamping" \
    "$TMP/verifikasi-sbom.out"
catat "verifikasi SBOM pendamping diubah gagal" $?

# --- 4. Registry + pkg ujung-ke-ujung -----------------------------------
DZECK_REGISTRY_DB="$TMP/registry.db" \
    "$TMP/registry" "$PORT_REG" >"$TMP/registry.log" 2>&1 &
PID_REG=$!
tunggu_port "$PORT_REG"
catat "registry hidup" $?

HOME="$TMP/home" "$TMP/pkg" login alice "$URL_REG" \
    >"$TMP/login.out" 2>&1
catat "pkg login alice" $?
HOME="$TMP/home" DZECK_KUNCI_TANDA="$TMP/kunci.txt" \
    "$TMP/pkg" publish "$PAKET" "$URL_REG" \
    >"$TMP/publish.out" 2>&1
catat "pkg publish bertanda tangan" $?
grep -q "ditandatangani" "$TMP/publish.out"
catat "publish melaporkan penandatanganan" $?
curl -m 5 -s "$URL_REG/paket/alice/hitung/1.0.0" \
    > "$TMP/payload.json"
grep -q '"tanda_paket"' "$TMP/payload.json"
catat "registry menyimpan+mengembalikan amplop" $?

buat_proyek() {
    mkdir -p "$TMP/$1/src"
    printf 'fn main() { println(1); }\n' > "$TMP/$1/src/main.dzeck"
}
buat_proyek proyek-ok
(cd "$TMP/proyek-ok" && HOME="$TMP/home" \
    DZECK_KUNCI_VERIFIKASI="$TMP/kunci.txt" \
    DZECK_WAJIB_TANDA=1 "$TMP/pkg" install alice/hitung 1.0.0 \
    "$URL_REG") >"$TMP/install-ok.out" 2>&1
catat "install wajib-tanda + kunci benar" $?
grep -q "terverifikasi" "$TMP/install-ok.out"
catat "install melaporkan tanda terverifikasi" $?
[ -f "$TMP/proyek-ok/vendor/alice/hitung/src/lib.dzeck" ]
catat "berkas vendor terpasang" $?

buat_proyek proyek-salah
(cd "$TMP/proyek-salah" && HOME="$TMP/home" \
    DZECK_KUNCI_VERIFIKASI="$TMP/kunci-lain.txt" \
    "$TMP/pkg" install alice/hitung 1.0.0 "$URL_REG") \
    >"$TMP/install-salah.out" 2>&1
[ $? -ne 0 ] && grep -q "tidak sah" "$TMP/install-salah.out" \
    && [ ! -e "$TMP/proyek-salah/vendor" ]
catat "install kunci salah ditolak sebelum menulis" $?

# Paket tanpa tanda: wajib-tanda dan kunci-verifikasi menolak.
sed -i 's/versi = "1.0.0"/versi = "1.0.1"/' "$PAKET/dzeck.toml"
HOME="$TMP/home" "$TMP/pkg" publish "$PAKET" "$URL_REG" \
    >"$TMP/publish-polos.out" 2>&1
catat "pkg publish tanpa tanda (1.0.1)" $?
buat_proyek proyek-wajib
(cd "$TMP/proyek-wajib" && HOME="$TMP/home" \
    DZECK_WAJIB_TANDA=1 DZECK_KUNCI_VERIFIKASI="$TMP/kunci.txt" \
    "$TMP/pkg" install alice/hitung 1.0.1 "$URL_REG") \
    >"$TMP/install-wajib.out" 2>&1
[ $? -ne 0 ] && grep -q "tanpa tanda tangan" \
    "$TMP/install-wajib.out"
catat "install wajib-tanda menolak paket polos" $?
buat_proyek proyek-polosan
(cd "$TMP/proyek-polosan" && HOME="$TMP/home" \
    "$TMP/pkg" install alice/hitung 1.0.1 "$URL_REG") \
    >"$TMP/install-polosan.out" 2>&1
catat "install paket polos tanpa kebijakan tetap jalan" $?

# Registry menolak path ganda + amplop tidak konsisten.
TOKEN_CAROL="$(curl -m 5 -s -X POST "$URL_REG/akun" \
    -H 'Content-Type: application/json' \
    -d '{"nama":"carol"}' | python3 -c \
    'import json,sys; print(json.load(sys.stdin).get("token",""))')"
[ -n "$TOKEN_CAROL" ]
catat "akun carol untuk tes penolakan registry" $?
python3 - "$TMP/ganda.json" "$TMP/amplop-rusak.json" <<'PY'
import json, sys
dasar = {"pemilik": "carol", "nama": "ganda", "versi": "1.0.0",
         "deskripsi": "uji", "dependensi": [],
         "berkas": [
             {"path": "dzeck.toml", "isi": "[paket]\n"},
             {"path": "src/lib.dzeck", "isi": "pub fn f() {}\n"},
             {"path": "src/lib.dzeck", "isi": "pub fn g() {}\n"}]}
json.dump(dasar, open(sys.argv[1], "w"))
dasar["nama"] = "amplop"
dasar["berkas"] = dasar["berkas"][:2]
dasar["tanda_paket"] = "{}"
json.dump(dasar, open(sys.argv[2], "w"))
PY
KODE_GANDA="$(curl -m 5 -s -o "$TMP/ganda.out" -w '%{http_code}' \
    -X POST "$URL_REG/publish" \
    -H "Authorization: Bearer $TOKEN_CAROL" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/ganda.json")"
[ "$KODE_GANDA" = "400" ] && grep -q "ganda" "$TMP/ganda.out"
catat "registry menolak publish path berkas ganda" $?
KODE_AMPLP="$(curl -m 5 -s -o "$TMP/amplop.out" -w '%{http_code}' \
    -X POST "$URL_REG/publish" \
    -H "Authorization: Bearer $TOKEN_CAROL" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/amplop-rusak.json")"
[ "$KODE_AMPLP" = "400" ] && grep -q "tanda_paket" "$TMP/amplop.out"
catat "registry menolak amplop tanda tidak konsisten" $?

# Rusak amplop di DB: checksum payload tetap cocok, tetapi
# verifikasi tanda klien harus gagal (SBOM diubah).
python3 - "$TMP/registry.db" <<'PY'
import json, sqlite3, sys
db = sqlite3.connect(sys.argv[1])
payload = db.execute(
    "SELECT payload FROM paket_v2 WHERE pemilik='alice' "
    "AND nama='hitung' AND versi='1.0.0'").fetchone()[0]
data = json.loads(payload)
amplop = json.loads(data["tanda_paket"])
amplop["sbom"] = amplop["sbom"].replace("hitung", "h1tung")
data["tanda_paket"] = json.dumps(amplop)
db.execute("UPDATE paket_v2 SET payload=? WHERE pemilik='alice' "
           "AND nama='hitung' AND versi='1.0.0'",
           (json.dumps(data),))
db.commit()
PY
buat_proyek proyek-rusak-tanda
(cd "$TMP/proyek-rusak-tanda" && HOME="$TMP/home" \
    DZECK_KUNCI_VERIFIKASI="$TMP/kunci.txt" \
    "$TMP/pkg" install alice/hitung 1.0.0 "$URL_REG") \
    >"$TMP/install-rusak-tanda.out" 2>&1
[ $? -ne 0 ] && grep -q "tidak sah" \
    "$TMP/install-rusak-tanda.out"
catat "install SBOM amplop diubah di DB ditolak" $?

kill "$PID_REG" 2>/dev/null || true
PID_REG=""

# --- 5. Mock registry jahat: checksum hilang / path ganda ---------------
cat > "$TMP/mock-jahat.py" <<'PY'
import hashlib, json, socket, sys
port = int(sys.argv[1])
berkas = [{"path": "dzeck.toml", "isi": "[paket]\n"},
          {"path": "src/lib.dzeck", "isi": "pub fn f() {}\n"}]
def payload(nama, daftar, checksum=True):
    kanonik = {"pemilik": "alice", "nama": nama,
               "versi": "1.0.0", "deskripsi": "uji",
               "dependensi": [], "berkas": daftar}
    keluar = dict(kanonik)
    if checksum:
        keluar["checksum"] = hashlib.sha256(json.dumps(
            kanonik, separators=(",", ":"),
            ensure_ascii=False).encode()).hexdigest()
    return keluar
def item(nama):
    return {"pemilik": "alice", "nama": nama, "versi": "1.0.0",
            "deskripsi": "uji", "unduhan": 0,
            "deprecated": False, "checksum": "0" * 64,
            "dependensi": []}
rute = {
    "/info/alice/tanpachecksum": {
        "pemilik": "alice", "nama": "tanpachecksum",
        "terbaru": "1.0.0", "unduhan": 0,
        "versi": [item("tanpachecksum")]},
    "/paket/alice/tanpachecksum/1.0.0":
        payload("tanpachecksum", berkas, checksum=False),
    "/info/alice/ganda": {
        "pemilik": "alice", "nama": "ganda",
        "terbaru": "1.0.0", "unduhan": 0,
        "versi": [item("ganda")]},
    "/paket/alice/ganda/1.0.0":
        payload("ganda", berkas + [berkas[1]]),
}
server = socket.socket()
server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
server.bind(("127.0.0.1", port))
server.listen(16)
while True:
    koneksi, _ = server.accept()
    data = b""
    while b"\r\n\r\n" not in data:
        potong = koneksi.recv(65536)
        if not potong:
            break
        data += potong
    path = data.split(b" ")[1].decode().split("?")[0] \
        if b" " in data else "/"
    isi = json.dumps(rute.get(
        path, {"error": "tidak ada"})).encode()
    status = 200 if path in rute else 404
    koneksi.sendall(b"HTTP/1.1 " + str(status).encode()
                    + b" OK\r\nContent-Type: application/json"
                    + b"\r\nContent-Length: "
                    + str(len(isi)).encode()
                    + b"\r\nConnection: close\r\n\r\n" + isi)
    koneksi.close()
PY
python3 "$TMP/mock-jahat.py" "$PORT_MOCK" \
    >"$TMP/mock.log" 2>&1 &
PID_MOCK=$!
tunggu_port "$PORT_MOCK"
catat "mock registry jahat hidup" $?
buat_proyek proyek-tanpa-checksum
(cd "$TMP/proyek-tanpa-checksum" && HOME="$TMP/home" \
    "$TMP/pkg" install alice/tanpachecksum 1.0.0 \
    "http://127.0.0.1:$PORT_MOCK") \
    >"$TMP/install-tanpa-checksum.out" 2>&1
[ $? -ne 0 ] && grep -q "tanpa checksum" \
    "$TMP/install-tanpa-checksum.out"
catat "install payload tanpa checksum ditolak (audit 88)" $?
buat_proyek proyek-ganda
(cd "$TMP/proyek-ganda" && HOME="$TMP/home" \
    "$TMP/pkg" install alice/ganda 1.0.0 \
    "http://127.0.0.1:$PORT_MOCK") \
    >"$TMP/install-ganda.out" 2>&1
[ $? -ne 0 ] && grep -q "ganda" "$TMP/install-ganda.out"
catat "install payload path ganda ditolak (audit 88)" $?
kill "$PID_MOCK" 2>/dev/null || true
PID_MOCK=""

# --- 6. Fuzz terbatas deterministik + korpus + sanitizer ----------------
python3 scripts/fuzz-dzeck.py \
    --dzeckc "$GEN1/dzeckc-dzeck" --asm "$GEN1/asm-dzeck" \
    --link "$GEN1/link-dzeck" \
    --target korpus,compiler,json,http,sanitizer,registry \
    --registry-bin "$TMP/registry" \
    --port "$PORT_REG" \
    --iterasi "${FUZZ_ITERASI:-40}" \
    --seed "${FUZZ_SEED:-20261222}" \
    --simpan-temuan "$TMP/temuan" >"$TMP/fuzz.out" 2>&1
catat "fuzz korpus+compiler+json+http+sanitizer+registry" $?
cat "$TMP/fuzz.out"
grep -q "0 temuan" "$TMP/fuzz.out"
catat "fuzz melaporkan 0 temuan" $?

echo "tanda-fuzz-audit-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
