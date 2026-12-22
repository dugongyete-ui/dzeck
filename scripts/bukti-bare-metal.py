#!/usr/bin/env python3
"""Bukti bare metal Cortex-M DZECK (fase 78), jujur batasnya.

Mode:
  run <firmware.bin> <basis-hex>
      SIMULASI instruksi Thumb-2 subset encoder
      tools/target.dzeck mode cortex-m/cortex-m-stm32:
      mulai dari tabel vektor (SP + Reset), jalankan Reset
      sampai semihosting SYS_EXIT. Keluaran semihosting
      SYS_WRITE0 (BKPT 0xAB, r0=4) ditulis ke stdout persis;
      tulisan MMIO (>= 0x40000000) dicatat ke stderr sebagai
      "MMIO_TULIS 0x........ 0x........". BKPT selain 0xAB
      (mis. trap pembagian nol BKPT #0), instruksi di luar
      subset, atau langkah berlebih = galat exit non-nol.
  struktur <firmware.bin> <basis-hex> <sp-hex>
      Periksa tabel vektor 16 kata: SP persis, Reset dan
      handler ganjil (bit Thumb) menunjuk ke dalam firmware
      sesudah tabel vektor, ukuran kelipatan 4.

Ini BUKAN eksekusi di CPU Cortex-M/QEMU/papan asli (tidak
ada qemu-system-arm di VM pengembangan); ini simulasi
instruksi yang sama gayanya dengan bukti RISC-V/AArch64.
"""
import struct
import sys

MASK = 0xFFFFFFFF


def s32(v):
    v &= MASK
    return v - (1 << 32) if v >= (1 << 31) else v


def struktur(path, basis, sp_harap):
    data = open(path, "rb").read()
    assert len(data) >= 68, "firmware terlalu kecil"
    assert len(data) % 4 == 0, "ukuran firmware bukan kelipatan 4"
    kata = struct.unpack_from("<16I", data, 0)
    assert kata[0] == sp_harap, \
        f"SP vektor 0x{kata[0]:08x} != 0x{sp_harap:08x}"
    reset = kata[1]
    assert reset & 1, "Reset vektor tanpa bit Thumb"
    assert basis + 64 <= (reset & ~1) < basis + len(data), \
        f"Reset 0x{reset:08x} di luar firmware"
    handler = kata[2]
    assert handler & 1, "handler vektor tanpa bit Thumb"
    assert basis + 64 <= (handler & ~1) < basis + len(data), \
        f"handler 0x{handler:08x} di luar firmware"
    for i in range(2, 16):
        assert kata[i] == handler, \
            f"vektor[{i}] 0x{kata[i]:08x} != handler bawaan"
    print(f"STRUKTUR OK ukuran={len(data)} sp=0x{kata[0]:08x} "
          f"reset=0x{reset:08x} handler=0x{handler:08x} "
          f"basis=0x{basis:08x}")
    return 0


def run(path, basis):
    data = open(path, "rb").read()
    mem = {}

    def muat(addr, bs):
        for i, b in enumerate(bs):
            mem[addr + i] = b

    def baca(addr, n):
        return bytes(mem.get(addr + i, 0) for i in range(n))

    def baca32(addr):
        return struct.unpack("<I", baca(addr, 4))[0]

    def tulis(addr, bs):
        if addr >= 0x40000000 and len(bs) == 4:
            nilai = struct.unpack("<I", bs)[0]
            print(f"MMIO_TULIS 0x{addr:08x} 0x{nilai:08x}",
                  file=sys.stderr)
        muat(addr, bs)

    muat(basis, data)
    regs = [0] * 16  # r0-r12, sp=13, lr=14, pc=15 (pc terpisah)
    regs[13] = baca32(basis)
    pc = baca32(basis + 4) & ~1
    assert baca32(basis + 4) & 1, "Reset tanpa bit Thumb"
    keluar = bytearray()
    flag_n = flag_z = flag_v = False
    langkah = 0

    def atur_nz(v):
        nonlocal flag_n, flag_z
        flag_n = bool(v & 0x80000000)
        flag_z = (v & MASK) == 0

    def kondisi(cond):
        if cond == 0:
            return flag_z
        if cond == 1:
            return not flag_z
        if cond == 10:
            return flag_n == flag_v
        if cond == 11:
            return flag_n != flag_v
        if cond == 12:
            return not flag_z and flag_n == flag_v
        if cond == 13:
            return flag_z or flag_n != flag_v
        raise AssertionError(f"kondisi {cond} di luar subset")

    while True:
        langkah += 1
        if langkah > 5000000:
            raise AssertionError("langkah simulasi berlebih "
                                 "(kemungkinan putaran tak berujung)")
        hw = struct.unpack("<H", baca(pc, 2))[0]
        berikut = pc + 2

        # Thumb-2 32 bit: 11101/11110/11111 di bit 15-11.
        if hw >> 11 in (0x1D, 0x1E, 0x1F):
            hw2 = struct.unpack("<H", baca(pc + 2, 2))[0]
            berikut = pc + 4
            # movw/movt: halfword kedua bit 15 = 0 (membedakan
            # dari b<cond>.w yang halfword pertamanya bisa sama,
            # mis. blt.w = 0xf2c0 ....).
            if hw & 0xFBF0 in (0xF240, 0xF2C0) \
                    and hw2 & 0x8000 == 0:
                imm16 = ((hw & 0xF) << 12) | (((hw >> 10) & 1) << 11) \
                    | (((hw2 >> 12) & 7) << 8) | (hw2 & 0xFF)
                rd = (hw2 >> 8) & 0xF
                if hw & 0xFBF0 == 0xF240:
                    regs[rd] = imm16
                else:
                    regs[rd] = (regs[rd] & 0xFFFF) | (imm16 << 16)
                atur_nz(regs[rd])
            elif hw & 0xFFF0 in (0xFB90, 0xFBB0):
                rn = hw & 0xF
                rd = (hw2 >> 8) & 0xF
                rm = hw2 & 0xF
                assert hw2 & 0xF0F0 == 0xF0F0, "encoding div rusak"
                a, b = regs[rn], regs[rm]
                if hw & 0xFFF0 == 0xFB90:
                    if b == 0:
                        regs[rd] = 0
                    elif s32(a) == -(1 << 31) and s32(b) == -1:
                        regs[rd] = 0x80000000
                    else:
                        q = abs(s32(a)) // abs(s32(b))
                        if (s32(a) < 0) != (s32(b) < 0):
                            q = -q
                        regs[rd] = q & MASK
                else:
                    regs[rd] = 0 if b == 0 else a // b
            elif hw & 0xF800 == 0xF000:
                s_bit = (hw >> 10) & 1
                j1 = (hw2 >> 13) & 1
                j2 = (hw2 >> 11) & 1
                imm11 = hw2 & 0x7FF
                if hw2 & 0x1000 == 0:
                    # b<cond>.w
                    cond = (hw >> 6) & 0xF
                    imm6 = hw & 0x3F
                    medan = (s_bit << 20) | (j2 << 19) | (j1 << 18) \
                        | (imm6 << 12) | (imm11 << 1)
                    if s_bit:
                        medan -= 1 << 21
                    if kondisi(cond):
                        berikut = pc + 4 + medan
                else:
                    i1 = 1 - (j1 ^ s_bit)
                    i2 = 1 - (j2 ^ s_bit)
                    imm10 = hw & 0x3FF
                    medan = (s_bit << 24) | (i1 << 23) | (i2 << 22) \
                        | (imm10 << 12) | (imm11 << 1)
                    if s_bit:
                        medan -= 1 << 25
                    if hw2 >> 14 == 0b11:
                        regs[14] = (pc + 4) | 1  # bl
                    berikut = pc + 4 + medan
            else:
                raise AssertionError(
                    f"instruksi Thumb-2 di luar subset di "
                    f"0x{pc:08x}: {hw:04x} {hw2:04x}")
            pc = berikut & MASK
            continue

        if hw & 0xF800 == 0x2000:  # movs rd, #imm8
            rd = (hw >> 8) & 7
            regs[rd] = hw & 0xFF
            atur_nz(regs[rd])
        elif hw & 0xF800 == 0x2800:  # cmp rn, #imm8
            rn = (hw >> 8) & 7
            a, b = regs[rn], hw & 0xFF
            hasil = (a - b) & MASK
            atur_nz(hasil)
            flag_v = bool(((a ^ b) & (a ^ hasil)) & 0x80000000)
        elif hw & 0xF800 == 0x3000:  # adds rd, #imm8
            rd = (hw >> 8) & 7
            regs[rd] = (regs[rd] + (hw & 0xFF)) & MASK
            atur_nz(regs[rd])
        elif hw & 0xF800 == 0x3800:  # subs rd, #imm8
            rd = (hw >> 8) & 7
            regs[rd] = (regs[rd] - (hw & 0xFF)) & MASK
            atur_nz(regs[rd])
        elif hw & 0xFE00 in (0x1800, 0x1A00, 0x1C00, 0x1E00):
            rd, rn = hw & 7, (hw >> 3) & 7
            if hw & 0xFE00 in (0x1800, 0x1A00):
                operand = regs[(hw >> 6) & 7]
            else:
                operand = (hw >> 6) & 7
            if hw & 0xFE00 in (0x1800, 0x1C00):
                regs[rd] = (regs[rn] + operand) & MASK
            else:
                regs[rd] = (regs[rn] - operand) & MASK
            atur_nz(regs[rd])
        elif hw & 0xF800 == 0x0000:  # lsls/movs rd, rm, #imm5
            rd, rm, imm5 = hw & 7, (hw >> 3) & 7, (hw >> 6) & 0x1F
            regs[rd] = (regs[rm] << imm5) & MASK
            atur_nz(regs[rd])
        elif hw & 0xFFC0 == 0x4280:  # cmp rn, rm
            rn, rm = hw & 7, (hw >> 3) & 7
            a, b = regs[rn], regs[rm]
            hasil = (a - b) & MASK
            atur_nz(hasil)
            flag_v = bool(((a ^ b) & (a ^ hasil)) & 0x80000000)
        elif hw & 0xFFC0 == 0x4240:  # negs rd, rm
            rd, rm = hw & 7, (hw >> 3) & 7
            regs[rd] = (-regs[rm]) & MASK
            atur_nz(regs[rd])
        elif hw & 0xFFC0 == 0x4340:  # muls rdn, rm, rdn
            rdn, rm = hw & 7, (hw >> 3) & 7
            regs[rdn] = (regs[rdn] * regs[rm]) & MASK
            atur_nz(regs[rdn])
        elif hw & 0xFF00 == 0x4600:  # mov rd, rm (register tinggi)
            rd = (hw & 7) + (((hw >> 7) & 1) << 3)
            rm = (hw >> 3) & 0xF
            regs[rd] = regs[rm]
        elif hw & 0xFF80 == 0x4700:  # bx rm
            berikut = regs[(hw >> 3) & 0xF] & ~1
        elif hw & 0xFF00 == 0xBE00:  # bkpt #imm
            imm = hw & 0xFF
            if imm != 0xAB:
                raise AssertionError(
                    f"trap BKPT #{imm} di 0x{pc:08x} "
                    f"(pembagian nol / handler)")
            op = regs[0]
            if op == 4:  # SYS_WRITE0
                addr = regs[1]
                for _ in range(4096):
                    c = mem.get(addr, 0)
                    if c == 0:
                        break
                    keluar.append(c)
                    addr += 1
                else:
                    raise AssertionError("SYS_WRITE0 tanpa NUL")
            elif op == 0x18:  # SYS_EXIT
                if regs[1] != 0x20026:
                    raise AssertionError(
                        f"SYS_EXIT alasan 0x{regs[1]:x} bukan "
                        f"ADP_Stopped_ApplicationExit")
                sys.stdout.buffer.write(bytes(keluar))
                print(f"LANGKAH {langkah}", file=sys.stderr)
                return 0
            else:
                raise AssertionError(
                    f"semihosting op {op} di luar subset")
        elif hw & 0xFE00 == 0xB400:  # push {mask, lr?}
            daftar = [i for i in range(8) if hw & (1 << i)]
            if hw & 0x100:
                daftar.append(14)
            regs[13] = (regs[13] - 4 * len(daftar)) & MASK
            for i, r in enumerate(daftar):
                tulis(regs[13] + 4 * i,
                      struct.pack("<I", regs[r] & MASK))
        elif hw & 0xFE00 == 0xBC00:  # pop {mask, pc?}
            daftar = [i for i in range(8) if hw & (1 << i)]
            nilai = [baca32(regs[13] + 4 * i)
                     for i in range(len(daftar))]
            regs[13] = (regs[13] + 4 * len(daftar)) & MASK
            for r, v in zip(daftar, nilai):
                regs[r] = v
            if hw & 0x100:
                berikut = baca32(regs[13]) & ~1
                regs[13] = (regs[13] + 4) & MASK
        elif hw & 0xFF80 == 0xB080:  # sub sp, #imm7*4
            regs[13] = (regs[13] - (hw & 0x7F) * 4) & MASK
        elif hw & 0xFF80 == 0xB000:  # add sp, #imm7*4
            regs[13] = (regs[13] + (hw & 0x7F) * 4) & MASK
        elif hw & 0xF800 == 0xA800:  # add rd, sp, #imm8*4
            regs[(hw >> 8) & 7] = \
                (regs[13] + (hw & 0xFF) * 4) & MASK
        elif hw & 0xF800 in (0x6800, 0x6000):  # ldr/str imm
            rd, rn = hw & 7, (hw >> 3) & 7
            addr = (regs[rn] + ((hw >> 6) & 0x1F) * 4) & MASK
            if hw & 0xF800 == 0x6800:
                regs[rd] = baca32(addr)
            else:
                tulis(addr, struct.pack("<I", regs[rd] & MASK))
        elif hw & 0xF800 in (0x5800, 0x5000):  # ldr/str register
            rd, rn, rm = hw & 7, (hw >> 3) & 7, (hw >> 6) & 7
            addr = (regs[rn] + regs[rm]) & MASK
            if hw & 0xF800 == 0x5800:
                regs[rd] = baca32(addr)
            else:
                tulis(addr, struct.pack("<I", regs[rd] & MASK))
        elif hw & 0xF800 in (0x7800, 0x7000):  # ldrb/strb imm
            rd, rn = hw & 7, (hw >> 3) & 7
            addr = (regs[rn] + ((hw >> 6) & 0x1F)) & MASK
            if hw & 0xF800 == 0x7800:
                regs[rd] = mem.get(addr, 0)
            else:
                tulis(addr, bytes([regs[rd] & 0xFF]))
        elif hw & 0xF000 == 0xD000 and ((hw >> 8) & 0xF) < 14:
            imm8 = hw & 0xFF
            if imm8 >= 128:
                imm8 -= 256
            if kondisi((hw >> 8) & 0xF):
                berikut = pc + 4 + imm8 * 2
        elif hw & 0xF800 == 0xE000:  # b imm11
            imm11 = hw & 0x7FF
            if imm11 >= 1024:
                imm11 -= 2048
            berikut = pc + 4 + imm11 * 2
            if berikut == pc:
                raise AssertionError(
                    f"putaran handler tak berujung di 0x{pc:08x}")
        else:
            raise AssertionError(
                f"instruksi di luar subset di 0x{pc:08x}: "
                f"{hw:04x}")
        pc = berikut & MASK


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "struktur" \
            and len(sys.argv) == 5:
        return struktur(sys.argv[2], int(sys.argv[3], 0),
                        int(sys.argv[4], 0))
    if len(sys.argv) >= 2 and sys.argv[1] == "run" \
            and len(sys.argv) == 4:
        return run(sys.argv[2], int(sys.argv[3], 0))
    print("pakai: bukti-bare-metal.py run <firmware.bin> <basis> | "
          "struktur <firmware.bin> <basis> <sp>", file=sys.stderr)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"GAGAL bukti-bare-metal: {e}", file=sys.stderr)
        sys.exit(1)
