//! Mesin diagnostik DZECK.
//!
//! Modul ini bertanggung jawab atas perekaman, penyimpanan, dan
//! penyajian pesan kesalahan maupun peringatan kompilator. Penyajian
//! meniru gaya rustc: kode diagnostik, posisi baris-kolom, potongan
//! kode sumber, dan penunjuk `^` — sehingga pengguna langsung melihat
//! letak masalahnya.
//!
//! Contoh tampilan:
//!
//! ```text
//! error[E0102]: diduga ';' setelah pernyataan, ditemukan '}'
//!   --> contoh.dzeck:3:14
//!    |
//!  3 |     let x = 5
//!    |              ^
//! ```

use std::fmt;

use crate::token::Span;

/// Tingkat keparahan diagnostik.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Severity {
    /// Kesalahan yang menggagalkan kompilasi.
    Error,
    /// Peringatan: kompilasi masih dapat dilanjutkan.
    Warning,
    /// Catatan tambahan.
    Note,
}

impl fmt::Display for Severity {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Severity::Error => write!(f, "error"),
            Severity::Warning => write!(f, "peringatan"),
            Severity::Note => write!(f, "catatan"),
        }
    }
}

/// Satu buah diagnostik.
#[derive(Debug, Clone)]
pub struct Diagnostic {
    pub severity: Severity,
    /// Kode diagnostik yang stabil, mis. `"E0001"`, `"E0102"`.
    pub code: &'static str,
    /// Pesan dalam bahasa Indonesia.
    pub message: String,
    /// Posisi awal token/simpul penyebab masalah.
    pub span: Span,
    /// Berkas asal (modul), bila bukan berkas utama.
    pub file: Option<String>,
    /// Sumber berkas asal untuk render potongan kode.
    pub source: Option<String>,
}

impl Diagnostic {
    pub fn error(code: &'static str, message: impl Into<String>, span: Span) -> Self {
        Diagnostic {
            severity: Severity::Error,
            code,
            message: message.into(),
            span,
            file: None,
            source: None,
        }
    }

    pub fn warning(code: &'static str, message: impl Into<String>, span: Span) -> Self {
        Diagnostic {
            severity: Severity::Warning,
            code,
            message: message.into(),
            span,
            file: None,
            source: None,
        }
    }
}

impl fmt::Display for Diagnostic {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "{}[{}]: {} ({})",
            self.severity, self.code, self.message, self.span
        )
    }
}

/// Kumpulan diagnostik hasil satu tahap kompilasi.
#[derive(Debug, Clone, Default)]
pub struct Diagnostics {
    items: Vec<Diagnostic>,
}

impl Diagnostics {
    pub fn new() -> Self {
        Diagnostics { items: Vec::new() }
    }

    /// Tambahkan satu diagnostik.
    pub fn push(&mut self, d: Diagnostic) {
        self.items.push(d);
    }

    /// Tambahkan satu kesalahan (antarmuka singkat).
    pub fn error(&mut self, code: &'static str, message: impl Into<String>, span: Span) {
        self.push(Diagnostic::error(code, message, span));
    }

    /// Tambahkan satu peringatan (antarmuka singkat).
    pub fn warning(&mut self, code: &'static str, message: impl Into<String>, span: Span) {
        self.push(Diagnostic::warning(code, message, span));
    }

    /// Tandai semua diagnostik berasal dari berkas modul ini.
    pub fn set_origin(&mut self, file: &str, source: &str) {
        for d in &mut self.items {
            if d.file.is_none() {
                d.file = Some(file.to_string());
                d.source = Some(source.to_string());
            }
        }
    }

    /// Gabungkan diagnostik dari tahap lain.
    pub fn extend(&mut self, lain: Diagnostics) {
        self.items.extend(lain.items);
    }

    pub fn has_errors(&self) -> bool {
        self.items.iter().any(|d| d.severity == Severity::Error)
    }

    pub fn error_count(&self) -> usize {
        self.items
            .iter()
            .filter(|d| d.severity == Severity::Error)
            .count()
    }

    pub fn warning_count(&self) -> usize {
        self.items
            .iter()
            .filter(|d| d.severity == Severity::Warning)
            .count()
    }

    pub fn is_empty(&self) -> bool {
        self.items.is_empty()
    }

    pub fn len(&self) -> usize {
        self.items.len()
    }

    pub fn items(&self) -> &[Diagnostic] {
        &self.items
    }

    /// Apakah terdapat diagnostik berkode tertentu? (untuk pengujian)
    pub fn has_code(&self, code: &str) -> bool {
        self.items.iter().any(|d| d.code == code)
    }

    /// Render seluruh diagnostik menjadi teks siap tampil.
    ///
    /// `nama_berkas` dan `sumber` diperlukan untuk menampilkan potongan
    /// baris kode beserta penunjuk `^`.
    pub fn render(&self, nama_berkas: &str, sumber: &str) -> String {
        // Kumpulkan baris sekali saja; mencari baris dari awal untuk
        // setiap diagnostik membuat render kuadratik pada berkas besar.
        let baris: Vec<&str> = sumber.lines().collect();
        // Cache hasil is_ascii per baris: memindai baris raksasa yang
        // sama untuk ribuan diagnostik bersifat kuadratik.
        let mut ascii_cache: std::collections::HashMap<usize, bool> =
            std::collections::HashMap::new();
        let mut out = String::new();
        for d in &self.items {
            let idx = d.span.line.saturating_sub(1);
            if let (Some(file), Some(source)) = (&d.file, &d.source) {
                let isi = source.lines().nth(idx).unwrap_or("");
                out.push_str(&render_satu(d, file, isi, isi.is_ascii()));
            } else {
                let isi = baris.get(idx).copied().unwrap_or("");
                let ascii = *ascii_cache.entry(idx).or_insert_with(|| isi.is_ascii());
                out.push_str(&render_satu(d, nama_berkas, isi, ascii));
            }
        }
        if !self.items.is_empty() {
            out.push_str(&format!(
                "kesalahan: {}, peringatan: {}\n",
                self.error_count(),
                self.warning_count()
            ));
        }
        out
    }
}

/// Render satu diagnostik dengan potongan kode dan penunjuk.
/// `isi_baris` adalah baris sumber pada posisi diagnostik.
fn render_satu(d: &Diagnostic, nama_berkas: &str, isi_baris: &str, ascii: bool) -> String {
    // Baris yang sangat panjang (mis. kode hasil generate satu baris)
    // dipotong menjadi jendela di sekitar penunjuk; mencetak seluruh
    // baris untuk setiap diagnostik dapat menghasilkan keluaran
    // ratusan MB dan membuat compiler tampak hang.
    const MAKS_TAMPIL: usize = 120;
    // Jalur cepat ASCII: kolom karakter = offset byte, jendela dapat
    // dipotong langsung tanpa memindai seluruh baris untuk setiap
    // diagnostik (penting bila ada ribuan diagnostik pada satu baris
    // raksasa). Jalur umum mengumpulkan karakter baris ini saja.
    let (isi_tampil, offset) = if ascii {
        let bytes = isi_baris.as_bytes();
        let kolom = d.span.col.saturating_sub(1).min(bytes.len());
        let (awal, akhir) = if bytes.len() > MAKS_TAMPIL {
            let awal = kolom.saturating_sub(40);
            (awal, (awal + MAKS_TAMPIL).min(bytes.len()))
        } else {
            (0, bytes.len())
        };
        let awalan = if awal > 0 { "..." } else { "" };
        let akhiran = if akhir < bytes.len() { "..." } else { "" };
        let potongan = &isi_baris[awal..akhir];
        let tampil = format!("{}{}{}", awalan, potongan.replace('\t', "    "), akhiran);
        let mut offset = awalan.len();
        for b in &bytes[awal..kolom] {
            offset += if *b == b'\t' { 4 } else { 1 };
        }
        (tampil, offset)
    } else {
        let chars: Vec<char> = isi_baris.chars().collect();
        let kolom = d.span.col.saturating_sub(1).min(chars.len());
        let (awal, akhir) = if chars.len() > MAKS_TAMPIL {
            let awal = kolom.saturating_sub(40);
            (awal, (awal + MAKS_TAMPIL).min(chars.len()))
        } else {
            (0, chars.len())
        };
        let awalan = if awal > 0 { "..." } else { "" };
        let akhiran = if akhir < chars.len() { "..." } else { "" };
        let potongan: String = chars[awal..akhir].iter().collect();
        let tampil = format!("{}{}{}", awalan, potongan.replace('\t', "    "), akhiran);
        let mut offset = awalan.len();
        for c in &chars[awal..kolom] {
            offset += if *c == '\t' { 4 } else { 1 };
        }
        (tampil, offset)
    };
    let nomor = d.span.line;
    let lebar = nomor.to_string().len().max(2);
    let spasi = " ".repeat(lebar);

    let mut out = String::new();
    out.push_str(&format!("{}[{}]: {}\n", d.severity, d.code, d.message));
    out.push_str(&format!(
        "{spasi}--> {nama}:{baris}:{kolom}\n",
        spasi = spasi,
        nama = nama_berkas,
        baris = d.span.line,
        kolom = d.span.col
    ));
    out.push_str(&format!("{spasi} |\n", spasi = spasi));
    out.push_str(&format!(
        "{nomor:>lebar$} | {isi}\n",
        nomor = nomor,
        lebar = lebar,
        isi = isi_tampil
    ));
    out.push_str(&format!(
        "{spasi} | {caret}^\n",
        spasi = spasi,
        caret = " ".repeat(offset)
    ));
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hitung_kesalahan_dan_peringatan() {
        let mut d = Diagnostics::new();
        assert!(d.is_empty());
        assert!(!d.has_errors());

        d.error("E0001", "kesalahan pertama", Span::new(1, 1));
        d.error("E0002", "kesalahan kedua", Span::new(2, 5));
        d.warning("W0001", "peringatan", Span::new(3, 1));

        assert!(d.has_errors());
        assert_eq!(d.error_count(), 2);
        assert_eq!(d.warning_count(), 1);
        assert_eq!(d.len(), 3);
        assert!(d.has_code("E0002"));
        assert!(!d.has_code("E9999"));
    }

    #[test]
    fn render_menampilkan_kode_posisi_dan_penunjuk() {
        let mut d = Diagnostics::new();
        d.error("E0102", "diduga ';'", Span::new(1, 10));
        let sumber = "fn main() { let x = 5 }";
        let teks = d.render("contoh.dzeck", sumber);

        assert!(teks.contains("error[E0102]: diduga ';'"));
        assert!(teks.contains("--> contoh.dzeck:1:10"));
        assert!(teks.contains('^'));
        assert!(teks.contains("fn main() { let x = 5 }"));
        assert!(teks.contains("kesalahan: 1, peringatan: 0"));
    }

    #[test]
    fn render_baris_kosong_tidak_panik() {
        let mut d = Diagnostics::new();
        d.error("E0001", "uji batas", Span::new(99, 1));
        let teks = d.render("kosong.dzeck", "");
        assert!(teks.contains("error[E0001]: uji batas"));
    }

    #[test]
    fn render_baris_sangat_panjang_dipotong() {
        // Regresi: satu baris 100 ribu karakter dulu dicetak utuh
        // untuk setiap diagnostik.
        let sumber = format!("fn main() {{ {} }}", "x".repeat(100_000));
        let mut d = Diagnostics::new();
        d.error("E0001", "uji baris panjang", Span::new(1, 50_000));
        let teks = d.render("panjang.dzeck", &sumber);
        assert!(
            teks.len() < 1_000,
            "render harus ringkas: {} byte",
            teks.len()
        );
        assert!(teks.contains("..."));
        assert!(teks.contains('^'));
    }

    #[test]
    fn tampilan_diagnostik() {
        let d = Diagnostic::error("E0003", "escape tidak valid", Span::new(7, 3));
        assert_eq!(
            d.to_string(),
            "error[E0003]: escape tidak valid (baris 7, kolom 3)"
        );
    }
}
