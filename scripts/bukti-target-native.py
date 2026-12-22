#!/usr/bin/env python3
# Bukti target native DZECK (dipakai scripts/target-native-test.sh):
# - pe: parse header/impor PE32+, lalu EKSEKUSI kode mesin x86-64
#   di Linux dengan mock KERNEL32 (GetStdHandle/WriteFile/
#   ExitProcess). Bukan menjalankan di Windows asli.
# - macho: parse load command/bind opcode Mach-O, lalu EKSEKUSI
#   kode mesin x86-64 di Linux dengan mock libSystem
#   (_write/_exit di GOT). Bukan menjalankan di macOS asli.
# - arm: parse ELF AArch64 statis + SIMULASI instruksi subset
#   yang diemisikan encoder. Syscall Linux AArch64 diteruskan
#   ke host: read/write/close/openat, socket/bind/listen/
#   accept4/setsockopt (soket host sungguhan; accept
#   warisan 202 ditolak meniru seccomp Android), nanosleep
#   (disingkat), ioctl termios (palsu, sukses), rt_sigaction
#   (sukses). Argumen sesudah path diteruskan sebagai
#   argc/argv di stack simulasi. Bukan menjalankan di CPU
#   ARM asli / qemu.
import ctypes, os, socket, struct, sys, time

def diag(*a):
    print(*a, file=sys.stderr)

def mmap_exec(size):
    libc = ctypes.CDLL(None, use_errno=True)
    libc.mmap.restype = ctypes.c_void_p
    libc.mmap.argtypes = [ctypes.c_void_p, ctypes.c_size_t,
        ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_long]
    addr = libc.mmap(None, size, 0x1 | 0x2 | 0x4, 0x2 | 0x20, -1, 0)
    if not addr or addr == ctypes.c_void_p(-1).value:
        raise OSError("mmap gagal")
    return addr

def put(addr, off, data):
    ctypes.memmove(addr + off, data, len(data))

def put_u64(addr, off, val):
    ctypes.memmove(addr + off, struct.pack('<Q', val), 8)

def call_aligned(entry_addr, pad=0):
    # Thunk: selaraskan stack 16 lalu call entry (tak pernah kembali
    # untuk PE/Mach-O karena ExitProcess/_exit mock os._exit).
    page = mmap_exec(4096)
    prefix = bytes([0x55,0x48,0x89,0xe5,0x48,0x83,0xe4,0xf0])
    if pad:
        prefix += bytes([0x48,0x83,0xec,pad])
    rel = entry_addr - (page + len(prefix) + 5)
    code = prefix + bytes([0xe8]) + struct.pack('<i', rel) \
        + bytes([0x48,0x89,0xec,0x5d,0xc3])
    put(page, 0, code)
    ctypes.CFUNCTYPE(None)(page)()

def win64_thunk(target):
    # Terjemahkan argumen Win64 (rcx,rdx,r8,r9,[rsp+40]) ke SysV
    # (rdi,rsi,rdx,rcx,r8) lalu jmp ke callback Python.
    page = mmap_exec(4096)
    code = bytes([
        0x48,0x89,0xcf,              # mov rdi, rcx
        0x48,0x89,0xd6,              # mov rsi, rdx
        0x4c,0x89,0xc2,              # mov rdx, r8
        0x4c,0x89,0xc9,              # mov rcx, r9
        0x4c,0x8b,0x44,0x24,0x28,    # mov r8, [rsp+40]
        0x48,0xb8]) + struct.pack('<Q', target) + bytes([0xff,0xe0])
    put(page, 0, code)
    return page

# ---------------- PE ----------------
def run_pe(path):
    d = open(path, 'rb').read()
    assert d[:2] == b'MZ', "MZ hilang"
    pe = struct.unpack_from('<I', d, 0x3c)[0]
    assert d[pe:pe+4] == b'PE\0\0', "tanda PE hilang"
    machine, nsect = struct.unpack_from('<HH', d, pe + 4)
    assert machine == 0x8664, hex(machine)
    opt = pe + 24
    magic = struct.unpack_from('<H', d, opt)[0]
    assert magic == 0x20b, hex(magic)
    entry_rva = struct.unpack_from('<I', d, opt + 16)[0]
    image_base = struct.unpack_from('<Q', d, opt + 24)[0]
    subsystem = struct.unpack_from('<H', d, opt + 68)[0]
    imp_rva, imp_size = struct.unpack_from('<II', d, opt + 112 + 8)
    iat_rva, iat_size = struct.unpack_from('<II', d, opt + 112 + 96)
    assert subsystem == 3 and imp_rva and iat_rva
    sects = []
    soff = opt + 240
    for i in range(nsect):
        name = d[soff+40*i:soff+40*i+8].rstrip(b'\0').decode()
        vsize, va, rawsize, rawptr = struct.unpack_from(
            '<IIII', d, soff + 40*i + 8)
        chars = struct.unpack_from('<I', d, soff + 40*i + 36)[0]
        sects.append((name, vsize, va, rawsize, rawptr, chars))
    diag("PE sections:", sects)
    def rva_bytes(rva, n):
        for name, vsize, va, rawsize, rawptr, chars in sects:
            if va <= rva < va + max(vsize, rawsize):
                o = rawptr + (rva - va)
                return d[o:o+n]
        raise AssertionError("RVA tak dikenal %#x" % rva)
    def cstr_rva(rva):
        out = b''
        while True:
            c = rva_bytes(rva + len(out), 1)
            if c == b'\0':
                return out.decode()
            out += c
    ilt_rva, _, _, dll_rva, first_thunk = struct.unpack_from(
        '<IIIII', rva_bytes(imp_rva, 20))
    dll = cstr_rva(dll_rva)
    names = []
    i = 0
    while True:
        ent = struct.unpack('<Q', rva_bytes(ilt_rva + 8*i, 8))[0]
        if ent == 0:
            break
        names.append(cstr_rva(ent + 2))
        i += 1
    diag("PE entry_rva=%#x image_base=%#x impor %s %s" %
         (entry_rva, image_base, dll, names))
    assert dll == "KERNEL32.dll"
    assert names == ["GetStdHandle", "WriteFile", "ExitProcess"], names
    total = max(va + max(vsize, rawsize) for _, vsize, va, rawsize, _, _ in sects)
    base = mmap_exec((total + 0xfff) & ~0xfff)
    for name, vsize, va, rawsize, rawptr, chars in sects:
        put(base, va, d[rawptr:rawptr+rawsize])
    keep = []
    def make_cb(sig, fn):
        cb = sig(fn)
        keep.append(cb)
        return ctypes.cast(cb, ctypes.c_void_p).value
    def get_std_handle(n):
        assert n == -11, n
        return 0x1234
    def write_file(handle, buf, length, written, overlapped):
        assert handle == 0x1234, hex(handle)
        data = ctypes.string_at(buf, length)
        os.write(1, data)
        if written:
            ctypes.memmove(written, struct.pack('<I', length), 4)
        return 1
    def exit_process(code):
        sys.stdout.flush()
        os._exit(code)
    cbs = {
        "GetStdHandle": make_cb(
            ctypes.CFUNCTYPE(ctypes.c_void_p, ctypes.c_int),
            get_std_handle),
        "WriteFile": make_cb(
            ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p,
                ctypes.c_void_p, ctypes.c_uint32, ctypes.c_void_p,
                ctypes.c_void_p), write_file),
        "ExitProcess": make_cb(
            ctypes.CFUNCTYPE(None, ctypes.c_uint32), exit_process),
    }
    for i, name in enumerate(names):
        put_u64(base, first_thunk + 8*i, win64_thunk(cbs[name]))
    call_aligned(base + entry_rva)
    raise AssertionError("entry PE kembali tanpa ExitProcess")

# ---------------- Mach-O ----------------
def run_macho(path):
    d = open(path, 'rb').read()
    magic, cputype, sub, ftype, ncmds, sizeofcmds, flags, _ = \
        struct.unpack_from('<IIIIIIII', d, 0)
    assert magic == 0xfeedfacf and cputype == 0x01000007 and ftype == 2
    off = 32
    segs = {}
    entryoff = None
    dylib = None
    bind = None
    symtab = None
    for _ in range(ncmds):
        cmd, cmdsize = struct.unpack_from('<II', d, off)
        if cmd == 0x19:
            name = d[off+8:off+24].rstrip(b'\0').decode()
            vmaddr, vmsize, fileoff, filesize = struct.unpack_from(
                '<QQQQ', d, off + 24)
            nsects = struct.unpack_from('<I', d, off + 64)[0]
            sects = []
            for i in range(nsects):
                so = off + 72 + 80*i
                sname = d[so:so+16].rstrip(b'\0').decode()
                addr, size = struct.unpack_from('<QQ', d, so + 32)
                soff, salign = struct.unpack_from('<II', d, so + 48)
                sflags, res1 = struct.unpack_from('<II', d, so + 64)
                sects.append((sname, addr, size, soff, sflags, res1))
            segs[name] = (vmaddr, vmsize, fileoff, filesize, sects)
        elif cmd == 0x80000028:
            entryoff = struct.unpack_from('<Q', d, off + 8)[0]
        elif cmd == 0xc:
            noff = struct.unpack_from('<I', d, off + 8)[0]
            end = d.index(b'\0', off + noff)
            dylib = d[off+noff:end].decode()
        elif cmd == 0x80000022:
            bind_off, bind_size = struct.unpack_from('<II', d, off + 16)
            bind = d[bind_off:bind_off+bind_size]
        elif cmd == 0x2:
            symtab = struct.unpack_from('<IIII', d, off + 8)
        off += cmdsize
    diag("MachO segs:", {k: v[:4] for k, v in segs.items()},
         "entryoff=%#x" % entryoff, "dylib", dylib)
    assert dylib == "/usr/lib/libSystem.B.dylib", dylib
    assert "__TEXT" in segs and "__DATA" in segs
    # decode bind opcodes
    binds = []
    i = 0
    seg_idx = None
    seg_off = 0
    symbol = None
    while i < len(bind):
        op = bind[i] & 0xf0
        imm = bind[i] & 0x0f
        i += 1
        if op == 0x00:
            break
        elif op == 0x10:
            pass
        elif op == 0x40:
            end = bind.index(b'\0', i)
            symbol = bind[i:end].decode()
            i = end + 1
        elif op == 0x50:
            pass
        elif op == 0x70:
            seg_idx = imm
            seg_off = bind[i]
            i += 1
        elif op == 0x90:
            binds.append((seg_idx, seg_off, symbol))
        else:
            raise AssertionError("bind opcode %#x" % op)
    diag("MachO binds:", binds)
    assert binds == [(1, 0, "_write"), (1, 8, "_exit")], binds
    # symtab names
    symoff, nsyms, stroff, strsize = symtab
    symnames = []
    for i in range(nsyms):
        strx = struct.unpack_from('<I', d, symoff + 16*i)[0]
        end = d.index(b'\0', stroff + strx)
        symnames.append(d[stroff+strx:end].decode())
    diag("MachO symtab:", symnames)
    assert symnames == ["_write", "_exit"]
    text_vmaddr, text_vmsize, _, _, _ = segs["__TEXT"]
    data_vmaddr, data_vmsize, data_fileoff, data_filesize, _ = segs["__DATA"]
    total = text_vmsize + data_vmsize
    base = mmap_exec(total)
    put(base, 0, d[:text_vmsize])
    put(base, text_vmsize, d[data_fileoff:data_fileoff+data_filesize])
    keep = []
    def write_cb(fd, buf, length):
        assert fd == 1
        return os.write(1, ctypes.string_at(buf, length))
    def exit_cb(code):
        sys.stdout.flush()
        os._exit(code)
    cbw = ctypes.CFUNCTYPE(ctypes.c_longlong, ctypes.c_int,
        ctypes.c_void_p, ctypes.c_size_t)(write_cb)
    cbe = ctypes.CFUNCTYPE(None, ctypes.c_int)(exit_cb)
    keep += [cbw, cbe]
    put_u64(base, text_vmsize + 0, ctypes.cast(cbw, ctypes.c_void_p).value)
    put_u64(base, text_vmsize + 8, ctypes.cast(cbe, ctypes.c_void_p).value)
    call_aligned(base + entryoff, pad=8)
    raise AssertionError("entry Mach-O kembali tanpa _exit")

# ---------------- ARM64 ELF simulator ----------------
MASK = (1 << 64) - 1
def s64(v):
    v &= MASK
    return v - (1 << 64) if v >> 63 else v

def run_arm(path, argv=None):
    d = open(path, 'rb').read()
    assert d[:4] == b'\x7fELF' and d[4] == 2 and d[5] == 1
    etype, machine = struct.unpack_from('<HH', d, 16)
    entry, phoff = struct.unpack_from('<QQ', d, 24)
    phentsize, phnum = struct.unpack_from('<HH', d, 54)
    assert etype == 2 and machine == 183, (etype, machine)
    loads = []
    for i in range(phnum):
        p_type, p_flags, p_off, p_va, _, p_filesz, p_memsz, _ = \
            struct.unpack_from('<IIQQQQQQ', d, phoff + phentsize*i)
        diag("ELF phdr type=%#x flags=%d off=%#x va=%#x filesz=%d" %
             (p_type, p_flags, p_off, p_va, p_filesz))
        if p_type == 1:
            loads.append((p_va, p_off, p_filesz, p_memsz))
        assert p_type != 3, "PT_INTERP tidak boleh ada (statis)"
    diag("ELF entry=%#x" % entry)
    base_va = loads[0][0]
    mem_end = max(va + memsz for va, _, _, memsz in loads)
    mem = bytearray(mem_end - base_va)
    for va, off, filesz, _ in loads:
        mem[va - base_va:va - base_va + filesz] = d[off:off+filesz]
    stack = bytearray(1 << 20)
    stack_base = 0x7f000000
    def read_mem(addr, n):
        if stack_base <= addr < stack_base + len(stack):
            o = addr - stack_base
            return bytes(stack[o:o+n])
        o = addr - base_va
        assert 0 <= o and o + n <= len(mem), hex(addr)
        return bytes(mem[o:o+n])
    def write_mem(addr, data):
        if stack_base <= addr < stack_base + len(stack):
            o = addr - stack_base
            stack[o:o+len(data)] = data
            return
        o = addr - base_va
        assert 0 <= o and o + len(data) <= len(mem), hex(addr)
        mem[o:o+len(data)] = data
    regs = [0]*31
    # Stack awal ala kernel: argc, argv..., NULL, envp NULL,
    # auxv AT_NULL. String argumen di puncak stack.
    args = [path] + list(argv or [])
    str_ptrs = []
    top = stack_base + len(stack)
    for a in reversed(args):
        b = a.encode() + b'\0'
        top -= len(b)
        stack[top - stack_base:top - stack_base + len(b)] = b
        str_ptrs.append(top)
    str_ptrs.reverse()
    top &= ~15
    words = [len(args)] + str_ptrs + [0, 0, 0, 0]
    sp = top - 8 * len(words)
    sp &= ~15
    for i, v in enumerate(words):
        struct.pack_into('<Q', stack, sp - stack_base + 8 * i, v)
    pc = entry
    socks = {}
    next_fd = [100]
    flags = {'N': 0, 'Z': 0, 'C': 0, 'V': 0}
    def get(r):
        return sp if r == 31 else regs[r]
    def setr(r, v):
        nonlocal sp
        if r == 31:
            sp = v & MASK
        else:
            regs[r] = v & MASK
    def set_flags_sub(a, b):
        r = (a - b) & MASK
        flags['N'] = 1 if r >> 63 else 0
        flags['Z'] = 1 if r == 0 else 0
        flags['C'] = 1 if a >= b else 0
        flags['V'] = 1 if ((a ^ b) & (a ^ r)) >> 63 else 0
    def set_flags_add(a, b):
        r = (a + b) & MASK
        flags['N'] = 1 if r >> 63 else 0
        flags['Z'] = 1 if r == 0 else 0
        flags['C'] = 1 if a + b > MASK else 0
        flags['V'] = 1 if ((~(a ^ b)) & (a ^ r)) >> 63 else 0
    def cond_ok(c):
        n, z, v = flags['N'], flags['Z'], flags['V']
        return {0: z == 1, 1: z == 0, 10: n == v, 11: n != v,
                12: z == 0 and n == v, 13: z == 1 or n != v}[c]
    # Cache kata instruksi segmen berkas (kode tidak
    # mengubah diri; segmen R+X).
    code_words = struct.unpack(
        '<%dI' % (len(mem) // 4), bytes(mem[:len(mem) // 4 * 4]))
    steps = 0
    while True:
        steps += 1
        assert steps < 200000000, "simulasi ARM terlalu panjang"
        ci = (pc - base_va) // 4
        if 0 <= ci < len(code_words) and pc % 4 == 0:
            w = code_words[ci]
        else:
            w = struct.unpack('<I', read_mem(pc, 4))[0]
        npc = pc + 4
        rd, rn, rm = w & 31, (w >> 5) & 31, (w >> 16) & 31
        if w == 0xd65f03c0:  # ret
            npc = regs[30]
        elif w == 0xd4000001:  # svc
            num = regs[8]
            if num == 64:  # write
                data = read_mem(regs[1], regs[2])
                if regs[0] in socks:
                    regs[0] = socks[regs[0]].send(data)
                else:
                    regs[0] = os.write(regs[0], data)
            elif num == 63:  # read
                if regs[0] in socks:
                    data = socks[regs[0]].recv(regs[2])
                else:
                    data = os.read(regs[0], regs[2])
                write_mem(regs[1], data)
                regs[0] = len(data)
            elif num == 57:  # close
                if regs[0] in socks:
                    socks.pop(regs[0]).close()
                else:
                    os.close(regs[0])
                regs[0] = 0
            elif num == 56:  # openat(AT_FDCWD, path, flags)
                raw = read_mem(regs[1], 1024)
                fpath = raw[:raw.index(b'\0')].decode()
                try:
                    regs[0] = os.open(fpath, regs[2] & 3)
                except OSError as e:
                    regs[0] = -e.errno
            elif num == 198:  # socket
                sk = socket.socket(socket.AF_INET,
                                   socket.SOCK_STREAM)
                fd = next_fd[0]; next_fd[0] += 1
                socks[fd] = sk
                regs[0] = fd
            elif num == 208:  # setsockopt
                sk = socks[regs[0]]
                val = struct.unpack('<i',
                                    read_mem(regs[3], 4))[0]
                sk.setsockopt(socket.SOL_SOCKET,
                              socket.SO_REUSEADDR, val)
                regs[0] = 0
            elif num == 200:  # bind
                sa = read_mem(regs[1], 16)
                port = struct.unpack('>H', sa[2:4])[0]
                try:
                    socks[regs[0]].bind(('0.0.0.0', port))
                    regs[0] = 0
                except OSError as e:
                    regs[0] = -e.errno
            elif num == 201:  # listen
                socks[regs[0]].listen(regs[1])
                regs[0] = 0
            elif num == 202:  # accept warisan: DIBLOKIR seccomp Android (SIGSYS)
                raise AssertionError(
                    "syscall accept (202) diblokir seccomp "
                    "Android; pakai accept4 (242)")
            elif num == 242:  # accept4(fd, NULL, NULL, SOCK_CLOEXEC)
                assert regs[1] == 0 and regs[2] == 0
                assert regs[3] == 524288, regs[3]
                conn, _ = socks[regs[0]].accept()
                fd = next_fd[0]; next_fd[0] += 1
                socks[fd] = conn
                regs[0] = fd
            elif num == 101:  # nanosleep: singkat saja
                sec, nsec = struct.unpack(
                    '<qq', read_mem(regs[0], 16))
                time.sleep(min(sec + nsec / 1e9, 0.05))
                regs[0] = 0
            elif num in (29, 134):  # ioctl termios / sigaction
                regs[0] = 0
            elif num == 93:
                diag("ARM simulasi exit=%d langkah=%d" % (regs[0], steps))
                sys.stdout.flush()
                os._exit(regs[0] & 0xff)
            else:
                raise AssertionError("syscall %d" % num)
        elif w == 0xd4200000:
            raise AssertionError("brk (trap pembagian) tercapai")
        elif w == 0xa9bf7bfd:  # stp x29,x30,[sp,#-16]!
            sp -= 16
            write_mem(sp, struct.pack('<QQ', regs[29], regs[30]))
        elif w == 0xa8c17bfd:  # ldp x29,x30,[sp],#16
            regs[29], regs[30] = struct.unpack('<QQ', read_mem(sp, 16))
            sp += 16
        elif (w >> 23) == 0x1a5:  # movz
            imm = (w >> 5) & 0xffff
            shift = ((w >> 21) & 3) * 16
            setr(rd, imm << shift)
        elif (w >> 23) == 0x1e5:  # movk
            imm = (w >> 5) & 0xffff
            shift = ((w >> 21) & 3) * 16
            setr(rd, (get(rd) & ~(0xffff << shift)) | (imm << shift))
        elif (w & 0x9f000000) == 0x10000000:  # adr
            immlo, immhi = (w >> 29) & 3, (w >> 5) & 0x7ffff
            imm = (immhi << 2) | immlo
            if imm >> 20:
                imm -= 1 << 21
            setr(rd, pc + imm)
        elif (w >> 26) == 0x05:  # b
            imm = w & 0x3ffffff
            if imm >> 25:
                imm -= 1 << 26
            npc = pc + imm * 4
        elif (w >> 26) == 0x25:  # bl
            imm = w & 0x3ffffff
            if imm >> 25:
                imm -= 1 << 26
            regs[30] = pc + 4
            npc = pc + imm * 4
        elif (w >> 24) == 0x54:  # b.cond
            imm = (w >> 5) & 0x7ffff
            if imm >> 18:
                imm -= 1 << 19
            if cond_ok(w & 15):
                npc = pc + imm * 4
        elif (w >> 24) in (0x91, 0xd1, 0xf1, 0xb1):  # add/sub/cmp/cmn imm
            imm = (w >> 10) & 0xfff
            top = w >> 24
            if top == 0x91:
                setr(rd, get(rn) + imm)
            elif top == 0xd1:
                setr(rd, get(rn) - imm)
            elif top == 0xf1:
                set_flags_sub(get(rn), imm)
            else:
                set_flags_add(get(rn), imm)
        elif (w >> 24) in (0x8b, 0xcb, 0xeb):  # add/sub/cmp reg
            top = w >> 24
            shifted = (get(rm) << ((w >> 10) & 0x3f)) & MASK
            if top == 0x8b:
                setr(rd, get(rn) + shifted)
            elif top == 0xcb:
                setr(rd, (0 if rn == 31 else regs[rn]) - shifted
                     if rn == 31 else get(rn) - shifted)
            else:
                set_flags_sub(get(rn), shifted)
        elif (w >> 24) in (0x8a, 0xaa, 0xca):  # and/bic/orr/eor
            top = w >> 24
            a = 0 if rn == 31 else regs[rn]
            b = get(rm)
            if (w >> 21) & 1:  # N: bic/orn/eon
                b = (~b) & MASK
            if top == 0x8a:
                setr(rd, a & b)
            elif top == 0xaa:
                setr(rd, a | b)
            else:
                setr(rd, a ^ b)
        elif (w >> 24) == 0xd3:  # ubfm (lsr imm)
            immr, imms = (w >> 16) & 0x3f, (w >> 10) & 0x3f
            assert imms == 63, hex(w)
            setr(rd, get(rn) >> immr)
        elif (w >> 24) == 0x9b:  # madd/msub/mul
            ra = (w >> 10) & 31
            prod = (get(rn) * get(rm)) & MASK
            if (w >> 15) & 1:
                setr(rd, get(ra) - prod)
            else:
                setr(rd, prod + (0 if ra == 31 else regs[ra]))
        elif (w & 0xffe0fc00) in (0x9ac00800, 0x9ac00c00):  # udiv/sdiv
            a, b = get(rn), get(rm)
            assert b != 0
            if ((w >> 10) & 0x3f) == 3:
                q = abs(s64(a)) // abs(s64(b))
                if (s64(a) < 0) != (s64(b) < 0):
                    q = -q
                setr(rd, q)
            else:
                setr(rd, a // b)
        elif (w & 0xffc00000) == 0xf9000000:  # str unsigned
            imm = ((w >> 10) & 0xfff) * 8
            write_mem(get(rn) + imm, struct.pack('<Q', get(rd)))
        elif (w & 0xffc00000) == 0xf9400000:  # ldr unsigned
            imm = ((w >> 10) & 0xfff) * 8
            setr(rd, struct.unpack('<Q', read_mem(get(rn) + imm, 8))[0])
        elif w == 0xf81f0fe0:  # str x0,[sp,#-16]!
            sp -= 16
            write_mem(sp, struct.pack('<Q', regs[0]))
        elif (w & 0xffe00c00) == 0xf8400400:  # ldr post-index
            imm = (w >> 12) & 0x1ff
            if imm >> 8:
                imm -= 1 << 9
            setr(rd, struct.unpack('<Q', read_mem(get(rn), 8))[0])
            setr(rn, get(rn) + imm)
        elif (w & 0xffc00000) == 0x39000000:  # strb unsigned
            imm = (w >> 10) & 0xfff
            write_mem(get(rn) + imm, bytes([get(rd) & 0xff]))
        elif (w & 0xffc00000) == 0x39400000:  # ldrb unsigned
            imm = (w >> 10) & 0xfff
            setr(rd, read_mem(get(rn) + imm, 1)[0])
        elif (w & 0xffe0fc00) in (0xf8607800, 0xf8207800,
                                  0x38606800, 0x38206800):
            # ldr/str x,[rn,rm,lsl#3] dan ldrb/strb w,[rn,rm]
            base = w & 0xffe0fc00
            if base in (0xf8607800, 0xf8207800):
                addr = get(rn) + get(rm) * 8
                if base == 0xf8607800:
                    setr(rd, struct.unpack(
                        '<Q', read_mem(addr, 8))[0])
                else:
                    write_mem(addr, struct.pack('<Q', get(rd)))
            else:
                addr = get(rn) + get(rm)
                if base == 0x38606800:
                    setr(rd, read_mem(addr, 1)[0])
                else:
                    write_mem(addr, bytes([get(rd) & 0xff]))
        elif (w & 0xffc00000) in (0xb9400000, 0xb9000000,
                                  0x79000000):
            # ldr/str w unsigned, strh unsigned
            if (w & 0xffc00000) == 0x79000000:
                imm = ((w >> 10) & 0xfff) * 2
                write_mem(get(rn) + imm,
                          struct.pack('<H', get(rd) & 0xffff))
            elif (w & 0xffc00000) == 0xb9400000:
                imm = ((w >> 10) & 0xfff) * 4
                setr(rd, struct.unpack(
                    '<I', read_mem(get(rn) + imm, 4))[0])
            else:
                imm = ((w >> 10) & 0xfff) * 4
                write_mem(get(rn) + imm,
                          struct.pack('<I', get(rd) & 0xffffffff))
        elif (w >> 16) == 0x9a9f:  # cset (csinc xzr,xzr)
            cond = ((w >> 12) & 15) ^ 1
            setr(rd, 1 if cond_ok(cond) else 0)
        else:
            raise AssertionError("instruksi ARM tak dikenal %#010x di %#x"
                                 % (w, pc))
        pc = npc

if __name__ == '__main__':
    mode, path = sys.argv[1], sys.argv[2]
    if mode == 'arm':
        run_arm(path, sys.argv[3:])
    else:
        {'pe': run_pe, 'macho': run_macho}[mode](path)
