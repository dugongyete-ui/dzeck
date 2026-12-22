# Server koordinasi tunnel DZECK — image deploy (HostKB/Docker).
#
# Konteks build WAJIB akar repo (butuh bootstrap/ + stdlib/):
#   docker build --platform=linux/amd64 \
#       -f deploy/tunnel/Dockerfile -t dzeck-tunnel .
#   docker run --rm -e PORT=18097 -p 18097:18097 \
#       -e DZECK_TUNNEL_TOKEN=<token-panjang-acak> dzeck-tunnel
#
# Di HostKB: layanan Docker terpisah, root directory = akar
# repo, Dockerfile path = deploy/tunnel/Dockerfile, HTTP port
# = nilai PORT (mis. 18097) dan env PORT diisi sama. Env
# WAJIB sebagai Secret platform (JANGAN tulis nilainya di
# Dockerfile/repo): DZECK_TUNNEL_TOKEN (atau
# DZECK_TUNNEL_TOKENS=token1,token2). Tanpa token server
# menolak start (exit 1) — memang disengaja. Opsional:
# DZECK_TUNNEL_DOMAIN + DZECK_TUNNEL_SKEMA=https bila ada DNS
# wildcard + proxy TLS di depan; DZECK_TUNNEL_BATAS_BYTE.
# Tidak butuh volume: state tunnel di memori, restart =
# klien daftar ulang otomatis (reconnect).
#
# PENTING soal HostKB/proxy HTTP: satu port ini melayani
# TIGA hal — request publik HTTP, koneksi kontrol klien, dan
# koneksi data klien. Dua yang terakhir adalah TCP polos
# (baris "DZECK-TUNNEL/1 ..."), BUKAN HTTP. Platform yang
# hanya meneruskan HTTP/HTTPS (proxy HostKB) akan menolak
# koneksi kontrol klien, jadi tunnel TIDAK bisa dipakai
# ujung-ke-ujung lewat proxy HTTP saja: klien butuh akses
# TCP langsung ke port ini (host ber-IP publik / port TCP
# terbuka), atau protokol klien harus dibungkus WebSocket/
# TLS dulu (belum ada). Yang tetap jalan di balik proxy
# HTTP: GET / dan GET /status (healthcheck). Panduan +
# batas jujur: docs/TUNNEL.md.
#
# Binary bibit bootstrap/ adalah Linux x86-64 glibc, jadi
# base image wajib glibc x86-64 (Debian slim cocok;
# Alpine/arm64 tidak).

# --- Tahap build: rantai DZECK murni, tanpa cc/Rust -------------------
FROM --platform=linux/amd64 debian:bookworm-slim AS build
WORKDIR /src
COPY bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
     /src/bootstrap/
COPY stdlib/ /src/stdlib/
COPY tools/tunnel.dzeck /src/tools/tunnel.dzeck
COPY scripts/rantai-dzeck.sh /src/scripts/rantai-dzeck.sh
RUN chmod +x /src/bootstrap/dzeckc-dzeck /src/bootstrap/asm-dzeck \
             /src/bootstrap/link-dzeck \
 && DZECKC_DZECK=/src/bootstrap/dzeckc-dzeck \
    ASM_DZECK=/src/bootstrap/asm-dzeck \
    LINK_DZECK=/src/bootstrap/link-dzeck \
    sh scripts/rantai-dzeck.sh tools/tunnel.dzeck /src/tunnel

# --- Tahap runtime: glibc + curl (healthcheck) saja ------------------
# Server tunnel menaut libc/libm/libpthread/libdl saja;
# tidak ada dlopen SQLite/OpenSSL di jalur ini.
FROM --platform=linux/amd64 debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --uid 10001 dzeck
COPY --from=build /src/tunnel /usr/local/bin/dzeck-tunnel
USER dzeck
ENV PORT=18097
EXPOSE 18097
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD curl -fs "http://127.0.0.1:${PORT}/status" || exit 1
# "server" = server koordinasi; port dari env PORT
# (argumen --port menimpanya bila diberi).
CMD ["/usr/local/bin/dzeck-tunnel", "server"]
