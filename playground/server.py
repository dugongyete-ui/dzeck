#!/usr/bin/env python3
"""Playground DZECK: editor browser + Run tanpa install.

Kompilasi memakai rantai DZECK murni (tanpa Rust, tanpa cc):

    kode .dzeck -> dzeckc-dzeck -> .s -> asm-dzeck -> .o
                -> link-dzeck -> executable -> dijalankan

Jalankan:
    python3 playground/server.py [port]

Lokasi rantai (urutan prioritas):
    DZECKC_DZECK / ASM_DZECK / LINK_DZECK   path tiap binary
    DZECK_HOME                              akar repo (binary di
                                            $DZECK_HOME/bootstrap/), atau
                                            direktori bootstrap/ itu sendiri
    (default)                               ../bootstrap/ relatif berkas ini

Env lain:
    PORT                port dengar (default 8090; argumen CLI menang)
    HOST                alamat dengar (default 0.0.0.0)
    MAX_CODE_BYTES      batas ukuran kode per request (default 20000)
    COMPILE_TIMEOUT     batas detik tiap tahap kompilasi (default 15)
    RUN_TIMEOUT         batas detik menjalankan program (default 5)

Catatan keamanan jujur: playground ini MENJALANKAN kode kiriman pengguna
by design. Batas ukuran/timeout/rlimit di sini bukan sandbox. Untuk
publik, jalankan di dalam container/VM terisolasi tanpa kredensial
(lihat playground/README.md).
"""
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
HTML = (HERE / "index.html").read_bytes()

MAX_CODE_BYTES = int(os.environ.get("MAX_CODE_BYTES", "20000"))
COMPILE_TIMEOUT = float(os.environ.get("COMPILE_TIMEOUT", "15"))
RUN_TIMEOUT = float(os.environ.get("RUN_TIMEOUT", "5"))
MAX_OUTPUT_CHARS = 65536


def _chain_paths():
    """Tentukan path ketiga binary rantai DZECK dari env/default."""
    home = os.environ.get("DZECK_HOME")
    if home:
        home = Path(home).expanduser()
        # DZECK_HOME boleh akar repo (bootstrap/ di dalamnya) atau
        # direktori bootstrap/ itu sendiri.
        base = home if (home / "dzeckc-dzeck").exists() else home / "bootstrap"
    else:
        base = HERE.parent / "bootstrap"
    return (
        os.environ.get("DZECKC_DZECK", str(base / "dzeckc-dzeck")),
        os.environ.get("ASM_DZECK", str(base / "asm-dzeck")),
        os.environ.get("LINK_DZECK", str(base / "link-dzeck")),
    )


DZECKC_DZECK, ASM_DZECK, LINK_DZECK = _chain_paths()


def _run_cmd(argv, timeout, cwd, rlimits=False):
    """Jalankan argv (tanpa shell). Kembalikan (kode_keluar, keluaran).

    kode_keluar None berarti timeout; proses (dan grupnya) dibunuh.
    """
    preexec = None
    if rlimits:
        def preexec():  # batas sumber daya untuk program pengguna
            import resource
            resource.setrlimit(resource.RLIMIT_CPU,
                               (int(timeout) + 1, int(timeout) + 2))
            resource.setrlimit(resource.RLIMIT_AS,
                               (512 * 1024 * 1024, 512 * 1024 * 1024))
            resource.setrlimit(resource.RLIMIT_FSIZE,
                               (10 * 1024 * 1024, 10 * 1024 * 1024))
            resource.setrlimit(resource.RLIMIT_NOFILE, (64, 64))
    # Env minimal: jangan bocorkan env server ke program pengguna.
    env = {"PATH": os.environ.get("PATH", "/usr/bin:/bin"), "HOME": cwd}
    proc = subprocess.Popen(
        argv, cwd=cwd, env=env, shell=False,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, errors="replace", start_new_session=True,
        preexec_fn=preexec,
    )
    try:
        out, _ = proc.communicate(timeout=timeout)
        return proc.returncode, out or ""
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            proc.kill()
        out, _ = proc.communicate()
        return None, out or ""


def _clean(text, tmpdir):
    """Potong keluaran dan sembunyikan path tmp server."""
    text = text.replace(tmpdir, ".").strip()
    if len(text) > MAX_OUTPUT_CHARS:
        text = text[:MAX_OUTPUT_CHARS] + "\n… (keluaran dipotong)"
    return text


def run_dzeck(code):
    """Kompilasi + jalankan kode. Kembalikan (ok, output)."""
    # Snippet tanpa fn main dibungkus otomatis, jadi `println(6 * 7);`
    # langsung jalan; program lengkap dengan fn main dipakai apa adanya.
    if not re.search(r"\bfn\s+main\s*\(", code):
        code = "fn main() {\n" + code + "\n}\n"
    missing = [p for p in (DZECKC_DZECK, ASM_DZECK, LINK_DZECK)
               if not os.access(p, os.X_OK)]
    if missing:
        return False, ("Galat playground: binary rantai DZECK tidak "
                       "ditemukan/tidak bisa dieksekusi: "
                       + ", ".join(missing)
                       + ". Atur DZECK_HOME atau "
                         "DZECKC_DZECK/ASM_DZECK/LINK_DZECK "
                         "(lihat playground/README.md).")
    with tempfile.TemporaryDirectory(prefix="dzeck-playground-") as td:
        src = Path(td) / "main.dzeck"
        asm = Path(td) / "program.s"
        obj = Path(td) / "program.o"
        exe = Path(td) / "program"
        src.write_text(code, encoding="utf-8")
        stages = [
            ("kompilasi (dzeckc-dzeck)", [DZECKC_DZECK, str(src), str(asm)]),
            ("assembler (asm-dzeck)", [ASM_DZECK, str(asm), str(obj)]),
            ("linker (link-dzeck)", [LINK_DZECK, str(obj), str(exe)]),
        ]
        for label, argv in stages:
            try:
                rc, out = _run_cmd(argv, COMPILE_TIMEOUT, td)
            except OSError as e:
                return False, f"Galat playground pada tahap {label}: {e}"
            if rc is None:
                return False, (f"Waktu habis: tahap {label} melebihi "
                               f"{COMPILE_TIMEOUT:g} detik.")
            if rc != 0:
                detail = _clean(out, td) or f"(kode keluar {rc})"
                return False, detail
        try:
            rc, out = _run_cmd([str(exe)], RUN_TIMEOUT, td, rlimits=True)
        except OSError as e:
            return False, f"Galat playground saat menjalankan program: {e}"
        out = _clean(out, td)
        if rc is None:
            note = (f"Waktu habis: program berjalan lebih dari "
                    f"{RUN_TIMEOUT:g} detik dan dihentikan.")
            return False, (out + "\n" + note).strip()
        if rc != 0:
            note = f"(program keluar dengan kode {rc})"
            return False, (out + "\n" + note).strip()
        return True, out or "(tidak ada keluaran)"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def _send(self, status, body, content_type):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, status, payload):
        self._send(status, json.dumps(payload).encode(),
                   "application/json; charset=utf-8")

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            self._send(200, HTML, "text/html; charset=utf-8")
        elif self.path == "/healthz":
            self._send_json(200, {"ok": True})
        else:
            self._send_json(404, {"ok": False,
                                  "output": "Tidak ditemukan."})

    def do_POST(self):
        if self.path != "/run":
            self._send_json(404, {"ok": False,
                                  "output": "Tidak ditemukan."})
            return
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            n = -1
        # JSON membungkus kode; beri ruang untuk escape, tapi tetap batasi.
        if n < 0 or n > MAX_CODE_BYTES * 4 + 4096:
            self._send_json(413, {
                "ok": False,
                "output": (f"Kode terlalu besar: batas "
                           f"{MAX_CODE_BYTES} byte per request.")})
            return
        try:
            data = json.loads(self.rfile.read(n) or b"{}")
            code = data["code"]
            if not isinstance(code, str):
                raise ValueError
        except (ValueError, KeyError, TypeError):
            self._send_json(400, {
                "ok": False,
                "output": 'Request tidak valid: kirim JSON {"code": "..."}.'})
            return
        if len(code.encode("utf-8")) > MAX_CODE_BYTES:
            self._send_json(413, {
                "ok": False,
                "output": (f"Kode terlalu besar: batas "
                           f"{MAX_CODE_BYTES} byte per request.")})
            return
        ok, output = run_dzeck(code)
        self._send_json(200, {"ok": ok, "output": output})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 \
        else int(os.environ.get("PORT", "8090"))
    host = os.environ.get("HOST", "0.0.0.0")
    print(f"Playground DZECK di http://{host}:{port} "
          f"(rantai: {DZECKC_DZECK} -> {ASM_DZECK} -> {LINK_DZECK})",
          flush=True)
    ThreadingHTTPServer((host, port), Handler).serve_forever()
