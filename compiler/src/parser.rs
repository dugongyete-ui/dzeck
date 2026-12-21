//! Parser DZECK — recursive descent.
//!
//! Parser membaca aliran [`Token`] hasil lexer dan membangun [`ast::Item`]
//! (AST). Teknik yang dipakai adalah *recursive descent* dengan fungsi
//! terpisah per tingkat presedensi, sehingga grammar mudah dipetakan
//! langsung dari `docs/GRAMMAR.md`.
//!
//! Fitur penting:
//!
//! - **Pemulihan kesalahan**: parser tidak berhenti pada kesalahan
//!   pertama. Simpul `Expr::Error` dan *panic-mode sync* (lompat ke `;`
//!   atau `}`) membuat parser melanjutkan dan mengumpulkan sebanyak
//!   mungkin diagnostik.
//! - **Kata kunci cadangan** menghasilkan pesan khusus yang menjelaskan
//!   bahwa fitur tersebut milik fase pengembangan berikutnya.
//! - Ekspresi ekor blok (tanpa `;`) dan `;` opsional untuk ekspresi
//!   blok-seperti (`if`, blok).

use crate::ast::*;
use crate::diagnostics::Diagnostics;
use crate::token::{Span, Token, TokenKind as TK};

// ===== Kode diagnostik parser =====
const E_TAK_TERDUGA: &str = "E0101";
const E_DIDUGA: &str = "E0102";
const E_CADANGAN: &str = "E0103";
const E_KEDALAMAN: &str = "E0104";

/// Batas kedalaman rekursi parser (kurung, blok, if, uner, penugasan
/// berantai). Tanpa batas ini masukan seperti 5.000 kurung bersarang
/// membuat compiler kehabisan stack dan abort, bukan memberi
/// diagnostik. 256 jauh di atas kedalaman program wajar.
const MAX_DEPTH: usize = 128;

/// Batas panjang rantai operator satu tingkat presedensi
/// (mis. `1 + 1 + 1 + ...`). Rantai yang lebih panjang membuat AST
/// sangat dalam dan tahap berikutnya rekursi sedalam itu.
const MAX_CHAIN: usize = 512;

/// Parse aliran token menjadi daftar item tingkat atas beserta
/// diagnostik.
pub fn parse(tokens: Vec<Token>) -> (Vec<Item>, Diagnostics) {
    let mut p = Parser {
        tokens,
        pos: 0,
        diags: Diagnostics::new(),
        depth: 0,
        depth_reported: false,
        variadic: false,
    };
    let items = p.parse_items();
    if p.depth_reported {
        // Sesudah batas kedalaman terlampaui, kesalahan berikutnya
        // hampir selalu turunan pemulihan; tampilkan sampai E0104 saja.
        let mut bersih = Diagnostics::new();
        for d in p.diags.items() {
            let kedalaman = d.code == E_KEDALAMAN;
            bersih.push(d.clone());
            if kedalaman {
                break;
            }
        }
        p.diags = bersih;
    }
    (items, p.diags)
}

struct Parser {
    tokens: Vec<Token>,
    pos: usize,
    diags: Diagnostics,
    depth: usize,
    depth_reported: bool,
    variadic: bool,
}

impl Parser {
    // ===== Utilitas dasar =====

    fn cur(&self) -> &Token {
        &self.tokens[self.pos]
    }

    fn kind(&self) -> &TK {
        &self.cur().kind
    }

    fn span(&self) -> Span {
        self.cur().span
    }

    fn report_depth(&mut self, span: Span) {
        if !self.depth_reported {
            self.depth_reported = true;
            self.diags.error(
                E_KEDALAMAN,
                format!(
                    "kode bersarang/rantai operator terlalu dalam (batas {} tingkat rekursi, {} rantai operator); pecah menjadi variabel atau fungsi pembantu",
                    MAX_DEPTH, MAX_CHAIN
                ),
                span,
            );
        }
    }

    /// Masuk satu tingkat rekursi; `false` bila batas terlampaui.
    fn enter_depth(&mut self) -> bool {
        if self.depth >= MAX_DEPTH {
            let span = self.span();
            self.report_depth(span);
            return false;
        }
        self.depth += 1;
        true
    }

    fn leave_depth(&mut self) {
        self.depth = self.depth.saturating_sub(1);
    }

    /// `true` bila rantai operator sudah melewati batas; pemanggil
    /// tetap mengonsumsi token sisanya tetapi berhenti membangun AST
    /// yang semakin dalam.
    fn chain_too_long(&mut self, count: usize, span: Span) -> bool {
        if count > MAX_CHAIN {
            self.report_depth(span);
            true
        } else {
            false
        }
    }

    /// Konsumsi dan kembalikan token sekarang. Tidak pernah melewati
    /// token `Eof` terakhir.
    fn bump(&mut self) -> Token {
        let t = self.tokens[self.pos].clone();
        if self.pos + 1 < self.tokens.len() {
            self.pos += 1;
        }
        t
    }

    fn at(&self, k: TK) -> bool {
        *self.kind() == k
    }

    fn eat(&mut self, k: TK) -> bool {
        if self.at(k) {
            self.bump();
            true
        } else {
            false
        }
    }

    /// Minta token tertentu; jika tidak cocok, catat diagnostik
    /// (tanpa memindai posisi — pemanggil yang memutuskan pemulihan).
    fn expect(&mut self, k: TK, deskripsi: &str) -> Option<Token> {
        if self.at(k) {
            Some(self.bump())
        } else {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!("diduga {}, ditemukan {}", deskripsi, t.kind.describe()),
                t.span,
            );
            None
        }
    }

    /// Minta '>' penutup generik. `Vec<i32>=` tanpa spasi ter-lex
    /// sebagai `>=`; pecah token itu menjadi '>' + '='.
    fn expect_gt(&mut self, deskripsi: &str) -> Option<Token> {
        if self.at(TK::GtEq) {
            let t = self.cur().clone();
            self.tokens[self.pos].kind = TK::Assign;
            self.tokens[self.pos].lexeme = "=".to_string();
            self.tokens[self.pos].span = Span::new(t.span.line, t.span.col + 1);
            return Some(Token {
                kind: TK::Gt,
                lexeme: ">".to_string(),
                span: t.span,
            });
        }
        self.expect(TK::Gt, deskripsi)
    }

    /// Minta pengidentifikasi; beri pesan khusus bila yang ditemukan
    /// adalah kata kunci cadangan.
    fn expect_ident(&mut self, apa: &str) -> Option<Ident> {
        match self.kind().clone() {
            TK::Ident(name) => {
                let span = self.span();
                self.bump();
                Some(Ident { name, span })
            }
            TK::Reserved(kw) => {
                let span = self.span();
                self.diags.error(
                    E_CADANGAN,
                    format!(
                        "kata kunci '{}' dicadangkan untuk fase pengembangan berikutnya",
                        kw
                    ),
                    span,
                );
                None
            }
            lain => {
                let span = self.span();
                self.diags.error(
                    E_DIDUGA,
                    format!("diduga nama {}, ditemukan {}", apa, lain.describe()),
                    span,
                );
                None
            }
        }
    }

    /// Pemulihan mode-panik: lompat ke akhir pernyataan berikutnya
    /// (`;` dikonsumsi, `}` dan akhir berkas tidak). Selalu menjamin
    /// kemajuan minimal satu token.
    fn sync(&mut self) {
        let awal = self.pos;
        while !self.at(TK::Semi) && !self.at(TK::RBrace) && !self.at(TK::Eof) {
            self.bump();
        }
        if self.at(TK::Semi) {
            self.bump();
        }
        if self.pos == awal {
            self.bump();
        }
    }

    /// Apakah token sekarang boleh memulai ekspresi? `izinkan_blok`
    /// mengatur apakah `{` dianggap awal blok-ekspresi (tidak pada
    /// posisi batas rentang agar `for i in x.. {` tidak ambigu).
    fn bisa_mulai_expr(&self, izinkan_blok: bool) -> bool {
        match self.kind() {
            TK::Int { .. }
            | TK::Float { .. }
            | TK::Str { .. }
            | TK::Char { .. }
            | TK::Ident(_)
            | TK::TrueKw
            | TK::FalseKw
            | TK::LParen
            | TK::IfKw
            | TK::MatchKw
            | TK::SelfKw
            | TK::LBracket
            | TK::Not
            | TK::Star
            | TK::Amp
            | TK::Minus => true,
            TK::LBrace => izinkan_blok,
            _ => false,
        }
    }

    // ===== Item tingkat atas =====

    fn parse_items(&mut self) -> Vec<Item> {
        let mut items = Vec::new();
        while !self.at(TK::Eof) {
            let sebelum = self.pos;
            let pub_ = self.eat(TK::PubKw);
            let is_async = matches!(self.kind(), TK::Ident(n) if n == "async");
            if is_async {
                self.bump();
            }
            let item = if self.at(TK::FnKw) {
                self.parse_fn(pub_)
            } else if self.at(TK::ExternKw) {
                self.parse_extern()
            } else if self.at(TK::StructKw) {
                self.parse_struct(pub_)
            } else if self.at(TK::EnumKw) {
                self.parse_enum(pub_)
            } else if self.at(TK::ImplKw) {
                self.parse_impl()
            } else if self.at(TK::ModKw) {
                self.parse_mod(pub_)
            } else if self.at(TK::UseKw) {
                self.parse_use()
            } else if let TK::Reserved(kw) = self.kind().clone() {
                let span = self.span();
                self.diags.error(
                    E_CADANGAN,
                    format!(
                        "kata kunci '{}' dicadangkan untuk fase pengembangan berikutnya",
                        kw
                    ),
                    span,
                );
                self.sync();
                None
            } else {
                let t = self.cur().clone();
                self.diags.error(
                    E_TAK_TERDUGA,
                    format!(
                        "diduga item tingkat atas (fn/struct/enum/impl/extern/mod/use), ditemukan {}",
                        t.kind.describe()
                    ),
                    t.span,
                );
                self.sync();
                None
            };
            if let Some(item) = item {
                if is_async {
                    // async fn f(x) -> T  ==>  fn __async_f(x) -> T + wrapper
                    // fn f(x) -> i64 { return thread_spawn(__async_f, x); }
                    if let ItemKind::Fn {
                        pub_,
                        name,
                        type_params,
                        params,
                        ret,
                        body,
                    } = item.kind
                    {
                        let span = item.span;
                        let inner_name = format!("__async_{}", name.name);
                        let arg = params
                            .first()
                            .map(|p| p.name.name.clone())
                            .unwrap_or_default();
                        items.push(Item {
                            kind: ItemKind::Fn {
                                pub_: false,
                                name: Ident {
                                    name: inner_name.clone(),
                                    span,
                                },
                                type_params,
                                params: params.clone(),
                                ret,
                                body,
                            },
                            span,
                            origin: None,
                        });
                        let wrapper_body = Block {
                            stmts: vec![Stmt::Return {
                                value: Some(Expr::Call {
                                    callee: Box::new(Expr::Var(Ident {
                                        name: "thread_spawn".to_string(),
                                        span,
                                    })),
                                    args: vec![
                                        Expr::Var(Ident {
                                            name: inner_name,
                                            span,
                                        }),
                                        Expr::Var(Ident { name: arg, span }),
                                    ],
                                    span,
                                }),
                                span,
                            }],
                            span,
                        };
                        items.push(Item {
                            kind: ItemKind::Fn {
                                pub_,
                                name,
                                type_params: Vec::new(),
                                params,
                                ret: Some(Type {
                                    kind: TypeKind::Named {
                                        path: vec![Ident {
                                            name: "i64".to_string(),
                                            span,
                                        }],
                                        args: Vec::new(),
                                    },
                                    span,
                                }),
                                body: wrapper_body,
                            },
                            span,
                            origin: None,
                        });
                    }
                } else {
                    items.push(item);
                }
            }
            if self.pos == sebelum {
                self.bump();
            }
        }
        items
    }

    /// Parameter generik `<T, U>`; kosong bila tidak ada.
    fn parse_type_params(&mut self) -> Option<Vec<Ident>> {
        let mut params = Vec::new();
        if self.eat(TK::Lt) {
            loop {
                params.push(self.expect_ident("parameter generik")?);
                if !self.eat(TK::Comma) {
                    break;
                }
                if self.at(TK::Gt) {
                    break;
                }
            }
            self.expect_gt("'>' untuk menutup parameter generik")?;
        }
        Some(params)
    }

    /// Daftar parameter `(a: i32, b: String)` atau `(self, ...)`.
    fn parse_params(&mut self) -> Option<Vec<Param>> {
        self.expect(TK::LParen, "'('")?;
        let mut params = Vec::new();
        if !self.at(TK::RParen) {
            loop {
                let pspan = self.span();
                if self.eat(TK::Ellipsis) {
                    self.variadic = true;
                    break;
                }
                if self.eat(TK::SelfKw) {
                    params.push(Param {
                        name: Ident {
                            name: "self".to_string(),
                            span: pspan,
                        },
                        ty: Type {
                            kind: TypeKind::Named {
                                path: vec![Ident {
                                    name: "Self".to_string(),
                                    span: pspan,
                                }],
                                args: Vec::new(),
                            },
                            span: pspan,
                        },
                        is_self: true,
                        span: pspan,
                    });
                } else {
                    let pname = self.expect_ident("parameter")?;
                    self.expect(TK::Colon, "':'")?;
                    let pty = self.parse_type()?;
                    params.push(Param {
                        name: pname,
                        ty: pty,
                        is_self: false,
                        span: pspan,
                    });
                }
                if !self.eat(TK::Comma) {
                    break;
                }
                if self.at(TK::RParen) {
                    break; // koma buntut diizinkan
                }
            }
        }
        self.expect(TK::RParen, "')'")?;
        Some(params)
    }

    fn parse_ret(&mut self) -> Option<Option<Type>> {
        if self.eat(TK::Arrow) {
            Some(Some(self.parse_type()?))
        } else {
            Some(None)
        }
    }

    fn parse_fn(&mut self, pub_: bool) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'fn'
        let name = self.expect_ident("fungsi")?;
        let type_params = self.parse_type_params()?;
        let params = self.parse_params()?;
        let ret = self.parse_ret()?;
        let body = self.parse_block()?;
        Some(Item {
            kind: ItemKind::Fn {
                pub_,
                name,
                type_params,
                params,
                ret,
                body,
            },
            span,
            origin: None,
        })
    }

    fn parse_struct(&mut self, pub_: bool) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'struct'
        let name = self.expect_ident("struct")?;
        let type_params = self.parse_type_params()?;
        self.expect(TK::LBrace, "'{' untuk membuka struct")?;
        let mut fields = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let fspan = self.span();
            let fpub = self.eat(TK::PubKw);
            let fname = self.expect_ident("field struct")?;
            self.expect(TK::Colon, "':'")?;
            let fty = self.parse_type()?;
            fields.push(StructField {
                pub_: fpub,
                name: fname,
                ty: fty,
                span: fspan,
            });
            if !self.eat(TK::Comma) {
                break;
            }
        }
        self.expect(TK::RBrace, "'}' untuk menutup struct")?;
        Some(Item {
            kind: ItemKind::Struct {
                pub_,
                name,
                type_params,
                fields,
            },
            span,
            origin: None,
        })
    }

    fn parse_enum(&mut self, pub_: bool) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'enum'
        let name = self.expect_ident("enum")?;
        let type_params = self.parse_type_params()?;
        self.expect(TK::LBrace, "'{' untuk membuka enum")?;
        let mut variants = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let vspan = self.span();
            let vname = self.expect_ident("varian enum")?;
            let mut fields = Vec::new();
            if self.eat(TK::LParen) {
                if !self.at(TK::RParen) {
                    loop {
                        fields.push(self.parse_type()?);
                        if !self.eat(TK::Comma) {
                            break;
                        }
                        if self.at(TK::RParen) {
                            break;
                        }
                    }
                }
                self.expect(TK::RParen, "')'")?;
            }
            variants.push(EnumVariant {
                name: vname,
                fields,
                span: vspan,
            });
            if !self.eat(TK::Comma) {
                break;
            }
        }
        self.expect(TK::RBrace, "'}' untuk menutup enum")?;
        Some(Item {
            kind: ItemKind::Enum {
                pub_,
                name,
                type_params,
                variants,
            },
            span,
            origin: None,
        })
    }

    fn parse_impl(&mut self) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'impl'
        let type_params = self.parse_type_params()?;
        let target = self.parse_type()?;
        self.expect(TK::LBrace, "'{' untuk membuka impl")?;
        let mut methods = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let sebelum = self.pos;
            let mpub = self.eat(TK::PubKw);
            if self.at(TK::FnKw) {
                let mspan = self.span();
                self.bump();
                let name = self.expect_ident("metode")?;
                let mtype_params = self.parse_type_params()?;
                let params = self.parse_params()?;
                let ret = self.parse_ret()?;
                let body = self.parse_block()?;
                methods.push(Method {
                    pub_: mpub,
                    name,
                    type_params: mtype_params,
                    params,
                    ret,
                    body,
                    span: mspan,
                });
            } else {
                let t = self.cur().clone();
                self.diags.error(
                    E_TAK_TERDUGA,
                    format!(
                        "di dalam impl hanya metode 'fn' yang diizinkan, ditemukan {}",
                        t.kind.describe()
                    ),
                    t.span,
                );
                self.sync();
            }
            if self.pos == sebelum {
                self.bump();
            }
        }
        self.expect(TK::RBrace, "'}' untuk menutup impl")?;
        Some(Item {
            kind: ItemKind::Impl {
                type_params,
                target,
                methods,
            },
            span,
            origin: None,
        })
    }

    fn parse_mod(&mut self, pub_: bool) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'mod'
        let name = self.expect_ident("modul")?;
        self.expect(TK::Semi, "';' sesudah deklarasi modul")?;
        Some(Item {
            kind: ItemKind::Mod { pub_, name },
            span,
            origin: None,
        })
    }

    fn parse_use(&mut self) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'use'
        let mut path = vec![self.expect_ident("jalur use")?];
        while self.eat(TK::ColonColon) {
            path.push(self.expect_ident("jalur use")?);
        }
        self.expect(TK::Semi, "';' sesudah use")?;
        Some(Item {
            kind: ItemKind::Use { path },
            span,
            origin: None,
        })
    }

    /// Blok FFI `extern "C" { fn nama(...) -> Tipe; ... }` (Fase 3).
    fn parse_extern(&mut self) -> Option<Item> {
        let span = self.span();
        self.bump(); // 'extern'
        let abi = match self.kind().clone() {
            TK::Str { value, .. } => {
                self.bump();
                value
            }
            lain => {
                let tspan = self.span();
                self.diags.error(
                    E_DIDUGA,
                    format!(
                        "diduga nama ABI berupa string, mis. extern \"C\", ditemukan {}",
                        lain.describe()
                    ),
                    tspan,
                );
                return None;
            }
        };
        self.expect(TK::LBrace, "'{' untuk membuka blok extern")?;
        let mut fns = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let sebelum = self.pos;
            if self.at(TK::FnKw) {
                let fspan = self.span();
                self.bump();
                let name = self.expect_ident("fungsi asing")?;
                self.variadic = false;
                let params = self.parse_params()?;
                let variadic = self.variadic;
                let ret = self.parse_ret()?;
                self.expect(TK::Semi, "';' sesudah deklarasi fungsi asing")?;
                fns.push(ExternFn {
                    name,
                    params,
                    ret,
                    variadic,
                    span: fspan,
                });
            } else {
                let t = self.cur().clone();
                self.diags.error(
                    E_TAK_TERDUGA,
                    format!(
                        "di dalam blok extern hanya deklarasi 'fn' yang diizinkan, ditemukan {}",
                        t.kind.describe()
                    ),
                    t.span,
                );
                self.sync();
            }
            if self.pos == sebelum {
                self.bump();
            }
        }
        self.expect(TK::RBrace, "'}' untuk menutup blok extern")?;
        Some(Item {
            kind: ItemKind::Extern { abi, fns },
            span,
            origin: None,
        })
    }

    fn parse_type(&mut self) -> Option<Type> {
        let span = self.span();
        if self.eat(TK::Amp) {
            let mutable = self.eat(TK::MutKw);
            let inner = self.parse_type()?;
            return Some(Type {
                kind: TypeKind::Ref {
                    mutable,
                    inner: Box::new(inner),
                },
                span,
            });
        }
        if self.eat(TK::Star) {
            let mutable = if self.eat(TK::MutKw) {
                true
            } else {
                self.eat(TK::ConstKw);
                false
            };
            let inner = self.parse_type()?;
            return Some(Type {
                kind: TypeKind::Ptr {
                    mutable,
                    inner: Box::new(inner),
                },
                span,
            });
        }
        if self.eat(TK::FnKw) {
            self.expect(TK::LParen, "'(' sesudah fn pada tipe pointer fungsi")?;
            let mut params = Vec::new();
            if !self.at(TK::RParen) {
                loop {
                    params.push(self.parse_type()?);
                    if !self.eat(TK::Comma) {
                        break;
                    }
                }
            }
            self.expect(TK::RParen, "')'")?;
            let ret = if self.eat(TK::Arrow) {
                Some(Box::new(self.parse_type()?))
            } else {
                None
            };
            return Some(Type {
                kind: TypeKind::FnPtr { params, ret },
                span,
            });
        }
        match self.kind().clone() {
            TK::Ident(name) => {
                self.bump();
                let mut path = vec![Ident { name, span }];
                while self.eat(TK::ColonColon) {
                    path.push(self.expect_ident("nama tipe")?);
                }
                let mut args = Vec::new();
                if self.eat(TK::Lt) {
                    loop {
                        args.push(self.parse_type()?);
                        if !self.eat(TK::Comma) {
                            break;
                        }
                        if self.at(TK::Gt) {
                            break;
                        }
                    }
                    self.expect_gt("'>' untuk menutup argumen generik")?;
                }
                Some(Type {
                    kind: TypeKind::Named { path, args },
                    span,
                })
            }
            TK::Reserved(kw) => {
                self.diags.error(
                    E_CADANGAN,
                    format!(
                        "kata kunci '{}' dicadangkan dan belum dapat menjadi nama tipe",
                        kw
                    ),
                    span,
                );
                None
            }
            lain => {
                self.diags.error(
                    E_DIDUGA,
                    format!("diduga nama tipe, ditemukan {}", lain.describe()),
                    span,
                );
                None
            }
        }
    }

    // ===== Pernyataan =====

    fn parse_block(&mut self) -> Option<Block> {
        if !self.enter_depth() {
            self.sync();
            return None;
        }
        let hasil = self.parse_block_inner();
        self.leave_depth();
        hasil
    }

    fn parse_block_inner(&mut self) -> Option<Block> {
        let span = self.span();
        self.expect(TK::LBrace, "'{'")?;
        let mut stmts = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let sebelum = self.pos;
            match self.parse_stmt() {
                Some(s) => stmts.push(s),
                None => self.sync(),
            }
            if self.pos == sebelum {
                // Penjaga anti-putaran-tak-berujung: setiap iterasi
                // wajib mengonsumsi minimal satu token.
                self.bump();
            }
        }
        self.expect(TK::RBrace, "'}'")?;
        Some(Block { stmts, span })
    }

    fn parse_stmt(&mut self) -> Option<Stmt> {
        let span = self.span();
        match self.kind().clone() {
            TK::LetKw => self.parse_let(),
            TK::ConstKw => self.parse_const(),
            TK::WhileKw => {
                self.bump();
                let cond = self.parse_expr();
                let body = self.parse_block()?;
                Some(Stmt::While { cond, body, span })
            }
            TK::LoopKw => {
                self.bump();
                let body = self.parse_block()?;
                Some(Stmt::Loop { body, span })
            }
            TK::ForKw => {
                self.bump();
                let mutable = self.eat(TK::MutKw);
                let var = self.expect_ident("variabel perulangan")?;
                self.expect(TK::InKw, "'in'")?;
                let iter = self.parse_expr();
                let body = self.parse_block()?;
                Some(Stmt::For {
                    var,
                    mutable,
                    iter,
                    body,
                    span,
                })
            }
            TK::BreakKw => {
                self.bump();
                self.eat(TK::Semi);
                Some(Stmt::Break { span })
            }
            TK::ContinueKw => {
                self.bump();
                self.eat(TK::Semi);
                Some(Stmt::Continue { span })
            }
            TK::ReturnKw => {
                self.bump();
                let value = if self.bisa_mulai_expr(true) {
                    Some(self.parse_expr())
                } else {
                    None
                };
                self.eat(TK::Semi);
                Some(Stmt::Return { value, span })
            }
            _ => {
                // Pernyataan ekspresi.
                let expr = self.parse_expr();
                if matches!(expr, Expr::Error(_)) {
                    return None;
                }
                let mut has_semi = false;
                if is_block_like(&expr) {
                    // `;` opsional untuk if/blok.
                    has_semi = self.eat(TK::Semi);
                } else if self.at(TK::Semi) {
                    self.bump();
                    has_semi = true;
                } else if self.at(TK::RBrace) || self.at(TK::Eof) {
                    // Ekspresi ekor blok: `;` boleh dihilangkan.
                } else {
                    let t = self.cur().clone();
                    self.diags.error(
                        E_DIDUGA,
                        format!(
                            "diduga ';' setelah pernyataan, ditemukan {}",
                            t.kind.describe()
                        ),
                        t.span,
                    );
                }
                Some(Stmt::Expr {
                    expr,
                    has_semi,
                    span,
                })
            }
        }
    }

    fn parse_let(&mut self) -> Option<Stmt> {
        let span = self.span();
        self.bump(); // 'let'

        let mutability = if self.eat(TK::MutKw) {
            Mutability::Mutable
        } else {
            Mutability::Immutable
        };

        let name = self.expect_ident("variabel")?;

        let ty = if self.eat(TK::Colon) {
            Some(self.parse_type()?)
        } else {
            None
        };

        let init = if self.eat(TK::Assign) {
            Some(self.parse_expr())
        } else {
            None
        };

        // Tidak menggagalkan pembentukan AST bila hanya `;` yang hilang.
        if !self.eat(TK::Semi) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga ';' untuk menutup 'let', ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
        }

        Some(Stmt::Let {
            mutability,
            name,
            ty,
            init,
            span,
        })
    }

    fn parse_const(&mut self) -> Option<Stmt> {
        let span = self.span();
        self.bump(); // 'const'

        let name = self.expect_ident("konstanta")?;
        self.expect(TK::Colon, "':'")?;
        let ty = self.parse_type()?;
        self.expect(TK::Assign, "'='")?;
        let init = self.parse_expr();

        if !self.eat(TK::Semi) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga ';' untuk menutup 'const', ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
        }

        Some(Stmt::Const {
            name,
            ty,
            init,
            span,
        })
    }

    // ===== Ekspresi (presedensi meningkat ke bawah) =====

    /// Ekspresi penuh.
    fn parse_expr(&mut self) -> Expr {
        if !self.enter_depth() {
            let span = self.span();
            self.sync();
            return Expr::Error(span);
        }
        let hasil = self.parse_assign();
        self.leave_depth();
        hasil
    }

    /// Penugasan `target = nilai` — presedensi terendah, asosiatif kanan.
    fn parse_assign(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_range();
        let compound = match self.kind() {
            TK::PlusEq => Some(BinOp::Add),
            TK::MinusEq => Some(BinOp::Sub),
            TK::StarEq => Some(BinOp::Mul),
            TK::SlashEq => Some(BinOp::Div),
            TK::PercentEq => Some(BinOp::Rem),
            _ => None,
        };
        if let Some(op) = compound {
            self.bump();
            if !self.enter_depth() {
                self.sync();
                return Expr::Error(span);
            }
            let rhs = self.parse_assign();
            self.leave_depth();
            return Expr::Assign {
                target: Box::new(lhs.clone()),
                value: Box::new(Expr::Binary {
                    op,
                    lhs: Box::new(lhs),
                    rhs: Box::new(rhs),
                    span,
                }),
                span,
            };
        }
        if self.at(TK::Assign) {
            self.bump();
            if !self.enter_depth() {
                self.sync();
                return Expr::Error(span);
            }
            let rhs = self.parse_assign();
            self.leave_depth();
            return Expr::Assign {
                target: Box::new(lhs),
                value: Box::new(rhs),
                span,
            };
        }
        lhs
    }

    /// Rentang `a..b`, `a..=b`, `a..`.
    fn parse_range(&mut self) -> Expr {
        let span = self.span();
        let start = self.parse_or();
        if self.at(TK::DotDot) || self.at(TK::DotDotEq) {
            let inclusive = self.at(TK::DotDotEq);
            self.bump();
            let end = if self.bisa_mulai_expr(false) {
                Some(Box::new(self.parse_or()))
            } else {
                None
            };
            return Expr::Range {
                start: Box::new(start),
                end,
                inclusive,
                span,
            };
        }
        start
    }

    /// Rantai operator biner asosiatif kiri satu tingkat presedensi,
    /// dengan batas panjang rantai agar AST tidak terlalu dalam.
    fn parse_binary_chain(
        &mut self,
        mut lhs: Expr,
        span: Span,
        ops: &[(TK, BinOp)],
        next: fn(&mut Self) -> Expr,
    ) -> Expr {
        let mut count = 0usize;
        while let Some(op) = ops
            .iter()
            .find(|(k, _)| self.at(k.clone()))
            .map(|(_, op)| *op)
        {
            self.bump();
            count += 1;
            let rhs = next(self);
            if !self.chain_too_long(count, span) {
                lhs = Expr::Binary {
                    op,
                    lhs: Box::new(lhs),
                    rhs: Box::new(rhs),
                    span,
                };
            }
        }
        lhs
    }

    fn parse_or(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_and();
        self.parse_binary_chain(lhs, span, &[(TK::OrOr, BinOp::Or)], Self::parse_and)
    }

    fn parse_and(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_equality();
        self.parse_binary_chain(lhs, span, &[(TK::AndAnd, BinOp::And)], Self::parse_equality)
    }

    fn parse_equality(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_comparison();
        self.parse_binary_chain(
            lhs,
            span,
            &[(TK::EqEq, BinOp::Eq), (TK::NotEq, BinOp::NotEq)],
            Self::parse_comparison,
        )
    }

    fn parse_comparison(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_additive();
        self.parse_binary_chain(
            lhs,
            span,
            &[
                (TK::Lt, BinOp::Lt),
                (TK::Gt, BinOp::Gt),
                (TK::LtEq, BinOp::LtEq),
                (TK::GtEq, BinOp::GtEq),
            ],
            Self::parse_additive,
        )
    }

    fn parse_additive(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_multiplicative();
        self.parse_binary_chain(
            lhs,
            span,
            &[(TK::Plus, BinOp::Add), (TK::Minus, BinOp::Sub)],
            Self::parse_multiplicative,
        )
    }

    fn parse_multiplicative(&mut self) -> Expr {
        let span = self.span();
        let lhs = self.parse_unary();
        self.parse_binary_chain(
            lhs,
            span,
            &[
                (TK::Star, BinOp::Mul),
                (TK::Slash, BinOp::Div),
                (TK::Percent, BinOp::Rem),
            ],
            Self::parse_unary,
        )
    }

    /// Uner `-x`, `!x`, `&x`, `&mut x`, `*x` (asosiatif kanan).
    fn parse_unary(&mut self) -> Expr {
        let span = self.span();
        if self.at(TK::Amp) {
            self.bump();
            let op = if self.eat(TK::MutKw) {
                UnOp::RefMut
            } else {
                UnOp::Ref
            };
            if !self.enter_depth() {
                self.sync();
                return Expr::Error(span);
            }
            let operand = self.parse_unary();
            self.leave_depth();
            return Expr::Unary {
                op,
                operand: Box::new(operand),
                span,
            };
        }
        if self.at(TK::Star) {
            self.bump();
            if !self.enter_depth() {
                self.sync();
                return Expr::Error(span);
            }
            let operand = self.parse_unary();
            self.leave_depth();
            return Expr::Unary {
                op: UnOp::Deref,
                operand: Box::new(operand),
                span,
            };
        }
        if self.at(TK::Not) || self.at(TK::Minus) {
            let op = if self.at(TK::Not) {
                UnOp::Not
            } else {
                UnOp::Neg
            };
            self.bump();
            if !self.enter_depth() {
                self.sync();
                return Expr::Error(span);
            }
            let operand = self.parse_unary();
            self.leave_depth();
            return Expr::Unary {
                op,
                operand: Box::new(operand),
                span,
            };
        }
        self.parse_postfix()
    }

    /// Pascapes: pemanggilan `f(..)`, metode `x.m(..)`, field `x.f`,
    /// indeks `a[i]`.
    fn parse_postfix(&mut self) -> Expr {
        let span = self.span();
        let mut e = self.parse_primary();
        let mut count = 0usize;
        loop {
            if !self.at(TK::LParen) && !self.at(TK::Dot) && !self.at(TK::LBracket) {
                break;
            }
            count += 1;
            let simpan = !self.chain_too_long(count, span);
            if self.at(TK::LParen) {
                self.bump();
                let args = self.parse_args();
                if simpan {
                    e = Expr::Call {
                        callee: Box::new(e),
                        args,
                        span,
                    };
                }
            } else if self.at(TK::Dot) {
                self.bump();
                let name = match self.expect_ident("field atau metode") {
                    Some(i) => i,
                    None => return Expr::Error(span),
                };
                if self.at(TK::LParen) {
                    self.bump();
                    let args = self.parse_args();
                    if simpan {
                        e = Expr::Method {
                            receiver: Box::new(e),
                            name,
                            args,
                            span,
                        };
                    }
                } else if simpan {
                    e = Expr::Field {
                        base: Box::new(e),
                        name,
                        span,
                    };
                }
            } else if self.at(TK::LBracket) {
                self.bump();
                let index = self.parse_expr();
                if !self.eat(TK::RBracket) {
                    let t = self.cur().clone();
                    self.diags.error(
                        E_DIDUGA,
                        format!(
                            "diduga ']' untuk menutup indeks, ditemukan {}",
                            t.kind.describe()
                        ),
                        t.span,
                    );
                    return Expr::Error(span);
                }
                if simpan {
                    e = Expr::Index {
                        base: Box::new(e),
                        index: Box::new(index),
                        span,
                    };
                }
            } else {
                break;
            }
        }
        e
    }

    /// Daftar argumen dalam kurung; '(' sudah dikonsumsi pemanggil.
    fn parse_args(&mut self) -> Vec<Expr> {
        let mut args = Vec::new();
        if !self.at(TK::RParen) {
            loop {
                args.push(self.parse_expr());
                if !self.eat(TK::Comma) {
                    break;
                }
                if self.at(TK::RParen) {
                    break; // koma buntut diizinkan
                }
            }
        }
        if !self.eat(TK::RParen) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga ')' untuk menutup daftar argumen, ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
        }
        args
    }

    fn parse_primary(&mut self) -> Expr {
        let span = self.span();
        match self.kind().clone() {
            TK::Int { value, suffix } => {
                self.bump();
                Expr::Literal(Literal::Int { value, suffix }, span)
            }
            TK::Float { value, suffix } => {
                self.bump();
                Expr::Literal(Literal::Float { value, suffix }, span)
            }
            TK::Str { value, raw } => {
                self.bump();
                Expr::Literal(Literal::Str { value, raw }, span)
            }
            TK::Char { value } => {
                self.bump();
                Expr::Literal(Literal::Char(value), span)
            }
            TK::TrueKw => {
                self.bump();
                Expr::Literal(Literal::Bool(true), span)
            }
            TK::FalseKw => {
                self.bump();
                Expr::Literal(Literal::Bool(false), span)
            }
            TK::Pipe => {
                self.bump();
                let mut params = Vec::new();
                if !self.at(TK::Pipe) {
                    loop {
                        let pspan = self.span();
                        let Some(pname) = self.expect_ident("parameter closure") else {
                            return Expr::Error(span);
                        };
                        let pty = if self.eat(TK::Colon) {
                            match self.parse_type() {
                                Some(t) => t,
                                None => return Expr::Error(span),
                            }
                        } else {
                            Type {
                                kind: TypeKind::Named {
                                    path: vec![Ident {
                                        name: "i64".to_string(),
                                        span: pspan,
                                    }],
                                    args: Vec::new(),
                                },
                                span: pspan,
                            }
                        };
                        params.push(Param {
                            name: pname,
                            ty: pty,
                            is_self: false,
                            span: pspan,
                        });
                        if !self.eat(TK::Comma) {
                            break;
                        }
                    }
                }
                if self
                    .expect(TK::Pipe, "'|' penutup parameter closure")
                    .is_none()
                {
                    return Expr::Error(span);
                }
                let ret = self.parse_ret().unwrap_or(None);
                let body = if self.at(TK::LBrace) {
                    match self.parse_block() {
                        Some(b) => b,
                        None => return Expr::Error(span),
                    }
                } else {
                    let e = self.parse_expr();
                    Block {
                        stmts: vec![Stmt::Expr {
                            expr: e,
                            has_semi: false,
                            span,
                        }],
                        span,
                    }
                };
                Expr::Closure {
                    params,
                    ret,
                    body,
                    span,
                }
            }
            TK::Ident(name) if name == "await" => {
                self.bump();
                let e = self.parse_unary();
                Expr::Await(Box::new(e), span)
            }
            TK::Ident(name) => {
                self.bump();
                let mut path = vec![Ident { name, span }];
                while self.at(TK::ColonColon) {
                    // Jalur nama: Enum::Varian, modul::fungsi, Vec::new.
                    let simpan = self.pos;
                    self.bump();
                    match self.expect_ident("nama sesudah '::'") {
                        Some(id) => path.push(id),
                        None => {
                            self.pos = simpan;
                            break;
                        }
                    }
                }
                if self.at(TK::LBrace) && self.struct_lit_ahead() {
                    return self.parse_struct_lit(path, span);
                }
                if path.len() == 1 {
                    Expr::Var(path.into_iter().next().unwrap())
                } else {
                    Expr::Path(path, span)
                }
            }
            TK::SelfKw => {
                self.bump();
                Expr::Var(Ident {
                    name: "self".to_string(),
                    span,
                })
            }
            TK::MatchKw => self.parse_match(),
            TK::LBracket => {
                self.bump();
                let mut elems = Vec::new();
                if !self.at(TK::RBracket) {
                    loop {
                        elems.push(self.parse_expr());
                        if !self.eat(TK::Comma) {
                            break;
                        }
                        if self.at(TK::RBracket) {
                            break;
                        }
                    }
                }
                if !self.eat(TK::RBracket) {
                    let t = self.cur().clone();
                    self.diags.error(
                        E_DIDUGA,
                        format!(
                            "diduga ']' untuk menutup literal koleksi, ditemukan {}",
                            t.kind.describe()
                        ),
                        t.span,
                    );
                }
                Expr::ArrayLit(elems, span)
            }
            TK::LParen => {
                self.bump();
                let e = self.parse_expr();
                if !self.eat(TK::RParen) {
                    let t = self.cur().clone();
                    self.diags.error(
                        E_DIDUGA,
                        format!(
                            "diduga ')' untuk menutup ekspresi, ditemukan {}",
                            t.kind.describe()
                        ),
                        t.span,
                    );
                }
                e
            }
            TK::LBrace => {
                let b = self.parse_block().unwrap_or_else(|| Block::kosong(span));
                Expr::Block(b, span)
            }
            TK::IfKw => self.parse_if(),
            TK::Reserved(kw) => {
                self.diags.error(
                    E_CADANGAN,
                    format!(
                        "kata kunci '{}' dicadangkan untuk fase pengembangan berikutnya",
                        kw
                    ),
                    span,
                );
                Expr::Error(span)
            }
            lain => {
                self.diags.error(
                    E_TAK_TERDUGA,
                    format!("tidak diharapkan {} di awal ekspresi", lain.describe()),
                    span,
                );
                Expr::Error(span)
            }
        }
    }

    /// Apakah token di depan berbentuk literal struct
    /// `{ field: ... }` atau `{ }` untuk nama berhuruf besar?
    /// Membedakannya dari blok sesudah kondisi if/while.
    fn struct_lit_ahead(&self) -> bool {
        // self.pos menunjuk '{'
        let k1 = self.tokens.get(self.pos + 1).map(|t| &t.kind);
        let k2 = self.tokens.get(self.pos + 2).map(|t| &t.kind);
        matches!(
            (k1, k2),
            (Some(TK::Ident(_)), Some(TK::Colon)) | (Some(TK::RBrace), _)
        )
    }

    fn parse_struct_lit(&mut self, path: Vec<Ident>, span: Span) -> Expr {
        self.bump(); // '{'
        let mut fields = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let Some(fname) = self.expect_ident("field struct") else {
                break;
            };
            if !self.eat(TK::Colon) {
                let t = self.cur().clone();
                self.diags.error(
                    E_DIDUGA,
                    format!(
                        "diduga ':' sesudah nama field, ditemukan {}",
                        t.kind.describe()
                    ),
                    t.span,
                );
                break;
            }
            let nilai = self.parse_expr();
            fields.push((fname, nilai));
            if !self.eat(TK::Comma) {
                break;
            }
        }
        if !self.eat(TK::RBrace) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga '}}' untuk menutup literal struct, ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
        }
        Expr::StructLit { path, fields, span }
    }

    fn parse_match(&mut self) -> Expr {
        let span = self.span();
        self.bump(); // 'match'
        let scrutinee = self.parse_expr();
        if !self.eat(TK::LBrace) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga '{{' sesudah nilai match, ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
            return Expr::Error(span);
        }
        let mut arms = Vec::new();
        while !self.at(TK::RBrace) && !self.at(TK::Eof) {
            let sebelum = self.pos;
            let aspan = self.span();
            let pattern = self.parse_pattern();
            if !self.eat(TK::FatArrow) {
                let t = self.cur().clone();
                self.diags.error(
                    E_DIDUGA,
                    format!(
                        "diduga '=>' sesudah pola match, ditemukan {}",
                        t.kind.describe()
                    ),
                    t.span,
                );
                self.sync();
                continue;
            }
            let body = self.parse_expr();
            arms.push(MatchArm {
                pattern,
                body,
                span: aspan,
            });
            self.eat(TK::Comma);
            if self.pos == sebelum {
                self.bump();
            }
        }
        if !self.eat(TK::RBrace) {
            let t = self.cur().clone();
            self.diags.error(
                E_DIDUGA,
                format!(
                    "diduga '}}' untuk menutup match, ditemukan {}",
                    t.kind.describe()
                ),
                t.span,
            );
        }
        Expr::Match {
            scrutinee: Box::new(scrutinee),
            arms,
            span,
        }
    }

    fn parse_pattern(&mut self) -> Pattern {
        let span = self.span();
        match self.kind().clone() {
            TK::Ident(name) if name == "_" => {
                self.bump();
                Pattern::Wildcard(span)
            }
            TK::Ident(name) => {
                self.bump();
                let mut path = vec![Ident { name, span }];
                while self.at(TK::ColonColon) {
                    self.bump();
                    match self.expect_ident("nama varian") {
                        Some(id) => path.push(id),
                        None => break,
                    }
                }
                if path.len() > 1 || self.at(TK::LParen) {
                    let mut bindings = Vec::new();
                    if self.eat(TK::LParen) {
                        if !self.at(TK::RParen) {
                            loop {
                                bindings.push(self.parse_pattern());
                                if !self.eat(TK::Comma) {
                                    break;
                                }
                                if self.at(TK::RParen) {
                                    break;
                                }
                            }
                        }
                        self.eat(TK::RParen);
                    }
                    Pattern::Variant {
                        path,
                        bindings,
                        span,
                    }
                } else {
                    Pattern::Binding(path.into_iter().next().unwrap())
                }
            }
            TK::Int { value, suffix } => {
                self.bump();
                Pattern::Literal(Literal::Int { value, suffix }, span, false)
            }
            TK::Minus => {
                self.bump();
                match self.kind().clone() {
                    TK::Int { value, suffix } => {
                        self.bump();
                        Pattern::Literal(Literal::Int { value, suffix }, span, true)
                    }
                    TK::Float { value, suffix } => {
                        self.bump();
                        Pattern::Literal(
                            Literal::Float {
                                value: -value,
                                suffix,
                            },
                            span,
                            true,
                        )
                    }
                    _ => Pattern::Wildcard(span),
                }
            }
            TK::Float { value, suffix } => {
                self.bump();
                Pattern::Literal(Literal::Float { value, suffix }, span, false)
            }
            TK::Str { value, raw } => {
                self.bump();
                Pattern::Literal(Literal::Str { value, raw }, span, false)
            }
            TK::Char { value } => {
                self.bump();
                Pattern::Literal(Literal::Char(value), span, false)
            }
            TK::TrueKw => {
                self.bump();
                Pattern::Literal(Literal::Bool(true), span, false)
            }
            TK::FalseKw => {
                self.bump();
                Pattern::Literal(Literal::Bool(false), span, false)
            }
            lain => {
                self.diags.error(
                    E_TAK_TERDUGA,
                    format!("pola match tidak valid: {}", lain.describe()),
                    span,
                );
                self.bump();
                Pattern::Wildcard(span)
            }
        }
    }

    /// If-ekspresi: `if kondisi blok [else if ... | else blok]`.
    fn parse_if(&mut self) -> Expr {
        if !self.enter_depth() {
            let span = self.span();
            self.sync();
            return Expr::Error(span);
        }
        let hasil = self.parse_if_inner();
        self.leave_depth();
        hasil
    }

    fn parse_if_inner(&mut self) -> Expr {
        let span = self.span();
        self.bump(); // 'if'
        let cond = self.parse_expr();
        let then = self.parse_block().unwrap_or_else(|| Block::kosong(span));
        let else_ = if self.eat(TK::ElseKw) {
            if self.at(TK::IfKw) {
                Some(Box::new(self.parse_if()))
            } else {
                let b = self.parse_block().unwrap_or_else(|| Block::kosong(span));
                Some(Box::new(Expr::Block(b, span)))
            }
        } else {
            None
        };
        Expr::If {
            cond: Box::new(cond),
            then,
            else_,
            span,
        }
    }
}

// ============================================================
// Pengujian
// ============================================================

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lexer::tokenize;

    // ===== Pembantu pengujian =====

    /// Parse program penuh; wajib tanpa kesalahan.
    fn program(sumber: &str) -> (Vec<Item>, Diagnostics) {
        let (items, diags) = parse(tokenize(sumber).0);
        (items, diags)
    }

    fn program_valid(sumber: &str) -> Vec<Item> {
        let (items, diags) = program(sumber);
        assert!(
            !diags.has_errors(),
            "seharusnya valid:\n{sumber}\n{:#?}",
            diags.items()
        );
        items
    }

    /// Ekstrak satu ekspresi lewat pembungkus `let __x = ...;`.
    fn ekspresi(sumber: &str) -> Expr {
        let dibungkus = format!("fn __uji() {{ let __x = {}; }}", sumber);
        let items = program_valid(&dibungkus);
        let ItemKind::Fn { body, .. } = &items[0].kind else {
            panic!("item pertama bukan fungsi");
        };
        match &body.stmts[0] {
            Stmt::Let { init: Some(e), .. } => e.clone(),
            lain => panic!("pernyataan pertama bukan let: {lain:?}"),
        }
    }

    /// Ambil daftar pernyataan dari fungsi pembungkus.
    fn pernyataan(sumber: &str) -> Vec<Stmt> {
        let dibungkus = format!("fn __uji() {{ {} }}", sumber);
        let items = program_valid(&dibungkus);
        let ItemKind::Fn { body, .. } = &items[0].kind else {
            panic!("item pertama bukan fungsi");
        };
        body.stmts.clone()
    }

    // ===== Pola AST ringkas (tanpa span) untuk assertion =====

    fn p_items(items: &[Item]) -> String {
        items.iter().map(p_item).collect::<Vec<_>>().join(" ")
    }

    fn p_item(i: &Item) -> String {
        match &i.kind {
            ItemKind::Fn {
                name,
                params,
                ret,
                body,
                ..
            } => format!(
                "(fn {} ({}) {} {})",
                name.name,
                params
                    .iter()
                    .map(|p| format!("{} {}", p.name.name, p.ty))
                    .collect::<Vec<_>>()
                    .join(" "),
                ret.as_ref()
                    .map(|t| t.to_string())
                    .unwrap_or_else(|| "-".into()),
                p_block(body)
            ),
            ItemKind::Struct { name, .. } => format!("(struct {})", name.name),
            ItemKind::Enum { name, .. } => format!("(enum {})", name.name),
            ItemKind::Impl { target, .. } => format!("(impl {})", target),
            ItemKind::Mod { name, .. } => format!("(mod {})", name.name),
            ItemKind::Use { path } => format!(
                "(use {})",
                path.iter()
                    .map(|i| i.name.clone())
                    .collect::<Vec<_>>()
                    .join("::")
            ),
            ItemKind::Extern { abi, fns } => format!(
                "(extern {:?} ({}))",
                abi,
                fns.iter()
                    .map(|f| f.name.name.clone())
                    .collect::<Vec<_>>()
                    .join(" ")
            ),
        }
    }

    fn p_block(b: &Block) -> String {
        if b.stmts.is_empty() {
            "(blok)".into()
        } else {
            format!(
                "(blok {})",
                b.stmts.iter().map(p_stmt).collect::<Vec<_>>().join(" ")
            )
        }
    }

    fn p_stmt(s: &Stmt) -> String {
        match s {
            Stmt::Let {
                mutability,
                name,
                ty,
                init,
                ..
            } => {
                let m = if *mutability == Mutability::Mutable {
                    "mut "
                } else {
                    ""
                };
                format!(
                    "(let {}{} {} {})",
                    m,
                    name.name,
                    ty.as_ref()
                        .map(|t| t.to_string())
                        .unwrap_or_else(|| "-".into()),
                    init.as_ref().map(p_expr).unwrap_or_else(|| "-".into())
                )
            }
            Stmt::Const { name, ty, init, .. } => {
                format!("(const {} {} {})", name.name, ty, p_expr(init))
            }
            Stmt::Expr { expr, .. } => format!("(expr {})", p_expr(expr)),
            Stmt::Return { value, .. } => match value {
                Some(v) => format!("(return {})", p_expr(v)),
                None => "(return)".into(),
            },
            Stmt::While { cond, body, .. } => {
                format!("(while {} {})", p_expr(cond), p_block(body))
            }
            Stmt::Loop { body, .. } => format!("(loop {})", p_block(body)),
            Stmt::For {
                var, iter, body, ..
            } => {
                format!("(for {} {} {})", var.name, p_expr(iter), p_block(body))
            }
            Stmt::Break { .. } => "(break)".into(),
            Stmt::Continue { .. } => "(continue)".into(),
        }
    }

    fn p_expr(e: &Expr) -> String {
        match e {
            Expr::Literal(l, _) => p_lit(l),
            Expr::Var(i) => i.name.clone(),
            Expr::Binary { op, lhs, rhs, .. } => {
                format!("({} {} {})", op.simbol(), p_expr(lhs), p_expr(rhs))
            }
            Expr::Unary { op, operand, .. } => format!("({} {})", op.simbol(), p_expr(operand)),
            Expr::Call { callee, args, .. } => {
                let daftar = args.iter().map(p_expr).collect::<Vec<_>>().join(" ");
                if daftar.is_empty() {
                    format!("(call {})", p_expr(callee))
                } else {
                    format!("(call {} {})", p_expr(callee), daftar)
                }
            }
            Expr::Method {
                receiver,
                name,
                args,
                ..
            } => {
                let daftar = args.iter().map(p_expr).collect::<Vec<_>>().join(" ");
                if daftar.is_empty() {
                    format!("(method {} {})", p_expr(receiver), name.name)
                } else {
                    format!("(method {} {} {})", p_expr(receiver), name.name, daftar)
                }
            }
            Expr::Field { base, name, .. } => {
                format!("(field {} {})", p_expr(base), name.name)
            }
            Expr::Index { base, index, .. } => {
                format!("(index {} {})", p_expr(base), p_expr(index))
            }
            Expr::Assign { target, value, .. } => {
                format!("(= {} {})", p_expr(target), p_expr(value))
            }
            Expr::Range {
                start,
                end,
                inclusive,
                ..
            } => {
                let akhir = end
                    .as_ref()
                    .map(|e| p_expr(e))
                    .unwrap_or_else(|| "-".into());
                if *inclusive {
                    format!("(range..= {} {})", p_expr(start), akhir)
                } else {
                    format!("(range {} {})", p_expr(start), akhir)
                }
            }
            Expr::If {
                cond, then, else_, ..
            } => format!(
                "(if {} {} {})",
                p_expr(cond),
                p_block(then),
                else_
                    .as_ref()
                    .map(|e| p_expr(e))
                    .unwrap_or_else(|| "-".into())
            ),
            Expr::Block(b, _) => p_block(b),
            Expr::StructLit { path, fields, .. } => format!(
                "(struct-lit {} ({}))",
                path.iter()
                    .map(|i| i.name.clone())
                    .collect::<Vec<_>>()
                    .join("::"),
                fields
                    .iter()
                    .map(|(n, v)| format!("{} {}", n.name, p_expr(v)))
                    .collect::<Vec<_>>()
                    .join(" ")
            ),
            Expr::Path(path, _) => path
                .iter()
                .map(|i| i.name.clone())
                .collect::<Vec<_>>()
                .join("::"),
            Expr::Match {
                scrutinee, arms, ..
            } => format!("(match {} {} lengan)", p_expr(scrutinee), arms.len()),
            Expr::ArrayLit(elems, _) => format!(
                "[{}]",
                elems.iter().map(p_expr).collect::<Vec<_>>().join(" ")
            ),
            Expr::Closure { .. } => "(closure)".into(),
            Expr::Await(e, _) => format!("(await {})", p_expr(e)),
            Expr::Error(_) => "(error)".into(),
        }
    }

    fn p_lit(l: &Literal) -> String {
        match l {
            Literal::Int { value, suffix } => {
                format!("{}{}", value, suffix.map(|s| s.nama()).unwrap_or(""))
            }
            Literal::Float { value, suffix } => {
                format!("{}{}", value, suffix.map(|s| s.nama()).unwrap_or(""))
            }
            Literal::Str { value, raw } => {
                if *raw {
                    format!("raw\"{}\"", value)
                } else {
                    format!("\"{}\"", value)
                }
            }
            Literal::Char(c) => format!("'{}'", c),
            Literal::Bool(b) => b.to_string(),
        }
    }

    // ===== Pengujian: contoh dari spesifikasi proyek =====

    #[test]
    fn contoh_spesifikasi_proyek() {
        let sumber = "\
fn main() {
let name: String = \"DZECK\";
let age: i32 = 22;

print(\"Hello from \" + name);

if age >= 18 {
    print(\"Adult\");
}

}
";
        let items = program_valid(sumber);
        assert_eq!(items.len(), 1);
        let pola = p_items(&items);
        assert!(pola.contains("(fn main () - (blok"), "pola: {pola}");
        assert!(pola.contains("(let name String \"DZECK\")"), "pola: {pola}");
        assert!(pola.contains("(let age i32 22)"), "pola: {pola}");
        assert!(
            pola.contains("(expr (call print (+ \"Hello from \" name)))"),
            "pola: {pola}"
        );
        assert!(
            pola.contains("(expr (if (>= age 18) (blok (expr (call print \"Adult\"))) -))"),
            "pola: {pola}"
        );
    }

    // ===== Pengujian: ekspresi =====

    #[test]
    fn presedens_aritmetika() {
        assert_eq!(p_expr(&ekspresi("1 + 2 * 3")), "(+ 1 (* 2 3))");
        assert_eq!(p_expr(&ekspresi("(1 + 2) * 3")), "(* (+ 1 2) 3)");
    }

    #[test]
    fn asosiatif_kiri() {
        assert_eq!(p_expr(&ekspresi("10 - 4 - 3")), "(- (- 10 4) 3)");
        assert_eq!(p_expr(&ekspresi("100 / 10 / 2")), "(/ (/ 100 10) 2)");
    }

    #[test]
    fn presedens_logika_dan_perbandingan() {
        assert_eq!(
            p_expr(&ekspresi("a < b && c != d || !e")),
            "(|| (&& (< a b) (!= c d)) (! e))"
        );
        assert_eq!(p_expr(&ekspresi("a + b == c + d")), "(== (+ a b) (+ c d))");
    }

    #[test]
    fn operator_uner() {
        assert_eq!(p_expr(&ekspresi("-x * -y")), "(* (- x) (- y))");
        assert_eq!(p_expr(&ekspresi("!!b")), "(! (! b))");
        assert_eq!(p_expr(&ekspresi("-(a + b)")), "(- (+ a b))");
    }

    #[test]
    fn pemanggilan_dan_argumen() {
        assert_eq!(
            p_expr(&ekspresi("print(\"halo\", 42)")),
            "(call print \"halo\" 42)"
        );
        assert_eq!(p_expr(&ekspresi("f(g(1), 2)")), "(call f (call g 1) 2)");
        assert_eq!(p_expr(&ekspresi("f()")), "(call f)");
        assert_eq!(p_expr(&ekspresi("f(1,)")), "(call f 1)");
    }

    #[test]
    fn metode_field_dan_indeks() {
        assert_eq!(p_expr(&ekspresi("s.len()")), "(method s len)");
        assert_eq!(
            p_expr(&ekspresi("obj.hitung(a, b)")),
            "(method obj hitung a b)"
        );
        assert_eq!(p_expr(&ekspresi("p.x.y")), "(field (field p x) y)");
        assert_eq!(p_expr(&ekspresi("a[i + 1]")), "(index a (+ i 1))");
        assert_eq!(
            p_expr(&ekspresi("titik.kali(2).x")),
            "(field (method titik kali 2) x)"
        );
    }

    #[test]
    fn penugasan() {
        assert_eq!(p_stmt(&pernyataan("x = 5;")[0]), "(expr (= x 5))");
        assert_eq!(
            p_stmt(&pernyataan("p.x = 1;")[0]),
            "(expr (= (field p x) 1))"
        );
        assert_eq!(
            p_stmt(&pernyataan("a[i] = 2;")[0]),
            "(expr (= (index a i) 2))"
        );
        // Asosiatif kanan.
        assert_eq!(p_expr(&ekspresi("a = b = c")), "(= a (= b c))");
    }

    #[test]
    fn if_sebagai_ekspresi_dan_bertingkat() {
        assert_eq!(
            p_expr(&ekspresi("if c { 1 } else { 2 }")),
            "(if c (blok (expr 1)) (blok (expr 2)))"
        );
        assert_eq!(
            p_expr(&ekspresi("if a { 1 } else if b { 2 } else { 3 }")),
            "(if a (blok (expr 1)) (if b (blok (expr 2)) (blok (expr 3))))"
        );
        // Tanpa else.
        assert_eq!(p_expr(&ekspresi("if c { 1 }")), "(if c (blok (expr 1)) -)");
    }

    #[test]
    fn blok_sebagai_ekspresi() {
        assert_eq!(p_expr(&ekspresi("{ 1 + 2 }")), "(blok (expr (+ 1 2)))");
    }

    #[test]
    fn rentang() {
        assert_eq!(p_expr(&ekspresi("0..10")), "(range 0 10)");
        assert_eq!(p_expr(&ekspresi("0..=9")), "(range..= 0 9)");
        assert_eq!(p_expr(&ekspresi("x..")), "(range x -)");
    }

    // ===== Pengujian: pernyataan =====

    #[test]
    fn variasi_let_dan_const() {
        let st = pernyataan("let x; let mut y: i32 = 0; let z = 1; const PI: f64 = 3.14;");
        assert_eq!(p_stmt(&st[0]), "(let x - -)");
        assert_eq!(p_stmt(&st[1]), "(let mut y i32 0)");
        assert_eq!(p_stmt(&st[2]), "(let z - 1)");
        assert_eq!(p_stmt(&st[3]), "(const PI f64 3.14)");
    }

    #[test]
    fn while_loop_for_break_continue() {
        let sumber = "\
fn main() {
    while a < 5 {
        a = a + 1;
    }
    loop {
        break;
    }
    for i in 0..10 {
        continue;
    }
}
";
        let pola = p_items(&program_valid(sumber));
        assert!(
            pola.contains("(while (< a 5) (blok (expr (= a (+ a 1)))))"),
            "{pola}"
        );
        assert!(pola.contains("(loop (blok (break)))"), "{pola}");
        assert!(
            pola.contains("(for i (range 0 10) (blok (continue)))"),
            "{pola}"
        );
    }

    #[test]
    fn for_rentang_terbuka_tidak_menelan_blok() {
        let sumber = "fn main() { for i in x.. { print(i); } }";
        let pola = p_items(&program_valid(sumber));
        assert!(
            pola.contains("(for i (range x -) (blok (expr (call print i))))"),
            "{pola}"
        );
    }

    #[test]
    fn return_dengan_dan_tanpa_nilai() {
        assert_eq!(p_stmt(&pernyataan("return;")[0]), "(return)");
        assert_eq!(p_expr(&ekspresi("0")), "0");
        assert_eq!(p_stmt(&pernyataan("return a + 1;")[0]), "(return (+ a 1))");
    }

    #[test]
    fn ekspresi_ekor_tanpa_titik_koma() {
        // Baris terakhir blok boleh tanpa ';'.
        let items = program_valid("fn f() { 1 + 2 }");
        let pola = p_items(&items);
        assert!(pola.contains("(blok (expr (+ 1 2)))"), "{pola}");
    }

    #[test]
    fn titik_koma_opsional_untuk_if() {
        let st = pernyataan("if a { 1 }");
        assert_eq!(p_stmt(&st[0]), "(expr (if a (blok (expr 1)) -))");
    }

    // ===== Pengujian: fungsi =====

    #[test]
    fn fungsi_banyak_parameter_dan_tipe_kembali() {
        let sumber = "fn tambah(a: i32, b: i32) -> i32 { return a + b; }";
        let pola = p_items(&program_valid(sumber));
        assert_eq!(
            pola,
            "(fn tambah (a i32 b i32) i32 (blok (return (+ a b))))"
        );
    }

    #[test]
    fn koma_buntut_parameter() {
        let sumber = "fn f(a: i32,) { return a; }";
        assert!(program_valid(sumber).len() == 1);
    }

    #[test]
    fn beberapa_fungsi() {
        let sumber = "fn a() { } fn b(x: i32) -> i32 { return x; }";
        let items = program_valid(sumber);
        assert_eq!(items.len(), 2);
    }

    // ===== Pengujian: kesalahan dan pemulihan =====

    #[test]
    fn error_titik_koma_hilang_tapi_letan_pulih() {
        let sumber = "fn main() {\n    let x: i32 = 5\n    let y: i32 = 10;\n}";
        let (items, diags) = program(sumber);
        assert!(diags.has_errors());
        assert!(diags.has_code(E_DIDUGA), "{:#?}", diags.items());
        let pola = p_items(&items);
        // Kedua let tetap terbentuk (pemulihan berhasil).
        assert!(pola.contains("(let x i32 5)"), "{pola}");
        assert!(pola.contains("(let y i32 10)"), "{pola}");
    }

    #[test]
    fn error_pernyataan_ekspresi_tanpa_titik_koma() {
        let sumber = "fn main() { print(\"a\") print(\"b\"); }";
        let (items, diags) = program(sumber);
        assert!(diags.has_code(E_DIDUGA));
        let pola = p_items(&items);
        assert!(pola.contains("(call print \"a\")"), "{pola}");
        assert!(pola.contains("(call print \"b\")"), "{pola}");
    }

    #[test]
    fn error_kurung_tutup_hilang() {
        let (items, diags) = program("fn main() { print(1; }");
        assert!(diags.has_code(E_DIDUGA), "{:#?}", diags.items());
        let _ = p_items(&items);
    }

    #[test]
    fn error_kata_kunci_cadangan_sebagai_pernyataan() {
        let (_, diags) = program("fn main() { trait x; }");
        assert!(diags.has_code(E_CADANGAN), "{:#?}", diags.items());
    }

    #[test]
    fn error_kata_kunci_cadangan_tingkat_atas() {
        let (_, diags) = program("trait Titik;");
        assert!(diags.has_code(E_CADANGAN), "{:#?}", diags.items());
    }

    #[test]
    fn kedalaman_bersarang_dibatasi_tanpa_crash() {
        // Regresi: masukan sangat dalam dulu membuat compiler abort
        // karena stack overflow; kini harus diagnostik E0104.
        let kurung = format!(
            "fn main() {{ print({}1{}); }}",
            "(".repeat(5000),
            ")".repeat(5000)
        );
        let (_, diags) = program(&kurung);
        assert!(diags.has_code(E_KEDALAMAN), "{:#?}", diags.items());

        let blok = format!(
            "fn main() {{ {} print(1); {} }}",
            "{ ".repeat(5000),
            "} ".repeat(5000)
        );
        let (_, diags) = program(&blok);
        assert!(diags.has_code(E_KEDALAMAN), "{:#?}", diags.items());

        let uner = format!("fn main() {{ print({}1); }}", "-".repeat(5000));
        let (_, diags) = program(&uner);
        assert!(diags.has_code(E_KEDALAMAN), "{:#?}", diags.items());
    }

    #[test]
    fn rantai_operator_panjang_dibatasi_tanpa_crash() {
        let rantai = format!("fn main() {{ print({}); }}", vec!["1"; 5000].join(" + "));
        let (_, diags) = program(&rantai);
        assert!(diags.has_code(E_KEDALAMAN), "{:#?}", diags.items());

        // Rantai wajar tetap valid.
        let wajar = format!("fn main() {{ print({}); }}", vec!["1"; 100].join(" + "));
        let (_, diags) = program(&wajar);
        assert!(!diags.has_errors(), "{:#?}", diags.items());
    }

    #[test]
    fn blok_extern_terparse() {
        let items = program_valid(
            "extern \"C\" { fn puts(s: String) -> i32; fn abs(x: i32) -> i32; } fn main() { print(abs(-1)); }",
        );
        assert_eq!(items.len(), 2);
        assert_eq!(p_items(&items[..1]), "(extern \"C\" (puts abs))");
    }

    #[test]
    fn struct_enum_impl_match_terparse() {
        let items = program_valid(
            "struct Titik { x: i32, y: i32 } enum Bentuk { Lingkaran(f64), Kosong } impl Titik { fn jarak2(self) -> i32 { return self.x * self.x + self.y * self.y; } } fn main() { let t: Titik = Titik { x: 3, y: 4 }; let b: Bentuk = Bentuk::Lingkaran(2.0); print(match b { Bentuk::Lingkaran(r) => r, Bentuk::Kosong => 0.0 }); print(t.jarak2()); }",
        );
        assert_eq!(items.len(), 4);
    }

    #[test]
    fn generik_dan_koleksi_terparse() {
        let items = program_valid(
            "struct Kotak<T> { isi: T } fn identitas<T>(x: T) -> T { return x; } fn main() { let v: Vec<i32> = [1, 2, 3]; let m: Map<String, i32> = Map::new(); print(v[0]); }",
        );
        assert_eq!(items.len(), 3);
    }

    #[test]
    fn modul_terparse() {
        let items = program_valid(
            "mod matematika; use matematika::tambah; fn main() { print(tambah(1, 2)); }",
        );
        assert_eq!(items.len(), 3);
    }

    #[test]
    fn error_token_tak_terduga_tingkat_atas() {
        let (_, diags) = program("12345");
        assert!(diags.has_code(E_TAK_TERDUGA), "{:#?}", diags.items());
    }

    #[test]
    fn error_fungsi_bersarang_belum_didukung() {
        let (_, diags) = program("fn a() { fn b() { } }");
        assert!(diags.has_code(E_TAK_TERDUGA), "{:#?}", diags.items());
    }

    #[test]
    fn error_nama_fungsi_hilang() {
        let (_, diags) = program("fn () { }");
        assert!(diags.has_code(E_DIDUGA), "{:#?}", diags.items());
    }

    #[test]
    fn error_tipe_hilang_pada_parameter() {
        let (_, diags) = program("fn f(a) { }");
        assert!(diags.has_code(E_DIDUGA), "{:#?}", diags.items());
    }

    #[test]
    fn banyak_kesalahan_terkumpul_sekaligus() {
        let sumber = "\
fn main() {
    let a: i32 = 5
    @
    let b = ;
}
";
        let (_, diags) = program(sumber);
        // Lexer membuang '@' (E0001); parser menemukan dua masalah:
        // ';' hilang pada let pertama dan ekspresi kosong pada let kedua.
        assert!(diags.error_count() >= 2, "{:#?}", diags.items());
    }

    // ===== Pengujian: round-trip (parse -> cetak -> parse) =====

    fn round_trip(sumber: &str) {
        let items1 = program_valid(sumber);
        let cetakan = to_dzeck(&items1);
        let items2 = program_valid(&cetakan);
        let cetakan2 = to_dzeck(&items2);
        assert_eq!(cetakan, cetakan2, "cetakan harus idempoten");
        // Span boleh berbeda (format dinormalkan), strukturnya tidak.
        assert_eq!(
            p_items(&items1),
            p_items(&items2),
            "struktur AST hasil cetak ulang harus identik"
        );
    }

    #[test]
    fn round_trip_contoh_spesifikasi() {
        round_trip(
            "\
fn main() {
let name: String = \"DZECK\";
let age: i32 = 22;

print(\"Hello from \" + name);

if age >= 18 {
    print(\"Adult\");
}

}
",
        );
    }

    #[test]
    fn round_trip_ekspresi_campuran() {
        round_trip(
            "\
fn hitung(a: i32, b: i32) -> i32 {
    let x: i32 = (a + b) * 2 - a / b % 3;
    let y: f64 = 3.14 + 1e10;
    let c: bool = !(a < b) && b != 0 || false;
    let m: String = r\"mentah\";
    let n: String = r#\"ada \"kutip\"\"#;
    let h: char = '\\u{1F600}';
    return x;
}
",
        );
    }

    #[test]
    fn round_trip_kendali_dan_ekspresi() {
        round_trip(
            "\
fn main() {
    let usia: i32 = 22;

    if usia >= 60 {
        print(\"Lansia\");
    } else if usia >= 18 {
        print(\"Dewasa\");
    } else {
        print(\"Anak\");
    }

    let kategori: String = if usia >= 18 { \"Dewasa\" } else { \"Anak\" };

    let i: i32 = 0;
    while i < 5 {
        i = i + 1;
    }

    loop {
        break;
    }

    for j in 0..10 {
        continue;
    }
}
",
        );
    }

    #[test]
    fn round_trip_presedens_kurung() {
        // Kasus yang menuntut kurung saat dicetak ulang.
        round_trip(
            "\
fn main() {
    let a: i32 = (1 + 2) * 3;
    let b: i32 = 1 * (2 + 3);
    let c: i32 = 1 - (2 - 3);
    let d: bool = !(a < b) || c == 0;
    let e: i32 = -(a + b);
    let f: i32 = (a + b).bitand();
    let g: i32 = p.x.y(1) + q[0].z;
}
",
        );
    }
}
