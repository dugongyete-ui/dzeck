#!/bin/sh
# Rantai penuh tanpa cc: sumber .dzeck -> assembly -> .o -> executable.
# Semua alatnya DZECK: dzeckc-dzeck (compiler), asm, link.
# Pemakaian: DZECKC_DZECK=... ASM_DZECK=... LINK_DZECK=... \
#   sh scripts/rantai-dzeck.sh masukan.dzeck keluaran
#
# Cache inkremental (fase 16): hasil build disimpan dengan
# kunci SHA-256 atas isi berkas masukan, isi semua modul
# yang terjangkau transitif (mod nama; use nama::...;
# use stdlib::nama; dicari dengan urutan yang sama seperti
# compiler), path masukan/modul, dan hash ketiga binary
# rantai. Build kedua dengan kunci sama menyalin executable
# dari cache tanpa kompilasi ulang, hasilnya identik
# byte-per-byte; mengubah sumber, modul mana pun, atau
# binary rantai mengubah kunci sehingga build ulang penuh.
# Baris peringatan compiler (mis. atribut usang) ikut
# disimpan di samping executable cache dan diputar ulang
# pada cache hit, supaya diagnostik tidak hilang diam-diam
# hanya karena build kedua tidak mengompilasi ulang.
# Folder cache: $DZECK_CACHE_DIR, atau
# ${XDG_CACHE_HOME:-$HOME/.cache}/dzeck-rantai.
# Matikan dengan DZECK_TANPA_CACHE=1 (mis. tes paritas yang
# wajib membuktikan kompilasi ulang sungguhan). Tanpa
# sha256sum/shasum cache diam-diam tidak dipakai.
set -eu
DZECKC_DZECK="${DZECKC_DZECK:-./dzeckc-dzeck}"
ASM_DZECK="${ASM_DZECK:-./asm-dzeck}"
LINK_DZECK="${LINK_DZECK:-./link-dzeck}"
if [ $# -lt 2 ]; then
    echo "pakai: sh scripts/rantai-dzeck.sh masukan.dzeck keluaran" >&2
    exit 2
fi
MASUKAN="$1"
KELUARAN="$2"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# --- Cache inkremental ----------------------------------------------
if command -v sha256sum >/dev/null 2>&1; then
    hash_stdin() { sha256sum | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
    hash_stdin() { shasum -a 256 | awk '{print $1}'; }
else
    hash_stdin() { return 1; }
fi

CACHE_DIR=""
if [ "${DZECK_TANPA_CACHE:-}" != "1" ] && [ -f "$MASUKAN" ]; then
    if [ -n "${DZECK_CACHE_DIR:-}" ]; then
        CACHE_DIR="$DZECK_CACHE_DIR"
    elif [ -n "${XDG_CACHE_HOME:-}" ]; then
        CACHE_DIR="$XDG_CACHE_HOME/dzeck-rantai"
    elif [ -n "${HOME:-}" ]; then
        CACHE_DIR="$HOME/.cache/dzeck-rantai"
    fi
    if [ -n "$CACHE_DIR" ]; then
        mkdir -p "$CACHE_DIR" 2>/dev/null || CACHE_DIR=""
    fi
fi

DAFTAR_MODUL="$TMP/modul.txt"
: >"$DAFTAR_MODUL"

# Catat satu berkas modul lalu pindai deklarasinya sendiri.
catat_modul() {
    if grep -qxF -- "$1" "$DAFTAR_MODUL" 2>/dev/null; then
        return 0
    fi
    echo "$1" >>"$DAFTAR_MODUL"
    pindai_modul "$1"
}

# Cari modul stdlib dengan urutan yang sama seperti compiler:
# $DZECK_STDLIB, ./stdlib, <dir sumber>/stdlib,
# <dir sumber>/../stdlib, <dir dzeckc>/stdlib,
# <dir dzeckc>/../stdlib.
cari_stdlib() {
    _berkas="$1.dzeck"
    _dir="$2"
    _exe_dir="$(dirname "$DZECKC_DZECK")"
    for _kandidat in \
        "${DZECK_STDLIB:-}/$_berkas" \
        "stdlib/$_berkas" \
        "$_dir/stdlib/$_berkas" \
        "$_dir/../stdlib/$_berkas" \
        "$_exe_dir/stdlib/$_berkas" \
        "$_exe_dir/../stdlib/$_berkas"; do
        if [ -f "$_kandidat" ]; then
            echo "$_kandidat"
            return 0
        fi
    done
    return 1
}

# Pindai deklarasi mod/use satu berkas. Bentuk yang dikenal
# sama dengan yang dipakai repo: mod nama; use nama::...;
# use stdlib::nama; Deklarasi di dalam komentar/string bisa
# ikut tercatat (akibatnya hanya cache miss), bukan sebaliknya.
pindai_modul() {
    _berkas="$1"
    _dir="$(dirname "$_berkas")"
    grep -E '^[[:space:]]*(pub[[:space:]]+)?(mod|use)[[:space:]]+[A-Za-z_][A-Za-z0-9_]*(::[A-Za-z_][A-Za-z0-9_]*)*[[:space:]]*;' \
        "$_berkas" 2>/dev/null \
        | sed -E 's/^[[:space:]]*(pub[[:space:]]+)?(mod|use)[[:space:]]+/\2 /; s/[[:space:]]*;$//' \
        | while read -r _jenis _jalur; do
            case "$_jalur" in
                stdlib::*)
                    _nama="$(printf '%s' "$_jalur" \
                        | sed -E 's/^stdlib::([A-Za-z0-9_]+).*/\1/')"
                    if _ditemukan="$(cari_stdlib "$_nama" "$_dir")"; then
                        catat_modul "$_ditemukan"
                    else
                        echo "stdlib-hilang:$_nama" >>"$DAFTAR_MODUL"
                    fi
                    ;;
                *::*)
                    _nama="${_jalur%%::*}"
                    if [ -f "$_dir/$_nama.dzeck" ]; then
                        catat_modul "$_dir/$_nama.dzeck"
                    fi
                    ;;
                *)
                    if [ "$_jenis" = "mod" ]; then
                        if [ -f "$_dir/$_jalur.dzeck" ]; then
                            catat_modul "$_dir/$_jalur.dzeck"
                        else
                            echo "mod-hilang:$_dir/$_jalur.dzeck" \
                                >>"$DAFTAR_MODUL"
                        fi
                    fi
                    ;;
            esac
        done
    return 0
}

KUNCI=""
if [ -n "$CACHE_DIR" ]; then
    pindai_modul "$MASUKAN"
    KUNCI="$({
        echo "rantai-cache-v2"
        echo "masukan:$MASUKAN"
        hash_stdin <"$MASUKAN"
        for _alat in "$DZECKC_DZECK" "$ASM_DZECK" "$LINK_DZECK"; do
            echo "alat:$_alat"
            if [ -f "$_alat" ]; then
                hash_stdin <"$_alat"
            else
                echo "bukan-berkas"
            fi
        done
        sort -u "$DAFTAR_MODUL" | while read -r _modul; do
            echo "modul:$_modul"
            if [ -f "$_modul" ]; then
                hash_stdin <"$_modul"
            else
                echo "hilang"
            fi
        done
    } | hash_stdin)" || KUNCI=""
    if [ -n "$KUNCI" ] && [ -f "$CACHE_DIR/$KUNCI.program" ]; then
        cp "$CACHE_DIR/$KUNCI.program" "$KELUARAN"
        chmod +x "$KELUARAN"
        if [ -f "$CACHE_DIR/$KUNCI.peringatan" ]; then
            cat "$CACHE_DIR/$KUNCI.peringatan"
        fi
        _pendek="$(printf '%.12s' "$KUNCI")"
        echo "OK: executable '$KELUARAN' dari cache rantai (hash $_pendek, tanpa kompilasi ulang)"
        exit 0
    fi
fi

# --- Build penuh ------------------------------------------------------
# Keluaran compiler ditangkap lalu dicetak apa adanya supaya
# baris peringatannya bisa disimpan untuk cache hit; kode
# keluar compiler diteruskan persis bila kompilasi gagal.
if "$DZECKC_DZECK" "$MASUKAN" "$TMP/program.s" \
        >"$TMP/dzeckc.log" 2>&1; then
    cat "$TMP/dzeckc.log"
else
    _rc=$?
    cat "$TMP/dzeckc.log"
    exit "$_rc"
fi
grep '^peringatan:' "$TMP/dzeckc.log" >"$TMP/peringatan.txt" || true
"$ASM_DZECK" "$TMP/program.s" "$TMP/program.o"
"$LINK_DZECK" "$TMP/program.o" "$KELUARAN"
if [ -n "$CACHE_DIR" ] && [ -n "$KUNCI" ] && [ -f "$KELUARAN" ]; then
    # Simpan atomik (tulis sementara lalu rename); kegagalan
    # menyimpan cache tidak menggagalkan build yang berhasil.
    # Peringatan disimpan lebih dulu: adanya .program berarti
    # .peringatan pasangannya sudah tersimpan.
    if cp "$TMP/peringatan.txt" \
            "$CACHE_DIR/.tmp.$$.peringatan" 2>/dev/null; then
        mv -f "$CACHE_DIR/.tmp.$$.peringatan" \
            "$CACHE_DIR/$KUNCI.peringatan" 2>/dev/null \
            || rm -f "$CACHE_DIR/.tmp.$$.peringatan"
    fi
    if cp "$KELUARAN" "$CACHE_DIR/.tmp.$$.program" 2>/dev/null; then
        chmod +x "$CACHE_DIR/.tmp.$$.program" 2>/dev/null || true
        mv -f "$CACHE_DIR/.tmp.$$.program" \
            "$CACHE_DIR/$KUNCI.program" 2>/dev/null \
            || rm -f "$CACHE_DIR/.tmp.$$.program"
    fi
fi
echo "OK: executable '$KELUARAN' dihasilkan tanpa cc"
