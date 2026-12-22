#!/bin/sh
# Tes keamanan/web batch 2 DZECK (fase 39 + 29):
# - stdlib/sha256.dzeck cepat: inkremental, digest byte,
#   midstate selesai_dengan, tabel byte baru_cepat,
#   batas padding 55..120 byte lawan vektor Python.
# - stdlib/auth.dzeck: HMAC midstate + PBKDF2 tabel byte
#   (vektor RFC 4231/8018 tetap cocok), iterasi bawaan
#   naik 4096 -> 16384 terukur (tetap jauh di bawah
#   rekomendasi OWASP 600.000 untuk SHA-256 native).
# - stdlib/jwt.dzeck: HS256 ketat (alg none/HS384, typ,
#   exp/nbf/iat, kunci ganda, kunci pendek ditolak),
#   vektor RFC 7515 A.1.
# - stdlib/kerangka.dzeck: CSRF double-submit
#   (app.pakai_csrf, POST tanpa token 403) + header
#   keamanan bawaan (app.pakai_header_keamanan).
# - examples/keamanan_web.dzeck lewat HTTP + curl.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/ (compiler generasi-1 dari selfhost/dzeckc.dzeck).
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_SERVER=""
trap 'if [ -n "$PID_SERVER" ]; then kill "$PID_SERVER" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

PORT="${KEAMANAN2_PORT:-18123}"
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

# --- 2. Unit sha256 + auth + jwt + kerangka --------------------------
cat > "$TMP/run/unit.dzeck" <<'EOF'
use stdlib::auth;
use stdlib::base64;
use stdlib::bytes;
use stdlib::jwt;
use stdlib::kerangka;
use stdlib::kerangka::middleware_csrf;
use stdlib::sha256;

fn periksa(nama: String, kondisi: bool) -> i64 {
    if kondisi {
        println("OK " + nama);
        return 1;
    }
    println("GAGAL " + nama);
    return 0;
}

fn teks_a(n: i64) -> String {
    let mut hasil: String = "";
    let mut i: i64 = 0;
    while i < n {
        hasil.push_str("a");
        i = i + 1;
    }
    return hasil;
}

fn beranda(ctx: kerangka::Konteks) -> String {
    return kerangka::html(200, "<form method=\"post\">"
        + kerangka::csrf_field(kerangka::csrf_token(&ctx))
        + "</form>");
}

fn kirim(ctx: kerangka::Konteks) -> String {
    return kerangka::teks(200,
        "terkirim: " + kerangka::form(&ctx, "pesan"));
}

fn echo_api(ctx: kerangka::Konteks) -> String {
    return kerangka::json(200, "{\"ok\":true}");
}

fn buat_app() -> kerangka::Aplikasi {
    let mut app: kerangka::Aplikasi = kerangka::baru();
    app.pakai_csrf();
    app.pakai_header_keamanan();
    app.csrf_kecuali("/api");
    app.get("/", beranda);
    app.post("/kirim", kirim);
    app.post("/api/echo", echo_api);
    app.post("/apixyz", echo_api);
    return app;
}

fn main() {
    let mut lulus: i64 = 0;
    let mut total: i64 = 0;

    // SHA-256 dasar + byte + inkremental.
    total = total + 1;
    lulus = lulus + periksa("sha256 hex abc + kosong + NUL",
        sha256::hex("abc") ==
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        && sha256::hex("") ==
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        && sha256::hex_byte([0, 97, 98, 99]) ==
        "609f6e36d2405585188d5cfd761f407c7cc46a7d3f314c88270469dde315fcd1");
    let digest: Vec<i64> = sha256::byte([97, 98, 99]);
    total = total + 1;
    lulus = lulus + periksa("sha256 byte() digest mentah 32",
        digest.len() == 32 && digest[0] == 186
        && digest[31] == 173
        && sha256::hex_dari_byte(digest) == sha256::hex("abc"));
    let mut inkremental: sha256::Sha256 = sha256::baru();
    inkremental.tambah_teks("a");
    inkremental.tambah([98]);
    let tengah: String = inkremental.hex_selesai();
    inkremental.tambah_teks("c");
    total = total + 1;
    lulus = lulus + periksa("sha256 inkremental + selesai tak merusak",
        tengah ==
        "fb8e20fc2e4c3f248c60c39bd652f3c1347298bb977b8b4d5903b85055620603"
        && inkremental.hex_selesai() == sha256::hex("abc")
        && inkremental.total_byte() == 3);
    let mut midstate: sha256::Sha256 = sha256::baru();
    midstate.tambah_teks("ab");
    total = total + 1;
    lulus = lulus + periksa("sha256 selesai_dengan midstate",
        sha256::hex_dari_byte(midstate.selesai_dengan([99]))
            == sha256::hex("abc")
        && midstate.hex_selesai() ==
        "fb8e20fc2e4c3f248c60c39bd652f3c1347298bb977b8b4d5903b85055620603");
    let mut cepat: sha256::Sha256 = sha256::baru_cepat();
    cepat.tambah_teks("abc");
    total = total + 1;
    lulus = lulus + periksa("sha256 baru_cepat tabel byte sama hasil",
        cepat.hex_selesai() == sha256::hex("abc")
        && sha256::hex_dari_byte(cepat.selesai_dengan([100]))
            == sha256::hex("abcd"));
    // Batas padding lawan hashlib Python.
    total = total + 1;
    lulus = lulus + periksa("sha256 padding 55/56/57",
        sha256::hex(teks_a(55)) ==
        "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318"
        && sha256::hex(teks_a(56)) ==
        "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a"
        && sha256::hex(teks_a(57)) ==
        "f13b2d724659eb3bf47f2dd6af1accc87b81f09f59f2b75e5c0bed6589dfe8c6");
    total = total + 1;
    lulus = lulus + periksa("sha256 padding 63/64/65/119/120",
        sha256::hex(teks_a(63)) ==
        "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34"
        && sha256::hex(teks_a(64)) ==
        "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"
        && sha256::hex(teks_a(65)) ==
        "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0"
        && sha256::hex(teks_a(119)) ==
        "31eba51c313a5c08226adf18d4a359cfdfd8d2e816b13f4af952f7ea6584dcfb"
        && sha256::hex(teks_a(120)) ==
        "2f3d335432c70b580af0e8e1b3674a7c020d683aa5f73aaaedfdc55af904c21c");
    let mulai_sha: i64 = time_ms();
    let mut i: i64 = 0;
    let mut hasil_sha: String = "";
    while i < 500 {
        hasil_sha = sha256::hex("abc");
        i = i + 1;
    }
    println("INFO sha256 hex x500 dalam "
        + to_string(time_ms() - mulai_sha) + " ms " + hasil_sha);

    // Auth: HMAC byte + PBKDF2 vektor + iterasi bawaan.
    let kunci_hmac: Vec<i64> = [11, 11, 11, 11, 11, 11, 11, 11,
        11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11];
    let pesan_hmac: Vec<i64> = [72, 105, 32, 84, 104, 101, 114, 101];
    total = total + 1;
    lulus = lulus + periksa("hmac_sha256_byte RFC4231 kasus 1",
        sha256::hex_dari_byte(
            auth::hmac_sha256_byte(kunci_hmac, pesan_hmac)) ==
        "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7");
    total = total + 1;
    lulus = lulus + periksa("hmac teks Jefe tetap cocok",
        auth::hmac_sha256_hex("Jefe",
            "what do ya want for nothing?") ==
        "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843");
    let mulai_pbkdf2: i64 = time_ms();
    let pbkdf2_4096: String =
        auth::pbkdf2_hex("password", "73616c74", 4096, 32);
    println("INFO pbkdf2 4096 iterasi dalam "
        + to_string(time_ms() - mulai_pbkdf2) + " ms");
    total = total + 1;
    lulus = lulus + periksa("pbkdf2 vektor c=1/2/4096 tetap cocok",
        auth::pbkdf2_hex("password", "73616c74", 1, 32) ==
        "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
        && auth::pbkdf2_hex("password", "73616c74", 2, 32) ==
        "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43"
        && pbkdf2_4096 ==
        "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a");
    total = total + 1;
    lulus = lulus + periksa("iterasi bawaan naik ke 16384",
        auth::iterasi_bawaan() == 16384
        && auth::perlu_hash_ulang(
            "pbkdf2-sha256$4096$"
            + "00000000000000000000000000000000$"
            + "00000000000000000000000000000000"
            + "00000000000000000000000000000000")
        && auth::hash_samar().starts_with(
            "pbkdf2-sha256$16384$"));
    let mulai_hash: i64 = time_ms();
    let hash_bawaan: String =
        auth::hash_password("kata-sandi-panjang-123");
    println("INFO hash_password bawaan iterasi "
        + to_string(auth::iterasi_bawaan()) + " dalam "
        + to_string(time_ms() - mulai_hash) + " ms");
    total = total + 1;
    lulus = lulus + periksa("hash bawaan 16384 terverifikasi",
        hash_bawaan.starts_with("pbkdf2-sha256$16384$")
        && auth::verifikasi("kata-sandi-panjang-123",
            hash_bawaan.clone())
        && !auth::perlu_hash_ulang(hash_bawaan));

    // JWT.
    let kunci: String = "kunci-rahasia-server-minimal-32-byte!!";
    let dibuat: jwt::Hasil =
        jwt::buat_dengan_exp(kunci.clone(), "ani", 3600);
    let diperiksa: jwt::Hasil =
        jwt::verifikasi(kunci.clone(), dibuat.token.clone());
    total = total + 1;
    lulus = lulus + periksa("jwt buat_dengan_exp + verifikasi + klaim",
        dibuat.galat == "" && diperiksa.galat == ""
        && jwt::klaim_teks(&diperiksa, "sub") == "ani"
        && jwt::klaim_bulat(&diperiksa, "exp", 0)
            > jwt::klaim_bulat(&diperiksa, "iat", 0));
    let token_tetap: String =
        "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
        + "eyJzdWIiOiJhbmkiLCJpYXQiOjE3MDAwMDAwMDAsImV4cCI6NDEwMjQ0NDgwMH0."
        + "zH7pj4QrwxgcuV66vnszP-pj4VWGZi10eocHumcgPJg";
    total = total + 1;
    lulus = lulus + periksa("jwt vektor tetap Python sah + kedaluwarsa",
        jwt::verifikasi_pada(kunci.clone(),
            token_tetap.clone(), 1700000000, 0).galat == ""
        && jwt::verifikasi_pada(kunci.clone(),
            token_tetap.clone(), 4102444801, 0).galat
            == "token JWT sudah kedaluwarsa"
        && jwt::verifikasi_pada(kunci.clone(),
            token_tetap.clone(), 4102444801, 60).galat == "");
    total = total + 1;
    lulus = lulus + periksa("jwt alg none/HS384/typ salah ditolak",
        jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0."
            + "eyJzdWIiOiJhbmkiLCJleHAiOjQxMDI0NDQ4MDB9.",
            1700000000, 0).galat != ""
        && jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzM4NCIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJleHAiOjQxMDI0NDQ4MDB9."
            + "q1lw0NbJmWMzoL_fofB0eOHAnnJ9UtTdaG_oRaVF41w",
            1700000000, 0).galat == "alg JWT wajib HS256"
        && jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXUyJ9."
            + "eyJzdWIiOiJhbmkiLCJleHAiOjQxMDI0NDQ4MDB9."
            + "cEKgT8-4xtuismYxh7XdY4kIPktn4PhcgDKuj-Hg0y8",
            1700000000, 0).galat == "typ JWT wajib JWT bila ada");
    total = total + 1;
    lulus = lulus + periksa("jwt tanpa exp/exp teks/pecahan/ganda ditolak",
        jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJleHAiOiI0MTAyNDQ0ODAwIn0."
            + "jqbLN4ZGrX8pV3qQoYkmanDfXKyMJJEmbLt-90K6L6Y",
            1700000000, 0).galat != ""
        && jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJleHAiOjQxMDI0NDQ4MDAuNX0."
            + "8xwbcXGgMdhEejC2WHfjzxVBsWOoxR4vgVVmuVxxHwE",
            1700000000, 0).galat != ""
        && jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJzdWIiOiJidWRpIiwiZXhwIjo0MTAyNDQ0ODAwfQ."
            + "WgNzqZ7i9db8uFkz51oLm-inZZY5svVNVMEr7-LdfeE",
            1700000000, 0).galat
            == "payload JWT memuat kunci JSON ganda"
        && jwt::buat(kunci.clone(), "{\"sub\":\"ani\"}").galat
            == "payload JWT wajib memuat exp"
        && jwt::buat(kunci.clone(), "[1,2]").galat
            == "payload JWT wajib objek JSON");
    total = total + 1;
    lulus = lulus + periksa("jwt tanda tangan/kunci lain/nbf ditolak",
        jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJleHAiOjQxMDI0NDQ4MDB9."
            + "W-JYWIjqA1-ci79EnNwVCxBpgMvJLQMzQ8l1EakQo2U",
            1700000000, 0).galat == "tanda tangan JWT tidak sah"
        && jwt::verifikasi_pada(kunci.clone(),
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
            + "eyJzdWIiOiJhbmkiLCJuYmYiOjE4MDAwMDAwMDAsImV4cCI6NDEwMjQ0NDgwMH0."
            + "LmrEJIa-NDwrF_IwRF3yfAEPcIMMuEI9VSCP7GSACm4",
            1700000000, 0).galat
            == "token JWT belum berlaku (nbf)"
        && jwt::verifikasi_pada(kunci.clone(), "a.b",
            1700000000, 0).galat
            == "token JWT wajib tiga segmen dipisah titik"
        && jwt::buat("kunci-pendek",
            "{\"exp\":4102444800}").galat
            == "kunci JWT minimal 32 byte");
    let kunci_b64: String =
        "AyM1SysPpbyDfgZld3umj1qzKObwVMkoqQ-EstJQLr_T-1qS0gZH75aKtMN3Yj0iPS4hcgUuTwjAzZr1Z9CAow";
    let kunci_rfc: bytes::Hasil =
        base64::decode_url(&kunci_b64);
    let token_rfc: String =
        "eyJ0eXAiOiJKV1QiLA0KICJhbGciOiJIUzI1NiJ9."
        + "eyJpc3MiOiJqb2UiLA0KICJleHAiOjEzMDA4MTkzODAsDQogImh0dHA6Ly9leGFtcGxlLmNvbS9pc19yb290Ijp0cnVlfQ."
        + "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
    let periksa_rfc: jwt::Hasil = jwt::verifikasi_pada_byte(
        kunci_rfc.data.ke_daftar(), token_rfc.clone(),
        1300819000, 0);
    total = total + 1;
    lulus = lulus + periksa("jwt vektor RFC 7515 A.1 sah lalu kedaluwarsa",
        kunci_rfc.galat == "" && periksa_rfc.galat == ""
        && jwt::klaim_teks(&periksa_rfc, "iss") == "joe"
        && jwt::verifikasi_pada_byte(
            kunci_rfc.data.ke_daftar(), token_rfc,
            1300819381, 0).galat
            == "token JWT sudah kedaluwarsa");

    // Kerangka CSRF + header keamanan.
    let app: kerangka::Aplikasi = buat_app();
    let token_a: String =
        "0123456789abcdef0123456789abcdef"
        + "0123456789abcdef0123456789abcdef";
    let token_b: String =
        "fedcba9876543210fedcba9876543210"
        + "fedcba9876543210fedcba9876543210";
    let get_awal: String =
        app.tangani("GET / HTTP/1.1\r\nHost: x\r\n\r\n");
    total = total + 1;
    lulus = lulus + periksa("kerangka GET awal: cookie+field CSRF+header",
        get_awal.starts_with("HTTP/1.1 200")
        && get_awal.contains("Set-Cookie: csrf=")
        && get_awal.contains("HttpOnly")
        && get_awal.contains("SameSite=Lax")
        && get_awal.contains("name=\"_csrf\"")
        && get_awal.contains("X-Content-Type-Options: nosniff")
        && get_awal.contains("X-Frame-Options: DENY")
        && get_awal.contains("Content-Security-Policy:")
        && get_awal.contains("frame-ancestors 'none'")
        && !get_awal.contains("Strict-Transport-Security"));
    let post_tanpa: String = app.tangani(
        "POST /kirim HTTP/1.1\r\nHost: x\r\n"
        + "Content-Type: application/x-www-form-urlencoded"
        + "\r\n\r\npesan=halo");
    total = total + 1;
    lulus = lulus + periksa("kerangka POST tanpa token CSRF ditolak 403",
        post_tanpa.starts_with("HTTP/1.1 403")
        && post_tanpa.contains("Token CSRF tidak ada")
        && post_tanpa.contains("X-Content-Type-Options: nosniff"));
    let post_salah: String = app.tangani(
        "POST /kirim HTTP/1.1\r\nHost: x\r\n"
        + "Cookie: csrf=" + token_a.clone() + "\r\n"
        + "Content-Type: application/x-www-form-urlencoded"
        + "\r\n\r\n_csrf=" + token_b.clone() + "&pesan=halo");
    let post_form: String = app.tangani(
        "POST /kirim HTTP/1.1\r\nHost: x\r\n"
        + "Cookie: csrf=" + token_a.clone() + "\r\n"
        + "Content-Type: application/x-www-form-urlencoded"
        + "\r\n\r\n_csrf=" + token_a.clone() + "&pesan=halo");
    let post_header: String = app.tangani(
        "POST /kirim HTTP/1.1\r\nHost: x\r\n"
        + "Cookie: csrf=" + token_a.clone() + "\r\n"
        + "X-CSRF-Token: " + token_a.clone() + "\r\n"
        + "Content-Type: application/x-www-form-urlencoded"
        + "\r\n\r\npesan=halo");
    total = total + 1;
    lulus = lulus + periksa("kerangka CSRF form/header sah, salah ditolak",
        post_salah.starts_with("HTTP/1.1 403")
        && post_form.starts_with("HTTP/1.1 200")
        && post_form.contains("terkirim: halo")
        && !post_form.contains("Set-Cookie: csrf=")
        && post_header.starts_with("HTTP/1.1 200"));
    let post_api: String = app.tangani(
        "POST /api/echo HTTP/1.1\r\nHost: x\r\n\r\n{}");
    let post_apixyz: String = app.tangani(
        "POST /apixyz HTTP/1.1\r\nHost: x\r\n\r\n{}");
    let tidak_ada: String =
        app.tangani("GET /tidak-ada HTTP/1.1\r\nHost: x\r\n\r\n");
    total = total + 1;
    lulus = lulus + periksa("kerangka csrf_kecuali /api saja + 404 berheader",
        post_api.starts_with("HTTP/1.1 200")
        && post_apixyz.starts_with("HTTP/1.1 403")
        && tidak_ada.starts_with("HTTP/1.1 404")
        && tidak_ada.contains("Content-Security-Policy:"));
    let mut app_hsts: kerangka::Aplikasi = kerangka::baru();
    app_hsts.pakai_header_keamanan();
    app_hsts.pakai_hsts();
    app_hsts.atur_csp("-");
    app_hsts.get("/", beranda);
    let respons_hsts: String =
        app_hsts.tangani("GET / HTTP/1.1\r\nHost: x\r\n\r\n");
    let mut app_manual: kerangka::Aplikasi = kerangka::baru();
    app_manual.pakai(middleware_csrf);
    app_manual.post("/kirim", kirim);
    let respons_manual: String = app_manual.tangani(
        "POST /kirim HTTP/1.1\r\nHost: x\r\n\r\npesan=halo");
    total = total + 1;
    lulus = lulus + periksa("kerangka HSTS opt-in, CSP mati, middleware_csrf",
        respons_hsts.contains("Strict-Transport-Security:")
        && !respons_hsts.contains("Content-Security-Policy:")
        && respons_hsts.contains("X-Frame-Options: DENY")
        && respons_manual.starts_with("HTTP/1.1 403")
        && !respons_manual.contains("Set-Cookie: csrf="));
    let respons_mentah: String = kerangka::tambah_header_keamanan(
        kerangka::html(200, "<p>halo</p>"));
    total = total + 1;
    lulus = lulus + periksa("kerangka tambah_header_keamanan manual sekali",
        split(respons_mentah.clone(),
            "Content-Security-Policy").len() == 2
        && kerangka::csrf_field("bukan-token") == ""
        && kerangka::csrf_cookie(token_a.clone(), true)
            .contains("; Secure")
        && kerangka::csrf_meta(token_a.clone())
            .contains("name=\"csrf-token\""));

    println("UNIT " + to_string(lulus) + "/" + to_string(total));
    if lulus != total {
        exit(1);
    }
}
EOF
if rantai "$TMP/run/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1; then
    catat "unit: sha256+auth+jwt+kerangka terbangun rantai DZECK" 0
else
    catat "unit: sha256+auth+jwt+kerangka terbangun rantai DZECK" 1
    tail -n 5 "$TMP/unit.build.log"
fi
"$TMP/run/unit" > "$TMP/unit.out" 2>&1
catat "unit: SHA/PBKDF2/JWT/CSRF semua lulus" $?
grep -E '^(INFO|UNIT|GAGAL)' "$TMP/unit.out" || true

# --- 3. Contoh keamanan_web lewat HTTP --------------------------------
if rantai examples/keamanan_web.dzeck "$TMP/run/keamanan_web" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/keamanan_web.dzeck terbangun" 0
else
    catat "contoh: examples/keamanan_web.dzeck terbangun" 1
    tail -n 5 "$TMP/contoh.build.log"
fi

mulai_server() {
    env DZECK_JWT_KUNCI=kunci-rahasia-server-minimal-32-byte!! "$@" \
        "$TMP/run/keamanan_web" "$PORT" >"$TMP/server.log" 2>&1 &
    PID_SERVER=$!
    tunggu_port "$PORT"
}
berhenti_server() {
    kill "$PID_SERVER" 2>/dev/null || true
    wait "$PID_SERVER" 2>/dev/null || true
    PID_SERVER=""
    sleep 0.3
}

B="http://127.0.0.1:$PORT"
mulai_server
K=$(kode "$B/" -c "$TMP/kue")
CSRF=$(grep -o 'name="_csrf" value="[0-9a-f]*"' "$TMP/badan" \
    | head -n 1 | sed 's/.*value="//; s/"//')
[ "$K" = 200 ] && [ -n "$CSRF" ] \
    && grep -qi '^Set-Cookie: csrf=.*HttpOnly.*SameSite=Lax' "$TMP/header" \
    && grep -qi '^X-Content-Type-Options: nosniff' "$TMP/header" \
    && grep -qi '^Content-Security-Policy:' "$TMP/header" \
    && grep -qi '^X-Frame-Options: DENY' "$TMP/header"
catat "web: GET / cookie CSRF + header keamanan" $?

K=$(kode "$B/kirim" -X POST -d 'pesan=halo')
[ "$K" = 403 ] && grep -q 'Token CSRF tidak ada' "$TMP/badan"
catat "web: POST /kirim tanpa token -> 403 Indonesia" $?

K=$(kode "$B/kirim" -b "$TMP/kue" -X POST \
    -d "_csrf=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef&pesan=halo")
[ "$K" = 403 ]
catat "web: POST /kirim token salah -> 403" $?

K=$(kode "$B/kirim" -b "$TMP/kue" -X POST \
    -d "_csrf=$CSRF&pesan=halo%20dunia")
[ "$K" = 200 ] && grep -q 'pesan diterima: halo dunia' "$TMP/badan"
catat "web: POST /kirim token sah -> 200" $?

K=$(kode "$B/token" -b "$TMP/kue" -X POST -d "nama=ani&_csrf=$CSRF")
TOKEN=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['token'])" "$TMP/badan" 2>/dev/null)
[ "$K" = 200 ] && [ -n "$TOKEN" ]
catat "web: POST /token -> JWT" $?

K=$(kode "$B/api/profil" -H "Authorization: Bearer $TOKEN")
[ "$K" = 200 ] && grep -q '"sub":"ani"' "$TMP/badan"
catat "web: GET /api/profil Bearer JWT -> sub ani" $?

K=$(kode "$B/api/profil")
[ "$K" = 401 ] && grep -q 'token tidak sah' "$TMP/badan"
catat "web: GET /api/profil tanpa Bearer -> 401" $?

K=$(kode "$B/api/profil" -H "Authorization: Bearer ${TOKEN}x")
[ "$K" = 401 ]
catat "web: GET /api/profil JWT dirusak -> 401" $?

K=$(kode "$B/api/sapa" -X POST -H "Authorization: Bearer $TOKEN")
[ "$K" = 200 ] && grep -q '"sapa":"halo ani"' "$TMP/badan"
catat "web: POST /api/sapa Bearer tanpa CSRF (kecuali) -> 200" $?

K=$(kode "$B/tidak-ada")
[ "$K" = 404 ] && grep -qi '^X-Content-Type-Options: nosniff' "$TMP/header"
catat "web: 404 tetap membawa header keamanan" $?
berhenti_server

mulai_server DZECK_HTTPS=1
K=$(kode "$B/")
[ "$K" = 200 ] \
    && grep -qi '^Strict-Transport-Security: max-age=31536000' "$TMP/header" \
    && grep -qi '^Set-Cookie: csrf=.*Secure' "$TMP/header"
catat "web: DZECK_HTTPS=1 -> HSTS + cookie CSRF Secure" $?
berhenti_server

echo "keamanan2-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
