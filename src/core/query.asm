query_parse:
    push rbx
    push r12
    push r13
    push r14
    mov dword [r15 + ctx.pos_count], 0
    mov dword [r15 + ctx.neg_count], 0
    mov dword [r15 + ctx.query_active], 0

    mov rsi, [r15 + ctx.query_buf]
    test rsi, rsi
    jz .chk_lvl
    mov ecx, [r15 + ctx.query_len]
    xor ebx, ebx

.skip_ws:
    cmp ebx, ecx
    jae .chk_lvl
    movzx eax, byte [rsi + rbx]
    cmp al, ' '
    je .ws_inc
    cmp al, 9
    je .ws_inc
    jmp .term_start
.ws_inc:
    inc ebx
    jmp .skip_ws

.term_start:
    xor r12d, r12d
    movzx eax, byte [rsi + rbx]
    cmp al, '-'
    jne .no_neg
    lea r13d, [rbx + 1]
    cmp r13d, ecx
    jae .no_neg
    movzx eax, byte [rsi + r13]
    cmp al, ' '
    je .no_neg
    cmp al, 9
    je .no_neg
    mov r12d, 1
    inc ebx
.no_neg:
    movzx eax, byte [rsi + rbx]
    cmp al, '"'
    je .quoted
    lea r13, [rsi + rbx]
    xor r14d, r14d
    xor r8d, r8d
.bare_loop:
    cmp ebx, ecx
    jae .store
    movzx eax, byte [rsi + rbx]
    test r8d, r8d
    jnz .bare_inq
    cmp al, '"'
    jne .bare_chk_ws
    test r14d, r14d
    jz .bare_chk_ws
    cmp byte [rsi + rbx - 1], '='
    jne .bare_chk_ws
    mov r8d, 1
    inc ebx
    inc r14d
    jmp .bare_loop
.bare_chk_ws:
    cmp al, ' '
    je .store
    cmp al, 9
    je .store
    inc ebx
    inc r14d
    jmp .bare_loop
.bare_inq:
    inc ebx
    inc r14d
    cmp al, '"'
    jne .bare_loop
    xor r8d, r8d
    jmp .bare_loop

.quoted:
    inc ebx
    lea r13, [rsi + rbx]
    xor r14d, r14d
.q_loop:
    cmp ebx, ecx
    jae .store
    movzx eax, byte [rsi + rbx]
    cmp al, '"'
    je .q_end
    inc ebx
    inc r14d
    jmp .q_loop
.q_end:
    inc ebx

.store:
    test r14d, r14d
    jz .skip_ws
    test r12d, r12d
    jnz .store_neg
    mov eax, [r15 + ctx.pos_count]
    cmp eax, MAX_QUERY_TERMS
    jae .skip_ws
    lea rdx, [r15 + ctx.pos_terms]
    mov r8d, eax
    shl r8d, 4
    mov qword [rdx + r8 + qt.ptr], r13
    mov dword [rdx + r8 + qt.len], r14d
    inc eax
    mov [r15 + ctx.pos_count], eax
    jmp .skip_ws

.store_neg:
    mov eax, [r15 + ctx.neg_count]
    cmp eax, MAX_QUERY_TERMS
    jae .skip_ws
    lea rdx, [r15 + ctx.neg_terms]
    mov r8d, eax
    shl r8d, 4
    mov qword [rdx + r8 + qt.ptr], r13
    mov dword [rdx + r8 + qt.len], r14d
    inc eax
    mov [r15 + ctx.neg_count], eax
    jmp .skip_ws

.chk_lvl:
    cmp dword [r15 + ctx.pos_count], 0
    jne .active
    cmp dword [r15 + ctx.neg_count], 0
    jne .active
    cmp dword [r15 + ctx.lvl_filter], 0
    jne .active
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.active:
    mov dword [r15 + ctx.query_active], 1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

query_find_span:
    test rcx, rcx
    jz .zero
    cmp rcx, rsi
    ja .none
    mov rax, rsi
    sub rax, rcx
    inc rax
    cmp rax, 16
    jb query_find_span_scalar
    mov r10, [fn_find_span]
    test r10, r10
    jz query_find_span_scalar
    jmp r10
.zero:
    xor eax, eax
    ret
.none:
    mov rax, -1
    ret

query_find_span_scalar:
    test rcx, rcx
    jz .zero
    cmp rcx, rsi
    ja .none
    push rbx
    push r12
    mov r9, rsi
    sub r9, rcx
    inc r9
    xor r10, r10
.outer:
    cmp r10, r9
    jae .none_pop
    xor r11, r11
.inner:
    cmp r11, rcx
    jae .found_pop
    lea rax, [r10 + r11]
    movzx ebx, byte [rdi + rax]
    movzx r12d, byte [rdx + r11]
    test r8d, r8d
    jnz .cmp_ch
    cmp bl, 'A'
    jb .f1
    cmp bl, 'Z'
    ja .f1
    add bl, 32
.f1:
    cmp r12b, 'A'
    jb .cmp_ch
    cmp r12b, 'Z'
    ja .cmp_ch
    add r12b, 32
.cmp_ch:
    cmp bl, r12b
    jne .next
    inc r11
    jmp .inner
.next:
    inc r10
    jmp .outer
.found_pop:
    mov rax, r10
    pop r12
    pop rbx
    ret
.none_pop:
    mov rax, -1
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    ret
.none:
    mov rax, -1
    ret

query_contains:
    call query_find_span
    cmp rax, -1
    je .no
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

query_eq_bytes:
    cmp rsi, rcx
    jne .no
    test rsi, rsi
    jz .yes
    push rbx
    push r12
    xor r9, r9
.loop:
    cmp r9, rsi
    jae .yes_pop
    movzx ebx, byte [rdi + r9]
    movzx r12d, byte [rdx + r9]
    test r8d, r8d
    jnz .cmp_b
    cmp bl, 'A'
    jb .f1
    cmp bl, 'Z'
    ja .f1
    add bl, 32
.f1:
    cmp r12b, 'A'
    jb .cmp_b
    cmp r12b, 'Z'
    ja .cmp_b
    add r12b, 32
.cmp_b:
    cmp bl, r12b
    jne .no_pop
    inc r9
    jmp .loop
.yes_pop:
    mov eax, 1
    pop r12
    pop rbx
    ret
.no_pop:
    xor eax, eax
    pop r12
    pop rbx
    ret
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

query_term_find_eq:
    xor rax, rax
.loop:
    cmp rax, rsi
    jae .none
    movzx edx, byte [rdi + rax]
    cmp dl, '='
    je .found
    cmp dl, 'a'
    jb .chk_u
    cmp dl, 'z'
    jbe .ok_ch
.chk_u:
    cmp dl, 'A'
    jb .chk_d
    cmp dl, 'Z'
    jbe .ok_ch
.chk_d:
    cmp dl, '0'
    jb .chk_s
    cmp dl, '9'
    jbe .ok_ch
.chk_s:
    cmp dl, '_'
    je .ok_ch
    cmp dl, '-'
    je .ok_ch
    cmp dl, '.'
    je .ok_ch
    jmp .none
.ok_ch:
    inc rax
    jmp .loop
.found:
    test rax, rax
    jz .none
    lea rcx, [rax + 1]
    cmp rcx, rsi
    jae .none
    ret
.none:
    mov rax, -1
    ret

query_is_word_ch:
    cmp al, '0'
    jb .no
    cmp al, '9'
    jbe .yes
    cmp al, 'A'
    jb .no
    cmp al, 'Z'
    jbe .yes
    cmp al, '_'
    je .yes
    cmp al, 'a'
    jb .no
    cmp al, 'z'
    jbe .yes
.no:
    xor eax, eax
    ret
.yes:
    mov eax, 1
    ret

query_classify_lvl:
    push rbx
    push r12
    push r13
    xor r12d, r12d
    mov r13, rsi
    cmp r13, 2048
    jbe .len_ok
    mov r13, 2048
.len_ok:
    cmp r13, 4
    jb .done
    xor r8, r8
.loop:
    lea rax, [r8 + 4]
    cmp rax, r13
    ja .done
    mov ecx, [rdi + r8]
    or ecx, 0x20202020
    cmp ecx, 'erro'
    je .try_err
    cmp ecx, 'fata'
    je .try_fat
    cmp ecx, 'warn'
    je .try_wrn
    cmp ecx, 'info'
    je .try_inf
    cmp ecx, 'debu'
    je .try_dbg
.next:
    inc r8
    jmp .loop

.try_err:
    test r8, r8
    jz .te_ok
    movzx eax, byte [rdi + r8 - 1]
    call query_is_word_ch
    test eax, eax
    jnz .next
.te_ok:
    lea rax, [r8 + 5]
    cmp rax, r13
    ja .next
    movzx eax, byte [rdi + r8 + 4]
    or al, 0x20
    cmp al, 'r'
    jne .next
    lea rax, [r8 + 5]
    cmp rax, r13
    jae .ret_err
    movzx eax, byte [rdi + r8 + 5]
    call query_is_word_ch
    test eax, eax
    jnz .next
.ret_err:
    mov eax, 4
    pop r13
    pop r12
    pop rbx
    ret

.try_fat:
    test r8, r8
    jz .tf_ok
    movzx eax, byte [rdi + r8 - 1]
    call query_is_word_ch
    test eax, eax
    jnz .next
.tf_ok:
    lea rax, [r8 + 5]
    cmp rax, r13
    ja .next
    movzx eax, byte [rdi + r8 + 4]
    or al, 0x20
    cmp al, 'l'
    jne .next
    lea rax, [r8 + 5]
    cmp rax, r13
    jae .ret_err
    movzx eax, byte [rdi + r8 + 5]
    call query_is_word_ch
    test eax, eax
    jnz .next
    jmp .ret_err

.try_wrn:
    test r8, r8
    jz .tw_ok
    movzx eax, byte [rdi + r8 - 1]
    call query_is_word_ch
    test eax, eax
    jnz .next
.tw_ok:
    lea rax, [r8 + 4]
    cmp rax, r13
    jae .mark_wrn
    movzx eax, byte [rdi + r8 + 4]
    call query_is_word_ch
    test eax, eax
    jz .mark_wrn
    lea rax, [r8 + 7]
    cmp rax, r13
    ja .next
    movzx eax, byte [rdi + r8 + 4]
    or al, 0x20
    cmp al, 'i'
    jne .next
    movzx eax, byte [rdi + r8 + 5]
    or al, 0x20
    cmp al, 'n'
    jne .next
    movzx eax, byte [rdi + r8 + 6]
    or al, 0x20
    cmp al, 'g'
    jne .next
    lea rax, [r8 + 7]
    cmp rax, r13
    jae .mark_wrn
    movzx eax, byte [rdi + r8 + 7]
    call query_is_word_ch
    test eax, eax
    jnz .next
.mark_wrn:
    cmp r12d, 3
    jge .next
    mov r12d, 3
    jmp .next

.try_inf:
    test r8, r8
    jz .ti_ok
    movzx eax, byte [rdi + r8 - 1]
    call query_is_word_ch
    test eax, eax
    jnz .next
.ti_ok:
    lea rax, [r8 + 4]
    cmp rax, r13
    jae .mark_inf
    movzx eax, byte [rdi + r8 + 4]
    call query_is_word_ch
    test eax, eax
    jnz .next
.mark_inf:
    cmp r12d, 2
    jge .next
    mov r12d, 2
    jmp .next

.try_dbg:
    test r8, r8
    jz .td_ok
    movzx eax, byte [rdi + r8 - 1]
    call query_is_word_ch
    test eax, eax
    jnz .next
.td_ok:
    lea rax, [r8 + 5]
    cmp rax, r13
    ja .next
    movzx eax, byte [rdi + r8 + 4]
    or al, 0x20
    cmp al, 'g'
    jne .next
    lea rax, [r8 + 5]
    cmp rax, r13
    jae .mark_dbg
    movzx eax, byte [rdi + r8 + 5]
    call query_is_word_ch
    test eax, eax
    jnz .next
.mark_dbg:
    cmp r12d, 1
    jge .next
    mov r12d, 1
    jmp .next

.done:
    mov eax, r12d
    pop r13
    pop r12
    pop rbx
    ret

query_line_lvl_bit:
    call query_classify_lvl
    cmp eax, 4
    je .b_err
    cmp eax, 3
    je .b_warn
    cmp eax, 2
    je .b_info
    xor eax, eax
    ret
.b_err:
    mov eax, LVL_BIT_ERR
    ret
.b_warn:
    mov eax, LVL_BIT_WARN
    ret
.b_info:
    mov eax, LVL_BIT_INFO
    ret

query_match_term:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rbx, rcx
    mov rbp, r8

    mov rdi, r14
    mov rsi, rbx
    call query_term_find_eq
    cmp rax, -1
    je .plain

    mov r10, rax
    sub rsp, 1024 + 16
    mov [rsp + 1024], r10
    push r12
    push r13
    push r14
    push rbx
    mov rdi, r12
    mov rsi, r13
    lea rdx, [rsp + 32]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    pop rbx
    pop r14
    pop r13
    pop r12
    test eax, eax
    jz .kv_fallback
    mov r10, [rsp + 1024]
    mov r11d, eax
    xor ecx, ecx
.kv_loop:
    cmp ecx, r11d
    jae .kv_no
    push rcx
    push r10
    push r11
    mov r9, rcx
    shl r9, 5
    mov rdi, qword [rsp + 24 + r9 + fld.kptr]
    mov esi, dword [rsp + 24 + r9 + fld.klen]
    mov rdx, r14
    mov rcx, r10
    mov r8d, [r15 + ctx.case_sensitive]
    call query_eq_bytes
    test eax, eax
    jz .kv_next
    mov rcx, [rsp + 16]
    mov r10, [rsp + 8]
    mov r9, rcx
    shl r9, 5
    mov rdi, qword [rsp + 24 + r9 + fld.vptr]
    mov esi, dword [rsp + 24 + r9 + fld.vlen]
    lea rdx, [r14 + r10 + 1]
    mov rcx, rbx
    sub rcx, r10
    dec rcx
    cmp rcx, 2
    jb .kv_cmp_v
    cmp byte [rdx], '"'
    jne .kv_cmp_v
    cmp byte [rdx + rcx - 1], '"'
    jne .kv_cmp_v
    inc rdx
    sub rcx, 2
.kv_cmp_v:
    mov r8d, [r15 + ctx.case_sensitive]
    call query_contains
    test eax, eax
    jnz .kv_yes
.kv_next:
    pop r11
    pop r10
    pop rcx
    inc ecx
    jmp .kv_loop
.kv_yes:
    pop r11
    pop r10
    pop rcx
    add rsp, 1024 + 16
    mov eax, 1
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.kv_no:
    add rsp, 1024 + 16
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.kv_fallback:
    add rsp, 1024 + 16
.plain:
    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    mov rcx, rbx
    mov r8d, [r15 + ctx.case_sensitive]
    call query_contains
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

query_match_line:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi

    mov eax, [r15 + ctx.lvl_filter]
    test eax, eax
    jz .chk_pos
    mov rdi, r12
    mov rsi, r13
    call query_line_lvl_bit
    test eax, [r15 + ctx.lvl_filter]
    jz .no

.chk_pos:
    xor ebx, ebx
    mov r14d, [r15 + ctx.pos_count]
.pos_loop:
    cmp ebx, r14d
    jae .chk_neg
    lea rax, [r15 + ctx.pos_terms]
    mov ecx, ebx
    shl ecx, 4
    mov rdx, qword [rax + rcx + qt.ptr]
    mov ecx, dword [rax + rcx + qt.len]
    mov rdi, r12
    mov rsi, r13
    call query_match_term
    test eax, eax
    jz .no
    inc ebx
    jmp .pos_loop

.chk_neg:
    xor ebx, ebx
    mov r14d, [r15 + ctx.neg_count]
.neg_loop:
    cmp ebx, r14d
    jae .yes
    lea rax, [r15 + ctx.neg_terms]
    mov ecx, ebx
    shl ecx, 4
    mov rdx, qword [rax + rcx + qt.ptr]
    mov ecx, dword [rax + rcx + qt.len]
    mov rdi, r12
    mov rsi, r13
    call query_match_term
    test eax, eax
    jnz .no
    inc ebx
    jmp .neg_loop

.yes:
    mov eax, 1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.no:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
