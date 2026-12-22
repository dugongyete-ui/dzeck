#!/bin/sh
# Tes Android DZECK: template umum, target android-so,
# APK (manifest biner + DEX WebView + libdzeck.so ARM64
# + tanda tangan v1), CLI dzeck new/android, dan server
# native yang sama disimulasi melayani HTTP.
#
# Jujur: VM ini tidak punya Java/Android SDK/HP Android.
# Bukti di sini struktur format + simulasi instruksi
# AArch64/syscall host, BUKAN pemasangan di perangkat.
set -u
cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
WEB_PID=""
trap 'rm -rf "$TMP"; [ -n "$WEB_PID" ] && kill "$WEB_PID" 2>/dev/null' EXIT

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

export DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck"
export ASM_DZECK="$AKAR/bootstrap/asm-dzeck"
export LINK_DZECK="$AKAR/bootstrap/link-dzeck"
export DZECK_STDLIB="$AKAR/stdlib"
export DZECK_TEMPLATES="$AKAR/templates"

# --- 1. Template Android umum --------------------------------------
tpl_ok=0
for f in main.dzeck android/main.dzeck assets/index.html \
        AndroidManifest.xml android.toml README.md; do
    [ -f "templates/android/$f" ] || tpl_ok=1
done
grep -q "dzeck new create-app android" templates/android/README.md \
    || tpl_ok=1
grep -q "127.0.0.1:18080" templates/android/assets/index.html \
    || tpl_ok=1
grep -q 'package = "id.dzeck.app"' templates/android/android.toml \
    || tpl_ok=1
grep -q 'android:name="id.dzeck.app.MainActivity"' \
    templates/android/AndroidManifest.xml || tpl_ok=1
catat "template android umum: preview/native/assets/manifest/konfigurasi" $tpl_ok

# --- 2. Target android-so ------------------------------------------
if sh scripts/rantai-dzeck.sh tools/target.dzeck "$TMP/target" \
        >"$TMP/target-build.log" 2>&1 \
    && "$TMP/target" android-so templates/android/android/main.dzeck \
        "$TMP/libdzeck.so" >"$TMP/android-so.log" 2>&1; then
    catat "target android-so: template native menjadi libdzeck.so" 0
else
    catat "target android-so: template native menjadi libdzeck.so" 1
    cat "$TMP/target-build.log" "$TMP/android-so.log" 2>/dev/null
fi

so_ok=0
file "$TMP/libdzeck.so" | grep -q "ELF 64-bit.*shared object, ARM aarch64" \
    || so_ok=1
readelf -W -h "$TMP/libdzeck.so" >"$TMP/so-header.log" 2>&1 || so_ok=1
grep -q "Type:.*DYN" "$TMP/so-header.log" || so_ok=1
grep -q "Machine:.*AArch64" "$TMP/so-header.log" || so_ok=1
readelf -W -l "$TMP/libdzeck.so" >"$TMP/so-program.log" 2>&1 || so_ok=1
grep -q "DYNAMIC" "$TMP/so-program.log" || so_ok=1
grep -q "INTERP" "$TMP/so-program.log" && so_ok=1
readelf -W -d "$TMP/libdzeck.so" >"$TMP/so-dynamic.log" 2>&1 || so_ok=1
grep -q "SONAME.*libdzeck.so" "$TMP/so-dynamic.log" || so_ok=1
readelf -W --dyn-syms "$TMP/libdzeck.so" >"$TMP/so-symbols.log" 2>&1 \
    || so_ok=1
for simbol in JNI_OnLoad ANativeActivity_onCreate dzeck_main \
        Java_id_dzeck_app_MainActivity_mulai; do
    grep -q "$simbol" "$TMP/so-symbols.log" || so_ok=1
done
catat "libdzeck.so ELF AArch64 ET_DYN PIC: PT_DYNAMIC/SONAME/4 ekspor JNI, tanpa INTERP" $so_ok

# --- 3. Server native sama disimulasi HTTP --------------------------
PORT="${ANDROID_PORT:-18180}"
if "$TMP/target" arm64-exe templates/android/android/main.dzeck \
        "$TMP/dzeck-android" >"$TMP/arm64-exe.log" 2>&1; then
    python3 scripts/bukti-target-native.py arm \
        "$TMP/dzeck-android" "$PORT" \
        >"$TMP/web.log" 2>"$TMP/web.err" &
    WEB_PID=$!
    web_ok=1
    i=0
    while [ $i -lt 50 ]; do
        if curl -s -o "$TMP/index.html" \
                "http://127.0.0.1:$PORT/" 2>/dev/null; then
            web_ok=0
            break
        fi
        i=$((i + 1))
        sleep 0.2
    done
    if [ $web_ok -eq 0 ]; then
        grep -q "Aplikasi DZECK saya" "$TMP/index.html" || web_ok=1
        curl -s "http://127.0.0.1:$PORT/api/halo" \
            >"$TMP/api.json" || web_ok=1
        grep -q '"target":"android-arm64"' "$TMP/api.json" \
            || web_ok=1
        kode=$(curl -s -o "$TMP/tentang.html" -w '%{http_code}' \
            "http://127.0.0.1:$PORT/tentang")
        [ "$kode" = "200" ] || web_ok=1
        grep -q "Tentang DZECK" "$TMP/tentang.html" || web_ok=1
        kode=$(curl -s -o /dev/null -w '%{http_code}' \
            "http://127.0.0.1:$PORT/tidak-ada")
        [ "$kode" = "404" ] || web_ok=1
    fi
    kill "$WEB_PID" 2>/dev/null
    wait "$WEB_PID" 2>/dev/null
    WEB_PID=""
    catat "server native Android simulasi HTTP /, /tentang, /api/halo, 404" $web_ok
    [ $web_ok -ne 0 ] && cat "$TMP/web.log" "$TMP/web.err" 2>/dev/null
else
    catat "server native Android simulasi HTTP" 1
    cat "$TMP/arm64-exe.log" 2>/dev/null
fi

# --- 4. APK lewat build-apk.sh --------------------------------------
if sh packaging/android/build-apk.sh templates/android \
        "$TMP/dzeck-android.apk" >"$TMP/apk-build.log" 2>&1 \
    && [ -s "$TMP/dzeck-android.apk" ]; then
    catat "build-apk.sh menghasilkan APK dari template" 0
else
    catat "build-apk.sh menghasilkan APK dari template" 1
    cat "$TMP/apk-build.log" 2>/dev/null
fi

if python3 - "$TMP/dzeck-android.apk" >"$TMP/apk-verify.log" 2>&1 <<'PYEOF'
import base64, hashlib, struct, sys, zipfile, zlib

path = sys.argv[1]
with zipfile.ZipFile(path) as z:
    names = z.namelist()
    wajib = {
        "AndroidManifest.xml",
        "classes.dex",
        "assets/index.html",
        "lib/arm64-v8a/libdzeck.so",
        "META-INF/MANIFEST.MF",
        "META-INF/CERT.SF",
        "META-INF/CERT.RSA",
    }
    assert wajib.issubset(names), f"entri hilang: {wajib - set(names)}"
    data = {n: z.read(n) for n in names}
    info = {n: z.getinfo(n) for n in names}

# Native library stored + offset data sejajar 16 KiB.
lib = info["lib/arm64-v8a/libdzeck.so"]
assert lib.compress_type == zipfile.ZIP_STORED
with open(path, "rb") as f:
    raw = f.read()
assert raw[lib.header_offset:lib.header_offset + 4] == b"PK\x03\x04"
name_len, extra_len = struct.unpack_from(
    "<HH", raw, lib.header_offset + 26)
data_off = lib.header_offset + 30 + name_len + extra_len
assert data_off % 16384 == 0, f"offset lib {data_off} tidak sejajar 16K"
assert data["lib/arm64-v8a/libdzeck.so"][:4] == b"\x7fELF"
assert struct.unpack_from("<H", data["lib/arm64-v8a/libdzeck.so"], 16)[0] == 3
assert struct.unpack_from("<H", data["lib/arm64-v8a/libdzeck.so"], 18)[0] == 183

# Manifest biner AXML + string penting.
manifest = data["AndroidManifest.xml"]
assert struct.unpack_from("<H", manifest, 0)[0] == 0x0003
assert struct.unpack_from("<I", manifest, 4)[0] == len(manifest)
for teks in (b"id.dzeck.app", b"id.dzeck.app.MainActivity",
             b"android.intent.action.MAIN",
             b"android.intent.category.LAUNCHER",
             b"android.permission.INTERNET"):
    assert teks in manifest, teks

# DEX header, checksum Adler32, tanda SHA-1, string loader.
dex = data["classes.dex"]
assert dex[:4] == b"dex\n" and dex[7] == 0
assert struct.unpack_from("<I", dex, 32)[0] == len(dex)
assert struct.unpack_from("<I", dex, 36)[0] == 112
assert struct.unpack_from("<I", dex, 40)[0] == 0x12345678
assert struct.unpack_from("<I", dex, 8)[0] == zlib.adler32(dex[12:]) & 0xffffffff
assert dex[12:32] == hashlib.sha1(dex[32:]).digest()
for teks in (b"Lid/dzeck/app/MainActivity;",
             b"Landroid/webkit/WebView;", b"loadLibrary",
             b"loadUrl", b"mulai", b"dzeck"):
    assert teks in dex, teks
assert b"127.0.0.1:18080" in data["assets/index.html"]

# Tanda tangan JAR v1: digest tiap berkas di MANIFEST.MF cocok.
mf = data["META-INF/MANIFEST.MF"].decode()
bagian = {}
for blok in mf.replace("\r\n", "\n").split("\n\n"):
    if "Name: " in blok and "SHA-256-Digest: " in blok:
        nama = blok.split("Name: ", 1)[1].split("\n", 1)[0].strip()
        digest = blok.split("SHA-256-Digest: ", 1)[1].split("\n", 1)[0].strip()
        bagian[nama] = digest
for nama, isi in data.items():
    if nama.startswith("META-INF/"):
        continue
    assert nama in bagian, f"digest hilang {nama}"
    harap = base64.b64encode(hashlib.sha256(isi).digest()).decode()
    assert bagian[nama] == harap, f"digest salah {nama}"
sf = data["META-INF/CERT.SF"].decode()
assert "SHA-256-Digest-Manifest:" in sf
assert len(data["META-INF/CERT.RSA"]) > 100
print("APK struktur/DEX/AXML/native/alignment/digest OK")
PYEOF
then
    catat "APK struktur: AXML/DEX/assets/lib ARM64 sejajar 16K/tanda v1 digest" 0
else
    catat "APK struktur: AXML/DEX/assets/lib ARM64 sejajar 16K/tanda v1 digest" 1
    cat "$TMP/apk-verify.log" 2>/dev/null
fi

# CERT.RSA harus PKCS#7 yang bisa dibaca OpenSSL.
if openssl pkcs7 -inform DER -in "$TMP/dzeck-android.apk" \
        -print_certs -out /dev/null >"$TMP/pkcs7.log" 2>&1; then
    catat "CERT.RSA PKCS#7 terbaca OpenSSL" 1
else
    mkdir -p "$TMP/apk-ekstrak"
    python3 - "$TMP/dzeck-android.apk" "$TMP/apk-ekstrak" <<'PYEOF'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    z.extract("META-INF/CERT.RSA", sys.argv[2])
    z.extract("META-INF/CERT.SF", sys.argv[2])
PYEOF
    if openssl pkcs7 -inform DER \
            -in "$TMP/apk-ekstrak/META-INF/CERT.RSA" \
            -print_certs -out /dev/null >"$TMP/pkcs7.log" 2>&1; then
        catat "CERT.RSA PKCS#7 terbaca OpenSSL" 0
    else
        catat "CERT.RSA PKCS#7 terbaca OpenSSL" 1
        cat "$TMP/pkcs7.log" 2>/dev/null
    fi
fi

# --- 5. CLI dzeck new/android ---------------------------------------
if sh scripts/rantai-dzeck.sh tools/buat.dzeck "$TMP/dzeck" \
        >"$TMP/cli-build.log" 2>&1 \
    && "$TMP/dzeck" template | grep -q "android" \
    && "$TMP/dzeck" --help | grep -q "dzeck android"; then
    catat "CLI dzeck mengenal template + perintah android" 0
else
    catat "CLI dzeck mengenal template + perintah android" 1
    cat "$TMP/cli-build.log" 2>/dev/null
fi

mkdir -p "$TMP/kerja"
if (cd "$TMP/kerja" && "$TMP/dzeck" new create-app android \
        >new.log 2>&1) \
    && [ -f "$TMP/kerja/create-app/android/main.dzeck" ] \
    && [ -f "$TMP/kerja/create-app/assets/index.html" ] \
    && grep -q 'template = "android"' \
        "$TMP/kerja/create-app/dzeck.toml" \
    && (cd "$TMP/kerja/create-app" && "$TMP/dzeck" android \
        >android.log 2>&1) \
    && [ -s "$TMP/kerja/create-app/create-app.apk" ]; then
    catat "dzeck new create-app android + dzeck android menghasilkan APK" 0
else
    catat "dzeck new create-app android + dzeck android menghasilkan APK" 1
    cat "$TMP/kerja/new.log" \
        "$TMP/kerja/create-app/android.log" 2>/dev/null
fi

# --- 6. Dokumentasi ---------------------------------------------------
dok_ok=0
grep -q "dzeck new create-app android" docs/ANDROID.md || dok_ok=1
grep -q "dzeck android" docs/ANDROID.md || dok_ok=1
grep -q "adb install" docs/ANDROID.md || dok_ok=1
grep -q "targetSdk 28" docs/ANDROID.md || dok_ok=1
grep -q "belum" docs/ANDROID.md || dok_ok=1
grep -q "HP Android asli" docs/ANDROID.md || dok_ok=1
catat "docs/ANDROID.md: mulai/build/sign/install + batas perangkat" $dok_ok

echo "RINGKASAN ANDROID: $LULUS/$TOTAL lulus (APK/DEX/AXML/native ARM64 struktur + simulasi HTTP; BELUM dipasang di HP Android asli)"
[ "$LULUS" -eq "$TOTAL" ]
