pipe_spool_thread_entry:
    push rbx
    push rbp
    push rdi
    push rsi
    push r12
    push r13
    push r14
    push r15
    mov r15, rcx
    xor r12d, r12d
    mov r14, [r15 + ctx.pipe_handle]
    sub rsp, 8

    mov rdi, 65536
    call sys_alloc
    test rax, rax
    jz .eof
    mov r12, rax

.loop:
    cmp dword [r15 + ctx.quit], 0
    jne .free
    cmp dword [r15 + ctx.is_pipe], 0
    je .free
    mov rax, [r15 + ctx.spool_size]
    cmp rax, [r15 + ctx.max_spool]
    jb .read
    mov dword [r15 + ctx.pipe_limit_hit], 1
    mov rdi, r12
    mov rsi, 65536
    mov rdx, [r15 + ctx.pipe_cancel]
    call sys_read_stdin
    test eax, eax
    jz .eof
    jmp .loop

.read:
    mov rdi, r12
    mov rsi, 65536
    mov rdx, [r15 + ctx.pipe_cancel]
    call sys_read_stdin
    test eax, eax
    jz .eof
    cmp dword [r15 + ctx.quit], 0
    jne .free
    cmp dword [r15 + ctx.is_pipe], 0
    je .free
    mov r13d, eax
    xor ebx, ebx
.wr_loop:
    cmp ebx, r13d
    jae .wr_done
    mov rdi, r14
    lea rsi, [r12 + rbx]
    mov edx, r13d
    sub edx, ebx
    mov rcx, [r15 + ctx.spool_size]
    call sys_pwrite
    cmp rax, 0
    jle .eof
    add [r15 + ctx.spool_size], rax
    add rbx, rax
    jmp .wr_loop
.wr_done:
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .loop
    call sys_set_event
    jmp .loop

.eof:
    mov dword [r15 + ctx.pipe_eof], 1
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .free
    call sys_set_event
.free:
    test r14, r14
    jz .free_buf
    mov rdi, r14
    call sys_close
    xor r14d, r14d
.free_buf:
    test r12, r12
    jz .exit
    mov rdi, r12
    call sys_free
.exit:
    add rsp, 8
    xor eax, eax
    pop r15
    pop r14
    pop r13
    pop r12
    pop rsi
    pop rdi
    pop rbp
    pop rbx
    ret

pipe_spool_start:
    push rbx
    push r12
    push r13
    call sys_open_spool_file
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov [r15 + ctx.pipe_handle], rax

    mov dword [r15 + ctx.is_pipe], 1
    mov dword [r15 + ctx.pipe_eof], 0
    mov dword [r15 + ctx.pipe_limit_hit], 0
    mov qword [r15 + ctx.spool_size], 0
    mov dword [r15 + ctx.tail_active], 1
    mov dword [r15 + ctx.tail_paused], 0

    call file_open_current
    test eax, eax
    jnz .fail_close
    call sys_unlink_spool_file

    mov rdi, [r15 + ctx.file_path_u8]
    lea rsi, [str_stdin_lbl]
    mov ecx, str_stdin_lbl_len
    mov [r15 + ctx.file_path_u8_len], ecx
    rep movsb
    mov dword [r15 + ctx.file_syntax], SYN_AUTO

    call sys_create_event
    test rax, rax
    jz .fail_close_file
    mov [r15 + ctx.pipe_cancel], rax

    lea rdi, [pipe_spool_thread_entry]
    mov rsi, r15
    call sys_create_thread
    test rax, rax
    jz .fail_close_file
    mov [r15 + ctx.pipe_thread], rax
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

.fail_close_file:
    mov rdi, [r15 + ctx.pipe_cancel]
    test rdi, rdi
    jz .fcf_file
    call sys_close
    mov qword [r15 + ctx.pipe_cancel], 0
.fcf_file:
    call file_close_current
.fail_close:
    call sys_unlink_spool_file
    mov rdi, [r15 + ctx.pipe_handle]
    call sys_close
    mov qword [r15 + ctx.pipe_handle], 0
    mov dword [r15 + ctx.is_pipe], 0
.fail:
    mov eax, -1
    pop r13
    pop r12
    pop rbx
    ret

pipe_spool_stop:
    push rbx
    push r12
    sub rsp, 8
    mov dword [r15 + ctx.is_pipe], 0
    mov rdi, [r15 + ctx.pipe_cancel]
    test rdi, rdi
    jz .chk_thr
    call sys_set_event
.chk_thr:
    mov rbx, [r15 + ctx.pipe_thread]
    test rbx, rbx
    jz .close_h
    mov r12d, 32
.wait_loop:
    mov rdi, rbx
    call sys_cancel_thread_io
    mov rdi, rbx
    mov esi, 20
    call sys_wait_handle
    test eax, eax
    jz .joined
    dec r12d
    jnz .wait_loop
    jmp .timed_out
.joined:
    mov rdi, rbx
    call sys_close
    mov qword [r15 + ctx.pipe_thread], 0
    mov qword [r15 + ctx.pipe_handle], 0
    jmp .close_cancel
.close_h:
    xor eax, eax
    xchg [r15 + ctx.pipe_handle], rax
    test rax, rax
    jz .close_cancel
    mov rdi, rax
    call sys_close
.close_cancel:
    xor eax, eax
    xchg [r15 + ctx.pipe_cancel], rax
    test rax, rax
    jz .done
    mov rdi, rax
    call sys_close
.done:
    add rsp, 8
    pop r12
    pop rbx
    ret
.timed_out:
    mov qword [r15 + ctx.pipe_thread], 0
    mov qword [r15 + ctx.pipe_handle], 0
    add rsp, 8
    pop r12
    pop rbx
    ret

str_stdin_lbl   db 'STDIN'
str_stdin_lbl_len = $ - str_stdin_lbl
