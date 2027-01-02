scan_newlines_avx2:
    push rbx
    push r12
    push r13
    push r14
    mov r8, rdi
    mov r9, rsi
    mov r10, rdx
    mov r11, rcx
    xor eax, eax
    xor ebx, ebx

    mov edx, 0x0A
    vmovd xmm4, edx
    vpbroadcastb ymm4, xmm4

.loop128:
    mov rcx, r9
    sub rcx, rbx
    cmp rcx, 128
    jb .loop32
    vmovdqu ymm0, [r8 + rbx]
    vmovdqu ymm1, [r8 + rbx + 32]
    vmovdqu ymm2, [r8 + rbx + 64]
    vmovdqu ymm3, [r8 + rbx + 96]
    vpcmpeqb ymm0, ymm0, ymm4
    vpcmpeqb ymm1, ymm1, ymm4
    vpcmpeqb ymm2, ymm2, ymm4
    vpcmpeqb ymm3, ymm3, ymm4
    vpmovmskb r12d, ymm0
    vpmovmskb r13d, ymm1
    vpmovmskb r14d, ymm2
    vpmovmskb ecx, ymm3
    mov edx, r12d
    or edx, r13d
    or edx, r14d
    or edx, ecx
    jz .next128
    test r12d, r12d
    jz .l1
    push rcx
.b0:
    bsf ecx, r12d
    test r10, r10
    jz .b0s
    cmp rax, r11
    jae .b0s
    lea edx, [ebx + ecx]
    mov [r10 + rax * 4], edx
.b0s:
    inc rax
    lea edx, [r12d - 1]
    and r12d, edx
    jnz .b0
    pop rcx
.l1:
    test r13d, r13d
    jz .l2
    push rcx
.b1:
    bsf ecx, r13d
    test r10, r10
    jz .b1s
    cmp rax, r11
    jae .b1s
    lea edx, [ebx + ecx + 32]
    mov [r10 + rax * 4], edx
.b1s:
    inc rax
    lea edx, [r13d - 1]
    and r13d, edx
    jnz .b1
    pop rcx
.l2:
    test r14d, r14d
    jz .l3
    push rcx
.b2:
    bsf ecx, r14d
    test r10, r10
    jz .b2s
    cmp rax, r11
    jae .b2s
    lea edx, [ebx + ecx + 64]
    mov [r10 + rax * 4], edx
.b2s:
    inc rax
    lea edx, [r14d - 1]
    and r14d, edx
    jnz .b2
    pop rcx
.l3:
    test ecx, ecx
    jz .next128
    mov r12d, ecx
.b3:
    bsf ecx, r12d
    test r10, r10
    jz .b3s
    cmp rax, r11
    jae .b3s
    lea edx, [ebx + ecx + 96]
    mov [r10 + rax * 4], edx
.b3s:
    inc rax
    lea edx, [r12d - 1]
    and r12d, edx
    jnz .b3
.next128:
    add rbx, 128
    jmp .loop128

.loop32:
    mov rcx, r9
    sub rcx, rbx
    cmp rcx, 32
    jb .tail
    vmovdqu ymm0, [r8 + rbx]
    vpcmpeqb ymm0, ymm0, ymm4
    vpmovmskb r12d, ymm0
    test r12d, r12d
    jz .next32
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
.next32:
    add rbx, 32
    jmp .loop32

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
    vzeroupper
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

find_span_avx2:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    vmovdqu [rsp], xmm6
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
    vmovd xmm0, eax
    vpbroadcastb ymm0, xmm0
    vmovd xmm1, edx
    vpbroadcastb ymm1, xmm1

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
    vmovd xmm2, eax
    vpbroadcastb ymm2, xmm2
    vmovd xmm3, edx
    vpbroadcastb ymm3, xmm3

    xor r10, r10
.loop32:
    lea rax, [r10 + 32]
    cmp rax, [rsp + 24]
    ja .tail
    vmovdqu ymm4, [r12 + r10]
    vpcmpeqb ymm5, ymm4, ymm1
    vpcmpeqb ymm4, ymm4, ymm0
    vpor ymm4, ymm4, ymm5
    lea rcx, [r10 + r9]
    vmovdqu ymm5, [r12 + rcx]
    vpcmpeqb ymm6, ymm5, ymm3
    vpcmpeqb ymm5, ymm5, ymm2
    vpor ymm5, ymm5, ymm6
    vpand ymm4, ymm4, ymm5
    vpmovmskb r11d, ymm4
    test r11d, r11d
    jz .next32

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

.next32:
    add r10, 32
    jmp .loop32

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
    vzeroupper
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
    vmovdqu xmm6, [rsp]
    vzeroupper
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

scan_flags_avx2:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 112
    vmovdqu [rsp + 0], xmm6
    vmovdqu [rsp + 16], xmm7
    vmovdqu [rsp + 32], xmm8
    vmovdqu [rsp + 48], xmm9
    vmovdqu [rsp + 64], xmm10
    vmovdqu [rsp + 80], xmm11
    mov r12, rdi
    mov r13, rsi
    xor r9d, r9d
    xor r10d, r10d
    xor r8d, r8d
    cmp r13, 4
    jb .pack

    mov eax, 0x20
    vmovd xmm6, eax
    vpbroadcastb ymm6, xmm6
    mov eax, 'e'
    vmovd xmm7, eax
    vpbroadcastb ymm7, xmm7
    mov eax, 'r'
    vmovd xmm8, eax
    vpbroadcastb ymm8, xmm8
    mov eax, 'w'
    vmovd xmm9, eax
    vpbroadcastb ymm9, xmm9
    mov eax, 'a'
    vmovd xmm10, eax
    vpbroadcastb ymm10, xmm10
    mov eax, 'f'
    vmovd xmm11, eax
    vpbroadcastb ymm11, xmm11

.loop32:
    lea rax, [r8 + 35]
    cmp rax, r13
    ja .tail
    vmovdqu ymm0, [r12 + r8]
    vpor ymm0, ymm0, ymm6
    vmovdqu ymm1, [r12 + r8 + 1]
    vpor ymm1, ymm1, ymm6
    vpcmpeqb ymm2, ymm0, ymm7
    vpcmpeqb ymm3, ymm1, ymm8
    vpand ymm2, ymm2, ymm3
    vpcmpeqb ymm4, ymm0, ymm9
    vpcmpeqb ymm5, ymm1, ymm10
    vpand ymm4, ymm4, ymm5
    vpor ymm2, ymm2, ymm4
    vpcmpeqb ymm4, ymm0, ymm11
    vpand ymm4, ymm4, ymm5
    vpor ymm2, ymm2, ymm4
    vpmovmskb ebx, ymm2
    test ebx, ebx
    jz .next32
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
.next32:
    add r8, 32
    jmp .loop32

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
    vmovdqu xmm6, [rsp + 0]
    vmovdqu xmm7, [rsp + 16]
    vmovdqu xmm8, [rsp + 32]
    vmovdqu xmm9, [rsp + 48]
    vmovdqu xmm10, [rsp + 64]
    vmovdqu xmm11, [rsp + 80]
    vzeroupper
    add rsp, 112
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
