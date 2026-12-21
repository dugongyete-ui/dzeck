# DZECK 1.3 — Siap Publik

Checklist produksi publik yang dikerjakan:

- Server HTTP bawaan `http_serve(port, handler)` +
  `http_response(status, content_type, body)`; contoh website
  `examples/website.dzeck` terbukti melayani /, /api/halo,
  /tentang lewat curl.
- Database `sqlite_exec(db, sql)` lewat libsqlite3 dinamis.
- Playground browser `playground/server.py` + `index.html`:
  editor + Run tanpa install, terbukti mengembalikan hasil.
- Ekstensi VS Code `editors/vscode/` (sintaks, snippet).
- Panduan AI `llms.txt` untuk vibe coding.
- Lisensi MIT, tutorial `docs/TUTORIAL.md`.
- Paket binary siap pakai (dzeckc + contoh + playground +
  ekstensi + docs) tanpa perlu build dari sumber.

Yang masih butuh pemilik: akun GitHub untuk publish dan domain
situs resmi. Linker sendiri dan registry online adalah langkah
berikutnya.
