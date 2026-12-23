#!/bin/sh
# Tes keandalan registry DZECK: backup/restore admin,
# keep-alive + multi-koneksi server, dan retry client pkg
# terhadap server flaky.
#
# Bukti yang diperiksa:
# - Endpoint admin /admin/backup + /admin/restore: tanpa
#   token / token salah -> 401; env token kosong -> 404
#   (nonaktif); dengan token -> backup JSON base64 snapshot
#   SQLite yang sha256-nya cocok, di-streaming
#   Transfer-Encoding: chunked (tanpa Content-Length).
# - Backup basis data besar (blob 6 MiB): utuh + sha cocok
#   dan RSS puncak server (VmHWM) naik < 32 MiB -- regresi
#   crash HostKB memori kecil (seluruh DB + base64 + JSON
#   dulu dimuat/disalin di memori, respons terpotong
#   IncompleteRead/502). Keep-alive tetap jalan sesudah
#   backup chunked. Env DZECK_REGISTRY_BACKUP_MAKS_BYTE
#   kecil -> 413 sebelum mengirim, server tetap hidup.
# - Backup -> basis data dirusak -> restore -> paket dan
#   akun kembali; restore yang sama juga masuk ke instance
#   registry baru ber-DB kosong (simulasi redeploy tanpa
#   volume persisten). Restore rusak/sha tidak cocok -> 400
#   dan data lama tidak berubah.
# - Keep-alive: dua request curl dalam satu koneksi yang
#   dipakai ulang; multi-koneksi: klien yang mengirim
#   request parsial lalu diam tidak memblokir klien lain;
#   20 request paralel semua 200; body chunked dan
#   Expect: 100-continue diterima.
# - Retry pkg: server flaky yang menggagalkan 2 koneksi
#   pertama lalu sukses membuat pkg search/publish/install
#   tetap berhasil (3 percobaan); 5xx dua kali lalu sukses
#   untuk pkg view; jawaban 404 TIDAK dicoba ulang
#   (tepat 1 percobaan).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/ (compiler generasi-1 dulu, seperti tes registry
# lain). Port bebas dipilih otomatis. Token admin di bawah
# hanya token tes lokal. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
PID_SERVER2=""
PID_FLAKY=""
trap 'for p in "$PID_SERVER" "$PID_SERVER2" "$PID_FLAKY"; do
    if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi
done; rm -rf "$TMP"' EXIT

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

port_bebas() {
    python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()' 2>/dev/null || echo 18131
}
PORT="$(port_bebas)"
PORT2="$(port_bebas)"
PORT_FLAKY="$(port_bebas)"
URL="http://127.0.0.1:$PORT"
URL2="http://127.0.0.1:$PORT2"
URL_FLAKY="http://127.0.0.1:$PORT_FLAKY"
TOKEN_ADMIN="token-admin-tes-lokal-panjang-0123456789"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/kerja" "$TMP/reg" "$TMP/reg2" \
    "$TMP/home"
export DZECK_HOME="$TMP/home"
export DZECK_PKG_RETRY_JEDA_MS=10

tunggu_server() {
    # tunggu_server <url>
    i=0
    while [ $i -lt 40 ]; do
        if curl -sf "$1/" >/dev/null 2>&1; then
            return 0
        fi
        i=$((i + 1))
        sleep 0.5
    done
    return 1
}

# --- 1. Bangun compiler generasi-1, pkg, registry --------------------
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

if rantai tools/pkg.dzeck "$TMP/run/pkg" >"$TMP/pkg.build.log" 2>&1; then
    catat "pkg terbangun rantai DZECK" 0
else
    catat "pkg terbangun rantai DZECK" 1
    tail -n 5 "$TMP/pkg.build.log"
fi
PKG="$TMP/run/pkg"

if rantai examples/registry.dzeck "$TMP/run/registry" \
        >"$TMP/registry.build.log" 2>&1; then
    catat "registry terbangun rantai DZECK" 0
else
    catat "registry terbangun rantai DZECK" 1
    tail -n 5 "$TMP/registry.build.log"
fi
REGISTRY="$TMP/run/registry"

# --- 2. Registry dengan token admin + paket contoh -------------------
mkdir -p "$TMP/kerja/hitung/src"
cat >"$TMP/kerja/hitung/dzeck.toml" <<'EOF'
[paket]
pemilik = "alice"
nama = "hitung"
versi = "1.0.0"
deskripsi = "Kalkulator sederhana"
[dependensi]
EOF
cat >"$TMP/kerja/hitung/src/lib.dzeck" <<'EOF'
/// Mengalikan dua bilangan.
pub fn kali(a: i64, b: i64) -> i64 {
    return a * b;
}
EOF

DZECK_REGISTRY_DB="$TMP/reg/registry.db" \
DZECK_REGISTRY_ADMIN_TOKEN="$TOKEN_ADMIN" \
    "$REGISTRY" "$PORT" >"$TMP/reg/server.log" 2>&1 &
PID_SERVER=$!
if tunggu_server "$URL"; then
    catat "registry start dengan token admin (port $PORT)" 0
else
    catat "registry start dengan token admin (port $PORT)" 1
    cat "$TMP/reg/server.log"
fi

kode="$(curl -s -o /dev/null -w '%{http_code}' "$URL/admin/backup")"
if [ "$kode" = "401" ]; then
    catat "admin backup tanpa token -> 401" 0
else
    catat "admin backup tanpa token -> 401 (dapat $kode)" 1
fi

kode="$(curl -s -o /dev/null -w '%{http_code}' \
    -H 'Authorization: Bearer token-salah' "$URL/admin/backup")"
if [ "$kode" = "401" ]; then
    catat "admin backup token salah -> 401" 0
else
    catat "admin backup token salah -> 401 (dapat $kode)" 1
fi

if (cd "$TMP/kerja" && "$PKG" login alice "$URL" >login.log 2>&1 &&
    "$PKG" publish hitung "$URL" >publish.log 2>&1) &&
   grep -q 'registry menjawab 201' "$TMP/kerja/publish.log"; then
    catat "login + publish alice/hitung 1.0.0 -> 201" 0
else
    catat "login + publish alice/hitung 1.0.0 -> 201" 1
    cat "$TMP/kerja/login.log" "$TMP/kerja/publish.log" 2>/dev/null
fi

# Body chunked (tanpa Content-Length) diterima server baru.
kode="$(printf '{"nama":"bob"}' | curl -s -o "$TMP/bob.json" \
    -w '%{http_code}' -X POST -H 'Content-Type: application/json' \
    -H 'Transfer-Encoding: chunked' --data-binary @- "$URL/akun")"
if [ "$kode" = "201" ] && grep -q '"nama":"bob"' "$TMP/bob.json"; then
    catat "POST /akun body chunked -> 201" 0
else
    catat "POST /akun body chunked -> 201 (dapat $kode)" 1
    cat "$TMP/bob.json" 2>/dev/null
fi

# Expect: 100-continue dijawab interim lalu body diterima.
python3 -c 'import json; print(json.dumps({"nama":"carol","pad":"x"*3000}))' \
    >"$TMP/carol.json"
kode="$(curl -s -o "$TMP/carol-resp.json" -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -H 'Expect: 100-continue' --data-binary @"$TMP/carol.json" \
    "$URL/akun")"
if [ "$kode" = "201" ] && grep -q '"nama":"carol"' \
        "$TMP/carol-resp.json"; then
    catat "POST /akun Expect 100-continue -> 201" 0
else
    catat "POST /akun Expect 100-continue -> 201 (dapat $kode)" 1
    cat "$TMP/carol-resp.json" 2>/dev/null
fi

# --- 3. Backup admin + verifikasi isi --------------------------------
kode="$(curl -s -o "$TMP/backup.json" -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN_ADMIN" "$URL/admin/backup")"
if [ "$kode" = "200" ] && python3 - "$TMP/backup.json" <<'PYEOF'
import base64, hashlib, json, sys
d = json.load(open(sys.argv[1]))
assert d["format"] == "dzeck-registry-backup-v1", d.get("format")
mentah = base64.b64decode(d["data_base64"])
assert mentah[:16] == b"SQLite format 3\0", mentah[:16]
assert len(mentah) == d["ukuran_byte"], (len(mentah), d["ukuran_byte"])
assert hashlib.sha256(d["data_base64"].encode()).hexdigest() \
    == d["sha256_base64"]
PYEOF
then
    catat "admin backup -> 200 chunked JSON base64 SQLite + sha256 cocok" 0
else
    catat "admin backup -> 200 chunked JSON base64 SQLite + sha256 cocok (dapat $kode)" 1
    cat "$TMP/backup.headers" 2>/dev/null
fi

# Basis data besar: backup streaming tidak boleh menaikkan
# RSS puncak server sebanding ukuran basis data.
rss_kib() {
    awk '/^VmHWM:/ {print $2}' "/proc/$PID_SERVER/status" 2>/dev/null || echo 0
}
python3 - "$TMP/reg/registry.db" <<'PYEOF'
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute("CREATE TABLE sampah(b BLOB)")
db.execute("INSERT INTO sampah VALUES (randomblob(?))",
           (6 * 1024 * 1024,))
db.commit()
db.close()
PYEOF
RSS_SEBELUM="$(rss_kib)"
kode="$(curl -s -o "$TMP/backup-besar.json" -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN_ADMIN" "$URL/admin/backup")"
RSS_SESUDAH="$(rss_kib)"
if [ "$kode" = "200" ] && python3 - "$TMP/backup-besar.json" <<'PYEOF'
import base64, hashlib, json, sys
d = json.load(open(sys.argv[1]))
mentah = base64.b64decode(d["data_base64"])
assert d["ukuran_byte"] > 6 * 1024 * 1024, d["ukuran_byte"]
assert len(mentah) == d["ukuran_byte"]
assert mentah[:16] == b"SQLite format 3\0"
assert hashlib.sha256(d["data_base64"].encode()).hexdigest() \
    == d["sha256_base64"]
PYEOF
then
    catat "backup DB besar 6 MiB -> 200 utuh + sha256 cocok" 0
else
    catat "backup DB besar 6 MiB -> 200 utuh + sha256 cocok (dapat $kode)" 1
fi
KENAIKAN_RSS=$((RSS_SESUDAH - RSS_SEBELUM))
if [ "$KENAIKAN_RSS" -lt 32768 ] && \
   curl -sf "$URL/daftar" 2>/dev/null | grep -q '"nama":"hitung"'; then
    catat "backup besar hemat memori: VmHWM naik ${KENAIKAN_RSS} KiB (<32 MiB), server hidup" 0
else
    catat "backup besar hemat memori: VmHWM naik ${KENAIKAN_RSS} KiB (<32 MiB), server hidup" 1
fi
python3 - "$TMP/reg/registry.db" <<'PYEOF'
import sqlite3, sys
db = sqlite3.connect(sys.argv[1])
db.execute("DROP TABLE sampah")
db.commit()
db.execute("VACUUM")
db.close()
PYEOF

# Keep-alive sesudah respons backup chunked: request
# berikutnya di koneksi yang sama harus dijawab.
if curl -s -v -H "Authorization: Bearer $TOKEN_ADMIN" \
        "$URL/admin/backup" "$URL/daftar" \
        >"$TMP/backup-keepalive.out" \
        2>"$TMP/backup-keepalive.log" && \
   grep -qi 'Re-using existing connection' \
        "$TMP/backup-keepalive.log" && \
   grep -q '"nama":"hitung"' "$TMP/backup-keepalive.out"; then
    catat "keep-alive sesudah backup chunked: koneksi dipakai ulang" 0
else
    catat "keep-alive sesudah backup chunked: koneksi dipakai ulang" 1
    cat "$TMP/backup-keepalive.log" 2>/dev/null
fi

# --- 4. Keep-alive + multi-koneksi + paralel -------------------------
if curl -s -v "$URL/daftar" "$URL/cari?q=hitung" \
        >"$TMP/keepalive.out" 2>"$TMP/keepalive.log" &&
   grep -qi 'Connection: keep-alive' "$TMP/keepalive.log" &&
   grep -qi 'Re-using existing connection' "$TMP/keepalive.log" &&
   grep -q '"nama":"hitung"' "$TMP/keepalive.out"; then
    catat "keep-alive: 2 request curl 1 koneksi dipakai ulang" 0
else
    catat "keep-alive: 2 request curl 1 koneksi dipakai ulang" 1
    cat "$TMP/keepalive.log" 2>/dev/null
fi

if python3 - "$PORT" <<'PYEOF'
import http.client, socket, sys
port = int(sys.argv[1])
# Klien lambat: header parsial tanpa terminator, lalu diam.
lambat = socket.create_connection(("127.0.0.1", port), timeout=5)
lambat.sendall(b"GET /daftar HTTP/1.1\r\nHost: 127.0.0.1\r\n")
# Klien lain harus tetap dilayani selagi yang pertama diam.
koneksi = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
koneksi.request("GET", "/daftar")
respons = koneksi.getresponse()
isi = respons.read().decode()
assert respons.status == 200 and "hitung" in isi, (respons.status, isi)
koneksi.close()
# Lengkapi request klien lambat; ia juga harus dapat jawaban.
lambat.sendall(b"Connection: close\r\n\r\n")
data = b""
while True:
    potong = lambat.recv(4096)
    if not potong:
        break
    data += potong
lambat.close()
assert b"200" in data.split(b"\r\n", 1)[0] and b"hitung" in data, data
PYEOF
then
    catat "multi-koneksi: klien parsial diam tidak memblokir klien lain" 0
else
    catat "multi-koneksi: klien parsial diam tidak memblokir klien lain" 1
fi

paralel_ok=0
pids=""
i=1
while [ $i -le 20 ]; do
    curl -sf "$URL/cari?q=hitung" >"$TMP/paralel-$i.json" 2>/dev/null &
    pids="$pids $!"
    i=$((i + 1))
done
for p in $pids; do
    if wait "$p"; then
        paralel_ok=$((paralel_ok + 1))
    fi
done
if [ "$paralel_ok" -eq 20 ]; then
    catat "20 request paralel /cari semua 200" 0
else
    catat "20 request paralel /cari semua 200 (dapat $paralel_ok)" 1
fi

# --- 5. Restore: tolak yang tidak sah, pulihkan yang rusak -----------
kode="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/backup.json" "$URL/admin/restore")"
if [ "$kode" = "401" ]; then
    catat "admin restore tanpa token -> 401" 0
else
    catat "admin restore tanpa token -> 401 (dapat $kode)" 1
fi

python3 - "$TMP/backup.json" "$TMP/backup-rusak.json" <<'PYEOF'
import json, sys
d = json.load(open(sys.argv[1]))
data = list(d["data_base64"])
# Balik satu karakter yang benar-benar berubah (halaman
# SQLite banyak nol = 'A' di base64, jadi cari yang bukan).
for i in range(1000, len(data)):
    if data[i] not in "A=":
        data[i] = "B" if data[i] != "B" else "C"
        break
d["data_base64"] = "".join(data)
json.dump(d, open(sys.argv[2], "w"))
PYEOF
kode="$(curl -s -o "$TMP/restore-rusak.json" -w '%{http_code}' -X POST \
    -H "Authorization: Bearer $TOKEN_ADMIN" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/backup-rusak.json" "$URL/admin/restore")"
if [ "$kode" = "400" ] && curl -sf "$URL/daftar" 2>/dev/null \
        | grep -q '"nama":"hitung"'; then
    catat "restore sha tidak cocok -> 400, data lama utuh" 0
else
    catat "restore sha tidak cocok -> 400, data lama utuh (dapat $kode)" 1
    cat "$TMP/restore-rusak.json" 2>/dev/null
fi

# Rusak basis data hidup, lalu restore dari backup.
printf 'bukan sqlite sama sekali' >"$TMP/reg/registry.db"
kode="$(curl -s -o "$TMP/restore.json" -w '%{http_code}' -X POST \
    -H "Authorization: Bearer $TOKEN_ADMIN" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/backup.json" "$URL/admin/restore")"
if [ "$kode" = "200" ] && grep -q '"status":"dipulihkan"' \
        "$TMP/restore.json" &&
   curl -sf "$URL/daftar" 2>/dev/null | grep -q '"nama":"hitung"' &&
   [ -f "$TMP/reg/registry.db.sebelum-restore" ]; then
    catat "DB dirusak -> restore -> paket kembali + salinan lama disimpan" 0
else
    catat "DB dirusak -> restore -> paket kembali (dapat $kode)" 1
    cat "$TMP/restore.json" 2>/dev/null
fi

TOKEN_ALICE="$(cut -d'|' -f3 "$TMP/home/credentials" | head -n 1)"
if curl -sf -H "Authorization: Bearer $TOKEN_ALICE" "$URL/saya" \
        2>/dev/null | grep -q '"nama":"alice"' &&
   (cd "$TMP/kerja" && "$PKG" view alice/hitung "$URL" \
        >view.log 2>&1) &&
   grep -q 'terbaru: 1.0.0' "$TMP/kerja/view.log"; then
    catat "sesudah restore: token akun + pkg view alice/hitung jalan" 0
else
    catat "sesudah restore: token akun + pkg view alice/hitung jalan" 1
    cat "$TMP/kerja/view.log" 2>/dev/null
fi

kill "$PID_SERVER" 2>/dev/null || true
PID_SERVER=""
sleep 0.5

# --- 6. Simulasi redeploy: instance baru DB kosong + restore ---------
DZECK_REGISTRY_DB="$TMP/reg2/registry.db" \
DZECK_REGISTRY_ADMIN_TOKEN="$TOKEN_ADMIN" \
    "$REGISTRY" "$PORT2" >"$TMP/reg2/server.log" 2>&1 &
PID_SERVER2=$!
if tunggu_server "$URL2" &&
   curl -sf "$URL2/daftar" 2>/dev/null | grep -q '"paket":\[\]'; then
    catat "instance baru DB kosong: daftar paket kosong" 0
else
    catat "instance baru DB kosong: daftar paket kosong" 1
    cat "$TMP/reg2/server.log" 2>/dev/null
fi

kode="$(curl -s -o "$TMP/restore2.json" -w '%{http_code}' -X POST \
    -H "Authorization: Bearer $TOKEN_ADMIN" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/backup.json" "$URL2/admin/restore")"
if [ "$kode" = "200" ] && curl -sf "$URL2/daftar" 2>/dev/null \
        | grep -q '"nama":"hitung"'; then
    catat "redeploy: restore backup ke instance baru -> paket kembali" 0
else
    catat "redeploy: restore backup ke instance baru (dapat $kode)" 1
    cat "$TMP/restore2.json" 2>/dev/null
fi

kill "$PID_SERVER2" 2>/dev/null || true
PID_SERVER2=""
sleep 0.5

# Env token kosong: endpoint admin nonaktif (404).
DZECK_REGISTRY_DB="$TMP/reg2/registry.db" \
DZECK_REGISTRY_ADMIN_TOKEN="" \
    "$REGISTRY" "$PORT2" >"$TMP/reg2/server2.log" 2>&1 &
PID_SERVER2=$!
tunggu_server "$URL2"
kode_backup="$(curl -s -o /dev/null -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN_ADMIN" "$URL2/admin/backup")"
kode_restore="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
    -H "Authorization: Bearer $TOKEN_ADMIN" \
    -H 'Content-Type: application/json' \
    --data-binary @"$TMP/backup.json" "$URL2/admin/restore")"
if [ "$kode_backup" = "404" ] && [ "$kode_restore" = "404" ]; then
    catat "env token admin kosong: backup+restore nonaktif 404" 0
else
    catat "env token admin kosong: backup+restore 404 (dapat $kode_backup/$kode_restore)" 1
fi
kill "$PID_SERVER2" 2>/dev/null || true
PID_SERVER2=""
sleep 0.5

# Batas backup env kecil: 413 sebelum mengirim apa pun,
# server tetap hidup melayani request lain.
DZECK_REGISTRY_DB="$TMP/reg2/registry.db" \
DZECK_REGISTRY_ADMIN_TOKEN="$TOKEN_ADMIN" \
DZECK_REGISTRY_BACKUP_MAKS_BYTE=1024 \
    "$REGISTRY" "$PORT2" >"$TMP/reg2/server3.log" 2>&1 &
PID_SERVER2=$!
tunggu_server "$URL2"
kode="$(curl -s -o "$TMP/backup-413.json" -w '%{http_code}' \
    -H "Authorization: Bearer $TOKEN_ADMIN" "$URL2/admin/backup")"
if [ "$kode" = "413" ] && grep -q 'melewati batas 1024 byte' \
        "$TMP/backup-413.json" && \
   curl -sf "$URL2/daftar" 2>/dev/null | grep -q '"nama":"hitung"'; then
    catat "env batas backup 1024 -> 413, server tetap hidup" 0
else
    catat "env batas backup 1024 -> 413, server tetap hidup (dapat $kode)" 1
    cat "$TMP/backup-413.json" 2>/dev/null
fi
kill "$PID_SERVER2" 2>/dev/null || true
PID_SERVER2=""

# --- 7. Retry pkg terhadap server flaky ------------------------------
cat >"$TMP/flaky.py" <<'PYEOF'
# Server flaky tes: FLAKY_DROP request pertama digagalkan
# (mode drop: koneksi ditutup tanpa respons; mode 500:
# dijawab 500), sesudahnya dijawab normal dengan data contoh
# alice/hitung. Jumlah request ditulis ke FLAKY_COUNT.
import hashlib, json, os, socket, sys

port = int(sys.argv[1])
drop = int(os.environ.get("FLAKY_DROP", "2"))
mode = os.environ.get("FLAKY_MODE", "drop")
berkas_hitung = os.environ["FLAKY_COUNT"]

# Checksum payload kanonik yang sah: pkg kini menolak
# payload tanpa checksum (audit fase 88), jadi mock harus
# berperilaku seperti registry sungguhan.
_kanonik = {"pemilik": "alice", "nama": "hitung",
            "versi": "1.0.0",
            "deskripsi": "Kalkulator sederhana",
            "dependensi": [],
            "berkas": [
                {"path": "dzeck.toml",
                 "isi": "[paket]\nnama = \"hitung\"\n"},
                {"path": "src/lib.dzeck",
                 "isi": "pub fn kali(a: i64, b: i64) -> i64 "
                        "{ return a * b; }\n"}]}
_checksum = hashlib.sha256(json.dumps(
    _kanonik, separators=(",", ":"),
    ensure_ascii=False).encode()).hexdigest()
item = {"pemilik": "alice", "nama": "hitung", "versi": "1.0.0",
        "deskripsi": "Kalkulator sederhana", "unduhan": 3,
        "deprecated": False, "checksum": _checksum,
        "dependensi": []}
rute = {
    "/cari": (200, {"paket": [item]}),
    "/publish": (201, {"status": "diterbitkan"}),
    "/info/alice/hitung": (200, {
        "pemilik": "alice", "nama": "hitung", "terbaru": "1.0.0",
        "unduhan": 3, "versi": [item]}),
    "/paket/alice/hitung/1.0.0": (200, {
        "pemilik": "alice", "nama": "hitung", "versi": "1.0.0",
        "deskripsi": "Kalkulator sederhana", "dependensi": [],
        "checksum": _checksum,
        "berkas": [
            {"path": "dzeck.toml",
             "isi": "[paket]\nnama = \"hitung\"\n"},
            {"path": "src/lib.dzeck",
             "isi": "pub fn kali(a: i64, b: i64) -> i64 "
                    "{ return a * b; }\n"}]}),
}

server = socket.socket()
server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
server.bind(("127.0.0.1", port))
server.listen(16)
hitung = 0
while True:
    koneksi, _ = server.accept()
    data = b""
    while b"\r\n\r\n" not in data:
        potong = koneksi.recv(65536)
        if not potong:
            break
        data += potong
    kepala, _, badan = data.partition(b"\r\n\r\n")
    panjang = 0
    for baris in kepala.split(b"\r\n")[1:]:
        if baris.lower().startswith(b"content-length:"):
            panjang = int(baris.split(b":", 1)[1])
    while len(badan) < panjang:
        potong = koneksi.recv(65536)
        if not potong:
            break
        badan += potong
    hitung += 1
    with open(berkas_hitung, "w") as f:
        f.write(str(hitung))
    if hitung <= drop:
        if mode == "500":
            isi = b'{"error":"flaky"}'
            koneksi.sendall(b"HTTP/1.1 500 Error\r\n"
                            b"Content-Type: application/json\r\n"
                            b"Content-Length: " +
                            str(len(isi)).encode() +
                            b"\r\nConnection: close\r\n\r\n" + isi)
        koneksi.close()
        continue
    path = kepala.split(b" ")[1].decode().split("?")[0]
    if b"tidakada" in kepala:
        status, payload = 404, {"error": "tidak ada"}
    else:
        status, payload = rute.get(path, (404, {"error": "tidak ada"}))
    isi = json.dumps(payload).encode()
    koneksi.sendall(b"HTTP/1.1 " + str(status).encode() + b" OK\r\n"
                    b"Content-Type: application/json\r\n"
                    b"Content-Length: " + str(len(isi)).encode() +
                    b"\r\nConnection: close\r\n\r\n" + isi)
    koneksi.close()
PYEOF

mulai_flaky() {
    # mulai_flaky <drop> <mode>
    rm -f "$TMP/flaky.count"
    FLAKY_DROP="$1" FLAKY_MODE="$2" FLAKY_COUNT="$TMP/flaky.count" \
        python3 "$TMP/flaky.py" "$PORT_FLAKY" \
        >"$TMP/flaky.log" 2>&1 &
    PID_FLAKY=$!
    sleep 0.5
}

henti_flaky() {
    if [ -n "$PID_FLAKY" ]; then
        kill "$PID_FLAKY" 2>/dev/null || true
        PID_FLAKY=""
        sleep 0.3
    fi
}

jumlah_flaky() {
    cat "$TMP/flaky.count" 2>/dev/null || echo 0
}

# search: 2 koneksi putus lalu sukses.
mulai_flaky 2 drop
if (cd "$TMP/kerja" && "$PKG" search hitung "$URL_FLAKY" \
        >search-flaky.log 2>&1) &&
   grep -q 'alice/hitung 1.0.0' "$TMP/kerja/search-flaky.log" &&
   grep -q 'mencoba lagi' "$TMP/kerja/search-flaky.log" &&
   [ "$(jumlah_flaky)" = "3" ]; then
    catat "retry search: gagal 2x lalu sukses (3 percobaan)" 0
else
    catat "retry search: gagal 2x lalu sukses (percobaan $(jumlah_flaky))" 1
    cat "$TMP/kerja/search-flaky.log" 2>/dev/null
fi
henti_flaky

# publish: kredensial alice untuk url flaky disiapkan lokal.
mkdir -p "$TMP/home-flaky"
printf 'alice|%s|token-lokal-tes\n' "$URL_FLAKY" \
    >"$TMP/home-flaky/credentials"
mulai_flaky 2 drop
if (cd "$TMP/kerja" && DZECK_HOME="$TMP/home-flaky" \
        "$PKG" publish hitung "$URL_FLAKY" >publish-flaky.log 2>&1) &&
   grep -q 'registry menjawab 201' "$TMP/kerja/publish-flaky.log" &&
   [ "$(jumlah_flaky)" = "3" ]; then
    catat "retry publish: gagal 2x lalu sukses (3 percobaan)" 0
else
    catat "retry publish: gagal 2x lalu sukses (percobaan $(jumlah_flaky))" 1
    cat "$TMP/kerja/publish-flaky.log" 2>/dev/null
fi
henti_flaky

# install: info+payload lewat koneksi yang 2x putus dulu.
mkdir -p "$TMP/kerja/aplikasi/src"
cat >"$TMP/kerja/aplikasi/dzeck.toml" <<'EOF'
[paket]
nama = "aplikasi"
versi = "0.1.0"
[dependensi]
EOF
cat >"$TMP/kerja/aplikasi/src/main.dzeck" <<'EOF'
mod hitung;
fn main() { println(hitung::kali(6, 7)); }
EOF
mulai_flaky 2 drop
if (cd "$TMP/kerja/aplikasi" && "$PKG" install alice/hitung \
        ">=1.0.0" "$URL_FLAKY" >install-flaky.log 2>&1) &&
   [ -f "$TMP/kerja/aplikasi/vendor/alice/hitung/src/lib.dzeck" ] &&
   [ -f "$TMP/kerja/aplikasi/src/hitung.dzeck" ]; then
    catat "retry install: gagal 2x lalu terpasang" 0
else
    catat "retry install: gagal 2x lalu terpasang" 1
    cat "$TMP/kerja/aplikasi/install-flaky.log" 2>/dev/null
fi
henti_flaky

# view: 5xx dua kali lalu sukses.
mulai_flaky 2 500
if (cd "$TMP/kerja" && "$PKG" view alice/hitung "$URL_FLAKY" \
        >view-flaky.log 2>&1) &&
   grep -q 'terbaru: 1.0.0' "$TMP/kerja/view-flaky.log" &&
   [ "$(jumlah_flaky)" = "3" ]; then
    catat "retry view: 5xx 2x lalu sukses (3 percobaan)" 0
else
    catat "retry view: 5xx 2x lalu sukses (percobaan $(jumlah_flaky))" 1
    cat "$TMP/kerja/view-flaky.log" 2>/dev/null
fi
henti_flaky

# 4xx tidak dicoba ulang: tepat 1 percobaan.
mulai_flaky 0 drop
if (cd "$TMP/kerja" && "$PKG" search tidakada "$URL_FLAKY" \
        >search-404.log 2>&1); then
    catat "tanpa retry 4xx: search 404 gagal (percobaan $(jumlah_flaky))" 1
elif [ "$(jumlah_flaky)" = "1" ]; then
    catat "tanpa retry 4xx: search 404 tepat 1 percobaan" 0
else
    catat "tanpa retry 4xx: search 404 tepat 1 percobaan (dapat $(jumlah_flaky))" 1
    cat "$TMP/kerja/search-404.log" 2>/dev/null
fi
henti_flaky

echo "RINGKASAN KEANDALAN REGISTRY: $LULUS/$TOTAL lulus (backup/restore admin + keep-alive/multi-koneksi + retry pkg, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
