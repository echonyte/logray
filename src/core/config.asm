config_load:
    push rbx
    push r12
    push r13
    sub rsp, 1024 + 8
    mov dword [r15 + ctx.recent_count], 0
    cmp qword [r15 + ctx.recent_buf], 0
    je .done

    call sys_config_open_ro
    cmp rax, INVALID_HANDLE_VALUE
    je .done
    mov rbx, rax

    mov rdi, rbx
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, 4096
    xor ecx, ecx
    call sys_pread
    mov r12, rax
    mov rdi, rbx
    call sys_close
    cmp r12, 0
    jle .done

    mov rbx, [r15 + ctx.ui_read_buf]
    lea r13, [rbx + r12]
.line_loop:
    cmp dword [r15 + ctx.recent_count], RECENT_MAX
    jae .done
    cmp rbx, r13
    jae .done
    mov rsi, rbx
.find_nl:
    cmp rsi, r13
    jae .eol
    cmp byte [rsi], 10
    je .eol
    inc rsi
    jmp .find_nl
.eol:
    mov rcx, rsi
    sub rcx, rbx
    test rcx, rcx
    jz .next
    cmp byte [rbx + rcx - 1], 13
    jne .copy_ok
    dec rcx
    jz .next
.copy_ok:
    cmp rcx, RECENT_STRIDE - 1
    jbe .len_ok
    mov rcx, RECENT_STRIDE - 1
.len_ok:
    mov eax, [r15 + ctx.recent_count]
    mov [r15 + ctx.recent_lens + rax * 4], ecx
    imul eax, RECENT_STRIDE
    mov rdi, [r15 + ctx.recent_buf]
    add rdi, rax
    push rsi
    mov rsi, rbx
    rep movsb
    pop rsi
    inc dword [r15 + ctx.recent_count]
.next:
    mov rbx, rsi
    cmp rbx, r13
    jae .done
    inc rbx
    jmp .line_loop

.done:
    add rsp, 1024 + 8
    pop r13
    pop r12
    pop rbx
    ret

config_add_recent_mem:
    push rbx
    push rbp
    push r12
    push r13
    push r14

    cmp qword [r15 + ctx.recent_buf], 0
    je .done_mem
    test rsi, rsi
    jz .done_mem
    cmp rsi, RECENT_STRIDE - 1
    jbe .len_ok
    mov rsi, RECENT_STRIDE - 1
.len_ok:
    mov r12, rdi
    mov r13d, esi

    mov ebx, -1
    xor ebp, ebp
.find_dup:
    cmp ebp, [r15 + ctx.recent_count]
    jae .shift
    mov eax, [r15 + ctx.recent_lens + rbp * 4]
    cmp eax, r13d
    jne .fd_next
    mov eax, ebp
    imul eax, RECENT_STRIDE
    mov rdi, [r15 + ctx.recent_buf]
    add rdi, rax
    mov rsi, r12
    mov ecx, r13d
    repe cmpsb
    jne .fd_next
    mov ebx, ebp
    jmp .shift
.fd_next:
    inc ebp
    jmp .find_dup

.shift:
    cmp ebx, 0
    je .done_mem
    mov ebp, [r15 + ctx.recent_count]
    cmp ebx, -1
    jne .sh_from_dup
    cmp ebp, RECENT_MAX
    jb .sh_inc
    mov ebp, RECENT_MAX - 1
    jmp .sh_loop
.sh_inc:
    inc dword [r15 + ctx.recent_count]
    jmp .sh_loop
.sh_from_dup:
    mov ebp, ebx
.sh_loop:
    test ebp, ebp
    jz .insert
    lea eax, [ebp - 1]
    mov ecx, [r15 + ctx.recent_lens + rax * 4]
    mov [r15 + ctx.recent_lens + rbp * 4], ecx
    imul eax, RECENT_STRIDE
    mov rsi, [r15 + ctx.recent_buf]
    add rsi, rax
    mov edx, ebp
    imul edx, RECENT_STRIDE
    mov rdi, [r15 + ctx.recent_buf]
    add rdi, rdx
    mov ecx, RECENT_STRIDE
    rep movsb
    dec ebp
    jmp .sh_loop

.insert:
    mov [r15 + ctx.recent_lens], r13d
    mov rdi, [r15 + ctx.recent_buf]
    mov rsi, r12
    mov ecx, r13d
    rep movsb
.done_mem:
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

config_record_recent:
    push rbp
    push r14
    sub rsp, 1024 + 8
    call config_add_recent_mem
    cmp qword [r15 + ctx.recent_buf], 0
    je .done

    call sys_config_open_create
    cmp rax, INVALID_HANDLE_VALUE
    je .done
    mov r14, rax
    xor ebp, ebp
.w_loop:
    cmp ebp, [r15 + ctx.recent_count]
    jae .w_close
    mov eax, ebp
    imul eax, RECENT_STRIDE
    mov rsi, [r15 + ctx.recent_buf]
    add rsi, rax
    mov edx, [r15 + ctx.recent_lens + rbp * 4]
    mov rdi, r14
    call sys_write_handle
    mov rdi, r14
    lea rsi, [cfg_nl]
    mov edx, 1
    call sys_write_handle
    inc ebp
    jmp .w_loop
.w_close:
    mov rdi, r14
    call sys_close
.done:
    add rsp, 1024 + 8
    pop r14
    pop rbp
    ret

cfg_nl            db 10
