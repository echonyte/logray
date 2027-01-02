scan_newlines_sse2:
    push rbx
    push r12
    mov r8, rdi
    mov r9, rsi
    mov r10, rdx
    mov r11, rcx
    xor eax, eax
    xor ebx, ebx

    mov edx, 0x0A0A0A0A
    movd xmm1, edx
    pshufd xmm1, xmm1, 0

.loop16:
    mov rcx, r9
    sub rcx, rbx
    cmp rcx, 16
    jb .tail
    movdqu xmm0, [r8 + rbx]
    pcmpeqb xmm0, xmm1
    pmovmskb r12d, xmm0
    test r12d, r12d
    jz .next16
.bit_loop:
    bsf ecx, r12d
    test r10, r10
    jz .skip_store
    cmp rax, r11
    jae .skip_store
    lea edx, [ebx + ecx]
    mov [r10 + rax * 4], edx
.skip_store:
    inc rax
    lea ecx, [r12d - 1]
    and r12d, ecx
    jnz .bit_loop
.next16:
    add rbx, 16
    jmp .loop16

.tail:
    cmp rbx, r9
    jae .done
    cmp byte [r8 + rbx], 10
    jne .tail_next
    test r10, r10
    jz .tail_inc
    cmp rax, r11
    jae .tail_inc
    mov [r10 + rax * 4], ebx
.tail_inc:
    inc rax
.tail_next:
    inc rbx
    jmp .tail

.done:
    pop r12
    pop rbx
    ret

find_span_sse2:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    movdqu [rsp], xmm6
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rbp, rcx
    mov [rsp + 16], r8d

    test rbp, rbp
    jz .miss
    cmp r13, rbp
    jb .miss

    mov rbx, r13
    sub rbx, rbp
    inc rbx
    mov [rsp + 24], rbx

    movzx eax, byte [r14]
    mov edx, eax
    test r8d, r8d
    jnz .f_set
    cmp al, 'A'
    jb .f_chk_lo
    cmp al, 'Z'
    ja .f_chk_lo
    add dl, 32
    jmp .f_set
.f_chk_lo:
    cmp al, 'a'
    jb .f_set
    cmp al, 'z'
    ja .f_set
    sub dl, 32
.f_set:
    movd xmm0, eax
    punpcklbw xmm0, xmm0
    punpcklwd xmm0, xmm0
    pshufd xmm0, xmm0, 0
    movd xmm1, edx
    punpcklbw xmm1, xmm1
    punpcklwd xmm1, xmm1
    pshufd xmm1, xmm1, 0

    lea r9, [rbp - 1]
    movzx eax, byte [r14 + r9]
    mov edx, eax
    test r8d, r8d
    jnz .l_set
    cmp al, 'A'
    jb .l_chk_lo
    cmp al, 'Z'
    ja .l_chk_lo
    add dl, 32
    jmp .l_set
.l_chk_lo:
    cmp al, 'a'
    jb .l_set
    cmp al, 'z'
    ja .l_set
    sub dl, 32
.l_set:
    movd xmm2, eax
    punpcklbw xmm2, xmm2
    punpcklwd xmm2, xmm2
    pshufd xmm2, xmm2, 0
    movd xmm3, edx
    punpcklbw xmm3, xmm3
    punpcklwd xmm3, xmm3
    pshufd xmm3, xmm3, 0

    xor r10, r10
.loop16:
    lea rax, [r10 + 16]
    cmp rax, [rsp + 24]
    ja .tail
    movdqu xmm4, [r12 + r10]
    movdqa xmm5, xmm4
    pcmpeqb xmm4, xmm0
    pcmpeqb xmm5, xmm1
    por xmm4, xmm5
    lea rcx, [r10 + r9]
    movdqu xmm5, [r12 + rcx]
    movdqa xmm6, xmm5
    pcmpeqb xmm5, xmm2
    pcmpeqb xmm6, xmm3
    por xmm5, xmm6
    pand xmm4, xmm5
    pmovmskb r11d, xmm4
    test r11d, r11d
    jz .next16

.bits:
    bsf ecx, r11d
    lea rax, [r10 + rcx]
    cmp rbp, 2
    jbe .found
    push rcx
    push r11
    mov r8d, [rsp + 16 + 16]
    lea rsi, [r12 + rax]
    mov r11d, 1
.mid:
    cmp r11, r9
    jae .mid_ok
    movzx ebx, byte [rsi + r11]
    movzx edx, byte [r14 + r11]
    test r8d, r8d
    jnz .mcmp
    cmp bl, 'A'
    jb .mf1
    cmp bl, 'Z'
    ja .mf1
    add bl, 32
.mf1:
    cmp dl, 'A'
    jb .mcmp
    cmp dl, 'Z'
    ja .mcmp
    add dl, 32
.mcmp:
    cmp bl, dl
    jne .mid_no
    inc r11
    jmp .mid
.mid_ok:
    pop r11
    pop rcx
    jmp .found
.mid_no:
    pop r11
    pop rcx
    lea edx, [r11d - 1]
    and r11d, edx
    jnz .bits

.next16:
    add r10, 16
    jmp .loop16

.tail:
    cmp r10, [rsp + 24]
    jae .miss
    mov r8d, [rsp + 16]
    lea rdi, [r12 + r10]
    mov rsi, r13
    sub rsi, r10
    mov rdx, r14
    mov rcx, rbp
    push r10
    call query_find_span_scalar
    pop r10
    cmp rax, -1
    je .miss
    add rax, r10
    jmp .ret
.miss:
    mov rax, -1
.found:
.ret:
    movdqu xmm6, [rsp]
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

scan_flags_sse2:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 112
    movdqu [rsp + 0], xmm6
    movdqu [rsp + 16], xmm7
    movdqu [rsp + 32], xmm8
    movdqu [rsp + 48], xmm9
    movdqu [rsp + 64], xmm10
    movdqu [rsp + 80], xmm11
    mov r12, rdi
    mov r13, rsi
    xor r9d, r9d
    xor r10d, r10d
    xor r8d, r8d
    cmp r13, 4
    jb .pack

    mov eax, 0x20202020
    movd xmm6, eax
    pshufd xmm6, xmm6, 0
    mov eax, 0x65656565
    movd xmm7, eax
    pshufd xmm7, xmm7, 0
    mov eax, 0x72727272
    movd xmm8, eax
    pshufd xmm8, xmm8, 0
    mov eax, 0x77777777
    movd xmm9, eax
    pshufd xmm9, xmm9, 0
    mov eax, 0x61616161
    movd xmm10, eax
    pshufd xmm10, xmm10, 0
    mov eax, 0x66666666
    movd xmm11, eax
    pshufd xmm11, xmm11, 0

.loop16:
    lea rax, [r8 + 19]
    cmp rax, r13
    ja .tail
    movdqu xmm0, [r12 + r8]
    por xmm0, xmm6
    movdqu xmm1, [r12 + r8 + 1]
    por xmm1, xmm6
    movdqa xmm2, xmm0
    pcmpeqb xmm2, xmm7
    movdqa xmm3, xmm1
    pcmpeqb xmm3, xmm8
    pand xmm2, xmm3
    movdqa xmm4, xmm0
    pcmpeqb xmm4, xmm9
    movdqa xmm5, xmm1
    pcmpeqb xmm5, xmm10
    pand xmm4, xmm5
    por xmm2, xmm4
    movdqa xmm4, xmm0
    pcmpeqb xmm4, xmm11
    pand xmm4, xmm5
    por xmm2, xmm4
    pmovmskb ebx, xmm2
    test ebx, ebx
    jz .next16
.bits:
    bsf ecx, ebx
    lea rbp, [r8 + rcx]
    call idx_check_cand
    cmp r9d, 15
    jb .bn
    cmp r10d, 15
    jae .pack
.bn:
    lea edx, [ebx - 1]
    and ebx, edx
    jnz .bits
.next16:
    add r8, 16
    jmp .loop16

.tail:
    lea rax, [r8 + 4]
    cmp rax, r13
    ja .pack
    mov rbp, r8
    call idx_check_cand
    cmp r9d, 15
    jb .tn
    cmp r10d, 15
    jae .pack
.tn:
    inc r8
    jmp .tail

.pack:
    cmp r9d, 15
    jbe .e_ok
    mov r9d, 15
.e_ok:
    cmp r10d, 15
    jbe .w_ok
    mov r10d, 15
.w_ok:
    mov eax, r10d
    shl eax, 4
    or eax, r9d
    movdqu xmm6, [rsp + 0]
    movdqu xmm7, [rsp + 16]
    movdqu xmm8, [rsp + 32]
    movdqu xmm9, [rsp + 48]
    movdqu xmm10, [rsp + 64]
    movdqu xmm11, [rsp + 80]
    add rsp, 112
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
