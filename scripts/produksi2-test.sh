#!/bin/sh
# Tes stdlib produksi DZECK tahap 2:
#   antrean.dzeck  antrean pekerjaan SQLite (prioritas,
#                  tunda, coba ulang/backoff, dead-letter,
#                  pulihkan terbengkalai, statistik)
#   cache.dzeck    cache TTL + eviksi LRU + hit/miss
#   email.dzeck    klien SMTP AUTH PLAIN/LOGIN, STARTTLS,
#                  TLS implisit, MIME teks+HTML, subjek
#                  UTF-8 — lawan server SMTP Python lokal
#   webhook.dzeck  HMAC-SHA256 (vektor Python), verifikasi
#                  t=/v1= anti-replay, contoh pembayaran
#   metrik.dzeck   counter/gauge Prometheus + health JSON
#   migrasi.dzeck  migrasi berversi checksum, transaksi,
#                  rollback, penolakan riwayat berubah
# plus contoh examples/produksi.dzeck dan integrasi HTTP
# (POST webhook bertanda tangan -> antrean, /metrics,
# /healthz) lewat curl.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, sesudah itu generasi-1 yang
# mengompilasi program tes. Sertifikat TLS uji self-signed
# dibuat openssl; server SMTP ujinya Python socket mentah
# (bukan mock di sisi DZECK: klien DZECK bicara SMTP/TLS
# sungguhan ke 127.0.0.1).
#
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
PID_HTTP=""
PID_SMTP=""
trap 'for p in "$PID_HTTP" "$PID_SMTP"; do if [ -n "$p" ]; then kill "$p" 2>/dev/null || true; fi; done; rm -rf "$TMP"' EXIT
unset DZECK_SMTP_HOST DZECK_SMTP_PORT DZECK_SMTP_PENGGUNA \
    DZECK_SMTP_KATA_SANDI DZECK_SMTP_TLS DZECK_SMTP_NAMA_LOKAL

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
# ada <berkas> <baris persis>
ada() {
    grep -qxF "$2" "$1"
}
# mengandung <berkas> <potongan teks>
mengandung() {
    grep -qF "$2" "$1"
}

PORT_SMTP="${PRODUKSI2_PORT_SMTP:-18251}"
PORT_HTTP="${PRODUKSI2_PORT_HTTP:-18252}"
GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run"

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

# --- 2. Contoh produksi terbangun dan jalan dua kali ------------------
if rantai examples/produksi.dzeck "$TMP/run/produksi" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "contoh: examples/produksi.dzeck terbangun rantai DZECK" 0
else
    catat "contoh: examples/produksi.dzeck terbangun rantai DZECK" 1
    tail -n 5 "$TMP/contoh.build.log"
fi
DZECK_PRODUKSI_DB="$TMP/contoh.db" "$TMP/run/produksi" \
    >"$TMP/contoh1.out" 2>&1
DZECK_PRODUKSI_DB="$TMP/contoh.db" "$TMP/run/produksi" \
    >"$TMP/contoh2.out" 2>&1
if ada "$TMP/contoh1.out" "versi migrasi: 2" &&
   ada "$TMP/contoh1.out" "pekerjaan selesai: id=1" &&
   ada "$TMP/contoh2.out" "versi migrasi: 2" &&
   ada "$TMP/contoh2.out" "pekerjaan selesai: id=2" &&
   ada "$TMP/contoh2.out" "antrean menunggu=0 selesai=2" &&
   mengandung "$TMP/contoh2.out" \
       "webhook pembayaran: status_http=200" &&
   mengandung "$TMP/contoh2.out" '"status":"sehat"'; then
    catat "contoh: migrasi+antrean+cache+webhook+metrik+health, ulang idempoten" 0
else
    catat "contoh: jalan dua kali idempoten" 1
    cat "$TMP/contoh1.out" "$TMP/contoh2.out" 2>/dev/null
fi

# --- 3. Probe unit keenam modul ----------------------------------------
cat >"$TMP/unit.dzeck" <<'EOF_UNIT'
use stdlib::antrean;
use stdlib::cache;
use stdlib::email;
use stdlib::metrik;
use stdlib::migrasi;
use stdlib::webhook;

fn bt(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn gabung_i64(v: Vec<i64>) -> String {
    let mut hasil: String = "";
    let mut i: usize = 0;
    while i < v.len() {
        if i > 0 { hasil.push_str(","); }
        hasil.push_str(to_string(v[i]));
        i = i + 1;
    }
    return hasil;
}

fn main() {
    let argumen: Vec<String> = args();
    let dir: String = argumen[1].clone();

    // --- antrean ---
    let q: antrean::Antrean =
        antrean::buka(dir.clone() + "/antrean.db");
    println("q.galat=[" + q.galat + "]");
    let jelek: antrean::Antrean =
        antrean::buka(dir.clone() + "/tidak-ada-dir/q.db");
    println("q.jelek=" + bt(jelek.galat != ""));
    let h1: antrean::Hasil = antrean::tambah(&q, "email",
        "halo|dunia\n\"kutip\" é", 1, 0, 2);
    let h2: antrean::Hasil = antrean::tambah(&q, "email",
        "prioritas tinggi", 9, 0, 2);
    let h3: antrean::Hasil = antrean::tambah(&q, "lambat",
        "nanti", 99, 60, 3);
    println("q.id=" + to_string(h1.id) + "," + to_string(h2.id)
        + "," + to_string(h3.id));
    println("q.tambah-invalid="
        + antrean::tambah(&q, "  ", "x", 0, 0, 1).galat);
    println("q.maks-invalid="
        + antrean::tambah(&q, "email", "x", 0, 0, 0).galat);
    // Prioritas tertinggi yang siap diambil dulu; yang
    // tertunda 60 detik tidak diambil walau prioritas 99.
    let k1: antrean::Pekerjaan = antrean::ambil(&q, "");
    println("q.ambil1=" + to_string(k1.id) + " "
        + k1.payload + " percobaan="
        + to_string(k1.percobaan));
    let kl: antrean::Pekerjaan = antrean::ambil(&q, "lambat");
    println("q.lambat-ada=" + bt(kl.ada) + " galat=["
        + kl.galat + "]");
    // Gagal dengan jeda 0: kembali menunggu, percobaan naik.
    let g1: antrean::HasilGagal =
        antrean::gagal(&q, k1.id, "SMTP menolak", 0);
    println("q.gagal1=" + g1.status);
    let k1b: antrean::Pekerjaan = antrean::ambil(&q, "email");
    println("q.ambil-ulang=" + to_string(k1b.id)
        + " percobaan=" + to_string(k1b.percobaan)
        + " galat_terakhir=" + k1b.galat_terakhir);
    // maks_percobaan=2: gagal kedua menghabiskan percobaan.
    let g2: antrean::HasilGagal =
        antrean::gagal(&q, k1b.id, "SMTP menolak lagi", 0);
    println("q.gagal-habis=" + g2.status);
    let k2: antrean::Pekerjaan = antrean::ambil(&q, "");
    println("q.payload-utuh=" + bt(
        k2.payload == "halo|dunia\n\"kutip\" é"));
    // Terbengkalai: baru diambil tidak dipulihkan batas
    // besar; batas 0 memulihkan semua yang berjalan.
    println("q.pulihkan-besar=" + to_string(
        antrean::pulihkan_terbengkalai(&q, 3600)));
    println("q.pulihkan-nol=" + to_string(
        antrean::pulihkan_terbengkalai(&q, 0)));
    let k2b: antrean::Pekerjaan = antrean::ambil(&q, "");
    println("q.ambil-pulih=" + to_string(k2b.id)
        + " percobaan=" + to_string(k2b.percobaan));
    println("q.selesai=" + bt(antrean::selesai(&q, k2b.id)));
    println("q.selesai-ulang="
        + bt(antrean::selesai(&q, k2b.id)));
    println("q.batal=" + bt(antrean::batalkan(&q, h3.id)));
    let kosong: antrean::Pekerjaan = antrean::ambil(&q, "");
    println("q.kosong=" + bt(kosong.ada) + " galat=["
        + kosong.galat + "]");
    let stat: antrean::Statistik = antrean::statistik(&q);
    println("q.stat=" + to_string(stat.jumlah_menunggu)
        + "/" + to_string(stat.jumlah_berjalan) + "/"
        + to_string(stat.jumlah_selesai) + "/"
        + to_string(stat.jumlah_gagal) + "/"
        + to_string(stat.jumlah_batal) + "/"
        + to_string(stat.jumlah_total));
    println("q.jumlah-gagal="
        + to_string(antrean::jumlah(&q, "gagal")));
    println("q.jumlah-invalid="
        + to_string(antrean::jumlah(&q, "terbang")));
    println("q.bersihkan=" + to_string(
        antrean::bersihkan_riwayat(&q, 0)));
    println("q.total-sesudah-bersih="
        + to_string(antrean::jumlah(&q, "")));

    // --- cache ---
    let mut c: cache::Cache = cache::baru(2);
    c.taruh("a", "1", 60);
    c.taruh("b", "2", 60);
    println("c.a=" + c.ambil("a").nilai);
    c.taruh("c", "3", 60);
    println("c.b-tereviksi=" + bt(c.ambil("b").ada));
    println("c.a-masih=" + bt(c.ada("a")));
    println("c.hit-miss=" + to_string(c.hit()) + "/"
        + to_string(c.miss()));
    println("c.kunci-kosong=" + bt(c.taruh("", "x", 60)));
    println("c.ttl-negatif=" + bt(c.taruh("x", "y", 0 - 1)));
    let mut c2: cache::Cache = cache::baru(0);
    c2.taruh_ms("singkat", "v", 80);
    c2.taruh("selamanya", "w", 0);
    println("c.sisa-ttl-ada=" + bt(c2.sisa_ttl_ms("singkat") > 0));
    println("c.sisa-ttl-selamanya="
        + to_string(c2.sisa_ttl_ms("selamanya")));
    sleep_ms(160);
    println("c.kedaluwarsa=" + bt(c2.ambil("singkat").ada));
    println("c.selamanya-masih=" + c2.ambil("selamanya").nilai);
    c2.taruh_ms("y", "1", 50);
    sleep_ms(90);
    println("c.bersihkan=" + to_string(
        c2.bersihkan_kedaluwarsa()));
    println("c.jumlah=" + to_string(c2.jumlah()));
    println("c.hapus=" + bt(c2.hapus("selamanya")));
    println("c.hapus-lagi=" + bt(c2.hapus("selamanya")));

    // --- migrasi ---
    let daftar: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "buat_a",
            "CREATE TABLE a (id INTEGER PRIMARY KEY)",
            "DROP TABLE a;"),
        migrasi::buat(2, "isi_a",
            "INSERT INTO a (id) VALUES (1);",
            "DELETE FROM a;")
    ];
    let m1: migrasi::HasilMigrasi =
        migrasi::terapkan(dir.clone() + "/m.db", daftar.clone());
    println("m.terapkan=" + bt(m1.berhasil) + " "
        + to_string(m1.versi_awal) + "->"
        + to_string(m1.versi_akhir) + " ["
        + gabung_i64(m1.diterapkan.clone()) + "]");
    let m2: migrasi::HasilMigrasi =
        migrasi::terapkan(dir.clone() + "/m.db", daftar.clone());
    println("m.ulang=" + bt(m2.berhasil) + " diterapkan="
        + to_string(m2.diterapkan.len()));
    let st: migrasi::StatusMigrasi =
        migrasi::status(dir.clone() + "/m.db", daftar.clone());
    println("m.status=" + to_string(st.versi_tercatat)
        + " tertunda=" + to_string(st.tertunda.len())
        + " galat=[" + st.galat + "]");
    // Isi migrasi lama diubah: checksum menolak.
    let diubah: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "buat_a",
            "CREATE TABLE a (id INTEGER PRIMARY KEY, x TEXT)",
            "DROP TABLE a;"),
        migrasi::buat(2, "isi_a",
            "INSERT INTO a (id) VALUES (1);",
            "DELETE FROM a;")
    ];
    let m3: migrasi::HasilMigrasi =
        migrasi::terapkan(dir.clone() + "/m.db", diubah);
    println("m.checksum=" + bt(m3.berhasil) + " " + m3.galat.clone());
    // Daftar tidak menaik ditolak sebelum menyentuh DB.
    let acak: Vec<migrasi::Migrasi> = [
        migrasi::buat(2, "b", "SELECT 1;", ""),
        migrasi::buat(2, "c", "SELECT 1;", "")
    ];
    println("m.acak=" + migrasi::terapkan(
        dir.clone() + "/m2.db", acak).galat);
    // SQL gagal: transaksi batal, versi tidak tercatat,
    // tabel separuh tidak tertinggal.
    let rusak: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "buat_b",
            "CREATE TABLE b (id INTEGER);"
            + " INSERT INTO tidak_ada VALUES (1);",
            "DROP TABLE b;")
    ];
    let m4: migrasi::HasilMigrasi =
        migrasi::terapkan(dir.clone() + "/m3.db", rusak);
    println("m.rusak=" + bt(m4.berhasil) + " akhir="
        + to_string(m4.versi_akhir));
    println("m.rusak-galat=" + m4.galat.clone());
    println("m.tabel-b=[" + trim(sqlite_exec(dir.clone() + "/m3.db",
        "SELECT name FROM sqlite_master WHERE name='b';"))
        + "]");
    println("m.versi-m3=" + to_string(
        migrasi::versi_saat_ini(dir.clone() + "/m3.db")));
    // Turunkan: SQL turun kosong berhenti jujur, lalu
    // daftar lengkap turun sampai target.
    let tiga: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "satu",
            "CREATE TABLE s (id INTEGER);", "DROP TABLE s;"),
        migrasi::buat(2, "dua",
            "INSERT INTO s VALUES (1);", "DELETE FROM s;"),
        migrasi::buat(3, "tiga",
            "INSERT INTO s VALUES (2);", "")
    ];
    migrasi::terapkan(dir.clone() + "/m4.db", tiga.clone());
    let t1: migrasi::HasilMigrasi =
        migrasi::turunkan(dir.clone() + "/m4.db", tiga, 1);
    println("m.turun-terhenti=" + bt(t1.berhasil)
        + " akhir=" + to_string(t1.versi_akhir));
    println("m.turun-galat=" + t1.galat.clone());
    let tiga_lengkap: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "satu",
            "CREATE TABLE s (id INTEGER);", "DROP TABLE s;"),
        migrasi::buat(2, "dua",
            "INSERT INTO s VALUES (1);", "DELETE FROM s;"),
        migrasi::buat(3, "tiga",
            "INSERT INTO s VALUES (2);",
            "DELETE FROM s WHERE id = 2;")
    ];
    let t2: migrasi::HasilMigrasi =
        migrasi::turunkan(dir.clone() + "/m4.db", tiga_lengkap, 1);
    println("m.turun=" + bt(t2.berhasil) + " "
        + to_string(t2.versi_awal) + "->"
        + to_string(t2.versi_akhir) + " ["
        + gabung_i64(t2.diterapkan.clone()) + "]");
    // Basis data lebih baru dari daftar kode ditolak.
    let hanya_satu: Vec<migrasi::Migrasi> = [
        migrasi::buat(1, "buat_a",
            "CREATE TABLE a (id INTEGER PRIMARY KEY)",
            "DROP TABLE a;")
    ];
    let st2: migrasi::StatusMigrasi =
        migrasi::status(dir.clone() + "/m.db", hanya_satu);
    println("m.lebih-baru=" + st2.galat.clone());

    // --- webhook ---
    println("w.hmac=" + webhook::hmac_sha256_hex("key",
        "The quick brown fox jumps over the lazy dog"));
    // Kunci 80 byte '6' (0x36): ipad menghasilkan byte
    // 0x00; kunci > 64 byte di-hash dulu (RFC 2104).
    let mut kunci_panjang: String = "";
    let mut i: i64 = 0;
    while i < 80 {
        kunci_panjang.push_str("6");
        i = i + 1;
    }
    println("w.hmac-panjang=" + webhook::hmac_sha256_hex(
        kunci_panjang, "kunci panjang"));
    println("w.hmac-nul=" + webhook::hmac_sha256_hex(
        "666", "bantalan nol"));
    let body: String = "{\"id\":\"pay_123\","
        + "\"event\":\"payment.paid\",\"status\":\"paid\","
        + "\"amount\":150000,\"currency\":\"IDR\","
        + "\"reference\":\"INV-1\"}";
    let tanda: String = webhook::tanda_tangan("rahasia",
        1735689600, body.clone());
    println("w.tanda=" + tanda.clone());
    let v: webhook::HasilVerifikasi = webhook::verifikasi_pada(
        "rahasia", tanda.clone(), body.clone(), 300,
        1735689700);
    println("w.sah=" + bt(v.sah) + " ts="
        + to_string(v.timestamp));
    let v_replay: webhook::HasilVerifikasi =
        webhook::verifikasi_pada("rahasia", tanda.clone(),
            body.clone(), 300, 1735699600);
    println("w.replay=" + bt(v_replay.sah) + " "
        + v_replay.galat.clone());
    let v_salah: webhook::HasilVerifikasi =
        webhook::verifikasi_pada("kunci-lain", tanda.clone(),
            body.clone(), 0, 1735689700);
    println("w.kunci-salah=" + bt(v_salah.sah) + " "
        + v_salah.galat.clone());
    // Rotasi kunci: beberapa v1=, satu cocok.
    let hex_benar: String = tanda.clone()[16..];
    let v_rotasi: webhook::HasilVerifikasi =
        webhook::verifikasi_pada("rahasia",
            "t=1735689600,v1=" + "0000000000000000000000000000000000000000000000000000000000000000"
            + ",v1=" + hex_benar,
            body.clone(), 300, 1735689700);
    println("w.rotasi=" + bt(v_rotasi.sah));
    println("w.header-rusak=" + webhook::verifikasi_pada(
        "rahasia", "bukan-header", body.clone(), 300,
        1735689700).galat);
    println("w.kunci-kosong=" + webhook::verifikasi_pada(
        "", tanda.clone(), body.clone(), 300,
        1735689700).galat);
    let hex_polos: String = webhook::hmac_sha256_hex(
        "rahasia", body.clone());
    println("w.hex=" + bt(webhook::verifikasi_hex(
        "rahasia", "sha256=" + hex_polos, body.clone()).sah));
    let p: webhook::Pembayaran = webhook::urai_pembayaran(body.clone());
    println("w.bayar=" + p.id + " " + p.kejadian + " "
        + to_string(p.jumlah) + " " + p.mata_uang + " "
        + p.referensi + " kunci="
        + webhook::kunci_idempotensi(&p));
    let p_id: webhook::Pembayaran = webhook::urai_pembayaran(
        "{\"data\":{\"id\":\"pay_9\","
        + "\"kejadian\":\"pembayaran.lunas\","
        + "\"status\":\"lunas\",\"jumlah\":5000,"
        + "\"mata_uang\":\"idr\",\"referensi\":\"INV-9\"}}");
    println("w.bayar-id=" + p_id.id + " "
        + to_string(p_id.jumlah) + " " + p_id.mata_uang
        + " galat=[" + p_id.galat + "]");
    println("w.jumlah-nol=" + webhook::urai_pembayaran(
        "{\"id\":\"x\",\"event\":\"e\",\"amount\":0,"
        + "\"currency\":\"IDR\"}").galat);
    println("w.bukan-json=" + webhook::urai_pembayaran(
        "halo").galat);
    let tanda_kini: String = webhook::tanda_tangan(
        "rahasia", time_ms() / 1000, body.clone());
    let tangani: webhook::HasilPembayaran =
        webhook::tangani_pembayaran("rahasia", tanda_kini,
            body.clone(), 300);
    println("w.tangani=" + to_string(tangani.status_http)
        + " " + bt(tangani.sah));
    let tangani_jelek: webhook::HasilPembayaran =
        webhook::tangani_pembayaran("rahasia",
            "t=1,v1=00", body, 300);
    println("w.tangani-jelek="
        + to_string(tangani_jelek.status_http) + " "
        + tangani_jelek.galat.clone());

    // --- metrik + kesehatan ---
    let mut m: metrik::Metrik = metrik::baru();
    m.bantuan("permintaan_total", "Total permintaan HTTP");
    m.counter_label("permintaan_total",
        ["metode", "status"], ["GET", "200"], 3);
    m.counter_label("permintaan_total",
        ["metode", "status"], ["POST", "201"], 1);
    m.counter("permintaan_total", 1);
    m.gauge_taruh("antrean_menunggu", 7);
    m.gauge_tambah("antrean_menunggu", 0 - 2);
    println("metrik.negatif="
        + bt(m.counter("permintaan_total", 0 - 1)));
    println("metrik.nama-jelek=" + bt(m.counter("9jelek", 1)));
    println("metrik.campur-jenis="
        + bt(m.gauge_taruh("permintaan_total", 1)));
    println("metrik.label-ganda=" + bt(m.counter_label(
        "x_total", ["a", "a"], ["1", "2"], 1)));
    println("metrik.ambil=" + to_string(m.ambil(
        "permintaan_total", ["metode", "status"],
        ["GET", "200"])));
    print(metrik::teks_prometheus(&m));
    let mut k: metrik::Kesehatan = metrik::kesehatan_baru();
    println("sehat.kosong=" + bt(k.sehat()));
    k.tambah(metrik::periksa_db_sqlite("basis_data",
        dir.clone() + "/antrean.db"));
    k.tambah(metrik::periksa_berkas("berkas_ada",
        dir.clone() + "/antrean.db"));
    k.tambah(metrik::periksa_env("kunci_env",
        "DZECK_TIDAK_ADA_XYZ"));
    println("sehat.campur=" + bt(k.sehat()));
    println(metrik::json_kesehatan(&k));
    println("sehat.respons-503=" + bt(
        metrik::respons_kesehatan(&k)
            .contains("HTTP/1.1 503")));
    let mut k_sehat: metrik::Kesehatan =
        metrik::kesehatan_baru();
    k_sehat.tambah(metrik::pemeriksaan("manual", true,
        "ok", 1));
    println("sehat.respons-200=" + bt(
        metrik::respons_kesehatan(&k_sehat)
            .contains("HTTP/1.1 200")));

    // --- email unit ---
    println("e.alamat=" + bt(email::alamat_sah(
        "ani+tag@sub.contoh.id")) + "/"
        + bt(email::alamat_sah("ani@contoh")) + "/"
        + bt(email::alamat_sah("ani@@contoh.id")) + "/"
        + bt(email::alamat_sah("ani@contoh.id\r\nBcc: x@y.id"))
        + "/" + bt(email::alamat_sah("ani@localhost")));
    let pesan: email::Pesan = email::Pesan {
        dari: "noreply@contoh.id", ke: ["ani@contoh.id"],
        cc: ["bos@contoh.id"],
        subjek: "Halo Ani — kwitansi é",
        isi_teks: "Baris satu\n.baris titik",
        isi_html: "<p>Halo <b>Ani</b></p>",
        balas_ke: "bantuan@contoh.id"
    };
    print(email::pesan_mentah(&pesan));
    let konfig_kosong: email::Konfig =
        email::konfig_bawaan("", 587);
    println("e.validasi-host="
        + email::validasi(&konfig_kosong, &pesan));
    let mut pesan_injeksi: email::Pesan = pesan.clone();
    pesan_injeksi.subjek = "Halo\r\nBcc: jahat@contoh.id";
    let konfig_ok: email::Konfig =
        email::konfig_bawaan("smtp.contoh.id", 587);
    println("e.validasi-injeksi="
        + email::validasi(&konfig_ok, &pesan_injeksi));
    let dari_env: email::Konfig = email::konfig_dari_env();
    println("e.env=" + dari_env.host + ":"
        + to_string(dari_env.port) + " mode="
        + to_string(dari_env.mode_tls) + " pengguna="
        + dari_env.pengguna);
}
EOF_UNIT
if rantai "$TMP/unit.dzeck" "$TMP/run/unit" \
        >"$TMP/unit.build.log" 2>&1; then
    catat "unit: probe keenam modul terbangun" 0
else
    catat "unit: probe keenam modul terbangun" 1
    tail -n 5 "$TMP/unit.build.log"
fi
mkdir -p "$TMP/unit-db"
DZECK_SMTP_HOST=smtp.contoh.id DZECK_SMTP_PORT=2525 \
DZECK_SMTP_TLS=implisit DZECK_SMTP_PENGGUNA=pengguna-uji \
    timeout 60 "$TMP/run/unit" "$TMP/unit-db" \
    >"$TMP/unit.out" 2>&1
catat "unit: probe jalan exit 0" $?
U="$TMP/unit.out"

# antrean
ada "$U" "q.galat=[]" && ada "$U" "q.jelek=true" &&
    ada "$U" "q.id=1,2,3"
catat "antrean: buka + tambah 3 pekerjaan, path jelek bergalat" $?
ada "$U" "q.tambah-invalid=jenis pekerjaan tidak boleh kosong" &&
    ada "$U" "q.maks-invalid=maks_percobaan minimal 1"
catat "antrean: tambah tidak sah ditolak Indonesia" $?
ada "$U" "q.ambil1=2 prioritas tinggi percobaan=1" &&
    ada "$U" "q.lambat-ada=false galat=[]"
catat "antrean: prioritas tertinggi siap dulu, tertunda tidak diambil" $?
ada "$U" "q.gagal1=menunggu" &&
    ada "$U" "q.ambil-ulang=2 percobaan=2 galat_terakhir=SMTP menolak" &&
    ada "$U" "q.gagal-habis=gagal"
catat "antrean: gagal coba lagi, percobaan habis jadi dead-letter" $?
ada "$U" "q.payload-utuh=true"
catat "antrean: payload | baris-baru kutip unicode utuh" $?
ada "$U" "q.pulihkan-besar=0" && ada "$U" "q.pulihkan-nol=1" &&
    ada "$U" "q.ambil-pulih=1 percobaan=2"
catat "antrean: pulihkan terbengkalai sesuai batas umur" $?
ada "$U" "q.selesai=true" && ada "$U" "q.selesai-ulang=false" &&
    ada "$U" "q.batal=true" && ada "$U" "q.kosong=false galat=[]"
catat "antrean: selesai/batal/kosong berperilaku benar" $?
ada "$U" "q.stat=0/0/1/1/1/3" && ada "$U" "q.jumlah-gagal=1" &&
    ada "$U" "q.jumlah-invalid=-1" &&
    ada "$U" "q.bersihkan=3" &&
    ada "$U" "q.total-sesudah-bersih=0"
catat "antrean: statistik + retensi riwayat" $?

# cache
ada "$U" "c.a=1" && ada "$U" "c.b-tereviksi=false" &&
    ada "$U" "c.a-masih=true" && ada "$U" "c.hit-miss=1/1"
catat "cache: eviksi LRU sesudah ambil menyegarkan posisi" $?
ada "$U" "c.kunci-kosong=false" &&
    ada "$U" "c.ttl-negatif=false" &&
    ada "$U" "c.sisa-ttl-ada=true" &&
    ada "$U" "c.sisa-ttl-selamanya=0"
catat "cache: validasi kunci/TTL + sisa TTL" $?
ada "$U" "c.kedaluwarsa=false" &&
    ada "$U" "c.selamanya-masih=w" &&
    ada "$U" "c.bersihkan=1" && ada "$U" "c.jumlah=1" &&
    ada "$U" "c.hapus=true" && ada "$U" "c.hapus-lagi=false"
catat "cache: TTL kedaluwarsa, tanpa-TTL awet, bersih/hapus" $?

# migrasi
ada "$U" "m.terapkan=true 0->2 [1,2]" &&
    ada "$U" "m.ulang=true diterapkan=0" &&
    ada "$U" "m.status=2 tertunda=0 galat=[]"
catat "migrasi: terapkan berurutan + ulang no-op + status" $?
mengandung "$U" "m.checksum=false migrasi versi 1" &&
    mengandung "$U" "checksum tidak cocok"
catat "migrasi: isi migrasi lama berubah ditolak checksum" $?
ada "$U" "m.acak=versi migrasi harus unik dan menaik ketat: versi 2 sesudah 2"
catat "migrasi: daftar tidak menaik ditolak" $?
ada "$U" "m.rusak=false akhir=0" &&
    mengandung "$U" "transaksinya dibatalkan" &&
    ada "$U" "m.tabel-b=[]" && ada "$U" "m.versi-m3=0"
catat "migrasi: SQL gagal rollback total, versi tidak tercatat" $?
ada "$U" "m.turun-terhenti=false akhir=3" &&
    mengandung "$U" "tidak punya SQL turun" &&
    ada "$U" "m.turun=true 3->1 [3,2]"
catat "migrasi: turunkan ke target, berhenti jujur tanpa SQL turun" $?
mengandung "$U" "m.lebih-baru=basis data punya migrasi versi 2"
catat "migrasi: basis data lebih baru dari kode ditolak" $?

# webhook (vektor dihitung Python di bawah juga)
ada "$U" "w.hmac=f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8"
catat "webhook: HMAC-SHA256 vektor baku cocok" $?
python3 - "$U" <<'PY'
import hmac, hashlib, sys
out = open(sys.argv[1]).read()
panjang = hmac.new(b"6" * 80, b"kunci panjang",
                   hashlib.sha256).hexdigest()
nul = hmac.new(b"666", b"bantalan nol",
               hashlib.sha256).hexdigest()
body = (b'{"id":"pay_123","event":"payment.paid",'
        b'"status":"paid","amount":150000,'
        b'"currency":"IDR","reference":"INV-1"}')
tanda = "t=1735689600,v1=" + hmac.new(
    b"rahasia", b"1735689600." + body,
    hashlib.sha256).hexdigest()
ok = ("w.hmac-panjang=" + panjang) in out \
    and ("w.hmac-nul=" + nul) in out \
    and ("w.tanda=" + tanda) in out
sys.exit(0 if ok else 1)
PY
catat "webhook: HMAC kunci panjang/ipad-NUL/tanda tangan cocok Python" $?
ada "$U" "w.sah=true ts=1735689600" &&
    mengandung "$U" "w.replay=false timestamp webhook di luar toleransi" &&
    ada "$U" "w.kunci-salah=false tanda tangan webhook tidak cocok" &&
    ada "$U" "w.rotasi=true"
catat "webhook: verifikasi sah/replay/kunci salah/rotasi v1 ganda" $?
mengandung "$U" "w.header-rusak=header tanda tangan webhook tidak punya timestamp" &&
    mengandung "$U" "w.kunci-kosong=kunci rahasia webhook kosong" &&
    ada "$U" "w.hex=true"
catat "webhook: header rusak/kunci kosong ditolak, skema hex jalan" $?
ada "$U" "w.bayar=pay_123 payment.paid 150000 IDR INV-1 kunci=webhook:pay_123:payment.paid:paid" &&
    ada "$U" "w.bayar-id=pay_9 5000 IDR galat=[]"
catat "webhook: urai pembayaran Inggris/Indonesia + bungkus data" $?
mengandung "$U" "w.jumlah-nol=jumlah pembayaran harus bilangan bulat positif" &&
    ada "$U" "w.bukan-json=body webhook bukan JSON yang sah" &&
    ada "$U" "w.tangani=200 true" &&
    mengandung "$U" "w.tangani-jelek=400"
catat "webhook: payload jelek 422-jalur, tanda tangan jelek 400" $?

# metrik + kesehatan
ada "$U" "metrik.negatif=false" &&
    ada "$U" "metrik.nama-jelek=false" &&
    ada "$U" "metrik.campur-jenis=false" &&
    ada "$U" "metrik.label-ganda=false" &&
    ada "$U" "metrik.ambil=3"
catat "metrik: delta negatif/nama/beda jenis/label ganda ditolak" $?
ada "$U" "# HELP permintaan_total Total permintaan HTTP" &&
    ada "$U" "# TYPE permintaan_total counter" &&
    ada "$U" 'permintaan_total{metode="GET",status="200"} 3' &&
    ada "$U" 'permintaan_total{metode="POST",status="201"} 1' &&
    ada "$U" "permintaan_total 1" &&
    ada "$U" "# TYPE antrean_menunggu gauge" &&
    ada "$U" "antrean_menunggu 5"
catat "metrik: format eksposisi Prometheus persis" $?
ada "$U" "sehat.kosong=false" && ada "$U" "sehat.campur=false" &&
    mengandung "$U" '"status":"tidak_sehat"' &&
    mengandung "$U" '"nama":"basis_data","status":"sehat"' &&
    ada "$U" "sehat.respons-503=true" &&
    ada "$U" "sehat.respons-200=true"
catat "kesehatan: JSON per pemeriksaan + 200/503" $?

# email unit
ada "$U" "e.alamat=true/false/false/false/true" &&
    mengandung "$U" "Subject: =?UTF-8?B?" &&
    mengandung "$U" "Content-Type: multipart/alternative" &&
    mengandung "$U" "Cc: bos@contoh.id" &&
    mengandung "$U" "Reply-To: bantuan@contoh.id"
catat "email: validasi alamat + MIME multipart + subjek RFC2047" $?
mengandung "$U" "e.validasi-host=host SMTP kosong" &&
    mengandung "$U" "e.validasi-injeksi=subjek email tidak boleh mengandung baris baru" &&
    ada "$U" "e.env=smtp.contoh.id:2525 mode=2 pengguna=pengguna-uji"
catat "email: validasi konfig/injeksi header + konfig dari env" $?

# --- 4. Klien SMTP DZECK lawan server Python lokal -----------------------
cat >"$TMP/kirim-email.dzeck" <<'EOF_KIRIM'
use stdlib::email;

fn main() {
    let a: Vec<String> = args();
    // args: port mode pengguna sandi verifikasi penerima2
    let mut konfig: email::Konfig = email::konfig_bawaan(
        "127.0.0.1", parse_i64(a[1].clone()).unwrap_or(0));
    if a[2] == "starttls" {
        konfig.mode_tls = email::mode_starttls();
    } else if a[2] == "implisit" {
        konfig.mode_tls = email::mode_implisit();
    }
    konfig.pengguna = a[3].clone();
    konfig.kata_sandi = a[4].clone();
    konfig.verifikasi_tls = a[5] == "ya";
    konfig.batas_detik = 10;
    let pesan: email::Pesan = email::Pesan {
        dari: "noreply@contoh.id",
        ke: ["ani@contoh.id", a[6].clone()],
        cc: ["bos@contoh.id"],
        subjek: "Kwitansi pembayaran é — INV-1",
        isi_teks: "Halo Ani,\npembayaran diterima.\n.baris titik",
        isi_html: "<p>Halo Ani, pembayaran <b>diterima</b>.</p>",
        balas_ke: "bantuan@contoh.id"
    };
    let hasil: email::Hasil = email::kirim(&konfig, &pesan);
    println("terkirim=" + to_string(hasil.terkirim));
    println("kode=" + to_string(hasil.kode));
    println("galat=" + hasil.galat);
}
EOF_KIRIM
if rantai "$TMP/kirim-email.dzeck" "$TMP/run/kirim-email" \
        >"$TMP/kirim.build.log" 2>&1; then
    catat "email: klien SMTP uji terbangun" 0
else
    catat "email: klien SMTP uji terbangun" 1
    tail -n 5 "$TMP/kirim.build.log"
fi

# Server SMTP Python: satu koneksi per skenario.
# argv: mode port berkas_siap berkas_transkrip berkas_data
#       berkas_auth sertifikat kunci
# mode: plain | login | tolak-rcpt | starttls | implisit
#       | tanpa-starttls | sandi-salah
cat >"$TMP/smtp_server.py" <<'EOF_PY'
import base64, socket, ssl, sys

mode, port = sys.argv[1], int(sys.argv[2])
siap, f_transkrip, f_data, f_auth = sys.argv[3:7]
sertifikat, kunci = sys.argv[7], sys.argv[8]
transkrip = []
data_mentah = b""
auth = []

def catat(baris):
    transkrip.append(baris)

srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", port))
srv.listen(1)
srv.settimeout(25)
open(siap, "w").write("siap")
conn, _ = srv.accept()
conn.settimeout(15)

def bungkus_tls(c):
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(sertifikat, kunci)
    return ctx.wrap_socket(c, server_side=True)

if mode == "implisit":
    conn = bungkus_tls(conn)
berkas = conn.makefile("rb")

def kirim(teks):
    catat("S: " + teks)
    conn.sendall((teks + "\r\n").encode())

def baca():
    baris = berkas.readline()
    if not baris:
        raise EOFError
    teks = baris.decode("utf-8", "replace").rstrip("\r\n")
    catat("C: " + teks)
    return teks

try:
    kirim("220 localhost SMTP uji DZECK")
    while True:
        baris = baca()
        atas = baris.upper()
        if atas.startswith("EHLO") or atas.startswith("HELO"):
            ekstensi = ["250-localhost menyapa"]
            if mode == "login":
                ekstensi.append("250-AUTH LOGIN")
            elif mode != "tanpa-starttls":
                ekstensi.append("250-AUTH PLAIN LOGIN")
            if mode in ("starttls",):
                ekstensi.append("250-STARTTLS")
            ekstensi.append("250 SIZE 1048576")
            for e in ekstensi:
                kirim(e)
        elif atas == "STARTTLS":
            kirim("220 2.0.0 siap TLS")
            conn = bungkus_tls(conn)
            berkas = conn.makefile("rb")
            catat("S: [TLS aktif]")
        elif atas.startswith("AUTH PLAIN"):
            bagian = baris.split(" ", 2)
            if len(bagian) < 3:
                kirim("334 ")
                b64 = baca()
            else:
                b64 = bagian[2]
            mentah = base64.b64decode(b64)
            potong = mentah.split(b"\x00")
            auth.append(potong[1].decode() + ":" +
                        potong[2].decode())
            if mode == "sandi-salah":
                kirim("535 5.7.8 kredensial tidak sah")
            else:
                kirim("235 2.7.0 masuk diterima")
        elif atas.startswith("AUTH LOGIN"):
            kirim("334 VXNlcm5hbWU6")
            pengguna = base64.b64decode(baca()).decode()
            kirim("334 UGFzc3dvcmQ6")
            sandi = base64.b64decode(baca()).decode()
            auth.append(pengguna + ":" + sandi)
            kirim("235 2.7.0 masuk diterima")
        elif atas.startswith("MAIL FROM:"):
            kirim("250 2.1.0 pengirim ok")
        elif atas.startswith("RCPT TO:"):
            if mode == "tolak-rcpt" and "ditolak@" in baris:
                kirim("550 5.1.1 penerima tidak dikenal")
            else:
                kirim("250 2.1.5 penerima ok")
        elif atas == "DATA":
            kirim("354 akhiri dengan <CRLF>.<CRLF>")
            mentah = b""
            while not mentah.endswith(b"\r\n.\r\n"):
                potong = berkas.readline()
                if not potong:
                    raise EOFError
                mentah += potong
            data_mentah = mentah[:-5] + b"\r\n"
            catat("C: [DATA " + str(len(data_mentah)) + " byte]")
            kirim("250 2.0.0 email diterima untuk diantrekan")
        elif atas == "QUIT":
            kirim("221 2.0.0 sampai jumpa")
            break
        elif atas == "RSET":
            kirim("250 2.0.0 ok")
        else:
            kirim("502 5.5.2 perintah tidak dikenal")
except Exception as e:
    catat("GALAT SERVER: " + repr(e))
finally:
    open(f_transkrip, "w").write("\n".join(transkrip) + "\n")
    open(f_data, "wb").write(data_mentah)
    open(f_auth, "w").write("\n".join(auth) + ("\n" if auth else ""))
    try:
        conn.close()
    except Exception:
        pass
    srv.close()
EOF_PY

openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$TMP/smtp-kunci.pem" -out "$TMP/smtp-sertifikat.pem" \
    -days 1 -subj "/CN=localhost" \
    -addext "subjectAltName=IP:127.0.0.1,DNS:localhost" \
    >"$TMP/openssl.log" 2>&1
catat "email: sertifikat TLS uji self-signed dibuat openssl" $?

# jalankan_smtp <mode-server> <mode-klien> <pengguna> <sandi>
#               <verifikasi ya|tidak> <penerima2> <label>
jalankan_smtp() {
    rm -f "$TMP/smtp.siap" "$TMP/smtp.transkrip" \
        "$TMP/smtp.data" "$TMP/smtp.auth"
    python3 "$TMP/smtp_server.py" "$1" "$PORT_SMTP" \
        "$TMP/smtp.siap" "$TMP/smtp.transkrip" \
        "$TMP/smtp.data" "$TMP/smtp.auth" \
        "$TMP/smtp-sertifikat.pem" "$TMP/smtp-kunci.pem" \
        >"$TMP/smtp-server.log" 2>&1 &
    PID_SMTP=$!
    i=0
    while [ ! -f "$TMP/smtp.siap" ] && [ $i -lt 60 ]; do
        i=$((i + 1))
        sleep 0.25
    done
    timeout 30 "$TMP/run/kirim-email" "$PORT_SMTP" "$2" \
        "$3" "$4" "$5" "$6" >"$TMP/smtp-klien.out" 2>&1
    wait "$PID_SMTP" 2>/dev/null || true
    PID_SMTP=""
}

# Periksa email tertangkap: subjek/teks/html/penerima.
periksa_email() {
    python3 - "$TMP/smtp.data" <<'PY'
import email, sys
from email import policy
pesan = email.message_from_binary_file(
    open(sys.argv[1], "rb"), policy=policy.default)
ok = str(pesan["Subject"]) == "Kwitansi pembayaran é — INV-1" \
    and "ani@contoh.id" in str(pesan["To"]) \
    and "budi@contoh.id" in str(pesan["To"]) \
    and str(pesan["Cc"]) == "bos@contoh.id" \
    and str(pesan["Reply-To"]) == "bantuan@contoh.id" \
    and str(pesan["From"]) == "noreply@contoh.id"
teks = pesan.get_body(("plain",)).get_content()
html = pesan.get_body(("html",)).get_content()
ok = ok and "pembayaran diterima." in teks \
    and ".baris titik" in teks \
    and "<b>diterima</b>" in html
sys.exit(0 if ok else 1)
PY
}

jalankan_smtp plain polos pengguna-uji sandi-rahasia tidak \
    budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=true" &&
   ada "$TMP/smtp-klien.out" "kode=250" &&
   ada "$TMP/smtp.auth" "pengguna-uji:sandi-rahasia" &&
   mengandung "$TMP/smtp.transkrip" "C: AUTH PLAIN" &&
   mengandung "$TMP/smtp.transkrip" \
       "C: MAIL FROM:<noreply@contoh.id>" &&
   periksa_email; then
    catat "email SMTP polos+AUTH PLAIN: terkirim, MIME/subjek/penerima utuh" 0
else
    catat "email SMTP polos+AUTH PLAIN" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp login polos pengguna-uji sandi-rahasia tidak \
    budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=true" &&
   ada "$TMP/smtp.auth" "pengguna-uji:sandi-rahasia" &&
   mengandung "$TMP/smtp.transkrip" "C: AUTH LOGIN" &&
   periksa_email; then
    catat "email SMTP AUTH LOGIN (server tanpa PLAIN): terkirim" 0
else
    catat "email SMTP AUTH LOGIN" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp tolak-rcpt polos pengguna-uji sandi-rahasia \
    tidak ditolak@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=false" &&
   ada "$TMP/smtp-klien.out" "kode=550" &&
   mengandung "$TMP/smtp-klien.out" \
       "menolak penerima ditolak@contoh.id" &&
   [ ! -s "$TMP/smtp.data" ]; then
    catat "email SMTP penerima ditolak 550: batal, galat menyebut penerima" 0
else
    catat "email SMTP penerima ditolak 550" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp starttls starttls pengguna-uji sandi-rahasia \
    tidak budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=true" &&
   mengandung "$TMP/smtp.transkrip" "C: STARTTLS" &&
   mengandung "$TMP/smtp.transkrip" "[TLS aktif]" &&
   ada "$TMP/smtp.auth" "pengguna-uji:sandi-rahasia" &&
   periksa_email; then
    catat "email SMTP STARTTLS: naik TLS, AUTH+DATA di dalam TLS" 0
else
    catat "email SMTP STARTTLS" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp implisit implisit pengguna-uji sandi-rahasia \
    tidak budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=true" &&
   ada "$TMP/smtp.auth" "pengguna-uji:sandi-rahasia" &&
   periksa_email; then
    catat "email SMTP TLS implisit: terkirim" 0
else
    catat "email SMTP TLS implisit" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp tanpa-starttls starttls pengguna-uji \
    sandi-rahasia tidak budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=false" &&
   mengandung "$TMP/smtp-klien.out" \
       "tidak menawarkan STARTTLS" &&
   [ ! -s "$TMP/smtp.data" ] &&
   [ ! -s "$TMP/smtp.auth" ]; then
    catat "email STARTTLS diminta tapi tidak ditawarkan: menolak kirim polos" 0
else
    catat "email STARTTLS tidak ditawarkan" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

jalankan_smtp sandi-salah polos pengguna-uji sandi-salah \
    tidak budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=false" &&
   ada "$TMP/smtp-klien.out" "kode=535" &&
   mengandung "$TMP/smtp-klien.out" "masuk (AUTH)"; then
    catat "email SMTP kata sandi salah 535: galat AUTH Indonesia" 0
else
    catat "email SMTP kata sandi salah" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

# Verifikasi menyala melawan sertifikat self-signed harus
# gagal (bukti verifikasi benar-benar jalan).
jalankan_smtp starttls starttls pengguna-uji sandi-rahasia \
    ya budi@contoh.id
if ada "$TMP/smtp-klien.out" "terkirim=false" &&
   mengandung "$TMP/smtp-klien.out" "TLS" &&
   [ ! -s "$TMP/smtp.data" ]; then
    catat "email TLS verifikasi menyala: self-signed ditolak" 0
else
    catat "email TLS verifikasi self-signed ditolak" 1
    cat "$TMP/smtp-klien.out" "$TMP/smtp.transkrip" 2>/dev/null
fi

# Tidak ada server di port: galat sambung yang jelas.
timeout 30 "$TMP/run/kirim-email" "$PORT_SMTP" polos "" "" \
    tidak budi@contoh.id >"$TMP/smtp-refused.out" 2>&1
if ada "$TMP/smtp-refused.out" "terkirim=false" &&
   mengandung "$TMP/smtp-refused.out" \
       "tidak bisa menyambung ke server SMTP"; then
    catat "email SMTP koneksi ditolak: galat Indonesia jelas" 0
else
    catat "email SMTP koneksi ditolak" 1
    cat "$TMP/smtp-refused.out" 2>/dev/null
fi

# --- 5. Integrasi HTTP: webhook -> antrean, /metrics, /healthz ---------
cat >"$TMP/server-uji.dzeck" <<'EOF_SERVER'
use stdlib::antrean;
use stdlib::http;
use stdlib::metrik;
use stdlib::webhook;

fn db_path() -> String {
    return env_var("UJI_DB").unwrap_or("uji.db");
}

fn handler(request: String) -> String {
    let req: http::Permintaan = http::parse(&request);
    if req.method == "POST"
            && req.path == "/webhook/pembayaran" {
        let kunci: String = env_var("WEBHOOK_KUNCI_UJI")
            .unwrap_or("");
        let tanda: String =
            http::header(&req, "x-tanda-tangan");
        let hasil: webhook::HasilPembayaran =
            webhook::tangani_pembayaran(kunci, tanda,
                req.body.clone(), 300);
        if hasil.status_http == 200 {
            let q: antrean::Antrean =
                antrean::buka(db_path());
            antrean::tambah(&q, "proses_pembayaran",
                hasil.pembayaran.id.clone(), 0, 0, 3);
        }
        return hasil.respons.clone();
    }
    if req.path == "/metrics" {
        let q: antrean::Antrean = antrean::buka(db_path());
        let stat: antrean::Statistik =
            antrean::statistik(&q);
        let mut m: metrik::Metrik = metrik::baru();
        m.bantuan("antrean_menunggu",
            "Pekerjaan menunggu di antrean");
        m.gauge_taruh("antrean_menunggu",
            stat.jumlah_menunggu);
        return metrik::respons_metrik(&m);
    }
    if req.path == "/healthz" {
        let mut k: metrik::Kesehatan =
            metrik::kesehatan_baru();
        k.tambah(metrik::periksa_db_sqlite("basis_data",
            db_path()));
        return metrik::respons_kesehatan(&k);
    }
    return http::respon_json(404,
        "{\"error\":\"rute tidak ditemukan\"}");
}

fn main() {
    let port: i64 = parse_i64(args()[1].clone())
        .unwrap_or(18252);
    http_serve(port, handler);
}
EOF_SERVER
if rantai "$TMP/server-uji.dzeck" "$TMP/run/server-uji" \
        >"$TMP/server.build.log" 2>&1; then
    catat "integrasi: server webhook/metrik/health terbangun" 0
else
    catat "integrasi: server webhook/metrik/health terbangun" 1
    tail -n 5 "$TMP/server.build.log"
fi

UJI_DB="$TMP/http.db" WEBHOOK_KUNCI_UJI=kunci-uji-webhook \
    "$TMP/run/server-uji" "$PORT_HTTP" \
    >"$TMP/http-server.log" 2>&1 &
PID_HTTP=$!
i=0
while [ $i -lt 60 ]; do
    if curl -m 2 -sf "http://127.0.0.1:$PORT_HTTP/healthz" \
            >"$TMP/healthz.json" 2>/dev/null; then
        break
    fi
    i=$((i + 1))
    sleep 0.25
done
if mengandung "$TMP/healthz.json" '"status":"sehat"' &&
   mengandung "$TMP/healthz.json" '"nama":"basis_data"'; then
    catat "integrasi HTTP GET /healthz -> 200 sehat JSON" 0
else
    catat "integrasi HTTP GET /healthz" 1
    cat "$TMP/healthz.json" "$TMP/http-server.log" 2>/dev/null
fi

BODY='{"id":"pay_http","event":"payment.paid","status":"paid","amount":75000,"currency":"IDR","reference":"INV-HTTP"}'
TANDA="$(python3 -c "
import hmac, hashlib, time
body = b'$BODY'
ts = int(time.time())
print('t=%d,v1=%s' % (ts, hmac.new(b'kunci-uji-webhook',
    str(ts).encode() + b'.' + body, hashlib.sha256).hexdigest()))
")"
KODE="$(curl -m 5 -s -o "$TMP/webhook.json" -w '%{http_code}' \
    -X POST -H 'Content-Type: application/json' \
    -H "X-Tanda-Tangan: $TANDA" --data-binary "$BODY" \
    "http://127.0.0.1:$PORT_HTTP/webhook/pembayaran")"
if [ "$KODE" = "200" ] &&
   mengandung "$TMP/webhook.json" '"status":"ok"' &&
   mengandung "$TMP/webhook.json" '"id":"pay_http"'; then
    catat "integrasi HTTP webhook bertanda tangan Python -> 200 ok" 0
else
    catat "integrasi HTTP webhook bertanda tangan (dapat $KODE)" 1
    cat "$TMP/webhook.json" 2>/dev/null
fi

KODE="$(curl -m 5 -s -o "$TMP/webhook-jelek.json" \
    -w '%{http_code}' -X POST \
    -H 'Content-Type: application/json' \
    -H 'X-Tanda-Tangan: t=1,v1=00' --data-binary "$BODY" \
    "http://127.0.0.1:$PORT_HTTP/webhook/pembayaran")"
if [ "$KODE" = "400" ] &&
   mengandung "$TMP/webhook-jelek.json" '"status":"galat"'; then
    catat "integrasi HTTP webhook tanda tangan palsu -> 400" 0
else
    catat "integrasi HTTP webhook palsu 400 (dapat $KODE)" 1
    cat "$TMP/webhook-jelek.json" 2>/dev/null
fi

if curl -m 5 -sf "http://127.0.0.1:$PORT_HTTP/metrics" \
        >"$TMP/metrics.txt" 2>/dev/null &&
   ada "$TMP/metrics.txt" "# TYPE antrean_menunggu gauge" &&
   ada "$TMP/metrics.txt" "antrean_menunggu 1"; then
    catat "integrasi HTTP /metrics: pekerjaan webhook masuk antrean (gauge 1)" 0
else
    catat "integrasi HTTP /metrics gauge antrean" 1
    cat "$TMP/metrics.txt" 2>/dev/null
fi
kill "$PID_HTTP" 2>/dev/null || true
wait "$PID_HTTP" 2>/dev/null || true
PID_HTTP=""

echo "RINGKASAN PRODUKSI2: $LULUS/$TOTAL lulus (antrean/cache/email SMTP lokal/webhook HMAC/metrik/migrasi, rantai DZECK tanpa cc)"
if [ "$LULUS" -ne "$TOTAL" ]; then
    exit 1
fi
exit 0
