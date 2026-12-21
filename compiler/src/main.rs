//! dzeckc — antarmuka baris perintah compiler DZECK (Fase 3).
//!
//! Fase 3 membangkitkan kode native x86-64: program `.dzeck` dapat
//! dikompilasi menjadi executable asli dan memanggil fungsi C lewat
//! blok `extern "C"`. Assembler/linker sistem (`cc`) dipakai sebagai
//! alat bantu sementara untuk mengubah assembly hasil backend DZECK
//! menjadi executable.

#![forbid(unsafe_code)]

use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::{Command, ExitCode};

use dzeckc::ast;
use dzeckc::lexer;

const BANTUAN: &str = "\
dzeckc — compiler DZECK (rilis 1.0, codegen native)

PENGGUNAAN:
    dzeckc [OPSI] <BERKAS.dzeck>

OPSI:
    -o, --output <BERKAS>  kompilasi menjadi executable <BERKAS>
    --build                kompilasi menjadi executable (nama = nama berkas tanpa .dzeck)
    -c                     kompilasi menjadi berkas objek saja (tanpa kewajiban main)
    --link <ARG>           argumen tambahan untuk linker, mis. --link bantuan.o atau --link -lmylib
    --emit-asm             tampilkan assembly x86-64 hasil backend ke stdout
    --emit-ir              tampilkan DZECK IR ke stdout
    --check                hanya periksa (leksikal, sintaksis, semantik) — perilaku bawaan
    --lex-only             hanya jalankan lexer, tampilkan daftar token
    --ast                  tampilkan AST sebagai kode DZECK (pretty-printer)
    --bindgen              hasilkan binding DZECK dari header C (.h)
    --emit-header          hasilkan header C dari berkas DZECK
    --from-python          terjemahkan subset Python ke DZECK
    --from-js              terjemahkan subset JavaScript ke DZECK
    --from-c               terjemahkan subset C ke DZECK
    --target <wasm|arm64|windows|macos>\n                           hasilkan WebAssembly / assembly ARM64 / Windows / macOS
    --fmt                  format berkas DZECK (tulis kembali, atau -o)
    --lsp                  server LSP lewat stdio (diagnostik editor)

SUBPERINTAH:
    new <nama>             buat proyek DZECK baru
    pkg add <nama> <versi> tambah dependensi ke dzeck.toml\n    pkg publish            terbitkan ke registry lokal\n    pkg install <n> <v>    pasang dari registry lokal ke vendor/
    pkg list               daftar dependensi dzeck.toml
    debug <berkas.dzeck>   kompilasi + jalankan + laporan debugger
    --version              tampilkan versi
    --help                 tampilkan bantuan ini

CONTOH:
    dzeckc halo.dzeck -o halo && ./halo
    dzeckc program.dzeck --link bantuan.o -o program

KODE KELUAR:
    0  berhasil
    1  ada kesalahan kompilasi (lihat diagnostik)
    2  kesalahan penggunaan atau masalah berkas/alat

CATATAN:
    Target Fase 3 adalah Linux x86-64 (ABI System V, sama dengan C).
    Backend pembangkit kode adalah milik DZECK sendiri; assembler dan
    linker sistem (cc) masih dipakai sebagai alat bantu sementara.
    Mode --ast/--emit-asm/--emit-ir mencetak hanya hasil tahap itu ke
    stdout.
";

#[derive(PartialEq)]
enum Mode {
    Check,
    LexOnly,
    Ast,
    EmitAsm,
    EmitIr,
    Bindgen,
    EmitHeader,
    FromPython,
    FromJs,
    FromC,
    TargetWasm,
    TargetArm64,
    TargetWindows,
    TargetMacos,
    Fmt,
    Build,
}

fn main() -> ExitCode {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.first().map(|s| s.as_str()) == Some("--lsp") {
        dzeckc::tools::run_lsp();
        return ExitCode::SUCCESS;
    }
    match args.first().map(|s| s.as_str()) {
        Some("new") => {
            return match args.get(1) {
                Some(nama) => match dzeckc::tools::pkg_new(nama) {
                    Ok(pesan) => {
                        println!("{pesan}");
                        ExitCode::SUCCESS
                    }
                    Err(e) => {
                        eprintln!("dzeckc: {e}");
                        ExitCode::FAILURE
                    }
                },
                None => {
                    eprintln!("dzeckc: pakai 'dzeckc new <nama>'");
                    ExitCode::from(2)
                }
            };
        }
        Some("pkg") => {
            let hasil = match args.get(1).map(|s| s.as_str()) {
                Some("add") => match (args.get(2), args.get(3)) {
                    (Some(n), Some(v)) => dzeckc::tools::pkg_add(n, v),
                    _ => Err("pakai 'dzeckc pkg add <nama> <versi>'".to_string()),
                },
                Some("list") => dzeckc::tools::pkg_list(),
                Some("publish") => dzeckc::tools::pkg_publish(),
                Some("install") => match (args.get(2), args.get(3)) {
                    (Some(n), Some(v)) => dzeckc::tools::pkg_install(n, v),
                    _ => Err("pakai 'dzeckc pkg install <nama> <versi>'".to_string()),
                },
                _ => Err("pakai 'dzeckc pkg add|list'".to_string()),
            };
            return match hasil {
                Ok(pesan) => {
                    print!("{pesan}");
                    if !pesan.ends_with('\n') {
                        println!();
                    }
                    ExitCode::SUCCESS
                }
                Err(e) => {
                    eprintln!("dzeckc: {e}");
                    ExitCode::FAILURE
                }
            };
        }
        Some("debug") => {
            let Some(berkas) = args.get(1) else {
                eprintln!("dzeckc: pakai 'dzeckc debug <berkas.dzeck>'");
                return ExitCode::from(2);
            };
            let exe = env::current_exe().unwrap_or_else(|_| "dzeckc".into());
            let tmp = env::temp_dir().join("dzeck-debug-program");
            println!("[debug] memeriksa dan mengompilasi {berkas} ...");
            let status = std::process::Command::new(&exe)
                .arg(berkas)
                .arg("-o")
                .arg(&tmp)
                .status();
            match status {
                Ok(st) if st.success() => {
                    println!("[debug] menjalankan program:");
                    match std::process::Command::new(&tmp).status() {
                        Ok(st) => {
                            println!("[debug] program selesai, exit code {:?}", st.code());
                            return if st.success() {
                                ExitCode::SUCCESS
                            } else {
                                ExitCode::FAILURE
                            };
                        }
                        Err(e) => eprintln!("[debug] gagal menjalankan: {e}"),
                    }
                }
                _ => eprintln!("[debug] kompilasi gagal, perbaiki error di atas"),
            }
            return ExitCode::FAILURE;
        }
        _ => {}
    }

    let mut mode = Mode::Check;
    let mut mode_dipilih = false;
    let mut output: Option<String> = None;
    let mut compile_only = false;
    let mut link_args: Vec<String> = Vec::new();
    let mut berkas: Option<String> = None;

    let mut i = 0;
    while i < args.len() {
        let a = &args[i];
        match a.as_str() {
            "--help" | "-h" => {
                print!("{BANTUAN}");
                return ExitCode::SUCCESS;
            }
            "--version" | "-V" => {
                println!("dzeckc {} (DZECK — rilis 1.0)", env!("CARGO_PKG_VERSION"));
                return ExitCode::SUCCESS;
            }
            "--lex-only" | "--ast" | "--emit-asm" | "--emit-ir" | "--bindgen" | "--emit-header"
            | "--from-python" | "--from-js" | "--from-c" | "--fmt" | "--check" | "--build" => {
                let m = match a.as_str() {
                    "--lex-only" => Mode::LexOnly,
                    "--ast" => Mode::Ast,
                    "--emit-asm" => Mode::EmitAsm,
                    "--emit-ir" => Mode::EmitIr,
                    "--bindgen" => Mode::Bindgen,
                    "--emit-header" => Mode::EmitHeader,
                    "--from-python" => Mode::FromPython,
                    "--from-js" => Mode::FromJs,
                    "--from-c" => Mode::FromC,
                    "--fmt" => Mode::Fmt,
                    "--build" => Mode::Build,
                    _ => Mode::Check,
                };
                if mode_dipilih && mode != m {
                    eprintln!("dzeckc: mode {a} tidak dapat digabungkan dengan mode sebelumnya");
                    return ExitCode::from(2);
                }
                mode = m;
                mode_dipilih = true;
            }
            "-c" => compile_only = true,
            "--target" => {
                i += 1;
                let Some(v) = args.get(i) else {
                    eprintln!("dzeckc: opsi --target membutuhkan wasm atau arm64");
                    return ExitCode::from(2);
                };
                mode = match v.as_str() {
                    "wasm" => Mode::TargetWasm,
                    "arm64" => Mode::TargetArm64,
                    "windows" => Mode::TargetWindows,
                    "macos" => Mode::TargetMacos,
                    lain => {
                        eprintln!(
                            "dzeckc: target tidak dikenal: {lain} (wasm/arm64/windows/macos)"
                        );
                        return ExitCode::from(2);
                    }
                };
                mode_dipilih = true;
            }
            "-o" | "--output" => {
                i += 1;
                let Some(v) = args.get(i) else {
                    eprintln!("dzeckc: opsi {a} membutuhkan nama berkas keluaran");
                    return ExitCode::from(2);
                };
                output = Some(v.clone());
            }
            "--link" => {
                i += 1;
                let Some(v) = args.get(i) else {
                    eprintln!("dzeckc: opsi --link membutuhkan argumen linker");
                    return ExitCode::from(2);
                };
                link_args.push(v.clone());
            }
            s if s.starts_with("--link=") => {
                link_args.push(s["--link=".len()..].to_string());
            }
            s if s.starts_with("-o") && s.len() > 2 => {
                output = Some(s[2..].to_string());
            }
            s if s.starts_with('-') => {
                eprintln!("dzeckc: opsi tidak dikenal: {s}");
                eprintln!("Jalankan 'dzeckc --help' untuk bantuan.");
                return ExitCode::from(2);
            }
            s => {
                if berkas.is_some() {
                    eprintln!("dzeckc: hanya satu berkas masukan yang diizinkan");
                    return ExitCode::from(2);
                }
                berkas = Some(s.to_string());
            }
        }
        i += 1;
    }

    // -o menyiratkan mode build bila mode lain tidak dipilih.
    if output.is_some() && !mode_dipilih {
        mode = Mode::Build;
    }
    // Bindgen/emit-header dengan -o menulis ke berkas keluaran.
    if compile_only && mode != Mode::Build && mode != Mode::Check {
        eprintln!("dzeckc: -c hanya dapat digabungkan dengan kompilasi (-o/--build)");
        return ExitCode::from(2);
    }
    if compile_only {
        mode = Mode::Build;
    }

    let Some(berkas) = berkas else {
        eprintln!("dzeckc: berkas masukan tidak diberikan");
        eprintln!("Jalankan 'dzeckc --help' untuk bantuan.");
        return ExitCode::from(2);
    };

    if !matches!(
        mode,
        Mode::Bindgen | Mode::FromPython | Mode::FromJs | Mode::FromC
    ) && !berkas.ends_with(".dzeck")
    {
        eprintln!("dzeckc: berkas sumber harus berakhiran .dzeck: '{berkas}'");
        return ExitCode::from(2);
    }

    let sumber = match fs::read_to_string(&berkas) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("dzeckc: gagal membaca '{berkas}': {e}");
            return ExitCode::from(2);
        }
    };

    if mode == Mode::Bindgen {
        let hasil = dzeckc::bindgen::bindgen(&sumber);
        return tulis_keluaran(output, &hasil);
    }
    if matches!(mode, Mode::FromPython | Mode::FromJs | Mode::FromC) {
        let hasil = match mode {
            Mode::FromPython => dzeckc::frontend::from_python(&sumber),
            Mode::FromJs => dzeckc::frontend::from_js(&sumber),
            _ => dzeckc::frontend::from_c(&sumber),
        };
        return tulis_keluaran(output, &hasil);
    }
    if matches!(
        mode,
        Mode::TargetWasm | Mode::TargetArm64 | Mode::TargetWindows | Mode::TargetMacos
    ) {
        let (tokens, diags_lex) = lexer::tokenize(&sumber);
        if diags_lex.has_errors() {
            eprint!("{}", diags_lex.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        let (items, diags_parse) = dzeckc::parser::parse(tokens);
        if diags_parse.has_errors() {
            eprint!("{}", diags_parse.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        if matches!(mode, Mode::TargetWindows | Mode::TargetMacos) {
            let os = if mode == Mode::TargetWindows {
                "windows"
            } else {
                "macos"
            };
            return match dzeckc::target::emit_platform(&items, os) {
                Ok(asm) => tulis_keluaran(output, &asm),
                Err(e) => {
                    eprintln!("dzeckc: {e}");
                    ExitCode::FAILURE
                }
            };
        }
        if mode == Mode::TargetArm64 {
            return match dzeckc::target::emit_arm64(&items) {
                Ok(asm) => tulis_keluaran(output, &asm),
                Err(e) => {
                    eprintln!("dzeckc: {e}");
                    ExitCode::FAILURE
                }
            };
        }
        return match dzeckc::target::emit_wasm(&items) {
            Ok(wasm) => match output {
                Some(path) => match fs::write(&path, &wasm) {
                    Ok(()) => {
                        println!("OK: WebAssembly '{path}' dihasilkan");
                        ExitCode::SUCCESS
                    }
                    Err(e) => {
                        eprintln!("dzeckc: gagal menulis '{path}': {e}");
                        ExitCode::from(2)
                    }
                },
                None => {
                    eprintln!("dzeckc: --target wasm membutuhkan -o berkas.wasm");
                    ExitCode::from(2)
                }
            },
            Err(e) => {
                eprintln!("dzeckc: {e}");
                ExitCode::FAILURE
            }
        };
    }
    if mode == Mode::Fmt {
        let (tokens, diags_lex) = lexer::tokenize(&sumber);
        if diags_lex.has_errors() {
            eprint!("{}", diags_lex.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        let (items, diags_parse) = dzeckc::parser::parse(tokens);
        if diags_parse.has_errors() {
            eprint!("{}", diags_parse.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        let hasil = ast::to_dzeck(&items);
        return match output {
            Some(path) => tulis_keluaran(Some(path), &hasil),
            None => match fs::write(&berkas, &hasil) {
                Ok(()) => {
                    println!("OK: '{berkas}' diformat");
                    ExitCode::SUCCESS
                }
                Err(e) => {
                    eprintln!("dzeckc: gagal menulis '{berkas}': {e}");
                    ExitCode::from(2)
                }
            },
        };
    }
    if mode == Mode::EmitHeader {
        let (tokens, diags_lex) = lexer::tokenize(&sumber);
        if diags_lex.has_errors() {
            eprint!("{}", diags_lex.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        let (items, diags_parse) = dzeckc::parser::parse(tokens);
        if diags_parse.has_errors() {
            eprint!("{}", diags_parse.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        let hasil = dzeckc::bindgen::emit_header(&items);
        return tulis_keluaran(output, &hasil);
    }

    // ===== Tahap 1: lexing =====
    let (tokens, diags_lex) = lexer::tokenize(&sumber);
    if mode == Mode::LexOnly {
        tampilkan_token(&tokens);
        if diags_lex.has_errors() {
            eprint!("{}", diags_lex.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        return ExitCode::SUCCESS;
    }
    if diags_lex.has_errors() {
        eprint!("{}", diags_lex.render(&berkas, &sumber));
        return ExitCode::FAILURE;
    }

    // ===== Tahap 2: parsing (+ pemuatan modul Fase 4) =====
    if mode == Mode::Ast {
        let (items, diags_parse) = dzeckc::parser::parse(tokens);
        if diags_parse.has_errors() {
            eprint!("{}", diags_parse.render(&berkas, &sumber));
            return ExitCode::FAILURE;
        }
        print!("{}", ast::to_dzeck(&items));
        return ExitCode::SUCCESS;
    }
    let (items, diags_modul, _sumber_utama) =
        match dzeckc::modules::load_program(std::path::Path::new(&berkas)) {
            Ok(hasil) => hasil,
            Err(e) => {
                eprintln!("dzeckc: gagal membaca '{berkas}': {e}");
                return ExitCode::from(2);
            }
        };
    if diags_modul.has_errors() {
        eprint!("{}", diags_modul.render(&berkas, &sumber));
        return ExitCode::FAILURE;
    }
    if !diags_modul.is_empty() {
        eprint!("{}", diags_modul.render(&berkas, &sumber));
    }

    // ===== Tahap 3: semantic analysis + type checking =====
    let options = dzeckc::semantic::CheckOptions {
        require_main: !compile_only,
    };
    let diags_semantik = dzeckc::semantic::check_with_options(&items, options);
    if diags_semantik.has_errors() {
        eprint!("{}", diags_semantik.render(&berkas, &sumber));
        return ExitCode::FAILURE;
    }
    if !diags_semantik.is_empty() {
        eprint!("{}", diags_semantik.render(&berkas, &sumber));
    }

    if mode == Mode::Check {
        let jumlah_fungsi = items
            .iter()
            .filter(|it| matches!(it.kind, ast::ItemKind::Fn { .. }))
            .count();
        println!(
            "OK: '{berkas}' lolos pemeriksaan leksikal, sintaksis, dan semantik ({jumlah_fungsi} fungsi)"
        );
        return ExitCode::SUCCESS;
    }

    // ===== Tahap 4: lowering ke DZECK IR =====
    let ir = match dzeckc::ir::lower(&items) {
        Ok(ir) => ir,
        Err(e) => {
            eprintln!("{e}");
            return ExitCode::FAILURE;
        }
    };
    if mode == Mode::EmitIr {
        print!("{ir}");
        return ExitCode::SUCCESS;
    }

    // ===== Tahap 5: backend native x86-64 =====
    let asm = dzeckc::codegen::generate(&ir);
    if mode == Mode::EmitAsm {
        print!("{asm}");
        return ExitCode::SUCCESS;
    }

    // ===== Tahap 6: assembler + linker sistem (alat bantu sementara) =====
    let stem = berkas.trim_end_matches(".dzeck");
    let keluaran = output.unwrap_or_else(|| {
        if compile_only {
            format!("{stem}.o")
        } else {
            stem.rsplit('/').next().unwrap_or(stem).to_string()
        }
    });
    match rakit_dan_tautkan(&asm, &keluaran, compile_only, &link_args) {
        Ok(()) => {
            if compile_only {
                println!("OK: objek '{keluaran}' dihasilkan dari '{berkas}'");
            } else {
                println!("OK: executable '{keluaran}' dihasilkan dari '{berkas}'");
            }
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("dzeckc: {e}");
            ExitCode::from(2)
        }
    }
}

/// Tulis assembly ke berkas sementara lalu jalankan `cc` untuk
/// merakit (dan menautkan, kecuali mode `-c`).
fn rakit_dan_tautkan(
    asm: &str,
    keluaran: &str,
    compile_only: bool,
    link_args: &[String],
) -> Result<(), String> {
    // Rakit dengan assembler DZECK sendiri menjadi ELF object.
    let obj =
        dzeckc::assembler::assemble(asm).map_err(|e| format!("assembler DZECK gagal: {e}"))?;
    if compile_only {
        return fs::write(keluaran, &obj)
            .map_err(|e| format!("gagal menulis objek '{keluaran}': {e}"));
    }
    let mut obj_path: PathBuf = env::temp_dir();
    obj_path.push(format!("dzeckc-{}-{}.o", std::process::id(), {
        use std::sync::atomic::{AtomicUsize, Ordering};
        static HITUNG: AtomicUsize = AtomicUsize::new(0);
        HITUNG.fetch_add(1, Ordering::Relaxed)
    }));
    fs::write(&obj_path, &obj).map_err(|e| {
        format!(
            "gagal menulis objek sementara '{}': {e}",
            obj_path.display()
        )
    })?;
    // Linker sistem hanya untuk menautkan libc.
    let mut cmd = Command::new("cc");
    cmd.arg(&obj_path).arg("-o").arg(keluaran);
    cmd.args(link_args);
    cmd.arg("-lm");
    let hasil = cmd.output();
    let _ = fs::remove_file(&obj_path);
    match hasil {
        Ok(o) if o.status.success() => Ok(()),
        Ok(o) => Err(format!(
            "linker sistem (cc) gagal:\n{}",
            String::from_utf8_lossy(&o.stderr)
        )),
        Err(e) => Err(format!(
            "tidak dapat menjalankan linker sistem 'cc': {e}. \
             DZECK membutuhkan cc (gcc/clang) untuk menautkan libc"
        )),
    }
}

/// Tampilkan daftar token dalam bentuk tabel.
fn tampilkan_token(tokens: &[dzeckc::token::Token]) {
    println!("{:<4} {:<20} {:<24} posisi", "#", "jenis", "teks");
    for (i, t) in tokens.iter().enumerate() {
        let teks: String = t
            .lexeme
            .chars()
            .take(20)
            .map(|c| if c == '\n' { ' ' } else { c })
            .collect();
        println!(
            "{:<4} {:<20} {:<24} {}",
            i,
            t.kind.to_string(),
            teks,
            t.span
        );
    }
}

fn tulis_keluaran(output: Option<String>, isi: &str) -> ExitCode {
    match output {
        Some(path) => match fs::write(&path, isi) {
            Ok(()) => {
                println!("OK: '{path}' dihasilkan");
                ExitCode::SUCCESS
            }
            Err(e) => {
                eprintln!("dzeckc: gagal menulis '{path}': {e}");
                ExitCode::from(2)
            }
        },
        None => {
            print!("{isi}");
            ExitCode::SUCCESS
        }
    }
}
