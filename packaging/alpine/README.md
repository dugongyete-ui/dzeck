# Paket Alpine DZECK — status jujur (fase 76)

## Yang ada

- `build-apk.sh [dir-keluaran]` membangun
  `dzeck-<versi>-r0.apk` (format apk v2: segmen
  `control.tar.gz` berisi `.PKGINFO` + `datahash`, disambung
  `data.tar.gz`) berisi rantai DZECK x86-64 **statis**:
  `dzeckc-dzeck`, `asm-dzeck`, `link-dzeck`, `dzeck-target`,
  pembungkus `dzeckc`, contoh `dzeck-halo-statis`, plus
  stdlib/tools/examples/dokumen di `/usr/share/dzeck`.
- Sumber `.dzeck` dikompilasi compiler bibit bootstrap
  (tidak diubah) → `.s` → `.o` → `gcc -static`. Di host
  glibc hasilnya statis glibc, **bukan musl murni**, tetapi
  tanpa `PT_INTERP` sehingga jalan di Alpine/musl maupun
  glibc. Di host Alpine, `gcc` adalah musl-gcc dan hasilnya
  statis musl murni.
- `dzeck-halo-statis` dibuat mode `linux-musl-exe`
  `tools/target.dzeck`: syscall Linux langsung, tanpa libc
  sama sekali.
- `APKBUILD` adalah kerangka abuild (belum diuji abuild);
  ia butuh rantai statis yang sudah terpasang sebagai seed
  karena bibit `bootstrap/` dinamis glibc tidak jalan di
  Alpine.

Pasang (tanpa tanda tangan, belum repo resmi):

```sh
apk add --allow-untrusted ./dzeck-2.2.2-r0.apk
dzeck-halo-statis
```

## Batas jujur

- **Belum diuji di Alpine asli** (tidak ada Alpine di
  lingkungan pengembangan ini) dan belum masuk repo resmi
  Alpine/aports; paket tidak ditandatangani.
- Binary statis glibc: peringatan linker `dlopen` berarti
  jembatan Python tidak bekerja di binary statis ini.
- Executable program pengguna hasil `dzeckc -o`
  (link-dzeck) masih dinamis glibc, jadi di Alpine belum
  tentu jalan. Program subset yang statis dan jalan di
  Alpine dibuat dengan
  `dzeck-target linux-musl-exe program.dzeck keluaran`
  (subset i64/String literal, lihat
  `docs/TARGET_RISCV_BSD_ALPINE.md`).
- Arsitektur x86_64 saja; aarch64/riscv64 Alpine belum.

Bukti lokal: `scripts/target-baru-test.sh` membangun .apk,
memeriksa dua segmen gzip + `.PKGINFO`/`datahash`,
mengekstraknya, memastikan binary tanpa `PT_INTERP`, lalu
menjalankan `dzeck-halo-statis` dan rantai statis
`dzeckc-dzeck`+`asm-dzeck` di Linux x86-64 ini.
