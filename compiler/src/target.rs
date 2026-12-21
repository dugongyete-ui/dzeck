//! Target tambahan Fase 9: WebAssembly dan ARM64 (subset i64/String).
//!
//! Backend ini membaca AST DZECK langsung untuk subset inti:
//! fungsi berparameter i64, let, if/while/for rentang, return,
//! aritmetika/perbandingan, panggilan fungsi, print/println
//! integer dan string literal. Konstruksi di luar subset
//! menghasilkan error yang jelas, bukan kode salah diam-diam.

use std::collections::HashMap;

use crate::ast::{BinOp, Block, Expr, Item, ItemKind, Literal, Stmt, UnOp};

struct FnInfo {
    name: String,
    params: Vec<String>,
    ret: bool,
    body: Block,
}

fn kumpulkan(items: &[Item]) -> Vec<FnInfo> {
    let mut hasil = Vec::new();
    for item in items {
        if let ItemKind::Fn {
            name,
            params,
            ret,
            body,
            ..
        } = &item.kind
        {
            hasil.push(FnInfo {
                name: name.name.clone(),
                params: params
                    .iter()
                    .filter(|p| !p.is_self)
                    .map(|p| p.name.name.clone())
                    .collect(),
                ret: ret.is_some(),
                body: body.clone(),
            });
        }
    }
    hasil
}

fn tail_expr(block: &Block) -> Option<&Expr> {
    match block.stmts.last() {
        Some(Stmt::Expr {
            expr,
            has_semi: false,
            ..
        }) => Some(expr),
        _ => None,
    }
}

fn kumpulkan_lokal(block: &Block, out: &mut Vec<String>) {
    for stmt in &block.stmts {
        match stmt {
            Stmt::Let { name, .. } | Stmt::Const { name, .. } => {
                if !out.contains(&name.name) {
                    out.push(name.name.clone());
                }
            }
            Stmt::While { body, .. } | Stmt::Loop { body, .. } => kumpulkan_lokal(body, out),
            Stmt::For { var, body, .. } => {
                if !out.contains(&var.name) {
                    out.push(var.name.clone());
                }
                kumpulkan_lokal(body, out);
            }
            Stmt::Expr { expr, .. } => kumpulkan_lokal_expr(expr, out),
            _ => {}
        }
    }
    if let Some(tail) = tail_expr(block) {
        kumpulkan_lokal_expr(tail, out);
    }
}

fn kumpulkan_lokal_expr(expr: &Expr, out: &mut Vec<String>) {
    match expr {
        Expr::If { then, else_, .. } => {
            kumpulkan_lokal(then, out);
            if let Some(e) = else_ {
                kumpulkan_lokal_expr(e, out);
            }
        }
        Expr::Block(b, _) => kumpulkan_lokal(b, out),
        _ => {}
    }
}

fn kumpulkan_string(items: &[Item]) -> Vec<String> {
    fn dari_block(b: &Block, out: &mut Vec<String>) {
        for s in &b.stmts {
            match s {
                Stmt::Let { init: Some(e), .. } => dari_expr(e, out),
                Stmt::Expr { expr, .. } => dari_expr(expr, out),
                Stmt::Return { value: Some(e), .. } => dari_expr(e, out),
                Stmt::While { cond, body, .. } => {
                    dari_expr(cond, out);
                    dari_block(body, out);
                }
                Stmt::For { iter, body, .. } => {
                    dari_expr(iter, out);
                    dari_block(body, out);
                }
                Stmt::Loop { body, .. } => dari_block(body, out),
                _ => {}
            }
        }
        if let Some(t) = tail_expr(b) {
            dari_expr(t, out);
        }
    }
    fn dari_expr(e: &Expr, out: &mut Vec<String>) {
        match e {
            Expr::Literal(Literal::Str { value, .. }, _) => {
                if !out.contains(value) {
                    out.push(value.clone());
                }
            }
            Expr::Binary { lhs, rhs, .. } => {
                dari_expr(lhs, out);
                dari_expr(rhs, out);
            }
            Expr::Unary { operand, .. } => dari_expr(operand, out),
            Expr::Call { args, .. } => {
                for a in args {
                    dari_expr(a, out);
                }
            }
            Expr::Assign { value, .. } => dari_expr(value, out),
            Expr::If {
                cond, then, else_, ..
            } => {
                dari_expr(cond, out);
                dari_block(then, out);
                if let Some(e2) = else_ {
                    dari_expr(e2, out);
                }
            }
            Expr::Block(b, _) => dari_block(b, out),
            Expr::Range { start, end, .. } => {
                dari_expr(start, out);
                if let Some(e2) = end {
                    dari_expr(e2, out);
                }
            }
            _ => {}
        }
    }
    let mut out = Vec::new();
    for f in kumpulkan(items) {
        dari_block(&f.body, &mut out);
    }
    out
}

// ================= WebAssembly =================

fn leb_u(mut v: u64, out: &mut Vec<u8>) {
    loop {
        let mut b = (v & 0x7f) as u8;
        v >>= 7;
        if v != 0 {
            b |= 0x80;
        }
        out.push(b);
        if v == 0 {
            break;
        }
    }
}

fn leb_s(mut v: i64, out: &mut Vec<u8>) {
    loop {
        let mut b = (v & 0x7f) as u8;
        v >>= 7;
        let done = (v == 0 && b & 0x40 == 0) || (v == -1 && b & 0x40 != 0);
        if !done {
            b |= 0x80;
        }
        out.push(b);
        if done {
            break;
        }
    }
}

fn section(id: u8, isi: &[u8], out: &mut Vec<u8>) {
    out.push(id);
    leb_u(isi.len() as u64, out);
    out.extend_from_slice(isi);
}

fn nama_wasm(s: &str, out: &mut Vec<u8>) {
    leb_u(s.len() as u64, out);
    out.extend_from_slice(s.as_bytes());
}

struct WasmGen {
    locals: HashMap<String, u32>,
    fns: HashMap<String, u32>,
    strings: Vec<String>,
    labels: Vec<bool>, // true = loop (continue), false = block/if
}

impl WasmGen {
    fn expr(&mut self, e: &Expr, out: &mut Vec<u8>) -> Result<(), String> {
        match e {
            Expr::Literal(lit, _) => match lit {
                Literal::Int { value, .. } => {
                    out.push(0x42);
                    leb_s(*value as i64, out);
                }
                Literal::Bool(b) => {
                    out.push(0x42);
                    leb_s(if *b { 1 } else { 0 }, out);
                }
                Literal::Char(c) => {
                    out.push(0x42);
                    leb_s(*c as i64, out);
                }
                Literal::Str { value, .. } => {
                    // Hasil string = pointer (i64); panjang diketahui
                    // saat print literal.
                    let idx = self.strings.iter().position(|s| s == value).unwrap_or(0);
                    out.push(0x42);
                    leb_s(1024 + (idx * 256) as i64, out);
                }
                Literal::Float { .. } => {
                    return Err("target wasm subset belum mendukung float".into())
                }
            },
            Expr::Var(id) => {
                let idx = self.locals.get(&id.name).ok_or_else(|| {
                    format!("variabel '{}' tidak dikenal di target wasm", id.name)
                })?;
                out.push(0x20);
                leb_u(*idx as u64, out);
            }
            Expr::Binary { op, lhs, rhs, .. } => {
                self.expr(lhs, out)?;
                self.expr(rhs, out)?;
                match op {
                    BinOp::Add => out.push(0x7c),
                    BinOp::Sub => out.push(0x7d),
                    BinOp::Mul => out.push(0x7e),
                    BinOp::Div => out.push(0x7f),
                    BinOp::Rem => out.push(0x81),
                    BinOp::Eq => out.extend([0x51, 0xad]),
                    BinOp::NotEq => out.extend([0x52, 0xad]),
                    BinOp::Lt => out.extend([0x53, 0xad]),
                    BinOp::Gt => out.extend([0x55, 0xad]),
                    BinOp::LtEq => out.extend([0x57, 0xad]),
                    BinOp::GtEq => out.extend([0x59, 0xad]),
                    BinOp::And => out.push(0x83),
                    BinOp::Or => out.push(0x84),
                }
            }
            Expr::Unary { op, operand, .. } => match op {
                UnOp::Neg => {
                    out.extend([0x42, 0x00]);
                    self.expr(operand, out)?;
                    out.push(0x7d);
                }
                UnOp::Not => {
                    self.expr(operand, out)?;
                    out.extend([0x50, 0x45, 0xad]);
                }
                _ => return Err("operator uner ini belum didukung target wasm".into()),
            },
            Expr::Call { callee, args, .. } => {
                let Expr::Var(id) = callee.as_ref() else {
                    return Err("panggilan bukan fungsi bernama belum didukung wasm".into());
                };
                if id.name == "print" || id.name == "println" {
                    let arg = &args[0];
                    if let Expr::Literal(Literal::Str { value, .. }, _) = arg {
                        let idx = self.strings.iter().position(|s| s == value).unwrap_or(0);
                        out.push(0x41);
                        leb_s(1024 + (idx * 256) as i64, out);
                        out.push(0x41);
                        leb_s(value.len() as i64, out);
                        out.push(0x10);
                        leb_u(1, out); // env.print_str
                    } else {
                        self.expr(arg, out)?;
                        out.push(0x10);
                        leb_u(0, out); // env.print_i64
                    }
                    if id.name == "println" {
                        out.push(0x10);
                        leb_u(2, out); // env.print_newline
                    }
                    out.extend([0x42, 0x00]);
                } else {
                    for a in args {
                        self.expr(a, out)?;
                    }
                    let idx = self.fns.get(&id.name).ok_or_else(|| {
                        format!("fungsi '{}' tidak dikenal di target wasm", id.name)
                    })?;
                    out.push(0x10);
                    leb_u(*idx as u64, out);
                }
            }
            Expr::Assign { target, value, .. } => {
                let Expr::Var(id) = target.as_ref() else {
                    return Err("penugasan target wasm hanya ke variabel".into());
                };
                self.expr(value, out)?;
                let idx = *self
                    .locals
                    .get(&id.name)
                    .ok_or_else(|| format!("variabel '{}' tidak dikenal", id.name))?;
                out.push(0x22); // local.tee
                leb_u(idx as u64, out);
            }
            Expr::If {
                cond, then, else_, ..
            } => {
                self.expr(cond, out)?;
                out.push(0xa7); // i32.wrap_i64
                out.extend([0x04, 0x7e]); // if (result i64)
                self.labels.push(false);
                self.block(then, true, out)?;
                out.push(0x05); // else
                match else_ {
                    Some(e2) => self.expr(e2, out)?,
                    None => out.extend([0x42, 0x00]),
                }
                self.labels.pop();
                out.push(0x0b);
            }
            Expr::Block(b, _) => self.block(b, true, out)?,
            _ => return Err("ekspresi ini belum didukung target wasm subset".into()),
        }
        Ok(())
    }

    fn block(&mut self, b: &Block, nilai: bool, out: &mut Vec<u8>) -> Result<(), String> {
        let tail = tail_expr(b);
        let n = if tail.is_some() {
            b.stmts.len() - 1
        } else {
            b.stmts.len()
        };
        for stmt in &b.stmts[..n] {
            self.stmt(stmt, out)?;
        }
        if nilai {
            match tail {
                Some(t) => self.expr(t, out)?,
                None => out.extend([0x42, 0x00]),
            }
        } else if let Some(t) = tail {
            self.expr(t, out)?;
            out.push(0x1a); // drop
        }
        Ok(())
    }

    fn stmt(&mut self, stmt: &Stmt, out: &mut Vec<u8>) -> Result<(), String> {
        match stmt {
            Stmt::Let { name, init, .. } => {
                match init {
                    Some(e) => self.expr(e, out)?,
                    None => out.extend([0x42, 0x00]),
                }
                let idx = *self.locals.get(&name.name).unwrap_or(&0);
                out.push(0x21);
                leb_u(idx as u64, out);
            }
            Stmt::Const { name, init, .. } => {
                self.expr(init, out)?;
                let idx = *self.locals.get(&name.name).unwrap_or(&0);
                out.push(0x21);
                leb_u(idx as u64, out);
            }
            Stmt::Expr { expr, .. } => {
                self.expr(expr, out)?;
                out.push(0x1a);
            }
            Stmt::Return { value, .. } => {
                match value {
                    Some(e) => self.expr(e, out)?,
                    None => out.extend([0x42, 0x00]),
                }
                out.push(0x0f);
            }
            Stmt::While { cond, body, .. } => {
                out.extend([0x02, 0x40]); // block
                out.extend([0x03, 0x40]); // loop
                self.labels.push(false);
                self.labels.push(true);
                self.expr(cond, out)?;
                out.extend([0xa7, 0x45, 0x0d, 0x01]); // wrap, eqz, br_if 1
                self.block(body, false, out)?;
                out.extend([0x0c, 0x00]); // br 0
                self.labels.pop();
                self.labels.pop();
                out.push(0x0b);
                out.push(0x0b);
            }
            Stmt::Loop { body, .. } => {
                out.extend([0x02, 0x40, 0x03, 0x40]);
                self.labels.push(false);
                self.labels.push(true);
                self.block(body, false, out)?;
                out.extend([0x0c, 0x00]);
                self.labels.pop();
                self.labels.pop();
                out.push(0x0b);
                out.push(0x0b);
            }
            Stmt::For {
                var, iter, body, ..
            } => {
                let Expr::Range {
                    start,
                    end,
                    inclusive,
                    ..
                } = iter
                else {
                    return Err("for target wasm hanya rentang".into());
                };
                let idx = *self.locals.get(&var.name).unwrap_or(&0);
                self.expr(start, out)?;
                out.push(0x21);
                leb_u(idx as u64, out);
                out.extend([0x02, 0x40, 0x03, 0x40]);
                self.labels.push(false);
                self.labels.push(true);
                out.push(0x20);
                leb_u(idx as u64, out);
                if let Some(end) = end {
                    self.expr(end, out)?;
                } else {
                    out.extend([0x42, 0x7f]);
                }
                out.push(if *inclusive { 0x57 } else { 0x53 }); // le / lt (i32 hasil)
                out.extend([0x45, 0x0d, 0x01]);
                self.block(body, false, out)?;
                out.push(0x20);
                leb_u(idx as u64, out);
                out.extend([0x42, 0x01, 0x7c, 0x21]);
                leb_u(idx as u64, out);
                out.extend([0x0c, 0x00]);
                self.labels.pop();
                self.labels.pop();
                out.push(0x0b);
                out.push(0x0b);
            }
            Stmt::Break { .. } => {
                // Target block terluar dari loop terdekat.
                let mut depth = 0u32;
                for is_loop in self.labels.iter().rev() {
                    depth += 1;
                    if *is_loop {
                        break;
                    }
                }
                out.push(0x0c);
                leb_u(depth as u64, out);
            }
            Stmt::Continue { .. } => {
                let mut depth = 0u32;
                for is_loop in self.labels.iter().rev() {
                    if *is_loop {
                        break;
                    }
                    depth += 1;
                }
                out.push(0x0c);
                leb_u(depth as u64, out);
            }
        }
        Ok(())
    }
}

/// Hasilkan modul WebAssembly biner dari subset DZECK.
pub fn emit_wasm(items: &[Item]) -> Result<Vec<u8>, String> {
    let fns = kumpulkan(items);
    let strings = kumpulkan_string(items);
    let mut out = vec![0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00];

    // Type section: 0:(i64)->(), 1:(i32,i32)->(), 2:()->(), lalu per fungsi.
    let mut types = Vec::new();
    leb_u((3 + fns.len()) as u64, &mut types);
    types.extend([0x60, 0x01, 0x7e, 0x00]);
    types.extend([0x60, 0x02, 0x7f, 0x7f, 0x00]);
    types.extend([0x60, 0x00, 0x00]);
    for f in &fns {
        types.push(0x60);
        leb_u(f.params.len() as u64, &mut types);
        types.extend(std::iter::repeat_n(0x7e, f.params.len()));
        if f.ret {
            types.extend([0x01, 0x7e]);
        } else {
            types.push(0x00);
        }
    }
    section(1, &types, &mut out);

    // Import section: env.print_i64, env.print_str, env.print_newline.
    let mut imports = Vec::new();
    leb_u(3, &mut imports);
    for (nama, ty) in [("print_i64", 0u64), ("print_str", 1), ("print_newline", 2)] {
        nama_wasm("env", &mut imports);
        nama_wasm(nama, &mut imports);
        imports.push(0x00);
        leb_u(ty, &mut imports);
    }
    section(2, &imports, &mut out);

    // Function section.
    let mut funcs = Vec::new();
    leb_u(fns.len() as u64, &mut funcs);
    for i in 0..fns.len() {
        leb_u((3 + i) as u64, &mut funcs);
    }
    section(3, &funcs, &mut out);

    // Memory section: 1 halaman.
    section(5, &[0x01, 0x00, 0x01], &mut out);

    // Export section: memory + semua fungsi.
    let mut exports = Vec::new();
    leb_u((1 + fns.len()) as u64, &mut exports);
    nama_wasm("memory", &mut exports);
    exports.extend([0x02, 0x00]);
    for (i, f) in fns.iter().enumerate() {
        nama_wasm(&f.name, &mut exports);
        exports.push(0x00);
        leb_u((3 + i) as u64, &mut exports);
    }
    section(7, &exports, &mut out);

    // Code section.
    let fn_index: HashMap<String, u32> = fns
        .iter()
        .enumerate()
        .map(|(i, f)| (f.name.clone(), (3 + i) as u32))
        .collect();
    let mut code = Vec::new();
    leb_u(fns.len() as u64, &mut code);
    for f in &fns {
        let mut lokal_nama: Vec<String> = Vec::new();
        kumpulkan_lokal(&f.body, &mut lokal_nama);
        lokal_nama.retain(|n| !f.params.contains(n));
        let mut locals: HashMap<String, u32> = HashMap::new();
        for (i, p) in f.params.iter().enumerate() {
            locals.insert(p.clone(), i as u32);
        }
        for (i, n) in lokal_nama.iter().enumerate() {
            locals.insert(n.clone(), (f.params.len() + i) as u32);
        }
        let mut gen = WasmGen {
            locals,
            fns: fn_index.clone(),
            strings: strings.clone(),
            labels: Vec::new(),
        };
        let mut body = Vec::new();
        if lokal_nama.is_empty() {
            body.push(0x00);
        } else {
            body.push(0x01);
            leb_u(lokal_nama.len() as u64, &mut body);
            body.push(0x7e);
        }
        gen.block(&f.body, f.ret, &mut body)?;
        body.push(0x0b);
        leb_u(body.len() as u64, &mut code);
        code.extend_from_slice(&body);
    }
    section(10, &code, &mut out);

    // Data section: string pada offset 1024 + idx*256.
    if !strings.is_empty() {
        let mut data = Vec::new();
        leb_u(strings.len() as u64, &mut data);
        for (i, s) in strings.iter().enumerate() {
            data.push(0x00);
            data.push(0x41);
            leb_s(1024 + (i * 256) as i64, &mut data);
            data.push(0x0b);
            leb_u(s.len() as u64, &mut data);
            data.extend_from_slice(s.as_bytes());
        }
        section(11, &data, &mut out);
    }
    Ok(out)
}

// ================= ARM64 =================

struct ArmGen {
    out: String,
    locals: HashMap<String, usize>,
    label: usize,
    strings: Vec<String>,
    loops: Vec<(String, String)>,
    epilog: String,
}

impl ArmGen {
    fn ins(&mut self, s: &str) {
        self.out.push_str(&format!("    {}\n", s));
    }
    fn new_label(&mut self, awalan: &str) -> String {
        self.label += 1;
        format!(".L{}_{}", awalan, self.label)
    }
    fn expr(&mut self, e: &Expr) -> Result<(), String> {
        match e {
            Expr::Literal(lit, _) => match lit {
                Literal::Int { value, .. } => {
                    self.ins(&format!("ldr x0, ={}", *value as i64));
                }
                Literal::Bool(b) => self.ins(if *b { "mov x0, #1" } else { "mov x0, #0" }),
                Literal::Char(c) => self.ins(&format!("mov x0, #{}", *c as u32)),
                Literal::Str { value, .. } => {
                    let idx = self.strings.iter().position(|s| s == value).unwrap_or(0);
                    self.ins(&format!("adrp x0, .Lstr{}", idx));
                    self.ins(&format!("add x0, x0, :lo12:.Lstr{}", idx));
                }
                Literal::Float { .. } => {
                    return Err("target arm64 subset belum mendukung float".into())
                }
            },
            Expr::Var(id) => {
                let off = self.locals.get(&id.name).ok_or_else(|| {
                    format!("variabel '{}' tidak dikenal di target arm64", id.name)
                })?;
                self.ins(&format!("ldr x0, [sp, #{}]", off));
            }
            Expr::Binary { op, lhs, rhs, .. } => {
                self.expr(lhs)?;
                self.ins("str x0, [sp, #-16]!");
                self.expr(rhs)?;
                self.ins("mov x1, x0");
                self.ins("ldr x0, [sp], #16");
                match op {
                    BinOp::Add => self.ins("add x0, x0, x1"),
                    BinOp::Sub => self.ins("sub x0, x0, x1"),
                    BinOp::Mul => self.ins("mul x0, x0, x1"),
                    BinOp::Div => self.ins("sdiv x0, x0, x1"),
                    BinOp::Rem => {
                        self.ins("sdiv x2, x0, x1");
                        self.ins("msub x0, x2, x1, x0");
                    }
                    BinOp::And => self.ins("and x0, x0, x1"),
                    BinOp::Or => self.ins("orr x0, x0, x1"),
                    _ => {
                        self.ins("cmp x0, x1");
                        let cc = match op {
                            BinOp::Eq => "eq",
                            BinOp::NotEq => "ne",
                            BinOp::Lt => "lt",
                            BinOp::Gt => "gt",
                            BinOp::LtEq => "le",
                            _ => "ge",
                        };
                        self.ins(&format!("cset x0, {}", cc));
                    }
                }
            }
            Expr::Unary { op, operand, .. } => {
                self.expr(operand)?;
                match op {
                    UnOp::Neg => self.ins("neg x0, x0"),
                    UnOp::Not => {
                        self.ins("cmp x0, #0");
                        self.ins("cset x0, eq");
                    }
                    _ => return Err("operator uner ini belum didukung target arm64".into()),
                }
            }
            Expr::Call { callee, args, .. } => {
                let Expr::Var(id) = callee.as_ref() else {
                    return Err("panggilan bukan fungsi bernama belum didukung arm64".into());
                };
                if id.name == "print" || id.name == "println" {
                    let arg = &args[0];
                    self.expr(arg)?;
                    if matches!(arg, Expr::Literal(Literal::Str { .. }, _)) {
                        self.ins("bl puts");
                    } else {
                        self.ins("mov x1, x0");
                        self.ins("adrp x0, .Lfmt_i64");
                        self.ins("add x0, x0, :lo12:.Lfmt_i64");
                        self.ins("bl printf");
                        if id.name == "println" {
                            self.ins("adrp x0, .Lnewline");
                            self.ins("add x0, x0, :lo12:.Lnewline");
                            self.ins("bl puts");
                        }
                    }
                    self.ins("mov x0, #0");
                } else {
                    for (i, a) in args.iter().enumerate().rev() {
                        self.expr(a)?;
                        if i > 0 {
                            self.ins("str x0, [sp, #-16]!");
                        }
                    }
                    for i in 1..args.len() {
                        self.ins(&format!("ldr x{}, [sp], #16", i));
                    }
                    let simbol = if id.name == "main" {
                        "main".to_string()
                    } else {
                        format!("dzeck_{}", id.name)
                    };
                    self.ins(&format!("bl {}", simbol));
                }
            }
            Expr::Assign { target, value, .. } => {
                let Expr::Var(id) = target.as_ref() else {
                    return Err("penugasan target arm64 hanya ke variabel".into());
                };
                self.expr(value)?;
                let off = *self
                    .locals
                    .get(&id.name)
                    .ok_or_else(|| format!("variabel '{}' tidak dikenal", id.name))?;
                self.ins(&format!("str x0, [sp, #{}]", off));
            }
            Expr::If {
                cond, then, else_, ..
            } => {
                let lelse = self.new_label("else");
                let lend = self.new_label("endif");
                self.expr(cond)?;
                self.ins("cmp x0, #0");
                self.ins(&format!("b.eq {}", lelse));
                self.block(then, true)?;
                self.ins(&format!("b {}", lend));
                self.out.push_str(&format!("{}:\n", lelse));
                match else_ {
                    Some(e2) => self.expr(e2)?,
                    None => self.ins("mov x0, #0"),
                }
                self.out.push_str(&format!("{}:\n", lend));
            }
            Expr::Block(b, _) => self.block(b, true)?,
            _ => return Err("ekspresi ini belum didukung target arm64 subset".into()),
        }
        Ok(())
    }
    fn block(&mut self, b: &Block, nilai: bool) -> Result<(), String> {
        let tail = tail_expr(b);
        let n = if tail.is_some() {
            b.stmts.len() - 1
        } else {
            b.stmts.len()
        };
        for stmt in &b.stmts[..n] {
            self.stmt(stmt)?;
        }
        if nilai {
            match tail {
                Some(t) => self.expr(t)?,
                None => self.ins("mov x0, #0"),
            }
        } else if let Some(t) = tail {
            self.expr(t)?;
        }
        Ok(())
    }
    fn stmt(&mut self, stmt: &Stmt) -> Result<(), String> {
        match stmt {
            Stmt::Let { name, init, .. } => {
                match init {
                    Some(e) => self.expr(e)?,
                    None => self.ins("mov x0, #0"),
                }
                let off = *self.locals.get(&name.name).unwrap_or(&0);
                self.ins(&format!("str x0, [sp, #{}]", off));
            }
            Stmt::Const { name, init, .. } => {
                self.expr(init)?;
                let off = *self.locals.get(&name.name).unwrap_or(&0);
                self.ins(&format!("str x0, [sp, #{}]", off));
            }
            Stmt::Expr { expr, .. } => self.expr(expr)?,
            Stmt::Return { value, .. } => {
                match value {
                    Some(e) => self.expr(e)?,
                    None => self.ins("mov x0, #0"),
                }
                let epilog = self.epilog.clone();
                self.ins(&format!("b {}", epilog));
            }
            Stmt::While { cond, body, .. } => {
                let lloop = self.new_label("loop");
                let lend = self.new_label("endloop");
                self.out.push_str(&format!("{}:\n", lloop));
                self.expr(cond)?;
                self.ins("cmp x0, #0");
                self.ins(&format!("b.eq {}", lend));
                self.loops.push((lloop.clone(), lend.clone()));
                self.block(body, false)?;
                self.loops.pop();
                self.ins(&format!("b {}", lloop));
                self.out.push_str(&format!("{}:\n", lend));
            }
            Stmt::Loop { body, .. } => {
                let lloop = self.new_label("loop");
                let lend = self.new_label("endloop");
                self.out.push_str(&format!("{}:\n", lloop));
                self.loops.push((lloop.clone(), lend.clone()));
                self.block(body, false)?;
                self.loops.pop();
                self.ins(&format!("b {}", lloop));
                self.out.push_str(&format!("{}:\n", lend));
            }
            Stmt::For {
                var, iter, body, ..
            } => {
                let Expr::Range {
                    start,
                    end,
                    inclusive,
                    ..
                } = iter
                else {
                    return Err("for target arm64 hanya rentang".into());
                };
                let off = *self.locals.get(&var.name).unwrap_or(&0);
                self.expr(start)?;
                self.ins(&format!("str x0, [sp, #{}]", off));
                let lloop = self.new_label("for");
                let lend = self.new_label("endfor");
                self.out.push_str(&format!("{}:\n", lloop));
                self.ins(&format!("ldr x0, [sp, #{}]", off));
                if let Some(end) = end {
                    self.ins("str x0, [sp, #-16]!");
                    self.expr(end)?;
                    self.ins("mov x1, x0");
                    self.ins("ldr x0, [sp], #16");
                } else {
                    self.ins("mov x1, #127");
                }
                self.ins("cmp x0, x1");
                self.ins(if *inclusive { "b.gt" } else { "b.ge" });
                // perbaiki instruksi lompat di atas
                let pos = self.out.rfind("    b.").unwrap();
                self.out.truncate(pos);
                self.ins(&format!(
                    "{} {}",
                    if *inclusive { "b.gt" } else { "b.ge" },
                    lend
                ));
                self.loops.push((lloop.clone(), lend.clone()));
                self.block(body, false)?;
                self.loops.pop();
                self.ins(&format!("ldr x0, [sp, #{}]", off));
                self.ins("add x0, x0, #1");
                self.ins(&format!("str x0, [sp, #{}]", off));
                self.ins(&format!("b {}", lloop));
                self.out.push_str(&format!("{}:\n", lend));
            }
            Stmt::Break { .. } => {
                if let Some((_, lend)) = self.loops.last().cloned() {
                    self.ins(&format!("b {}", lend));
                }
            }
            Stmt::Continue { .. } => {
                if let Some((lloop, _)) = self.loops.last().cloned() {
                    self.ins(&format!("b {}", lloop));
                }
            }
        }
        Ok(())
    }
}

/// Hasilkan assembly AArch64 (Linux) dari subset DZECK.
pub fn emit_arm64(items: &[Item]) -> Result<String, String> {
    let fns = kumpulkan(items);
    let strings = kumpulkan_string(items);
    let mut out =
        String::from("// Assembly AArch64 dihasilkan dzeckc --target arm64 (subset).\n.text\n");
    for f in &fns {
        let simbol = if f.name == "main" {
            "main".to_string()
        } else {
            format!("dzeck_{}", f.name)
        };
        let mut lokal_nama: Vec<String> = Vec::new();
        kumpulkan_lokal(&f.body, &mut lokal_nama);
        lokal_nama.retain(|n| !f.params.contains(n));
        let total = f.params.len() + lokal_nama.len();
        let frame = ((total * 8) + 16).div_ceil(16) * 16;
        let mut locals: HashMap<String, usize> = HashMap::new();
        for (i, p) in f.params.iter().enumerate() {
            locals.insert(p.clone(), 16 + i * 8);
        }
        for (i, n) in lokal_nama.iter().enumerate() {
            locals.insert(n.clone(), 16 + (f.params.len() + i) * 8);
        }
        let mut gen = ArmGen {
            out: String::new(),
            locals,
            label: 0,
            strings: strings.clone(),
            loops: Vec::new(),
            epilog: format!(".Lepilog_{}", f.name),
        };
        out.push_str(&format!(".globl {}\n{}:\n", simbol, simbol));
        out.push_str("    stp x29, x30, [sp, #-16]!\n");
        out.push_str(&format!("    sub sp, sp, #{}\n", frame));
        for (i, p) in f.params.iter().enumerate() {
            let off = gen.locals[p];
            out.push_str(&format!("    str x{}, [sp, #{}]\n", i, off));
        }
        gen.block(&f.body, f.ret)?;
        out.push_str(&gen.out);
        out.push_str(&format!(".Lepilog_{}:\n", f.name));
        out.push_str(&format!("    add sp, sp, #{}\n", frame));
        out.push_str("    ldp x29, x30, [sp], #16\n");
        out.push_str("    ret\n\n");
    }
    out.push_str(".section .rodata\n");
    out.push_str(".Lfmt_i64:\n    .asciz \"%lld\"\n");
    out.push_str(".Lnewline:\n    .asciz \"\"\n");
    for (i, s) in strings.iter().enumerate() {
        let esc = s
            .replace('\\', "\\\\")
            .replace('"', "\\\"")
            .replace('\n', "\\n");
        out.push_str(&format!(".Lstr{}:\n    .asciz \"{}\"\n", i, esc));
    }
    Ok(out)
}

/// Hasilkan assembly x86-64 untuk Windows (MinGW) atau macOS
/// dari program DZECK penuh, dengan mentransformasikan assembly
/// Linux System V yang dihasilkan backend utama.
pub fn emit_platform(items: &[Item], os: &str) -> Result<String, String> {
    let program = crate::ir::lower(items)?;
    let asm = crate::codegen::generate(&program);
    let mut out = String::new();
    out.push_str(&format!(
        "// Assembly x86-64 {} dihasilkan dzeckc --target {}\n",
        os, os
    ));
    for line in asm.lines() {
        if line.contains(".note.GNU-stack")
            || line.trim_start().starts_with(".type ")
            || line.trim_start().starts_with(".size ")
        {
            continue;
        }
        let mut l = line.replace("@PLT", "");
        if os == "macos" {
            l = l.replace(".section .rodata", ".section __TEXT,__const");
            l = l.replace(".section .bss", ".section __DATA,__bss");
            l = l.replace(".section .text", ".section __TEXT,__text");
            // Simbol global diberi awalan garis bawah di Mach-O.
            for simbol in ["main", "dzeck_"] {
                l = l.replace(
                    &format!(".globl {}", simbol),
                    &format!(".globl _{}", simbol),
                );
            }
            if l.starts_with("main:") {
                l = "_main:".to_string();
            }
            if l.starts_with("dzeck_") && l.ends_with(':') {
                l = format!("_{}", l);
            }
            if l.trim_start().starts_with("call ") {
                let target = l.trim_start().trim_start_matches("call ").trim();
                if !target.starts_with('_') && !target.starts_with('.') {
                    l = l.replace(&format!("call {}", target), &format!("call _{}", target));
                }
            }
            l = l.replace("[rip+dzeck_", "[rip+_dzeck_");
            l = l.replace("[rip+stderr]", "[rip+_stderr]");
        }
        out.push_str(&l);
        out.push('\n');
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn items(sumber: &str) -> Vec<Item> {
        let (items, diags) = crate::check_source(sumber);
        assert!(!diags.has_errors(), "{:?}", diags.items());
        items
    }

    #[test]
    fn wasm_modul_valid_struktur() {
        let wasm = emit_wasm(&items(
            "fn fib(n: i64) -> i64 { if n < 2 { return n; } return fib(n - 1) + fib(n - 2); } fn main() { println(fib(10)); }",
        ))
        .unwrap();
        assert_eq!(&wasm[..4], b"\0asm");
    }

    #[test]
    fn arm64_assembly() {
        let asm = emit_arm64(&items(
            "fn main() { let mut i: i64 = 0; while i < 3 { println(i); i = i + 1; } }",
        ))
        .unwrap();
        assert!(asm.contains("main:"), "{asm}");
        assert!(asm.contains("bl printf"), "{asm}");
    }
}
