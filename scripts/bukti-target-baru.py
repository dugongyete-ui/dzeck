#!/usr/bin/env python3
"""Bukti target baru DZECK (fase 75-77), jujur soal batasnya.

- riscv: parse ELF64 RISC-V statis + SIMULASI instruksi subset
  encoder tools/target.dzeck mode riscv-exe (RV64IM: lui/auipc/
  jal/jalr/branch/ld/sd/sb/addi/sltiu/xori/ori/slli/add/sub/
  mul/div/divu/rem/remu/slt/sltu/xor/ecall/ebreak). Syscall
  Linux write=64 ditangkap ke stdout, exit=93 mengakhiri.
  BELUM dijalankan di CPU RISC-V/qemu-riscv64 asli.
- bsd-compare <berkas-bsd> <berkas-musl>: parse ELF x86-64
  keduanya, periksa OSABI (FreeBSD 9 + PT_NOTE ABI tag /
  OpenBSD 12), tanpa PT_INTERP/PT_DYNAMIC, lalu bandingkan
  byte kode: harus identik dengan linux-musl-exe (yang memang
  DIEKSEKUSI di Linux oleh tes) kecuali immediate nomor
  syscall write (4 vs 1) dan exit (1 vs 60). Ini bukti
  struktur + kesetaraan kode, BUKAN eksekusi di BSD asli;
  OpenBSD modern kemungkinan memblokir syscall langsung
  (pinsyscalls), lihat docs/TARGET_RISCV_BSD_ALPINE.md.
"""
import struct
import sys

MASK = (1 << 64) - 1


def diag(*a):
    print(*a, file=sys.stderr)


def s64(v):
    v &= MASK
    return v - (1 << 64) if v >= (1 << 63) else v


def parse_elf(data):
    assert data[:4] == b"\x7fELF" and data[4] == 2 and data[5] == 1, \
        "bukan ELF64 little-endian"
    osabi = data[7]
    e_type, e_machine = struct.unpack_from("<HH", data, 16)
    e_entry, e_phoff = struct.unpack_from("<QQ", data, 24)
    e_phentsize, e_phnum = struct.unpack_from("<HH", data, 54)
    phdrs = []
    for i in range(e_phnum):
        off = e_phoff + i * e_phentsize
        p_type, p_flags = struct.unpack_from("<II", data, off)
        p_offset, p_vaddr, _p_paddr, p_filesz, p_memsz = \
            struct.unpack_from("<QQQQQ", data, off + 8)
        phdrs.append(dict(type=p_type, flags=p_flags, offset=p_offset,
                          vaddr=p_vaddr, filesz=p_filesz, memsz=p_memsz))
    return dict(osabi=osabi, type=e_type, machine=e_machine,
                entry=e_entry, phdrs=phdrs)


def run_riscv(path):
    data = open(path, "rb").read()
    elf = parse_elf(data)
    assert elf["machine"] == 243, f"e_machine {elf['machine']} != 243 RISC-V"
    assert elf["type"] == 2, "bukan ET_EXEC"
    assert all(p["type"] != 3 for p in elf["phdrs"]), "ada PT_INTERP"
    mem = {}
    for p in elf["phdrs"]:
        if p["type"] == 1:
            for i in range(p["filesz"]):
                mem[p["vaddr"] + i] = data[p["offset"] + i]
    stack_top = 0x7F000000
    regs = [0] * 32
    regs[2] = stack_top
    pc = elf["entry"]
    out = bytearray()

    def rd_mem(addr, n):
        return bytes(mem.get(addr + i, 0) for i in range(n))

    def wr_mem(addr, bs):
        for i, b in enumerate(bs):
            mem[addr + i] = b

    steps = 0
    while True:
        steps += 1
        assert steps < 50_000_000, "simulasi RISC-V melebihi batas langkah"
        w = struct.unpack("<I", rd_mem(pc, 4))[0]
        op = w & 0x7F
        rd = (w >> 7) & 31
        f3 = (w >> 12) & 7
        rs1 = (w >> 15) & 31
        rs2 = (w >> 20) & 31
        f7 = (w >> 25) & 0x7F
        imm_i = s64(((w >> 20) & 0xFFF) << 52) >> 52
        npc = pc + 4

        def setr(r, v):
            if r:
                regs[r] = v & MASK

        if op == 0x37:  # lui
            setr(rd, s64((w & 0xFFFFF000) << 32) >> 32)
        elif op == 0x17:  # auipc
            setr(rd, pc + (s64((w & 0xFFFFF000) << 32) >> 32))
        elif op == 0x6F:  # jal
            imm = (((w >> 31) & 1) << 20) | (((w >> 12) & 0xFF) << 12) \
                | (((w >> 20) & 1) << 11) | (((w >> 21) & 0x3FF) << 1)
            imm = s64(imm << 43) >> 43
            setr(rd, pc + 4)
            npc = pc + imm
        elif op == 0x67:  # jalr
            target = (regs[rs1] + imm_i) & ~1
            setr(rd, pc + 4)
            npc = target
        elif op == 0x63:  # branch
            imm = (((w >> 31) & 1) << 12) | (((w >> 7) & 1) << 11) \
                | (((w >> 25) & 0x3F) << 5) | (((w >> 8) & 0xF) << 1)
            imm = s64(imm << 51) >> 51
            a, b = regs[rs1], regs[rs2]
            taken = {0: a == b, 1: a != b, 4: s64(a) < s64(b),
                     5: s64(a) >= s64(b), 6: a < b, 7: a >= b}[f3]
            if taken:
                npc = pc + imm
        elif op == 0x03:  # ld
            assert f3 == 3, f"load funct3 {f3} di luar subset simulator"
            setr(rd, struct.unpack("<Q", rd_mem(regs[rs1] + imm_i, 8))[0])
        elif op == 0x23:  # sd/sb
            imm = (((w >> 25) & 0x7F) << 5) | ((w >> 7) & 31)
            imm = s64(imm << 52) >> 52
            if f3 == 3:
                wr_mem(regs[rs1] + imm, struct.pack("<Q", regs[rs2]))
            elif f3 == 0:
                wr_mem(regs[rs1] + imm, bytes([regs[rs2] & 0xFF]))
            else:
                raise AssertionError(f"store funct3 {f3} di luar subset")
        elif op == 0x13:  # OP-IMM
            a = regs[rs1]
            if f3 == 0:
                setr(rd, a + imm_i)
            elif f3 == 2:
                setr(rd, 1 if s64(a) < imm_i else 0)
            elif f3 == 3:
                setr(rd, 1 if a < (imm_i & MASK) else 0)
            elif f3 == 4:
                setr(rd, a ^ (imm_i & MASK))
            elif f3 == 6:
                setr(rd, a | (imm_i & MASK))
            elif f3 == 1:
                setr(rd, a << ((w >> 20) & 63))
            else:
                raise AssertionError(f"OP-IMM funct3 {f3} di luar subset")
        elif op == 0x33:  # OP
            a, b = regs[rs1], regs[rs2]
            if f7 == 0 and f3 == 0:
                setr(rd, a + b)
            elif f7 == 0x20 and f3 == 0:
                setr(rd, a - b)
            elif f7 == 0 and f3 == 4:
                setr(rd, a ^ b)
            elif f7 == 0 and f3 == 2:
                setr(rd, 1 if s64(a) < s64(b) else 0)
            elif f7 == 0 and f3 == 3:
                setr(rd, 1 if a < b else 0)
            elif f7 == 1 and f3 == 0:
                setr(rd, a * b)
            elif f7 == 1 and f3 in (4, 5, 6, 7):
                if f3 in (4, 6):  # div/rem bertanda
                    sa, sb = s64(a), s64(b)
                    assert sb != 0, "div/rem nol lolos trap encoder"
                    q = abs(sa) // abs(sb)
                    if (sa < 0) != (sb < 0):
                        q = -q
                    setr(rd, q if f3 == 4 else sa - q * sb)
                else:  # divu/remu
                    assert b != 0
                    setr(rd, a // b if f3 == 5 else a % b)
            else:
                raise AssertionError(
                    f"OP f7={f7} f3={f3} di luar subset simulator")
        elif op == 0x73:  # ecall/ebreak
            if w == 0x00100073:
                raise AssertionError("ebreak: trap encoder (div nol?)")
            assert w == 0x00000073, f"SYSTEM {w:#x} di luar subset"
            nr = regs[17]
            if nr == 64:  # write(fd, buf, len)
                assert regs[10] == 1, "write bukan ke stdout"
                out += rd_mem(regs[11], regs[12])
                setr(10, regs[12])
            elif nr == 93:  # exit(kode)
                assert regs[10] == 0, f"exit {regs[10]} != 0"
                sys.stdout.buffer.write(bytes(out))
                diag(f"riscv: simulasi {steps} instruksi, "
                     "write/exit tertangkap")
                return
            else:
                raise AssertionError(f"syscall RISC-V {nr} di luar subset")
        else:
            raise AssertionError(f"opcode {op:#x} di {pc:#x} di luar subset")
        regs[0] = 0
        pc = npc


def kode_elf(path):
    data = open(path, "rb").read()
    elf = parse_elf(data)
    loads = [p for p in elf["phdrs"] if p["type"] == 1]
    assert len(loads) == 1 and loads[0]["flags"] == 5, "PT_LOAD bukan R+X"
    assert all(p["type"] != 3 for p in elf["phdrs"]), "ada PT_INTERP"
    assert all(p["type"] != 2 for p in elf["phdrs"]), "ada PT_DYNAMIC"
    code_off = elf["entry"] - loads[0]["vaddr"]
    return data, elf, data[code_off:]


def bsd_compare(path_bsd, path_musl):
    data_b, elf_b, kode_b = kode_elf(path_bsd)
    _data_m, elf_m, kode_m = kode_elf(path_musl)
    assert elf_b["machine"] == 62 and elf_m["machine"] == 62
    assert elf_b["osabi"] in (9, 12), f"OSABI BSD {elf_b['osabi']}"
    assert elf_m["osabi"] == 0, "OSABI musl bukan System V"
    nama = "FreeBSD" if elf_b["osabi"] == 9 else "OpenBSD"
    if elf_b["osabi"] == 9:
        notes = [p for p in elf_b["phdrs"] if p["type"] == 4]
        assert notes, "FreeBSD tanpa PT_NOTE"
        n = notes[0]
        isi = data_b[n["offset"]:n["offset"] + n["filesz"]]
        namesz, descsz, ntype = struct.unpack_from("<III", isi, 0)
        assert (namesz, descsz, ntype) == (8, 4, 1), "note FreeBSD salah"
        assert isi[12:20] == b"FreeBSD\0", "nama note bukan FreeBSD"
        versi = struct.unpack_from("<I", isi, 20)[0]
        diag(f"freebsd: PT_NOTE ABI tag FreeBSD versi {versi}")
    # Kode harus sama persis kecuali immediate syscall:
    # mov eax,4 (BSD write) vs 1 (Linux write) dan
    # mov eax,1 (BSD exit) vs 60 (Linux exit).
    assert len(kode_b) == len(kode_m), \
        f"panjang kode BSD {len(kode_b)} != musl {len(kode_m)}"
    beda = [i for i in range(len(kode_b)) if kode_b[i] != kode_m[i]]
    assert beda, "kode BSD identik total dengan musl (syscall tidak beda?)"
    for i in beda:
        assert kode_b[i - 1] == 0xB8, \
            f"beda byte di {i} bukan immediate mov eax"
        assert (kode_b[i], kode_m[i]) in ((4, 1), (1, 60)), \
            f"immediate syscall beda tak terduga {(kode_b[i], kode_m[i])}"
        assert kode_b[i + 1:i + 4] == b"\0\0\0"
    diag(f"{nama.lower()}: OSABI {elf_b['osabi']}, tanpa INTERP/DYNAMIC, "
         f"kode sama dengan linux-musl-exe kecuali "
         f"{len(beda)} immediate syscall write/exit")


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "riscv":
        run_riscv(sys.argv[2])
    elif len(sys.argv) >= 4 and sys.argv[1] == "bsd-compare":
        bsd_compare(sys.argv[2], sys.argv[3])
    else:
        diag(__doc__)
        sys.exit(2)
