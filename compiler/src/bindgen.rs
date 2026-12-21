//! Generator binding FFI (Fase 7).
//!
//! `bindgen` membaca header C sederhana dan menghasilkan deklarasi
//! `extern "C"` DZECK. `emit_header` kebalikannya: menghasilkan
//! header C dari fungsi DZECK agar dapat dipanggil dari C.

use crate::ast::{Item, ItemKind, Type, TypeKind};

fn c_ke_dzeck(ty: &str) -> String {
    let t = ty.trim().replace("  ", " ");
    if let Some(inner) = t.strip_suffix('*') {
        let inner = inner.trim().trim_start_matches("const ").trim();
        if inner == "char" {
            return "String".to_string();
        }
        if inner == "void" {
            return "*mut unit".to_string();
        }
        return format!("*mut {}", c_ke_dzeck(inner));
    }
    let dasar = t
        .trim_start_matches("const ")
        .trim_start_matches("unsigned ")
        .trim();
    let unsigned = t.contains("unsigned");
    match dasar {
        "void" => "unit".to_string(),
        "char" | "signed char" => "i8".to_string(),
        "short" | "short int" => "i16".to_string(),
        "int" => {
            if unsigned {
                "u32".into()
            } else {
                "i32".into()
            }
        }
        "long" | "long int" | "long long" | "long long int" => {
            if unsigned {
                "u64".into()
            } else {
                "i64".into()
            }
        }
        "float" => "f32".to_string(),
        "double" => "f64".to_string(),
        "bool" | "_Bool" => "bool".to_string(),
        "size_t" => "usize".to_string(),
        "ssize_t" | "ptrdiff_t" => "isize".to_string(),
        "int8_t" => "i8".to_string(),
        "int16_t" => "i16".to_string(),
        "int32_t" => "i32".to_string(),
        "int64_t" => "i64".to_string(),
        "uint8_t" => "u8".to_string(),
        "uint16_t" => "u16".to_string(),
        "uint32_t" => "u32".to_string(),
        "uint64_t" => "u64".to_string(),
        lain => lain
            .trim_start_matches("struct ")
            .trim_start_matches("enum ")
            .to_string(),
    }
}

fn pisah_koma(s: &str) -> Vec<String> {
    let mut hasil = Vec::new();
    let mut dalam = 0i32;
    let mut kini = String::new();
    for c in s.chars() {
        match c {
            '(' => dalam += 1,
            ')' => dalam -= 1,
            ',' if dalam == 0 => {
                hasil.push(kini.trim().to_string());
                kini = String::new();
                continue;
            }
            _ => {}
        }
        kini.push(c);
    }
    if !kini.trim().is_empty() {
        hasil.push(kini.trim().to_string());
    }
    hasil
}

/// Pisahkan deklarasi C `tipe nama` / `tipe *nama` menjadi (tipe, nama).
fn pisah_tipe_nama(decl: &str) -> (String, String) {
    let d = decl.trim().trim_end_matches(';').trim();
    if let Some(pos) = d.rfind('*') {
        let (tipe, nama) = d.split_at(pos + 1);
        let nama = nama.trim();
        if nama.is_empty() {
            return (d.to_string(), String::new());
        }
        if !nama.is_empty() && nama.chars().all(|c| c.is_alphanumeric() || c == '_') {
            return (tipe.trim().to_string(), nama.to_string());
        }
    }
    let mut bagian: Vec<&str> = d.split_whitespace().collect();
    if bagian.len() >= 2 {
        let nama = bagian.pop().unwrap().trim_start_matches('*');
        let tipe = bagian.join(" ");
        if nama.chars().all(|c| c.is_alphanumeric() || c == '_')
            && !matches!(
                nama,
                "int" | "char" | "long" | "short" | "float" | "double" | "void" | "unsigned"
            )
        {
            return (tipe, nama.to_string());
        }
    }
    (d.to_string(), String::new())
}

fn param_dzeck(param: &str, idx: usize) -> Option<String> {
    let p = param.trim();
    if p == "..." {
        return Some("...".to_string());
    }
    if p == "void" || p.is_empty() {
        return None;
    }
    // Pointer fungsi: `int (*cmp)(const void *, const void *)`
    if let Some(pos) = p.find("(*") {
        if let Some(tutup) = p[pos..].find(')') {
            let nama = p[pos + 2..pos + tutup].trim();
            let ret = c_ke_dzeck(p[..pos].trim());
            let sisa = &p[pos + tutup + 1..];
            let dalam = sisa.trim().trim_start_matches('(').trim_end_matches(')');
            let params: Vec<String> = pisah_koma(dalam)
                .iter()
                .map(|a| {
                    let (tipe, _) = pisah_tipe_nama(a);
                    c_ke_dzeck(&tipe)
                })
                .collect();
            let nama = if nama.is_empty() {
                format!("arg{}", idx)
            } else {
                nama.to_string()
            };
            return Some(format!("{}: fn({}) -> {}", nama, params.join(", "), ret));
        }
    }
    let (tipe, nama) = pisah_tipe_nama(p);
    let nama = if nama.is_empty() {
        format!("arg{}", idx)
    } else {
        nama
    };
    Some(format!("{}: {}", nama, c_ke_dzeck(&tipe)))
}

/// Hasilkan binding DZECK dari teks header C.
pub fn bindgen(header: &str) -> String {
    // Buang komentar blok dan baris.
    let mut bersih = String::new();
    let mut chars = header.chars().peekable();
    while let Some(c) = chars.next() {
        if c == '/' && chars.peek() == Some(&'*') {
            chars.next();
            let mut prev = ' ';
            for c2 in chars.by_ref() {
                if prev == '*' && c2 == '/' {
                    break;
                }
                prev = c2;
            }
            bersih.push(' ');
        } else if c == '/' && chars.peek() == Some(&'/') {
            for c2 in chars.by_ref() {
                if c2 == '\n' {
                    bersih.push('\n');
                    break;
                }
            }
        } else {
            bersih.push(c);
        }
    }

    // Buang baris preprocessor.
    let bersih: String = bersih
        .lines()
        .filter(|l| !l.trim_start().starts_with('#'))
        .collect::<Vec<_>>()
        .join("\n");
    let mut out = String::from(
        "// Binding DZECK dihasilkan dzeckc --bindgen dari header C.\n// Periksa tipe pointer/struct sebelum dipakai.\n\nextern \"C\" {\n",
    );
    for decl in bersih.split(';') {
        let d = decl.trim();
        if d.is_empty()
            || d.starts_with('#')
            || d.starts_with("typedef")
            || d.starts_with("struct")
            || d.starts_with("enum")
            || d.starts_with("union")
            || d.contains('{')
            || d.contains('}')
            || !d.contains('(')
        {
            continue;
        }
        let Some(buka) = d.find('(') else { continue };
        let Some(tutup) = d.rfind(')') else { continue };
        let kepala = d[..buka].trim();
        let (ret_tipe, nama) = pisah_tipe_nama(kepala);
        if nama.is_empty() || nama == "if" || nama == "while" {
            continue;
        }
        let params: Vec<String> = pisah_koma(&d[buka + 1..tutup])
            .iter()
            .enumerate()
            .filter_map(|(i, p)| param_dzeck(p, i))
            .collect();
        let ret = c_ke_dzeck(&ret_tipe);
        if ret == "unit" {
            out.push_str(&format!("    fn {}({});\n", nama, params.join(", ")));
        } else {
            out.push_str(&format!(
                "    fn {}({}) -> {};\n",
                nama,
                params.join(", "),
                ret
            ));
        }
    }
    out.push_str("}\n");
    out
}

fn dzeck_ke_c(ty: &Type) -> String {
    match &ty.kind {
        TypeKind::Ref { inner, .. } | TypeKind::Ptr { inner, .. } => {
            format!("{} *", dzeck_ke_c(inner))
        }
        TypeKind::FnPtr { params, ret } => {
            let ps = params.iter().map(dzeck_ke_c).collect::<Vec<_>>().join(", ");
            let r = ret
                .as_ref()
                .map(|r| dzeck_ke_c(r))
                .unwrap_or_else(|| "void".to_string());
            format!("{} (*)({})", r, ps)
        }
        TypeKind::Named { .. } => match ty.name() {
            "i8" => "signed char".into(),
            "i16" => "short".into(),
            "i32" => "int".into(),
            "i64" | "isize" => "long long".into(),
            "u8" => "unsigned char".into(),
            "u16" => "unsigned short".into(),
            "u32" => "unsigned int".into(),
            "u64" | "usize" => "unsigned long long".into(),
            "f32" => "float".into(),
            "f64" => "double".into(),
            "bool" => "int".into(),
            "char" => "int".into(),
            "String" => "const char *".into(),
            "unit" => "void".into(),
            "Vec" | "Map" | "Option" => "void *".into(),
            lain => format!("{} *", lain),
        },
    }
}

/// Hasilkan header C dari item DZECK (fungsi menjadi `dzeck_<nama>`).
pub fn emit_header(items: &[Item]) -> String {
    let mut out = String::from(
        "/* Header C dihasilkan dzeckc --emit-header dari kode DZECK. */\n#pragma once\n\n",
    );
    for item in items {
        match &item.kind {
            ItemKind::Struct { name, fields, .. } => {
                out.push_str(&format!("typedef struct {} {{\n", name.name));
                for f in fields {
                    out.push_str(&format!("    long long {}; /* {} */\n", f.name.name, f.ty));
                }
                out.push_str(&format!("}} {};\n\n", name.name));
            }
            ItemKind::Fn {
                name,
                params,
                ret,
                type_params,
                ..
            } if name.name != "main" && type_params.is_empty() => {
                let ps = params
                    .iter()
                    .filter(|p| !p.is_self)
                    .map(|p| format!("{} {}", dzeck_ke_c(&p.ty), p.name.name))
                    .collect::<Vec<_>>()
                    .join(", ");
                let r = ret
                    .as_ref()
                    .map(dzeck_ke_c)
                    .unwrap_or_else(|| "void".to_string());
                out.push_str(&format!(
                    "{} dzeck_{}({});\n",
                    r,
                    name.name,
                    if ps.is_empty() {
                        "void".to_string()
                    } else {
                        ps
                    }
                ));
            }
            _ => {}
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bindgen_prototipe_dasar() {
        let hasil = bindgen(
            "int printf(const char *fmt, ...);\n\
             void *malloc(size_t size);\n\
             double sqrt(double x);\n\
             void qsort(void *base, size_t n, size_t size, int (*cmp)(const void *, const void *));\n",
        );
        assert!(
            hasil.contains("fn printf(fmt: String, ...) -> i32;"),
            "{hasil}"
        );
        assert!(
            hasil.contains("fn malloc(size: usize) -> *mut unit;"),
            "{hasil}"
        );
        assert!(hasil.contains("fn sqrt(x: f64) -> f64;"), "{hasil}");
        assert!(
            hasil.contains("cmp: fn(*mut unit, *mut unit) -> i32"),
            "{hasil}"
        );
    }
}
