#!/usr/bin/env python3
"""Mock server protokol untuk scripts/webapi-test.sh.

Meniru subset protokol kabel Redis (RESP2), PostgreSQL
(frontend/backend v3, auth trust/cleartext/MD5/SCRAM),
dan MySQL/MariaDB (handshake, mysql_native_password,
caching_sha2_password, auth switch, COM_QUERY) secukupnya
untuk membuktikan klien DZECK stdlib/redis.dzeck,
stdlib/postgres.dzeck, dan stdlib/mysql.dzeck tanpa
server nyata. Bukan server sungguhan: data di memori,
SQL dikenali dari kata kunci, bukan diurai.

Pemakaian:
    mock-webapi.py redis    --port-file F [--sandi S]
    mock-webapi.py postgres --port-file F [--auth trust|cleartext|md5|scram]
                            [--pengguna U] [--sandi S]
    mock-webapi.py mysql    --port-file F [--plugin native|caching|switch]
                            [--sandi S] [--cache-dingin]
"""

import argparse
import base64
import hashlib
import hmac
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
            if nama == "PING":
                return self.bulk(arg[0]) if arg else b"+PONG\r\n"
            if nama == "SELECT":
                return b"+OK\r\n"
            if nama == "SET":
                d[arg[0]] = ("string", arg[1])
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
            if nama == "SMEMBERS":
                entri = d.get(arg[0])
                return self.array(entri[1] if entri else [])
            return b"-ERR unknown command '" \
                + nama.lower().encode() + b"'\r\n"


# ---------------------------------------------------------------- PostgreSQL

def pesan_pg(jenis, isi):
    return jenis + struct.pack("!I", len(isi) + 4) + isi


def cstring(teks):
    return teks.encode() + b"\x00"


class MockPostgres:
    def __init__(self, auth, pengguna, sandi):
        self.auth = auth
        self.pengguna = pengguna
        self.sandi = sandi

    def tangani(self, conn):
        baca = Pembaca(conn)
        try:
            self.jalankan(conn, baca)
        except (ConnectionError, OSError, struct.error):
            pass
        finally:
            conn.close()

    def galat(self, conn, sqlstate, pesan):
        isi = b"SERROR\x00VERROR\x00C" + sqlstate.encode() \
            + b"\x00M" + pesan.encode() + b"\x00\x00"
        conn.sendall(pesan_pg(b"E", isi))

    def siap(self, conn):
        conn.sendall(pesan_pg(b"Z", b"I"))

    def jalankan(self, conn, baca):
        # Startup / CancelRequest / SSLRequest.
        while True:
            panjang = struct.unpack("!I", baca.tepat(4))[0]
            isi = baca.tepat(panjang - 4)
            kode = struct.unpack("!I", isi[:4])[0]
            if kode == 80877102:  # CancelRequest
                return
            if kode == 80877103:  # SSLRequest -> tolak TLS
                conn.sendall(b"N")
                continue
            break
        param = {}
        bagian = isi[4:].split(b"\x00")
        for i in range(0, len(bagian) - 1, 2):
            if bagian[i]:
                param[bagian[i].decode()] = bagian[i + 1].decode()
        if not self.autentikasi(conn, baca, param):
            return
        conn.sendall(pesan_pg(b"S", cstring("server_version")
                              + cstring("16.0-mock")))
        conn.sendall(pesan_pg(b"S", cstring("client_encoding")
                              + cstring("UTF8")))
        conn.sendall(pesan_pg(b"K", struct.pack("!II", 4242, 98765)))
        self.siap(conn)
        sql_siap = ""
        param_kueri = []
        while True:
            jenis = baca.tepat(1)
            panjang = struct.unpack("!I", baca.tepat(4))[0]
            isi = baca.tepat(panjang - 4)
            if jenis == b"X":
                return
            if jenis == b"Q":
                sql = isi.rstrip(b"\x00").decode()
                self.jawab_kueri(conn, sql, [])
                self.siap(conn)
            elif jenis == b"P":
                sql_siap = isi.split(b"\x00")[1].decode()
                conn.sendall(pesan_pg(b"1", b""))
            elif jenis == b"B":
                param_kueri = self.urai_bind(isi)
                conn.sendall(pesan_pg(b"2", b""))
            elif jenis == b"D":
                jumlah = sql_siap.count("$")
                # hitung $n tertinggi sederhana
                import re
                nomor = [int(x) for x in
                         re.findall(r"\$(\d+)", sql_siap)]
                jumlah = max(nomor) if nomor else 0
                isi_t = struct.pack("!H", jumlah) \
                    + b"".join(struct.pack("!I", 25)
                               for _ in range(jumlah))
                conn.sendall(pesan_pg(b"t", isi_t))
                kolom = self.kolom_untuk(sql_siap)
                if kolom:
                    conn.sendall(self.deskripsi_baris(kolom))
                else:
                    conn.sendall(pesan_pg(b"n", b""))
            elif jenis == b"E":
                self.jawab_kueri(conn, sql_siap, param_kueri,
                                 hanya_isi=True)
            elif jenis == b"S":
                self.siap(conn)
            elif jenis == b"H":
                pass

    def urai_bind(self, isi):
        pos = 0
        for _ in range(2):
            pos = isi.index(b"\x00", pos) + 1
        jumlah_format = struct.unpack("!H", isi[pos:pos + 2])[0]
        pos += 2 + jumlah_format * 2
        jumlah = struct.unpack("!H", isi[pos:pos + 2])[0]
        pos += 2
        hasil = []
        for _ in range(jumlah):
            panjang = struct.unpack("!i", isi[pos:pos + 4])[0]
            pos += 4
            if panjang < 0:
                hasil.append(None)
            else:
                hasil.append(isi[pos:pos + panjang].decode())
                pos += panjang
        return hasil

    def kolom_untuk(self, sql):
        s = sql.lower()
        if "tidak_ada" in s or s.strip().startswith("insert"):
            return []
        if "from pengguna" in s:
            return [("id", 23), ("nama", 25), ("catatan", 25)]
        return [("nilai", 25)]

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
        s = sql.lower()
        if "tidak_ada" in s:
            self.galat(conn, "42P01",
                       'relation "tidak_ada" does not exist')
            return
        if s.strip().startswith("insert"):
            conn.sendall(pesan_pg(b"C", cstring("INSERT 0 1")))
            return
        kolom = self.kolom_untuk(sql)
        if not hanya_isi:
            conn.sendall(self.deskripsi_baris(kolom))
        if "from pengguna" in s and "where" in s and param:
            conn.sendall(self.baris_data(
                [param[0], "Ani", None]))
            conn.sendall(pesan_pg(b"C", cstring("SELECT 1")))
        elif "from pengguna" in s:
            conn.sendall(self.baris_data(["1", "Ani", None]))
            conn.sendall(self.baris_data(["2", "Budi", "aktif"]))
            conn.sendall(pesan_pg(b"C", cstring("SELECT 2")))
        elif param:
            conn.sendall(self.baris_data([param[0]]))
            conn.sendall(pesan_pg(b"C", cstring("SELECT 1")))
        else:
            conn.sendall(self.baris_data(["halo"]))
            conn.sendall(pesan_pg(b"C", cstring("SELECT 1")))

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
        s = sql.lower()
        if "tidak_ada" in s:
            self.err(conn, 1, 1146, "42S02",
                     "Table 'toko.tidak_ada' doesn't exist")
            return
        if s.strip().startswith("insert"):
            self.ok(conn, 1, terpengaruh=1, id_sisip=42)
            return
        if "from pengguna" in s:
            kolom = [("id", 3), ("nama", 253), ("catatan", 253)]
            baris = [[b"1", b"Ani", None],
                     [b"2", b"Budi", b"aktif"]]
            if "where" in s:
                # Ambil literal terkutip pertama sebagai id.
                import re
                cocok = re.search(r"'([^']*)'", sql)
                nilai = cocok.group(1) if cocok else "1"
                baris = [[nilai.encode(), b"Ani", None]]
        else:
            kolom = [("nilai", 253)]
            baris = [[b"halo"]]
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
        for satu in baris:
            isi = b""
            for nilai in satu:
                isi += b"\xfb" if nilai is None \
                    else lenenc_teks(nilai)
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
