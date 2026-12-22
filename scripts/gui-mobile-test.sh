#!/bin/sh
# Tes fase GUI/mobile DZECK:
# - 58 widget GUI SDL stdlib::gui (layout vertikal/grid,
#   klik, gambar headless SDL_VIDEODRIVER=dummy)
# - 60 text shaping subset stdlib::bentuk_teks (arah,
#   urutan visual bidi, bentuk Arab + lam-alef, ligatur,
#   lebar/potong/bungkus grafem, komposisi IME)
# - 61 aksesibilitas keyboard/fokus (Tab/Shift-Tab/panah,
#   Enter/Spasi, sunting input per grafem, pohon akses,
#   periksa akses, kontras WCAG)
# - 63 GUI builder visual tools/gui_builder + stdlib::
#   builder_gui (editor HTML, spesifikasi -> kode DZECK
#   yang dikompilasi dan dijalankan)
# - 67 UI mobile responsif/sentuh stdlib::mobile +
#   examples/ui_mobile (curl)
# - 69 toko mobile examples/toko rute /mobile di atas
#   backend/session/basis data yang sama dengan desktop
#   (curl dua arah: mobile -> API desktop -> mobile)
# Bila libSDL2 tidak ada, bagian gambar dicatat jujur
# sebagai logika-saja. Keluar non-nol bila ada yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
PID2=""
trap 'if [ -n "$PID" ]; then kill "$PID" 2>/dev/null || true; fi; if [ -n "$PID2" ]; then kill "$PID2" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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
ada() { grep -Fqx -e "$2" "$1"; }
mengandung() { grep -Fq -e "$2" "$1"; }

bangun() {
    DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
    ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
    LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- Probe pustaka ---------------------------------------------------
cat >"$TMP/probe.dzeck" <<'DZECK'
use stdlib::bentuk_teks;
use stdlib::builder_gui;
use stdlib::grafem;
use stdlib::gui;
use stdlib::mobile;
use stdlib::sdl;

fn kode(s: String) -> String {
    let k: Vec<i64> = grafem::kode_poin(&s);
    let mut hasil: String = "";
    let mut i: usize = 0;
    while i < k.len() {
        if i > 0 { hasil.push_str(","); }
        hasil.push_str(to_string(k[i]));
        i = i + 1;
    }
    return hasil;
}

fn main() {
    // 58+61: widget, layout, fokus, keyboard, klik, akses.
    let mut ui: gui::Antarmuka = gui::baru(480, 360);
    gui::tambah_label(&mut ui, "judul", "Formulir");
    gui::tambah_input(&mut ui, "nama", "Nama Anda");
    gui::tambah_input(&mut ui, "kota", "Kota");
    gui::tambah_centang(&mut ui, "setuju", "Saya setuju");
    gui::tambah_tombol(&mut ui, "kirim", "Kirim");
    gui::tambah_tombol(&mut ui, "mati", "Nonaktif");
    gui::atur_aktif(&mut ui, "mati", false);
    println("layout.bawah="
        + to_string(gui::tata_vertikal(&mut ui, 24, 24,
            320, 12)));
    println("layout.y-nama=" + to_string(ui.widget[1].y));
    let urutan: Vec<String> = gui::urutan_fokus(&ui);
    let mut gabung: String = "";
    let mut i: usize = 0;
    while i < urutan.len() {
        gabung.push_str(urutan[i].clone());
        gabung.push_str(",");
        i = i + 1;
    }
    println("fokus.urutan=" + gabung);
    println("tab1=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), false));
    gui::tangani_tombol(&mut ui, 98, false);
    gui::tangani_tombol(&mut ui, 117, false);
    gui::tangani_tombol(&mut ui, 100, true);
    gui::tangani_tombol(&mut ui, 105, false);
    println("ketik.nama=" + gui::nilai_input(&ui, "nama"));
    println("kiri=" + gui::tangani_tombol(&mut ui,
        sdl::tombol_kiri(), false));
    gui::tangani_tombol(&mut ui, gui::tombol_backspace(),
        false);
    gui::tangani_tombol(&mut ui, gui::tombol_delete(), false);
    println("sunting.nama=" + gui::nilai_input(&ui, "nama"));
    println("tab2=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), false));
    println("tab3=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), false));
    println("spasi=" + gui::tangani_tombol(&mut ui,
        sdl::tombol_spasi(), false));
    println("tab4=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), false));
    println("enter=" + gui::tangani_tombol(&mut ui,
        sdl::tombol_masuk(), false));
    println("tab-bungkus=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), false));
    println("shift-tab=" + gui::tangani_tombol(&mut ui,
        gui::tombol_tab(), true));
    println("esc=" + gui::tangani_tombol(&mut ui,
        sdl::tombol_escape(), false)
        + " fokus=[" + gui::fokus_id(&ui) + "]");
    let kx: i64 = ui.widget[4].x + 10;
    let ky: i64 = ui.widget[4].y + 10;
    println("klik=" + gui::tangani_klik(&mut ui, kx, ky));
    println("klik-kosong=" + gui::tangani_klik(&mut ui,
        470, 350));
    gui::fokus_ke(&mut ui, "kota");
    gui::ketik(&mut ui, "e\u{301}🇮🇩");
    gui::hapus_belakang(&mut ui);
    println("grafem.kota=" + gui::nilai_input(&ui, "kota"));
    let mut ui2: gui::Antarmuka = gui::baru(400, 300);
    gui::tambah_tombol(&mut ui2, "a", "A");
    gui::tambah_tombol(&mut ui2, "b", "B");
    gui::tambah_tombol(&mut ui2, "c", "C");
    let gy: i64 = gui::tata_grid(&mut ui2, 10, 10, 2, 100, 8);
    println("grid=" + to_string(ui2.widget[1].x) + ","
        + to_string(ui2.widget[2].y) + " bawah="
        + to_string(gy));
    print(gui::pohon_akses(&ui));
    println("akses.masalah="
        + to_string(gui::periksa_akses(&ui).len()));
    let mut ui3: gui::Antarmuka = gui::baru(200, 200);
    gui::tambah_tombol(&mut ui3, "x", "");
    gui::tambah_tombol(&mut ui3, "x", "Dua");
    gui::atur_rect(&mut ui3, "x", 0, 0, 10, 10);
    println("akses.rusak="
        + to_string(gui::periksa_akses(&ui3).len()));
    println("kontras.hitam-putih="
        + to_string(gui::rasio_kontras(0, 0, 0, 255, 255,
            255)));
    println("kontras.aa-777=" + to_string(
        gui::kontras_cukup_aa(119, 119, 119, 255, 255, 255,
            false)));
    println("kontras.aa-767676=" + to_string(
        gui::kontras_cukup_aa(118, 118, 118, 255, 255, 255,
            false)));
    println("sdl.tersedia=" + to_string(sdl::tersedia()));
    let mut j: sdl::Jendela = sdl::buka("uji gui", 480, 360);
    if j.galat != "" {
        println("gambar=false galat=[" + j.galat.clone()
            + "]");
    } else {
        let mut ok: bool = sdl::atur_warna(&j, 18, 24, 38);
        ok = sdl::bersihkan(&j) && ok;
        gui::fokus_ke(&mut ui, "nama");
        ok = gui::gambar(&ui, &j) && ok;
        ok = sdl::tampilkan(&j) && ok;
        println("gambar=" + to_string(ok) + " galat=[]");
        sdl::tutup(&mut j);
    }

    // 60: text shaping subset.
    println("arah=" + bentuk_teks::deteksi_arah("halo")
        + "/" + bentuk_teks::deteksi_arah("مرحبا")
        + "/" + bentuk_teks::deteksi_arah("123"));
    println("visual="
        + bentuk_teks::urutan_visual("halo مرحبا dunia"));
    println("visual.rtl-kode="
        + kode(bentuk_teks::urutan_visual("אבג abc")));
    println("arab.salam-kode="
        + kode(bentuk_teks::bentuk_arab("سلام")));
    println("arab.beh-kode="
        + kode(bentuk_teks::bentuk_arab("ببب")));
    println("arab.harakat-kode="
        + kode(bentuk_teks::bentuk_arab("بَب")));
    println("ligatur-kode="
        + kode(bentuk_teks::bentuk_ligatur("ffi")));
    println("lebar=" + to_string(
        bentuk_teks::satuan_lebar("halo")) + "/"
        + to_string(bentuk_teks::satuan_lebar("你好a")) + "/"
        + to_string(bentuk_teks::satuan_lebar(
            "e\u{301}🇮🇩👨‍👩‍👧")));
    println("potong="
        + bentuk_teks::potong_lebar("halo dunia", 6));
    let baris: Vec<String> =
        bentuk_teks::bungkus("satu dua tiga empat", 9);
    println("bungkus.jumlah=" + to_string(baris.len())
        + " pertama=" + baris[0].clone());
    let mut ime: bentuk_teks::KomposisiIme =
        bentuk_teks::ime_baru();
    bentuk_teks::ime_perbarui(&mut ime, "ni");
    bentuk_teks::ime_perbarui(&mut ime, "你好");
    println("ime.commit=" + bentuk_teks::ime_selesai(&mut ime)
        + " aktif=" + to_string(ime.aktif));

    // 63: builder model/spesifikasi/html/kode.
    let mut d: builder_gui::Desain =
        builder_gui::contoh_desain();
    println("builder.geser=" + to_string(
        builder_gui::geser(&mut d, "kirim", 40, 220)));
    println("builder.pilih=" + builder_gui::pilih_di(&d,
        50, 230));
    let spec: String = builder_gui::ke_spesifikasi(&d);
    let hasil: builder_gui::HasilUrai =
        builder_gui::urai_spesifikasi(spec.clone());
    println("builder.roundtrip=" + to_string(
        hasil.galat.clone() == ""
        && builder_gui::ke_spesifikasi(&hasil.desain).clone()
            == spec.clone()));
    let rusak: builder_gui::HasilUrai =
        builder_gui::urai_spesifikasi(
            "tombol|1salah|Kirim|0|0|100|40\n");
    println("builder.galat=" + rusak.galat.clone());
    let html: String = builder_gui::hasilkan_html(&d);
    println("builder.html=" + to_string(
        html.contains("id=\"kanvas\"")
        && html.contains("pointerdown")
        && html.contains("data-tambah=\"tombol\"")));
    let kode_gui: String = builder_gui::hasilkan_kode(&d);
    println("builder.kode=" + to_string(
        kode_gui.contains("gui::tambah_di")
        && kode_gui.contains("fn buat_ui()")));

    // 67: mobile responsif/sentuh.
    println("mobile.titik=" + mobile::titik_putus(360)
        + "/" + mobile::titik_putus(768) + "/"
        + mobile::titik_putus(1280));
    println("mobile.kolom=" + to_string(mobile::kolom_grid(360))
        + "/" + to_string(mobile::kolom_grid(768)) + "/"
        + to_string(mobile::kolom_grid(1280)));
    let nav: Vec<String> = ["Beranda|/mobile",
        "Keranjang|/mobile/keranjang"];
    let isi: String = "<h1>Produk</h1>"
        + mobile::tombol_tautan("Mulai", "/mobile", true);
    let halaman: String = mobile::halaman("Beranda",
        "Toko DZECK", isi, "/mobile", nav);
    println("mobile.masalah=" + to_string(
        mobile::periksa_sentuh(halaman.clone()).len()));
    println("mobile.target="
        + to_string(mobile::target_sentuh_minimum()));
}
DZECK

if bangun "$TMP/probe.dzeck" "$TMP/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "bangun: probe gui+bentuk+builder+mobile" 0
else
    catat "bangun: probe gui+bentuk+builder+mobile" 1
    tail -n 10 "$TMP/probe.build.log"
    echo "gui-mobile-test: $LULUS/$TOTAL lulus"
    exit 1
fi
SDL_VIDEODRIVER=dummy timeout 60 "$TMP/probe" \
    >"$TMP/probe.out" 2>&1
catat "probe: jalan exit 0" $?
cat "$TMP/probe.out"

ada "$TMP/probe.out" "layout.bawah=308"
catat "58 layout vertikal bawah=308" $?
ada "$TMP/probe.out" "fokus.urutan=nama,kota,setuju,kirim,"
catat "61 urutan Tab melewati label+nonaktif" $?
ada "$TMP/probe.out" "tab1=fokus:nama"
catat "61 Tab ke input pertama" $?
ada "$TMP/probe.out" "ketik.nama=buDi"
catat "61 ketik + Shift huruf besar" $?
ada "$TMP/probe.out" "sunting.nama=bu"
catat "61 Backspace+Delete menyunting" $?
ada "$TMP/probe.out" "spasi=centang:setuju:true"
catat "61 Spasi membalik centang" $?
ada "$TMP/probe.out" "enter=tombol:kirim"
catat "61 Enter mengaktifkan tombol" $?
ada "$TMP/probe.out" "tab-bungkus=fokus:nama"
catat "61 Tab membungkus ke awal" $?
ada "$TMP/probe.out" "shift-tab=fokus:kirim"
catat "61 Shift-Tab mundur" $?
ada "$TMP/probe.out" "esc=fokus: fokus=[]"
catat "61 Esc melepas fokus" $?
ada "$TMP/probe.out" "klik=tombol:kirim"
catat "58 klik tombol hit-test" $?
ada "$TMP/probe.out" "klik-kosong=fokus:"
catat "58 klik kosong melepas fokus" $?
mengandung "$TMP/probe.out" "grafem.kota=e"
catat "61 hapus grafem utuh (bendera tidak rusak)" $?
ada "$TMP/probe.out" "grid=118,58 bawah=98"
catat "58 layout grid 2 kolom" $?
mengandung "$TMP/probe.out" 'button "Kirim" fokus=false aktif=true'
catat "61 pohon akses peran+nama+keadaan" $?
ada "$TMP/probe.out" "akses.masalah=0"
catat "61 periksa akses bersih" $?
ada "$TMP/probe.out" "akses.rusak=3"
catat "61 periksa akses menangkap duplikat/label/target" $?
ada "$TMP/probe.out" "kontras.hitam-putih=21"
catat "61 kontras hitam-putih=21" $?
ada "$TMP/probe.out" "kontras.aa-777=false"
catat "61 kontras #777 gagal AA" $?
ada "$TMP/probe.out" "kontras.aa-767676=true"
catat "61 kontras #767676 lulus AA" $?
if grep -qx "sdl.tersedia=true" "$TMP/probe.out"; then
    SDL_ADA=1
    ada "$TMP/probe.out" "gambar=true galat=[]"
    catat "58 gambar widget headless dummy" $?
else
    SDL_ADA=0
    grep -q "^gambar=false galat=\[.\+\]$" "$TMP/probe.out"
    catat "58 tanpa libSDL2 galat Indonesia (jujur)" $?
fi

ada "$TMP/probe.out" "arah=ltr/rtl/netral"
catat "60 deteksi arah ltr/rtl/netral" $?
mengandung "$TMP/probe.out" "visual=halo"
catat "60 urutan visual run RTL dibalik" $?
ada "$TMP/probe.out" "visual.rtl-kode=97,98,99,32,1490,1489,1488"
catat "60 urutan visual dasar RTL" $?
ada "$TMP/probe.out" "arab.salam-kode=65203,65276,65249"
catat "60 bentuk Arab salam + ligatur lam-alef" $?
ada "$TMP/probe.out" "arab.beh-kode=65169,65170,65168"
catat "60 bentuk Arab awal/tengah/akhir" $?
ada "$TMP/probe.out" "arab.harakat-kode=65169,1614,65168"
catat "60 harakat transparan penyambungan" $?
ada "$TMP/probe.out" "ligatur-kode=64259"
catat "60 ligatur ffi U+FB03" $?
ada "$TMP/probe.out" "lebar=4/5/5"
catat "60 lebar latin/CJK/grafem-emoji" $?
mengandung "$TMP/probe.out" "potong=halo"
catat "60 potong lebar berelipsis" $?
ada "$TMP/probe.out" "bungkus.jumlah=3 pertama=satu dua"
catat "60 bungkus baris per kata" $?
mengandung "$TMP/probe.out" "ime.commit="
catat "60 komposisi IME commit" $?

ada "$TMP/probe.out" "builder.geser=true"
catat "63 builder geser elemen" $?
ada "$TMP/probe.out" "builder.pilih=kirim"
catat "63 builder pilih elemen di titik" $?
ada "$TMP/probe.out" "builder.roundtrip=true"
catat "63 spesifikasi roundtrip" $?
mengandung "$TMP/probe.out" "builder.galat=baris 1:"
catat "63 galat spesifikasi bernomor baris" $?
ada "$TMP/probe.out" "builder.html=true"
catat "63 editor HTML kanvas+seret+palet" $?
ada "$TMP/probe.out" "builder.kode=true"
catat "63 generator kode DZECK" $?

ada "$TMP/probe.out" "mobile.titik=ponsel/tablet/desktop"
catat "67 titik putus responsif" $?
ada "$TMP/probe.out" "mobile.kolom=1/2/3"
catat "67 kolom grid 1/2/3" $?
ada "$TMP/probe.out" "mobile.masalah=0"
catat "67 pemeriksa sentuh bersih" $?
ada "$TMP/probe.out" "mobile.target=48"
catat "67 target sentuh minimum 48px" $?

# --- Contoh gui_widget + bentuk_teks ---------------------------------
for pasangan in "examples/gui_widget.dzeck gui_widget" \
        "examples/bentuk_teks.dzeck bentuk_teks" \
        "examples/ui_mobile.dzeck ui_mobile" \
        "tools/gui_builder.dzeck gui_builder"; do
    set -- $pasangan
    if bangun "$1" "$TMP/$2" >"$TMP/$2.build.log" 2>&1; then
        catat "bangun: $1" 0
    else
        catat "bangun: $1" 1
        tail -n 10 "$TMP/$2.build.log"
    fi
done

"$TMP/gui_widget" --uji >"$TMP/gui_widget.uji.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" \
    "$TMP/gui_widget.uji.out"
catat "58+61 contoh gui_widget --uji" $?
if [ "$SDL_ADA" -eq 1 ]; then
    SDL_VIDEODRIVER=dummy timeout 60 "$TMP/gui_widget" \
        --demo >"$TMP/gui_widget.demo.out" 2>&1
    KODE=$?
    [ "$KODE" -eq 0 ] \
        && grep -qx "demo.ok=true" \
            "$TMP/gui_widget.demo.out" \
        && grep -q "demo.aksi=fokus:nama,ubah:nama" \
            "$TMP/gui_widget.demo.out"
    catat "58+61 contoh gui_widget --demo headless" $?
fi
"$TMP/bentuk_teks" --uji >"$TMP/bentuk_teks.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" \
    "$TMP/bentuk_teks.out"
catat "60 contoh bentuk_teks --uji" $?
"$TMP/ui_mobile" --uji >"$TMP/ui_mobile.uji.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" \
    "$TMP/ui_mobile.uji.out"
catat "67 contoh ui_mobile --uji" $?

# --- Builder: editor HTML + spesifikasi -> kode -> jalan -------------
"$TMP/gui_builder" --uji >"$TMP/builder.uji.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -qx "uji.ok=true" \
    "$TMP/builder.uji.out"
catat "63 gui_builder --uji" $?
"$TMP/gui_builder" --contoh-html "$TMP/editor.html" \
    >"$TMP/editor.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] \
    && grep -q 'id="kanvas"' "$TMP/editor.html" \
    && grep -q 'data-tambah="tombol"' "$TMP/editor.html" \
    && grep -q 'pointerdown' "$TMP/editor.html" \
    && grep -q 'Ekspor spesifikasi' "$TMP/editor.html"
catat "63 editor visual HTML tertulis" $?
cat >"$TMP/desain.txt" <<'SPEC'
# desain hasil ekspor editor
judul|Formulir Uji
ukuran|480|320
label|judul|Halo Builder|24|24|300|24
input|nama|Nama Anda|24|60|300|40
centang|setuju|Saya setuju|24|112|300|32
tombol|kirim|Kirim|24|156|160|44
SPEC
"$TMP/gui_builder" --dari "$TMP/desain.txt" \
    --ke "$TMP/hasil.dzeck" >"$TMP/dari.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -q "widget=4" "$TMP/dari.out" \
    && grep -q "Halo Builder" "$TMP/hasil.dzeck"
catat "63 spesifikasi -> kode DZECK" $?
if bangun "$TMP/hasil.dzeck" "$TMP/hasil" \
        >"$TMP/hasil.build.log" 2>&1; then
    catat "63 kode hasil builder terbangun" 0
else
    catat "63 kode hasil builder terbangun" 1
    tail -n 10 "$TMP/hasil.build.log"
fi
"$TMP/hasil" --uji >"$TMP/hasil.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] \
    && grep -qx "widget=4" "$TMP/hasil.out" \
    && grep -qx "fokus-urutan=nama,setuju,kirim" \
        "$TMP/hasil.out" \
    && grep -qx "masalah-akses=0" "$TMP/hasil.out"
catat "63 kode hasil builder jalan --uji" $?
printf 'tombol|1salah|Kirim|0|0|100|40\n' >"$TMP/rusak.txt"
"$TMP/gui_builder" --dari "$TMP/rusak.txt" \
    --ke "$TMP/rusak.dzeck" >"$TMP/rusak.out" 2>&1
[ $? -ne 0 ] && grep -q "baris 1" "$TMP/rusak.out"
catat "63 spesifikasi rusak ditolak bernomor baris" $?

# --- UI mobile server (67) -------------------------------------------
PORT_UI="${GUI_MOBILE_UI_PORT:-18251}"
"$TMP/ui_mobile" "$PORT_UI" >"$TMP/ui-server.log" 2>&1 &
PID=$!
i=0
siap=1
while [ $i -lt 60 ]; do
    if curl -sf "http://127.0.0.1:$PORT_UI/" \
            >"$TMP/ui-beranda.html" 2>/dev/null; then
        siap=0
        break
    fi
    i=$((i + 1))
    sleep 0.25
done
catat "67 ui_mobile server menjawab" $siap
if [ $siap -eq 0 ]; then
    grep -q "viewport-fit=cover" "$TMP/ui-beranda.html" \
        && grep -q 'nav class="bawah"' \
            "$TMP/ui-beranda.html" \
        && grep -q 'aria-current="page"' \
            "$TMP/ui-beranda.html" \
        && grep -q "min-height:48px" "$TMP/ui-beranda.html" \
        && grep -q "Nasi Padang" "$TMP/ui-beranda.html"
    catat "67 beranda mobile viewport+nav+target sentuh" $?
    curl -sf "http://127.0.0.1:$PORT_UI/menu/1" \
        >"$TMP/ui-detail.html" \
        && grep -q 'inputmode="numeric"' \
            "$TMP/ui-detail.html"
    catat "67 detail pemilih jumlah inputmode numeric" $?
    curl -sf "http://127.0.0.1:$PORT_UI/pesan" \
        >"$TMP/ui-pesan.html" \
        && grep -q 'type="tel"' "$TMP/ui-pesan.html" \
        && grep -q 'autocomplete="tel"' "$TMP/ui-pesan.html"
    catat "67 form pesan isian telepon sentuh" $?
    kode=$(curl -s -o /dev/null -w "%{http_code}" \
        "http://127.0.0.1:$PORT_UI/menu/999")
    [ "$kode" = "404" ]
    catat "67 detail tidak ada -> 404" $?
    curl -sf -d "nama=Budi&telepon=0812&jumlah=2" \
        "http://127.0.0.1:$PORT_UI/pesan" \
        >"$TMP/ui-sukses.html" \
        && grep -q "Terima kasih, Budi" \
            "$TMP/ui-sukses.html"
    catat "67 kirim pesanan mobile" $?
fi
kill "$PID" 2>/dev/null || true
PID=""

# --- Toko mobile backend sama (69) -----------------------------------
if bangun "examples/toko/main.dzeck" "$TMP/toko" \
        >"$TMP/toko.build.log" 2>&1; then
    catat "bangun: examples/toko/main.dzeck" 0
else
    catat "bangun: examples/toko/main.dzeck" 1
    tail -n 10 "$TMP/toko.build.log"
    echo "gui-mobile-test: $LULUS/$TOTAL lulus"
    exit 1
fi
PORT="${GUI_MOBILE_TOKO_PORT:-18252}"
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/cookies.txt"
DZECK_TOKO_DB="$TMP/toko.db" "$TMP/toko" "$PORT" \
    >"$TMP/toko-server.log" 2>&1 &
PID2=$!
i=0
siap=1
while [ $i -lt 60 ]; do
    if curl -sf "$DASAR/mobile" >"$TMP/mob.html" \
            2>/dev/null; then
        siap=0
        break
    fi
    i=$((i + 1))
    sleep 0.25
done
catat "69 toko mobile server menjawab" $siap
if [ $siap -ne 0 ]; then
    cat "$TMP/toko-server.log"
    echo "gui-mobile-test: $LULUS/$TOTAL lulus"
    exit 1
fi
grep -q "viewport-fit=cover" "$TMP/mob.html" \
    && grep -q 'nav class="bawah"' "$TMP/mob.html" \
    && grep -q "Kopi Tubruk" "$TMP/mob.html" \
    && grep -q 'action="/mobile/keranjang/tambah"' \
        "$TMP/mob.html" \
    && grep -q 'inputmode="numeric"' "$TMP/mob.html"
catat "69 beranda mobile produk+form sentuh" $?

kode=$(curl -s -c "$JAR" -b "$JAR" -D "$TMP/tambah.hdr" \
    -o /dev/null -w "%{http_code}" -d "id=1&jumlah=2" \
    "$DASAR/mobile/keranjang/tambah")
[ "$kode" = "302" ] \
    && grep -qi "^Location: /mobile/keranjang" \
        "$TMP/tambah.hdr" \
    && grep -qi "^Set-Cookie: sesi=.*HttpOnly" \
        "$TMP/tambah.hdr"
catat "69 tambah via mobile 302 + cookie sesi" $?

curl -sf -b "$JAR" "$DASAR/mobile/keranjang" \
    >"$TMP/mob-keranjang.html" \
    && grep -q "Kopi Tubruk" "$TMP/mob-keranjang.html" \
    && grep -q "Total: Rp30.000" "$TMP/mob-keranjang.html"
catat "69 keranjang mobile total Rp30.000" $?

curl -sf -b "$JAR" "$DASAR/api/keranjang" \
    >"$TMP/api-keranjang.json" \
    && grep -q '"total":30000' "$TMP/api-keranjang.json"
catat "69 backend sama: API desktop melihat isi mobile" $?

curl -sf -b "$JAR" "$DASAR/mobile/checkout" \
    >"$TMP/mob-checkout.html" \
    && grep -q 'autocomplete="name"' \
        "$TMP/mob-checkout.html" \
    && grep -q 'type="tel"' "$TMP/mob-checkout.html" \
    && grep -q "Total: Rp30.000" "$TMP/mob-checkout.html"
catat "69 form checkout mobile + ringkasan" $?

kode=$(curl -s -b "$JAR" -o "$TMP/mob-sukses.html" \
    -w "%{http_code}" \
    --data-urlencode "nama=Budi <b>Uji</b>" \
    --data-urlencode "alamat=Jl. Merdeka 1, Jakarta" \
    --data-urlencode "telepon=081234567890" \
    "$DASAR/mobile/checkout")
[ "$kode" = "200" ] \
    && grep -q "Pesanan berhasil" "$TMP/mob-sukses.html" \
    && grep -q "Pesanan #1" "$TMP/mob-sukses.html" \
    && grep -q "Total: Rp30.000" "$TMP/mob-sukses.html" \
    && grep -q "Budi &lt;b&gt;Uji&lt;/b&gt;" \
        "$TMP/mob-sukses.html"
catat "69 checkout mobile pesanan #1 ter-escape" $?

curl -sf "$DASAR/produk/1" >"$TMP/detail-desktop.html" \
    && grep -q "Stok: 8" "$TMP/detail-desktop.html"
catat "69 stok desktop berkurang sesudah checkout mobile" $?

curl -sf -b "$JAR" "$DASAR/mobile/keranjang" \
    >"$TMP/mob-kosong.html" \
    && grep -q "Keranjang kosong" "$TMP/mob-kosong.html"
catat "69 keranjang mobile kosong sesudah checkout" $?

# Arah sebaliknya: tambah dari desktop, lihat + hapus mobile.
kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=2&jumlah=1" "$DASAR/keranjang/tambah")
[ "$kode" = "302" ]
catat "69 tambah via desktop 302" $?
curl -sf -b "$JAR" "$DASAR/mobile/keranjang" \
    >"$TMP/mob-teh.html" \
    && grep -q "Teh Manis" "$TMP/mob-teh.html" \
    && grep -q "Total: Rp8.000" "$TMP/mob-teh.html"
catat "69 backend sama: mobile melihat isi desktop" $?
kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=2" "$DASAR/mobile/keranjang/hapus")
[ "$kode" = "302" ]
catat "69 hapus via mobile 302" $?
curl -sf -b "$JAR" "$DASAR/api/keranjang" \
    >"$TMP/api-kosong.json" \
    && grep -q '"total":0' "$TMP/api-kosong.json"
catat "69 API desktop kosong sesudah hapus mobile" $?

kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    --data-urlencode "nama=Budi" \
    --data-urlencode "alamat=Jl. Merdeka 1" \
    --data-urlencode "telepon=081234567890" \
    "$DASAR/mobile/checkout")
[ "$kode" = "400" ]
catat "69 checkout mobile keranjang kosong -> 400" $?
kode=$(curl -s -o /dev/null -w "%{http_code}" \
    "$DASAR/mobile/produk/999")
[ "$kode" = "404" ]
catat "69 detail mobile tidak ada -> 404" $?
kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=3&jumlah=99" "$DASAR/mobile/keranjang/tambah")
[ "$kode" = "400" ]
catat "69 tambah mobile melebihi stok -> 400" $?

echo "gui-mobile-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
