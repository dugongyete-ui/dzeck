# Playground DZECK + platform deploy — SATU aplikasi, SATU port.
#
# Konteks build WAJIB akar repo (butuh bootstrap/ + stdlib/):
#   docker build --platform=linux/amd64 \
#       -f deploy/playground/Dockerfile -t dzeck-playground .
#   docker run --rm -e PORT=8090 -p 8090:8090 \
#       -e DZECK_DEPLOY_TOKEN=<token-operator> \
#       -v dzeck-deploy-data:/data dzeck-playground
#
# Di HostKB: pakai aplikasi playground yang SUDAH ADA (tidak
# perlu aplikasi ketiga): root directory = akar repo, Dockerfile
# path = deploy/playground/Dockerfile, HTTP port = env PORT yang
# sama seperti sekarang. Tambahkan Secret DZECK_DEPLOY_TOKEN
# (atau DZECK_DEPLOY_REGISTRY=https://<registry>) +
# DZECK_DEPLOY_SKEMA=https, lalu redeploy aplikasi itu saja.
# Routing satu port publik:
#   /                editor playground
#   /run, /healthz   playground
#   /deploy/status   status platform deploy
#   /api/deploy/*    API deploy (klien: DZECK_DEPLOY_SERVER=
#                    https://<host-playground>)
#   /a/<app-id>/...  aplikasi terdeploy
# Platform deploy jalan internal di DZECK_DEPLOY_INTERNAL_PORT
# (18096) — JANGAN ekspos port itu ke publik.
# Tanpa Secret deploy, image ini playground saja seperti dulu
# (/deploy/status membalas 503 + alasan).
#
# Volume persisten ke /data untuk data deploy (binary rilis +
# metadata aplikasi, dihidupkan lagi saat restart). Tanpa volume
# persisten aplikasi hilang setiap redeploy (volume HostKB belum
# terbukti persisten; registry pernah kehilangan DB).
#
# Keamanan: server.py jalan root HANYA sebagai supervisor;
# kode playground diturunkan ke uid 10001, platform deploy +
# aplikasinya ke uid 10002, /data 0700 milik uid deploy — kode
# playground tidak bisa membaca token/data deploy. Tetap bukan
# sandbox: aplikasi terdeploy kode tepercaya sendiri saja.
#
# Binary bibit bootstrap/ Linux x86-64 glibc: base image wajib
# glibc x86-64 (Debian slim cocok; Alpine/arm64 tidak).

# --- Tahap build: platform deploy, rantai DZECK murni ------------
FROM --platform=linux/amd64 debian:bookworm-slim AS build
WORKDIR /src
COPY bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
     /src/bootstrap/
COPY stdlib/ /src/stdlib/
COPY tools/deploy.dzeck /src/tools/deploy.dzeck
COPY scripts/rantai-dzeck.sh /src/scripts/rantai-dzeck.sh
RUN chmod +x /src/bootstrap/dzeckc-dzeck /src/bootstrap/asm-dzeck \
             /src/bootstrap/link-dzeck \
 && DZECKC_DZECK=/src/bootstrap/dzeckc-dzeck \
    ASM_DZECK=/src/bootstrap/asm-dzeck \
    LINK_DZECK=/src/bootstrap/link-dzeck \
    sh scripts/rantai-dzeck.sh tools/deploy.dzeck /src/deploy

# --- Tahap runtime: playground + deploy --------------------------
FROM --platform=linux/amd64 python:3.12-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        libsqlite3-0 libssl3 ca-certificates \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --uid 10001 dzeck \
 && useradd --create-home --uid 10002 dzeck-deploy \
 && mkdir -p /data && chown dzeck-deploy:dzeck-deploy /data \
 && chmod 700 /data
WORKDIR /app
COPY bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
     /app/bootstrap/
COPY playground/server.py playground/index.html /app/playground/
COPY --from=build /src/deploy /usr/local/bin/dzeck-deploy
RUN chmod +x /app/bootstrap/dzeckc-dzeck /app/bootstrap/asm-dzeck \
             /app/bootstrap/link-dzeck /usr/local/bin/dzeck-deploy
# Tanpa USER: supervisor root menurunkan anak ke uid playground/
# deploy (lihat server.py). Jangan jalankan dengan --user lain
# bila pemisahan uid itu dibutuhkan.
ENV DZECK_HOME=/app \
    PORT=8090 \
    HOST=0.0.0.0 \
    PYTHONUNBUFFERED=1 \
    DZECK_DEPLOY_BIN=/usr/local/bin/dzeck-deploy \
    DZECK_DEPLOY_INTERNAL_PORT=18096 \
    DZECK_DEPLOY_DATA=/data \
    DZECK_PLAYGROUND_UID=10001 \
    DZECK_DEPLOY_UID=10002
EXPOSE 8090
VOLUME ["/data"]
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD python3 -c "import os,urllib.request; urllib.request.urlopen('http://127.0.0.1:'+os.environ.get('PORT','8090')+'/healthz', timeout=2)"
CMD ["python3", "playground/server.py"]
