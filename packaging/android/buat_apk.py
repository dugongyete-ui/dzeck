#!/usr/bin/env python3
"""Builder APK DZECK tanpa Java, Android SDK, NDK, atau Gradle.

Hanya memakai pustaka standar Python plus program ``openssl`` untuk
tanda tangan JAR v1 (``META-INF/MANIFEST.MF``, ``CERT.SF``, ``CERT.RSA``).

APK yang dihasilkan berisi:

* ``AndroidManifest.xml`` biner (AXML, string pool UTF-8, resource map);
* ``classes.dex`` minimal yang ditulis sendiri oleh berkas ini;
* ``assets/`` dari ``--assets-dir`` (atau ``index.html`` templat bawaan);
* ``lib/arm64-v8a/libdzeck.so`` dari ``--native``, disimpan tanpa kompresi
  (stored) dengan offset data sejajar 16384 byte.

Kelas DEX selalu ``id.dzeck.app.MainActivity`` (turunan
``android.app.Activity``, mengimplementasikan ``java.lang.Runnable``),
apa pun nilai ``--package``. Karena itu manifest menyebut activity
dengan nama lengkap ``id.dzeck.app.MainActivity``, bukan ``.MainActivity``
yang akan terselesaikan ke paket aplikasi. ``onCreate`` membuat WebView
(JavaScript + DOM storage aktif), memasangnya sebagai content view,
menjalankan ``new Thread(this).start()``, lalu memuat
``file:///android_asset/index.html``. ``run()`` memanggil method native
privat ``mulai()V``, jadi pustaka native wajib menyediakan simbol JNI
``Java_id_dzeck_app_MainActivity_mulai`` (atau mendaftarkannya lewat
``JNI_OnLoad``/``RegisterNatives``). Pustaka dimuat di ``<clinit>``
lewat ``System.loadLibrary("dzeck")``.

Batas yang disengaja: tanda tangan hanya JAR v1, sehingga
``--target-sdk`` dibatasi maksimal 28 (aplikasi yang menargetkan
Android 11/API 30+ wajib tanda tangan v2+ dan akan ditolak installer
bila hanya v1). APK ini untuk pemasangan langsung (sideload/adb),
bukan untuk Google Play.
"""

import argparse
import base64
import hashlib
import html
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
import zlib
from pathlib import Path

# ---------------------------------------------------------------------------
# Konstanta umum
# ---------------------------------------------------------------------------

KELAS_ACTIVITY = "id.dzeck.app.MainActivity"
DESKRIPTOR_ACTIVITY = "Lid/dzeck/app/MainActivity;"
NAMA_LIB = "lib/arm64-v8a/libdzeck.so"
SEJAJAR_LIB = 16384
URL_ASSET = "file:///android_asset/index.html"
TANGGAL_ZIP = (1980, 1, 1, 0, 0, 0)  # tetap, agar keluaran dapat diulang
PEMBUAT = "DZECK buat_apk.py"


class KesalahanApk(Exception):
    """Kesalahan yang pesannya layak ditampilkan apa adanya ke pengguna."""


# ---------------------------------------------------------------------------
# Manifest biner (AXML)
# ---------------------------------------------------------------------------

NS_ANDROID = "http://schemas.android.com/apk/res/android"
TIDAK_ADA = 0xFFFFFFFF

# ID sumber daya android.R.attr untuk atribut yang dipakai manifest.
ID_ATRIBUT_ANDROID = {
    "label": 0x01010001,
    "name": 0x01010003,
    "hasCode": 0x0101000C,
    "exported": 0x01010010,
    "minSdkVersion": 0x0101020C,
    "versionCode": 0x0101021B,
    "versionName": 0x0101021C,
    "targetSdkVersion": 0x01010270,
    "extractNativeLibs": 0x010104EA,
    "usesCleartextTraffic": 0x010104EC,
}

TIPE_STRING = 0x03
TIPE_INT = 0x10
TIPE_BOOLEAN = 0x12


class Elemen:
    """Satu elemen XML: nama, daftar atribut, dan anak.

    Atribut berbentuk ``(namespace_atau_None, nama, jenis, nilai)``
    dengan jenis ``"string"``, ``"int"``, atau ``"bool"``.
    """

    def __init__(self, nama, atribut=None, anak=None):
        self.nama = nama
        self.atribut = atribut or []
        self.anak = anak or []


def _atribut_android(nama, jenis, nilai):
    return (NS_ANDROID, nama, jenis, nilai)


def _pohon_manifest(paket, label, kode_versi, nama_versi, sdk_min, sdk_target):
    # Urutan atribut mengikuti ID sumber daya menaik (seperti keluaran
    # aapt); atribut tanpa namespace (package) diletakkan pertama.
    return Elemen(
        "manifest",
        [
            (None, "package", "string", paket),
            _atribut_android("versionCode", "int", kode_versi),
            _atribut_android("versionName", "string", nama_versi),
        ],
        [
            Elemen(
                "uses-sdk",
                [
                    _atribut_android("minSdkVersion", "int", sdk_min),
                    _atribut_android("targetSdkVersion", "int", sdk_target),
                ],
            ),
            Elemen(
                "uses-permission",
                [_atribut_android("name", "string",
                                  "android.permission.INTERNET")],
            ),
            Elemen(
                "application",
                [
                    _atribut_android("label", "string", label),
                    _atribut_android("hasCode", "bool", True),
                    _atribut_android("extractNativeLibs", "bool", True),
                    _atribut_android("usesCleartextTraffic", "bool", True),
                ],
                [
                    Elemen(
                        "activity",
                        [
                            # Nama lengkap, bukan ".MainActivity": kelas
                            # DEX/JNI tetap id.dzeck.app.MainActivity
                            # walau --package bebas.
                            _atribut_android("name", "string", KELAS_ACTIVITY),
                            _atribut_android("exported", "bool", True),
                        ],
                        [
                            Elemen(
                                "intent-filter",
                                [],
                                [
                                    Elemen(
                                        "action",
                                        [_atribut_android(
                                            "name", "string",
                                            "android.intent.action.MAIN")],
                                    ),
                                    Elemen(
                                        "category",
                                        [_atribut_android(
                                            "name", "string",
                                            "android.intent.category.LAUNCHER")],
                                    ),
                                ],
                            )
                        ],
                    )
                ],
            ),
        ],
    )


def _nilai_mentah(jenis, nilai):
    if jenis == "bool":
        return "true" if nilai else "false"
    return str(nilai)


def _kumpulkan_string(akar):
    """Kumpulkan semua string pool dalam urutan yang tetap.

    Nama atribut android diletakkan pertama, urut menurut ID sumber
    dayanya, supaya resource map mudah dibaca; sisanya mengikuti
    urutan penelusuran pohon.
    """
    nama_atribut = set()

    def telusur_atribut(elemen):
        for ns, nama, _jenis, _nilai in elemen.atribut:
            if ns == NS_ANDROID:
                nama_atribut.add(nama)
        for anak in elemen.anak:
            telusur_atribut(anak)

    telusur_atribut(akar)
    string = []
    indeks = {}

    def tambah(teks):
        if teks not in indeks:
            indeks[teks] = len(string)
            string.append(teks)

    for nama in sorted(nama_atribut, key=lambda n: ID_ATRIBUT_ANDROID[n]):
        tambah(nama)
    tambah("android")
    tambah(NS_ANDROID)

    def telusur(elemen):
        tambah(elemen.nama)
        for _ns, nama, jenis, nilai in elemen.atribut:
            tambah(nama)
            tambah(_nilai_mentah(jenis, nilai))
        for anak in elemen.anak:
            telusur(anak)

    telusur(akar)
    return string, indeks


def _kode_panjang_utf8(panjang):
    """Kode panjang string pool UTF-8: 1 byte bila < 0x80, selain itu 2."""
    if panjang < 0x80:
        return bytes([panjang])
    if panjang >= 0x8000:
        raise KesalahanApk(
            "string manifest terlalu panjang untuk string pool UTF-8")
    return bytes([0x80 | (panjang >> 8), panjang & 0xFF])


def _chunk_string_pool(string):
    data = bytearray()
    offset = []
    for teks in string:
        offset.append(len(data))
        utf8 = teks.encode("utf-8")
        panjang_utf16 = len(teks.encode("utf-16-le")) // 2
        data += _kode_panjang_utf8(panjang_utf16)
        data += _kode_panjang_utf8(len(utf8))
        data += utf8
        data += b"\x00"
    awal_string = 28 + 4 * len(string)
    ukuran = awal_string + len(data)
    ukuran += (-ukuran) % 4  # chunk selalu kelipatan 4 byte
    hasil = bytearray()
    hasil += struct.pack("<HHI", 0x0001, 28, ukuran)
    hasil += struct.pack("<IIIII", len(string), 0, 0x100, awal_string, 0)
    for nilai in offset:
        hasil += struct.pack("<I", nilai)
    hasil += data
    hasil += b"\x00" * (ukuran - len(hasil))
    return bytes(hasil)


def _chunk_resource_map(string):
    hasil = bytearray()
    hasil += struct.pack("<HHI", 0x0180, 8, 8 + 4 * len(string))
    for teks in string:
        hasil += struct.pack("<I", ID_ATRIBUT_ANDROID.get(teks, 0))
    return bytes(hasil)


def _chunk_namespace(jenis_chunk, baris, indeks):
    return struct.pack(
        "<HHIII II".replace(" ", ""), jenis_chunk, 16, 24,
        baris, TIDAK_ADA, indeks["android"], indeks[NS_ANDROID])


def _chunk_elemen_mulai(elemen, baris, indeks):
    atribut = bytearray()
    for ns, nama, jenis, nilai in elemen.atribut:
        mentah = _nilai_mentah(jenis, nilai)
        if jenis == "string":
            tipe, data = TIPE_STRING, indeks[nilai]
        elif jenis == "int":
            tipe, data = TIPE_INT, nilai & 0xFFFFFFFF
        elif jenis == "bool":
            tipe, data = TIPE_BOOLEAN, 0xFFFFFFFF if nilai else 0
        else:  # pragma: no cover - hanya dari pohon di atas
            raise AssertionError(jenis)
        atribut += struct.pack(
            "<IIIHBBI",
            indeks[ns] if ns else TIDAK_ADA,
            indeks[nama],
            indeks[mentah],
            8, 0, tipe, data,
        )
    ukuran = 16 + 20 + len(atribut)
    kepala = struct.pack(
        "<HHIIIIIHHHHHH",
        0x0102, 16, ukuran, baris, TIDAK_ADA,
        TIDAK_ADA, indeks[elemen.nama],
        20, 20, len(elemen.atribut), 0, 0, 0,
    )
    return kepala + bytes(atribut)


def _chunk_elemen_selesai(elemen, baris, indeks):
    return struct.pack(
        "<HHIII II".replace(" ", ""), 0x0103, 16, 24,
        baris, TIDAK_ADA, TIDAK_ADA, indeks[elemen.nama])


def bangun_manifest(paket, label, kode_versi, nama_versi, sdk_min, sdk_target):
    """Hasilkan AndroidManifest.xml biner (AXML)."""
    akar = _pohon_manifest(paket, label, kode_versi, nama_versi,
                           sdk_min, sdk_target)
    string, indeks = _kumpulkan_string(akar)

    potongan = [_chunk_string_pool(string), _chunk_resource_map(string)]
    baris = [1]

    def tulis(elemen):
        potongan.append(_chunk_elemen_mulai(elemen, baris[0], indeks))
        baris[0] += 1
        for anak in elemen.anak:
            tulis(anak)
        potongan.append(_chunk_elemen_selesai(elemen, baris[0], indeks))
        baris[0] += 1

    potongan.append(_chunk_namespace(0x0100, 1, indeks))
    tulis(akar)
    potongan.append(_chunk_namespace(0x0101, baris[0], indeks))

    isi = b"".join(potongan)
    return struct.pack("<HHI", 0x0003, 8, 8 + len(isi)) + isi


# ---------------------------------------------------------------------------
# DEX minimal
# ---------------------------------------------------------------------------
# Satu kelas: id.dzeck.app.MainActivity extends Activity implements Runnable.
#   <clinit>  System.loadLibrary("dzeck")
#   <init>    super()
#   onCreate  super.onCreate; WebView + JS/DOM storage; setContentView;
#             new Thread(this).start(); loadUrl(file:///android_asset/...)
#   run       mulai()
#   mulai     private native (diimplementasikan libdzeck.so lewat JNI)

AKSES_PUBLIC = 0x0001
AKSES_PRIVATE = 0x0002
AKSES_PROTECTED = 0x0004
AKSES_STATIC = 0x0008
AKSES_NATIVE = 0x0100
AKSES_CONSTRUCTOR = 0x10000

PROTO_VOID = ("V", ())
PROTO_BUNDLE = ("V", ("Landroid/os/Bundle;",))
PROTO_STRING = ("V", ("Ljava/lang/String;",))
PROTO_CONTEXT = ("V", ("Landroid/content/Context;",))
PROTO_RUNNABLE = ("V", ("Ljava/lang/Runnable;",))
PROTO_VIEW = ("V", ("Landroid/view/View;",))
PROTO_BOOLEAN = ("V", ("Z",))
PROTO_WEBSETTINGS = ("Landroid/webkit/WebSettings;", ())

# (kelas, nama, proto) untuk semua method_id, terdefinisi maupun rujukan.
METHOD = [
    (DESKRIPTOR_ACTIVITY, "<clinit>", PROTO_VOID),
    (DESKRIPTOR_ACTIVITY, "<init>", PROTO_VOID),
    (DESKRIPTOR_ACTIVITY, "mulai", PROTO_VOID),
    (DESKRIPTOR_ACTIVITY, "onCreate", PROTO_BUNDLE),
    (DESKRIPTOR_ACTIVITY, "run", PROTO_VOID),
    ("Landroid/app/Activity;", "<init>", PROTO_VOID),
    ("Landroid/app/Activity;", "onCreate", PROTO_BUNDLE),
    ("Landroid/app/Activity;", "setContentView", PROTO_VIEW),
    ("Ljava/lang/System;", "loadLibrary", PROTO_STRING),
    ("Landroid/webkit/WebView;", "<init>", PROTO_CONTEXT),
    ("Landroid/webkit/WebView;", "getSettings", PROTO_WEBSETTINGS),
    ("Landroid/webkit/WebView;", "loadUrl", PROTO_STRING),
    ("Landroid/webkit/WebSettings;", "setJavaScriptEnabled", PROTO_BOOLEAN),
    ("Landroid/webkit/WebSettings;", "setDomStorageEnabled", PROTO_BOOLEAN),
    ("Ljava/lang/Thread;", "<init>", PROTO_RUNNABLE),
    ("Ljava/lang/Thread;", "start", PROTO_VOID),
]

TIPE = [
    DESKRIPTOR_ACTIVITY,
    "Landroid/app/Activity;",
    "Landroid/content/Context;",
    "Landroid/os/Bundle;",
    "Landroid/view/View;",
    "Landroid/webkit/WebSettings;",
    "Landroid/webkit/WebView;",
    "Ljava/lang/Runnable;",
    "Ljava/lang/String;",
    "Ljava/lang/System;",
    "Ljava/lang/Thread;",
    "V",
    "Z",
]


def _uleb128(nilai):
    hasil = bytearray()
    while True:
        byte = nilai & 0x7F
        nilai >>= 7
        if nilai:
            hasil.append(byte | 0x80)
        else:
            hasil.append(byte)
            return bytes(hasil)


def _mutf8(teks):
    """Modified UTF-8 ala DEX: per unit kode UTF-16, NUL jadi 0xC0 0x80."""
    hasil = bytearray()
    mentah = teks.encode("utf-16-le")
    for i in range(0, len(mentah), 2):
        unit = mentah[i] | (mentah[i + 1] << 8)
        if 0x01 <= unit <= 0x7F:
            hasil.append(unit)
        elif unit <= 0x7FF:
            hasil.append(0xC0 | (unit >> 6))
            hasil.append(0x80 | (unit & 0x3F))
        else:
            hasil.append(0xE0 | (unit >> 12))
            hasil.append(0x80 | ((unit >> 6) & 0x3F))
            hasil.append(0x80 | (unit & 0x3F))
    return bytes(hasil)


def _shorty(proto):
    def huruf(deskriptor):
        return deskriptor[0] if deskriptor[0] in "VZBCSIJFD" else "L"

    kembali, parameter = proto
    return huruf(kembali) + "".join(huruf(p) for p in parameter)


def bangun_dex():
    """Hasilkan classes.dex (format 035) yang valid secara struktur."""
    proto_semua = sorted({proto for _k, _n, proto in METHOD})
    string_semua = set(TIPE)
    string_semua.update(nama for _k, nama, _p in METHOD)
    string_semua.update(_shorty(p) for p in proto_semua)
    string_semua.update(("dzeck", URL_ASSET))
    # string_ids urut menurut unit kode UTF-16.
    string = sorted(string_semua, key=lambda s: s.encode("utf-16-be"))
    indeks_string = {s: i for i, s in enumerate(string)}
    # type_ids urut menurut indeks string deskriptornya.
    tipe = sorted(TIPE, key=lambda t: indeks_string[t])
    indeks_tipe = {t: i for i, t in enumerate(tipe)}
    # proto_ids urut menurut tipe kembali, lalu daftar parameter.
    proto = sorted(
        proto_semua,
        key=lambda p: (indeks_tipe[p[0]],
                       [indeks_tipe[t] for t in p[1]]),
    )
    indeks_proto = {p: i for i, p in enumerate(proto)}
    # method_ids urut menurut (kelas, nama, proto) berdasarkan indeks.
    method = sorted(
        METHOD,
        key=lambda m: (indeks_tipe[m[0]], indeks_string[m[1]],
                       indeks_proto[m[2]]),
    )
    indeks_method = {m: i for i, m in enumerate(method)}

    def ref(kelas, nama, proto_):
        return indeks_method[(kelas, nama, proto_)]

    # -- pengkode instruksi -------------------------------------------------
    def format_21c(op, reg, indeks):
        return struct.pack("<HH", (reg << 8) | op, indeks)

    def format_35c(op, reg, indeks):
        daftar = list(reg) + [0] * (5 - len(reg))
        return struct.pack(
            "<HHH",
            (len(reg) << 12) | (daftar[4] << 8) | op,
            indeks,
            daftar[0] | (daftar[1] << 4) | (daftar[2] << 8)
            | (daftar[3] << 12),
        )

    def const_string(reg, teks):
        return format_21c(0x1A, reg, indeks_string[teks])

    def new_instance(reg, deskriptor):
        return format_21c(0x22, reg, indeks_tipe[deskriptor])

    kembali = struct.pack("<H", 0x000E)  # return-void

    # <clinit>: v0 = "dzeck"; System.loadLibrary(v0); return
    kode_clinit = (
        const_string(0, "dzeck")
        + format_35c(0x71, [0],
                     ref("Ljava/lang/System;", "loadLibrary", PROTO_STRING))
        + kembali
    )
    # <init>: super.<init>(); return        (v0 = this)
    kode_init = (
        format_35c(0x70, [0],
                   ref("Landroid/app/Activity;", "<init>", PROTO_VOID))
        + kembali
    )
    # onCreate: v0=WebView, v1=WebSettings/String, v2=1, v3=Thread,
    #           v4=this, v5=Bundle
    kode_oncreate = b"".join([
        format_35c(0x6F, [4, 5],  # invoke-super
                   ref("Landroid/app/Activity;", "onCreate", PROTO_BUNDLE)),
        new_instance(0, "Landroid/webkit/WebView;"),
        format_35c(0x70, [0, 4],  # invoke-direct WebView.<init>(Context)
                   ref("Landroid/webkit/WebView;", "<init>", PROTO_CONTEXT)),
        format_35c(0x6E, [0],  # invoke-virtual getSettings
                   ref("Landroid/webkit/WebView;", "getSettings",
                       PROTO_WEBSETTINGS)),
        struct.pack("<H", (1 << 8) | 0x0C),  # move-result-object v1
        struct.pack("<H", (1 << 12) | (2 << 8) | 0x12),  # const/4 v2, 1
        format_35c(0x6E, [1, 2],
                   ref("Landroid/webkit/WebSettings;",
                       "setJavaScriptEnabled", PROTO_BOOLEAN)),
        format_35c(0x6E, [1, 2],
                   ref("Landroid/webkit/WebSettings;",
                       "setDomStorageEnabled", PROTO_BOOLEAN)),
        format_35c(0x6E, [4, 0],
                   ref("Landroid/app/Activity;", "setContentView",
                       PROTO_VIEW)),
        new_instance(3, "Ljava/lang/Thread;"),
        format_35c(0x70, [3, 4],  # invoke-direct Thread.<init>(Runnable)
                   ref("Ljava/lang/Thread;", "<init>", PROTO_RUNNABLE)),
        format_35c(0x6E, [3],
                   ref("Ljava/lang/Thread;", "start", PROTO_VOID)),
        const_string(1, URL_ASSET),
        format_35c(0x6E, [0, 1],
                   ref("Landroid/webkit/WebView;", "loadUrl", PROTO_STRING)),
        kembali,
    ])
    # run: this.mulai(); return             (v0 = this)
    kode_run = (
        format_35c(0x70, [0], ref(DESKRIPTOR_ACTIVITY, "mulai", PROTO_VOID))
        + kembali
    )

    # (method, akses, register, masuk, keluar, kode atau None untuk native)
    langsung = [
        ((DESKRIPTOR_ACTIVITY, "<clinit>", PROTO_VOID),
         AKSES_STATIC | AKSES_CONSTRUCTOR, 1, 0, 1, kode_clinit),
        ((DESKRIPTOR_ACTIVITY, "<init>", PROTO_VOID),
         AKSES_PUBLIC | AKSES_CONSTRUCTOR, 1, 1, 1, kode_init),
        ((DESKRIPTOR_ACTIVITY, "mulai", PROTO_VOID),
         AKSES_PRIVATE | AKSES_NATIVE, 0, 0, 0, None),
    ]
    virtual = [
        ((DESKRIPTOR_ACTIVITY, "onCreate", PROTO_BUNDLE),
         AKSES_PROTECTED, 6, 2, 2, kode_oncreate),
        ((DESKRIPTOR_ACTIVITY, "run", PROTO_VOID),
         AKSES_PUBLIC, 1, 1, 1, kode_run),
    ]
    langsung.sort(key=lambda m: indeks_method[m[0]])
    virtual.sort(key=lambda m: indeks_method[m[0]])

    # -- tata letak berkas --------------------------------------------------
    ukuran_header = 112
    off_string_ids = ukuran_header
    off_type_ids = off_string_ids + 4 * len(string)
    off_proto_ids = off_type_ids + 4 * len(tipe)
    off_method_ids = off_proto_ids + 12 * len(proto)
    off_class_defs = off_method_ids + 8 * len(method)
    off_data = off_class_defs + 32

    berkas = bytearray(b"\x00" * off_data)

    def sejajarkan4():
        while len(berkas) % 4:
            berkas.append(0)

    # string_data
    off_string_data = []
    for teks in string:
        off_string_data.append(len(berkas))
        berkas += _uleb128(len(teks.encode("utf-16-le")) // 2)
        berkas += _mutf8(teks)
        berkas += b"\x00"

    # type_list untuk parameter proto dan interfaces (tanpa duplikat)
    sejajarkan4()
    off_type_list_awal = len(berkas)
    off_daftar_tipe = {}

    def tulis_daftar_tipe(deskriptor):
        kunci = tuple(deskriptor)
        if kunci not in off_daftar_tipe:
            sejajarkan4()
            off_daftar_tipe[kunci] = len(berkas)
            berkas.extend(struct.pack("<I", len(kunci)))
            for d in kunci:
                berkas.extend(struct.pack("<H", indeks_tipe[d]))
            if len(kunci) % 2:
                berkas.extend(b"\x00\x00")
        return off_daftar_tipe[kunci]

    off_parameter = {}
    for p in proto:
        if p[1]:
            off_parameter[p] = tulis_daftar_tipe(p[1])
    off_interfaces = tulis_daftar_tipe(["Ljava/lang/Runnable;"])
    jumlah_type_list = len(off_daftar_tipe)

    # code_item (sejajar 4 byte)
    off_kode = {}
    off_code_item_awal = None
    for definisi in langsung + virtual:
        kunci, _akses, register, masuk, keluar, kode = definisi
        if kode is None:
            off_kode[kunci] = 0
            continue
        sejajarkan4()
        if off_code_item_awal is None:
            off_code_item_awal = len(berkas)
        off_kode[kunci] = len(berkas)
        berkas += struct.pack("<HHHHII", register, masuk, keluar, 0, 0,
                              len(kode) // 2)
        berkas += kode

    # class_data_item
    off_class_data = len(berkas)
    berkas += _uleb128(0)  # static_fields
    berkas += _uleb128(0)  # instance_fields
    berkas += _uleb128(len(langsung))
    berkas += _uleb128(len(virtual))
    for kelompok in (langsung, virtual):
        sebelumnya = 0
        for kunci, akses, _r, _m, _k, _kode in kelompok:
            idx = indeks_method[kunci]
            berkas += _uleb128(idx - sebelumnya)
            berkas += _uleb128(akses)
            berkas += _uleb128(off_kode[kunci])
            sebelumnya = idx

    # map_list (sejajar 4 byte, entri urut menurut offset)
    sejajarkan4()
    off_map = len(berkas)
    entri_map = [
        (0x0000, 1, 0),                              # header
        (0x0001, len(string), off_string_ids),       # string_id
        (0x0002, len(tipe), off_type_ids),           # type_id
        (0x0003, len(proto), off_proto_ids),         # proto_id
        (0x0005, len(method), off_method_ids),       # method_id
        (0x0006, 1, off_class_defs),                 # class_def
        (0x2002, len(string), off_string_data[0]),   # string_data
        (0x1001, jumlah_type_list, off_type_list_awal),  # type_list
        (0x2001, sum(1 for d in langsung + virtual if d[5] is not None),
         off_code_item_awal),                        # code_item
        (0x2000, 1, off_class_data),                 # class_data
        (0x1000, 1, off_map),                        # map_list
    ]
    entri_map.sort(key=lambda e: e[2])
    berkas += struct.pack("<I", len(entri_map))
    for jenis, jumlah, offset in entri_map:
        berkas += struct.pack("<HHII", jenis, 0, jumlah, offset)

    # -- isi bagian id dan class_def ---------------------------------------
    for i, offset in enumerate(off_string_data):
        struct.pack_into("<I", berkas, off_string_ids + 4 * i, offset)
    for i, deskriptor in enumerate(tipe):
        struct.pack_into("<I", berkas, off_type_ids + 4 * i,
                         indeks_string[deskriptor])
    for i, p in enumerate(proto):
        struct.pack_into(
            "<III", berkas, off_proto_ids + 12 * i,
            indeks_string[_shorty(p)], indeks_tipe[p[0]],
            off_parameter.get(p, 0))
    for i, (kelas, nama, p) in enumerate(method):
        struct.pack_into(
            "<HHI", berkas, off_method_ids + 8 * i,
            indeks_tipe[kelas], indeks_proto[p], indeks_string[nama])
    struct.pack_into(
        "<IIIIIIII", berkas, off_class_defs,
        indeks_tipe[DESKRIPTOR_ACTIVITY],       # class_idx
        AKSES_PUBLIC,                           # access_flags
        indeks_tipe["Landroid/app/Activity;"],  # superclass_idx
        off_interfaces,                         # interfaces_off
        TIDAK_ADA,                              # source_file_idx
        0,                                      # annotations_off
        off_class_data,                         # class_data_off
        0)                                      # static_values_off

    # -- header, tanda tangan SHA-1, checksum Adler-32 ----------------------
    berkas[0:8] = b"dex\n035\x00"
    struct.pack_into(
        "<20I", berkas, 32,
        len(berkas),          # file_size
        ukuran_header,        # header_size
        0x12345678,           # endian_tag
        0, 0,                 # link_size, link_off
        off_map,              # map_off
        len(string), off_string_ids,
        len(tipe), off_type_ids,
        len(proto), off_proto_ids,
        0, 0,                 # field_ids (tidak ada field)
        len(method), off_method_ids,
        1, off_class_defs,    # class_defs
        len(berkas) - off_data, off_data)
    berkas[12:32] = hashlib.sha1(bytes(berkas[32:])).digest()
    struct.pack_into("<I", berkas, 8,
                     zlib.adler32(bytes(berkas[12:])) & 0xFFFFFFFF)
    return bytes(berkas)


# ---------------------------------------------------------------------------
# Assets
# ---------------------------------------------------------------------------

def _index_templat(label):
    judul = html.escape(label)
    return (
        "<!DOCTYPE html>\n"
        '<html lang="id">\n<head>\n<meta charset="utf-8">\n'
        '<meta name="viewport" content="width=device-width, '
        'initial-scale=1">\n'
        f"<title>{judul}</title>\n"
        "<style>body{font-family:sans-serif;margin:2rem;line-height:1.5}"
        "</style>\n</head>\n<body>\n"
        f"<h1>{judul}</h1>\n"
        "<p>Aplikasi DZECK berjalan. Ganti berkas "
        "<code>assets/index.html</code> ini dengan antarmuka aplikasi "
        "Anda.</p>\n</body>\n</html>\n"
    ).encode("utf-8")


def baca_assets(dir_assets, label):
    """Baca assets menjadi dict nama-zip -> isi, selalu ada index.html."""
    hasil = {}
    if dir_assets is not None:
        akar = Path(dir_assets)
        if not akar.exists():
            raise KesalahanApk(
                f"direktori assets tidak ditemukan: {dir_assets}")
        if not akar.is_dir():
            raise KesalahanApk(
                f"--assets-dir bukan direktori: {dir_assets}")
        for jalur in sorted(akar.rglob("*")):
            relatif = jalur.relative_to(akar)
            if jalur.is_symlink():
                raise KesalahanApk(
                    "assets tidak boleh berisi symlink: "
                    f"{relatif.as_posix()}")
            if jalur.is_dir():
                continue
            if not jalur.is_file():
                raise KesalahanApk(
                    f"assets berisi berkas khusus: {relatif.as_posix()}")
            nama = "assets/" + relatif.as_posix()
            if "\\" in nama or ".." in relatif.parts:
                raise KesalahanApk(f"nama assets tidak sah: {nama}")
            try:
                hasil[nama] = jalur.read_bytes()
            except OSError as galat:
                raise KesalahanApk(
                    f"gagal membaca assets {relatif.as_posix()}: {galat}")
    if "assets/index.html" not in hasil:
        hasil["assets/index.html"] = _index_templat(label)
    return dict(sorted(hasil.items()))


# ---------------------------------------------------------------------------
# Tanda tangan JAR v1
# ---------------------------------------------------------------------------

def _bungkus_baris(nama, nilai):
    """Baris manifest; dibungkus per 72 byte sesuai spesifikasi JAR."""
    baris = f"{nama}: {nilai}".encode("utf-8")
    potongan = []
    while len(baris) > 72:
        potong = 72
        while potong > 0 and 0x80 <= baris[potong] <= 0xBF:
            potong -= 1  # jangan memotong di tengah karakter UTF-8
        potongan.append(baris[:potong])
        baris = b" " + baris[potong:]
    potongan.append(baris)
    return b"\r\n".join(potongan) + b"\r\n"


def _digest64(data):
    return base64.b64encode(hashlib.sha256(data).digest()).decode("ascii")


def buat_manifest_mf(entri):
    """MANIFEST.MF plus dict nama -> byte seksi manifest-nya."""
    seksi = {}
    hasil = bytearray()
    hasil += _bungkus_baris("Manifest-Version", "1.0")
    hasil += _bungkus_baris("Created-By", PEMBUAT)
    hasil += b"\r\n"
    for nama, isi in entri.items():
        bagian = bytearray()
        bagian += _bungkus_baris("Name", nama)
        bagian += _bungkus_baris("SHA-256-Digest", _digest64(isi))
        bagian += b"\r\n"
        seksi[nama] = bytes(bagian)
        hasil += bagian
    return bytes(hasil), seksi


def buat_cert_sf(manifest_mf, seksi):
    hasil = bytearray()
    hasil += _bungkus_baris("Signature-Version", "1.0")
    hasil += _bungkus_baris("Created-By", PEMBUAT)
    hasil += _bungkus_baris("SHA-256-Digest-Manifest",
                            _digest64(manifest_mf))
    hasil += b"\r\n"
    for nama, bagian in seksi.items():
        hasil += _bungkus_baris("Name", nama)
        hasil += _bungkus_baris("SHA-256-Digest", _digest64(bagian))
        hasil += b"\r\n"
    return bytes(hasil)


def _jalankan_openssl(argumen, keterangan):
    try:
        proses = subprocess.run(
            ["openssl"] + argumen,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=60,
        )
    except FileNotFoundError:
        raise KesalahanApk(
            "program openssl tidak ditemukan di PATH; "
            "openssl wajib untuk tanda tangan JAR v1")
    except subprocess.TimeoutExpired:
        raise KesalahanApk(f"openssl terlalu lama saat {keterangan}")
    if proses.returncode != 0:
        pesan = proses.stderr.decode("utf-8", "replace").strip()
        baris_terakhir = pesan.splitlines()[-1] if pesan else ""
        raise KesalahanApk(
            f"gagal {keterangan} dengan openssl"
            + (f": {baris_terakhir}" if baris_terakhir else ""))
    return proses.stdout


def _periksa_kunci_sertifikat(jalur_kunci, jalur_sertifikat):
    kunci_publik_sertifikat = _jalankan_openssl(
        ["x509", "-in", str(jalur_sertifikat), "-pubkey", "-noout"],
        "membaca sertifikat (pastikan format PEM)")
    kunci_publik_kunci = _jalankan_openssl(
        ["pkey", "-in", str(jalur_kunci), "-pubout"],
        "membaca kunci privat (pastikan format PEM tanpa passphrase)")
    if kunci_publik_sertifikat.strip() != kunci_publik_kunci.strip():
        raise KesalahanApk(
            "kunci privat dan sertifikat tidak berpasangan")
    # openssl x509 -checkend 0 keluar bukan-nol bila sudah kedaluwarsa.
    proses = subprocess.run(
        ["openssl", "x509", "-in", str(jalur_sertifikat),
         "-checkend", "0", "-noout"],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL, timeout=60)
    if proses.returncode != 0:
        raise KesalahanApk(
            "sertifikat sudah kedaluwarsa; buat sertifikat baru")


def tanda_tangani(cert_sf, jalur_kunci, jalur_sertifikat, dir_sementara):
    """CERT.RSA: blok PKCS#7 (DER) atas CERT.SF, tanpa atribut S/MIME."""
    jalur_sf = Path(dir_sementara) / "CERT.SF"
    jalur_rsa = Path(dir_sementara) / "CERT.RSA"
    jalur_sf.write_bytes(cert_sf)
    _jalankan_openssl(
        ["smime", "-sign", "-binary",
         "-in", str(jalur_sf),
         "-signer", str(jalur_sertifikat),
         "-inkey", str(jalur_kunci),
         "-outform", "DER", "-out", str(jalur_rsa),
         "-md", "sha256", "-noattr", "-nodetach"],
        "menandatangani CERT.SF")
    return jalur_rsa.read_bytes()


# ---------------------------------------------------------------------------
# Penulisan APK (zip stored, lib sejajar 16384)
# ---------------------------------------------------------------------------

def _extra_sejajar(offset_saat_ini, nama):
    """Extra field bantalan agar data entri mulai sejajar SEJAJAR_LIB."""
    awal_data = offset_saat_ini + 30 + len(nama.encode("utf-8"))
    perlu = (-awal_data) % SEJAJAR_LIB
    if perlu == 0:
        return b""
    if perlu < 4:  # extra field minimal 4 byte (id + ukuran)
        perlu += SEJAJAR_LIB
    # 0xD935 adalah id extra field bantalan penyelarasan ala zipalign.
    return struct.pack("<HH", 0xD935, perlu - 4) + b"\x00" * (perlu - 4)


def tulis_apk(jalur_keluaran, entri_meta, entri_isi):
    """Tulis APK ke berkas sementara lalu ganti keluaran secara atomik."""
    keluaran = Path(jalur_keluaran)
    if keluaran.parent and not keluaran.parent.exists():
        keluaran.parent.mkdir(parents=True, exist_ok=True)
    fd, jalur_sementara = tempfile.mkstemp(
        prefix=keluaran.name + ".", suffix=".tmp",
        dir=str(keluaran.parent) if str(keluaran.parent) else ".")
    try:
        with os.fdopen(fd, "wb") as berkas:
            with zipfile.ZipFile(berkas, "w",
                                 compression=zipfile.ZIP_STORED) as arsip:
                for nama, isi in list(entri_meta.items()) \
                        + list(entri_isi.items()):
                    info = zipfile.ZipInfo(nama, date_time=TANGGAL_ZIP)
                    info.compress_type = zipfile.ZIP_STORED
                    info.create_system = 3  # Unix, agar izin berkas terbaca
                    info.external_attr = (
                        0o755 if nama == NAMA_LIB else 0o644) << 16
                    if nama == NAMA_LIB:
                        berkas.flush()
                        info.extra = _extra_sejajar(berkas.tell(), nama)
                    arsip.writestr(info, isi)
        _periksa_sejajar_lib(jalur_sementara)
        os.chmod(jalur_sementara, 0o644)  # mkstemp membuat berkas 0600
        os.replace(jalur_sementara, keluaran)
    except BaseException:
        try:
            os.unlink(jalur_sementara)
        except OSError:
            pass
        raise
    return keluaran.stat().st_size


def _periksa_sejajar_lib(jalur_apk):
    with zipfile.ZipFile(jalur_apk) as arsip:
        rusak = arsip.testzip()
        if rusak is not None:
            raise KesalahanApk(f"entri zip rusak setelah ditulis: {rusak}")
        info = arsip.getinfo(NAMA_LIB)
    with open(jalur_apk, "rb") as berkas:
        berkas.seek(info.header_offset)
        kepala = berkas.read(30)
    if len(kepala) != 30 or kepala[:4] != b"PK\x03\x04":
        raise KesalahanApk("kepala lokal zip libdzeck.so tidak sah")
    panjang_nama, panjang_extra = struct.unpack_from("<HH", kepala, 26)
    offset_data = info.header_offset + 30 + panjang_nama + panjang_extra
    if offset_data % SEJAJAR_LIB != 0:
        raise KesalahanApk(
            f"offset data {NAMA_LIB} tidak sejajar {SEJAJAR_LIB} byte")


# ---------------------------------------------------------------------------
# Validasi masukan
# ---------------------------------------------------------------------------

POLA_PAKET = re.compile(
    r"^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*)+$")


def _bilangan_bulat(teks):
    try:
        return int(teks, 10)
    except ValueError:
        raise argparse.ArgumentTypeError(
            f"bukan bilangan bulat: {teks!r}")


def periksa_argumen(arg):
    if not arg.native:
        raise KesalahanApk("--native wajib diberikan (jalur libdzeck.so)")
    if not arg.output:
        raise KesalahanApk("--output wajib diberikan (jalur APK keluaran)")
    if not POLA_PAKET.match(arg.package):
        raise KesalahanApk(
            f"nama paket tidak sah: {arg.package!r} "
            "(contoh sah: id.dzeck.app)")
    if not arg.label.strip() or "\x00" in arg.label:
        raise KesalahanApk("--label tidak boleh kosong")
    if not arg.version_name.strip() or "\x00" in arg.version_name:
        raise KesalahanApk("--version-name tidak boleh kosong")
    if not 1 <= arg.version_code <= 2100000000:
        raise KesalahanApk(
            "--version-code harus antara 1 dan 2100000000")
    if arg.min_sdk < 21:
        raise KesalahanApk("--min-sdk minimal 21")
    if arg.target_sdk > 28:
        raise KesalahanApk(
            "--target-sdk maksimal 28: builder ini hanya memberi tanda "
            "tangan JAR v1, sedangkan aplikasi yang menargetkan "
            "Android 11 (API 30) ke atas wajib tanda tangan v2+")
    if arg.min_sdk > arg.target_sdk:
        raise KesalahanApk(
            "--min-sdk tidak boleh lebih besar dari --target-sdk")
    if bool(arg.key) != bool(arg.cert):
        raise KesalahanApk("--key dan --cert wajib diberikan berpasangan")
    if arg.debug_key_out and arg.key:
        raise KesalahanApk(
            "--debug-key-out hanya untuk kunci debug yang dibuat "
            "otomatis, bukan bersama --key/--cert")
    for nama, jalur in (("--key", arg.key), ("--cert", arg.cert)):
        if jalur and not Path(jalur).is_file():
            raise KesalahanApk(f"berkas {nama} tidak ditemukan: {jalur}")
    if arg.debug_key_out and \
            Path(arg.debug_key_out).resolve() == \
            Path(arg.output).resolve():
        raise KesalahanApk(
            "--debug-key-out tidak boleh sama dengan --output")
    if not str(arg.output).lower().endswith(".apk"):
        print("Peringatan: --output tidak berakhiran .apk",
              file=sys.stderr)


def baca_native(jalur):
    berkas = Path(jalur)
    if not berkas.is_file():
        raise KesalahanApk(f"berkas native tidak ditemukan: {jalur}")
    isi = berkas.read_bytes()
    if len(isi) < 64 or isi[:4] != b"\x7fELF":
        raise KesalahanApk(
            f"berkas native bukan ELF: {jalur} "
            "(harapkan libdzeck.so hasil target android-so)")
    if isi[4] != 2:
        raise KesalahanApk("berkas native harus ELF 64-bit (arm64-v8a)")
    if isi[5] != 1:
        raise KesalahanApk("berkas native harus ELF little-endian")
    jenis, mesin = struct.unpack_from("<HH", isi, 16)
    if mesin != 183:  # EM_AARCH64
        raise KesalahanApk(
            f"berkas native bukan AArch64 (e_machine={mesin}, harus 183)")
    if jenis != 3:  # ET_DYN
        raise KesalahanApk(
            "berkas native harus shared object (ET_DYN), "
            f"bukan e_type={jenis}")
    return isi


# ---------------------------------------------------------------------------
# Program utama
# ---------------------------------------------------------------------------

class PenguraiArgumen(argparse.ArgumentParser):
    def error(self, pesan):
        self.print_usage(sys.stderr)
        self.exit(2, f"Kesalahan: {pesan}\n")


def buat_pengurai():
    pengurai = PenguraiArgumen(
        prog="buat_apk.py",
        description=(
            "Bangun APK DZECK tanpa Java/Android SDK: manifest biner "
            "AXML, classes.dex minimal, assets, libdzeck.so ARM64 "
            "sejajar 16384 byte, tanda tangan JAR v1 via openssl."),
        epilog=(
            "Kelas DEX/JNI selalu id.dzeck.app.MainActivity; pustaka "
            "native wajib menyediakan "
            "Java_id_dzeck_app_MainActivity_mulai. Tanpa --key/--cert "
            "dibuat kunci debug sementara yang tidak disimpan, kecuali "
            "diminta lewat --debug-key-out. Target SDK dibatasi 28 "
            "karena tanda tangan hanya JAR v1."),
    )
    pengurai.add_argument("--native",
                          help="wajib: jalur libdzeck.so ARM64 "
                               "(ELF AArch64)")
    pengurai.add_argument("--assets-dir",
                          help="direktori assets; index.html di dalamnya "
                               "dipakai apa adanya, bila tidak ada "
                               "dipakai templat bawaan")
    pengurai.add_argument("--output",
                          help="wajib: jalur APK keluaran")
    pengurai.add_argument("--package", default="id.dzeck.app",
                          help="nama paket aplikasi "
                               "(bawaan: id.dzeck.app)")
    pengurai.add_argument("--label", default="Aplikasi DZECK",
                          help="label aplikasi (bawaan: Aplikasi DZECK)")
    pengurai.add_argument("--version-code", type=_bilangan_bulat,
                          default=1, help="kode versi (bawaan: 1)")
    pengurai.add_argument("--version-name", default="1.0.0",
                          help="nama versi (bawaan: 1.0.0)")
    pengurai.add_argument("--min-sdk", type=_bilangan_bulat, default=26,
                          help="SDK minimum (bawaan: 26)")
    pengurai.add_argument("--target-sdk", type=_bilangan_bulat,
                          default=28,
                          help="SDK target, maksimal 28 "
                               "(bawaan: 28)")
    pengurai.add_argument("--key",
                          help="kunci privat PEM untuk tanda tangan "
                               "(berpasangan dengan --cert)")
    pengurai.add_argument("--cert",
                          help="sertifikat PEM untuk tanda tangan "
                               "(berpasangan dengan --key)")
    pengurai.add_argument("--debug-key-out",
                          help="simpan kunci privat debug yang dibuat "
                               "otomatis ke jalur ini (izin 0600); "
                               "tanpa opsi ini kunci debug dibuang")
    return pengurai


def jalankan(arg):
    periksa_argumen(arg)
    isi_native = baca_native(arg.native)
    assets = baca_assets(arg.assets_dir, arg.label)

    manifest = bangun_manifest(arg.package, arg.label, arg.version_code,
                               arg.version_name, arg.min_sdk,
                               arg.target_sdk)
    dex = bangun_dex()

    entri_isi = {"AndroidManifest.xml": manifest, "classes.dex": dex}
    entri_isi.update(assets)
    entri_isi[NAMA_LIB] = isi_native

    manifest_mf, seksi = buat_manifest_mf(entri_isi)
    cert_sf = buat_cert_sf(manifest_mf, seksi)

    with tempfile.TemporaryDirectory(prefix="dzeck-apk-") as dir_sementara:
        if arg.key:
            jalur_kunci, jalur_sertifikat = arg.key, arg.cert
            _periksa_kunci_sertifikat(jalur_kunci, jalur_sertifikat)
            keterangan_tanda = "kunci/sertifikat dari --key/--cert"
        else:
            jalur_kunci = str(Path(dir_sementara) / "debug-key.pem")
            jalur_sertifikat = str(Path(dir_sementara) / "debug-cert.pem")
            _jalankan_openssl(
                ["req", "-x509", "-newkey", "rsa:2048",
                 "-keyout", jalur_kunci, "-out", jalur_sertifikat,
                 "-days", "10000", "-nodes", "-sha256",
                 "-subj", "/CN=DZECK Debug/O=DZECK/C=ID"],
                "membuat kunci dan sertifikat debug")
            keterangan_tanda = "kunci debug sementara"
        cert_rsa = tanda_tangani(cert_sf, jalur_kunci, jalur_sertifikat,
                                 dir_sementara)
        entri_meta = {
            "META-INF/MANIFEST.MF": manifest_mf,
            "META-INF/CERT.SF": cert_sf,
            "META-INF/CERT.RSA": cert_rsa,
        }
        ukuran = tulis_apk(arg.output, entri_meta, entri_isi)

        if arg.debug_key_out:
            tujuan = Path(arg.debug_key_out)
            if tujuan.parent and not tujuan.parent.exists():
                tujuan.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(jalur_kunci, tujuan)
            os.chmod(tujuan, 0o600)
            print(f"Kunci debug disimpan ke {tujuan} (izin 0600). "
                  "Sertifikatnya dapat diambil dari META-INF/CERT.RSA "
                  "di dalam APK bila ingin menandatangani ulang "
                  "dengan identitas yang sama.")

    print(f"APK dibuat: {arg.output} ({ukuran} byte)")
    print(f"  paket {arg.package}, label {arg.label!r}, "
          f"versi {arg.version_name} ({arg.version_code}), "
          f"SDK {arg.min_sdk}-{arg.target_sdk}")
    print(f"  {len(entri_meta) + len(entri_isi)} entri stored, "
          f"{NAMA_LIB} sejajar {SEJAJAR_LIB} byte, "
          f"tanda tangan JAR v1 ({keterangan_tanda})")
    return 0


def main(argv=None):
    arg = buat_pengurai().parse_args(argv)
    try:
        return jalankan(arg)
    except KesalahanApk as galat:
        print(f"Kesalahan: {galat}", file=sys.stderr)
        return 1
    except OSError as galat:
        print(f"Kesalahan: {galat}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
