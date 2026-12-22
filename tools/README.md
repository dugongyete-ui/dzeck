# tools DZECK

Perkakas yang ditulis dalam DZECK sendiri. Kompilasi dengan
compiler DZECK (stage2), misalnya:

```sh
# bootstrap Rust sudah dihapus; pakai bibit bootstrap/ + rantai DZECK
DZECKC_DZECK=bootstrap/dzeckc-dzeck ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh tools/fmt.dzeck /tmp/fmt
```

- `buat.dzeck` — CLI `dzeck` seperti create-next-app:
  `dzeck new <nama> [template]` (website bawaan struktur
  `app/` terpecah/blog/toko/booking/game-ular/game-2d/
  gui-audio/android), `dzeck dev [dir] [port] [--senyap]`
  proksi dev: Preview, output rapi + tabel rute, hot reload
  browser + overlay galat untuk app/ maupun satu berkas,
  log request, `dzeck bangun`, `dzeck jalankan`,
  `dzeck template`, `dzeck doctor`, `dzeck info`,
  `dzeck service systemd|docker|semua`. Dipasang installer
  sebagai `bin/dzeck`. Tes `scripts/buat-test.sh`,
  `scripts/dev-ux-test.sh`, `scripts/doctor-test.sh`.
- `tunnel.dzeck` — `dzeck tunnel|share <port>` +
  `dzeck tunnel-server`: reverse-tunnel self-host (token
  tantangan, kuota, kedaluwarsa, reconnect, streaming).
  Tes `scripts/tunnel-test.sh` 10/10 lokal; publik belum
  live. Panduan `docs/TUNNEL.md`.
- `deploy.dzeck` — `dzeck deploy` + daftar/hapus/log/
  rollback/status-deploy + `deploy-server`: platform
  lokal/self-host (chunk+resume, env terenkripsi,
  produksi/pratinjau/rollback). Tes
  `scripts/deploy-test.sh` 12/12 lokal; publik belum live.
  Panduan `docs/DEPLOY.md`.
- `fmt.dzeck` — formatter penuh token-aware: indentasi
  4 spasi per tingkat kurung (termasuk baris lanjutan dan
  rantai metode), spasi operator biner/koma/titik dua,
  uner dan generik rapat (`!x`, `&mut x`, `Vec<Map<..>>`),
  `::`/`.`/rentang rapat, baris kosong beruntun diciutkan,
  string mentah/char/lifetime/komentar tidak diubah isi.
  Idempoten dan tidak menggabung/memecah baris.
  `fmt <berkas.dzeck> [keluaran.dzeck]` (stdout/bentuk lama),
  `fmt -i <berkas>...` di tempat, `fmt --check <berkas>...`
  exit 1 bila belum rapi.
- `uji.dzeck` — runner pengujian: `uji <berkas_uji.dzeck>...`
  atau `uji <direktori>` (menemukan `*_uji.dzeck`,
  `uji_*.dzeck`, `*_test.dzeck` rekursif), kompilasi tiap
  berkas lewat rantai DZECK lalu jalankan, ringkasan
  LULUS/GAGAL per berkas + total, exit 1 bila ada gagal.
  `--saring <teks>`/`--diam` diteruskan ke `stdlib::uji`
  lewat env, `--timeout <detik>`, argumen program uji
  sesudah `--`. Tesnya `scripts/tools-produksi-test.sh`.
- `pkg.dzeck` — package manager: `pkg new <nama>` membuat
  `<nama>/dzeck.toml` + `<nama>/src/main.dzeck` (format dzeck.toml), `pkg add <nama> <versi>` menambah
  dependensi ke `./dzeck.toml`, `pkg list` mendaftarnya.
  Direktori dibuat lewat builtin `run_command` (`mkdir -p`).
- `lsp.dzeck` — server LSP stdio dasar: header
  `Content-Length` + JSON. Menangani `initialize` (balas
  capabilities), `textDocument/didOpen`/`didChange` (kirim
  `publishDiagnostics`: kurung tidak seimbang dan kata kunci
  salah ketik; kosong bila bersih), `shutdown`, dan `exit`.
  Stdin dibaca byte demi byte lewat `getchar` (FFI C) karena
  badan JSON tidak diakhiri newline.
- `kerangka.dzeck` — framework: `buat` (routing berbasis
  berkas app/), `bangun` (satu binary), `dev` (hot reload).
- `target.dzeck` — `wasm|arm64|windows|macos|windows-exe|
  macos-exe|arm64-exe <in.dzeck> <out>` subset i64/String
  literal + struct sederhana/array tetap lokal. Wasm jalan di
  Node; arm64/windows/macos assembly terakit clang;
  windows-exe/macos-exe/arm64-exe menulis executable native
  langsung (PE32+ KERNEL32 / Mach-O libSystem / ELF AArch64
  statis syscall) tanpa clang/cc. Belum jalan di Windows/
  macOS/ARM asli: bukti mock KERNEL32/libSystem di Linux +
  simulasi instruksi ARM, `scripts/target-native-test.sh`
  14/14. Contoh: `examples/target_native.dzeck`.
- `frontend.dzeck` —
  `python|js|c|go|rust|java|php|ruby|ts|kotlin|swift|dart <in>
  <out.dzeck>` subset dua belas bahasa (fungsi/rekursi,
  variabel, if/else, for rentang, while, cetak; alias
  `typescript` = `ts`); di luar subset ditolak pesan Indonesia
  + nomor baris. Contoh `examples/frontend/`, tes
  `scripts/support-all-test.sh` + `scripts/support-all2-test.sh`.
- `bindgen.dzeck` — `<header.h> <out.dzeck>` dan
  `--emit-header <in.dzeck> <out.h>`.
- `pkg.dzeck` v2 (ala mooncakes.io): `login`, `publish`,
  `install <pemilik/nama> <syarat> <url>` (resolver MVS
  transitif + `dzeck.lock` + verifikasi checksum SHA256),
  `update`, `remove`, `search`, `view`, `tree`, `deprecate`.
  Server registry `examples/registry.dzeck` (akun/token hash,
  namespace, semver wajib naik, homepage, docs). Panduan:
  `docs/EKOSISTEM.md`, tes `scripts/ekosistem-test.sh`.
- `tanda_paket.dzeck` — CLI tanda tangan paket/SBOM/
  provenance (fase 84): `buat-kunci <berkas>` (acak
  getrandom, chmod 600, menolak menimpa), `sbom <dir-paket>
  [keluar]`, `tandatangani <dir-paket> <kunci> [dir-keluar]`
  menulis `.sbom.json`+`.provenance.json`+`.tanda.json`,
  `verifikasi <dir-paket> <kunci> <berkas-tanda>` keluar 1
  bila berkas/SBOM/provenance/tanda diubah. `pkg publish`
  ikut menandatangani bila env `DZECK_KUNCI_TANDA` diatur;
  `pkg install` memverifikasi bila `DZECK_KUNCI_VERIFIKASI`
  diatur dan mewajibkannya dengan `DZECK_WAJIB_TANDA=1`.
  Tes `scripts/tanda-fuzz-audit-test.sh`.
- `doc.dzeck` — dokumentasi HTML dari `///` + item `pub`:
  `doc <dir-paket|berkas.dzeck> [keluaran.html]`.
- `indeks_dok.dzeck` — indeks pencarian dokumentasi:
  `indeks_dok buat <keluaran.json> <berkas.md>...` menulis
  indeks JSON `stdlib::cari_dok` (judul dari baris `#`
  pertama) untuk pencarian sisi klien situs statis;
  `indeks_dok cari <kueri> <berkas.md>...` hasil
  berperingkat + saran. `docs/indeks-cari.json` dibangkitkan
  dari `docs/*.md` dan dimuat `docs/index.html`. Panduan
  `docs/SITUS.md`, tes `scripts/situs-test.sh`.
- `debug.dzeck` — debugger DZECK: `debug <berkas.dzeck>
  [--jejak] [--break <baris>]...` kompilasi rantai DZECK,
  jalankan, laporan exit/panic(101)/sinyal; jejak/breakpoint
  lewat instrumentasi sumber (bukan ptrace/inspect variabel).
- `lint.dzeck` — linter: `lint [--config <berkas>]
  [--tolak|--peringatan|--izinkan <aturan>]... <berkas>...`
  Aturan `tidak-terpakai` (let/for/parameter tak dirujuk,
  awalan `_` dikecualikan), `bayangan` (deklarasi menutupi
  nama aktif, termasuk parameter), `nama` (snake_case
  fn/variabel, PascalCase struct/enum/trait,
  UPPER_SNAKE_CASE const). Tingkat per aturan dari
  `--config`/`./dzeck-lint.toml` (`aturan = "tolak"`) atau
  CLI; `// lint-izinkan: <aturan>` mengecualikan baris
  berikutnya. Analisis token satu berkas, bukan scope/tipe
  compiler; binding pola match dan parameter closure belum
  diperiksa. Tes `scripts/tools2-test.sh`.
- `cakupan.dzeck` — cakupan baris: `cakupan <berkas.dzeck>
  [--gagal-di-bawah <persen>] [-- <argumen>...]` menyisipkan
  penanda sebelum tiap baris pernyataan, kompilasi rantai
  DZECK, jalankan, laporkan persen tercakup + baris yang
  belum. Heuristik baris pernyataan, bukan cakupan cabang;
  pernyataan sebaris dengan kurung pembuka dan lengan match
  sebaris tidak dihitung tersendiri.
- `profil.dzeck` — profiler sederhana: `profil
  <berkas.dzeck> [-- <argumen>...]` membungkus fn tingkat
  atas dengan pencatat `time_ms()`, laporkan panggilan/
  total/rata-rata/maks per fungsi (waktu inklusif, resolusi
  1 ms). Metode impl, fn bersarang, dan pola parameter
  dilewati (dilaporkan jumlahnya); fungsi yang keluar lewat
  `exit()`/panic tidak tercatat; bukan sampling CPU/memori
  dan tanpa flamegraph.

- `dzeckup.dzeck` — manajer versi (fase 51): `dzeckup
  pasang|perbarui <versi> --dari <dir|tarball.tar.gz>
  [--sha256 <hash>] [--tanpa-aktif] [--timpa]`,
  `rollback`, `pakai <versi>`, `daftar`, `aktif`,
  `hapus <versi>`. Offline dari sumber lokal; tarball wajib
  hash + ditolak path absolut/`..`/symlink, hash bibit
  bootstrap diverifikasi, staging lalu tukar utuh, shim
  `bin/` mengikuti versi aktif di `DZECKUP_HOME` (bawaan
  `~/.local/dzeckup`). Panduan `docs/CLI_LANJUT.md`, tes
  `scripts/cli-lanjut-test.sh`.
- `lengkap.dzeck` — shell completion + man page (fase 52):
  `lengkap bash|zsh|fish`, `lengkap pasang <shell>
  [--tujuan <dir>]`, `lengkap man [nama]`,
  `lengkap pasang-man [--tujuan <dir>]`. Completion
  dzeck/dzeckc/dzeckup (versi terpasang dinamis)/
  dzeck-repl/lengkap/tools lain; man page Indonesia
  dzeck/dzeckup/dzeck-repl/lengkap(1). Teks tertanam per
  baris (literal raksasa membuat compiler sangat lambat).
- `repl.dzeck` — REPL interaktif (fase 54), binary
  `dzeck-repl`: ekspresi `=> nilai`, pernyataan/deklarasi
  bertahan antar entri, multiline prompt `...>`, riwayat
  berkas + editor baris terminal (panah/Tab/Ctrl-C/D),
  perintah `:bantuan/:keluar/:riwayat/:reset/:tampil/
  :simpan/:versi`, mode `-e`. Tiap entri mengompilasi ulang
  sesi lewat rantai DZECK; entri gagal dibatalkan.

Cache inkremental rantai ada di `scripts/rantai-dzeck.sh`:
kunci SHA-256 atas isi sumber, modul transitif
(`mod`/`use`/`use stdlib::`), path, dan hash ketiga binary
rantai; build kedua menyalin executable identik dari
`$DZECK_CACHE_DIR` atau `${XDG_CACHE_HOME:-$HOME/.cache}/
dzeck-rantai` tanpa kompilasi ulang. Ubah sumber/modul/
binary mengubah kunci. `DZECK_TANPA_CACHE=1` mematikan
cache (wajib untuk tes paritas yang membuktikan kompilasi
ulang sungguhan).
