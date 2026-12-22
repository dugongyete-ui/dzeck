#!/bin/sh
# Tes GUI teks SDL + audio DZECK:
# - font bitmap stdlib::sdl (lebar/tinggi/pola, gambar teks
#   HUD headless SDL_VIDEODRIVER=dummy)
# - sintesis/melodi/campur/gema/normalisasi stdlib::audio,
#   WAV hasil dibaca Python wave, putar + putar_berkas
#   headless SDL_AUDIODRIVER=dummy
# - examples/gui_audio.dzeck + templates/gui-audio
#   --uji/--demo/--tulis-wav
# - paket komunitas contoh examples/komunitas/hitung-uang
#   (lib disalin sebagai modul lokal lalu dipanggil)
# Bila libSDL2 tidak ada, bagian jendela/putar dicatat
# jujur sebagai logika-saja (galat Indonesia), bukan lulus
# diam-diam. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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
ada() { grep -qx -e "$2" "$1"; }

bangun() {
    DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
    ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
    LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

cat >"$TMP/probe.dzeck" <<'DZECK'
use stdlib::audio;
use stdlib::sdl;
use stdlib::wav;

fn main() {
    let argumen: Vec<String> = args();
    let judul: String = "DZECK";
    println("lebar=" + to_string(sdl::lebar_teks(&judul, 2)));
    println("lebar1=" + to_string(sdl::lebar_teks(&judul, 1)));
    println("tinggi=" + to_string(sdl::tinggi_teks(3)));
    let pola: Vec<i64> = sdl::pola_huruf('A');
    println("polaA=" + to_string(pola[0]) + ","
        + to_string(pola[1]));
    let asing: Vec<i64> = sdl::pola_huruf('?');
    let unicode: Vec<i64> = sdl::pola_huruf('é');
    println("asing=" + to_string(asing[0] == unicode[0]));
    println("a4=" + to_string(audio::frekuensi_nada("A4")));
    println("rest=" + to_string(audio::frekuensi_nada("R")));
    let lagu: wav::Audio = audio::melodi(22050, 1,
        audio::segitiga(), 240.0, "C4:1 E4:1 G4:1 C5:1", 0.5);
    println("frame=" + to_string(lagu.jumlah_frame()));
    println("puncak=" + to_string(lagu.puncak()));
    let kotak: wav::Audio = audio::sintesis(22050, 2,
        audio::kotak(), 440.0, 0.1, 0.5);
    println("kotak.frame=" + to_string(kotak.jumlah_frame())
        + " kanal=" + to_string(kotak.kanal));
    let derau1: wav::Audio = audio::sintesis(22050, 1,
        audio::derau(), 440.0, 0.05, 0.5);
    let derau2: wav::Audio = audio::sintesis(22050, 1,
        audio::derau(), 440.0, 0.05, 0.5);
    println("derau.sama="
        + to_string(derau1.nilai(10, 0) == derau2.nilai(10, 0)));
    let campur: wav::Audio =
        audio::campur(&lagu, &lagu, 0.5, 0.5);
    println("campur.puncak=" + to_string(campur.puncak()));
    let gema: wav::Audio = audio::gema(&lagu, 100, 0.5, 0.5);
    println("gema.frame=" + to_string(gema.jumlah_frame()));
    let norm: wav::Audio = audio::normalisasi(&lagu, 0.9);
    println("norm.puncak=" + to_string(norm.puncak()));
    println("tulis=" + to_string(
        wav::buat_ke_berkas(argumen[1].clone(), &lagu)));
    println("sdl.tersedia=" + to_string(sdl::tersedia()));
    println("audio.tersedia=" + to_string(audio::tersedia()));
    let mut j: sdl::Jendela = sdl::buka("uji", 480, 320);
    if j.galat != "" {
        println("gambar=false galat=[" + j.galat.clone() + "]");
    } else {
        let mut ok: bool = sdl::atur_warna(&j, 14, 20, 36);
        ok = sdl::bersihkan(&j) && ok;
        ok = sdl::teks_tengah(&j, 24, "DZECK GUI AUDIO", 3,
            255, 214, 90) && ok;
        ok = sdl::teks_latar(&j, 24, 72, "SKOR 210", 2,
            255, 255, 255, 38, 64, 110) && ok;
        ok = sdl::teks(&j, 24, 120, "BARIS SATU\nBARIS DUA",
            2, 170, 200, 235) && ok;
        ok = sdl::tampilkan(&j) && ok;
        println("gambar=" + to_string(ok) + " galat=[]");
        sdl::tutup(&mut j);
    }
    let pendek: wav::Audio = audio::sintesis(22050, 1,
        audio::sinus(), 880.0, 0.2, 0.5);
    let hasil: audio::HasilPutar = audio::putar(&pendek);
    println("putar=" + to_string(hasil.berhasil)
        + " byte=" + to_string(hasil.byte)
        + " galat=[" + hasil.galat.clone() + "]");
    let berkas: audio::HasilPutar =
        audio::putar_berkas(argumen[1].clone());
    println("putar_berkas=" + to_string(berkas.berhasil)
        + " galat=[" + berkas.galat.clone() + "]");
}
DZECK

if bangun "$TMP/probe.dzeck" "$TMP/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "bangun: probe sdl+audio+wav" 0
else
    catat "bangun: probe sdl+audio+wav" 1
    tail -n 10 "$TMP/probe.build.log"
fi
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
    timeout 60 "$TMP/probe" "$TMP/lagu.wav" \
    >"$TMP/probe.out" 2>&1
catat "probe: jalan exit 0" $?
cat "$TMP/probe.out"
ada "$TMP/probe.out" "lebar=58"
catat "sdl teks: lebar DZECK skala2=58" $?
ada "$TMP/probe.out" "lebar1=29"
catat "sdl teks: lebar skala1=29" $?
ada "$TMP/probe.out" "tinggi=21"
catat "sdl teks: tinggi skala3=21" $?
ada "$TMP/probe.out" "polaA=14,17"
catat "sdl teks: pola huruf A" $?
ada "$TMP/probe.out" "asing=true"
catat "sdl teks: unicode digambar sebagai ?" $?
ada "$TMP/probe.out" "a4=440"
catat "audio: frekuensi A4=440" $?
ada "$TMP/probe.out" "rest=0"
catat "audio: istirahat R=0" $?
ada "$TMP/probe.out" "frame=22048"
catat "audio: melodi 4 nada frame=22048" $?
ada "$TMP/probe.out" "puncak=0.499969"
catat "audio: puncak melodi" $?
ada "$TMP/probe.out" "kotak.frame=2205 kanal=2"
catat "audio: sintesis kotak stereo" $?
ada "$TMP/probe.out" "derau.sama=true"
catat "audio: derau deterministik" $?
ada "$TMP/probe.out" "campur.puncak=0.499969"
catat "audio: campur gain" $?
ada "$TMP/probe.out" "gema.frame=30868"
catat "audio: gema memperpanjang" $?
ada "$TMP/probe.out" "norm.puncak=0.899963"
catat "audio: normalisasi 0.9" $?
ada "$TMP/probe.out" "tulis=true"
catat "audio: tulis WAV" $?
python3 - "$TMP/lagu.wav" <<'PY'
import sys, wave
w = wave.open(sys.argv[1])
ok = (w.getnchannels() == 1 and w.getsampwidth() == 2
      and w.getframerate() == 22050
      and w.getnframes() == 22048)
print("python wave:", w.getnchannels(), w.getsampwidth(),
      w.getframerate(), w.getnframes())
sys.exit(0 if ok else 1)
PY
catat "audio: WAV dibaca Python wave (mono/16bit/22050)" $?

if grep -qx "sdl.tersedia=true" "$TMP/probe.out"; then
    SDL_ADA=1
    ada "$TMP/probe.out" "gambar=true galat=\[\]"
    catat "sdl teks: gambar HUD headless dummy" $?
    grep -q "^putar=true byte=8820 galat=\[\]$" "$TMP/probe.out"
    catat "audio: putar SDL dummy byte=8820" $?
    ada "$TMP/probe.out" "putar_berkas=true galat=\[\]"
    catat "audio: putar_berkas WAV SDL dummy" $?
else
    SDL_ADA=0
    grep -q "^gambar=false galat=\[.\+\]$" "$TMP/probe.out"
    catat "sdl: tanpa libSDL2 galat Indonesia (jujur)" $?
    grep -q "^putar=false .*galat=\[.\+\]$" "$TMP/probe.out"
    catat "audio: tanpa libSDL2 galat Indonesia (jujur)" $?
fi

# --- Contoh + template ------------------------------------------------
for pasangan in "examples/gui_audio.dzeck gui_audio" \
        "templates/gui-audio/main.dzeck gui-audio"; do
    set -- $pasangan
    if bangun "$1" "$TMP/$2" >"$TMP/$2.build.log" 2>&1; then
        catat "bangun: $1" 0
    else
        catat "bangun: $1" 1
        tail -n 10 "$TMP/$2.build.log"
    fi
    "$TMP/$2" --uji >"$TMP/$2.uji.out" 2>&1
    KODE=$?
    [ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" "$TMP/$2.uji.out"
    catat "$2: --uji logika hijau" $?
    if [ "$SDL_ADA" -eq 1 ]; then
        SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
            timeout 60 "$TMP/$2" --demo >"$TMP/$2.demo.out" 2>&1
        KODE=$?
        [ "$KODE" -eq 0 ] \
            && grep -qx "demo.ok=true" "$TMP/$2.demo.out" \
            && grep -qx "demo.gambar=true" "$TMP/$2.demo.out"
        catat "$2: --demo headless gambar+putar" $?
    else
        SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
            timeout 60 "$TMP/$2" --demo >"$TMP/$2.demo.out" 2>&1
        [ $? -ne 0 ]
        catat "$2: --demo tanpa SDL exit non-nol (jujur)" $?
    fi
done
"$TMP/gui_audio" --tulis-wav "$TMP/contoh.wav" \
    >"$TMP/tulis.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && [ -s "$TMP/contoh.wav" ] \
    && grep -q "frame=22048" "$TMP/tulis.out"
catat "gui_audio: --tulis-wav" $?

# --- Paket komunitas contoh -------------------------------------------
[ -f examples/komunitas/hitung-uang/dzeck.toml ] \
    && [ -f examples/komunitas/hitung-uang/README.md ] \
    && [ -f examples/komunitas/hitung-uang/src/lib.dzeck ] \
    && grep -q 'nama = "hitung-uang"' \
        examples/komunitas/hitung-uang/dzeck.toml
catat "komunitas: berkas paket hitung-uang ada" $?
cp examples/komunitas/hitung-uang/src/lib.dzeck \
    "$TMP/hitung_uang.dzeck"
cat >"$TMP/utama.dzeck" <<'DZECK'
mod hitung_uang;
use hitung_uang::format_rupiah;
use hitung_uang::harga_diskon;
use hitung_uang::kembalian;

fn main() {
    println(format_rupiah(1234567));
    println(format_rupiah(0 - 500));
    println(format_rupiah(0));
    println(to_string(harga_diskon(100000, 25)));
    println(to_string(kembalian(50000, 37500)));
}
DZECK
if bangun "$TMP/utama.dzeck" "$TMP/utama" \
        >"$TMP/utama.build.log" 2>&1; then
    catat "komunitas: lib terbangun sebagai modul" 0
else
    catat "komunitas: lib terbangun sebagai modul" 1
    tail -n 10 "$TMP/utama.build.log"
fi
"$TMP/utama" >"$TMP/utama.out" 2>&1
cat "$TMP/utama.out"
ada "$TMP/utama.out" "Rp1.234.567"
catat "komunitas: format_rupiah berkelompok" $?
ada "$TMP/utama.out" "-Rp500"
catat "komunitas: format_rupiah negatif" $?
ada "$TMP/utama.out" "75000"
catat "komunitas: harga_diskon" $?
ada "$TMP/utama.out" "12500"
catat "komunitas: kembalian" $?

echo "gui-audio-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
