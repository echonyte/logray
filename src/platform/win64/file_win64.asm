file_parse_cmdline:
    push rbx
    push r12
    push r13
    push r14
    win_enter 1600
    call cli_parse_reset
    call [imp_GetCommandLineW]
    test rax, rax
    jz .finish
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
    jz .finish
    cmp ax, '"'
    je .skip_q0
.skip_u0:
    movzx eax, word [rsi]
    test ax, ax
    jz .finish
    cmp ax, ' '
    je .next_arg
    cmp ax, 9
    je .next_arg
    add rsi, 2
    jmp .skip_u0
.skip_q0:
    add rsi, 2
.skip_q0_loop:
    movzx eax, word [rsi]
    test ax, ax
    jz .finish
    add rsi, 2
    cmp ax, '"'
    jne .skip_q0_loop

.next_arg:
    movzx eax, word [rsi]
    test ax, ax
    jz .finish
    cmp ax, ' '
    je .ws_inc
    cmp ax, 9
    je .ws_inc
    jmp .tok_start
.ws_inc:
    add rsi, 2
    jmp .next_arg

.tok_start:
    lea rbx, [rsp + 32]
    xor r12d, r12d
    xor r13d, r13d

.tok_loop:
    movzx eax, word [rsi]
    test ax, ax
    jz .tok_done
    test r13d, r13d
    jnz .not_sep
    cmp ax, ' '
    je .tok_done
    cmp ax, 9
    je .tok_done
.not_sep:
    cmp ax, '\'
    je .tok_bs
    cmp ax, '"'
    je .tok_qt
    add rsi, 2
    cmp r12d, 500
    jae .tok_loop
    mov [rbx + r12 * 2], ax
    inc r12d
    jmp .tok_loop

.tok_bs:
    xor ecx, ecx
.bs_cnt:
    cmp word [rsi], '\'
    jne .bs_after
    add rsi, 2
    inc ecx
    jmp .bs_cnt
.bs_after:
    cmp word [rsi], '"'
    je .bs_before_qt
.bs_emit_all:
    test ecx, ecx
    jz .tok_loop
    cmp r12d, 500
    jae .tok_loop
    mov word [rbx + r12 * 2], '\'
    inc r12d
    dec ecx
    jmp .bs_emit_all
.bs_before_qt:
    mov edx, ecx
    shr edx, 1
.bs_emit_half:
    test edx, edx
    jz .bs_odd
    cmp r12d, 500
    jae .bs_odd
    mov word [rbx + r12 * 2], '\'
    inc r12d
    dec edx
    jmp .bs_emit_half
.bs_odd:
    test ecx, 1
    jz .tok_loop
    add rsi, 2
    cmp r12d, 500
    jae .tok_loop
    mov word [rbx + r12 * 2], '"'
    inc r12d
    jmp .tok_loop

.tok_qt:
    add rsi, 2
    test r13d, r13d
    jz .qt_open
    cmp word [rsi], '"'
    jne .qt_close
    add rsi, 2
    cmp r12d, 500
    jae .tok_loop
    mov word [rbx + r12 * 2], '"'
    inc r12d
    jmp .tok_loop
.qt_open:
    mov r13d, 1
    jmp .tok_loop
.qt_close:
    xor r13d, r13d
    jmp .tok_loop

.tok_done:
    mov word [rbx + r12 * 2], 0
    mov r14, rsi
    mov rdi, rbx
    lea rsi, [rsp + 1056]
    mov edx, 504
    call file_w_to_u8
    lea rdi, [rsp + 1056]
    mov esi, eax
    call cli_parse_arg
    mov rsi, r14
    jmp .next_arg

.finish:
    xor eax, eax
    cmp dword [r15 + ctx.file_path_u8_len], 0
    setne al
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

file_w_to_u8:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13d, edx
    xor ecx, ecx
    xor r8d, r8d
.loop:
    movzx eax, word [rbx + rcx * 2]
    test ax, ax
    jz .done
    inc ecx
    cmp eax, 0x80
    jb .one
    cmp eax, 0x800
    jb .two
    cmp eax, 0xD800
    jb .three
    cmp eax, 0xDC00
    jae .three
    movzx edx, word [rbx + rcx * 2]
    cmp edx, 0xDC00
    jb .three
    cmp edx, 0xE000
    jae .three
    lea r9d, [r8 + 4]
    cmp r9d, r13d
    ja .done
    inc ecx
    sub eax, 0xD800
    shl eax, 10
    sub edx, 0xDC00
    or eax, edx
    add eax, 0x10000
    mov edx, eax
    shr edx, 18
    or edx, 0xF0
    mov [r12 + r8], dl
    mov edx, eax
    shr edx, 12
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r8 + 1], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r8 + 2], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r8 + 3], al
    add r8d, 4
    jmp .loop
.three:
    lea r9d, [r8 + 3]
    cmp r9d, r13d
    ja .done
    mov edx, eax
    shr edx, 12
    or edx, 0xE0
    mov [r12 + r8], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r8 + 1], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r8 + 2], al
    add r8d, 3
    jmp .loop
.two:
    lea r9d, [r8 + 2]
    cmp r9d, r13d
    ja .done
    mov edx, eax
    shr edx, 6
    or edx, 0xC0
    mov [r12 + r8], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r8 + 1], al
    add r8d, 2
    jmp .loop
.one:
    cmp r8d, r13d
    jae .done
    mov [r12 + r8], al
    inc r8d
    jmp .loop
.done:
    mov byte [r12 + r8], 0
    mov eax, r8d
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
    mov byte [rdi], 0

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
