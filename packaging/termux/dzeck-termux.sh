#!/data/data/com.termux/files/usr/bin/sh
# dzeck-termux: bantuan/peluncur program DZECK subset
# ARM64 di Termux. Binary-nya ELF AArch64 statis hasil
# target DZECK (tools/target.dzeck arm64-exe).
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
BIN="$PREFIX/bin"
CONTOH="$PREFIX/share/dzeck/examples/termux/contoh.dzeck"

bantuan() {
    cat <<'EOF'
DZECK di Termux aarch64 (subset ARM64, bukan compiler penuh)

Perintah:
  dzeck-halo                  halo + fib(20)
  dzeck-website [port]        website di http://localhost:8080
                              (port lain: dzeck-website 3000)
  dzeck-ular                  game ular (WASD/panah, q keluar)
  dzeck-ular --demo           demo ular tanpa TTY
  dzeck-jalankan berkas.dzeck jalankan program subset DZECK
  dzeck-termux bantuan        bantuan ini
  dzeck-termux contoh         jalankan contoh interpreter
  dzeck-termux versi          versi paket

Contoh interpreter:
  dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh.dzeck
  dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh2.dzeck
  dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh3.dzeck

Sumber contoh ada di $PREFIX/share/dzeck/examples/termux/
(halo.dzeck, website.dzeck, ular.dzeck, interpreter.dzeck,
contoh.dzeck, contoh2.dzeck, contoh3.dzeck). Compiler penuh DZECK untuk ARM64 belum ada;
paket ini berisi program subset yang sudah menjadi binary
ARM64 statis. Lihat $PREFIX/share/doc/dzeck/TERMUX.md.
EOF
}

case "${1:-bantuan}" in
    bantuan|--bantuan|-h|help)
        bantuan
        ;;
    halo)
        exec "$BIN/dzeck-halo"
        ;;
    website)
        shift
        exec "$BIN/dzeck-website" "$@"
        ;;
    ular)
        shift
        exec "$BIN/dzeck-ular" "$@"
        ;;
    jalankan)
        shift
        exec "$BIN/dzeck-jalankan" "$@"
        ;;
    contoh)
        exec "$BIN/dzeck-jalankan" "$CONTOH"
        ;;
    versi|--versi)
        echo "dzeck 2.2.3 (Termux aarch64, subset ARM64)"
        ;;
    *)
        echo "dzeck-termux: perintah tidak dikenal: $1" >&2
        bantuan >&2
        exit 2
        ;;
esac
