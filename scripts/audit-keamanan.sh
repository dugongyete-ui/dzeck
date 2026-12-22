#!/bin/sh
# Audit keamanan statis DZECK (offline, tanpa jaringan):
# rahasia bocor, berkas kunci, izin berbahaya, pola shell
# berisiko, rantai hash apt/bootstrap, konsistensi klaim
# tanda tangan, dan cakupan indeks pencarian dokumentasi.
#
# Pakai: sh scripts/audit-keamanan.sh [--ketat]
#   DZECK_ROOT=/path  audit pohon lain (untuk tes)
# Keluar 1 bila ada GAGAL; PERINGATAN hanya menggagalkan
# dengan --ketat (gerbang rilis). Temuan yang diketahui dan
# diterima dicatat di docs/KEAMANAN.md, bukan disembunyikan
# di sini: audit ini melaporkan, manusia memutuskan.
set -u
ROOT="${DZECK_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1
KETAT=0
[ "${1:-}" = "--ketat" ] && KETAT=1

LULUS=0; PERINGATAN=0; GAGAL=0
ok()   { LULUS=$((LULUS + 1)); echo "LULUS: $1"; }
warn() { PERINGATAN=$((PERINGATAN + 1)); echo "PERINGATAN: $1"; }
fail() { GAGAL=$((GAGAL + 1)); echo "GAGAL: $1"; }

# --- 1. Rahasia bocor ------------------------------------------------
# Pola token penyedia umum. Berkas audit ini sendiri dan
# tesnya dikecualikan (memuat polanya); dist/ dan bibit
# binary bootstrap/ dilewati (bukan teks sumber).
P1='gh''p_[A-Za-z0-9]{20,}'
P2='github''_pat_[A-Za-z0-9_]{20,}'
P3='AK''IA[0-9A-Z]{16}'
P4='BEGIN [A-Z ]*PRIVATE'' KEY'
P5='xox''[baprs]-[A-Za-z0-9-]{10,}'
TEMUAN="$(grep -rnE "$P1|$P2|$P3|$P4|$P5" \
    --exclude-dir=dist --exclude-dir=.git \
    --exclude=audit-keamanan.sh \
    --exclude=audit-keamanan-test.sh \
    . 2>/dev/null | grep -v '^\./bootstrap/' || true)"
if [ -z "$TEMUAN" ]; then
    ok "tidak ada pola rahasia penyedia (GitHub/AWS/Slack/kunci privat) di sumber"
else
    fail "pola rahasia ditemukan:"; echo "$TEMUAN" | head -n 20
fi

KUNCI="$(find . -path ./dist -prune -o -path ./.git -prune -o \
    \( -name '*.key' -o -name '*.p12' -o -name 'id_rsa*' \
       -o -name '.env' -o -name '.env.*' \) -print 2>/dev/null)"
if [ -z "$KUNCI" ]; then
    ok "tidak ada berkas kunci/.env di pohon repo"
else
    fail "berkas kunci/.env di repo (pindahkan keluar, rotasi bila pernah ter-commit):"
    echo "$KUNCI"
fi

# .gitignore harus menahan kecelakaan berikutnya.
for pola in '.env' '*.key' '*.pem'; do
    if grep -qxF "$pola" .gitignore 2>/dev/null; then
        ok ".gitignore menahan $pola"
    else
        fail ".gitignore belum menahan $pola"
    fi
done

# --- 2. Izin berbahaya -----------------------------------------------
WW="$(find . -path ./dist -prune -o -path ./.git -prune -o \
    -type f -perm -002 -print 2>/dev/null | head -n 5)"
[ -z "$WW" ] && ok "tidak ada berkas world-writable" \
    || { fail "berkas world-writable:"; echo "$WW"; }
SUID="$(find . -path ./dist -prune -o -path ./.git -prune -o \
    -type f \( -perm -4000 -o -perm -2000 \) -print 2>/dev/null | head -n 5)"
[ -z "$SUID" ] && ok "tidak ada berkas setuid/setgid" \
    || { fail "berkas setuid/setgid:"; echo "$SUID"; }

# --- 3. Shell: sintaks + pola berisiko -------------------------------
RUSAK=""
for f in install.sh scripts/*.sh packaging/termux/*.sh \
         packaging/debian/*.sh; do
    [ -f "$f" ] || continue
    sh -n "$f" 2>/dev/null || RUSAK="$RUSAK $f"
done
[ -z "$RUSAK" ] && ok "semua skrip shell lulus sh -n" \
    || fail "skrip shell rusak sintaks:$RUSAK"

# curl|sh / wget|sh di baris kode (bukan komentar/dokumentasi):
# installer memang didokumentasikan begitu, tetapi tidak ada
# skrip yang boleh menjalankannya sendiri.
PIPA="$(grep -rnE '(curl|wget)[^|]*\|[[:space:]]*(sudo[[:space:]]+)?(sh|bash)([[:space:]]|$)' \
    install.sh scripts packaging 2>/dev/null \
    | grep -vE ':[[:space:]]*#' | grep -v 'audit-keamanan' || true)"
[ -z "$PIPA" ] && ok "tidak ada curl|sh yang dieksekusi skrip sendiri" \
    || { fail "curl|sh dieksekusi skrip:"; echo "$PIPA"; }

CHMOD="$(grep -rnE 'chmod[[:space:]]+(-R[[:space:]]+)?(777|666|a\+w|o\+w)' \
    install.sh scripts packaging 2>/dev/null \
    | grep -v 'audit-keamanan' || true)"
[ -z "$CHMOD" ] && ok "tidak ada chmod 777/666 di skrip" \
    || { fail "chmod longgar di skrip:"; echo "$CHMOD"; }

# http:// polos di jalur distribusi (tes/mock lokal dikecualikan).
HTTP="$(grep -rn 'http://' install.sh packaging deploy 2>/dev/null \
    | grep -vE 'localhost|127\.0\.0\.1|contoh|example|w3\.org' || true)"
[ -z "$HTTP" ] && ok "tidak ada http:// non-lokal di installer/packaging/deploy" \
    || { warn "http:// non-lokal di jalur distribusi:"; echo "$HTTP"; }

# --- 4. Rantai hash + klaim tanda tangan apt --------------------------
if [ -f packaging/termux/apt-verifikasi.sh ] \
    && [ -d docs/apt/termux ]; then
    if DZECK_APT_REPO="$ROOT/docs/apt/termux" \
        sh packaging/termux/apt-verifikasi.sh >/dev/null 2>&1; then
        ok "rantai hash repo apt (Release->Packages->.deb) cocok"
    else
        fail "rantai hash repo apt rusak; jalankan apt-verifikasi.sh"
    fi
    if [ -f docs/apt/termux/dists/stable/InRelease ]; then
        if grep -q 'trusted=yes' docs/TERMUX.md 2>/dev/null; then
            warn "InRelease ada tetapi docs/TERMUX.md masih [trusted=yes]; perbarui sesudah verifikasi URL publik"
        else
            ok "repo apt bertanda tangan dan dokumentasi tidak lagi trusted=yes"
        fi
    else
        if grep -q 'signed-by' docs/TERMUX.md 2>/dev/null; then
            fail "docs/TERMUX.md mengklaim signed-by tetapi InRelease tidak ada"
        else
            warn "repo apt belum bertanda tangan GPG ([trusted=yes]); persiapan: apt-tandatangani.sh + docs/KEAMANAN.md"
        fi
    fi
fi

if [ -f bootstrap/SHA256SUMS ]; then
    if (cd bootstrap && sha256sum -c SHA256SUMS >/dev/null 2>&1); then
        ok "bibit bootstrap cocok dengan bootstrap/SHA256SUMS"
    else
        fail "bibit bootstrap TIDAK cocok dengan SHA256SUMS"
    fi
fi

# Pin hash tarball installer harus disebut di CHANGELOG/dist
# agar tidak basi diam-diam (peringatan saja: dist gitignored).
PIN="$(sed -n 's/^PIN_SHA256_[0-9_]*="\([0-9a-f]*\)".*/\1/p' \
    install.sh 2>/dev/null | head -n 1)"
if [ -n "$PIN" ]; then
    if [ -f dist/SHA256SUMS ] && grep -q "$PIN" dist/SHA256SUMS; then
        ok "pin SHA256 installer cocok dengan dist/SHA256SUMS"
    else
        warn "pin SHA256 installer ($PIN) tidak ditemukan di dist/SHA256SUMS lokal; pastikan aset Release sama persis sebelum mengumumkan curl|sh"
    fi
fi

# --- 5. Indeks pencarian dokumentasi ---------------------------------
if [ -f docs/indeks-cari.json ] && command -v python3 >/dev/null 2>&1; then
    if python3 - <<'PY'
import json, os, sys
d = json.load(open('docs/indeks-cari.json'))
url = {x['url'] for x in d}
md = {f for f in os.listdir('docs') if f.endswith('.md')}
hilang = sorted(md - url)
lebih = sorted(u for u in url if u.endswith('.md') and u not in md)
assert all(x.get('judul') and x.get('isi') for x in d), 'entri kosong'
if hilang or lebih:
    print('hilang:', hilang, 'lebih:', lebih)
    sys.exit(1)
print(len(d))
PY
    then
        ok "docs/indeks-cari.json mencakup semua docs/*.md"
    else
        fail "docs/indeks-cari.json tidak mencakup semua docs/*.md; bangkitkan ulang (docs/SITUS.md)"
    fi
fi

echo "audit-keamanan: $LULUS lulus, $PERINGATAN peringatan, $GAGAL gagal"
if [ "$GAGAL" -ne 0 ]; then exit 1; fi
if [ "$KETAT" -eq 1 ] && [ "$PERINGATAN" -ne 0 ]; then exit 1; fi
exit 0
