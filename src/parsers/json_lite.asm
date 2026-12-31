json_parse_fields:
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

.skip_open_ws:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .sow_inc
    cmp cl, 9
    je .sow_inc
    cmp cl, '{'
    jne .done
    inc rbx
    jmp .field_loop
.sow_inc:
    inc rbx
    jmp .skip_open_ws

.field_loop:
    cmp rax, rbp
    jae .done
.skip_ws1:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .sw1_inc
    cmp cl, 9
    je .sw1_inc
    cmp cl, ','
    je .sw1_inc
    cmp cl, '}'
    je .done
    cmp cl, '"'
    jne .done
    inc rbx
    jmp .read_key
.sw1_inc:
    inc rbx
    jmp .skip_ws1

.read_key:
    lea r8, [r12 + rbx]
    xor r9d, r9d
.rk_loop:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, '\'
    jne .rk_no_esc
    lea rsi, [rbx + 1]
    cmp rsi, r13
    jae .done
    add rbx, 2
    add r9d, 2
    jmp .rk_loop
.rk_no_esc:
    cmp cl, '"'
    je .rk_end
    inc rbx
    inc r9d
    jmp .rk_loop
.rk_end:
    inc rbx

.skip_colon:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .sc_inc
    cmp cl, 9
    je .sc_inc
    cmp cl, ':'
    jne .done
    inc rbx
    jmp .skip_vws
.sc_inc:
    inc rbx
    jmp .skip_colon

.skip_vws:
    cmp rbx, r13
    jae .done
    movzx ecx, byte [r12 + rbx]
    cmp cl, ' '
    je .sv_inc
    cmp cl, 9
    je .sv_inc
    jmp .read_val
.sv_inc:
    inc rbx
    jmp .skip_vws

.read_val:
    cmp cl, '"'
    je .val_str
    cmp cl, '{'
    je .val_nested
    cmp cl, '['
    je .val_nested

    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_NUM
    cmp cl, '-'
    je .vp_loop
    cmp cl, '0'
    jb .vp_bool
    cmp cl, '9'
    jbe .vp_loop
.vp_bool:
    mov edx, FLD_BOOL
.vp_loop:
    cmp rbx, r13
    jae .store
    movzx ecx, byte [r12 + rbx]
    cmp cl, ','
    je .store
    cmp cl, '}'
    je .store
    cmp cl, ' '
    je .store
    cmp cl, 9
    je .store
    inc rbx
    inc r11d
    jmp .vp_loop

.val_str:
    inc rbx
    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_STR
.vs_loop:
    cmp rbx, r13
    jae .store
    movzx ecx, byte [r12 + rbx]
    cmp cl, '\'
    jne .vs_no_esc
    lea rsi, [rbx + 1]
    cmp rsi, r13
    jae .store
    add rbx, 2
    add r11d, 2
    jmp .vs_loop
.vs_no_esc:
    cmp cl, '"'
    je .vs_end
    inc rbx
    inc r11d
    jmp .vs_loop
.vs_end:
    inc rbx
    jmp .store

.val_nested:
    lea r10, [r12 + rbx]
    xor r11d, r11d
    mov edx, FLD_STR
    mov esi, 1
    xor edi, edi
    inc rbx
    inc r11d
.vn_loop:
    cmp rbx, r13
    jae .store
    movzx ecx, byte [r12 + rbx]
    inc rbx
    inc r11d
    test edi, edi
    jz .vn_out
    cmp cl, '\'
    jne .vn_in_q
    cmp rbx, r13
    jae .store
    inc rbx
    inc r11d
    jmp .vn_loop
.vn_in_q:
    cmp cl, '"'
    jne .vn_loop
    xor edi, edi
    jmp .vn_loop
.vn_out:
    cmp cl, '"'
    je .vn_enter_q
    cmp cl, '{'
    je .vn_inc
    cmp cl, '['
    je .vn_inc
    cmp cl, '}'
    je .vn_dec
    cmp cl, ']'
    je .vn_dec
    jmp .vn_loop
.vn_enter_q:
    mov edi, 1
    jmp .vn_loop
.vn_inc:
    inc esi
    jmp .vn_loop
.vn_dec:
    dec esi
    jnz .vn_loop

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
    jmp .field_loop

.done:
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
