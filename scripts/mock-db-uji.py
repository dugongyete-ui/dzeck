#!/usr/bin/env python3
"""Uji unit mesin SQL mock (scripts/mock-webapi.py MesinSql).

Cepat, tanpa membangun DZECK: membuktikan mock database
stateful (CRUD/WHERE/ORDER/LIMIT/COUNT/transaksi/galat).
Bukti lewat klien DZECK sungguhan ada di
scripts/webapi-test.sh.

    python3 scripts/mock-db-uji.py
"""

import importlib.util
import pathlib
import sys

jalur = pathlib.Path(__file__).with_name("mock-webapi.py")
spec = importlib.util.spec_from_file_location("mock_webapi",
                                              jalur)
modul = importlib.util.module_from_spec(spec)
spec.loader.exec_module(modul)
MesinSql, GalatSql = modul.MesinSql, modul.GalatSql

lulus = total = 0


def catat(nama, ok):
    global lulus, total
    total += 1
    if ok:
        lulus += 1
        print(f"LULUS: {nama}")
    else:
        print(f"GAGAL: {nama}")


m = MesinSql()
h = m.jalankan("SELECT id, nama, catatan FROM pengguna")
catat("seed pengguna 2 baris + NULL",
      h["baris"] == [["1", "Ani", None],
                     ["2", "Budi", "aktif"]])
h = m.jalankan("INSERT INTO pengguna (nama) VALUES ('Citra')")
catat("INSERT id otomatis 3",
      h["tag"] == "INSERT 0 1" and h["id_sisip"] == 3)
h = m.jalankan("SELECT nama FROM pengguna WHERE id = $1",
               ["3"])
catat("sisipan terbaca lagi lewat parameter",
      h["baris"] == [["Citra"]])
m.jalankan("UPDATE pengguna SET catatan = 'aktif' "
           "WHERE nama = 'Citra'")
h = m.jalankan("SELECT COUNT(*) FROM pengguna "
               "WHERE catatan IS NOT NULL")
catat("UPDATE + COUNT + IS NOT NULL", h["baris"] == [["2"]])
h = m.jalankan("SELECT nama FROM pengguna "
               "ORDER BY id DESC LIMIT 1 OFFSET 1")
catat("ORDER BY DESC + LIMIT/OFFSET",
      h["baris"] == [["Budi"]])
m.jalankan("BEGIN")
m.jalankan("DELETE FROM pengguna WHERE id = 1")
dalam = m.jalankan("SELECT COUNT(*) FROM pengguna")
m.jalankan("ROLLBACK")
sesudah = m.jalankan("SELECT COUNT(*) FROM pengguna")
catat("BEGIN/DELETE/ROLLBACK",
      dalam["baris"] == [["2"]]
      and sesudah["baris"] == [["3"]])
m.jalankan("CREATE TABLE barang "
           "(id int, nama text, harga int)")
m.jalankan("INSERT INTO barang (nama, harga) "
           "VALUES ('pensil', 3000), ('buku', 12000)")
h = m.jalankan("SELECT nama FROM barang "
               "WHERE harga > 5000 AND nama LIKE 'b%'")
catat("CREATE/INSERT multi/WHERE AND+LIKE",
      h["baris"] == [["buku"]])
h = m.jalankan("SELECT 1")
catat("SELECT literal", h["baris"] == [["1"]])
try:
    m.jalankan("SELECT * FROM tidak_ada")
    catat("tabel tak dikenal galat 42P01", False)
except GalatSql as e:
    catat("tabel tak dikenal galat 42P01",
          e.sqlstate == "42P01" and e.kode_mysql == 1146)
try:
    m.jalankan("INSERT INTO pengguna (id, nama) "
               "VALUES (1, 'Duplikat')")
    catat("id duplikat galat 23505", False)
except GalatSql as e:
    catat("id duplikat galat 23505", e.sqlstate == "23505")
try:
    m.jalankan("GRANT ALL ON pengguna TO ani")
    catat("SQL di luar subset ditolak", False)
except GalatSql as e:
    catat("SQL di luar subset ditolak", e.sqlstate == "42601")

print(f"RINGKASAN MOCK-DB: {lulus}/{total} lulus")
sys.exit(0 if lulus == total else 1)
