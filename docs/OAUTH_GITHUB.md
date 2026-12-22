# Login GitHub untuk Registry DZECK (OAuth Device Flow)

`pkg login-github` membuat namespace registry sama dengan
username GitHub kamu, tanpa kata sandi dan tanpa client
secret. Alurnya device flow resmi GitHub:

1. `pkg` meminta device code ke GitHub memakai **client id**
   OAuth App DZECK.
2. `pkg` menampilkan alamat verifikasi + kode (mis.
   `Buka https://github.com/login/device lalu masukkan kode: WDJB-MJHT`).
3. Kamu membuka alamat itu di browser, login GitHub, dan
   menyetujui.
4. `pkg` polling sampai GitHub memberi token akses, lalu
   menukarnya ke registry (`POST /login/github`). Registry
   memverifikasi token itu ke GitHub API `GET /user`,
   mengambil `login` sebagai namespace (huruf kecil), dan
   menerbitkan token registry.
5. Token registry disimpan `pkg` di `~/.dzeck/credentials`
   (chmod 600), sama seperti `pkg login` biasa. Token GitHub
   **tidak disimpan** pkg maupun registry.

Tidak ada scope yang diminta: token GitHub hanya bisa membaca
profil publik, cukup untuk membuktikan username.

Registry publik DZECK: <https://dzeck-registry-iqw13u.hostkb.com>
(playground: <https://dzeck-playground-z0lq45.hostkb.com>,
situs: <https://dugongyete-ui.github.io/dzeck/>). Ketiganya
hidup dan terverifikasi pada 2026-12-22; login GitHub nyata ke
registry publik sudah berhasil dan paket pertama
`dugongyete-ui/hitung` 0.1.0 sudah terbit. Catatan jujur:
persistensi basis data registry di HostKB saat redeploy belum
terbukti.

```sh
pkg login-github https://dzeck-registry-iqw13u.hostkb.com
# buka https://github.com/login/device, masukkan kode yang tampil
pkg install dugongyete-ui/hitung "0.1.0" https://dzeck-registry-iqw13u.hostkb.com
```

## OAuth App resmi (sudah terdaftar)

OAuth App **DZECK Registry** sudah didaftarkan dzeck pada
2026-12-22 dengan Device Flow aktif, dan Client ID resminya
sudah tertanam di `pkg`. Langkah pendaftaran di bawah ini
disimpan sebagai catatan/referensi bila suatu saat perlu
mendaftarkan ulang:

1. Login GitHub sebagai **dugongyete-ui**, buka
   <https://github.com/settings/developers>.
2. Tab **OAuth Apps** → tombol **New OAuth App**.
3. Isi formulir:
   - **Application name**: `DZECK Registry`
   - **Homepage URL**: `https://dugongyete-ui.github.io/dzeck/`
     (situs resmi; registry publik di
     `https://dzeck-registry-iqw13u.hostkb.com`)
   - **Application description** (opsional):
     `Login registry paket DZECK dengan akun GitHub`
   - **Authorization callback URL**:
     `https://dugongyete-ui.github.io/dzeck/`
     Device flow tidak memakai callback, tapi GitHub mewajibkan
     kolom ini terisi URL yang sah; isi sama dengan Homepage.
   - **Enable Device Flow**: **centang**. Ini wajib — tanpa
     centang ini GitHub menolak permintaan device code.
4. Klik **Register application**.
5. Di halaman aplikasi yang baru dibuat, salin **Client ID**
   (bentuknya seperti `Ov23li...` atau 20 karakter heksadesimal).
   Client ID bukan rahasia; aman dibagikan ke pengguna `pkg`
   dan ditulis di dokumentasi.
6. **Jangan** membuat/memakai **client secret**: device flow
   tidak membutuhkannya, dan secret tidak boleh masuk ke
   `pkg`, env pengguna, atau repo.

Pengguna cukup:

```sh
# Client ID resmi sudah tertanam di pkg; env ini hanya untuk menimpa
# export DZECK_GITHUB_CLIENT_ID=<client-id-lain>
pkg login-github https://dzeck-registry-iqw13u.hostkb.com
# Buka https://github.com/login/device lalu masukkan kode: XXXX-XXXX
# OK: login GitHub sebagai dugongyete-ui di https://dzeck-registry-iqw13u.hostkb.com
pkg publish ./paketku https://dzeck-registry-iqw13u.hostkb.com
pkg install dugongyete-ui/hitung "0.1.0" https://dzeck-registry-iqw13u.hostkb.com
```

Namespace paket harus sama dengan username GitHub huruf kecil
(`pemilik = "dugongyete-ui"` di `dzeck.toml`).

## Konfigurasi env

| Env | Di mana | Bawaan | Keterangan |
|---|---|---|---|
| `DZECK_GITHUB_CLIENT_ID` | mesin pengguna `pkg` | Client ID resmi DZECK Registry (tertanam) | Timpa hanya bila memakai OAuth App lain |
| `DZECK_GITHUB_OAUTH_BASE` | mesin pengguna `pkg` | `https://github.com` | Basis OAuth; ganti hanya untuk GitHub Enterprise atau mock tes |
| `DZECK_GITHUB_API_BASE` | server registry | `https://api.github.com` | Basis API untuk verifikasi `GET /user`; ganti hanya untuk GitHub Enterprise atau mock tes |

Registry tidak butuh client id/secret sama sekali: ia hanya
memverifikasi token yang dibawa `pkg` ke GitHub API dengan
header `Authorization: Bearer ...` dan
`User-Agent: dzeck-registry`.

## Aturan namespace dan token

- Namespace = `login` GitHub, diubah ke huruf kecil
  (`Dzeck-Uji` → `dzeck-uji`).
- Aturan nama registry tetap berlaku: 2–32 karakter,
  `[a-z][a-z0-9_-]`. Login GitHub di luar itu (mis. 1
  karakter, mulai angka, atau lebih dari 32 karakter) ditolak
  `400` dengan pesan jelas.
- Namespace yang **sudah didaftarkan sebagai akun lokal**
  (`POST /akun`) tidak bisa diambil alih lewat GitHub:
  `POST /login/github` menjawab `409`. Ini mencegah perebutan
  namespace, tapi berarti nama yang keburu didaftarkan lokal
  oleh orang lain harus diselesaikan manual oleh operator
  registry.
- Login GitHub ulang untuk akun yang sama **memutar token
  registry**: token lama langsung tidak sah (`401`), token
  baru tersimpan di `~/.dzeck/credentials`.
- Token GitHub salah/kedaluwarsa ditolak registry `401`;
  GitHub API tidak terjangkau dijawab `502`.
- Pakai URL registry `https://` di produksi. Token GitHub
  diteruskan `pkg` → registry sekali untuk diverifikasi;
  lewat `http://` token itu lewat teks polos (hanya layak
  untuk registry lokal saat pengembangan).

## Bukti dan batas jujur

Sudah terbukti terhadap **mock GitHub lokal**
(`scripts/mock-github.py`, meniru device code, polling
`authorization_pending`, `GET /user`, respons
`Transfer-Encoding: chunked`, dan kewajiban User-Agent):

```sh
sh scripts/oauth-github-test.sh   # 13/13 lulus
```

Mencakup: login penuh, user_code tampil, namespace huruf
kecil, publish namespace hasil login `201`, token GitHub
salah `401`, token berisi CRLF `400`, namespace lokal `409`,
dan putaran token saat login ulang.

**Terbukti nyata (2026-12-22)**: OAuth App DZECK Registry
terdaftar dengan Device Flow aktif, dan
`pkg login-github https://dzeck-registry-iqw13u.hostkb.com`
berhasil login sebagai `dugongyete-ui` lewat
`https://github.com/login/device`; paket pertama
`dugongyete-ui/hitung` 0.1.0 terbit di registry publik.
Jalur HTTPS-nya memakai verifikasi sertifikat + nama host
yang sama dengan `stdlib::https_get` (termasuk dukungan
proxy CONNECT dari env). Bila GitHub mengubah bentuk respons
atau menolak sesuatu, pesan error `pkg`/registry menampilkan
status dan isi respons GitHub apa adanya untuk didiagnosis.
Catatan jujur: persistensi basis data registry publik di
HostKB saat redeploy/restart belum terbukti.

Batas lain: belum ada pencabutan token registry dari sisi
pengguna (login ulang adalah cara memutarnya), belum
rate-limit di registry, dan registry melayani request
berurutan sehingga satu login GitHub menahan request lain
selama panggilan ke GitHub API berlangsung.
