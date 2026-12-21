# Laporan Fase 4 — Struct, Enum, Match, Generik, Koleksi, Modul

Versi: dzeckc 0.4.2 (2026-12-21)

## Yang dibangun

- **Struct + impl**: field, literal struct (semua field wajib),
  akses/penugasan field, metode `self`, fungsi terkait.
- **Enum + match**: varian ber-payload, konstruksi varian, `match`
  ekspresi dengan pola varian/literal/pengikatan/`_` dan pemeriksaan
  kelengkapan E0217.
- **Generik terbatas**: struct/enum/fungsi/impl berparameter tipe,
  inferensi argumen generik, monomorfisasi saat lowering.
- **Koleksi**: `Vec<T>` (literal, push/pop/get/set/len/is_empty/
  contains, indeks, iterasi), `Map<K,V>` hash table (insert/get/
  contains_key/remove/len, tumbuh otomatis), `Option<T>`, metode
  String (len/is_empty/contains/starts_with/push_str, indeks dan
  iterasi karakter Unicode).
- **Modul**: `mod`/`use`/`pub`, program multi-berkas, visibilitas
  ditegakkan (E0401/E0402), diagnostik menunjuk berkas asal.
- Runtime heap: alokasi slot, Vec/Map/String/Option dalam assembly
  backend; indeks di luar batas berhenti rapi (101).

## Verifikasi

- 174 tes lulus (153 unit + 14 integrasi codegen + 6 integrasi lain
  + 1 doctest), debug dan release, clippy dan rustfmt bersih.
- Contoh baru struct_enum/koleksi/modul dikompilasi dan dijalankan.
- Uji manual: Map 1.000 entri + remove, Vec<String>, Vec<Vec<i32>>,
  enum generik, match literal/string, modul pub/non-pub/hilang.
- Fuzz 3.526 kasus, 0 bermasalah.

## Audit penyempurnaan (0.4.2)

Atas permintaan pemilik, Fase 4 diaudit dengan 66 program probe
sebelum lanjut Fase 5. Bug yang ditemukan dan diperbaiki: generik
tanpa spasi, pola match negatif/bersarang, float di koleksi,
iterasi String Unicode, inferensi generik Vec<T>, penegakan pub
field/metode, dan contains elemen heap. Total 176 tes lulus.

## Batas jujur

- Nilai heap ber-semantik referensi, belum dibebaskan (Fase 5).
- Target tetap Linux x86-64; linker masih `cc` sementara;
  i128/u128 belum codegen.
- Sisa 7 fase; berikutnya Fase 5 (ownership, stdlib inti, berkas, CLI).
