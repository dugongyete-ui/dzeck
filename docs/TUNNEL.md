# Tunnel DZECK — URL publik sementara untuk dev (P0.1)

`dzeck tunnel 3000` (alias `dzeck share`) meneruskan
request dari URL `<sub>.<domain>` ke `localhost:3000`
lewat koneksi keluar ke server koordinasi (reverse-tunnel
pola ngrok): mesin dev tidak perlu port publik. Streaming
(SSE/chunked) dan byte biner diteruskan mentah begitu
datang, bukan dibuffer.

> **Jujur: server koordinasi publik DZECK belum live.**
> Belum ada domain/hosting/DNS wildcard/TLS resmi, jadi
> `dzeck tunnel 3000` tanpa server menolak dengan pesan
> jelas (exit != 0), bukan mengarang URL. Yang sudah
> terbukti: klien + server koordinasi self-host di bawah,
> tes `sh scripts/tunnel-test.sh` **10/10** lawan server
> lokal.

## Self-host server koordinasi

```sh
DZECK_TUNNEL_TOKEN=<token-panjang-acak> \
    dzeck tunnel-server --port 18097
# env: DZECK_TUNNEL_TOKENS=token1,token2 (banyak pengguna)
#      DZECK_TUNNEL_DOMAIN=tunnel.contoh.dev
#      DZECK_TUNNEL_SKEMA=https   (hanya di belakang TLS proxy)
#      DZECK_TUNNEL_BATAS_BYTE=104857600 (bawaan 100 MiB/tunnel)
#      PORT=<port platform>      (bila --port tidak diberi)
```

Image Docker siap: `deploy/tunnel/Dockerfile` (konteks
build akar repo, pola sama dengan registry):

```sh
docker build --platform=linux/amd64 \
    -f deploy/tunnel/Dockerfile -t dzeck-tunnel .
docker run --rm -e PORT=18097 -p 18097:18097 \
    -e DZECK_TUNNEL_TOKEN=<token-panjang-acak> dzeck-tunnel
```

Di HostKB: layanan Docker, root akar repo, Dockerfile
path `deploy/tunnel/Dockerfile`, HTTP port + env `PORT`
sama (mis. 18097), `DZECK_TUNNEL_TOKEN` sebagai Secret.
Tanpa token server menolak start. Tanpa volume (state di
memori). Healthcheck `GET /status`.

> **Peringatan HostKB/proxy HTTP:** satu port koordinasi
> melayani request publik HTTP **dan** koneksi
> kontrol/data klien yang berupa TCP polos
> (`DZECK-TUNNEL/1 ...`), bukan HTTP. Proxy HTTP/HTTPS
> HostKB akan menolak koneksi kontrol itu, jadi di HostKB
> yang jalan hanya `GET /` + `/status`; tunnel
> ujung-ke-ujung butuh akses TCP langsung ke port
> koordinasi (host ber-IP publik/port TCP terbuka) sampai
> protokol klien dibungkus WebSocket/TLS. Untuk preview
> publik lewat HostKB hari ini pakai platform deploy
> (`docs/DEPLOY.md`), bukan tunnel.

Untuk URL publik sungguhan operator perlu:

1. Host server ini di mesin ber-IP publik dengan port
   TCP koordinasi terbuka langsung ke klien.
2. DNS wildcard `*.tunnel.contoh.dev` -> host itu.
3. Proxy TLS di depan (sertifikat wildcard) yang
   meneruskan HTTP ke port koordinasi, lalu set
   `DZECK_TUNNEL_DOMAIN` + `DZECK_TUNNEL_SKEMA=https`
   supaya URL tercetak `https://<sub>.tunnel.contoh.dev/`.
4. Tanpa DNS wildcard, routing cadangan path
   `/t/<sub>/...` tetap jalan di host koordinasi.

## Klien

```sh
export DZECK_TUNNEL_TOKEN=<token dari operator>
dzeck tunnel 3000 --server tunnel.contoh.dev:18097
# Tunnel: https://dz-abc123def4.tunnel.contoh.dev/
# Meneruskan ke http://localhost:3000 (berlaku 60 menit, Ctrl-C berhenti)
```

Opsi: `--menit N` (bawaan 60, maks 1440 = 24 jam),
`--detik N` (masa singkat, mis. untuk uji),
`--sub nama` (minta subdomain tertentu `[a-z0-9-]`),
`--tahan` (berjalan di depan; memang bawaan), `--token`.
Server juga bisa dari env `DZECK_TUNNEL_SERVER=host:port`.

Perilaku:

- Subdomain acak aman `dz-<10 hex>` bila tidak diminta.
- Maks **2 tunnel aktif per token**; ketiga ditolak
  pesan Indonesia. Token salah ditolak.
- Masa berlaku habis -> server menutup tunnel, request
  berikutnya `410 tunnel kedaluwarsa`, klien keluar.
- Koneksi koordinasi putus (server restart/jaringan) ->
  klien menyambung ulang otomatis tiap ~1 detik dan
  meminta subdomain yang sama; masa berlaku dihitung
  ulang sejak pendaftaran ulang.
- `Ctrl-C` mengirim `SELESAI`; request berikutnya
  `404 tunnel selesai`.
- Server lokal mati -> `502 server lokal di port N tidak
  merespons`, tunnel tetap hidup.
- Batas bandwidth per tunnel terlampaui -> `429`.
- Header `X-Forwarded-Host`/`X-Forwarded-Proto`
  ditambahkan; header respons aplikasi diteruskan utuh.

## Protokol (TCP, satu port koordinasi)

Semua baris teks diakhiri `\n`; sesudah baris pembuka
koneksi data, byte HTTP mentah dua arah.

```
klien  -> DZECK-TUNNEL/1 KONTROL
server -> TANTANGAN <nonce>
klien  -> DAFTAR <sha256(token:nonce)> <detik> <sub|->
server -> OK <sub> <url> <rahasia-per-tunnel> <detik>
          | DITOLAK <pesan Indonesia>
server -> SAMBUNG <id-request>          (per request publik)
klien  -> (koneksi baru) DZECK-TUNNEL/1 DATA <sub> <id> <rahasia>
          lalu byte HTTP mentah dua arah (streaming)
klien  -> PING            server -> PONG
klien  -> SELESAI         (Ctrl-C)
server -> KEDALUWARSA     (masa berlaku habis)
```

Request publik dibaca kepala HTTP-nya untuk routing
Host `<sub>.<domain>` (atau `/t/<sub>/`), lalu server
meminta klien membuka koneksi data; kepala + byte awal
diteruskan apa adanya, sisanya relay mentah dua arah
dengan `poll` (idle maks 300 detik).

## Batas jujur

- Protokol kontrol/data **TCP polos**: token terlindung
  hash tantangan (token mentah tidak lewat kabel), tetapi
  isi HTTP dan rahasia per-tunnel tidak terenkripsi.
  Untuk publik wajib TLS di depan server koordinasi dan
  jaringan privat/TLS antara klien dan server; klien
  menolak `--server https://...` sampai TLS klien ada.
- Satu proses server koordinasi, state di memori
  (restart = semua tunnel daftar ulang otomatis dari
  klien). Bukan multi-region/anycast.
- Kuota per token, bukan per akun: token adalah kredensial
  operator; distribusi token per pengguna adalah urusan
  operator (daftar `DZECK_TUNNEL_TOKENS`).
