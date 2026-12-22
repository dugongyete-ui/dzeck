# CLI Lanjutan: dzeckup, Completion/Man, REPL

Tiga perkakas CLI DZECK yang ditulis dalam DZECK sendiri
(`tools/dzeckup.dzeck`, `tools/lengkap.dzeck`,
`tools/repl.dzeck`), dibangun rantai DZECK tanpa cc, dengan
pesan galat Bahasa Indonesia. Tesnya
`scripts/cli-lanjut-test.sh` (offline penuh).

## dzeckup — manajer versi (fase 51)

```sh
dzeckup pasang 2.2.0 --dari ~/dzeck
dzeckup perbarui 2.3.0 --dari ~/dzeck-2.3.0.tar.gz --sha256 <hash>
dzeckup rollback
dzeckup daftar
dzeckup pakai 2.2.0
dzeckup aktif
dzeckup hapus 2.2.0
dzeckup bantuan
```

- Sumber pemasangan **lokal dan offline**: direktori
  checkout/tarball terekstrak, atau berkas `.tar.gz`.
  `dzeckup` tidak mengunduh apa pun; `--dari https://...`
  ditolak dengan pesan jelas (unduh tarballnya dulu).
- Tarball wajib `--sha256` (fail-closed) dan ditolak bila
  berisi path absolut, `..`, symlink, atau hardlink. Hash
  bibit `bootstrap/SHA256SUMS` selalu diverifikasi; tanpa
  `sha256sum` pemasangan berhenti.
- Tata letak di `DZECKUP_HOME` (bawaan `~/.local/dzeckup`):
  `versi/<versi>/` per instalasi, symlink `aktif`, shim
  `bin/` (`dzeck`, `dzeckc`, `dzeckup`, `dzeck-repl`,
  `lengkap`, `pkg`, `doc`, `fmt`, plus rantai
  `dzeckc-dzeck`/`asm-dzeck`/`link-dzeck`) yang mengikuti
  versi aktif, `aktif.txt`, dan `riwayat.txt` (tumpukan
  versi sebelumnya untuk rollback). Tambahkan
  `<DZECKUP_HOME>/bin` ke `PATH`.
- Instalasi dibangun di staging lalu ditukar utuh: gagal di
  tengah tidak merusak versi aktif. Tools
  pkg/doc/fmt/dzeckup/dzeck-repl/lengkap dibangun dari
  sumber `.dzeck` oleh rantai versi itu sendiri bila ada di
  sumber (versi lama tanpa tools tersebut tetap terpasang),
  dan uji asap `examples/hello.dzeck` dijalankan bila ada.
- `perbarui` = pasang + aktifkan, wajib sudah ada versi
  aktif yang berbeda; versi lama dicatat. `rollback`
  kembali ke versi aktif sebelumnya; rollback sekali lagi
  kembali ke versi sebelum rollback (toggle). `pasang
  --tanpa-aktif` memasang tanpa mengaktifkan, `--timpa`
  mengganti versi sama yang tidak sedang aktif.
- Bila `DZECKUP_HOME` tidak disetel dan `dzeckup`
  dijalankan dari shim/binary instalasi, rumahnya dideteksi
  dari lokasi executable. Alias Inggris diterima
  (install/update/use/list/current/remove/help/version).
- Batas: bergantung alat shell POSIX (`sh`, `cp`, `mv`,
  `ln`, `tar`, `sha256sum`); target Linux x86-64 seperti
  bibit bootstrap; belum ada kanal online/daftar versi
  jarak jauh.

## lengkap — shell completion + man page (fase 52)

```sh
lengkap pasang bash        # ~/.local/share/bash-completion/completions/
lengkap pasang zsh         # ~/.local/share/zsh/site-functions/_dzeck
lengkap pasang fish        # ~/.config/fish/completions/
lengkap pasang-man         # ~/.local/share/man/man1/*.1
man dzeckup
lengkap bash               # cetak skrip saja
lengkap man dzeck-repl     # cetak man page (roff) saja
```

Completion mencakup `dzeck`/`dzeckc` (berkas `.dzeck`,
`-o`), `dzeckup` (subperintah, `--dari`/`--sha256`, dan
versi terpasang dinamis dari
`${DZECKUP_HOME:-~/.local/dzeckup}/versi` untuk
`pakai`/`hapus`), `dzeck-repl` (opsi), `lengkap` sendiri,
dan tools pkg/fmt/doc/uji/debug/lint/cakupan/profil/
kerangka/target/frontend/bindgen/lsp/indeks_dok (berkas
`.dzeck`). Untuk zsh, `pasang` mencetak baris `fpath` +
`compinit` yang perlu ditambahkan ke `.zshrc`. Opsi
`--tujuan <dir>` mengubah akar pemasangan (bawaan `$HOME`).

Man page berbahasa Indonesia: `dzeck(1)`, `dzeckup(1)`,
`dzeck-repl(1)`, `lengkap(1)`.

Batas: isi completion/man adalah teks tertanam di
`tools/lengkap.dzeck` (per baris sebagai konkatenasi string
kecil, karena literal string besar membuat compiler DZECK
sangat lambat); bila subperintah/opsi tool berubah,
perbarui di sana juga. Nama berkas ber-spasi pada completion
bash bisa terpotong (compgen klasik).

## dzeck-repl — REPL interaktif (fase 54)

```sh
dzeck-repl
dzeck-repl -e 'let y: i64 = 7;' -e 'y * 6'
```

```text
DZECK REPL — ketik :bantuan untuk bantuan, :keluar untuk keluar.
dzeck> let x: i64 = 5;
dzeck> x * 3
=> 15
dzeck> fn tambah(a: i64, b: i64) -> i64 {
...>     return a + b;
...> }
OK: fn tambah terdefinisi
dzeck> tambah(x, 10)
=> 15
dzeck> :keluar
Sampai jumpa.
```

- Entri diklasifikasikan otomatis: **ekspresi** dicetak
  sebagai `=> nilai`, **pernyataan** (`let`, penugasan,
  `if`/`for`/`while`/`match`, `println(...)`) disimpan
  sehingga variabel bertahan, **deklarasi**
  (`fn`/`struct`/`enum`/`trait`/`impl`/`const`/`use`/`mod`)
  disimpan di tingkat atas. `let` baru menaungi `let` lama.
- **Multiline**: entri yang kurungnya belum seimbang (di
  luar string/komentar) atau berakhir operator dilanjutkan
  dengan prompt `...>`.
- **Riwayat**: disimpan di `~/.dzeck_repl_riwayat`
  (`DZECK_REPL_RIWAYAT`/`--riwayat`, matikan dengan
  `--tanpa-riwayat`), dimuat lagi sesi berikut, entri
  multiline disimpan satu baris ter-escape. Di terminal
  sungguhan: editor baris mode mentah dengan panah
  atas/bawah (riwayat), kiri/kanan, Home/End,
  Ctrl-A/E/K/U/W/L, Ctrl-C membatalkan entri, Ctrl-D
  keluar, Tab melengkapi kata kunci/perintah/nama
  deklarasi sesi.
- Perintah sesi: `:bantuan`, `:keluar`, `:riwayat`,
  `:reset`, `:tampil` (program sesi), `:simpan <berkas>`,
  `:versi`.
- Mode `-e/--eval` menilai kode tanpa interaktif (berbagi
  sesi antar `-e`), keluar 1 bila ada entri gagal; sesi
  interaktif selalu keluar 0. `--tanpa-prompt` untuk pipa.

Cara kerja dan batas jujur: DZECK bahasa terkompilasi, jadi
tiap entri mengompilasi ulang seluruh sesi (deklarasi +
`main` berisi pernyataan bersarang per entri) lewat rantai
DZECK lalu menjalankannya; hanya keluaran entri baru yang
ditampilkan (penanda tak-terbuffer + `fflush` sebelum
penanda, supaya urutan stdout/stderr benar di pipa).
Akibatnya efek samping pernyataan lama (tulis berkas,
dsb.) terjadi lagi tiap entri baru, stdin program sesi
adalah `/dev/null`, dan `exit()` di entri ditolak (pakai
`:keluar`). Entri yang gagal kompilasi, runtime (termasuk
panic), atau melewati batas `DZECK_REPL_TIMEOUT` detik
(bawaan 10, 0 = tanpa batas, butuh perintah `timeout`)
dibatalkan dan sesi tidak berubah. Deklarasi tidak dapat
didefinisikan ulang (galat compiler); pakai `:reset`.
Hasil ekspresi dicetak lewat `to_string`: tipe tanpa
`to_string` (Vec/Map/struct/void) dicoba sebagai
pernyataan; cetak sendiri dengan `println` untuk tipe itu.
