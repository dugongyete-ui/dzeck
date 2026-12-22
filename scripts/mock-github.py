#!/usr/bin/env python3
"""Mock GitHub untuk tes OAuth registry DZECK (scripts/oauth-github-test.sh).

Meniru tiga endpoint yang dipakai alur login GitHub:
  POST /login/device/code          -> device_code/user_code (chunked)
  POST /login/oauth/access_token   -> authorization_pending sekali,
                                      lalu access_token (chunked)
  GET  /user                       -> profil login Dzeck-Uji (chunked,
                                      ada karakter multibyte UTF-8)

Perilaku penolakan meniru GitHub:
  - client_id selain "client-uji-dzeck" -> 400
  - GET /user tanpa User-Agent -> 403
  - GET /user token selain yang dikenal -> 401
  - token "gho_token_squatter_123" -> login "Squatter"
    (untuk tes namespace lokal yang sudah diklaim -> 409)

Semua request dicatat ke berkas log (argv[2]) agar skrip tes
bisa memeriksa header Accept/Authorization/User-Agent.

Pakai: mock-github.py <port> <berkas-log> <berkas-port>
Port 0 = bebas; port terpilih ditulis ke berkas-port.
Hanya untuk tes lokal; bukan bagian produksi DZECK.
"""

import json
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs

CLIENT_ID = ("client-uji-dzeck", "Ov23li2bhMIXkNUsZrxY")
DEVICE_CODE = "device-code-uji"
USER_CODE = "WDJB-MJHT"
TOKEN_BAIK = "gho_token_uji_1234567890"
TOKEN_SQUATTER = "gho_token_squatter_123"

LOG_PATH = sys.argv[2] if len(sys.argv) > 2 else "/dev/null"
poll_ke = 0


def catat(baris):
    with open(LOG_PATH, "a", encoding="utf-8") as f:
        f.write(baris + "\n")


class Penangan(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def kirim_chunked(self, status, body_bytes):
        # Kirim dua chunk agar dekode chunked pkg/registry
        # benar-benar teruji, termasuk ukuran byte UTF-8.
        tengah = len(body_bytes) // 2
        # Jangan belah di tengah urutan UTF-8: geser ke batas
        # karakter (byte lanjutan 10xxxxxx).
        while tengah < len(body_bytes) and (body_bytes[tengah] & 0xC0) == 0x80:
            tengah += 1
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Transfer-Encoding", "chunked")
        self.send_header("Connection", "close")
        self.end_headers()
        for potong in (body_bytes[:tengah], body_bytes[tengah:]):
            if potong:
                self.wfile.write(b"%x\r\n" % len(potong))
                self.wfile.write(potong + b"\r\n")
        self.wfile.write(b"0\r\n\r\n")
        self.close_connection = True

    def kirim_json(self, status, objek):
        self.kirim_chunked(status, json.dumps(objek).encode("utf-8"))

    def baca_form(self):
        panjang = int(self.headers.get("Content-Length") or 0)
        mentah = self.rfile.read(panjang).decode("utf-8") if panjang else ""
        return {k: v[0] for k, v in parse_qs(mentah).items()}

    def do_POST(self):
        global poll_ke
        catat("POST %s accept=%s content-type=%s" % (
            self.path,
            self.headers.get("Accept", ""),
            self.headers.get("Content-Type", "")))
        form = self.baca_form()
        if self.path == "/login/device/code":
            if form.get("client_id") not in CLIENT_ID:
                self.kirim_json(400, {"error": "invalid_client",
                                      "error_description": "client_id salah"})
                return
            poll_ke = 0
            basis = "http://127.0.0.1:%d" % self.server.server_address[1]
            self.kirim_json(200, {
                "device_code": DEVICE_CODE,
                "user_code": USER_CODE,
                "verification_uri": basis + "/login/device",
                "verification_uri_complete":
                    basis + "/login/device?user_code=" + USER_CODE,
                "expires_in": 60,
                "interval": 1,
            })
            return
        if self.path == "/login/oauth/access_token":
            if (form.get("client_id") not in CLIENT_ID
                    or form.get("device_code") != DEVICE_CODE
                    or form.get("grant_type")
                    != "urn:ietf:params:oauth:grant-type:device_code"):
                self.kirim_json(400, {"error": "invalid_grant"})
                return
            poll_ke += 1
            if poll_ke < 2:
                self.kirim_json(200, {
                    "error": "authorization_pending",
                    "error_description": "pengguna belum mengotorisasi",
                })
                return
            self.kirim_json(200, {
                "access_token": TOKEN_BAIK,
                "token_type": "bearer",
                "scope": "",
            })
            return
        self.kirim_json(404, {"error": "tidak ada"})

    def do_GET(self):
        catat("GET %s authorization=%s user-agent=%s accept=%s" % (
            self.path,
            self.headers.get("Authorization", ""),
            self.headers.get("User-Agent", ""),
            self.headers.get("Accept", "")))
        if self.path != "/user":
            self.kirim_json(404, {"message": "Not Found"})
            return
        if not self.headers.get("User-Agent"):
            self.kirim_json(403, {
                "message": "Request forbidden by administrative rules. "
                           "Please make sure your request has a "
                           "User-Agent header."})
            return
        auth = self.headers.get("Authorization", "")
        if auth == "Bearer " + TOKEN_BAIK:
            # login huruf campuran: namespace harus jadi huruf
            # kecil "dzeck-uji". name multibyte menguji dekode
            # chunked per byte.
            self.kirim_json(200, {"login": "Dzeck-Uji", "id": 12345,
                                  "name": "é\U0001F600 dzeck uji",
                                  "type": "User"})
            return
        if auth == "Bearer " + TOKEN_SQUATTER:
            self.kirim_json(200, {"login": "Squatter", "id": 999,
                                  "type": "User"})
            return
        self.kirim_json(401, {"message": "Bad credentials"})


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    server = HTTPServer(("127.0.0.1", port), Penangan)
    if len(sys.argv) > 3:
        with open(sys.argv[3], "w", encoding="utf-8") as f:
            f.write(str(server.server_address[1]))
    catat("mock-github siap di port %d" % server.server_address[1])
    server.serve_forever()


if __name__ == "__main__":
    main()
