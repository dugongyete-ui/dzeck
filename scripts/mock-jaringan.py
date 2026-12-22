#!/usr/bin/env python3
"""Mock server lokal untuk tes batch jaringan/web DZECK.

Mode:
  dns  --port-file F   DNS UDP+TCP satu port: A/AAAA/MX/TXT/
                       CNAME, NXDOMAIN+SOA, dan potong.test
                       yang menjawab TC=1 di UDP lalu jawaban
                       penuh di TCP.
  ws   --port-file F [--salah-accept]
                       WebSocket RFC 6455: verifikasi frame
                       klien bermask, balas teks terfragmentasi,
                       ping->pong, biner->echo, "minta-tutup"
                       -> close 1001 dari server.
  http --port-file F   HTTP/1.1 keep-alive: /halo (header
                       X-Koneksi = nomor koneksi), /chunked,
                       /sela (100 Continue lalu 200), /tutup
                       (Connection: close), /basi (tutup
                       diam-diam sesudah respons), POST /echo.

Semua mode menulis nomor port ke --port-file lalu melayani
sampai dibunuh proses tes.
"""

import argparse
import base64
import hashlib
import socket
import struct
import sys
import threading

GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


def tulis_port(path, port):
    with open(path, "w") as f:
        f.write(str(port))


# --- DNS -----------------------------------------------------------------

def urai_nama(data, pos):
    label = []
    berikut = None
    lompat = 0
    while True:
        panjang = data[pos]
        if panjang == 0:
            if berikut is None:
                berikut = pos + 1
            break
        if panjang >= 0xC0:
            if berikut is None:
                berikut = pos + 2
            pos = ((panjang - 0xC0) << 8) | data[pos + 1]
            lompat += 1
            if lompat > 32:
                raise ValueError("pointer berputar")
            continue
        label.append(data[pos + 1:pos + 1 + panjang]
                     .decode("ascii"))
        pos += 1 + panjang
    return ".".join(label), berikut


def kode_nama(nama):
    hasil = b""
    for label in nama.rstrip(".").split("."):
        if label:
            hasil += bytes([len(label)]) + label.encode()
    return hasil + b"\x00"


def rekaman(nama_ptr, tipe, ttl, rdata):
    return (nama_ptr + struct.pack(">HHIH", tipe, 1, ttl,
                                   len(rdata)) + rdata)


def respons_dns(query, lewat_tcp):
    if len(query) < 12:
        return None
    qid, flags, qd = struct.unpack(">HHH", query[:6])
    nama, pos = urai_nama(query, 12)
    qtype, qclass = struct.unpack(">HH", query[pos:pos + 4])
    pertanyaan = query[12:pos + 4]
    ptr = b"\xc0\x0c"  # pointer ke nama pertanyaan
    jawaban = b""
    otoritas = b""
    an = ns = 0
    rcode = 0
    tc = 0
    nama_kecil = nama.lower()
    if nama_kecil == "potong.test" and not lewat_tcp:
        tc = 1
    elif nama_kecil == "hilang.test":
        rcode = 3
        soa = (kode_nama("ns.example.test")
               + kode_nama("hostmaster.example.test")
               + struct.pack(">IIIII", 2026122201, 7200,
                             3600, 1209600, 300))
        otoritas = rekaman(kode_nama("example.test"), 6,
                           300, soa)
        ns = 1
    elif nama_kecil == "alias.test" and qtype == 5:
        jawaban = rekaman(ptr, 5, 300,
                          kode_nama("example.test"))
        an = 1
    elif qtype == 1:  # A
        ip = [(192, 0, 2, 99)] if nama_kecil == "potong.test" \
            else [(192, 0, 2, 1), (192, 0, 2, 2)]
        for oktet in ip:
            jawaban += rekaman(ptr, 1, 300, bytes(oktet))
            an += 1
    elif qtype == 28:  # AAAA 2001:db8::1
        rdata = bytes.fromhex("20010db8000000000000000000000001")
        jawaban = rekaman(ptr, 28, 300, rdata)
        an = 1
    elif qtype == 15:  # MX
        rdata = struct.pack(">H", 10) \
            + kode_nama("mail.example.test")
        jawaban = rekaman(ptr, 15, 300, rdata)
        an = 1
    elif qtype == 16:  # TXT dua string
        rdata = b"\x04halo\x05dzeck"
        jawaban = rekaman(ptr, 16, 300, rdata)
        an = 1
    elif qtype == 2:  # NS
        jawaban = rekaman(ptr, 2, 300,
                          kode_nama("ns.example.test"))
        an = 1
    else:
        rcode = 4  # NotImp untuk tipe lain di mock ini
    flags_balasan = 0x8180 | (tc << 9) | rcode
    kepala = struct.pack(">HHHHHH", qid, flags_balasan, 1,
                         an, ns, 0)
    return kepala + pertanyaan + jawaban + otoritas


def mode_dns(port_file):
    udp = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    udp.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    udp.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
    udp.bind(("127.0.0.1", 0))
    port = udp.getsockname()[1]
    tcp = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    tcp.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    tcp.bind(("127.0.0.1", port))
    tcp.listen(8)
    tulis_port(port_file, port)

    def layani_tcp():
        while True:
            conn, _ = tcp.accept()
            with conn:
                kepala = conn.recv(2)
                if len(kepala) < 2:
                    continue
                panjang = struct.unpack(">H", kepala)[0]
                query = b""
                while len(query) < panjang:
                    potong = conn.recv(panjang - len(query))
                    if not potong:
                        break
                    query += potong
                balasan = respons_dns(query, True)
                if balasan:
                    conn.sendall(struct.pack(">H",
                                             len(balasan))
                                 + balasan)

    threading.Thread(target=layani_tcp, daemon=True).start()
    while True:
        query, alamat = udp.recvfrom(65535)
        balasan = respons_dns(query, False)
        if balasan:
            # Balas lewat socket terhubung baru yang terikat
            # port yang sama (SO_REUSEPORT): sendto() UDP
            # tak terhubung ditolak sandbox mesin ini
            # (EPERM), sedangkan send() sesudah connect()
            # diizinkan -- pola yang sama dipakai klien
            # DZECK-nya. Port sumber tetap port server,
            # jadi socket klien yang terhubung menerimanya.
            soket_balas = socket.socket(
                socket.AF_INET, socket.SOCK_DGRAM)
            soket_balas.setsockopt(
                socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            soket_balas.setsockopt(
                socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
            soket_balas.bind(("127.0.0.1", port))
            soket_balas.connect(alamat)
            soket_balas.send(balasan)
            soket_balas.close()


# --- WebSocket -----------------------------------------------------------

def baca_tepat(conn, n):
    data = b""
    while len(data) < n:
        potong = conn.recv(n - len(data))
        if not potong:
            raise ConnectionError("putus")
        data += potong
    return data


def baca_frame(conn):
    b0, b1 = baca_tepat(conn, 2)
    fin = b0 >= 0x80
    opcode = b0 & 0x0F
    bermask = b1 >= 0x80
    ukuran = b1 & 0x7F
    if ukuran == 126:
        ukuran = struct.unpack(">H", baca_tepat(conn, 2))[0]
    elif ukuran == 127:
        ukuran = struct.unpack(">Q", baca_tepat(conn, 8))[0]
    mask = baca_tepat(conn, 4) if bermask else b"\x00" * 4
    payload = bytearray(baca_tepat(conn, ukuran))
    if bermask:
        for i in range(len(payload)):
            payload[i] ^= mask[i % 4]
    return fin, opcode, bermask, bytes(payload)


def kirim_frame(conn, opcode, payload, fin=True):
    b0 = (0x80 if fin else 0) | opcode
    ukuran = len(payload)
    if ukuran < 126:
        kepala = bytes([b0, ukuran])
    elif ukuran < 65536:
        kepala = bytes([b0, 126]) + struct.pack(">H", ukuran)
    else:
        kepala = bytes([b0, 127]) + struct.pack(">Q", ukuran)
    conn.sendall(kepala + payload)


def layani_ws(conn, salah_accept):
    with conn:
        data = b""
        while b"\r\n\r\n" not in data:
            potong = conn.recv(4096)
            if not potong:
                return
            data += potong
        kepala = data.split(b"\r\n\r\n", 1)[0].decode(
            "latin1")
        kunci = ""
        for baris in kepala.split("\r\n"):
            if baris.lower().startswith("sec-websocket-key:"):
                kunci = baris.split(":", 1)[1].strip()
        if not kunci:
            conn.sendall(b"HTTP/1.1 400 Bad Request\r\n"
                         b"Content-Length: 0\r\n\r\n")
            return
        accept = base64.b64encode(hashlib.sha1(
            (kunci + GUID).encode()).digest()).decode()
        if salah_accept:
            accept = base64.b64encode(b"salah" * 4).decode()
        conn.sendall((
            "HTTP/1.1 101 Switching Protocols\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        ).encode())
        while True:
            try:
                fin, opcode, bermask, payload = \
                    baca_frame(conn)
            except (ConnectionError, OSError):
                return
            if not bermask:
                # Frame klien wajib bermask (RFC 6455 5.3).
                kirim_frame(conn, 8,
                            struct.pack(">H", 1002))
                return
            if opcode == 1:  # teks
                teks = payload.decode("utf-8", "replace")
                if teks == "minta-tutup":
                    kirim_frame(conn, 8, struct.pack(
                        ">H", 1001) + b"server pergi")
                    continue
                if teks == "ping-dulu":
                    kirim_frame(conn, 9, b"srv")
                    kirim_frame(conn, 1, b"sesudah-ping")
                    continue
                balasan = ("DZECK: " + teks.upper()).encode()
                # Sengaja terfragmentasi dua frame.
                tengah = max(1, len(balasan) // 2)
                kirim_frame(conn, 1, balasan[:tengah],
                            fin=False)
                kirim_frame(conn, 0, balasan[tengah:])
            elif opcode == 2:  # biner: echo apa adanya
                kirim_frame(conn, 2, payload)
            elif opcode == 9:  # ping -> pong
                kirim_frame(conn, 10, payload)
            elif opcode == 10:  # pong: abaikan
                continue
            elif opcode == 8:  # close: balas lalu tutup
                kirim_frame(conn, 8, payload)
                return
            else:
                kirim_frame(conn, 8,
                            struct.pack(">H", 1003))
                return


def mode_ws(port_file, salah_accept):
    server = socket.socket(socket.AF_INET,
                           socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET,
                      socket.SO_REUSEADDR, 1)
    server.bind(("127.0.0.1", 0))
    server.listen(8)
    tulis_port(port_file, server.getsockname()[1])
    while True:
        conn, _ = server.accept()
        threading.Thread(target=layani_ws,
                         args=(conn, salah_accept),
                         daemon=True).start()


# --- HTTP keep-alive -----------------------------------------------------

class MockHttp:
    def __init__(self):
        self.nomor_koneksi = 0
        self.kunci = threading.Lock()

    def layani(self, conn):
        with self.kunci:
            self.nomor_koneksi += 1
            nomor = self.nomor_koneksi
        sisa = b""
        with conn:
            while True:
                while b"\r\n\r\n" not in sisa:
                    potong = conn.recv(65536)
                    if not potong:
                        return
                    sisa += potong
                kepala, sisa = sisa.split(b"\r\n\r\n", 1)
                baris = kepala.decode("latin1").split("\r\n")
                metode, path = baris[0].split(" ")[:2]
                panjang = 0
                for h in baris[1:]:
                    if h.lower().startswith("content-length:"):
                        panjang = int(h.split(":", 1)[1])
                while len(sisa) < panjang:
                    potong = conn.recv(65536)
                    if not potong:
                        return
                    sisa += potong
                body, sisa = sisa[:panjang], sisa[panjang:]
                if path == "/chunked":
                    conn.sendall((
                        "HTTP/1.1 200 OK\r\n"
                        "Content-Type: text/plain\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Transfer-Encoding: chunked\r\n\r\n"
                        "4\r\nWiki\r\n5\r\npedia\r\n"
                        "0\r\nX-Trailer: selesai\r\n\r\n"
                    ).encode())
                elif path == "/sela":
                    conn.sendall((
                        "HTTP/1.1 100 Continue\r\n\r\n"
                        "HTTP/1.1 200 OK\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Content-Length: 4\r\n\r\nsela"
                    ).encode())
                elif path == "/tutup":
                    conn.sendall((
                        "HTTP/1.1 200 OK\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Connection: close\r\n"
                        "Content-Length: 5\r\n\r\ntutup"
                    ).encode())
                    return
                elif path == "/basi":
                    # Respons normal keep-alive, lalu socket
                    # ditutup diam-diam: klien mengira masih
                    # bisa dipakai ulang (koneksi basi).
                    conn.sendall((
                        "HTTP/1.1 200 OK\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Content-Length: 4\r\n\r\nbasi"
                    ).encode())
                    return
                elif metode == "POST" and path == "/echo":
                    conn.sendall((
                        "HTTP/1.1 200 OK\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        f"Content-Length: {len(body)}\r\n\r\n"
                    ).encode() + body)
                elif path == "/halo":
                    conn.sendall((
                        "HTTP/1.1 200 OK\r\n"
                        "Content-Type: text/plain\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Content-Length: 4\r\n\r\nhalo"
                    ).encode())
                else:
                    conn.sendall((
                        "HTTP/1.1 404 Not Found\r\n"
                        f"X-Koneksi: {nomor}\r\n"
                        "Content-Length: 9\r\n\r\ntidak ada"
                    ).encode())


def mode_http(port_file):
    server = socket.socket(socket.AF_INET,
                           socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET,
                      socket.SO_REUSEADDR, 1)
    server.bind(("127.0.0.1", 0))
    server.listen(16)
    tulis_port(port_file, server.getsockname()[1])
    mock = MockHttp()
    while True:
        conn, _ = server.accept()
        threading.Thread(target=mock.layani, args=(conn,),
                         daemon=True).start()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode",
                        choices=["dns", "ws", "http"])
    parser.add_argument("--port-file", required=True)
    parser.add_argument("--salah-accept",
                        action="store_true")
    arg = parser.parse_args()
    if arg.mode == "dns":
        mode_dns(arg.port_file)
    elif arg.mode == "ws":
        mode_ws(arg.port_file, arg.salah_accept)
    else:
        mode_http(arg.port_file)
    return 0


if __name__ == "__main__":
    sys.exit(main())
