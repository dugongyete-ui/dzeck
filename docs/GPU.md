# GPU DZECK — OpenGL + penilaian Vulkan (fase 59)

Binding GPU pertama DZECK: `stdlib/gpu.dzeck` (murni
`.dzeck`, tanpa extern langsung ke libGL/SDL/Vulkan) dan
contoh `examples/gpu_segitiga.dzeck`. Tes:
`sh scripts/gpu-test.sh`.

## Yang terbukti jalan

Di VM pengembangan (x86-64, Mesa, Xvfb +
`LIBGL_ALWAYS_SOFTWARE=1`) contoh `--uji` membuktikan
rantai penuh, bukan sekadar simbol termuat:

- `libGL.so.1` + `libSDL2-2.0.so.0` dimuat `dlopen`,
  semua simbol inti ditemukan (`simbol_hilang()` kosong).
- Jendela SDL berflag OpenGL + konteks GL dibuat lewat
  `SDL_GL_SetAttribute` (minta 3.3 core) +
  `SDL_GL_CreateContext` + `SDL_GL_MakeCurrent`.
  Driver memberi konteks 4.5 core Mesa.
- Shader vertex+fragmen GLSL 330 core dikompilasi
  (`glCreateShader`/`glShaderSource`/`glCompileShader`/
  `glGetShaderiv`, log driver disertakan bila gagal),
  program ditautkan (`glCreateProgram`/`glAttachShader`/
  `glLinkProgram`/`glGetProgramiv`).
- Segitiga digambar dari VAO/VBO
  (`glGenVertexArrays`/`glBindVertexArray`/
  `glGenBuffers`/`glBindBuffer`/`glBufferData`/
  `glVertexAttribPointer`/`glEnableVertexAttribArray`/
  `glUseProgram`/`glDrawArrays`) di atas latar
  `glClearColor` + `glClear`, ditampilkan dengan
  `SDL_GL_SwapWindow`.
- Bukti piksel dibaca balik `glReadPixels` sebelum swap:
  tengah tepat warna segitiga `40,200,90,255`, pojok
  tepat warna latar `16,24,40,255`, `glGetError` 0.
- `info_renderer()`/`info_versi()`/`info_vendor()`/
  `info_glsl()` membaca `glGetString` apa adanya:
  di VM `llvmpipe (LLVM 20.1.2, 256 bits)`,
  `4.5 (Core Profile) Mesa 25.2.8-...`, vendor `Mesa`,
  GLSL `4.50`.

**Jujur soal perangkatnya:** llvmpipe adalah renderer
perangkat lunak Mesa di CPU, di dalam Xvfb (layar
virtual). Jadi yang terbukti adalah jalur OpenGL
sungguhan (konteks, shader, pipeline, framebuffer,
readback) — **belum** segitiga di GPU fisik / layar
asli. Di mesin pengguna ber-GPU, baris `renderer=`
harus menyebut GPU itu; itu langkah uji pengguna di
bawah, belum kami klaim.

## API ramah (`use stdlib::gpu;`)

```dzeck
let mut k: gpu::Konteks = gpu::buka("Judul", 640, 480);
if k.galat != "" { println(k.galat); return; }
gpu::bersihkan(&k, 16, 24, 40);            // latar r/g/b
gpu::gambar_segitiga(&mut k, 40, 200, 90); // satu warna
gpu::segitiga_warna(&mut k);               // merah/hijau/biru
let p: gpu::Piksel = gpu::baca_piksel(&k, 320, 240);
gpu::tampilkan(&k);                        // swap
gpu::tutup(&mut k);
```

- `tersedia()` — libGL + libSDL2 termuat dan simbol
  inti lengkap. `simbol_hilang()` menyebut simbol yang
  hilang (koma), `""` bila lengkap. Belum menjamin
  konteks bisa dibuat.
- `buka(judul, lebar, tinggi) -> Konteks` — ukuran
  dijepit 1..8192; gagal mengisi `k.galat` pesan
  Indonesia (dengan `SDL_GetError` bila ada), handle 0.
  Minta OpenGL 3.3 core; bila ditolak, coba sekali
  konteks bawaan driver (`SDL_GL_ResetAttributes`).
- `buat_program(&mut k)` — kompilasi+taut shader
  segitiga sekali (juga dipanggil malas oleh
  `gambar_segitiga`); gagal mengisi `k.galat_terakhir`
  dengan log shader/program driver.
- `bersihkan(&k, r, g, b)`, `gambar_segitiga(&mut k,
  r, g, b)`, `segitiga_warna(&mut k)`,
  `tampilkan(&k)` — `bool` berhasil.
- `baca_piksel(&k, x, y) -> Piksel` — `y` dari atas
  jendela, koordinat dijepit, tanpa konteks semua `-1`.
  Baca **sebelum** `tampilkan()`: sesudah swap isi back
  buffer tidak ditentukan.
- `info_renderer/versi/vendor/glsl(&k)`,
  `galat_gl(&k)`, `nama_galat_gl(kode)` (murni),
  `bit_f32_warna(v)` (murni: bit f32 dari `v/255`).
- `tutup(&mut k)` — idempoten, memanggil `SDL_Quit`.
  Satu jendela/konteks SDL per proses; jangan campur
  `gpu::buka` dengan `sdl::buka` dalam satu proses.
  Kejadian papan ketik/mouse tetap bisa dibaca lewat
  `stdlib::sdl` sesudah `gpu::buka` (mode
  `--interaktif` contoh memakai itu).

Pustaka dicari berurutan: `libGL.so.1`,
`libOpenGL.so.0`, `libGL.so`; `libSDL2-2.0.so.0`,
`libSDL2.so`; `libvulkan.so.1`, `libvulkan.so`.
Tidak ada yang di-extern langsung: linker DZECK
menautkan BIND_NOW dengan DT_NEEDED tetap, jadi simbol
GL/SDL/Vulkan yang di-extern akan membuat program gagal
muat sebelum `main` bila pustakanya absen. Semua lewat
`dlopen`+`dlsym`, pola yang sama dengan `stdlib::sdl`.

## Menjalankan contoh

```sh
export DZECKC_DZECK=$PWD/bootstrap/dzeckc-dzeck \
  ASM_DZECK=$PWD/bootstrap/asm-dzeck \
  LINK_DZECK=$PWD/bootstrap/link-dzeck \
  DZECK_STDLIB=$PWD/stdlib
sh scripts/rantai-dzeck.sh examples/gpu_segitiga.dzeck \
  /tmp/gpu_segitiga

# Headless (VM/CI): layar virtual + Mesa perangkat lunak
LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a \
  /tmp/gpu_segitiga --uji

# Mesin berlayar/GPU asli: tanpa xvfb, tanpa software
/tmp/gpu_segitiga --uji
/tmp/gpu_segitiga --interaktif   # q/Esc keluar
```

`SDL_VIDEODRIVER=dummy` **tidak** punya OpenGL: contoh
gagal rapi dengan galat Indonesia
(`SDL_CreateWindow (OpenGL) gagal: ... dummy ...`),
exit 1 — itu jalur galat yang juga dites, bukan bukti
render. Untuk headless yang benar-benar render pakai
`xvfb-run` seperti di atas (atau driver `offscreen`
SDL bila build SDL setempat mendukungnya; belum
terverifikasi di VM ini).

### Langkah uji pengguna di GPU/layar asli

1. Pasang SDL2 + driver OpenGL mesin (Mesa/vendor).
2. Bangun contoh seperti di atas, jalankan
   `/tmp/gpu_segitiga --uji` **tanpa** `xvfb-run` dan
   tanpa `LIBGL_ALWAYS_SOFTWARE=1`.
3. Periksa `renderer=` menyebut GPU asli (bukan
   `llvmpipe`/perangkat lunak), `piksel_tengah` dan
   `piksel_latar` sesuai, `uji.ok=true`.
4. Jalankan `--interaktif` dan pastikan segitiga
   merah/hijau/biru terlihat di jendela, q/Esc keluar.

Sampai langkah itu dilaporkan dari mesin ber-GPU,
statusnya: OpenGL terbukti di Mesa perangkat lunak +
Xvfb, belum terbukti di GPU fisik.

## Catatan ABI (kenapa ada trik fabs dan PBO)

Dua keterbatasan panggilan nilai-fn DZECK saat ini,
keduanya terverifikasi probe dan didokumentasikan di
`stdlib/gpu.dzeck`:

1. **Argumen float tidak dilewatkan di xmm.** Panggilan
   nilai-fn hanya melewatkan argumen integer, sedangkan
   `glClearColor` membaca 4 GLfloat dari xmm0–xmm3
   (SysV x86-64). Jalan keluar: bit f32 tiap komponen
   warna dikemas sebagai f64 denormal (bit f64 = bit
   f32, lewat pembagian 2 sebanyak 1074 kali yang
   eksak), dimuat ke xmm0–xmm3 lewat extern `fabs`
   yang dinyatakan 4 argumen (`fabs` glibc hanya
   menyentuh xmm0 dan mengembalikan `|x| = x` untuk
   `x >= 0`), lalu `glClearColor` dipanggil lewat
   penunjuk fungsi integer — penunjuknya diselesaikan
   **sebelum** `fabs`, karena `dlopen`/`dlsym` sesudahnya
   akan menimpa xmm. Warna latar terbaca tepat di tes.
   Di ABI bukan-x86-64-SysV warna latar bisa salah;
   segitiga tidak terpengaruh (warnanya lewat buffer
   vertex di memori).
2. **Argumen stack bergeser.** Panggilan nilai-fn dengan
   >6 argumen menaruh argumen ke-6 di slot stack
   pertama (probe fn7/fn10: penerima membaca argumen
   ke-6 sebagai ke-7, ke-5 sebagai ke-8, dst.), jadi
   penunjuk piksel `glReadPixels` (argumen ke-7) tidak
   bisa dilewatkan langsung. Jalan keluar: piksel
   dibaca ke pixel pack buffer pada offset 5121 — nilai
   `GL_UNSIGNED_BYTE` (argumen ke-6) itu sendiri — lalu
   disalin keluar dengan `glGetBufferSubData` 4
   argumen. Argumen ke-7 yang dilewatkan juga 5121,
   jadi jalur ini tetap benar bila konvensi stack
   compiler kelak diperbaiki ke SysV murni.
   `glVertexAttribPointer` (6 argumen, semua register)
   tidak terpengaruh.

Cast penunjuk fungsi memakai pola env closure yang sama
dengan `stdlib::sdl` (`memcpy`/`stpncpy` n=0), ditambah
`memfrob(dst, 0)` untuk 6 argumen dan
`wcsncat(dst, "", 0)` untuk 7 argumen — keduanya
mengembalikan `dst` tanpa mengubah byte env.
(`wcscat` sengaja tidak dipakai: `src ""` dibaca
sebagai wide string dan byte sesudah NUL pertamanya
bisa ikut tersalin menimpa heap; itu sempat merusak
bacaan piksel sebelum diganti.)

## Vulkan: penilaian dan kerangka

Yang **sudah** ada (deteksi saja, di `stdlib/gpu.dzeck`):

- `vulkan_tersedia()` — `libvulkan.so.1` termuat dan
  `vkEnumerateInstanceVersion` ada.
- `vulkan_versi()` — versi loader/instance dari
  `vkEnumerateInstanceVersion`, diurai
  `urai_versi_vulkan()` (murni). Di VM: `1.3.275`.
- `vulkan_jumlah_ekstensi()` — jumlah ekstensi instance
  dari `vkEnumerateInstanceExtensionProperties` tanpa
  instance. Di VM: `4`.

Yang **BELUM** ada: render Vulkan. Belum ada instance,
surface, physical device, queue, swapchain, render
pass, pipeline, maupun shader SPIR-V — jadi jangan
klaim DZECK bisa menggambar dengan Vulkan. Versi dan
ekstensi di atas membuktikan loader Vulkan termuat dan
menjawab, bukan membuktikan ada GPU/ICD yang bisa
render (di VM kemungkinan hanya ICD perangkat lunak
seperti lavapipe, itu pun belum diperiksa karena
enumerasi physical device butuh instance).

Kerangka langkah berikutnya, berurutan, masing-masing
dengan tesnya sebelum lanjut:

1. `vkCreateInstance` (+ ekstensi surface dari
   `SDL_Vulkan_GetInstanceExtensions`) dan
   `vkEnumeratePhysicalDevices` — laporkan nama/jenis
   device apa adanya (lavapipe = perangkat lunak).
2. Surface jendela SDL (`SDL_Vulkan_CreateSurface`),
   pilih queue family graphics+present,
   `vkCreateDevice`.
3. Swapchain + image view + render pass + framebuffer.
4. Shader segitiga SPIR-V: perlu kompilasi GLSL→SPIR-V
   (glslang/shaderc lewat dlopen, atau SPIR-V rakitan
   tangan yang didokumentasikan) — ini subproyek
   sendiri, bukan sekadar binding.
5. Graphics pipeline, command buffer, semaphore/fence,
   present; bukti piksel lewat salin image ke buffer
   host (pengganti `glReadPixels`).

Sampai langkah 5 terbukti dengan piksel terbaca,
Vulkan di DZECK statusnya deteksi loader saja.
