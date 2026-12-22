# Android DZECK

DZECK mendukung aplikasi Android ARM64 lewat template
umum, preview website di komputer, server native DZECK
di dalam APK, dan UI WebView.

## Mulai seperti create-next-app

Sesudah DZECK terpasang (`sh install.sh` dari repo):

```sh
dzeck new create-app android
cd create-app
dzeck dev
# Preview: http://localhost:3000
```

`dzeck new create-app` tanpa template tetap membuat
website umum. Kata `android` memilih template Android.

Bangun APK:

```sh
dzeck android
# create-app.apk
adb install -r create-app.apk
adb shell am start -n id.dzeck.app/id.dzeck.app.MainActivity
```

Tanpa `adb`, salin APK ke HP dan ketuk berkasnya;
Android akan meminta izin instalasi dari sumber itu.

Dari akar repo tanpa install CLI:

```sh
sh packaging/android/build-apk.sh templates/android /tmp/dzeck-android.apk
```

## Arsitektur

```text
create-app/
  main.dzeck              preview komputer (DZECK penuh)
  android/main.dzeck      server native subset ARM64
  assets/index.html       layar pemuat WebView
  AndroidManifest.xml     sumber manifest SDK/Gradle
  android.toml            package/label/versi/SDK
```

Alur build tanpa Java, Android SDK, NDK, atau Gradle:

1. Rantai DZECK membangun `tools/target.dzeck`.
2. `target android-so android/main.dzeck libdzeck.so`
   menghasilkan ELF64 AArch64 `ET_DYN` PIC, tanpa
   `PT_INTERP`, dengan dynamic symbol:
   `JNI_OnLoad`, `ANativeActivity_onCreate`,
   `dzeck_main`, dan
   `Java_id_dzeck_app_MainActivity_mulai`.
3. `packaging/android/buat_apk.py` (Python stdlib)
   menulis:
   - `AndroidManifest.xml` biner (AXML),
   - `classes.dex` loader `id.dzeck.app.MainActivity`
     (Activity + Runnable + WebView),
   - `assets/index.html`,
   - `lib/arm64-v8a/libdzeck.so` sejajar 16 KiB,
   - tanda tangan JAR v1 (`META-INF/MANIFEST.MF`,
     `CERT.SF`, `CERT.RSA`) memakai OpenSSL.
4. Saat aplikasi dibuka, Activity memuat `libdzeck.so`,
   menjalankan native `mulai()` di thread terpisah,
   server DZECK mendengar `127.0.0.1:18080`, layar
   pemuat menunggu `/api/halo`, lalu WebView berpindah
   ke UI aplikasi.

Package aplikasi boleh diganti di `android.toml`.
Manifest menunjuk kelas loader tetap
`id.dzeck.app.MainActivity`, jadi simbol JNI tetap cocok
walau package aplikasi berbeda.

## Konfigurasi

`android.toml`:

```toml
[android]
package = "id.dzeck.app"
label = "Aplikasi DZECK"
version_code = 1
version_name = "1.0.0"
min_sdk = 26
target_sdk = 28
abi = "arm64-v8a"
port = 18080
```

Override sekali build:

```sh
DZECK_ANDROID_PACKAGE=id.contoh.createapp \
DZECK_ANDROID_LABEL="Create App" \
DZECK_ANDROID_VERSION_CODE=2 \
DZECK_ANDROID_VERSION_NAME=1.0.1 \
    dzeck android
```

## Tanda tangan

Tanpa kunci, builder membuat sertifikat debug sementara
di folder temporer dan tidak menyimpannya ke repo.
Untuk memakai kunci sendiri:

```sh
openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout kunci-rilis.pem -out sertifikat-rilis.pem \
  -days 10000 -subj "/CN=DZECK/O=Contoh/C=ID"

DZECK_ANDROID_KEY=kunci-rilis.pem \
DZECK_ANDROID_CERT=sertifikat-rilis.pem \
    dzeck android
```

Simpan private key di luar repo dan cadangkan dengan
aman; kehilangan kunci berarti tidak bisa memperbarui
aplikasi yang sama. Contoh OpenSSL di atas hanya format
kunci/sertifikat, bukan anjuran identitas rilis.

## Batas dan jalur produksi

Yang terbukti di VM: struktur ELF/DEX/AXML/APK,
tanda tangan v1, alignment native library, dan server
ARM64 yang sama disimulasi melayani HTTP. Java/Android
SDK dan HP Android asli tidak tersedia di VM ini, jadi
pemasangan serta tampilan WebView di perangkat belum
terbukti sampai APK dicoba di HP.

Batas saat ini:

- Hanya `arm64-v8a`; belum ARM32 atau x86_64 emulator.
- `targetSdk 28` + tanda tangan JAR v1 untuk sideload.
  Play Store/produksi publik memerlukan target SDK
  modern, APK Signature Scheme v2+ (atau AAB), ikon,
  kebijakan privasi, dan uji perangkat.
- UI WebView + HTTP lokal subset satu permintaan per
  koneksi; belum widget native, kamera, GPS,
  notifikasi, penyimpanan Android, atau lifecycle
  penuh. Server native tetap hidup selama proses
  aplikasi hidup.
- Compiler DZECK penuh belum berjalan di dalam APK;
  yang masuk APK adalah hasil native subset ARM64.
  Untuk Termux, interpreter subset tersedia lewat
  `pkg install dzeck` (lihat `docs/TERMUX.md`).

Langkah berikutnya menuju produksi: uji APK di HP,
tambah ikon/splash dan lifecycle Activity, Signature
Scheme v2, target SDK modern, ABI tambahan, API
perangkat lewat JNI, lalu kanal rilis Play Store.
