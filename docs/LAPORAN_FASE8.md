# Laporan Fase 8 — Universal Tingkat 3: Jembatan Runtime + Format Data

Versi: dzeckc 0.8.0 (2026-12-21)

## Jembatan runtime

Fungsi stdlib baru, semuanya mengembalikan `String` hasil:

- `python_eval(kode)` — evaluasi ekspresi Python di dalam proses
  yang sama lewat libpython (`dlopen`, tanpa tautan keras ke versi
  Python tertentu). Terbukti: `python_eval("sum([1,2,3,4]) * 10")`
  menghasilkan `"100"`.
- `js_eval(kode)` — evaluasi JavaScript lewat Node.js.
  Terbukti: `[1,2,3].map(x=>x*x).join("-")` menghasilkan `1-4-9`.
- `java_eval(kode)` — lewat `jshell` bila JDK terpasang.
- `dotnet_eval(kode)` — lewat `dotnet fsi` bila .NET terpasang.
- `runtime_available(nama)` — cek runtime/perintah ada di PATH.
- `run_command(perintah)` — jalankan perintah apa pun, tangkap
  stdout (pintu umum ke runtime lain: Ruby, PHP, R, Julia, dll).

Di mesin ini Python 3.12 dan Node 24 terpasang dan terbukti
bekerja; Java dan .NET tidak terpasang, jadi jembatannya
mengembalikan string kosong dan `runtime_available` melaporkan
`false` dengan jujur — bukan error.

## Format data dan query sederhana

- `json_get(json, kunci)` — ambil nilai string/angka/bool untuk
  kunci JSON.
- `json_escape(s)` — escape string untuk JSON.
- `csv_field(baris, indeks)` dan `csv_count(baris)` — baca CSV
  (field berkutip didukung pada `csv_field`).
- `split(s, pemisah) -> Vec<String>`, `trim`, `upper`, `lower`.

Contoh `examples/jembatan_runtime.dzeck` menjalankan semuanya
dengan keluaran terverifikasi.

## Verifikasi

- 182 pengujian lulus (debug dan release), clippy/rustfmt bersih.

## Batas jujur

- `python_eval` mengevaluasi ekspresi dan mengembalikan hasil
  sebagai string; objek Python kompleks, callback dari Python ke
  DZECK, dan manajemen referensi penuh belum ada.
- `js_eval`/`java_eval`/`dotnet_eval` berjalan sebagai proses
  terpisah per panggilan (bukan runtime tertanam), dan kode tidak
  boleh mengandung kutip tunggal.
- `json_get` adalah pencarian kunci sederhana, bukan parser JSON
  penuh (tidak ada path bersarang/array). `csv_count` menghitung
  koma sederhana.
- Target tetap Linux x86-64, assembler/linker `cc` sementara.

Tersisa 3 fase; berikutnya Fase 9 universal tingkat 4
(frontend sumber bahasa lain + target Windows/macOS/ARM/Wasm).
