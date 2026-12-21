//! Assembler x86-64 DZECK sendiri: assembly Intel yang dihasilkan
//! backend DZECK -> ELF relocatable object (.o), tanpa GNU as/cc
//! untuk tahap perakitan. Linker sistem masih dipakai untuk
//! menautkan libc pada executable akhir.

use std::collections::HashMap;

#[derive(Clone, Debug)]
enum Operand {
    Reg(u8, u8), // kode register, ukuran byte (1/2/4/8); xmm: ukuran 16
    Imm(i64),
    Mem {
        size: u8,
        base: Option<u8>,
        index: Option<u8>,
        scale: u8,
        disp: i64,
        label: Option<String>,
    },
    Label(String),
}

fn reg_code(nama: &str) -> Option<(u8, u8)> {
    let (kode, ukuran) = match nama {
        "al" => (0, 2),
        "ah" => (4, 2),
        "ch" => (5, 2),
        "dh" => (6, 2),
        "bh" => (7, 2),
        "ax" => (0, 3),
        "eax" => (0, 4),
        "rax" => (0, 5),
        "cl" => (1, 2),
        "cx" => (1, 3),
        "ecx" => (1, 4),
        "rcx" => (1, 5),
        "dl" => (2, 2),
        "dx" => (2, 3),
        "edx" => (2, 4),
        "rdx" => (2, 5),
        "bl" => (3, 2),
        "bx" => (3, 3),
        "ebx" => (3, 4),
        "rbx" => (3, 5),
        "spl" => (4, 2),
        "sp" => (4, 3),
        "esp" => (4, 4),
        "rsp" => (4, 5),
        "bpl" => (5, 2),
        "bp" => (5, 3),
        "ebp" => (5, 4),
        "rbp" => (5, 5),
        "sil" => (6, 2),
        "si" => (6, 3),
        "esi" => (6, 4),
        "rsi" => (6, 5),
        "dil" => (7, 2),
        "di" => (7, 3),
        "edi" => (7, 4),
        "rdi" => (7, 5),
        _ => {
            if let Some(sisa) = nama.strip_prefix("xmm") {
                return sisa.parse::<u8>().ok().map(|n| (n, 16));
            }
            if let Some(sisa) = nama.strip_prefix('r') {
                let (num, ukuran) = if let Some(n) = sisa.strip_suffix('d') {
                    (n, 4)
                } else if let Some(n) = sisa.strip_suffix('w') {
                    (n, 2)
                } else if let Some(n) = sisa.strip_suffix('b') {
                    (n, 1)
                } else {
                    (sisa, 8)
                };
                return num.parse::<u8>().ok().map(|n| (n, ukuran));
            }
            return None;
        }
    };
    let ukuran = match ukuran {
        2 => 1,
        3 => 2,
        4 => 4,
        _ => 8,
    };
    Some((kode, ukuran))
}

fn parse_operand(s: &str) -> Result<Operand, String> {
    let s = s.trim();
    if let Some((kode, ukuran)) = reg_code(s) {
        return Ok(Operand::Reg(kode, ukuran));
    }
    if let Ok(v) = s.parse::<i64>() {
        return Ok(Operand::Imm(v));
    }
    if let Some(hex) = s.strip_prefix("0x") {
        if let Ok(v) = u64::from_str_radix(hex, 16) {
            return Ok(Operand::Imm(v as i64));
        }
    }
    // Memori: [SIZE PTR] [isi]
    let (size, isi) = if let Some(pos) = s.find('[') {
        let prefix = &s[..pos];
        let size = if prefix.contains("BYTE") {
            1
        } else if prefix.contains("WORD") && !prefix.contains("DWORD") && !prefix.contains("QWORD")
        {
            2
        } else if prefix.contains("DWORD") {
            4
        } else {
            8
        };
        (size, s[pos + 1..].trim_end_matches(']').trim())
    } else {
        return Ok(Operand::Label(s.trim_end_matches("@PLT").to_string()));
    };
    let mut base = None;
    let mut index = None;
    let mut scale = 1u8;
    let mut disp: i64 = 0;
    let mut label = None;
    // Pecah menurut + dan - di luar kurung.
    let mut terms: Vec<(i64, String)> = Vec::new();
    let mut cur = String::new();
    let mut sign: i64 = 1;
    for c in isi.chars() {
        if c == '+' || c == '-' {
            if !cur.trim().is_empty() {
                terms.push((sign, cur.trim().to_string()));
            }
            cur = String::new();
            sign = if c == '+' { 1 } else { -1 };
        } else {
            cur.push(c);
        }
    }
    if !cur.trim().is_empty() {
        terms.push((sign, cur.trim().to_string()));
    }
    for (sign, term) in terms {
        if term == "rip" {
            continue;
        }
        if let Some((reg, skala)) = term.split_once('*') {
            if let Some((kode, _)) = reg_code(reg.trim()) {
                index = Some(kode);
                scale = skala.trim().parse().unwrap_or(1);
                continue;
            }
        }
        if let Some((kode, _)) = reg_code(&term) {
            if base.is_none() && sign > 0 {
                base = Some(kode);
            } else if index.is_none() {
                index = Some(kode);
                scale = 1;
            }
            continue;
        }
        if let Ok(v) = term.parse::<i64>() {
            disp += sign * v;
            continue;
        }
        label = Some(term.trim_end_matches("@PLT").to_string());
    }
    if isi.starts_with("rip") {
        base = None;
    }
    Ok(Operand::Mem {
        size,
        base,
        index,
        scale,
        disp,
        label,
    })
}

struct Reloc {
    offset: usize,
    symbol: String,
    kind: u32, // 2=PC32, 4=PLT32
    addend: i64,
}

struct Encoder {
    out: Vec<u8>,
    relocs: Vec<Reloc>,
}

impl Encoder {
    fn rex(&mut self, w: bool, r: u8, x: u8, b: u8) {
        let mut rex = 0x40u8;
        if w {
            rex |= 0x08;
        }
        if r >= 8 {
            rex |= 0x04;
        }
        if x >= 8 {
            rex |= 0x02;
        }
        if b >= 8 {
            rex |= 0x01;
        }
        if rex != 0x40 || w {
            self.out.push(rex);
        }
    }
    fn modrm_mem(&mut self, reg: u8, mem: &Operand) {
        let Operand::Mem {
            base,
            index,
            scale,
            disp,
            label,
            ..
        } = mem
        else {
            unreachable!()
        };
        if label.is_some() {
            // RIP-relative
            self.out.push(((reg & 7) << 3) | 0x05);
            let off = self.out.len();
            self.out.extend_from_slice(&0i32.to_le_bytes());
            let nama = label.clone().unwrap();
            let (symbol, kind) = if let Some(s) = nama.strip_suffix("@GOTPCREL") {
                (s.to_string(), 9)
            } else {
                (nama, 2)
            };
            self.relocs.push(Reloc {
                offset: off,
                symbol,
                kind,
                addend: -4 + disp,
            });
            return;
        }
        let no_base = base.is_none();
        let base = base.unwrap_or(5);
        let need_sib = index.is_some() || (base & 7) == 4 || no_base;
        let disp_size = if no_base {
            4
        } else if *disp == 0 && (base & 7) != 5 {
            0
        } else if *disp >= -128 && *disp <= 127 {
            1
        } else {
            4
        };
        let mode = if no_base {
            0
        } else {
            match disp_size {
                0 => 0,
                1 => 1,
                _ => 2,
            }
        };
        if need_sib {
            self.out.push((mode << 6) | ((reg & 7) << 3) | 4);
            let scale_bits = match scale {
                1 => 0,
                2 => 1,
                4 => 2,
                _ => 3,
            };
            let idx = index.unwrap_or(4);
            self.out
                .push((scale_bits << 6) | ((idx & 7) << 3) | (base & 7));
        } else {
            self.out.push((mode << 6) | ((reg & 7) << 3) | (base & 7));
        }
        match disp_size {
            1 => self.out.push(*disp as i8 as u8),
            4 => self.out.extend_from_slice(&(*disp as i32).to_le_bytes()),
            _ => {}
        }
    }
    fn modrm_reg(&mut self, reg: u8, rm: u8) {
        self.out.push(0xc0 | ((reg & 7) << 3) | (rm & 7));
    }
    fn rex_byte(&mut self, size: u8, regs: &[u8]) {
        if size == 1 && regs.iter().any(|r| (4..8).contains(r)) {
            self.out.push(0x40);
        }
    }
    fn imm32(&mut self, v: i64) {
        self.out.extend_from_slice(&(v as i32).to_le_bytes());
    }
}

fn cc_code(mnemonic: &str) -> Option<u8> {
    Some(match mnemonic {
        "o" => 0,
        "no" => 1,
        "b" | "c" | "nae" => 2,
        "ae" | "nb" | "nc" => 3,
        "e" | "z" => 4,
        "ne" | "nz" => 5,
        "be" | "na" => 6,
        "a" | "nbe" => 7,
        "s" => 8,
        "ns" => 9,
        "l" | "nge" => 12,
        "ge" | "nl" => 13,
        "le" | "ng" => 14,
        "g" | "nle" => 15,
        _ => return None,
    })
}

fn encode(enc: &mut Encoder, mnemonic: &str, ops: &[Operand]) -> Result<(), String> {
    let err = || format!("instruksi tidak didukung assembler DZECK: {mnemonic} {ops:?}");
    match mnemonic {
        "ret" => enc.out.push(0xc3),
        "leave" => enc.out.push(0xc9),
        "cqo" => enc.out.extend([0x48, 0x99]),
        "cdq" => enc.out.push(0x99),
        "nop" => enc.out.push(0x90),
        "push" => match &ops[0] {
            Operand::Reg(r, _) => {
                if *r >= 8 {
                    enc.out.push(0x41);
                }
                enc.out.push(0x50 + (r & 7));
            }
            Operand::Imm(v) => {
                enc.out.push(0x68);
                enc.imm32(*v);
            }
            Operand::Mem { .. } => {
                if let Operand::Mem { base, index, .. } = &ops[0] {
                    enc.rex(false, 0, index.unwrap_or(0), base.unwrap_or(0));
                }
                enc.out.push(0xff);
                enc.modrm_mem(6, &ops[0]);
            }
            _ => return Err(err()),
        },
        "pop" => match &ops[0] {
            Operand::Reg(r, _) => {
                if *r >= 8 {
                    enc.out.push(0x41);
                }
                enc.out.push(0x58 + (r & 7));
            }
            _ => return Err(err()),
        },
        "call" | "jmp" => match &ops[0] {
            Operand::Label(nama) => {
                enc.out.push(if mnemonic == "call" { 0xe8 } else { 0xe9 });
                let off = enc.out.len();
                enc.out.extend_from_slice(&0i32.to_le_bytes());
                enc.relocs.push(Reloc {
                    offset: off,
                    symbol: nama.clone(),
                    kind: 4,
                    addend: -4,
                });
            }
            Operand::Reg(r, _) => {
                enc.rex(false, 0, 0, *r);
                enc.out.push(0xff);
                enc.modrm_reg(if mnemonic == "call" { 2 } else { 4 }, *r);
            }
            _ => return Err(err()),
        },
        m if m.starts_with('j') && cc_code(&m[1..]).is_some() => match &ops[0] {
            Operand::Label(nama) => {
                enc.out.extend([0x0f, 0x80 + cc_code(&m[1..]).unwrap()]);
                let off = enc.out.len();
                enc.out.extend_from_slice(&0i32.to_le_bytes());
                enc.relocs.push(Reloc {
                    offset: off,
                    symbol: nama.clone(),
                    kind: 2,
                    addend: -4,
                });
            }
            _ => return Err(err()),
        },
        m if m.starts_with("set") && cc_code(&m[3..]).is_some() => match &ops[0] {
            Operand::Reg(r, _) => {
                enc.rex(false, 0, 0, *r);
                enc.out.extend([0x0f, 0x90 + cc_code(&m[3..]).unwrap()]);
                enc.modrm_reg(0, *r);
            }
            _ => return Err(err()),
        },
        "mov" | "lea" => encode_mov(enc, mnemonic, ops)?,
        "movzx" | "movsxd" | "movsx" => {
            let (Operand::Reg(dst, dsize), src) = (&ops[0], &ops[1]) else {
                return Err(err());
            };
            match src {
                Operand::Reg(s, ssize) => {
                    enc.rex(*dsize == 8, *dst, 0, *s);
                    if mnemonic == "movsxd" {
                        enc.out.push(0x63);
                    } else {
                        enc.out.extend([
                            0x0f,
                            match (mnemonic, *ssize) {
                                ("movsx", 1) => 0xbe,
                                ("movsx", _) => 0xbf,
                                (_, 1) => 0xb6,
                                _ => 0xb7,
                            },
                        ]);
                    }
                    enc.modrm_reg(*dst, *s);
                }
                Operand::Mem {
                    size, base, index, ..
                } => {
                    enc.rex(*dsize == 8, *dst, index.unwrap_or(0), base.unwrap_or(0));
                    if mnemonic == "movsxd" {
                        enc.out.push(0x63);
                    } else if mnemonic == "movsx" {
                        enc.out.extend([0x0f, if *size == 1 { 0xbe } else { 0xbf }]);
                    } else {
                        enc.out.extend([0x0f, if *size == 1 { 0xb6 } else { 0xb7 }]);
                    }
                    enc.modrm_mem(*dst, src);
                }
                _ => return Err(err()),
            }
        }
        "movsd" | "addsd" | "subsd" | "mulsd" | "divsd" | "comisd" | "xorpd" => {
            let prefix: &[u8] = match mnemonic {
                "movsd" => &[0xf2],
                "comisd" => &[0x66],
                "xorpd" => &[0x66],
                _ => &[0xf2],
            };
            let opcode = match mnemonic {
                "movsd" => 0x10,
                "addsd" => 0x58,
                "subsd" => 0x5c,
                "mulsd" => 0x59,
                "divsd" => 0x5e,
                "comisd" => 0x2f,
                _ => 0x57,
            };
            enc.out.extend_from_slice(prefix);
            match (&ops[0], &ops[1]) {
                (Operand::Reg(dst, 16), Operand::Reg(src, 16)) => {
                    enc.rex(false, *dst, 0, *src);
                    enc.out.extend([0x0f, opcode]);
                    enc.modrm_reg(*dst, *src);
                }
                (Operand::Reg(dst, 16), Operand::Mem { base, index, .. }) => {
                    enc.rex(false, *dst, index.unwrap_or(0), base.unwrap_or(0));
                    enc.out.extend([0x0f, opcode]);
                    enc.modrm_mem(*dst, &ops[1]);
                }
                (Operand::Mem { base, index, .. }, Operand::Reg(src, 16))
                    if mnemonic == "movsd" =>
                {
                    enc.rex(false, *src, index.unwrap_or(0), base.unwrap_or(0));
                    enc.out.extend([0x0f, 0x11]);
                    enc.modrm_mem(*src, &ops[0]);
                }
                _ => return Err(err()),
            }
        }
        "movq" => match (&ops[0], &ops[1]) {
            (Operand::Reg(dst, 16), Operand::Reg(src, _)) => {
                enc.out.push(0x66);
                enc.rex(true, *dst, 0, *src);
                enc.out.extend([0x0f, 0x6e]);
                enc.modrm_reg(*dst, *src);
            }
            (Operand::Reg(dst, _), Operand::Reg(src, 16)) => {
                enc.out.push(0x66);
                enc.rex(true, *src, 0, *dst);
                enc.out.extend([0x0f, 0x7e]);
                enc.modrm_reg(*src, *dst);
            }
            _ => return Err(err()),
        },
        "cvtsd2ss" | "cvtss2sd" => {
            let (Operand::Reg(dst, 16), Operand::Reg(src, 16)) = (&ops[0], &ops[1]) else {
                return Err(err());
            };
            enc.out
                .push(if mnemonic == "cvtsd2ss" { 0xf2 } else { 0xf3 });
            enc.rex(false, *dst, 0, *src);
            enc.out.extend([0x0f, 0x5a]);
            enc.modrm_reg(*dst, *src);
        }
        "add" | "sub" | "and" | "or" | "xor" | "cmp" | "test" | "imul" => {
            encode_alu(enc, mnemonic, ops)?
        }
        "shl" | "shr" | "sar" => {
            let ext = match mnemonic {
                "shl" => 4,
                "shr" => 5,
                _ => 7,
            };
            match (&ops[0], &ops[1]) {
                (Operand::Reg(r, size), Operand::Imm(v)) => {
                    enc.rex(*size == 8, 0, 0, *r);
                    enc.out.push(0xc1);
                    enc.modrm_reg(ext, *r);
                    enc.out.push(*v as u8);
                }
                (Operand::Reg(r, size), Operand::Reg(1, 1)) => {
                    enc.rex(*size == 8, 0, 0, *r);
                    enc.out.push(0xd3);
                    enc.modrm_reg(ext, *r);
                }
                _ => return Err(err()),
            }
        }
        "xchg" => match (&ops[0], &ops[1]) {
            (Operand::Reg(a, _), Operand::Reg(b, _)) => {
                enc.out.push(0x86);
                enc.modrm_reg(*b, *a);
            }
            _ => return Err(err()),
        },
        "neg" | "not" | "div" | "idiv" | "mul" | "inc" | "dec" => {
            let ext = match mnemonic {
                "neg" => 3,
                "not" => 2,
                "div" => 6,
                "idiv" => 7,
                "mul" => 4,
                "inc" => 0,
                _ => 1,
            };
            match &ops[0] {
                Operand::Reg(r, size) => {
                    enc.rex(*size == 8, 0, 0, *r);
                    enc.out.push(0xf7);
                    enc.modrm_reg(ext, *r);
                }
                Operand::Mem { base, index, .. } => {
                    enc.rex(true, 0, index.unwrap_or(0), base.unwrap_or(0));
                    enc.out.push(0xf7);
                    enc.modrm_mem(ext, &ops[0]);
                }
                _ => return Err(err()),
            }
        }
        _ => return Err(err()),
    }
    Ok(())
}

fn encode_mov(enc: &mut Encoder, mnemonic: &str, ops: &[Operand]) -> Result<(), String> {
    let err = || format!("mov tidak didukung: {ops:?}");
    match (&ops[0], &ops[1]) {
        (Operand::Reg(dst, dsize), Operand::Imm(v)) => {
            if mnemonic == "lea" {
                return Err(err());
            }
            if *dsize == 8 && (*v < i32::MIN as i64 || *v > i32::MAX as i64) {
                enc.rex(true, 0, 0, *dst);
                enc.out.push(0xb8 + (dst & 7));
                enc.out.extend_from_slice(&v.to_le_bytes());
            } else if *dsize == 8 {
                enc.rex(true, 0, 0, *dst);
                enc.out.push(0xc7);
                enc.modrm_reg(0, *dst);
                enc.imm32(*v);
            } else if *dsize == 4 {
                if *dst >= 8 {
                    enc.out.push(0x41);
                }
                enc.out.push(0xb8 + (dst & 7));
                enc.imm32(*v);
            } else if *dsize == 1 {
                if *dst >= 8 || *dst >= 4 {
                    enc.out.push(0x40 | if *dst >= 8 { 1 } else { 0 });
                }
                enc.out.push(0xb0 + (dst & 7));
                enc.out.push(*v as u8);
            } else {
                enc.out.push(0x66);
                if *dst >= 8 {
                    enc.out.push(0x41);
                }
                enc.out.push(0xb8 + (dst & 7));
                enc.out.extend_from_slice(&(*v as i16).to_le_bytes());
            }
        }
        (Operand::Reg(dst, dsize), Operand::Reg(src, _)) => {
            if mnemonic == "lea" {
                return Err(err());
            }
            enc.rex_byte(*dsize, &[*dst, *src]);
            enc.rex(*dsize == 8, *src, 0, *dst);
            enc.out.push(if *dsize == 1 { 0x88 } else { 0x89 });
            enc.modrm_reg(*src, *dst);
        }
        (Operand::Reg(dst, dsize), Operand::Mem { base, index, .. }) => {
            enc.rex(*dsize == 8, *dst, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push(if mnemonic == "lea" {
                0x8d
            } else if *dsize == 1 {
                0x8a
            } else {
                0x8b
            });
            enc.modrm_mem(*dst, &ops[1]);
        }
        (
            Operand::Mem {
                size, base, index, ..
            },
            Operand::Reg(src, _),
        ) => {
            if mnemonic == "lea" {
                return Err(err());
            }
            enc.rex(*size == 8, *src, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push(if *size == 1 { 0x88 } else { 0x89 });
            enc.modrm_mem(*src, &ops[0]);
        }
        (
            Operand::Mem {
                size, base, index, ..
            },
            Operand::Imm(v),
        ) => {
            enc.rex(*size == 8, 0, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push(if *size == 1 { 0xc6 } else { 0xc7 });
            enc.modrm_mem(0, &ops[0]);
            if *size == 1 {
                enc.out.push(*v as u8);
            } else {
                enc.imm32(*v);
            }
        }
        _ => return Err(err()),
    }
    Ok(())
}

fn encode_alu(enc: &mut Encoder, mnemonic: &str, ops: &[Operand]) -> Result<(), String> {
    let err = || format!("alu tidak didukung: {mnemonic} {ops:?}");
    let ext = match mnemonic {
        "add" => 0,
        "or" => 1,
        "and" => 4,
        "sub" => 5,
        "xor" => 6,
        "cmp" => 7,
        _ => 0,
    };
    if mnemonic == "imul" {
        if ops.len() == 3 {
            if let (Operand::Reg(dst, dsize), Operand::Reg(src, _), Operand::Imm(v)) =
                (&ops[0], &ops[1], &ops[2])
            {
                enc.rex(*dsize == 8, *dst, 0, *src);
                enc.out.push(0x69);
                enc.modrm_reg(*dst, *src);
                enc.imm32(*v);
                return Ok(());
            }
            return Err(err());
        }
        match (&ops[0], &ops[1]) {
            (Operand::Reg(dst, dsize), Operand::Reg(src, _)) => {
                enc.rex(*dsize == 8, *dst, 0, *src);
                enc.out.extend([0x0f, 0xaf]);
                enc.modrm_reg(*dst, *src);
            }
            (Operand::Reg(dst, dsize), Operand::Mem { base, index, .. }) => {
                enc.rex(*dsize == 8, *dst, index.unwrap_or(0), base.unwrap_or(0));
                enc.out.extend([0x0f, 0xaf]);
                enc.modrm_mem(*dst, &ops[1]);
            }
            (Operand::Reg(dst, dsize), Operand::Imm(v)) => {
                enc.rex(*dsize == 8, *dst, 0, *dst);
                enc.out.push(0x69);
                enc.modrm_reg(*dst, *dst);
                enc.imm32(*v);
            }
            _ if ops.len() == 3 => {
                if let (Operand::Reg(dst, dsize), Operand::Reg(src, _), Operand::Imm(v)) =
                    (&ops[0], &ops[1], &ops[2])
                {
                    enc.rex(*dsize == 8, *dst, 0, *src);
                    enc.out.push(0x69);
                    enc.modrm_reg(*dst, *src);
                    enc.imm32(*v);
                } else {
                    return Err(err());
                }
            }
            _ => return Err(err()),
        }
        return Ok(());
    }
    if mnemonic == "test" {
        match (&ops[0], &ops[1]) {
            (Operand::Reg(a, asize), Operand::Reg(b, _)) => {
                enc.rex_byte(*asize, &[*a, *b]);
                enc.rex(*asize == 8, *b, 0, *a);
                enc.out.push(if *asize == 1 { 0x84 } else { 0x85 });
                enc.modrm_reg(*b, *a);
            }
            (Operand::Reg(a, asize), Operand::Imm(v)) => {
                enc.rex(*asize == 8, 0, 0, *a);
                enc.out.push(0xf7);
                enc.modrm_reg(0, *a);
                enc.imm32(*v);
            }
            _ => return Err(err()),
        }
        return Ok(());
    }
    match (&ops[0], &ops[1]) {
        (Operand::Reg(dst, dsize), Operand::Imm(v)) => {
            enc.rex(*dsize == 8, 0, 0, *dst);
            if *dsize == 1 {
                enc.out.push(0x80);
                enc.modrm_reg(ext, *dst);
                enc.out.push(*v as u8);
            } else {
                enc.out.push(0x81);
                enc.modrm_reg(ext, *dst);
                enc.imm32(*v);
            }
        }
        (Operand::Reg(dst, dsize), Operand::Reg(src, _)) => {
            enc.rex_byte(*dsize, &[*dst, *src]);
            enc.rex(*dsize == 8, *src, 0, *dst);
            enc.out.push((ext << 3) | if *dsize == 1 { 0 } else { 1 });
            enc.modrm_reg(*src, *dst);
        }
        (Operand::Reg(dst, dsize), Operand::Mem { base, index, .. }) => {
            enc.rex(*dsize == 8, *dst, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push((ext << 3) | if *dsize == 1 { 2 } else { 3 });
            enc.modrm_mem(*dst, &ops[1]);
        }
        (
            Operand::Mem {
                size, base, index, ..
            },
            Operand::Reg(src, _),
        ) => {
            enc.rex(*size == 8, *src, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push((ext << 3) | if *size == 1 { 0 } else { 1 });
            enc.modrm_mem(*src, &ops[0]);
        }
        (
            Operand::Mem {
                size, base, index, ..
            },
            Operand::Imm(v),
        ) => {
            enc.rex(*size == 8, 0, index.unwrap_or(0), base.unwrap_or(0));
            enc.out.push(if *size == 1 { 0x80 } else { 0x81 });
            enc.modrm_mem(ext, &ops[0]);
            if *size == 1 {
                enc.out.push(*v as u8);
            } else {
                enc.imm32(*v);
            }
        }
        _ => return Err(err()),
    }
    Ok(())
}

#[derive(Clone, Copy, PartialEq)]
enum Section {
    Text,
    Rodata,
    Bss,
}

struct Symbol {
    name: String,
    section: Option<Section>,
    offset: usize,
    global: bool,
}

fn parse_string_literal(s: &str) -> Vec<u8> {
    let s = s.trim().trim_start_matches('"').trim_end_matches('"');
    let mut out = Vec::new();
    let mut chars = s.chars();
    while let Some(c) = chars.next() {
        if c == '\\' {
            match chars.next() {
                Some('n') => out.push(b'\n'),
                Some('t') => out.push(b'\t'),
                Some('r') => out.push(b'\r'),
                Some('0') => out.push(0),
                Some(lain) => out.extend_from_slice(lain.to_string().as_bytes()),
                None => {}
            }
        } else {
            out.extend_from_slice(c.to_string().as_bytes());
        }
    }
    out
}

/// Rakit assembly DZECK menjadi ELF relocatable object.
pub fn assemble(asm: &str) -> Result<Vec<u8>, String> {
    let mut enc = Encoder {
        out: Vec::new(),
        relocs: Vec::new(),
    };
    let mut rodata: Vec<u8> = Vec::new();
    let mut bss_size: usize = 0;
    let mut section = Section::Text;
    let mut symbols: Vec<Symbol> = Vec::new();
    let mut globals: Vec<String> = Vec::new();

    let define = |symbols: &mut Vec<Symbol>, name: &str, sec: Section, offset: usize| {
        if let Some(s) = symbols.iter_mut().find(|s| s.name == name) {
            s.section = Some(sec);
            s.offset = offset;
        } else {
            symbols.push(Symbol {
                name: name.to_string(),
                section: Some(sec),
                offset,
                global: false,
            });
        }
    };

    for raw in asm.lines() {
        let mut line = raw.trim();
        if line.is_empty() || line.starts_with('#') || line.starts_with("//") {
            continue;
        }
        // Label di awal baris.
        if let Some((label, sisa)) = line.split_once(':') {
            let label = label.trim();
            if !label.is_empty()
                && label
                    .chars()
                    .all(|c| c.is_alphanumeric() || c == '_' || c == '.')
                && !sisa.trim_start().starts_with('/')
            {
                let offset = match section {
                    Section::Text => enc.out.len(),
                    Section::Rodata => rodata.len(),
                    Section::Bss => bss_size,
                };
                define(&mut symbols, label, section, offset);
                line = sisa.trim();
                if line.is_empty() {
                    continue;
                }
            }
        }
        if let Some(rest) = line.strip_prefix(".globl ") {
            globals.push(rest.trim().to_string());
            continue;
        }
        if line.starts_with(".type ")
            || line.starts_with(".size ")
            || line.starts_with(".intel_syntax")
        {
            continue;
        }
        if line == ".text" || line.starts_with(".section .text") {
            section = Section::Text;
            continue;
        }
        if line.starts_with(".section .rodata") {
            section = Section::Rodata;
            continue;
        }
        if line.starts_with(".section .bss") {
            section = Section::Bss;
            continue;
        }
        if line.starts_with(".section .note") {
            continue;
        }
        if let Some(rest) = line.strip_prefix(".asciz ") {
            let mut bytes = parse_string_literal(rest);
            bytes.push(0);
            rodata.extend_from_slice(&bytes);
            continue;
        }
        if let Some(rest) = line.strip_prefix(".byte ") {
            for b in rest.split(',') {
                if let Ok(v) = b.trim().parse::<i64>() {
                    rodata.push(v as u8);
                }
            }
            continue;
        }
        if let Some(rest) = line.strip_prefix(".quad ") {
            let v: i64 = rest.trim().parse().unwrap_or(0);
            match section {
                Section::Rodata => rodata.extend_from_slice(&v.to_le_bytes()),
                Section::Bss => bss_size += 8,
                Section::Text => enc.out.extend_from_slice(&v.to_le_bytes()),
            }
            continue;
        }
        if let Some(rest) = line.strip_prefix(".zero ") {
            let n: usize = rest.trim().parse().unwrap_or(0);
            match section {
                Section::Bss => bss_size += n,
                Section::Rodata => rodata.extend(std::iter::repeat_n(0u8, n)),
                Section::Text => enc.out.extend(std::iter::repeat_n(0u8, n)),
            }
            continue;
        }
        if line.starts_with('.') {
            continue;
        }
        // Instruksi.
        let (mnemonic, operand_str) = match line.split_once(|c: char| c.is_whitespace()) {
            Some((m, o)) => (m, o.trim()),
            None => (line, ""),
        };
        let mut ops = Vec::new();
        if !operand_str.is_empty() {
            // Pecah koma di luar kurung siku.
            let mut depth = 0;
            let mut cur = String::new();
            for c in operand_str.chars() {
                match c {
                    '[' => depth += 1,
                    ']' => depth -= 1,
                    ',' if depth == 0 => {
                        ops.push(parse_operand(&cur)?);
                        cur = String::new();
                        continue;
                    }
                    _ => {}
                }
                cur.push(c);
            }
            if !cur.trim().is_empty() {
                ops.push(parse_operand(&cur)?);
            }
        }
        encode(&mut enc, mnemonic, &ops).map_err(|e| format!("{e} pada baris: {line}"))?;
    }

    for g in &globals {
        if let Some(s) = symbols.iter_mut().find(|s| &s.name == g) {
            s.global = true;
        }
    }
    // Simbol tak terdefinisi dari relokasi.
    for r in &enc.relocs {
        if !symbols.iter().any(|s| s.name == r.symbol) {
            symbols.push(Symbol {
                name: r.symbol.clone(),
                section: None,
                offset: 0,
                global: true,
            });
        }
    }
    Ok(tulis_elf(&enc, &rodata, bss_size, &symbols))
}

fn tulis_elf(enc: &Encoder, rodata: &[u8], bss_size: usize, symbols: &[Symbol]) -> Vec<u8> {
    // Urutkan simbol: lokal dulu, lalu global (syarat ELF).
    let mut urut: Vec<&Symbol> = symbols.iter().filter(|s| !s.global).collect();
    let lokal_count = urut.len() + 1; // + simbol null
    urut.extend(symbols.iter().filter(|s| s.global));
    let sym_index: HashMap<&str, usize> = urut
        .iter()
        .enumerate()
        .map(|(i, s)| (s.name.as_str(), i + 1))
        .collect();

    let mut strtab: Vec<u8> = vec![0];
    let mut name_off: Vec<u32> = Vec::new();
    for s in &urut {
        name_off.push(strtab.len() as u32);
        strtab.extend_from_slice(s.name.as_bytes());
        strtab.push(0);
    }

    // Section: 0 null, 1 .text, 2 .rodata, 3 .bss, 4 .rela.text,
    // 5 .symtab, 6 .strtab, 7 .shstrtab
    let shstrtab: &[u8] = b"\0.text\0.rodata\0.bss\0.rela.text\0.symtab\0.strtab\0.shstrtab\0";
    let nama_off = |n: &str| -> u32 {
        if n.is_empty() {
            return 0;
        }
        let pos = shstrtab
            .windows(n.len())
            .position(|w| w == n.as_bytes())
            .unwrap_or(0);
        pos as u32
    };

    let mut rela: Vec<u8> = Vec::new();
    for r in &enc.relocs {
        let idx = sym_index.get(r.symbol.as_str()).copied().unwrap_or(0);
        rela.extend_from_slice(&(r.offset as u64).to_le_bytes());
        rela.extend_from_slice(&(((idx as u64) << 32) | r.kind as u64).to_le_bytes());
        rela.extend_from_slice(&r.addend.to_le_bytes());
    }

    let mut symtab: Vec<u8> = vec![0u8; 24];
    for (i, s) in urut.iter().enumerate() {
        symtab.extend_from_slice(&name_off[i].to_le_bytes());
        symtab.push(if s.global { 0x10 } else { 0x00 }); // STB_GLOBAL/LOCAL, STT_NOTYPE
        symtab.push(0);
        let shndx: u16 = match s.section {
            Some(Section::Text) => 1,
            Some(Section::Rodata) => 2,
            Some(Section::Bss) => 3,
            None => 0,
        };
        symtab.extend_from_slice(&shndx.to_le_bytes());
        symtab.extend_from_slice(&(s.offset as u64).to_le_bytes());
        symtab.extend_from_slice(&0u64.to_le_bytes());
    }

    let ehsize = 64usize;
    let text_off = ehsize;
    let rodata_off = text_off + enc.out.len();
    let rela_off = rodata_off + rodata.len();
    let symtab_off = rela_off + rela.len();
    let strtab_off = symtab_off + symtab.len();
    let shstrtab_off = strtab_off + strtab.len();
    let shoff = (shstrtab_off + shstrtab.len() + 7) & !7;

    let mut out: Vec<u8> = Vec::new();
    out.extend_from_slice(b"\x7fELF");
    out.extend_from_slice(&[2, 1, 1, 0]); // 64-bit, LE, version, SYSV
    out.extend_from_slice(&[0u8; 8]);
    out.extend_from_slice(&1u16.to_le_bytes()); // ET_REL
    out.extend_from_slice(&62u16.to_le_bytes()); // x86-64
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&0u64.to_le_bytes()); // entry
    out.extend_from_slice(&0u64.to_le_bytes()); // phoff
    out.extend_from_slice(&(shoff as u64).to_le_bytes());
    out.extend_from_slice(&0u32.to_le_bytes()); // flags
    out.extend_from_slice(&64u16.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&0u16.to_le_bytes());
    out.extend_from_slice(&64u16.to_le_bytes()); // shentsize
    out.extend_from_slice(&8u16.to_le_bytes()); // shnum
    out.extend_from_slice(&7u16.to_le_bytes()); // shstrndx

    out.extend_from_slice(&enc.out);
    out.extend_from_slice(rodata);
    out.extend_from_slice(&rela);
    out.extend_from_slice(&symtab);
    out.extend_from_slice(&strtab);
    out.extend_from_slice(shstrtab);
    while out.len() < shoff {
        out.push(0);
    }

    let sh = |out: &mut Vec<u8>,
              name: &str,
              typ: u32,
              flags: u64,
              off: usize,
              size: usize,
              link: u32,
              info: u32,
              align: u64,
              entsize: u64| {
        out.extend_from_slice(&nama_off(name).to_le_bytes());
        out.extend_from_slice(&typ.to_le_bytes());
        out.extend_from_slice(&flags.to_le_bytes());
        out.extend_from_slice(&0u64.to_le_bytes());
        out.extend_from_slice(&(off as u64).to_le_bytes());
        out.extend_from_slice(&(size as u64).to_le_bytes());
        out.extend_from_slice(&link.to_le_bytes());
        out.extend_from_slice(&info.to_le_bytes());
        out.extend_from_slice(&align.to_le_bytes());
        out.extend_from_slice(&entsize.to_le_bytes());
    };
    sh(&mut out, "", 0, 0, 0, 0, 0, 0, 0, 0);
    sh(
        &mut out,
        ".text",
        1,
        0x6,
        text_off,
        enc.out.len(),
        0,
        0,
        16,
        0,
    );
    sh(
        &mut out,
        ".rodata",
        1,
        0x2,
        rodata_off,
        rodata.len(),
        0,
        0,
        8,
        0,
    );
    sh(&mut out, ".bss", 8, 0x3, rodata_off, bss_size, 0, 0, 8, 0);
    sh(
        &mut out,
        ".rela.text",
        4,
        0,
        rela_off,
        rela.len(),
        5,
        1,
        8,
        24,
    );
    sh(
        &mut out,
        ".symtab",
        2,
        0,
        symtab_off,
        symtab.len(),
        6,
        lokal_count as u32,
        8,
        24,
    );
    sh(
        &mut out,
        ".strtab",
        3,
        0,
        strtab_off,
        strtab.len(),
        0,
        0,
        1,
        0,
    );
    sh(
        &mut out,
        ".shstrtab",
        3,
        0,
        shstrtab_off,
        shstrtab.len(),
        0,
        0,
        1,
        0,
    );
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rakit_sederhana() {
        let obj = assemble(
            ".intel_syntax noprefix\n.text\n.globl main\nmain:\n    push rbp\n    mov rbp, rsp\n    mov eax, 42\n    leave\n    ret\n",
        )
        .unwrap();
        assert_eq!(&obj[..4], b"\x7fELF");
    }
}
