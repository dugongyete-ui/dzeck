# Template Android DZECK

Template aplikasi/website umum untuk Android ARM64.
Bukan aplikasi khusus: ubah teks, UI, dan rute sesuai
kebutuhan Anda.

## Buat proyek

```sh
dzeck new create-app android
cd create-app
dzeck dev
# Preview: http://localhost:3000
```

`main.dzeck` adalah versi preview komputer.
`android/main.dzeck` adalah server native subset ARM64
yang masuk APK sebagai `lib/arm64-v8a/libdzeck.so`.
`assets/index.html` adalah layar pemuat WebView yang
menunggu server native lalu membuka UI aplikasi.

## Bangun APK

Dari folder proyek, sesudah DZECK terpasang:

```sh
dzeck android
# menghasilkan create-app.apk (tanda tangan debug)
```

Atau dari akar repo DZECK:

```sh
sh packaging/android/build-apk.sh templates/android /tmp/dzeck-android.apk
```

Builder tanpa Java/Android SDK/NDK:

1. `tools/target.dzeck` mode `android-so` mengubah
   `android/main.dzeck` menjadi ELF AArch64 `ET_DYN`
   PIC `libdzeck.so`, ekspor `JNI_OnLoad`,
   `ANativeActivity_onCreate`, `dzeck_main`, dan
   `Java_id_dzeck_app_MainActivity_mulai`.
2. `packaging/android/buat_apk.py` (Python stdlib)
   menulis manifest biner, `classes.dex` loader
   Activity/WebView minimal, assets, native library
   sejajar 16 KiB, lalu tanda tangan JAR v1 memakai
   OpenSSL.

## Pasang di HP

Aktifkan instalasi dari sumber tepercaya untuk aplikasi
pengelola berkas/browser yang dipakai, salin APK ke HP,
lalu ketuk APK. Dengan Android SDK Platform Tools:

```sh
adb install -r create-app.apk
adb shell am start -n id.dzeck.app/.MainActivity
adb logcat | grep -i dzeck
```

## Konfigurasi dan tanda tangan rilis

Ubah `android.toml`: `package`, `label`, versi, SDK.
Package boleh diganti: manifest menunjuk kelas loader
tetap `id.dzeck.app.MainActivity`, sehingga simbol JNI
native tetap cocok (lihat `docs/ANDROID.md`).

APK bawaan bertanda tangan debug dan `targetSdk 28`
agar tanda tangan JAR v1 diterima untuk sideload.
Untuk distribusi publik/Play Store perlu kunci rilis
sendiri, APK Signature Scheme v2+, target SDK modern,
dan pengujian perangkat asli. Jangan commit private key.

## Batas jujur

- Baru ARM64 (`arm64-v8a`), belum ARM32/x86_64.
- UI WebView + server HTTP lokal native subset; belum
  widget Android native, kamera/GPS/notifikasi, atau
  compiler DZECK penuh di dalam APK.
- Struktur APK/DEX/native dan simulasi server teruji di
  VM; pemasangan/jalan di HP Android asli belum terbukti
  sampai APK ini dicoba di perangkat.
