#!/bin/sh
# Bangun paket Alpine (.apk, format apk v2 tanpa tanda tangan)
# berisi rantai DZECK x86-64 STATIS untuk Alpine/musl.
# Pakai: sh packaging/alpine/build-apk.sh [dir-keluaran]
# Versi: DZECK_VERSI (default 2.2.2).
#
# Cara: sumber .dzeck (selfhost/dzeckc.dzeck, tools/asm.dzeck,
# tools/link.dzeck, tools/target.dzeck) dikompilasi compiler
# bibit bootstrap (tidak diubah) menjadi .s, dirakit asm bibit
# menjadi .o, lalu di-link STATIS dengan gcc -static. Di host
# glibc ini hasilnya binary statis glibc (bukan musl murni),
# tetapi karena statis penuh (tanpa PT_INTERP) ia jalan di
# Alpine/musl maupun glibc. Di host Alpine sendiri gcc adalah
# musl-gcc, hasilnya statis musl murni. Peringatan linker
# soal dlopen: jembatan Python (dlopen) tidak bekerja di
# binary statis; fitur lain rantai tidak membutuhkannya.
#
# .apk = control.tar.gz (.PKGINFO + datahash) disambung
# data.tar.gz, tanpa .SIGN: pasang dengan
#   apk add --allow-untrusted ./dzeck-<versi>-r0.apk
# BELUM masuk repo resmi Alpine, BELUM ditandatangani, dan
# BELUM diuji di Alpine asli (tidak ada Alpine di sini);
# bukti lokal: struktur .apk + binary statis tanpa PT_INTERP
# diekstrak dan dijalankan di Linux x86-64 ini
# (scripts/target-baru-test.sh). Batas lain: executable hasil
# link-dzeck untuk program pengguna masih dinamis glibc
# (linker DZECK), jadi di Alpine program hasil dzeckc -o
# belum tentu jalan; program subset statis yang jalan di
# Alpine dibuat dengan dzeck-target linux-musl-exe.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$ROOT/dist}"
VERSI="${DZECK_VERSI:-2.2.2}"
mkdir -p "$OUT"
command -v gcc >/dev/null 2>&1 || {
    echo "error: gcc tidak ada; link statis butuh gcc + libc.a" >&2
    exit 1
}
STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/data/usr/bin" "$STAGE/data/usr/share/dzeck/stdlib" \
    "$STAGE/data/usr/share/dzeck/tools" \
    "$STAGE/data/usr/share/dzeck/examples" \
    "$STAGE/data/usr/share/doc/dzeck" "$STAGE/kerja" "$STAGE/control"

# Verifikasi bibit sebelum dipakai (bibit tidak diubah).
(cd "$ROOT/bootstrap" && sha256sum -c SHA256SUMS >/dev/null)

bangun_statis() {
    # $1 sumber .dzeck, $2 nama binary di usr/bin
    "$ROOT/bootstrap/dzeckc-dzeck" "$1" "$STAGE/kerja/$2.s" >/dev/null
    "$ROOT/bootstrap/asm-dzeck" "$STAGE/kerja/$2.s" \
        "$STAGE/kerja/$2.o" >/dev/null
    if ! gcc -static -s "$STAGE/kerja/$2.o" \
            -o "$STAGE/data/usr/bin/$2" -lm -ldl -lpthread \
            2>"$STAGE/kerja/$2.link.log"; then
        echo "error: link statis $2 gagal:" >&2
        cat "$STAGE/kerja/$2.link.log" >&2
        exit 1
    fi
    chmod 755 "$STAGE/data/usr/bin/$2"
}
bangun_statis "$ROOT/selfhost/dzeckc.dzeck" dzeckc-dzeck
bangun_statis "$ROOT/tools/asm.dzeck" asm-dzeck
bangun_statis "$ROOT/tools/link.dzeck" link-dzeck
bangun_statis "$ROOT/tools/target.dzeck" dzeck-target

# Contoh statis tanpa libc sama sekali (syscall Linux
# langsung) dari mode linux-musl-exe target DZECK.
"$STAGE/data/usr/bin/dzeck-target" linux-musl-exe \
    "$ROOT/examples/target_native.dzeck" \
    "$STAGE/data/usr/bin/dzeck-halo-statis" >/dev/null
chmod 755 "$STAGE/data/usr/bin/dzeck-halo-statis"

cp "$ROOT/packaging/alpine/dzeckc-wrapper.sh" \
    "$STAGE/data/usr/bin/dzeckc"
cp "$ROOT"/stdlib/*.dzeck "$STAGE/data/usr/share/dzeck/stdlib/"
cp "$ROOT/stdlib/README.md" "$STAGE/data/usr/share/dzeck/stdlib/" \
    2>/dev/null || true
cp "$ROOT"/tools/*.dzeck "$STAGE/data/usr/share/dzeck/tools/"
cp "$ROOT/tools/README.md" "$STAGE/data/usr/share/dzeck/tools/" \
    2>/dev/null || true
cp "$ROOT"/examples/*.dzeck "$STAGE/data/usr/share/dzeck/examples/"
cp "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$ROOT/LICENSE" \
    "$ROOT/docs/TARGET_RISCV_BSD_ALPINE.md" \
    "$STAGE/data/usr/share/doc/dzeck/"
chmod 755 "$STAGE/data/usr/bin/"*
find "$STAGE/data" -type d -exec chmod 755 {} +

# Segmen data dulu agar datahash bisa masuk .PKGINFO.
tar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime='@0' -cf - -C "$STAGE/data" . \
    | gzip -n > "$STAGE/data.tar.gz"
DATAHASH="$(sha256sum "$STAGE/data.tar.gz" | awk '{print $1}')"
SIZE="$(du -sb "$STAGE/data" | awk '{print $1}')"
cat > "$STAGE/control/.PKGINFO" <<EOF
pkgname = dzeck
pkgver = $VERSI-r0
pkgdesc = Bahasa pemrograman DZECK (compiler+assembler+linker+target statis x86-64)
url = https://dugongyete-ui.github.io/dzeck/
builddate = $(date +%s)
packager = dzeck <dugongyete-ui@users.noreply.github.com>
size = $SIZE
arch = x86_64
license = MIT
depend = /bin/sh
datahash = $DATAHASH
EOF
tar --sort=name --owner=0 --group=0 --numeric-owner \
    --mtime='@0' -cf - -C "$STAGE/control" .PKGINFO \
    | gzip -n > "$STAGE/control.tar.gz"
cat "$STAGE/control.tar.gz" "$STAGE/data.tar.gz" \
    > "$OUT/dzeck-$VERSI-r0.apk"
echo "OK: $OUT/dzeck-$VERSI-r0.apk (statis, tanpa tanda tangan; apk add --allow-untrusted)"
