# build.sh ala termux-packages untuk DZECK.
# Salin folder ini ke termux-packages/packages/dzeck/ lalu:
#   ./build-package.sh dzeck
# BATAS JUJUR: binary bootstrap DZECK saat ini hanya Linux
# x86-64 glibc. Di Termux aarch64 belum ada bibit ARM64, jadi
# build ini GAGAL dengan sengaja sampai backend+assembler+linker
# ARM64 DZECK ada (lihat docs/TERMUX_ARM64.md). Struktur paket
# dan langkah pengajuannya yang disiapkan di sini.
TERMUX_PKG_HOMEPAGE=https://dugongyete-ui.github.io/dzeck/
TERMUX_PKG_DESCRIPTION="Bahasa pemrograman DZECK (self-hosting)"
TERMUX_PKG_LICENSE="MIT"
TERMUX_PKG_MAINTAINER="dzeck <dugongyete-ui@users.noreply.github.com>"
TERMUX_PKG_VERSION="2.0.0"
TERMUX_PKG_SRCURL="https://github.com/dugongyete-ui/dzeck/archive/refs/tags/v${TERMUX_PKG_VERSION}.tar.gz"
TERMUX_PKG_DEPENDS="libc++, libsqlite, openssl"
TERMUX_PKG_BUILD_IN_SRC=true

termux_step_make() {
    if [ "$TERMUX_ARCH" != "x86_64" ]; then
        termux_error_exit "DZECK: bibit bootstrap $TERMUX_ARCH belum ada (baru x86_64); lihat docs/TERMUX_ARM64.md"
    fi
    # x86_64 Termux: bibit glibc belum tentu jalan di bionic;
    # verifikasi di perangkat sebelum mengklaim bisa.
    :
}

termux_step_make_install() {
    install -Dm755 bootstrap/dzeckc-dzeck "$TERMUX_PREFIX/bin/dzeckc-dzeck"
    install -Dm755 bootstrap/asm-dzeck "$TERMUX_PREFIX/bin/asm-dzeck"
    install -Dm755 bootstrap/link-dzeck "$TERMUX_PREFIX/bin/link-dzeck"
    mkdir -p "$TERMUX_PREFIX/share/dzeck"
    cp -r stdlib tools examples "$TERMUX_PREFIX/share/dzeck/"
}
