file_parse_cmdline:
    push rbx
    push r12
    push r13
    push r14
    win_enter 0
    call [imp_GetCommandLineW]
    test rax, rax
    jz .none
    mov rsi, rax

.skip_lead:
    movzx eax, word [rsi]
    cmp ax, ' '
    je .sl_inc
    cmp ax, 9
    je .sl_inc
    jmp .skip_arg0
.sl_inc:
    add rsi, 2
    jmp .skip_lead

.skip_arg0:
    movzx eax, word [rsi]
    test ax, ax
    jz .none
    cmp ax, '"'
    je .skip_q0
.skip_u0:
    movzx eax, word [rsi]
    test ax, ax
    jz .none
    cmp ax, ' '
    je .skip_ws
    cmp ax, 9
    je .skip_ws
    add rsi, 2
    jmp .skip_u0
.skip_q0:
    add rsi, 2
.skip_q0_loop:
    movzx eax, word [rsi]
    test ax, ax
    jz .none
    add rsi, 2
    cmp ax, '"'
    jne .skip_q0_loop

.skip_ws:
    movzx eax, word [rsi]
    test ax, ax
    jz .none
    cmp ax, ' '
    je .ws_inc
    cmp ax, 9
    je .ws_inc
    jmp .copy_arg
.ws_inc:
    add rsi, 2
    jmp .skip_ws

.copy_arg:
    mov rbx, [r15 + ctx.file_path_w]
    xor r12d, r12d
    movzx eax, word [rsi]
    cmp ax, '"'
    je .copy_quoted
    cmp ax, 39
    je .copy_quoted
.copy_unquoted:
    movzx eax, word [rsi]
    test ax, ax
    jz .trim_tail
    cmp r12d, 500
    jae .trim_tail
    mov [rbx + r12 * 2], ax
    inc r12d
    add rsi, 2
    jmp .copy_unquoted

.trim_tail:
    test r12d, r12d
    jz .none
    movzx eax, word [rbx + r12 * 2 - 2]
    cmp ax, ' '
    je .tt_dec
    cmp ax, 9
    je .tt_dec
    jmp .arg_done
.tt_dec:
    dec r12d
    jmp .trim_tail

.copy_quoted:
    mov r14d, eax
    add rsi, 2
.copy_q:
    movzx eax, word [rsi]
    test ax, ax
    jz .arg_done
    cmp eax, r14d
    je .arg_done
    cmp r12d, 500
    jae .arg_done
    mov [rbx + r12 * 2], ax
    inc r12d
    add rsi, 2
    jmp .copy_q

.arg_done:
    test r12d, r12d
    jz .none
    mov word [rbx + r12 * 2], 0

    mov rdi, [r15 + ctx.file_path_u8]
    xor r13d, r13d
    xor ecx, ecx
.u8_loop:
    cmp ecx, r12d
    jae .u8_done
    cmp r13d, 500
    jae .u8_done
    movzx eax, word [rbx + rcx * 2]
    inc ecx
    cmp eax, 0x80
    jb .u8_1
    cmp eax, 0x800
    jb .u8_2
    cmp eax, 0xD800
    jb .u8_3
    cmp eax, 0xDC00
    jae .u8_3
    cmp ecx, r12d
    jae .u8_3
    movzx edx, word [rbx + rcx * 2]
    cmp edx, 0xDC00
    jb .u8_3
    cmp edx, 0xE000
    jae .u8_3
    inc ecx
    cmp r13d, 496
    ja .u8_done
    sub eax, 0xD800
    shl eax, 10
    sub edx, 0xDC00
    or eax, edx
    add eax, 0x10000
    mov edx, eax
    shr edx, 18
    or edx, 0xF0
    mov [rdi + r13], dl
    mov edx, eax
    shr edx, 12
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 1], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 2], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 3], al
    add r13d, 4
    jmp .u8_loop
.u8_3:
    cmp r13d, 498
    jae .u8_done
    mov edx, eax
    shr edx, 12
    or edx, 0xE0
    mov [rdi + r13], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 1], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 2], al
    add r13d, 3
    jmp .u8_loop
.u8_1:
    mov [rdi + r13], al
    inc r13d
    jmp .u8_loop
.u8_2:
    cmp r13d, 499
    jae .u8_done
    mov edx, eax
    shr edx, 6
    or edx, 0xC0
    mov [rdi + r13], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 1], al
    add r13d, 2
    jmp .u8_loop
.u8_done:
    mov [r15 + ctx.file_path_u8_len], r13d
    mov eax, 1
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.none:
    xor eax, eax
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

file_set_path_from_u8:
    push rbx
    push r12
    push r13
    push r14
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
    jmp .strip_ps
.tr_dec:
    dec r12
    jmp .trim_r

.strip_ps:
    cmp r12, 2
    jb .strip_q
    cmp byte [rbx], '&'
    jne .strip_q
    cmp byte [rbx + 1], ' '
    jne .strip_q
    add rbx, 2
    sub r12, 2
.ps_ws:
    test r12, r12
    jz .empty
    cmp byte [rbx], ' '
    jne .strip_q
    inc rbx
    dec r12
    jmp .ps_ws

.strip_q:
    cmp r12, 2
    jb .copy
    movzx eax, byte [rbx]
    cmp al, '"'
    je .chk_end_q
    cmp al, 39
    jne .copy
.chk_end_q:
    cmp al, byte [rbx + r12 - 1]
    jne .copy
    inc rbx
    sub r12, 2

.copy:
    test r12, r12
    jz .empty
    mov rdi, [r15 + ctx.file_path_u8]
    mov rcx, r12
    cmp rcx, 504
    jbe .u8_ok
    mov rcx, 504
.cut_utf8:
    test rcx, rcx
    jz .u8_ok
    movzx eax, byte [rbx + rcx]
    and eax, 0xC0
    cmp eax, 0x80
    jne .u8_ok
    dec rcx
    jmp .cut_utf8
.u8_ok:
    mov [r15 + ctx.file_path_u8_len], ecx
    mov rsi, rbx
    rep movsb

    mov rdi, rbx
    mov rsi, r12
    mov rdx, [r15 + ctx.file_path_w]
    mov ecx, 510
    call sys_u8_to_w
    mov eax, 1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.empty:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

file_try_open_resolved:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 1024

    mov rdi, [r15 + ctx.file_path_w]
    call sys_open_ro_w
    cmp rax, INVALID_HANDLE_VALUE
    jne .ok

    mov rbx, [r15 + ctx.file_path_w]
    movzx eax, word [rbx]
    test ax, ax
    jz .fail
    cmp ax, '\'
    je .fail
    cmp ax, '/'
    je .fail
    cmp word [rbx + 2], ':'
    je .fail

    mov rdi, rsp
    mov esi, 512
    call sys_get_module_filename_w
    test eax, eax
    jz .fail
    cmp eax, 510
    jae .fail

    mov ecx, eax
.find_sep:
    test ecx, ecx
    jz .fail
    dec ecx
    movzx r8d, word [rsp + rcx * 2]
    cmp r8w, '\'
    je .found_sep
    cmp r8w, '/'
    je .found_sep
    jmp .find_sep
.found_sep:
    lea r12d, [ecx + 1]
    xor r13d, r13d
.append:
    cmp r12d, 510
    jae .append_done
    movzx eax, word [rbx + r13 * 2]
    test ax, ax
    jz .append_done
    mov [rsp + r12 * 2], ax
    inc r12d
    inc r13d
    jmp .append
.append_done:
    mov word [rsp + r12 * 2], 0

    mov rdi, rsp
    call sys_open_ro_w
    cmp rax, INVALID_HANDLE_VALUE
    je .fail

    mov r14, rax
    mov rsi, rsp
    mov rdi, [r15 + ctx.file_path_w]
    lea rcx, [r12 * 2 + 2]
    rep movsb
    mov rax, r14
.ok:
    mov r14, rax
    mov rdi, [r15 + ctx.file_path_w]
    mov r12, rsp
    win_enter 0
    mov rcx, rdi
    mov edx, 510
    mov r8, r12
    xor r9d, r9d
    call [imp_GetFullPathNameW]
    win_leave
    test eax, eax
    jz .sync_done
    cmp eax, 510
    jae .sync_done
    mov ecx, eax
    mov rsi, rsp
    mov rdi, [r15 + ctx.file_path_w]
    inc ecx
    rep movsw
    mov rdi, [r15 + ctx.file_path_w]
    mov rsi, [r15 + ctx.file_path_u8]
    xor r13d, r13d
.wu_loop:
    cmp r13d, 504
    jae .wu_done
    movzx eax, word [rdi]
    test ax, ax
    jz .wu_done
    add rdi, 2
    cmp eax, 0x80
    jb .wu1
    cmp eax, 0x800
    jb .wu2
    cmp eax, 0xD800
    jb .wu3
    cmp eax, 0xDC00
    jae .wu3
    movzx edx, word [rdi]
    cmp edx, 0xDC00
    jb .wu3
    cmp edx, 0xE000
    jae .wu3
    add rdi, 2
    sub eax, 0xD800
    shl eax, 10
    sub edx, 0xDC00
    or eax, edx
    add eax, 0x10000
    cmp r13d, 500
    ja .wu_done
    mov edx, eax
    shr edx, 18
    or edx, 0xF0
    mov [rsi + r13], dl
    mov edx, eax
    shr edx, 12
    and edx, 0x3F
    or edx, 0x80
    mov [rsi + r13 + 1], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rsi + r13 + 2], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rsi + r13 + 3], al
    add r13d, 4
    jmp .wu_loop
.wu1:
    mov [rsi + r13], al
    inc r13d
    jmp .wu_loop
.wu2:
    cmp r13d, 502
    ja .wu_done
    mov edx, eax
    shr edx, 6
    or edx, 0xC0
    mov [rsi + r13], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rsi + r13 + 1], al
    add r13d, 2
    jmp .wu_loop
.wu3:
    cmp r13d, 501
    ja .wu_done
    mov edx, eax
    shr edx, 12
    or edx, 0xE0
    mov [rsi + r13], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rsi + r13 + 1], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rsi + r13 + 2], al
    add r13d, 3
    jmp .wu_loop
.wu_done:
    mov byte [rsi + r13], 0
    mov [r15 + ctx.file_path_u8_len], r13d
.sync_done:
    mov rax, r14
    add rsp, 1024
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    add rsp, 1024
    pop r14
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
    sub rsp, 1024 + 608

    mov rdi, [r15 + ctx.input_buf]
    mov esi, [r15 + ctx.input_len]
    test esi, esi
    jz .done
    movzx eax, byte [rdi]
    cmp al, '"'
    je .strip_q
    cmp al, 39
    jne .no_q
.strip_q:
    inc rdi
    dec esi
    jz .done
.no_q:
    mov rbx, rdi
    mov r12d, esi

    mov rdi, rbx
    mov rsi, r12
    mov rdx, rsp
    mov ecx, 498
    call sys_u8_to_w
    mov r14d, eax
    mov word [rsp + r14 * 2], '*'
    mov word [rsp + r14 * 2 + 2], 0

    mov rdi, rsp
    lea rsi, [rsp + 1024]
    call sys_find_first_w
    cmp rax, INVALID_HANDLE_VALUE
    je .done
    mov rbp, rax

.find_loop:
    lea rsi, [rsp + 1024 + 44]
    cmp word [rsi], '.'
    jne .found
    cmp word [rsi + 2], 0
    je .find_next
    cmp word [rsi + 2], '.'
    jne .found
    cmp word [rsi + 4], 0
    jne .found
.find_next:
    mov rdi, rbp
    lea rsi, [rsp + 1024]
    call sys_find_next_w
    test eax, eax
    jnz .find_loop
    mov rdi, rbp
    call sys_find_close
    jmp .done

.found:
    mov rdi, [r15 + ctx.input_buf]
    xor ecx, ecx
    mov r8d, -1
.dir_scan:
    cmp ecx, r12d
    jae .dir_done
    movzx eax, byte [rbx + rcx]
    cmp al, '\'
    je .mark_sep
    cmp al, '/'
    jne .ds_next
.mark_sep:
    mov r8d, ecx
.ds_next:
    inc ecx
    jmp .dir_scan
.dir_done:
    xor r13d, r13d
    cmp r8d, -1
    je .copy_name
    inc r8d
    mov ecx, r8d
    mov rsi, rbx
    rep movsb
    mov r13d, r8d

.copy_name:
    lea rsi, [rsp + 1024 + 44]
    mov rdi, [r15 + ctx.input_buf]
.cn_loop:
    cmp r13d, 500
    jae .cn_done
    movzx eax, word [rsi]
    test ax, ax
    jz .cn_done
    add rsi, 2
    cmp eax, 0x80
    jb .cn1
    cmp eax, 0x800
    jb .cn2
    cmp eax, 0xD800
    jb .cn3
    cmp eax, 0xDC00
    jae .cn3
    movzx edx, word [rsi]
    cmp edx, 0xDC00
    jb .cn3
    cmp edx, 0xE000
    jae .cn3
    add rsi, 2
    cmp r13d, 496
    ja .cn_done
    sub eax, 0xD800
    shl eax, 10
    sub edx, 0xDC00
    or eax, edx
    add eax, 0x10000
    mov edx, eax
    shr edx, 18
    or edx, 0xF0
    mov [rdi + r13], dl
    mov edx, eax
    shr edx, 12
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 1], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 2], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 3], al
    add r13d, 4
    jmp .cn_loop
.cn3:
    cmp r13d, 497
    ja .cn_done
    mov edx, eax
    shr edx, 12
    or edx, 0xE0
    mov [rdi + r13], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [rdi + r13 + 1], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 2], al
    add r13d, 3
    jmp .cn_loop
.cn1:
    mov [rdi + r13], al
    inc r13d
    jmp .cn_loop
.cn2:
    mov edx, eax
    shr edx, 6
    or edx, 0xC0
    mov [rdi + r13], dl
    and eax, 0x3F
    or eax, 0x80
    mov [rdi + r13 + 1], al
    add r13d, 2
    jmp .cn_loop
.cn_done:
    test dword [rsp + 1024], 0x10
    jz .set_len
    cmp r13d, 500
    jae .set_len
    mov byte [rdi + r13], '\'
    inc r13d
.set_len:
    mov [r15 + ctx.input_len], r13d
    mov rdi, rbp
    call sys_find_close

.done:
    add rsp, 1024 + 608
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
