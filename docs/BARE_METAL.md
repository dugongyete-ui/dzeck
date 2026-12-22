# DZECK Bare Metal / Embedded Cortex-M

Firmware ARM Thumb-2 (Cortex-M3/M4) langsung dari kode DZECK,
tanpa libc, tanpa OS, tanpa clang/cc/ld: encoder Thumb-2 dan
penulis tabel vektor ada di `tools/target.dzeck` (backend
`cm_*`, mode 11/12), ditulis dalam DZECK sendiri.

## Status jujur

- **Belum dijalankan di papan asli** dan **belum di
  qemu-system-arm** (tidak ada di VM pengembangan ini).
- Bukti yang ada (`scripts/bare-metal-test.sh`): struktur
  tabel vektor diperiksa, instruksi Thumb hasil encoder
  **disimulasikan** dari Reset sampai semihosting SYS_EXIT
  (`scripts/bukti-bare-metal.py`, termasuk urutan tulisan
  MMIO LED), dan disassembly diperiksa dengan llvm-objdump
  bila tersedia. Itu bukti semantik subset instruksi, bukan
  bukti papan/QEMU asli.
- `print`/`println` memakai **semihosting** (`BKPT 0xAB`):
  keluaran terlihat di QEMU `-semihosting` atau debugger.
  Di papan asli **tanpa debugger, `BKPT` memicu HardFault**
  dan program berhenti di handler bawaan (putaran tak
  berujung). Untuk papan asli tanpa debugger, pakai
  `mmio_tulis` ke UART/GPIO papanmu dan hindari `print`,
  atau pasang debugger (OpenOCD/ST-Link) dengan semihosting
  diaktifkan.

## Papan / mesin yang didukung

| Mode | Flash | SP awal | Sasaran |
| --- | --- | --- | --- |
| `cortex-m` | `0x00000000` | `0x20010000` (SRAM 64 KiB) | QEMU `lm3s6965evb` (Cortex-M3), QEMU `mps2-an385` (Cortex-M3) |
| `cortex-m-stm32` | `0x08000000` | `0x20020000` (SRAM 128 KiB) | STM32F407 dan STM32F4 sekelasnya (Cortex-M4) |

Hasilnya berkas firmware mentah `.bin`: 16 kata tabel vektor
(SP awal, Reset, lalu handler bawaan yang sama untuk
NMI/HardFault/MemManage/BusFault/UsageFault/SVCall/
DebugMon/PendSV/SysTick dan slot cadangan), diikuti kode
Reset yang memanggil `fn main()` lalu keluar lewat
semihosting SYS_EXIT (`r0=0x18`, `r1=0x20026`). Tidak ada
inisialisasi clock, `.data`/`.bss` (subset tidak punya
variabel global), FPU, atau interupsi pengguna: CPU berjalan
dengan clock reset bawaan papan.

## Membangun

```bash
export DZECKC_DZECK=$PWD/bootstrap/dzeckc-dzeck
export ASM_DZECK=$PWD/bootstrap/asm-dzeck
export LINK_DZECK=$PWD/bootstrap/link-dzeck
export DZECK_STDLIB=$PWD/stdlib
sh scripts/rantai-dzeck.sh tools/target.dzeck /tmp/dzeck-target

/tmp/dzeck-target cortex-m examples/bare_metal.dzeck firmware.bin
/tmp/dzeck-target cortex-m-stm32 examples/bare_metal.dzeck firmware-stm32.bin
```

## Menjalankan di QEMU

Perlu `qemu-system-arm` (belum terpasang di VM ini; perintah
di bawah belum diverifikasi di sini):

```bash
# Stellaris lm3s6965evb (Cortex-M3), keluaran semihosting ke terminal
qemu-system-arm -M lm3s6965evb -kernel firmware.bin \
    -semihosting -nographic

# MPS2 AN385 (Cortex-M3)
qemu-system-arm -M mps2-an385 -cpu cortex-m3 \
    -kernel firmware.bin -semihosting -nographic
```

Program contoh mencetak `Halo Cortex-M`, `610` (fib(15)),
`55`, `35`, `-3`, `-2`, mengedipkan LED PF0 lm3s6965evb
lewat MMIO, lalu `LED=1` dan `Selesai`, kemudian keluar
sendiri lewat SYS_EXIT.

## Flash ke papan STM32F4

Hasilkan varian `cortex-m-stm32`, lalu salah satu:

```bash
# st-flash (stlink-tools)
st-flash write firmware-stm32.bin 0x08000000

# OpenOCD + ST-Link
openocd -f interface/stlink.cfg -f target/stm32f4x.cfg \
    -c "program firmware-stm32.bin 0x08000000 verify reset exit"
```

Untuk melihat keluaran `print` di papan, jalankan di bawah
debugger dengan semihosting aktif, mis. OpenOCD
`arm semihosting enable` sebelum `resume`, atau
`st-util` + gdb `monitor arm semihosting enable`. Tanpa itu
`BKPT 0xAB` pertama (print pertama) masuk HardFault.

## Subset bahasa

Sama parsernya dengan target subset lain, tetapi codegen
Cortex-M lebih sempit dan menolak sisanya dengan pesan
Indonesia + exit non-nol tanpa berkas keluaran:

- `fn` tingkat atas, wajib `fn main()` tanpa parameter/
  kembalian; maks **4 parameter** (`r0`–`r3`), rekursi boleh.
- Semua nilai `i64` dipotong menjadi **i32** (wrap modulo
  2^32, termasuk literal dan luapan aritmetika).
- `let`/`const`, penugasan dan penugasan majemuk,
  `if`/`else if`/`else` (juga sebagai ekspresi), `while`,
  `loop`, `for` rentang `..` dan `..=`, `break`, `continue`,
  `return`, blok dan shadowing.
- Aritmetika `+ - * / %` (pembagian nol trap eksplisit
  `BKPT #0`; `INT32_MIN / -1` meluap ke `INT32_MIN`, perilaku
  `SDIV` Cortex-M), perbandingan, `&&`/`||` hubung-singkat,
  `!`, negasi, literal integer/bool/char ASCII.
- `print`/`println` satu argumen: i64 (dicetak sebagai i32
  bertanda) atau literal String ASCII langsung.
- Maks **31 slot lokal** per fungsi (parameter + `let` +
  variabel `for`), frame maks 124 byte.
- Belum didukung: struct, array tetap, String/Vec sebagai
  nilai, indeks dinamis, float, generik, closure, metode,
  builtin Termux (`keluar`, `baca`, …), variabel global,
  interupsi, FPU.

Builtin khusus bare metal (nama dicadangkan di mode ini):

```dzeck
mmio_tulis(alamat, nilai);   // str nilai (i32) ke alamat MMIO
let v: i64 = mmio_baca(alamat); // ldr i32 dari alamat MMIO
tidur_putaran(n);            // putaran sibuk n kali (delay kasar)
```

`tidur_putaran` bukan pewaktu presisi: lamanya tergantung
clock CPU (beberapa siklus per putaran). Alamat MMIO tidak
dicek; alamat salah bisa HardFault di papan asli.

Contoh LED STM32F407 Discovery (PD12, hijau) dengan builtin
di atas — belum diuji di papan asli:

```dzeck
fn main() {
    // RCC AHB1ENR: aktifkan clock GPIOD (bit 3).
    mmio_tulis(0x40023830, mmio_baca(0x40023830) + 8);
    // GPIOD MODER: PD12 jadi keluaran (bit 25:24 = 01).
    mmio_tulis(0x40020C00, mmio_baca(0x40020C00) + 16777216);
    let mut i: i64 = 0;
    while i < 10 {
        mmio_tulis(0x40020C18, 4096);        // BSRR: PD12 = 1
        tidur_putaran(500000);
        mmio_tulis(0x40020C18, 4096 * 65536); // BSRR: PD12 = 0
        tidur_putaran(500000);
        i += 1;
    }
}
```

(Subset belum punya operator bitwise, jadi bit dipasang
dengan penjumlahan dengan asumsi bit itu masih 0 sesudah
reset; untuk register yang sudah terisi pakai baca–hitung–
tulis yang setara.)

## Langkah uji papan asli (belum dilakukan)

1. Pasang `qemu-system-arm`, jalankan perintah QEMU di atas,
   cocokkan keluaran contoh persis, lalu tambahkan hasilnya
   ke `scripts/bare-metal-test.sh` (tes sudah menjalankan
   QEMU otomatis bila binary-nya ada).
2. Flash `firmware-stm32.bin` contoh LED STM32 di atas ke
   STM32F407 Discovery dengan `st-flash`/OpenOCD, amati LED
   PD12 berkedip 10 kali.
3. Jalankan contoh `bare_metal.dzeck` varian STM32 di bawah
   OpenOCD dengan semihosting aktif, cocokkan keluaran
   `Halo Cortex-M` … `Selesai` (bagian LED contoh memakai
   register lm3s6965, jadi di STM32 hanya keluaran
   semihosting yang bermakna).
4. Laporkan hasil + revisi papan; baru sesudah itu status
   "belum papan asli" di dokumen ini boleh dicabut.
