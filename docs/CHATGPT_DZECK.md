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
| `GET /` | UI chat gelap (HTML/CSS/JS inline, fetch ke API) |
| `GET /api/health` | `{"status":"ok","model":"dzeck-lokal"}` |
| `POST /api/chat` | jawaban lokal, lihat di bawah |
| rute lain | 404 JSON; metode salah di `/api/chat` 405 |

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
UI, jawaban sapaan/fib/jam/fallback, riwayat dari request,
galat 400/404/405, dan 10 request beruntun dengan server
tetap hidup.
