# Registry DZECK — image deploy (RunxBuild/Docker).
#
# Konteks build WAJIB akar repo (butuh bootstrap/ + stdlib/):
#   docker build --platform=linux/amd64 \
#       -f deploy/registry/Dockerfile -t dzeck-registry .
#   docker run --rm -e PORT=18090 -p 18090:18090 \
#       -v dzeck-registry-data:/data dzeck-registry
#
# Di RunxBuild: Docker service, root directory = akar repo,
# Dockerfile path = deploy/registry/Dockerfile. Platform mengisi
# env PORT; registry membacanya (argumen CLI > PORT > 18090) dan
# bind 0.0.0.0. Pasang volume persisten ke /data supaya SQLite
# (akun/paket) tidak hilang saat redeploy.
#
# Backup/restore: set env DZECK_REGISTRY_ADMIN_TOKEN (token
# panjang acak, rahasia platform; JANGAN tulis nilainya di
# Dockerfile/repo) untuk mengaktifkan GET /admin/backup dan
# POST /admin/restore. Tanpa env itu endpoint admin nonaktif
# (404). Ambil backup berkala dari luar container (cron +
# curl -H "Authorization: Bearer <token>" .../admin/backup)
# dan restore sesudah redeploy bila volume tidak persisten;
# panduan lengkap di docs/EKOSISTEM.md. Token admin bisa
# menimpa seluruh basis data lewat restore: hanya lewat
# https dan jangan pernah dicetak ke log.
#
# Binary bibit bootstrap/ adalah Linux x86-64 glibc, jadi base
# image wajib glibc x86-64 (Debian slim cocok; Alpine/arm64 tidak).

# --- Tahap build: rantai DZECK murni, tanpa cc/Rust -------------------
FROM --platform=linux/amd64 debian:bookworm-slim AS build
WORKDIR /src
COPY bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
     /src/bootstrap/
COPY stdlib/ /src/stdlib/
COPY examples/registry.dzeck /src/examples/registry.dzeck
COPY scripts/rantai-dzeck.sh /src/scripts/rantai-dzeck.sh
RUN chmod +x /src/bootstrap/dzeckc-dzeck /src/bootstrap/asm-dzeck \
             /src/bootstrap/link-dzeck \
 && DZECKC_DZECK=/src/bootstrap/dzeckc-dzeck \
    ASM_DZECK=/src/bootstrap/asm-dzeck \
    LINK_DZECK=/src/bootstrap/link-dzeck \
    sh scripts/rantai-dzeck.sh examples/registry.dzeck /src/registry

# --- Tahap runtime: glibc + libsqlite3 + libssl saja -----------------
# Registry menaut libc/libm/libpthread/libdl; SQLite dan OpenSSL
# (verifikasi token GitHub + https) dimuat dlopen saat runtime.
FROM --platform=linux/amd64 debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        libsqlite3-0 libssl3 ca-certificates curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --uid 10001 dzeck \
 && mkdir -p /data && chown dzeck:dzeck /data
COPY --from=build /src/registry /usr/local/bin/dzeck-registry
USER dzeck
WORKDIR /data
ENV PORT=18090 \
    DZECK_REGISTRY_DB=/data/registry.db
EXPOSE 18090
VOLUME ["/data"]
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD curl -fs "http://127.0.0.1:${PORT}/" || exit 1
CMD ["/usr/local/bin/dzeck-registry"]
