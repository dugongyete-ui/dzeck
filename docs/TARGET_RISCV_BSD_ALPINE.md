# Target RISC-V, musl/Alpine, FreeBSD/OpenBSD (fase 75–77)

Status per 2026-12-22. Semua mode baru ada di
`tools/target.dzeck` (subset yang sama dengan mode native
lain: fn tingkat atas, i64, let/penugasan majemuk,
if/while/loop/for rentang, break/continue/return,
aritmetika/perbandingan/`&&`/`||`, rekursi,
`print`/`println` i64 atau literal String, struct sederhana
dan array tetap lokal berindeks literal; di luar subset
ditolak pesan Indonesia + exit non-nol tanpa berkas
keluaran). Tes: `scripts/target-baru-test.sh` +
`scripts/bukti-target-baru.py`.

## 75 — Backend RISC-V (`riscv-exe`)

```sh
target riscv-exe program.dzeck program-riscv
```

- ELF64 little-endian `ET_EXEC`, `e_machine` 243 (RISC-V),
  satu `PT_LOAD` R+X + `PT_GNU_STACK`, tanpa
  `PT_INTERP`/`PT_DYNAMIC` (statis penuh).
- Encoder RV64IM ditulis dalam DZECK: akumulator `a0`,
  argumen `a0`–`a7` (maks 8 parameter), slot lokal di
  `s0-16-(slot+1)*8` (maks 253 slot / frame 2048 byte,
  offset `ld`/`sd` 12 bit), cabang bersyarat berupa branch
  terbalik + `jal` (jangkauan ±1 MiB), alamat string
  `auipc`+`addi`.
- Syscall Linux langsung lewat `ecall`: `write`=64,
  `exit`=93 (`a7`=nomor, `a0`–`a2` argumen). Pembagian/
  sisa nol dan `INT64_MIN / -1` trap `ebreak` (RISC-V asli
  tidak trap, jadi dicek eksplisit agar semantik sama
  dengan target lain).
- Indeks array dinamis dan builtin Termux ditolak (khusus
  `arm64-exe`); String/Vec nilai tetap khusus `wasm`.

Bukti: `examples/target_native.dzeck` (halo + `fib(15)` +
struct/array) dan program stress yang sama dengan
`scripts/target-native-test.sh` (8 argumen, rekursi,
struct/array, `INT64_MIN`/`MAX`, hubung singkat) —
struktur ELF diperiksa `file`/`readelf`, disassembly
`ecall`/`jal`/`auipc` diperiksa llvm-objdump, dan semantik
dibuktikan **simulasi instruksi** subset encoder
(`scripts/bukti-target-baru.py riscv`, syscall
write/exit ditangkap) dengan keluaran persis.

Batas jujur: **belum dijalankan di CPU RISC-V atau
qemu-riscv64 asli** (tidak ada di lingkungan ini), belum ada
bibit bootstrap/compiler penuh RISC-V, belum aarch64-style
builtin (argumen berkas/socket/terminal), dan `e_flags` 0
(tanpa ekstensi C/F; RV64IM polos).

## 76 — musl statis + paket Alpine

Dua jalur:

1. `target linux-musl-exe program.dzeck keluaran` —
   ELF64 x86-64 statis OSABI System V, syscall Linux
   langsung (`write`=1, `exit`=60), **tanpa libc sama
   sekali**, jadi jalan di Alpine/musl maupun glibc.
   Mode ini benar-benar **dieksekusi** di Linux x86-64
   pada tes (contoh + stress, keluaran persis).
2. `packaging/alpine/build-apk.sh` — paket
   `dzeck-<versi>-r0.apk` (apk v2 tanpa tanda tangan)
   berisi rantai DZECK statis (`dzeckc-dzeck`, `asm-dzeck`,
   `link-dzeck`, `dzeck-target`, `dzeckc`,
   `dzeck-halo-statis`) + stdlib/tools/examples.
   `packaging/alpine/APKBUILD` adalah kerangka abuild.

Batas jujur: binary rantai di host glibc adalah statis
glibc (bukan musl murni; di host Alpine gcc=musl-gcc
sehingga musl murni), jembatan Python (`dlopen`) tidak
bekerja di binary statis, executable hasil `link-dzeck`
untuk program pengguna masih dinamis glibc (di Alpine
pakai `dzeck-target linux-musl-exe` untuk subset statis),
paket **belum diuji di Alpine asli**, belum ditandatangani,
dan belum masuk repo resmi Alpine. Detail:
`packaging/alpine/README.md`.

## 77 — FreeBSD/OpenBSD (`freebsd-exe`, `openbsd-exe`)

```sh
target freebsd-exe program.dzeck program-freebsd
target openbsd-exe program.dzeck program-openbsd
```

- ELF64 x86-64 statis `ET_EXEC`, satu `PT_LOAD` R+X +
  `PT_GNU_STACK`, tanpa `PT_INTERP`/`PT_DYNAMIC`.
  FreeBSD: OSABI 9 + `PT_NOTE` ABI tag `"FreeBSD"` versi
  1400000. OpenBSD: OSABI 12.
- Syscall BSD langsung lewat instruksi `syscall`:
  `write`=4, `exit`=1, argumen `rdi`/`rsi`/`rdx` (nomor di
  `rax`, galat lewat carry flag — runtime cetak tidak
  memeriksa galat, sama seperti target native lain).
- Codegen x86-64 yang sama dengan `linux-musl-exe`; hanya
  immediate nomor syscall dan header ELF yang berbeda.

Bukti: struktur ELF/OSABI/note diperiksa
`file`/`readelf`/parser Python, disassembly `syscall`
diperiksa llvm-objdump, dan byte kode dibandingkan dengan
`linux-musl-exe` yang dieksekusi di Linux: identik kecuali
immediate `write` (4 vs 1) dan `exit` (1 vs 60)
(`scripts/bukti-target-baru.py bsd-compare`).

Batas jujur: **belum dijalankan di FreeBSD/OpenBSD asli**
dan belum ada rantai/compiler penuh BSD. Khusus OpenBSD
modern, syscall langsung di luar libc umumnya diblokir
mekanisme pinsyscalls (`PT_OPENBSD_SYSCALLS` belum
ditulis), jadi `openbsd-exe` baru terbukti struktur dan
kemungkinan besar **belum jalan** di OpenBSD asli sampai
segmen itu ditambah dan diuji di mesin OpenBSD. FreeBSD
menerima syscall langsung dari binary statis ber-OSABI
FreeBSD, tetapi itu pun belum dibuktikan di mesin FreeBSD.

## Yang masih butuh perangkat/lingkungan asli

- RISC-V: jalan di qemu-riscv64/perangkat + bibit bootstrap
  RISC-V untuk rantai penuh.
- Alpine: `apk add --allow-untrusted` + jalan rantai di
  Alpine asli, tanda tangan paket, lalu aports.
- BSD: jalan di FreeBSD asli; OpenBSD butuh
  `PT_OPENBSD_SYSCALLS`/pinsyscalls + uji di OpenBSD asli.
