logfmt_parse_fields:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    cmp r13, 65536
    jbe .len_ok
    mov r13, 65536
.len_ok:
    mov r14, rdx
    mov rbp, rcx
    xor eax, eax
    xor ebx, ebx

.skip_ws:
    cmp rax, rbp
    jae .done
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .ws_inc
    cmp cl, 9
    je .ws_inc
    jmp .read_key
.ws_inc:
    inc rbx
    jmp .skip_ws

.read_key:
    lea r8, [r12 + rbx]
    xor r9d, r9d
.rk_loop:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, '='
    je .rk_eq
    cmp cl, ' '
    je .skip_ws
    cmp cl, 9
    je .skip_ws
    inc rbx
    inc r9d
    jmp .rk_loop

.rk_eq:
    inc rbx
    test r9d, r9d
    jz .skip_bare
    cmp rbx, r13
    jae .empty_val
    movzx ecx, byte [r12 + rbx]
    cmp cl, '"'
    je .val_quoted
    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_STR
.vu_loop:
    cmp rbx, r13
    jae .store
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .store
    cmp cl, 9
    je .store
    inc rbx
    inc r11d
    jmp .vu_loop

.val_quoted:
    inc rbx
    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_STR
.vq_loop:
    cmp rbx, r13
    jae .store
    movzx ecx, byte [r12 + rbx]
    cmp cl, '\'
    jne .vq_no_esc
    lea rsi, [rbx + 1]
    cmp rsi, r13
    jae .store
    add rbx, 2
    add r11d, 2
    jmp .vq_loop
.vq_no_esc:
    cmp cl, '"'
    je .vq_end
    inc rbx
    inc r11d
    jmp .vq_loop
.vq_end:
    inc rbx
    jmp .store

.empty_val:
    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_STR

.store:
    mov rcx, rax
    shl rcx, 5
    mov [r14 + rcx + fld.kptr], r8
    mov [r14 + rcx + fld.vptr], r10
    mov [r14 + rcx + fld.klen], r9d
    mov [r14 + rcx + fld.vlen], r11d
    mov [r14 + rcx + fld.kind], edx
    mov dword [r14 + rcx + fld.pad], 0
    inc rax
    jmp .skip_ws

.skip_bare:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .skip_ws
    cmp cl, 9
    je .skip_ws
    inc rbx
    jmp .skip_bare

.done:
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
