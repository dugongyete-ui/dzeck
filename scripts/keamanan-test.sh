#!/bin/sh
# Tes keamanan produksi DZECK:
# - stdlib/auth.dzeck: PBKDF2-HMAC-SHA256 murni DZECK di
#   atas stdlib/sha256.dzeck (vektor RFC 4231/8018), salt
#   acak, verifikasi waktu-konstan, hash samar, token acak.
# - stdlib/peran.dzeck: otorisasi peran/izin gagal-tertutup.
# - examples/login_aman.dzeck: daftar/masuk/ganti sandi/
#   peran admin lewat HTTP + cookie session.
# - examples/registry.dzeck: rate limit per IP (429 +
#   Retry-After, X-Forwarded-For opt-in) dan reset token
#   akun (sendiri + admin).
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/ (compiler generasi-1 dari selfhost/dzeckc.dzeck).
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_LOGIN=""
PID_REG=""
trap 'for p in "$PID_LOGIN" "$PID_REG"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; rm -rf "$TMP"' EXIT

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

PORT_LOGIN="${KEAMANAN_PORT_LOGIN:-18122}"
PORT_REG="${KEAMANAN_PORT_REGISTRY:-18121}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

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

# kode_status URL [argumen curl...] -> cetak kode HTTP,
# badan respons di $TMP/badan, header di $TMP/header.
kode() {
    url="$1"; shift
    curl -m 10 -s -o "$TMP/badan" -D "$TMP/header" \
        -w '%{http_code}' "$@" "$url" 2>/dev/null
}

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

# --- 2. Unit auth + peran + sha256 ------------------------------------
cat > "$TMP/run/unit.dzeck" <<'EOF'
use stdlib::auth;
use stdlib::peran;
use stdlib::sha256;

fn periksa(nama: String, kondisi: bool) -> i64 {
    if kondisi {
        println("OK " + nama);
        return 1;
    }
    println("GAGAL " + nama);
    return 0;
}

fn main() {
    let mut lulus: i64 = 0;
    let mut total: i64 = 0;

    total = total + 1;
    lulus = lulus + periksa("sha256 hex abc",
        sha256::hex("abc") ==
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    total = total + 1;
    lulus = lulus + periksa("sha256 hex kosong",
        sha256::hex("") ==
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    total = total + 1;
    lulus = lulus + periksa("sha256 hex_byte ikut byte NUL",
        sha256::hex_byte([0, 97, 98, 99]) ==
        "609f6e36d2405585188d5cfd761f407c7cc46a7d3f314c88270469dde315fcd1");

    total = total + 1;
    lulus = lulus + periksa("hmac RFC4231 Jefe",
        auth::hmac_sha256_hex("Jefe",
            "what do ya want for nothing?") ==
        "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843");
    let mut kunci_panjang: String = "";
    let mut i: i64 = 0;
    while i < 100 {
        kunci_panjang.push_str("k");
        i = i + 1;
    }
    total = total + 1;
    lulus = lulus + periksa("hmac kunci >64 byte di-hash dulu",
        auth::hmac_sha256_hex(kunci_panjang, "pesan") ==
        "802dea69e7a532a78f6461d9b39d106d78764107f1837b33c2c528aa43f57be3");

    total = total + 1;
    lulus = lulus + periksa("pbkdf2 vektor c=1",
        auth::pbkdf2_hex("password", "73616c74", 1, 32) ==
        "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b");
    total = total + 1;
    lulus = lulus + periksa("pbkdf2 vektor c=2",
        auth::pbkdf2_hex("password", "73616c74", 2, 32) ==
        "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43");
    total = total + 1;
    lulus = lulus + periksa("pbkdf2 vektor c=4096",
        auth::pbkdf2_hex("password", "73616c74", 4096, 32) ==
        "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a");
    total = total + 1;
    lulus = lulus + periksa("pbkdf2 dkLen 64 dua blok",
        auth::pbkdf2_hex("password", "73616c74", 1, 64) ==
        "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
        + "4dbf3a2f3dad3377264bb7b8e8330d4efc7451418617dabef683735361cdc18c");
    total = total + 1;
    lulus = lulus + periksa("pbkdf2 masukan tidak sah ditolak",
        auth::pbkdf2_hex("password", "bukan-hex", 1, 32) == ""
        && auth::pbkdf2_hex("password", "73616c74", 0, 32) == ""
        && auth::pbkdf2_hex("password", "73616c74", 1, 65) == "");

    let hash1: String = auth::hash_password_dengan_iterasi(
        "kata-sandi-panjang-123", 500);
    let hash2: String = auth::hash_password_dengan_iterasi(
        "kata-sandi-panjang-123", 500);
    total = total + 1;
    lulus = lulus + periksa("hash format pbkdf2-sha256",
        hash1.starts_with("pbkdf2-sha256$500$"));
    total = total + 1;
    lulus = lulus + periksa("salt acak: hash sama sandi berbeda",
        hash1 != hash2);
    total = total + 1;
    lulus = lulus + periksa("verifikasi sandi benar",
        auth::verifikasi("kata-sandi-panjang-123",
            hash1.clone()));
    total = total + 1;
    lulus = lulus + periksa("verifikasi sandi salah ditolak",
        !auth::verifikasi("kata-sandi-panjang-124",
            hash1.clone()));
    total = total + 1;
    lulus = lulus + periksa("verifikasi sandi kosong ditolak",
        !auth::verifikasi("", hash1.clone()));
    total = total + 1;
    lulus = lulus + periksa("verifikasi format rusak ditolak",
        !auth::verifikasi("kata-sandi-panjang-123", "rusak")
        && !auth::verifikasi("kata-sandi-panjang-123",
            "pbkdf2-sha256$999999999$"
            + "00000000000000000000000000000000$"
            + "00000000000000000000000000000000"
            + "00000000000000000000000000000000"));
    total = total + 1;
    lulus = lulus + periksa("perlu_hash_ulang iterasi rendah",
        auth::perlu_hash_ulang(hash1.clone())
        && auth::perlu_hash_ulang("format-lama"));
    total = total + 1;
    lulus = lulus + periksa("hash samar selalu gagal verifikasi",
        !auth::verifikasi("kata-sandi-panjang-123",
            auth::hash_samar_dengan_iterasi(10)));

    let mulai: i64 = time_ms();
    let hash_bawaan: String =
        auth::hash_password("kata-sandi-panjang-123");
    let lama_ms: i64 = time_ms() - mulai;
    println("INFO hash_password bawaan iterasi "
        + to_string(auth::iterasi_bawaan()) + " dalam "
        + to_string(lama_ms) + " ms");
    total = total + 1;
    lulus = lulus + periksa("hash bawaan terverifikasi",
        auth::verifikasi("kata-sandi-panjang-123",
            hash_bawaan.clone())
        && !auth::perlu_hash_ulang(hash_bawaan));

    let sandi_pendek: String = "pendek";
    let sandi_kosong: String = "";
    let sandi_panjang: String = "kata-sandi-panjang-123";
    total = total + 1;
    lulus = lulus + periksa("galat_password Indonesia",
        auth::galat_password(&sandi_pendek) ==
            "kata sandi minimal 12 karakter"
        && auth::galat_password(&sandi_kosong) ==
            "kata sandi wajib diisi"
        && auth::galat_password(&sandi_panjang) == "");

    let rahasia_a: String = "rahasia-123";
    let rahasia_b: String = "rahasia-124";
    let rahasia_c: String = "rahasia-12";
    total = total + 1;
    lulus = lulus + periksa("sama_konstan",
        auth::sama_konstan(&rahasia_a, &rahasia_a)
        && !auth::sama_konstan(&rahasia_a, &rahasia_b)
        && !auth::sama_konstan(&rahasia_a, &rahasia_c));

    let token1: String = auth::token_acak(24);
    let token2: String = auth::token_acak(24);
    total = total + 1;
    lulus = lulus + periksa("token_acak 48 hex dan unik",
        chars(token1.clone()).len() == 48 && token1 != token2
        && auth::token_acak(4) == "");

    // Peran.
    total = total + 1;
    lulus = lulus + periksa("peran level hierarki",
        peran::level("tamu") == 0
        && peran::level("pengguna") == 10
        && peran::level("moderator") == 20
        && peran::level("admin") == 30
        && peran::level("pemilik") == 40
        && peran::level("hantu") == 0 - 1);
    total = total + 1;
    lulus = lulus + periksa("peran boleh mewarisi izin bawah",
        peran::boleh("admin", "baca")
        && peran::boleh("admin", "kelola_pengguna")
        && !peran::boleh("admin", "kelola_sistem")
        && peran::boleh("pemilik", "kelola_sistem")
        && !peran::boleh("pengguna", "moderasi")
        && peran::boleh("moderator", "hapus"));
    total = total + 1;
    lulus = lulus + periksa("peran gagal-tertutup tak dikenal",
        !peran::boleh("hantu", "baca")
        && !peran::boleh("admin", "izin-aneh")
        && !peran::peran_sah("hantu")
        && peran::peran_sah(" Admin "));
    total = total + 1;
    lulus = lulus + periksa("peran daftar koma",
        peran::boleh_dari_daftar("pengguna,moderator", "hapus")
        && !peran::boleh_dari_daftar("pengguna,tamu",
            "kelola_pengguna")
        && peran::peran_tertinggi("pengguna, admin ,tamu")
            == "admin");
    total = total + 1;
    lulus = lulus + periksa("peran daftar_izin",
        peran::daftar_izin("pengguna").len() == 2
        && peran::daftar_izin("pemilik").len() == 6
        && peran::daftar_izin("hantu").len() == 0);
    total = total + 1;
    lulus = lulus + periksa("peran tolak + status_akses",
        peran::tolak("pengguna", "kelola_pengguna") ==
            "akses ditolak: peran pengguna tidak punya izin "
            + "kelola_pengguna (minimal admin)"
        && peran::tolak("admin", "baca") == ""
        && peran::status_akses("admin", "baca") == 0
        && peran::status_akses("pengguna", "hapus") == 403
        && peran::status_akses("hantu", "baca") == 401);
    total = total + 1;
    lulus = lulus + periksa("peran boleh_atau_pemilik",
        peran::boleh_atau_pemilik("pengguna", "hapus",
            "ani", "ani")
        && !peran::boleh_atau_pemilik("pengguna", "hapus",
            "ani", "budi")
        && peran::boleh_atau_pemilik("moderator", "hapus",
            "ani", "budi")
        && !peran::boleh_atau_pemilik("pengguna", "hapus",
            "", ""));

    println("UNIT " + to_string(lulus) + "/" + to_string(total));
    if lulus != total {
        exit(1);
    }
}
EOF
if rantai "$TMP/run/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1; then
    catat "unit: auth+peran+sha256 terbangun rantai DZECK" 0
else
    catat "unit: auth+peran+sha256 terbangun rantai DZECK" 1
    tail -n 5 "$TMP/unit.build.log"
fi
"$TMP/run/unit" > "$TMP/unit.out" 2>&1
catat "unit: vektor PBKDF2/HMAC + peran semua lulus" $?
grep -E '^(INFO|UNIT|GAGAL)' "$TMP/unit.out" || true

# --- 3. Contoh login aman ----------------------------------------------
if rantai examples/login_aman.dzeck "$TMP/run/login_aman" \
        >"$TMP/login.build.log" 2>&1; then
    catat "contoh: examples/login_aman.dzeck terbangun" 0
else
    catat "contoh: examples/login_aman.dzeck terbangun" 1
    tail -n 5 "$TMP/login.build.log"
fi

DZECK_LOGIN_DB="$TMP/login.db" DZECK_AUTH_ITERASI=200 \
DZECK_ADMIN_NAMA=bos DZECK_ADMIN_SANDI='sandi-admin-panjang' \
    "$TMP/run/login_aman" "$PORT_LOGIN" >"$TMP/login.log" 2>&1 &
PID_LOGIN=$!
tunggu_port "$PORT_LOGIN"
B="http://127.0.0.1:$PORT_LOGIN"

K=$(kode "$B/daftar" -X POST -d 'nama=ani&sandi=kata-sandi-ani-123')
[ "$K" = 201 ] && grep -q '"peran":"pengguna"' "$TMP/badan"
catat "login: daftar ani -> 201 peran pengguna" $?

K=$(kode "$B/daftar" -X POST -d 'nama=budi&sandi=pendek')
[ "$K" = 400 ] && grep -q 'kata sandi minimal 12 karakter' "$TMP/badan"
catat "login: sandi pendek -> 400 pesan Indonesia" $?

K=$(kode "$B/daftar" -X POST -d 'nama=ani&sandi=kata-sandi-ani-123')
[ "$K" = 409 ]
catat "login: daftar nama sama -> 409" $?

K=$(kode "$B/masuk" -X POST -d 'nama=ani&sandi=salah-total-12345')
cp "$TMP/badan" "$TMP/badan-salah"
[ "$K" = 401 ] && grep -q 'nama atau kata sandi salah' "$TMP/badan"
catat "login: sandi salah -> 401 generik" $?

K=$(kode "$B/masuk" -X POST -d 'nama=hantu&sandi=salah-total-12345')
[ "$K" = 401 ] && cmp -s "$TMP/badan" "$TMP/badan-salah"
catat "login: nama tak dikenal -> 401 pesan sama persis" $?

K=$(kode "$B/masuk" -c "$TMP/kue-ani" -X POST \
    -d 'nama=ani&sandi=kata-sandi-ani-123')
[ "$K" = 200 ] && grep -qi 'Set-Cookie: sesi=.*HttpOnly' "$TMP/header"
catat "login: masuk benar -> cookie sesi HttpOnly" $?

K=$(kode "$B/profil" -b "$TMP/kue-ani")
[ "$K" = 200 ] && grep -q '"nama":"ani"' "$TMP/badan" \
    && grep -q '"peran":"pengguna"' "$TMP/badan"
catat "login: profil dari session" $?

K=$(kode "$B/admin" -b "$TMP/kue-ani")
[ "$K" = 403 ] && grep -q 'tidak punya izin kelola_pengguna' "$TMP/badan"
catat "login: pengguna ke /admin -> 403 peran" $?

K=$(kode "$B/masuk" -c "$TMP/kue-bos" -X POST \
    -d 'nama=bos&sandi=sandi-admin-panjang')
[ "$K" = 200 ]
catat "login: admin awal dari env bisa masuk" $?

K=$(kode "$B/admin" -b "$TMP/kue-bos")
[ "$K" = 200 ] && grep -q '"nama":"ani"' "$TMP/badan" \
    && grep -q '"nama":"bos","peran":"admin"' "$TMP/badan"
catat "login: admin melihat daftar pengguna" $?

K=$(kode "$B/admin/peran" -b "$TMP/kue-bos" -X POST \
    -d 'nama=ani&peran=moderator')
[ "$K" = 200 ]
catat "login: admin menaikkan ani jadi moderator" $?

K=$(kode "$B/profil" -b "$TMP/kue-ani")
[ "$K" = 200 ] && grep -q '"peran":"moderator"' "$TMP/badan"
catat "login: peran baru langsung berlaku di session lama" $?

K=$(kode "$B/admin/peran" -b "$TMP/kue-bos" -X POST \
    -d 'nama=bos&peran=pengguna')
[ "$K" = 400 ] && grep -q 'tidak bisa menurunkan peran sendiri' "$TMP/badan"
catat "login: admin tidak bisa mengunci dirinya sendiri" $?

K=$(kode "$B/ganti-sandi" -b "$TMP/kue-ani" -X POST \
    -d 'sandi_lama=salah-total-12345&sandi_baru=sandi-baru-ani-456')
[ "$K" = 401 ]
catat "login: ganti sandi dengan sandi lama salah -> 401" $?

K=$(kode "$B/ganti-sandi" -b "$TMP/kue-ani" -X POST \
    -d 'sandi_lama=kata-sandi-ani-123&sandi_baru=sandi-baru-ani-456')
[ "$K" = 200 ]
catat "login: ganti sandi benar -> 200" $?

K=$(kode "$B/keluar" -b "$TMP/kue-ani" -X POST)
[ "$K" = 200 ]
catat "login: keluar -> 200" $?

K=$(kode "$B/profil" -b "$TMP/kue-ani")
[ "$K" = 401 ]
catat "login: profil sesudah keluar -> 401" $?

K=$(kode "$B/masuk" -X POST -d 'nama=ani&sandi=sandi-baru-ani-456')
[ "$K" = 200 ]
catat "login: masuk dengan sandi baru" $?

kill "$PID_LOGIN" 2>/dev/null || true
wait "$PID_LOGIN" 2>/dev/null || true
PID_LOGIN=""

python3 - "$TMP/login.db" <<'PY'
import sqlite3, sys
path = sys.argv[1]
c = sqlite3.connect(path)
rows = dict((n, h) for n, h in
            c.execute("select nama, hash_sandi from pengguna"))
assert rows, "pengguna kosong"
for nama, h in rows.items():
    assert h.startswith("pbkdf2-sha256$200$"), (nama, h)
    assert len(h.split("$")[2]) == 32, (nama, h)
isi = open(path, "rb").read()
for sandi in (b"kata-sandi-ani-123", b"sandi-baru-ani-456",
              b"sandi-admin-panjang"):
    assert sandi not in isi, sandi
print("db login bersih dari sandi asli")
PY
catat "login: DB hanya hash PBKDF2, sandi asli tidak tersimpan" $?

# --- 4. Registry: reset token + rate limit ------------------------------
if rantai examples/registry.dzeck "$TMP/run/registry" \
        >"$TMP/registry.build.log" 2>&1; then
    catat "registry: terbangun dengan auth+peran" 0
else
    catat "registry: terbangun dengan auth+peran" 1
    tail -n 5 "$TMP/registry.build.log"
fi

mulai_registry() {
    # argumen: env tambahan sebagai VAR=nilai...
    env DZECK_REGISTRY_DB="$TMP/reg.db" "$@" \
        "$TMP/run/registry" "$PORT_REG" >"$TMP/reg.log" 2>&1 &
    PID_REG=$!
    tunggu_port "$PORT_REG"
}
berhenti_registry() {
    kill "$PID_REG" 2>/dev/null || true
    wait "$PID_REG" 2>/dev/null || true
    PID_REG=""
    sleep 0.3
}
token_dari_badan() {
    python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['token'])" \
        "$TMP/badan"
}

R="http://127.0.0.1:$PORT_REG"
# Sensitif 6/menit: akun, reset sendiri, admin reset x3,
# akun bob = 6; akun carol berikutnya harus 429.
mulai_registry DZECK_REGISTRY_RATE=100 \
    DZECK_REGISTRY_RATE_SENSITIF=6 \
    DZECK_REGISTRY_ADMIN_TOKEN=token-admin-rahasia-123

K=$(kode "$R/akun" -X POST -d '{"nama":"alice"}')
TOK1=$(token_dari_badan)
[ "$K" = 201 ] && [ -n "$TOK1" ]
catat "registry: buat akun alice -> token" $?

K=$(kode "$R/saya" -H "Authorization: Bearer $TOK1")
[ "$K" = 200 ] && grep -q '"peran":"pengguna"' "$TMP/badan"
catat "registry: /saya membawa peran pengguna" $?

K=$(kode "$R/akun/reset-token" -X POST \
    -H "Authorization: Bearer $TOK1")
TOK2=$(token_dari_badan)
[ "$K" = 200 ] && [ -n "$TOK2" ] && [ "$TOK2" != "$TOK1" ] \
    && grep -q 'token lama langsung tidak sah' "$TMP/badan"
catat "registry: reset token sendiri -> token baru" $?

K=$(kode "$R/saya" -H "Authorization: Bearer $TOK1")
[ "$K" = 401 ]
catat "registry: token lama langsung tidak sah" $?

K=$(kode "$R/saya" -H "Authorization: Bearer $TOK2")
[ "$K" = 200 ]
catat "registry: token baru sah" $?

K=$(kode "$R/admin/reset-token" -X POST -d '{"nama":"alice"}')
[ "$K" = 401 ]
catat "registry: admin reset tanpa token admin -> 401" $?

K=$(kode "$R/admin/reset-token" -X POST \
    -H "Authorization: Bearer token-salah" -d '{"nama":"alice"}')
[ "$K" = 401 ]
catat "registry: admin reset token admin salah -> 401" $?

K=$(kode "$R/admin/reset-token" -X POST \
    -H "Authorization: Bearer token-admin-rahasia-123" \
    -d '{"nama":"alice"}')
TOK3=$(token_dari_badan)
[ "$K" = 200 ] && [ -n "$TOK3" ] && [ "$TOK3" != "$TOK2" ]
catat "registry: admin reset token alice -> token baru" $?

K=$(kode "$R/saya" -H "Authorization: Bearer $TOK2")
[ "$K" = 401 ]
catat "registry: token sebelum admin reset tidak sah" $?

K=$(kode "$R/akun" -X POST -d '{"nama":"bob"}')
[ "$K" = 201 ]
catat "registry: akun bob masih dalam batas sensitif" $?

K=$(kode "$R/akun" -X POST -d '{"nama":"carol"}')
[ "$K" = 429 ] && grep -qi '^Retry-After: [0-9]' "$TMP/header" \
    && grep -q 'terlalu banyak permintaan' "$TMP/badan"
catat "registry: lewat batas sensitif -> 429 + Retry-After" $?

berhenti_registry

# Rate umum kecil, sensitif mati: GET / ketiga harus 429.
# (Hitungan umum dari run sebelumnya ikut karena tabel
# batas_rate persisten; jendela sama, jadi langsung kena.)
mulai_registry DZECK_REGISTRY_RATE=2 \
    DZECK_REGISTRY_RATE_SENSITIF=0
K=$(kode "$R/")
[ "$K" = 429 ]
catat "registry: rate umum persisten antar-restart -> 429" $?
berhenti_registry

# X-Forwarded-For hanya dipercaya bila env menyalakannya:
# klien XFF berbeda dapat jatah sendiri.
rm -f "$TMP/reg.db"
mulai_registry DZECK_REGISTRY_RATE=1 \
    DZECK_REGISTRY_RATE_SENSITIF=0 \
    DZECK_REGISTRY_PERCAYA_XFF=1
K=$(kode "$R/" -H 'X-Forwarded-For: 1.2.3.4')
[ "$K" = 200 ]
catat "registry: XFF tepercaya klien pertama -> 200" $?
K=$(kode "$R/" -H 'X-Forwarded-For: 1.2.3.4')
[ "$K" = 429 ]
catat "registry: XFF sama lewat batas -> 429" $?
K=$(kode "$R/" -H 'X-Forwarded-For: 5.6.7.8')
[ "$K" = 200 ]
catat "registry: XFF berbeda jatah sendiri -> 200" $?
berhenti_registry

# Tanpa token admin env, admin reset nonaktif (404) dan
# akun tak dikenal yang di-reset admin -> 404.
mulai_registry DZECK_REGISTRY_RATE=0 \
    DZECK_REGISTRY_RATE_SENSITIF=0
K=$(kode "$R/admin/reset-token" -X POST -d '{"nama":"alice"}')
[ "$K" = 404 ]
catat "registry: tanpa token admin env admin reset -> 404" $?
berhenti_registry
mulai_registry DZECK_REGISTRY_RATE=0 \
    DZECK_REGISTRY_RATE_SENSITIF=0 \
    DZECK_REGISTRY_ADMIN_TOKEN=token-admin-rahasia-123
K=$(kode "$R/admin/reset-token" -X POST \
    -H "Authorization: Bearer token-admin-rahasia-123" \
    -d '{"nama":"hantu"}')
[ "$K" = 404 ] && grep -q 'tidak ditemukan' "$TMP/badan"
catat "registry: admin reset akun tak dikenal -> 404" $?
berhenti_registry

echo "keamanan-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
