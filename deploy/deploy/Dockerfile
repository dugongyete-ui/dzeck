# Platform deploy DZECK — image deploy (HostKB/Docker).
#
# Konteks build WAJIB akar repo (butuh bootstrap/ + stdlib/):
#   docker build --platform=linux/amd64 \
#       -f deploy/deploy/Dockerfile -t dzeck-deploy .
#   docker run --rm -e PORT=18096 -p 18096:18096 \
#       -e DZECK_DEPLOY_TOKEN=<token-operator> \
#       -v dzeck-deploy-data:/data dzeck-deploy
#
# Di HostKB: layanan Docker terpisah, root directory = akar
# repo, Dockerfile path = deploy/deploy/Dockerfile, HTTP port
# = nilai PORT (mis. 18096) dan env PORT diisi sama. Semua
# lalu lintas platform + aplikasi lewat SATU port HTTP ini:
# API /api/deploy/*, /status, dan aplikasi terdeploy
# diproksi platform dari port internal (19000+) ke path
# /a/<app-id>/... (atau Host <app>.<domain> bila DNS
# wildcard ada). Itu cocok dengan proxy HTTP/HTTPS HostKB:
# sesudah layanan hidup, dari proyek lokal:
#   DZECK_DEPLOY_SERVER=https://<host-layanan> \
#   DZECK_DEPLOY_TOKEN=<token> dzeck deploy --produksi
# lalu aplikasi dibuka di https://<host-layanan>/a/<app-id>/
# (URL subdomain tercetak hanya benar bila
# DZECK_DEPLOY_DOMAIN + DNS wildcard + TLS diatur).
#
# Env WAJIB salah satu, sebagai Secret platform (JANGAN
# tulis nilainya di Dockerfile/repo):
#   DZECK_DEPLOY_TOKEN / DZECK_DEPLOY_TOKENS=token1,token2
#   DZECK_DEPLOY_REGISTRY=https://<registry> (validasi token
#       pkg login-github ke registry itu)
# Opsional: DZECK_DEPLOY_DOMAIN, DZECK_DEPLOY_SKEMA=https
# (di belakang proxy TLS HostKB), DZECK_DEPLOY_KUNCI
# (enkripsi env aplikasi di disk), DZECK_DEPLOY_PORT_AWAL.
# Tanpa autentikasi platform menolak start (exit 1).
#
# Volume persisten ke /data WAJIB untuk produksi: binary
# rilis + metadata aplikasi disimpan di sana dan dihidupkan
# lagi saat platform restart. Tanpa volume persisten semua
# aplikasi hilang setiap redeploy (terbukti pada registry
# HostKB; volume di sana belum terbukti persisten).
#
# Keamanan: aplikasi terdeploy berjalan sebagai pengguna
# yang sama di container ini TANPA isolasi — hanya untuk
# kode tepercaya sendiri, bukan multi-tenant publik.
# Panduan + batas jujur: docs/DEPLOY.md.
#
# Binary bibit bootstrap/ adalah Linux x86-64 glibc, jadi
# base image wajib glibc x86-64 (Debian slim cocok;
# Alpine/arm64 tidak). Aplikasi hasil deploy juga binary
# Linux x86-64 glibc.

# --- Tahap build: rantai DZECK murni, tanpa cc/Rust -------------------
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

# --- Tahap runtime: glibc + libssl/sqlite + curl ---------------------
# Platform menaut libc/libm/libpthread/libdl; OpenSSL
# (validasi token registry + https aplikasi) dan SQLite
# (aplikasi terdeploy) dimuat dlopen saat runtime.
FROM --platform=linux/amd64 debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        libsqlite3-0 libssl3 ca-certificates curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --uid 10001 dzeck \
 && mkdir -p /data && chown dzeck:dzeck /data
COPY --from=build /src/deploy /usr/local/bin/dzeck-deploy
USER dzeck
WORKDIR /data
ENV PORT=18096 \
    DZECK_DEPLOY_DATA=/data
EXPOSE 18096
VOLUME ["/data"]
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD curl -fs "http://127.0.0.1:${PORT}/status" || exit 1
# "server" = platform deploy; port dari env PORT, data
# dari DZECK_DEPLOY_DATA (argumen --port/--data menimpa).
CMD ["/usr/local/bin/dzeck-deploy", "server", "--data", "/data"]
