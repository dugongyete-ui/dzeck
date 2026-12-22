#!/usr/bin/env python3
"""Klien uji HTTP/2 mentah untuk scripts/http2-test.sh.

Lawaan uji frame-per-frame bagi stdlib::http2: menulis
preface + frame SETTINGS/PING/HEADERS/DATA/WINDOW_UPDATE/
CONTINUATION/GOAWAY sendiri dan mengodekan HPACK sendiri
(indexed, literal incremental/without/never indexing,
string Huffman). Klien nyata utamanya tetap curl
--http2-prior-knowledge (nghttp2) di http2-test.sh;
klien ini menjangkau kasus yang tidak bisa dipaksa dari
curl: multiplexing berselang-seling, fragmentasi
CONTINUATION, pseudo-header hilang, preface rusak,
frame pertama bukan SETTINGS, dan HPACK rusak.

Pemakaian: http2-klien-uji.py <port>
Mencetak "LULUS: <nama>" per pemeriksaan; keluar 1 bila
ada yang gagal.
"""

import socket
import struct
import sys

PREFACE = b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"

# Panjang kode Huffman RFC 7541 Appendix B (simbol
# 0..256, 256 = EOS); kode dibangun kanonik.
HUFF_LEN = [
    13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28,
    28, 28, 28, 28, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28,
    6, 10, 10, 12, 13, 6, 8, 11, 10, 10, 8, 11, 8, 6, 6, 6,
    5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8, 15, 6, 12, 10,
    13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6,
    15, 5, 6, 5, 6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5,
    6, 7, 6, 5, 5, 6, 7, 7, 7, 7, 7, 15, 11, 14, 13, 28,
    20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23, 23, 23, 24, 23,
    24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24,
    22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23,
    21, 21, 22, 21, 23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23,
    26, 26, 20, 19, 22, 23, 22, 25, 26, 26, 26, 27, 27, 26, 24, 25,
    19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26, 28, 27, 27, 27,
    20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23,
    26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26,
    30,
]


def huff_codes():
    codes = [0] * 257
    nxt = 0
    for length in range(1, 31):
        for sym in range(257):
            if HUFF_LEN[sym] == length:
                codes[sym] = nxt
                nxt += 1
        nxt <<= 1
    return codes


HUFF_CODE = huff_codes()


def huff_encode(data: bytes) -> bytes:
    bits = 0
    nbits = 0
    out = bytearray()
    for b in data:
        bits = (bits << HUFF_LEN[b]) | HUFF_CODE[b]
        nbits += HUFF_LEN[b]
        while nbits >= 8:
            nbits -= 8
            out.append((bits >> nbits) & 0xFF)
        bits &= (1 << nbits) - 1 if nbits else 0
    if nbits:
        # Padding bit 1 (awalan EOS).
        out.append(((bits << (8 - nbits)) | ((1 << (8 - nbits)) - 1)) & 0xFF)
    return bytes(out)


def huff_decode(data: bytes) -> bytes:
    rev = {(HUFF_LEN[s], HUFF_CODE[s]): s for s in range(257)}
    out = bytearray()
    code = 0
    length = 0
    for byte in data:
        for i in range(7, -1, -1):
            code = (code << 1) | ((byte >> i) & 1)
            length += 1
            if (length, code) in rev:
                sym = rev[(length, code)]
                if sym == 256:
                    raise ValueError("EOS di tengah string")
                out.append(sym)
                code = 0
                length = 0
    if length >= 8 or code != (1 << length) - 1:
        raise ValueError("padding Huffman rusak")
    return bytes(out)


STATIC = [
    (":authority", ""), (":method", "GET"), (":method", "POST"),
    (":path", "/"), (":path", "/index.html"), (":scheme", "http"),
    (":scheme", "https"), (":status", "200"), (":status", "204"),
    (":status", "206"), (":status", "304"), (":status", "400"),
    (":status", "404"), (":status", "500"), ("accept-charset", ""),
    ("accept-encoding", "gzip, deflate"), ("accept-language", ""),
    ("accept-ranges", ""), ("accept", ""),
    ("access-control-allow-origin", ""), ("age", ""), ("allow", ""),
    ("authorization", ""), ("cache-control", ""),
    ("content-disposition", ""), ("content-encoding", ""),
    ("content-language", ""), ("content-length", ""),
    ("content-location", ""), ("content-range", ""),
    ("content-type", ""), ("cookie", ""), ("date", ""), ("etag", ""),
    ("expect", ""), ("expires", ""), ("from", ""), ("host", ""),
    ("if-match", ""), ("if-modified-since", ""), ("if-none-match", ""),
    ("if-range", ""), ("if-unmodified-since", ""), ("last-modified", ""),
    ("link", ""), ("location", ""), ("max-forwards", ""),
    ("proxy-authenticate", ""), ("proxy-authorization", ""),
    ("range", ""), ("referer", ""), ("refresh", ""), ("retry-after", ""),
    ("server", ""), ("set-cookie", ""), ("strict-transport-security", ""),
    ("transfer-encoding", ""), ("user-agent", ""), ("vary", ""),
    ("via", ""), ("www-authenticate", ""),
]


def enc_int(prefix_bits, prefix_val, value):
    mask = (1 << prefix_bits) - 1
    if value < mask:
        return bytes([prefix_val | value])
    out = bytearray([prefix_val | mask])
    value -= mask
    while value >= 128:
        out.append((value % 128) + 128)
        value //= 128
    out.append(value)
    return bytes(out)


def enc_str(data: bytes, huffman=False):
    if huffman:
        enc = huff_encode(data)
        return enc_int(7, 0x80, len(enc)) + enc
    return enc_int(7, 0, len(data)) + data


def indexed(i):
    return enc_int(7, 0x80, i)


def literal_inc(name_idx, name, value, huffman_value=False):
    out = enc_int(6, 0x40, name_idx)
    if name_idx == 0:
        out += enc_str(name.encode())
    return out + enc_str(value, huffman_value) \
        if isinstance(value, bytes) else \
        out + enc_str(value.encode(), huffman_value)


def literal_no(name_idx, name, value):
    out = enc_int(4, 0x00, name_idx)
    if name_idx == 0:
        out += enc_str(name.encode())
    return out + enc_str(value.encode())


class HpackDecoder:
    def __init__(self):
        self.dynamic = []

    def entry(self, i):
        if 1 <= i <= 61:
            return STATIC[i - 1]
        return self.dynamic[i - 62]

    def read_int(self, buf, pos, prefix):
        mask = (1 << prefix) - 1
        value = buf[pos] & mask
        pos += 1
        if value < mask:
            return value, pos
        shift = 0
        while True:
            b = buf[pos]
            pos += 1
            value += (b & 0x7F) << shift
            shift += 7
            if not b & 0x80:
                return value, pos

    def read_str(self, buf, pos):
        huff = bool(buf[pos] & 0x80)
        n, pos = self.read_int(buf, pos, 7)
        raw = buf[pos:pos + n]
        return (huff_decode(raw) if huff else raw).decode(), pos + n

    def decode(self, buf):
        fields = []
        pos = 0
        while pos < len(buf):
            b = buf[pos]
            if b & 0x80:
                i, pos = self.read_int(buf, pos, 7)
                fields.append(self.entry(i))
            elif b & 0xC0 == 0x40:
                i, pos = self.read_int(buf, pos, 6)
                if i == 0:
                    name, pos = self.read_str(buf, pos)
                else:
                    name = self.entry(i)[0]
                value, pos = self.read_str(buf, pos)
                self.dynamic.insert(0, (name, value))
                fields.append((name, value))
            elif b & 0xE0 == 0x20:
                _size, pos = self.read_int(buf, pos, 5)
            else:
                i, pos = self.read_int(buf, pos, 4)
                if i == 0:
                    name, pos = self.read_str(buf, pos)
                else:
                    name = self.entry(i)[0]
                value, pos = self.read_str(buf, pos)
                fields.append((name, value))
        return fields


def frame(ftype, flags, stream, payload=b""):
    return struct.pack(">I", len(payload))[1:] + bytes([ftype, flags]) \
        + struct.pack(">I", stream) + payload


class Conn:
    def __init__(self, port):
        self.sock = socket.create_connection(("127.0.0.1", port), timeout=5)
        self.buf = b""
        self.decoder = HpackDecoder()
        self.seen = []

    def send(self, data):
        self.sock.sendall(data)

    def read_frame(self):
        while len(self.buf) < 9:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise EOFError("koneksi ditutup server")
            self.buf += chunk
        length = int.from_bytes(self.buf[0:3], "big")
        ftype, flags = self.buf[3], self.buf[4]
        stream = struct.unpack(">I", self.buf[5:9])[0] & 0x7FFFFFFF
        while len(self.buf) < 9 + length:
            chunk = self.sock.recv(65536)
            if not chunk:
                raise EOFError("koneksi ditutup di tengah frame")
            self.buf += chunk
        payload = self.buf[9:9 + length]
        self.buf = self.buf[9 + length:]
        f = (ftype, flags, stream, payload)
        self.seen.append(f)
        return f

    def until(self, pred, maks=200):
        got = []
        for _ in range(maks):
            f = self.read_frame()
            got.append(f)
            if pred(f):
                return got
        raise AssertionError("frame yang ditunggu tidak datang: %r" % (got,))

    def response(self, stream):
        """Kumpulkan HEADERS+DATA satu stream sampai END_STREAM/RST."""
        status = None
        headers = []
        body = b""
        for _ in range(200):
            ftype, flags, sid, payload = self.read_frame()
            if sid != stream:
                continue
            if ftype == 1:  # HEADERS
                frag = payload
                if flags & 0x8:
                    frag = frag[1:len(frag) - frag[0]]
                if flags & 0x20:
                    frag = frag[5:]
                # Gabung CONTINUATION bila perlu.
                while not flags & 0x4:
                    t2, fl2, _s2, p2 = self.read_frame()
                    assert t2 == 9, "bukan CONTINUATION"
                    frag += p2
                    flags = fl2
                headers = self.decoder.decode(frag)
                for n, v in headers:
                    if n == ":status":
                        status = int(v)
                if flags & 0x1:
                    return status, headers, body
            elif ftype == 0:  # DATA
                data = payload
                if flags & 0x8:
                    data = data[1:len(data) - data[0]]
                body += data
                if flags & 0x1:
                    return status, headers, body
            elif ftype == 3:  # RST_STREAM
                return ("rst", struct.unpack(">I", payload)[0]), headers, body
        raise AssertionError("respons stream %d tidak selesai" % stream)

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass


GAGAL = []


def periksa(nama, fn):
    try:
        fn()
        print("LULUS: mentah: " + nama, flush=True)
    except Exception as e:  # noqa: BLE001 - laporkan semua
        GAGAL.append(nama)
        print("GAGAL: mentah: %s (%s)" % (nama, e), flush=True)


def main():
    port = int(sys.argv[1])
    c = Conn(port)

    def t_preface_settings():
        c.send(PREFACE + frame(4, 0, 0, struct.pack(">HI", 5, 16384)))
        frames = c.until(lambda f: f[0] == 4 and f[1] & 0x1)
        settings = [f for f in frames if f[0] == 4 and not f[1] & 0x1]
        assert settings, "server tidak mengirim SETTINGS"
        pairs = {}
        payload = settings[0][3]
        for i in range(0, len(payload), 6):
            pairs[struct.unpack(">H", payload[i:i + 2])[0]] = \
                struct.unpack(">I", payload[i + 2:i + 6])[0]
        assert pairs.get(2) == 0, "ENABLE_PUSH harus 0: %r" % pairs
        assert pairs.get(4) == 1048576, "INITIAL_WINDOW_SIZE: %r" % pairs
        assert any(f[0] == 8 and f[2] == 0 for f in frames), \
            "tidak ada WINDOW_UPDATE koneksi awal"
    periksa("preface + SETTINGS server + SETTINGS ACK", t_preface_settings)

    def t_ping():
        c.send(frame(6, 0, 0, b"12345678"))
        frames = c.until(lambda f: f[0] == 6)
        assert frames[-1][1] & 0x1, "PING balasan bukan ACK"
        assert frames[-1][3] == b"12345678", "payload PING ACK beda"
    periksa("PING dibalas ACK payload sama", t_ping)

    def t_huffman():
        # x-uji: www.example.com dikodekan Huffman persis
        # vektor RFC 7541 C.4.1 (f1e3c2e5f23a6ba0ab90f4ff),
        # disisipkan ke tabel dinamis (literal incremental).
        block = indexed(2) + indexed(6) \
            + literal_no(4, None, "/header") \
            + enc_int(6, 0x40, 0) + enc_str(b"x-uji") \
            + enc_int(7, 0x80, 12) \
            + bytes.fromhex("f1e3c2e5f23a6ba0ab90f4ff")
        c.send(frame(1, 0x5, 1, block))
        status, _h, body = c.response(1)
        assert status == 200, status
        assert body == b"www.example.com", body
    periksa("GET pseudo-header + Huffman RFC sampai handler", t_huffman)

    def t_dinamis():
        # Indeks 62 = entri dinamis x-uji dari pemeriksaan lalu.
        block = indexed(2) + indexed(6) \
            + literal_no(4, None, "/header") + indexed(62)
        c.send(frame(1, 0x5, 3, block))
        status, _h, body = c.response(3)
        assert status == 200 and body == b"www.example.com", (status, body)
    periksa("tabel dinamis HPACK (indexed 62)", t_dinamis)

    def t_post_data():
        block = indexed(3) + indexed(6) \
            + literal_no(4, None, "/echo") \
            + literal_no(28, None, "11")
        c.send(frame(1, 0x4, 5, block))
        c.send(frame(0, 0, 5, b"halo-"))
        c.send(frame(0, 0x1, 5, b"dunia!"))
        status, _h, body = c.response(5)
        assert status == 200 and body == b"halo-dunia!", (status, body)
        assert any(f[0] == 8 and f[2] == 0 for f in c.seen), \
            "server tidak mengirim WINDOW_UPDATE pengisian ulang"
    periksa("POST body DATA dua frame + WINDOW_UPDATE", t_post_data)

    def t_multiplex():
        def kepala(path, clen):
            return indexed(3) + indexed(6) \
                + literal_no(4, None, path) \
                + literal_no(28, None, str(clen))
        c.send(frame(1, 0x4, 7, kepala("/echo", 5)))
        c.send(frame(1, 0x4, 9, kepala("/echo", 8)))
        c.send(frame(0, 0x1, 9, b"sembilan"))
        c.send(frame(0, 0x1, 7, b"tujuh"))
        hasil = {}
        for _ in range(2):
            # Baca respons stream mana pun yang selesai dulu.
            status = None
            body = b""
            sid_aktif = None
            for _i in range(200):
                ftype, flags, sid, payload = c.read_frame()
                if ftype == 1 and sid in (7, 9):
                    sid_aktif = sid
                    hdrs = c.decoder.decode(payload)
                    status = int(dict(hdrs)[":status"])
                    if flags & 0x1:
                        break
                elif ftype == 0 and sid in (7, 9):
                    sid_aktif = sid
                    body += payload
                    if flags & 0x1:
                        break
            hasil[sid_aktif] = (status, body)
        assert hasil.get(7) == (200, b"tujuh"), hasil
        assert hasil.get(9) == (200, b"sembilan"), hasil
    periksa("dua stream multiplex satu koneksi", t_multiplex)

    def t_window_update():
        c.send(frame(8, 0, 0, struct.pack(">I", 1000)))
        block = indexed(2) + indexed(6) + indexed(4)
        c.send(frame(1, 0x5, 11, block))
        status, _h, body = c.response(11)
        assert status == 200 and body == b"Halo HTTP/2 DZECK\n", \
            (status, body)
    periksa("WINDOW_UPDATE klien diterima, GET lanjut", t_window_update)

    def t_frame_asing():
        c.send(frame(0x99, 0, 0, b"abc"))
        c.send(frame(6, 0, 0, b"87654321"))
        frames = c.until(lambda f: f[0] == 6)
        assert frames[-1][3] == b"87654321"
    periksa("frame tak dikenal diabaikan", t_frame_asing)

    def t_tanpa_path():
        block = indexed(2) + indexed(6)  # tanpa :path
        c.send(frame(1, 0x5, 13, block))
        status, _h, _b = c.response(13)
        assert status == ("rst", 1), status
    periksa("pseudo-header :path hilang -> RST_STREAM", t_tanpa_path)

    def t_continuation():
        block = indexed(2) + indexed(6) \
            + literal_no(4, None, "/halo")
        separuh = len(block) // 2
        c.send(frame(1, 0x1, 15, block[:separuh]))
        c.send(frame(9, 0x4, 15, block[separuh:]))
        status, _h, body = c.response(15)
        assert status == 200, status
        assert b'"protokol":"HTTP/2"' in body, body
    periksa("blok header HEADERS+CONTINUATION", t_continuation)

    def t_goaway_klien():
        c.send(frame(7, 0, 0, struct.pack(">II", 15, 0)))
        c.sock.settimeout(3)
        sisa = c.sock.recv(65536)
        assert sisa == b"", "server tidak menutup sesudah GOAWAY klien"
    periksa("GOAWAY klien menutup koneksi", t_goaway_klien)
    c.close()

    def koneksi_baru():
        k = Conn(port)
        return k

    def t_preface_rusak():
        k = koneksi_baru()
        k.send(b"GET / HTTP/1.1\r\nHost: x\r\n\r\n")
        frames = k.until(lambda f: f[0] == 7)
        kode = struct.unpack(">I", frames[-1][3][4:8])[0]
        assert kode == 1, kode
        k.close()
    periksa("preface rusak -> GOAWAY PROTOCOL_ERROR", t_preface_rusak)

    def t_bukan_settings():
        k = koneksi_baru()
        k.send(PREFACE + frame(6, 0, 0, b"12345678"))
        frames = k.until(lambda f: f[0] == 7)
        kode = struct.unpack(">I", frames[-1][3][4:8])[0]
        assert kode == 1, kode
        k.close()
    periksa("frame pertama bukan SETTINGS -> GOAWAY", t_bukan_settings)

    def t_hpack_rusak():
        k = koneksi_baru()
        k.send(PREFACE + frame(4, 0, 0))
        k.until(lambda f: f[0] == 4 and f[1] & 0x1)
        k.send(frame(1, 0x5, 1, b"\x80"))  # indexed 0: tidak sah
        frames = k.until(lambda f: f[0] == 7)
        kode = struct.unpack(">I", frames[-1][3][4:8])[0]
        assert kode == 9, kode
        k.close()
    periksa("HPACK rusak -> GOAWAY COMPRESSION_ERROR", t_hpack_rusak)

    if GAGAL:
        print("klien mentah: %d gagal" % len(GAGAL))
        return 1
    print("klien mentah: semua lulus")
    return 0


if __name__ == "__main__":
    sys.exit(main())
