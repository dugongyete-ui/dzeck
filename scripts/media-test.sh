#!/bin/sh
# Tes batch media/kompresi DZECK (fase 35): stdlib/png.dzeck
# (encoder 8 bit + decoder color type 0/2/3/4/6, bit depth
# 1/2/4/8/16, tRNS, Adam7) dan stdlib/arsip.dzeck (CRC32,
# Adler-32, DEFLATE inflate stored/fixed/dynamic + encoder
# fixed-Huffman LZ77, zlib, gzip multi-member, tar ustar/
# pax/GNU-longname, zip store/deflate + data descriptor).
#
# Dua arah lawan Python (stdlib saja): berkas yang dibuat
# Python zlib/gzip/zipfile/tarfile + PNG rakitan struct/zlib
# dibaca DZECK, dan keluaran DZECK dibaca Python. Ditambah
# round-trip internal dan galat Indonesia untuk data rusak.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/: bibit mengompilasi compiler generasi-1 dari
# selfhost/dzeckc.dzeck, sesudah itu generasi-1 yang
# mengompilasi program tes dan contoh examples/media.dzeck.
#
# Keluar non-nol bila ada satu pun yang gagal.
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
# ada <berkas> <baris persis>
ada() {
    grep -qxF "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/data"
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

# --- Probe DZECK -------------------------------------------------
cat >"$TMP/probe.dzeck" <<'EOF_PROBE'
use stdlib::png;
use stdlib::arsip;
use stdlib::bytes;

fn bool_teks(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn acak(n: i64, benih: i64) -> bytes::Bytes {
    let mut b: bytes::Bytes = bytes::baru();
    let mut x: i64 = benih;
    let mut i: i64 = 0;
    while i < n {
        x = (x * 1103515245 + 12345) % 2147483648;
        b.push((x / 65536) % 256);
        i = i + 1;
    }
    return b;
}

fn berulang(n: i64) -> bytes::Bytes {
    let pola: String = "DZECK murni tanpa libz! ";
    let mut b: bytes::Bytes = bytes::baru();
    while b.panjang() < n {
        b.push_string(&pola);
    }
    b.potong_len(n);
    return b;
}

fn baca_berkas(dir: String, nama: String) -> bytes::Bytes {
    let hasil: bytes::Hasil =
        bytes::baca_berkas(dir.clone() + "/" + nama.clone());
    if hasil.galat != "" {
        println("baca." + nama.clone() + ".galat=" + hasil.galat.clone());
    }
    return hasil.data.salin();
}

// Dekode zlib/gzip berkas fixture, tulis hasil .out.
fn uji_zlib(dir: String, nama: String) {
    let data: bytes::Bytes = baca_berkas(dir.clone(), nama.clone());
    let hasil: bytes::Hasil = arsip::zlib_decode(&data);
    println(nama.clone() + ".galat=[" + hasil.galat.clone() + "]");
    hasil.data.tulis_ke_berkas(dir.clone() + "/" + nama.clone() + ".out");
}

fn uji_gzip(dir: String, nama: String) {
    let data: bytes::Bytes = baca_berkas(dir.clone(), nama.clone());
    let hasil: bytes::Hasil = arsip::gzip_decode(&data);
    println(nama.clone() + ".galat=[" + hasil.galat.clone() + "]");
    hasil.data.tulis_ke_berkas(dir.clone() + "/" + nama.clone() + ".out");
}

fn uji_png(dir: String, nama: String) {
    let data: bytes::Bytes = baca_berkas(dir.clone(), nama.clone());
    let hasil: png::HasilGambar = png::baca(&data);
    println(nama.clone() + ".galat=[" + hasil.galat.clone() + "]");
    println(nama.clone() + ".meta=" + to_string(hasil.gambar.lebar)
        + "x" + to_string(hasil.gambar.tinggi)
        + "x" + to_string(hasil.gambar.kanal));
    hasil.gambar.piksel.tulis_ke_berkas(
        dir.clone() + "/" + nama.clone() + ".out");
}

fn uji_zip(dir: String, nama: String) {
    let data: bytes::Bytes = baca_berkas(dir.clone(), nama.clone());
    let hasil: arsip::HasilZip = arsip::zip_baca(&data);
    println(nama.clone() + ".galat=[" + hasil.galat.clone() + "]");
    println(nama.clone() + ".jumlah=" + to_string(hasil.jumlah()));
    let mut i: i64 = 0;
    while i < hasil.jumlah() {
        println(nama.clone() + ".entri" + to_string(i) + "="
            + hasil.nama[i].clone() + "|"
            + to_string(hasil.metode[i]) + "|"
            + to_string(hasil.isi[i].panjang()));
        hasil.data_ke(i).tulis_ke_berkas(
            dir.clone() + "/" + nama.clone() + "." + to_string(i) + ".out");
        i = i + 1;
    }
}

fn uji_tar(dir: String, nama: String) {
    let data: bytes::Bytes = baca_berkas(dir.clone(), nama.clone());
    let hasil: arsip::HasilTar = arsip::tar_baca(&data);
    println(nama.clone() + ".galat=[" + hasil.galat.clone() + "]");
    println(nama.clone() + ".jumlah=" + to_string(hasil.jumlah()));
    let mut i: i64 = 0;
    while i < hasil.jumlah() {
        println(nama.clone() + ".entri" + to_string(i) + "="
            + hasil.nama[i].clone() + "|"
            + to_string(hasil.direktori[i]) + "|"
            + to_string(hasil.isi[i].panjang()));
        hasil.data_ke(i).tulis_ke_berkas(
            dir.clone() + "/" + nama.clone() + "." + to_string(i) + ".out");
        i = i + 1;
    }
}

fn main() {
    let argumen: Vec<String> = args();
    let dir: String = argumen[1].clone();

    // --- Vektor CRC32/Adler-32 -------------------------------
    let sembilan: String = "123456789";
    println("crc32.123456789="
        + to_string(arsip::crc32_teks(&sembilan)));
    let wiki: String = "Wikipedia";
    let wiki_b: bytes::Bytes = bytes::dari_string(&wiki);
    println("adler32.wikipedia="
        + to_string(arsip::adler32(&wiki_b)));

    // --- Round-trip DEFLATE/zlib/gzip internal ----------------
    let kosong: bytes::Bytes = bytes::baru();
    let z_kosong: bytes::Bytes = arsip::zlib_encode(&kosong);
    let b_kosong: bytes::Hasil = arsip::zlib_decode(&z_kosong);
    println("zlib.kosong=" + bool_teks(
        b_kosong.galat == "" && b_kosong.data.panjang() == 0));
    let satu: bytes::Bytes = bytes::ulangi(200, 1);
    let d_satu: bytes::Bytes = arsip::deflate(&satu);
    let i_satu: bytes::Hasil = arsip::inflate(&d_satu);
    println("deflate.satu=" + bool_teks(
        i_satu.galat == "" && i_satu.data.sama(&satu)));
    let acak_besar: bytes::Bytes = acak(70000, 42);
    let d_acak: bytes::Bytes = arsip::deflate(&acak_besar);
    let i_acak: bytes::Hasil = arsip::inflate(&d_acak);
    println("deflate.acak70000=" + bool_teks(
        i_acak.galat == "" && i_acak.data.sama(&acak_besar)));
    println("deflate.acak_tidak_membengkak=" + bool_teks(
        d_acak.panjang() <= 70000 + 15));
    let ulang: bytes::Bytes = berulang(50000);
    let d_ulang: bytes::Bytes = arsip::deflate(&ulang);
    let i_ulang: bytes::Hasil = arsip::inflate(&d_ulang);
    println("deflate.berulang=" + bool_teks(
        i_ulang.galat == "" && i_ulang.data.sama(&ulang)));
    println("deflate.berulang_kompresi=" + to_string(
        d_ulang.panjang()));
    let d_stored: bytes::Bytes = arsip::deflate_stored(&ulang);
    let i_stored: bytes::Hasil = arsip::inflate(&d_stored);
    println("deflate.stored=" + bool_teks(
        i_stored.galat == "" && i_stored.data.sama(&ulang)));
    let batas: bytes::Hasil =
        arsip::inflate_dengan_batas(&d_ulang, 1000);
    println("inflate.batas_galat=" + batas.galat.clone());
    // Jarak salin maksimum: pola di awal diulang sesudah
    // 32768 byte pengisi.
    let mut jauh: bytes::Bytes = berulang(100);
    let pengisi: bytes::Bytes = acak(32668, 7);
    jauh.push_bytes(&pengisi);
    let ekor: bytes::Bytes = berulang(100);
    jauh.push_bytes(&ekor);
    let d_jauh: bytes::Bytes = arsip::deflate(&jauh);
    let i_jauh: bytes::Hasil = arsip::inflate(&d_jauh);
    println("deflate.jarak_jauh=" + bool_teks(
        i_jauh.galat == "" && i_jauh.data.sama(&jauh)));

    // --- Galat internal ---------------------------------------
    let mut z_rusak: bytes::Bytes =
        arsip::zlib_encode(&ulang).salin();
    let ujung: i64 = z_rusak.panjang() - 1;
    z_rusak.taruh(ujung, (z_rusak.ambil(ujung) + 1) % 256);
    println("zlib.adler_rusak="
        + arsip::zlib_decode(&z_rusak).galat.clone());
    let gz: bytes::Hasil = arsip::gzip_encode(&ulang, "x.txt");
    let mut gz_rusak: bytes::Bytes = gz.data.salin();
    gz_rusak.taruh(20, (gz_rusak.ambil(20) + 1) % 256);
    let gz_hasil: bytes::Hasil = arsip::gzip_decode(&gz_rusak);
    println("gzip.rusak_ada_galat=" + bool_teks(
        gz_hasil.galat != ""));
    let bukan: String = "bukan gzip sama sekali........";
    let bukan_b: bytes::Bytes = bytes::dari_string(&bukan);
    println("gzip.bukan=" + arsip::gzip_decode(&bukan_b).galat.clone());
    let mut tar_jahat: arsip::PembuatTar = arsip::tar_pembuat();
    println("tar.tambah_jahat_ditolak=" + bool_teks(
        !tar_jahat.tambah_teks("../jahat.txt", "x")));
    let mut zip_jahat: arsip::PembuatZip = arsip::zip_pembuat();
    println("zip.tambah_absolut_ditolak=" + bool_teks(
        !zip_jahat.tambah_teks("/etc/passwd", "x")));
    let piksel_salah: bytes::Bytes = bytes::ulangi(0, 5);
    println("png.buat_ukuran_salah="
        + png::buat(2, 2, 3, &piksel_salah).galat.clone());
    println("png.buat_kanal_salah="
        + png::buat(1, 1, 5, &piksel_salah).galat.clone());

    // --- PNG round-trip semua kanal ---------------------------
    let mut kanal: i64 = 1;
    while kanal <= 4 {
        let mut piksel: bytes::Bytes = bytes::baru();
        let mut i: i64 = 0;
        while i < 13 * 7 * kanal {
            piksel.push((i * 37 + kanal * 11) % 256);
            i = i + 1;
        }
        let hasil: bytes::Hasil = png::buat(13, 7, kanal, &piksel);
        let baca: png::HasilGambar = png::baca(&hasil.data);
        println("png.kanal" + to_string(kanal) + "=" + bool_teks(
            hasil.galat == "" && baca.galat == ""
            && baca.gambar.kanal == kanal
            && baca.gambar.piksel.sama(&piksel)));
        kanal = kanal + 1;
    }

    // --- Keluaran DZECK untuk dibaca Python -------------------
    let mut rgba: bytes::Bytes = bytes::baru();
    let mut y: i64 = 0;
    while y < 24 {
        let mut x: i64 = 0;
        while x < 32 {
            rgba.push(x * 8);
            rgba.push(y * 10);
            rgba.push((x + y) * 4);
            rgba.push(255 - x * 4);
            x = x + 1;
        }
        y = y + 1;
    }
    rgba.tulis_ke_berkas(dir.clone() + "/dz-rgba.expected");
    let dz_png: bytes::Hasil = png::buat(32, 24, 4, &rgba);
    dz_png.data.tulis_ke_berkas(dir.clone() + "/dz.png");
    println("dz.png.galat=[" + dz_png.galat.clone() + "]");
    let abu: bytes::Bytes = acak(17 * 5, 99);
    abu.tulis_ke_berkas(dir.clone() + "/dz-abu.expected");
    png::buat(17, 5, 1, &abu).data.tulis_ke_berkas(
        dir.clone() + "/dz-abu.png");
    ulang.tulis_ke_berkas(dir.clone() + "/dz.expected");
    arsip::zlib_encode(&ulang).tulis_ke_berkas(dir.clone() + "/dz.zlib");
    arsip::gzip_encode(&ulang, "ulang.txt").data
        .tulis_ke_berkas(dir.clone() + "/dz.gz");
    let mut zip: arsip::PembuatZip = arsip::zip_pembuat();
    zip.tambah_teks("halo.txt", "halo halo halo DZECK");
    zip.tambah_direktori("folder");
    zip.tambah("folder/acak.bin", &acak_besar);
    zip.tambah_simpan("folder/simpan.bin", &satu);
    let zip_hasil: bytes::Hasil = zip.buat();
    zip_hasil.data.tulis_ke_berkas(dir.clone() + "/dz.zip");
    println("dz.zip.galat=[" + zip_hasil.galat.clone() + "]");
    let mut tar: arsip::PembuatTar = arsip::tar_pembuat();
    tar.tambah_teks("halo.txt", "halo halo halo DZECK");
    tar.tambah_direktori("folder");
    tar.tambah("folder/acak.bin", &acak_besar);
    tar.tambah_teks(
        "folder/" + "nama-panjang-" + "x" + "y" + "z"
        + "/berkas.txt", "prefix ustar");
    let tar_hasil: bytes::Hasil = tar.buat();
    tar_hasil.data.tulis_ke_berkas(dir.clone() + "/dz.tar");
    arsip::gzip_encode(&tar_hasil.data, "dz.tar").data
        .tulis_ke_berkas(dir.clone() + "/dz.tar.gz");
    println("dz.tar.galat=[" + tar_hasil.galat.clone() + "]");
    // Nama tar panjang yang butuh prefix (komponen dalam).
    let mut tar_panjang: arsip::PembuatTar = arsip::tar_pembuat();
    let mut nama_panjang: String = "";
    let mut i2: i64 = 0;
    while i2 < 6 {
        nama_panjang = nama_panjang.clone() + "direktori-panjang-"
            + to_string(i2) + "/";
        i2 = i2 + 1;
    }
    nama_panjang = nama_panjang.clone() + "berkas.txt";
    tar_panjang.tambah_teks(nama_panjang.clone(), "isi panjang");
    let tp: bytes::Hasil = tar_panjang.buat();
    let tp_baca: arsip::HasilTar = arsip::tar_baca(&tp.data);
    println("tar.nama_prefix=" + bool_teks(
        tp.galat == "" && tp_baca.galat == ""
        && tp_baca.jumlah() == 1
        && tp_baca.nama[0] == nama_panjang));

    // --- Fixture Python ---------------------------------------
    uji_zlib(dir.clone(), "py-zlib-0.bin");
    uji_zlib(dir.clone(), "py-zlib-9.bin");
    uji_zlib(dir.clone(), "py-zlib-acak.bin");
    uji_zlib(dir.clone(), "py-zlib-kosong.bin");
    uji_gzip(dir.clone(), "py-gzip.gz");
    uji_gzip(dir.clone(), "py-gzip-multi.gz");
    uji_gzip(dir.clone(), "py-gzip-kepala.gz");
    uji_zip(dir.clone(), "py.zip");
    uji_zip(dir.clone(), "py-dd.zip");
    uji_tar(dir.clone(), "py-ustar.tar");
    uji_tar(dir.clone(), "py-pax.tar");
    uji_tar(dir.clone(), "py-gnu.tar");
    uji_png(dir.clone(), "py-rgb-filter.png");
    uji_png(dir.clone(), "py-rgba16.png");
    uji_png(dir.clone(), "py-gray1.png");
    uji_png(dir.clone(), "py-gray4.png");
    uji_png(dir.clone(), "py-palet.png");
    uji_png(dir.clone(), "py-gray-trns.png");
    uji_png(dir.clone(), "py-rgb-trns.png");
    uji_png(dir.clone(), "py-interlace.png");
    uji_png(dir.clone(), "py-ancillary.png");

    // --- Fixture rusak: galat Indonesia ------------------------
    uji_png(dir.clone(), "rusak-crc.png");
    uji_png(dir.clone(), "rusak-critical.png");
    uji_png(dir.clone(), "rusak-palet.png");
    uji_zip(dir.clone(), "rusak-bzip2.zip");
    uji_zip(dir.clone(), "rusak-zip64.zip");
    uji_zip(dir.clone(), "rusak-jahat.zip");
    uji_zip(dir.clone(), "rusak-crc.zip");
    uji_tar(dir.clone(), "rusak-jahat.tar");
    uji_tar(dir.clone(), "rusak-checksum.tar");
    uji_gzip(dir.clone(), "rusak-terpotong.gz");
}
EOF_PROBE

if rantai "$TMP/probe.dzeck" "$TMP/run/probe" >"$TMP/probe.build.log" 2>&1; then
    catat "probe png+arsip+bytes terbangun" 0
else
    catat "probe png+arsip+bytes terbangun" 1
    tail -n 5 "$TMP/probe.build.log"
fi

# --- Fixture Python ----------------------------------------------
python3 - "$TMP/data" <<'EOF_PYBUAT'
import gzip, io, os, random, struct, sys, tarfile, zlib, zipfile
d = sys.argv[1]
def tulis(nama, data):
    open(os.path.join(d, nama), 'wb').write(data)

acak = random.Random(42).randbytes(70000)
teks = (b"DZECK murni tanpa libz! " * 3000)[:50000]
tulis('py-zlib-0.bin', zlib.compress(teks, 0))
tulis('py-zlib-0.bin.expected', teks)
tulis('py-zlib-9.bin', zlib.compress(teks, 9))
tulis('py-zlib-9.bin.expected', teks)
tulis('py-zlib-acak.bin', zlib.compress(acak, 6))
tulis('py-zlib-acak.bin.expected', acak)
tulis('py-zlib-kosong.bin', zlib.compress(b'', 9))
tulis('py-zlib-kosong.bin.expected', b'')

buf = io.BytesIO()
with gzip.GzipFile(filename='halo.txt', mode='wb', fileobj=buf,
                   compresslevel=9, mtime=1234567) as f:
    f.write(teks)
tulis('py-gzip.gz', buf.getvalue())
tulis('py-gzip.gz.expected', teks)
tulis('py-gzip-multi.gz',
      gzip.compress(teks[:1000], mtime=0)
      + gzip.compress(teks[1000:], mtime=0))
tulis('py-gzip-multi.gz.expected', teks)
# Kepala manual FEXTRA+FCOMMENT+FHCRC.
raw = zlib.compressobj(9, zlib.DEFLATED, -15)
isi = raw.compress(teks) + raw.flush()
kepala = bytearray(b'\x1f\x8b\x08\x1e' + struct.pack('<I', 0)
                   + b'\x00\xff')
kepala += struct.pack('<H', 4) + b'ABCD'
kepala += b'nama.txt\x00komentar\x00'
kepala += struct.pack('<H', zlib.crc32(bytes(kepala)) & 0xffff)
ekor = struct.pack('<II', zlib.crc32(teks) & 0xffffffff, len(teks))
tulis('py-gzip-kepala.gz', bytes(kepala) + isi + ekor)
tulis('py-gzip-kepala.gz.expected', teks)
tulis('rusak-terpotong.gz', gzip.compress(teks, mtime=0)[:40])

with zipfile.ZipFile(os.path.join(d, 'py.zip'), 'w') as z:
    z.writestr(zipfile.ZipInfo('folder/'), b'')
    z.writestr('halo.txt', teks, compress_type=zipfile.ZIP_DEFLATED)
    z.writestr('folder/acak.bin', acak,
               compress_type=zipfile.ZIP_DEFLATED)
    z.writestr('folder/simpan.bin', b'\xc8',
               compress_type=zipfile.ZIP_STORED)
    z.writestr('nama-ü.txt', 'isi utf8'.encode(),
               compress_type=zipfile.ZIP_DEFLATED)
    z.comment = b'komentar arsip'
class TanpaSeek(io.RawIOBase):
    def __init__(self, tujuan): self.tujuan = tujuan
    def writable(self): return True
    def write(self, b): return self.tujuan.write(b)
    def seekable(self): return False
with open(os.path.join(d, 'py-dd.zip'), 'wb') as f:
    with zipfile.ZipFile(TanpaSeek(f), 'w',
                         zipfile.ZIP_DEFLATED) as z:
        z.writestr('dd.txt', teks)
with zipfile.ZipFile(os.path.join(d, 'rusak-bzip2.zip'), 'w',
                     zipfile.ZIP_BZIP2) as z:
    z.writestr('x.txt', teks)
data = bytearray(open(os.path.join(d, 'py.zip'), 'rb').read())
# EOCD: jumlah entri 0xffff -> Zip64.
pos = data.rfind(b'PK\x05\x06')
data[pos+8:pos+12] = b'\xff\xff\xff\xff'
tulis('rusak-zip64.zip', bytes(data))
with zipfile.ZipFile(os.path.join(d, 'rusak-jahat.zip'), 'w') as z:
    z.writestr('../jahat.txt', b'x')
data = bytearray(open(os.path.join(d, 'py.zip'), 'rb').read())
pos = data.find(b'PK\x01\x02')
data[pos+16] ^= 0xff  # CRC direktori pusat entri pertama
tulis('rusak-crc.zip', bytes(data))

for nama, fmt in [('py-ustar.tar', tarfile.USTAR_FORMAT),
                  ('py-pax.tar', tarfile.PAX_FORMAT),
                  ('py-gnu.tar', tarfile.GNU_FORMAT)]:
    with tarfile.open(os.path.join(d, nama), 'w', format=fmt) as t:
        info = tarfile.TarInfo('folder/')
        info.type = tarfile.DIRTYPE; info.mode = 0o755
        t.addfile(info)
        for nama2, isi2 in [('halo.txt', teks),
                            ('folder/acak.bin', acak)]:
            info = tarfile.TarInfo(nama2)
            info.size = len(isi2); info.mode = 0o644
            info.mtime = 1234567
            t.addfile(info, io.BytesIO(isi2))
        panjang = '/'.join(['direktori-panjang-%d' % i
                            for i in range(6)]) + '/berkas.txt'
        info = tarfile.TarInfo(panjang)
        info.size = 11; info.mode = 0o644
        t.addfile(info, io.BytesIO(b'isi panjang'))
with tarfile.open(os.path.join(d, 'rusak-jahat.tar'), 'w') as t:
    info = tarfile.TarInfo('../jahat.txt'); info.size = 1
    t.addfile(info, io.BytesIO(b'x'))
data = bytearray(open(os.path.join(d, 'py-ustar.tar'), 'rb').read())
data[10] ^= 0x01
tulis('rusak-checksum.tar', bytes(data))

# --- PNG rakitan tangan (struct + zlib) ---
def chunk(tipe, isi):
    return (struct.pack('>I', len(isi)) + tipe + isi
            + struct.pack('>I', zlib.crc32(tipe + isi) & 0xffffffff))
def png(lebar, tinggi, depth, tipe_warna, mentah, ekstra=b'',
        interlace=0, potong_idat=None):
    ihdr = struct.pack('>IIBBBBB', lebar, tinggi, depth,
                       tipe_warna, 0, 0, interlace)
    z = zlib.compress(mentah, 9)
    if potong_idat:
        idat = b''.join(chunk(b'IDAT', z[i:i+potong_idat])
                        for i in range(0, len(z), potong_idat))
    else:
        idat = chunk(b'IDAT', z)
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + ekstra
            + idat + chunk(b'IEND', b''))
def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p-a), abs(p-b), abs(p-c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
def filterkan(f, baris, atas, bpp):
    out = bytearray()
    for i, v in enumerate(baris):
        kiri = baris[i-bpp] if i >= bpp else 0
        kiri_atas = atas[i-bpp] if i >= bpp else 0
        pred = [0, kiri, atas[i], (kiri+atas[i])//2,
                paeth(kiri, atas[i], kiri_atas)][f]
        out.append((v - pred) % 256)
    return bytes([f]) + bytes(out)

# RGB 9x5, filter 0..4 bergiliran.
lebar, tinggi = 9, 5
piksel = bytes((i*37+11) % 256 for i in range(lebar*tinggi*3))
mentah = b''; atas = bytes(lebar*3)
for y in range(tinggi):
    baris = piksel[y*lebar*3:(y+1)*lebar*3]
    mentah += filterkan(y % 5, baris, atas, 3); atas = baris
tulis('py-rgb-filter.png', png(lebar, tinggi, 8, 2, mentah))
tulis('py-rgb-filter.png.expected', piksel)
# RGBA 16 bit 4x3: keluaran byte tinggi.
sampel = [(i*1000+300) % 65536 for i in range(4*3*4)]
mentah = b''
for y in range(3):
    mentah += b'\x00' + b''.join(
        struct.pack('>H', s) for s in sampel[y*16:(y+1)*16])
tulis('py-rgba16.png', png(4, 3, 16, 6, mentah))
tulis('py-rgba16.png.expected', bytes(s//256 for s in sampel))
# Abu 1 bit 13x2 dan 4 bit 7x2.
bit = [1,0,1,1,0,0,1,0,1,0,0,1,1, 0,1,0,0,1,1,0,1,0,1,1,0,0]
mentah = b''
for y in range(2):
    byte = bytearray(2)
    for x in range(13):
        if bit[y*13+x]: byte[x//8] |= 1 << (7 - x % 8)
    mentah += b'\x00' + bytes(byte)
tulis('py-gray1.png', png(13, 2, 1, 0, mentah))
tulis('py-gray1.png.expected', bytes(v*255 for v in bit))
nib = [0,1,5,9,15,3,7, 15,14,2,4,6,8,10]
mentah = b''
for y in range(2):
    byte = bytearray(4)
    for x in range(7):
        byte[x//2] |= nib[y*7+x] << (4 if x % 2 == 0 else 0)
    mentah += b'\x00' + bytes(byte)
tulis('py-gray4.png', png(7, 2, 4, 0, mentah))
tulis('py-gray4.png.expected', bytes(v*17 for v in nib))
# Palet + tRNS.
palet = bytes([255,0,0, 0,255,0, 0,0,255, 9,8,7])
idx = bytes([0,1,2,3, 3,2,1,0])
mentah = b'\x00' + idx[:4] + b'\x00' + idx[4:]
ekstra = chunk(b'PLTE', palet) + chunk(b'tRNS', bytes([0,128,255]))
tulis('py-palet.png', png(4, 2, 8, 3, mentah, ekstra))
harap = bytearray()
for i in idx:
    harap += palet[i*3:i*3+3]
    harap.append([0,128,255,255][i])
tulis('py-palet.png.expected', bytes(harap))
# Abu + tRNS dan RGB + tRNS.
abu = bytes([10, 20, 30, 20])
tulis('py-gray-trns.png', png(4, 1, 8, 0, b'\x00' + abu,
      chunk(b'tRNS', struct.pack('>H', 20))))
tulis('py-gray-trns.png.expected',
      bytes([10,255, 20,0, 30,255, 20,0]))
rgb = bytes([1,2,3, 4,5,6])
tulis('py-rgb-trns.png', png(2, 1, 8, 2, b'\x00' + rgb,
      chunk(b'tRNS', struct.pack('>HHH', 4, 5, 6))))
tulis('py-rgb-trns.png.expected', bytes([1,2,3,255, 4,5,6,0]))
# Interlace Adam7 RGB 13x11 filter 0 tiap pass.
lebar, tinggi = 13, 11
piksel = bytes((i*53+7) % 256 for i in range(lebar*tinggi*3))
passes = [(0,0,8,8),(4,0,8,8),(0,4,4,8),(2,0,4,4),
          (0,2,2,4),(1,0,2,2),(0,1,1,2)]
mentah = b''
for xm, ym, xl, yl in passes:
    xs = list(range(xm, lebar, xl)); ys = list(range(ym, tinggi, yl))
    for yy in ys:
        mentah += b'\x00' + b''.join(
            piksel[(yy*lebar+xx)*3:(yy*lebar+xx)*3+3] for xx in xs)
tulis('py-interlace.png', png(lebar, tinggi, 8, 2, mentah,
                              interlace=1))
tulis('py-interlace.png.expected', piksel)
# Chunk ancillary + IDAT terpotong-potong.
ekstra = chunk(b'gAMA', struct.pack('>I', 45455)) \
    + chunk(b'tEXt', b'Judul\x00Halo DZECK')
tulis('py-ancillary.png', png(9, 5, 8, 2,
      b''.join(b'\x00' + piksel[y*27:(y+1)*27]
               for y in range(5)) if False else
      b''.join(b'\x00' + bytes((i*37+11) % 256
               for i in range(y*27, (y+1)*27)) for y in range(5)),
      ekstra, potong_idat=7))
tulis('py-ancillary.png.expected',
      bytes((i*37+11) % 256 for i in range(9*5*3)))
# Rusak-rusak.
baik = png(2, 1, 8, 2, b'\x00\x01\x02\x03\x04\x05\x06')
rusak = bytearray(baik); rusak[-13] ^= 0xff
tulis('rusak-crc.png', bytes(rusak))
ihdr = struct.pack('>IIBBBBB', 2, 1, 8, 2, 0, 0, 0)
tulis('rusak-critical.png', b'\x89PNG\r\n\x1a\n'
      + chunk(b'IHDR', ihdr) + chunk(b'ABCD', b'xx')
      + chunk(b'IDAT', zlib.compress(b'\x00\x01\x02\x03\x04\x05\x06'))
      + chunk(b'IEND', b''))
tulis('rusak-palet.png', png(2, 1, 8, 3, b'\x00\x00\x05',
      chunk(b'PLTE', palet)))
print('fixture python siap')
EOF_PYBUAT
catat "fixture Python (zlib/gzip/zip/tar/png) dibuat" $?

"$TMP/run/probe" "$TMP/data" >"$TMP/probe.out" 2>&1
catat "probe media jalan exit 0" $?

# --- Asersi internal probe ---------------------------------------
ada "$TMP/probe.out" "crc32.123456789=3421780262"
catat "CRC32 vektor 123456789" $?
ada "$TMP/probe.out" "adler32.wikipedia=300286872"
catat "Adler-32 vektor Wikipedia" $?
for kunci in zlib.kosong deflate.satu deflate.acak70000 \
        deflate.acak_tidak_membengkak deflate.berulang \
        deflate.stored deflate.jarak_jauh tar.nama_prefix \
        png.kanal1 png.kanal2 png.kanal3 png.kanal4 \
        tar.tambah_jahat_ditolak zip.tambah_absolut_ditolak \
        gzip.rusak_ada_galat; do
    ada "$TMP/probe.out" "$kunci=true"
    catat "round-trip/penolakan $kunci" $?
done
grep -q "^deflate.berulang_kompresi=" "$TMP/probe.out" && \
    [ "$(sed -n 's/^deflate.berulang_kompresi=//p' "$TMP/probe.out")" -lt 5000 ]
catat "deflate data berulang 50000 terkompresi < 5000 byte" $?
ada "$TMP/probe.out" "inflate.batas_galat=hasil dekompresi melebihi batas 1000 byte"
catat "inflate batas hasil galat Indonesia" $?
grep -q "^zlib.adler_rusak=Adler-32 zlib tidak cocok" "$TMP/probe.out"
catat "zlib Adler rusak ditolak" $?
grep -q "^gzip.bukan=bukan data gzip" "$TMP/probe.out"
catat "gzip magic salah ditolak Indonesia" $?
grep -q "^png.buat_ukuran_salah=piksel PNG harus 12 byte" "$TMP/probe.out"
catat "png buat ukuran piksel salah ditolak" $?
grep -q "^png.buat_kanal_salah=kanal PNG harus 1..4" "$TMP/probe.out"
catat "png buat kanal salah ditolak" $?
ada "$TMP/probe.out" "dz.png.galat=[]"
catat "dz.png dibuat" $?
ada "$TMP/probe.out" "dz.zip.galat=[]"
catat "dz.zip dibuat" $?
ada "$TMP/probe.out" "dz.tar.galat=[]"
catat "dz.tar dibuat" $?

# --- Verifikasi dua arah lawan Python ----------------------------
python3 - "$TMP/data" "$TMP/probe.out" >"$TMP/pycek.out" 2>&1 <<'EOF_PYCEK'
import gzip, io, os, struct, sys, tarfile, zlib, zipfile
d, probe_out = sys.argv[1], open(sys.argv[2]).read().splitlines()
baris = set(probe_out)
def cek(nama, ok):
    print(('PYOK ' if ok else 'PYGAGAL ') + nama)
def baca(nama):
    p = os.path.join(d, nama)
    return open(p, 'rb').read() if os.path.exists(p) else None

# Fixture Python dibaca DZECK: hasil .out == .expected.
for nama in ['py-zlib-0.bin', 'py-zlib-9.bin', 'py-zlib-acak.bin',
             'py-zlib-kosong.bin', 'py-gzip.gz', 'py-gzip-multi.gz',
             'py-gzip-kepala.gz', 'py-rgb-filter.png',
             'py-rgba16.png', 'py-gray1.png', 'py-gray4.png',
             'py-palet.png', 'py-gray-trns.png', 'py-rgb-trns.png',
             'py-interlace.png', 'py-ancillary.png']:
    cek('dzeck-baca-' + nama,
        baca(nama + '.out') == baca(nama + '.expected')
        and (nama + '.galat=[]') in baris)
for nama, meta in [('py-rgb-filter.png', '9x5x3'),
                   ('py-rgba16.png', '4x3x4'),
                   ('py-gray1.png', '13x2x1'),
                   ('py-palet.png', '4x2x4'),
                   ('py-gray-trns.png', '4x1x2'),
                   ('py-rgb-trns.png', '2x1x4'),
                   ('py-interlace.png', '13x11x3')]:
    cek('meta-' + nama, (nama + '.meta=' + meta) in baris)

# Zip/tar Python dibaca DZECK per entri.
for nama in ['py.zip', 'py-dd.zip']:
    with zipfile.ZipFile(os.path.join(d, nama)) as z:
        infos = z.infolist()
        ok = (nama + '.galat=[]') in baris and \
            (nama + '.jumlah=%d' % len(infos)) in baris
        for i, info in enumerate(infos):
            ok = ok and baca('%s.%d.out' % (nama, i)) == \
                z.read(info.filename)
            ok = ok and any(l.startswith('%s.entri%d=%s|%d|'
                % (nama, i, info.filename, info.compress_type))
                for l in probe_out)
    cek('dzeck-baca-' + nama, ok)
for nama in ['py-ustar.tar', 'py-pax.tar', 'py-gnu.tar']:
    with tarfile.open(os.path.join(d, nama)) as t:
        anggota = t.getmembers()
        ok = (nama + '.galat=[]') in baris and \
            (nama + '.jumlah=%d' % len(anggota)) in baris
        for i, m in enumerate(anggota):
            isi = t.extractfile(m).read() if m.isfile() else b''
            ok = ok and baca('%s.%d.out' % (nama, i)) == isi
            nama_dz = m.name + ('/' if m.isdir()
                                and not m.name.endswith('/')
                                else '')
            ok = ok and any(l.startswith('%s.entri%d=%s|%d|'
                % (nama, i, nama_dz, 1 if m.isdir() else 0))
                for l in probe_out)
    cek('dzeck-baca-' + nama, ok)

# Galat Indonesia untuk fixture rusak.
for nama, awalan in [
        ('rusak-crc.png', 'CRC32 chunk PNG IDAT tidak cocok'),
        ('rusak-critical.png', 'chunk critical PNG ABCD'),
        ('rusak-palet.png', 'indeks palet PNG 5 di luar PLTE'),
        ('rusak-bzip2.zip', 'metode kompresi zip 12'),
        ('rusak-zip64.zip', 'zip Zip64 tidak didukung'),
        ('rusak-jahat.zip', "mengandung komponen '..'"),
        ('rusak-crc.zip', 'CRC32 entri zip'),
        ('rusak-jahat.tar', "mengandung komponen '..'"),
        ('rusak-checksum.tar', 'checksum header tar tidak cocok'),
        ('rusak-terpotong.gz', '')]:
    cocok = [l for l in probe_out
             if l.startswith(nama + '.galat=[')
             and not l.endswith('galat=[]')]
    cek('galat-' + nama, bool(cocok)
        and (awalan == '' or awalan in cocok[0]))

# Keluaran DZECK dibaca Python.
cek('python-baca-dz.zlib',
    zlib.decompress(baca('dz.zlib')) == baca('dz.expected'))
cek('python-baca-dz.gz',
    gzip.decompress(baca('dz.gz')) == baca('dz.expected'))
with zipfile.ZipFile(os.path.join(d, 'dz.zip')) as z:
    cek('python-baca-dz.zip', z.testzip() is None
        and z.namelist() == ['halo.txt', 'folder/',
                             'folder/acak.bin',
                             'folder/simpan.bin']
        and z.read('halo.txt') == b'halo halo halo DZECK'
        and len(z.read('folder/acak.bin')) == 70000
        and z.read('folder/simpan.bin') == b'\xc8'
        and z.getinfo('halo.txt').compress_type
            == zipfile.ZIP_DEFLATED)
for nama in ['dz.tar', 'dz.tar.gz']:
    with tarfile.open(os.path.join(d, nama)) as t:
        anggota = t.getmembers()
        cek('python-baca-' + nama,
            [m.name for m in anggota] ==
            ['halo.txt', 'folder', 'folder/acak.bin',
             'folder/nama-panjang-xyz/berkas.txt']
            and t.extractfile('halo.txt').read()
                == b'halo halo halo DZECK'
            and len(t.extractfile('folder/acak.bin').read())
                == 70000)
def png_mentah(nama):
    data = baca(nama)
    assert data[:8] == b'\x89PNG\r\n\x1a\n'
    pos, idat, ihdr = 8, b'', None
    while pos < len(data):
        ln = struct.unpack('>I', data[pos:pos+4])[0]
        tipe = data[pos+4:pos+8]
        isi = data[pos+8:pos+8+ln]
        crc = struct.unpack('>I', data[pos+8+ln:pos+12+ln])[0]
        assert zlib.crc32(tipe + isi) & 0xffffffff == crc, tipe
        if tipe == b'IHDR': ihdr = struct.unpack('>IIBBBBB', isi)
        if tipe == b'IDAT': idat += isi
        pos += 12 + ln
    return ihdr, zlib.decompress(idat)
def unfilter(mentah, lebar, tinggi, kanal):
    lebar_baris = lebar * kanal
    hasil = bytearray(); atas = bytes(lebar_baris); pos = 0
    for _ in range(tinggi):
        f = mentah[pos]; pos += 1
        baris = bytearray(mentah[pos:pos+lebar_baris])
        pos += lebar_baris
        for i in range(lebar_baris):
            kiri = baris[i-kanal] if i >= kanal else 0
            kiri_atas = atas[i-kanal] if i >= kanal else 0
            if f == 1: pred = kiri
            elif f == 2: pred = atas[i]
            elif f == 3: pred = (kiri + atas[i]) // 2
            elif f == 4:
                p = kiri + atas[i] - kiri_atas
                pa, pb, pc = abs(p-kiri), abs(p-atas[i]), \
                    abs(p-kiri_atas)
                pred = kiri if (pa <= pb and pa <= pc) else \
                    (atas[i] if pb <= pc else kiri_atas)
            else: pred = 0
            baris[i] = (baris[i] + pred) % 256
        hasil += baris; atas = bytes(baris)
    return bytes(hasil)
ihdr, mentah = png_mentah('dz.png')
cek('python-baca-dz.png', ihdr == (32, 24, 8, 6, 0, 0, 0)
    and unfilter(mentah, 32, 24, 4) == baca('dz-rgba.expected'))
ihdr, mentah = png_mentah('dz-abu.png')
cek('python-baca-dz-abu.png', ihdr == (17, 5, 8, 0, 0, 0, 0)
    and unfilter(mentah, 17, 5, 1) == baca('dz-abu.expected'))
EOF_PYCEK
catat "verifikasi Python dua arah jalan" $?
for kunci in dzeck-baca-py-zlib-0.bin dzeck-baca-py-zlib-9.bin \
        dzeck-baca-py-zlib-acak.bin dzeck-baca-py-zlib-kosong.bin \
        dzeck-baca-py-gzip.gz dzeck-baca-py-gzip-multi.gz \
        dzeck-baca-py-gzip-kepala.gz dzeck-baca-py-rgb-filter.png \
        dzeck-baca-py-rgba16.png dzeck-baca-py-gray1.png \
        dzeck-baca-py-gray4.png dzeck-baca-py-palet.png \
        dzeck-baca-py-gray-trns.png dzeck-baca-py-rgb-trns.png \
        dzeck-baca-py-interlace.png dzeck-baca-py-ancillary.png \
        meta-py-rgb-filter.png meta-py-rgba16.png \
        meta-py-gray1.png meta-py-palet.png \
        meta-py-gray-trns.png meta-py-rgb-trns.png \
        meta-py-interlace.png \
        dzeck-baca-py.zip dzeck-baca-py-dd.zip \
        dzeck-baca-py-ustar.tar dzeck-baca-py-pax.tar \
        dzeck-baca-py-gnu.tar \
        galat-rusak-crc.png galat-rusak-critical.png \
        galat-rusak-palet.png galat-rusak-bzip2.zip \
        galat-rusak-zip64.zip galat-rusak-jahat.zip \
        galat-rusak-crc.zip galat-rusak-jahat.tar \
        galat-rusak-checksum.tar galat-rusak-terpotong.gz \
        python-baca-dz.zlib python-baca-dz.gz \
        python-baca-dz.zip python-baca-dz.tar \
        python-baca-dz.tar.gz python-baca-dz.png \
        python-baca-dz-abu.png; do
    ada "$TMP/pycek.out" "PYOK $kunci"
    catat "dua arah $kunci" $?
done
if grep -q "^PYGAGAL" "$TMP/pycek.out"; then
    grep "^PYGAGAL" "$TMP/pycek.out"
fi

# --- Contoh examples/media.dzeck ---------------------------------
if rantai examples/media.dzeck "$TMP/run/media" \
        >"$TMP/media.build.log" 2>&1; then
    catat "contoh examples/media.dzeck terbangun" 0
else
    catat "contoh examples/media.dzeck terbangun" 1
    tail -n 5 "$TMP/media.build.log"
fi
mkdir -p "$TMP/contoh"
(cd "$TMP/contoh" && "$TMP/run/media" > media.out 2>&1)
catat "contoh media jalan exit 0" $?
ada "$TMP/contoh/media.out" "png.sama=true"
catat "contoh png round-trip" $?
ada "$TMP/contoh/media.out" "zip.biner=00ff0001"
catat "contoh zip biner ber-NUL utuh" $?
ada "$TMP/contoh/media.out" "tar.png_sama=true"
catat "contoh tar.gz memuat png sama" $?
python3 - "$TMP/contoh" <<'EOF_PYCONTOH'
import os, struct, sys, tarfile, zipfile, zlib
d = sys.argv[1]
data = open(os.path.join(d, 'media.png'), 'rb').read()
assert data[:8] == b'\x89PNG\r\n\x1a\n'
pos, idat = 8, b''
while pos < len(data):
    ln = struct.unpack('>I', data[pos:pos+4])[0]
    tipe = data[pos+4:pos+8]
    assert zlib.crc32(data[pos+4:pos+8+ln]) & 0xffffffff == \
        struct.unpack('>I', data[pos+8+ln:pos+12+ln])[0]
    if tipe == b'IHDR':
        assert struct.unpack('>IIBBBBB',
                             data[pos+8:pos+8+ln]) == \
            (32, 24, 8, 2, 0, 0, 0)
    if tipe == b'IDAT':
        idat += data[pos+8:pos+8+ln]
    pos += 12 + ln
assert len(zlib.decompress(idat)) == 24 * (1 + 32 * 3)
with zipfile.ZipFile(os.path.join(d, 'media.zip')) as z:
    assert z.testzip() is None
    assert z.read('folder/data.bin') == b'\x00\xff\x00\x01'
with tarfile.open(os.path.join(d, 'media.tar.gz')) as t:
    assert t.getnames() == ['halo.txt', 'gambar.png']
    assert t.extractfile('gambar.png').read() == data
print('contoh python ok')
EOF_PYCONTOH
catat "berkas contoh media dibaca Python (png/zip/tar.gz)" $?

# --- Modul bersarang + impor bersama modul lama ------------------
cat >"$TMP/bersarang.dzeck" <<'EOF_BERSARANG'
use stdlib::png;
use stdlib::arsip;
use stdlib::base64;
use stdlib::http;
use stdlib::bytes;

fn main() {
    let piksel: Vec<i64> = [255, 0, 0, 0, 255, 0];
    let data: bytes::Bytes = bytes::dari_daftar(&piksel);
    let hasil: bytes::Hasil = png::buat(2, 1, 3, &data);
    println("n.png=" + to_string(hasil.data.panjang()));
    let gz: bytes::Hasil = arsip::gzip_encode(&data, "");
    println("n.gzip=" + to_string(gz.data.panjang()));
    println("n.base64=" + base64::encode(&data));
    println("n.http=" + http::url_encode("a b"));
    println("n.crc=" + to_string(arsip::crc32(&data)));
}
EOF_BERSARANG
if rantai "$TMP/bersarang.dzeck" "$TMP/run/bersarang" \
        >"$TMP/bersarang.build.log" 2>&1; then
    catat "bersarang: png/arsip sebelum bytes + base64/http terbangun" 0
else
    catat "bersarang: png/arsip sebelum bytes + base64/http terbangun" 1
    tail -n 5 "$TMP/bersarang.build.log"
fi
"$TMP/run/bersarang" >"$TMP/bersarang.out" 2>&1
catat "bersarang jalan exit 0" $?
ada "$TMP/bersarang.out" "n.base64=/wAAAP8A"
catat "bersarang: Bytes pengguna diterima base64" $?
ada "$TMP/bersarang.out" "n.http=a%20b"
catat "bersarang: http tetap jalan bersama png/arsip" $?

echo ""
echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
