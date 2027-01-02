file_parse_cmdline:
    push rbx
    push r12
    push r13
    call cli_parse_reset
    mov r12, [lin_argc]
    cmp r12, 2
    jb .done
    mov rbx, [lin_argv]
    mov r13d, 1
.arg:
    cmp r13, r12
    jae .done
    mov rdi, [rbx + r13 * 8]
    test rdi, rdi
    jz .next
    xor esi, esi
.len:
    cmp byte [rdi + rsi], 0
    je .parse
    inc esi
    jmp .len
.parse:
    call cli_parse_arg
.next:
    inc r13d
    jmp .arg
.done:
    xor eax, eax
    cmp dword [r15 + ctx.file_path_u8_len], 0
    setne al
    pop r13
    pop r12
    pop rbx
    ret

file_set_path_from_u8:
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
.trim_l:
    test r12, r12
    jz .empty
    movzx eax, byte [rbx]
    cmp al, ' '
    je .tl_inc
    cmp al, 9
    je .tl_inc
    cmp al, 13
    je .tl_inc
    cmp al, 10
    je .tl_inc
    jmp .trim_r
.tl_inc:
    inc rbx
    dec r12
    jmp .trim_l
.trim_r:
    test r12, r12
    jz .empty
    movzx eax, byte [rbx + r12 - 1]
    cmp al, ' '
    je .tr_dec
    cmp al, 9
    je .tr_dec
    cmp al, 13
    je .tr_dec
    cmp al, 10
    je .tr_dec
    jmp .strip_q
.tr_dec:
    dec r12
    jmp .trim_r
.strip_q:
    cmp r12, 2
    jb .copy
    movzx eax, byte [rbx]
    cmp al, '"'
    je .chk_end
    cmp al, 39
    jne .copy
.chk_end:
    cmp al, byte [rbx + r12 - 1]
    jne .copy
    inc rbx
    sub r12, 2
.copy:
    test r12, r12
    jz .empty
    cmp byte [rbx], '~'
    jne .copy_no_tilde
    cmp r12, 1
    je .exp_tilde
    cmp byte [rbx + 1], '/'
    jne .copy_no_tilde
.exp_tilde:
    sub rsp, 1024
    lea rdi, [lin_env_home]
    mov esi, lin_env_home_len
    call sys_env_get
    test rax, rax
    jz .exp_fail
    cmp byte [rax], 0
    je .exp_fail
    mov rsi, rax
    mov rdi, rsp
    mov edx, 500
    call sys_copy_cstr_lim
    mov ecx, eax
    dec r12
    inc rbx
    test r12, r12
    jz .exp_done
    mov rdx, 504
    sub rdx, rcx
    jbe .exp_done
    cmp rdx, r12
    jbe .exp_cp
    mov rdx, r12
.exp_cp:
    push rcx
    lea rdi, [rsp + 8 + rcx]
    mov rsi, rbx
    mov rcx, rdx
    rep movsb
    pop rcx
    add ecx, edx
.exp_done:
    mov rdi, [r15 + ctx.file_path_u8]
    mov rsi, rsp
    mov [r15 + ctx.file_path_u8_len], ecx
    rep movsb
    mov byte [rdi], 0
    add rsp, 1024
    mov eax, 1
    pop r12
    pop rbx
    ret
.exp_fail:
    add rsp, 1024
.copy_no_tilde:
    mov rcx, r12
    cmp rcx, 504
    jbe .copy_go
    mov rcx, 504
.cut:
    test rcx, rcx
    jz .empty
    movzx eax, byte [rbx + rcx]
    and eax, 0xC0
    cmp eax, 0x80
    jne .copy_go
    dec rcx
    jmp .cut
.copy_go:
    mov [r15 + ctx.file_path_u8_len], ecx
    mov rdi, [r15 + ctx.file_path_u8]
    mov rsi, rbx
    rep movsb
    mov byte [rdi], 0
    mov eax, 1
    pop r12
    pop rbx
    ret
.empty:
    xor eax, eax
    pop r12
    pop rbx
    ret

file_try_open_resolved:
    push rbx
    push r12
    push r13
    sub rsp, 1024
    mov rdi, [r15 + ctx.file_path_u8]
    call sys_open_ro_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .try_exe
    mov rbx, [r15 + ctx.file_path_u8]
    cmp byte [rbx], '/'
    je .ok
    push rax
    mov rdi, rsp
    add rdi, 8
    mov esi, 500
    mov eax, SYS_getcwd
    syscall
    cmp rax, 1
    jle .abs_done
    lea r12, [rsp + 8]
    mov ecx, eax
    dec ecx
    cmp ecx, 1
    jbe .abs_no_slash
    mov byte [r12 + rcx], '/'
    inc ecx
.abs_no_slash:
    xor r13d, r13d
.abs_app:
    cmp ecx, 504
    jae .abs_copy
    mov al, [rbx + r13]
    test al, al
    jz .abs_copy
    mov [r12 + rcx], al
    inc ecx
    inc r13d
    jmp .abs_app
.abs_copy:
    mov byte [r12 + rcx], 0
    mov [r15 + ctx.file_path_u8_len], ecx
    mov rdi, rbx
    mov rsi, r12
    inc ecx
    rep movsb
.abs_done:
    pop rax
    jmp .ok
.try_exe:
    mov rbx, [r15 + ctx.file_path_u8]
    cmp byte [rbx], 0
    je .fail
    cmp byte [rbx], '/'
    je .fail
    lea rdi, [lin_proc_exe]
    mov rsi, rsp
    mov edx, 500
    mov eax, SYS_readlink
    syscall
    cmp rax, 0
    jle .fail
    mov ecx, eax
.find_slash:
    test ecx, ecx
    jz .fail
    dec ecx
    cmp byte [rsp + rcx], '/'
    jne .find_slash
    lea r12d, [ecx + 1]
    xor r13d, r13d
.app:
    cmp r12d, 508
    jae .app_done
    mov al, [rbx + r13]
    test al, al
    jz .app_done
    mov [rsp + r12], al
    inc r12d
    inc r13d
    jmp .app
.app_done:
    mov byte [rsp + r12], 0
    mov rdi, rsp
    call sys_open_ro_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    push rax
    mov rdi, [r15 + ctx.file_path_u8]
    mov rsi, rsp
    add rsi, 8
    mov ecx, r12d
    mov [r15 + ctx.file_path_u8_len], ecx
    rep movsb
    mov byte [rdi], 0
    pop rax
.ok:
    add rsp, 1024
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    add rsp, 1024
    pop r13
    pop r12
    pop rbx
    ret

file_tab_complete:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 2048
    mov r12, [r15 + ctx.input_buf]
    mov r13d, [r15 + ctx.input_len]
    test r13d, r13d
    jz .done
    mov r8d, -1
    xor ecx, ecx
.scan_sep:
    cmp ecx, r13d
    jae .sep_done
    cmp byte [r12 + rcx], '/'
    jne .ss_next
    mov r8d, ecx
.ss_next:
    inc ecx
    jmp .scan_sep
.sep_done:
    mov rbp, r8
    cmp r8d, -1
    jne .has_dir
    mov byte [rsp], '.'
    mov byte [rsp + 1], 0
    mov r14, r12
    jmp .open_dir
.has_dir:
    mov rdi, rsp
    mov rsi, r12
    mov ecx, r8d
    test ecx, ecx
    jnz .dir_cp
    mov byte [rdi], '/'
    mov byte [rdi + 1], 0
    jmp .dir_pfx
.dir_cp:
    rep movsb
    mov byte [rdi], 0
.dir_pfx:
    lea r14, [r12 + r8 + 1]
.open_dir:
    mov rdi, rsp
    mov esi, O_RDONLY or O_DIRECTORY
    xor edx, edx
    mov eax, SYS_open
    syscall
    cmp rax, -4096
    ja .done
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .done
    mov rbx, rax
.gd_read:
    mov rdi, rbx
    lea rsi, [rsp + 512]
    mov edx, 1536
    mov eax, SYS_getdents64
    syscall
    cmp rax, 0
    jle .gd_close
    mov r10, rax
    xor r11, r11
.ent_loop:
    cmp r11, r10
    jae .gd_read
    lea r9, [rsp + 512 + r11]
    movzx edx, word [r9 + 16]
    test edx, edx
    jz .gd_close
    lea rsi, [r9 + 19]
    cmp byte [rsi], '.'
    jne .chk_pfx
    cmp byte [rsi + 1], 0
    je .ent_next
    cmp byte [rsi + 1], '.'
    jne .chk_pfx
    cmp byte [rsi + 2], 0
    je .ent_next
.chk_pfx:
    mov rcx, r12
    add rcx, r13
    sub rcx, r14
    xor eax, eax
.pfx_cmp:
    cmp rax, rcx
    jae .matched
    mov dl, [rsi + rax]
    cmp dl, [r14 + rax]
    jne .ent_next
    inc rax
    jmp .pfx_cmp
.matched:
    mov rdi, r12
    xor ecx, ecx
    cmp rbp, -1
    je .cp_name
    lea ecx, [ebp + 1]
    add rdi, rcx
.cp_name:
    xor eax, eax
.cn_loop:
    cmp ecx, 500
    jae .cn_done
    mov dl, [rsi + rax]
    test dl, dl
    jz .cn_done
    mov [rdi], dl
    inc rdi
    inc eax
    inc ecx
    jmp .cn_loop
.cn_done:
    cmp byte [r9 + 18], 4
    jne .set_len
    cmp ecx, 500
    jae .set_len
    mov byte [rdi], '/'
    inc ecx
.set_len:
    mov [r15 + ctx.input_len], ecx
    jmp .gd_close
.ent_next:
    movzx edx, word [r9 + 16]
    add r11, rdx
    jmp .ent_loop
.gd_close:
    mov rdi, rbx
    call sys_close
.done:
    add rsp, 2048
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

lin_proc_exe db '/proc/self/exe', 0
