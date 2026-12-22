#!/usr/bin/env python3
"""Mock server protokol untuk scripts/webapi-test.sh.

Meniru subset protokol kabel Redis (RESP2), PostgreSQL
(frontend/backend v3, auth trust/cleartext/MD5/SCRAM),
dan MySQL/MariaDB (handshake, mysql_native_password,
caching_sha2_password, auth switch, COM_QUERY) secukupnya
untuk membuktikan klien DZECK stdlib/redis.dzeck,
stdlib/postgres.dzeck, dan stdlib/mysql.dzeck tanpa
server nyata. Bukan server sungguhan, tapi stateful:
Redis menyimpan string/hash/list/set + kedaluwarsa, dan
PostgreSQL/MySQL berbagi mesin SQL kecil (MesinSql di
bawah): tabel sungguhan di memori dengan CREATE/DROP,
INSERT id-otomatis, SELECT/WHERE/ORDER BY/LIMIT/COUNT,
UPDATE, DELETE, dan BEGIN/COMMIT/ROLLBACK. SQL di luar
subset itu ditolak dengan sqlstate, bukan dijawab palsu.
Seed awal tabel pengguna (1 Ani, 2 Budi) sama untuk
kedua protokol.

Pemakaian:
    mock-webapi.py redis    --port-file F [--sandi S]
    mock-webapi.py postgres --port-file F [--auth trust|cleartext|md5|scram]
                            [--pengguna U] [--sandi S]
    mock-webapi.py mysql    --port-file F [--plugin native|caching|switch]
                            [--sandi S] [--cache-dingin]
"""

import argparse
import base64
import copy
import hashlib
import hmac
import re
import socket
import struct
import sys
import threading
import time


def dengarkan(port_file):
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", 0))
    srv.listen(16)
    with open(port_file, "w", encoding="utf-8") as f:
        f.write(str(srv.getsockname()[1]))
    return srv


def layani(srv, penangan):
    while True:
        try:
            conn, _ = srv.accept()
        except OSError:
            return
        t = threading.Thread(target=penangan, args=(conn,),
                             daemon=True)
        t.start()


class Pembaca:
    def __init__(self, conn):
        self.conn = conn
        self.buf = b""

    def tepat(self, n):
        while len(self.buf) < n:
            data = self.conn.recv(65536)
            if not data:
                raise ConnectionError("koneksi ditutup")
            self.buf += data
        hasil, self.buf = self.buf[:n], self.buf[n:]
        return hasil

    def baris_crlf(self):
        while b"\r\n" not in self.buf:
            data = self.conn.recv(65536)
            if not data:
                raise ConnectionError("koneksi ditutup")
            self.buf += data
        baris, self.buf = self.buf.split(b"\r\n", 1)
        return baris


# ---------------------------------------------------------------- Redis

class MockRedis:
    def __init__(self, sandi):
        self.sandi = sandi
        self.data = {}
        self.kedaluwarsa = {}
        self.kunci = threading.Lock()

    def tangani(self, conn):
        baca = Pembaca(conn)
        terautentikasi = not self.sandi
        try:
            while True:
                perintah = self.baca_perintah(baca)
                if perintah is None:
                    return
                if not perintah:
                    continue
                nama = perintah[0].decode("utf-8", "replace").upper()
                arg = perintah[1:]
                if nama == "AUTH":
                    sandi = arg[-1].decode() if arg else ""
                    if sandi == self.sandi:
                        terautentikasi = True
                        self.kirim(conn, b"+OK\r\n")
                    else:
                        self.kirim(conn, b"-WRONGPASS invalid "
                                    b"username-password pair\r\n")
                    continue
                if not terautentikasi:
                    self.kirim(conn, b"-NOAUTH Authentication "
                                b"required.\r\n")
                    continue
                if nama == "QUIT":
                    self.kirim(conn, b"+OK\r\n")
                    return
                self.kirim(conn, self.jalankan(nama, arg))
        except (ConnectionError, OSError):
            return
        finally:
            conn.close()

    def kirim(self, conn, data):
        # Kirim terpotong kecil supaya klien membuktikan
        # buffer balasan parsialnya.
        for i in range(0, len(data), 7):
            conn.sendall(data[i:i + 7])

    def baca_perintah(self, baca):
        try:
            baris = baca.baris_crlf()
        except ConnectionError:
            return None
        if not baris.startswith(b"*"):
            return [baris]
        jumlah = int(baris[1:])
        perintah = []
        for _ in range(jumlah):
            kepala = baca.baris_crlf()
            panjang = int(kepala[1:])
            isi = baca.tepat(panjang + 2)[:panjang]
            perintah.append(isi)
        return perintah

    @staticmethod
    def bulk(nilai):
        if nilai is None:
            return b"$-1\r\n"
        if isinstance(nilai, str):
            nilai = nilai.encode()
        return b"$" + str(len(nilai)).encode() + b"\r\n" \
            + nilai + b"\r\n"

    @staticmethod
    def array(item):
        hasil = b"*" + str(len(item)).encode() + b"\r\n"
        for satu in item:
            hasil += MockRedis.bulk(satu)
        return hasil

    def jalankan(self, nama, arg):
        with self.kunci:
            d = self.data
            # Kedaluwarsa ditegakkan saat akses, seperti
            # Redis sungguhan (bukan hanya dicatat).
            sekarang = time.time()
            for kunci in [k for k, batas
                          in self.kedaluwarsa.items()
                          if batas <= sekarang]:
                d.pop(kunci, None)
                self.kedaluwarsa.pop(kunci, None)
            if nama == "PING":
                return self.bulk(arg[0]) if arg else b"+PONG\r\n"
            if nama == "SELECT":
                return b"+OK\r\n"
            if nama == "SET":
                # SET k v [EX detik|PX ms] [NX|XX]
                opsi = [a.upper() for a in arg[2:]]
                if b"NX" in opsi and arg[0] in d:
                    return self.bulk(None)
                if b"XX" in opsi and arg[0] not in d:
                    return self.bulk(None)
                d[arg[0]] = ("string", arg[1])
                self.kedaluwarsa.pop(arg[0], None)
                for i, satu in enumerate(opsi):
                    if satu == b"EX" and i + 1 < len(opsi):
                        self.kedaluwarsa[arg[0]] = \
                            time.time() + int(opsi[i + 1])
                    if satu == b"PX" and i + 1 < len(opsi):
                        self.kedaluwarsa[arg[0]] = \
                            time.time() + int(opsi[i + 1]) / 1000
                return b"+OK\r\n"
            if nama == "GET":
                entri = d.get(arg[0])
                if entri is None:
                    return self.bulk(None)
                if entri[0] != "string":
                    return b"-WRONGTYPE Operation against a key " \
                        b"holding the wrong kind of value\r\n"
                return self.bulk(entri[1])
            if nama == "DEL":
                n = sum(1 for k in arg if d.pop(k, None) is not None)
                return b":" + str(n).encode() + b"\r\n"
            if nama == "EXISTS":
                return b":1\r\n" if arg[0] in d else b":0\r\n"
            if nama == "INCR":
                entri = d.get(arg[0], ("string", b"0"))
                nilai = int(entri[1]) + 1
                d[arg[0]] = ("string", str(nilai).encode())
                return b":" + str(nilai).encode() + b"\r\n"
            if nama == "EXPIRE":
                if arg[0] not in d:
                    return b":0\r\n"
                self.kedaluwarsa[arg[0]] = time.time() \
                    + int(arg[1])
                return b":1\r\n"
            if nama == "TTL":
                if arg[0] not in d:
                    return b":-2\r\n"
                batas = self.kedaluwarsa.get(arg[0])
                if batas is None:
                    return b":-1\r\n"
                return b":" + str(max(0, int(
                    batas - time.time()))).encode() + b"\r\n"
            if nama == "HSET":
                entri = d.setdefault(arg[0], ("hash", {}))
                baru = 0 if arg[1] in entri[1] else 1
                entri[1][arg[1]] = arg[2]
                return b":" + str(baru).encode() + b"\r\n"
            if nama == "HGET":
                entri = d.get(arg[0])
                if entri is None:
                    return self.bulk(None)
                return self.bulk(entri[1].get(arg[1]))
            if nama == "HGETALL":
                entri = d.get(arg[0])
                if entri is None:
                    return self.array([])
                item = []
                for k, v in entri[1].items():
                    item += [k, v]
                return self.array(item)
            if nama in ("LPUSH", "RPUSH"):
                entri = d.setdefault(arg[0], ("list", []))
                if nama == "LPUSH":
                    entri[1].insert(0, arg[1])
                else:
                    entri[1].append(arg[1])
                return b":" + str(len(entri[1])).encode() + b"\r\n"
            if nama == "LRANGE":
                entri = d.get(arg[0])
                if entri is None:
                    return self.array([])
                mulai, akhir = int(arg[1]), int(arg[2])
                daftar = entri[1]
                if akhir < 0:
                    akhir = len(daftar) + akhir
                return self.array(daftar[mulai:akhir + 1])
            if nama == "SADD":
                entri = d.setdefault(arg[0], ("set", []))
                if arg[1] in entri[1]:
                    return b":0\r\n"
                entri[1].append(arg[1])
                return b":1\r\n"
            if nama in ("INCRBY", "DECR", "DECRBY"):
                entri = d.get(arg[0], ("string", b"0"))
                if entri[0] != "string":
                    return b"-WRONGTYPE Operation against a key " \
                        b"holding the wrong kind of value\r\n"
                delta = int(arg[1]) if nama != "DECR" else 1
                if nama in ("DECR", "DECRBY"):
                    delta = -delta
                nilai = int(entri[1]) + delta
                d[arg[0]] = ("string", str(nilai).encode())
                return b":" + str(nilai).encode() + b"\r\n"
            if nama == "APPEND":
                entri = d.get(arg[0], ("string", b""))
                if entri[0] != "string":
                    return b"-WRONGTYPE Operation against a key " \
                        b"holding the wrong kind of value\r\n"
                baru = entri[1] + arg[1]
                d[arg[0]] = ("string", baru)
                return b":" + str(len(baru)).encode() + b"\r\n"
            if nama == "TYPE":
                entri = d.get(arg[0])
                jenis = entri[0] if entri else "none"
                return b"+" + jenis.encode() + b"\r\n"
            if nama == "KEYS":
                import fnmatch
                pola = arg[0].decode("utf-8", "replace")
                cocok = [k for k in d
                         if fnmatch.fnmatch(
                             k.decode("utf-8", "replace"), pola)]
                return self.array(cocok)
            if nama == "SMEMBERS":
                entri = d.get(arg[0])
                return self.array(entri[1] if entri else [])
            return b"-ERR unknown command '" \
                + nama.lower().encode() + b"'\r\n"


# ---------------------------------------------------------------- Mesin SQL
# Mesin SQL kecil tapi stateful untuk mock PostgreSQL/MySQL:
# tabel sungguhan di memori (bukan jawaban kalengan per kata
# kunci). Subset: CREATE/DROP TABLE, INSERT (multi-baris,
# id otomatis), SELECT kolom/* /COUNT(*) dari tabel atau
# literal/parameter, WHERE (=, !=, <>, <, >, <=, >=, IS
# [NOT] NULL, LIKE, AND), ORDER BY, LIMIT/OFFSET, UPDATE,
# DELETE, BEGIN/COMMIT/ROLLBACK (snapshot; satu transaksi
# global per server mock), TRUNCATE. Di luar subset ->
# GalatSql dengan sqlstate, bukan jawaban palsu.



class GalatSql(Exception):
    def __init__(self, sqlstate, pesan, kode_mysql=1064):
        super().__init__(pesan)
        self.sqlstate = sqlstate
        self.pesan = pesan
        self.kode_mysql = kode_mysql


def pisah_atas(teks, pemisah=","):
    hasil, kini, dalam, kutip = [], "", 0, None
    i = 0
    while i < len(teks):
        c = teks[i]
        if kutip:
            kini += c
            if c == kutip:
                if i + 1 < len(teks) and teks[i + 1] == kutip:
                    kini += teks[i + 1]
                    i += 1
                else:
                    kutip = None
        elif c in "'\"`":
            kutip = c
            kini += c
        elif c == "(":
            dalam += 1
            kini += c
        elif c == ")":
            dalam -= 1
            kini += c
        elif c == pemisah and dalam == 0:
            hasil.append(kini.strip())
            kini = ""
        else:
            kini += c
        i += 1
    if kini.strip() != "":
        hasil.append(kini.strip())
    return hasil


def pisah_pernyataan(sql):
    return [s for s in pisah_atas(sql, ";") if s]


class MesinSql:
    def __init__(self):
        self.kunci = threading.Lock()
        self.tabel = {}
        self.snapshot = None
        self.id_sisip_terakhir = 0
        # Seed yang sama dengan mock lama supaya contoh/tes
        # lama tetap bermakna, kini sebagai tabel sungguhan.
        self.tabel["pengguna"] = {
            "kolom": [("id", "int"), ("nama", "text"),
                      ("catatan", "text")],
            "baris": [
                {"id": "1", "nama": "Ani", "catatan": None},
                {"id": "2", "nama": "Budi",
                 "catatan": "aktif"},
            ],
        }

    # -- util nilai -------------------------------------------------
    def nilai_literal(self, teks, param):
        t = teks.strip()
        m = re.fullmatch(r"\$(\d+)", t)
        if m:
            idx = int(m.group(1)) - 1
            return param[idx] if 0 <= idx < len(param) else None
        if t.upper() == "NULL":
            return None
        if t.upper() in ("TRUE", "FALSE"):
            return "true" if t.upper() == "TRUE" else "false"
        if len(t) >= 2 and t[0] == "'" and t[-1] == "'":
            return t[1:-1].replace("''", "'").replace("\\'", "'")
        if len(t) >= 2 and t[0] == '"' and t[-1] == '"':
            return t[1:-1].replace('""', '"')
        if re.fullmatch(r"-?\d+(\.\d+)?", t):
            return t
        raise GalatSql("42601",
                       f"nilai tidak dikenal: {t!r}")

    def banding(self, a, op, b):
        if op == "IS NULL":
            return a is None
        if op == "IS NOT NULL":
            return a is not None
        if a is None or b is None:
            return False
        if op == "LIKE":
            pola = "^" + re.escape(str(b)).replace(
                "%", ".*").replace("_", ".") + "$"
            return re.match(pola, str(a), re.S) is not None
        try:
            x, y = float(a), float(b)
        except (TypeError, ValueError):
            x, y = str(a), str(b)
        return {"=": x == y, "!=": x != y, "<>": x != y,
                "<": x < y, ">": x > y, "<=": x <= y,
                ">=": x >= y}[op]

    def saring(self, tabel, baris, where, param):
        if not where:
            return list(baris)
        hasil = []
        for satu in baris:
            ok = True
            for syarat in re.split(r"\s+AND\s+", where,
                                   flags=re.I):
                m = re.fullmatch(
                    r'"?(\w+)"?\s*(IS\s+NOT\s+NULL|IS\s+NULL|'
                    r"!=|<>|<=|>=|=|<|>|LIKE)\s*(.*)",
                    syarat.strip(), re.I | re.S)
                if not m:
                    raise GalatSql(
                        "42601",
                        f"WHERE belum didukung mock: {syarat!r}")
                kolom, op, sisa = m.group(1), \
                    re.sub(r"\s+", " ", m.group(2).upper()), \
                    m.group(3)
                if kolom not in [k for k, _ in tabel["kolom"]]:
                    raise GalatSql(
                        "42703",
                        f'column "{kolom}" does not exist',
                        1054)
                nilai = None if op.startswith("IS") else \
                    self.nilai_literal(sisa, param)
                if not self.banding(satu.get(kolom), op, nilai):
                    ok = False
                    break
            if ok:
                hasil.append(satu)
        return hasil

    def ambil_tabel(self, nama):
        tabel = self.tabel.get(nama.lower())
        if tabel is None:
            raise GalatSql(
                "42P01",
                f'relation "{nama}" does not exist', 1146)
        return tabel

    def hasil(self, kolom, baris, tag, terpengaruh=0):
        return {"kolom": kolom, "baris": baris, "tag": tag,
                "terpengaruh": terpengaruh,
                "id_sisip": self.id_sisip_terakhir}

    # -- eksekusi ---------------------------------------------------
    def jalankan(self, sql, param=()):
        with self.kunci:
            hasil = None
            for pernyataan in pisah_pernyataan(sql):
                hasil = self.satu(pernyataan, list(param))
            if hasil is None:
                hasil = self.hasil([], [], "OK")
            return hasil

    def satu(self, sql, param):
        s = sql.strip()
        atas = s.upper()
        if atas in ("BEGIN", "START TRANSACTION"):
            self.snapshot = copy.deepcopy(self.tabel)
            return self.hasil([], [], "BEGIN")
        if atas == "COMMIT":
            self.snapshot = None
            return self.hasil([], [], "COMMIT")
        if atas == "ROLLBACK":
            if self.snapshot is not None:
                self.tabel = self.snapshot
                self.snapshot = None
            return self.hasil([], [], "ROLLBACK")
        m = re.match(r"CREATE\s+TABLE\s+(IF\s+NOT\s+EXISTS\s+)?"
                     r'"?(\w+)"?\s*\((.*)\)\s*$', s, re.I | re.S)
        if m:
            nama = m.group(2).lower()
            if nama in self.tabel:
                if m.group(1):
                    return self.hasil([], [], "CREATE TABLE")
                raise GalatSql("42P07",
                               f'relation "{nama}" already '
                               "exists", 1050)
            kolom = []
            for definisi in pisah_atas(m.group(3)):
                kata = definisi.split()
                if not kata or kata[0].upper() in (
                        "PRIMARY", "UNIQUE", "KEY", "INDEX",
                        "CONSTRAINT", "FOREIGN", "CHECK"):
                    continue
                tipe = kata[1].lower() if len(kata) > 1 \
                    else "text"
                tipe = re.sub(r"\(.*\)", "", tipe)
                kolom.append((kata[0].strip('"`'), tipe))
            if not kolom:
                raise GalatSql("42601", "CREATE TABLE tanpa kolom")
            self.tabel[nama] = {"kolom": kolom, "baris": []}
            return self.hasil([], [], "CREATE TABLE")
        m = re.match(r"DROP\s+TABLE\s+(IF\s+EXISTS\s+)?"
                     r'"?(\w+)"?\s*$', s, re.I)
        if m:
            nama = m.group(2).lower()
            if nama not in self.tabel and not m.group(1):
                self.ambil_tabel(nama)
            self.tabel.pop(nama, None)
            return self.hasil([], [], "DROP TABLE")
        m = re.match(r"TRUNCATE\s+(TABLE\s+)?\"?(\w+)\"?\s*$",
                     s, re.I)
        if m:
            tabel = self.ambil_tabel(m.group(2))
            n = len(tabel["baris"])
            tabel["baris"] = []
            return self.hasil([], [], "TRUNCATE", n)
        m = re.match(r"INSERT\s+INTO\s+\"?(\w+)\"?\s*"
                     r"(\(([^)]*)\))?\s*VALUES\s*(.+)$",
                     s, re.I | re.S)
        if m:
            return self.sisip(m, param)
        m = re.match(r"SELECT\s+(.+)$", s, re.I | re.S)
        if m:
            return self.pilih(m.group(1), param)
        m = re.match(r"UPDATE\s+\"?(\w+)\"?\s+SET\s+(.+)$",
                     s, re.I | re.S)
        if m:
            return self.perbarui(m, param)
        m = re.match(r"DELETE\s+FROM\s+\"?(\w+)\"?"
                     r"(\s+WHERE\s+(.+))?$", s, re.I | re.S)
        if m:
            tabel = self.ambil_tabel(m.group(1))
            cocok = self.saring(tabel, tabel["baris"],
                                m.group(3), param)
            for satu in cocok:
                tabel["baris"].remove(satu)
            return self.hasil([], [], f"DELETE {len(cocok)}",
                              len(cocok))
        raise GalatSql("42601",
                       f"SQL belum didukung mock: {s[:60]!r}")

    def sisip(self, m, param):
        tabel = self.ambil_tabel(m.group(1))
        nama_kolom = [k for k, _ in tabel["kolom"]]
        kolom = [k.strip().strip('"`')
                 for k in m.group(3).split(",")] \
            if m.group(3) else list(nama_kolom)
        for k in kolom:
            if k not in nama_kolom:
                raise GalatSql("42703",
                               f'column "{k}" does not exist',
                               1054)
        sisa = re.sub(r"\s+RETURNING\s+.+$", "", m.group(4),
                      flags=re.I | re.S)
        grup = []
        dalam, kutip, mulai = 0, None, None
        for idx, c in enumerate(sisa):
            if kutip:
                if c == kutip:
                    kutip = None
            elif c in "'\"":
                kutip = c
            elif c == "(":
                if dalam == 0:
                    mulai = idx + 1
                dalam += 1
            elif c == ")":
                dalam -= 1
                if dalam == 0 and mulai is not None:
                    grup.append(sisa[mulai:idx])
                    mulai = None
        if not grup:
            raise GalatSql("42601", "INSERT tanpa VALUES (...)")
        jumlah = 0
        for g in grup:
            nilai = [self.nilai_literal(v, param)
                     for v in pisah_atas(g)]
            if len(nilai) != len(kolom):
                raise GalatSql(
                    "42601",
                    "jumlah nilai INSERT tidak sama dengan kolom")
            baris = {k: None for k in nama_kolom}
            baris.update(dict(zip(kolom, nilai)))
            if "id" in nama_kolom and baris.get("id") is None:
                ada = [int(b["id"]) for b in tabel["baris"]
                       if str(b.get("id", "")).isdigit()]
                baris["id"] = str(max(ada, default=0) + 1)
            if "id" in nama_kolom and any(
                    b.get("id") == baris.get("id")
                    for b in tabel["baris"]):
                raise GalatSql(
                    "23505",
                    "duplicate key value violates unique "
                    f'constraint "{m.group(1)}_pkey"', 1062)
            tabel["baris"].append(baris)
            if str(baris.get("id", "")).isdigit():
                self.id_sisip_terakhir = int(baris["id"])
            jumlah += 1
        return self.hasil([], [], f"INSERT 0 {jumlah}", jumlah)

    def pilih(self, sisa, param):
        m = re.match(r"(.+?)\s+FROM\s+\"?(\w+)\"?(.*)$",
                     sisa, re.I | re.S)
        if not m:
            # SELECT literal/parameter tanpa FROM.
            kolom, baris = [], []
            nilai = []
            for item in pisah_atas(sisa):
                alias = re.match(r"(.+?)\s+(AS\s+)?\"?(\w+)\"?$",
                                 item, re.I | re.S)
                teks, nama = item, "?column?"
                if alias and not re.fullmatch(
                        r"\$\d+|'[^']*'|-?\d+(\.\d+)?|NULL",
                        item.strip(), re.I):
                    teks, nama = alias.group(1), alias.group(3)
                kolom.append((nama, "text"))
                nilai.append(self.nilai_literal(teks, param))
            baris.append(nilai)
            return self.hasil(kolom, baris, "SELECT 1", 1)
        daftar, nama_tabel, ekor = m.group(1), m.group(2), \
            m.group(3) or ""
        tabel = self.ambil_tabel(nama_tabel)
        where = order = None
        limit = offset = None
        mm = re.search(r"\bWHERE\b\s+(.+?)"
                       r"(?=\bORDER\s+BY\b|\bLIMIT\b|$)",
                       ekor, re.I | re.S)
        if mm:
            where = mm.group(1).strip()
        mm = re.search(r"\bORDER\s+BY\s+\"?(\w+)\"?"
                       r"(\s+(DESC|ASC))?", ekor, re.I)
        if mm:
            order = (mm.group(1),
                     (mm.group(3) or "").upper() == "DESC")
        mm = re.search(r"\bLIMIT\s+(\d+)", ekor, re.I)
        if mm:
            limit = int(mm.group(1))
        mm = re.search(r"\bOFFSET\s+(\d+)", ekor, re.I)
        if mm:
            offset = int(mm.group(1))
        baris = self.saring(tabel, tabel["baris"], where, param)
        if order:
            kunci, turun = order
            def urut(b):
                v = b.get(kunci)
                try:
                    return (0, float(v))
                except (TypeError, ValueError):
                    return (1, str(v))
            baris = sorted(baris, key=urut, reverse=turun)
        if offset:
            baris = baris[offset:]
        if limit is not None:
            baris = baris[:limit]
        if re.fullmatch(r"COUNT\s*\(\s*\*\s*\)"
                        r"(\s+(AS\s+)?\"?\w+\"?)?",
                        daftar.strip(), re.I):
            alias = re.search(r"(?:AS\s+)?\"?(\w+)\"?\s*$",
                              daftar.strip(), re.I)
            nama = alias.group(1) if alias and \
                alias.group(1).upper() != "COUNT" else "count"
            return self.hasil([(nama, "int")],
                              [[str(len(baris))]],
                              "SELECT 1", 1)
        tipe_kolom = dict(tabel["kolom"])
        if daftar.strip() == "*":
            kolom = list(tabel["kolom"])
        else:
            kolom = []
            for item in pisah_atas(daftar):
                nama = item.strip().strip('"`')
                nama = nama.split(".")[-1]
                if nama not in tipe_kolom:
                    raise GalatSql(
                        "42703",
                        f'column "{nama}" does not exist', 1054)
                kolom.append((nama, tipe_kolom[nama]))
        keluar = [[b.get(k) for k, _ in kolom] for b in baris]
        return self.hasil(kolom, keluar,
                          f"SELECT {len(keluar)}", len(keluar))

    def perbarui(self, m, param):
        tabel = self.ambil_tabel(m.group(1))
        sisa = m.group(2)
        mm = re.search(r"\bWHERE\b\s+(.+)$", sisa, re.I | re.S)
        where = mm.group(1) if mm else None
        if mm:
            sisa = sisa[:mm.start()].strip()
        tugas = []
        for item in pisah_atas(sisa):
            mm2 = re.fullmatch(r'"?(\w+)"?\s*=\s*(.+)',
                               item.strip(), re.S)
            if not mm2:
                raise GalatSql("42601",
                               f"SET belum didukung: {item!r}")
            kolom = mm2.group(1)
            if kolom not in [k for k, _ in tabel["kolom"]]:
                raise GalatSql("42703",
                               f'column "{kolom}" does not exist',
                               1054)
            tugas.append((kolom,
                          self.nilai_literal(mm2.group(2),
                                             param)))
        cocok = self.saring(tabel, tabel["baris"], where, param)
        for satu in cocok:
            for kolom, nilai in tugas:
                satu[kolom] = nilai
        return self.hasil([], [], f"UPDATE {len(cocok)}",
                          len(cocok))

    def kolom_untuk(self, sql):
        """Kolom hasil SELECT untuk Describe, tanpa eksekusi.
        [] untuk non-SELECT/tabel tak dikenal (galatnya
        muncul saat Execute, seperti server sungguhan)."""
        m = re.match(r"\s*SELECT\s+(.+?)\s+FROM\s+\"?(\w+)\"?",
                     sql, re.I | re.S)
        if not m:
            if re.match(r"\s*SELECT\s+", sql, re.I):
                return [("?column?", "text")]
            return []
        tabel = self.tabel.get(m.group(2).lower())
        if tabel is None:
            return []
        daftar = m.group(1).strip()
        if daftar == "*":
            return list(tabel["kolom"])
        if re.match(r"COUNT\s*\(", daftar, re.I):
            return [("count", "int")]
        tipe = dict(tabel["kolom"])
        hasil = []
        for item in pisah_atas(daftar):
            nama = item.strip().strip('"`').split(".")[-1]
            if nama in tipe:
                hasil.append((nama, tipe[nama]))
        return hasil


# ---------------------------------------------------------------- PostgreSQL

def cstring(teks):
    if isinstance(teks, str):
        teks = teks.encode()
    return teks + b"\x00"


def pesan_pg(jenis, isi):
    return jenis + struct.pack("!I", len(isi) + 4) + isi


def _baca_cstring(isi, pos):
    akhir = isi.index(b"\x00", pos)
    return isi[pos:akhir].decode("utf-8", "replace"), akhir + 1


class MockPostgres:
    def __init__(self, auth, pengguna, sandi):
        self.auth = auth
        self.pengguna = pengguna
        self.sandi = sandi
        self.mesin = MesinSql()

    def tangani(self, conn):
        baca = Pembaca(conn)
        try:
            self.jalankan(conn, baca)
        except (ConnectionError, OSError, struct.error,
                ValueError, IndexError):
            pass
        finally:
            try:
                conn.close()
            except OSError:
                pass

    def galat(self, conn, sqlstate, pesan):
        isi = b"S" + cstring("ERROR") + b"V" + cstring("ERROR") \
            + b"C" + cstring(sqlstate) + b"M" + cstring(pesan) \
            + b"\x00"
        conn.sendall(pesan_pg(b"E", isi))

    def siap(self, conn):
        status = b"T" if self.mesin.snapshot is not None else b"I"
        conn.sendall(pesan_pg(b"Z", status))

    def kolom_untuk(self, sql):
        oid = {"int": 23, "integer": 23, "bigint": 20,
               "text": 25, "varchar": 25, "bool": 16,
               "boolean": 16, "float": 701, "double": 701}
        return [(nama, oid.get(tipe, 25))
                for nama, tipe in self.mesin.kolom_untuk(sql)]

    def jalankan(self, conn, baca):
        # StartupMessage (tanpa byte jenis), mungkin didahului
        # SSLRequest/GSSENCRequest yang dijawab 'N'.
        while True:
            panjang = struct.unpack("!I", baca.tepat(4))[0]
            isi = baca.tepat(panjang - 4)
            kode = struct.unpack("!I", isi[:4])[0]
            if kode in (80877103, 80877104):
                conn.sendall(b"N")
                continue
            if kode == 80877102:  # CancelRequest
                return
            break
        param = {}
        pos = 4
        while pos < len(isi) and isi[pos] != 0:
            kunci, pos = _baca_cstring(isi, pos)
            nilai, pos = _baca_cstring(isi, pos)
            param[kunci] = nilai
        if not self.autentikasi(conn, baca, param):
            return
        for kunci, nilai in (
                ("server_version", "16.0-mock"),
                ("client_encoding", "UTF8"),
                ("standard_conforming_strings", "on"),
                ("DateStyle", "ISO, MDY")):
            conn.sendall(pesan_pg(
                b"S", cstring(kunci) + cstring(nilai)))
        conn.sendall(pesan_pg(
            b"K", struct.pack("!II", 4242, 12345)))
        self.siap(conn)
        pernyataan = {}
        portal = {}
        while True:
            jenis, isi = self.baca_frontend(baca)
            if jenis == b"X":
                return
            if jenis == b"Q":
                sql, _ = _baca_cstring(isi, 0)
                self.jawab_kueri(conn, sql, [])
                self.siap(conn)
            elif jenis == b"P":
                nama, pos = _baca_cstring(isi, 0)
                sql, pos = _baca_cstring(isi, pos)
                pernyataan[nama] = sql
                conn.sendall(pesan_pg(b"1", b""))
            elif jenis == b"B":
                nama_portal, pos = _baca_cstring(isi, 0)
                nama_stmt, pos = _baca_cstring(isi, pos)
                n_format = struct.unpack(
                    "!H", isi[pos:pos + 2])[0]
                pos += 2 + 2 * n_format
                n_param = struct.unpack(
                    "!H", isi[pos:pos + 2])[0]
                pos += 2
                nilai_param = []
                for _ in range(n_param):
                    lebar = struct.unpack(
                        "!i", isi[pos:pos + 4])[0]
                    pos += 4
                    if lebar < 0:
                        nilai_param.append(None)
                    else:
                        nilai_param.append(
                            isi[pos:pos + lebar].decode(
                                "utf-8", "replace"))
                        pos += lebar
                portal[nama_portal] = (
                    pernyataan.get(nama_stmt, ""), nilai_param)
                conn.sendall(pesan_pg(b"2", b""))
            elif jenis == b"D":
                sasaran = isi[0:1]
                nama, _ = _baca_cstring(isi, 1)
                if sasaran == b"S":
                    sql = pernyataan.get(nama, "")
                    nomor = [int(n) for n in
                             re.findall(r"\$(\d+)", sql)]
                    n_param = max(nomor, default=0)
                    conn.sendall(pesan_pg(
                        b"t", struct.pack("!H", n_param)
                        + b"".join(struct.pack("!I", 25)
                                   for _ in range(n_param))))
                else:
                    sql = portal.get(nama, ("", []))[0]
                kolom = self.kolom_untuk(sql)
                if kolom:
                    conn.sendall(self.deskripsi_baris(kolom))
                else:
                    conn.sendall(pesan_pg(b"n", b""))
            elif jenis == b"E":
                nama_portal, _ = _baca_cstring(isi, 0)
                sql, nilai_param = portal.get(
                    nama_portal, ("", []))
                self.jawab_kueri(conn, sql, nilai_param,
                                 hanya_isi=True)
            elif jenis == b"S":
                self.siap(conn)
            elif jenis == b"H":
                pass
            elif jenis == b"C":
                conn.sendall(pesan_pg(b"3", b""))
            else:
                self.galat(conn, "08P01",
                           "pesan frontend tidak dikenal mock")
                self.siap(conn)

    def deskripsi_baris(self, kolom):
        isi = struct.pack("!H", len(kolom))
        for nama, oid in kolom:
            isi += cstring(nama) + struct.pack(
                "!IhIhih", 0, 0, oid, -1, -1, 0)
        return pesan_pg(b"T", isi)

    def baris_data(self, nilai):
        isi = struct.pack("!H", len(nilai))
        for satu in nilai:
            if satu is None:
                isi += struct.pack("!i", -1)
            else:
                data = str(satu).encode()
                isi += struct.pack("!I", len(data)) + data
        return pesan_pg(b"D", isi)

    def jawab_kueri(self, conn, sql, param, hanya_isi=False):
        # Simple query boleh berisi beberapa pernyataan;
        # jawab satu per satu seperti server sungguhan.
        pernyataan = pisah_pernyataan(sql) or [sql]
        for satu in pernyataan:
            try:
                hasil = self.mesin.jalankan(satu, param)
            except GalatSql as e:
                self.galat(conn, e.sqlstate, e.pesan)
                return
            kolom = [(nama, {"int": 23, "integer": 23,
                             "bigint": 20, "bool": 16,
                             "boolean": 16, "float": 701,
                             "double": 701}.get(tipe, 25))
                     for nama, tipe in hasil["kolom"]]
            if kolom and not hanya_isi:
                conn.sendall(self.deskripsi_baris(kolom))
            for baris in hasil["baris"]:
                conn.sendall(self.baris_data(baris))
            conn.sendall(pesan_pg(b"C", cstring(hasil["tag"])))

    def autentikasi(self, conn, baca, param):
        pengguna = param.get("user", "")
        if self.auth == "trust":
            conn.sendall(pesan_pg(b"R", struct.pack("!I", 0)))
            return True
        if self.auth == "cleartext":
            conn.sendall(pesan_pg(b"R", struct.pack("!I", 3)))
            jenis, isi = self.baca_frontend(baca)
            sandi = isi.rstrip(b"\x00").decode()
            if pengguna != self.pengguna or sandi != self.sandi:
                self.galat(conn, "28P01",
                           "password authentication failed")
                return False
            conn.sendall(pesan_pg(b"R", struct.pack("!I", 0)))
            return True
        if self.auth == "md5":
            salt = b"\x01\x02\x03\x04"
            conn.sendall(pesan_pg(
                b"R", struct.pack("!I", 5) + salt))
            jenis, isi = self.baca_frontend(baca)
            dalam = hashlib.md5(
                (self.sandi + self.pengguna).encode()).hexdigest()
            harap = "md5" + hashlib.md5(
                dalam.encode() + salt).hexdigest()
            if pengguna != self.pengguna \
                    or isi.rstrip(b"\x00").decode() != harap:
                self.galat(conn, "28P01",
                           "password authentication failed")
                return False
            conn.sendall(pesan_pg(b"R", struct.pack("!I", 0)))
            return True
        # SCRAM-SHA-256
        conn.sendall(pesan_pg(
            b"R", struct.pack("!I", 10)
            + cstring("SCRAM-SHA-256") + b"\x00"))
        jenis, isi = self.baca_frontend(baca)
        pos = isi.index(b"\x00") + 1
        panjang = struct.unpack("!I", isi[pos:pos + 4])[0]
        pertama = isi[pos + 4:pos + 4 + panjang].decode()
        # n,,n=,r=<nonce klien>
        telanjang = pertama[3:]
        nonce_klien = telanjang.split("r=", 1)[1]
        nonce_server = nonce_klien + "ServerNonceMock123"
        salt = b"salt-mock-123456"
        iterasi = 2048
        server_pertama = "r=%s,s=%s,i=%d" % (
            nonce_server,
            base64.b64encode(salt).decode(), iterasi)
        conn.sendall(pesan_pg(
            b"R", struct.pack("!I", 11)
            + server_pertama.encode()))
        jenis, isi = self.baca_frontend(baca)
        akhir = isi.decode()
        tanpa_bukti, bukti_b64 = akhir.rsplit(",p=", 1)
        pesan_auth = "%s,%s,%s" % (telanjang, server_pertama,
                                   tanpa_bukti)
        terasinkan = hashlib.pbkdf2_hmac(
            "sha256", self.sandi.encode(), salt, iterasi)
        kunci_klien = hmac.new(terasinkan, b"Client Key",
                               hashlib.sha256).digest()
        kunci_tersimpan = hashlib.sha256(kunci_klien).digest()
        tanda_klien = hmac.new(kunci_tersimpan,
                               pesan_auth.encode(),
                               hashlib.sha256).digest()
        bukti_harap = bytes(a ^ b for a, b in
                            zip(kunci_klien, tanda_klien))
        if pengguna != self.pengguna or not hmac.compare_digest(
                base64.b64decode(bukti_b64), bukti_harap):
            self.galat(conn, "28P01",
                       "password authentication failed")
            return False
        kunci_server = hmac.new(terasinkan, b"Server Key",
                                hashlib.sha256).digest()
        tanda_server = hmac.new(kunci_server,
                                pesan_auth.encode(),
                                hashlib.sha256).digest()
        server_akhir = "v=" + base64.b64encode(
            tanda_server).decode()
        conn.sendall(pesan_pg(
            b"R", struct.pack("!I", 12)
            + server_akhir.encode()))
        conn.sendall(pesan_pg(b"R", struct.pack("!I", 0)))
        return True

    @staticmethod
    def baca_frontend(baca):
        jenis = baca.tepat(1)
        panjang = struct.unpack("!I", baca.tepat(4))[0]
        return jenis, baca.tepat(panjang - 4)


# ---------------------------------------------------------------- MySQL

CAP_SERVER = (1 | 4 | 8 | 512 | 8192 | 32768 | 524288
              | 2097152)


def paket_mysql(isi, urutan):
    return struct.pack("<I", len(isi))[:3] \
        + bytes([urutan % 256]) + isi


def lenenc(nilai):
    if nilai < 251:
        return bytes([nilai])
    if nilai < 65536:
        return b"\xfc" + struct.pack("<H", nilai)
    if nilai < 16777216:
        return b"\xfd" + struct.pack("<I", nilai)[:3]
    return b"\xfe" + struct.pack("<Q", nilai)


def lenenc_teks(teks):
    data = teks.encode() if isinstance(teks, str) else teks
    return lenenc(len(data)) + data


class MockMysql:
    def __init__(self, plugin, sandi, cache_dingin):
        self.plugin = plugin
        self.sandi = sandi
        self.cache_dingin = cache_dingin
        self.mesin = MesinSql()
        self.seed = b"12345678abcdefgh1234"[:20]

    def tangani(self, conn):
        baca = Pembaca(conn)
        try:
            self.jalankan(conn, baca)
        except (ConnectionError, OSError, struct.error,
                IndexError):
            pass
        finally:
            conn.close()

    def baca_paket(self, baca):
        kepala = baca.tepat(4)
        panjang = kepala[0] + kepala[1] * 256 + kepala[2] * 65536
        return baca.tepat(panjang), kepala[3]

    def err(self, conn, urutan, kode, sqlstate, pesan):
        isi = b"\xff" + struct.pack("<H", kode) + b"#" \
            + sqlstate.encode() + pesan.encode()
        conn.sendall(paket_mysql(isi, urutan))

    def ok(self, conn, urutan, terpengaruh=0, id_sisip=0):
        isi = b"\x00" + lenenc(terpengaruh) + lenenc(id_sisip) \
            + struct.pack("<HH", 2, 0)
        conn.sendall(paket_mysql(isi, urutan))

    def token_harap(self, plugin, seed):
        if not self.sandi:
            return b""
        if plugin == "mysql_native_password":
            tahap1 = hashlib.sha1(self.sandi.encode()).digest()
            tahap2 = hashlib.sha1(tahap1).digest()
            tahap3 = hashlib.sha1(seed + tahap2).digest()
            return bytes(a ^ b for a, b in zip(tahap1, tahap3))
        tahap1 = hashlib.sha256(self.sandi.encode()).digest()
        tahap2 = hashlib.sha256(tahap1).digest()
        tahap3 = hashlib.sha256(tahap2 + seed).digest()
        return bytes(a ^ b for a, b in zip(tahap1, tahap3))

    def jalankan(self, conn, baca):
        plugin_awal = "caching_sha2_password" \
            if self.plugin == "caching" \
            else "mysql_native_password"
        jabat = b"\x0a" + cstring("8.0.0-mock") \
            + struct.pack("<I", 1234) \
            + self.seed[:8] + b"\x00" \
            + struct.pack("<H", CAP_SERVER & 0xFFFF) \
            + bytes([45]) + struct.pack("<H", 2) \
            + struct.pack("<H", CAP_SERVER >> 16) \
            + bytes([21]) + b"\x00" * 10 \
            + self.seed[8:] + b"\x00" \
            + cstring(plugin_awal)
        conn.sendall(paket_mysql(jabat, 0))
        respons, _ = self.baca_paket(baca)
        cap = struct.unpack("<I", respons[:4])[0]
        pos = 4 + 4 + 1 + 23
        akhir = respons.index(b"\x00", pos)
        pengguna = respons[pos:akhir].decode()
        pos = akhir + 1
        # auth-response lenenc
        pertama = respons[pos]
        if pertama < 251:
            panjang_token = pertama
            pos += 1
        elif pertama == 252:
            panjang_token = struct.unpack(
                "<H", respons[pos + 1:pos + 3])[0]
            pos += 3
        else:
            panjang_token = 0
            pos += 1
        token = respons[pos:pos + panjang_token]
        pos += panjang_token
        if cap & 8:
            pos = respons.index(b"\x00", pos) + 1
        plugin = plugin_awal
        if pos < len(respons):
            plugin = respons[pos:].split(b"\x00")[0].decode() \
                or plugin_awal
        urutan = 2
        if self.plugin == "switch":
            plugin = "caching_sha2_password"
            isi = b"\xfe" + cstring(plugin) + self.seed + b"\x00"
            conn.sendall(paket_mysql(isi, urutan))
            token, urutan_baca = self.baca_paket(baca)
            urutan = urutan_baca + 1
        if token != self.token_harap(plugin, self.seed):
            self.err(conn, urutan, 1045, "28000",
                     "Access denied for user '%s'" % pengguna)
            return
        if plugin == "caching_sha2_password":
            if self.cache_dingin:
                conn.sendall(paket_mysql(b"\x01\x04", urutan))
                isi, urutan_baca = self.baca_paket(baca)
                urutan = urutan_baca + 1
                if isi.rstrip(b"\x00").decode() != self.sandi:
                    self.err(conn, urutan, 1045, "28000",
                             "Access denied")
                    return
            else:
                conn.sendall(paket_mysql(b"\x01\x03", urutan))
                urutan += 1
        self.ok(conn, urutan)
        while True:
            isi, _ = self.baca_paket(baca)
            if not isi:
                return
            perintah = isi[0]
            if perintah == 1:  # COM_QUIT
                return
            if perintah == 14:  # COM_PING
                self.ok(conn, 1)
            elif perintah == 2:  # COM_INIT_DB
                self.ok(conn, 1)
            elif perintah == 3:  # COM_QUERY
                self.jawab_kueri(conn, isi[1:].decode())
            else:
                self.err(conn, 1, 1047, "08S01",
                         "Unknown command")

    def definisi_kolom(self, nama, tipe):
        isi = lenenc_teks("def") + lenenc_teks("toko") \
            + lenenc_teks("pengguna") + lenenc_teks("pengguna") \
            + lenenc_teks(nama) + lenenc_teks(nama) \
            + b"\x0c" + struct.pack("<H", 45) \
            + struct.pack("<I", 255) + bytes([tipe]) \
            + struct.pack("<H", 0) + b"\x00\x00\x00"
        return isi

    def jawab_kueri(self, conn, sql):
        try:
            hasil = self.mesin.jalankan(sql, [])
        except GalatSql as e:
            sqlstate_mysql = {
                "42P01": "42S02", "42703": "42S22",
                "42601": "42000", "23505": "23000",
                "42P07": "42S01"}.get(e.sqlstate, "HY000")
            self.err(conn, 1, e.kode_mysql, sqlstate_mysql,
                     e.pesan)
            return
        if not hasil["kolom"]:
            self.ok(conn, 1, terpengaruh=hasil["terpengaruh"],
                    id_sisip=hasil["id_sisip"])
            return
        tipe_mysql = {"int": 3, "integer": 3, "bigint": 8,
                      "float": 4, "double": 5, "bool": 1,
                      "boolean": 1}
        kolom = [(nama, tipe_mysql.get(tipe, 253))
                 for nama, tipe in hasil["kolom"]]
        urutan = 1
        conn.sendall(paket_mysql(lenenc(len(kolom)), urutan))
        urutan += 1
        for nama, tipe in kolom:
            conn.sendall(paket_mysql(
                self.definisi_kolom(nama, tipe), urutan))
            urutan += 1
        conn.sendall(paket_mysql(
            b"\xfe" + struct.pack("<HH", 0, 2), urutan))
        urutan += 1
        for baris in hasil["baris"]:
            isi = b""
            for nilai in baris:
                isi += b"\xfb" if nilai is None \
                    else lenenc_teks(str(nilai))
            conn.sendall(paket_mysql(isi, urutan))
            urutan += 1
        conn.sendall(paket_mysql(
            b"\xfe" + struct.pack("<HH", 0, 2), urutan))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode",
                        choices=["redis", "postgres", "mysql"])
    parser.add_argument("--port-file", required=True)
    parser.add_argument("--sandi", default="")
    parser.add_argument("--pengguna", default="ani")
    parser.add_argument("--auth", default="trust")
    parser.add_argument("--plugin", default="native")
    parser.add_argument("--cache-dingin", action="store_true")
    args = parser.parse_args()
    srv = dengarkan(args.port_file)
    if args.mode == "redis":
        mock = MockRedis(args.sandi)
        layani(srv, mock.tangani)
    elif args.mode == "postgres":
        mock = MockPostgres(args.auth, args.pengguna, args.sandi)
        layani(srv, mock.tangani)
    else:
        mock = MockMysql(args.plugin, args.sandi,
                         args.cache_dingin)
        layani(srv, mock.tangani)


if __name__ == "__main__":
    main()
