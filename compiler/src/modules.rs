//! Sistem modul DZECK (Fase 4).
//!
//! `mod matematika;` memuat berkas `matematika.dzeck` di direktori
//! yang sama. Item modul diberi awalan nama (`matematika__tambah`)
//! lalu digabung menjadi satu program datar untuk semantic/IR.
//! Hanya item `pub` yang dapat diakses dari berkas lain, lewat
//! jalur `matematika::tambah(...)` atau `use matematika::tambah;`.

use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};

use crate::ast::{Block, Expr, Ident, Item, ItemKind, Pattern, Stmt, Type, TypeKind};
use crate::diagnostics::Diagnostics;
use crate::token::Span;

struct Loaded {
    items: Vec<Item>,
    /// Nama pub yang diekspor: nama lokal -> nama mangled.
    exports: HashMap<String, String>,
}

/// Muat program utama beserta seluruh modulnya.
/// Mengembalikan item gabungan, diagnostik, dan sumber berkas utama.
pub fn load_program(main_path: &Path) -> std::io::Result<(Vec<Item>, Diagnostics, String)> {
    let source = std::fs::read_to_string(main_path)?;
    let mut diags = Diagnostics::new();
    let mut stack = Vec::new();
    let loaded = load_file(main_path, "", &mut stack, &mut diags);
    Ok((loaded.items, diags, source))
}

fn load_file(
    path: &Path,
    prefix: &str,
    stack: &mut Vec<PathBuf>,
    diags: &mut Diagnostics,
) -> Loaded {
    let canonical = path.canonicalize().unwrap_or_else(|_| path.to_path_buf());
    if stack.contains(&canonical) {
        diags.error(
            "E0401",
            format!(
                "modul melingkar: berkas '{}' memuat dirinya sendiri secara tidak langsung",
                path.display()
            ),
            Span::new(1, 1),
        );
        return Loaded {
            items: Vec::new(),
            exports: HashMap::new(),
        };
    }
    let source = match std::fs::read_to_string(path) {
        Ok(s) => s,
        Err(e) => {
            diags.error(
                "E0401",
                format!("gagal membaca modul '{}': {}", path.display(), e),
                Span::new(1, 1),
            );
            return Loaded {
                items: Vec::new(),
                exports: HashMap::new(),
            };
        }
    };
    let (mut items, mut parse_diags) = crate::parse_source(&source);
    parse_diags.set_origin(&path.display().to_string(), &source);
    diags.extend(parse_diags);
    for item in &mut items {
        item.origin = Some((path.display().to_string(), source.clone()));
    }

    // Nama milik berkas ini.
    let mut own: HashMap<String, bool> = HashMap::new(); // nama -> pub
    let mut mod_names: Vec<(Ident, bool)> = Vec::new();
    for item in &items {
        match &item.kind {
            ItemKind::Fn { pub_, name, .. }
            | ItemKind::Struct { pub_, name, .. }
            | ItemKind::Enum { pub_, name, .. } => {
                own.insert(name.name.clone(), *pub_);
            }
            ItemKind::Mod { pub_, name } => mod_names.push((name.clone(), *pub_)),
            _ => {}
        }
    }

    // Muat submodule.
    stack.push(canonical);
    let dir = path.parent().unwrap_or_else(|| Path::new("."));
    let mut sub_exports: HashMap<String, HashMap<String, String>> = HashMap::new();
    let mut all_items: Vec<Item> = Vec::new();
    let mut seen_mods = HashSet::new();
    for (name, _pub) in &mod_names {
        if !seen_mods.insert(name.name.clone()) {
            let mut d = crate::diagnostics::Diagnostic::error(
                "E0401",
                format!("modul '{}' dideklarasikan lebih dari sekali", name.name),
                name.span,
            );
            d.file = Some(path.display().to_string());
            d.source = Some(source.clone());
            diags.push(d);
            continue;
        }
        let sub_path = dir.join(format!("{}.dzeck", name.name));
        if !sub_path.exists() {
            let mut d = crate::diagnostics::Diagnostic::error(
                "E0401",
                format!(
                    "berkas modul '{}' tidak ditemukan (dicari di '{}')",
                    name.name,
                    sub_path.display()
                ),
                name.span,
            );
            d.file = Some(path.display().to_string());
            d.source = Some(source.clone());
            diags.push(d);
            sub_exports.insert(name.name.clone(), HashMap::new());
            continue;
        }
        let sub_prefix = format!("{}{}__", prefix, name.name);
        let loaded = load_file(&sub_path, &sub_prefix, stack, diags);
        sub_exports.insert(name.name.clone(), loaded.exports);
        all_items.extend(loaded.items);
    }
    stack.pop();

    // Alias use.
    let mut aliases: HashMap<String, String> = HashMap::new();
    for item in &items {
        if let ItemKind::Use { path: use_path } = &item.kind {
            if use_path.len() >= 2 {
                let mod_name = &use_path[0].name;
                let target = &use_path[use_path.len() - 1].name;
                match sub_exports.get(mod_name).and_then(|e| e.get(target)) {
                    Some(mangled) => {
                        aliases.insert(target.clone(), mangled.clone());
                    }
                    None => {
                        let mut d = crate::diagnostics::Diagnostic::error(
                            "E0402",
                            format!(
                                "'{}' tidak ditemukan atau tidak pub di modul '{}'",
                                target, mod_name
                            ),
                            use_path[use_path.len() - 1].span,
                        );
                        d.file = Some(path.display().to_string());
                        d.source = Some(source.clone());
                        diags.push(d);
                    }
                }
            }
        }
    }

    let ctx = RewriteCtx {
        prefix: prefix.to_string(),
        own: own.clone(),
        aliases,
        sub_exports,
        file: path.display().to_string(),
        source: source.clone(),
    };
    let mut rw = Rewriter {
        ctx: &ctx,
        diags,
        locals: HashSet::new(),
    };
    let mut exports = HashMap::new();
    for (nama, pub_) in &own {
        if *pub_ {
            exports.insert(nama.clone(), format!("{}{}", prefix, nama));
        }
    }
    // Re-ekspor submodule pub: pub mod x; -> x::item dapat diakses
    // sebagai prefix x__item sudah mangled; dicatat per nama modul.
    for item in items {
        match item.kind {
            ItemKind::Mod { .. } | ItemKind::Use { .. } => {}
            kind => {
                let mut item = Item {
                    kind,
                    span: item.span,
                    origin: item.origin,
                };
                rw.rewrite_item(&mut item);
                all_items.push(item);
            }
        }
    }
    Loaded {
        items: all_items,
        exports,
    }
}

struct RewriteCtx {
    prefix: String,
    own: HashMap<String, bool>,
    aliases: HashMap<String, String>,
    sub_exports: HashMap<String, HashMap<String, String>>,
    file: String,
    source: String,
}

struct Rewriter<'a> {
    ctx: &'a RewriteCtx,
    diags: &'a mut Diagnostics,
    locals: HashSet<String>,
}

impl Rewriter<'_> {
    fn error(&mut self, code: &'static str, msg: String, span: Span) {
        let mut d = crate::diagnostics::Diagnostic::error(code, msg, span);
        d.file = Some(self.ctx.file.clone());
        d.source = Some(self.ctx.source.clone());
        self.diags.push(d);
    }

    fn mangled_own(&self, nama: &str) -> String {
        format!("{}{}", self.ctx.prefix, nama)
    }

    /// Selesaikan jalur modul `mod::nama` menjadi nama mangled,
    /// dengan pemeriksaan visibilitas pub.
    fn resolve_module_path(&mut self, path: &[Ident]) -> Option<String> {
        if path.len() < 2 {
            return None;
        }
        let mod_name = &path[0].name;
        let exports = self.ctx.sub_exports.get(mod_name)?;
        let target = &path[path.len() - 1].name;
        // Jalur bersarang mod::sub::nama: nama mangled dibangun dari
        // prefix; visibilitas diperiksa pada tingkat pertama saja
        // untuk item langsung, sisanya lewat ekspor submodule.
        if path.len() == 2 {
            match exports.get(target) {
                Some(mangled) => Some(mangled.clone()),
                None => {
                    self.error(
                        "E0402",
                        format!(
                            "'{}' tidak ditemukan atau tidak pub di modul '{}'",
                            target, mod_name
                        ),
                        path[1].span,
                    );
                    None
                }
            }
        } else {
            let mut mangled = format!("{}{}", self.ctx.prefix, mod_name);
            for seg in &path[1..] {
                mangled.push_str("__");
                mangled.push_str(&seg.name);
            }
            Some(mangled)
        }
    }

    fn rewrite_item(&mut self, item: &mut Item) {
        match &mut item.kind {
            ItemKind::Fn {
                name,
                params,
                ret,
                body,
                ..
            } => {
                for p in params.iter_mut() {
                    self.rewrite_type(&mut p.ty);
                }
                if let Some(t) = ret {
                    self.rewrite_type(t);
                }
                self.locals = params.iter().map(|p| p.name.name.clone()).collect();
                collect_locals_block(body, &mut self.locals);
                self.rewrite_block(body);
                self.locals.clear();
                name.name = self.mangled_own(&name.name);
            }
            ItemKind::Struct { name, fields, .. } => {
                for f in fields.iter_mut() {
                    self.rewrite_type(&mut f.ty);
                }
                name.name = self.mangled_own(&name.name);
            }
            ItemKind::Enum { name, variants, .. } => {
                for v in variants.iter_mut() {
                    for t in v.fields.iter_mut() {
                        self.rewrite_type(t);
                    }
                }
                name.name = self.mangled_own(&name.name);
            }
            ItemKind::Impl {
                target, methods, ..
            } => {
                self.rewrite_type(target);
                for m in methods.iter_mut() {
                    for p in m.params.iter_mut() {
                        if !p.is_self {
                            self.rewrite_type(&mut p.ty);
                        }
                    }
                    if let Some(t) = &mut m.ret {
                        self.rewrite_type(t);
                    }
                    self.locals = m.params.iter().map(|p| p.name.name.clone()).collect();
                    collect_locals_block(&m.body, &mut self.locals);
                    self.rewrite_block(&mut m.body);
                    self.locals.clear();
                }
            }
            _ => {}
        }
    }

    fn rewrite_type(&mut self, ty: &mut Type) {
        if let TypeKind::Ref { inner, .. } | TypeKind::Ptr { inner, .. } = &mut ty.kind {
            self.rewrite_type(inner);
            return;
        }
        if let TypeKind::FnPtr { params, ret } = &mut ty.kind {
            for p in params.iter_mut() {
                self.rewrite_type(p);
            }
            if let Some(r) = ret {
                self.rewrite_type(r);
            }
            return;
        }
        let TypeKind::Named { path, args } = &mut ty.kind else {
            return;
        };
        for a in args.iter_mut() {
            self.rewrite_type(a);
        }
        if path.len() == 1 {
            let nama = path[0].name.clone();
            if self.ctx.own.contains_key(&nama) {
                path[0].name = self.mangled_own(&nama);
            } else if let Some(mangled) = self.ctx.aliases.get(&nama) {
                path[0].name = mangled.clone();
            }
        } else if self.ctx.sub_exports.contains_key(&path[0].name) {
            if let Some(mangled) = self.resolve_module_path(path) {
                let span = path[0].span;
                *path = vec![Ident {
                    name: mangled,
                    span,
                }];
            }
        }
    }

    fn rewrite_block(&mut self, block: &mut Block) {
        for stmt in &mut block.stmts {
            self.rewrite_stmt(stmt);
        }
    }

    fn rewrite_stmt(&mut self, stmt: &mut Stmt) {
        match stmt {
            Stmt::Let { ty, init, .. } => {
                if let Some(t) = ty {
                    self.rewrite_type(t);
                }
                if let Some(e) = init {
                    self.rewrite_expr(e);
                }
            }
            Stmt::Const { ty, init, .. } => {
                self.rewrite_type(ty);
                self.rewrite_expr(init);
            }
            Stmt::Expr { expr, .. } => self.rewrite_expr(expr),
            Stmt::Return { value, .. } => {
                if let Some(e) = value {
                    self.rewrite_expr(e);
                }
            }
            Stmt::While { cond, body, .. } => {
                self.rewrite_expr(cond);
                self.rewrite_block(body);
            }
            Stmt::Loop { body, .. } => self.rewrite_block(body),
            Stmt::For { iter, body, .. } => {
                self.rewrite_expr(iter);
                self.rewrite_block(body);
            }
            Stmt::Break { .. } | Stmt::Continue { .. } => {}
        }
    }

    fn rewrite_expr(&mut self, e: &mut Expr) {
        match e {
            Expr::Var(id) => {
                if !self.locals.contains(&id.name) {
                    if self.ctx.own.contains_key(&id.name) {
                        id.name = self.mangled_own(&id.name.clone());
                    } else if let Some(mangled) = self.ctx.aliases.get(&id.name) {
                        id.name = mangled.clone();
                    }
                }
            }
            Expr::Path(path, span) => {
                let span = *span;
                if path.len() == 2 && matches!(path[0].name.as_str(), "Vec" | "Map" | "Option") {
                    return;
                }
                if self.ctx.sub_exports.contains_key(&path[0].name) {
                    // mod::nama (fungsi/tipe) atau mod::Enum::Varian
                    if path.len() == 2 {
                        if let Some(mangled) = self.resolve_module_path(path) {
                            *e = Expr::Var(Ident {
                                name: mangled,
                                span,
                            });
                        }
                    } else {
                        let enum_path = path[..path.len() - 1].to_vec();
                        if let Some(mangled) = self.resolve_module_path(&enum_path) {
                            let variant = path[path.len() - 1].clone();
                            *path = vec![
                                Ident {
                                    name: mangled,
                                    span,
                                },
                                variant,
                            ];
                        }
                    }
                } else if self.ctx.own.contains_key(&path[0].name) {
                    path[0].name = self.mangled_own(&path[0].name.clone());
                } else if let Some(mangled) = self.ctx.aliases.get(&path[0].name) {
                    path[0].name = mangled.clone();
                }
            }
            Expr::StructLit { path, fields, .. } => {
                if path.len() == 1 {
                    let nama = path[0].name.clone();
                    if self.ctx.own.contains_key(&nama) {
                        path[0].name = self.mangled_own(&nama);
                    } else if let Some(mangled) = self.ctx.aliases.get(&nama) {
                        path[0].name = mangled.clone();
                    }
                } else if self.ctx.sub_exports.contains_key(&path[0].name) {
                    if let Some(mangled) = self.resolve_module_path(path) {
                        let span = path[0].span;
                        *path = vec![Ident {
                            name: mangled,
                            span,
                        }];
                    }
                }
                for (_, v) in fields.iter_mut() {
                    self.rewrite_expr(v);
                }
            }
            Expr::Binary { lhs, rhs, .. } => {
                self.rewrite_expr(lhs);
                self.rewrite_expr(rhs);
            }
            Expr::Unary { operand, .. } => self.rewrite_expr(operand),
            Expr::Call { callee, args, .. } => {
                self.rewrite_expr(callee);
                for a in args.iter_mut() {
                    self.rewrite_expr(a);
                }
            }
            Expr::Method { receiver, args, .. } => {
                self.rewrite_expr(receiver);
                for a in args.iter_mut() {
                    self.rewrite_expr(a);
                }
            }
            Expr::Field { base, .. } => self.rewrite_expr(base),
            Expr::Index { base, index, .. } => {
                self.rewrite_expr(base);
                self.rewrite_expr(index);
            }
            Expr::Assign { target, value, .. } => {
                self.rewrite_expr(target);
                self.rewrite_expr(value);
            }
            Expr::Range { start, end, .. } => {
                self.rewrite_expr(start);
                if let Some(end) = end {
                    self.rewrite_expr(end);
                }
            }
            Expr::If {
                cond, then, else_, ..
            } => {
                self.rewrite_expr(cond);
                self.rewrite_block(then);
                if let Some(els) = else_ {
                    self.rewrite_expr(els);
                }
            }
            Expr::Block(b, _) => self.rewrite_block(b),
            Expr::Match {
                scrutinee, arms, ..
            } => {
                self.rewrite_expr(scrutinee);
                for arm in arms.iter_mut() {
                    self.rewrite_pattern(&mut arm.pattern);
                    self.rewrite_expr(&mut arm.body);
                }
            }
            Expr::ArrayLit(elems, _) => {
                for el in elems.iter_mut() {
                    self.rewrite_expr(el);
                }
            }
            Expr::Closure { params, body, .. } => {
                for p in params.iter() {
                    self.locals.insert(p.name.name.clone());
                }
                self.rewrite_block(body);
                for p in params.iter() {
                    self.locals.remove(&p.name.name);
                }
            }
            Expr::Await(e, _) => self.rewrite_expr(e),
            Expr::Literal(..) | Expr::Error(_) => {}
        }
    }

    fn rewrite_pattern(&mut self, p: &mut Pattern) {
        if let Pattern::Variant { path, bindings, .. } = p {
            if !(path.len() == 2 && path[0].name == "Option") {
                if self.ctx.sub_exports.contains_key(&path[0].name) && path.len() >= 3 {
                    let enum_path = path[..path.len() - 1].to_vec();
                    if let Some(mangled) = self.resolve_module_path(&enum_path) {
                        let variant = path[path.len() - 1].clone();
                        let span = path[0].span;
                        *path = vec![
                            Ident {
                                name: mangled,
                                span,
                            },
                            variant,
                        ];
                    }
                } else if self.ctx.own.contains_key(&path[0].name) {
                    path[0].name = self.mangled_own(&path[0].name.clone());
                } else if let Some(mangled) = self.ctx.aliases.get(&path[0].name) {
                    path[0].name = mangled.clone();
                }
            }
            for b in bindings.iter_mut() {
                self.rewrite_pattern(b);
            }
        }
    }
}

fn collect_locals_block(block: &Block, locals: &mut HashSet<String>) {
    for stmt in &block.stmts {
        match stmt {
            Stmt::Let { name, init, .. } => {
                locals.insert(name.name.clone());
                if let Some(e) = init {
                    collect_locals_expr(e, locals);
                }
            }
            Stmt::Const { name, init, .. } => {
                locals.insert(name.name.clone());
                collect_locals_expr(init, locals);
            }
            Stmt::Expr { expr, .. } => collect_locals_expr(expr, locals),
            Stmt::Return { value: Some(e), .. } => collect_locals_expr(e, locals),
            Stmt::While { cond, body, .. } => {
                collect_locals_expr(cond, locals);
                collect_locals_block(body, locals);
            }
            Stmt::Loop { body, .. } => collect_locals_block(body, locals),
            Stmt::For {
                var, iter, body, ..
            } => {
                locals.insert(var.name.clone());
                collect_locals_expr(iter, locals);
                collect_locals_block(body, locals);
            }
            _ => {}
        }
    }
}

fn collect_locals_expr(e: &Expr, locals: &mut HashSet<String>) {
    match e {
        Expr::Match {
            scrutinee, arms, ..
        } => {
            collect_locals_expr(scrutinee, locals);
            for arm in arms {
                collect_pattern_locals(&arm.pattern, locals);
                collect_locals_expr(&arm.body, locals);
            }
        }
        Expr::Block(b, _) => collect_locals_block(b, locals),
        Expr::If {
            cond, then, else_, ..
        } => {
            collect_locals_expr(cond, locals);
            collect_locals_block(then, locals);
            if let Some(els) = else_ {
                collect_locals_expr(els, locals);
            }
        }
        Expr::Binary { lhs, rhs, .. } => {
            collect_locals_expr(lhs, locals);
            collect_locals_expr(rhs, locals);
        }
        Expr::Unary { operand, .. } => collect_locals_expr(operand, locals),
        Expr::Call { callee, args, .. } => {
            collect_locals_expr(callee, locals);
            for a in args {
                collect_locals_expr(a, locals);
            }
        }
        Expr::Method { receiver, args, .. } => {
            collect_locals_expr(receiver, locals);
            for a in args {
                collect_locals_expr(a, locals);
            }
        }
        Expr::Field { base, .. } => collect_locals_expr(base, locals),
        Expr::Index { base, index, .. } => {
            collect_locals_expr(base, locals);
            collect_locals_expr(index, locals);
        }
        Expr::Assign { target, value, .. } => {
            collect_locals_expr(target, locals);
            collect_locals_expr(value, locals);
        }
        Expr::Range { start, end, .. } => {
            collect_locals_expr(start, locals);
            if let Some(end) = end {
                collect_locals_expr(end, locals);
            }
        }
        Expr::StructLit { fields, .. } => {
            for (_, v) in fields {
                collect_locals_expr(v, locals);
            }
        }
        Expr::ArrayLit(elems, _) => {
            for el in elems {
                collect_locals_expr(el, locals);
            }
        }
        _ => {}
    }
}

fn collect_pattern_locals(p: &Pattern, locals: &mut HashSet<String>) {
    match p {
        Pattern::Binding(id) => {
            locals.insert(id.name.clone());
        }
        Pattern::Variant { bindings, .. } => {
            for b in bindings {
                collect_pattern_locals(b, locals);
            }
        }
        _ => {}
    }
}
