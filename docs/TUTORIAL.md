# Tutorial DZECK — dari nol sampai website

## 1. Coba tanpa install
Buka playground: `python3 playground/server.py` lalu http://localhost:8090
Tulis kode, klik Run.

## 2. Install
Unduh paket binary, jalankan `./install.sh`, lalu `dzeckc --version`.

## 3. Program pertama
```dzeck
fn main() {
    println("Halo DZECK!");
}
```
Kompilasi: `dzeckc halo.dzeck -o halo && ./halo`

## 4. Variabel, fungsi, perulangan
```dzeck
fn fib(n: i64) -> i64 {
    if n < 2 { return n; }
    return fib(n - 1) + fib(n - 2);
}
fn main() {
    for i in 0..10 { println(fib(i)); }
}
```

## 5. Struct, Vec, Map
Lihat `examples/struct_enum.dzeck` dan `examples/koleksi.dzeck`.

## 6. Website
```dzeck
fn handler(request: String) -> String {
    return http_response(200, "text/html", "<h1>Halo DZECK</h1>");
}
fn main() { http_serve(8080, handler); }
```
Jalankan, buka http://localhost:8080. Contoh lengkap: `examples/website.dzeck`.

## 7. Database
```dzeck
fn main() {
    print(sqlite_exec("app.db", "SELECT nama FROM siswa;"));
}
```

## 8. Vibe coding dengan AI
Tempel isi `llms.txt` ke AI favoritmu, minta ia menulis program DZECK.
Ekstensi editor ada di `editors/vscode/`.
