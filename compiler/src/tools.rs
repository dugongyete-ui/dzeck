//! Perkakas Fase 10: package manager, LSP, dan debugger sederhana.

use std::io::{BufRead, Read, Write};
use std::path::Path;

/// Buat proyek DZECK baru: `dzeckc new <nama>`.
pub fn pkg_new(nama: &str) -> Result<String, String> {
    let dir = Path::new(nama);
    if dir.exists() {
        return Err(format!("direktori '{nama}' sudah ada"));
    }
    std::fs::create_dir_all(dir.join("src")).map_err(|e| format!("gagal membuat proyek: {e}"))?;
    std::fs::write(
        dir.join("dzeck.toml"),
        format!("[paket]\nnama = \"{nama}\"\nversi = \"0.1.0\"\n\n[dependensi]\n"),
    )
    .map_err(|e| e.to_string())?;
    std::fs::write(
        dir.join("src/main.dzeck"),
        "fn main() {\n    println(\"Halo dari DZECK\");\n}\n",
    )
    .map_err(|e| e.to_string())?;
    Ok(format!(
        "OK: proyek '{nama}' dibuat (dzeck.toml + src/main.dzeck)"
    ))
}

/// Tambah dependensi ke dzeck.toml di direktori sekarang.
pub fn pkg_add(nama: &str, versi: &str) -> Result<String, String> {
    let path = Path::new("dzeck.toml");
    let mut isi = std::fs::read_to_string(path)
        .map_err(|_| "dzeck.toml tidak ditemukan; jalankan 'dzeckc new <nama>' dulu".to_string())?;
    if !isi.contains("[dependensi]") {
        isi.push_str("\n[dependensi]\n");
    }
    if isi
        .lines()
        .any(|l| l.trim_start().starts_with(&format!("{nama} ")))
    {
        return Err(format!("dependensi '{nama}' sudah ada di dzeck.toml"));
    }
    isi.push_str(&format!("{nama} = \"{versi}\"\n"));
    std::fs::write(path, isi).map_err(|e| e.to_string())?;
    Ok(format!("OK: dependensi {nama} {versi} ditambahkan"))
}

/// Daftar dependensi dari dzeck.toml.
pub fn pkg_list() -> Result<String, String> {
    let isi = std::fs::read_to_string("dzeck.toml")
        .map_err(|_| "dzeck.toml tidak ditemukan".to_string())?;
    let mut hasil = String::new();
    let mut dalam_dep = false;
    for line in isi.lines() {
        let t = line.trim();
        if t.starts_with('[') {
            dalam_dep = t == "[dependensi]";
            continue;
        }
        if dalam_dep && t.contains('=') {
            hasil.push_str(&format!("{t}\n"));
        }
    }
    if hasil.is_empty() {
        hasil.push_str("(belum ada dependensi)\n");
    }
    Ok(hasil)
}

fn registry_dir() -> std::path::PathBuf {
    let home = std::env::var("HOME").unwrap_or_else(|_| ".".into());
    Path::new(&home).join(".dzeck").join("registry")
}

fn baca_manifest() -> Result<(String, String), String> {
    let isi = std::fs::read_to_string("dzeck.toml")
        .map_err(|_| "dzeck.toml tidak ditemukan".to_string())?;
    let mut nama = String::new();
    let mut versi = String::new();
    for line in isi.lines() {
        let t = line.trim();
        if let Some(v) = t.strip_prefix("nama") {
            nama = v
                .trim()
                .trim_start_matches('=')
                .trim()
                .trim_matches('"')
                .to_string();
        }
        if let Some(v) = t.strip_prefix("versi") {
            versi = v
                .trim()
                .trim_start_matches('=')
                .trim()
                .trim_matches('"')
                .to_string();
        }
    }
    if nama.is_empty() || versi.is_empty() {
        return Err("dzeck.toml tidak punya nama/versi".into());
    }
    Ok((nama, versi))
}

/// Terbitkan paket sekarang ke registry lokal ~/.dzeck/registry.
pub fn pkg_publish() -> Result<String, String> {
    let (nama, versi) = baca_manifest()?;
    let tujuan = registry_dir().join(&nama).join(&versi);
    std::fs::create_dir_all(tujuan.join("src")).map_err(|e| e.to_string())?;
    std::fs::copy("dzeck.toml", tujuan.join("dzeck.toml")).map_err(|e| e.to_string())?;
    let mut jumlah = 0;
    for entri in std::fs::read_dir("src").map_err(|e| e.to_string())? {
        let entri = entri.map_err(|e| e.to_string())?;
        if entri.path().extension().is_some_and(|x| x == "dzeck") {
            std::fs::copy(entri.path(), tujuan.join("src").join(entri.file_name()))
                .map_err(|e| e.to_string())?;
            jumlah += 1;
        }
    }
    Ok(format!(
        "OK: {nama} {versi} diterbitkan ke registry lokal ({jumlah} berkas)"
    ))
}

/// Pasang paket dari registry lokal ke vendor/<nama>/.
pub fn pkg_install(nama: &str, versi: &str) -> Result<String, String> {
    let sumber = registry_dir().join(nama).join(versi).join("src");
    if !sumber.exists() {
        return Err(format!("paket {nama} {versi} tidak ada di registry lokal"));
    }
    let tujuan = Path::new("vendor").join(nama);
    std::fs::create_dir_all(&tujuan).map_err(|e| e.to_string())?;
    let mut jumlah = 0;
    for entri in std::fs::read_dir(&sumber).map_err(|e| e.to_string())? {
        let entri = entri.map_err(|e| e.to_string())?;
        std::fs::copy(entri.path(), tujuan.join(entri.file_name())).map_err(|e| e.to_string())?;
        jumlah += 1;
    }
    let _ = pkg_add(nama, versi);
    Ok(format!(
        "OK: {nama} {versi} terpasang ke vendor/{nama}/ ({jumlah} berkas)"
    ))
}

fn json_escape(s: &str) -> String {
    s.replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace('\n', "\\n")
        .replace('\r', "\\r")
        .replace('\t', "\\t")
}

fn ambil_string_json(json: &str, kunci: &str) -> Option<String> {
    let pola = format!("\"{kunci}\"");
    let pos = json.find(&pola)? + pola.len();
    let sisa = json[pos..].trim_start().strip_prefix(':')?.trim_start();
    let sisa = sisa.strip_prefix('"')?;
    let mut hasil = String::new();
    let mut chars = sisa.chars();
    while let Some(c) = chars.next() {
        match c {
            '"' => return Some(hasil),
            '\\' => match chars.next() {
                Some('n') => hasil.push('\n'),
                Some('t') => hasil.push('\t'),
                Some('r') => hasil.push('\r'),
                Some(lain) => hasil.push(lain),
                None => break,
            },
            lain => hasil.push(lain),
        }
    }
    Some(hasil)
}

fn ambil_id_json(json: &str) -> Option<String> {
    let pos = json.find("\"id\"")? + 4;
    let sisa = json[pos..].trim_start().strip_prefix(':')?.trim_start();
    let akhir = sisa.find([',', '}']).unwrap_or(sisa.len());
    Some(sisa[..akhir].trim().to_string())
}

fn kirim_lsp(out: &mut impl Write, isi: &str) {
    let _ = write!(out, "Content-Length: {}\r\n\r\n{}", isi.len(), isi);
    let _ = out.flush();
}

fn diagnostik_lsp(uri: &str, sumber: &str) -> String {
    let (_, diags) = crate::check_source(sumber);
    let mut items = Vec::new();
    for d in diags.items() {
        let (line, col) = (d.span.line, d.span.col);
        let _ = sumber;
        items.push(format!(
            "{{\"range\":{{\"start\":{{\"line\":{},\"character\":{}}},\"end\":{{\"line\":{},\"character\":{}}}}},\"severity\":{},\"code\":\"{}\",\"source\":\"dzeckc\",\"message\":\"{}\"}}",
            line - 1,
            col - 1,
            line - 1,
            col,
            if d.severity == crate::diagnostics::Severity::Error {
                1
            } else {
                2
            },
            d.code,
            json_escape(&d.message)
        ));
    }
    format!(
        "{{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/publishDiagnostics\",\"params\":{{\"uri\":\"{}\",\"diagnostics\":[{}]}}}}",
        json_escape(uri),
        items.join(",")
    )
}

/// Server LSP sederhana lewat stdio: initialize, didOpen/didChange
/// (publishDiagnostics), shutdown, exit.
pub fn run_lsp() {
    let stdin = std::io::stdin();
    let mut reader = stdin.lock();
    let stdout = std::io::stdout();
    let mut out = stdout.lock();
    loop {
        let mut panjang = 0usize;
        loop {
            let mut line = String::new();
            if reader.read_line(&mut line).unwrap_or(0) == 0 {
                return;
            }
            let t = line.trim();
            if t.is_empty() {
                break;
            }
            if let Some(v) = t.strip_prefix("Content-Length:") {
                panjang = v.trim().parse().unwrap_or(0);
            }
        }
        if panjang == 0 {
            continue;
        }
        let mut buf = vec![0u8; panjang];
        if reader.read_exact(&mut buf).is_err() {
            return;
        }
        let pesan = String::from_utf8_lossy(&buf).to_string();
        let metode = ambil_string_json(&pesan, "method").unwrap_or_default();
        match metode.as_str() {
            "initialize" => {
                let id = ambil_id_json(&pesan).unwrap_or_else(|| "1".into());
                kirim_lsp(
                    &mut out,
                    &format!(
                        "{{\"jsonrpc\":\"2.0\",\"id\":{id},\"result\":{{\"capabilities\":{{\"textDocumentSync\":1,\"completionProvider\":{{}},\"hoverProvider\":true}},\"serverInfo\":{{\"name\":\"dzeckc-lsp\",\"version\":\"1.1.0\"}}}}}}"
                    ),
                );
            }
            "textDocument/didOpen" | "textDocument/didChange" => {
                let uri = ambil_string_json(&pesan, "uri").unwrap_or_default();
                let teks = ambil_string_json(&pesan, "text").unwrap_or_default();
                if !uri.is_empty() {
                    kirim_lsp(&mut out, &diagnostik_lsp(&uri, &teks));
                }
            }
            "textDocument/completion" => {
                let id = ambil_id_json(&pesan).unwrap_or_else(|| "1".into());
                let kata = [
                    "fn",
                    "let",
                    "let mut",
                    "struct",
                    "enum",
                    "impl",
                    "match",
                    "if",
                    "else",
                    "while",
                    "loop",
                    "for",
                    "return",
                    "break",
                    "continue",
                    "mod",
                    "use",
                    "pub",
                    "extern",
                    "println",
                    "print",
                    "args",
                    "read_file",
                    "write_file",
                    "thread_spawn",
                    "thread_join",
                    "python_eval",
                    "js_eval",
                    "json_get",
                    "split",
                    "trim",
                    "upper",
                    "lower",
                    "assert",
                    "panic",
                    "sleep_ms",
                ];
                let items: Vec<String> = kata
                    .iter()
                    .map(|k| format!("{{\"label\":\"{k}\",\"kind\":14}}"))
                    .collect();
                kirim_lsp(
                    &mut out,
                    &format!(
                        "{{\"jsonrpc\":\"2.0\",\"id\":{id},\"result\":[{}]}}",
                        items.join(",")
                    ),
                );
            }
            "textDocument/hover" => {
                let id = ambil_id_json(&pesan).unwrap_or_else(|| "1".into());
                kirim_lsp(
                    &mut out,
                    &format!(
                        "{{\"jsonrpc\":\"2.0\",\"id\":{id},\"result\":{{\"contents\":{{\"kind\":\"markdown\",\"value\":\"**DZECK** — bahasa pemrograman universal. Lihat docs/GRAMMAR.md untuk sintaks lengkap.\"}}}}}}"
                    ),
                );
            }
            "shutdown" => {
                let id = ambil_id_json(&pesan).unwrap_or_else(|| "1".into());
                kirim_lsp(
                    &mut out,
                    &format!("{{\"jsonrpc\":\"2.0\",\"id\":{id},\"result\":null}}"),
                );
            }
            "exit" => return,
            _ => {
                if let Some(id) = ambil_id_json(&pesan) {
                    kirim_lsp(
                        &mut out,
                        &format!("{{\"jsonrpc\":\"2.0\",\"id\":{id},\"result\":null}}"),
                    );
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lsp_diagnostik_json() {
        let hasil = diagnostik_lsp("file:///x.dzeck", "fn main() { println(belum_ada); }");
        assert!(hasil.contains("publishDiagnostics"), "{hasil}");
        assert!(hasil.contains("E0201"), "{hasil}");
    }

    #[test]
    fn json_helpers() {
        assert_eq!(
            ambil_string_json("{\"method\":\"initialize\"}", "method").as_deref(),
            Some("initialize")
        );
        assert_eq!(ambil_id_json("{\"id\":7}").as_deref(), Some("7"));
    }
}
