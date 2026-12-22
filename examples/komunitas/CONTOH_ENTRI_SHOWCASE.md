# Contoh entri showcase terisi: hitung-uang

Contoh ini mengisi persis
[`TEMPLATE_SHOWCASE.md`](TEMPLATE_SHOWCASE.md) memakai
paket contoh yang sudah ada di repo,
[`hitung-uang/`](hitung-uang/README.md). Ini contoh format
dari pemelihara — **bukan** entri pengguna luar. Entri
pengguna asli pertama belum ada; lihat status jujur di
[`docs/KOMUNITAS.md`](../../docs/KOMUNITAS.md).

---

## hitung-uang — format rupiah dan hitung uang sederhana

- **Penulis**: contoh pemelihara DZECK (`contoh/hitung-uang`)
- **Kategori**: paket
- **Tautan proyek**:
  <https://github.com/dugongyete-ui/dzeck/tree/main/examples/komunitas/hitung-uang>
- **Lisensi**: MIT (sama seperti repo DZECK)
- **Versi DZECK yang dipakai**: format paket registry
  DZECK (`dzeck.toml` + `src/lib.dzeck`), lihat
  `docs/EKOSISTEM.md`
- **Platform yang benar-benar diuji**: Linux x86-64 di VM
  pengembangan (lib disalin sebagai modul lokal lalu
  dipanggil oleh `sh scripts/gui-audio-test.sh`)

### Apa yang dibangun

Paket kecil berisi `format_rupiah(n)`
(`1234567` → `"Rp1.234.567"`), `harga_diskon(harga, persen)`,
dan `kembalian(dibayar, total)`. Contoh format paket
komunitas untuk registry DZECK: komentar `///` di atas
item `pub` menjadi dokumentasi paket.

### Cara mencoba

Di `dzeck.toml` proyek Anda:

```toml
[dependensi]
contoh/hitung-uang = ">=1.0.0"
```

lalu `pkg install <url-registry>` dan di kode:

```dzeck
use hitung_uang::format_rupiah;

fn main() {
    println(format_rupiah(1234567));
}
```

Hasil yang diharapkan: `Rp1.234.567`.

### Bukti jalan

Paket terbangun dan jalan dibuktikan tes repo
`sh scripts/gui-audio-test.sh` (bagian paket komunitas).
Keluaran fungsi intinya:

```text
Rp1.234.567
```

### Batas jujur

- Ini paket contoh pemelihara, bukan paket pengguna luar;
  belum diterbitkan sebagai paket komunitas asli di
  registry publik.
- Hanya tiga fungsi; bukan pustaka keuangan lengkap
  (tanpa desimal sen, tanpa mata uang lain).
- Belum diuji di platform selain Linux x86-64 VM.
