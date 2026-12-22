#!/bin/sh
# Tes batch media DZECK 2: stdlib/wav.dzeck (PCM 8/16/24/32,
# float 32/64, extensible 24-in-32, RIFX, chunk asing),
# stdlib/pdf.dzeck (penulis PDF: teks WinAnsi, bentuk,
# gambar RGB/JPEG, metadata UTF-16BE, xref), stdlib/
# jpeg.dzeck (decoder baseline: abu, 4:4:4/4:2:2/4:2:0,
# restart, CMYK, ukuran ganjil; progresif ditolak jelas),
# stdlib/grafem.dzeck (klaster grafem UAX #29 subset).
#
# Dua arah lawan Python (stdlib saja saat tes jalan):
# fixture WAV dibuat Python wave/struct dibaca DZECK dan
# keluaran DZECK dibaca Python; fixture JPEG tertanam
# base64 (dibuat PIL saat tes ditulis) didekode DZECK dan
# pikselnya dibandingkan jumlah/sampel hasil PIL; PDF
# keluaran DZECK diurai Python (xref, stream FlateDecode,
# metadata) dan bila ada pdfinfo/pdftotext/pdfimages
# diverifikasi juga dengan alat itu.
#
# Semua dibangun lewat rantai DZECK tanpa cc dari bibit
# bootstrap/ (generasi-1 mengompilasi probe + contoh).
# Keluar non-nol bila ada satu pun yang gagal.
set -u

cd "$(dirname "$0")/.." || exit 1
AKAR="$(pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

LULUS=0
TOTAL=0
catat() {
    TOTAL=$((TOTAL + 1))
    if [ "$2" -eq 0 ]; then
        LULUS=$((LULUS + 1))
        echo "LULUS: $1"
    else
        echo "GAGAL: $1"
    fi
}
ada() {
    grep -qxF "$2" "$1"
}
ada_sub() {
    grep -qF "$2" "$1"
}

GEN1="$TMP/gen1"
mkdir -p "$GEN1" "$TMP/run" "$TMP/data" "$TMP/out"
DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    sh scripts/rantai-dzeck.sh selfhost/dzeckc.dzeck \
    "$GEN1/dzeckc-dzeck" >"$TMP/gen1.log" 2>&1
catat "bibit bootstrap membangun compiler generasi-1" $?
cp bootstrap/asm-dzeck bootstrap/link-dzeck "$GEN1/"
chmod +x "$GEN1/asm-dzeck" "$GEN1/link-dzeck"

rantai() {
    DZECKC_DZECK="$GEN1/dzeckc-dzeck" ASM_DZECK="$GEN1/asm-dzeck" \
    LINK_DZECK="$GEN1/link-dzeck" DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

# --- Fixture dari Python -------------------------------------
python3 - "$TMP/data" <<'EOF_FIXTURE'
import base64, struct, sys, wave, os
d = sys.argv[1]

# JPEG tertanam (dibuat PIL; nilai harapan piksel PIL di
# pemeriksaan keluaran di bawah).
JPEG = {'halus444': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/2wBDAQMDAwQDBAgEBAgQCwkLEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBD/wAARCAAwAEADAREAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD81LLQunyfpURqGeEx3mb9loXT5P0reNQ+nwmO8zestC6fJW8ah9PhMd5m/ZaF0+St41D6jCY7zN6y0Lp8lbRqH0+Ex3mb1loXT5P0rojUPp8JjvM37LQunyVvGofT4THeZvWWhdPkreNQ+nwmO8z5ustC6fJXwEah/l7hMd5m9ZaF0+St41D6fCY7zN+y0Lp8lbxqH0+Ex3mb1loXT5K3jUPqMJjvM3rLQunyVvGofT4THeZv2WhdPkraNQ+nwmO8zestC6fJW8ah9PhMd5m/ZaF0+SuiNQ+nwmO8z5tstC6fJXwEah/l7hMd5m/ZaF0+T9K3jUPp8JjvM3rLQunyfpW8ah9PhMd5m/ZaF0+St41D6fCY7zN6y0Lp8lbxqH1GEx3mb1loXT5K3jUPp8JjvM37LQunyfpW0ah9PhMd5m9ZaF0+St41D6fCY7zPm6y0Lp8lfAxqH+XuEx3mb1loXT5K3jUPp8JjvM37LQunyVvGofT4THeZvWWhdPkreNQ+nwmO8zestC6fJW8ah9PhMd5m/ZaF0+St41D6jCY7zN6y0Lp8lbxqH0+Ex3mb9loXT5K2jUPp8JjvM+bbLQunyV8DGof5e4THeZv2WhdPkreNQ+nwmO8zestC6fJ+lbxqH0+Ex3mb9loXT5P0raNQ+nwmO8zestC6fJW8ah9PhMd5m9ZaF0+SuiNQ+owmO8zfstC6fJW8ah9PhMd5m9ZaF0+T9K3jUPp8JjvM+brLQunyfpXwEah/l5hMd5m9ZaF0+St41D6jCY437LQunyVvGofT4THeZvWWhdPkreNQ+nwmO8zestC6fJW8ah9PhMd5m/ZaF0+Sto1D6fCY7zN6y0Lp8lbxqH1GEx3mb9loXT5K6I1D6fCY7zP/2Q==', 'halus420': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/2wBDAQMDAwQDBAgEBAgQCwkLEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBD/wAARCAAwAEADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD81LLQunyfpW/ZaF0+T9K6Wy0Lp8lb1loXT5Kwp4g58pzvbU5qy0Lp8lb9loXT5K6Wy0Lp8lb1loXT5K7qeIP07Kc721OastC6fJW9ZaF0+T9K6Wy0Lp8lb9loXT5K7qeIP07Kc721OastC6fJW9ZaF0+SulstC6fJW/ZaF0+Su6niD9PynO9tT5tstC6fJW/ZaF0+T9K6Wy0Lp8lb1loXT5K/OaeIP8s8pzvbU5qy0Lp8n6Vv2WhdPkrpbLQunyVvWWhdPkrup4g/T8pzvbU5qy0Lp8lb1loXT5K6Wy0Lp8lb9loXT5K7qeIP07Kc721OastC6fJ+lb1loXT5K6Wy0Lp8lb9loXT5K7qeIP0/Kc721Pm2y0Lp8lb9loXT5K6Wy0Lp8n6VvWWhdPkr85p4g/yzynO9tTmrLQunyfpW/ZaF0+T9K6Wy0Lp8lb1loXT5K7qeIP07Kc721OastC6fJW9ZaF0+SulstC6fJW/ZaF0+Su6niD9PynO9tTmrLQunyVvWWhdPk/SulstC6fJW/ZaF0+Su6niD9OynO9tT/9k=', 'halus422': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/2wBDAQMDAwQDBAgEBAgQCwkLEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBD/wAARCAAwAEADASEAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD81LLQunyfpW/ZaF0+T9KKdQ9DKcdtqb1loXT5K37LQunyV3U6h+nZTjttTestC6fJW9ZaF0+T9K7qdQ/Tspx22pv2WhdPkrestC6fJXdTqH6flOO21Pm6y0Lp8lb1loXT5K+Hp1D/ADkynHbam/ZaF0+St6y0Lp8ld1Oofp2U47bU3rLQunyVv2WhdPkrup1D9OynHbam9ZaF0+St+y0Lp8ld1Oofp+U47bU+bbLQunyVv2WhdPk/Svh6dQ/zjynHbam9ZaF0+T9K37LQunyV3U6h+n5TjttTestC6fJW9ZaF0+Su6nUP07Kcdtqb9loXT5P0restC6fJXdTqH6flOO21Pm6y0Lp8lb1loXT5K+Ip1D/OPKcdtqb9loXT5K3rLQunyV206h+n5TjttTestC6fJW/ZaF0+Su6nUP07Kcdsb1loXT5K37LQunyV3U6h+nZTjttT5tstC6fJW/ZaF0+Svh6dQ/zkynHbam9ZaF0+T9K37LQunyfpXdTqH6flOO21N6y0Lp8lb1loXT5K7qdQ/Tspx22pv2WhdPkrestC6fJ+ld1Oofp2U47bU+brLQunyfpW9ZaF0+Svh6dQ/wA5Mpx22pv2WhdPkrestC6fJXdTqH6dlOO21N6y0Lp8lb9loXT5K7qdQ/T8px22pvWWhdPkrfstC6fJXdTqH6dlOO21P//Z', 'restart': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/2wBDAQMDAwQDBAgEBAgQCwkLEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBD/wAARCAAwAEADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/90ABAAD/9oADAMBAAIRAxEAPwD81LLQunyfpW/ZaF0+T9K6Wy0Lp8lb1loXT5Kwp4g58pzvbU5qy0Lp8lb9loXT5K6Wy0Lp8lb1loXT5K7qeIP07Kc721OastC6fJW9ZaF0+T9K6Wy0Lp8lb9loXT5K7qeIP07Kc721P//Q8LstC6fJW9ZaF0+SulstC6fJW/ZaF0+Svo6eIP7jynO9tT5tstC6fJW/ZaF0+T9K6Wy0Lp8lb1loXT5K/OaeIP8ALPKc721OastC6fJ+lb9loXT5K6Wy0Lp8lb1loXT5K7qeIP0/Kc721P/R5Wy0Lp8lb1loXT5K6Wy0Lp8lb9loXT5Kwp4g+0ynO9tTmrLQunyfpW9ZaF0+SulstC6fJW/ZaF0+Su6niD9PynO9tT5tstC6fJW/ZaF0+SulstC6fJ+lb1loXT5K/OaeIP8ALPKc721P/9LoLLQunyfpW/ZaF0+T9K6Wy0Lp8lb1loXT5K+Op4g/BMpzvbU5qy0Lp8lb1loXT5K6Wy0Lp8lb9loXT5K7qeIP0/Kc721OastC6fJW9ZaF0+T9K6Wy0Lp8lb9loXT5K7qeIP07Kc721P/Z', 'abu': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/wAALCAAwAEABAREA/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/9oACAEBAAA/APzUstC6fJ+lb9loXT5P0restC6fJW/ZaF0+St6y0Lp8lb1loXT5P0rfstC6fJW9ZaF0+Svm6y0Lp8lb1loXT5K37LQunyVvWWhdPkrestC6fJW/ZaF0+St6y0Lp8lb9loXT5K+bbLQunyVv2WhdPk/St6y0Lp8n6Vv2WhdPkrestC6fJW9ZaF0+St+y0Lp8n6VvWWhdPkr5ustC6fJW9ZaF0+St+y0Lp8lb1loXT5K3rLQunyVv2WhdPkrestC6fJW/ZaF0+Svm2y0Lp8lb9loXT5K3rLQunyfpW/ZaF0+T9K3rLQunyVvWWhdPkrfstC6fJW9ZaF0+T9K+brLQunyfpW9ZaF0+St+y0Lp8lb1loXT5K3rLQunyVv2WhdPkrestC6fJW/ZaF0+Sv//Z', 'progresif': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgICAgMCAgIDAwMDBAYEBAQEBAgGBgUGCQgKCgkICQkKDA8MCgsOCwkJDRENDg8QEBEQCgwSExIQEw8QEBD/2wBDAQMDAwQDBAgEBAgQCwkLEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBD/wgARCAAwAEADASIAAhEBAxEB/8QAFwABAQEBAAAAAAAAAAAAAAAABQQHCP/EABYBAQEBAAAAAAAAAAAAAAAAAAMGCP/aAAwDAQACEAMQAAAB5pQSvMzb073pzL073pzb0kHp82vTvnMsmIJXvUG3pIPTmXp3vT5sglfOZZNvTvenMvTveoNvSQen/8QAFhAAAwAAAAAAAAAAAAAAAAAAAAID/9oACAEBAAEFAkgJASAkBICQEgJASAkBICQEgJASAkBICQEgJASAkBICQEgJASAkBICQEgJASAkBICQEgJASAkBICQEgJASAkBICQP/EABURAQEAAAAAAAAAAAAAAAAAAAQA/9oACAEDAQE/ASNiNiNiNiNiNiNiNiNiNiNiNv/EABYRAAMAAAAAAAAAAAAAAAAAAAACA//aAAgBAgEBPwFaC0FoLQWgtBaC0FoLQWgtD//EABQQAQAAAAAAAAAAAAAAAAAAAFD/2gAIAQEABj8CQ//EABUQAQEAAAAAAAAAAAAAAAAAAABh/9oACAEBAAE/IYIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIP/aAAwDAQACAAMAAAAQuS2LTuK3vT2K/8QAFhEAAwAAAAAAAAAAAAAAAAAAACEx/9oACAEDAQE/EIsiyLIsiyLIsiyLIsiyLP/EABQRAQAAAAAAAAAAAAAAAAAAADD/2gAIAQIBAT8QQAAAD//EABYQAQEBAAAAAAAAAAAAAAAAAAAxwf/aAAgBAQABPxCeU8ps2bPKbNmzZs2bNmzZs8p5TZs2eU2bNmzZs2bNmzZ5TymzZs8p5TZs2bNmzf/Z', 'solid': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAIBAQEBAQIBAQECAgICAgQDAgICAgUEBAMEBgUGBgYFBgYGBwkIBgcJBwYGCAsICQoKCgoKBggLDAsKDAkKCgr/2wBDAQICAgICAgUDAwUKBwYHCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgr/wAARCAAQABADAREAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD5Pr4c/wBTAoAKACgD/9k=', 'cmyk': '/9j/7gAOQWRvYmUAZAAAAAAA/9sAQwADAgICAgIDAgICAwMDAwQGBAQEBAQIBgYFBgkICgoJCAkJCgwPDAoLDgsJCQ0RDQ4PEBAREAoMEhMSEBMPEBAQ/8AAFAgADgAUBEMRAE0RAFkRAEsRAP/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/aAA4EQwBNAFkASwAAPwD9U6ZX5VV+gdFFFFFFFFFFFFFFFFFFFFf/2Q==', 'ganjil420': '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAMCAgMCAgMDAwMEAwMEBQgFBQQEBQoHBwYIDAoMDAsKCwsNDhIQDQ4RDgsLEBYQERMUFRUVDA8XGBYUGBIUFRT/2wBDAQMEBAUEBQkFBQkUDQsNFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBQUFBT/wAARCAALAA0DASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD5w8Cfs8f6v/Rf/Ha998N/s8/6AP8ARvT+GvdPAuhaf+7/ANFj/KvffDmhWH2Af6LH27V8/HHTOHw38R8f7Fb7H//Z'}
for nama, b64 in JPEG.items():
    open(os.path.join(d, nama + '.jpg'), 'wb').write(
        base64.b64decode(b64))

def riff(chunks, rifx=False):
    isi = b'WAVE' + b''.join(chunks)
    return (b'RIFX' if rifx else b'RIFF') + struct.pack(
        '>I' if rifx else '<I', len(isi)) + isi

def chunk(nama, isi, rifx=False):
    pad = b'\x00' if len(isi) % 2 else b''
    return nama + struct.pack('>I' if rifx else '<I',
                              len(isi)) + isi + pad

def fmt(format_, kanal, laju, bit, rifx=False, extra=b''):
    e = '>' if rifx else '<'
    container = (bit + 7) // 8
    return chunk(b'fmt ', struct.pack(
        e + 'HHIIHH', format_, kanal, laju,
        laju * kanal * container, kanal * container, bit)
        + extra, rifx)

# PCM16 stereo lewat modul wave Python.
with wave.open(os.path.join(d, 'pcm16.wav'), 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(22050)
    w.writeframes(struct.pack('<6h', 0, 1000, -32768, 32767,
                              12345, -12345))
# Float32/64 mono.
open(os.path.join(d, 'float32.wav'), 'wb').write(riff([
    fmt(3, 1, 48000, 32),
    chunk(b'data', struct.pack('<4f', 0.5, -0.25, 1.0, -1.0))]))
open(os.path.join(d, 'float64.wav'), 'wb').write(riff([
    fmt(3, 1, 48000, 64),
    chunk(b'data', struct.pack('<2d', 0.1, -0.2))]))
# PCM 8/24/32 ekstrem.
open(os.path.join(d, 'pcm8.wav'), 'wb').write(riff([
    fmt(1, 1, 8000, 8), chunk(b'data', bytes([0, 128, 255]))]))
open(os.path.join(d, 'pcm24.wav'), 'wb').write(riff([
    fmt(1, 1, 44100, 24),
    chunk(b'data', b'\x00\x00\x80\xff\xff\x7f\x56\x34\x12')]))
open(os.path.join(d, 'pcm32.wav'), 'wb').write(riff([
    fmt(1, 1, 44100, 32),
    chunk(b'data', struct.pack('<2i', -2147483648, 2147483647))]))
# Extensible 24-in-32 stereo.
guid = struct.pack('<I', 1) + bytes(
    [0, 0, 16, 0, 128, 0, 0, 170, 0, 56, 155, 113])
extra = struct.pack('<HHI', 22, 24, 0x3) + guid
fmt_ext = chunk(b'fmt ', struct.pack(
    '<HHIIHH', 0xFFFE, 2, 44100, 44100 * 8, 8, 32) + extra)
sampel = struct.pack('<2i', 0x123456 << 8, -8388608 << 8)
open(os.path.join(d, 'extensible.wav'), 'wb').write(
    riff([fmt_ext, chunk(b'data', sampel)]))
# RIFX big-endian PCM16.
open(os.path.join(d, 'rifx.wav'), 'wb').write(riff([
    fmt(1, 1, 16000, 16, rifx=True),
    chunk(b'data', struct.pack('>2h', 1000, -1000), True)],
    rifx=True))
# Chunk asing ganjil + fact di antara fmt dan data.
open(os.path.join(d, 'list.wav'), 'wb').write(riff([
    fmt(1, 1, 8000, 16),
    chunk(b'LIST', b'INFOabc'),
    chunk(b'fact', struct.pack('<I', 2)),
    chunk(b'data', struct.pack('<2h', 111, -222))]))
# Data sebelum fmt.
open(os.path.join(d, 'data_dulu.wav'), 'wb').write(riff([
    chunk(b'data', struct.pack('<2h', 7, -7)),
    fmt(1, 1, 8000, 16)]))
# mu-law: harus ditolak jelas.
open(os.path.join(d, 'mulaw.wav'), 'wb').write(riff([
    fmt(7, 1, 8000, 8), chunk(b'data', b'\xff\x7f')]))
# Data terpotong: mengaku 100 byte, isi 2.
open(os.path.join(d, 'rusak.wav'), 'wb').write(
    b'RIFF' + struct.pack('<I', 100) + b'WAVE'
    + fmt(1, 1, 8000, 16) + b'data'
    + struct.pack('<I', 100) + b'\x01\x00')
print('fixture ok')
EOF_FIXTURE
catat "fixture WAV/JPEG Python dibuat" $?

# --- Probe DZECK ----------------------------------------------
cat >"$TMP/probe.dzeck" <<'EOF_PROBE'
use stdlib::bytes;
use stdlib::grafem;
use stdlib::jpeg;
use stdlib::pdf;
use stdlib::png;
use stdlib::wav;

fn bt(b: bool) -> String {
    if b { return "true"; }
    return "false";
}

fn cek_wav(dir: String, nama: String) {
    let h: wav::HasilAudio = wav::baca_berkas(
        dir.clone() + "/" + nama.clone() + ".wav");
    if h.galat != "" {
        println(nama + ".galat=" + h.galat.clone());
        return;
    }
    println(nama.clone() + "=" + to_string(h.audio.laju) + "/"
        + to_string(h.audio.kanal) + "/"
        + to_string(h.audio.bit) + "/"
        + to_string(h.audio.format) + "/"
        + to_string(h.audio.jumlah_frame()));
    let mut i: i64 = 0;
    let mut daftar: String = "";
    while i < h.audio.jumlah_frame() * h.audio.kanal {
        if i > 0 { daftar.push_str(","); }
        if h.audio.format == 3 {
            let f: i64 = i / h.audio.kanal;
            let k: i64 = i % h.audio.kanal;
            daftar.push_str(to_string(
                h.audio.nilai_pecahan(f, k)));
        } else {
            daftar.push_str(to_string(h.audio.sampel[i]));
        }
        i = i + 1;
    }
    println(nama + ".sampel=" + daftar);
}

fn main() {
    let argumen: Vec<String> = args();
    let dir: String = argumen[1].clone();
    let out: String = argumen[2].clone();

    // WAV: baca fixture Python.
    cek_wav(dir.clone(), "pcm16");
    cek_wav(dir.clone(), "float32");
    cek_wav(dir.clone(), "float64");
    cek_wav(dir.clone(), "pcm8");
    cek_wav(dir.clone(), "pcm24");
    cek_wav(dir.clone(), "pcm32");
    cek_wav(dir.clone(), "extensible");
    cek_wav(dir.clone(), "rifx");
    cek_wav(dir.clone(), "list");
    cek_wav(dir.clone(), "data_dulu");
    cek_wav(dir.clone(), "mulaw");
    cek_wav(dir.clone(), "rusak");

    // WAV: round-trip internal ekstrem + tulis untuk Python.
    let s16: Vec<i64> = [0, 32767, 0 - 32768, 12345];
    let a16: wav::Audio = wav::buat_pcm(22050, 2, 16, &s16);
    let h16: bytes::Hasil = wav::buat(&a16);
    h16.data.tulis_ke_berkas(out.clone() + "/pcm16-dz.wav");
    let b16: wav::HasilAudio = wav::baca(&h16.data);
    println("rt16=" + bt(b16.audio.sampel[1] == 32767
        && b16.audio.sampel[2] == 0 - 32768));
    let s24: Vec<i64> = [8388607, 0 - 8388608];
    let a24: wav::Audio = wav::buat_pcm(44100, 1, 24, &s24);
    let h24: bytes::Hasil = wav::buat(&a24);
    let b24: wav::HasilAudio = wav::baca(&h24.data);
    println("rt24=" + bt(b24.audio.sampel[0] == 8388607
        && b24.audio.sampel[1] == 0 - 8388608));
    let sf: Vec<f64> = [0.5, 0.0 - 0.25, 0.1];
    let af: wav::Audio = wav::buat_pecahan(48000, 1, &sf);
    let hf: bytes::Hasil = wav::buat(&af);
    hf.data.tulis_ke_berkas(out.clone() + "/float-dz.wav");
    let bf: wav::HasilAudio = wav::baca(&hf.data);
    println("rtf=" + to_string(bf.audio.sampel_pecahan[2]));
    // Galat WAV.
    let luar: Vec<i64> = [40000];
    let a_luar: wav::Audio = wav::buat_pcm(8000, 1, 16,
        &luar);
    println("galat.luar=" + wav::buat(&a_luar).galat.clone());
    let ganjil: Vec<i64> = [1, 2, 3];
    let a_ganjil: wav::Audio = wav::buat_pcm(8000, 2, 16,
        &ganjil);
    println("galat.ganjil="
        + wav::buat(&a_ganjil).galat.clone());
    // Nada untuk Python (frekuensi dicek zero-crossing).
    let nada: wav::Audio = wav::nada(44100, 1, 440.0, 0.25,
        0.5);
    wav::buat_ke_berkas(out.clone() + "/nada.wav", &nada);
    println("nada.frame=" + to_string(nada.jumlah_frame()));
    println("nada.puncak=" + to_string(nada.puncak()));

    // Grafem.
    let ascii: String = "halo";
    println("g.ascii=" + to_string(grafem::jumlah(&ascii)));
    let aksen: String = "é";
    println("g.aksen=" + to_string(grafem::jumlah(&aksen)));
    let bendera: String = "🇮🇩🇯🇵";
    println("g.bendera="
        + to_string(grafem::jumlah(&bendera)));
    let keluarga: String = "👨‍👩‍👧";
    println("g.keluarga="
        + to_string(grafem::jumlah(&keluarga)));
    let kulit: String = "👩🏽‍💻";
    println("g.kulit=" + to_string(grafem::jumlah(&kulit)));
    let keycap: String = "1️⃣";
    println("g.keycap="
        + to_string(grafem::jumlah(&keycap)));
    let crlf: String = "a\r\nb";
    println("g.crlf=" + to_string(grafem::jumlah(&crlf)));
    let kaa: String = "का";
    println("g.kaa=" + to_string(grafem::jumlah(&kaa)));
    let konj: String = "क्तक्ष";
    println("g.konjungsi="
        + to_string(grafem::jumlah(&konj)));
    let hangul: String = "각";
    println("g.hangul="
        + to_string(grafem::jumlah(&hangul)));
    let tag: String = "🏴󠁧󠁢󠁥󠁮󠁧󠁿";
    println("g.tag=" + to_string(grafem::jumlah(&tag)));
    let campur: String = "a🇮🇩é";
    println("g.balik=" + grafem::balik(&campur));
    println("g.iris=" + grafem::iris(&campur, 1, 1));
    println("g.pada=" + grafem::pada(&campur, 2));
    println("g.kode=" + to_string(
        grafem::kode_poin(&campur)[1]));
    println("g.dari=" + grafem::dari_kode_poin(0x1F600));
    println("g.dari_rusak=["
        + grafem::dari_kode_poin(0xD800) + "]");
    println("g.sah=" + bt(grafem::sah_utf8(&campur)));

    // JPEG: dekode fixture, tulis raw untuk Python.
    let nama_jpg: Vec<String> = ["halus444", "halus420",
        "halus422", "restart", "abu", "solid", "cmyk",
        "ganjil420"];
    let mut j: i64 = 0;
    let mut jumlah_jpg: i64 = 0;
    let mut jj: usize = 0;
    while jj < nama_jpg.len() {
        jumlah_jpg = jumlah_jpg + 1;
        jj = jj + 1;
    }
    while j < jumlah_jpg {
        let nama: String = nama_jpg[j].clone();
        let inf: jpeg::HasilInfo = jpeg::info_berkas(
            dir.clone() + "/" + nama.clone() + ".jpg");
        println("jpg." + nama.clone() + ".info="
            + to_string(inf.lebar) + "x"
            + to_string(inf.tinggi) + "/"
            + to_string(inf.kanal) + "/"
            + inf.sampling.clone());
        let g: png::HasilGambar = jpeg::baca_berkas(
            dir.clone() + "/" + nama.clone() + ".jpg");
        if g.galat != "" {
            println("jpg." + nama.clone() + ".galat="
                + g.galat.clone());
        } else {
            g.gambar.piksel.tulis_ke_berkas(
                out.clone() + "/" + nama.clone() + ".raw");
            println("jpg." + nama.clone() + ".kanal_out="
                + to_string(g.gambar.kanal));
        }
        j = j + 1;
    }
    let inf_prog: jpeg::HasilInfo = jpeg::info_berkas(
        dir.clone() + "/progresif.jpg");
    println("jpg.progresif.info=" + bt(inf_prog.progresif)
        + "/" + to_string(inf_prog.lebar));
    let g_prog: png::HasilGambar = jpeg::baca_berkas(
        dir.clone() + "/progresif.jpg");
    println("jpg.progresif.galat=" + g_prog.galat.clone());
    // JPEG rusak: potong separuh + bukan JPEG.
    let solid: bytes::Hasil = bytes::baca_berkas(
        dir.clone() + "/solid.jpg");
    let potong: bytes::Bytes = solid.data.potong(0,
        solid.data.panjang() / 2);
    println("jpg.potong.galat="
        + jpeg::baca(&potong).galat.clone());
    let teks_bukan: String = "halo";
    let bukan: bytes::Bytes = bytes::dari_string(&teks_bukan);
    println("jpg.bukan.galat="
        + jpeg::baca(&bukan).galat.clone());

    // PDF: tulis untuk Python + galat/deterministik.
    let mut dok: pdf::PembuatPdf = pdf::pembuat();
    dok.atur_judul("Laporan DZECK 🇮🇩");
    dok.atur_penulis("dzeck");
    let hal: i64 = dok.halaman_baru(595.0, 842.0);
    println("pdf.teks=" + bt(dok.teks_tebal(hal, 56.0,
        780.0, 20.0, "Halo PDF dari DZECK")));
    println("pdf.winansi=" + bt(dok.teks(hal, 56.0, 750.0,
        12.0, "Baris (uji) \\ café €5 “kutip” — bisa.")));
    println("pdf.emoji_ditolak=" + bt(!dok.teks(hal, 56.0,
        720.0, 12.0, "emoji 🇮🇩")));
    dok.persegi_warna(hal, 56.0, 640.0, 200.0, 40.0,
        0.2, 0.4, 0.9, true);
    dok.lingkaran_warna(hal, 350.0, 660.0, 30.0,
        0.9, 0.3, 0.2, true);
    dok.garis(hal, 56.0, 620.0, 539.0, 620.0, 1.5);
    println("pdf.jpeg=" + bt(dok.gambar_jpeg(hal, 56.0,
        480.0, 128.0, 128.0, &solid.data)));
    let mut rgb: bytes::Bytes = bytes::baru();
    let mut p: i64 = 0;
    while p < 4 * 3 * 3 {
        rgb.push((p * 7) % 256);
        p = p + 1;
    }
    println("pdf.rgb=" + bt(dok.gambar_rgb(hal, 220.0,
        480.0, 64.0, 48.0, 4, 3, &rgb)));
    let hal2: i64 = dok.halaman_baru(612.0, 792.0);
    dok.teks_dengan(hal2, 72.0, 700.0, 14.0, "Times-Italic",
        0.0, 0.0, 0.0, "Halaman kedua.");
    let hasil1: bytes::Hasil = dok.buat();
    let hasil2: bytes::Hasil = dok.buat();
    println("pdf.deterministik="
        + bt(hasil1.data.sama(&hasil2.data)));
    hasil1.data.tulis_ke_berkas(out.clone() + "/laporan.pdf");
    println("pdf.panjang="
        + to_string(hasil1.data.panjang()));
    let kosong: pdf::PembuatPdf = pdf::pembuat();
    println("pdf.kosong.galat=" + kosong.buat().galat.clone());
    println("pdf.halaman_rusak="
        + to_string(dok.halaman_baru(0.0 - 5.0, 100.0)));
}
EOF_PROBE
if rantai "$TMP/probe.dzeck" "$TMP/run/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "probe media2 (wav/pdf/jpeg/grafem bersama) terbangun" 0
else
    catat "probe media2 (wav/pdf/jpeg/grafem bersama) terbangun" 1
    tail -n 5 "$TMP/probe.build.log"
fi
"$TMP/run/probe" "$TMP/data" "$TMP/out" >"$TMP/probe.out" 2>&1
catat "probe media2 jalan exit 0" $?
P="$TMP/probe.out"

# WAV baca fixture Python.
ada "$P" "pcm16=22050/2/16/1/3"; catat "wav pcm16 wave Python" $?
ada "$P" "pcm16.sampel=0,1000,-32768,32767,12345,-12345"
catat "wav pcm16 sampel ekstrem" $?
ada "$P" "float32=48000/1/32/3/4"; catat "wav float32" $?
ada "$P" "float32.sampel=0.5,-0.25,1,-1"
catat "wav float32 sampel" $?
ada_sub "$P" "float64.sampel=0.1,-0.2"
catat "wav float64 sampel" $?
ada "$P" "pcm8.sampel=-128,0,127"; catat "wav pcm8 terpusat" $?
ada "$P" "pcm24.sampel=-8388608,8388607,1193046"
catat "wav pcm24" $?
ada "$P" "pcm32.sampel=-2147483648,2147483647"
catat "wav pcm32" $?
ada "$P" "extensible=44100/2/24/1/1"
catat "wav extensible validBits 24" $?
ada "$P" "extensible.sampel=1193046,-8388608"
catat "wav extensible 24-in-32 digeser" $?
ada "$P" "rifx.sampel=1000,-1000"; catat "wav RIFX big-endian" $?
ada "$P" "list.sampel=111,-222"
catat "wav chunk LIST/fact dilewati + padding" $?
ada "$P" "data_dulu.sampel=7,-7"; catat "wav data sebelum fmt" $?
ada_sub "$P" "mulaw.galat=format WAV 7 belum didukung"
catat "wav mu-law ditolak jelas" $?
ada_sub "$P" "rusak.galat=chunk WAV"
catat "wav terpotong galat jelas" $?
ada "$P" "rt16=true"; catat "wav round-trip pcm16" $?
ada "$P" "rt24=true"; catat "wav round-trip pcm24" $?
ada_sub "$P" "rtf=0.1"; catat "wav round-trip float32 0.1" $?
ada_sub "$P" "galat.luar=sampel PCM ke-0 bernilai 40000"
catat "wav sampel luar rentang galat" $?
ada_sub "$P" "galat.ganjil=jumlah sampel WAV 3 bukan kelipatan"
catat "wav sampel bukan kelipatan kanal galat" $?
ada "$P" "nada.frame=11025"; catat "wav nada frame" $?

# Grafem.
ada "$P" "g.ascii=4"; catat "grafem ascii" $?
ada "$P" "g.aksen=1"; catat "grafem aksen gabungan" $?
ada "$P" "g.bendera=2"; catat "grafem dua bendera RI" $?
ada "$P" "g.keluarga=1"; catat "grafem keluarga ZWJ" $?
ada "$P" "g.kulit=1"; catat "grafem modifier kulit + ZWJ" $?
ada "$P" "g.keycap=1"; catat "grafem keycap" $?
ada "$P" "g.crlf=3"; catat "grafem CRLF satu" $?
ada "$P" "g.kaa=1"; catat "grafem Devanagari spacing mark" $?
ada "$P" "g.konjungsi=2"; catat "grafem konjungsi Indic GB9c" $?
ada "$P" "g.hangul=1"; catat "grafem Hangul jamo" $?
ada "$P" "g.tag=1"; catat "grafem bendera tag subdivisi" $?
ada "$P" "g.balik=é🇮🇩a"; catat "grafem balik utuh" $?
ada "$P" "g.iris=🇮🇩"; catat "grafem iris bendera" $?
ada "$P" "g.pada=é"; catat "grafem pada aksen" $?
ada "$P" "g.kode=127470"; catat "grafem kode_poin RI" $?
ada "$P" "g.dari=😀"; catat "grafem dari_kode_poin" $?
ada "$P" "g.dari_rusak=[]"; catat "grafem surrogate ditolak" $?
ada "$P" "g.sah=true"; catat "grafem sah_utf8" $?

# JPEG info + galat.
ada "$P" "jpg.halus444.info=64x48/3/1x1,1x1,1x1"
catat "jpeg info 4:4:4" $?
ada "$P" "jpg.halus420.info=64x48/3/2x2,1x1,1x1"
catat "jpeg info 4:2:0" $?
ada "$P" "jpg.halus422.info=64x48/3/2x1,1x1,1x1"
catat "jpeg info 4:2:2" $?
ada "$P" "jpg.abu.info=64x48/1/1x1"; catat "jpeg info abu" $?
ada "$P" "jpg.abu.kanal_out=1"; catat "jpeg abu kanal keluar 1" $?
ada "$P" "jpg.cmyk.kanal_out=3"; catat "jpeg CMYK jadi RGB" $?
ada "$P" "jpg.ganjil420.info=13x11/3/2x2,1x1,1x1"
catat "jpeg ukuran ganjil" $?
ada "$P" "jpg.progresif.info=true/64"
catat "jpeg info progresif terbaca" $?
ada_sub "$P" "jpg.progresif.galat=JPEG progresif (SOF2) belum didukung"
catat "jpeg progresif ditolak jelas" $?
ada_sub "$P" "jpg.potong.galat=segmen JPEG terpotong"
catat "jpeg terpotong galat jelas" $?
ada_sub "$P" "jpg.bukan.galat=bukan berkas JPEG"
catat "jpeg bukan JPEG galat jelas" $?

# PDF internal.
ada "$P" "pdf.teks=true"; catat "pdf teks tebal" $?
ada "$P" "pdf.winansi=true"; catat "pdf teks WinAnsi café/€" $?
ada "$P" "pdf.emoji_ditolak=true"
catat "pdf teks emoji ditolak false" $?
ada "$P" "pdf.jpeg=true"; catat "pdf semat JPEG DCTDecode" $?
ada "$P" "pdf.rgb=true"; catat "pdf gambar RGB" $?
ada "$P" "pdf.deterministik=true"; catat "pdf deterministik" $?
ada_sub "$P" "pdf.kosong.galat=PDF belum punya halaman"
catat "pdf tanpa halaman galat" $?
ada "$P" "pdf.halaman_rusak=-1"; catat "pdf halaman ukuran rusak" $?

# --- Verifikasi keluaran lawan Python -------------------------
python3 - "$TMP/out" <<'EOF_CEK'
import re, struct, sys, wave, zlib, os
d = sys.argv[1]
gagal = []
def cek(nama, ok):
    print(('OK ' if ok else 'GAGAL ') + nama)
    if not ok: gagal.append(nama)

# WAV keluaran DZECK dibaca Python.
with wave.open(os.path.join(d, 'nada.wav')) as w:
    cek('nada params', (w.getnchannels(), w.getsampwidth(),
        w.getframerate(), w.getnframes()) == (1, 2, 44100, 11025))
    frames = struct.unpack('<11025h', w.readframes(11025))
    silang = sum(1 for a, b in zip(frames, frames[1:])
                 if (a < 0) != (b < 0))
    # 440 Hz * 0.25 dtk * 2 silang/siklus = 220.
    cek('nada frekuensi ~440Hz', 215 <= silang <= 225)
    cek('nada amplitudo', 16000 < max(frames) < 16500)
with wave.open(os.path.join(d, 'pcm16-dz.wav')) as w:
    cek('pcm16-dz params', (w.getnchannels(), w.getframerate())
        == (2, 22050))
    cek('pcm16-dz sampel', struct.unpack(
        '<4h', w.readframes(2)) == (0, 32767, -32768, 12345))
data = open(os.path.join(d, 'float-dz.wav'), 'rb').read()
cek('float-dz header', data[:4] == b'RIFF'
    and struct.unpack('<H', data[20:22])[0] == 3)
cek('float-dz sampel', struct.unpack('<3f', data[44:56])
    == (0.5, -0.25, struct.unpack('<f', struct.pack('<f', 0.1))[0]))

# JPEG: piksel DZECK lawan jumlah/sampel PIL.
HARAP = {'halus444': (1086177, 9216, [1, 0, 0, 2, 220]), 'halus420': (1085683, 9216, [0, 0, 0, 2, 220]), 'halus422': (1085700, 9216, [3, 0, 0, 2, 219]), 'restart': (1085683, 9216, [0, 0, 0, 2, 220]), 'abu': (366143, 3072, [0, 1, 2, 76, 238]), 'solid': (73984, 768, [200, 30, 59, 200, 59]), 'cmyk': (94360, 840, [225, 112, 0, 225, 0]), 'ganjil420': (46598, 429, [0, 0, 0, 117, 194])}
for nama, (jumlah, panjang, sampel) in HARAP.items():
    raw = open(os.path.join(d, nama + '.raw'), 'rb').read()
    cek(nama + ' panjang', len(raw) == panjang)
    cek(nama + ' jumlah piksel ~PIL',
        abs(sum(raw) - jumlah) <= panjang * 1.5)
    idx = [0, 1, 2, panjang // 2, panjang - 1]
    cek(nama + ' sampel piksel ~PIL',
        all(abs(raw[i] - s) <= 8 for i, s in zip(idx, sampel)))

# PDF: urai xref/stream/metadata dengan Python stdlib.
pdf = open(os.path.join(d, 'laporan.pdf'), 'rb').read()
cek('pdf header', pdf.startswith(b'%PDF-1.4'))
cek('pdf eof', pdf.rstrip().endswith(b'%%EOF'))
m = re.search(rb'startxref\s+(\d+)', pdf)
xref_pos = int(m.group(1))
cek('pdf startxref menunjuk xref',
    pdf[xref_pos:xref_pos + 4] == b'xref')
baris = pdf[xref_pos:].split(b'\n')
awal, jumlah = map(int, baris[1].split())
ok = True
for i in range(1, jumlah):
    entri = baris[2 + i]
    offset = int(entri[:10])
    if not re.match(rb'%d 0 obj' % i, pdf[offset:offset + 12]):
        ok = False
cek('pdf semua offset xref tepat', ok)
streams = re.findall(rb'stream\n(.*?)endstream', pdf, re.S)
isi_teks = b''
for s in streams:
    try:
        isi_teks += zlib.decompress(s.rstrip(b'\n'))
    except zlib.error:
        pass
cek('pdf content stream teks', b'Halo PDF dari DZECK' in isi_teks)
cek('pdf content stream winansi',
    b'caf\\351' in isi_teks and b'\\200' in isi_teks)
cek('pdf gambar DCTDecode', b'/DCTDecode' in pdf
    and b'\xff\xd8' in pdf)
cek('pdf gambar FlateDecode RGB', b'/DeviceRGB' in pdf)
cek('pdf dua halaman', b'/Count 2' in pdf)
judul = re.search(rb'/Title <([0-9A-F]+)>', pdf).group(1)
cek('pdf judul UTF-16BE emoji',
    bytes.fromhex(judul.decode()).decode('utf-16')
    == 'Laporan DZECK \U0001F1EE\U0001F1E9')
sys.exit(1 if gagal else 0)
EOF_CEK
catat "keluaran wav/jpeg/pdf diverifikasi Python" $?

# Alat PDF eksternal bila tersedia.
if command -v pdfinfo >/dev/null 2>&1; then
    pdfinfo "$TMP/out/laporan.pdf" >"$TMP/pdfinfo.out" 2>&1
    ada_sub "$TMP/pdfinfo.out" "Pages:           2"
    catat "pdfinfo membaca PDF DZECK (2 halaman)" $?
    ada_sub "$TMP/pdfinfo.out" "Title:           Laporan DZECK"
    catat "pdfinfo judul metadata" $?
fi
if command -v pdftotext >/dev/null 2>&1; then
    pdftotext "$TMP/out/laporan.pdf" "$TMP/laporan.txt" 2>/dev/null
    ada_sub "$TMP/laporan.txt" "Halo PDF dari DZECK"
    catat "pdftotext mengekstrak teks PDF DZECK" $?
    ada_sub "$TMP/laporan.txt" "café €5"
    catat "pdftotext WinAnsi café/€ utuh" $?
fi
if command -v pdfimages >/dev/null 2>&1; then
    pdfimages -list "$TMP/out/laporan.pdf" >"$TMP/pdfimages.out" 2>&1
    ada_sub "$TMP/pdfimages.out" "jpeg"
    catat "pdfimages melihat gambar JPEG tertanam" $?
fi

# --- Contoh media2 ---------------------------------------------
if rantai examples/media2.dzeck "$TMP/run/media2" \
        >"$TMP/media2.build.log" 2>&1; then
    catat "contoh examples/media2.dzeck terbangun" 0
else
    catat "contoh examples/media2.dzeck terbangun" 1
    tail -n 5 "$TMP/media2.build.log"
fi
mkdir -p "$TMP/contoh"
cp "$TMP/data/halus420.jpg" "$TMP/contoh/foto.jpg"
(cd "$TMP/contoh" && "$TMP/run/media2" foto.jpg) \
    >"$TMP/contoh.out" 2>&1
catat "contoh media2 jalan exit 0" $?
ada "$TMP/contoh.out" "wav.frame=44100"
catat "contoh wav frame" $?
ada "$TMP/contoh.out" "grafem.jumlah=11"
catat "contoh grafem jumlah" $?
ada "$TMP/contoh.out" "grafem.iris=🇮🇩"
catat "contoh grafem iris" $?
ada "$TMP/contoh.out" "pdf.tulis=true"
catat "contoh pdf tertulis" $?
ada "$TMP/contoh.out" "jpeg.info=64x48 kanal=3 sampling=2x2,1x1,1x1"
catat "contoh jpeg info" $?
ada "$TMP/contoh.out" "jpeg.png=true"
catat "contoh jpeg jadi PNG" $?
[ -s "$TMP/contoh/media2.wav" ] && [ -s "$TMP/contoh/media2.pdf" ] \
    && [ -s "$TMP/contoh/foto-dari-jpeg.png" ]
catat "contoh berkas wav/pdf/png ada" $?
python3 - "$TMP/contoh" <<'EOF_CONTOH'
import sys, wave, os
d = sys.argv[1]
with wave.open(os.path.join(d, 'media2.wav')) as w:
    assert (w.getnchannels(), w.getframerate(), w.getnframes()) \
        == (2, 44100, 44100)
pdf = open(os.path.join(d, 'media2.pdf'), 'rb').read()
assert pdf.startswith(b'%PDF-1.4') and b'/Count 1' in pdf
png = open(os.path.join(d, 'foto-dari-jpeg.png'), 'rb').read()
assert png[:8] == b'\x89PNG\r\n\x1a\n'
print('contoh python ok')
EOF_CONTOH
catat "berkas contoh dibaca Python (wav/pdf/png)" $?

echo ""
echo "Hasil: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
