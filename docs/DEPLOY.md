# Deploy DZECK — hosting persisten lokal/self-host (P0.2)

`dzeck deploy` membangun proyek, mengunggah binary ke
platform DZECK per chunk dengan resume, platform
menjalankannya dengan env `PORT`, dan memberi URL
`<nama>-<hash>.<domain>`. Produksi persisten, pratinjau
per rilis, rollback, log, status publik JSON.

> **Jujur: hosting publik DZECK belum live.** Belum ada
> domain/hosting/DNS wildcard/TLS resmi, jadi
> `dzeck deploy` tanpa server menolak dengan pesan jelas.
> Yang sudah terbukti: klien + platform lokal/self-host
> di bawah, tes `sh scripts/deploy-test.sh` **12/12**
> lawan server lokal.

Struktur proyek bawaan seperti Next.js, terpecah:
`app/page.dzeck`, `app/layout.dzeck`,
`app/api/route.dzeck`, `dzeck.toml` (hasil
`dzeck new website`). Proyek lama satu berkas
`main.dzeck` tetap bisa dideploy (kompatibel lama,
bukan bawaan).

## Platform self-host

```sh
DZECK_DEPLOY_TOKEN=<token-operator> \
    dzeck deploy-server --port 18096 --data ./dzeck-deploy-data
# atau validasi token registry (pkg login-github):
DZECK_DEPLOY_REGISTRY=https://registry.contoh.dev \
    dzeck deploy-server --port 18096
# env: DZECK_DEPLOY_TOKENS=token1,token2
#      DZECK_DEPLOY_DOMAIN=apps.contoh.dev
#      DZECK_DEPLOY_SKEMA=https  (hanya di belakang TLS proxy)
#      DZECK_DEPLOY_DATA=<dir>   DZECK_DEPLOY_PORT_AWAL=19000
#      DZECK_DEPLOY_KUNCI=<kunci> (enkripsi env di disk)
#      PORT=<port platform>
```

Image Docker siap: `deploy/deploy/Dockerfile` (konteks
build akar repo, pola sama dengan registry):

```sh
docker build --platform=linux/amd64 \
    -f deploy/deploy/Dockerfile -t dzeck-deploy .
docker run --rm -e PORT=18096 -p 18096:18096 \
    -e DZECK_DEPLOY_TOKEN=<token-operator> \
    -v dzeck-deploy-data:/data dzeck-deploy
```

Di HostKB: layanan Docker, root akar repo, Dockerfile
path `deploy/deploy/Dockerfile`, HTTP port + env `PORT`
sama (mis. 18096), `DZECK_DEPLOY_TOKEN` (atau
`DZECK_DEPLOY_REGISTRY=https://<registry>`) sebagai
Secret, `DZECK_DEPLOY_SKEMA=https`. Tanpa autentikasi
platform menolak start. Healthcheck `GET /status`.
Semua lalu lintas lewat satu port HTTP itu — API,
`/status`, dan aplikasi diproksi dari port internal —
jadi cocok dengan proxy HTTP/HTTPS HostKB. Dari proyek
lokal:

```sh
DZECK_DEPLOY_SERVER=https://<host-layanan> \
DZECK_DEPLOY_TOKEN=<token> dzeck deploy --produksi
# aplikasi: https://<host-layanan>/a/<app-id>/
```

## Gabung ke aplikasi playground (satu port, HostKB)

Bila hosting membatasi jumlah aplikasi (mis. HostKB Free tidak
memberi ukuran aplikasi ketiga), platform deploy bisa digabung
ke aplikasi **playground yang sudah ada** — tidak perlu aplikasi
baru. Image `deploy/playground/Dockerfile` menjalankan playground
di port publik dan platform deploy internal
(`DZECK_DEPLOY_INTERNAL_PORT`, bawaan 18096, jangan diekspos),
diproksi `playground/server.py` lewat port yang sama:

```
GET  /                  editor playground
POST /run               jalankan kode playground
GET  /healthz           {"ok":true,"deploy":"aktif|nonaktif"}
GET  /deploy/status     status platform deploy
*    /api/deploy/*      API deploy (upload/daftar/log/...)
*    /a/<app-id>/...    aplikasi terdeploy (SSE streaming jalan;
                        WebSocket lewat proksi belum didukung)
```

Di aplikasi playground HostKB yang sudah ada, tambahkan env
(Secret untuk token), lalu redeploy aplikasi itu saja:

```
DZECK_DEPLOY_TOKEN=<token-operator>        (atau DZECK_DEPLOY_REGISTRY)
DZECK_DEPLOY_SKEMA=https
DZECK_DEPLOY_URL_BASIS=https://<host-playground>
```

`DZECK_DEPLOY_URL_BASIS` membuat URL aplikasi tercetak benar:
`https://<host-playground>/a/<app-id>/`. Dari proyek lokal:

```sh
DZECK_DEPLOY_SERVER=https://<host-playground> \
DZECK_DEPLOY_TOKEN=<token> dzeck deploy --produksi
# aplikasi: https://<host-playground>/a/<app-id>/
curl https://<host-playground>/deploy/status
```

Tanpa autentikasi deploy, image yang sama playground saja
seperti dulu dan `/deploy/status` membalas 503 + alasan. Data
deploy di `/data` (volume persisten bila platform menyediakan;
tanpa itu aplikasi hilang saat redeploy). Di container, kode
playground jalan uid 10001 dan platform deploy + aplikasinya
uid 10002 (`/data` 0700), jadi kode playground publik tidak bisa
membaca token/data deploy; tetap bukan sandbox untuk aplikasi
terdeploy (kode tepercaya sendiri). Bukti lokal:
`sh scripts/playground-deploy-test.sh` **7/7** (tanpa token 503,
satu port aktif, deploy lewat URL playground, `/a/<app>/`, SSE,
auth API, restart memuat lagi aplikasi).

Untuk URL subdomain `<nama>-<hash>.<domain>` operator
perlu host ber-IP publik + DNS wildcard
`*.apps.contoh.dev` + proxy TLS di depan port platform.
Tanpa DNS wildcard, routing cadangan path
`/a/<app-id>/...` tetap jalan (terbukti lokal: deploy
contoh chat lalu `GET /a/<app-id>/` 200). URL subdomain
yang tercetak klien hanya benar bila domain+wildcard
diatur; di HostKB pakai URL path `/a/...`. Aplikasi yang
sudah terdeploy dihidupkan lagi dari folder data saat
platform restart (produksi + pratinjau), jadi pasang
volume persisten ke `/data` — tanpa itu semua aplikasi
hilang setiap redeploy (volume HostKB belum terbukti
persisten; registry pernah kehilangan DB saat redeploy).

## Deploy dari proyek

```sh
dzeck new situs-saya && cd situs-saya
export DZECK_DEPLOY_SERVER=http://127.0.0.1:18096
export DZECK_DEPLOY_TOKEN=<token operator>
# atau login GitHub: pkg login-github <url-registry>
# (token dibaca dari ~/.dzeck/credentials)
dzeck deploy --produksi --env DZECK_AI_URL=https://...
# OK: produksi situs-saya-a1b2c3 rilis r0123abcd
# URL: http://situs-saya-a1b2c3.localhost:18096/
dzeck deploy --pratinjau          # URL sementara per rilis
dzeck daftar-deploy
dzeck log-deploy situs-saya       # 200 baris terakhir
dzeck rollback-deploy situs-saya  # rilis produksi sebelumnya
dzeck hapus-deploy situs-saya
dzeck status-deploy               # JSON /status publik
```

- Nama app dari `--nama`, `[deploy] nama`/`[proyek] nama`
  di `dzeck.toml`, atau nama folder; wajib
  `^[a-z0-9-]{1,40}$`, sufiks hash 6 hex anti tabrakan
  antar pemilik.
- Upload chunk 16 KiB + **resume**: chunk yang sudah
  diterima server tidak dikirim ulang (id unggahan
  deterministik dari pemilik+nama+mode+sha256 binary;
  `--simulasi-putus N` menghentikan sesudah N chunk
  untuk membuktikan resume). Binary maks 64 MiB,
  diverifikasi SHA-256 sesudah digabung.
- `--binary <berkas>` melewati tahap bangun.
- Env aplikasi (`--env KUNCI=nilai`, boleh berulang)
  **dienkripsi sisi klien sebelum unggah** (keystream
  SHA-256 dari token login + nonce, XOR — sederhana,
  bukan AES-GCM) dan didekode di server; nilai env tidak
  pernah masuk log/repo. Di disk platform env tersimpan
  terenkripsi bila `DZECK_DEPLOY_KUNCI` diatur, selain
  itu berkas `0600` di folder data. `PORT` selalu dari
  platform dan menimpa env pengguna.
- Rilis baru gagal start/sehat (health `GET /healthz`
  dijawab HTTP apa pun dalam ~10 detik) -> deploy gagal
  dan produksi lama dipulihkan.
- Log per aplikasi: baris request platform + stdout
  aplikasi rilis produksi, 200 baris terakhir.
- `GET /status` publik: `{"ok":true,...}` tanpa auth.
  API lain wajib `Authorization: Bearer <token>`;
  token salah -> `401` pesan Indonesia.

## API platform (untuk alat lain)

```
POST /api/deploy/mulai    {nama,mode,ukuran,sha256,env_nonce,env_sandi,env_sha}
                          -> {id,app,chunk,jumlah_chunk,sudah[]}
POST /api/deploy/chunk?id=&i=   body base64 chunk
POST /api/deploy/selesai?id=    -> {app,nama,rilis,mode,url}
GET  /api/deploy/daftar   POST /api/deploy/hapus {app}
GET  /api/deploy/log?app= POST /api/deploy/rollback {app}
GET  /status              publik JSON
```

## Batas jujur

- Target binary **Linux x86-64 glibc** (bibit bootstrap);
  platform lain belum terbukti menjalankan binary hasil
  deploy.
- Satu proses platform, aplikasi dijalankan sebagai
  pengguna yang sama **tanpa isolasi container** — hanya
  untuk kode tepercaya sendiri, bukan multi-tenant
  publik. Skala besar butuh isolasi + penjadwalan.
- Enkripsi env sederhana (XOR keystream SHA-256) untuk
  transit/disk, bukan pengganti TLS/AES-GCM; unggah ke
  platform publik wajib lewat HTTPS proxy.
- Login GitHub memakai token registry yang sudah ada
  (`pkg login-github`); platform memvalidasinya ke
  registry bila `DZECK_DEPLOY_REGISTRY` diatur, selain
  itu token operator. Tidak ada password baru.
