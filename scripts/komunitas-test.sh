#!/bin/sh
# Tes infrastruktur komunitas + showcase DZECK (fase 99)
# dan panduan uji perangkat (docs/UJI_PERANGKAT.md).
#
# Yang dibuktikan: berkas ada, isi wajibnya ada, tautan
# lokal antarberkas menunjuk berkas nyata, templat entri
# dan templat issue showcase valid secara struktur, dan
# enam fase butuh-perangkat (66, 68, 70, 71, 72, 73) ada
# di panduan uji perangkat.
#
# Jujur: tes hijau membuktikan infrastruktur siap dan
# konsisten, BUKAN komunitas hidup. Aktivasi Discussions
# dan pengguna asli adalah pekerjaan pemilik/orang nyata
# di luar repo (lihat docs/KOMUNITAS.md).
set -u
cd "$(dirname "$0")/.." || exit 1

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

# --- 1. Berkas infrastruktur ada -------------------------------------
berkas_ok=0
for f in docs/KOMUNITAS.md docs/showcase.html \
        docs/UJI_PERANGKAT.md \
        examples/komunitas/TEMPLATE_SHOWCASE.md \
        examples/komunitas/CONTOH_ENTRI_SHOWCASE.md \
        examples/komunitas/hitung-uang/README.md \
        .github/ISSUE_TEMPLATE/showcase.yml \
        CONTRIBUTING.md CODE_OF_CONDUCT.md; do
    [ -f "$f" ] || { berkas_ok=1; echo "  hilang: $f"; }
done
catat "berkas komunitas/showcase/templat/panduan uji ada" $berkas_ok

# --- 2. KOMUNITAS.md: kanal, aturan, moderasi, aktivasi, jujur -------
kom_ok=0
for pola in "GitHub Discussions" "GitHub Issues" "showcase" \
        "Moderasi" "Langkah aktivasi oleh pemilik" \
        "belum diaktifkan" "belum hidup" "CODE_OF_CONDUCT.md" \
        "TEMPLATE_SHOWCASE.md" "showcase.yml" "fase 99"; do
    grep -q "$pola" docs/KOMUNITAS.md || { kom_ok=1; echo "  KOMUNITAS.md tanpa: $pola"; }
done
catat "KOMUNITAS.md kanal/aturan/moderasi/aktivasi pemilik + status jujur belum hidup" $kom_ok

# --- 3. Tautan lokal di KOMUNITAS.md menunjuk berkas nyata ------------
tautan_ok=0
for tautan in $(grep -o ']([^)]*)' docs/KOMUNITAS.md \
        | sed 's/^](//; s/)$//' | grep -v '^https\?://' \
        | grep -v '^#' | sort -u); do
    bersih=$(echo "$tautan" | sed 's/#.*$//')
    [ -n "$bersih" ] || continue
    # Tautan relatif terhadap docs/.
    if [ ! -e "docs/$bersih" ]; then
        tautan_ok=1
        echo "  tautan lokal rusak: docs/$bersih"
    fi
done
catat "tautan lokal KOMUNITAS.md semua menunjuk berkas nyata" $tautan_ok

# --- 4. showcase.html: lima proyek nyata + status jujur --------------
show_ok=0
for pola in 'lang="id"' "Toko DZECK" "Chat" "Template Booking" \
        "hitung-uang" "Template Website" "Rp1.234.567" \
        "komunitasnya belum hidup" "KOMUNITAS.md" \
        "TEMPLATE_SHOWCASE.md"; do
    grep -q "$pola" docs/showcase.html || { show_ok=1; echo "  showcase.html tanpa: $pola"; }
done
grep -qi "lorem\|TODO\|placeholder" docs/showcase.html && show_ok=1
catat "showcase.html toko/chat/booking/hitung-uang/website + banner jujur, tanpa placeholder" $show_ok

# --- 5. Tautan showcase.html: lokal nyata, GitHub menunjuk repo ------
stautan_ok=0
for href in $(grep -o 'href="[^"]*"' docs/showcase.html \
        | sed 's/^href="//; s/"$//' | sort -u); do
    case "$href" in
        https://github.com/dugongyete-ui/dzeck/blob/main/*)
            jalur=${href#https://github.com/dugongyete-ui/dzeck/blob/main/}
            [ -f "$jalur" ] || { stautan_ok=1; echo "  tautan GitHub rusak: $jalur"; }
            ;;
        https://github.com/dugongyete-ui/dzeck/tree/main/*)
            jalur=${href#https://github.com/dugongyete-ui/dzeck/tree/main/}
            [ -d "$jalur" ] || { stautan_ok=1; echo "  tautan GitHub rusak: $jalur"; }
            ;;
        https://*)
            # Tautan luar lain (situs/playground/registry/repo):
            # tidak diuji jaringan di sini.
            ;;
        \#*)
            ;;
        *)
            bersih=$(echo "$href" | sed 's/#.*$//')
            [ -e "docs/$bersih" ] || { stautan_ok=1; echo "  tautan lokal rusak: docs/$bersih"; }
            ;;
    esac
done
catat "tautan showcase.html lokal + GitHub blob/tree menunjuk berkas nyata" $stautan_ok

# --- 6. Templat entri + contoh terisi ---------------------------------
tpl_ok=0
for pola in "Penulis" "Kategori" "Tautan proyek" "Lisensi" \
        "Cara mencoba" "Bukti jalan" "Batas jujur" "wajib"; do
    grep -q "$pola" examples/komunitas/TEMPLATE_SHOWCASE.md \
        || { tpl_ok=1; echo "  TEMPLATE_SHOWCASE.md tanpa: $pola"; }
done
for pola in "hitung-uang" "Rp1.234.567" "Batas jujur" \
        "bukan.*entri pengguna luar"; do
    grep -q "$pola" examples/komunitas/CONTOH_ENTRI_SHOWCASE.md \
        || { tpl_ok=1; echo "  CONTOH_ENTRI_SHOWCASE.md tanpa: $pola"; }
done
catat "templat entri showcase lengkap + contoh hitung-uang terisi jujur" $tpl_ok

# --- 7. Templat issue showcase valid secara struktur ------------------
yml=.github/ISSUE_TEMPLATE/showcase.yml
yml_ok=0
grep -q '^name: Showcase proyek' "$yml" || yml_ok=1
grep -q '^labels: \["showcase"\]' "$yml" || yml_ok=1
grep -q '^body:' "$yml" || yml_ok=1
for id in nama tautan kategori versi_platform cara_mencoba \
        bukti batas lisensi; do
    grep -q "id: $id" "$yml" || { yml_ok=1; echo "  showcase.yml tanpa id: $id"; }
done
# id tidak boleh ganda; tiap field wajib punya validations.
ganda=$(grep -o 'id: [a-z_]*' "$yml" | sort | uniq -d)
[ -n "$ganda" ] && { yml_ok=1; echo "  id ganda: $ganda"; }
wajib=$(grep -c 'required: true' "$yml")
[ "$wajib" -ge 8 ] || yml_ok=1
# YAML sungguhan bila parser tersedia (tidak wajib ada).
if python3 -c 'import yaml' 2>/dev/null; then
    python3 -c 'import yaml,sys; d=yaml.safe_load(open(sys.argv[1])); assert d["name"] and d["body"]' \
        "$yml" || yml_ok=1
fi
catat "showcase.yml nama/label/body, 8 id unik, semua wajib, YAML valid bila parser ada" $yml_ok

# --- 8. UJI_PERANGKAT.md: persis enam fase butuh perangkat -----------
uji_ok=0
for fase in 66 68 70 71 72 73; do
    grep -q "Fase $fase " docs/UJI_PERANGKAT.md \
        || { uji_ok=1; echo "  UJI_PERANGKAT.md tanpa fase $fase"; }
done
catat "UJI_PERANGKAT.md memuat enam fase butuh perangkat 66/68/70/71/72/73" $uji_ok

# --- 9. UJI_PERANGKAT.md: uji tambahan 64/65/59/78 + hasil persis ----
tambahan_ok=0
for pola in "fase 65" "2.2.2" "dzeck-website" "dzeck-ular" \
        "contoh3.dzeck" "fib(20) = 6765" "Fase 59" "Fase 78" \
        "Aplikasi DZECK saya" "Halo Native" "Infinix NOTE" \
        "Demo selesai. Skor: 50 Langkah: 80" \
        "Gatekeeper" "TestFlight" "Play Store" \
        "Raspberry Pi" "Cortex-M" "kamera" "GPS" "notifikasi"; do
    grep -q "$pola" docs/UJI_PERANGKAT.md \
        || { tambahan_ok=1; echo "  UJI_PERANGKAT.md tanpa: $pola"; }
done
catat "UJI_PERANGKAT.md uji tambahan APK/Termux/GPU/bare-metal + hasil persis + bisa-sekarang" $tambahan_ok

# --- 10. UJI_PERANGKAT.md: tiap uji tujuan/langkah/lapor/status ------
struktur_ok=0
for pola in "Tujuan" "Prasyarat" "Langkah persis" \
        "Hasil yang diharapkan" "Laporkan balik" "Bila lulus"; do
    jumlah=$(grep -c "$pola" docs/UJI_PERANGKAT.md)
    [ "$jumlah" -ge 6 ] || { struktur_ok=1; echo "  '$pola' hanya $jumlah kali"; }
done
grep -q "Cara melaporkan balik" docs/UJI_PERANGKAT.md || struktur_ok=1
catat "UJI_PERANGKAT.md tiap uji tujuan/prasyarat/langkah/hasil/laporan/status" $struktur_ok

# --- 11. Tidak ada klaim komunitas hidup ------------------------------
klaim_ok=0
grep -q "belum hidup" docs/KOMUNITAS.md || klaim_ok=1
grep -q "belum hidup" docs/showcase.html || klaim_ok=1
grep -q "pengguna asli pertama belum ada\|entri pengguna luar pertama belum ada\|belum ada entri dari" \
    docs/KOMUNITAS.md docs/showcase.html || klaim_ok=1
catat "status jujur konsisten: infrastruktur siap, komunitas/pengguna asli belum" $klaim_ok

echo "komunitas-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
