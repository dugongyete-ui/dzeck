# ChatGPT Sederhana 100% DZECK

Contoh `examples/chatgpt.dzeck`: server HTTP DZECK dengan UI
chat gelap mirip ChatGPT dan API JSON, dalam satu berkas
100% kode DZECK (`stdlib::http`, `stdlib::json`,
`stdlib::waktu`).

**Jujur soal namanya:** ini bukan ChatGPT dan bukan model
AI. Jawaban dibuat lokal oleh aturan sederhana di berkas
itu sendiri; tidak ada panggilan ke OpenAI/internet dan
tidak butuh API key. Nama "chatgpt" hanya meniru bentuk
UI-nya.

## Bangun dan jalankan

```bash
DZECKC_DZECK=bootstrap/dzeckc-dzeck \
ASM_DZECK=bootstrap/asm-dzeck \
LINK_DZECK=bootstrap/link-dzeck \
sh scripts/rantai-dzeck.sh examples/chatgpt.dzeck chatgpt
./chatgpt            # port bawaan 18082 (argumen/env PORT)
# buka http://127.0.0.1:18082/
```

## Rute

| Rute | Hasil |
|------|-------|
| `GET /` | UI chat gelap + sidebar (layar <=760px: hamburger membuka overlay), streaming fetch ke API aliran |
| `GET /api/health` | `{"status":"ok","model":"dzeck-lokal"}` |
| `POST /api/chat` | jawaban lokal JSON, lihat di bawah |
| `POST /api/chat/aliran` | SSE satu port: event mulai/potongan/selesai |
| rute halaman lain | 404 ber-UI (tautan kembali); `/api/*` lain 404 JSON; metode salah 405 |

```bash
curl -X POST -H 'Content-Type: application/json' \
  -d '{"pesan":"fib 10"}' http://127.0.0.1:18082/api/chat
# {"jawaban":"fib(10) = 55.","model":"dzeck-lokal","riwayat":0}
```

Body `POST /api/chat`: `{"pesan":"...", "riwayat":[...]}`.
`riwayat` opsional, bentuknya
`[{"peran":"pengguna","teks":"..."},{"peran":"asisten","teks":"..."}]`
dan dikirim UI dari memori browser tiap request; server
stateless, tidak menyimpan percakapan. JSON rusak atau
pesan kosong dijawab 400 JSON.

## Yang bisa dijawab

- Sapaan: `halo`, `selamat pagi`, dan sejenisnya.
- Hitungan tanpa awalan wajib, persis format chip UI:
  `12 + 4`, `144/12`, `144 / 12`, desimal `2,5 * 4` /
  `10 / 4` (= 2,5), kurung `(12 + 4) * 3`, `12 x 4`,
  `144 : 12`; awalan `hitung`/`berapa` juga diterima.
  Bagi nol dan format rusak dijawab pesan jelas + contoh.
- Fibonacci: `fib 10` (0-90, dibatasi supaya muat di i64).
- Jam/tanggal: `jam berapa sekarang?` (WIB).
- Ingatan riwayat: `tadi saya bilang apa?`
- `kamu bisa apa?`, `siapa kamu`, `terima kasih`.
- Selain itu: fallback jujur "belum paham" plus saran.

## Tes

```bash
sh scripts/chatgpt-test.sh
# port lain: CHATGPT_PORT=18099 sh scripts/chatgpt-test.sh
```

Tes membangun contoh lewat rantai DZECK tanpa cc dari bibit
`bootstrap/`, lalu memeriksa lewat curl: `GET /` 200 berisi
UI sidebar/hamburger/overlay mobile + chip hitungan, jawaban
sapaan/fib/hitungan (9 format)/jam/fallback, riwayat dari
request, galat 400, 404 halaman ber-UI vs 404 `/api` JSON,
405, dan 10 request beruntun dengan server tetap hidup.
