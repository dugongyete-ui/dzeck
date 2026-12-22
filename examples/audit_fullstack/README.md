# Contoh full-stack DZECK (`audit_fullstack`)

Satu aplikasi, satu binary, struktur terpecah seperti
Next.js — dibangun dari bersih untuk audit: website SSR,
backend API JSON CRUD, SQLite persisten, auth
register/login + session cookie + rute terproteksi, SSE
streaming, CLI subcommand, dan game mini tebak angka
lewat API. Semua di binary yang sama.

```
dzeck.toml                  konfigurasi proyek (CSRF + header keamanan)
main.dzeck                  entry: CLI seed/stats/serve + server
                            produksi + aliran SSE /api/events
app/
  layout.dzeck              pembungkus halaman + helper bersama
                            (DB, galat JSON, pengguna dari sesi)
  page.dzeck                GET /            SSR daftar catatan
  api/route.dzeck           GET /api         indeks API
  api/catatan/route.dzeck   GET POST /api/catatan
  api/catatan/[id]/route.dzeck
                            GET PUT DELETE /api/catatan/[id]
  api/auth/daftar/route.dzeck   POST /api/auth/daftar
  api/auth/masuk/route.dzeck    POST /api/auth/masuk
  api/auth/keluar/route.dzeck   POST /api/auth/keluar
  api/profil/route.dzeck    GET /api/profil  (401 tanpa sesi)
  api/game/route.dzeck      GET POST /api/game (tebak angka)
rute.dzeck                  DIBANGKITKAN `kerangka buat`,
                            jangan disunting tangan
```

## Bangun (rantai DZECK murni, tanpa cc)

Dari akar repo DZECK:

```sh
# 1. alat kerangka dari bibit bootstrap
DZECKC_DZECK=$PWD/bootstrap/dzeckc-dzeck \
ASM_DZECK=$PWD/bootstrap/asm-dzeck \
LINK_DZECK=$PWD/bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
  sh scripts/rantai-dzeck.sh tools/kerangka.dzeck /tmp/kerangka

# 2. bangkitkan rute.dzeck dari app/**, lalu satu binary
/tmp/kerangka buat examples/audit_fullstack
DZECKC_DZECK=$PWD/bootstrap/dzeckc-dzeck \
ASM_DZECK=$PWD/bootstrap/asm-dzeck \
LINK_DZECK=$PWD/bootstrap/link-dzeck \
DZECK_STDLIB=$PWD/stdlib \
  sh scripts/rantai-dzeck.sh \
  examples/audit_fullstack/main.dzeck /tmp/audit_fullstack
# (setara: /tmp/kerangka bangun examples/audit_fullstack /tmp/audit_fullstack)
```

Halaman boleh menyatakan modul stdlib di luar lima bawaan
rute (`kerangka/json/db/web/http`), mis.
`use stdlib::auth;` / `use stdlib::session;` — generator
memuatnya sekali di `rute.dzeck`.

## Jalankan + coba

```sh
export DZECK_AUDIT_DB=/tmp/audit.db
/tmp/audit_fullstack seed
/tmp/audit_fullstack stats
/tmp/audit_fullstack serve 18931 &

curl http://127.0.0.1:18931/                       # SSR HTML
curl http://127.0.0.1:18931/api/catatan            # JSON
curl -X POST http://127.0.0.1:18931/api/auth/daftar \
  -H 'Content-Type: application/json' \
  -d '{"nama":"budi","sandi":"kata-sandi-panjang"}'
curl -c /tmp/cookies.txt -X POST \
  http://127.0.0.1:18931/api/auth/masuk \
  -H 'Content-Type: application/json' \
  -d '{"nama":"budi","sandi":"kata-sandi-panjang"}'
curl -b /tmp/cookies.txt http://127.0.0.1:18931/api/profil
curl -b /tmp/cookies.txt -X POST \
  http://127.0.0.1:18931/api/catatan \
  -H 'Content-Type: application/json' \
  -d '{"judul":"Catatan saya","isi":"isi catatan"}'
curl -N http://127.0.0.1:18931/api/events          # SSE 5 event
curl -X POST http://127.0.0.1:18931/api/game \
  -H 'Content-Type: application/json' \
  -d '{"aksi":"mulai","benih":7}'
curl -X POST http://127.0.0.1:18931/api/game \
  -H 'Content-Type: application/json' \
  -d '{"aksi":"tebak","tebakan":71}'
```

Data (pengguna, catatan, skor game, session) tersimpan di
SQLite `DZECK_AUDIT_DB` (bawaan `audit.db`), jadi tetap
ada sesudah proses server di-restart — termasuk cookie
sesi yang masih berlaku.

## Aturan + batas jujur

- Kata sandi hanya disimpan sebagai hash
  PBKDF2-HMAC-SHA256 salt acak (`stdlib::auth`, iterasi
  bawaan 16384 — di bawah rekomendasi OWASP native,
  lihat kepala `stdlib/auth.dzeck`); nama tak dikenal dan
  sandi salah dijawab 401 yang sama. Sandi minimal 12
  karakter. `DZECK_AUDIT_ITERASI` menurunkan iterasi hanya
  untuk tes cepat.
- Session token 256-bit persisten di SQLite
  (`stdlib::session`, cookie `sesi` HttpOnly SameSite=Lax,
  1 jam); token di DB disimpan apa adanya — lindungi
  berkas DB-nya. Cookie belum `Secure` karena contoh ini
  HTTP polos; di belakang HTTPS wajib dinyalakan.
- Tulis catatan (POST/PUT/DELETE) wajib masuk; PUT/DELETE
  hanya pemilik (403 untuk pengguna lain). Judul/isi yang
  mengandung `|` atau baris baru ditolak 400 (format hasil
  query `stdlib::db` tidak bisa membedakannya).
- Handler app diserialisasi satu mutex global di
  `main.dzeck` karena buffer hasil `sqlite_exec` tidak
  aman serentak — servernya concurrent, akses DB-nya
  bergantian. SSE membaca hitungan DB di bawah mutex yang
  sama, jeda antar-event di luar mutex.
- Game satu papan bersama untuk semua pemain (satu baris
  `game`), target deterministik dari benih supaya bisa
  dites; bukan game multi-pemain per sesi.
- Helper bersama antarhalaman tinggal di
  `app/layout.dzeck` (generator menyalin layout + halaman
  ke satu `rute.dzeck`); belum ada modul bersama lain.
  Nama helper antarhalaman harus unik.
- SSE `/api/events` dipasang di `main.dzeck` lewat
  `server::layani_aliran`, bukan `app/api/events/route.dzeck`,
  karena handler halaman berbentuk `fn(Konteks) -> String`
  (respons utuh) dan belum bisa mengalirkan potongan.
