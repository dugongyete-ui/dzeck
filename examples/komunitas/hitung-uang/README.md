# Paket komunitas contoh: hitung-uang

Contoh paket untuk registry DZECK (format di
[`docs/EKOSISTEM.md`](../../../docs/EKOSISTEM.md)):
`dzeck.toml` + `README.md` + `src/lib.dzeck`, komentar
`///` di atas item `pub` menjadi dokumentasi paket.

Isi: `format_rupiah(n)` (`1234567` → `"Rp1.234.567"`),
`harga_diskon(harga, persen)`, `kembalian(dibayar, total)`.

## Pakai sebagai dependensi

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

## Terbitkan paket Anda sendiri

Salin folder ini, ganti `pemilik`/`nama`/`versi`/
`deskripsi` di `dzeck.toml`, tulis fungsi `pub` di
`src/lib.dzeck`, lalu ikuti alur publish di
`docs/EKOSISTEM.md`. Berkas paket hanya teks datar
(`dzeck.toml`, `README.md`, `src/*.dzeck`).

Paket contoh ini dibuktikan terbangun + jalan oleh
`sh scripts/gui-audio-test.sh` (bagian paket komunitas:
lib disalin sebagai modul lokal lalu dipanggil).
