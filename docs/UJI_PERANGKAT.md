# Panduan uji perangkat DZECK

Panduan langkah demi langkah untuk membuktikan DZECK di
perangkat/OS/akun asli, di luar VM pengembangan. Isinya
**persis enam fase berstatus _butuh perangkat_** di
[FASE_100.md](FASE_100.md) — fase **66, 68, 70, 71, 72,
73** — ditambah uji perangkat untuk fase yang sudah
_selesai sebagian_ atau _belum_ tetapi bukti perangkatnya
kurang: **APK Android fase 65, Termux 2.2.2 (lanjutan fase
64), GPU fase 59, bare metal fase 78**.

Aturan status proyek: fase _butuh perangkat_ **tidak boleh**
naik status hanya dengan mock/simulasi/struktur berkas.
Buktinya harus dari perangkat aslinya, dan panduan ini
menyebut persis bukti apa yang diminta per fase.

## Ringkasan: mana yang bisa sekarang

Pemilik perangkat saat panduan ini ditulis: dzeck, HP
**Infinix NOTE (Android, Termux sudah terpasang dan
terbukti `pkg install dzeck` 2.2.0 + `dzeck-halo`
`fib(20) = 6765` pada 2026-12-22)**.

| Uji | Fase | Bisa sekarang? | Perangkat/akun yang dibutuhkan |
|-----|------|----------------|--------------------------------|
| Termux 2.2.2: website/ular/jalankan contoh3 | 64 (lanjutan) | **Ya, HP Infinix sekarang** | Termux yang sudah ada |
| Pasang APK contoh | 65 | **Ya, HP Infinix sekarang** | Berkas `dist/dzeck-android-contoh.apk` dikirim ke HP |
| API kamera/GPS/notifikasi/penyimpanan | 68 | Belum — API native-nya belum ada | HP Android yang sama, **sesudah** API diimplementasikan |
| iOS aplikasi contoh | 66 | Belum — target iOS belum ada | iPhone + Mac (Xcode), sesudah target iOS ada |
| Play Store / TestFlight | 70 | Belum — AAB/tanda v2 + akun belum ada | Akun Play Console / Apple Developer |
| Windows `.exe` + installer | 71 | Bila ada PC Windows | Windows 10/11 x86-64 asli |
| macOS binary + Gatekeeper | 72 | Bila ada Mac | macOS asli (Intel, atau Apple Silicon + Rosetta 2) |
| ARM64 Linux / Raspberry Pi + bibit | 73 | Bila ada Pi/perangkat ARM64 Linux | Raspberry Pi OS 64-bit atau sejenis |
| GPU segitiga OpenGL/Vulkan | 59 | Bila ada komputer ber-GPU | Binding ada, terbukti llvmpipe Xvfb; perlu GPU fisik/layar asli |
| Bare metal Cortex-M | 78 | Bila ada papan/QEMU | Target ada, terbukti simulasi; perlu QEMU/papan STM32F4 asli |

"Belum" di tabel bukan berarti panduannya kosong: tiap
bagian di bawah tetap memberi tujuan, prasyarat, langkah
persis, hasil yang diharapkan, dan cara melaporkan —
supaya begitu implementasinya mendarat, ujinya tinggal
dijalankan tanpa menyusun ulang. Yang **tidak** boleh:
menjalankan langkah masa depan itu sekarang lalu mengklaim
fasenya terbukti.

## Cara melaporkan balik (berlaku semua uji)

Kirim ke pemelihara (chat/issue) untuk tiap uji:

1. **Perangkat persis**: model, versi OS, arsitektur
   (`uname -m` di terminal bila ada).
2. **Artefak persis**: nama berkas + versi + hash
   (`sha256sum <berkas>` di Linux/Termux,
   `Get-FileHash <berkas>` di PowerShell,
   `shasum -a 256 <berkas>` di macOS).
3. **Keluaran apa adanya**: salin teks terminal utuh
   (jangan diringkas), plus tangkapan layar untuk yang
   tampil di layar.
4. **Gagal pun dilaporkan apa adanya**: pesan galat persis
   + langkah ke berapa. Kegagalan di perangkat asli adalah
   bukti berharga, bukan aib.

Keamanan: jangan kirim token/kata sandi/kunci; potong
notifikasi pribadi dari tangkapan layar; koordinat GPS
cukup dibulatkan 2 angka desimal. Hanya pasang berkas yang
hash-nya cocok dengan yang diberikan pemelihara, dan hanya
izinkan instalasi dari sumber itu — jangan mematikan
perlindungan perangkat secara global.

---

## Bagian A — Bisa dilakukan sekarang dengan HP Infinix

### A1. Termux 2.2.2: upgrade + website + ular + jalankan contoh3 (lanjutan fase 64)

- **Tujuan**: membuktikan di perangkat asli jalur upgrade
  paket dan tiga program yang belum terbukti di perangkat
  (`dzeck-website`, `dzeck-ular`, `dzeck-jalankan`).
  `dzeck-halo` 2.2.0 sudah terbukti 2026-12-22.
- **Prasyarat**: Termux terpasang; sumber apt DZECK sudah
  ditambahkan (kalau belum, ikuti
  [TERMUX.md](TERMUX.md) bagian "Pasang seperti python");
  koneksi internet untuk `pkg update`.
- **Langkah persis** (di Termux, satu per satu):

  ```bash
  pkg update
  pkg upgrade
  pkg install dzeck
  dzeck-termux versi
  dzeck-halo
  uname -m
  ```

  Jawab `Y` bila `pkg upgrade` bertanya. Lalu website —
  jalankan server, **biarkan sesi Termux ini terbuka**:

  ```bash
  dzeck-website
  ```

  Buka browser HP ke `http://localhost:8080`, lalu
  `http://localhost:8080/api/halo`. Atau dari sesi Termux
  kedua (geser dari tepi kiri → New session):

  ```bash
  curl -s http://localhost:8080/api/halo
  ```

  Kembali ke sesi server, berhenti dengan `Ctrl+C`. Lalu
  ular dan interpreter:

  ```bash
  dzeck-ular --demo
  dzeck-ular
  dzeck-jalankan $PREFIX/share/dzeck/examples/termux/contoh3.dzeck
  ```

  Di `dzeck-ular` interaktif: gerak dengan **WASD**,
  keluar dengan **q**.

- **Hasil yang diharapkan persis**:

  ```text
  dzeck 2.2.2 (Termux aarch64, subset ARM64)
  Halo dari DZECK di Termux aarch64!
  fib(20) = 6765
  argumen: 0
  Coba juga: dzeck-website, dzeck-ular, dzeck-jalankan
  aarch64
  ```

  Server mencetak `DZECK website di http://localhost:8080`
  lalu `Berhenti dengan Ctrl+C`. Browser menampilkan judul
  **"Halo dari DZECK di Termux aarch64"**; `/api/halo`
  mengembalikan persis:

  ```text
  {"pesan":"Halo dari DZECK","target":"termux-aarch64"}
  ```

  `dzeck-ular --demo` berakhir dengan baris
  `Demo selesai. Skor: 50 Langkah: 80`. Ular interaktif
  menampilkan papan berjudul `Ular DZECK` dan sesudah `q`
  mencetak `Skor akhir: <skor>`. `contoh3.dzeck` mencetak
  persis 32 baris ini:

  ```text
  42
  123
  142
  81
  49
  42
  1023
  81
  155.64
  3
  10
  1.5
  9.5
  12
  1024
  2.5
  parse gagal
  pi kira-kira 3.14
  7.5
  95
  2
  ada Budi
  1
  -1
  tidak kosong
  42
  DZECK
  Trofi
  123
  8
  83
  31
  ```

- **Laporkan balik**: tangkapan layar browser website +
  papan ular, salinan teks keluaran `dzeck-termux versi`,
  `dzeck-halo`, dan `contoh3.dzeck`, versi Android + model
  Infinix NOTE persisnya. Bila `pkg upgrade` gagal,
  salin pesan galatnya utuh.
- **Bila lulus**: fase 64 tetap _selesai sebagian_, tetapi
  sisanya menyempit — bukti perangkat website/ular/
  interpreter + jalur upgrade 2.2.2 terpenuhi; sisa fase 64
  tinggal compiler penuh ARM64.

### A2. Fase 65 — APK Android contoh dipasang di HP asli

- **Tujuan**: membuktikan APK hasil builder DZECK (tanpa
  SDK/NDK: manifest biner, DEX loader WebView,
  `libdzeck.so` ARM64, tanda JAR v1) benar-benar terpasang
  dan jalan di HP Android asli. Di VM baru terbukti
  struktur + simulasi (`scripts/android-test.sh` 10/10).
- **Prasyarat**: berkas `dist/dzeck-android-contoh.apk`
  dari repo dikirim ke HP (chat/USB/unduhan); HP ARM64
  Android 8.0+ (`min_sdk 26`); izin "instal aplikasi tak
  dikenal" untuk aplikasi pengelola berkas/browser yang
  dipakai — hanya untuk sumber itu. Catatan jujur: APK ini
  `targetSdk 28`, tanda tangan debug sementara, untuk
  sideload uji — bukan rilis Play Store.
- **Langkah persis**:
  1. Di komputer/VM catat hash berkas yang dikirim:
     `sha256sum dist/dzeck-android-contoh.apk`.
  2. Di HP, ketuk berkas APK → **Install/Pasang**. Bila
     Android memblokir, ikuti dialognya ke Pengaturan dan
     izinkan sumber tersebut, lalu ulangi.
  3. Ketuk **Open/Buka** (atau ikon **Aplikasi DZECK**).
  4. Tunggu layar pemuat berpindah sendiri ke UI aplikasi.
  5. Ketuk tombol **Tes API DZECK**.
  6. Ketuk menu **Tentang**, lalu menu **API**, lalu
     **Beranda**.
  7. Tutup aplikasi dari recent apps, buka lagi sekali
     (uji buka kedua).
  8. Sesudah selesai boleh copot: tekan lama ikon →
     Uninstall. Laporkan bila pencopotan bermasalah.
  - Alternatif bila ada komputer + `adb`:
    `adb install -r dzeck-android-contoh.apk` lalu
    `adb shell am start -n id.dzeck.app/id.dzeck.app.MainActivity`.
- **Hasil yang diharapkan persis**: layar pemuat
  **"Aplikasi DZECK"** + "Menyalakan server native DZECK…",
  lalu berpindah otomatis ke halaman berjudul
  **"Aplikasi DZECK saya"** dengan teks "UI ini dilayani
  libdzeck.so ARM64 hasil target DZECK di dalam APK
  Android." Tombol **Tes API DZECK** memunculkan alert
  `Halo dari DZECK`. Menu **Tentang** menampilkan
  "Tentang DZECK"; menu **API** menampilkan persis
  `{"pesan":"Halo dari DZECK","target":"android-arm64"}`.
- **Laporkan balik**: tangkapan layar (1) dialog instalasi,
  (2) layar pemuat, (3) halaman utama, (4) alert API;
  model HP + versi Android; hash APK. Bila gagal: pesan
  persisnya ("App not installed", layar pemuat berhenti di
  "Server native belum menjawab; tetap mencoba…", aplikasi
  langsung tertutup, dll.) + langkah ke berapa. Bila ada
  `adb`, lampirkan `adb logcat -d | tail -n 100` sesudah
  kegagalan.
- **Bila lulus**: sisa fase 65 "belum dipasang di HP
  Android asli" terhapus. Fase 65 tetap _selesai sebagian_
  (sisa: Signature Scheme v2/AAB, target SDK modern, API
  perangkat native, Play Store) — bukan selesai penuh.

---

## Bagian B — Enam fase butuh perangkat

### Fase 71 — Windows: `.exe` hasil DZECK jalan di Windows asli + installer

- **Tujuan**: membuktikan PE32+ x86-64 hasil target
  `windows-exe` (`tools/target.dzeck`, impor KERNEL32)
  jalan di Windows asli. Di VM baru terbukti struktur +
  kode mesin jalan lawan mock KERNEL32 di Linux
  (`scripts/target-native-test.sh`). Installer
  `packaging/windows/install.ps1` masih struktur: zip
  rilis belum berisi `.exe` compiler.
- **Prasyarat**: PC Windows 10/11 x86-64 asli (bukan
  Wine/VM Linux); berkas `halo.exe` dibuat pemelihara di
  Linux dengan
  `target windows-exe examples/target_native.dzeck halo.exe`
  lalu dikirim beserta hash SHA-256-nya.
- **Langkah persis** (PowerShell, di folder berkas):

  ```powershell
  Get-FileHash .\halo.exe -Algorithm SHA256
  .\halo.exe
  echo $LASTEXITCODE
  ```

  Bila SmartScreen memblokir ("Windows protected your
  PC"): **hanya** bila hash cocok dengan yang diberikan
  pemelihara, klik **More info → Run anyway**, dan catat
  bahwa peringatan itu muncul (binary belum bertanda
  tangan). Uji installer terpisah: ekstrak zip rilis
  Windows, jalankan `install.bat`, buka terminal baru,
  periksa `%LOCALAPPDATA%\DZECK` dan PATH.
- **Hasil yang diharapkan persis** dari `halo.exe`:

  ```text
  Halo Native
  610
  70
  -42
  ```

  dan kode keluar `0`. Installer tanpa `bin\dzeckc-dzeck.exe`
  mencetak persis "DZECK Windows: binary native belum
  tersedia di paket ini." — itu perilaku jujur saat ini,
  bukan kegagalan uji `.exe` subset.
- **Laporkan balik**: versi Windows (`winver`), hash,
  salinan keluaran PowerShell utuh, tangkapan layar
  SmartScreen bila muncul, hasil uji installer.
- **Bila lulus**: fase 71 _butuh perangkat_ →
  _selesai sebagian_ (exe subset terbukti di Windows asli;
  sisa: compiler penuh Windows, installer Inno/NSIS,
  winget, tanda tangan kode).

### Fase 72 — macOS: binary jalan di macOS asli + notarization

- **Tujuan**: membuktikan Mach-O x86-64 hasil target
  `macos-exe` (LC_MAIN + impor libSystem) jalan di Mac
  asli. Di VM baru struktur + mock libSystem. Formula
  Homebrew `packaging/macos/dzeck.rb` masih kerangka
  (sha256 placeholder, `odie` bila binary belum ada) dan
  notarization belum ada (butuh Apple Developer ID).
- **Prasyarat**: Mac asli; binary `halo-macos` dibuat
  pemelihara dengan
  `target macos-exe examples/target_native.dzeck halo-macos`
  + hash-nya. Binary ini **x86-64**: di Mac Intel jalan
  langsung; di Apple Silicon butuh Rosetta 2
  (`softwareupdate --install-rosetta`).
- **Langkah persis** (Terminal):

  ```bash
  shasum -a 256 halo-macos
  chmod +x halo-macos
  ./halo-macos
  echo $?
  uname -m
  sw_vers
  ```

  Bila Gatekeeper memblokir ("cannot be opened because
  the developer cannot be verified"): catat pesannya,
  lalu **hanya** bila hash cocok, lepas karantina berkas
  uji ini saja dan ulangi:

  ```bash
  xattr -d com.apple.quarantine halo-macos
  ./halo-macos
  codesign -dv halo-macos
  spctl --assess --type execute halo-macos
  ```

- **Hasil yang diharapkan persis**: keluaran sama dengan
  Windows di atas (`Halo Native` / `610` / `70` / `-42`),
  kode keluar `0`. `codesign`/`spctl` saat ini diharapkan
  melaporkan **belum bertanda tangan / ditolak** — catat
  apa adanya; itu bukti sisa notarization, bukan kegagalan
  uji jalan.
- **Laporkan balik**: `sw_vers`, `uname -m` (x86_64 atau
  arm64+Rosetta), hash, keluaran utuh, tangkapan layar
  dialog Gatekeeper bila muncul.
- **Bila lulus**: fase 72 _butuh perangkat_ →
  _selesai sebagian_ (binary subset terbukti di Mac asli;
  sisa: binary Apple Silicon native, compiler penuh,
  Homebrew tap nyata, notarization).

### Fase 73 — ARM64 Linux: jalan di perangkat + bibit bootstrap ARM64

- **Tujuan**: dua bukti terpisah. (1) ELF AArch64 statis
  hasil `arm64-exe` jalan di Linux ARM64 asli selain
  Termux (mis. Raspberry Pi). (2) Bibit bootstrap ARM64:
  rantai compiler DZECK jalan penuh di ARM64. Bukti (2)
  **belum bisa**: `bootstrap/` saat ini hanya bibit Linux
  x86-64; belum ada bibit ARM64.
- **Prasyarat**: Raspberry Pi (atau perangkat ARM64 Linux
  lain) dengan OS 64-bit; berkas `halo-arm64` dibuat
  pemelihara dengan
  `target arm64-exe examples/target_native.dzeck halo-arm64`
  + hash-nya.
- **Langkah persis** (di Pi):

  ```bash
  uname -m
  cat /etc/os-release
  sha256sum halo-arm64
  chmod +x halo-arm64
  ./halo-arm64
  echo $?
  file halo-arm64
  ```

  Untuk bibit (sesudah pemelihara menyediakan bibit ARM64
  `dzeckc-dzeck`/`asm-dzeck`/`link-dzeck` versi ARM64 —
  belum ada saat panduan ini ditulis):

  ```bash
  cd bootstrap-arm64
  sha256sum -c SHA256SUMS
  DZECKC_DZECK=./dzeckc-dzeck ASM_DZECK=./asm-dzeck \
  LINK_DZECK=./link-dzeck DZECK_STDLIB=$PWD/stdlib \
      sh scripts/rantai-dzeck.sh examples/hello.dzeck hello
  ./hello
  ```

- **Hasil yang diharapkan persis**: `uname -m` =
  `aarch64`; `halo-arm64` mencetak `Halo Native` / `610` /
  `70` / `-42`, kode keluar `0`; `file` menyebut ELF
  64-bit ARM aarch64. Uji bibit: `sha256sum -c` semua
  `OK` dan program hasil rantai jalan di Pi yang sama.
- **Laporkan balik**: model Pi/perangkat, `os-release`,
  hash, keluaran utuh kedua uji.
- **Bila lulus**: uji (1) saja → fase 73 tetap
  _butuh perangkat_ tetapi catatan buktinya bertambah
  (ARM64 Linux non-Termux terbukti); uji (1)+(2) →
  _selesai sebagian_ (rantai penuh di ARM64 asli; sisa:
  paritas gen1=gen2 di ARM64 + CI ARM64).

### Fase 66 — iOS: aplikasi contoh DZECK di perangkat/simulator Apple

- **Tujuan**: aplikasi contoh DZECK jalan di iOS asli.
- **Status jujur**: **belum bisa diuji** — belum ada target
  iOS di `tools/target.dzeck` (mode yang ada: wasm, arm64,
  windows, macos, windows-exe, macos-exe, arm64-exe,
  android-so, riscv-exe, linux-musl-exe, freebsd-exe,
  openbsd-exe), belum ada proyek Xcode/`.ipa`. Bagian ini
  protokol ujinya begitu implementasi mendarat.
- **Prasyarat (nanti)**: Mac dengan Xcode, iPhone asli,
  Apple ID (gratis cukup untuk sideload uji 7 hari;
  berbayar untuk TestFlight — fase 70), artefak aplikasi
  contoh dari pemelihara.
- **Langkah persis (nanti)**: buka proyek di Xcode →
  pilih iPhone sebagai tujuan → Run; setujui sertifikat
  pengembang di iPhone (Pengaturan → Umum → VPN &
  Pengelolaan Perangkat) bila diminta; buka aplikasi dari
  layar utama; uji buka kedua sesudah ditutup dari
  pengalih aplikasi. Simulator boleh untuk langkah awal,
  tetapi **bukti fase ini wajib iPhone asli**.
- **Hasil yang diharapkan (usulan, dikunci saat
  implementasi ada)**: aplikasi terbuka menampilkan
  halaman contoh DZECK (judul + tombol tes API seperti
  APK fase 65), tombol mengembalikan pesan halo, tidak
  crash saat buka kedua.
- **Laporkan balik**: model iPhone + versi iOS, versi
  Xcode/macOS, tangkapan layar aplikasi + dialog
  kepercayaan sertifikat bila muncul, log konsol Xcode
  bila crash.
- **Bila lulus**: fase 66 _butuh perangkat_ →
  _selesai sebagian_ (contoh jalan di iOS asli; sisa:
  API perangkat iOS, App Store/TestFlight fase 70).

### Fase 68 — API perangkat: notifikasi, kamera, GPS, penyimpanan

- **Tujuan**: tiap API perangkat terbukti di perangkat
  asli, bukan hanya izin manifest.
- **Status jujur**: **belum bisa diuji** — APK saat ini
  WebView + server lokal; belum ada API native
  kamera/GPS/notifikasi/penyimpanan lewat JNI
  ([ANDROID.md](ANDROID.md) menyebutnya batas saat ini).
  HP Infinix dzeck adalah perangkat uji yang tepat
  **sesudah** API-nya diimplementasikan.
- **Prasyarat (nanti)**: APK contoh baru dari pemelihara
  yang memuat layar uji API; izin kamera/lokasi/notifikasi
  belum diberikan (uji dialog izin dari keadaan bersih:
  copot lalu pasang ulang).
- **Langkah persis (nanti)**, satu per API dari layar uji:
  1. **Notifikasi**: ketuk "Kirim notifikasi" → setujui
     izin → tarik panel notifikasi → ketuk notifikasi
     (harus membuka aplikasi).
  2. **Kamera**: ketuk "Ambil foto" → setujui izin →
     ambil foto → foto tampil di aplikasi dan tersimpan.
  3. **GPS**: ketuk "Lokasi saya" → setujui izin →
     tunggu koordinat tampil.
  4. **Penyimpanan**: ketuk "Simpan catatan", tulis teks,
     tutup aplikasi dari recent apps, buka lagi → catatan
     masih ada.
  5. **Tolak izin**: ulangi satu API dengan menolak izin →
     aplikasi menampilkan pesan Indonesia yang jelas,
     tidak crash.
- **Hasil yang diharapkan (usulan teks, dikunci saat
  implementasi ada)**: notifikasi berjudul "DZECK" muncul;
  foto pratinjau tampil; koordinat tampil (laporkan
  dibulatkan 2 desimal); catatan bertahan sesudah restart
  aplikasi; penolakan izin berpesan jelas tanpa crash.
- **Laporkan balik**: tangkapan layar tiap langkah +
  dialog izin, model HP + versi Android, hash APK.
  Jangan kirim foto pribadi/koordinat persis.
- **Bila lulus**: fase 68 _butuh perangkat_ →
  _selesai sebagian_ per API yang terbukti (sebutkan API
  mana saja); selesai penuh hanya bila keempatnya terbukti
  di perangkat.

### Fase 70 — Pipeline rilis Play Store / TestFlight

- **Tujuan**: build DZECK terunggah ke kanal uji resmi
  dan terpasang oleh penguji dari kanal itu.
- **Status jujur**: **belum bisa** — APK saat ini
  `targetSdk 28` + tanda JAR v1 sideload; Play Store
  menuntut AAB, target SDK modern, Signature Scheme v2+,
  ikon, kebijakan privasi. iOS/TestFlight menuntut
  aplikasi iOS (fase 66) + akun Apple Developer berbayar.
  Belum ada akun Play Console/Apple Developer proyek ini,
  dan membuat akun adalah keputusan + biaya pemilik —
  bukan langkah yang boleh dilakukan diam-diam.
- **Prasyarat (nanti)**: akun Play Console pemilik +
  AAB bertanda tangan rilis dari pemelihara (kunci rilis
  disimpan pemilik di luar repo), atau akun Apple
  Developer + build iOS; daftar email penguji internal.
- **Langkah persis (nanti)**:
  - Play: Play Console → aplikasi → Pengujian internal →
    buat rilis → unggah AAB → tambah penguji → bagikan
    tautan opt-in → penguji pasang **dari Play Store**
    (bukan berkas) → buka dan uji halaman utama + tombol
    API seperti fase 65.
  - TestFlight: App Store Connect → aplikasi →
    TestFlight → unggah build (Xcode/Transporter) →
    tambah penguji internal → penguji pasang dari aplikasi
    TestFlight → buka dan uji yang sama.
- **Hasil yang diharapkan**: build diterima konsol tanpa
  galat kebijakan/format, penguji memasang dari kanal
  resmi, aplikasi jalan seperti bukti fase 65/66.
- **Laporkan balik**: tangkapan layar halaman rilis konsol
  (sembunyikan data akun), versi build, tangkapan layar
  aplikasi terpasang dari kanal, galat penolakan persis
  bila ditolak.
- **Bila lulus**: fase 70 _butuh perangkat_ →
  _selesai sebagian_ per kanal yang terbukti (Play saja
  atau TestFlight saja disebut apa adanya); produksi
  publik adalah langkah sesudahnya, bukan otomatis.

---

## Bagian C — Uji perangkat tambahan (fase 59 dan 78)

### Fase 59 — Binding GPU OpenGL/Vulkan + contoh render segitiga

- **Status jujur**: binding `stdlib/gpu.dzeck` + contoh
  `examples/gpu_segitiga.dzeck` **sudah ada**, terbukti
  render segitiga OpenGL sungguhan di Mesa llvmpipe
  (perangkat lunak) di Xvfb, piksel tengah tepat
  `40,200,90,255` (`scripts/gpu-test.sh` 26/26). Yang
  belum: GPU fisik + layar asli. Vulkan baru deteksi
  loader, belum render.
- **Prasyarat**: komputer Linux ber-GPU dengan driver
  OpenGL + SDL2, DZECK terpasang/repo.
- **Langkah persis**: bangun contoh dengan rantai DZECK
  (perintah persis di [GPU.md](GPU.md)), lalu jalankan
  `/tmp/gpu_segitiga --uji` **tanpa** `xvfb-run` dan
  tanpa `LIBGL_ALWAYS_SOFTWARE=1`, kemudian
  `/tmp/gpu_segitiga --interaktif` (q/Esc keluar).
- **Hasil yang diharapkan**: baris `renderer=` menyebut
  GPU asli (bukan llvmpipe), `piksel_tengah=40,200,90,255`,
  `uji.ok=true`; mode interaktif menampilkan segitiga
  warna-warni di jendela nyata.
- **Laporkan balik**: model GPU + driver + OS, keluaran
  `--uji` utuh, tangkapan layar interaktif.
- **Bila lulus**: bukti GPU fisik tercatat; fase 59 tetap
  _selesai sebagian_ (sisa: Vulkan render, tekstur/
  material, platform lain).

### Fase 78 — Bare metal/embedded (Cortex-M)

- **Status jujur**: target `cortex-m`/`cortex-m-stm32`
  di `tools/target.dzeck` + `examples/bare_metal.dzeck`
  **sudah ada**, terbukti struktur vektor + simulasi
  instruksi Thumb + disassembly (`scripts/bare-metal-test.sh`
  10/10, keluaran simulasi `Halo Cortex-M / 610 / 55 /
  35 / -3 / -2 / LED=1 / Selesai`). Yang belum: QEMU
  (tidak ada di VM) dan papan asli.
- **Prasyarat**: `qemu-system-arm`, atau papan
  STM32F407 + ST-Link/OpenOCD. Periksa tegangan/jumper;
  jangan flash papan yang sedang dipakai alat lain.
- **Langkah persis**: perintah bangun firmware, QEMU
  `lm3s6965evb`/`mps2-an385`, dan flash
  `st-flash write firmware-stm32.bin 0x08000000` ada
  persis di [BARE_METAL.md](BARE_METAL.md). Catat hash
  firmware sebelum flash, reset dua kali.
- **Hasil yang diharapkan**: QEMU/semihosting mencetak
  keluaran contoh di atas; di papan, LED berkedip dan
  perilaku berulang sama tiap reset. Catatan: `print`
  semihosting di papan tanpa debugger memicu HardFault
  (didokumentasikan di BARE_METAL.md).
- **Laporkan balik**: model papan/chip, alat flash +
  perintah persis, hash firmware, video/foto LED, log.
- **Bila lulus**: bukti papan/QEMU tercatat; fase 78
  tetap _selesai sebagian_ (sisa: interupsi, periferal
  lain, papan lain, debugger).

---

## Sesudah uji lulus

Pemelihara yang memperbarui [FASE_100.md](FASE_100.md)
berdasarkan bukti yang dilaporkan — penguji tidak perlu
mengubah status sendiri. Bukti yang cukup: perangkat +
artefak + hash + keluaran/tangkapan layar seperti di atas.
Tanpa itu, status tidak berubah, seberapa pun yakinnya
kita.
