# Packaging Android DZECK

Builder APK tanpa Java/Android SDK/NDK/Gradle.

```sh
sh packaging/android/build-apk.sh templates/android /tmp/dzeck-android.apk
```

- `build-apk.sh` — orkestrasi: baca `android.toml`,
  bangun `tools/target.dzeck`, hasilkan `libdzeck.so`
  mode `android-so`, lalu panggil builder APK.
- `buat_apk.py` — Python stdlib: manifest biner AXML,
  DEX loader Activity/WebView, assets, native library
  ARM64 sejajar 16 KiB, tanda tangan JAR v1 via OpenSSL.

Panduan lengkap, konfigurasi, kunci rilis, pemasangan,
dan batas jujur: [`docs/ANDROID.md`](../../docs/ANDROID.md).
Template: [`templates/android/`](../../templates/android/).
Tes: `sh scripts/android-test.sh`.
