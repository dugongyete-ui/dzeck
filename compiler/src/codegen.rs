//! Backend native x86-64 DZECK (Fase 3).
//!
//! Mengubah DZECK IR menjadi assembly x86-64 (sintaks Intel) yang
//! mengikuti ABI System V AMD64 — ABI yang sama dengan C di Linux —
//! sehingga fungsi DZECK dan fungsi C dapat saling memanggil:
//!
//! - argumen integer/pointer: `rdi rsi rdx rcx r8 r9`, sisanya stack
//! - argumen float: `xmm0`..`xmm7`, sisanya stack
//! - nilai kembalian integer/pointer di `rax`, float di `xmm0`
//! - `String` adalah pointer ke byte UTF-8 berakhiran NUL (seperti
//!   `const char*` C); penggabungan string mengalokasikan memori
//!   lewat `malloc` (belum dibebaskan — manajemen memori Fase 5)
//!
//! Backend ini ditulis sendiri (bukan LLVM). Assembler dan linker
//! sistem (`cc`) masih dipakai sebagai alat bantu sementara untuk
//! mengubah assembly menjadi executable; itu dicatat jujur di
//! roadmap dan bukan bagian inti bahasa.

use std::collections::HashMap;

use crate::ast::BinOp;
use crate::ir::{DropInfo, IrBlock, IrExpr, IrFunction, IrProgram, IrStmt, MatchTest};
use crate::semantic::{int_info, Ty};
use crate::semantic::{EnumDef, StructDef};
use crate::token::FloatSuffix;

const INT_REGS: [&str; 6] = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"];

/// Bangkitkan assembly x86-64 untuk seluruh program IR.
pub fn generate(program: &IrProgram) -> String {
    let mut g = Gen {
        out: String::new(),
        label: 0,
        push_depth: 0,
        floats: Vec::new(),
        float_ids: HashMap::new(),
        locals_ty: Vec::new(),
        temp_base: 0,
        temp_cursor: 0,
        epilogue: String::new(),
        loops: Vec::new(),
        ret_ty: Ty::Unit,
        structs: program.structs.clone(),
        enums: program.enums.clone(),
    };
    for f in &program.functions {
        g.collect_floats_block(&f.body);
    }

    g.line(".intel_syntax noprefix");
    g.line(".text");
    for f in &program.functions {
        g.function(f);
    }
    g.drop_clone_helpers(program);
    g.runtime();

    g.line(".section .bss");
    g.line("dzeck_argc: .quad 0");
    g.line("dzeck_argv: .quad 0");
    g.line("dzeck_rt_mutex: .zero 40");
    g.line("dzeck_sqlite_buf: .quad 0");
    g.line(".section .rodata");
    for (i, s) in program.strings.iter().enumerate() {
        g.line(&format!(".Lstr{}:", i));
        if s.is_empty() {
            g.line("    .byte 0");
        } else {
            let bytes: Vec<String> = s.bytes().map(|b| b.to_string()).collect();
            g.line(&format!("    .byte {}", bytes.join(", ")));
            g.line("    .byte 0");
        }
    }
    for (i, bits) in g.floats.clone().iter().enumerate() {
        g.line(&format!(".Lfloat{}:", i));
        g.line(&format!("    .quad {}", bits));
    }
    g.line(".Lfloat_sign:");
    g.line("    .quad 0x8000000000000000");
    g.line(".Lfmt_i64:");
    g.line("    .asciz \"%lld\"");
    g.line(".Lfmt_u64:");
    g.line("    .asciz \"%llu\"");
    g.line(".Lfmt_f64:");
    g.line("    .asciz \"%g\"");
    g.line(".Lstr_true:");
    g.line("    .asciz \"true\"");
    g.line(".Lstr_false:");
    g.line("    .asciz \"false\"");
    g.line(".Lmsg_div0:");
    g.line("    .asciz \"dzeck: pembagian dengan nol\\n\"");
    g.line(".Lmsg_oom:");
    g.line("    .asciz \"dzeck: kehabisan memori\\n\"");
    g.line(".Lmsg_index:");
    g.line("    .asciz \"dzeck: indeks di luar batas\\n\"");
    g.line(".Lmsg_match:");
    g.line("    .asciz \"dzeck: tidak ada lengan match yang cocok\\n\"");
    g.line(".Lmode_rb:");
    g.line("    .asciz \"rb\"");
    g.line(".Lmode_wb:");
    g.line("    .asciz \"wb\"");
    g.line(".Lmode_ab:");
    g.line("    .asciz \"ab\"");
    g.line(".Lmode_r:");
    g.line("    .asciz \"r\"");
    g.line(".Lcmd_v:");
    g.line("    .asciz \"command -v \"");
    g.line(".Llibpython1:");
    g.line("    .asciz \"libpython3.12.so.1.0\"");
    g.line(".Llibpython2:");
    g.line("    .asciz \"libpython3.11.so.1.0\"");
    g.line(".Llibpython3:");
    g.line("    .asciz \"libpython3.so\"");
    g.line(".Lpy_init:");
    g.line("    .asciz \"Py_Initialize\"");
    g.line(".Lpy_run_string:");
    g.line("    .asciz \"PyRun_String\"");
    g.line(".Lpy_add_module:");
    g.line("    .asciz \"PyImport_AddModule\"");
    g.line(".Lpy_module_dict:");
    g.line("    .asciz \"PyModule_GetDict\"");
    g.line(".Lpy_obj_str:");
    g.line("    .asciz \"PyObject_Str\"");
    g.line(".Lpy_unicode_utf8:");
    g.line("    .asciz \"PyUnicode_AsUTF8\"");
    g.line(".Lpy_main:");
    g.line("    .asciz \"__main__\"");
    g.line(".Lnode_cmd:");
    g.line("    .asciz \"node -e 'console.log(eval(process.argv[1]))' '\"");
    g.line(".Ljava_cmd:");
    g.line("    .asciz \"printf '%s' '\"");
    g.line(".Ljava_end:");
    g.line("    .asciz \"' | jshell -q 2>/dev/null\"");
    g.line(".Ldotnet_cmd:");
    g.line("    .asciz \"printf '%s' '\"");
    g.line(".Ldotnet_end:");
    g.line("    .asciz \"' | dotnet fsi --exec 2>/dev/null\"");
    g.line(".Lnode_end:");
    g.line("    .asciz \"' 2>/dev/null\"");
    g.line(".Lmsg_panic:");
    g.line("    .asciz \"dzeck panic: \"");
    g.line(".Lnewline_str:");
    g.line("    .asciz \"\\n\"");
    g.line(".Lstr_empty:");
    g.line("    .asciz \"\"");
    g.line(".Lhttp_fmt:");
    g.line("    .asciz \"HTTP/1.1 %lld OK\\r\\nContent-Type: %s\\r\\nContent-Length: %lld\\r\\nConnection: close\\r\\n\\r\\n%s\"");
    g.line(".Llibsqlite:");
    g.line("    .asciz \"libsqlite3.so.0\"");
    g.line(".Lsqlite_open:");
    g.line("    .asciz \"sqlite3_open\"");
    g.line(".Lsqlite_exec:");
    g.line("    .asciz \"sqlite3_exec\"");
    g.line(".Lsqlite_close:");
    g.line("    .asciz \"sqlite3_close\"");
    g.line(".Lsqlite_pipe:");
    g.line("    .asciz \"|\"");
    g.line(".Lsqlite_nl:");
    g.line("    .asciz \"\\n\"");
    g.line(".section .note.GNU-stack,\"\",@progbits");
    g.out
}

struct Gen {
    out: String,
    label: usize,
    /// Jumlah push ekspresi yang sedang aktif (untuk penyelarasan stack).
    push_depth: usize,
    floats: Vec<u64>,
    float_ids: HashMap<u64, usize>,
    locals_ty: Vec<Ty>,
    temp_base: usize,
    /// Offset slot temporer yang sedang bebas. Pemanggilan bersarang
    /// memakai slot sesudah slot argumen pemanggilan luarnya, agar
    /// argumen luar yang sudah dievaluasi tidak tertimpa.
    temp_cursor: usize,
    epilogue: String,
    loops: Vec<(String, String)>, // (break, continue)
    ret_ty: Ty,
    structs: HashMap<String, StructDef>,
    enums: HashMap<String, EnumDef>,
}

fn mangle_ty(ty: &Ty) -> String {
    match ty {
        Ty::Str => "String".to_string(),
        Ty::Vec(e) => format!("Vec_{}", mangle_ty(e)),
        Ty::Map(k, v) => format!("Map_{}_{}", mangle_ty(k), mangle_ty(v)),
        Ty::Option(e) => format!("Option_{}", mangle_ty(e)),
        Ty::Named(nama, args) => {
            let mut out = nama.replace("::", "__");
            for a in args {
                out.push('_');
                out.push_str(&mangle_ty(a));
            }
            out
        }
        Ty::Ref(e, _) => format!("Ref_{}", mangle_ty(e)),
        lain => lain
            .to_string()
            .chars()
            .map(|c| if c.is_alphanumeric() { c } else { '_' })
            .collect(),
    }
}

impl Gen {
    fn line(&mut self, s: &str) {
        self.out.push_str(s);
        self.out.push('\n');
    }

    fn ins(&mut self, s: &str) {
        self.out.push_str("    ");
        self.out.push_str(s);
        self.out.push('\n');
    }

    fn new_label(&mut self, nama: &str) -> String {
        self.label += 1;
        format!(".L{}_{}", nama, self.label)
    }

    /// Bebaskan nilai heap di rax bertipe `ty`.
    fn emit_drop_value(&mut self, ty: &Ty) {
        if ty.is_heap() {
            self.ins("mov rdi, rax");
            let sym = format!("dzeck_drop_{}", mangle_ty(ty));
            self.emit_call(&sym);
        }
    }

    fn emit_drops(&mut self, drops: &[DropInfo]) {
        for d in drops {
            let skip = self.new_label("drop_skip");
            self.ins(&format!(
                "cmp QWORD PTR [rbp-{}], 0",
                self.slot_offset(d.flag)
            ));
            self.ins(&format!("je {}", skip));
            self.ins(&format!(
                "mov rdi, QWORD PTR [rbp-{}]",
                self.slot_offset(d.slot)
            ));
            let sym = format!("dzeck_drop_{}", mangle_ty(&d.ty));
            self.emit_call(&sym);
            self.ins(&format!(
                "mov QWORD PTR [rbp-{}], 0",
                self.slot_offset(d.flag)
            ));
            self.line(&format!("{}:", skip));
        }
    }

    fn collect_heap_tys_block(&self, b: &IrBlock, out: &mut Vec<Ty>) {
        for d in &b.drops {
            out.push(d.ty.clone());
        }
        for s in &b.stmts {
            self.collect_heap_tys_stmt(s, out);
        }
        if let Some(t) = &b.tail {
            self.collect_heap_tys_expr(t, out);
        }
    }

    fn collect_heap_tys_stmt(&self, s: &IrStmt, out: &mut Vec<Ty>) {
        match s {
            IrStmt::Let { init, .. } => {
                if let Some(e) = init {
                    self.collect_heap_tys_expr(e, out);
                }
            }
            IrStmt::Expr(e) => self.collect_heap_tys_expr(e, out),
            IrStmt::DropTemp { expr, ty } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(expr, out);
            }
            IrStmt::Return(v, drops) => {
                if let Some(e) = v {
                    self.collect_heap_tys_expr(e, out);
                }
                for d in drops {
                    out.push(d.ty.clone());
                }
            }
            IrStmt::While { cond, body } => {
                self.collect_heap_tys_expr(cond, out);
                self.collect_heap_tys_block(body, out);
            }
            IrStmt::Loop { body } => self.collect_heap_tys_block(body, out),
            IrStmt::For {
                start, end, body, ..
            } => {
                self.collect_heap_tys_expr(start, out);
                self.collect_heap_tys_expr(end, out);
                self.collect_heap_tys_block(body, out);
            }
            IrStmt::ForIter {
                iter,
                iter_drop_ty,
                body,
                ..
            } => {
                if let Some(t) = iter_drop_ty {
                    out.push(t.clone());
                }
                self.collect_heap_tys_expr(iter, out);
                self.collect_heap_tys_block(body, out);
            }
            IrStmt::Break(drops) | IrStmt::Continue(drops) => {
                for d in drops {
                    out.push(d.ty.clone());
                }
            }
        }
    }

    fn collect_heap_tys_expr(&self, e: &IrExpr, out: &mut Vec<Ty>) {
        match e {
            IrExpr::Binary { lhs, rhs, .. } => {
                self.collect_heap_tys_expr(lhs, out);
                self.collect_heap_tys_expr(rhs, out);
            }
            IrExpr::Unary { operand, .. } => self.collect_heap_tys_expr(operand, out),
            IrExpr::Call { args, ret, .. } => {
                out.push(ret.clone());
                for a in args {
                    self.collect_heap_tys_expr(a, out);
                }
            }
            IrExpr::Print { arg, .. } => self.collect_heap_tys_expr(arg, out),
            IrExpr::Assign { ty, value, .. } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(value, out);
            }
            IrExpr::If {
                cond,
                then,
                else_,
                ty,
            } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(cond, out);
                self.collect_heap_tys_block(then, out);
                if let Some(e2) = else_ {
                    self.collect_heap_tys_expr(e2, out);
                }
            }
            IrExpr::Block(b) => self.collect_heap_tys_block(b, out),
            IrExpr::Alloc { values, tys } => {
                for t in tys {
                    out.push(t.clone());
                }
                for v in values {
                    self.collect_heap_tys_expr(v, out);
                }
            }
            IrExpr::Field { base, ty, .. } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(base, out);
            }
            IrExpr::FieldAssign {
                base, ty, value, ..
            } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(base, out);
                self.collect_heap_tys_expr(value, out);
            }
            IrExpr::VecLit { elems, elem_ty } => {
                out.push(Ty::Vec(Box::new(elem_ty.clone())));
                for el in elems {
                    self.collect_heap_tys_expr(el, out);
                }
            }
            IrExpr::Index {
                base,
                index,
                elem_ty,
                ..
            } => {
                out.push(elem_ty.clone());
                self.collect_heap_tys_expr(base, out);
                self.collect_heap_tys_expr(index, out);
            }
            IrExpr::IndexAssign {
                base,
                index,
                elem_ty,
                value,
            } => {
                out.push(elem_ty.clone());
                self.collect_heap_tys_expr(base, out);
                self.collect_heap_tys_expr(index, out);
                self.collect_heap_tys_expr(value, out);
            }
            IrExpr::Match {
                scrut,
                scrut_ty,
                arms,
                ty,
                ..
            } => {
                out.push(scrut_ty.clone());
                out.push(ty.clone());
                self.collect_heap_tys_expr(scrut, out);
                for a in arms {
                    self.collect_heap_tys_expr(&a.body, out);
                }
            }
            IrExpr::Move { ty, .. } | IrExpr::Clone { ty, .. } => out.push(ty.clone()),
            IrExpr::Deref { operand, ty } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(operand, out);
            }
            IrExpr::AssignDeref { addr, value, ty } => {
                out.push(ty.clone());
                self.collect_heap_tys_expr(addr, out);
                self.collect_heap_tys_expr(value, out);
            }
            _ => {}
        }
        if let IrExpr::Clone { operand, .. } = e {
            self.collect_heap_tys_expr(operand, out);
        }
    }

    fn inner_heap_tys(&self, ty: &Ty, out: &mut Vec<Ty>) {
        match ty {
            Ty::Vec(e) | Ty::Option(e) => out.push((**e).clone()),
            Ty::Map(k, v) => {
                out.push((**k).clone());
                out.push((**v).clone());
            }
            Ty::Named(nama, args) => {
                if let Some(def) = self.structs.get(nama) {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    for (_, fty, _) in &def.fields {
                        out.push(crate::semantic::subst_ty(fty, &subst));
                    }
                }
                if let Some(def) = self.enums.get(nama) {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    for (_, payload) in &def.variants {
                        for pty in payload {
                            out.push(crate::semantic::subst_ty(pty, &subst));
                        }
                    }
                }
            }
            _ => {}
        }
    }

    /// Bangkitkan fungsi drop/clone per tipe heap yang dipakai.
    fn drop_clone_helpers(&mut self, program: &IrProgram) {
        let mut tys: Vec<Ty> = Vec::new();
        for f in &program.functions {
            for t in &f.locals_ty {
                tys.push(t.clone());
            }
            for t in &f.params {
                tys.push(t.clone());
            }
            tys.push(f.ret.clone());
            self.collect_heap_tys_block(&f.body, &mut tys);
        }
        // Penutupan tipe dalam.
        let mut i = 0;
        while i < tys.len() {
            let ty = tys[i].clone();
            let mut inner = Vec::new();
            self.inner_heap_tys(&ty, &mut inner);
            for t in inner {
                if !tys.contains(&t) {
                    tys.push(t);
                }
            }
            i += 1;
        }
        let mut seen: Vec<String> = Vec::new();
        for ty in tys.iter().filter(|t| t.is_heap()) {
            let nama = mangle_ty(ty);
            if seen.contains(&nama) {
                continue;
            }
            seen.push(nama);
            self.drop_helper(ty);
            self.clone_helper(ty);
        }
    }

    fn helper_prologue(&mut self, symbol: &str) {
        self.line(&format!("{}:", symbol));
        self.ins("push rbp");
        self.ins("mov rbp, rsp");
        self.ins("push rbx");
        self.ins("push r12");
        self.ins("push r13");
        self.ins("sub rsp, 8");
        self.ins("mov rbx, rdi");
    }

    fn helper_epilogue(&mut self, label: &str) {
        self.line(&format!("{}:", label));
        self.ins("add rsp, 8");
        self.ins("pop r13");
        self.ins("pop r12");
        self.ins("pop rbx");
        self.ins("leave");
        self.ins("ret");
    }

    fn drop_helper(&mut self, ty: &Ty) {
        let sym = format!("dzeck_drop_{}", mangle_ty(ty));
        let done = self.new_label("drop_done");
        self.helper_prologue(&sym);
        self.ins("test rbx, rbx");
        self.ins(&format!("je {}", done));
        match ty {
            Ty::Str | Ty::Param(_) => {
                self.ins("mov rdi, rbx");
                self.ins("call free@PLT");
            }
            Ty::Vec(elem) => {
                if elem.is_heap() {
                    let awal = self.new_label("drop_vec");
                    let akhir = self.new_label("drop_vec_end");
                    self.ins("xor r12d, r12d");
                    self.line(&format!("{}:", awal));
                    self.ins("cmp r12, QWORD PTR [rbx+8]");
                    self.ins(&format!("jge {}", akhir));
                    self.ins("mov rax, QWORD PTR [rbx]");
                    self.ins("mov rdi, QWORD PTR [rax+r12*8]");
                    self.ins(&format!("call dzeck_drop_{}", mangle_ty(elem)));
                    self.ins("add r12, 1");
                    self.ins(&format!("jmp {}", awal));
                    self.line(&format!("{}:", akhir));
                }
                self.ins("mov rdi, QWORD PTR [rbx]");
                self.ins("call free@PLT");
                self.ins("mov rdi, rbx");
                self.ins("call free@PLT");
            }
            Ty::Map(k, v) => {
                if k.is_heap() || v.is_heap() {
                    let awal = self.new_label("drop_map");
                    let lanjut = self.new_label("drop_map_next");
                    let akhir = self.new_label("drop_map_end");
                    self.ins("xor r12d, r12d");
                    self.line(&format!("{}:", awal));
                    self.ins("cmp r12, QWORD PTR [rbx+8]");
                    self.ins(&format!("jge {}", akhir));
                    self.ins("mov rax, r12");
                    self.ins("imul rax, rax, 24");
                    self.ins("add rax, QWORD PTR [rbx]");
                    self.ins("mov r13, rax");
                    self.ins("cmp QWORD PTR [r13+16], 0");
                    self.ins(&format!("je {}", lanjut));
                    if k.is_heap() {
                        self.ins("mov rdi, QWORD PTR [r13]");
                        self.ins(&format!("call dzeck_drop_{}", mangle_ty(k)));
                    }
                    if v.is_heap() {
                        self.ins("mov rdi, QWORD PTR [r13+8]");
                        self.ins(&format!("call dzeck_drop_{}", mangle_ty(v)));
                    }
                    self.line(&format!("{}:", lanjut));
                    self.ins("add r12, 1");
                    self.ins(&format!("jmp {}", awal));
                    self.line(&format!("{}:", akhir));
                }
                self.ins("mov rdi, QWORD PTR [rbx]");
                self.ins("call free@PLT");
                self.ins("mov rdi, rbx");
                self.ins("call free@PLT");
            }
            Ty::Option(elem) => {
                if elem.is_heap() {
                    let skip = self.new_label("drop_opt_skip");
                    self.ins("cmp QWORD PTR [rbx], 1");
                    self.ins(&format!("jne {}", skip));
                    self.ins("mov rdi, QWORD PTR [rbx+8]");
                    self.ins(&format!("call dzeck_drop_{}", mangle_ty(elem)));
                    self.line(&format!("{}:", skip));
                }
                self.ins("mov rdi, rbx");
                self.ins("call free@PLT");
            }
            Ty::Named(nama, args) => {
                if let Some(def) = self.structs.get(nama).cloned() {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    for (i, (_, fty, _)) in def.fields.iter().enumerate() {
                        let fty = crate::semantic::subst_ty(fty, &subst);
                        if fty.is_heap() {
                            self.ins(&format!("mov rdi, QWORD PTR [rbx+{}]", i * 8));
                            self.ins(&format!("call dzeck_drop_{}", mangle_ty(&fty)));
                        }
                    }
                } else if let Some(def) = self.enums.get(nama).cloned() {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    for (tag, (_, payload)) in def.variants.iter().enumerate() {
                        let skip = self.new_label("drop_enum_skip");
                        self.ins(&format!("cmp QWORD PTR [rbx], {}", tag));
                        self.ins(&format!("jne {}", skip));
                        for (i, pty) in payload.iter().enumerate() {
                            let pty = crate::semantic::subst_ty(pty, &subst);
                            if pty.is_heap() {
                                self.ins(&format!("mov rdi, QWORD PTR [rbx+{}]", (i + 1) * 8));
                                self.ins(&format!("call dzeck_drop_{}", mangle_ty(&pty)));
                            }
                        }
                        self.line(&format!("{}:", skip));
                    }
                }
                self.ins("mov rdi, rbx");
                self.ins("call free@PLT");
            }
            _ => {}
        }
        self.helper_epilogue(&done);
    }

    fn clone_helper(&mut self, ty: &Ty) {
        let sym = format!("dzeck_clone_{}", mangle_ty(ty));
        let done = self.new_label("clone_done");
        self.helper_prologue(&sym);
        self.ins("test rbx, rbx");
        self.ins(&format!("jne {}_body", done));
        self.ins("xor eax, eax");
        self.ins(&format!("jmp {}", done));
        self.line(&format!("{}_body:", done));
        match ty {
            Ty::Str | Ty::Param(_) => {
                self.ins("mov rdi, rbx");
                self.ins("call strdup@PLT");
            }
            Ty::Vec(elem) => {
                self.ins("call dzeck_rt_vec_new");
                self.ins("mov r12, rax");
                let awal = self.new_label("clone_vec");
                let akhir = self.new_label("clone_vec_end");
                self.ins("xor r13d, r13d");
                self.line(&format!("{}:", awal));
                self.ins("cmp r13, QWORD PTR [rbx+8]");
                self.ins(&format!("jge {}", akhir));
                self.ins("mov rax, QWORD PTR [rbx]");
                self.ins("mov rsi, QWORD PTR [rax+r13*8]");
                if elem.is_heap() {
                    self.ins("mov rdi, rsi");
                    self.ins(&format!("call dzeck_clone_{}", mangle_ty(elem)));
                    self.ins("mov rsi, rax");
                }
                self.ins("mov rdi, r12");
                self.ins("call dzeck_rt_vec_push");
                self.ins("add r13, 1");
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
                self.ins("mov rax, r12");
            }
            Ty::Map(k, v) => {
                self.ins("mov rdi, QWORD PTR [rbx+24]");
                self.ins("call dzeck_rt_map_new");
                self.ins("mov r12, rax");
                let awal = self.new_label("clone_map");
                let lanjut = self.new_label("clone_map_next");
                let akhir = self.new_label("clone_map_end");
                self.ins("xor r13d, r13d");
                self.line(&format!("{}:", awal));
                self.ins("cmp r13, QWORD PTR [rbx+8]");
                self.ins(&format!("jge {}", akhir));
                self.ins("mov rax, r13");
                self.ins("imul rax, rax, 24");
                self.ins("add rax, QWORD PTR [rbx]");
                self.ins("cmp QWORD PTR [rax+16], 0");
                self.ins(&format!("je {}", lanjut));
                self.ins("push rax");
                self.ins("sub rsp, 8");
                if k.is_heap() {
                    self.ins("mov rdi, QWORD PTR [rax]");
                    self.ins(&format!("call dzeck_clone_{}", mangle_ty(k)));
                    self.ins("push rax");
                } else {
                    self.ins("mov rax, QWORD PTR [rax]");
                    self.ins("push rax");
                }
                if v.is_heap() {
                    self.ins("mov rax, QWORD PTR [rsp+16]");
                    self.ins("mov rdi, QWORD PTR [rax+8]");
                    self.ins(&format!("call dzeck_clone_{}", mangle_ty(v)));
                    self.ins("mov rdx, rax");
                } else {
                    self.ins("mov rax, QWORD PTR [rsp+16]");
                    self.ins("mov rdx, QWORD PTR [rax+8]");
                }
                self.ins("pop rsi");
                self.ins("add rsp, 8");
                self.ins("pop rax");
                self.ins("mov rdi, r12");
                self.ins("call dzeck_rt_map_insert");
                self.line(&format!("{}:", lanjut));
                self.ins("add r13, 1");
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
                self.ins("mov rax, r12");
            }
            Ty::Option(elem) => {
                self.ins("mov rdi, 2");
                self.ins("call dzeck_rt_alloc");
                self.ins("mov r12, rax");
                self.ins("mov rax, QWORD PTR [rbx]");
                self.ins("mov QWORD PTR [r12], rax");
                let skip = self.new_label("clone_opt_skip");
                self.ins("cmp QWORD PTR [rbx], 1");
                self.ins(&format!("jne {}", skip));
                if elem.is_heap() {
                    self.ins("mov rdi, QWORD PTR [rbx+8]");
                    self.ins(&format!("call dzeck_clone_{}", mangle_ty(elem)));
                    self.ins("mov QWORD PTR [r12+8], rax");
                } else {
                    self.ins("mov rax, QWORD PTR [rbx+8]");
                    self.ins("mov QWORD PTR [r12+8], rax");
                }
                self.line(&format!("{}:", skip));
                self.ins("mov rax, r12");
            }
            Ty::Named(nama, args) => {
                if let Some(def) = self.structs.get(nama).cloned() {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    self.ins(&format!("mov rdi, {}", def.fields.len().max(1)));
                    self.ins("call dzeck_rt_alloc");
                    self.ins("mov r12, rax");
                    for (i, (_, fty, _)) in def.fields.iter().enumerate() {
                        let fty = crate::semantic::subst_ty(fty, &subst);
                        if fty.is_heap() {
                            self.ins(&format!("mov rdi, QWORD PTR [rbx+{}]", i * 8));
                            self.ins(&format!("call dzeck_clone_{}", mangle_ty(&fty)));
                            self.ins(&format!("mov QWORD PTR [r12+{}], rax", i * 8));
                        } else {
                            self.ins(&format!("mov rax, QWORD PTR [rbx+{}]", i * 8));
                            self.ins(&format!("mov QWORD PTR [r12+{}], rax", i * 8));
                        }
                    }
                    self.ins("mov rax, r12");
                } else if let Some(def) = self.enums.get(nama).cloned() {
                    let subst: HashMap<String, Ty> = def
                        .type_params
                        .iter()
                        .cloned()
                        .zip(args.iter().cloned())
                        .collect();
                    let maks = def.variants.iter().map(|(_, p)| p.len()).max().unwrap_or(0);
                    self.ins(&format!("mov rdi, {}", maks + 1));
                    self.ins("call dzeck_rt_alloc");
                    self.ins("mov r12, rax");
                    self.ins("mov rax, QWORD PTR [rbx]");
                    self.ins("mov QWORD PTR [r12], rax");
                    for (tag, (_, payload)) in def.variants.iter().enumerate() {
                        let skip = self.new_label("clone_enum_skip");
                        self.ins(&format!("cmp QWORD PTR [rbx], {}", tag));
                        self.ins(&format!("jne {}", skip));
                        for (i, pty) in payload.iter().enumerate() {
                            let pty = crate::semantic::subst_ty(pty, &subst);
                            if pty.is_heap() {
                                self.ins(&format!("mov rdi, QWORD PTR [rbx+{}]", (i + 1) * 8));
                                self.ins(&format!("call dzeck_clone_{}", mangle_ty(&pty)));
                                self.ins(&format!("mov QWORD PTR [r12+{}], rax", (i + 1) * 8));
                            } else {
                                self.ins(&format!("mov rax, QWORD PTR [rbx+{}]", (i + 1) * 8));
                                self.ins(&format!("mov QWORD PTR [r12+{}], rax", (i + 1) * 8));
                            }
                        }
                        self.line(&format!("{}:", skip));
                    }
                    self.ins("mov rax, r12");
                } else {
                    self.ins("mov rax, rbx");
                }
            }
            _ => {
                self.ins("mov rax, rbx");
            }
        }
        self.helper_epilogue(&done);
    }

    fn collect_floats_block(&mut self, b: &IrBlock) {
        for s in &b.stmts {
            self.collect_floats_stmt(s);
        }
        if let Some(t) = &b.tail {
            self.collect_floats_expr(t);
        }
    }

    fn collect_floats_stmt(&mut self, s: &IrStmt) {
        match s {
            IrStmt::Let { init, .. } => {
                if let Some(e) = init {
                    self.collect_floats_expr(e);
                }
            }
            IrStmt::Expr(e) => self.collect_floats_expr(e),
            IrStmt::DropTemp { expr, .. } => self.collect_floats_expr(expr),
            IrStmt::Return(v, _) => {
                if let Some(e) = v {
                    self.collect_floats_expr(e);
                }
            }
            IrStmt::While { cond, body } => {
                self.collect_floats_expr(cond);
                self.collect_floats_block(body);
            }
            IrStmt::Loop { body } => self.collect_floats_block(body),
            IrStmt::For {
                start, end, body, ..
            } => {
                self.collect_floats_expr(start);
                self.collect_floats_expr(end);
                self.collect_floats_block(body);
            }
            IrStmt::ForIter { iter, body, .. } => {
                self.collect_floats_expr(iter);
                self.collect_floats_block(body);
            }
            IrStmt::Break(_) | IrStmt::Continue(_) => {}
        }
    }

    fn collect_floats_expr(&mut self, e: &IrExpr) {
        match e {
            IrExpr::ConstFloat(v) => {
                let bits = v.to_bits();
                if !self.float_ids.contains_key(&bits) {
                    self.float_ids.insert(bits, self.floats.len());
                    self.floats.push(bits);
                }
            }
            IrExpr::Binary { lhs, rhs, .. } => {
                self.collect_floats_expr(lhs);
                self.collect_floats_expr(rhs);
            }
            IrExpr::Unary { operand, .. } => self.collect_floats_expr(operand),
            IrExpr::Call { args, .. } => {
                for a in args {
                    self.collect_floats_expr(a);
                }
            }
            IrExpr::Print { arg, .. } => self.collect_floats_expr(arg),
            IrExpr::Assign { value, .. } => self.collect_floats_expr(value),
            IrExpr::If {
                cond, then, else_, ..
            } => {
                self.collect_floats_expr(cond);
                self.collect_floats_block(then);
                if let Some(e2) = else_ {
                    self.collect_floats_expr(e2);
                }
            }
            IrExpr::Block(b) => self.collect_floats_block(b),
            IrExpr::Alloc { values, .. } => {
                for v in values {
                    self.collect_floats_expr(v);
                }
            }
            IrExpr::Field { base, .. } => self.collect_floats_expr(base),
            IrExpr::FieldAssign { base, value, .. } => {
                self.collect_floats_expr(base);
                self.collect_floats_expr(value);
            }
            IrExpr::VecLit { elems, .. } => {
                for e in elems {
                    self.collect_floats_expr(e);
                }
            }
            IrExpr::Index { base, index, .. } => {
                self.collect_floats_expr(base);
                self.collect_floats_expr(index);
            }
            IrExpr::IndexAssign {
                base, index, value, ..
            } => {
                self.collect_floats_expr(base);
                self.collect_floats_expr(index);
                self.collect_floats_expr(value);
            }
            IrExpr::Match { scrut, arms, .. } => {
                self.collect_floats_expr(scrut);
                for a in arms {
                    self.collect_floats_expr(&a.body);
                }
            }
            IrExpr::Clone { operand, .. } | IrExpr::Deref { operand, .. } => {
                self.collect_floats_expr(operand)
            }
            IrExpr::AssignDeref { addr, value, .. } => {
                self.collect_floats_expr(addr);
                self.collect_floats_expr(value);
            }
            _ => {}
        }
    }

    fn max_call_args_block(&self, b: &IrBlock) -> usize {
        let mut m = 0;
        for s in &b.stmts {
            m = m.max(self.max_call_args_stmt(s));
        }
        if let Some(t) = &b.tail {
            m = m.max(self.max_call_args_expr(t));
        }
        m
    }

    fn max_call_args_stmt(&self, s: &IrStmt) -> usize {
        match s {
            IrStmt::Let { init, .. } => init
                .as_ref()
                .map(|e| self.max_call_args_expr(e))
                .unwrap_or(0),
            IrStmt::Expr(e) => self.max_call_args_expr(e),
            IrStmt::DropTemp { expr, .. } => self.max_call_args_expr(expr),
            IrStmt::Return(v, _) => v.as_ref().map(|e| self.max_call_args_expr(e)).unwrap_or(0),
            IrStmt::While { cond, body } => self
                .max_call_args_expr(cond)
                .max(self.max_call_args_block(body)),
            IrStmt::Loop { body } => self.max_call_args_block(body),
            IrStmt::For {
                start, end, body, ..
            } => self
                .max_call_args_expr(start)
                .max(self.max_call_args_expr(end))
                .max(self.max_call_args_block(body)),
            IrStmt::ForIter { iter, body, .. } => self
                .max_call_args_expr(iter)
                .max(self.max_call_args_block(body)),
            IrStmt::Break(_) | IrStmt::Continue(_) => 0,
        }
    }

    fn max_call_args_expr(&self, e: &IrExpr) -> usize {
        match e {
            IrExpr::Binary { lhs, rhs, .. } => self
                .max_call_args_expr(lhs)
                .max(self.max_call_args_expr(rhs)),
            IrExpr::Unary { operand, .. } => self.max_call_args_expr(operand),
            // Slot argumen pemanggilan ini tetap terpakai selama
            // argumen berikutnya dievaluasi, jadi pemanggilan
            // bersarang di dalam argumen membutuhkan slot tambahan
            // sesudahnya.
            IrExpr::Call { args, .. } => {
                args.len()
                    + args
                        .iter()
                        .map(|a| self.max_call_args_expr(a))
                        .max()
                        .unwrap_or(0)
            }
            IrExpr::CallIndirect { callee, args, .. } => {
                1 + args.len()
                    + args
                        .iter()
                        .map(|a| self.max_call_args_expr(a))
                        .max()
                        .unwrap_or(0)
                        .max(self.max_call_args_expr(callee))
            }
            IrExpr::Print { arg, .. } => self.max_call_args_expr(arg),
            IrExpr::Assign { value, .. } => self.max_call_args_expr(value),
            IrExpr::If {
                cond, then, else_, ..
            } => self
                .max_call_args_expr(cond)
                .max(self.max_call_args_block(then))
                .max(
                    else_
                        .as_ref()
                        .map(|e2| self.max_call_args_expr(e2))
                        .unwrap_or(0),
                ),
            IrExpr::Block(b) => self.max_call_args_block(b),
            IrExpr::Alloc { values, .. } => values
                .iter()
                .map(|v| self.max_call_args_expr(v))
                .max()
                .unwrap_or(0),
            IrExpr::Field { base, .. } => self.max_call_args_expr(base),
            IrExpr::FieldAssign { base, value, .. } => self
                .max_call_args_expr(base)
                .max(self.max_call_args_expr(value)),
            IrExpr::VecLit { elems, .. } => elems
                .iter()
                .map(|e| self.max_call_args_expr(e))
                .max()
                .unwrap_or(0),
            IrExpr::Index { base, index, .. } => self
                .max_call_args_expr(base)
                .max(self.max_call_args_expr(index)),
            IrExpr::IndexAssign {
                base, index, value, ..
            } => self
                .max_call_args_expr(base)
                .max(self.max_call_args_expr(index))
                .max(self.max_call_args_expr(value)),
            IrExpr::Match { scrut, arms, .. } => self.max_call_args_expr(scrut).max(
                arms.iter()
                    .map(|a| self.max_call_args_expr(&a.body))
                    .max()
                    .unwrap_or(0),
            ),
            _ => 0,
        }
    }

    fn slot_offset(&self, slot: usize) -> usize {
        (slot + 1) * 8
    }

    fn temp_offset(&self, i: usize) -> usize {
        (self.temp_base + i + 1) * 8
    }

    fn is_float(ty: &Ty) -> bool {
        matches!(ty, Ty::Float(_))
    }

    /// Perluas nilai integer di rax sesuai lebar/kebertandaan tipe.
    fn emit_extend(&mut self, ty: &Ty) {
        if let Ty::Int(s) = ty {
            let (signed, bits) = int_info(*s);
            match (signed, bits) {
                (true, 8) => self.ins("movsx rax, al"),
                (true, 16) => self.ins("movsx rax, ax"),
                (true, 32) => self.ins("movsxd rax, eax"),
                (false, 8) => self.ins("movzx rax, al"),
                (false, 16) => self.ins("movzx rax, ax"),
                (false, 32) => self.ins("mov eax, eax"),
                _ => {}
            }
        }
    }

    /// Bulatkan hasil float ke f32 bila tipe hasil f32 (representasi
    /// internal selalu f64 di xmm0).
    fn emit_float_round(&mut self, ty: &Ty) {
        if *ty == Ty::Float(FloatSuffix::F32) {
            self.ins("cvtsd2ss xmm0, xmm0");
            self.ins("cvtss2sd xmm0, xmm0");
        }
    }

    /// Panggil simbol dengan penyelarasan stack 16 byte.
    fn emit_call(&mut self, symbol: &str) {
        let pad = if self.push_depth % 2 == 1 { 8 } else { 0 };
        if pad > 0 {
            self.ins("sub rsp, 8");
        }
        self.ins(&format!("call {}@PLT", symbol));
        if pad > 0 {
            self.ins("add rsp, 8");
        }
    }

    fn function(&mut self, f: &IrFunction) {
        self.locals_ty = f.locals_ty.clone();
        self.temp_base = f.locals;
        self.temp_cursor = 0;
        self.ret_ty = f.ret.clone();
        self.push_depth = 0;
        self.loops.clear();
        let temps = self.max_call_args_block(&f.body);
        let frame = (f.locals + temps) * 8;
        let frame = frame.div_ceil(16) * 16;
        self.epilogue = self.new_label("epilog");

        self.line(&format!(".globl {}", f.symbol));
        self.line(&format!(".type {}, @function", f.symbol));
        self.line(&format!("{}:", f.symbol));
        self.ins("push rbp");
        self.ins("mov rbp, rsp");
        if frame > 0 {
            self.ins(&format!("sub rsp, {}", frame));
        }

        // Simpan parameter dari register/stack ABI ke slot lokal.
        let mut int_idx = 0usize;
        let mut float_idx = 0usize;
        let mut stack_idx = 0usize;
        for (i, ty) in f.params.iter().enumerate() {
            let off = self.slot_offset(i);
            if Self::is_float(ty) {
                if float_idx < 8 {
                    if *ty == Ty::Float(FloatSuffix::F32) {
                        self.ins(&format!("cvtss2sd xmm{}, xmm{}", float_idx, float_idx));
                    }
                    self.ins(&format!("movsd QWORD PTR [rbp-{}], xmm{}", off, float_idx));
                    float_idx += 1;
                } else {
                    self.ins(&format!("mov rax, QWORD PTR [rbp+{}]", 16 + stack_idx * 8));
                    self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
                    if *ty == Ty::Float(FloatSuffix::F32) {
                        self.ins(&format!("movss xmm0, DWORD PTR [rbp-{}]", off));
                        self.ins("cvtss2sd xmm0, xmm0");
                        self.ins(&format!("movsd QWORD PTR [rbp-{}], xmm0", off));
                    }
                    stack_idx += 1;
                }
            } else if int_idx < 6 {
                self.ins(&format!("mov rax, {}", INT_REGS[int_idx]));
                self.emit_extend(ty);
                self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
                int_idx += 1;
            } else {
                self.ins(&format!("mov rax, QWORD PTR [rbp+{}]", 16 + stack_idx * 8));
                self.emit_extend(ty);
                self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
                stack_idx += 1;
            }
        }

        if f.name == "main" {
            self.ins("mov QWORD PTR [rip+dzeck_argc], rdi");
            self.ins("mov QWORD PTR [rip+dzeck_argv], rsi");
        }
        for flag in f.param_flags.iter().flatten() {
            self.ins(&format!(
                "mov QWORD PTR [rbp-{}], 1",
                self.slot_offset(*flag)
            ));
        }
        self.block(&f.body);
        // Nilai ekor badan fungsi adalah nilai kembalian.
        if f.name == "main" {
            self.ins("xor eax, eax");
        } else if Self::is_float(&f.ret) {
            let ret = f.ret.clone();
            if ret == Ty::Float(FloatSuffix::F32) {
                self.ins("cvtsd2ss xmm0, xmm0");
            }
        }
        self.line(&format!("{}:", self.epilogue.clone()));
        self.ins("leave");
        self.ins("ret");
        self.line(&format!(".size {}, .-{}", f.symbol, f.symbol));
    }

    fn block(&mut self, b: &IrBlock) {
        for s in &b.stmts {
            self.stmt(s);
        }
        match &b.tail {
            Some(tail) => {
                self.expr(tail);
                if !b.drops.is_empty() {
                    let tail_ty = tail.result_ty(&self.locals_ty);
                    if Self::is_float(&tail_ty) {
                        self.ins("movq rax, xmm0");
                    }
                    self.ins("push rax");
                    self.push_depth += 1;
                    self.emit_drops(&b.drops);
                    self.ins("pop rax");
                    self.push_depth -= 1;
                    if Self::is_float(&tail_ty) {
                        self.ins("movq xmm0, rax");
                    }
                }
            }
            None => {
                self.emit_drops(&b.drops);
                self.ins("xor eax, eax");
            }
        }
    }

    fn store_slot(&mut self, slot: usize, ty: &Ty) {
        let off = self.slot_offset(slot);
        if Self::is_float(ty) {
            self.ins(&format!("movsd QWORD PTR [rbp-{}], xmm0", off));
        } else {
            self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
        }
    }

    fn stmt(&mut self, s: &IrStmt) {
        match s {
            IrStmt::Let { slot, init, flag } => {
                let ty = self
                    .locals_ty
                    .get(*slot)
                    .cloned()
                    .unwrap_or(Ty::Int(crate::token::IntSuffix::I64));
                match init {
                    Some(e) => {
                        self.expr(e);
                        if Self::is_float(&ty) {
                            self.emit_float_round(&ty);
                        } else {
                            self.emit_extend(&ty);
                        }
                    }
                    None => {
                        if Self::is_float(&ty) {
                            self.ins("xorpd xmm0, xmm0");
                        } else {
                            self.ins("xor eax, eax");
                        }
                    }
                }
                self.store_slot(*slot, &ty);
                if let Some(flag) = flag {
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], {}",
                        self.slot_offset(*flag),
                        if init.is_some() { 1 } else { 0 }
                    ));
                }
            }
            IrStmt::Expr(e) => self.expr(e),
            IrStmt::DropTemp { expr, ty } => {
                self.expr(expr);
                self.emit_drop_value(ty);
            }
            IrStmt::Return(v, drops) => {
                match v {
                    Some(e) => {
                        self.expr(e);
                        let ret = self.ret_ty.clone();
                        if ret == Ty::Float(FloatSuffix::F32) {
                            self.ins("cvtsd2ss xmm0, xmm0");
                        } else if !Self::is_float(&ret) {
                            self.emit_extend(&ret);
                        }
                        if !drops.is_empty() {
                            if Self::is_float(&ret) {
                                self.ins("movq rax, xmm0");
                            }
                            self.ins("push rax");
                            self.push_depth += 1;
                            self.emit_drops(drops);
                            self.ins("pop rax");
                            self.push_depth -= 1;
                            if Self::is_float(&ret) {
                                self.ins("movq xmm0, rax");
                            }
                        }
                    }
                    None => {
                        self.emit_drops(drops);
                        self.ins("xor eax, eax");
                    }
                }
                let epi = self.epilogue.clone();
                self.ins(&format!("jmp {}", epi));
            }
            IrStmt::While { cond, body } => {
                let awal = self.new_label("while");
                let akhir = self.new_label("while_end");
                self.line(&format!("{}:", awal));
                self.expr(cond);
                self.ins("test rax, rax");
                self.ins(&format!("je {}", akhir));
                self.loops.push((akhir.clone(), awal.clone()));
                self.block(body);
                self.loops.pop();
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
            }
            IrStmt::Loop { body } => {
                let awal = self.new_label("loop");
                let akhir = self.new_label("loop_end");
                self.line(&format!("{}:", awal));
                self.loops.push((akhir.clone(), awal.clone()));
                self.block(body);
                self.loops.pop();
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
            }
            IrStmt::For {
                slot,
                end_slot,
                start,
                end,
                inclusive,
                ty,
                body,
            } => {
                self.expr(start);
                self.emit_extend(ty);
                self.store_slot(*slot, ty);
                self.expr(end);
                self.emit_extend(ty);
                self.store_slot(*end_slot, ty);
                let awal = self.new_label("for");
                let lanjut = self.new_label("for_next");
                let akhir = self.new_label("for_end");
                self.line(&format!("{}:", awal));
                self.ins(&format!(
                    "mov rax, QWORD PTR [rbp-{}]",
                    self.slot_offset(*slot)
                ));
                self.ins(&format!(
                    "cmp rax, QWORD PTR [rbp-{}]",
                    self.slot_offset(*end_slot)
                ));
                let (signed, _) = match ty {
                    Ty::Int(s) => int_info(*s),
                    _ => (true, 64),
                };
                let jump = match (signed, inclusive) {
                    (true, false) => "jge",
                    (true, true) => "jg",
                    (false, false) => "jae",
                    (false, true) => "ja",
                };
                self.ins(&format!("{} {}", jump, akhir));
                self.loops.push((akhir.clone(), lanjut.clone()));
                self.block(body);
                self.loops.pop();
                self.line(&format!("{}:", lanjut));
                if *inclusive {
                    // Hindari luapan pada ujung tipe, mis. u8 255:
                    // berhenti sebelum menaikkan nilai terakhir.
                    self.ins(&format!(
                        "mov rax, QWORD PTR [rbp-{}]",
                        self.slot_offset(*slot)
                    ));
                    self.ins(&format!(
                        "cmp rax, QWORD PTR [rbp-{}]",
                        self.slot_offset(*end_slot)
                    ));
                    self.ins(&format!("je {}", akhir));
                }
                self.ins(&format!(
                    "mov rax, QWORD PTR [rbp-{}]",
                    self.slot_offset(*slot)
                ));
                self.ins("add rax, 1");
                self.emit_extend(ty);
                self.store_slot(*slot, ty);
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
            }
            IrStmt::ForIter {
                slot,
                iter_slot,
                index_slot,
                iter,
                iter_drop_ty,
                elem_ty,
                is_string,
                body,
            } => {
                self.expr(iter);
                self.ins(&format!(
                    "mov QWORD PTR [rbp-{}], rax",
                    self.slot_offset(*iter_slot)
                ));
                self.ins("xor eax, eax");
                self.ins(&format!(
                    "mov QWORD PTR [rbp-{}], rax",
                    self.slot_offset(*index_slot)
                ));
                let awal = self.new_label("foriter");
                let lanjut = self.new_label("foriter_next");
                let akhir = self.new_label("foriter_end");
                self.line(&format!("{}:", awal));
                // bandingkan indeks < panjang
                self.ins(&format!(
                    "mov rdi, QWORD PTR [rbp-{}]",
                    self.slot_offset(*iter_slot)
                ));
                self.emit_call(if *is_string {
                    "dzeck_rt_str_len_chars"
                } else {
                    "dzeck_rt_vec_len"
                });
                self.ins(&format!(
                    "cmp QWORD PTR [rbp-{}], rax",
                    self.slot_offset(*index_slot)
                ));
                self.ins(&format!("jge {}", akhir));
                // ambil elemen
                self.ins(&format!(
                    "mov rdi, QWORD PTR [rbp-{}]",
                    self.slot_offset(*iter_slot)
                ));
                self.ins(&format!(
                    "mov rsi, QWORD PTR [rbp-{}]",
                    self.slot_offset(*index_slot)
                ));
                self.emit_call(if *is_string {
                    "dzeck_rt_str_char_at"
                } else {
                    "dzeck_rt_vec_get"
                });
                if Self::is_float(elem_ty) {
                    self.ins("movq xmm0, rax");
                    self.ins(&format!(
                        "movsd QWORD PTR [rbp-{}], xmm0",
                        self.slot_offset(*slot)
                    ));
                } else {
                    self.emit_extend(elem_ty);
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], rax",
                        self.slot_offset(*slot)
                    ));
                }
                self.loops.push((akhir.clone(), lanjut.clone()));
                self.block(body);
                self.loops.pop();
                self.line(&format!("{}:", lanjut));
                self.ins(&format!(
                    "mov rax, QWORD PTR [rbp-{}]",
                    self.slot_offset(*index_slot)
                ));
                self.ins("add rax, 1");
                self.ins(&format!(
                    "mov QWORD PTR [rbp-{}], rax",
                    self.slot_offset(*index_slot)
                ));
                self.ins(&format!("jmp {}", awal));
                self.line(&format!("{}:", akhir));
                if let Some(ty) = iter_drop_ty {
                    self.ins(&format!(
                        "mov rax, QWORD PTR [rbp-{}]",
                        self.slot_offset(*iter_slot)
                    ));
                    self.emit_drop_value(ty);
                }
            }
            IrStmt::Break(drops) => {
                self.emit_drops(drops);
                if let Some((akhir, _)) = self.loops.last().cloned() {
                    self.ins(&format!("jmp {}", akhir));
                }
            }
            IrStmt::Continue(drops) => {
                self.emit_drops(drops);
                if let Some((_, lanjut)) = self.loops.last().cloned() {
                    self.ins(&format!("jmp {}", lanjut));
                }
            }
        }
    }

    fn expr(&mut self, e: &IrExpr) {
        match e {
            IrExpr::ConstInt(v) => {
                self.ins(&format!("mov rax, {}", v));
            }
            IrExpr::ConstFloat(v) => {
                let id = self.float_ids[&v.to_bits()];
                self.ins(&format!("movsd xmm0, QWORD PTR [rip+.Lfloat{}]", id));
            }
            IrExpr::ConstStr(i) => {
                self.ins(&format!("lea rax, [rip+.Lstr{}]", i));
            }
            IrExpr::Local(slot) => {
                let ty = self.locals_ty.get(*slot).cloned().unwrap_or(Ty::Error);
                let off = self.slot_offset(*slot);
                if Self::is_float(&ty) {
                    self.ins(&format!("movsd xmm0, QWORD PTR [rbp-{}]", off));
                } else {
                    self.ins(&format!("mov rax, QWORD PTR [rbp-{}]", off));
                }
            }
            IrExpr::Binary {
                op,
                ty,
                lhs_ty,
                rhs_ty,
                lhs,
                rhs,
            } => self.binary(*op, ty, lhs_ty, rhs_ty, lhs, rhs),
            IrExpr::Unary { op, ty, operand } => {
                self.expr(operand);
                match op {
                    crate::ast::UnOp::Not => {
                        self.ins("test rax, rax");
                        self.ins("sete al");
                        self.ins("movzx rax, al");
                    }
                    crate::ast::UnOp::Neg => {
                        if Self::is_float(ty) {
                            self.ins("movsd xmm1, QWORD PTR [rip+.Lfloat_sign]");
                            self.ins("xorpd xmm0, xmm1");
                            self.emit_float_round(ty);
                        } else {
                            self.ins("neg rax");
                            self.emit_extend(ty);
                        }
                    }
                    crate::ast::UnOp::Ref | crate::ast::UnOp::RefMut | crate::ast::UnOp::Deref => {}
                }
            }
            IrExpr::Call {
                symbol,
                args,
                arg_tys,
                ret,
            } => self.call(symbol, args, arg_tys, ret),
            IrExpr::Print { arg, ty, newline } => {
                self.expr(arg);
                let helper = match ty {
                    Ty::Int(s) => {
                        if int_info(*s).0 {
                            "dzeck_rt_print_i64"
                        } else {
                            "dzeck_rt_print_u64"
                        }
                    }
                    Ty::Float(_) => "dzeck_rt_print_f64",
                    Ty::Bool => "dzeck_rt_print_bool",
                    Ty::Char => "dzeck_rt_print_char",
                    _ => "dzeck_rt_print_str",
                };
                if !Self::is_float(ty) {
                    self.ins("mov rdi, rax");
                }
                self.emit_call(helper);
                if *newline {
                    self.emit_call("dzeck_rt_print_newline");
                }
                self.ins("xor eax, eax");
            }
            IrExpr::Assign {
                slot,
                flag,
                ty,
                value,
            } => {
                self.expr(value);
                if Self::is_float(ty) {
                    self.emit_float_round(ty);
                    self.ins("movq rax, xmm0");
                } else {
                    self.emit_extend(ty);
                }
                if let Some(flag) = flag {
                    self.ins("push rax");
                    self.push_depth += 1;
                    self.emit_drops(&[DropInfo {
                        slot: *slot,
                        flag: *flag,
                        ty: ty.clone(),
                    }]);
                    self.ins("pop rax");
                    self.push_depth -= 1;
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], 1",
                        self.slot_offset(*flag)
                    ));
                }
                self.store_slot(*slot, ty);
                if Self::is_float(ty) {
                    self.ins("movq xmm0, rax");
                }
            }
            IrExpr::If {
                cond,
                then,
                else_,
                ty,
            } => {
                let label_else = self.new_label("else");
                let label_end = self.new_label("if_end");
                self.expr(cond);
                self.ins("test rax, rax");
                self.ins(&format!("je {}", label_else));
                self.block(then);
                self.ins(&format!("jmp {}", label_end));
                self.line(&format!("{}:", label_else));
                match else_ {
                    Some(e2) => self.expr(e2),
                    None => {
                        if Self::is_float(ty) {
                            self.ins("xorpd xmm0, xmm0");
                        } else {
                            self.ins("xor eax, eax");
                        }
                    }
                }
                self.line(&format!("{}:", label_end));
            }
            IrExpr::Block(b) => self.block(b),
            IrExpr::Alloc { values, tys } => {
                for (v, ty) in values.iter().zip(tys.iter()) {
                    self.expr(v);
                    if Self::is_float(ty) {
                        self.ins("sub rsp, 8");
                        self.ins("movsd QWORD PTR [rsp], xmm0");
                    } else {
                        self.ins("push rax");
                    }
                    self.push_depth += 1;
                }
                self.ins(&format!("mov rdi, {}", values.len().max(1)));
                self.emit_call("dzeck_rt_alloc");
                // rax = pointer; isi slot dari stack terbalik.
                for i in (0..values.len()).rev() {
                    self.ins("pop rcx");
                    self.push_depth -= 1;
                    self.ins(&format!("mov QWORD PTR [rax+{}], rcx", i * 8));
                }
            }
            IrExpr::Field { base, index, ty } => {
                self.expr(base);
                if Self::is_float(ty) {
                    self.ins(&format!("movsd xmm0, QWORD PTR [rax+{}]", index * 8));
                } else {
                    self.ins(&format!("mov rax, QWORD PTR [rax+{}]", index * 8));
                    self.emit_extend(ty);
                }
            }
            IrExpr::FieldAssign {
                base,
                index,
                ty,
                value,
            } => {
                self.expr(base);
                self.ins("push rax");
                self.push_depth += 1;
                self.expr(value);
                if Self::is_float(ty) {
                    self.ins("movq rcx, xmm0");
                } else {
                    self.emit_extend(ty);
                    self.ins("mov rcx, rax");
                }
                self.ins("pop rax");
                self.push_depth -= 1;
                if ty.is_heap() {
                    self.ins("push rcx");
                    self.ins("push rax");
                    self.push_depth += 2;
                    self.ins(&format!("mov rax, QWORD PTR [rax+{}]", index * 8));
                    self.emit_drop_value(ty);
                    self.ins("pop rax");
                    self.ins("pop rcx");
                    self.push_depth -= 2;
                }
                self.ins(&format!("mov QWORD PTR [rax+{}], rcx", index * 8));
                if Self::is_float(ty) {
                    self.ins("movq xmm0, rcx");
                } else {
                    self.ins("mov rax, rcx");
                }
            }
            IrExpr::VecLit { elems, elem_ty } => {
                self.emit_call("dzeck_rt_vec_new");
                self.ins("push rax");
                self.push_depth += 1;
                for el in elems {
                    self.expr(el);
                    if Self::is_float(elem_ty) {
                        self.ins("movq rsi, xmm0");
                    } else {
                        self.emit_extend(elem_ty);
                        self.ins("mov rsi, rax");
                    }
                    self.ins("mov rdi, QWORD PTR [rsp]");
                    self.emit_call("dzeck_rt_vec_push");
                }
                self.ins("pop rax");
                self.push_depth -= 1;
            }
            IrExpr::Index {
                base,
                index,
                elem_ty,
                is_string,
            } => {
                self.expr(base);
                self.ins("push rax");
                self.push_depth += 1;
                self.expr(index);
                self.ins("mov rsi, rax");
                self.ins("pop rdi");
                self.push_depth -= 1;
                self.emit_call(if *is_string {
                    "dzeck_rt_str_char_at"
                } else {
                    "dzeck_rt_vec_get"
                });
                if Self::is_float(elem_ty) {
                    self.ins("movq xmm0, rax");
                } else {
                    self.emit_extend(elem_ty);
                }
            }
            IrExpr::IndexAssign {
                base,
                index,
                elem_ty,
                value,
            } => {
                self.expr(base);
                self.ins("push rax");
                self.push_depth += 1;
                self.expr(index);
                self.ins("push rax");
                self.push_depth += 1;
                self.expr(value);
                if Self::is_float(elem_ty) {
                    self.ins("movq rdx, xmm0");
                } else {
                    self.emit_extend(elem_ty);
                    self.ins("mov rdx, rax");
                }
                self.ins("pop rsi");
                self.push_depth -= 1;
                self.ins("pop rdi");
                self.push_depth -= 1;
                if elem_ty.is_heap() {
                    self.ins("push rdi");
                    self.ins("push rsi");
                    self.ins("push rdx");
                    self.push_depth += 3;
                    self.emit_call("dzeck_rt_vec_get");
                    self.emit_drop_value(elem_ty);
                    self.ins("pop rdx");
                    self.ins("pop rsi");
                    self.ins("pop rdi");
                    self.push_depth -= 3;
                }
                // simpan nilai hasil di stack selama panggilan
                self.ins("push rdx");
                self.push_depth += 1;
                self.emit_call("dzeck_rt_vec_set");
                self.ins("pop rax");
                self.push_depth -= 1;
                if Self::is_float(elem_ty) {
                    self.ins("movq xmm0, rax");
                }
            }
            IrExpr::Match {
                scrut_slot,
                scrut_flag,
                scrut_ty: scrut_ty_ir,
                scrut,
                arms,
                ty: match_ty,
            } => {
                self.expr(scrut);
                // Simpan scrutinee: float sebagai bit xmm0, lain rax.
                // Tipe scrutinee diketahui dari locals_ty slot.
                let scrut_ty = scrut_ty_ir.clone();
                if Self::is_float(&scrut_ty) {
                    self.ins(&format!(
                        "movsd QWORD PTR [rbp-{}], xmm0",
                        self.slot_offset(*scrut_slot)
                    ));
                } else {
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], rax",
                        self.slot_offset(*scrut_slot)
                    ));
                }
                if let Some(flag) = scrut_flag {
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], 1",
                        self.slot_offset(*flag)
                    ));
                }
                let label_end = self.new_label("match_end");
                for arm in arms {
                    let label_next = self.new_label("match_next");
                    for (path, test) in &arm.tests {
                        // Navigasi ke nilai pada jalur payload ini.
                        self.ins(&format!(
                            "mov rax, QWORD PTR [rbp-{}]",
                            self.slot_offset(*scrut_slot)
                        ));
                        for offset in path {
                            self.ins(&format!("mov rax, QWORD PTR [rax+{}]", (offset + 1) * 8));
                        }
                        match test {
                            MatchTest::Always => {}
                            MatchTest::Tag(tag) => {
                                self.ins("mov rax, QWORD PTR [rax]");
                                self.ins(&format!("cmp rax, {}", tag));
                                self.ins(&format!("jne {}", label_next));
                            }
                            MatchTest::Int(v) => {
                                self.ins(&format!("cmp rax, {}", v));
                                self.ins(&format!("jne {}", label_next));
                            }
                            MatchTest::Str(id) => {
                                self.ins("mov rdi, rax");
                                self.ins(&format!("lea rsi, [rip+.Lstr{}]", id));
                                self.emit_call("strcmp");
                                self.ins("test eax, eax");
                                self.ins(&format!("jne {}", label_next));
                            }
                            MatchTest::Float(bits) => {
                                self.ins(&format!("mov rcx, {}", *bits as i64));
                                self.ins("cmp rax, rcx");
                                self.ins(&format!("jne {}", label_next));
                            }
                        }
                    }
                    for (slot, path, bty) in &arm.bindings {
                        self.ins(&format!(
                            "mov rax, QWORD PTR [rbp-{}]",
                            self.slot_offset(*scrut_slot)
                        ));
                        for offset in path {
                            self.ins(&format!("mov rax, QWORD PTR [rax+{}]", (offset + 1) * 8));
                        }
                        if Self::is_float(bty) {
                            self.ins("movq xmm0, rax");
                            self.ins(&format!(
                                "movsd QWORD PTR [rbp-{}], xmm0",
                                self.slot_offset(*slot)
                            ));
                        } else {
                            self.emit_extend(bty);
                            self.ins(&format!(
                                "mov QWORD PTR [rbp-{}], rax",
                                self.slot_offset(*slot)
                            ));
                        }
                    }
                    self.expr(&arm.body);
                    if let Some(flag) = scrut_flag {
                        if Self::is_float(match_ty) {
                            self.ins("movq rax, xmm0");
                        }
                        self.ins("push rax");
                        self.push_depth += 1;
                        self.emit_drops(&[DropInfo {
                            slot: *scrut_slot,
                            flag: *flag,
                            ty: scrut_ty.clone(),
                        }]);
                        self.ins("pop rax");
                        self.push_depth -= 1;
                        if Self::is_float(match_ty) {
                            self.ins("movq xmm0, rax");
                        }
                    }
                    self.ins(&format!("jmp {}", label_end));
                    self.line(&format!("{}:", label_next));
                }
                self.emit_call("dzeck_rt_match_panic");
                self.line(&format!("{}:", label_end));
            }
            IrExpr::Move { slot, flag, ty } => {
                self.ins(&format!(
                    "mov rax, QWORD PTR [rbp-{}]",
                    self.slot_offset(*slot)
                ));
                if let Some(flag) = flag {
                    self.ins(&format!(
                        "mov QWORD PTR [rbp-{}], 0",
                        self.slot_offset(*flag)
                    ));
                }
                let _ = ty;
            }
            IrExpr::Clone { operand, ty } => {
                self.expr(operand);
                if ty.is_heap() {
                    self.ins("mov rdi, rax");
                    let sym = format!("dzeck_clone_{}", mangle_ty(ty));
                    self.emit_call(&sym);
                }
            }
            IrExpr::LocalAddr(slot) => {
                self.ins(&format!("lea rax, [rbp-{}]", self.slot_offset(*slot)));
            }
            IrExpr::Deref { operand, ty } => {
                self.expr(operand);
                self.ins("mov rax, QWORD PTR [rax]");
                if Self::is_float(ty) {
                    self.ins("movq xmm0, rax");
                } else {
                    self.emit_extend(ty);
                }
            }
            IrExpr::AssignDeref { addr, value, ty } => {
                self.expr(addr);
                self.ins("push rax");
                self.push_depth += 1;
                self.expr(value);
                if Self::is_float(ty) {
                    self.emit_float_round(ty);
                    self.ins("movq rcx, xmm0");
                } else {
                    self.emit_extend(ty);
                    self.ins("mov rcx, rax");
                }
                self.ins("pop rax");
                self.push_depth -= 1;
                if ty.is_heap() {
                    self.ins("push rcx");
                    self.ins("push rax");
                    self.push_depth += 2;
                    self.ins("mov rax, QWORD PTR [rax]");
                    self.emit_drop_value(ty);
                    self.ins("pop rax");
                    self.ins("pop rcx");
                    self.push_depth -= 2;
                }
                self.ins("mov QWORD PTR [rax], rcx");
                if Self::is_float(ty) {
                    self.ins("movq xmm0, rcx");
                } else {
                    self.ins("mov rax, rcx");
                }
            }
            IrExpr::FnAddr(symbol) => {
                self.ins(&format!("lea rax, [rip+{}]", symbol));
            }
            IrExpr::Closure {
                symbol,
                captures,
                capture_tys,
            } => {
                for (cap, ty) in captures.iter().zip(capture_tys.iter()) {
                    self.expr(cap);
                    if Self::is_float(ty) {
                        self.ins("movq rax, xmm0");
                    }
                    self.ins("push rax");
                    self.push_depth += 1;
                }
                self.ins(&format!("mov rdi, {}", captures.len() + 2));
                self.emit_call("dzeck_rt_alloc");
                self.ins(&format!("lea rcx, [rip+{}]", symbol));
                self.ins("mov QWORD PTR [rax], rcx");
                self.ins(&format!("mov QWORD PTR [rax+8], {}", captures.len()));
                for i in (0..captures.len()).rev() {
                    self.ins("pop rcx");
                    self.push_depth -= 1;
                    self.ins(&format!("mov QWORD PTR [rax+{}], rcx", (i + 2) * 8));
                }
            }
            IrExpr::CallIndirect {
                callee,
                args,
                arg_tys,
                ret,
            } => {
                let base = self.temp_cursor;
                self.temp_cursor = base + 1;
                self.expr(callee);
                let off = self.temp_offset(base);
                self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
                self.call_indirect(base, args, arg_tys, ret);
                self.temp_cursor = base;
            }
        }
    }

    fn binary(&mut self, op: BinOp, ty: &Ty, lhs_ty: &Ty, rhs_ty: &Ty, lhs: &IrExpr, rhs: &IrExpr) {
        // Logika hubung-singkat.
        if op == BinOp::And || op == BinOp::Or {
            let label_short = self.new_label("logic");
            let label_end = self.new_label("logic_end");
            self.expr(lhs);
            self.ins("test rax, rax");
            if op == BinOp::And {
                self.ins(&format!("je {}", label_short));
            } else {
                self.ins(&format!("jne {}", label_short));
            }
            self.expr(rhs);
            self.ins("test rax, rax");
            self.ins("setne al");
            self.ins("movzx rax, al");
            self.ins(&format!("jmp {}", label_end));
            self.line(&format!("{}:", label_short));
            self.ins(if op == BinOp::And {
                "xor eax, eax"
            } else {
                "mov rax, 1"
            });
            self.line(&format!("{}:", label_end));
            return;
        }

        // Penggabungan string.
        if op == BinOp::Add && *ty == Ty::Str {
            self.expr(lhs);
            if *lhs_ty == Ty::Char {
                self.ins("mov rdi, rax");
                self.emit_call("dzeck_rt_char_to_str");
            }
            self.ins("push rax");
            self.push_depth += 1;
            self.expr(rhs);
            if *rhs_ty == Ty::Char {
                self.ins("mov rdi, rax");
                self.emit_call("dzeck_rt_char_to_str");
            }
            self.ins("mov rsi, rax");
            self.ins("pop rdi");
            self.push_depth -= 1;
            self.emit_call("dzeck_rt_str_concat");
            return;
        }

        // Perbandingan string lewat strcmp.
        if *ty == Ty::Str {
            self.expr(lhs);
            self.ins("push rax");
            self.push_depth += 1;
            self.expr(rhs);
            self.ins("mov rsi, rax");
            self.ins("pop rdi");
            self.push_depth -= 1;
            self.emit_call("strcmp");
            self.ins("cmp eax, 0");
            self.emit_setcc(op, true);
            return;
        }

        // Float.
        if Self::is_float(ty) {
            self.expr(lhs);
            self.ins("sub rsp, 8");
            self.ins("movsd QWORD PTR [rsp], xmm0");
            self.push_depth += 1;
            self.expr(rhs);
            self.ins("movsd xmm1, QWORD PTR [rsp]");
            self.ins("add rsp, 8");
            self.push_depth -= 1;
            match op {
                BinOp::Add => {
                    self.ins("addsd xmm1, xmm0");
                    self.ins("movsd xmm0, xmm1");
                    self.emit_float_round(ty);
                }
                BinOp::Sub => {
                    self.ins("subsd xmm1, xmm0");
                    self.ins("movsd xmm0, xmm1");
                    self.emit_float_round(ty);
                }
                BinOp::Mul => {
                    self.ins("mulsd xmm1, xmm0");
                    self.ins("movsd xmm0, xmm1");
                    self.emit_float_round(ty);
                }
                BinOp::Div => {
                    self.ins("divsd xmm1, xmm0");
                    self.ins("movsd xmm0, xmm1");
                    self.emit_float_round(ty);
                }
                BinOp::Rem => {
                    // fmod(lhs, rhs): xmm0=lhs, xmm1=rhs.
                    self.ins("movsd xmm2, xmm0");
                    self.ins("movsd xmm0, xmm1");
                    self.ins("movsd xmm1, xmm2");
                    self.emit_call("fmod");
                    self.emit_float_round(ty);
                }
                _ => {
                    // ucomisd lhs, rhs
                    self.ins("ucomisd xmm1, xmm0");
                    self.emit_setcc_float(op);
                }
            }
            return;
        }

        // Integer / bool / char.
        self.expr(lhs);
        self.ins("push rax");
        self.push_depth += 1;
        self.expr(rhs);
        self.ins("mov rcx, rax");
        self.ins("pop rax");
        self.push_depth -= 1;
        let signed = match ty {
            Ty::Int(s) => int_info(*s).0,
            _ => true,
        };
        match op {
            BinOp::Add => {
                self.ins("add rax, rcx");
                self.emit_extend(ty);
            }
            BinOp::Sub => {
                self.ins("sub rax, rcx");
                self.emit_extend(ty);
            }
            BinOp::Mul => {
                self.ins("imul rax, rcx");
                self.emit_extend(ty);
            }
            BinOp::Div | BinOp::Rem => {
                self.ins("test rcx, rcx");
                let ok = self.new_label("div_ok");
                self.ins(&format!("jne {}", ok));
                self.emit_call("dzeck_rt_div_zero");
                self.line(&format!("{}:", ok));
                if signed {
                    self.ins("cqo");
                    self.ins("idiv rcx");
                } else {
                    self.ins("xor edx, edx");
                    self.ins("div rcx");
                }
                if op == BinOp::Rem {
                    self.ins("mov rax, rdx");
                }
                self.emit_extend(ty);
            }
            _ => {
                self.ins("cmp rax, rcx");
                self.emit_setcc(op, signed);
            }
        }
    }

    fn emit_setcc(&mut self, op: BinOp, signed: bool) {
        let cc = match (op, signed) {
            (BinOp::Eq, _) => "sete",
            (BinOp::NotEq, _) => "setne",
            (BinOp::Lt, true) => "setl",
            (BinOp::Lt, false) => "setb",
            (BinOp::Gt, true) => "setg",
            (BinOp::Gt, false) => "seta",
            (BinOp::LtEq, true) => "setle",
            (BinOp::LtEq, false) => "setbe",
            (BinOp::GtEq, true) => "setge",
            (BinOp::GtEq, false) => "setae",
            _ => "sete",
        };
        self.ins(&format!("{} al", cc));
        self.ins("movzx rax, al");
    }

    fn emit_setcc_float(&mut self, op: BinOp) {
        // ucomisd menetapkan CF/PF/ZF seperti perbandingan tak
        // bertanda; PF=1 berarti NaN (semua perbandingan salah
        // kecuali !=).
        match op {
            BinOp::Eq => {
                self.ins("sete al");
                self.ins("setnp ah");
                self.ins("and al, ah");
            }
            BinOp::NotEq => {
                self.ins("setne al");
                self.ins("setp ah");
                self.ins("or al, ah");
            }
            BinOp::Lt => {
                self.ins("setb al");
                self.ins("setnp ah");
                self.ins("and al, ah");
            }
            BinOp::LtEq => {
                self.ins("setbe al");
                self.ins("setnp ah");
                self.ins("and al, ah");
            }
            BinOp::Gt => {
                self.ins("seta al");
                self.ins("setnp ah");
                self.ins("and al, ah");
            }
            BinOp::GtEq => {
                self.ins("setae al");
                self.ins("setnp ah");
                self.ins("and al, ah");
            }
            _ => self.ins("xor eax, eax"),
        }
        self.ins("movzx rax, al");
    }

    fn call(&mut self, symbol: &str, args: &[IrExpr], arg_tys: &[Ty], ret: &Ty) {
        self.call_inner(Some(symbol), None, args, arg_tys, ret);
    }

    fn call_indirect(&mut self, callee_temp: usize, args: &[IrExpr], arg_tys: &[Ty], ret: &Ty) {
        self.call_inner(None, Some(callee_temp), args, arg_tys, ret);
    }

    fn call_inner(
        &mut self,
        symbol: Option<&str>,
        callee_temp: Option<usize>,
        args: &[IrExpr],
        arg_tys: &[Ty],
        ret: &Ty,
    ) {
        let symbol = symbol.unwrap_or("");
        // Runtime heap menerima nilai sebagai bit 64-bit di register
        // integer (termasuk float), bukan ABI float System V.
        let bits_runtime = matches!(
            symbol,
            "dzeck_rt_vec_push"
                | "dzeck_rt_vec_set"
                | "dzeck_rt_vec_contains"
                | "dzeck_rt_map_insert"
                | "dzeck_rt_map_get_option"
                | "dzeck_rt_map_contains"
                | "dzeck_rt_map_remove"
                | "dzeck_rt_option_unwrap_or"
        );
        // Nilai argumen disimpan ke slot temporer agar pemanggilan
        // bersarang tidak merusak register argumen. Slot pemanggilan
        // ini dipesan lebih dulu: pemanggilan bersarang di dalam
        // argumen memakai slot sesudahnya (temp_cursor digeser),
        // bukan menimpa argumen yang sudah dievaluasi.
        let base = self.temp_cursor;
        for (i, (arg, ty)) in args.iter().zip(arg_tys.iter()).enumerate() {
            self.temp_cursor = base + args.len();
            self.expr(arg);
            let off = self.temp_offset(base + i);
            if Self::is_float(ty) {
                self.ins(&format!("movsd QWORD PTR [rbp-{}], xmm0", off));
            } else {
                self.emit_extend(ty);
                self.ins(&format!("mov QWORD PTR [rbp-{}], rax", off));
            }
        }
        self.temp_cursor = base;

        // Klasifikasi register ABI System V.
        let mut int_idx = 0usize;
        let mut float_idx = 0usize;
        let mut stack_args: Vec<usize> = Vec::new();
        let mut int_reg_of: Vec<Option<usize>> = vec![None; args.len()];
        let mut float_reg_of: Vec<Option<usize>> = vec![None; args.len()];
        for (i, ty) in arg_tys.iter().enumerate() {
            if Self::is_float(ty) && !bits_runtime {
                if float_idx < 8 {
                    float_reg_of[i] = Some(float_idx);
                    float_idx += 1;
                } else {
                    stack_args.push(i);
                }
            } else if int_idx < 6 {
                int_reg_of[i] = Some(int_idx);
                int_idx += 1;
            } else {
                stack_args.push(i);
            }
        }

        let pad = if (self.push_depth + stack_args.len()) % 2 == 1 {
            8
        } else {
            0
        };
        if pad > 0 {
            self.ins("sub rsp, 8");
        }
        for i in stack_args.iter().rev() {
            self.ins(&format!(
                "push QWORD PTR [rbp-{}]",
                self.temp_offset(base + *i)
            ));
        }
        for (i, ty) in arg_tys.iter().enumerate() {
            let off = self.temp_offset(base + i);
            if let Some(r) = int_reg_of[i] {
                self.ins(&format!("mov {}, QWORD PTR [rbp-{}]", INT_REGS[r], off));
            }
            if let Some(r) = float_reg_of[i] {
                self.ins(&format!("movsd xmm{}, QWORD PTR [rbp-{}]", r, off));
                if *ty == Ty::Float(FloatSuffix::F32) {
                    self.ins(&format!("cvtsd2ss xmm{}, xmm{}", r, r));
                }
            }
        }
        // al = jumlah register float (wajib untuk fungsi variadik C).
        self.ins(&format!("mov eax, {}", float_idx));
        if let Some(temp) = callee_temp {
            self.ins(&format!(
                "mov r11, QWORD PTR [rbp-{}]",
                self.temp_offset(temp)
            ));
            self.ins("call dzeck_rt_call_closure");
        } else {
            self.ins(&format!("call {}@PLT", symbol));
        }
        let cleanup = stack_args.len() * 8 + pad;
        if cleanup > 0 {
            self.ins(&format!("add rsp, {}", cleanup));
        }

        if Self::is_float(ret) {
            if bits_runtime {
                self.ins("movq xmm0, rax");
            } else if *ret == Ty::Float(FloatSuffix::F32) {
                self.ins("cvtss2sd xmm0, xmm0");
            }
        } else {
            self.emit_extend(ret);
        }
    }
}

impl Gen {
    /// Runtime kecil DZECK dalam assembly: print, string, panic.
    /// Memanggil libc (printf/fputs/putchar/malloc/strlen/memcpy/
    /// fwrite/fprintf/exit) mengikuti ABI yang sama.
    fn runtime(&mut self) {
        let asm = r#"
dzeck_rt_print_i64:
    push rbp
    mov rbp, rsp
    mov rsi, rdi
    lea rdi, [rip+.Lfmt_i64]
    xor eax, eax
    call printf@PLT
    leave
    ret
dzeck_rt_print_u64:
    push rbp
    mov rbp, rsp
    mov rsi, rdi
    lea rdi, [rip+.Lfmt_u64]
    xor eax, eax
    call printf@PLT
    leave
    ret
dzeck_rt_print_f64:
    push rbp
    mov rbp, rsp
    lea rdi, [rip+.Lfmt_f64]
    mov eax, 1
    call printf@PLT
    leave
    ret
dzeck_rt_print_str:
    push rbp
    mov rbp, rsp
    mov rax, QWORD PTR [rip+stdout@GOTPCREL]
    mov rsi, QWORD PTR [rax]
    call fputs@PLT
    leave
    ret
dzeck_rt_print_bool:
    push rbp
    mov rbp, rsp
    test rdi, rdi
    je .Lrt_false
    lea rdi, [rip+.Lstr_true]
    jmp .Lrt_bool_go
.Lrt_false:
    lea rdi, [rip+.Lstr_false]
.Lrt_bool_go:
    mov rax, QWORD PTR [rip+stdout@GOTPCREL]
    mov rsi, QWORD PTR [rax]
    call fputs@PLT
    leave
    ret
dzeck_rt_print_newline:
    push rbp
    mov rbp, rsp
    mov edi, 10
    call putchar@PLT
    leave
    ret
dzeck_rt_print_char:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    lea rsi, [rbp-16]
    call dzeck_rt_encode_char
    mov rdx, rax
    lea rdi, [rbp-16]
    mov rsi, 1
    mov rax, QWORD PTR [rip+stdout@GOTPCREL]
    mov rcx, QWORD PTR [rax]
    call fwrite@PLT
    leave
    ret
# rdi=codepoint, rsi=buffer tujuan; hasil rax=panjang byte UTF-8.
dzeck_rt_encode_char:
    mov eax, edi
    cmp eax, 0x80
    jb .Lenc1
    cmp eax, 0x800
    jb .Lenc2
    cmp eax, 0x10000
    jb .Lenc3
    mov ecx, eax
    shr ecx, 18
    or ecx, 0xF0
    mov BYTE PTR [rsi], cl
    mov ecx, eax
    shr ecx, 12
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+1], cl
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+2], cl
    mov ecx, eax
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+3], cl
    mov rax, 4
    ret
.Lenc3:
    mov ecx, eax
    shr ecx, 12
    or ecx, 0xE0
    mov BYTE PTR [rsi], cl
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+1], cl
    mov ecx, eax
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+2], cl
    mov rax, 3
    ret
.Lenc2:
    mov ecx, eax
    shr ecx, 6
    or ecx, 0xC0
    mov BYTE PTR [rsi], cl
    mov ecx, eax
    and ecx, 0x3F
    or ecx, 0x80
    mov BYTE PTR [rsi+1], cl
    mov rax, 2
    ret
.Lenc1:
    mov BYTE PTR [rsi], al
    mov rax, 1
    ret
dzeck_rt_char_to_str:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov ebx, edi
    mov rdi, 8
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov edi, ebx
    mov rsi, rax
    call dzeck_rt_encode_char
    mov BYTE PTR [r12+rax], 0
    mov rax, r12
    pop r12
    pop rbx
    leave
    ret
# rdi=a, rsi=b; hasil rax=string baru a+b (malloc, belum dibebaskan).
dzeck_rt_str_concat:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    mov rbx, rdi
    mov r12, rsi
    call strlen@PLT
    mov r13, rax
    mov rdi, r12
    call strlen@PLT
    mov r14, rax
    lea rdi, [r13+r14+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov rsi, rbx
    mov rdx, r13
    push rax
    sub rsp, 8
    call memcpy@PLT
    add rsp, 8
    pop rax
    lea rdi, [rax+r13]
    mov rsi, r12
    lea rdx, [r14+1]
    push rax
    sub rsp, 8
    call memcpy@PLT
    add rsp, 8
    pop rax
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
# ===== Runtime Fase 4: heap, Vec, Map, String, Option =====
# rdi=jumlah slot; hasil rax=pointer ter-zero (calloc).
dzeck_rt_alloc:
    push rbp
    mov rbp, rsp
    mov rsi, 8
    call calloc@PLT
    test rax, rax
    je dzeck_rt_oom
    leave
    ret
# Vec layout: [data, len, cap]
dzeck_rt_vec_new:
    push rbp
    mov rbp, rsp
    mov rdi, 3
    call dzeck_rt_alloc
    leave
    ret
# rdi=vec, rsi=nilai
dzeck_rt_vec_push:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
    mov rax, QWORD PTR [rbx+8]
    cmp rax, QWORD PTR [rbx+16]
    jb .Lvec_push_ok
    mov rcx, QWORD PTR [rbx+16]
    test rcx, rcx
    jne .Lvec_grow
    mov rcx, 4
    jmp .Lvec_realloc
.Lvec_grow:
    add rcx, rcx
.Lvec_realloc:
    mov QWORD PTR [rbx+16], rcx
    mov rdi, QWORD PTR [rbx]
    lea rsi, [rcx*8]
    call realloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov QWORD PTR [rbx], rax
.Lvec_push_ok:
    mov rax, QWORD PTR [rbx+8]
    mov rcx, QWORD PTR [rbx]
    mov QWORD PTR [rcx+rax*8], r12
    add rax, 1
    mov QWORD PTR [rbx+8], rax
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_vec_len:
    mov rax, QWORD PTR [rdi+8]
    ret
dzeck_rt_vec_is_empty:
    cmp QWORD PTR [rdi+8], 0
    sete al
    movzx rax, al
    ret
# rdi=vec, rsi=indeks; hasil rax=nilai (panic bila di luar batas)
dzeck_rt_vec_get:
    cmp rsi, 0
    jl dzeck_rt_index_panic
    cmp rsi, QWORD PTR [rdi+8]
    jae dzeck_rt_index_panic
    mov rax, QWORD PTR [rdi]
    mov rax, QWORD PTR [rax+rsi*8]
    ret
dzeck_rt_vec_elem_addr:
    push rbp
    mov rbp, rsp
    cmp rsi, 0
    jl dzeck_rt_index_panic
    cmp rsi, QWORD PTR [rdi+8]
    jge dzeck_rt_index_panic
    mov rax, QWORD PTR [rdi]
    lea rax, [rax+rsi*8]
    leave
    ret
dzeck_rt_vec_get_option:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
    mov rdi, 2
    call dzeck_rt_alloc
    cmp r12, 0
    jl .Lvec_get_none
    cmp r12, QWORD PTR [rbx+8]
    jae .Lvec_get_none
    mov QWORD PTR [rax], 1
    mov rcx, QWORD PTR [rbx]
    mov rcx, QWORD PTR [rcx+r12*8]
    mov QWORD PTR [rax+8], rcx
.Lvec_get_none:
    pop r12
    pop rbx
    leave
    ret
# rdi=vec, rsi=indeks, rdx=nilai
dzeck_rt_vec_set:
    cmp rsi, 0
    jl dzeck_rt_index_panic
    cmp rsi, QWORD PTR [rdi+8]
    jae dzeck_rt_index_panic
    mov rax, QWORD PTR [rdi]
    mov QWORD PTR [rax+rsi*8], rdx
    ret
dzeck_rt_vec_pop_option:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rdi
    mov rdi, 2
    call dzeck_rt_alloc
    mov rcx, QWORD PTR [rbx+8]
    test rcx, rcx
    je .Lvec_pop_none
    sub rcx, 1
    mov QWORD PTR [rbx+8], rcx
    mov QWORD PTR [rax], 1
    mov rdx, QWORD PTR [rbx]
    mov rdx, QWORD PTR [rdx+rcx*8]
    mov QWORD PTR [rax+8], rdx
.Lvec_pop_none:
    pop rbx
    leave
    ret
# rdi=vec, rsi=nilai, rdx=jenis (0 bit, 1 string)
dzeck_rt_vec_contains:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    xor r14d, r14d
.Lvec_contains_loop:
    cmp r14, QWORD PTR [rbx+8]
    jae .Lvec_contains_no
    mov rax, QWORD PTR [rbx]
    mov rax, QWORD PTR [rax+r14*8]
    cmp r13, 1
    je .Lvec_contains_str
    cmp rax, r12
    je .Lvec_contains_yes
    jmp .Lvec_contains_next
.Lvec_contains_str:
    mov rdi, rax
    mov rsi, r12
    call strcmp@PLT
    test eax, eax
    je .Lvec_contains_yes
.Lvec_contains_next:
    add r14, 1
    jmp .Lvec_contains_loop
.Lvec_contains_yes:
    mov rax, 1
    jmp .Lvec_contains_done
.Lvec_contains_no:
    xor eax, eax
.Lvec_contains_done:
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
# Map layout: [entries, cap, len, kind]; entri 3 slot [kunci, nilai, terisi]
# rdi=jenis kunci (0 integer, 1 string, 2 float-bit)
dzeck_rt_map_new:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rdi
    mov rdi, 4
    call dzeck_rt_alloc
    mov QWORD PTR [rax+24], rbx
    mov QWORD PTR [rax+8], 16
    push rax
    sub rsp, 8
    mov rdi, 48
    call dzeck_rt_alloc
    add rsp, 8
    pop rcx
    mov QWORD PTR [rcx], rax
    mov rax, rcx
    pop rbx
    leave
    ret
# rdi=map, rsi=kunci; hasil rax=hash
dzeck_rt_map_hash:
    cmp QWORD PTR [rdi+24], 1
    je .Lmap_hash_str
    mov rax, rsi
    mov rcx, 0x9E3779B97F4A7C15
    imul rax, rcx
    shr rax, 32
    ret
.Lmap_hash_str:
    mov rax, 5381
.Lmap_hash_loop:
    movzx rcx, BYTE PTR [rsi]
    test rcx, rcx
    je .Lmap_hash_done
    mov rdx, rax
    shl rax, 5
    add rax, rdx
    add rax, rcx
    add rsi, 1
    jmp .Lmap_hash_loop
.Lmap_hash_done:
    ret
# rdi=map, rsi=kunci; hasil rax=indeks entri (kosong atau cocok)
dzeck_rt_map_slot:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    mov rbx, rdi
    mov r12, rsi
    call dzeck_rt_map_hash
    mov rcx, QWORD PTR [rbx+8]
    sub rcx, 1
    and rax, rcx
    mov r13, rax
.Lmap_slot_loop:
    mov rax, QWORD PTR [rbx]
    lea r14, [r13*8]
    lea r14, [r14+r14*2]
    cmp QWORD PTR [rax+r14+16], 0
    je .Lmap_slot_done
    mov rcx, QWORD PTR [rax+r14]
    cmp QWORD PTR [rbx+24], 1
    je .Lmap_slot_str
    cmp rcx, r12
    je .Lmap_slot_done
    jmp .Lmap_slot_next
.Lmap_slot_str:
    mov rdi, rcx
    mov rsi, r12
    call strcmp@PLT
    test eax, eax
    je .Lmap_slot_done
.Lmap_slot_next:
    add r13, 1
    mov rcx, QWORD PTR [rbx+8]
    sub rcx, 1
    and r13, rcx
    jmp .Lmap_slot_loop
.Lmap_slot_done:
    mov rax, r13
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
# rdi=map; gandakan kapasitas dan hash ulang
dzeck_rt_map_grow:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov rbx, rdi
    mov r12, QWORD PTR [rbx]
    mov r13, QWORD PTR [rbx+8]
    lea rax, [r13*2]
    mov QWORD PTR [rbx+8], rax
    lea rdi, [rax*2]
    add rdi, rax
    call dzeck_rt_alloc
    mov QWORD PTR [rbx], rax
    mov QWORD PTR [rbx+16], 0
    xor r14d, r14d
.Lmap_grow_loop:
    cmp r14, r13
    jae .Lmap_grow_done
    lea rax, [r14*8]
    lea r15, [rax+rax*2]
    cmp QWORD PTR [r12+r15+16], 0
    je .Lmap_grow_next
    mov rdi, rbx
    mov rsi, QWORD PTR [r12+r15]
    mov rdx, QWORD PTR [r12+r15+8]
    call dzeck_rt_map_insert
.Lmap_grow_next:
    add r14, 1
    jmp .Lmap_grow_loop
.Lmap_grow_done:
    mov rdi, r12
    call free@PLT
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
# rdi=map, rsi=kunci, rdx=nilai
dzeck_rt_map_insert:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov rax, QWORD PTR [rbx+16]
    lea rax, [rax+rax*2]
    mov rcx, QWORD PTR [rbx+8]
    lea rcx, [rcx+rcx]
    cmp rax, rcx
    jb .Lmap_insert_ok
    mov rdi, rbx
    call dzeck_rt_map_grow
.Lmap_insert_ok:
    mov rdi, rbx
    mov rsi, r12
    call dzeck_rt_map_slot
    mov rcx, QWORD PTR [rbx]
    lea rdx, [rax*8]
    lea rdx, [rdx+rdx*2]
    cmp QWORD PTR [rcx+rdx+16], 0
    jne .Lmap_insert_set
    mov QWORD PTR [rcx+rdx], r12
    mov QWORD PTR [rcx+rdx+16], 1
    mov rax, QWORD PTR [rbx+16]
    add rax, 1
    mov QWORD PTR [rbx+16], rax
.Lmap_insert_set:
    mov QWORD PTR [rcx+rdx+8], r13
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_map_get_option:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov rdi, 2
    call dzeck_rt_alloc
    mov r13, rax
    mov rdi, rbx
    mov rsi, r12
    call dzeck_rt_map_slot
    mov rcx, QWORD PTR [rbx]
    lea rdx, [rax*8]
    lea rdx, [rdx+rdx*2]
    cmp QWORD PTR [rcx+rdx+16], 0
    je .Lmap_get_none
    mov QWORD PTR [r13], 1
    mov rax, QWORD PTR [rcx+rdx+8]
    mov QWORD PTR [r13+8], rax
.Lmap_get_none:
    mov rax, r13
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_map_contains:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rdi
    call dzeck_rt_map_slot
    mov rcx, QWORD PTR [rbx]
    lea rdx, [rax*8]
    lea rdx, [rdx+rdx*2]
    cmp QWORD PTR [rcx+rdx+16], 0
    setne al
    movzx rax, al
    pop rbx
    leave
    ret
# remove: tandai kosong lalu bangun ulang tabel agar rantai probe utuh
dzeck_rt_map_remove:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    mov rbx, rdi
    mov r12, rsi
    call dzeck_rt_map_slot
    mov rcx, QWORD PTR [rbx]
    lea rdx, [rax*8]
    lea rdx, [rdx+rdx*2]
    cmp QWORD PTR [rcx+rdx+16], 0
    je .Lmap_remove_no
    mov QWORD PTR [rcx+rdx+16], 0
    mov rax, QWORD PTR [rbx+16]
    sub rax, 1
    mov QWORD PTR [rbx+16], rax
    # hash ulang semua entri tersisa ke tabel baru ukuran sama
    mov r13, QWORD PTR [rbx]
    mov r14, QWORD PTR [rbx+8]
    lea rdi, [r14*2]
    add rdi, r14
    call dzeck_rt_alloc
    mov QWORD PTR [rbx], rax
    mov QWORD PTR [rbx+16], 0
    xor r12d, r12d
.Lmap_remove_loop:
    cmp r12, r14
    jae .Lmap_remove_done
    lea rax, [r12*8]
    lea rax, [rax+rax*2]
    cmp QWORD PTR [r13+rax+16], 0
    je .Lmap_remove_next
    mov rdi, rbx
    mov rsi, QWORD PTR [r13+rax]
    mov rdx, QWORD PTR [r13+rax+8]
    push rax
    sub rsp, 8
    call dzeck_rt_map_insert
    add rsp, 8
    pop rax
.Lmap_remove_next:
    add r12, 1
    jmp .Lmap_remove_loop
.Lmap_remove_done:
    mov rdi, r13
    call free@PLT
    mov rax, 1
    jmp .Lmap_remove_out
.Lmap_remove_no:
    xor eax, eax
.Lmap_remove_out:
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_map_len:
    mov rax, QWORD PTR [rdi+16]
    ret
dzeck_rt_map_is_empty:
    cmp QWORD PTR [rdi+16], 0
    sete al
    movzx rax, al
    ret
dzeck_rt_option_is_some:
    cmp QWORD PTR [rdi], 0
    setne al
    movzx rax, al
    ret
dzeck_rt_option_is_none:
    cmp QWORD PTR [rdi], 0
    sete al
    movzx rax, al
    ret
# rdi=option, rsi=default
dzeck_rt_option_unwrap_or:
    cmp QWORD PTR [rdi], 0
    je .Lopt_default
    mov rax, QWORD PTR [rdi+8]
    ret
.Lopt_default:
    mov rax, rsi
    ret
dzeck_rt_str_len:
    push rbp
    mov rbp, rsp
    call strlen@PLT
    leave
    ret
dzeck_rt_str_is_empty:
    cmp BYTE PTR [rdi], 0
    sete al
    movzx rax, al
    ret
dzeck_rt_str_contains:
    push rbp
    mov rbp, rsp
    call strstr@PLT
    test rax, rax
    setne al
    movzx rax, al
    leave
    ret
dzeck_rt_str_starts_with:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
    mov rdi, rsi
    call strlen@PLT
    mov rdx, rax
    mov rdi, rbx
    mov rsi, r12
    call strncmp@PLT
    test eax, eax
    sete al
    movzx rax, al
    pop r12
    pop rbx
    leave
    ret
# panjang dalam karakter Unicode (byte bukan lanjutan 10xxxxxx)
dzeck_rt_str_len_chars:
    xor eax, eax
    xor ecx, ecx
.Lstr_len_loop:
    movzx rdx, BYTE PTR [rdi+rcx]
    test rdx, rdx
    je .Lstr_len_done
    mov r8, rdx
    and r8, 0xC0
    cmp r8, 0x80
    je .Lstr_len_next
    add rax, 1
.Lstr_len_next:
    add rcx, 1
    jmp .Lstr_len_loop
.Lstr_len_done:
    ret
# rdi=string, rsi=indeks karakter; hasil rax=codepoint
dzeck_rt_str_char_at:
    xor ecx, ecx
    xor r8d, r8d
.Lchar_at_loop:
    movzx rax, BYTE PTR [rdi+rcx]
    test rax, rax
    je dzeck_rt_index_panic
    mov rdx, rax
    and rdx, 0xC0
    cmp rdx, 0x80
    je .Lchar_at_next
    cmp r8, rsi
    je .Lchar_at_decode
    add r8, 1
.Lchar_at_next:
    add rcx, 1
    jmp .Lchar_at_loop
.Lchar_at_decode:
    cmp rax, 0x80
    jb .Lchar_done
    cmp rax, 0xE0
    jb .Lchar_2
    cmp rax, 0xF0
    jb .Lchar_3
    and rax, 0x07
    shl rax, 18
    movzx rdx, BYTE PTR [rdi+rcx+1]
    and rdx, 0x3F
    shl rdx, 12
    or rax, rdx
    movzx rdx, BYTE PTR [rdi+rcx+2]
    and rdx, 0x3F
    shl rdx, 6
    or rax, rdx
    movzx rdx, BYTE PTR [rdi+rcx+3]
    and rdx, 0x3F
    or rax, rdx
    ret
.Lchar_3:
    and rax, 0x0F
    shl rax, 12
    movzx rdx, BYTE PTR [rdi+rcx+1]
    and rdx, 0x3F
    shl rdx, 6
    or rax, rdx
    movzx rdx, BYTE PTR [rdi+rcx+2]
    and rdx, 0x3F
    or rax, rdx
    ret
.Lchar_2:
    and rax, 0x1F
    shl rax, 6
    movzx rdx, BYTE PTR [rdi+rcx+1]
    and rdx, 0x3F
    or rax, rdx
    ret
.Lchar_done:
    ret
dzeck_rt_index_panic:
    push rbp
    mov rbp, rsp
    mov rax, QWORD PTR [rip+stderr@GOTPCREL]
    mov rdi, QWORD PTR [rax]
    lea rsi, [rip+.Lmsg_index]
    xor eax, eax
    call fprintf@PLT
    mov edi, 101
    call exit@PLT
dzeck_rt_match_panic:
    push rbp
    mov rbp, rsp
    mov rax, QWORD PTR [rip+stderr@GOTPCREL]
    mov rdi, QWORD PTR [rax]
    lea rsi, [rip+.Lmsg_match]
    xor eax, eax
    call fprintf@PLT
    mov edi, 101
    call exit@PLT
dzeck_rt_div_zero:
    push rbp
    mov rbp, rsp
    mov rax, QWORD PTR [rip+stderr@GOTPCREL]
    mov rdi, QWORD PTR [rax]
    lea rsi, [rip+.Lmsg_div0]
    xor eax, eax
    call fprintf@PLT
    mov edi, 101
    call exit@PLT
dzeck_rt_oom:
    mov rax, QWORD PTR [rip+stderr@GOTPCREL]
    mov rdi, QWORD PTR [rax]
    lea rsi, [rip+.Lmsg_oom]
    xor eax, eax
    call fprintf@PLT
    mov edi, 101
    call exit@PLT
# ===== Runtime Fase 5: stdlib inti, berkas, argumen CLI =====
dzeck_rt_option_none:
    push rbp
    mov rbp, rsp
    mov rdi, 2
    call dzeck_rt_alloc
    leave
    ret
dzeck_rt_option_some:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    mov rdi, 2
    call dzeck_rt_alloc
    mov QWORD PTR [rax], 1
    mov QWORD PTR [rax+8], rbx
    add rsp, 8
    pop rbx
    leave
    ret
dzeck_rt_std_args:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    call dzeck_rt_vec_new
    mov rbx, rax
    xor r12d, r12d
.Largs_loop:
    cmp r12, QWORD PTR [rip+dzeck_argc]
    jge .Largs_done
    mov rax, QWORD PTR [rip+dzeck_argv]
    mov rdi, QWORD PTR [rax+r12*8]
    call strdup@PLT
    mov rsi, rax
    mov rdi, rbx
    call dzeck_rt_vec_push
    add r12, 1
    jmp .Largs_loop
.Largs_done:
    mov rax, rbx
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_std_read_file:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    lea rsi, [rip+.Lmode_rb]
    call fopen@PLT
    test rax, rax
    jne .Lread_open
    call dzeck_rt_option_none
    jmp .Lread_done
.Lread_open:
    mov rbx, rax
    mov rdi, rbx
    xor esi, esi
    mov edx, 2
    call fseek@PLT
    mov rdi, rbx
    call ftell@PLT
    mov r12, rax
    cmp r12, 0
    jge .Lread_size
    xor r12d, r12d
.Lread_size:
    mov rdi, rbx
    call rewind@PLT
    lea rdi, [r12+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r13, rax
    mov rdi, r13
    mov esi, 1
    mov rdx, r12
    mov rcx, rbx
    call fread@PLT
    mov BYTE PTR [r13+rax], 0
    mov rdi, rbx
    call fclose@PLT
    mov rdi, r13
    call dzeck_rt_option_some
.Lread_done:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
# rdi=path rsi=isi rdx=mode; hasil bool
dzeck_rt_write_mode:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov r12, rsi
    mov rsi, rdx
    call fopen@PLT
    test rax, rax
    jne .Lwrite_open
    xor eax, eax
    jmp .Lwrite_done
.Lwrite_open:
    mov rbx, rax
    mov rdi, r12
    call strlen@PLT
    mov r13, rax
    mov rdi, r12
    mov esi, 1
    mov rdx, r13
    mov rcx, rbx
    call fwrite@PLT
    mov rdi, rbx
    call fclose@PLT
    mov rax, 1
.Lwrite_done:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_std_write_file:
    lea rdx, [rip+.Lmode_wb]
    jmp dzeck_rt_write_mode
dzeck_rt_std_append_file:
    lea rdx, [rip+.Lmode_ab]
    jmp dzeck_rt_write_mode
dzeck_rt_std_file_exists:
    push rbp
    mov rbp, rsp
    xor esi, esi
    call access@PLT
    test eax, eax
    sete al
    movzx rax, al
    leave
    ret
dzeck_rt_std_read_line:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 24
    mov QWORD PTR [rbp-32], 0
    mov QWORD PTR [rbp-40], 0
    lea rdi, [rbp-32]
    lea rsi, [rbp-40]
    mov rax, QWORD PTR [rip+stdin@GOTPCREL]
    mov rdx, QWORD PTR [rax]
    call getline@PLT
    cmp rax, 0
    jge .Lline_ok
    mov rdi, QWORD PTR [rbp-32]
    call free@PLT
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
    jmp .Lline_done
.Lline_ok:
    mov rbx, QWORD PTR [rbp-32]
    mov r12, rax
.Lline_strip:
    cmp r12, 0
    je .Lline_term
    movzx eax, BYTE PTR [rbx+r12-1]
    cmp al, 10
    je .Lline_cut
    cmp al, 13
    jne .Lline_term
.Lline_cut:
    sub r12, 1
    jmp .Lline_strip
.Lline_term:
    mov BYTE PTR [rbx+r12], 0
    mov rax, rbx
.Lline_done:
    add rsp, 24
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_std_parse_i64:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 24
    mov rbx, rdi
    lea rsi, [rbp-32]
    mov edx, 10
    call strtoll@PLT
    mov r12, rax
    mov rax, QWORD PTR [rbp-32]
    cmp rax, rbx
    je .Lparse_i_none
    cmp BYTE PTR [rax], 0
    jne .Lparse_i_none
    mov rdi, r12
    call dzeck_rt_option_some
    jmp .Lparse_i_done
.Lparse_i_none:
    call dzeck_rt_option_none
.Lparse_i_done:
    add rsp, 24
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_std_parse_f64:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 24
    mov rbx, rdi
    lea rsi, [rbp-32]
    call strtod@PLT
    movq r12, xmm0
    mov rax, QWORD PTR [rbp-32]
    cmp rax, rbx
    je .Lparse_f_none
    cmp BYTE PTR [rax], 0
    jne .Lparse_f_none
    mov rdi, r12
    call dzeck_rt_option_some
    jmp .Lparse_f_done
.Lparse_f_none:
    call dzeck_rt_option_none
.Lparse_f_done:
    add rsp, 24
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_std_env_var:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    call getenv@PLT
    test rax, rax
    je .Lenv_none
    mov rdi, rax
    call strdup@PLT
    mov rdi, rax
    call dzeck_rt_option_some
    jmp .Lenv_done
.Lenv_none:
    call dzeck_rt_option_none
.Lenv_done:
    add rsp, 8
    pop rbx
    leave
    ret
dzeck_rt_to_string_i64:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    mov edi, 32
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov esi, 32
    lea rdx, [rip+.Lfmt_i64]
    mov rcx, rbx
    push rax
    sub rsp, 8
    xor eax, eax
    call snprintf@PLT
    add rsp, 8
    pop rax
    add rsp, 8
    pop rbx
    leave
    ret
dzeck_rt_to_string_u64:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    mov edi, 32
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov esi, 32
    lea rdx, [rip+.Lfmt_u64]
    mov rcx, rbx
    push rax
    sub rsp, 8
    xor eax, eax
    call snprintf@PLT
    add rsp, 8
    pop rax
    add rsp, 8
    pop rbx
    leave
    ret
dzeck_rt_to_string_f64:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    movq rbx, xmm0
    mov edi, 64
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov esi, 64
    lea rdx, [rip+.Lfmt_f64]
    movq xmm0, rbx
    push rax
    sub rsp, 8
    mov eax, 1
    call snprintf@PLT
    add rsp, 8
    pop rax
    add rsp, 8
    pop rbx
    leave
    ret
dzeck_rt_to_string_bool:
    test rdi, rdi
    je .Lbool_false
    lea rdi, [rip+.Lstr_true]
    jmp strdup@PLT
.Lbool_false:
    lea rdi, [rip+.Lstr_false]
    jmp strdup@PLT
dzeck_rt_to_string_str:
    jmp strdup@PLT
dzeck_rt_std_chars:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    call dzeck_rt_vec_new
    mov r12, rax
.Lchars_loop:
    cmp BYTE PTR [rbx], 0
    je .Lchars_done
    mov rdi, rbx
    call dzeck_rt_decode_char
    add rbx, rdx
    mov rsi, rax
    mov rdi, r12
    call dzeck_rt_vec_push
    jmp .Lchars_loop
.Lchars_done:
    mov rax, r12
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
# rdi=ptr UTF-8; hasil rax=codepoint, rdx=jumlah byte
dzeck_rt_decode_char:
    movzx eax, BYTE PTR [rdi]
    cmp al, 0x80
    jb .Ldec_1
    cmp al, 0xE0
    jb .Ldec_2
    cmp al, 0xF0
    jb .Ldec_3
    and eax, 7
    shl eax, 18
    movzx edx, BYTE PTR [rdi+1]
    and edx, 0x3F
    shl edx, 12
    or eax, edx
    movzx edx, BYTE PTR [rdi+2]
    and edx, 0x3F
    shl edx, 6
    or eax, edx
    movzx edx, BYTE PTR [rdi+3]
    and edx, 0x3F
    or eax, edx
    mov edx, 4
    ret
.Ldec_3:
    and eax, 15
    shl eax, 12
    movzx edx, BYTE PTR [rdi+1]
    and edx, 0x3F
    shl edx, 6
    or eax, edx
    movzx edx, BYTE PTR [rdi+2]
    and edx, 0x3F
    or eax, edx
    mov edx, 3
    ret
.Ldec_2:
    and eax, 31
    shl eax, 6
    movzx edx, BYTE PTR [rdi+1]
    and edx, 0x3F
    or eax, edx
    mov edx, 2
    ret
.Ldec_1:
    mov edx, 1
    ret
dzeck_rt_str_eq:
    push rbp
    mov rbp, rsp
    call strcmp@PLT
    test eax, eax
    sete al
    movzx rax, al
    leave
    ret
dzeck_rt_std_exit:
    jmp exit@PLT
# rdi=Vec<String> rsi=pemisah; hasil String baru
dzeck_rt_std_join:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rdi, r12
    call strlen@PLT
    mov r13, rax
    xor r14d, r14d
    xor r15d, r15d
.Ljoin_len:
    cmp r15, QWORD PTR [rbx+8]
    jge .Ljoin_alloc
    mov rax, QWORD PTR [rbx]
    mov rdi, QWORD PTR [rax+r15*8]
    call strlen@PLT
    add r14, rax
    add r14, r13
    add r15, 1
    jmp .Ljoin_len
.Ljoin_alloc:
    lea rdi, [r14+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r14, rax
    mov BYTE PTR [r14], 0
    xor r15d, r15d
.Ljoin_loop:
    cmp r15, QWORD PTR [rbx+8]
    jge .Ljoin_done
    test r15, r15
    je .Ljoin_item
    mov rdi, r14
    mov rsi, r12
    call strcat@PLT
.Ljoin_item:
    mov rax, QWORD PTR [rbx]
    mov rsi, QWORD PTR [rax+r15*8]
    mov rdi, r14
    call strcat@PLT
    add r15, 1
    jmp .Ljoin_loop
.Ljoin_done:
    mov rax, r14
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# ===== Fase 8: jembatan runtime + format data =====
# run_command(cmd) -> String: jalankan perintah, tangkap stdout.
dzeck_rt_std_run_command:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8
    lea rsi, [rip+.Lmode_r]
    call popen@PLT
    test rax, rax
    je .Lrc_empty
    mov rbx, rax
    mov rdi, 4096
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov r13, 4096
    xor r14d, r14d
.Lrc_loop:
    mov rax, r13
    sub rax, r14
    cmp rax, 1024
    jg .Lrc_read
    shl r13, 1
    mov rdi, r12
    mov rsi, r13
    call realloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
.Lrc_read:
    lea rdi, [r12+r14]
    mov rsi, 1
    mov rdx, r13
    sub rdx, r14
    sub rdx, 1
    mov rcx, rbx
    call fread@PLT
    test rax, rax
    je .Lrc_done
    add r14, rax
    jmp .Lrc_loop
.Lrc_done:
    mov BYTE PTR [r12+r14], 0
    mov rdi, rbx
    call pclose@PLT
    mov rax, r12
    jmp .Lrc_ret
.Lrc_empty:
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
.Lrc_ret:
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# python_eval(kode) -> String: evaluasi ekspresi Python lewat
# libpython (dlopen, tanpa tautan keras), hasil sebagai string.
dzeck_rt_std_python_eval:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 72
    mov QWORD PTR [rbp-48], rdi
    lea rdi, [rip+.Llibpython1]
    mov rsi, 1
    call dlopen@PLT
    test rax, rax
    jne .Lpy_lib
    lea rdi, [rip+.Llibpython2]
    mov rsi, 1
    call dlopen@PLT
    test rax, rax
    jne .Lpy_lib
    lea rdi, [rip+.Llibpython3]
    mov rsi, 1
    call dlopen@PLT
    test rax, rax
    je .Lpy_empty
.Lpy_lib:
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_init]
    call dlsym@PLT
    mov QWORD PTR [rbp-56], rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_run_string]
    call dlsym@PLT
    mov QWORD PTR [rbp-64], rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_add_module]
    call dlsym@PLT
    mov QWORD PTR [rbp-72], rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_module_dict]
    call dlsym@PLT
    mov QWORD PTR [rbp-80], rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_obj_str]
    call dlsym@PLT
    mov QWORD PTR [rbp-88], rax
    mov rdi, rbx
    lea rsi, [rip+.Lpy_unicode_utf8]
    call dlsym@PLT
    mov QWORD PTR [rbp-96], rax
    mov rax, QWORD PTR [rbp-56]
    test rax, rax
    je .Lpy_empty
    call rax
    lea rdi, [rip+.Lpy_main]
    mov rax, QWORD PTR [rbp-72]
    call rax
    mov rdi, rax
    mov rax, QWORD PTR [rbp-80]
    call rax
    mov r12, rax
    mov rdi, QWORD PTR [rbp-48]
    mov rsi, 258
    mov rdx, r12
    mov rcx, r12
    mov rax, QWORD PTR [rbp-64]
    call rax
    test rax, rax
    je .Lpy_empty
    mov rdi, rax
    mov rax, QWORD PTR [rbp-88]
    call rax
    test rax, rax
    je .Lpy_empty
    mov rdi, rax
    mov rax, QWORD PTR [rbp-96]
    call rax
    test rax, rax
    je .Lpy_empty
    mov rdi, rax
    call strdup@PLT
    jmp .Lpy_ret
.Lpy_empty:
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
.Lpy_ret:
    add rsp, 72
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# js_eval(kode) -> String: evaluasi lewat Node.js, tangkap stdout.
dzeck_rt_std_js_eval:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    mov rbx, rdi
    call strlen@PLT
    lea rdi, [rax+64]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov rdi, rax
    lea rsi, [rip+.Lnode_cmd]
    call strcpy@PLT
    mov rdi, r12
    mov rsi, rbx
    call strcat@PLT
    mov rdi, r12
    lea rsi, [rip+.Lnode_end]
    call strcat@PLT
    mov rdi, r12
    call dzeck_rt_std_run_command
    mov rbx, rax
    mov rdi, r12
    call free@PLT
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret

# json_get(json, kunci) -> String: nilai string/angka/bool untuk
# kunci tingkat mana pun (pencarian sederhana), "" bila tidak ada.
dzeck_rt_std_json_get:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rdi, r12
    call strlen@PLT
    lea rdi, [rax+4]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r13, rax
    mov BYTE PTR [r13], 34
    lea rdi, [r13+1]
    mov rsi, r12
    call strcpy@PLT
    mov rdi, r13
    call strlen@PLT
    mov BYTE PTR [r13+rax], 34
    mov BYTE PTR [r13+rax+1], 0
    mov rdi, rbx
    mov rsi, r13
    call strstr@PLT
    mov r14, rax
    mov rdi, r13
    call free@PLT
    test r14, r14
    je .Ljg_empty
    mov rdi, r14
    mov rsi, 58
    call strchr@PLT
    test rax, rax
    je .Ljg_empty
    lea r14, [rax+1]
.Ljg_skip:
    cmp BYTE PTR [r14], 32
    je .Ljg_skip1
    cmp BYTE PTR [r14], 9
    je .Ljg_skip1
    jmp .Ljg_val
.Ljg_skip1:
    add r14, 1
    jmp .Ljg_skip
.Ljg_val:
    cmp BYTE PTR [r14], 34
    je .Ljg_str
    mov r15, r14
.Ljg_num:
    movzx eax, BYTE PTR [r15]
    cmp al, 44
    je .Ljg_copy
    cmp al, 125
    je .Ljg_copy
    cmp al, 93
    je .Ljg_copy
    cmp al, 32
    je .Ljg_copy
    cmp al, 10
    je .Ljg_copy
    test al, al
    je .Ljg_copy
    add r15, 1
    jmp .Ljg_num
.Ljg_str:
    add r14, 1
    mov r15, r14
.Ljg_str_loop:
    movzx eax, BYTE PTR [r15]
    test al, al
    je .Ljg_copy
    cmp al, 92
    je .Ljg_str_esc
    cmp al, 34
    je .Ljg_copy
    add r15, 1
    jmp .Ljg_str_loop
.Ljg_str_esc:
    add r15, 2
    jmp .Ljg_str_loop
.Ljg_copy:
    mov rax, r15
    sub rax, r14
    mov r13, rax
    lea rdi, [rax+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov rsi, r14
    mov rdx, r13
    mov rbx, rax
    call memcpy@PLT
    mov BYTE PTR [rbx+r13], 0
    mov rax, rbx
    jmp .Ljg_ret
.Ljg_empty:
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
.Ljg_ret:
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# json_escape(s) -> String
dzeck_rt_std_json_escape:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    call strlen@PLT
    lea rdi, [rax*2+2]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    xor r13d, r13d
    xor ecx, ecx
.Lje_loop:
    movzx eax, BYTE PTR [rbx+rcx]
    test al, al
    je .Lje_done
    cmp al, 34
    je .Lje_esc
    cmp al, 92
    je .Lje_esc
    cmp al, 10
    je .Lje_nl
    mov BYTE PTR [r12+r13], al
    add r13, 1
    add rcx, 1
    jmp .Lje_loop
.Lje_esc:
    mov BYTE PTR [r12+r13], 92
    mov BYTE PTR [r12+r13+1], al
    add r13, 2
    add rcx, 1
    jmp .Lje_loop
.Lje_nl:
    mov BYTE PTR [r12+r13], 92
    mov BYTE PTR [r12+r13+1], 110
    add r13, 2
    add rcx, 1
    jmp .Lje_loop
.Lje_done:
    mov BYTE PTR [r12+r13], 0
    mov rax, r12
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

# csv_field(baris, indeks) -> String
dzeck_rt_std_csv_field:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    xor r13d, r13d
    mov r14, rbx
.Lcf_find:
    cmp r13, r12
    je .Lcf_start
.Lcf_scan:
    movzx eax, BYTE PTR [r14]
    test al, al
    je .Lcf_empty
    cmp al, 44
    je .Lcf_next
    add r14, 1
    jmp .Lcf_scan
.Lcf_next:
    add r14, 1
    add r13, 1
    jmp .Lcf_find
.Lcf_start:
    cmp BYTE PTR [r14], 34
    jne .Lcf_plain
    add r14, 1
    mov r15, r14
.Lcf_quoted:
    movzx eax, BYTE PTR [r15]
    test al, al
    je .Lcf_copy
    cmp al, 34
    je .Lcf_copy
    add r15, 1
    jmp .Lcf_quoted
.Lcf_plain:
    mov r15, r14
.Lcf_plain_loop:
    movzx eax, BYTE PTR [r15]
    test al, al
    je .Lcf_copy
    cmp al, 44
    je .Lcf_copy
    cmp al, 10
    je .Lcf_copy
    cmp al, 13
    je .Lcf_copy
    add r15, 1
    jmp .Lcf_plain_loop
.Lcf_copy:
    mov rax, r15
    sub rax, r14
    mov r13, rax
    lea rdi, [rax+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov rsi, r14
    mov rdx, r13
    mov rbx, rax
    call memcpy@PLT
    mov BYTE PTR [rbx+r13], 0
    mov rax, rbx
    jmp .Lcf_ret
.Lcf_empty:
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
.Lcf_ret:
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# csv_count(baris) -> i64
dzeck_rt_std_csv_count:
    xor eax, eax
    cmp BYTE PTR [rdi], 0
    je .Lcc_ret
    mov rax, 1
    xor ecx, ecx
.Lcc_loop:
    movzx edx, BYTE PTR [rdi+rcx]
    test dl, dl
    je .Lcc_ret
    cmp dl, 44
    jne .Lcc_next
    add rax, 1
.Lcc_next:
    add rcx, 1
    jmp .Lcc_loop
.Lcc_ret:
    ret

# split(s, pemisah) -> Vec<String>
dzeck_rt_std_split:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 24
    mov rbx, rdi
    mov r12, rsi
    mov rdi, r12
    call strlen@PLT
    mov r13, rax
    call dzeck_rt_vec_new
    mov r14, rax
    mov r15, rbx
.Lsp_loop:
    mov rdi, r15
    mov rsi, r12
    call strstr@PLT
    test rax, rax
    je .Lsp_last
    mov rbx, rax
    sub rax, r15
    mov QWORD PTR [rbp-48], rax
    lea rdi, [rax+1]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rdi, rax
    mov rsi, r15
    mov rdx, QWORD PTR [rbp-48]
    mov QWORD PTR [rbp-56], rax
    call memcpy@PLT
    mov rax, QWORD PTR [rbp-56]
    mov rcx, QWORD PTR [rbp-48]
    mov BYTE PTR [rax+rcx], 0
    mov rdi, r14
    mov rsi, rax
    call dzeck_rt_vec_push
    lea r15, [rbx+r13]
    jmp .Lsp_loop
.Lsp_last:
    mov rdi, r15
    call strdup@PLT
    mov rdi, r14
    mov rsi, rax
    call dzeck_rt_vec_push
    mov rax, r14
    add rsp, 24
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret

# trim/upper/lower(s) -> String
dzeck_rt_std_trim:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
.Ltr_skip:
    cmp BYTE PTR [rdi], 32
    je .Ltr_skip1
    cmp BYTE PTR [rdi], 9
    je .Ltr_skip1
    cmp BYTE PTR [rdi], 10
    je .Ltr_skip1
    cmp BYTE PTR [rdi], 13
    je .Ltr_skip1
    jmp .Ltr_dup
.Ltr_skip1:
    add rdi, 1
    jmp .Ltr_skip
.Ltr_dup:
    call strdup@PLT
    mov rbx, rax
    mov rdi, rax
    call strlen@PLT
.Ltr_cut:
    test rax, rax
    je .Ltr_done
    movzx ecx, BYTE PTR [rbx+rax-1]
    cmp cl, 32
    je .Ltr_cut1
    cmp cl, 9
    je .Ltr_cut1
    cmp cl, 10
    je .Ltr_cut1
    cmp cl, 13
    je .Ltr_cut1
    jmp .Ltr_done
.Ltr_cut1:
    sub rax, 1
    mov BYTE PTR [rbx+rax], 0
    jmp .Ltr_cut
.Ltr_done:
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret

dzeck_rt_std_upper:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    call strdup@PLT
    mov rbx, rax
    xor r12d, r12d
.Lup_loop:
    movzx edi, BYTE PTR [rbx+r12]
    test dil, dil
    je .Lup_done
    call toupper@PLT
    mov BYTE PTR [rbx+r12], al
    add r12, 1
    jmp .Lup_loop
.Lup_done:
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret

dzeck_rt_std_lower:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    call strdup@PLT
    mov rbx, rax
    xor r12d, r12d
.Llo_loop:
    movzx edi, BYTE PTR [rbx+r12]
    test dil, dil
    je .Llo_done
    call tolower@PLT
    mov BYTE PTR [rbx+r12], al
    add r12, 1
    jmp .Llo_loop
.Llo_done:
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret


# runtime_available(nama) -> bool: perintah ada di PATH?
dzeck_rt_std_runtime_available:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    mov rbx, rdi
    call strlen@PLT
    lea rdi, [rax+32]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov rdi, rax
    lea rsi, [rip+.Lcmd_v]
    call strcpy@PLT
    mov rdi, r12
    mov rsi, rbx
    call strcat@PLT
    mov rdi, r12
    call dzeck_rt_std_run_command
    mov rbx, rax
    mov rdi, r12
    call free@PLT
    cmp BYTE PTR [rbx], 0
    je .Lra_no
    mov rdi, rbx
    call free@PLT
    mov rax, 1
    jmp .Lra_ret
.Lra_no:
    mov rdi, rbx
    call free@PLT
    xor eax, eax
.Lra_ret:
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret


dzeck_rt_std_java_eval:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    mov rbx, rdi
    call strlen@PLT
    lea rdi, [rax+128]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov rdi, rax
    lea rsi, [rip+.Ljava_cmd]
    call strcpy@PLT
    mov rdi, r12
    mov rsi, rbx
    call strcat@PLT
    mov rdi, r12
    lea rsi, [rip+.Ljava_end]
    call strcat@PLT
    mov rdi, r12
    call dzeck_rt_std_run_command
    mov rbx, rax
    mov rdi, r12
    call free@PLT
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret

dzeck_rt_std_dotnet_eval:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 16
    mov rbx, rdi
    call strlen@PLT
    lea rdi, [rax+128]
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    mov rdi, rax
    lea rsi, [rip+.Ldotnet_cmd]
    call strcpy@PLT
    mov rdi, r12
    mov rsi, rbx
    call strcat@PLT
    mov rdi, r12
    lea rsi, [rip+.Ldotnet_end]
    call strcat@PLT
    mov rdi, r12
    call dzeck_rt_std_run_command
    mov rbx, rax
    mov rdi, r12
    call free@PLT
    mov rax, rbx
    add rsp, 16
    pop r12
    pop rbx
    leave
    ret


# ===== Fase 10: concurrency =====
dzeck_rt_thread_trampoline:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    mov rdi, QWORD PTR [rbx+8]
    mov rax, QWORD PTR [rbx]
    call rax
    mov QWORD PTR [rbx+16], rax
    xor eax, eax
    add rsp, 8
    pop rbx
    leave
    ret


# http_response(status, content_type, body) -> String respons HTTP lengkap
dzeck_rt_std_http_response:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 24
    mov rbx, rdx
    mov r12, rdi
    mov r13, rsi
    mov rdi, rbx
    call strlen@PLT
    mov r8, rax
    lea rdi, [rbp-32]
    lea rsi, [rip+.Lhttp_fmt]
    mov rdx, r12
    mov rcx, r13
    mov r9, rbx
    xor eax, eax
    call asprintf@PLT
    mov rax, QWORD PTR [rbp-32]
    add rsp, 24
    pop r13
    pop r12
    pop rbx
    leave
    ret

# http_serve(port, handler): server HTTP, handler(request) -> response
dzeck_rt_std_http_serve:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 8240
    mov r12, rdi
    mov rbx, rsi
    mov rdi, 2
    mov rsi, 1
    xor edx, edx
    call socket@PLT
    mov r13, rax
    mov QWORD PTR [rsp+8200], 1
    mov rdi, r13
    mov rsi, 1
    mov rdx, 2
    lea rcx, [rsp+8200]
    mov r8, 4
    call setsockopt@PLT
    mov QWORD PTR [rsp+8224], 0
    mov QWORD PTR [rsp+8232], 0
    mov WORD PTR [rsp+8224], 2
    mov eax, r12d
    xchg al, ah
    mov WORD PTR [rsp+8226], ax
    mov rdi, r13
    lea rsi, [rsp+8224]
    mov rdx, 16
    call bind@PLT
    mov rdi, r13
    mov rsi, 128
    call listen@PLT
.Lhttp_loop:
    mov rdi, r13
    xor esi, esi
    xor edx, edx
    call accept@PLT
    cmp rax, 0
    jl .Lhttp_loop
    mov r14, rax
    mov rdi, r14
    mov rsi, rsp
    mov rdx, 8191
    call read@PLT
    cmp rax, 0
    jle .Lhttp_close
    mov BYTE PTR [rsp+rax], 0
    mov rdi, rsp
    call strdup@PLT
    mov rdi, rax
    call rbx
    mov QWORD PTR [rsp+8208], rax
    mov rdi, rax
    call strlen@PLT
    mov rdx, rax
    mov rsi, QWORD PTR [rsp+8208]
    mov rdi, r14
    call write@PLT
.Lhttp_close:
    mov rdi, r14
    call close@PLT
    jmp .Lhttp_loop

# Callback sqlite3_exec: kumpulkan kolom ke buffer global.
dzeck_sqlite_cb:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rsi
    mov r12, rdx
    xor r13d, r13d
.Lsqlite_cb_loop:
    cmp r13, rbx
    jge .Lsqlite_cb_done
    test r13, r13
    je .Lsqlite_cb_first
    mov rdi, QWORD PTR [rip+dzeck_sqlite_buf]
    lea rsi, [rip+.Lsqlite_pipe]
    call dzeck_rt_str_concat
    mov QWORD PTR [rip+dzeck_sqlite_buf], rax
.Lsqlite_cb_first:
    mov rdi, QWORD PTR [rip+dzeck_sqlite_buf]
    mov rsi, QWORD PTR [r12+r13*8]
    test rsi, rsi
    jne .Lsqlite_cb_cat
    lea rsi, [rip+.Lstr_empty]
.Lsqlite_cb_cat:
    call dzeck_rt_str_concat
    mov QWORD PTR [rip+dzeck_sqlite_buf], rax
    add r13, 1
    jmp .Lsqlite_cb_loop
.Lsqlite_cb_done:
    mov rdi, QWORD PTR [rip+dzeck_sqlite_buf]
    lea rsi, [rip+.Lsqlite_nl]
    call dzeck_rt_str_concat
    mov QWORD PTR [rip+dzeck_sqlite_buf], rax
    xor eax, eax
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

# sqlite_exec(db_path, sql) -> String baris hasil (kolom dipisah |)
dzeck_rt_std_sqlite_exec:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 40
    mov rbx, rdi
    mov r12, rsi
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
    mov QWORD PTR [rip+dzeck_sqlite_buf], rax
    lea rdi, [rip+.Llibsqlite]
    mov rsi, 1
    call dlopen@PLT
    test rax, rax
    je .Lsqlite_empty
    mov r13, rax
    mov rdi, r13
    lea rsi, [rip+.Lsqlite_open]
    call dlsym@PLT
    mov QWORD PTR [rbp-32], rax
    mov rdi, rbx
    lea rsi, [rbp-40]
    call rax
    test eax, eax
    jne .Lsqlite_empty
    mov rdi, r13
    lea rsi, [rip+.Lsqlite_exec]
    call dlsym@PLT
    mov rdi, QWORD PTR [rbp-40]
    mov rsi, r12
    lea rdx, [rip+dzeck_sqlite_cb]
    xor ecx, ecx
    xor r8d, r8d
    call rax
    mov rdi, r13
    lea rsi, [rip+.Lsqlite_close]
    call dlsym@PLT
    mov rdi, QWORD PTR [rbp-40]
    call rax
    mov rax, QWORD PTR [rip+dzeck_sqlite_buf]
    jmp .Lsqlite_ret
.Lsqlite_empty:
    lea rdi, [rip+.Lstr_empty]
    call strdup@PLT
.Lsqlite_ret:
    add rsp, 40
    pop r13
    pop r12
    pop rbx
    leave
    ret

# thread_spawn(fn, arg) -> handle
dzeck_rt_std_thread_spawn:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov r12, rdi
    mov r13, rsi
    mov rdi, 32
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov rbx, rax
    mov QWORD PTR [rbx], r12
    mov QWORD PTR [rbx+8], r13
    mov QWORD PTR [rbx+16], 0
    lea rdi, [rbx+24]
    xor esi, esi
    lea rdx, [rip+dzeck_rt_thread_trampoline]
    mov rcx, rbx
    call pthread_create@PLT
    mov rax, rbx
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

# thread_join(handle) -> hasil
dzeck_rt_std_thread_join:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    mov rdi, QWORD PTR [rbx+24]
    xor esi, esi
    call pthread_join@PLT
    mov rax, QWORD PTR [rbx+16]
    mov QWORD PTR [rbp-16], rax
    mov rdi, rbx
    call free@PLT
    mov rax, QWORD PTR [rbp-16]
    add rsp, 8
    pop rbx
    leave
    ret

# sleep_ms(ms)
dzeck_rt_std_sleep_ms:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov rax, rdi
    mov rcx, 1000
    xor edx, edx
    div rcx
    mov QWORD PTR [rbp-16], rax
    imul rdx, rdx, 1000000
    mov QWORD PTR [rbp-8], rdx
    lea rdi, [rbp-16]
    xor esi, esi
    call nanosleep@PLT
    leave
    ret

# time_ms() -> i64 (epoch milidetik)
dzeck_rt_std_time_ms:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    xor edi, edi
    lea rsi, [rbp-16]
    call clock_gettime@PLT
    mov rax, QWORD PTR [rbp-16]
    imul rax, rax, 1000
    mov rcx, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-24], rax
    mov rax, rcx
    mov rcx, 1000000
    xor edx, edx
    div rcx
    add rax, QWORD PTR [rbp-24]
    leave
    ret

dzeck_rt_std_mutex_lock:
    lea rdi, [rip+dzeck_rt_mutex]
    jmp pthread_mutex_lock@PLT

dzeck_rt_std_mutex_unlock:
    lea rdi, [rip+dzeck_rt_mutex]
    jmp pthread_mutex_unlock@PLT

# panic(pesan) / assert(kondisi, pesan)
dzeck_rt_std_panic:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    mov rbx, rdi
    lea rdi, [rip+.Lmsg_panic]
    mov rsi, QWORD PTR [rip+stderr]
    call fputs@PLT
    mov rdi, rbx
    mov rsi, QWORD PTR [rip+stderr]
    call fputs@PLT
    lea rdi, [rip+.Lnewline_str]
    mov rsi, QWORD PTR [rip+stderr]
    call fputs@PLT
    mov rdi, 101
    call exit@PLT

dzeck_rt_std_assert:
    test rdi, rdi
    jne .Lassert_ok
    mov rdi, rsi
    jmp dzeck_rt_std_panic
.Lassert_ok:
    ret


# dzeck_rt_call_closure: r11=lingkungan [fn, jumlah capture, capture...],
# argumen eksplisit di rdi,rsi,rdx,rcx,r8,r9. Geser register agar
# capture menjadi parameter pertama fungsi closure.
dzeck_rt_call_closure:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    sub rsp, 48
    mov QWORD PTR [rbp-24], rdi
    mov QWORD PTR [rbp-32], rsi
    mov QWORD PTR [rbp-40], rdx
    mov QWORD PTR [rbp-48], rcx
    mov QWORD PTR [rbp-56], r8
    mov QWORD PTR [rbp-64], r9
    mov rbx, r11
    mov r12, QWORD PTR [rbx]
    mov rax, QWORD PTR [rbx+8]
    cmp rax, 0
    je .Lcc0
    cmp rax, 1
    je .Lcc1
    cmp rax, 2
    je .Lcc2
    cmp rax, 3
    je .Lcc3
    mov rdi, QWORD PTR [rbx+16]
    mov rsi, QWORD PTR [rbx+24]
    mov rdx, QWORD PTR [rbx+32]
    mov rcx, QWORD PTR [rbx+40]
    mov r8, QWORD PTR [rbp-24]
    mov r9, QWORD PTR [rbp-32]
    jmp .Lcc_call
.Lcc0:
    mov rdi, QWORD PTR [rbp-24]
    mov rsi, QWORD PTR [rbp-32]
    mov rdx, QWORD PTR [rbp-40]
    mov rcx, QWORD PTR [rbp-48]
    mov r8, QWORD PTR [rbp-56]
    mov r9, QWORD PTR [rbp-64]
    jmp .Lcc_call
.Lcc1:
    mov rdi, QWORD PTR [rbx+16]
    mov rsi, QWORD PTR [rbp-24]
    mov rdx, QWORD PTR [rbp-32]
    mov rcx, QWORD PTR [rbp-40]
    mov r8, QWORD PTR [rbp-48]
    mov r9, QWORD PTR [rbp-56]
    jmp .Lcc_call
.Lcc2:
    mov rdi, QWORD PTR [rbx+16]
    mov rsi, QWORD PTR [rbx+24]
    mov rdx, QWORD PTR [rbp-24]
    mov rcx, QWORD PTR [rbp-32]
    mov r8, QWORD PTR [rbp-40]
    mov r9, QWORD PTR [rbp-48]
    jmp .Lcc_call
.Lcc3:
    mov rdi, QWORD PTR [rbx+16]
    mov rsi, QWORD PTR [rbx+24]
    mov rdx, QWORD PTR [rbx+32]
    mov rcx, QWORD PTR [rbp-24]
    mov r8, QWORD PTR [rbp-32]
    mov r9, QWORD PTR [rbp-40]
.Lcc_call:
    call r12
    add rsp, 48
    pop r12
    pop rbx
    leave
    ret

dzeck_rt_std_abs_i64:
    mov rax, rdi
    cmp rax, 0
    jge .Labs_done
    neg rax
.Labs_done:
    ret
dzeck_rt_std_min_i64:
    mov rax, rdi
    cmp rsi, rax
    jge .Lmin_done
    mov rax, rsi
.Lmin_done:
    ret
dzeck_rt_std_max_i64:
    mov rax, rdi
    cmp rsi, rax
    jle .Lmax_done
    mov rax, rsi
.Lmax_done:
    ret
"#;
        self.out.push_str(asm);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn asm(sumber: &str) -> String {
        let (items, diags) = crate::check_source(sumber);
        assert!(!diags.has_errors(), "{:?}", diags.items());
        let ir = crate::ir::lower(&items).expect("lowering");
        generate(&ir)
    }

    #[test]
    fn asm_hello_memuat_main_dan_runtime() {
        let a = asm("fn main() { println(\"Halo\"); }");
        assert!(a.contains(".globl main"));
        assert!(a.contains("dzeck_rt_print_str"));
        assert!(a.contains(".Lstr0:"));
    }

    #[test]
    fn asm_extern_memanggil_simbol_c() {
        let a = asm("extern \"C\" { fn abs(x: i32) -> i32; } fn main() { print(abs(-3)); }");
        assert!(a.contains("call abs@PLT"), "{}", a);
    }

    #[test]
    fn asm_fungsi_dzeck_berawalan() {
        let a = asm(
            "fn tambah(a: i32, b: i32) -> i32 { return a + b; } fn main() { print(tambah(1, 2)); }",
        );
        assert!(a.contains(".globl dzeck_tambah"));
        assert!(a.contains("call dzeck_tambah@PLT"));
    }
}
