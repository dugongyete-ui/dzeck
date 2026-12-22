# Playground DZECK

Editor di browser + tombol Run, tanpa install apa pun di sisi pengguna.
Server (`server.py`, Python 3 stdlib saja, tanpa dependensi) mengompilasi
kode kiriman memakai **rantai DZECK murni** — tanpa Rust, tanpa `cc`:

```
kode .dzeck ─▶ dzeckc-dzeck ─▶ program.s ─▶ asm-dzeck ─▶ program.o
            ─▶ link-dzeck ─▶ executable ─▶ dijalankan (timeout)
```

Ketiga binary diambil dari bibit `bootstrap/` di akar repo
(lihat `bootstrap/README.md` soal asal-usul dan reproduksibilitasnya).

## Kebutuhan jujur

- **Linux x86-64 glibc** untuk binary `bootstrap/` (interpreter
  `/lib64/ld-linux-x86-64.so.2`). Alpine/musl, ARM64, macOS, dan Windows
  **tidak** bisa menjalankan bibit ini; platform itu butuh bibitnya
  sendiri yang belum ada.
- Python 3.8+ untuk `server.py`. Tidak ada paket pip yang dibutuhkan.
- Snippet tanpa `fn main` dibungkus otomatis ke dalam `fn main() { … }`,
  jadi `println(6 * 7);` langsung jalan. Program lengkap dengan
  `fn main` dipakai apa adanya.

## Jalankan lokal

Dari akar repo:

```sh
python3 playground/server.py            # http://localhost:8090
python3 playground/server.py 3000       # port lain
```

Buka `http://localhost:8090`, tulis kode, klik **Run**. Atau lewat API:

```sh
curl -s -X POST http://localhost:8090/run \
  -H 'Content-Type: application/json' \
  -d '{"code":"println(6 * 7);"}'
# {"ok": true, "output": "42"}

curl -s -X POST http://localhost:8090/run \
  -H 'Content-Type: application/json' \
  -d '{"code":"fn main() { println(tidak_ada); }"}'
# {"ok": false, "output": "error[E0201]: variabel 'tidak_ada' tidak terdefinisi"}
```

Endpoint: `GET /` (editor), `POST /run` dengan JSON `{"code": "..."}`
membalas `{"ok": bool, "output": "..."}`, `GET /healthz` untuk
health check platform (termasuk `"deploy": "aktif|nonaktif"`).

### Deploy gabungan satu port

Bila `DZECK_DEPLOY_TOKEN` / `DZECK_DEPLOY_TOKENS` /
`DZECK_DEPLOY_REGISTRY` diatur, server yang sama menjalankan
platform deploy (`tools/deploy.dzeck`) di port internal dan
memproksinya lewat port publik ini: `GET /deploy/status`,
`/api/deploy/*`, dan aplikasi terdeploy di `/a/<app-id>/...`
(SSE streaming diteruskan; WebSocket belum). Klien memakai URL
playground sebagai `DZECK_DEPLOY_SERVER`; atur
`DZECK_DEPLOY_URL_BASIS=https://<host-playground>` supaya URL
aplikasi tercetak `https://<host>/a/<app-id>/`. Tanpa autentikasi
deploy, `/deploy/status` membalas 503 + alasan dan playground
jalan sendiri. Panduan HostKB: `docs/DEPLOY.md` seksi gabungan
playground; bukti `sh scripts/playground-deploy-test.sh` 7/7.

### Variabel lingkungan

| Env | Default | Arti |
|-----|---------|------|
| `PORT` | `8090` | Port dengar (argumen CLI menang atas env ini) |
| `HOST` | `0.0.0.0` | Alamat dengar |
| `DZECK_HOME` | akar repo | Akar repo (binary di `$DZECK_HOME/bootstrap/`), atau direktori `bootstrap/` itu sendiri |
| `DZECKC_DZECK` / `ASM_DZECK` / `LINK_DZECK` | dari `DZECK_HOME` | Path tiap binary rantai; menimpa `DZECK_HOME` |
| `MAX_CODE_BYTES` | `20000` | Batas ukuran kode per request (lebih → HTTP 413) |
| `COMPILE_TIMEOUT` | `15` | Batas detik tiap tahap kompilasi/assembler/linker |
| `RUN_TIMEOUT` | `5` | Batas detik menjalankan program hasil kompilasi |
| `DZECK_DEPLOY_TOKEN` / `DZECK_DEPLOY_TOKENS` / `DZECK_DEPLOY_REGISTRY` | — | Autentikasi platform deploy gabungan (salah satu mengaktifkan deploy) |
| `DZECK_DEPLOY_BIN` | `/usr/local/bin/dzeck-deploy` | Binary platform deploy |
| `DZECK_DEPLOY_INTERNAL_PORT` | `18096` | Port internal deploy (jangan diekspos publik) |
| `DZECK_DEPLOY_DATA` | `/data` | Folder data deploy (volume persisten) |
| `DZECK_DEPLOY_URL_BASIS` | — | Basis URL publik aplikasi, mis. `https://<host-playground>` |
| `DZECK_PLAYGROUND_UID` / `DZECK_DEPLOY_UID` | `10001` / `10002` | Pemisahan uid saat server root |

Contoh lokasi rantai di tempat lain:

```sh
DZECK_HOME=/opt/dzeck python3 playground/server.py
# atau per binary:
DZECKC_DZECK=/opt/dzeck/dzeckc-dzeck ASM_DZECK=/opt/dzeck/asm-dzeck \
LINK_DZECK=/opt/dzeck/link-dzeck python3 playground/server.py
```

## Deploy dengan Docker

Konteks build **wajib akar repo** (image butuh `bootstrap/`), Dockerfile
ada di `playground/`:

```sh
# dari akar repo
docker build --platform=linux/amd64 -f playground/Dockerfile \
    -t dzeck-playground .
docker run --rm -p 8090:8090 dzeck-playground
# buka http://localhost:8090
```

Base image `python:3.12-slim` (Debian, glibc, x86-64) dipilih persis
karena bibit `bootstrap/` butuh glibc x86-64 — jangan ganti ke Alpine.
Server berjalan sebagai root hanya sebagai supervisor: kode
playground diturunkan ke uid 10001, platform deploy + aplikasinya
ke uid 10002 (`/data` 0700 milik deploy), jadi kode playground
tidak bisa membaca token/data deploy. Port dari env `PORT`
(default 8090), health check ke `/healthz`. Tanpa Secret deploy
image ini playground saja; dengan Secret, deploy gabungan satu
port aktif (lihat di atas).

> Status bukti: Dockerfile ini **belum terbukti build** di mesin
> pengembangan saat ditulis (docker tidak tersedia di sana). Yang sudah
> terbukti adalah server lokalnya (curl di atas). Build pertama di
> mesin/CI ber-docker adalah verifikasinya.

## Deploy ke PaaS

Semua PaaS di bawah pada dasarnya menjalankan image Docker di atas atau
`python3 playground/server.py` dengan `PORT` dari platform. Syarat
platformnya tetap sama: **Linux x86-64 glibc**.

### Render (Docker)

`playground/render.yaml` adalah blueprint siap pakai. Render membaca
`render.yaml` dari akar repo, jadi salin dulu ke akar (atau arahkan
Blueprint path ke `playground/render.yaml` saat membuat Blueprint):

```sh
cp playground/render.yaml render.yaml   # lalu commit & push
```

Lalu di dashboard Render: **New → Blueprint**, pilih repo ini.
Blueprint memakai `dockerfilePath: ./playground/Dockerfile` dengan
`dockerContext: .` (akar repo, supaya `bootstrap/` ikut) dan health
check `/healthz`.

### Fly.io (Docker)

Dari akar repo (ganti nama app; Fly butuh `fly.toml` di akar):

```sh
fly launch --no-deploy --dockerfile playground/Dockerfile \
    --name dzeck-playground --region sin
# pastikan di fly.toml: [http_service] internal_port = 8090
fly deploy --dockerfile playground/Dockerfile
```

### PaaS berbasis Procfile (Heroku dkk.)

`playground/Procfile` berisi satu baris:

```
web: python3 playground/server.py
```

Platform Procfile membaca berkas itu dari **akar repo** dan menjalankan
perintahnya dari akar repo, jadi salin ke akar sebelum deploy:

```sh
cp playground/Procfile Procfile         # lalu commit & push
```

Syaratnya: stack/image platform harus Linux x86-64 glibc dengan
Python 3, dan isi repo (termasuk `bootstrap/`) ikut ter-deploy.
Platform menyuntikkan `PORT`; server membacanya otomatis. Bila platform
menjalankan dari direktori `playground/` sebagai root, perintahnya
menjadi `web: python3 server.py` dan atur `DZECK_HOME=..`.

## Keamanan — baca sebelum membuka ke publik

Playground ini **menjalankan kode kiriman pengguna by design**; itu
fungsinya. Yang sudah dibatasi server:

- subprocess selalu daftar argumen (`shell=False`) — tidak ada injeksi
  shell lewat kode/nama berkas; berkas kerja di direktori tmp unik per
  request dan dihapus sesudahnya;
- batas ukuran kode (`MAX_CODE_BYTES`), timeout kompilasi dan jalan,
  keluaran dipotong 64 KiB;
- program pengguna jalan dengan env minimal (env server tidak bocor),
  cwd di tmp, dan rlimit CPU/memori (512 MiB)/ukuran berkas/jumlah fd;
  timeout membunuh seluruh grup proses.

Yang **bukan** perlindungan: ini bukan sandbox. Program DZECK yang
dikirim tetap bisa membaca berkas yang bisa dibaca user server, membuka
koneksi jaringan, dsb. Untuk publik: jalankan di container/VM terisolasi
tanpa kredensial apa pun di dalamnya (image Docker di atas + jaringan
keluar dibatasi platform), jangan pernah di mesin yang menyimpan
token/kunci, dan pertimbangkan rate limit di reverse proxy/platform.
