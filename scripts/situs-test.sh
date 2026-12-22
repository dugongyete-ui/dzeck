#!/bin/sh
# Tes batch situs/contoh DZECK: stdlib::komponen (template
# komponen + aksesibilitas), stdlib::i18n, stdlib::cari_dok
# (indeks pencarian dokumentasi), tools/indeks_dok, contoh
# examples/situs_lengkap (blog + ecommerce + chat + pencarian
# docs) jalan lokal diuji curl, dan docs/index.html +
# docs/indeks-cari.json. Semua lewat rantai DZECK tanpa cc
# dari bibit bootstrap/.
#
# Port bisa dioverride: SITUS_PORT. Keluar non-nol bila ada
# satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID=""
trap 'if [ -n "$PID" ]; then kill "$PID" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT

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

bangun() {
    DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
    ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
    LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- 1. Logika komponen/i18n/cari_dok --------------------------------
cat >"$TMP/logika.dzeck" <<'EOF'
use stdlib::komponen;
use stdlib::i18n;
use stdlib::cari_dok;

fn cek(nama: String, kondisi: bool) {
    if kondisi {
        println("LULUS-LOGIKA " + nama);
    } else {
        println("GAGAL-LOGIKA " + nama);
    }
}

fn main() {
    // Komponen: escape, slot, bersarang, tak dikenal, rekursi.
    let mut reg: komponen::Registri = komponen::baru();
    reg.daftar("kartu",
        "<article><h2>{{judul}}</h2>{{slot}}</article>");
    reg.daftar("halaman", "<main>{{>kartu}}</main>");
    reg.daftar("putar", "x{{>putar}}");
    let html: String = reg.render("halaman",
        ["judul=Halo <DZECK> & \"kawan\""], "<p>Isi</p>");
    cek("komponen-bersarang-escape-slot",
        html == "<main><article><h2>Halo &lt;DZECK&gt; "
            + "&amp; &quot;kawan&quot;</h2><p>Isi</p></article></main>");
    cek("komponen-punya", reg.punya("kartu")
        && !reg.punya("tidak-ada"));
    cek("komponen-tak-dikenal-kosong",
        reg.render("tidak-ada", [], "") == "");
    let putar: String = reg.render("putar", [], "");
    cek("komponen-rekursi-berbatas",
        putar == "xxxxxxxxx");
    cek("komponen-mentah",
        reg.render_templat("{{{isi}}} {{isi}}",
            ["isi=<b>x</b>"], "")
            == "<b>x</b> &lt;b&gt;x&lt;/b&gt;");
    reg.daftar("kartu", "<section>{{judul}}</section>");
    cek("komponen-daftar-ulang-mengganti",
        reg.render("kartu", ["judul=A"], "")
            == "<section>A</section>");

    // Aksesibilitas: pembantu semantik/ARIA.
    let nav: String = komponen::navigasi("Utama",
        ["Beranda|/", "Toko|/toko"], "/toko");
    cek("aria-navigasi",
        nav.contains("<nav aria-label=\"Utama\">")
        && nav.contains("href=\"/toko\" aria-current=\"page\"")
        && !nav.contains("href=\"/\" aria-current"));
    let tata: String = komponen::tata_letak("en", "ltr",
        "Title", "Site", nav, "<h1>Title</h1>", "Footer");
    cek("aria-tata-letak",
        tata.contains("<html lang=\"en\" dir=\"ltr\">")
        && tata.contains("Skip to main content")
        && tata.contains("<main id=\"konten\" tabindex=\"-1\">")
        && tata.contains("<header>") && tata.contains("<footer>"));
    let isian: String = komponen::isian("nama", "Nama", "text",
        "nama", "", "Nama lengkap Anda", "Wajib diisi");
    cek("aria-isian",
        isian.contains("<label for=\"nama\">Nama</label>")
        && isian.contains(
            "aria-describedby=\"nama-bantuan nama-galat\"")
        && isian.contains("aria-invalid=\"true\"")
        && isian.contains("role=\"alert\""));
    cek("aria-formulir-cari",
        komponen::formulir_cari("/cari", "Cari docs", "q", "x",
            "Cari").contains("role=\"search\""));
    cek("aria-status-peringatan-gambar",
        komponen::status("ok").contains("aria-live=\"polite\"")
        && komponen::peringatan("x").contains("role=\"alert\"")
        && komponen::gambar("/a.png", "Logo")
            == "<img src=\"/a.png\" alt=\"Logo\">");
    let buruk: Vec<String> = komponen::periksa_html(
        "<html><body><h1>A</h1><h1>B</h1>"
        + "<img src=\"x.png\"><input name=\"q\">"
        + "<nav><a href=\"/\"></a></nav>"
        + "<button></button><p tabindex=\"3\">x</p>"
        + "</body></html>");
    cek("periksa-html-menemukan-masalah", buruk.len() >= 8);
    cek("periksa-html-bersih-nol",
        komponen::periksa_html(tata).len() == 0);

    // i18n: cadangan, format, negosiasi, jamak, angka.
    let mut kamus: i18n::Kamus = i18n::baru("id");
    let dimuat: i64 = kamus.tambah_dari_teks("id",
        "# komentar\nsalam=Halo, {0}!\nhanya_id=Khusus ID\n");
    kamus.tambah("en", "salam", "Hello, {0}!");
    kamus.tambah("en-us", "warna", "color");
    cek("i18n-muat-teks", dimuat == 2);
    cek("i18n-persis-wilayah",
        kamus.t("en-US", "warna") == "color");
    cek("i18n-cadangan-dasar",
        kamus.tf("en-GB", "salam", ["DZECK"])
            == "Hello, DZECK!");
    cek("i18n-cadangan-bawaan",
        kamus.t("fr", "hanya_id") == "Khusus ID");
    cek("i18n-cadangan-kunci",
        kamus.t("en", "belum.ada") == "belum.ada");
    cek("i18n-negosiasi-q",
        i18n::negosiasi_bahasa("id;q=0.5, en-US;q=0.9, fr",
            ["id", "en"], "id") == "en");
    cek("i18n-negosiasi-bintang-kosong",
        i18n::negosiasi_bahasa("*", ["id", "en"], "id") == "id"
        && i18n::negosiasi_bahasa("", ["id", "en"], "en") == "en"
        && i18n::negosiasi_bahasa("fr-FR", ["id", "en"], "id")
            == "id");
    cek("i18n-jamak",
        i18n::bentuk_jamak("en", 1, "{0} item", "{0} items")
            == "1 item"
        && i18n::bentuk_jamak("en", 2, "{0} item", "{0} items")
            == "2 items"
        && i18n::bentuk_jamak("id", 1, "{0} barang",
            "{0} barang") == "1 barang");
    cek("i18n-angka-arah-nama",
        i18n::format_angka("id", 1234567) == "1.234.567"
        && i18n::format_angka("en", 0 - 1234) == "-1,234"
        && i18n::arah("ar-EG") == "rtl"
        && i18n::arah("id") == "ltr"
        && i18n::nama_bahasa("id") == "Bahasa Indonesia");

    // cari_dok: peringkat, awalan, frasa, kata henti, saran, JSON.
    let mut indeks: cari_dok::Indeks = cari_dok::baru();
    indeks.tambah("Tutorial Fungsi", "TUTORIAL.md",
        "Belajar fungsi dan modul DZECK dari nol.");
    indeks.tambah("Kerangka Web", "KERANGKA.md",
        "Routing, template, dan fungsi handler situs.");
    indeks.tambah_markdown("Catatan", "CATATAN.md",
        "# Catatan\nIsi **tebal** dan [tautan](http://x).");
    let hasil: Vec<cari_dok::Hasil> = indeks.cari("fungsi", 10);
    cek("cari-judul-di-atas-isi",
        hasil.len() == 2
        && hasil[0].judul == "Tutorial Fungsi"
        && hasil[0].skor > hasil[1].skor
        && hasil[0].cuplikan.contains("fungsi"));
    cek("cari-awalan",
        indeks.cari("fung", 10).len() == 2);
    cek("cari-kata-henti-diabaikan",
        indeks.cari("dan fungsi", 10).len() == 2);
    let frasa: Vec<cari_dok::Hasil> =
        indeks.cari("tutorial fungsi", 10);
    cek("cari-frasa-judul-teratas",
        frasa.len() >= 1 && frasa[0].url == "TUTORIAL.md");
    cek("cari-markdown-dibersihkan",
        indeks.cari("tebal", 10).len() == 1
        && indeks.cari("http", 10).len() == 0);
    cek("cari-saran",
        indeks.saran("fungsii").len() >= 1);
    cek("cari-json",
        indeks.indeks_json().contains("\"url\":\"TUTORIAL.md\"")
        && indeks.cari_json("fungsi", 1)
            .contains("\"judul\":\"Tutorial Fungsi\""));
    cek("cari-kosong",
        indeks.cari("zzzqqq", 10).len() == 0
        && indeks.jumlah() == 3);
}
EOF
if bangun "$TMP/logika.dzeck" "$TMP/logika" >"$TMP/logika-build.log" 2>&1 \
        && "$TMP/logika" >"$TMP/logika.out" 2>&1; then
    cat "$TMP/logika.out"
    JUMLAH_LOGIKA=$(grep -c '^LULUS-LOGIKA ' "$TMP/logika.out")
    GAGAL_LOGIKA=$(grep -c '^GAGAL-LOGIKA ' "$TMP/logika.out" || true)
    [ "$JUMLAH_LOGIKA" -eq 30 ] && [ "$GAGAL_LOGIKA" -eq 0 ]
    catat "logika komponen/i18n/cari_dok 30/30" $?
else
    catat "logika komponen/i18n/cari_dok terbangun+jalan" 1
    tail -n 10 "$TMP/logika-build.log" "$TMP/logika.out" 2>/dev/null
fi

# Pemeriksa aksesibilitas berkas HTML (dipakai di bawah).
cat >"$TMP/periksa.dzeck" <<'EOF'
use stdlib::komponen;
fn main() {
    let argumen: Vec<String> = args();
    let isi: Option<String> = read_file(argumen[1].clone());
    if !isi.is_some() {
        println("tidak terbaca");
        exit(1);
    }
    let masalah: Vec<String> =
        komponen::periksa_html(isi.unwrap_or(""));
    let mut i: usize = 0;
    while i < masalah.len() {
        println(masalah[i].clone());
        i = i + 1;
    }
    println("JUMLAH-MASALAH " + to_string(masalah.len()));
}
EOF
bangun "$TMP/periksa.dzeck" "$TMP/periksa" >"$TMP/periksa-build.log" 2>&1
catat "pemeriksa aksesibilitas terbangun" $?

# --- 2. Alat indeks_dok + indeks docs ter-commit ----------------------
if bangun tools/indeks_dok.dzeck "$TMP/indeks_dok" \
        >"$TMP/indeks-build.log" 2>&1 \
        && "$TMP/indeks_dok" buat "$TMP/indeks.json" \
            docs/TUTORIAL.md docs/SITUS.md >"$TMP/indeks.out" 2>&1 \
        && python3 -c "
import json,sys
d=json.load(open(sys.argv[1]))
assert len(d)==2 and d[1]['url']=='docs/SITUS.md', d
assert 'komponen' in d[1]['isi'].lower()
" "$TMP/indeks.json"; then
    catat "indeks_dok buat: JSON sah dari Markdown sungguhan" 0
else
    catat "indeks_dok buat: JSON sah dari Markdown sungguhan" 1
    tail -n 5 "$TMP/indeks-build.log" "$TMP/indeks.out" 2>/dev/null
fi
"$TMP/indeks_dok" cari "template komponen" \
    docs/TUTORIAL.md docs/SITUS.md >"$TMP/indeks-cari.out" 2>&1
head -n 1 "$TMP/indeks-cari.out" | grep -q 'SITUS.md'
catat "indeks_dok cari: SITUS.md teratas untuk template komponen" $?

python3 -c "
import json
d=json.load(open('docs/indeks-cari.json'))
url=[x['url'] for x in d]
assert len(d)>=20, len(d)
assert 'SITUS.md' in url and 'TUTORIAL.md' in url, url
assert all(x['judul'] and x['isi'] for x in d)
print(len(d))
" >"$TMP/indeks-docs.out" 2>&1
catat "docs/indeks-cari.json sah + memuat halaman utama ($(cat "$TMP/indeks-docs.out" 2>/dev/null) halaman)" $?

grep -q 'role="search"' docs/index.html \
    && grep -q 'for="cari-q"' docs/index.html \
    && grep -q 'indeks-cari.json' docs/index.html \
    && grep -q 'aria-live="polite"' docs/index.html \
    && grep -q '<main id="konten"' docs/index.html
catat "docs/index.html: pencarian + landmark + aria-live" $?
"$TMP/periksa" docs/index.html >"$TMP/periksa-index.out" 2>&1
grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-index.out"
catat "docs/index.html lulus periksa_html komponen" $?
if ! grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-index.out"; then
    cat "$TMP/periksa-index.out"
fi

# --- 3. Contoh situs_lengkap jalan lokal (curl) -----------------------
PORT="${SITUS_PORT:-18242}"
DASAR="http://127.0.0.1:$PORT"
JAR="$TMP/cookies.txt"

if bangun examples/situs_lengkap/main.dzeck "$TMP/situs_lengkap" \
        >"$TMP/situs-build.log" 2>&1; then
    catat "situs_lengkap terbangun rantai DZECK" 0
else
    catat "situs_lengkap terbangun rantai DZECK" 1
    tail -n 10 "$TMP/situs-build.log"
    echo "RINGKASAN SITUS: $LULUS/$TOTAL lulus"
    exit 1
fi

DZECK_SITUS_DB="$TMP/situs.db" "$TMP/situs_lengkap" "$PORT" \
    >"$TMP/server.log" 2>&1 &
PID=$!
siap=1
i=0
while [ $i -lt 60 ]; do
    if curl -sf "$DASAR/" >"$TMP/beranda.html" 2>/dev/null; then
        siap=0
        break
    fi
    i=$((i + 1))
    sleep 0.25
done
catat "situs_lengkap menjawab di $DASAR" $siap
if [ $siap -ne 0 ]; then
    cat "$TMP/server.log"
    echo "RINGKASAN SITUS: $LULUS/$TOTAL lulus"
    exit 1
fi

# Blog + aksesibilitas + i18n bawaan id.
grep -q '<html lang="id" dir="ltr">' "$TMP/beranda.html" \
    && grep -q 'Lewati ke konten utama' "$TMP/beranda.html" \
    && grep -q '<nav aria-label="Navigasi utama">' "$TMP/beranda.html" \
    && grep -q 'href="/" aria-current="page"' "$TMP/beranda.html" \
    && grep -q '<main id="konten" tabindex="-1">' "$TMP/beranda.html" \
    && grep -q 'Halo, DZECK' "$TMP/beranda.html" \
    && grep -q 'href="/artikel/situs-satu-binary"' "$TMP/beranda.html"
catat "blog: daftar artikel SSR + skip link/landmark/aria-current" $?
"$TMP/periksa" "$TMP/beranda.html" >"$TMP/periksa-beranda.out" 2>&1
grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-beranda.out"
catat "blog: beranda lulus periksa_html" $?

kode=$(curl -s -o "$TMP/artikel.html" -w "%{http_code}" \
    "$DASAR/artikel/halo-dzeck")
[ "$kode" = "200" ] && grep -q '<article><h1>Halo, DZECK</h1>' \
    "$TMP/artikel.html"
catat "blog: /artikel/halo-dzeck 200 semantik" $?
kode=$(curl -s -o "$TMP/artikel404.html" -w "%{http_code}" \
    "$DASAR/artikel/tidak-ada")
[ "$kode" = "404" ] && grep -q 'role="alert"' "$TMP/artikel404.html"
catat "blog: artikel tak dikenal 404 + role=alert" $?
curl -sf "$DASAR/api/artikel" >"$TMP/api-artikel.json" \
    && grep -q '"slug":"halo-dzeck"' "$TMP/api-artikel.json"
catat "blog: /api/artikel JSON" $?

# i18n: ?lang=en menyimpan cookie; Accept-Language en.
curl -sf -c "$JAR" "$DASAR/?lang=en" >"$TMP/beranda-en.html" \
    && grep -q '<html lang="en"' "$TMP/beranda-en.html" \
    && grep -q 'Hello, DZECK' "$TMP/beranda-en.html" \
    && grep -q 'bahasa' "$JAR"
catat "i18n: ?lang=en bahasa Inggris + cookie bahasa" $?
curl -sf -H 'Accept-Language: fr-FR, en-US;q=0.9, id;q=0.8' \
    "$DASAR/toko" >"$TMP/toko-en.html" \
    && grep -q 'DZECK Shop' "$TMP/toko-en.html" \
    && grep -q 'Add to cart' "$TMP/toko-en.html"
catat "i18n: Accept-Language en-US memilih Inggris" $?

# Ecommerce: CSRF, keranjang cookie, checkout.
curl -sf -c "$JAR" -b "$JAR" "$DASAR/toko?lang=id" \
    >"$TMP/toko.html"
grep -q 'Kopi Tubruk' "$TMP/toko.html" \
    && grep -q 'Rp15.000' "$TMP/toko.html" \
    && grep -q 'action="/toko/keranjang"' "$TMP/toko.html"
catat "toko: daftar produk + harga + form keranjang" $?
"$TMP/periksa" "$TMP/toko.html" >"$TMP/periksa-toko.out" 2>&1
grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-toko.out"
catat "toko: halaman lulus periksa_html" $?
TOKEN=$(sed -n 's/.*name="_csrf" value="\([^"]*\)".*/\1/p' \
    "$TMP/toko.html" | head -n 1)
[ -n "$TOKEN" ]
catat "toko: token CSRF ada di form" $?
kode=$(curl -s -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=1" "$DASAR/toko/keranjang")
[ "$kode" = "403" ]
catat "toko: POST tanpa CSRF ditolak 403" $?
kode=$(curl -s -c "$JAR" -b "$JAR" -o /dev/null -w "%{http_code}" \
    -d "id=1&_csrf=$TOKEN" "$DASAR/toko/keranjang")
[ "$kode" = "302" ]
catat "toko: tambah keranjang dengan CSRF -> 302" $?
curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/keranjang.html" \
    && grep -q 'Kopi Tubruk' "$TMP/keranjang.html" \
    && grep -q 'Total: Rp15.000' "$TMP/keranjang.html" \
    && grep -q '<label for="nama">Nama</label>' \
        "$TMP/keranjang.html" \
    && grep -q '<th scope="col">' "$TMP/keranjang.html"
catat "toko: keranjang cookie + total + label/tabel semantik" $?
TOKEN2=$(sed -n 's/.*name="_csrf" value="\([^"]*\)".*/\1/p' \
    "$TMP/keranjang.html" | head -n 1)
curl -sf -c "$JAR" -b "$JAR" -d "nama=Budi&_csrf=$TOKEN2" \
    "$DASAR/checkout" >"$TMP/checkout.html" \
    && grep -q 'Pesanan #1 tercatat' "$TMP/checkout.html" \
    && grep -q 'role="status"' "$TMP/checkout.html"
catat "toko: checkout mencatat pesanan + role=status" $?
curl -sf -b "$JAR" "$DASAR/keranjang" >"$TMP/keranjang2.html" \
    && grep -q 'Keranjang kosong' "$TMP/keranjang2.html"
catat "toko: keranjang kosong sesudah checkout" $?
curl -sf "$DASAR/api/produk" >"$TMP/api-produk.json" \
    && grep -q '"nama":"Kopi Tubruk","harga":15000' \
        "$TMP/api-produk.json"
catat "toko: /api/produk JSON" $?

# Chat: halaman, kirim, API, skrip polling.
curl -sf -c "$JAR" -b "$JAR" "$DASAR/chat" >"$TMP/chat.html" \
    && grep -q 'aria-live="polite"' "$TMP/chat.html" \
    && grep -q '<label for="pesan-chat">Pesan</label>' \
        "$TMP/chat.html" \
    && grep -q 'Selamat datang di chat DZECK' "$TMP/chat.html" \
    && grep -q 'src="/static/chat.js"' "$TMP/chat.html"
catat "chat: daftar aria-live + label + pesan seed" $?
"$TMP/periksa" "$TMP/chat.html" >"$TMP/periksa-chat.out" 2>&1
grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-chat.out"
catat "chat: halaman lulus periksa_html" $?
TOKEN3=$(sed -n 's/.*name="_csrf" value="\([^"]*\)".*/\1/p' \
    "$TMP/chat.html" | head -n 1)
kode=$(curl -s -c "$JAR" -b "$JAR" -o /dev/null -w "%{http_code}" \
    --data-urlencode "nama=Budi" \
    --data-urlencode "pesan=Halo dari tes <b>curl</b>" \
    --data-urlencode "_csrf=$TOKEN3" "$DASAR/chat")
[ "$kode" = "302" ]
catat "chat: kirim pesan -> 302" $?
curl -sf -b "$JAR" "$DASAR/chat" >"$TMP/chat2.html" \
    && grep -q 'Halo dari tes &lt;b&gt;curl&lt;/b&gt;' \
        "$TMP/chat2.html"
catat "chat: pesan tampil ter-escape (anti XSS)" $?
curl -sf "$DASAR/api/chat" >"$TMP/api-chat.json" \
    && grep -q '"nama":"Budi"' "$TMP/api-chat.json"
catat "chat: /api/chat JSON berisi pesan baru" $?
curl -sf "$DASAR/static/chat.js" >"$TMP/chat.js" \
    && grep -q 'setInterval(muatChat, 3000)' "$TMP/chat.js"
catat "chat: /static/chat.js polling seasal" $?
kode=$(curl -s -b "$JAR" -o "$TMP/chat-galat.html" \
    -w "%{http_code}" --data-urlencode "nama=" \
    --data-urlencode "pesan=" \
    --data-urlencode "_csrf=$TOKEN3" "$DASAR/chat")
[ "$kode" = "400" ] && grep -q 'role="alert"' "$TMP/chat-galat.html"
catat "chat: pesan kosong 400 + role=alert" $?

# Pencarian dokumentasi: HTML, JSON, indeks, saran.
curl -sf "$DASAR/cari?q=template+komponen" >"$TMP/cari.html" \
    && grep -q 'role="search"' "$TMP/cari.html" \
    && grep -q 'Situs, Komponen, i18n, dan Pencarian' \
        "$TMP/cari.html"
catat "cari: /cari HTML hasil teratas SITUS" $?
"$TMP/periksa" "$TMP/cari.html" >"$TMP/periksa-cari.out" 2>&1
grep -q 'JUMLAH-MASALAH 0' "$TMP/periksa-cari.out"
catat "cari: halaman lulus periksa_html" $?
curl -sf "$DASAR/api/cari?q=template+komponen" \
    >"$TMP/api-cari.json" \
    && python3 -c "
import json,sys
d=json.load(open(sys.argv[1]))
assert d and d[0]['url']=='docs/SITUS.md', d
" "$TMP/api-cari.json"
catat "cari: /api/cari JSON peringkat benar" $?
curl -sf "$DASAR/indeks-cari.json" >"$TMP/indeks-situs.json" \
    && python3 -c "
import json,sys
d=json.load(open(sys.argv[1]))
assert len(d)>=5 and any(x['url']=='docs/SITUS.md' for x in d)
" "$TMP/indeks-situs.json"
catat "cari: /indeks-cari.json JSON sah" $?
curl -sf "$DASAR/cari?q=komponenn" >"$TMP/cari-saran.html" \
    && grep -q 'Maksud Anda' "$TMP/cari-saran.html"
catat "cari: kueri meleset memberi saran kata mirip" $?

# Kerangka 404 semantik + header keamanan.
kode=$(curl -s -D "$TMP/404.hdr" -o "$TMP/404.html" \
    -w "%{http_code}" "$DASAR/tidak-ada-xyz")
[ "$kode" = "404" ] \
    && grep -q '<main id="konten">' "$TMP/404.html" \
    && grep -q '<h1>404' "$TMP/404.html" \
    && grep -qi '^X-Content-Type-Options: nosniff' "$TMP/404.hdr"
catat "kerangka: 404 semantik (main+h1) + header keamanan" $?

echo "RINGKASAN SITUS: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
