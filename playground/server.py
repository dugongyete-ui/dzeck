#!/usr/bin/env python3
"""Playground DZECK + platform deploy, satu port publik.

Playground: editor browser + Run tanpa install. Kompilasi memakai
rantai DZECK murni (tanpa Rust, tanpa cc):

    kode .dzeck -> dzeckc-dzeck -> .s -> asm-dzeck -> .o
                -> link-dzeck -> executable -> dijalankan

Bila autentikasi deploy diatur (DZECK_DEPLOY_TOKEN /
DZECK_DEPLOY_TOKENS / DZECK_DEPLOY_REGISTRY), proses platform
deploy (binary hasil tools/deploy.dzeck) dijalankan sebagai anak
di port INTERNAL (DZECK_DEPLOY_INTERNAL_PORT, bawaan 18096) dan
diproksi lewat port publik yang sama, supaya satu aplikasi
hosting (mis. playground yang sudah ada di HostKB) cukup:

    GET  /                  editor playground
    POST /run               jalankan kode playground
    GET  /healthz           health check (+ status deploy)
    GET  /deploy/status     -> platform deploy GET /status
    *    /api/deploy/*      -> API platform deploy (upload dll.)
    *    /a/<app-id>/...    -> aplikasi terdeploy (proksi platform)

Jadi klien memakai URL playground sebagai server deploy:
    DZECK_DEPLOY_SERVER=https://<host-playground> dzeck deploy
dan aplikasi dibuka di https://<host-playground>/a/<app-id>/.
Tanpa autentikasi deploy, playground jalan sendiri seperti dulu
dan /deploy/status membalas 503 dengan penjelasan.

Jalankan:
    python3 playground/server.py [port]

Lokasi rantai (urutan prioritas):
    DZECKC_DZECK / ASM_DZECK / LINK_DZECK   path tiap binary
    DZECK_HOME                              akar repo (binary di
                                            $DZECK_HOME/bootstrap/), atau
                                            direktori bootstrap/ itu sendiri
    (default)                               ../bootstrap/ relatif berkas ini

Env lain:
    PORT                port publik (default 8090; argumen CLI menang)
    HOST                alamat dengar (default 0.0.0.0)
    MAX_CODE_BYTES      batas ukuran kode per request (default 20000)
    COMPILE_TIMEOUT     batas detik tiap tahap kompilasi (default 15)
    RUN_TIMEOUT         batas detik menjalankan program (default 5)
    DZECK_DEPLOY_BIN    binary platform deploy (default:
                        /usr/local/bin/dzeck-deploy bila ada, selain
                        itu $DZECK_HOME/dzeck-deploy)
    DZECK_DEPLOY_INTERNAL_PORT  port internal platform (18096;
                        jangan sama dengan PORT publik, jangan
                        diekspos ke publik oleh platform hosting)
    DZECK_DEPLOY_DATA   folder data platform (default /data bila
                        bisa ditulis, selain itu tmp/dzeck-deploy-data)
    DZECK_DEPLOY_TOKEN / DZECK_DEPLOY_TOKENS /
    DZECK_DEPLOY_REGISTRY       autentikasi platform (salah satu;
                        sebagai Secret hosting, jangan di repo)
    DZECK_DEPLOY_SKEMA=https    bila di belakang proxy TLS hosting
    DZECK_PLAYGROUND_UID / DZECK_DEPLOY_UID
                        uid pemisahan proses saat server jalan
                        sebagai root (bawaan 10001 / 10002)

Catatan keamanan jujur: playground MENJALANKAN kode kiriman
pengguna by design, dan platform deploy menjalankan aplikasi
terdeploy; keduanya bukan sandbox. Di image Docker server ini
jalan sebagai root HANYA sebagai supervisor: kompilasi/program
playground diturunkan ke DZECK_PLAYGROUND_UID dan platform
deploy + aplikasinya ke DZECK_DEPLOY_UID, jadi kode playground
tidak bisa membaca token/data deploy. Bila server jalan bukan
root, pemisahan uid tidak berlaku (semua satu pengguna) — jangan
gabungkan token deploy dengan playground publik dalam mode itu.
Untuk publik tetap jalankan di container/VM terisolasi tanpa
kredensial lain (lihat playground/README.md).
"""
import http.client
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

HERE = Path(__file__).resolve().parent
HTML = (HERE / "index.html").read_bytes()

MAX_CODE_BYTES = int(os.environ.get("MAX_CODE_BYTES", "20000"))
COMPILE_TIMEOUT = float(os.environ.get("COMPILE_TIMEOUT", "15"))
RUN_TIMEOUT = float(os.environ.get("RUN_TIMEOUT", "5"))
MAX_OUTPUT_CHARS = 65536
PROXY_MAX_BODY = int(os.environ.get("DZECK_PROXY_MAX_BODY",
                                    str(64 * 1024 * 1024)))
PLAYGROUND_UID = int(os.environ.get("DZECK_PLAYGROUND_UID", "10001"))
DEPLOY_UID = int(os.environ.get("DZECK_DEPLOY_UID", "10002"))
IS_ROOT = hasattr(os, "geteuid") and os.geteuid() == 0

# Env rahasia deploy: diteruskan ke proses anak, lalu dibersihkan
# dari env proses playground ini.
DEPLOY_SECRET_ENV = ("DZECK_DEPLOY_TOKEN", "DZECK_DEPLOY_TOKENS",
                     "DZECK_DEPLOY_KUNCI")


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


def _drop_privileges(uid):
    """Turunkan proses anak ke uid (hanya berguna bila root)."""
    if not IS_ROOT or uid <= 0:
        return
    os.setgroups([])
    os.setgid(uid)
    os.setuid(uid)


def _run_cmd(argv, timeout, cwd, rlimits=False):
    """Jalankan argv (tanpa shell). Kembalikan (kode_keluar, keluaran).

    kode_keluar None berarti timeout; proses (dan grupnya) dibunuh.
    Selalu diturunkan ke uid playground bila server root, supaya
    kode pengguna/compiler tidak jalan sebagai root dan tidak bisa
    membaca token/data deploy (uid berbeda).
    """
    def preexec():
        if rlimits:
            import resource
            resource.setrlimit(resource.RLIMIT_CPU,
                               (int(timeout) + 1, int(timeout) + 2))
            resource.setrlimit(resource.RLIMIT_AS,
                               (512 * 1024 * 1024, 512 * 1024 * 1024))
            resource.setrlimit(resource.RLIMIT_FSIZE,
                               (10 * 1024 * 1024, 10 * 1024 * 1024))
            resource.setrlimit(resource.RLIMIT_NOFILE, (64, 64))
        _drop_privileges(PLAYGROUND_UID)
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
        if IS_ROOT:
            # Anak jalan sebagai uid playground; folder kerja harus
            # miliknya (TemporaryDirectory bawaan 0700 milik root).
            os.chown(td, PLAYGROUND_UID, PLAYGROUND_UID)
        src = Path(td) / "main.dzeck"
        asm = Path(td) / "program.s"
        obj = Path(td) / "program.o"
        exe = Path(td) / "program"
        src.write_text(code, encoding="utf-8")
        if IS_ROOT:
            os.chown(src, PLAYGROUND_UID, PLAYGROUND_UID)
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


def _deploy_binary():
    """Path binary platform deploy dari env/lokasi baku."""
    explicit = os.environ.get("DZECK_DEPLOY_BIN")
    if explicit:
        return explicit
    for candidate in ("/usr/local/bin/dzeck-deploy",
                      str(HERE.parent / "dzeck-deploy")):
        if os.access(candidate, os.X_OK):
            return candidate
    return "/usr/local/bin/dzeck-deploy"


def _deploy_data_dir():
    explicit = os.environ.get("DZECK_DEPLOY_DATA")
    if explicit:
        return explicit
    if os.path.isdir("/data") and os.access("/data", os.W_OK):
        return "/data"
    return str(Path(tempfile.gettempdir()) / "dzeck-deploy-data")


class DeploySupervisor:
    """Jalankan + awasi platform deploy di port internal.

    Aktif hanya bila autentikasi deploy diatur. Playground tetap
    hidup walau deploy nonaktif/gagal; statusnya dilaporkan di
    /healthz dan /deploy/status (503 + alasan).
    """

    def __init__(self, public_port):
        self.public_port = public_port
        self.internal_port = int(os.environ.get(
            "DZECK_DEPLOY_INTERNAL_PORT", "18096"))
        self.binary = _deploy_binary()
        self.data = _deploy_data_dir()
        self.proc = None
        self.lock = threading.Lock()
        self.stop_event = threading.Event()
        self.state = "nonaktif"  # nonaktif|aktif|tidak_tersedia
        self.reason = ("autentikasi deploy belum diatur "
                       "(DZECK_DEPLOY_TOKEN / DZECK_DEPLOY_TOKENS / "
                       "DZECK_DEPLOY_REGISTRY)")
        self._child_env = None

    def _auth_configured(self):
        return any(os.environ.get(k) for k in
                   ("DZECK_DEPLOY_TOKEN", "DZECK_DEPLOY_TOKENS",
                    "DZECK_DEPLOY_REGISTRY"))

    def start(self):
        if not self._auth_configured():
            print(f"Deploy gabungan nonaktif: {self.reason}. "
                  "Playground jalan sendiri.", flush=True)
            return
        if self.internal_port == self.public_port:
            self.state = "tidak_tersedia"
            self.reason = ("DZECK_DEPLOY_INTERNAL_PORT sama dengan "
                           "port publik; atur port internal lain")
            print(f"Deploy gabungan tidak tersedia: {self.reason}.",
                  flush=True)
            return
        if not os.access(self.binary, os.X_OK):
            self.state = "tidak_tersedia"
            self.reason = (f"binary platform deploy tidak ditemukan/"
                           f"tidak bisa dieksekusi: {self.binary} "
                           "(atur DZECK_DEPLOY_BIN)")
            print(f"Deploy gabungan tidak tersedia: {self.reason}.",
                  flush=True)
            return
        # Env anak disimpan di sini; rahasia dibersihkan dari env
        # proses playground sesudahnya.
        env = dict(os.environ)
        env["PORT"] = str(self.internal_port)
        env["DZECK_DEPLOY_DATA"] = self.data
        env["HOME"] = self.data
        self._child_env = env
        for key in DEPLOY_SECRET_ENV:
            os.environ.pop(key, None)
        if not IS_ROOT:
            print("Peringatan: server bukan root, pemisahan uid "
                  "playground/deploy tidak berlaku; kode playground "
                  "satu pengguna dengan token/data deploy.",
                  flush=True)
        self._spawn()
        threading.Thread(target=self._monitor, daemon=True,
                         name="dzeck-deploy-monitor").start()

    def _spawn(self):
        with self.lock:
            if self.proc is not None and self.proc.poll() is None:
                return True
            try:
                Path(self.data).mkdir(parents=True, exist_ok=True)
                if IS_ROOT:
                    os.chown(self.data, DEPLOY_UID, DEPLOY_UID)
                    os.chmod(self.data, 0o700)
                self.proc = subprocess.Popen(
                    [self.binary, "server",
                     "--port", str(self.internal_port),
                     "--data", self.data],
                    env=self._child_env, shell=False,
                    start_new_session=True,
                    preexec_fn=lambda: _drop_privileges(DEPLOY_UID),
                )
            except OSError as e:
                self.state = "tidak_tersedia"
                self.reason = f"gagal menjalankan platform deploy: {e}"
                print(f"Deploy gabungan: {self.reason}.", flush=True)
                return False
        if self._wait_ready(timeout=15):
            self.state = "aktif"
            self.reason = ""
            print(f"Deploy gabungan aktif: port internal "
                  f"{self.internal_port}, data {self.data}, "
                  f"status publik /deploy/status, aplikasi "
                  f"/a/<app-id>/.", flush=True)
            return True
        self.state = "tidak_tersedia"
        self.reason = ("platform deploy tidak menjawab /status di "
                       f"port internal {self.internal_port}")
        print(f"Deploy gabungan: {self.reason}.", flush=True)
        return False

    def _wait_ready(self, timeout):
        deadline = time.time() + timeout
        while time.time() < deadline:
            if self.proc is None or self.proc.poll() is not None:
                return False
            try:
                conn = http.client.HTTPConnection(
                    "127.0.0.1", self.internal_port, timeout=2)
                conn.request("GET", "/status")
                resp = conn.getresponse()
                resp.read()
                conn.close()
                if resp.status == 200:
                    return True
            except OSError:
                pass
            time.sleep(0.2)
        return False

    def _monitor(self):
        while not self.stop_event.wait(2):
            if self.proc is not None and self.proc.poll() is not None:
                print("Deploy gabungan: platform deploy berhenti "
                      f"(kode {self.proc.returncode}), "
                      "dijalankan lagi.", flush=True)
                self._spawn()

    def ensure_running(self):
        """True bila platform siap diproksi (coba hidupkan sekali)."""
        if self.state == "aktif" and self.proc is not None \
                and self.proc.poll() is None:
            return True
        if self._child_env is None:
            return False
        return self._spawn()

    def stop(self):
        self.stop_event.set()
        proc = self.proc
        if proc is None or proc.poll() is not None:
            return
        try:
            os.killpg(proc.pid, signal.SIGTERM)
        except (ProcessLookupError, PermissionError):
            proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                proc.kill()


SUPERVISOR = None  # diisi main() sebelum server dengar

HOP_BY_HOP = {"connection", "keep-alive", "proxy-connection",
              "te", "trailer", "transfer-encoding", "upgrade",
              "host", "content-length"}


def _proxy_target(path):
    """Petakan path publik -> path platform deploy, atau None."""
    if path == "/deploy/status":
        return "/status"
    if path.startswith("/api/deploy/") or path == "/api/deploy":
        return path
    if path.startswith("/a/"):
        return path
    return None


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def _send(self, status, body, content_type, extra=None):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        for key, value in (extra or []):
            self.send_header(key, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _send_json(self, status, payload):
        self._send(status, json.dumps(payload).encode(),
                   "application/json; charset=utf-8")

    # --- proksi ke platform deploy internal ---------------------
    def _read_request_body(self):
        """Body permintaan (Content-Length atau chunked), dibatasi."""
        if (self.headers.get("Transfer-Encoding") or "").lower() \
                == "chunked":
            chunks = []
            total = 0
            while True:
                line = self.rfile.readline(65536).strip()
                try:
                    size = int(line.split(b";")[0], 16)
                except ValueError:
                    raise ValueError("chunk tidak valid")
                if size == 0:
                    # trailer sampai baris kosong
                    while self.rfile.readline(65536) not in (b"\r\n",
                                                              b"\n", b""):
                        pass
                    break
                total += size
                if total > PROXY_MAX_BODY:
                    raise OverflowError
                chunks.append(self.rfile.read(size))
                self.rfile.readline(65536)  # CRLF sesudah chunk
            return b"".join(chunks)
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            raise ValueError("Content-Length tidak valid")
        if n < 0:
            raise ValueError("Content-Length tidak valid")
        if n > PROXY_MAX_BODY:
            raise OverflowError
        return self.rfile.read(n) if n else b""

    def _proxy(self, target_path, query):
        sup = SUPERVISOR
        if sup is None or not sup.ensure_running():
            reason = sup.reason if sup else "deploy belum dimulai"
            self._send_json(503, {
                "ok": False,
                "output": f"Platform deploy tidak tersedia: {reason}."})
            return
        if (self.headers.get("Upgrade") or "").lower() == "websocket":
            self._send_json(501, {
                "ok": False,
                "output": "WebSocket lewat proksi playground belum "
                          "didukung; pakai SSE/HTTP biasa."})
            return
        try:
            body = self._read_request_body()
        except OverflowError:
            self.close_connection = True
            self._send_json(413, {
                "ok": False,
                "output": f"Body terlalu besar: batas "
                          f"{PROXY_MAX_BODY} byte."})
            return
        except (ValueError, OSError):
            self.close_connection = True
            self._send_json(400, {"ok": False,
                                  "output": "Permintaan tidak valid."})
            return
        headers = {}
        for key, value in self.headers.items():
            if key.lower() not in HOP_BY_HOP:
                headers[key] = value
        headers["X-Forwarded-For"] = self.client_address[0]
        headers["X-Forwarded-Host"] = self.headers.get("Host", "")
        headers["X-Forwarded-Proto"] = \
            self.headers.get("X-Forwarded-Proto", "http")
        if body or self.command in ("POST", "PUT", "PATCH"):
            headers["Content-Length"] = str(len(body))
        path = target_path + (("?" + query) if query else "")
        conn = http.client.HTTPConnection(
            "127.0.0.1", sup.internal_port, timeout=30)
        try:
            conn.request(self.command, path, body=body or None,
                         headers=headers)
            resp = conn.getresponse()
        except OSError as e:
            self._send_json(502, {
                "ok": False,
                "output": f"Platform deploy tidak merespons: {e}"})
            return
        # Streaming (SSE/chunked aplikasi) diteruskan potong demi
        # potong, tidak ditahan sampai selesai.
        try:
            self.send_response(resp.status, resp.reason)
            for key, value in resp.getheaders():
                if key.lower() not in HOP_BY_HOP:
                    self.send_header(key, value)
            no_body = self.command == "HEAD" or \
                resp.status in (204, 304) or 100 <= resp.status < 200
            if no_body:
                self.send_header("Content-Length", "0")
                self.end_headers()
                resp.read()
                return
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            if conn.sock is not None:
                conn.sock.settimeout(None)  # aliran boleh lama (SSE)
            while True:
                chunk = resp.read1(65536)
                if not chunk:
                    break
                self.wfile.write(b"%X\r\n" % len(chunk) + chunk
                                 + b"\r\n")
                self.wfile.flush()
            self.wfile.write(b"0\r\n\r\n")
            self.wfile.flush()
        except (OSError, http.client.HTTPException):
            self.close_connection = True
        finally:
            conn.close()

    # --- routing -------------------------------------------------
    def _dispatch(self):
        parts = urlsplit(self.path)
        path, query = parts.path, parts.query
        # /a/<app> tanpa garis akhir -> /a/<app>/ supaya tautan
        # relatif aplikasi benar.
        m = re.fullmatch(r"/a/([^/]+)", path)
        if m and self.command in ("GET", "HEAD"):
            location = path + "/" + (("?" + query) if query else "")
            self._send(308, b"", "text/plain; charset=utf-8",
                       extra=[("Location", location)])
            return
        target = _proxy_target(path)
        if target is not None:
            self._proxy(target, query)
            return
        if self.command == "GET" and path in ("/", "/index.html"):
            self._send(200, HTML, "text/html; charset=utf-8")
        elif self.command == "GET" and path == "/healthz":
            deploy = SUPERVISOR.state if SUPERVISOR else "nonaktif"
            self._send_json(200, {"ok": True, "deploy": deploy})
        elif self.command == "GET" and path == "/deploy":
            deploy = SUPERVISOR.state if SUPERVISOR else "nonaktif"
            self._send_json(200, {
                "ok": deploy == "aktif",
                "layanan": "playground+deploy-dzeck",
                "deploy": deploy,
                "status": "/deploy/status",
                "aplikasi": "/a/<app-id>/",
                "api": "/api/deploy/*"})
        elif self.command == "POST" and path == "/run":
            self._run_playground()
        else:
            self._send_json(404, {"ok": False,
                                  "output": "Tidak ditemukan."})

    def _run_playground(self):
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            n = -1
        # JSON membungkus kode; beri ruang untuk escape, tapi tetap batasi.
        if n < 0 or n > MAX_CODE_BYTES * 4 + 4096:
            self.close_connection = True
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

    do_GET = _dispatch
    do_POST = _dispatch
    do_PUT = _dispatch
    do_PATCH = _dispatch
    do_DELETE = _dispatch
    do_HEAD = _dispatch
    do_OPTIONS = _dispatch


def main():
    global SUPERVISOR
    port = int(sys.argv[1]) if len(sys.argv) > 1 \
        else int(os.environ.get("PORT", "8090"))
    host = os.environ.get("HOST", "0.0.0.0")
    SUPERVISOR = DeploySupervisor(public_port=port)
    SUPERVISOR.start()
    server = ThreadingHTTPServer((host, port), Handler)
    server.daemon_threads = True

    def _shutdown(signum, frame):
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _shutdown)
    signal.signal(signal.SIGINT, _shutdown)
    print(f"Playground DZECK di http://{host}:{port} "
          f"(rantai: {DZECKC_DZECK} -> {ASM_DZECK} -> {LINK_DZECK}; "
          f"deploy: {SUPERVISOR.state})", flush=True)
    try:
        server.serve_forever()
    finally:
        SUPERVISOR.stop()
        server.server_close()


if __name__ == "__main__":
    main()
