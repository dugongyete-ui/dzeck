#!/usr/bin/env python3
"""Playground DZECK: editor browser + Run tanpa install.
Jalankan: python3 playground/server.py [port]
Butuh binary dzeckc (DZECKC env atau ../target/release/dzeckc)."""
import json, os, subprocess, sys, tempfile
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DZECKC = os.environ.get("DZECKC", str(ROOT / "target/release/dzeckc"))
HTML = (Path(__file__).parent / "index.html").read_text()

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        body = HTML.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        data = json.loads(self.rfile.read(n) or b"{}")
        code = data.get("code", "")[:20000]
        out = run_dzeck(code)
        body = json.dumps({"output": out}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

def run_dzeck(code):
    with tempfile.TemporaryDirectory() as td:
        src = Path(td) / "main.dzeck"
        exe = Path(td) / "program"
        src.write_text(code)
        try:
            c = subprocess.run([DZECKC, str(src), "-o", str(exe)],
                               capture_output=True, text=True, timeout=15)
            if c.returncode != 0:
                return (c.stdout + c.stderr).strip()
            r = subprocess.run([str(exe)], capture_output=True, text=True, timeout=5)
            return (r.stdout + r.stderr).strip() or "(tidak ada keluaran)"
        except subprocess.TimeoutExpired:
            return "Waktu habis: program berjalan terlalu lama."
        except Exception as e:
            return f"Galat playground: {e}"

if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8090
    print(f"Playground DZECK di http://localhost:{port}")
    HTTPServer(("0.0.0.0", port), Handler).serve_forever()
