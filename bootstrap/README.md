# Bootstrap DZECK — bibit binary awal

Direktori ini berisi tiga binary Linux x86-64:

| Berkas | Sumber DZECK | Peran |
|--------|--------------|-------|
| `dzeckc-dzeck` | `selfhost/dzeckc.dzeck` (15.832 baris) | compiler DZECK |
| `asm-dzeck` | `tools/asm.dzeck` (2.574 baris) | assembler x86-64 DZECK |
| `link-dzeck` | `tools/link.dzeck` (1.239 baris) | linker ELF DZECK |

## Kenapa binary terlampir? (ayam-telur)

Compiler yang ditulis dalam bahasanya sendiri tetap butuh satu
binary awal untuk pertama kali membangun dirinya — sama seperti
semua bahasa self-hosting. Bibit ini adalah binary awal itu.
Sesudah bibit, seluruh rantai berjalan murni DZECK tanpa Rust
dan tanpa `cc`:

```sh
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh examples/hello.dzeck hello
./hello
```

Bibit diperbarui lagi 2026-12-22 pada batch P0.3 (bug
compiler pengganjal produksi: use-after-move lewat
konkatenasi dalam argumen di blok if kini ditolak E0501,
diagnostik E0xxx ber-baris:kolom + cuplikan + ^ + saran,
resolusi stdlib lewat /proc/self/exe lalu PATH): bibit
lama mengompilasi sumber baru (genA), genA mengompilasi
sumber yang sama (genB, binary bibit sekarang), genB
mengompilasi sumber yang sama lagi menghasilkan binary
identik byte-per-byte (984.696 byte, assembly 4.701.417
byte, titik tetap tercapai), dan rantai dari genB
membangun ulang asm/link identik dengan bibit sebelumnya.
Tes `scripts/compiler-test.sh` 20/20. Sebelumnya bibit
diperbarui lagi 2026-12-22 sesudah sumber compiler
berubah pasca-batch compiler2: bibit lama mengompilasi
sumber baru (genA), genA mengompilasi sumber yang sama
(genB, binary bibit sekarang), dan genB mengompilasi
sumber yang sama lagi menghasilkan binary identik
byte-per-byte (956.008 byte, assembly 4.543.601 byte,
titik tetap tercapai; paritas gen1=gen2 hijau 39/39).
Sebelumnya bibit diperbarui pada batch compiler2 2026-12-22 (flag
opt-in --opt lipat konstanta/cabang/peephole dan --sanitize
cek batas/null/pembagi nol/double-free/laporan leak;
tanpa flag keluaran assembly tidak berubah): compiler lama
mengompilasi sumber baru (gen1), gen1 mengompilasi sumber
yang sama (gen2), binary dan assembly gen1/gen2 identik
byte-per-byte (956.008 byte, assembly 4.537.092 byte).
Tes di `scripts/compiler2-test.sh`. Bibit diperbarui pada integrasi akhir empat batch paralel
2026-12-22 (perbaikan bug negasi uner f64: `-0.25`/`-x`
dulu `neg rax` integer pada bit float sehingga menjadi
-16, kini `xor rax, QWORD PTR [rip+.Lfloat_sign]`
membalik bit tanda): compiler lama mengompilasi sumber
baru (gen1), gen1 mengompilasi sumber yang sama (gen2),
binary dan assembly gen1/gen2 identik byte-per-byte
(927.336 byte, assembly 4.403.464 byte), dan rantai dari
gen2 membangun ulang asm/link identik dengan bibit
sebelumnya. Tes regresi di `scripts/bahasa-baru-test.sh`.
Sebelumnya bibit diperbarui pada batch bahasa (makro sederhana,
operator overload terbatas, atribut cfg/turunan/usang,
escape Unicode diperbaiki, builtin char_ke_kode/
kode_ke_char): compiler lama mengompilasi sumber baru
(genA), genA mengompilasi sumber yang sama (genB), binary
dan assembly genA/genB identik byte-per-byte; sesudah
penggantian nama builtin yang bentrok dengan fungsi
pengguna di tools/asm+link (genC/genD, juga identik),
rantai dari genD membangun ulang asm/link identik dengan
bibit sebelumnya (927.336 byte). Sebelumnya bibit
diperbarui pada tools produksi (saran nama mirip
did-you-mean pada pesan error compiler): compiler lama
mengompilasi sumber baru (genA), genA mengompilasi sumber
yang sama (genB), binary dan assembly genA/genB identik
byte-per-byte (845.400 byte, assembly 4.009.734 byte), dan
rantai dari genB membangun ulang asm/link identik dengan
bibit sebelumnya. Sebelumnya bibit diperbarui pada Batch C data/biner
(perbaikan modul
bersarang: item modul yang diimpor modul lain, mis.
stdlib::base64 mengimpor stdlib::bytes, tidak lagi dimangle
ulang menjadi base64__bytes__Bytes dan salinan gandanya
dibuang, sehingga tipe yang sama bisa dioper antar-modul):
compiler lama mengompilasi sumber baru (genA), genA
mengompilasi sumber yang sama (genB), genA dan genB identik
byte-per-byte, dan rantai dari genB membangun ulang
asm/link identik dengan bibit sebelumnya. Sebelumnya bibit
diperbarui pada kematangan batch 3 (i128/u128, rentang
terbuka/slice, aritmetika pointer, trait default + &dyn, NLL,
lifetime bernama) dengan cara yang sama.

CI (`.github/workflows/ci.yml`) memakai bibit ini, bukan Rust:
memverifikasi hash, menjalankan `scripts/paritas-test.sh`
dengan `PARITAS_AWAL=bootstrap`, lalu membangun ulang ketiga
binary dari sumber `.dzeck` dan membandingkannya byte-per-byte
dengan bibit di sini. Bila sumber berubah, bibit wajib
diperbarui dengan cara yang sama dan hash di bawah diperbarui,
kalau tidak CI gagal pada langkah perbandingan.

## Asal-usul

Ketiga binary dibangun oleh rantai DZECK sendiri
(`scripts/rantai-dzeck.sh`: dzeckc-dzeck -> asm-dzeck ->
link-dzeck, tanpa `cc`) dari sumber `.dzeck` di repo ini.
Generasi pertama rantai itu sendiri awalnya dibibit sekali
dari compiler bootstrap Rust (`target/release/dzeckc`);
sesudahnya rantai DZECK membangun dirinya lagi dan hasilnya
identik byte-per-byte (dibuktikan `scripts/paritas-test.sh`
generasi kedua dan `scripts/bootstrap-test.sh` gen1=gen2).
Bootstrap Rust itu sendiri sudah dihapus dari proyek
(2026-12-22); bibit di sini adalah satu-satunya binary awal.
Jadi tidak ada kode Rust di dalam ketiga binary ini; Rust
hanya pernah menjadi tangga pertama.

## Verifikasi hash

```sh
cd bootstrap
sha256sum -c SHA256SUMS
```

Hash yang diharapkan juga tercatat di `SHA256SUMS`:

- `dzeckc-dzeck` — `222c4ac9e11bd9b617f3c1667a1304cb4d6c10db32b070e57222275cfc07b0a2`
- `asm-dzeck` — `a481db95dad219767641ae358cd85d519ff441c3be40120a6ff87339d350a0e8`
- `link-dzeck` — `0c152b1e0be587adc4cd6b09ec2ff8091375ec3f1c9d2f06bddab412091fa5a6`

Verifikasi terkuat bukan hash, melainkan membangun ulang:
rantai dari bibit ini mengompilasi `selfhost/dzeckc.dzeck`,
`tools/asm.dzeck`, dan `tools/link.dzeck` menjadi binary yang
identik byte-per-byte dengan bibitnya (reproduksibel, sudah
dibuktikan lokal dan dijalankan di CI).

## Batas jujur

- Bibit hanya untuk Linux x86-64 glibc (interpreter
  `/lib64/ld-linux-x86-64.so.2`). Platform lain masih butuh
  bibitnya sendiri; target ARM/Wasm/Windows/macOS ada
  sebagai alat subset DZECK (`tools/target.dzeck`), tetapi
  belum menghasilkan bibit compiler untuk platform itu dan
  belum dijalankan di OS/CPU asli.
- Binary terlampir adalah kepercayaan awal yang tidak bisa
  dihilangkan dari self-hosting mana pun; mitigasinya adalah
  reproduksibilitas byte-per-byte di atas, bukan klaim.
- Compiler Rust di `compiler/` sudah DIHAPUS (2026-12-22)
  sesudah paritas terbukti dan fitur sisanya dipindahkan
  ke tools DZECK (frontend, bindgen, target, debugger);
  bibit di sini adalah satu-satunya binary awal.
