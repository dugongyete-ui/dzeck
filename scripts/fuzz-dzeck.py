#!/usr/bin/env python3
"""Fuzzing terbatas deterministik DZECK (fase 23 + 89).

Target:
  korpus    korpus regresi tests/fuzz/korpus (manifest.json):
            compiler ok/tolak, JSON sah/tidak, HTTP parser jalan.
  compiler  mutasi sumber .dzeck + generator sarang dalam ->
            dzeckc; temuan = sinyal (segfault dsb.) / timeout.
  json      mutasi JSON -> program harness stdlib::json;
            temuan = sinyal/timeout/beda vonis vs oracle Python
            (dengan pengecualian terdokumentasi: \\u0000 dan
            kedalaman > 128 memang ditolak DZECK).
  http      mutasi request mentah -> harness stdlib::http::parse;
            temuan = sinyal/timeout.
  registry  request mentah + POST /publish JSON termutasi ke
            server registry hidup; temuan = server mati/hang.
  sanitizer program korpus "ok" + program aritmetika hasil
            generator dikompilasi --sanitize lalu dijalankan;
            temuan = sinyal/timeout/laporan sanitizer.

Deterministik: semua acak dari random.Random(--seed), jumlah
iterasi terbatas (--iterasi per target), timeout per kasus
(--timeout detik). Temuan disimpan ke --simpan-temuan (bawaan
/tmp/dzeck-fuzz-temuan) sebagai berkas reproduksi; temuan
nyata wajib disalin ke tests/fuzz/korpus + manifest sebagai
regresi. Keluar 1 bila ada temuan.

Batas jujur: ini fuzz mutasi terbatas untuk regresi/CI, bukan
fuzzing berkelanjutan terjadwal (belum ada jadwal CI khusus)
dan bukan coverage-guided (tanpa instrumentasi cakupan).
Mode sanitizer memakai --sanitize subset compiler DZECK
(cek batas/null/double-free/leak), bukan ASan/UBSan native.

Pakai:
  python3 scripts/fuzz-dzeck.py --dzeckc bootstrap/dzeckc-dzeck \
      --asm bootstrap/asm-dzeck --link bootstrap/link-dzeck
  python3 scripts/fuzz-dzeck.py --target korpus,json \
      --dzeckc /path/gen1/dzeckc-dzeck ...
  python3 scripts/fuzz-dzeck.py --target registry \
      --registry-bin /path/registry --port 18231 ...
"""

import argparse
import json
import os
import random
import socket
import subprocess
import sys
import tempfile
import time

AKAR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KORPUS_BAWAAN = os.path.join(AKAR, "tests", "fuzz", "korpus")

HARNESS_JSON = """use stdlib::json;
fn main() {
    let a: Vec<String> = args();
    let isi: String = read_file(a[1].clone()).unwrap_or("");
    if json::valid(&isi) {
        let data: json::Json = json::parse(&isi);
        println("sah=1 panjang=" + to_string(
            json::stringify(data).len()));
    } else {
        println("sah=0");
    }
}
"""

HARNESS_HTTP = """use stdlib::http;
fn main() {
    let a: Vec<String> = args();
    let isi: String = read_file(a[1].clone()).unwrap_or("");
    let req: http::Permintaan = http::parse(&isi);
    println("method=" + req.method + " path=" + req.path
        + " header=" + to_string(req.nama_header.len())
        + " body=" + to_string(req.body.len()));
}
"""

SEED_COMPILER = [
    'fn main() { println("halo"); }\n',
    "fn fib(n: i64) -> i64 { if n < 2 { return n; } "
    "return fib(n - 1) + fib(n - 2); }\n"
    "fn main() { println(fib(10)); }\n",
    "struct Titik { x: i64, y: i64 }\n"
    "fn main() { let t: Titik = Titik { x: 1, y: 2 }; "
    "let v: Vec<i64> = [t.x, t.y, 3]; println(v[0] + v[2]); }\n",
    "fn main() { let mut s: String = \"a\"; "
    "for i in 0..5 { s.push_str(\"b\"); } "
    "match s.len() { 6 => println(s), lain => println(lain) } }\n",
]

SEED_JSON = [
    '{"nama":"ani","nilai":[90,80.5,1e3],"aktif":true,"x":null}',
    '[{"a":[1,2,{"b":"teks \\"kutip\\" \\u00e9"}]},-0.5e-2,false]',
    '{"paket":"alice/hitung","versi":"1.0.0","berkas":'
    '[{"path":"src/lib.dzeck","isi":"pub fn f() { }"}]}',
]

SEED_HTTP = [
    "GET /paket/alice/hitung/1.0.0 HTTP/1.1\r\nHost: x\r\n"
    "Accept: application/json\r\n\r\n",
    "POST /publish HTTP/1.1\r\nHost: x\r\n"
    "Content-Type: application/json\r\n"
    "Authorization: Bearer abc\r\nContent-Length: 2\r\n\r\n{}",
    "GET /cari?q=hitung+cepat&x=%41%42 HTTP/1.0\r\n"
    "Cookie: sesi=abc; lain=def\r\n\r\n",
]


class Fuzzer:
    def __init__(self, args):
        self.args = args
        self.rng = random.Random(args.seed)
        self.temuan = []
        self.jalan = 0
        self.tmp = tempfile.mkdtemp(prefix="dzeck-fuzz-")
        os.makedirs(args.simpan_temuan, exist_ok=True)

    def catat_temuan(self, target, nama, isi, alasan):
        path = os.path.join(
            self.args.simpan_temuan,
            "%s-%s" % (target, nama))
        mode = "wb" if isinstance(isi, bytes) else "w"
        with open(path, mode) as f:
            f.write(isi)
        self.temuan.append((target, nama, alasan, path))
        print("TEMUAN %s %s: %s (reproduksi: %s)"
              % (target, nama, alasan, path))

    def jalankan(self, argv, timeout=None, env=None, cwd=None):
        """(returncode, stdout+stderr); rc None = timeout."""
        try:
            r = subprocess.run(
                argv, capture_output=True, text=True,
                timeout=timeout or self.args.timeout,
                env=env, cwd=cwd)
            return r.returncode, r.stdout + r.stderr
        except subprocess.TimeoutExpired:
            return None, ""

    def bangun(self, sumber, nama, sanitize=False):
        """Kompilasi program DZECK lewat rantai dzeckc/asm/link."""
        src = os.path.join(self.tmp, nama + ".dzeck")
        asm = os.path.join(self.tmp, nama + ".s")
        obj = os.path.join(self.tmp, nama + ".o")
        exe = os.path.join(self.tmp, nama)
        with open(src, "w") as f:
            f.write(sumber)
        env = dict(os.environ)
        env["DZECK_STDLIB"] = os.path.join(AKAR, "stdlib")
        argv = [self.args.dzeckc, src, asm]
        if sanitize:
            argv.append("--sanitize")
        rc, keluar = self.jalankan(argv, timeout=60, env=env)
        if rc != 0:
            return None, keluar
        rc, keluar = self.jalankan(
            [self.args.asm, asm, obj], timeout=60, env=env)
        if rc != 0:
            return None, keluar
        rc, keluar = self.jalankan(
            [self.args.link, obj, exe], timeout=60, env=env)
        if rc != 0:
            return None, keluar
        return exe, ""

    # --- mutasi ---------------------------------------------------
    def mutasi(self, teks, alfabet):
        rng = self.rng
        data = list(teks)
        for _ in range(rng.randint(1, 8)):
            if not data:
                break
            aksi = rng.randint(0, 4)
            pos = rng.randrange(len(data))
            if aksi == 0:
                data[pos] = rng.choice(alfabet)
            elif aksi == 1:
                data.insert(pos, rng.choice(alfabet))
            elif aksi == 2:
                del data[pos]
            elif aksi == 3:
                potong = data[pos:pos + rng.randint(1, 24)]
                data[pos:pos] = potong
            else:
                data = data[:pos]
        return "".join(data)

    # --- korpus ---------------------------------------------------
    def target_korpus(self, harness_json, harness_http):
        manifest_path = os.path.join(
            self.args.korpus, "manifest.json")
        with open(manifest_path) as f:
            manifest = json.load(f)
        for rel in sorted(manifest):
            harap = manifest[rel]
            path = os.path.join(self.args.korpus, rel)
            self.jalan += 1
            if rel.startswith("compiler/"):
                rc, keluar = self.jalankan(
                    [self.args.dzeckc, path,
                     os.path.join(self.tmp, "korpus.s")])
                if rc is None or rc < 0:
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path).read(),
                        "compiler sinyal/timeout rc=%s" % rc)
                elif harap == "ok" and rc != 0:
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path).read(),
                        "harap ok, compiler menolak: "
                        + keluar.strip()[:200])
                elif harap == "tolak" and rc == 0:
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path).read(),
                        "harap tolak, compiler menerima")
            elif rel.startswith("json/"):
                rc, keluar = self.jalankan([harness_json, path])
                sah = "sah=1" in keluar
                if rc is None or rc < 0 or rc != 0:
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path).read(),
                        "harness json rc=%s" % rc)
                elif sah != (harap == "sah"):
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path).read(),
                        "vonis json sah=%s harap=%s"
                        % (sah, harap))
            elif rel.startswith("http/"):
                rc, keluar = self.jalankan([harness_http, path])
                if rc is None or rc < 0 or rc != 0:
                    self.catat_temuan(
                        "korpus", rel.replace("/", "-"),
                        open(path, "rb").read(),
                        "harness http rc=%s" % rc)
        print("korpus: %d berkas diperiksa" % len(manifest))

    # --- compiler ---------------------------------------------------
    def kasus_compiler(self, i):
        rng = self.rng
        jenis = i % 5
        if jenis == 0:
            n = rng.choice([300, 1000, 5000, 50000])
            return ("fn main() { println(" + "(" * n + "1"
                    + ")" * n + "); }\n")
        if jenis == 1:
            n = rng.choice([250, 1000, 5000])
            return ("fn main() { println(" + "1+" * n + "1); }\n")
        if jenis == 2:
            n = rng.choice([300, 2000])
            return ("fn main() {" + "{ " * n + "println(1);"
                    + "} " * n + "}\n")
        if jenis == 3:
            n = rng.choice([300, 2000])
            return ("fn main() { println(" + "-" * n + "1); }\n")
        return self.mutasi(
            rng.choice(SEED_COMPILER),
            '{}()[];,:.=+-*/%<>!&|"\' abcdefnrstu0123456789\n')

    def target_compiler(self):
        src = os.path.join(self.tmp, "fuzz.dzeck")
        out = os.path.join(self.tmp, "fuzz.s")
        for i in range(self.args.iterasi):
            kasus = self.kasus_compiler(i)
            with open(src, "w") as f:
                f.write(kasus)
            self.jalan += 1
            rc, _ = self.jalankan([self.args.dzeckc, src, out])
            if rc is None or rc < 0:
                self.catat_temuan(
                    "compiler", "kasus-%d.dzeck" % i, kasus,
                    "sinyal/timeout rc=%s" % rc)
        print("compiler: %d kasus" % self.args.iterasi)

    # --- json ---------------------------------------------------
    def oracle_json(self, teks):
        """Vonis yang diharapkan dari DZECK untuk teks ini."""
        try:
            json.loads(teks)
            sah = True
        except Exception:
            sah = False
        if sah:
            if "\\u0000" in teks.lower():
                return False
            # kedalaman sarang di luar string
            dalam = maks = 0
            di_string = False
            lolos = False
            for c in teks:
                if di_string:
                    if lolos:
                        lolos = False
                    elif c == "\\":
                        lolos = True
                    elif c == '"':
                        di_string = False
                elif c == '"':
                    di_string = True
                elif c in "[{":
                    dalam += 1
                    maks = max(maks, dalam)
                elif c in "]}":
                    dalam -= 1
            if maks > 128:
                return False
            # surrogate tunggal: Python menerima, DZECK menolak
            rendah = teks.lower()
            for kode in range(0xD800, 0xE000):
                if "\\u%04x" % kode in rendah:
                    return False
        return sah

    def target_json(self, harness_json):
        path = os.path.join(self.tmp, "fuzz.json")
        for i in range(self.args.iterasi):
            if i % 7 == 6:
                n = self.rng.choice([100, 129, 1000])
                kasus = "[" * n + "1" + "]" * n
            else:
                kasus = self.mutasi(
                    self.rng.choice(SEED_JSON),
                    '{}[]",:0123456789.eE+-truefalsn\\ud800 ')
            with open(path, "w") as f:
                f.write(kasus)
            self.jalan += 1
            rc, keluar = self.jalankan([harness_json, path])
            if rc is None or rc < 0 or rc != 0:
                self.catat_temuan(
                    "json", "kasus-%d.json" % i, kasus,
                    "sinyal/timeout rc=%s" % rc)
            elif ("sah=1" in keluar) != self.oracle_json(kasus):
                self.catat_temuan(
                    "json", "kasus-%d.json" % i, kasus,
                    "beda vonis: dzeck=%s oracle=%s"
                    % ("sah=1" in keluar,
                       self.oracle_json(kasus)))
        print("json: %d kasus" % self.args.iterasi)

    # --- http ---------------------------------------------------
    def target_http(self, harness_http):
        path = os.path.join(self.tmp, "fuzz.http")
        for i in range(self.args.iterasi):
            kasus = self.mutasi(
                self.rng.choice(SEED_HTTP),
                "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
                "0123456789 /.:?&=%%-_\r\n")
            with open(path, "w") as f:
                f.write(kasus)
            self.jalan += 1
            rc, _ = self.jalankan([harness_http, path])
            if rc is None or rc < 0 or rc != 0:
                self.catat_temuan(
                    "http", "kasus-%d.http" % i, kasus,
                    "sinyal/timeout rc=%s" % rc)
        print("http: %d kasus" % self.args.iterasi)

    # --- registry hidup ---------------------------------------------------
    def kirim_mentah(self, data):
        try:
            s = socket.create_connection(
                ("127.0.0.1", self.args.port), timeout=3)
            s.sendall(data)
            s.settimeout(3)
            terima = b""
            try:
                while len(terima) < 65536:
                    potong = s.recv(65536)
                    if not potong:
                        break
                    terima += potong
                    if b"\r\n\r\n" in terima:
                        break
            except socket.timeout:
                pass
            s.close()
            return terima
        except OSError:
            return b""

    def target_registry(self):
        if not self.args.registry_bin:
            print("registry: dilewati (--registry-bin tidak ada)")
            return
        db = os.path.join(self.tmp, "fuzz-registry.db")
        env = dict(os.environ)
        env["DZECK_REGISTRY_DB"] = db
        env.pop("DZECK_REGISTRY_ADMIN_TOKEN", None)
        proc = subprocess.Popen(
            [self.args.registry_bin, str(self.args.port)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            env=env, cwd=self.tmp)
        try:
            batas = time.time() + 15
            hidup = False
            while time.time() < batas:
                if self.kirim_mentah(
                        b"GET / HTTP/1.1\r\nHost: x\r\n\r\n"):
                    hidup = True
                    break
                time.sleep(0.2)
            if not hidup:
                self.catat_temuan(
                    "registry", "start", "",
                    "registry tidak menjawab saat start")
                return
            payload = {
                "pemilik": "alice", "nama": "hitung",
                "versi": "1.0.0", "deskripsi": "uji",
                "dependensi": [],
                "berkas": [
                    {"path": "dzeck.toml", "isi": "[paket]\n"},
                    {"path": "src/lib.dzeck",
                     "isi": "pub fn f() -> i64 { return 1; }\n"},
                ],
            }
            for i in range(self.args.iterasi):
                self.jalan += 1
                if i % 2 == 0:
                    kasus = self.mutasi(
                        self.rng.choice(SEED_HTTP),
                        "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
                        "abcdefghijklmnopqrstuvwxyz0123456789"
                        " /.:?&=%%-_\r\n{}[]\",")
                    data = kasus.encode()
                else:
                    badan = self.mutasi(
                        json.dumps(payload),
                        '{}[]",:0123456789.eE+-truefalsn\\ud800 ')
                    data = (
                        "POST /publish HTTP/1.1\r\nHost: x\r\n"
                        "Content-Type: application/json\r\n"
                        "Content-Length: %d\r\n\r\n%s"
                        % (len(badan.encode()), badan)).encode()
                self.kirim_mentah(data)
                if proc.poll() is not None:
                    self.catat_temuan(
                        "registry", "kasus-%d.http" % i, data,
                        "server mati rc=%s" % proc.returncode)
                    return
            jawab = self.kirim_mentah(
                b"GET / HTTP/1.1\r\nHost: x\r\n\r\n")
            if not jawab.startswith(b"HTTP/"):
                self.catat_temuan(
                    "registry", "sesudah-fuzz", b"",
                    "server tidak menjawab sesudah fuzz")
            print("registry: %d kasus, server tetap hidup"
                  % self.args.iterasi)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()

    # --- sanitizer ---------------------------------------------------
    def target_sanitizer(self):
        program = []
        manifest_path = os.path.join(
            self.args.korpus, "manifest.json")
        with open(manifest_path) as f:
            manifest = json.load(f)
        for rel in sorted(manifest):
            if rel.startswith("compiler/") \
                    and manifest[rel] == "ok":
                with open(os.path.join(self.args.korpus, rel)) as f:
                    program.append((rel, f.read()))
        for i in range(min(self.args.iterasi, 20)):
            a = self.rng.randint(1, 50)
            b = self.rng.randint(1, 50)
            program.append((
                "generator-%d" % i,
                "fn main() { let v: Vec<i64> = [%d, %d, %d]; "
                "let mut s: String = \"x\"; "
                "println(v[0] * v[1] + v[2]); println(s); }\n"
                % (a, b, a + b)))
        for nama, sumber in program:
            self.jalan += 1
            exe, keluar = self.bangun(
                sumber, "san-" + nama.replace("/", "-")
                .replace(".dzeck", ""), sanitize=True)
            if exe is None:
                self.catat_temuan(
                    "sanitizer", nama.replace("/", "-"), sumber,
                    "gagal bangun --sanitize: "
                    + keluar.strip()[:200])
                continue
            rc, keluar = self.jalankan([exe])
            if rc is None or rc < 0 or rc != 0 \
                    or "sanitizer DZECK:" in keluar \
                    and "tidak ada leak" not in keluar:
                self.catat_temuan(
                    "sanitizer", nama.replace("/", "-"), sumber,
                    "rc=%s keluar=%s"
                    % (rc, keluar.strip()[:200]))
        print("sanitizer: %d program" % len(program))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=20261222)
    ap.add_argument("--iterasi", type=int, default=60,
                    help="kasus per target mutasi (terbatas)")
    ap.add_argument("--timeout", type=float, default=5.0)
    ap.add_argument("--target",
                    default="korpus,compiler,json,http,sanitizer")
    ap.add_argument("--dzeckc",
                    default=os.path.join(
                        AKAR, "bootstrap", "dzeckc-dzeck"))
    ap.add_argument("--asm",
                    default=os.path.join(
                        AKAR, "bootstrap", "asm-dzeck"))
    ap.add_argument("--link",
                    default=os.path.join(
                        AKAR, "bootstrap", "link-dzeck"))
    ap.add_argument("--registry-bin", default="")
    ap.add_argument("--port", type=int, default=18231)
    ap.add_argument("--korpus", default=KORPUS_BAWAAN)
    ap.add_argument("--simpan-temuan",
                    default="/tmp/dzeck-fuzz-temuan")
    args = ap.parse_args()
    if args.iterasi < 0 or args.iterasi > 100000:
        ap.error("--iterasi harus 0..100000 (fuzz terbatas)")
    target = [t.strip() for t in args.target.split(",") if t.strip()]
    fz = Fuzzer(args)
    harness_json = harness_http = None
    if any(t in target for t in ("korpus", "json")):
        harness_json, keluar = fz.bangun(HARNESS_JSON, "harness-json")
        if harness_json is None:
            print("GAGAL membangun harness json:\n" + keluar)
            return 1
    if any(t in target for t in ("korpus", "http")):
        harness_http, keluar = fz.bangun(HARNESS_HTTP, "harness-http")
        if harness_http is None:
            print("GAGAL membangun harness http:\n" + keluar)
            return 1
    for t in target:
        if t == "korpus":
            fz.target_korpus(harness_json, harness_http)
        elif t == "compiler":
            fz.target_compiler()
        elif t == "json":
            fz.target_json(harness_json)
        elif t == "http":
            fz.target_http(harness_http)
        elif t == "registry":
            fz.target_registry()
        elif t == "sanitizer":
            fz.target_sanitizer()
        else:
            print("target tidak dikenal: " + t)
            return 2
    print("fuzz-dzeck: %d kasus, %d temuan (seed %d)"
          % (fz.jalan, len(fz.temuan), args.seed))
    return 1 if fz.temuan else 0


if __name__ == "__main__":
    sys.exit(main())
