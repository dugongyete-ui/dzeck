# Playground DZECK — image deploy.
#
# PENTING: konteks build harus AKAR REPO (bukan playground/), karena
# image butuh binary bibit di bootstrap/:
#
#   docker build --platform=linux/amd64 -f playground/Dockerfile \
#       -t dzeck-playground .
#   docker run --rm -p 8090:8090 dzeck-playground
#
# Binary bootstrap/ adalah Linux x86-64 glibc (interpreter
# /lib64/ld-linux-x86-64.so.2), jadi base image wajib glibc x86-64:
# python:*-slim (Debian) cocok, Alpine/musl dan arm64 TIDAK cocok.
FROM --platform=linux/amd64 python:3.12-slim

WORKDIR /app

# Hanya yang dibutuhkan server: rantai DZECK + playground.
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
    PYTHONUNBUFFERED=1
EXPOSE 8090

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD python3 -c "import os,urllib.request; urllib.request.urlopen('http://127.0.0.1:'+os.environ.get('PORT','8090')+'/healthz', timeout=2)"

CMD ["python3", "playground/server.py"]
