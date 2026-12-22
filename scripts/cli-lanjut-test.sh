#!/bin/sh
# Tes CLI lanjutan DZECK (fase 51/52/54), sepenuhnya offline:
# - dzeckup: pasang versi dari direktori lokal, perbarui dari
#   tarball lokal + SHA-256, rollback (termasuk toggle),
#   pakai/daftar/aktif/hapus, shim mengikuti versi aktif, dan
#   penolakan: tanpa sumber, sumber http, tarball tanpa/
#   salah hash, tarball berisi "..", hash bibit rusak, versi
#   tidak sah, versi sama tanpa --timpa, hapus versi aktif.
# - lengkap: pasang completion bash/zsh/fish + man page ke
#   akar sementara; completion bash diuji fungsional (sumber
#   + COMPREPLY, termasuk versi terpasang dinamis), zsh diuji
#   sintaks + registrasi compinit bila zsh ada, fish/man
#   diuji fungsional bila alatnya ada, selain itu struktural.
# - dzeck-repl: sesi pipa terekam (ekspresi, let bertahan,
#   multiline fn, galat + sesi selamat, panic dibatalkan,
#   :bantuan/:riwayat/:simpan/:reset/:keluar), berkas
#   riwayat termuat sesi berikut, program tersimpan
#   terkompilasi + jalan, mode -e, dan editor TTY sungguhan
#   lewat pty (panah atas riwayat, Tab, Ctrl-C).
#
# Tools dibangun compiler generasi-1 dari bibit bootstrap
# (rantai DZECK tanpa cc); pemasangan dzeckup memakai bibit
# di dalam sumber lokal seperti instalasi pengguna.
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
unset DZECKUP_HOME DZECKUP_SUMBER DZECK_REPL_RIWAYAT \
    DZECK_REPL_TIMEOUT DZECK_STDLIB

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
mengandung() {
    grep -qF "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

# --- 1. Compiler generasi-1 + tiga tools ---------------------------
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
for pasangan in "dzeckup dzeckup" "repl dzeck-repl" \
        "lengkap lengkap"; do
    set -- $pasangan
    if rantai "tools/$1.dzeck" "$TMP/run/$2" \
            >"$TMP/bangun-$2.log" 2>&1; then
        catat "tools/$1.dzeck terbangun rantai DZECK -> $2" 0
    else
        catat "tools/$1.dzeck terbangun rantai DZECK -> $2" 1
        tail -n 5 "$TMP/bangun-$2.log"
    fi
done
DZECKUP="$TMP/run/dzeckup"
REPL="$TMP/run/dzeck-repl"
LENGKAP="$TMP/run/lengkap"

# --- 2. dzeckup: bantuan/versi/gal at pemakaian ---------------------
"$DZECKUP" bantuan >"$TMP/up-bantuan.out" 2>/dev/null
RC=$?
if [ "$RC" -eq 0 ] && mengandung "$TMP/up-bantuan.out" \
        "pasang <versi> --dari <dir|tarball.tar.gz>" \
    && mengandung "$TMP/up-bantuan.out" "rollback"; then
    catat "dzeckup bantuan: exit 0, subperintah Indonesia" 0
else
    catat "dzeckup bantuan (exit $RC)" 1
fi
"$DZECKUP" versi >"$TMP/up-versi.out" 2>/dev/null
ada "$TMP/up-versi.out" \
    "dzeckup 1.0.0 (manajer versi DZECK, offline)"
catat "dzeckup versi persis" $?
"$DZECKUP" terbang >"$TMP/up-asing.out" 2>"$TMP/up-asing.err"
RC=$?
if [ "$RC" -eq 2 ] && ada "$TMP/up-asing.err" \
        "kesalahan: subperintah tidak dikenal: terbang"; then
    catat "dzeckup subperintah asing: exit 2 pesan Indonesia" 0
else
    catat "dzeckup subperintah asing (exit $RC)" 1
fi

# --- 3. dzeckup pasang versi lokal dari direktori -------------------
UP="$TMP/dzeckup-home"
if DZECKUP_HOME="$UP" "$DZECKUP" pasang 1.0.0-uji \
        --dari "$AKAR" >"$TMP/pasang1.log" 2>&1 \
    && mengandung "$TMP/pasang1.log" \
        "OK: SHA-256 bibit bootstrap/dzeckc-dzeck cocok" \
    && mengandung "$TMP/pasang1.log" \
        "OK: tools/dzeckup.dzeck dibangun -> bin/dzeckup" \
    && mengandung "$TMP/pasang1.log" \
        "OK: tools/repl.dzeck dibangun -> bin/dzeck-repl" \
    && mengandung "$TMP/pasang1.log" \
        "OK: tools/lengkap.dzeck dibangun -> bin/lengkap" \
    && mengandung "$TMP/pasang1.log" "OK: uji asap hello jalan" \
    && mengandung "$TMP/pasang1.log" \
        "OK: versi aktif sekarang 1.0.0-uji" \
    && [ "$(readlink "$UP/aktif")" = "versi/1.0.0-uji" ]; then
    catat "dzeckup pasang 1.0.0-uji dari direktori lokal (hash bibit, tools, uji asap, aktif)" 0
else
    catat "dzeckup pasang direktori lokal" 1
    tail -n 10 "$TMP/pasang1.log"
fi

if [ "$("$UP/bin/dzeck" --version)" = "dzeck 1.0.0-uji" ] \
    && [ "$(DZECKUP_HOME="$UP" "$DZECKUP" aktif)" \
        = "1.0.0-uji" ] \
    && DZECKUP_HOME="$UP" "$DZECKUP" daftar \
        >"$TMP/daftar1.out" 2>/dev/null \
    && ada "$TMP/daftar1.out" "* 1.0.0-uji (aktif)"; then
    catat "shim dzeck --version + aktif + daftar menandai versi aktif" 0
else
    catat "shim/aktif/daftar sesudah pasang" 1
fi

# Shim dzeckup tanpa DZECKUP_HOME mendeteksi rumahnya sendiri.
if [ "$(cd "$TMP" && "$UP/bin/dzeckup" aktif)" = "1.0.0-uji" ]; then
    catat "shim dzeckup tanpa env mendeteksi rumah dari lokasi executable" 0
else
    catat "shim dzeckup deteksi rumah" 1
fi

# Hello terkompilasi lewat shim versi aktif.
if "$UP/bin/dzeck" "$UP/aktif/examples/hello.dzeck" \
        -o "$TMP/hello-uji" >"$TMP/hello.log" 2>&1 \
    && [ "$("$TMP/hello-uji")" = "Hello from DZECKAdult" ]; then
    catat "dzeck versi aktif mengompilasi + menjalankan hello" 0
else
    catat "hello lewat shim dzeck" 1
    tail -n 5 "$TMP/hello.log"
fi

# REPL terpasang menemukan rantai/stdlib lewat shim.
if (cd "$TMP" && printf '6 * 7\n:keluar\n' \
        | "$UP/bin/dzeck-repl" --tanpa-riwayat) \
        >"$TMP/repl-terpasang.out" 2>&1 \
    && ada "$TMP/repl-terpasang.out" "dzeck> => 42"; then
    catat "dzeck-repl terpasang (shim) menilai 6 * 7 = 42" 0
else
    catat "dzeck-repl terpasang lewat shim" 1
    cat "$TMP/repl-terpasang.out"
fi

# --- 4. dzeckup perbarui dari tarball + rollback --------------------
mkdir -p "$TMP/paket/dzeck-uji"
(cd "$AKAR" && tar cf - bootstrap stdlib tools examples \
    scripts/rantai-dzeck.sh) \
    | (cd "$TMP/paket/dzeck-uji" && tar xf -)
tar czf "$TMP/dzeck-2.0.0-uji.tar.gz" -C "$TMP/paket" dzeck-uji
HASH_BENAR=$(sha256sum "$TMP/dzeck-2.0.0-uji.tar.gz" \
    | awk '{print $1}')
if DZECKUP_HOME="$UP" "$DZECKUP" perbarui 2.0.0-uji \
        --dari "$TMP/dzeck-2.0.0-uji.tar.gz" \
        --sha256 "$HASH_BENAR" >"$TMP/perbarui.log" 2>&1 \
    && mengandung "$TMP/perbarui.log" "OK: SHA-256 tarball cocok" \
    && mengandung "$TMP/perbarui.log" \
        "Versi sebelumnya 1.0.0-uji dicatat" \
    && [ "$("$UP/bin/dzeck" --version)" = "dzeck 2.0.0-uji" ] \
    && [ "$(readlink "$UP/aktif")" = "versi/2.0.0-uji" ]; then
    catat "dzeckup perbarui 2.0.0-uji dari tarball lokal + sha256 (aktif berpindah)" 0
else
    catat "dzeckup perbarui tarball" 1
    tail -n 10 "$TMP/perbarui.log"
fi

if DZECKUP_HOME="$UP" "$DZECKUP" rollback \
        >"$TMP/rollback.log" 2>&1 \
    && ada "$TMP/rollback.log" \
        "OK: rollback ke DZECK 1.0.0-uji (sebelumnya 2.0.0-uji)" \
    && [ "$("$UP/bin/dzeck" --version)" = "dzeck 1.0.0-uji" ]; then
    catat "dzeckup rollback kembali ke 1.0.0-uji (shim ikut)" 0
else
    catat "dzeckup rollback" 1
    cat "$TMP/rollback.log"
fi

if DZECKUP_HOME="$UP" "$DZECKUP" rollback >/dev/null 2>&1 \
    && [ "$("$UP/bin/dzeck" --version)" = "dzeck 2.0.0-uji" ] \
    && DZECKUP_HOME="$UP" "$DZECKUP" pakai 1.0.0-uji \
        >"$TMP/pakai.log" 2>&1 \
    && ada "$TMP/pakai.log" "OK: versi aktif sekarang 1.0.0-uji" \
    && DZECKUP_HOME="$UP" "$DZECKUP" daftar \
        >"$TMP/daftar2.out" 2>/dev/null \
    && ada "$TMP/daftar2.out" "* 1.0.0-uji (aktif)" \
    && ada "$TMP/daftar2.out" "  2.0.0-uji"; then
    catat "rollback toggle ke 2.0.0-uji, pakai 1.0.0-uji, daftar dua versi" 0
else
    catat "rollback toggle/pakai/daftar" 1
fi

if DZECKUP_HOME="$UP" "$DZECKUP" hapus 2.0.0-uji \
        >"$TMP/hapus.log" 2>&1 \
    && ada "$TMP/hapus.log" "OK: DZECK 2.0.0-uji dihapus" \
    && [ ! -e "$UP/versi/2.0.0-uji" ]; then
    catat "dzeckup hapus versi tidak aktif" 0
else
    catat "dzeckup hapus" 1
fi
DZECKUP_HOME="$UP" "$DZECKUP" rollback \
    >"$TMP/rollback-kosong.out" 2>"$TMP/rollback-kosong.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/rollback-kosong.err" \
        "tidak ada versi sebelumnya untuk rollback"; then
    catat "rollback tanpa riwayat: exit 1 pesan jelas" 0
else
    catat "rollback tanpa riwayat (exit $RC)" 1
fi

# --- 5. dzeckup: penolakan -------------------------------------------
UP2="$TMP/dzeckup-home2"
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 9.9.9 \
    >"$TMP/tolak1.out" 2>"$TMP/tolak1.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/tolak1.err" \
        "sumber lokal wajib" && [ ! -e "$UP2/versi/9.9.9" ]; then
    catat "pasang tanpa --dari ditolak (offline, exit 2)" 0
else
    catat "pasang tanpa sumber (exit $RC)" 1
fi
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 9.9.9 \
    --dari "https://contoh.invalid/dzeck.tar.gz" \
    >"$TMP/tolak2.out" 2>"$TMP/tolak2.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/tolak2.err" \
        "tidak mengunduh dari jaringan"; then
    catat "pasang --dari https ditolak (offline eksplisit)" 0
else
    catat "pasang sumber https (exit $RC)" 1
fi
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 2.0.0-uji \
    --dari "$TMP/dzeck-2.0.0-uji.tar.gz" \
    >"$TMP/tolak3.out" 2>"$TMP/tolak3.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/tolak3.err" \
        "tarball wajib disertai --sha256" \
    && [ ! -e "$UP2/versi/2.0.0-uji" ]; then
    catat "tarball tanpa --sha256 ditolak fail-closed" 0
else
    catat "tarball tanpa hash (exit $RC)" 1
fi
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 2.0.0-uji \
    --dari "$TMP/dzeck-2.0.0-uji.tar.gz" \
    --sha256 "0000000000000000000000000000000000000000000000000000000000000000" \
    >"$TMP/tolak4.out" 2>"$TMP/tolak4.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak4.err" \
        "SHA-256 tarball tidak cocok" \
    && [ ! -e "$UP2/versi/2.0.0-uji" ]; then
    catat "tarball hash salah ditolak, tidak terpasang" 0
else
    catat "tarball hash salah (exit $RC)" 1
fi
python3 - "$TMP/jahat.tar.gz" <<'PYEOF'
import io, sys, tarfile
with tarfile.open(sys.argv[1], 'w:gz') as t:
    data = b'jahat\n'
    info = tarfile.TarInfo('../jahat.txt')
    info.size = len(data)
    t.addfile(info, io.BytesIO(data))
PYEOF
HASH_JAHAT=$(sha256sum "$TMP/jahat.tar.gz" | awk '{print $1}')
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 6.6.6 \
    --dari "$TMP/jahat.tar.gz" --sha256 "$HASH_JAHAT" \
    >"$TMP/tolak5.out" 2>"$TMP/tolak5.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak5.err" \
        "path absolut atau '..'" && [ ! -e "$TMP/jahat.txt" ] \
    && [ ! -e "$UP2/versi/6.6.6" ]; then
    catat "tarball berisi ../ ditolak, tidak diekstrak" 0
else
    catat "tarball path jahat (exit $RC)" 1
    cat "$TMP/tolak5.err"
fi
mkdir -p "$TMP/rusak/bootstrap" "$TMP/rusak/stdlib" \
    "$TMP/rusak/tools"
cp bootstrap/dzeckc-dzeck bootstrap/asm-dzeck \
    bootstrap/link-dzeck "$TMP/rusak/bootstrap/"
printf '%s  dzeckc-dzeck\n%s  asm-dzeck\n%s  link-dzeck\n' \
    "0000000000000000000000000000000000000000000000000000000000000000" \
    "0000000000000000000000000000000000000000000000000000000000000000" \
    "0000000000000000000000000000000000000000000000000000000000000000" \
    >"$TMP/rusak/bootstrap/SHA256SUMS"
DZECKUP_HOME="$UP2" "$DZECKUP" pasang 6.6.7 \
    --dari "$TMP/rusak" >"$TMP/tolak6.out" 2>"$TMP/tolak6.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak6.err" \
        "SHA-256 bibit bootstrap/dzeckc-dzeck tidak cocok" \
    && [ ! -e "$UP2/versi/6.6.7" ]; then
    catat "hash bibit bootstrap rusak ditolak" 0
else
    catat "hash bibit rusak (exit $RC)" 1
    cat "$TMP/tolak6.err"
fi
DZECKUP_HOME="$UP" "$DZECKUP" pasang "../jahat" \
    --dari "$AKAR" >"$TMP/tolak7.out" 2>"$TMP/tolak7.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/tolak7.err" \
        "nama versi tidak sah"; then
    catat "nama versi ../jahat ditolak" 0
else
    catat "nama versi jahat (exit $RC)" 1
fi
DZECKUP_HOME="$UP" "$DZECKUP" pasang 1.0.0-uji \
    --dari "$AKAR" >"$TMP/tolak8.out" 2>"$TMP/tolak8.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak8.err" \
        "sudah terpasang"; then
    catat "pasang versi sama tanpa --timpa ditolak" 0
else
    catat "pasang versi sama (exit $RC)" 1
fi
DZECKUP_HOME="$UP" "$DZECKUP" hapus 1.0.0-uji \
    >"$TMP/tolak9.out" 2>"$TMP/tolak9.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak9.err" \
        "sedang aktif" && [ -e "$UP/versi/1.0.0-uji" ]; then
    catat "hapus versi aktif ditolak" 0
else
    catat "hapus versi aktif (exit $RC)" 1
fi
DZECKUP_HOME="$UP2" "$DZECKUP" perbarui 3.0.0 \
    --dari "$AKAR" >"$TMP/tolak10.out" 2>"$TMP/tolak10.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/tolak10.err" \
        "belum ada versi aktif"; then
    catat "perbarui tanpa versi aktif ditolak (pakai pasang)" 0
else
    catat "perbarui tanpa aktif (exit $RC)" 1
fi

# --- 6. lengkap: pasang completion + man -----------------------------
TUJUAN="$TMP/rumah-uji"
if "$LENGKAP" pasang bash --tujuan "$TUJUAN" \
        >"$TMP/pasang-bash.log" 2>&1 \
    && [ -f "$TUJUAN/.local/share/bash-completion/completions/dzeck" ] \
    && [ -f "$TUJUAN/.local/share/bash-completion/completions/dzeckup" ] \
    && [ -f "$TUJUAN/.local/share/bash-completion/completions/dzeck-repl" ] \
    && "$LENGKAP" pasang zsh --tujuan "$TUJUAN" \
        >"$TMP/pasang-zsh.log" 2>&1 \
    && [ -f "$TUJUAN/.local/share/zsh/site-functions/_dzeck" ] \
    && mengandung "$TMP/pasang-zsh.log" "fpath+=" \
    && "$LENGKAP" pasang fish --tujuan "$TUJUAN" \
        >"$TMP/pasang-fish.log" 2>&1 \
    && [ -f "$TUJUAN/.config/fish/completions/dzeckup.fish" ]; then
    catat "lengkap pasang bash/zsh/fish ke lokasi baku + petunjuk aktivasi zsh" 0
else
    catat "lengkap pasang completion" 1
    cat "$TMP/pasang-bash.log" "$TMP/pasang-zsh.log" \
        "$TMP/pasang-fish.log" 2>/dev/null
fi

COMP_BASH="$TUJUAN/.local/share/bash-completion/completions/dzeckup"
if bash -n "$COMP_BASH" && DZECKUP_HOME="$UP" bash -c '
        source "$1"
        COMP_WORDS=(dzeckup pa); COMP_CWORD=1; _dzeckup
        case " ${COMPREPLY[*]} " in *" pasang "*) ;; *) exit 1;; esac
        COMP_WORDS=(dzeckup pakai ""); COMP_CWORD=2; _dzeckup
        case " ${COMPREPLY[*]} " in *" 1.0.0-uji "*) ;; *) exit 1;; esac
        COMP_WORDS=(dzeckup pasang 9.9 --da); COMP_CWORD=3; _dzeckup
        [ "${COMPREPLY[*]}" = "--dari" ] || exit 1
        COMP_WORDS=(dzeck-repl --tanpa-); COMP_CWORD=1; _dzeck_repl
        case " ${COMPREPLY[*]} " in *" --tanpa-prompt "*) ;; *) exit 1;; esac
        COMP_WORDS=(lengkap pasang b); COMP_CWORD=2; _lengkap
        [ "${COMPREPLY[*]}" = "bash" ] || exit 1
    ' _ "$COMP_BASH"; then
    catat "completion bash bekerja: subperintah, versi dinamis, --dari, opsi repl, shell lengkap" 0
else
    catat "completion bash fungsional" 1
fi

COMP_ZSH="$TUJUAN/.local/share/zsh/site-functions/_dzeck"
if command -v zsh >/dev/null 2>&1; then
    if zsh -n "$COMP_ZSH" && timeout 20 zsh -f -c '
            fpath=("$1" $fpath)
            autoload -Uz compinit
            compinit -u -d "$2"
            [ "$_comps[dzeckup]" = "_dzeck" ] || exit 1
            [ "$_comps[dzeck]" = "_dzeck" ] || exit 1
            [ "$_comps[dzeck-repl]" = "_dzeck" ] || exit 1
            [ "$_comps[lengkap]" = "_dzeck" ] || exit 1
        ' _ "$TUJUAN/.local/share/zsh/site-functions" \
        "$TMP/zcompdump"; then
        catat "completion zsh: sintaks sah + compinit mendaftarkan dzeck/dzeckup/dzeck-repl/lengkap" 0
    else
        catat "completion zsh sintaks/compinit" 1
    fi
else
    if grep -q '^#compdef dzeck dzeckc dzeckup dzeck-repl' \
            "$COMP_ZSH" && mengandung "$COMP_ZSH" "_arguments"; then
        catat "completion zsh struktural (zsh tidak ada di VM)" 0
    else
        catat "completion zsh struktural" 1
    fi
fi

COMP_FISH="$TUJUAN/.config/fish/completions/dzeckup.fish"
if command -v fish >/dev/null 2>&1; then
    if fish -n "$COMP_FISH" \
        && XDG_CONFIG_HOME="$TUJUAN/.config" \
            fish -c "complete -C 'dzeckup '" \
            >"$TMP/fish-complete.out" 2>/dev/null \
        && mengandung "$TMP/fish-complete.out" "pasang"; then
        catat "completion fish bekerja (fish -n + complete -C)" 0
    else
        catat "completion fish fungsional" 1
    fi
else
    if mengandung "$COMP_FISH" "complete -c dzeckup" \
        && mengandung "$COMP_FISH" "__dzeck_versi_terpasang" \
        && mengandung "$COMP_FISH" \
            "__fish_seen_subcommand_from pasang perbarui"; then
        catat "completion fish struktural: subperintah/opsi/versi dinamis (fish tidak ada di VM)" 0
    else
        catat "completion fish struktural" 1
    fi
fi

if "$LENGKAP" pasang-man --tujuan "$TUJUAN" \
        >"$TMP/pasang-man.log" 2>&1; then
    MAN_OK=0
    for nama in dzeck dzeckup dzeck-repl lengkap; do
        berkas="$TUJUAN/.local/share/man/man1/$nama.1"
        if [ ! -f "$berkas" ] \
            || ! grep -q '^\.TH ' "$berkas" \
            || ! grep -qxF ".SH NAMA" "$berkas" \
            || ! grep -qxF ".SH SINOPSIS" "$berkas" \
            || ! grep -qxF ".SH LIHAT JUGA" "$berkas"; then
            MAN_OK=1
        fi
    done
    catat "lengkap pasang-man: 4 man page roff berstruktur .TH/NAMA/SINOPSIS/LIHAT JUGA" \
        "$MAN_OK"
else
    catat "lengkap pasang-man" 1
    cat "$TMP/pasang-man.log"
fi
if command -v man >/dev/null 2>&1; then
    if MANPATH="$TUJUAN/.local/share/man" man dzeckup \
            2>/dev/null | col -b 2>/dev/null \
            | grep -q "rollback"; then
        catat "man dzeckup ter-render alat man sungguhan" 0
    else
        catat "man dzeckup ter-render" 1
    fi
elif command -v groff >/dev/null 2>&1; then
    if groff -man -Tascii \
            "$TUJUAN/.local/share/man/man1/dzeckup.1" \
            2>/dev/null | grep -q "rollback"; then
        catat "man dzeckup ter-render groff" 0
    else
        catat "man dzeckup ter-render groff" 1
    fi
else
    echo "CATATAN: man/groff tidak ada di VM; man page hanya" \
        "divalidasi struktural roff."
fi
"$LENGKAP" man dzeck-repl >"$TMP/man-repl.out" 2>/dev/null
if mengandung "$TMP/man-repl.out" ".TH DZECK\-REPL 1" \
    && mengandung "$TMP/man-repl.out" ":bantuan"; then
    catat "lengkap man dzeck-repl mencetak roff perintah sesi" 0
else
    catat "lengkap man dzeck-repl" 1
fi
"$LENGKAP" pasang powershell --tujuan "$TUJUAN" \
    >"$TMP/lengkap-asing.out" 2>"$TMP/lengkap-asing.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/lengkap-asing.err" \
        "shell tidak dikenal: powershell"; then
    catat "lengkap pasang shell asing: exit 2 pesan Indonesia" 0
else
    catat "lengkap shell asing (exit $RC)" 1
fi

# --- 7. REPL: sesi pipa terekam --------------------------------------
RIWAYAT="$TMP/riwayat-repl.txt"
cat >"$TMP/sesi-masukan.txt" <<EOF
1 + 2
let x: i64 = 5;
x * 3
fn tambah(a: i64, b: i64) -> i64 {
    return a + b;
}
tambah(x, 10)
let nama: String = "Ani";
nama.clone() + "!"
println("halo sesi");
tidak_ada + 1
x + 1
panic("meledak");
x + 2
:bantuan
:riwayat
:simpan $TMP/sesi-tersimpan.dzeck
:reset
x
:keluar
EOF
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
DZECK_REPL_RIWAYAT="$RIWAYAT" \
    "$REPL" <"$TMP/sesi-masukan.txt" \
    >"$TMP/sesi.out" 2>"$TMP/sesi.err"
RC=$?
if [ "$RC" -eq 0 ] \
    && mengandung "$TMP/sesi.out" "DZECK REPL" \
    && ada "$TMP/sesi.out" "dzeck> => 3" \
    && ada "$TMP/sesi.out" "dzeck> => 15" \
    && mengandung "$TMP/sesi.out" \
        "...> OK: fn tambah terdefinisi" \
    && mengandung "$TMP/sesi.out" "=> Ani!" \
    && mengandung "$TMP/sesi.out" "halo sesi" \
    && mengandung "$TMP/sesi.out" "Sampai jumpa."; then
    catat "REPL sesi: ekspresi, let bertahan, multiline fn, String, println, :keluar" 0
else
    catat "REPL sesi dasar (exit $RC)" 1
    cat "$TMP/sesi.out" "$TMP/sesi.err"
fi
if mengandung "$TMP/sesi.out" \
        "error[E0201]: variabel 'tidak_ada' tidak terdefinisi" \
    && ada "$TMP/sesi.out" "dzeck> => 6" \
    && mengandung "$TMP/sesi.err" \
        "kesalahan: entri ditolak, sesi tidak berubah" \
    && mengandung "$TMP/sesi.out" "dzeck panic: meledak" \
    && mengandung "$TMP/sesi.err" \
        "program sesi berhenti dengan kode 101; pernyataan dibatalkan" \
    && ada "$TMP/sesi.out" "dzeck> => 7"; then
    catat "REPL galat kompilasi + panic dibatalkan, sesi tetap hidup (x utuh)" 0
else
    catat "REPL galat/panic rollback" 1
    cat "$TMP/sesi.out" "$TMP/sesi.err"
fi
if mengandung "$TMP/sesi.out" ":riwayat" \
    && mengandung "$TMP/sesi.out" "1: 1 + 2" \
    && mengandung "$TMP/sesi.out" \
        "4: fn tambah(a: i64, b: i64) -> i64 {" \
    && mengandung "$TMP/sesi.out" \
        "OK: program sesi disimpan ke $TMP/sesi-tersimpan.dzeck" \
    && mengandung "$TMP/sesi.out" "OK: sesi dikosongkan" \
    && mengandung "$TMP/sesi.out" \
        "error[E0201]: variabel 'x' tidak terdefinisi"; then
    catat "REPL :bantuan/:riwayat/:simpan/:reset bekerja" 0
else
    catat "REPL perintah sesi" 1
    cat "$TMP/sesi.out"
fi
if [ -f "$RIWAYAT" ] \
    && mengandung "$RIWAYAT" 'fn tambah(a: i64, b: i64) -> i64 {\n    return a + b;\n}'; then
    catat "berkas riwayat menyimpan entri multiline ter-escape satu baris" 0
else
    catat "berkas riwayat multiline" 1
    cat "$RIWAYAT" 2>/dev/null
fi
printf ':riwayat\n:keluar\n' | DZECKC_DZECK="$GEN1/dzeckc-dzeck" \
    ASM_DZECK="$GEN1/asm-dzeck" LINK_DZECK="$GEN1/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" DZECK_REPL_RIWAYAT="$RIWAYAT" \
    "$REPL" >"$TMP/sesi2.out" 2>/dev/null
if mengandung "$TMP/sesi2.out" "1: 1 + 2" \
    && mengandung "$TMP/sesi2.out" "2: let x: i64 = 5;"; then
    catat "riwayat dimuat lagi pada sesi REPL berikut" 0
else
    catat "riwayat sesi berikut" 1
    cat "$TMP/sesi2.out"
fi
if rantai "$TMP/sesi-tersimpan.dzeck" "$TMP/sesi-tersimpan" \
        >"$TMP/simpan-build.log" 2>&1 \
    && [ "$("$TMP/sesi-tersimpan")" = "halo sesi" ]; then
    catat "program hasil :simpan terkompilasi + jalan (halo sesi)" 0
else
    catat "program :simpan jalan" 1
    tail -n 5 "$TMP/simpan-build.log"
fi

# REPL -e dan galat pemakaian.
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    "$REPL" -e 'let y: i64 = 7;' -e 'y * 6' \
    >"$TMP/eval.out" 2>"$TMP/eval.err"
RC=$?
if [ "$RC" -eq 0 ] && ada "$TMP/eval.out" "=> 42"; then
    catat "REPL -e berbagi sesi antar entri (=> 42)" 0
else
    catat "REPL -e (exit $RC)" 1
    cat "$TMP/eval.out" "$TMP/eval.err"
fi
DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
    "$REPL" -e 'tidak_ada' >"$TMP/eval2.out" 2>"$TMP/eval2.err"
RC=$?
if [ "$RC" -eq 1 ] && mengandung "$TMP/eval2.out" "error[E0201]"; then
    catat "REPL -e entri gagal: exit 1 + galat compiler Indonesia" 0
else
    catat "REPL -e gagal (exit $RC)" 1
fi
"$REPL" --ngawur >"$TMP/repl-asing.out" 2>"$TMP/repl-asing.err"
RC=$?
if [ "$RC" -eq 2 ] && mengandung "$TMP/repl-asing.err" \
        "argumen tidak dikenal: --ngawur"; then
    catat "REPL argumen asing: exit 2 pesan Indonesia" 0
else
    catat "REPL argumen asing (exit $RC)" 1
fi

# Editor TTY sungguhan lewat pty: panah atas riwayat, Tab
# melengkapi :bantuan, Ctrl-C membatalkan entri.
if python3 - "$REPL" "$GEN1" "$AKAR" "$TMP/riwayat-pty.txt" \
        <<'PYEOF'
import os, pty, select, sys, time
repl, gen1, akar, riwayat = sys.argv[1:5]
env = dict(os.environ)
env.update({
    'DZECKC_DZECK': gen1 + '/dzeckc-dzeck',
    'ASM_DZECK': gen1 + '/asm-dzeck',
    'LINK_DZECK': gen1 + '/link-dzeck',
    'DZECK_STDLIB': akar + '/stdlib',
    'DZECK_REPL_RIWAYAT': riwayat,
    'TERM': 'xterm',
})
pid, fd = pty.fork()
if pid == 0:
    os.execve(repl, ['dzeck-repl'], env)
out = b''
def drain(t=2.0):
    global out
    end = time.time() + t
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                data = os.read(fd, 4096)
            except OSError:
                break
            if not data:
                break
            out += data
def kirim(data, t=2.5):
    os.write(fd, data)
    drain(t)
drain()
kirim(b'let a: i64 = 40;\r')
kirim(b'a + 2\r')
kirim(b'\x1b[A\r')          # panah atas + Enter: ulangi a + 2
kirim(b'sampah\x03')        # Ctrl-C: batalkan entri
kirim(b':ban\t\r')          # Tab: lengkapi :bantuan lalu jalan
kirim(b':keluar\r')
_, status = os.waitpid(pid, 0)
teks = out.decode(errors='replace')
assert os.waitstatus_to_exitcode(status) == 0, status
assert teks.count('=> 42') >= 2, teks
assert 'sampah^C' in teks, teks
assert ':riwayat' in teks and 'Perintah REPL' in teks, teks
assert 'Sampai jumpa.' in teks, teks
PYEOF
then
    catat "REPL TTY pty: editor baris, panah atas riwayat, Tab :bantuan, Ctrl-C batal" 0
else
    catat "REPL TTY pty editor/riwayat/Tab/Ctrl-C" 1
fi

echo "RINGKASAN CLI LANJUT: $LULUS/$TOTAL lulus (dzeckup pasang/perbarui/rollback offline, completion bash/zsh/fish + man, REPL sesi/riwayat/multiline/TTY)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
