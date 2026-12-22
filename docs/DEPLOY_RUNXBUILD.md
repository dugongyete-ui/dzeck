# Deploy Registry + Playground DZECK di RunxBuild

Dua layanan Docker terpisah dari repo yang sama
(`dugongyete-ui/dzeck`). Keduanya membaca env `PORT` yang diisi
platform dan bind `0.0.0.0`. Image wajib Linux x86-64 glibc
(binary bibit `bootstrap/`), Dockerfile sudah mengunci
`--platform=linux/amd64`.

| Layanan | Dockerfile | Volume | Env wajib |
|---|---|---|---|
| Registry | `deploy/registry/Dockerfile` | persisten ke `/data` | — (`PORT` dari platform) |
| Playground | `deploy/playground/Dockerfile` | tidak perlu | — (`PORT` dari platform) |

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
- Tanpa volume (stateless).
- Cek: `GET /healthz` → `{"ok": true}`, lalu coba jalankan
  `println(6*7);` di editor → keluaran `42`.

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
  layanan itu; batas waktu/ukuran sudah ada di `server.py`,
  tetapi jangan gabungkan playground satu container dengan
  registry/DB.
- Tier gratis dapat tidur/dibatasi; registry publik serius
  perlu layanan yang tidak tidur + volume persisten.
- Build image belum terverifikasi dengan Docker sungguhan di
  mesin pengembangan (Docker tidak tersedia di sana); langkah
  build yang sama (rantai DZECK dari bibit) dan runtime-nya
  sudah dibuktikan lokal: registry `PORT=18099` menjawab
  `GET /` 200 di `0.0.0.0`, playground `PORT=18098`
  `/healthz` ok dan `6*7=42`.
