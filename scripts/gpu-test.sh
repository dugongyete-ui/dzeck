#!/bin/sh
# Tes GPU OpenGL + deteksi Vulkan DZECK (fase 59):
# - probe murni: bit_f32_warna, urai_versi_vulkan,
#   nama_galat_gl, tersedia/simbol_hilang konsisten,
#   vulkan_versi/jumlah_ekstensi (atau absen jujur),
#   gpu+sdl bisa diimpor bersama
# - contoh examples/gpu_segitiga.dzeck --uji di bawah
#   xvfb-run + LIBGL_ALWAYS_SOFTWARE=1 (Mesa llvmpipe):
#   konteks GL, shader compile/link, segitiga ter-render
#   (piksel tengah hijau segitiga, pojok warna latar,
#   keduanya beda, glGetError 0), info renderer/versi
# - jalur galat: SDL_VIDEODRIVER=dummy tidak punya
#   OpenGL -> contoh harus gagal dengan galat Indonesia
#   (atau, bila SDL setempat ternyata bisa GL di dummy,
#   harus lulus uji.ok; dua-duanya dicatat apa adanya)
# Bila xvfb-run tidak ada dan DISPLAY kosong, bagian
# konteks menjadi pemeriksaan galat jujur, bukan lulus
# diam-diam. Keluar non-nol bila ada yang gagal.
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
ada() { grep -qx -e "$2" "$1"; }

bangun() {
    DZECKC_DZECK="$AKAR/bootstrap/dzeckc-dzeck" \
    ASM_DZECK="$AKAR/bootstrap/asm-dzeck" \
    LINK_DZECK="$AKAR/bootstrap/link-dzeck" \
    DZECK_STDLIB="$AKAR/stdlib" \
        sh scripts/rantai-dzeck.sh "$1" "$2"
}

cat >"$TMP/probe.dzeck" <<'DZECK'
use stdlib::gpu;
use stdlib::sdl;

fn main() {
    println("bit0=" + to_string(gpu::bit_f32_warna(0)));
    println("bit128="
        + to_string(gpu::bit_f32_warna(128)));
    println("bit255="
        + to_string(gpu::bit_f32_warna(255)));
    println("bitjepit="
        + to_string(gpu::bit_f32_warna(999)));
    // 1.3.275 terkemas: 1<<22 | 3<<12 | 275.
    println("vk_urai=" + gpu::urai_versi_vulkan(4206867));
    println("galat0=" + gpu::nama_galat_gl(0));
    println("galat1282=" + gpu::nama_galat_gl(1282));
    println("gpu.tersedia=" + to_string(gpu::tersedia()));
    println("gpu.simbol_hilang=" + gpu::simbol_hilang());
    println("sdl.tersedia=" + to_string(sdl::tersedia()));
    println("vulkan.tersedia="
        + to_string(gpu::vulkan_tersedia()));
    println("vulkan.versi=" + gpu::vulkan_versi());
    println("vulkan.ekstensi="
        + to_string(gpu::vulkan_jumlah_ekstensi()));
    // Konteks kosong: fungsi aman, tidak crash.
    let mut k: gpu::Konteks = gpu::buka("probe", 0, 0);
    if k.galat.clone() == "" {
        // Ukuran dijepit ke 1x1 dan konteks terbuka;
        // tutup lagi supaya probe tetap bersih.
        println("buka_kecil=terbuka "
            + to_string(k.lebar) + "x"
            + to_string(k.tinggi));
        gpu::tutup(&mut k);
    } else {
        println("buka_kecil=galat [" + k.galat.clone()
            + "]");
    }
    let p: gpu::Piksel = gpu::baca_piksel(&k, 0, 0);
    println("piksel_kosong=" + to_string(p.r));
    println("renderer_kosong=[" + gpu::info_renderer(&k)
        + "]");
}
DZECK

if bangun "$TMP/probe.dzeck" "$TMP/probe" \
        >"$TMP/probe.build.log" 2>&1; then
    catat "bangun: probe gpu+sdl (impor bersama)" 0
else
    catat "bangun: probe gpu+sdl (impor bersama)" 1
    tail -n 10 "$TMP/probe.build.log"
fi
# Probe tanpa layar: buka() harus gagal rapi di dummy,
# atau terbuka 1x1 bila driver setempat bisa.
SDL_VIDEODRIVER=dummy timeout 60 "$TMP/probe" \
    >"$TMP/probe.out" 2>&1
catat "probe: jalan exit 0 (dummy)" $?
cat "$TMP/probe.out"
ada "$TMP/probe.out" "bit0=0"
catat "murni: bit_f32_warna(0)=0" $?
ada "$TMP/probe.out" "bit128=1056997505"
catat "murni: bit_f32_warna(128)=0x3F008081" $?
ada "$TMP/probe.out" "bit255=1065353216"
catat "murni: bit_f32_warna(255)=1.0f" $?
ada "$TMP/probe.out" "bitjepit=1065353216"
catat "murni: bit_f32_warna dijepit 255" $?
ada "$TMP/probe.out" "vk_urai=1.3.275"
catat "murni: urai_versi_vulkan 1.3.275" $?
ada "$TMP/probe.out" "galat1282=GL_INVALID_OPERATION"
catat "murni: nama_galat_gl 1282" $?
ada "$TMP/probe.out" "piksel_kosong=-1"
catat "aman: baca_piksel tanpa konteks -1" $?
ada "$TMP/probe.out" "renderer_kosong=\[\]"
catat "aman: info_renderer tanpa konteks kosong" $?
grep -q "^buka_kecil=\(terbuka 1x1\|galat \[.\+\]\)$" \
    "$TMP/probe.out"
catat "buka: ukuran 0 dijepit / galat Indonesia" $?

if grep -qx "gpu.tersedia=true" "$TMP/probe.out"; then
    ada "$TMP/probe.out" "gpu.simbol_hilang="
    catat "binding: libGL+SDL termuat, simbol lengkap" $?
else
    grep -q "^buka_kecil=galat \[.\+\]$" "$TMP/probe.out"
    catat "binding: tanpa libGL/SDL galat Indonesia" $?
fi
if grep -qx "vulkan.tersedia=true" "$TMP/probe.out"; then
    grep -Eq "^vulkan\.versi=[0-9]+\.[0-9]+\.[0-9]+$" \
        "$TMP/probe.out"
    catat "vulkan: versi loader terbaca" $?
    grep -Eq "^vulkan\.ekstensi=[0-9]+$" "$TMP/probe.out"
    catat "vulkan: jumlah ekstensi instance terbaca" $?
else
    ada "$TMP/probe.out" "vulkan.versi="
    catat "vulkan: tanpa libvulkan versi kosong (jujur)" $?
    ada "$TMP/probe.out" "vulkan.ekstensi=-1"
    catat "vulkan: tanpa libvulkan ekstensi -1" $?
fi

# --- Contoh segitiga --------------------------------------------------
if bangun examples/gpu_segitiga.dzeck "$TMP/gpu_segitiga" \
        >"$TMP/contoh.build.log" 2>&1; then
    catat "bangun: examples/gpu_segitiga.dzeck" 0
else
    catat "bangun: examples/gpu_segitiga.dzeck" 1
    tail -n 10 "$TMP/contoh.build.log"
fi
"$TMP/gpu_segitiga" --bantuan >"$TMP/bantuan.out" 2>&1
KODE=$?
[ "$KODE" -eq 0 ] && grep -q "gpu_segitiga" "$TMP/bantuan.out"
catat "contoh: --bantuan" $?

JALAN=""
if command -v xvfb-run >/dev/null 2>&1; then
    JALAN="xvfb"
elif [ -n "${DISPLAY:-}" ]; then
    JALAN="layar"
fi

if [ -n "$JALAN" ] \
        && grep -qx "gpu.tersedia=true" "$TMP/probe.out"; then
    if [ "$JALAN" = "xvfb" ]; then
        LIBGL_ALWAYS_SOFTWARE=1 timeout 120 \
            xvfb-run -a "$TMP/gpu_segitiga" --uji \
            >"$TMP/contoh.out" 2>&1
    else
        timeout 120 "$TMP/gpu_segitiga" --uji \
            >"$TMP/contoh.out" 2>&1
    fi
    KODE=$?
    cat "$TMP/contoh.out"
    catat "contoh: --uji exit 0 ($JALAN)" "$KODE"
    grep -Eq "^renderer=.+" "$TMP/contoh.out"
    catat "info: renderer tidak kosong" $?
    grep -Eq "^versi_gl=.+" "$TMP/contoh.out"
    catat "info: versi GL tidak kosong" $?
    grep -Eq "^shader_program=true id=[1-9][0-9]*$" \
        "$TMP/contoh.out"
    catat "shader: compile+link program" $?
    ada "$TMP/contoh.out" "segitiga=true"
    catat "render: gambar_segitiga tanpa galat GL" $?
    ada "$TMP/contoh.out" "galat_gl=0"
    catat "render: glGetError 0" $?
    # Piksel tengah ~= hijau segitiga (40,200,90),
    # pojok ~= latar (16,24,40), toleransi dither +-3,
    # dan keduanya jelas berbeda.
    awk -F'[=,]' '
        /^piksel_tengah=/ { tr=$2; tg=$3; tb=$4; ta=$5 }
        /^piksel_latar=/  { lr=$2; lg=$3; lb=$4; la=$5 }
        END {
            ok = (tr>=37 && tr<=43 && tg>=197 && tg<=203 \
                && tb>=87 && tb<=93 && ta==255 \
                && lr>=13 && lr<=19 && lg>=21 && lg<=27 \
                && lb>=37 && lb<=43 && la==255 \
                && tg-lg>100)
            exit(ok ? 0 : 1)
        }' "$TMP/contoh.out"
    catat "piksel: tengah segitiga vs latar beda" $?
    ada "$TMP/contoh.out" "uji.ok=true"
    catat "contoh: uji.ok=true" $?
else
    echo "catatan: tanpa xvfb/DISPLAY atau libGL/SDL;" \
        "konteks GL tidak bisa dibuktikan di mesin ini"
    SDL_VIDEODRIVER=dummy timeout 60 \
        "$TMP/gpu_segitiga" --uji >"$TMP/contoh.out" 2>&1
    KODE=$?
    cat "$TMP/contoh.out"
    if [ "$KODE" -ne 0 ]; then
        grep -q "gagal" "$TMP/contoh.out"
        catat "contoh: tanpa konteks galat Indonesia" $?
    else
        ada "$TMP/contoh.out" "uji.ok=true"
        catat "contoh: --uji lulus tanpa xvfb" $?
    fi
fi

# --- Jalur galat driver dummy -----------------------------------------
SDL_VIDEODRIVER=dummy timeout 60 "$TMP/gpu_segitiga" \
    --uji >"$TMP/dummy.out" 2>&1
KODE=$?
cat "$TMP/dummy.out"
if [ "$KODE" -ne 0 ]; then
    grep -Eq "gpu_segitiga: .+gagal" "$TMP/dummy.out"
    catat "galat: dummy tanpa GL -> pesan Indonesia" $?
else
    ada "$TMP/dummy.out" "uji.ok=true"
    catat "galat: dummy ternyata bisa GL, uji lulus" $?
fi

# --- Dokumentasi jujur --------------------------------------------------
[ -f docs/GPU.md ] \
    && grep -q "Vulkan" docs/GPU.md \
    && grep -q "BELUM" docs/GPU.md \
    && grep -q "llvmpipe" docs/GPU.md \
    && grep -q "xvfb" docs/GPU.md
catat "docs: GPU.md batas Vulkan/software/xvfb" $?

echo "gpu-test: $LULUS/$TOTAL lulus"
[ "$LULUS" -eq "$TOTAL" ]
