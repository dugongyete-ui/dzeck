# Deploy Registry + Playground DZECK di RunxBuild

Dua layanan Docker terpisah dari repo yang sama
(`dugongyete-ui/dzeck`). Keduanya membaca env `PORT` yang diisi
platform dan bind `0.0.0.0`. Image wajib Linux x86-64 glibc
(binary bibit `bootstrap/`), Dockerfile sudah mengunci
`--platform=linux/amd64`.

| Layanan | Dockerfile | Volume | Env wajib |
|---|---|---|---|
| Registry | `deploy/registry/Dockerfile` | persisten ke `/data` | — (`PORT` dari platform) |
| Playground (+deploy gabungan) | `deploy/playground/Dockerfile` | `/data` bila deploy aktif | — (`PORT` dari platform); deploy: Secret `DZECK_DEPLOY_TOKEN` |
| Tunnel | `deploy/tunnel/Dockerfile` | tidak perlu | Secret `DZECK_TUNNEL_TOKEN` |
| Deploy | `deploy/deploy/Dockerfile` | persisten ke `/data` | Secret `DZECK_DEPLOY_TOKEN` (atau `DZECK_DEPLOY_REGISTRY`) |

## 1. Hubungkan GitHub

1. Masuk <https://dashboard.runxbuild.com/overview>.
2. Hubungkan akun GitHub `dugongyete-ui` dan beri akses ke repo
   `dzeck` saja bila diminta memilih repo.

## 2. Layanan registry

1. Buat layanan baru → **Docker** (Service, bukan Static Website).
2. Repository: `dugongyete-ui/dzeck`, branch `main`.
3. **Root Directory: kosong / akar repo** (konteks build harus
   akar repo karena Dockerfile menyalin `bootstrap/` + `stdlib/`).
4. **Dockerfile Path: `deploy/registry/Dockerfile`**.
5. Build Command / Start Command: kosongkan (memakai `CMD`
   Dockerfile).
6. Environment variables:
   - `PORT` — jangan diisi manual; platform mengisinya dan
     registry membacanya (argumen CLI > `PORT` > 18090).
   - `DZECK_REGISTRY_DB=/data/registry.db` — sudah bawaan image,
     isi ulang hanya bila mount volume bukan `/data`.
7. **Volume persisten: pasang ke `/data`.** Tanpa ini SQLite
   (akun, token hash, paket) hilang setiap redeploy/restart.
8. Deploy. Sesudah hijau, buka URL layanan: `GET /` harus
   mengembalikan halaman Registry DZECK (browser) atau JSON
   `{"status":"ok",...}` (curl tanpa `Accept: text/html`).

## 3. Layanan playground

Sama seperti registry, bedanya:

- **Dockerfile Path: `deploy/playground/Dockerfile`**.
- Tanpa Secret deploy: playground saja, tanpa volume.
- Cek: `GET /healthz` → `{"ok": true, "deploy": "nonaktif"}`,
  lalu coba jalankan `println(6*7);` di editor → keluaran `42`.
- **Deploy gabungan (HostKB, tanpa aplikasi ketiga):** di
  aplikasi playground yang sudah ada tambahkan Secret
  `DZECK_DEPLOY_TOKEN` (atau `DZECK_DEPLOY_REGISTRY`),
  `DZECK_DEPLOY_SKEMA=https`, dan
  `DZECK_DEPLOY_URL_BASIS=https://<host-playground>`, volume ke
  `/data` bila ada, lalu redeploy aplikasi itu saja. Satu port
  publik melayani playground `/`, status `/deploy/status`, API
  `/api/deploy/*`, dan aplikasi `/a/<app-id>/`; klien memakai
  `DZECK_DEPLOY_SERVER=https://<host-playground>`. Port internal
  deploy (18096) jangan diekspos. Detail: `docs/DEPLOY.md`
  seksi gabungan playground.

## 4. Domain

1. Di tiap layanan, tambahkan custom domain, misalnya
   `registry.<domain>` dan `play.<domain>`.
2. Buat record DNS sesuai petunjuk dashboard (biasanya CNAME ke
   hostname layanan); sertifikat HTTPS diterbitkan platform.
3. Sesudah domain aktif, pengguna memakai:
   `pkg login-github https://registry.<domain>` — Client ID
   GitHub resmi sudah tertanam di `pkg`, tidak perlu env.

## 5. Catatan jujur

- Registry satu request berurutan; cukup untuk awal, bukan
  untuk trafik besar.
- Playground menjalankan kode pengguna di dalam container
  layanan itu; batas waktu/ukuran sudah ada di `server.py`.
  Jangan gabungkan playground satu container dengan registry/DB.
  Deploy gabungan ke playground memisahkan uid kode playground
  (10001) dari platform deploy + data/tokennya (10002), tetapi
  aplikasi terdeploy tetap kode tepercaya sendiri.
- Tier gratis dapat tidur/dibatasi; registry publik serius
  perlu layanan yang tidak tidur + volume persisten.
- Build image belum terverifikasi dengan Docker sungguhan di
  mesin pengembangan (Docker tidak tersedia di sana); langkah
  build yang sama (rantai DZECK dari bibit) dan runtime-nya
  sudah dibuktikan lokal: registry `PORT=18099` menjawab
  `GET /` 200 di `0.0.0.0`, playground `PORT=18098`
  `/healthz` ok dan `6*7=42`.

## 6. Layanan tunnel + deploy (HostKB/Docker)

Setting sama seperti registry/playground di HostKB:
repository `dugongyete-ui/dzeck` branch `main`, root
directory akar repo, tier Small Free, HTTP port = env
`PORT` yang sama.

- **dzeck-deploy** (tujuan: preview/hosting publik website
  DZECK seperti Vercel): Dockerfile path
  `deploy/deploy/Dockerfile`, HTTP port + `PORT=18096`,
  Secret `DZECK_DEPLOY_TOKEN=<token panjang acak>`,
  `DZECK_DEPLOY_SKEMA=https`. Cek `GET /status` →
  `{"ok":true,"layanan":"deploy-dzeck",...}`, lalu dari
  proyek lokal `DZECK_DEPLOY_SERVER=https://<host>`
  `DZECK_DEPLOY_TOKEN=<token> dzeck deploy --produksi`;
  aplikasi dibuka di `https://<host>/a/<app-id>/`.
  Volume ke `/data` bila platform menyediakan; tanpa
  volume persisten aplikasi hilang saat redeploy.
- **dzeck-tunnel**: Dockerfile path
  `deploy/tunnel/Dockerfile`, HTTP port + `PORT=18097`,
  Secret `DZECK_TUNNEL_TOKEN=<token panjang acak>`. Cek
  `GET /status` → `{"ok":true,"layanan":"tunnel-dzeck",...}`.
  **Batas jujur:** klien tunnel butuh TCP polos langsung
  ke port koordinasi; proxy HTTP/HTTPS HostKB menolaknya,
  jadi tunnel ujung-ke-ujung belum bisa lewat HostKB —
  layanan ini baru membuktikan server hidup. Untuk
  preview publik pakai dzeck-deploy di atas.

Kedua image belum terverifikasi Docker sungguhan (Docker
tidak tersedia di mesin pengembangan); tahap build
disimulasikan lokal persis dari subset berkas Dockerfile
(rantai DZECK dari bibit), kedua server dijalankan dengan
`PORT` + token dan `GET /status` menjawab 200, tanpa token
keduanya menolak start exit 1, dan deploy contoh chat ke
platform lokal lalu `GET /a/<app-id>/` menjawab 200.
