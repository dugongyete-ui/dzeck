#!/usr/bin/env python3
"""Klien uji LSP DZECK (tools/lsp.dzeck) lewat JSON-RPC stdio.

Membangun server lewat rantai DZECK (bootstrap/dzeckc-dzeck +
asm-dzeck + link-dzeck, tanpa cc), lalu memeriksa persis:
initialize/capabilities, publishDiagnostics, definition,
references (termasuk includeDeclaration dan shadowing), rename
(WorkspaceEdit diterapkan dan hasilnya diperiksa), hover tipe
dari anotasi, didChange/didClose, serta shutdown/exit bersih.

Pakai: python3 scripts/lsp-test.py
       LSP_BIN=/path/lsp python3 scripts/lsp-test.py  (lewati bangun)
"""

import json
import os
import select
import subprocess
import sys
import tempfile
from pathlib import Path

AKAR = Path(__file__).resolve().parent.parent
GAGAL = []
JUMLAH = 0


def cek(nama, kondisi, detail=""):
    global JUMLAH
    JUMLAH += 1
    if kondisi:
        print(f"PASS {nama}" + (f" -- {detail}" if detail else ""))
    else:
        print(f"FAIL {nama}" + (f" -- {detail}" if detail else ""))
        GAGAL.append(nama)


def samakan(nama, dapat, harap):
    cek(nama, dapat == harap, f"dapat={dapat!r} harap={harap!r}")


def rentang(baris, kolom, akhir):
    return {"start": {"line": baris, "character": kolom},
            "end": {"line": baris, "character": akhir}}


def lokasi(uri, baris, kolom, akhir):
    return {"uri": uri, "range": rentang(baris, kolom, akhir)}


def bangun_lsp():
    if os.environ.get("LSP_BIN"):
        return os.environ["LSP_BIN"]
    tmp = tempfile.mkdtemp(prefix="dzeck-lsp-test-")
    keluaran = os.path.join(tmp, "lsp")
    env = dict(os.environ)
    env["DZECKC_DZECK"] = str(AKAR / "bootstrap" / "dzeckc-dzeck")
    env["ASM_DZECK"] = str(AKAR / "bootstrap" / "asm-dzeck")
    env["LINK_DZECK"] = str(AKAR / "bootstrap" / "link-dzeck")
    hasil = subprocess.run(
        ["sh", "scripts/rantai-dzeck.sh", "tools/lsp.dzeck", keluaran],
        cwd=AKAR, env=env, capture_output=True, text=True, timeout=120)
    print(hasil.stdout, end="")
    if hasil.returncode != 0 or "tanpa cc" not in hasil.stdout:
        print(hasil.stderr, file=sys.stderr)
        raise SystemExit("FAIL bangun lsp lewat rantai DZECK")
    print(f"PASS bangun lsp lewat rantai DZECK -> {keluaran}")
    return keluaran


class Klien:
    def __init__(self, perintah):
        self.proses = subprocess.Popen(
            [perintah], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.id_berikut = 0
        self.notifikasi = []

    def _baca_persis(self, n):
        data = b""
        while len(data) < n:
            siap, _, _ = select.select([self.proses.stdout], [], [], 10)
            if not siap:
                raise TimeoutError("server LSP tidak menjawab 10 detik")
            potong = os.read(self.proses.stdout.fileno(), n - len(data))
            if not potong:
                raise EOFError("server LSP menutup stdout")
            data += potong
        return data

    def _baca_pesan(self):
        panjang = None
        while True:
            baris = b""
            while not baris.endswith(b"\n"):
                baris += self._baca_persis(1)
            teks = baris.decode("utf-8").strip()
            if teks == "":
                break
            if teks.lower().startswith("content-length:"):
                panjang = int(teks.split(":", 1)[1].strip())
        return json.loads(self._baca_persis(panjang).decode("utf-8"))

    def _kirim(self, pesan):
        badan = json.dumps(pesan).encode("utf-8")
        self.proses.stdin.write(
            b"Content-Length: " + str(len(badan)).encode() + b"\r\n\r\n"
            + badan)
        self.proses.stdin.flush()

    def minta(self, metode, params=None):
        self.id_berikut += 1
        id_minta = self.id_berikut
        self._kirim({"jsonrpc": "2.0", "id": id_minta,
                     "method": metode, "params": params or {}})
        while True:
            pesan = self._baca_pesan()
            if pesan.get("id") == id_minta:
                return pesan
            self.notifikasi.append(pesan)

    def beri_tahu(self, metode, params=None):
        self._kirim({"jsonrpc": "2.0", "method": metode,
                     "params": params or {}})

    def tunggu_notifikasi(self, metode):
        while True:
            for i, pesan in enumerate(self.notifikasi):
                if pesan.get("method") == metode:
                    return self.notifikasi.pop(i)
            self.notifikasi.append(self._baca_pesan())


def posisi(uri, baris, kolom):
    return {"textDocument": {"uri": uri},
            "position": {"line": baris, "character": kolom}}


DOK1 = """fn tambah(a: i64, b: i64) -> i64 {
    return a + b;
}

fn main() {
    let hasil: i64 = tambah(2, 3);
    let ganda: i64 = hasil + hasil;
    println(ganda);
    println(tambah(hasil, 1));
}
"""
URI1 = "file:///tmp/contoh.dzeck"

DOK_BAYANGAN = """fn hitung(nilai: i64) -> i64 {
    let nilai: i64 = nilai + 1;
    return nilai;
}
fn lain(nilai: i64) -> i64 {
    return nilai * 2;
}
"""
URI2 = "file:///tmp/bayangan.dzeck"

DOK_STRUCT = """struct Titik { x: i64, y: i64 }
fn main() {
    let t: Titik = Titik { x: 1, y: 2 };
    let x: i64 = t.x;
    println(x);
}
"""
URI3 = "file:///tmp/titik.dzeck"


KLIEN_AKTIF = None


def utama():
    try:
        return jalankan()
    finally:
        if KLIEN_AKTIF is not None \
                and KLIEN_AKTIF.proses.poll() is None:
            KLIEN_AKTIF.proses.kill()
            KLIEN_AKTIF.proses.wait(timeout=5)


def jalankan():
    global KLIEN_AKTIF
    klien = Klien(bangun_lsp())
    KLIEN_AKTIF = klien

    jawab = klien.minta("initialize", {
        "processId": None, "rootUri": "file:///tmp",
        "capabilities": {}})
    hasil = jawab.get("result", {})
    samakan("initialize capabilities", hasil.get("capabilities"), {
        "textDocumentSync": 1, "definitionProvider": True,
        "referencesProvider": True, "renameProvider": True,
        "hoverProvider": True})
    samakan("initialize serverInfo", hasil.get("serverInfo"),
            {"name": "dzeck-lsp", "version": "0.2.0"})
    klien.beri_tahu("initialized", {})

    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": URI1, "languageId": "dzeck", "version": 1,
        "text": DOK1}})
    diag = klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("didOpen dokumen bersih: diagnostics kosong",
            diag["params"], {"uri": URI1, "diagnostics": []})

    # --- definition ---
    samakan("definition tambah di baris 8 -> deklarasi baris 0",
            klien.minta("textDocument/definition",
                        posisi(URI1, 8, 13))["result"],
            lokasi(URI1, 0, 3, 9))
    samakan("definition hasil di baris 6 -> let baris 5",
            klien.minta("textDocument/definition",
                        posisi(URI1, 6, 22))["result"],
            lokasi(URI1, 5, 8, 13))
    samakan("definition parameter a di baris 1 -> parameter baris 0",
            klien.minta("textDocument/definition",
                        posisi(URI1, 1, 11))["result"],
            lokasi(URI1, 0, 10, 11))
    samakan("definition println (builtin, tanpa deklarasi) -> null",
            klien.minta("textDocument/definition",
                        posisi(URI1, 7, 5))["result"], None)
    samakan("definition kata kunci return -> null",
            klien.minta("textDocument/definition",
                        posisi(URI1, 1, 5))["result"], None)

    # --- references ---
    refs_hasil = [lokasi(URI1, 5, 8, 13), lokasi(URI1, 6, 21, 26),
                  lokasi(URI1, 6, 29, 34), lokasi(URI1, 8, 19, 24)]
    samakan("references hasil includeDeclaration=true (4)",
            klien.minta("textDocument/references", {
                **posisi(URI1, 5, 9),
                "context": {"includeDeclaration": True}})["result"],
            refs_hasil)
    samakan("references hasil includeDeclaration=false (3)",
            klien.minta("textDocument/references", {
                **posisi(URI1, 6, 30),
                "context": {"includeDeclaration": False}})["result"],
            refs_hasil[1:])
    samakan("references tambah includeDeclaration=true (3)",
            klien.minta("textDocument/references", {
                **posisi(URI1, 0, 4),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(URI1, 0, 3, 9), lokasi(URI1, 5, 21, 27),
             lokasi(URI1, 8, 12, 18)])
    samakan("references println (tanpa deklarasi) -> []",
            klien.minta("textDocument/references", {
                **posisi(URI1, 7, 5),
                "context": {"includeDeclaration": True}})["result"], [])

    # --- hover ---
    hover = klien.minta("textDocument/hover",
                        posisi(URI1, 6, 30))["result"]
    samakan("hover hasil: tipe dari anotasi let",
            hover, {"contents": {"kind": "markdown",
                                 "value": "```dzeck\nlet hasil: i64\n```"},
                    "range": rentang(6, 29, 34)})
    hover = klien.minta("textDocument/hover",
                        posisi(URI1, 8, 13))["result"]
    samakan("hover tambah: tanda tangan fn",
            hover["contents"]["value"],
            "```dzeck\nfn tambah(a: i64, b: i64) -> i64\n```")
    hover = klien.minta("textDocument/hover",
                        posisi(URI1, 1, 11))["result"]
    samakan("hover parameter a: tipe dari anotasi",
            hover["contents"]["value"], "```dzeck\na: i64\n```")
    samakan("hover println -> null",
            klien.minta("textDocument/hover",
                        posisi(URI1, 7, 5))["result"], None)

    # --- rename ---
    edit = klien.minta("textDocument/rename", {
        **posisi(URI1, 6, 22), "newName": "jumlah"})["result"]
    edits_harap = [{"range": r["range"], "newText": "jumlah"}
                   for r in refs_hasil]
    samakan("rename hasil -> jumlah: WorkspaceEdit 4 edit",
            edit, {"changes": {URI1: edits_harap}})
    baris_baris = DOK1.split("\n")
    for e in sorted(edit["changes"][URI1],
                    key=lambda e: (e["range"]["start"]["line"],
                                   e["range"]["start"]["character"]),
                    reverse=True):
        r = e["range"]
        b = r["start"]["line"]
        baris_baris[b] = (baris_baris[b][:r["start"]["character"]]
                          + e["newText"]
                          + baris_baris[b][r["end"]["character"]:])
    teks_baru = "\n".join(baris_baris)
    cek("rename diterapkan: deklarasi dan semua pemakaian berubah",
        "let jumlah: i64 = tambah(2, 3);" in teks_baru
        and "let ganda: i64 = jumlah + jumlah;" in teks_baru
        and "println(tambah(jumlah, 1));" in teks_baru
        and "hasil" not in teks_baru, repr(teks_baru))
    samakan("rename tambah -> jumlahkan: 3 edit",
            klien.minta("textDocument/rename", {
                **posisi(URI1, 8, 13),
                "newName": "jumlahkan"})["result"],
            {"changes": {URI1: [
                {"range": rentang(0, 3, 9), "newText": "jumlahkan"},
                {"range": rentang(5, 21, 27), "newText": "jumlahkan"},
                {"range": rentang(8, 12, 18), "newText": "jumlahkan"}]}})
    jawab = klien.minta("textDocument/rename", {
        **posisi(URI1, 6, 22), "newName": "123abc"})
    samakan("rename nama tidak valid -> error -32602",
            jawab.get("error", {}).get("code"), -32602)
    samakan("rename println (tanpa deklarasi) -> null",
            klien.minta("textDocument/rename", {
                **posisi(URI1, 7, 5), "newName": "cetak"})["result"],
            None)

    # --- shadowing: parameter vs let bernama sama, fungsi lain ---
    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": URI2, "languageId": "dzeck", "version": 1,
        "text": DOK_BAYANGAN}})
    klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("definition nilai ruas kanan let -> parameter",
            klien.minta("textDocument/definition",
                        posisi(URI2, 1, 22))["result"],
            lokasi(URI2, 0, 10, 15))
    samakan("definition nilai return -> let yang membayangi",
            klien.minta("textDocument/definition",
                        posisi(URI2, 2, 12))["result"],
            lokasi(URI2, 1, 8, 13))
    samakan("references parameter nilai hanya deklarasi + ruas kanan",
            klien.minta("textDocument/references", {
                **posisi(URI2, 0, 11),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(URI2, 0, 10, 15), lokasi(URI2, 1, 21, 26)])
    samakan("references let nilai hanya deklarasi + return-nya",
            klien.minta("textDocument/references", {
                **posisi(URI2, 2, 12),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(URI2, 1, 8, 13), lokasi(URI2, 2, 11, 16)])

    # --- struct: definisi tipe, field tidak ikut references ---
    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": URI3, "languageId": "dzeck", "version": 1,
        "text": DOK_STRUCT}})
    klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("definition Titik literal -> deklarasi struct",
            klien.minta("textDocument/definition",
                        posisi(URI3, 2, 20))["result"],
            lokasi(URI3, 0, 7, 12))
    samakan("references x let tidak menghitung field x",
            klien.minta("textDocument/references", {
                **posisi(URI3, 4, 12),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(URI3, 3, 8, 9), lokasi(URI3, 4, 12, 13)])
    hover = klien.minta("textDocument/hover",
                        posisi(URI3, 3, 17))["result"]
    samakan("hover t: tipe struct dari anotasi",
            hover["contents"]["value"], "```dzeck\nlet t: Titik\n```")
    samakan("dokumen pertama tetap tersimpan sesudah dokumen lain",
            klien.minta("textDocument/definition",
                        posisi(URI1, 8, 13))["result"],
            lokasi(URI1, 0, 3, 9))

    # --- metode impl, const, enum, for, string/komentar ---
    uri4 = "file:///tmp/campuran.dzeck"
    dok4 = """const BATAS: i64 = 10;
enum Warna { Merah, Biru }
struct Titik { x: i64, y: i64 }
impl Titik {
    fn jarak2(self) -> i64 {
        return self.x * self.x;
    }
}
fn main() {
    let t: Titik = Titik { x: 3, y: 4 };
    let d: i64 = t.jarak2();
    let warna: Warna = Warna::Merah;
    let mut total: i64 = 0;
    for i in 0..BATAS {
        total = total + i;
    }
    println("total d warna");
    // total di komentar
    println(total);
}
"""
    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": uri4, "languageId": "dzeck", "version": 1,
        "text": dok4}})
    klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("definition metode t.jarak2() -> fn di impl",
            klien.minta("textDocument/definition",
                        posisi(uri4, 10, 20))["result"],
            lokasi(uri4, 4, 7, 13))
    samakan("references jarak2: deklarasi + panggilan metode",
            klien.minta("textDocument/references", {
                **posisi(uri4, 10, 20),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(uri4, 4, 7, 13), lokasi(uri4, 10, 19, 25)])
    samakan("definition BATAS -> deklarasi const",
            klien.minta("textDocument/definition",
                        posisi(uri4, 13, 17))["result"],
            lokasi(uri4, 0, 6, 11))
    hover = klien.minta("textDocument/hover",
                        posisi(uri4, 13, 17))["result"]
    samakan("hover BATAS: const bertipe dari anotasi",
            hover["contents"]["value"],
            "```dzeck\nconst BATAS: i64\n```")
    samakan("definition Warna::Merah -> deklarasi enum",
            klien.minta("textDocument/definition",
                        posisi(uri4, 11, 24))["result"],
            lokasi(uri4, 1, 5, 10))
    hover = klien.minta("textDocument/hover",
                        posisi(uri4, 12, 13))["result"]
    samakan("hover total: let mut bertipe dari anotasi",
            hover["contents"]["value"],
            "```dzeck\nlet mut total: i64\n```")
    samakan("references total tidak menghitung string/komentar",
            klien.minta("textDocument/references", {
                **posisi(uri4, 18, 13),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(uri4, 12, 12, 17), lokasi(uri4, 14, 8, 13),
             lokasi(uri4, 14, 16, 21), lokasi(uri4, 18, 12, 17)])
    samakan("definition variabel for i -> deklarasi for",
            klien.minta("textDocument/definition",
                        posisi(uri4, 14, 24))["result"],
            lokasi(uri4, 13, 8, 9))

    # --- generik dan anotasi Vec<String> ---
    uri5 = "file:///tmp/generik.dzeck"
    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": uri5, "languageId": "dzeck", "version": 1,
        "text": "fn pertama<T>(v: Vec<T>) -> T {\n"
                "    return v[0];\n"
                "}\n"
                "fn main() {\n"
                "    let nama: Vec<String> = [\"a\", \"b\"];\n"
                "    println(pertama(nama));\n"
                "}\n"}})
    klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    hover = klien.minta("textDocument/hover",
                        posisi(uri5, 5, 13))["result"]
    samakan("hover fn generik: tanda tangan utuh",
            hover["contents"]["value"],
            "```dzeck\nfn pertama<T>(v: Vec<T>) -> T\n```")
    hover = klien.minta("textDocument/hover",
                        posisi(uri5, 5, 21))["result"]
    samakan("hover nama: let nama: Vec<String>",
            hover["contents"]["value"],
            "```dzeck\nlet nama: Vec<String>\n```")
    samakan("definition nama -> let beranotasi Vec<String>",
            klien.minta("textDocument/definition",
                        posisi(uri5, 5, 21))["result"],
            lokasi(uri5, 4, 8, 12))

    # --- diagnostik lama tetap jalan ---
    uri_salah = "file:///tmp/salah.dzeck"
    klien.beri_tahu("textDocument/didOpen", {"textDocument": {
        "uri": uri_salah, "languageId": "dzeck", "version": 1,
        "text": "fn main() {\n    retrun 1;\n}\n"}})
    diag = klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("diagnostik salah ketik retrun tetap dilaporkan",
            diag["params"]["diagnostics"],
            [{"range": rentang(1, 4, 10), "severity": 2,
              "source": "dzeck-lsp",
              "message": "kata kunci salah ketik: 'retrun', "
                         "maksudnya 'return'?"}])

    # --- didChange mengganti isi tersimpan ---
    dok_baru = """fn sapa(nama: String) -> String {
    return nama;
}
fn main() {
    let pesan: String = sapa("halo");
    println(pesan);
}
"""
    klien.beri_tahu("textDocument/didChange", {
        "textDocument": {"uri": URI1, "version": 2},
        "contentChanges": [{"text": dok_baru}]})
    diag = klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("didChange: diagnostics kosong untuk isi baru",
            diag["params"], {"uri": URI1, "diagnostics": []})
    samakan("definition sapa sesudah didChange -> deklarasi baru",
            klien.minta("textDocument/definition",
                        posisi(URI1, 4, 25))["result"],
            lokasi(URI1, 0, 3, 7))
    hover = klien.minta("textDocument/hover",
                        posisi(URI1, 5, 13))["result"]
    samakan("hover pesan sesudah didChange: let pesan: String",
            hover["contents"]["value"],
            "```dzeck\nlet pesan: String\n```")
    samakan("references parameter nama sesudah didChange",
            klien.minta("textDocument/references", {
                **posisi(URI1, 1, 12),
                "context": {"includeDeclaration": True}})["result"],
            [lokasi(URI1, 0, 8, 12), lokasi(URI1, 1, 11, 15)])

    # --- didClose mengosongkan dokumen ---
    klien.beri_tahu("textDocument/didClose",
                    {"textDocument": {"uri": URI1}})
    diag = klien.tunggu_notifikasi("textDocument/publishDiagnostics")
    samakan("didClose: diagnostics dikosongkan",
            diag["params"], {"uri": URI1, "diagnostics": []})
    samakan("definition sesudah didClose -> null",
            klien.minta("textDocument/definition",
                        posisi(URI1, 4, 25))["result"], None)

    # --- metode tak dikenal dan notifikasi tak dikenal ---
    jawab = klien.minta("textDocument/documentSymbol",
                        {"textDocument": {"uri": URI1}})
    samakan("metode tak dikenal -> error -32601",
            jawab.get("error", {}).get("code"), -32601)
    klien.beri_tahu("$/cancelRequest", {"id": 999})

    # --- shutdown/exit bersih ---
    samakan("shutdown -> result null",
            klien.minta("shutdown").get("result"), None)
    klien.beri_tahu("exit")
    kode = klien.proses.wait(timeout=10)
    samakan("exit: proses berhenti dengan kode 0", kode, 0)

    print(f"\n{JUMLAH - len(GAGAL)}/{JUMLAH} pemeriksaan lulus")
    if GAGAL:
        print("GAGAL: " + ", ".join(GAGAL))
        return 1
    print("SEMUA LULUS")
    return 0


if __name__ == "__main__":
    sys.exit(utama())
