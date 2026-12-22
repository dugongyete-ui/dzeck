# Playground DZECK — image deploy (RunxBuild/Docker).
#
# Konteks build WAJIB akar repo (butuh bootstrap/):
#   docker build --platform=linux/amd64 \
#       -f deploy/playground/Dockerfile -t dzeck-playground .
#   docker run --rm -e PORT=8090 -p 8090:8090 dzeck-playground
#
# Di RunxBuild: Docker service terpisah dari registry, root
# directory = akar repo, Dockerfile path =
# deploy/playground/Dockerfile. Platform mengisi env PORT;
# server.py membacanya (argumen CLI > PORT > 8090) dan bind
# 0.0.0.0 (env HOST). Tidak butuh volume: playground stateless.
#
# Binary bibit bootstrap/ adalah Linux x86-64 glibc, jadi base
# image wajib glibc x86-64: python:*-slim (Debian) cocok,
# Alpine/musl dan arm64 TIDAK cocok.
FROM --platform=linux/amd64 python:3.12-slim

WORKDIR /app
COPY bootstrap/dzeckc-dzeck bootstrap/asm-dzeck bootstrap/link-dzeck \
     /app/bootstrap/
COPY playground/server.py playground/index.html /app/playground/

RUN chmod +x /app/bootstrap/dzeckc-dzeck /app/bootstrap/asm-dzeck \
             /app/bootstrap/link-dzeck \
 && useradd --create-home --uid 10001 dzeck \
 && chown -R dzeck:dzeck /app
USER dzeck

ENV DZECK_HOME=/app \
    PORT=8090 \
    HOST=0.0.0.0 \
    PYTHONUNBUFFERED=1
EXPOSE 8090

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD python3 -c "import os,urllib.request; urllib.request.urlopen('http://127.0.0.1:'+os.environ.get('PORT','8090')+'/healthz', timeout=2)"

CMD ["python3", "playground/server.py"]
