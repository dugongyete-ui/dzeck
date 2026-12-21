//! Frontend sumber bahasa lain (Fase 9, universal tingkat 4).
//!
//! Menerjemahkan subset Python, JavaScript, dan C menjadi kode
//! DZECK yang dapat dikompilasi dzeckc. Ini transpiler subset
//! (fungsi, if/while/for, aritmetika, print), bukan penerjemah
//! bahasa penuh; konstruksi di luar subset diteruskan sebagai
//! komentar agar terlihat dan dapat diperbaiki manual.

use std::collections::HashSet;

fn ganti_kata(s: &str, dari: &str, ke: &str) -> String {
    let mut hasil = String::new();
    let mut sisa = s;
    while let Some(pos) = sisa.find(dari) {
        let sebelum_ok = pos == 0
            || !sisa[..pos]
                .chars()
                .last()
                .is_some_and(|c| c.is_alphanumeric() || c == '_');
        let sesudah = &sisa[pos + dari.len()..];
        let sesudah_ok = !sesudah
            .chars()
            .next()
            .is_some_and(|c| c.is_alphanumeric() || c == '_');
        hasil.push_str(&sisa[..pos]);
        if sebelum_ok && sesudah_ok {
            hasil.push_str(ke);
        } else {
            hasil.push_str(dari);
        }
        sisa = sesudah;
    }
    hasil.push_str(sisa);
    hasil
}

fn expr_umum(e: &str) -> String {
    let mut s = e.trim().trim_end_matches(';').trim().to_string();
    s = s.replace("===", "==").replace("!==", "!=");
    s = ganti_kata(&s, "True", "true");
    s = ganti_kata(&s, "False", "false");
    s = ganti_kata(&s, "None", "null");
    s = ganti_kata(&s, "and", "&&");
    s = ganti_kata(&s, "or", "||");
    s = ganti_kata(&s, "not", "!");
    s = s.replace("//", "/");
    s = s.replace('\'', "\"");
    s
}

fn tipe_dari_nilai(v: &str) -> &'static str {
    let t = v.trim();
    if t.starts_with('"') {
        "String"
    } else if t == "true" || t == "false" {
        "bool"
    } else if t.contains('.') && t.chars().next().is_some_and(|c| c.is_ascii_digit()) {
        "f64"
    } else {
        "i64"
    }
}

/// Terjemahkan subset Python menjadi DZECK.
pub fn from_python(src: &str) -> String {
    let mut out = String::from("// Dihasilkan dzeckc --from-python (subset).\n");
    let mut main_body: Vec<String> = Vec::new();
    let mut in_fn = false;
    let mut fn_indent = 0usize;
    let mut declared: HashSet<String> = HashSet::new();
    let mut main_declared: HashSet<String> = HashSet::new();
    let mut block_stack: Vec<usize> = Vec::new();

    let emit = |out: &mut String,
                main_body: &mut Vec<String>,
                in_fn: bool,
                indent: usize,
                baris: String| {
        let pad = "    ".repeat(indent + 1);
        if in_fn {
            out.push_str(&format!("{}{}\n", pad, baris));
        } else {
            main_body.push(format!("{}{}", pad, baris));
        }
    };

    for raw in src.lines() {
        let line = raw.trim_end();
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        let indent = (line.len() - line.trim_start().len()) / 4;
        if in_fn && indent <= fn_indent && !trimmed.starts_with("def ") {
            while block_stack.pop().is_some() {
                out.push_str("    }\n");
            }
            out.push_str("}\n\n");
            in_fn = false;
            declared.clear();
        }
        if let Some(rest) = trimmed.strip_prefix("def ") {
            if in_fn {
                while block_stack.pop().is_some() {
                    out.push_str("    }\n");
                }
                out.push_str("}\n\n");
            }
            let rest = rest.trim_end_matches(':');
            let (nama, params) = rest.split_once('(').unwrap_or((rest, ")"));
            let params = params.trim_end_matches(')');
            let ps: Vec<String> = params
                .split(',')
                .map(|p| p.trim())
                .filter(|p| !p.is_empty())
                .map(|p| format!("{}: i64", p.split('=').next().unwrap().trim()))
                .collect();
            out.push_str(&format!(
                "fn {}({}) -> i64 {{\n",
                nama.trim(),
                ps.join(", ")
            ));
            in_fn = true;
            fn_indent = indent;
            declared = params
                .split(',')
                .map(|p| p.trim().split('=').next().unwrap().trim().to_string())
                .collect();
            block_stack.clear();
            continue;
        }
        // Tutup blok yang indentasinya berakhir.
        while block_stack.last().is_some_and(|b| indent <= *b) {
            block_stack.pop();
            emit(&mut out, &mut main_body, in_fn, indent, "}".to_string());
        }
        let decl = if in_fn {
            &mut declared
        } else {
            &mut main_declared
        };
        let stmt = trimmed.trim_end_matches(':');
        if let Some(rest) = stmt.strip_prefix("return ") {
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("return {};", expr_umum(rest)),
            );
        } else if stmt == "return" || stmt == "pass" {
            if stmt == "return" {
                emit(&mut out, &mut main_body, in_fn, indent, "return 0;".into());
            }
        } else if let Some(rest) = stmt.strip_prefix("if ") {
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("if {} {{", expr_umum(rest)),
            );
            block_stack.push(indent);
        } else if let Some(rest) = stmt.strip_prefix("elif ") {
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("}} else if {} {{", expr_umum(rest)),
            );
            block_stack.push(indent);
        } else if stmt == "else" {
            emit(&mut out, &mut main_body, in_fn, indent, "} else {".into());
            block_stack.push(indent);
        } else if let Some(rest) = stmt.strip_prefix("while ") {
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("while {} {{", expr_umum(rest)),
            );
            block_stack.push(indent);
        } else if let Some(rest) = stmt.strip_prefix("for ") {
            // for i in range(n): / range(a, b)
            if let Some((var, range)) = rest.split_once(" in range(") {
                let range = range.trim_end_matches(')');
                let bagian: Vec<&str> = range.split(',').collect();
                let (awal, akhir) = if bagian.len() == 2 {
                    (bagian[0].trim(), bagian[1].trim())
                } else {
                    ("0", bagian[0].trim())
                };
                emit(
                    &mut out,
                    &mut main_body,
                    in_fn,
                    indent,
                    format!(
                        "for {} in {}..{} {{",
                        var.trim(),
                        expr_umum(awal),
                        expr_umum(akhir)
                    ),
                );
                block_stack.push(indent);
            } else {
                emit(
                    &mut out,
                    &mut main_body,
                    in_fn,
                    indent,
                    format!("// belum didukung: {}", trimmed),
                );
            }
        } else if let Some(rest) = stmt.strip_prefix("print(") {
            let dalam = rest.strip_suffix(')').unwrap_or(rest);
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("println({});", expr_umum(dalam)),
            );
        } else if let Some((nama, nilai)) = stmt.split_once('=') {
            let nama = nama.trim().trim_end_matches(['+', '-', '*', '/']);
            let op = if stmt.contains("+=") {
                "+="
            } else if stmt.contains("-=") {
                "-="
            } else if stmt.contains("*=") {
                "*="
            } else {
                "="
            };
            if op != "=" || decl.contains(nama) {
                let baris = if op == "=" {
                    format!("{} = {};", nama, expr_umum(nilai))
                } else {
                    format!("{} = {} {} {};", nama, nama, &op[..1], expr_umum(nilai))
                };
                emit(&mut out, &mut main_body, in_fn, indent, baris);
            } else {
                decl.insert(nama.to_string());
                emit(
                    &mut out,
                    &mut main_body,
                    in_fn,
                    indent,
                    format!(
                        "let mut {}: {} = {};",
                        nama,
                        tipe_dari_nilai(nilai),
                        expr_umum(nilai)
                    ),
                );
            }
        } else {
            emit(
                &mut out,
                &mut main_body,
                in_fn,
                indent,
                format!("{};", expr_umum(stmt)),
            );
        }
    }
    if in_fn {
        while block_stack.pop().is_some() {
            out.push_str("    }\n");
        }
        out.push_str("    return 0;\n}\n\n");
    }
    if !main_body.is_empty() {
        out.push_str("fn main() {\n");
        for b in main_body {
            out.push_str(&b);
            out.push('\n');
        }
        out.push_str("}\n");
    }
    out
}

/// Terjemahkan subset JavaScript menjadi DZECK.
pub fn from_js(src: &str) -> String {
    let mut out = String::from("// Dihasilkan dzeckc --from-js (subset).\n");
    let mut declared: HashSet<String> = HashSet::new();
    let mut main_body: Vec<String> = Vec::new();
    let mut depth = 0i32;
    let mut in_fn = false;
    for raw in src.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with("//") {
            continue;
        }
        if let Some(rest) = line.strip_prefix("function ") {
            let (nama, params) = rest.split_once('(').unwrap_or((rest, ")"));
            let params = params.split(')').next().unwrap_or("");
            let ps: Vec<String> = params
                .split(',')
                .map(|p| p.trim())
                .filter(|p| !p.is_empty())
                .map(|p| format!("{}: i64", p))
                .collect();
            declared = params.split(',').map(|p| p.trim().to_string()).collect();
            out.push_str(&format!(
                "fn {}({}) -> i64 {{\n",
                nama.trim(),
                ps.join(", ")
            ));
            depth += 1;
            in_fn = true;
            continue;
        }
        if line == "}" {
            depth -= 1;
            if in_fn {
                out.push_str("}\n");
                if depth == 0 {
                    in_fn = false;
                }
            } else {
                main_body.push("    }\n".to_string());
            }
            continue;
        }
        let mut s = line.to_string();
        s = s.replace("console.log(", "println(");
        if let Some(rest) = s
            .strip_prefix("let ")
            .or_else(|| s.strip_prefix("const "))
            .or_else(|| s.strip_prefix("var "))
        {
            if let Some((nama, nilai)) = rest.split_once('=') {
                let nama = nama.trim();
                declared.insert(nama.to_string());
                let baris = format!(
                    "    let mut {}: {} = {};\n",
                    nama,
                    tipe_dari_nilai(nilai),
                    expr_umum(nilai)
                );
                if in_fn {
                    out.push_str(&baris);
                } else {
                    main_body.push(baris);
                }
                continue;
            }
        }
        if s.starts_with("for ") || s.starts_with("for(") {
            // for (let i = 0; i < n; i++) {
            let dalam = s
                .trim_start_matches("for")
                .trim()
                .trim_start_matches('(')
                .trim_end_matches('{')
                .trim()
                .trim_end_matches(')');
            let bagian: Vec<&str> = dalam.split(';').collect();
            if bagian.len() == 3 {
                let init = bagian[0].trim().trim_start_matches("let ").trim();
                if let Some((nama, awal)) = init.split_once('=') {
                    let cond = bagian[1].trim();
                    let akhir = cond
                        .split('<')
                        .nth(1)
                        .unwrap_or("0")
                        .trim()
                        .trim_end_matches('=');
                    let baris = format!(
                        "    for {} in {}..{} {{\n",
                        nama.trim(),
                        expr_umum(awal),
                        expr_umum(akhir)
                    );
                    if in_fn {
                        out.push_str(&baris);
                    } else {
                        main_body.push(baris);
                    }
                    depth += 1;
                    continue;
                }
            }
        }
        // if/while/else diteruskan dengan ekspresi dibersihkan.
        let mut bersih = expr_umum(&s);
        if !bersih.ends_with('{') && !bersih.ends_with('}') && !bersih.ends_with(';') {
            bersih.push(';');
        }
        if bersih.ends_with('{') {
            depth += 1;
        }
        if in_fn {
            out.push_str(&format!("    {}\n", bersih));
        } else {
            main_body.push(format!("    {}\n", bersih));
        }
    }
    if !main_body.is_empty() {
        out.push_str("fn main() {\n");
        for b in main_body {
            out.push_str(&b);
        }
        out.push_str("}\n");
    }
    out
}

/// Terjemahkan subset C menjadi DZECK.
pub fn from_c(src: &str) -> String {
    let mut out = String::from("// Dihasilkan dzeckc --from-c (subset).\n");
    let mut in_main = false;
    let tipe_c = [
        ("int", "i64"),
        ("long", "i64"),
        ("double", "f64"),
        ("float", "f64"),
        ("char *", "String"),
        ("char*", "String"),
        ("void", "unit"),
    ];
    for raw in src.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') || line.starts_with("//") {
            continue;
        }
        // Definisi fungsi: tipe nama(params) {
        let mut ditangani = false;
        for (ct, dt) in tipe_c {
            if let Some(rest) = line.strip_prefix(&format!("{} ", ct)) {
                if rest.contains('(') && line.ends_with('{') {
                    let (nama, params) = rest.split_once('(').unwrap();
                    let params = params.trim_end_matches('{').trim().trim_end_matches(')');
                    let ps: Vec<String> = params
                        .split(',')
                        .map(|p| p.trim())
                        .filter(|p| !p.is_empty() && *p != "void")
                        .map(|p| {
                            let mut kata: Vec<&str> = p.split_whitespace().collect();
                            let nama_p = kata.pop().unwrap_or("arg");
                            format!("{}: i64", nama_p.trim_start_matches('*'))
                        })
                        .collect();
                    if nama.trim() == "main" {
                        in_main = true;
                        out.push_str("fn main() {\n");
                    } else if dt == "unit" {
                        out.push_str(&format!("fn {}({}) {{\n", nama.trim(), ps.join(", ")));
                    } else {
                        out.push_str(&format!(
                            "fn {}({}) -> {} {{\n",
                            nama.trim(),
                            ps.join(", "),
                            dt
                        ));
                    }
                    ditangani = true;
                } else if rest.contains('=') || rest.ends_with(';') {
                    // Deklarasi variabel.
                    let rest = rest.trim_end_matches(';');
                    if let Some((nama, nilai)) = rest.split_once('=') {
                        out.push_str(&format!(
                            "    let mut {}: {} = {};\n",
                            nama.trim().trim_start_matches('*'),
                            dt,
                            expr_umum(nilai)
                        ));
                    } else {
                        out.push_str(&format!(
                            "    let mut {}: {} = 0;\n",
                            rest.trim().trim_start_matches('*'),
                            dt
                        ));
                    }
                    ditangani = true;
                }
                break;
            }
        }
        if ditangani {
            continue;
        }
        if let Some(rest) = line.strip_prefix("printf(") {
            // printf("%d\n", x); -> println(x);
            let dalam = rest.trim_end_matches(';').strip_suffix(')').unwrap_or(rest);
            let bagian = dalam.splitn(2, ',').collect::<Vec<_>>();
            if bagian.len() == 2 {
                out.push_str(&format!("    println({});\n", expr_umum(bagian[1])));
            } else {
                out.push_str(&format!("    println({});\n", expr_umum(dalam)));
            }
            continue;
        }
        if line == "}" {
            in_main = false;
            out.push_str("}\n");
            continue;
        }
        if in_main && line.starts_with("return") {
            continue;
        }
        let mut bersih = expr_umum(line);
        if !bersih.ends_with('{') && !bersih.ends_with('}') && !bersih.ends_with(';') {
            bersih.push(';');
        }
        out.push_str(&format!("    {}\n", bersih));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn python_subset() {
        let hasil = from_python(
            "def fib(n):\n    if n < 2:\n        return n\n    return fib(n - 1) + fib(n - 2)\nprint(fib(10))\n",
        );
        assert!(hasil.contains("fn fib(n: i64) -> i64"), "{hasil}");
        assert!(hasil.contains("println(fib(10));"), "{hasil}");
    }

    #[test]
    fn js_subset() {
        let hasil =
            from_js("function tambah(a, b) {\n  return a + b;\n}\nconsole.log(tambah(1, 2));\n");
        assert!(
            hasil.contains("fn tambah(a: i64, b: i64) -> i64"),
            "{hasil}"
        );
        assert!(hasil.contains("println(tambah(1, 2));"), "{hasil}");
    }

    #[test]
    fn c_subset() {
        let hasil = from_c("#include <stdio.h>\nint tambah(int a, int b) {\n    return a + b;\n}\nint main() {\n    printf(\"%d\\n\", tambah(1, 2));\n    return 0;\n}\n");
        assert!(
            hasil.contains("fn tambah(a: i64, b: i64) -> i64"),
            "{hasil}"
        );
        assert!(hasil.contains("println(tambah(1, 2));"), "{hasil}");
    }
}
