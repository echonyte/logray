EXP_BUF_CAP = 65536

export_flush_buf:
    test r12, r12
    jz .ok
    mov rdi, rbx
    mov rsi, rbp
    mov rdx, r12
    call sys_write_handle
    xor r12, r12
    ret
.ok:
    xor eax, eax
    ret

export_append_bytes:
    push r13
    push r14
    mov r13, rdi
    mov r14, rsi
    lea rax, [r12 + r14]
    cmp rax, EXP_BUF_CAP
    jbe .copy
    call export_flush_buf
    cmp rax, -1
    je .fail
    cmp r14, EXP_BUF_CAP
    jbe .copy
    mov rdi, rbx
    mov rsi, r13
    mov rdx, r14
    call sys_write_handle
    jmp .done
.copy:
    lea rdi, [rbp + r12]
    mov rsi, r13
    mov rcx, r14
    rep movsb
    add r12, r14
    xor eax, eax
.done:
    pop r14
    pop r13
    ret
.fail:
    mov rax, -1
    pop r14
    pop r13
    ret

export_slice_to_path_u8:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 1024 + 48

    cmp dword [r15 + ctx.has_file], 0
    je .fail
    test rsi, rsi
    jz .fail

    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax

    mov rdi, EXP_BUF_CAP
    call sys_alloc
    test rax, rax
    jz .fail_close
    mov rbp, rax
    xor r12, r12

    cmp dword [r15 + ctx.query_active], 0
    je .raw_export

    mov qword [rsp + 1024], 0
    mov rax, [r15 + ctx.chunk_count]
    mov [rsp + 1032], rax
.flt_chunk:
    mov rcx, [rsp + 1024]
    cmp rcx, [rsp + 1032]
    jae .flush_ok

    shl rcx, 16
    add rcx, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    cmp qword [rsp + 1024], 0
    je .fc_read
    dec rcx
    inc rdx
.fc_read:
    mov [rsp + 1056], rcx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    call sys_pread
    cmp rax, 0
    jle .flush_ok

    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
    mov r10, r13
    add r10, CHUNK_SIZE
    cmp qword [rsp + 1024], 0
    je .fc_lim
    inc r10
.fc_lim:
    cmp r10, r14
    jbe .fc_lim_set
    mov r10, r14
.fc_lim_set:
    mov [rsp + 1040], r10

    cmp qword [rsp + 1024], 0
    je .fc_lines
    movzx eax, byte [r13]
    inc r13
    cmp al, 10
    je .fc_lines
.fc_skip:
    cmp r13, [rsp + 1040]
    jae .fc_next
    movzx eax, byte [r13]
    inc r13
    cmp al, 10
    jne .fc_skip

.fc_lines:
    cmp r13, [rsp + 1040]
    jae .fc_next
    mov r9, r13
.fc_nl:
    cmp r9, r14
    jae .fc_eol
    cmp byte [r9], 10
    je .fc_eol
    inc r9
    jmp .fc_nl
.fc_eol:
    cmp r9, r14
    jne .fc_short
    mov rax, r14
    sub rax, [r15 + ctx.ui_read_buf]
    add rax, [rsp + 1056]
    cmp rax, [r15 + ctx.file_size]
    jae .fc_short
    mov rsi, r13
    sub rsi, [r15 + ctx.ui_read_buf]
    add rsi, [rsp + 1056]
    push rsi
    mov rdi, [r15 + ctx.file_handle_ui]
    call filter_match_long_line
    pop rsi
    test eax, eax
    jz .fc_next
    mov r13, rsi
    xor r14d, r14d
.fc_long_rd:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov edx, 65536
    mov rcx, r13
    call sys_pread
    cmp rax, 0
    jle .fc_long_eof
    xor r9d, r9d
.fc_long_sc:
    cmp r9, rax
    jae .fc_long_all
    mov rcx, [r15 + ctx.ui_read_buf]
    cmp byte [rcx + r9], 10
    je .fc_long_hit
    inc r9
    jmp .fc_long_sc
.fc_long_all:
    test r14d, r14d
    jz .fc_la_cr
    push rax
    lea rdi, [exp_cr]
    mov esi, 1
    call export_append_bytes
    pop r9
    cmp rax, -1
    je .fail_free
    mov rax, r9
    xor r14d, r14d
.fc_la_cr:
    mov rsi, rax
    mov rcx, [r15 + ctx.ui_read_buf]
    cmp byte [rcx + rsi - 1], 13
    jne .fc_la_put
    dec rsi
    mov r14d, 1
.fc_la_put:
    add r13, rax
    test rsi, rsi
    jz .fc_long_rd
    mov rdi, rcx
    call export_append_bytes
    cmp rax, -1
    je .fail_free
    jmp .fc_long_rd
.fc_long_hit:
    test r14d, r14d
    jz .fc_lh_chk
    test r9, r9
    jz .fc_lh_emit
    push r9
    lea rdi, [exp_cr]
    mov esi, 1
    call export_append_bytes
    pop r9
    cmp rax, -1
    je .fail_free
    xor r14d, r14d
.fc_lh_chk:
    test r9, r9
    jz .fc_lh_emit
    mov rcx, [r15 + ctx.ui_read_buf]
    cmp byte [rcx + r9 - 1], 13
    jne .fc_lh_put
    dec r9
.fc_lh_put:
    test r9, r9
    jz .fc_lh_emit
    mov rdi, rcx
    mov rsi, r9
    call export_append_bytes
    cmp rax, -1
    je .fail_free
.fc_lh_emit:
    lea rdi, [exp_nl]
    mov esi, 1
    call export_append_bytes
    cmp rax, -1
    je .fail_free
    jmp .fc_next
.fc_long_eof:
    test r14d, r14d
    jz .fc_lh_emit
    lea rdi, [exp_cr]
    mov esi, 1
    call export_append_bytes
    cmp rax, -1
    je .fail_free
    jmp .fc_lh_emit
.fc_short:
    mov rsi, r9
    sub rsi, r13
    push r9
    push r13
    push r14
    mov rdi, r13
    test rsi, rsi
    jz .fc_no_cr
    cmp byte [r13 + rsi - 1], 13
    jne .fc_no_cr
    dec rsi
.fc_no_cr:
    mov [rsp + 1048 + 24], rsi
    call query_match_line
    mov rsi, [rsp + 1048 + 24]
    pop r14
    pop r13
    pop r9
    test eax, eax
    jz .fc_lnext
    push r9
    push r14
    mov rdi, r13
    call export_append_bytes
    cmp rax, -1
    je .fc_fail_pop
    lea rdi, [exp_nl]
    mov esi, 1
    call export_append_bytes
    cmp rax, -1
    je .fc_fail_pop
    pop r14
    pop r9
.fc_lnext:
    mov r13, r9
    cmp r13, r14
    jae .fc_next
    inc r13
    jmp .fc_lines
.fc_fail_pop:
    pop r14
    pop r9
    jmp .fail_free
.fc_next:
    inc qword [rsp + 1024]
    jmp .flt_chunk

.raw_export:
    mov r13, [r15 + ctx.data_start_offset]
.raw_loop:
    cmp r13, [r15 + ctx.file_size]
    jae .ok_free
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, rbp
    mov rdx, EXP_BUF_CAP
    mov rcx, r13
    call sys_pread
    cmp rax, 0
    jle .ok_free
    mov r14, rax
    mov rdi, rbx
    mov rsi, rbp
    mov rdx, r14
    call sys_write_handle
    cmp rax, -1
    je .fail_free
    add r13, r14
    jmp .raw_loop

.flush_ok:
    call export_flush_buf
    cmp rax, -1
    je .fail_free
.ok_free:
    mov rdi, rbp
    call sys_free
    mov rdi, rbx
    call sys_close
    xor eax, eax
    add rsp, 1024 + 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail_free:
    mov rdi, rbp
    call sys_free
.fail_close:
    mov rdi, rbx
    call sys_close
.fail:
    mov eax, -1
    add rsp, 1024 + 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

exp_nl db 10
exp_cr db 13
