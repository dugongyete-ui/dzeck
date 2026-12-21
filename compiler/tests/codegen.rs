//! Pengujian integrasi Fase 3: program DZECK dikompilasi menjadi
//! executable native lalu dijalankan, keluarannya diverifikasi.
//! Membutuhkan `cc` (assembler/linker sistem); bila tidak ada,
//! pengujian dilewati dengan catatan.

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

fn ada_cc() -> bool {
    Command::new("cc")
        .arg("--version")
        .output()
        .map(|o| o.status.success())
        .unwrap_or(false)
}

fn dir_uji(nama: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("dzeck-uji-{}-{}", nama, std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("buat direktori uji");
    dir
}

/// Kompilasi sumber DZECK dan jalankan; kembalikan output proses.
fn compile_run(nama: &str, sumber: &str, link_args: &[&Path]) -> Option<Output> {
    if !ada_cc() {
        eprintln!("cc tidak ditemukan, pengujian {nama} dilewati");
        return None;
    }
    let dir = dir_uji(nama);
    let src = dir.join("program.dzeck");
    fs::write(&src, sumber).expect("tulis sumber");
    let exe = dir.join("program");
    let mut cmd = Command::new(env!("CARGO_BIN_EXE_dzeckc"));
    cmd.arg(&src).arg("-o").arg(&exe);
    for a in link_args {
        cmd.arg("--link").arg(a);
    }
    let hasil = cmd.output().expect("jalankan dzeckc");
    assert!(
        hasil.status.success(),
        "kompilasi {nama} gagal:\n{}",
        String::from_utf8_lossy(&hasil.stderr)
    );
    let out = Command::new(&exe).output().expect("jalankan executable");
    let _ = fs::remove_dir_all(&dir);
    Some(out)
}

fn stdout(nama: &str, sumber: &str) -> Option<String> {
    compile_run(nama, sumber, &[]).map(|o| {
        assert!(o.status.success(), "program {nama} exit {:?}", o.status);
        String::from_utf8_lossy(&o.stdout).into_owned()
    })
}

#[test]
fn hello_dan_aritmetika_jalan() {
    let Some(out) = stdout(
        "hello",
        "fn main() { println(\"Halo \" + \"DZECK\"); println(6 * 7); println(10 / 3); println(10 % 3); }",
    ) else {
        return;
    };
    assert_eq!(out, "Halo DZECK\n42\n3\n1\n");
}

#[test]
fn alur_kendali_jalan() {
    let Some(out) = stdout(
        "alur",
        "fn main() {
            let mut total: i32 = 0;
            for i in 1..=10 {
                if i % 2 == 0 { continue; }
                total = total + i;
            }
            println(total);
            let mut i: i32 = 0;
            while true {
                i = i + 1;
                if i >= 3 { break; }
            }
            println(i);
            println(if total > 20 { \"besar\" } else { \"kecil\" });
        }",
    ) else {
        return;
    };
    assert_eq!(out, "25\n3\nbesar\n");
}

#[test]
fn rekursi_dan_banyak_argumen() {
    let Some(out) = stdout(
        "rekursi",
        "fn fib(n: i32) -> i32 { if n < 2 { return n; } return fib(n - 1) + fib(n - 2); }
         fn jumlah8(a: i32, b: i32, c: i32, d: i32, e: i32, f: i32, g: i32, h: i32) -> i32 {
             return a + b + c + d + e + f + g + h;
         }
         fn main() { println(fib(20)); println(jumlah8(1, 2, 3, 4, 5, 6, 7, 8)); }",
    ) else {
        return;
    };
    assert_eq!(out, "6765\n36\n");
}

#[test]
fn tipe_dan_luapan() {
    let Some(out) = stdout(
        "tipe",
        "fn main() {
            let mut a: u8 = 255;
            a = a + 1;
            println(a);
            let mut b: i8 = 127;
            b = b + 1;
            println(b);
            println(-7 / 2);
            println(-7 % 2);
            println(3.5 + 1.25);
            println(5.5 % 2.0);
            println(true && false || true);
            println('D');
            println(\"abc\" == \"abc\");
            println(\"abc\" < \"abd\");
        }",
    ) else {
        return;
    };
    assert_eq!(out, "0\n-128\n-3\n-1\n4.75\n1.5\ntrue\nD\ntrue\ntrue\n");
}

#[test]
fn ffi_libc() {
    let Some(out) = stdout(
        "ffi-libc",
        "extern \"C\" {
            fn puts(s: String) -> i32;
            fn abs(x: i32) -> i32;
            fn strlen(s: String) -> usize;
            fn sqrt(x: f64) -> f64;
        }
        fn main() {
            puts(\"dari C\");
            println(abs(-42));
            println(strlen(\"DZECK\"));
            println(sqrt(144.0));
        }",
    ) else {
        return;
    };
    assert_eq!(out, "dari C\n42\n5\n12\n");
}

#[test]
fn ffi_dua_arah_dengan_objek_c() {
    if !ada_cc() {
        eprintln!("cc tidak ditemukan, pengujian ffi dua arah dilewati");
        return;
    }
    let dir = dir_uji("ffi-dua-arah");
    let c_src = dir.join("bantuan.c");
    fs::write(
        &c_src,
        "#include <stdio.h>\n\
         int dzeck_tambah(int a, int b);\n\
         int panggil_dzeck(int x) {\n\
             int hasil = dzeck_tambah(x, 100);\n\
             printf(\"C memanggil DZECK: %d\\n\", hasil);\n\
             return hasil;\n\
         }\n",
    )
    .expect("tulis C");
    let obj = dir.join("bantuan.o");
    let hasil = Command::new("cc")
        .arg("-c")
        .arg(&c_src)
        .arg("-o")
        .arg(&obj)
        .output()
        .expect("kompilasi C");
    assert!(hasil.status.success());

    let Some(out) = compile_run(
        "ffi-dua-arah-prog",
        "extern \"C\" { fn panggil_dzeck(x: i32) -> i32; }
         fn tambah(a: i32, b: i32) -> i32 { return a + b; }
         fn main() { println(panggil_dzeck(23)); }",
        &[&obj],
    ) else {
        return;
    };
    assert!(out.status.success());
    assert_eq!(
        String::from_utf8_lossy(&out.stdout),
        "C memanggil DZECK: 123\n123\n"
    );
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn pembagian_nol_panik_rapi() {
    let Some(out) = compile_run(
        "div0",
        "fn main() { let x: i32 = 10; let y: i32 = 0; println(x / y); }",
        &[],
    ) else {
        return;
    };
    assert_eq!(out.status.code(), Some(101));
    assert!(String::from_utf8_lossy(&out.stderr).contains("pembagian dengan nol"));
}

#[test]
fn semua_contoh_kompilasi_dan_jalan() {
    if !ada_cc() {
        eprintln!("cc tidak ditemukan, pengujian contoh dilewati");
        return;
    }
    let dir_contoh = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../examples");
    let mut berkas: Vec<PathBuf> = fs::read_dir(&dir_contoh)
        .expect("direktori examples")
        .filter_map(|e| e.ok())
        .map(|e| e.path())
        .filter(|p| p.extension().is_some_and(|x| x == "dzeck"))
        .collect();
    berkas.sort();
    assert!(!berkas.is_empty());
    for src in berkas {
        let nama = src.file_stem().unwrap().to_string_lossy().into_owned();
        let dir = dir_uji(&format!("contoh-{nama}"));
        let exe = dir.join("program");
        let hasil = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
            .arg(&src)
            .arg("-o")
            .arg(&exe)
            .output()
            .expect("jalankan dzeckc");
        assert!(
            hasil.status.success(),
            "contoh {nama} gagal kompilasi:\n{}",
            String::from_utf8_lossy(&hasil.stderr)
        );
        if nama == "website" {
            // Server berjalan selamanya; kompilasi saja cukup di sini,
            // perilaku HTTP diuji manual dengan curl.
            let _ = fs::remove_dir_all(&dir);
            continue;
        }
        let out = Command::new(&exe).output().expect("jalankan contoh");
        assert!(out.status.success(), "contoh {nama} exit {:?}", out.status);
        assert!(!out.stdout.is_empty(), "contoh {nama} tanpa keluaran");
        let _ = fs::remove_dir_all(&dir);
    }
}

#[test]
fn struct_enum_match_jalan() {
    let Some(out) = stdout(
        "struct-enum",
        "struct Titik { x: i32, y: i32 }
         impl Titik {
             fn baru(x: i32, y: i32) -> Titik { return Titik { x: x, y: y }; }
             fn jarak2(self) -> i32 { return self.x * self.x + self.y * self.y; }
         }
         enum Bentuk { Lingkaran(f64), Kosong }
         fn main() {
             let mut t: Titik = Titik::baru(3, 4);
             println(t.jarak2());
             t.x = 6;
             println(t.jarak2());
             let b: Bentuk = Bentuk::Lingkaran(2.0);
             println(match b {
                 Bentuk::Lingkaran(r) => r * r * 3.0,
                 Bentuk::Kosong => 0.0,
             });
         }",
    ) else {
        return;
    };
    assert_eq!(out, "25\n52\n12\n");
}

#[test]
fn koleksi_vec_map_string_jalan() {
    let Some(out) = stdout(
        "koleksi",
        "fn main() {
             let mut v: Vec<i32> = [1, 2, 3];
             v.push(4);
             v[0] = 10;
             println(v.len());
             println(v[0] + v[3]);
             for x in v { print(x); }
             println(\"\");
             println(v.pop().unwrap_or(0));
             let mut m: Map<String, i32> = Map::new();
             m.insert(\"satu\", 1);
             m.insert(\"satu\", 11);
             println(m.get(\"satu\").unwrap_or(0));
             println(m.remove(\"satu\"));
             println(m.len());
             let mut s: String = \"Halo\";
             s.push_str(\" DZECK\");
             println(s);
             println(s.len());
         }",
    ) else {
        return;
    };
    assert_eq!(out, "4\n14\n10234\n4\n11\ntrue\n0\nHalo DZECK\n10\n");
}

#[test]
fn generik_jalan() {
    let Some(out) = stdout(
        "generik",
        "struct Kotak<T> { isi: T }
         impl<T> Kotak<T> { fn ambil(self) -> T { return self.isi; } }
         fn identitas<T>(x: T) -> T { return x; }
         fn main() {
             let k: Kotak<f64> = Kotak { isi: 2.5 };
             println(k.ambil());
             println(identitas(42));
             println(identitas(\"halo\"));
         }",
    ) else {
        return;
    };
    assert_eq!(out, "2.5\n42\nhalo\n");
}

#[test]
fn modul_multi_berkas_jalan() {
    if !ada_cc() {
        return;
    }
    let dir = dir_uji("modul");
    fs::write(
        dir.join("matematika.dzeck"),
        "pub fn tambah(a: i32, b: i32) -> i32 { return a + b; }\nfn rahasia() -> i32 { return 99; }\n",
    )
    .unwrap();
    fs::write(
        dir.join("utama.dzeck"),
        "mod matematika;\nuse matematika::tambah;\nfn main() { println(tambah(20, 22)); }\n",
    )
    .unwrap();
    let exe = dir.join("utama");
    let hasil = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
        .arg(dir.join("utama.dzeck"))
        .arg("-o")
        .arg(&exe)
        .output()
        .unwrap();
    assert!(
        hasil.status.success(),
        "{}",
        String::from_utf8_lossy(&hasil.stderr)
    );
    let out = Command::new(&exe).output().unwrap();
    assert_eq!(String::from_utf8_lossy(&out.stdout), "42\n");
    // Item non-pub tidak dapat diakses dari berkas lain.
    fs::write(
        dir.join("curang.dzeck"),
        "mod matematika;\nfn main() { println(matematika::rahasia()); }\n",
    )
    .unwrap();
    let hasil = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
        .arg(dir.join("curang.dzeck"))
        .output()
        .unwrap();
    assert!(!hasil.status.success());
    assert!(String::from_utf8_lossy(&hasil.stderr).contains("E0402"));
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn indeks_di_luar_batas_panik_rapi() {
    let Some(out) = compile_run(
        "indeks",
        "fn main() { let v: Vec<i32> = [1, 2]; println(v[5]); }",
        &[],
    ) else {
        return;
    };
    assert_eq!(out.status.code(), Some(101));
    assert!(String::from_utf8_lossy(&out.stderr).contains("indeks di luar batas"));
}

#[test]
fn pemanggilan_bersarang_di_argumen_tidak_menimpa_argumen_luar() {
    // Regresi: slot temporer argumen pemanggilan luar dulu dipakai
    // ulang oleh pemanggilan bersarang di argumen berikutnya,
    // sehingga `b.push_str(k.ambil())` mengacaukan string penerima
    // dan `gabung(1, tambah(2, 3), tambah(4, 5))` salah hitung.
    let Some(out) = stdout(
        "bersarang",
        "struct K { isi: String }
         impl K { fn ambil(self) -> String { return self.isi.clone(); } }
         fn tambah(a: i32, b: i32) -> i32 { return a + b; }
         fn gabung(a: i32, b: i32, c: i32) -> i32 { return a * 100 + b * 10 + c; }
         fn main() {
             let k: K = K { isi: \"Trofi\" };
             let mut b: String = \"B: \";
             b.push_str(k.ambil());
             println(b);
             println(gabung(1, tambah(2, 3), tambah(4, 5)));
             println(gabung(tambah(1, 1), tambah(2, 2), tambah(3, 3)));
         }",
    ) else {
        return;
    };
    assert_eq!(out, "B: Trofi\n159\n246\n");
}

#[test]
fn audit_fase4_regresi_jalan() {
    // Regresi audit Fase 4 (0.4.2): generik tanpa spasi `Vec<i32>=`,
    // pola match negatif dan bersarang, float di Vec/Map/Option,
    // iterasi String Unicode, generik Vec<T>, dan `for mut`.
    let Some(out) = stdout(
        "audit-fase4",
        "struct P { x: i32 }
         fn pertama<T>(v: Vec<T>) -> T { return v[0]; }
         fn main() {
             let mut v:Vec<f64>=[1.5,2.5];
             v.push(3.0);
             println(v[0] + v[2]);
             println(v.contains(2.5));
             let mut m:Map<String,f64>=Map::new();
             m.insert(\"pi\", 3.5);
             println(m.get(\"pi\").unwrap_or(0.0));
             let x:Option<Option<i32>>=Option::Some(Option::Some(5));
             println(match x {
                 Option::Some(Option::Some(n)) => n,
                 Option::Some(Option::None) => 1,
                 Option::None => 0,
             });
             let negatif: i32 = 0 - 3;
             println(match negatif { -3 => 30, _ => 0 });
             for c in \"a😀b\" { print(c); print(\"|\"); }
             println(\"\");
             println(pertama([9, 8]));
             let mut ps:Vec<P>=[P{x:1},P{x:2}];
             for mut p in ps { p.x = p.x + 10; }
             println(ps[0].x + ps[1].x);
         }",
    ) else {
        return;
    };
    assert_eq!(out, "4.5\ntrue\n3.5\n5\n30\na|😀|b|\n9\n23\n");
}

#[test]
fn modul_pub_field_dan_metode_ditegakkan() {
    if !ada_cc() {
        return;
    }
    let dir = dir_uji("modul-pub");
    fs::write(
        dir.join("mat.dzeck"),
        "pub struct P { x: i32 }\nimpl P {\n    pub fn baru(x: i32) -> P { return P { x: x }; }\n    fn rahasia(self) -> i32 { return self.x; }\n    pub fn publik(self) -> i32 { return self.rahasia(); }\n}\n",
    )
    .unwrap();
    for (nama, sumber) in [
        (
            "field",
            "mod mat;\nfn main() { let p: mat::P = mat::P::baru(7); println(p.x); }\n",
        ),
        (
            "metode",
            "mod mat;\nfn main() { let p: mat::P = mat::P::baru(7); println(p.rahasia()); }\n",
        ),
    ] {
        fs::write(dir.join("utama.dzeck"), sumber).unwrap();
        let hasil = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
            .arg(dir.join("utama.dzeck"))
            .output()
            .unwrap();
        assert!(!hasil.status.success(), "{nama} privat harus ditolak");
        assert!(
            String::from_utf8_lossy(&hasil.stderr).contains("E0402"),
            "{nama}: {}",
            String::from_utf8_lossy(&hasil.stderr)
        );
    }
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn ownership_borrow_move_clone_jalan() {
    let Some(out) = stdout(
        "ownership",
        "fn panjang(s: &String) -> usize { return s.len(); }
         fn tambah(v: &mut Vec<i32>, x: i32) { v.push(x); }
         struct P { nama: String, nilai: i32 }
         fn main() {
             let s: String = \"halo\";
             println(panjang(&s));
             println(s);
             let t: String = s.clone();
             println(t);
             let mut v: Vec<i32> = [1, 2];
             tambah(&mut v, 3);
             println(v[2]);
             let a: P = P { nama: \"Ani\", nilai: 90 };
             let b: P = a;
             println(b.nama);
             let mut x: i32 = 1;
             let r: &mut i32 = &mut x;
             *r = 42;
             println(x);
             for i in 0..100 {
                 let mut w: Vec<String> = Vec::new();
                 w.push(\"x\" + \"y\");
                 if w.len() != 1 { println(\"salah\"); }
             }
             println(\"ok\");
         }",
    ) else {
        return;
    };
    assert_eq!(out, "4\nhalo\nhalo\n3\nAni\n42\nok\n");
}

#[test]
fn use_after_move_dan_borrow_conflict_ditolak() {
    for (nama, sumber, kode) in [
        (
            "move",
            "fn main() { let s: String = \"halo\"; let t: String = s; println(s); }",
            "E0501",
        ),
        (
            "borrow",
            "fn main() { let mut s: String = \"halo\"; let r: &String = &s; let m: &mut String = &mut s; println(r); println(m); }",
            "E0502",
        ),
    ] {
        let dir = dir_uji(nama);
        fs::write(dir.join("program.dzeck"), sumber).unwrap();
        let hasil = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
            .arg(dir.join("program.dzeck"))
            .output()
            .unwrap();
        assert!(!hasil.status.success(), "{nama} harus ditolak");
        assert!(
            String::from_utf8_lossy(&hasil.stderr).contains(kode),
            "{nama}: {}",
            String::from_utf8_lossy(&hasil.stderr)
        );
        let _ = fs::remove_dir_all(&dir);
    }
}

#[test]
fn stdlib_berkas_dan_argumen_jalan() {
    if !ada_cc() {
        return;
    }
    let dir = dir_uji("stdlib");
    fs::write(
        dir.join("program.dzeck"),
        "fn main() {\n\
             let a: Vec<String> = args();\n\
             println(a.len());\n\
             println(a[1]);\n\
             println(write_file(\"uji.txt\", \"halo\"));\n\
             println(append_file(\"uji.txt\", \" berkas\"));\n\
             println(file_exists(\"uji.txt\"));\n\
             println(read_file(\"uji.txt\").unwrap_or(\"kosong\"));\n\
             println(read_file(\"tidak-ada.txt\").is_none());\n\
             println(parse_i64(\"42\").unwrap_or(0) + 1);\n\
             println(to_string(123) + \"!\");\n\
             println(sqrt_f64(144.0));\n\
         }\n",
    )
    .unwrap();
    let exe = dir.join("program");
    let kompilasi = Command::new(env!("CARGO_BIN_EXE_dzeckc"))
        .arg(dir.join("program.dzeck"))
        .arg("-o")
        .arg(&exe)
        .output()
        .unwrap();
    assert!(
        kompilasi.status.success(),
        "{}",
        String::from_utf8_lossy(&kompilasi.stderr)
    );
    let jalan = Command::new(&exe)
        .arg("satu")
        .current_dir(&dir)
        .output()
        .unwrap();
    assert!(jalan.status.success());
    assert_eq!(
        String::from_utf8_lossy(&jalan.stdout),
        "2\nsatu\ntrue\ntrue\ntrue\nhalo berkas\ntrue\n43\n123!\n12\n"
    );
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn ffi_lengkap_variadic_callback_pointer_jalan() {
    let Some(out) = stdout(
        "ffi-lengkap",
        "extern \"C\" {\n\
             fn printf(fmt: String, ...) -> i32;\n\
             fn qsort(base: *mut i32, n: usize, size: usize, cmp: fn(*const i32, *const i32) -> i32);\n\
             fn malloc(size: usize) -> *mut i32;\n\
             fn free(p: *mut i32);\n\
         }\n\
         fn banding(a: *const i32, b: *const i32) -> i32 { return *a - *b; }\n\
         fn tambah(a: i32, b: i32) -> i32 { return a + b; }\n\
         fn main() {\n\
             printf(\"variadic %d %s\\n\", 42, \"DZECK\");\n\
             let f: fn(i32, i32) -> i32 = tambah;\n\
             println(f(20, 22));\n\
             let p: *mut i32 = malloc(40);\n\
             *p = 7;\n\
             println(*p);\n\
             free(p);\n\
             let mut v: Vec<i32> = [50, 10, 40, 20, 30];\n\
             qsort(&mut v[0], 5, 8, banding);\n\
             for x in v { print(x); print(\" \"); }\n\
             println(\"\");\n\
             let kosong: *mut i32 = null;\n\
             println(kosong == null);\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "variadic 42 DZECK\n42\n7\n10 20 30 40 50 \ntrue\n");
}

#[test]
fn jembatan_runtime_dan_format_data_jalan() {
    let Some(out) = stdout(
        "jembatan",
        "fn main() {\n\
             println(trim(run_command(\"echo halo-shell\")));\n\
             println(json_get(\"{\\\"nama\\\": \\\"Ani\\\", \\\"umur\\\": 17}\", \"nama\"));\n\
             println(json_get(\"{\\\"nama\\\": \\\"Ani\\\", \\\"umur\\\": 17}\", \"umur\"));\n\
             println(csv_field(\"Ani,90,lulus\", 1));\n\
             println(csv_count(\"Ani,90,lulus\"));\n\
             let b: Vec<String> = split(\"a-b-c\", \"-\");\n\
             println(b.len());\n\
             println(b[2]);\n\
             println(upper(\"dzeck\") + \" \" + lower(\"DZECK\"));\n\
             println(runtime_available(\"echo\"));\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "halo-shell\nAni\n17\n90\n3\n3\nc\nDZECK dzeck\ntrue\n");
}

#[test]
fn concurrency_thread_jalan() {
    let Some(out) = stdout(
        "thread",
        "fn kerja(n: i64) -> i64 { let mut t: i64 = 0; for i in 0..n { t = t + i; } return t; }\n\
         fn main() {\n\
             let t1: i64 = thread_spawn(kerja, 100);\n\
             let t2: i64 = thread_spawn(kerja, 200);\n\
             println(thread_join(t1));\n\
             println(thread_join(t2));\n\
             assert(1 + 1 == 2, \"rusak\");\n\
             println(\"ok\");\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "4950\n19900\nok\n");
}

#[test]
fn operator_majemuk_dan_optimasi_jalan() {
    let Some(out) = stdout(
        "majemuk",
        "fn main() {\n\
             let mut x: i64 = 10;\n\
             x += 5;\n\
             x *= 2;\n\
             x -= 3;\n\
             x /= 3;\n\
             x %= 4;\n\
             println(x);\n\
             println(2 + 3 * 4);\n\
             println(if 1 < 2 { 42 } else { 0 });\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "1\n14\n42\n");
}

#[test]
fn closure_capture_dan_async_jalan() {
    let Some(out) = stdout(
        "closure",
        "async fn hitung(n: i64) -> i64 { let mut t: i64 = 0; for i in 0..n { t += i; } return t; }\n\
         fn main() {\n\
             let tambah: fn(i64) -> i64 = |x| x + 1;\n\
             println(tambah(41));\n\
             let basis: i64 = 100;\n\
             let geser: fn(i64) -> i64 = |x: i64| -> i64 { return x + basis; };\n\
             println(geser(23));\n\
             println(await hitung(100));\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "42\n123\n4950\n");
}

#[test]
fn sqlite_dan_http_response_jalan() {
    let Some(out) = stdout(
        "sqlite",
        "fn main() {\n\
             sqlite_exec(\"/tmp/dzeck-test-integrasi.db\", \"CREATE TABLE IF NOT EXISTS t(n TEXT); DELETE FROM t; INSERT INTO t VALUES('Ani');\");\n\
             print(sqlite_exec(\"/tmp/dzeck-test-integrasi.db\", \"SELECT n FROM t;\"));\n\
             println(http_response(200, \"text/plain\", \"halo\").contains(\"halo\"));\n\
         }\n",
    ) else {
        return;
    };
    assert_eq!(out, "Ani\ntrue\n");
}
