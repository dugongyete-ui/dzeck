.intel_syntax noprefix
.text
.globl dzeck_metrik__baru
dzeck_metrik__baru:
    push rbp
    mov rbp, rsp
    sub rsp, 464
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-8], rax
    mov QWORD PTR [rbp-16], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-40], rax
    mov QWORD PTR [rbp-48], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-64], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-72], rax
    mov QWORD PTR [rbp-80], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-88], rax
    mov QWORD PTR [rbp-96], 1
    mov rdi, 7
    call dzeck_rt_alloc
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+0], rcx
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+8], rcx
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov QWORD PTR [rbp-48], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+16], rcx
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-64], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+24], rcx
    push rax
    mov rax, QWORD PTR [rbp-72]
    mov QWORD PTR [rbp-80], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+32], rcx
    push rax
    mov rax, QWORD PTR [rbp-88]
    mov QWORD PTR [rbp-96], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+40], rcx
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+48], rcx
    push rax
    pop rax
    push rax
    cmp QWORD PTR [rbp-96], 0
    je .Ldropskip2
    mov rdi, QWORD PTR [rbp-88]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-96], 0
.Ldropskip2:
    cmp QWORD PTR [rbp-80], 0
    je .Ldropskip3
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-80], 0
.Ldropskip3:
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip4
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call dzeck_drop_Vec_i64_
    add rsp, 8
    mov QWORD PTR [rbp-64], 0
.Ldropskip4:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip5
    mov rdi, QWORD PTR [rbp-40]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-48], 0
.Ldropskip5:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip6
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip6:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip7
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip7:
    pop rax
    jmp .Lepilog1
    cmp QWORD PTR [rbp-96], 0
    je .Ldropskip8
    mov rdi, QWORD PTR [rbp-88]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-96], 0
.Ldropskip8:
    cmp QWORD PTR [rbp-80], 0
    je .Ldropskip9
    mov rdi, QWORD PTR [rbp-72]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-80], 0
.Ldropskip9:
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip10
    mov rdi, QWORD PTR [rbp-56]
    call dzeck_drop_Vec_i64_
    mov QWORD PTR [rbp-64], 0
.Ldropskip10:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip11
    mov rdi, QWORD PTR [rbp-40]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-48], 0
.Ldropskip11:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip12
    mov rdi, QWORD PTR [rbp-24]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-32], 0
.Ldropskip12:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip13
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-16], 0
.Ldropskip13:
    xor eax, eax
.Lepilog1:
    leave
    ret
.globl dzeck_metrik__kesehatan_baru
dzeck_metrik__kesehatan_baru:
    push rbp
    mov rbp, rsp
    sub rsp, 288
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-8], rax
    mov QWORD PTR [rbp-16], 1
    mov rdi, 1
    call dzeck_rt_alloc
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+0], rcx
    push rax
    pop rax
    push rax
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip15
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_Vec_metrik__Pemeriksaan_
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip15:
    pop rax
    jmp .Lepilog14
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip16
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_Vec_metrik__Pemeriksaan_
    mov QWORD PTR [rbp-16], 0
.Ldropskip16:
    xor eax, eax
.Lepilog14:
    leave
    ret
.globl dzeck_metrik__nama_metrik_sah
dzeck_metrik__nama_metrik_sah:
    push rbp
    mov rbp, rsp
    sub rsp, 768
    mov QWORD PTR [rbp-8], rdi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_chars
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    call dzeck_rt_vec_len
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse18
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip20
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip20:
    pop rax
    jmp .Lepilog17
    xor eax, eax
    jmp .Lendif19
.Lelse18:
    xor eax, eax
.Lendif19:
    mov rax, 0
    mov QWORD PTR [rbp-32], rax
.Lwhile21:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile22
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov QWORD PTR [rbp-40], rax
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 97
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort27
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 122
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend28
.Lshort27:
    xor eax, eax
.Lshortend28:
    test rax, rax
    jne .Lshort25
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 65
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort29
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 90
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend30
.Lshort29:
    xor eax, eax
.Lshortend30:
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend26
.Lshort25:
    mov rax, 1
.Lshortend26:
    test rax, rax
    jne .Lshort23
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 95
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend24
.Lshort23:
    mov rax, 1
.Lshortend24:
    mov QWORD PTR [rbp-48], rax
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 48
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort31
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 57
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend32
.Lshort31:
    xor eax, eax
.Lshortend32:
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lshort37
    mov rax, QWORD PTR [rbp-48]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend38
.Lshort37:
    xor eax, eax
.Lshortend38:
    test rax, rax
    je .Lshort35
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 58
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setne al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend36
.Lshort35:
    xor eax, eax
.Lshortend36:
    test rax, rax
    je .Lelse33
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip39
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip39:
    pop rax
    jmp .Lepilog17
    xor eax, eax
    jmp .Lendif34
.Lelse33:
    xor eax, eax
.Lendif34:
    mov rax, QWORD PTR [rbp-48]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lshort44
    mov rax, QWORD PTR [rbp-56]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend45
.Lshort44:
    xor eax, eax
.Lshortend45:
    test rax, rax
    je .Lshort42
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 58
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setne al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend43
.Lshort42:
    xor eax, eax
.Lshortend43:
    test rax, rax
    je .Lelse40
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip46
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip46:
    pop rax
    jmp .Lepilog17
    xor eax, eax
    jmp .Lendif41
.Lelse40:
    xor eax, eax
.Lendif41:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-32], rax
    jmp .Lwhile21
.Lendwhile22:
    xor eax, eax
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip47
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip47:
    pop rax
    jmp .Lepilog17
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip48
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_Vec_char_
    mov QWORD PTR [rbp-24], 0
.Ldropskip48:
    xor eax, eax
.Lepilog17:
    leave
    ret
.globl dzeck_metrik__nama_label_sah
dzeck_metrik__nama_label_sah:
    push rbp
    mov rbp, rsp
    sub rsp, 704
    mov QWORD PTR [rbp-8], rdi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_chars
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    call dzeck_rt_vec_len
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse50
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip52
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip52:
    pop rax
    jmp .Lepilog49
    xor eax, eax
    jmp .Lendif51
.Lelse50:
    xor eax, eax
.Lendif51:
    mov rax, 0
    mov QWORD PTR [rbp-32], rax
.Lwhile53:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile54
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov QWORD PTR [rbp-40], rax
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 97
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort59
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 122
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend60
.Lshort59:
    xor eax, eax
.Lshortend60:
    test rax, rax
    jne .Lshort57
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 65
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort61
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 90
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend62
.Lshort61:
    xor eax, eax
.Lshortend62:
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend58
.Lshort57:
    mov rax, 1
.Lshortend58:
    test rax, rax
    jne .Lshort55
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 95
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend56
.Lshort55:
    mov rax, 1
.Lshortend56:
    mov QWORD PTR [rbp-48], rax
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 48
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lshort63
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 57
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setle al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend64
.Lshort63:
    xor eax, eax
.Lshortend64:
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lshort67
    mov rax, QWORD PTR [rbp-48]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend68
.Lshort67:
    xor eax, eax
.Lshortend68:
    test rax, rax
    je .Lelse65
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip69
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip69:
    pop rax
    jmp .Lepilog49
    xor eax, eax
    jmp .Lendif66
.Lelse65:
    xor eax, eax
.Lendif66:
    mov rax, QWORD PTR [rbp-48]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lshort72
    mov rax, QWORD PTR [rbp-56]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend73
.Lshort72:
    xor eax, eax
.Lshortend73:
    test rax, rax
    je .Lelse70
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip74
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip74:
    pop rax
    jmp .Lepilog49
    xor eax, eax
    jmp .Lendif71
.Lelse70:
    xor eax, eax
.Lendif71:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-32], rax
    jmp .Lwhile53
.Lendwhile54:
    xor eax, eax
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip75
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip75:
    pop rax
    jmp .Lepilog49
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip76
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_Vec_char_
    mov QWORD PTR [rbp-24], 0
.Ldropskip76:
    xor eax, eax
.Lepilog49:
    leave
    ret
.globl dzeck_metrik__escape_label
dzeck_metrik__escape_label:
    push rbp
    mov rbp, rsp
    sub rsp, 544
    mov QWORD PTR [rbp-8], rdi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_chars
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    mov rax, 0
    mov QWORD PTR [rbp-48], rax
.Lwhile78:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile79
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 92
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse80
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-64], rax
    lea rax, [rip+.Lstr1]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-72], rax
    mov rdi, QWORD PTR [rbp-64]
    mov rsi, QWORD PTR [rbp-72]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
    jmp .Lendif81
.Lelse80:
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 34
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse82
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-88], rax
    lea rax, [rip+.Lstr2]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-96], rax
    mov rdi, QWORD PTR [rbp-88]
    mov rsi, QWORD PTR [rbp-96]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-88]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
    jmp .Lendif83
.Lelse82:
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 10
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse84
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-112], rax
    lea rax, [rip+.Lstr3]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-120], rax
    mov rdi, QWORD PTR [rbp-112]
    mov rsi, QWORD PTR [rbp-120]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-112]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-120]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
    jmp .Lendif85
.Lelse84:
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-136], rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    call dzeck_rt_char_to_str
    mov QWORD PTR [rbp-144], rax
    mov rdi, QWORD PTR [rbp-136]
    mov rsi, QWORD PTR [rbp-144]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-136]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-144]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
.Lendif85:
.Lendif83:
.Lendif81:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-48], rax
    jmp .Lwhile78
.Lendwhile79:
    xor eax, eax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip86
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip86:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip87
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip87:
    pop rax
    jmp .Lepilog77
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip88
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_String
    mov QWORD PTR [rbp-40], 0
.Ldropskip88:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip89
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_Vec_char_
    mov QWORD PTR [rbp-24], 0
.Ldropskip89:
    xor eax, eax
.Lepilog77:
    leave
    ret
.globl dzeck_metrik__escape_bantuan
dzeck_metrik__escape_bantuan:
    push rbp
    mov rbp, rsp
    sub rsp, 512
    mov QWORD PTR [rbp-8], rdi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_chars
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    mov rax, 0
    mov QWORD PTR [rbp-48], rax
.Lwhile91:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile92
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 92
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse93
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-64], rax
    lea rax, [rip+.Lstr1]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-72], rax
    mov rdi, QWORD PTR [rbp-64]
    mov rsi, QWORD PTR [rbp-72]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
    jmp .Lendif94
.Lelse93:
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 10
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse95
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-88], rax
    lea rax, [rip+.Lstr3]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-96], rax
    mov rdi, QWORD PTR [rbp-88]
    mov rsi, QWORD PTR [rbp-96]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-88]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
    jmp .Lendif96
.Lelse95:
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-112], rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    call dzeck_rt_char_to_str
    mov QWORD PTR [rbp-120], rax
    mov rdi, QWORD PTR [rbp-112]
    mov rsi, QWORD PTR [rbp-120]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-112]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-120]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    xor eax, eax
.Lendif96:
.Lendif94:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-48], rax
    jmp .Lwhile91
.Lendwhile92:
    xor eax, eax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip97
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip97:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip98
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_Vec_char_
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip98:
    pop rax
    jmp .Lepilog90
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip99
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_String
    mov QWORD PTR [rbp-40], 0
.Ldropskip99:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip100
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_Vec_char_
    mov QWORD PTR [rbp-24], 0
.Ldropskip100:
    xor eax, eax
.Lepilog90:
    leave
    ret
.globl dzeck_metrik__label_kanonik
dzeck_metrik__label_kanonik:
    push rbp
    mov rbp, rsp
    sub rsp, 544
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-16], rsi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    call dzeck_rt_vec_len
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse102
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    push rax
    pop rax
    jmp .Lepilog101
    xor eax, eax
    jmp .Lendif103
.Lelse102:
    xor eax, eax
.Lendif103:
    lea rax, [rip+.Lstr4]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, 0
    mov QWORD PTR [rbp-40], rax
.Lwhile104:
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile105
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setg al
    movzx rax, al
    test rax, rax
    je .Lelse106
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-48], rax
    lea rax, [rip+.Lstr5]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-56], rax
    mov rdi, QWORD PTR [rbp-48]
    mov rsi, QWORD PTR [rbp-56]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    xor eax, eax
    jmp .Lendif107
.Lelse106:
    xor eax, eax
.Lendif107:
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-72], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-80], rax
    mov rdi, QWORD PTR [rbp-72]
    mov rsi, QWORD PTR [rbp-80]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-80]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-96], rax
    lea rax, [rip+.Lstr6]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-104], rax
    mov rdi, QWORD PTR [rbp-96]
    mov rsi, QWORD PTR [rbp-104]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-104]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-120], rax
    mov rax, QWORD PTR [rbp-16]
    mov rax, QWORD PTR [rax]
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_elem_addr
    push rax
    pop rdi
    call dzeck_metrik__escape_label
    mov QWORD PTR [rbp-128], rax
    mov rdi, QWORD PTR [rbp-120]
    mov rsi, QWORD PTR [rbp-128]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-120]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-128]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-144], rax
    lea rax, [rip+.Lstr7]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-152], rax
    mov rdi, QWORD PTR [rbp-144]
    mov rsi, QWORD PTR [rbp-152]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-144]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-152]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-40], rax
    jmp .Lwhile104
.Lendwhile105:
    xor eax, eax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-168], rax
    lea rax, [rip+.Lstr8]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-176], rax
    mov rdi, QWORD PTR [rbp-168]
    mov rsi, QWORD PTR [rbp-176]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-168]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-176]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-24], rax
    mov QWORD PTR [rbp-32], 1
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    push rax
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip108
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip108:
    pop rax
    jmp .Lepilog101
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip109
    mov rdi, QWORD PTR [rbp-24]
    call dzeck_drop_String
    mov QWORD PTR [rbp-32], 0
.Ldropskip109:
    xor eax, eax
.Lepilog101:
    leave
    ret
.globl dzeck_metrik__label_sah
dzeck_metrik__label_sah:
    push rbp
    mov rbp, rsp
    sub rsp, 528
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-16], rsi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    call dzeck_rt_vec_len
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setne al
    movzx rax, al
    test rax, rax
    je .Lelse111
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog110
    xor eax, eax
    jmp .Lendif112
.Lelse111:
    xor eax, eax
.Lendif112:
    mov rax, 0
    mov QWORD PTR [rbp-24], rax
.Lwhile113:
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile114
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_elem_addr
    push rax
    pop rdi
    call dzeck_metrik__nama_label_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse115
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog110
    xor eax, eax
    jmp .Lendif116
.Lelse115:
    xor eax, eax
.Lendif116:
    mov rax, 0
    mov QWORD PTR [rbp-32], rax
.Lwhile117:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile118
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setne al
    movzx rax, al
    test rax, rax
    je .Lshort121
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rsi, rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_get
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend122
.Lshort121:
    xor eax, eax
.Lshortend122:
    test rax, rax
    je .Lelse119
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog110
    xor eax, eax
    jmp .Lendif120
.Lelse119:
    xor eax, eax
.Lendif120:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-32], rax
    jmp .Lwhile117
.Lendwhile118:
    xor eax, eax
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-24], rax
    jmp .Lwhile113
.Lendwhile114:
    xor eax, eax
    mov rax, 1
    push rax
    pop rax
    jmp .Lepilog110
    xor eax, eax
.Lepilog110:
    leave
    ret
.globl dzeck_metrik__Metrik__jenis_nama
dzeck_metrik__Metrik__jenis_nama:
    push rbp
    mov rbp, rsp
    sub rsp, 400
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-16], rsi
    mov rax, 0
    mov QWORD PTR [rbp-24], rax
.Lwhile124:
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile125
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lelse126
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+8]
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_String
    push rax
    pop rax
    jmp .Lepilog123
    xor eax, eax
    jmp .Lendif127
.Lelse126:
    xor eax, eax
.Lendif127:
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-24], rax
    jmp .Lwhile124
.Lendwhile125:
    xor eax, eax
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    push rax
    pop rax
    jmp .Lepilog123
    xor eax, eax
.Lepilog123:
    leave
    ret
.globl dzeck_metrik__Metrik__indeks_sampel
dzeck_metrik__Metrik__indeks_sampel:
    push rbp
    mov rbp, rsp
    sub rsp, 496
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-24], rdx
    mov rax, 0
    mov QWORD PTR [rbp-32], rax
    mov rax, 0
    mov QWORD PTR [rbp-40], rax
.Lwhile129:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile130
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lshort133
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+16]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rax, QWORD PTR [rax]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend134
.Lshort133:
    xor eax, eax
.Lshortend134:
    test rax, rax
    je .Lelse131
    mov rax, QWORD PTR [rbp-40]
    push rax
    pop rax
    jmp .Lepilog128
    xor eax, eax
    jmp .Lendif132
.Lelse131:
    xor eax, eax
.Lendif132:
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-32], rax
    mov rax, QWORD PTR [rbp-40]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-40], rax
    jmp .Lwhile129
.Lendwhile130:
    xor eax, eax
    mov rax, 0
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rax
    jmp .Lepilog128
    xor eax, eax
.Lepilog128:
    leave
    ret
.globl dzeck_metrik__Metrik__catat
dzeck_metrik__Metrik__catat:
    push rbp
    mov rbp, rsp
    sub rsp, 704
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-56], 1
    mov QWORD PTR [rbp-48], rcx
    mov QWORD PTR [rbp-72], 1
    mov QWORD PTR [rbp-64], r8
    mov QWORD PTR [rbp-80], r9
    mov rax, QWORD PTR [rbp+16]
    mov QWORD PTR [rbp-88], rax
    lea rax, [rbp-32]
    push rax
    pop rdi
    call dzeck_metrik__nama_metrik_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    jne .Lshort138
    lea rax, [rbp-48]
    push rax
    lea rax, [rbp-64]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend139
.Lshort138:
    mov rax, 1
.Lshortend139:
    test rax, rax
    je .Lelse136
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip140
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip140:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip141
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip141:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip142
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip142:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip143
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip143:
    pop rax
    jmp .Lepilog135
    xor eax, eax
    jmp .Lendif137
.Lelse136:
    xor eax, eax
.Lendif137:
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rbp-32]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__jenis_nama
    mov QWORD PTR [rbp-96], rax
    mov QWORD PTR [rbp-104], 1
    mov rax, QWORD PTR [rbp-96]
    push rax
    lea rax, [rip+.Lstr0]
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    xor rax, 1
    test rax, rax
    je .Lshort146
    mov rax, QWORD PTR [rbp-96]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    xor rax, 1
    test rax, rax
    setne al
    movzx rax, al
    jmp .Lshortend147
.Lshort146:
    xor eax, eax
.Lshortend147:
    test rax, rax
    je .Lelse144
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-104], 0
    je .Ldropskip148
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-104], 0
.Ldropskip148:
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip149
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip149:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip150
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip150:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip151
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip151:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip152
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip152:
    pop rax
    jmp .Lepilog135
    xor eax, eax
    jmp .Lendif145
.Lelse144:
    xor eax, eax
.Lendif145:
    lea rax, [rbp-48]
    push rax
    lea rax, [rbp-64]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_kanonik
    mov QWORD PTR [rbp-112], rax
    mov QWORD PTR [rbp-120], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rbp-32]
    push rax
    lea rax, [rbp-112]
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__indeks_sampel
    mov QWORD PTR [rbp-128], rax
    mov rax, QWORD PTR [rbp-128]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lelse153
    mov rax, QWORD PTR [rbp-88]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse155
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-128]
    push rax
    mov rax, QWORD PTR [rbp-80]
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_rt_vec_set
    xor eax, eax
    xor eax, eax
    jmp .Lendif156
.Lelse155:
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-128]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-128]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-80]
    mov rcx, rax
    pop rax
    add rax, rcx
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_rt_vec_set
    xor eax, eax
    xor eax, eax
.Lendif156:
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-120], 0
    je .Ldropskip157
    mov rdi, QWORD PTR [rbp-112]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-120], 0
.Ldropskip157:
    cmp QWORD PTR [rbp-104], 0
    je .Ldropskip158
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-104], 0
.Ldropskip158:
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip159
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip159:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip160
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip160:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip161
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip161:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip162
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip162:
    pop rax
    jmp .Lepilog135
    xor eax, eax
    jmp .Lendif154
.Lelse153:
    xor eax, eax
.Lendif154:
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+8]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+16]
    push rax
    mov rax, QWORD PTR [rbp-112]
    mov QWORD PTR [rbp-120], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-80]
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-120], 0
    je .Ldropskip163
    mov rdi, QWORD PTR [rbp-112]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-120], 0
.Ldropskip163:
    cmp QWORD PTR [rbp-104], 0
    je .Ldropskip164
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-104], 0
.Ldropskip164:
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip165
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip165:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip166
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip166:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip167
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip167:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip168
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip168:
    pop rax
    jmp .Lepilog135
    cmp QWORD PTR [rbp-120], 0
    je .Ldropskip169
    mov rdi, QWORD PTR [rbp-112]
    call dzeck_drop_String
    mov QWORD PTR [rbp-120], 0
.Ldropskip169:
    cmp QWORD PTR [rbp-104], 0
    je .Ldropskip170
    mov rdi, QWORD PTR [rbp-96]
    call dzeck_drop_String
    mov QWORD PTR [rbp-104], 0
.Ldropskip170:
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip171
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-72], 0
.Ldropskip171:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip172
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip172:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip173
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_String
    mov QWORD PTR [rbp-40], 0
.Ldropskip173:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip174
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip174:
    xor eax, eax
.Lepilog135:
    leave
    ret
.globl dzeck_metrik__Metrik__bantuan
dzeck_metrik__Metrik__bantuan:
    push rbp
    mov rbp, rsp
    sub rsp, 496
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    lea rax, [rbp-16]
    push rax
    pop rdi
    call dzeck_metrik__nama_metrik_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse176
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip178
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip178:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip179
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip179:
    pop rax
    jmp .Lepilog175
    xor eax, eax
    jmp .Lendif177
.Lelse176:
    xor eax, eax
.Lendif177:
    mov rax, 0
    mov QWORD PTR [rbp-48], rax
    mov rax, 0
    mov QWORD PTR [rbp-56], rax
.Lwhile180:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+32]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile181
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+32]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lelse182
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+40]
    push rax
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    pop rdx
    pop rsi
    pop rdi
    push rdi
    push rsi
    push rdx
    sub rsp, 8
    call dzeck_rt_vec_get
    add rsp, 8
    mov rdi, rax
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    pop rdx
    pop rsi
    pop rdi
    call dzeck_rt_vec_set
    xor eax, eax
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip184
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip184:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip185
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip185:
    pop rax
    jmp .Lepilog175
    xor eax, eax
    jmp .Lendif183
.Lelse182:
    xor eax, eax
.Lendif183:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-48], rax
    mov rax, QWORD PTR [rbp-56]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-56], rax
    jmp .Lwhile180
.Lendwhile181:
    xor eax, eax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+32]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+40]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, 1
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip186
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip186:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip187
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip187:
    pop rax
    jmp .Lepilog175
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip188
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_String
    mov QWORD PTR [rbp-40], 0
.Ldropskip188:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip189
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip189:
    xor eax, eax
.Lepilog175:
    leave
    ret
.globl dzeck_metrik__Metrik__counter
dzeck_metrik__Metrik__counter:
    push rbp
    mov rbp, rsp
    sub rsp, 384
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-32], rdx
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-40], rax
    mov QWORD PTR [rbp-48], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-64], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov QWORD PTR [rbp-48], 0
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-64], 0
    push rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    pop r8
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__counter_label
    push rax
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip191
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-64], 0
.Ldropskip191:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip192
    mov rdi, QWORD PTR [rbp-40]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-48], 0
.Ldropskip192:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip193
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip193:
    pop rax
    jmp .Lepilog190
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip194
    mov rdi, QWORD PTR [rbp-56]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-64], 0
.Ldropskip194:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip195
    mov rdi, QWORD PTR [rbp-40]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-48], 0
.Ldropskip195:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip196
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip196:
    xor eax, eax
.Lepilog190:
    leave
    ret
.globl dzeck_metrik__Metrik__counter_label
dzeck_metrik__Metrik__counter_label:
    push rbp
    mov rbp, rsp
    sub rsp, 368
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-56], 1
    mov QWORD PTR [rbp-48], rcx
    mov QWORD PTR [rbp-64], r8
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lelse198
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip200
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip200:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip201
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip201:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip202
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip202:
    pop rax
    jmp .Lepilog197
    xor eax, eax
    jmp .Lendif199
.Lelse198:
    xor eax, eax
.Lendif199:
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rip+.Lstr9]
    mov rdi, rax
    sub rsp, 8
    call strdup@PLT
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov QWORD PTR [rbp-56], 0
    push rax
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 0
    push rax
    pop rax
    mov QWORD PTR [rbp-72], rax
    pop r9
    pop r8
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    push 0
    push QWORD PTR [rbp-72]
    call dzeck_metrik__Metrik__catat
    add rsp, 16
    push rax
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip203
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip203:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip204
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip204:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip205
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip205:
    pop rax
    jmp .Lepilog197
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip206
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip206:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip207
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip207:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip208
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip208:
    xor eax, eax
.Lepilog197:
    leave
    ret
.globl dzeck_metrik__Metrik__gauge_taruh
dzeck_metrik__Metrik__gauge_taruh:
    push rbp
    mov rbp, rsp
    sub rsp, 384
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-32], rdx
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-40], rax
    mov QWORD PTR [rbp-48], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-64], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov QWORD PTR [rbp-48], 0
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-64], 0
    push rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    pop r8
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__gauge_label
    push rax
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip210
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-64], 0
.Ldropskip210:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip211
    mov rdi, QWORD PTR [rbp-40]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-48], 0
.Ldropskip211:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip212
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip212:
    pop rax
    jmp .Lepilog209
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip213
    mov rdi, QWORD PTR [rbp-56]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-64], 0
.Ldropskip213:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip214
    mov rdi, QWORD PTR [rbp-40]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-48], 0
.Ldropskip214:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip215
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip215:
    xor eax, eax
.Lepilog209:
    leave
    ret
.globl dzeck_metrik__Metrik__gauge_label
dzeck_metrik__Metrik__gauge_label:
    push rbp
    mov rbp, rsp
    sub rsp, 352
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-56], 1
    mov QWORD PTR [rbp-48], rcx
    mov QWORD PTR [rbp-64], r8
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rip+.Lstr10]
    mov rdi, rax
    sub rsp, 8
    call strdup@PLT
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov QWORD PTR [rbp-56], 0
    push rax
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 1
    push rax
    pop rax
    mov QWORD PTR [rbp-72], rax
    pop r9
    pop r8
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    push 0
    push QWORD PTR [rbp-72]
    call dzeck_metrik__Metrik__catat
    add rsp, 16
    push rax
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip217
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip217:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip218
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip218:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip219
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip219:
    pop rax
    jmp .Lepilog216
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip220
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip220:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip221
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip221:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip222
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip222:
    xor eax, eax
.Lepilog216:
    leave
    ret
.globl dzeck_metrik__Metrik__gauge_tambah
dzeck_metrik__Metrik__gauge_tambah:
    push rbp
    mov rbp, rsp
    sub rsp, 384
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-32], rdx
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-40], rax
    mov QWORD PTR [rbp-48], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-64], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rip+.Lstr10]
    mov rdi, rax
    sub rsp, 8
    call strdup@PLT
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov QWORD PTR [rbp-48], 0
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-64], 0
    push rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, 0
    push rax
    pop rax
    mov QWORD PTR [rbp-72], rax
    pop r9
    pop r8
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    push 0
    push QWORD PTR [rbp-72]
    call dzeck_metrik__Metrik__catat
    add rsp, 16
    push rax
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip224
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-64], 0
.Ldropskip224:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip225
    mov rdi, QWORD PTR [rbp-40]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-48], 0
.Ldropskip225:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip226
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip226:
    pop rax
    jmp .Lepilog223
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip227
    mov rdi, QWORD PTR [rbp-56]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-64], 0
.Ldropskip227:
    cmp QWORD PTR [rbp-48], 0
    je .Ldropskip228
    mov rdi, QWORD PTR [rbp-40]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-48], 0
.Ldropskip228:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip229
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip229:
    xor eax, eax
.Lepilog223:
    leave
    ret
.globl dzeck_metrik__Metrik__ada
dzeck_metrik__Metrik__ada:
    push rbp
    mov rbp, rsp
    sub rsp, 400
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-56], 1
    mov QWORD PTR [rbp-48], rcx
    lea rax, [rbp-32]
    push rax
    lea rax, [rbp-48]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse231
    mov rax, 0
    push rax
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip233
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip233:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip234
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip234:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip235
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip235:
    pop rax
    jmp .Lepilog230
    xor eax, eax
    jmp .Lendif232
.Lelse231:
    xor eax, eax
.Lendif232:
    lea rax, [rbp-32]
    push rax
    lea rax, [rbp-48]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_kanonik
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rbp-16]
    push rax
    lea rax, [rbp-64]
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__indeks_sampel
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip236
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip236:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip237
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip237:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip238
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip238:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip239
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip239:
    pop rax
    jmp .Lepilog230
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip240
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_String
    mov QWORD PTR [rbp-72], 0
.Ldropskip240:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip241
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip241:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip242
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip242:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip243
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip243:
    xor eax, eax
.Lepilog230:
    leave
    ret
.globl dzeck_metrik__Metrik__ambil
dzeck_metrik__Metrik__ambil:
    push rbp
    mov rbp, rsp
    sub rsp, 448
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-56], 1
    mov QWORD PTR [rbp-48], rcx
    lea rax, [rbp-32]
    push rax
    lea rax, [rbp-48]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_sah
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse245
    mov rax, 0
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip247
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip247:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip248
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip248:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip249
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip249:
    pop rax
    jmp .Lepilog244
    xor eax, eax
    jmp .Lendif246
.Lelse245:
    xor eax, eax
.Lendif246:
    lea rax, [rbp-32]
    push rax
    lea rax, [rbp-48]
    push rax
    pop rsi
    pop rdi
    call dzeck_metrik__label_kanonik
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    lea rax, [rbp-16]
    push rax
    lea rax, [rbp-64]
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__Metrik__indeks_sampel
    mov QWORD PTR [rbp-80], rax
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lelse250
    mov rax, 0
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip252
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip252:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip253
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip253:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip254
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip254:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip255
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip255:
    pop rax
    jmp .Lepilog244
    xor eax, eax
    jmp .Lendif251
.Lelse250:
    xor eax, eax
.Lendif251:
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-80]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip256
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip256:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip257
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-56], 0
.Ldropskip257:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip258
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip258:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip259
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip259:
    pop rax
    jmp .Lepilog244
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip260
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_String
    mov QWORD PTR [rbp-72], 0
.Ldropskip260:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip261
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip261:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip262
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip262:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip263
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip263:
    xor eax, eax
.Lepilog244:
    leave
    ret
.globl dzeck_metrik__Metrik__jumlah_sampel
dzeck_metrik__Metrik__jumlah_sampel:
    push rbp
    mov rbp, rsp
    sub rsp, 368
    mov QWORD PTR [rbp-8], rdi
    mov rax, 0
    mov QWORD PTR [rbp-16], rax
    mov rax, 0
    mov QWORD PTR [rbp-24], rax
.Lwhile265:
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile266
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-16], rax
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-24], rax
    jmp .Lwhile265
.Lendwhile266:
    xor eax, eax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rax
    jmp .Lepilog264
    xor eax, eax
.Lepilog264:
    leave
    ret
.globl dzeck_metrik__Metrik__uptime_detik
dzeck_metrik__Metrik__uptime_detik:
    push rbp
    mov rbp, rsp
    sub rsp, 352
    mov QWORD PTR [rbp-8], rdi
    call dzeck_rt_std_time_ms
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+48]
    mov rcx, rax
    pop rax
    sub rax, rcx
    mov QWORD PTR [rbp-16], rax
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lelse268
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog267
    xor eax, eax
    jmp .Lendif269
.Lelse268:
    xor eax, eax
.Lendif269:
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, 1000
    mov rcx, rax
    pop rax
    cqo
    idiv rcx
    push rax
    pop rax
    jmp .Lepilog267
    xor eax, eax
.Lepilog267:
    leave
    ret
.globl dzeck_metrik__Metrik__reset
dzeck_metrik__Metrik__reset:
    push rbp
    mov rbp, rsp
    sub rsp, 464
    mov QWORD PTR [rbp-8], rdi
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-48], rax
    mov QWORD PTR [rbp-56], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-80], rax
    mov QWORD PTR [rbp-88], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-96], rax
    mov QWORD PTR [rbp-104], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+0]
    mov rdi, rax
    call dzeck_drop_Vec_String_
    pop rax
    pop rcx
    mov QWORD PTR [rax+0], rcx
    mov rax, rcx
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+8]
    mov rdi, rax
    call dzeck_drop_Vec_String_
    pop rax
    pop rcx
    mov QWORD PTR [rax+8], rcx
    mov rax, rcx
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov QWORD PTR [rbp-56], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+16]
    mov rdi, rax
    call dzeck_drop_Vec_String_
    pop rax
    pop rcx
    mov QWORD PTR [rax+16], rcx
    mov rax, rcx
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-64]
    mov QWORD PTR [rbp-72], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+24]
    mov rdi, rax
    call dzeck_drop_Vec_i64_
    pop rax
    pop rcx
    mov QWORD PTR [rax+24], rcx
    mov rax, rcx
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-80]
    mov QWORD PTR [rbp-88], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+32]
    mov rdi, rax
    call dzeck_drop_Vec_String_
    pop rax
    pop rcx
    mov QWORD PTR [rax+32], rcx
    mov rax, rcx
    mov rax, QWORD PTR [rbp-8]
    push rax
    mov rax, QWORD PTR [rbp-96]
    mov QWORD PTR [rbp-104], 0
    mov rcx, rax
    pop rax
    push rcx
    push rax
    mov rax, QWORD PTR [rax+40]
    mov rdi, rax
    call dzeck_drop_Vec_String_
    pop rax
    pop rcx
    mov QWORD PTR [rax+40], rcx
    mov rax, rcx
    cmp QWORD PTR [rbp-104], 0
    je .Ldropskip271
    mov rdi, QWORD PTR [rbp-96]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-104], 0
.Ldropskip271:
    cmp QWORD PTR [rbp-88], 0
    je .Ldropskip272
    mov rdi, QWORD PTR [rbp-80]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-88], 0
.Ldropskip272:
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip273
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_Vec_i64_
    mov QWORD PTR [rbp-72], 0
.Ldropskip273:
    cmp QWORD PTR [rbp-56], 0
    je .Ldropskip274
    mov rdi, QWORD PTR [rbp-48]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-56], 0
.Ldropskip274:
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip275
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip275:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip276
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-24], 0
.Ldropskip276:
    xor eax, eax
.Lepilog270:
    leave
    ret
.globl dzeck_metrik__teks_prometheus
dzeck_metrik__teks_prometheus:
    push rbp
    mov rbp, rsp
    sub rsp, 992
    mov QWORD PTR [rbp-8], rdi
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    call dzeck_rt_vec_new
    mov QWORD PTR [rbp-32], rax
    mov QWORD PTR [rbp-40], 1
    mov rax, 0
    mov QWORD PTR [rbp-48], rax
.Lwhile278:
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile279
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-64], 1
    mov rax, 1
    mov QWORD PTR [rbp-72], rax
    mov rax, 0
    mov QWORD PTR [rbp-80], rax
.Lwhile280:
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, QWORD PTR [rbp-32]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile281
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-80]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lelse282
    mov rax, 0
    mov QWORD PTR [rbp-72], rax
    xor eax, eax
    jmp .Lendif283
.Lelse282:
    xor eax, eax
.Lendif283:
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-80], rax
    jmp .Lwhile280
.Lendwhile281:
    xor eax, eax
    mov rax, QWORD PTR [rbp-72]
    test rax, rax
    je .Lelse284
    mov rax, QWORD PTR [rbp-32]
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    mov rax, 0
    mov QWORD PTR [rbp-88], rax
.Lwhile286:
    mov rax, QWORD PTR [rbp-88]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+32]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile287
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+32]
    push rax
    mov rax, QWORD PTR [rbp-88]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    sub rsp, 8
    call dzeck_clone_String
    add rsp, 8
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lelse288
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-96], rax
    lea rax, [rip+.Lstr11]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-168], rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-176], rax
    mov rdi, QWORD PTR [rbp-168]
    mov rsi, QWORD PTR [rbp-176]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-168]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-176]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-152], rax
    lea rax, [rip+.Lstr12]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-160], rax
    mov rdi, QWORD PTR [rbp-152]
    mov rsi, QWORD PTR [rbp-160]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-152]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-160]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-136], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+40]
    push rax
    mov rax, QWORD PTR [rbp-88]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_elem_addr
    push rax
    pop rdi
    call dzeck_metrik__escape_bantuan
    mov QWORD PTR [rbp-144], rax
    mov rdi, QWORD PTR [rbp-136]
    mov rsi, QWORD PTR [rbp-144]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-136]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-144]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-120], rax
    lea rax, [rip+.Lstr13]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-128], rax
    mov rdi, QWORD PTR [rbp-120]
    mov rsi, QWORD PTR [rbp-128]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-120]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-128]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-104], rax
    mov rdi, QWORD PTR [rbp-96]
    mov rsi, QWORD PTR [rbp-104]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-104]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    xor eax, eax
    jmp .Lendif289
.Lelse288:
    xor eax, eax
.Lendif289:
    mov rax, QWORD PTR [rbp-88]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-88], rax
    jmp .Lwhile286
.Lendwhile287:
    xor eax, eax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-184], rax
    lea rax, [rip+.Lstr14]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-256], rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-264], rax
    mov rdi, QWORD PTR [rbp-256]
    mov rsi, QWORD PTR [rbp-264]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-256]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-264]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-240], rax
    lea rax, [rip+.Lstr12]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-248], rax
    mov rdi, QWORD PTR [rbp-240]
    mov rsi, QWORD PTR [rbp-248]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-240]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-248]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-224], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+8]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-232], rax
    mov rdi, QWORD PTR [rbp-224]
    mov rsi, QWORD PTR [rbp-232]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-224]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-232]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-208], rax
    lea rax, [rip+.Lstr13]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-216], rax
    mov rdi, QWORD PTR [rbp-208]
    mov rsi, QWORD PTR [rbp-216]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-208]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-216]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-192], rax
    mov rdi, QWORD PTR [rbp-184]
    mov rsi, QWORD PTR [rbp-192]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-184]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-192]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    xor eax, eax
    jmp .Lendif285
.Lelse284:
    xor eax, eax
.Lendif285:
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-272], rax
    mov rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-64], 0
    mov QWORD PTR [rbp-344], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+16]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-352], rax
    mov rdi, QWORD PTR [rbp-344]
    mov rsi, QWORD PTR [rbp-352]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-344]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-352]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-328], rax
    lea rax, [rip+.Lstr12]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-336], rax
    mov rdi, QWORD PTR [rbp-328]
    mov rsi, QWORD PTR [rbp-336]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-328]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-336]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-312], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+24]
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_rt_to_string_i64
    mov QWORD PTR [rbp-320], rax
    mov rdi, QWORD PTR [rbp-312]
    mov rsi, QWORD PTR [rbp-320]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-312]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-320]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-296], rax
    lea rax, [rip+.Lstr13]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-304], rax
    mov rdi, QWORD PTR [rbp-296]
    mov rsi, QWORD PTR [rbp-304]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-296]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-304]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-280], rax
    mov rdi, QWORD PTR [rbp-272]
    mov rsi, QWORD PTR [rbp-280]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-272]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-280]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    mov rax, QWORD PTR [rbp-48]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-48], rax
    cmp QWORD PTR [rbp-64], 0
    je .Ldropskip290
    mov rdi, QWORD PTR [rbp-56]
    call dzeck_drop_String
    mov QWORD PTR [rbp-64], 0
.Ldropskip290:
    jmp .Lwhile278
.Lendwhile279:
    xor eax, eax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip291
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_Vec_String_
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip291:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip292
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip292:
    pop rax
    jmp .Lepilog277
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip293
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_Vec_String_
    mov QWORD PTR [rbp-40], 0
.Ldropskip293:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip294
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip294:
    xor eax, eax
.Lepilog277:
    leave
    ret
.globl dzeck_metrik__respons_metrik
dzeck_metrik__respons_metrik:
    push rbp
    mov rbp, rsp
    sub rsp, 304
    mov QWORD PTR [rbp-8], rdi
    mov rax, 200
    push rax
    lea rax, [rip+.Lstr15]
    push rax
    mov rax, QWORD PTR [rbp-8]
    push rax
    pop rdi
    call dzeck_metrik__teks_prometheus
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_rt_std_http_response
    push rax
    pop rax
    jmp .Lepilog295
    xor eax, eax
.Lepilog295:
    leave
    ret
.globl dzeck_metrik__Kesehatan__tambah
dzeck_metrik__Kesehatan__tambah:
    push rbp
    mov rbp, rsp
    sub rsp, 304
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rsi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_vec_push
    xor eax, eax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip297
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_metrik__Pemeriksaan
    mov QWORD PTR [rbp-24], 0
.Ldropskip297:
    xor eax, eax
.Lepilog296:
    leave
    ret
.globl dzeck_metrik__Kesehatan__sehat
dzeck_metrik__Kesehatan__sehat:
    push rbp
    mov rbp, rsp
    sub rsp, 368
    mov QWORD PTR [rbp-8], rdi
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    call dzeck_rt_vec_len
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse299
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog298
    xor eax, eax
    jmp .Lendif300
.Lelse299:
    xor eax, eax
.Lendif300:
    mov rax, 0
    mov QWORD PTR [rbp-16], rax
.Lwhile301:
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile302
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-16]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rax, QWORD PTR [rax+8]
    test rax, rax
    sete al
    movzx rax, al
    test rax, rax
    je .Lelse303
    mov rax, 0
    push rax
    pop rax
    jmp .Lepilog298
    xor eax, eax
    jmp .Lendif304
.Lelse303:
    xor eax, eax
.Lendif304:
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-16], rax
    jmp .Lwhile301
.Lendwhile302:
    xor eax, eax
    mov rax, 1
    push rax
    pop rax
    jmp .Lepilog298
    xor eax, eax
.Lepilog298:
    leave
    ret
.globl dzeck_metrik__Kesehatan__jumlah
dzeck_metrik__Kesehatan__jumlah:
    push rbp
    mov rbp, rsp
    sub rsp, 368
    mov QWORD PTR [rbp-8], rdi
    mov rax, 0
    mov QWORD PTR [rbp-16], rax
    mov rax, 0
    mov QWORD PTR [rbp-24], rax
.Lwhile306:
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile307
    mov rax, QWORD PTR [rbp-16]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-16], rax
    mov rax, QWORD PTR [rbp-24]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-24], rax
    jmp .Lwhile306
.Lendwhile307:
    xor eax, eax
    mov rax, QWORD PTR [rbp-16]
    push rax
    pop rax
    jmp .Lepilog305
    xor eax, eax
.Lepilog305:
    leave
    ret
.globl dzeck_metrik__pemeriksaan
dzeck_metrik__pemeriksaan:
    push rbp
    mov rbp, rsp
    sub rsp, 320
    mov QWORD PTR [rbp-16], 1
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-24], rsi
    mov QWORD PTR [rbp-40], 1
    mov QWORD PTR [rbp-32], rdx
    mov QWORD PTR [rbp-48], rcx
    mov rdi, 4
    call dzeck_rt_alloc
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+0], rcx
    push rax
    mov rax, QWORD PTR [rbp-24]
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+8], rcx
    push rax
    mov rax, QWORD PTR [rbp-32]
    mov QWORD PTR [rbp-40], 0
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+16], rcx
    push rax
    mov rax, QWORD PTR [rbp-48]
    mov rcx, rax
    pop rax
    mov QWORD PTR [rax+24], rcx
    push rax
    pop rax
    push rax
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip309
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-40], 0
.Ldropskip309:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip310
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip310:
    pop rax
    jmp .Lepilog308
    cmp QWORD PTR [rbp-40], 0
    je .Ldropskip311
    mov rdi, QWORD PTR [rbp-32]
    call dzeck_drop_String
    mov QWORD PTR [rbp-40], 0
.Ldropskip311:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip312
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_String
    mov QWORD PTR [rbp-16], 0
.Ldropskip312:
    xor eax, eax
.Lepilog308:
    leave
    ret
.globl dzeck_metrik__periksa_db_sqlite
dzeck_metrik__periksa_db_sqlite:
    push rbp
    mov rbp, rsp
    sub rsp, 688
    mov QWORD PTR [rbp-16], 1
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-32], 1
    mov QWORD PTR [rbp-24], rsi
    call dzeck_rt_std_time_ms
    mov QWORD PTR [rbp-40], rax
    mov rax, QWORD PTR [rbp-24]
    mov rdi, rax
    call dzeck_clone_String
    push rax
    pop rdi
    call dzeck_rt_std_trim
    push rax
    lea rax, [rip+.Lstr0]
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    test rax, rax
    je .Lelse314
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 0
    push rax
    lea rax, [rip+.Lstr16]
    mov rdi, rax
    call strdup@PLT
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip316
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip316:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip317
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip317:
    pop rax
    jmp .Lepilog313
    xor eax, eax
    jmp .Lendif315
.Lelse314:
    xor eax, eax
.Lendif315:
    mov rax, QWORD PTR [rbp-24]
    mov rdi, rax
    call dzeck_clone_String
    mov QWORD PTR [rbp-48], rax
    lea rax, [rip+.Lstr17]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-56], rax
    mov rdi, QWORD PTR [rbp-48]
    mov rsi, QWORD PTR [rbp-56]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    push rax
    mov rax, 66
    push rax
    mov rax, 384
    push rax
    pop rdx
    pop rsi
    pop rdi
    mov rax, 0
    call open@PLT
    mov QWORD PTR [rbp-64], rax
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lelse318
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 2
    push rax
    pop rsi
    pop rdi
    mov rax, 0
    call flock@PLT
    xor eax, eax
    jmp .Lendif319
.Lelse318:
    xor eax, eax
.Lendif319:
    mov rax, QWORD PTR [rbp-24]
    push rax
    lea rax, [rip+.Lstr18]
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_std_sqlite_exec
    mov QWORD PTR [rbp-72], rax
    mov QWORD PTR [rbp-80], 1
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setge al
    movzx rax, al
    test rax, rax
    je .Lelse320
    mov rax, QWORD PTR [rbp-64]
    push rax
    mov rax, 8
    push rax
    pop rsi
    pop rdi
    mov rax, 0
    call flock@PLT
    mov rax, QWORD PTR [rbp-64]
    push rax
    pop rdi
    mov rax, 0
    call close@PLT
    xor eax, eax
    jmp .Lendif321
.Lelse320:
    xor eax, eax
.Lendif321:
    call dzeck_rt_std_time_ms
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    mov QWORD PTR [rbp-88], rax
    mov rax, QWORD PTR [rbp-72]
    push rax
    lea rax, [rip+.Lstr19]
    push rax
    pop rsi
    pop rdi
    call dzeck_rt_str_contains
    test rax, rax
    je .Lelse322
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 1
    push rax
    lea rax, [rip+.Lstr20]
    mov rdi, rax
    call strdup@PLT
    push rax
    mov rax, QWORD PTR [rbp-88]
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-80], 0
    je .Ldropskip324
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-80], 0
.Ldropskip324:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip325
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip325:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip326
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip326:
    pop rax
    jmp .Lepilog313
    xor eax, eax
    jmp .Lendif323
.Lelse322:
    xor eax, eax
.Lendif323:
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 0
    push rax
    lea rax, [rip+.Lstr21]
    mov rdi, rax
    call strdup@PLT
    push rax
    mov rax, QWORD PTR [rbp-88]
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-80], 0
    je .Ldropskip327
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-80], 0
.Ldropskip327:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip328
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip328:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip329
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip329:
    pop rax
    jmp .Lepilog313
    cmp QWORD PTR [rbp-80], 0
    je .Ldropskip330
    mov rdi, QWORD PTR [rbp-72]
    call dzeck_drop_String
    mov QWORD PTR [rbp-80], 0
.Ldropskip330:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip331
    mov rdi, QWORD PTR [rbp-24]
    call dzeck_drop_String
    mov QWORD PTR [rbp-32], 0
.Ldropskip331:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip332
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_String
    mov QWORD PTR [rbp-16], 0
.Ldropskip332:
    xor eax, eax
.Lepilog313:
    leave
    ret
.globl dzeck_metrik__periksa_berkas
dzeck_metrik__periksa_berkas:
    push rbp
    mov rbp, rsp
    sub rsp, 480
    mov QWORD PTR [rbp-16], 1
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-32], 1
    mov QWORD PTR [rbp-24], rsi
    call dzeck_rt_std_time_ms
    mov QWORD PTR [rbp-40], rax
    mov rax, QWORD PTR [rbp-24]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_file_exists
    test rax, rax
    je .Lelse334
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 1
    push rax
    lea rax, [rip+.Lstr22]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-48], rax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    mov QWORD PTR [rbp-56], rax
    mov rdi, QWORD PTR [rbp-48]
    mov rsi, QWORD PTR [rbp-56]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip336
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip336:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip337
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip337:
    pop rax
    jmp .Lepilog333
    xor eax, eax
    jmp .Lendif335
.Lelse334:
    xor eax, eax
.Lendif335:
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 0
    push rax
    lea rax, [rip+.Lstr23]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-64], rax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    mov QWORD PTR [rbp-72], rax
    mov rdi, QWORD PTR [rbp-64]
    mov rsi, QWORD PTR [rbp-72]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-72]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip338
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip338:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip339
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip339:
    pop rax
    jmp .Lepilog333
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip340
    mov rdi, QWORD PTR [rbp-24]
    call dzeck_drop_String
    mov QWORD PTR [rbp-32], 0
.Ldropskip340:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip341
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_String
    mov QWORD PTR [rbp-16], 0
.Ldropskip341:
    xor eax, eax
.Lepilog333:
    leave
    ret
.globl dzeck_metrik__periksa_env
dzeck_metrik__periksa_env:
    push rbp
    mov rbp, rsp
    sub rsp, 560
    mov QWORD PTR [rbp-16], 1
    mov QWORD PTR [rbp-8], rdi
    mov QWORD PTR [rbp-32], 1
    mov QWORD PTR [rbp-24], rsi
    call dzeck_rt_std_time_ms
    mov QWORD PTR [rbp-40], rax
    mov rax, QWORD PTR [rbp-24]
    mov rdi, rax
    call dzeck_clone_String
    mov rdi, rax
    call dzeck_rt_std_env_var
    mov QWORD PTR [rbp-48], rax
    lea rax, [rip+.Lstr0]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-48]
    cmp QWORD PTR [rax], 0
    je .Lunwrapdefault343
    mov rax, QWORD PTR [rax+8]
    push rax
    mov rax, QWORD PTR [rbp-56]
    mov rdi, rax
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    jmp .Lunwrapend344
.Lunwrapdefault343:
    mov rdi, QWORD PTR [rbp-48]
    call free@PLT
    mov rax, QWORD PTR [rbp-56]
.Lunwrapend344:
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, QWORD PTR [rbp-64]
    push rax
    lea rax, [rip+.Lstr0]
    mov rcx, rax
    pop rax
    mov rdi, rax
    mov rsi, rcx
    call dzeck_rt_str_eq
    xor rax, 1
    test rax, rax
    je .Lelse345
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 1
    push rax
    lea rax, [rip+.Lstr24]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-96], rax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    mov QWORD PTR [rbp-104], rax
    mov rdi, QWORD PTR [rbp-96]
    mov rsi, QWORD PTR [rbp-104]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-104]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-80], rax
    lea rax, [rip+.Lstr25]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-88], rax
    mov rdi, QWORD PTR [rbp-80]
    mov rsi, QWORD PTR [rbp-88]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-80]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-88]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip347
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip347:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip348
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip348:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip349
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip349:
    pop rax
    jmp .Lepilog342
    xor eax, eax
    jmp .Lendif346
.Lelse345:
    xor eax, eax
.Lendif346:
    mov rax, QWORD PTR [rbp-8]
    mov QWORD PTR [rbp-16], 0
    push rax
    mov rax, 0
    push rax
    lea rax, [rip+.Lstr24]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-128], rax
    mov rax, QWORD PTR [rbp-24]
    mov QWORD PTR [rbp-32], 0
    mov QWORD PTR [rbp-136], rax
    mov rdi, QWORD PTR [rbp-128]
    mov rsi, QWORD PTR [rbp-136]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-128]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-136]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-112], rax
    lea rax, [rip+.Lstr26]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-120], rax
    mov rdi, QWORD PTR [rbp-112]
    mov rsi, QWORD PTR [rbp-120]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-112]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-120]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    push rax
    sub rsp, 8
    call dzeck_rt_std_time_ms
    add rsp, 8
    push rax
    mov rax, QWORD PTR [rbp-40]
    mov rcx, rax
    pop rax
    sub rax, rcx
    push rax
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    call dzeck_metrik__pemeriksaan
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip350
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip350:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip351
    mov rdi, QWORD PTR [rbp-24]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-32], 0
.Ldropskip351:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip352
    mov rdi, QWORD PTR [rbp-8]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-16], 0
.Ldropskip352:
    pop rax
    jmp .Lepilog342
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip353
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_String
    mov QWORD PTR [rbp-72], 0
.Ldropskip353:
    cmp QWORD PTR [rbp-32], 0
    je .Ldropskip354
    mov rdi, QWORD PTR [rbp-24]
    call dzeck_drop_String
    mov QWORD PTR [rbp-32], 0
.Ldropskip354:
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip355
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_String
    mov QWORD PTR [rbp-16], 0
.Ldropskip355:
    xor eax, eax
.Lepilog342:
    leave
    ret
.globl dzeck_metrik__json_kesehatan
dzeck_metrik__json_kesehatan:
    push rbp
    mov rbp, rsp
    sub rsp, 736
    mov QWORD PTR [rbp-8], rdi
    lea rax, [rip+.Lstr27]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-16], rax
    mov QWORD PTR [rbp-24], 1
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    call dzeck_metrik__Kesehatan__sehat
    test rax, rax
    je .Lelse357
    lea rax, [rip+.Lstr28]
    mov rdi, rax
    call strdup@PLT
    push rax
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip359
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip359:
    pop rax
    mov QWORD PTR [rbp-24], 1
    mov QWORD PTR [rbp-16], rax
    xor eax, eax
    jmp .Lendif358
.Lelse357:
    xor eax, eax
.Lendif358:
    lea rax, [rip+.Lstr29]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-48], rax
    mov rax, QWORD PTR [rbp-16]
    mov QWORD PTR [rbp-24], 0
    mov QWORD PTR [rbp-56], rax
    mov rdi, QWORD PTR [rbp-48]
    mov rsi, QWORD PTR [rbp-56]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-48]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-56]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-32], rax
    lea rax, [rip+.Lstr30]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-40], rax
    mov rdi, QWORD PTR [rbp-32]
    mov rsi, QWORD PTR [rbp-40]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-32]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-40]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, 0
    mov QWORD PTR [rbp-80], rax
.Lwhile360:
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+0]
    push rax
    pop rdi
    sub rsp, 8
    call dzeck_rt_vec_len
    add rsp, 8
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setl al
    movzx rax, al
    test rax, rax
    je .Lendwhile361
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, 0
    mov rcx, rax
    pop rax
    cmp rax, rcx
    setg al
    movzx rax, al
    test rax, rax
    je .Lelse362
    mov rax, QWORD PTR [rbp-64]
    mov QWORD PTR [rbp-88], rax
    lea rax, [rip+.Lstr5]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-96], rax
    mov rdi, QWORD PTR [rbp-88]
    mov rsi, QWORD PTR [rbp-96]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-88]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-96]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    xor eax, eax
    jmp .Lendif363
.Lelse362:
    xor eax, eax
.Lendif363:
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    mov rax, QWORD PTR [rax+0]
    push rax
    mov rax, QWORD PTR [rbp-80]
    mov rsi, rax
    pop rdi
    call dzeck_rt_vec_get
    mov rdi, rax
    call dzeck_clone_metrik__Pemeriksaan
    mov QWORD PTR [rbp-112], rax
    mov QWORD PTR [rbp-120], 1
    lea rax, [rip+.Lstr27]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-128], rax
    mov QWORD PTR [rbp-136], 1
    mov rax, QWORD PTR [rbp-112]
    mov rax, QWORD PTR [rax+8]
    test rax, rax
    je .Lelse364
    lea rax, [rip+.Lstr28]
    mov rdi, rax
    call strdup@PLT
    push rax
    cmp QWORD PTR [rbp-136], 0
    je .Ldropskip366
    mov rdi, QWORD PTR [rbp-128]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-136], 0
.Ldropskip366:
    pop rax
    mov QWORD PTR [rbp-136], 1
    mov QWORD PTR [rbp-128], rax
    xor eax, eax
    jmp .Lendif365
.Lelse364:
    xor eax, eax
.Lendif365:
    mov rax, QWORD PTR [rbp-64]
    mov QWORD PTR [rbp-144], rax
    lea rax, [rip+.Lstr31]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-280], rax
    mov rax, QWORD PTR [rbp-112]
    mov rax, QWORD PTR [rax+0]
    mov rdi, rax
    call dzeck_clone_String
    push rax
    pop rdi
    call dzeck_rt_std_json_escape
    mov QWORD PTR [rbp-288], rax
    mov rdi, QWORD PTR [rbp-280]
    mov rsi, QWORD PTR [rbp-288]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-280]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-288]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-264], rax
    lea rax, [rip+.Lstr32]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-272], rax
    mov rdi, QWORD PTR [rbp-264]
    mov rsi, QWORD PTR [rbp-272]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-264]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-272]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-248], rax
    mov rax, QWORD PTR [rbp-128]
    mov QWORD PTR [rbp-136], 0
    mov QWORD PTR [rbp-256], rax
    mov rdi, QWORD PTR [rbp-248]
    mov rsi, QWORD PTR [rbp-256]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-248]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-256]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-232], rax
    lea rax, [rip+.Lstr33]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-240], rax
    mov rdi, QWORD PTR [rbp-232]
    mov rsi, QWORD PTR [rbp-240]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-232]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-240]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-216], rax
    mov rax, QWORD PTR [rbp-112]
    mov rax, QWORD PTR [rax+16]
    mov rdi, rax
    call dzeck_clone_String
    push rax
    pop rdi
    call dzeck_rt_std_json_escape
    mov QWORD PTR [rbp-224], rax
    mov rdi, QWORD PTR [rbp-216]
    mov rsi, QWORD PTR [rbp-224]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-216]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-224]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-200], rax
    lea rax, [rip+.Lstr34]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-208], rax
    mov rdi, QWORD PTR [rbp-200]
    mov rsi, QWORD PTR [rbp-208]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-200]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-208]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-184], rax
    mov rax, QWORD PTR [rbp-112]
    mov rax, QWORD PTR [rax+24]
    mov rdi, rax
    call dzeck_rt_to_string_i64
    mov QWORD PTR [rbp-192], rax
    mov rdi, QWORD PTR [rbp-184]
    mov rsi, QWORD PTR [rbp-192]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-184]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-192]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-168], rax
    lea rax, [rip+.Lstr8]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-176], rax
    mov rdi, QWORD PTR [rbp-168]
    mov rsi, QWORD PTR [rbp-176]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-168]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-176]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-152], rax
    mov rdi, QWORD PTR [rbp-144]
    mov rsi, QWORD PTR [rbp-152]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-144]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-152]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, QWORD PTR [rbp-80]
    push rax
    mov rax, 1
    mov rcx, rax
    pop rax
    add rax, rcx
    mov QWORD PTR [rbp-80], rax
    cmp QWORD PTR [rbp-136], 0
    je .Ldropskip367
    mov rdi, QWORD PTR [rbp-128]
    call dzeck_drop_String
    mov QWORD PTR [rbp-136], 0
.Ldropskip367:
    cmp QWORD PTR [rbp-120], 0
    je .Ldropskip368
    mov rdi, QWORD PTR [rbp-112]
    call dzeck_drop_metrik__Pemeriksaan
    mov QWORD PTR [rbp-120], 0
.Ldropskip368:
    jmp .Lwhile360
.Lendwhile361:
    xor eax, eax
    mov rax, QWORD PTR [rbp-64]
    mov QWORD PTR [rbp-296], rax
    lea rax, [rip+.Lstr35]
    mov rdi, rax
    call strdup@PLT
    mov QWORD PTR [rbp-304], rax
    mov rdi, QWORD PTR [rbp-296]
    mov rsi, QWORD PTR [rbp-304]
    call dzeck_rt_str_concat
    push rax
    mov rdi, QWORD PTR [rbp-296]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    mov rdi, QWORD PTR [rbp-304]
    sub rsp, 8
    call free@PLT
    add rsp, 8
    pop rax
    mov QWORD PTR [rbp-64], rax
    mov QWORD PTR [rbp-72], 1
    mov rax, QWORD PTR [rbp-64]
    mov QWORD PTR [rbp-72], 0
    push rax
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip369
    mov rdi, QWORD PTR [rbp-64]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-72], 0
.Ldropskip369:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip370
    mov rdi, QWORD PTR [rbp-16]
    sub rsp, 8
    call dzeck_drop_String
    add rsp, 8
    mov QWORD PTR [rbp-24], 0
.Ldropskip370:
    pop rax
    jmp .Lepilog356
    cmp QWORD PTR [rbp-72], 0
    je .Ldropskip371
    mov rdi, QWORD PTR [rbp-64]
    call dzeck_drop_String
    mov QWORD PTR [rbp-72], 0
.Ldropskip371:
    cmp QWORD PTR [rbp-24], 0
    je .Ldropskip372
    mov rdi, QWORD PTR [rbp-16]
    call dzeck_drop_String
    mov QWORD PTR [rbp-24], 0
.Ldropskip372:
    xor eax, eax
.Lepilog356:
    leave
    ret
.globl dzeck_metrik__respons_kesehatan
dzeck_metrik__respons_kesehatan:
    push rbp
    mov rbp, rsp
    sub rsp, 336
    mov QWORD PTR [rbp-8], rdi
    mov rax, 503
    mov QWORD PTR [rbp-16], rax
    mov rax, QWORD PTR [rbp-8]
    mov rax, QWORD PTR [rax]
    push rax
    pop rdi
    call dzeck_metrik__Kesehatan__sehat
    test rax, rax
    je .Lelse374
    mov rax, 200
    mov QWORD PTR [rbp-16], rax
    xor eax, eax
    jmp .Lendif375
.Lelse374:
    xor eax, eax
.Lendif375:
    mov rax, QWORD PTR [rbp-16]
    push rax
    lea rax, [rip+.Lstr36]
    push rax
    mov rax, QWORD PTR [rbp-8]
    push rax
    pop rdi
    call dzeck_metrik__json_kesehatan
    push rax
    pop rdx
    pop rsi
    pop rdi
    call dzeck_rt_std_http_response
    push rax
    pop rax
    jmp .Lepilog373
    xor eax, eax
.Lepilog373:
    leave
    ret
.globl main
main:
    push rbp
    mov rbp, rsp
    sub rsp, 320
    mov QWORD PTR [rip+dzeck_argc], rdi
    mov QWORD PTR [rip+dzeck_argv], rsi
    call dzeck_metrik__baru
    mov QWORD PTR [rbp-8], rax
    mov QWORD PTR [rbp-16], 1
    mov rax, QWORD PTR [rbp-8]
    push rax
    pop rdi
    call dzeck_metrik__Metrik__jumlah_sampel
    mov rdi, rax
    call dzeck_rt_print_i64
    call dzeck_rt_print_newline
    xor eax, eax
    cmp QWORD PTR [rbp-16], 0
    je .Ldropskip377
    mov rdi, QWORD PTR [rbp-8]
    call dzeck_drop_metrik__Metrik
    mov QWORD PTR [rbp-16], 0
.Ldropskip377:
    xor eax, eax
.Lepilog376:
    leave
    ret
dzeck_drop_Vec_String_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone378
    xor r12d, r12d
.Ldropvec379:
    cmp r12, QWORD PTR [rbx+8]
    jge .Ldropvecend380
    mov rax, QWORD PTR [rbx]
    mov rdi, QWORD PTR [rax+r12*8]
    call dzeck_drop_String
    add r12, 1
    jmp .Ldropvec379
.Ldropvecend380:
    mov rdi, QWORD PTR [rbx]
    call free@PLT
    mov rdi, rbx
    call free@PLT
.Ldropdone378:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_Vec_String_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone381_body
    xor eax, eax
    jmp .Lclonedone381
.Lclonedone381_body:
    call dzeck_rt_vec_new
    mov r12, rax
    xor r13d, r13d
.Lclonevec382:
    cmp r13, QWORD PTR [rbx+8]
    jge .Lclonevecend383
    mov rax, QWORD PTR [rbx]
    mov rsi, QWORD PTR [rax+r13*8]
    mov rdi, rsi
    call dzeck_clone_String
    mov rsi, rax
    mov rdi, r12
    call dzeck_rt_vec_push
    add r13, 1
    jmp .Lclonevec382
.Lclonevecend383:
    mov rax, r12
.Lclonedone381:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_Vec_i64_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone384
    mov rdi, QWORD PTR [rbx]
    call free@PLT
    mov rdi, rbx
    call free@PLT
.Ldropdone384:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_Vec_i64_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone385_body
    xor eax, eax
    jmp .Lclonedone385
.Lclonedone385_body:
    call dzeck_rt_vec_new
    mov r12, rax
    xor r13d, r13d
.Lclonevec386:
    cmp r13, QWORD PTR [rbx+8]
    jge .Lclonevecend387
    mov rax, QWORD PTR [rbx]
    mov rsi, QWORD PTR [rax+r13*8]
    mov rdi, r12
    call dzeck_rt_vec_push
    add r13, 1
    jmp .Lclonevec386
.Lclonevecend387:
    mov rax, r12
.Lclonedone385:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_Vec_metrik__Pemeriksaan_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone388
    xor r12d, r12d
.Ldropvec389:
    cmp r12, QWORD PTR [rbx+8]
    jge .Ldropvecend390
    mov rax, QWORD PTR [rbx]
    mov rdi, QWORD PTR [rax+r12*8]
    call dzeck_drop_metrik__Pemeriksaan
    add r12, 1
    jmp .Ldropvec389
.Ldropvecend390:
    mov rdi, QWORD PTR [rbx]
    call free@PLT
    mov rdi, rbx
    call free@PLT
.Ldropdone388:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_Vec_metrik__Pemeriksaan_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone391_body
    xor eax, eax
    jmp .Lclonedone391
.Lclonedone391_body:
    call dzeck_rt_vec_new
    mov r12, rax
    xor r13d, r13d
.Lclonevec392:
    cmp r13, QWORD PTR [rbx+8]
    jge .Lclonevecend393
    mov rax, QWORD PTR [rbx]
    mov rsi, QWORD PTR [rax+r13*8]
    mov rdi, rsi
    call dzeck_clone_metrik__Pemeriksaan
    mov rsi, rax
    mov rdi, r12
    call dzeck_rt_vec_push
    add r13, 1
    jmp .Lclonevec392
.Lclonevecend393:
    mov rax, r12
.Lclonedone391:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_String:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone394
    mov rdi, rbx
    call free@PLT
.Ldropdone394:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_String:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone395_body
    xor eax, eax
    jmp .Lclonedone395
.Lclonedone395_body:
    mov rdi, rbx
    call strdup@PLT
.Lclonedone395:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_Vec_char_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone396
    mov rdi, QWORD PTR [rbx]
    call free@PLT
    mov rdi, rbx
    call free@PLT
.Ldropdone396:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_Vec_char_:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone397_body
    xor eax, eax
    jmp .Lclonedone397
.Lclonedone397_body:
    call dzeck_rt_vec_new
    mov r12, rax
    xor r13d, r13d
.Lclonevec398:
    cmp r13, QWORD PTR [rbx+8]
    jge .Lclonevecend399
    mov rax, QWORD PTR [rbx]
    mov rsi, QWORD PTR [rax+r13*8]
    mov rdi, r12
    call dzeck_rt_vec_push
    add r13, 1
    jmp .Lclonevec398
.Lclonevecend399:
    mov rax, r12
.Lclonedone397:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_metrik__Pemeriksaan:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone400
    mov rdi, QWORD PTR [rbx+0]
    call dzeck_drop_String
    mov rdi, QWORD PTR [rbx+16]
    call dzeck_drop_String
    mov rdi, rbx
    call free@PLT
.Ldropdone400:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_metrik__Pemeriksaan:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone401_body
    xor eax, eax
    jmp .Lclonedone401
.Lclonedone401_body:
    mov rdi, 4
    call dzeck_rt_alloc
    mov r12, rax
    mov rdi, QWORD PTR [rbx+0]
    call dzeck_clone_String
    mov QWORD PTR [r12+0], rax
    mov rax, QWORD PTR [rbx+8]
    mov QWORD PTR [r12+8], rax
    mov rdi, QWORD PTR [rbx+16]
    call dzeck_clone_String
    mov QWORD PTR [r12+16], rax
    mov rax, QWORD PTR [rbx+24]
    mov QWORD PTR [r12+24], rax
    mov rax, r12
.Lclonedone401:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_drop_metrik__Metrik:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    je .Ldropdone402
    mov rdi, QWORD PTR [rbx+0]
    call dzeck_drop_Vec_String_
    mov rdi, QWORD PTR [rbx+8]
    call dzeck_drop_Vec_String_
    mov rdi, QWORD PTR [rbx+16]
    call dzeck_drop_Vec_String_
    mov rdi, QWORD PTR [rbx+24]
    call dzeck_drop_Vec_i64_
    mov rdi, QWORD PTR [rbx+32]
    call dzeck_drop_Vec_String_
    mov rdi, QWORD PTR [rbx+40]
    call dzeck_drop_Vec_String_
    mov rdi, rbx
    call free@PLT
.Ldropdone402:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_clone_metrik__Metrik:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    test rbx, rbx
    jne .Lclonedone403_body
    xor eax, eax
    jmp .Lclonedone403
.Lclonedone403_body:
    mov rdi, 7
    call dzeck_rt_alloc
    mov r12, rax
    mov rdi, QWORD PTR [rbx+0]
    call dzeck_clone_Vec_String_
    mov QWORD PTR [r12+0], rax
    mov rdi, QWORD PTR [rbx+8]
    call dzeck_clone_Vec_String_
    mov QWORD PTR [r12+8], rax
    mov rdi, QWORD PTR [rbx+16]
    call dzeck_clone_Vec_String_
    mov QWORD PTR [r12+16], rax
    mov rdi, QWORD PTR [rbx+24]
    call dzeck_clone_Vec_i64_
    mov QWORD PTR [r12+24], rax
    mov rdi, QWORD PTR [rbx+32]
    call dzeck_clone_Vec_String_
    mov QWORD PTR [r12+32], rax
    mov rdi, QWORD PTR [rbx+40]
    call dzeck_clone_Vec_String_
    mov QWORD PTR [r12+40], rax
    mov rax, QWORD PTR [rbx+48]
    mov QWORD PTR [r12+48], rax
    mov rax, r12
.Lclonedone403:
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
.section .bss
dzeck_argc: .quad 0
dzeck_argv: .quad 0
dzeck_rt_mutex: .zero 40
dzeck_sqlite_buf: .quad 0
.section .rodata
.Lstr0:
    .asciz ""
.Lstr1:
    .asciz "\\\\"
.Lstr2:
    .asciz "\\\""
.Lstr3:
    .asciz "\\n"
.Lstr4:
    .asciz "{"
.Lstr5:
    .asciz ","
.Lstr6:
    .asciz "=\""
.Lstr7:
    .asciz "\""
.Lstr8:
    .asciz "}"
.Lstr9:
    .asciz "counter"
.Lstr10:
    .asciz "gauge"
.Lstr11:
    .asciz "# HELP "
.Lstr12:
    .asciz " "
.Lstr13:
    .asciz "\n"
.Lstr14:
    .asciz "# TYPE "
.Lstr15:
    .asciz "text/plain; version=0.0.4; charset=utf-8"
.Lstr16:
    .asciz "path basis data kosong"
.Lstr17:
    .asciz ".lock"
.Lstr18:
    .asciz "PRAGMA busy_timeout=5000; SELECT 'SEHAT', 1;"
.Lstr19:
    .asciz "SEHAT|1"
.Lstr20:
    .asciz "basis data menjawab"
.Lstr21:
    .asciz "basis data tidak menjawab SELECT 1"
.Lstr22:
    .asciz "berkas ada: "
.Lstr23:
    .asciz "berkas tidak ada: "
.Lstr24:
    .asciz "variabel "
.Lstr25:
    .asciz " terisi"
.Lstr26:
    .asciz " belum terisi"
.Lstr27:
    .asciz "tidak_sehat"
.Lstr28:
    .asciz "sehat"
.Lstr29:
    .asciz "{\"status\":\""
.Lstr30:
    .asciz "\",\"pemeriksaan\":["
.Lstr31:
    .asciz "{\"nama\":\""
.Lstr32:
    .asciz "\",\"status\":\""
.Lstr33:
    .asciz "\",\"pesan\":\""
.Lstr34:
    .asciz "\",\"durasi_ms\":"
.Lstr35:
    .asciz "]}"
.Lstr36:
    .asciz "application/json"

.section .rodata
.Lfmt_i64: .asciz "%lld"
.Lfmt_u64: .asciz "%llu"
.Lfmt_f64: .asciz "%g"
.Lstr_true: .asciz "true"
.Lstr_false: .asciz "false"
.Lstr_empty: .asciz ""
.Lmsg_div0: .asciz "dzeck: pembagian dengan nol\n"
.Lmsg_oom: .asciz "dzeck: kehabisan memori\n"
.Lmsg_index: .asciz "dzeck: indeks di luar batas\n"
.Lmsg_match: .asciz "dzeck: tidak ada lengan match yang cocok\n"
.Lmode_rb: .asciz "rb"
.Lmode_wb: .asciz "wb"
.Lmode_ab: .asciz "ab"
.Lfloat_sign: .quad 0x8000000000000000
.Lmode_r: .asciz "r"
.Lcmd_v: .asciz "command -v "
.Llibpython1: .asciz "libpython3.12.so.1.0"
.Llibpython2: .asciz "libpython3.11.so.1.0"
.Llibpython3: .asciz "libpython3.so"
.Lpy_init: .asciz "Py_Initialize"
.Lpy_run_string: .asciz "PyRun_String"
.Lpy_add_module: .asciz "PyImport_AddModule"
.Lpy_module_dict: .asciz "PyModule_GetDict"
.Lpy_obj_str: .asciz "PyObject_Str"
.Lpy_unicode_utf8: .asciz "PyUnicode_AsUTF8"
.Lpy_main: .asciz "__main__"
.Lnode_cmd: .asciz "node -e 'console.log(eval(process.argv[1]))' '"
.Ljava_cmd: .asciz "printf '%s' '"
.Ljava_end: .asciz "' | jshell -q 2>/dev/null"
.Ldotnet_cmd: .asciz "printf '%s' '"
.Ldotnet_end: .asciz "' | dotnet fsi --exec 2>/dev/null"
.Lnode_end: .asciz "' 2>/dev/null"
.Lmsg_panic: .asciz "dzeck panic: "
.Lnewline_str: .asciz "\n"
.Lhttp_fmt: .asciz "HTTP/1.1 %lld OK\r\nContent-Type: %s\r\nContent-Length: %lld\r\nConnection: close\r\n\r\n%s"
.Llibsqlite: .asciz "libsqlite3.so.0"
.Lsqlite_open: .asciz "sqlite3_open"
.Lsqlite_exec: .asciz "sqlite3_exec"
.Lsqlite_close: .asciz "sqlite3_close"
.Lsqlite_pipe: .asciz "|"
.Lsqlite_nl: .asciz "\n"
.section .note.GNU-stack,"",@progbits
.text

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
# Request dibaca penuh secara dinamis (malloc/realloc, kapasitas
# tumbuh x2, baca 8192 byte per putaran): header sampai terminator
# CRLFCRLF atau LFLF, lalu body sesuai Content-Length (nama header
# tidak peka huruf besar/kecil) atau Transfer-Encoding: chunked
# (chunk didekode di tempat sesudah terminator 0 + trailer, jadi
# body yang dilihat handler sudah utuh tanpa bingkai chunk).
# Expect: 100-continue dijawab interim bila body belum lengkap.
# Batas: header 1 MiB, request total 64 MiB; melewatinya koneksi
# ditutup tanpa memanggil handler. EOF di tengah request: yang
# sudah diterima dilayani apa adanya (kompatibel klien lama yang
# half-close; chunked yang belum tuntas tidak didekode).
# Kepemilikan: buffer request diserahkan ke handler sebagai String
# owned dan drop handler yang membebaskannya (jangan free di sini,
# nanti double-free); respons handler milik server, ditulis sampai
# habis (loop write) lalu dibebaskan. String DZECK char* berakhir
# NUL: body biner ber-NUL tetap terpotong di handler.
# dzeck_rt_http_match_ci: rdi=teks rsi=pola huruf kecil rdx=panjang
# -> rax=1 bila sama tanpa peka huruf, 0 bila tidak.
dzeck_rt_http_match_ci:
    xor ecx, ecx
.Lhm_loop:
    cmp rcx, rdx
    jge .Lhm_yes
    movzx rax, BYTE PTR [rdi+rcx]
    cmp rax, 65
    jb .Lhm_cmp
    cmp rax, 91
    jae .Lhm_cmp
    add rax, 32
.Lhm_cmp:
    movzx r8, BYTE PTR [rsi+rcx]
    cmp rax, r8
    jne .Lhm_no
    add rcx, 1
    jmp .Lhm_loop
.Lhm_yes:
    mov rax, 1
    ret
.Lhm_no:
    xor eax, eax
    ret
# dzeck_rt_http_chunk_size: rdi=buf rsi=pos rdx=len -> rax=ukuran
# chunk (-1 bila baris ukuran belum lengkap/rusak), rcx=awal data.
dzeck_rt_http_chunk_size:
    xor eax, eax
    xor r9d, r9d
.Lhcs_loop:
    cmp rsi, rdx
    jge .Lhcs_bad
    movzx rcx, BYTE PTR [rdi+rsi]
    cmp rcx, 48
    jb .Lhcs_after
    cmp rcx, 58
    jb .Lhcs_digit09
    cmp rcx, 65
    jb .Lhcs_after
    cmp rcx, 71
    jb .Lhcs_digitaf
    cmp rcx, 97
    jb .Lhcs_after
    cmp rcx, 103
    jae .Lhcs_after
    sub rcx, 87
    jmp .Lhcs_acc
.Lhcs_digit09:
    sub rcx, 48
    jmp .Lhcs_acc
.Lhcs_digitaf:
    sub rcx, 55
.Lhcs_acc:
    shl rax, 4
    add rax, rcx
    mov r9, 1
    add rsi, 1
    jmp .Lhcs_loop
.Lhcs_after:
    cmp r9, 0
    je .Lhcs_bad
.Lhcs_skip:
    cmp rsi, rdx
    jge .Lhcs_bad
    movzx rcx, BYTE PTR [rdi+rsi]
    add rsi, 1
    cmp rcx, 10
    jne .Lhcs_skip
    mov rcx, rsi
    ret
.Lhcs_bad:
    xor eax, eax
    sub rax, 1
    xor ecx, ecx
    ret
# Lokal http_serve: -48 buf (juga r15), -56 kapasitas, -64 len,
# -72 akhir header (-1 belum), -80 content-length (-1 tidak ada),
# -88 chunked, -96 respons, -104 panjang respons, -112 terkirim,
# -120 tmp, -128 optval, -144 sockaddr, -152 pos baca/scan,
# -160 pos tulis decode, -168 ukuran chunk, -176 flag 100-continue,
# pola header di -248/-232/-208/-200/-192.
dzeck_rt_std_http_serve:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 216
    mov r12, rdi
    mov rbx, rsi
    mov rdi, 13
    mov rsi, 1
    call signal@PLT
    mov rdi, 2
    mov rsi, 1
    xor edx, edx
    call socket@PLT
    mov r13, rax
    mov QWORD PTR [rbp-128], 1
    mov rdi, r13
    mov rsi, 1
    mov rdx, 2
    lea rcx, [rbp-128]
    mov r8, 4
    call setsockopt@PLT
    mov QWORD PTR [rbp-144], 0
    mov QWORD PTR [rbp-136], 0
    mov WORD PTR [rbp-144], 2
    mov eax, r12d
    xchg al, ah
    mov WORD PTR [rbp-142], ax
    mov rdi, r13
    lea rsi, [rbp-144]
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
    mov QWORD PTR [rbp-64], 0
    xor eax, eax
    sub rax, 1
    mov QWORD PTR [rbp-72], rax
    mov QWORD PTR [rbp-80], rax
    mov QWORD PTR [rbp-88], 0
    mov QWORD PTR [rbp-176], 0
    mov QWORD PTR [rbp-56], 16384
    mov rdi, 16384
    call malloc@PLT
    test rax, rax
    je .Lhttp_close
    mov QWORD PTR [rbp-48], rax
    mov r15, rax
    mov BYTE PTR [r15], 0
.Lhttp_read_loop:
    cmp QWORD PTR [rbp-72], 0
    jge .Lhttp_have_header
    xor r12d, r12d
.Lhttp_scan_term:
    cmp r12, QWORD PTR [rbp-64]
    jge .Lhttp_no_header_yet
    movzx rax, BYTE PTR [r15+r12]
    cmp rax, 10
    jne .Lhttp_scan_cr
    mov rax, r12
    add rax, 1
    cmp rax, QWORD PTR [rbp-64]
    jge .Lhttp_scan_next
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    jne .Lhttp_scan_next
    mov rax, r12
    add rax, 2
    mov QWORD PTR [rbp-72], rax
    jmp .Lhttp_parse_headers
.Lhttp_scan_cr:
    cmp rax, 13
    jne .Lhttp_scan_next
    mov rax, r12
    add rax, 3
    cmp rax, QWORD PTR [rbp-64]
    jge .Lhttp_scan_next
    mov rax, r12
    add rax, 1
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    jne .Lhttp_scan_next
    mov rax, r12
    add rax, 2
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 13
    jne .Lhttp_scan_next
    mov rax, r12
    add rax, 3
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    jne .Lhttp_scan_next
    mov rax, r12
    add rax, 4
    mov QWORD PTR [rbp-72], rax
    jmp .Lhttp_parse_headers
.Lhttp_scan_next:
    add r12, 1
    jmp .Lhttp_scan_term
.Lhttp_no_header_yet:
    cmp QWORD PTR [rbp-64], 1048576
    jge .Lhttp_free_close
    jmp .Lhttp_need_more
.Lhttp_parse_headers:
    mov BYTE PTR [rbp-248], 99
    mov BYTE PTR [rbp-247], 111
    mov BYTE PTR [rbp-246], 110
    mov BYTE PTR [rbp-245], 116
    mov BYTE PTR [rbp-244], 101
    mov BYTE PTR [rbp-243], 110
    mov BYTE PTR [rbp-242], 116
    mov BYTE PTR [rbp-241], 45
    mov BYTE PTR [rbp-240], 108
    mov BYTE PTR [rbp-239], 101
    mov BYTE PTR [rbp-238], 110
    mov BYTE PTR [rbp-237], 103
    mov BYTE PTR [rbp-236], 116
    mov BYTE PTR [rbp-235], 104
    mov BYTE PTR [rbp-234], 58
    mov BYTE PTR [rbp-232], 116
    mov BYTE PTR [rbp-231], 114
    mov BYTE PTR [rbp-230], 97
    mov BYTE PTR [rbp-229], 110
    mov BYTE PTR [rbp-228], 115
    mov BYTE PTR [rbp-227], 102
    mov BYTE PTR [rbp-226], 101
    mov BYTE PTR [rbp-225], 114
    mov BYTE PTR [rbp-224], 45
    mov BYTE PTR [rbp-223], 101
    mov BYTE PTR [rbp-222], 110
    mov BYTE PTR [rbp-221], 99
    mov BYTE PTR [rbp-220], 111
    mov BYTE PTR [rbp-219], 100
    mov BYTE PTR [rbp-218], 105
    mov BYTE PTR [rbp-217], 110
    mov BYTE PTR [rbp-216], 103
    mov BYTE PTR [rbp-215], 58
    mov BYTE PTR [rbp-208], 99
    mov BYTE PTR [rbp-207], 104
    mov BYTE PTR [rbp-206], 117
    mov BYTE PTR [rbp-205], 110
    mov BYTE PTR [rbp-204], 107
    mov BYTE PTR [rbp-203], 101
    mov BYTE PTR [rbp-202], 100
    mov BYTE PTR [rbp-200], 101
    mov BYTE PTR [rbp-199], 120
    mov BYTE PTR [rbp-198], 112
    mov BYTE PTR [rbp-197], 101
    mov BYTE PTR [rbp-196], 99
    mov BYTE PTR [rbp-195], 116
    mov BYTE PTR [rbp-194], 58
    mov BYTE PTR [rbp-192], 49
    mov BYTE PTR [rbp-191], 48
    mov BYTE PTR [rbp-190], 48
    mov BYTE PTR [rbp-189], 45
    mov BYTE PTR [rbp-188], 99
    mov BYTE PTR [rbp-187], 111
    mov BYTE PTR [rbp-186], 110
    mov BYTE PTR [rbp-185], 116
    mov BYTE PTR [rbp-184], 105
    mov BYTE PTR [rbp-183], 110
    mov BYTE PTR [rbp-182], 117
    mov BYTE PTR [rbp-181], 101
    xor r12d, r12d
.Lhttp_hp_loop:
    cmp r12, QWORD PTR [rbp-72]
    jge .Lhttp_have_header
    cmp r12, 0
    je .Lhttp_hp_line
    mov rax, r12
    sub rax, 1
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    jne .Lhttp_hp_next
.Lhttp_hp_line:
    mov rax, r12
    add rax, 15
    cmp rax, QWORD PTR [rbp-72]
    jg .Lhttp_hp_try_te
    mov rdi, r15
    add rdi, r12
    lea rsi, [rbp-248]
    mov rdx, 15
    call dzeck_rt_http_match_ci
    cmp rax, 0
    je .Lhttp_hp_try_te
    mov rcx, r12
    add rcx, 15
.Lhttp_hp_cl_skip:
    cmp rcx, QWORD PTR [rbp-72]
    jge .Lhttp_hp_next
    movzx rax, BYTE PTR [r15+rcx]
    cmp rax, 32
    je .Lhttp_hp_cl_skip1
    cmp rax, 9
    jne .Lhttp_hp_cl_digits
.Lhttp_hp_cl_skip1:
    add rcx, 1
    jmp .Lhttp_hp_cl_skip
.Lhttp_hp_cl_digits:
    xor eax, eax
    xor r8d, r8d
.Lhttp_hp_cl_digit:
    cmp rcx, QWORD PTR [rbp-72]
    jge .Lhttp_hp_cl_done
    movzx rdx, BYTE PTR [r15+rcx]
    cmp rdx, 48
    jb .Lhttp_hp_cl_done
    cmp rdx, 58
    jae .Lhttp_hp_cl_done
    sub rdx, 48
    imul rax, rax, 10
    add rax, rdx
    mov r8, 1
    add rcx, 1
    jmp .Lhttp_hp_cl_digit
.Lhttp_hp_cl_done:
    cmp r8, 0
    je .Lhttp_hp_next
    mov QWORD PTR [rbp-80], rax
    jmp .Lhttp_hp_next
.Lhttp_hp_try_te:
    mov rax, r12
    add rax, 18
    cmp rax, QWORD PTR [rbp-72]
    jg .Lhttp_hp_try_expect
    mov rdi, r15
    add rdi, r12
    lea rsi, [rbp-232]
    mov rdx, 18
    call dzeck_rt_http_match_ci
    cmp rax, 0
    je .Lhttp_hp_try_expect
    mov rax, r12
    add rax, 18
    mov QWORD PTR [rbp-152], rax
.Lhttp_hp_te_scan:
    mov rax, QWORD PTR [rbp-152]
    add rax, 7
    cmp rax, QWORD PTR [rbp-72]
    jg .Lhttp_hp_next
    mov rax, QWORD PTR [rbp-152]
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_hp_next
    mov rdi, r15
    mov rax, QWORD PTR [rbp-152]
    add rdi, rax
    lea rsi, [rbp-208]
    mov rdx, 7
    call dzeck_rt_http_match_ci
    cmp rax, 0
    jne .Lhttp_hp_te_yes
    mov rax, QWORD PTR [rbp-152]
    add rax, 1
    mov QWORD PTR [rbp-152], rax
    jmp .Lhttp_hp_te_scan
.Lhttp_hp_te_yes:
    mov QWORD PTR [rbp-88], 1
    jmp .Lhttp_hp_next
.Lhttp_hp_try_expect:
    mov rax, r12
    add rax, 7
    cmp rax, QWORD PTR [rbp-72]
    jg .Lhttp_hp_next
    mov rdi, r15
    add rdi, r12
    lea rsi, [rbp-200]
    mov rdx, 7
    call dzeck_rt_http_match_ci
    cmp rax, 0
    je .Lhttp_hp_next
    mov rax, r12
    add rax, 7
    mov QWORD PTR [rbp-152], rax
.Lhttp_hp_exp_scan:
    mov rax, QWORD PTR [rbp-152]
    add rax, 12
    cmp rax, QWORD PTR [rbp-72]
    jg .Lhttp_hp_next
    mov rax, QWORD PTR [rbp-152]
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_hp_next
    mov rdi, r15
    mov rax, QWORD PTR [rbp-152]
    add rdi, rax
    lea rsi, [rbp-192]
    mov rdx, 12
    call dzeck_rt_http_match_ci
    cmp rax, 0
    jne .Lhttp_hp_exp_yes
    mov rax, QWORD PTR [rbp-152]
    add rax, 1
    mov QWORD PTR [rbp-152], rax
    jmp .Lhttp_hp_exp_scan
.Lhttp_hp_exp_yes:
    mov QWORD PTR [rbp-176], 1
.Lhttp_hp_next:
    add r12, 1
    jmp .Lhttp_hp_loop
.Lhttp_have_header:
    cmp QWORD PTR [rbp-88], 0
    jne .Lhttp_check_chunked
    cmp QWORD PTR [rbp-80], 0
    jl .Lhttp_dispatch
    cmp QWORD PTR [rbp-80], 67108864
    jg .Lhttp_free_close
    mov rax, QWORD PTR [rbp-72]
    mov rcx, QWORD PTR [rbp-80]
    add rax, rcx
    cmp QWORD PTR [rbp-64], rax
    jge .Lhttp_dispatch
    jmp .Lhttp_maybe_continue
.Lhttp_check_chunked:
    mov r12, QWORD PTR [rbp-72]
.Lhttp_chunk_check:
    mov rdi, r15
    mov rsi, r12
    mov rdx, QWORD PTR [rbp-64]
    call dzeck_rt_http_chunk_size
    cmp rax, 0
    jl .Lhttp_maybe_continue
    je .Lhttp_chunk_last
    mov QWORD PTR [rbp-168], rax
    mov QWORD PTR [rbp-120], rcx
    mov rax, rcx
    mov rcx, QWORD PTR [rbp-168]
    add rax, rcx
    cmp QWORD PTR [rbp-64], rax
    jle .Lhttp_maybe_continue
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_chunk_next_lf
    cmp rax, 13
    jne .Lhttp_dispatch
    mov rax, QWORD PTR [rbp-120]
    mov rcx, QWORD PTR [rbp-168]
    add rax, rcx
    add rax, 1
    cmp QWORD PTR [rbp-64], rax
    jle .Lhttp_maybe_continue
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    jne .Lhttp_dispatch
    mov r12, QWORD PTR [rbp-120]
    mov rax, QWORD PTR [rbp-168]
    add r12, rax
    add r12, 2
    jmp .Lhttp_chunk_check
.Lhttp_chunk_next_lf:
    mov r12, QWORD PTR [rbp-120]
    mov rax, QWORD PTR [rbp-168]
    add r12, rax
    add r12, 1
    jmp .Lhttp_chunk_check
.Lhttp_chunk_last:
    mov QWORD PTR [rbp-120], rcx
    cmp QWORD PTR [rbp-64], rcx
    jle .Lhttp_maybe_continue
    mov rax, rcx
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_decode_chunked
    cmp rax, 13
    jne .Lhttp_trailer_scan_init
    mov rax, QWORD PTR [rbp-120]
    add rax, 1
    cmp QWORD PTR [rbp-64], rax
    jle .Lhttp_maybe_continue
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_decode_chunked
.Lhttp_trailer_scan_init:
    mov r12, QWORD PTR [rbp-120]
.Lhttp_trailer_scan:
    cmp r12, QWORD PTR [rbp-64]
    jge .Lhttp_maybe_continue
    movzx rax, BYTE PTR [r15+r12]
    cmp rax, 10
    jne .Lhttp_trailer_next
    mov rax, r12
    add rax, 1
    cmp rax, QWORD PTR [rbp-64]
    jge .Lhttp_trailer_next
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_decode_chunked
    cmp rax, 13
    jne .Lhttp_trailer_next
    mov rax, r12
    add rax, 2
    cmp rax, QWORD PTR [rbp-64]
    jge .Lhttp_trailer_next
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 10
    je .Lhttp_decode_chunked
.Lhttp_trailer_next:
    add r12, 1
    jmp .Lhttp_trailer_scan
.Lhttp_decode_chunked:
    mov rax, QWORD PTR [rbp-72]
    mov QWORD PTR [rbp-152], rax
    mov QWORD PTR [rbp-160], rax
.Lhttp_decode_loop:
    mov rdi, r15
    mov rsi, QWORD PTR [rbp-152]
    mov rdx, QWORD PTR [rbp-64]
    call dzeck_rt_http_chunk_size
    cmp rax, 0
    jle .Lhttp_decode_done
    mov QWORD PTR [rbp-168], rax
    mov QWORD PTR [rbp-120], rcx
    mov rdi, r15
    mov rax, QWORD PTR [rbp-160]
    add rdi, rax
    mov rsi, r15
    add rsi, rcx
    mov rdx, QWORD PTR [rbp-168]
    call memmove@PLT
    mov rax, QWORD PTR [rbp-160]
    mov rcx, QWORD PTR [rbp-168]
    add rax, rcx
    mov QWORD PTR [rbp-160], rax
    mov rax, QWORD PTR [rbp-120]
    add rax, rcx
    mov QWORD PTR [rbp-152], rax
    cmp rax, QWORD PTR [rbp-64]
    jge .Lhttp_decode_done
    movzx rax, BYTE PTR [r15+rax]
    cmp rax, 13
    je .Lhttp_decode_skip2
    cmp rax, 10
    jne .Lhttp_decode_done
    mov rax, QWORD PTR [rbp-152]
    add rax, 1
    mov QWORD PTR [rbp-152], rax
    jmp .Lhttp_decode_loop
.Lhttp_decode_skip2:
    mov rax, QWORD PTR [rbp-152]
    add rax, 2
    mov QWORD PTR [rbp-152], rax
    jmp .Lhttp_decode_loop
.Lhttp_decode_done:
    mov rax, QWORD PTR [rbp-160]
    mov QWORD PTR [rbp-64], rax
    mov BYTE PTR [r15+rax], 0
    jmp .Lhttp_dispatch
.Lhttp_maybe_continue:
    cmp QWORD PTR [rbp-176], 0
    je .Lhttp_need_more
    mov QWORD PTR [rbp-176], 0
    mov BYTE PTR [rbp-248], 72
    mov BYTE PTR [rbp-247], 84
    mov BYTE PTR [rbp-246], 84
    mov BYTE PTR [rbp-245], 80
    mov BYTE PTR [rbp-244], 47
    mov BYTE PTR [rbp-243], 49
    mov BYTE PTR [rbp-242], 46
    mov BYTE PTR [rbp-241], 49
    mov BYTE PTR [rbp-240], 32
    mov BYTE PTR [rbp-239], 49
    mov BYTE PTR [rbp-238], 48
    mov BYTE PTR [rbp-237], 48
    mov BYTE PTR [rbp-236], 32
    mov BYTE PTR [rbp-235], 67
    mov BYTE PTR [rbp-234], 111
    mov BYTE PTR [rbp-233], 110
    mov BYTE PTR [rbp-232], 116
    mov BYTE PTR [rbp-231], 105
    mov BYTE PTR [rbp-230], 110
    mov BYTE PTR [rbp-229], 117
    mov BYTE PTR [rbp-228], 101
    mov BYTE PTR [rbp-227], 13
    mov BYTE PTR [rbp-226], 10
    mov BYTE PTR [rbp-225], 13
    mov BYTE PTR [rbp-224], 10
    mov QWORD PTR [rbp-112], 0
.Lhttp_continue_write:
    cmp QWORD PTR [rbp-112], 25
    jge .Lhttp_need_more
    mov rdi, r14
    lea rsi, [rbp-248]
    mov rax, QWORD PTR [rbp-112]
    add rsi, rax
    mov rdx, 25
    sub rdx, rax
    call write@PLT
    cmp rax, 0
    jle .Lhttp_need_more
    mov rcx, QWORD PTR [rbp-112]
    add rax, rcx
    mov QWORD PTR [rbp-112], rax
    jmp .Lhttp_continue_write
.Lhttp_need_more:
    cmp QWORD PTR [rbp-64], 67108864
    jge .Lhttp_free_close
.Lhttp_grow_check:
    mov rax, QWORD PTR [rbp-64]
    add rax, 8193
    cmp rax, QWORD PTR [rbp-56]
    jle .Lhttp_do_read
    mov rax, QWORD PTR [rbp-56]
    add rax, rax
    mov QWORD PTR [rbp-56], rax
    mov rdi, r15
    mov rsi, rax
    call realloc@PLT
    test rax, rax
    je .Lhttp_free_close
    mov r15, rax
    mov QWORD PTR [rbp-48], rax
    jmp .Lhttp_grow_check
.Lhttp_do_read:
    mov rdi, r14
    mov rsi, r15
    mov rax, QWORD PTR [rbp-64]
    add rsi, rax
    mov rdx, 8192
    call read@PLT
    cmp rax, 0
    jle .Lhttp_eof
    mov rcx, QWORD PTR [rbp-64]
    add rax, rcx
    mov QWORD PTR [rbp-64], rax
    mov BYTE PTR [r15+rax], 0
    jmp .Lhttp_read_loop
.Lhttp_eof:
    cmp QWORD PTR [rbp-64], 0
    je .Lhttp_free_close
    jmp .Lhttp_dispatch
.Lhttp_dispatch:
    mov rax, QWORD PTR [rbp-64]
    mov BYTE PTR [r15+rax], 0
    mov rdi, r15
    call rbx
    mov QWORD PTR [rbp-96], rax
    test rax, rax
    je .Lhttp_close
    mov rdi, rax
    call strlen@PLT
    mov QWORD PTR [rbp-104], rax
    mov QWORD PTR [rbp-112], 0
.Lhttp_write_loop:
    mov rax, QWORD PTR [rbp-112]
    cmp rax, QWORD PTR [rbp-104]
    jge .Lhttp_write_done
    mov rdi, r14
    mov rsi, QWORD PTR [rbp-96]
    add rsi, rax
    mov rdx, QWORD PTR [rbp-104]
    sub rdx, rax
    call write@PLT
    cmp rax, 0
    jle .Lhttp_write_done
    mov rcx, QWORD PTR [rbp-112]
    add rax, rcx
    mov QWORD PTR [rbp-112], rax
    jmp .Lhttp_write_loop
.Lhttp_write_done:
    mov rdi, QWORD PTR [rbp-96]
    call free@PLT
    jmp .Lhttp_close
.Lhttp_free_close:
    mov rdi, r15
    call free@PLT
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
# ===== Runtime i128/u128 terbungkus: kotak 16 byte [lo, hi] =====
dzeck_rt_i128_box:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rdi, 2
    call dzeck_rt_alloc
    mov QWORD PTR [rax], rbx
    mov QWORD PTR [rax+8], r12
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_i128_from_i64:
    mov rsi, rdi
    sar rsi, 63
    jmp dzeck_rt_i128_box
dzeck_rt_u128_from_u64:
    xor esi, esi
    jmp dzeck_rt_i128_box
dzeck_rt_i128_add:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rdi, QWORD PTR [rbx]
    add rdi, QWORD PTR [r12]
    mov rsi, QWORD PTR [rbx+8]
    adc rsi, QWORD PTR [r12+8]
    call dzeck_rt_i128_box
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_i128_sub:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rdi, QWORD PTR [rbx]
    sub rdi, QWORD PTR [r12]
    mov rsi, QWORD PTR [rbx+8]
    sbb rsi, QWORD PTR [r12+8]
    call dzeck_rt_i128_box
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_i128_mul:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov r12, rsi
    mov rax, QWORD PTR [rbx]
    mul QWORD PTR [r12]
    mov r13, rdx
    mov rcx, QWORD PTR [rbx]
    imul rcx, QWORD PTR [r12+8]
    add r13, rcx
    mov rcx, QWORD PTR [rbx+8]
    imul rcx, QWORD PTR [r12]
    add r13, rcx
    mov rdi, rax
    mov rsi, r13
    call dzeck_rt_i128_box
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_i128_neg:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    mov rbx, rdi
    mov rdi, QWORD PTR [rbx]
    neg rdi
    mov rsi, 0
    sbb rsi, QWORD PTR [rbx+8]
    call dzeck_rt_i128_box
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
# Hasil rax = -1/0/1.
dzeck_rt_i128_cmp:
    mov rax, QWORD PTR [rdi+8]
    cmp rax, QWORD PTR [rsi+8]
    jl .Li128_cmp_neg
    jg .Li128_cmp_pos
    mov rax, QWORD PTR [rdi]
    cmp rax, QWORD PTR [rsi]
    jb .Li128_cmp_neg
    ja .Li128_cmp_pos
    xor eax, eax
    ret
.Li128_cmp_neg:
    mov rax, -1
    ret
.Li128_cmp_pos:
    mov rax, 1
    ret
dzeck_rt_u128_cmp:
    mov rax, QWORD PTR [rdi+8]
    cmp rax, QWORD PTR [rsi+8]
    jb .Li128_cmp_neg
    ja .Li128_cmp_pos
    mov rax, QWORD PTR [rdi]
    cmp rax, QWORD PTR [rsi]
    jb .Li128_cmp_neg
    ja .Li128_cmp_pos
    xor eax, eax
    ret
dzeck_rt_div0_panic:
    push rbp
    mov rbp, rsp
    lea rdi, [rip+.Lmsg_div0]
    mov rsi, QWORD PTR [rip+stderr]
    call fputs@PLT
    mov rdi, 101
    call exit@PLT
dzeck_rt_slice_panic:
    push rbp
    mov rbp, rsp
    lea rdi, [rip+.Lmsg_index]
    mov rsi, QWORD PTR [rip+stderr]
    call fputs@PLT
    mov rdi, 101
    call exit@PLT
# Pembagian tak bertanda 128/128 bit demi bit:
# rdi=a, rsi=b (bukan nol), rdx=keluaran hasil bagi,
# rcx=keluaran sisa. Semua pointer ke pasangan [lo, hi].
dzeck_rt_u128_divmod:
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
    mov r13, rdx
    mov r14, rcx
    mov QWORD PTR [r13], 0
    mov QWORD PTR [r13+8], 0
    mov QWORD PTR [r14], 0
    mov QWORD PTR [r14+8], 0
    mov r15, 127
.Lu128_dm_loop:
    mov rax, QWORD PTR [r14]
    mov rcx, rax
    shr rcx, 63
    shl rax, 1
    mov QWORD PTR [r14], rax
    mov rax, QWORD PTR [r14+8]
    shl rax, 1
    or rax, rcx
    mov QWORD PTR [r14+8], rax
    mov rcx, r15
    cmp rcx, 64
    jb .Lu128_dm_bitlo
    sub rcx, 64
    mov rax, QWORD PTR [rbx+8]
    jmp .Lu128_dm_bit
.Lu128_dm_bitlo:
    mov rax, QWORD PTR [rbx]
.Lu128_dm_bit:
    shr rax, cl
    and rax, 1
    or rax, QWORD PTR [r14]
    mov QWORD PTR [r14], rax
    mov rax, QWORD PTR [r14+8]
    cmp rax, QWORD PTR [r12+8]
    jb .Lu128_dm_skip
    ja .Lu128_dm_sub
    mov rax, QWORD PTR [r14]
    cmp rax, QWORD PTR [r12]
    jb .Lu128_dm_skip
.Lu128_dm_sub:
    mov rax, QWORD PTR [r14]
    sub rax, QWORD PTR [r12]
    mov QWORD PTR [r14], rax
    mov rax, QWORD PTR [r14+8]
    sbb rax, QWORD PTR [r12+8]
    mov QWORD PTR [r14+8], rax
    mov rcx, r15
    cmp rcx, 64
    jb .Lu128_dm_qlo
    sub rcx, 64
    mov rax, 1
    shl rax, cl
    or rax, QWORD PTR [r13+8]
    mov QWORD PTR [r13+8], rax
    jmp .Lu128_dm_skip
.Lu128_dm_qlo:
    mov rax, 1
    shl rax, cl
    or rax, QWORD PTR [r13]
    mov QWORD PTR [r13], rax
.Lu128_dm_skip:
    sub r15, 1
    cmp r15, 0
    jge .Lu128_dm_loop
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_u128_div:
    xor edx, edx
    jmp dzeck_rt_u128_divmod_box
dzeck_rt_u128_mod:
    mov rdx, 1
    jmp dzeck_rt_u128_divmod_box
# rdi=a, rsi=b, rdx=1 bila sisa yang diminta.
dzeck_rt_u128_divmod_box:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 72
    mov rbx, rdi
    mov r12, rsi
    mov QWORD PTR [rbp-104], rdx
    mov rax, QWORD PTR [r12]
    or rax, QWORD PTR [r12+8]
    je dzeck_rt_div0_panic
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [rbp-64]
    lea rcx, [rbp-80]
    call dzeck_rt_u128_divmod
    lea rax, [rbp-64]
    cmp QWORD PTR [rbp-104], 0
    je .Lu128_box_go
    lea rax, [rbp-80]
.Lu128_box_go:
    mov rdi, QWORD PTR [rax]
    mov rsi, QWORD PTR [rax+8]
    call dzeck_rt_i128_box
    add rsp, 72
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_i128_div:
    xor edx, edx
    jmp dzeck_rt_i128_divmod_box
dzeck_rt_i128_mod:
    mov rdx, 1
    jmp dzeck_rt_i128_divmod_box
# Bertanda: bagi magnitudo, tanda hasil bagi = xor tanda,
# tanda sisa = tanda pembilang (seperti Rust/C).
dzeck_rt_i128_divmod_box:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 120
    mov rbx, rdi
    mov r12, rsi
    mov QWORD PTR [rbp-152], rdx
    mov rax, QWORD PTR [r12]
    or rax, QWORD PTR [r12+8]
    je dzeck_rt_div0_panic
    mov rax, QWORD PTR [rbx+8]
    sar rax, 63
    mov QWORD PTR [rbp-136], rax
    mov rax, QWORD PTR [r12+8]
    sar rax, 63
    xor rax, QWORD PTR [rbp-136]
    mov QWORD PTR [rbp-144], rax
    mov rax, QWORD PTR [rbx]
    mov QWORD PTR [rbp-64], rax
    mov rax, QWORD PTR [rbx+8]
    mov QWORD PTR [rbp-56], rax
    cmp QWORD PTR [rbp-136], 0
    je .Li128_abs_a_ok
    mov rax, QWORD PTR [rbp-64]
    neg rax
    mov QWORD PTR [rbp-64], rax
    mov rax, 0
    sbb rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-56], rax
.Li128_abs_a_ok:
    mov rax, QWORD PTR [r12]
    mov QWORD PTR [rbp-80], rax
    mov rax, QWORD PTR [r12+8]
    mov QWORD PTR [rbp-72], rax
    mov rax, QWORD PTR [r12+8]
    cmp rax, 0
    jge .Li128_abs_b_ok
    mov rax, QWORD PTR [rbp-80]
    neg rax
    mov QWORD PTR [rbp-80], rax
    mov rax, 0
    sbb rax, QWORD PTR [rbp-72]
    mov QWORD PTR [rbp-72], rax
.Li128_abs_b_ok:
    lea rdi, [rbp-64]
    lea rsi, [rbp-80]
    lea rdx, [rbp-96]
    lea rcx, [rbp-112]
    call dzeck_rt_u128_divmod
    lea r13, [rbp-96]
    mov rax, QWORD PTR [rbp-144]
    cmp QWORD PTR [rbp-152], 0
    je .Li128_sign_ok
    lea r13, [rbp-112]
    mov rax, QWORD PTR [rbp-136]
.Li128_sign_ok:
    cmp rax, 0
    je .Li128_box_go
    mov rax, QWORD PTR [r13]
    neg rax
    mov QWORD PTR [r13], rax
    mov rax, 0
    sbb rax, QWORD PTR [r13+8]
    mov QWORD PTR [r13+8], rax
.Li128_box_go:
    mov rdi, QWORD PTR [r13]
    mov rsi, QWORD PTR [r13+8]
    call dzeck_rt_i128_box
    add rsp, 120
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_to_string_i128:
    mov rsi, 1
    jmp dzeck_rt_i128_to_string
dzeck_rt_to_string_u128:
    xor esi, esi
    jmp dzeck_rt_i128_to_string
# rdi=kotak, rsi=1 bertanda. Hasil rax=string malloc.
dzeck_rt_i128_to_string:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 168
    mov rbx, rdi
    mov QWORD PTR [rbp-200], rsi
    mov rax, QWORD PTR [rbx]
    mov QWORD PTR [rbp-64], rax
    mov rax, QWORD PTR [rbx+8]
    mov QWORD PTR [rbp-56], rax
    mov QWORD PTR [rbp-192], 0
    cmp QWORD PTR [rbp-200], 0
    je .Li128_str_loop_init
    cmp QWORD PTR [rbp-56], 0
    jge .Li128_str_loop_init
    mov QWORD PTR [rbp-192], 1
    mov rax, QWORD PTR [rbp-64]
    neg rax
    mov QWORD PTR [rbp-64], rax
    mov rax, 0
    sbb rax, QWORD PTR [rbp-56]
    mov QWORD PTR [rbp-56], rax
.Li128_str_loop_init:
    mov QWORD PTR [rbp-80], 10
    mov QWORD PTR [rbp-72], 0
    lea r13, [rbp-160]
    xor r14d, r14d
.Li128_str_loop:
    lea rdi, [rbp-64]
    lea rsi, [rbp-80]
    lea rdx, [rbp-96]
    lea rcx, [rbp-112]
    call dzeck_rt_u128_divmod
    mov rax, QWORD PTR [rbp-112]
    add rax, 48
    mov BYTE PTR [r13+r14], al
    add r14, 1
    mov rax, QWORD PTR [rbp-96]
    mov QWORD PTR [rbp-64], rax
    mov rax, QWORD PTR [rbp-88]
    mov QWORD PTR [rbp-56], rax
    mov rax, QWORD PTR [rbp-64]
    or rax, QWORD PTR [rbp-56]
    jne .Li128_str_loop
    mov rdi, 48
    call malloc@PLT
    test rax, rax
    je dzeck_rt_oom
    mov r12, rax
    xor r15d, r15d
    cmp QWORD PTR [rbp-192], 0
    je .Li128_str_copy
    mov BYTE PTR [r12], 45
    mov r15, 1
.Li128_str_copy:
    cmp r14, 0
    je .Li128_str_done
    sub r14, 1
    movzx eax, BYTE PTR [r13+r14]
    mov BYTE PTR [r12+r15], al
    add r15, 1
    jmp .Li128_str_copy
.Li128_str_done:
    mov BYTE PTR [r12+r15], 0
    mov rax, r12
    add rsp, 168
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_print_i128:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    call dzeck_rt_to_string_i128
    mov rbx, rax
    mov rdi, rax
    mov rax, QWORD PTR [rip+stdout@GOTPCREL]
    mov rsi, QWORD PTR [rax]
    call fputs@PLT
    mov rdi, rbx
    call free@PLT
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret
dzeck_rt_print_u128:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    sub rsp, 8
    call dzeck_rt_to_string_u128
    mov rbx, rax
    mov rdi, rax
    mov rax, QWORD PTR [rip+stdout@GOTPCREL]
    mov rsi, QWORD PTR [rax]
    call fputs@PLT
    mov rdi, rbx
    call free@PLT
    add rsp, 8
    pop r13
    pop r12
    pop rbx
    leave
    ret

