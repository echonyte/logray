MAX_CELLS  = 131072
OUT_BUF_CAP = 2097152

render_init:
    mov rdi, MAX_CELLS * sizeof.Cell
    call sys_alloc
    test rax, rax
    jz .fail
    mov [r15 + ctx.curr_cells], rax

    mov rdi, MAX_CELLS * sizeof.Cell
    call sys_alloc
    test rax, rax
    jz .fail
    mov [r15 + ctx.prev_cells], rax

    mov rdi, OUT_BUF_CAP
    call sys_alloc
    test rax, rax
    jz .fail
    mov [r15 + ctx.out_buf], rax

    mov dword [r15 + ctx.cell_cap], MAX_CELLS
    mov qword [r15 + ctx.out_cap], OUT_BUF_CAP
    mov dword [r15 + ctx.full_redraw], 1
    xor eax, eax
    ret
.fail:
    mov eax, -1
    ret

render_free:
    mov rdi, [r15 + ctx.curr_cells]
    test rdi, rdi
    jz .p1
    call sys_free
    mov qword [r15 + ctx.curr_cells], 0
.p1:
    mov rdi, [r15 + ctx.prev_cells]
    test rdi, rdi
    jz .p2
    call sys_free
    mov qword [r15 + ctx.prev_cells], 0
.p2:
    mov rdi, [r15 + ctx.out_buf]
    test rdi, rdi
    jz .done
    call sys_free
    mov qword [r15 + ctx.out_buf], 0
.done:
    ret

render_clear:
    mov eax, [r15 + ctx.cols]
    imul eax, [r15 + ctx.rows]
    mov ecx, [r15 + ctx.cell_cap]
    cmp eax, ecx
    jbe .cnt_ok
    mov eax, ecx
.cnt_ok:
    mov r8, [r15 + ctx.curr_cells]
    test r8, r8
    jz .done
    mov ecx, eax
    test ecx, ecx
    jz .done
.fill:
    mov dword [r8 + cell.cp], ' '
    mov dword [r8 + cell.fg], esi
    mov dword [r8 + cell.bg], edi
    mov word  [r8 + cell.flags], 0
    mov byte  [r8 + cell.width], 1
    mov byte  [r8 + cell.pad], 0
    add r8, sizeof.Cell
    dec ecx
    jnz .fill
.done:
    ret

render_sanitize_cp:
    mov eax, edi
    cmp eax, 0x20
    jb .ctrl
    cmp eax, 0x7F
    jb .check_zw
    cmp eax, 0x9F
    jbe .ctrl
.check_zw:
    cmp eax, 0x00AD
    je .space
    cmp eax, 0x0300
    jb .check_wide
    cmp eax, 0x036F
    jbe .space
    cmp eax, 0x0483
    jb .check_wide
    cmp eax, 0x0489
    jbe .space
    cmp eax, 0x1AB0
    jb .check_wide
    cmp eax, 0x1AFF
    jbe .space
    cmp eax, 0x1DC0
    jb .check_wide
    cmp eax, 0x1DFF
    jbe .space
    cmp eax, 0x200B
    jb .check_wide
    cmp eax, 0x200F
    jbe .space
    cmp eax, 0x2028
    jb .check_wide
    cmp eax, 0x202E
    jbe .space
    cmp eax, 0x2060
    jb .check_wide
    cmp eax, 0x206F
    jbe .space
    cmp eax, 0x20D0
    jb .check_wide
    cmp eax, 0x20FF
    jbe .space
    cmp eax, 0xFE00
    jb .check_wide
    cmp eax, 0xFE0F
    jbe .space
    cmp eax, 0xFE20
    jb .check_wide
    cmp eax, 0xFE2F
    jbe .space
    cmp eax, 0xFEFF
    je .space
    cmp eax, 0xE0100
    jb .check_wide
    cmp eax, 0xE01EF
    jbe .space
.check_wide:
    cmp eax, 0x1100
    jb .ok
    cmp eax, 0x115F
    jbe .wide
    cmp eax, 0x231A
    jb .ok
    cmp eax, 0x231B
    jbe .wide
    cmp eax, 0x2329
    jb .ok
    cmp eax, 0x232A
    jbe .wide
    cmp eax, 0x23E9
    jb .ok
    cmp eax, 0x23F3
    jbe .wide
    cmp eax, 0x23F8
    jb .ok
    cmp eax, 0x23FA
    jbe .wide
    cmp eax, 0x25FD
    jb .ok
    cmp eax, 0x25FE
    jbe .wide
    cmp eax, 0x2600
    jb .ok
    cmp eax, 0x27BF
    jbe .wide
    cmp eax, 0x2B1B
    jb .ok
    cmp eax, 0x2B1C
    jbe .wide
    cmp eax, 0x2B50
    je .wide
    cmp eax, 0x2B55
    je .wide
    cmp eax, 0x2E80
    jb .ok
    cmp eax, 0xA4CF
    jbe .wide
    cmp eax, 0xAC00
    jb .ok
    cmp eax, 0xD7A3
    jbe .wide
    cmp eax, 0xF900
    jb .ok
    cmp eax, 0xFAFF
    jbe .wide
    cmp eax, 0xFE10
    jb .ok
    cmp eax, 0xFE6F
    jbe .wide
    cmp eax, 0xFF00
    jb .ok
    cmp eax, 0xFF60
    jbe .wide
    cmp eax, 0xFFE0
    jb .ok
    cmp eax, 0xFFE6
    jbe .wide
    cmp eax, 0x1F000
    jb .ok
    cmp eax, 0x1FFFF
    jbe .wide
    cmp eax, 0x20000
    jb .ok
    cmp eax, 0x3FFFD
    jbe .wide
    cmp eax, 0x10FFFF
    ja .bad
.ok:
    ret
.ctrl:
    test eax, eax
    jz .space
    mov eax, '?'
    ret
.space:
    mov eax, ' '
    ret
.wide:
    mov eax, 0x25A1
    ret
.bad:
    mov eax, 0xFFFD
    ret

render_put_cell:
    test edi, edi
    js .out
    test esi, esi
    js .out
    cmp edi, [r15 + ctx.cols]
    jge .out
    cmp esi, [r15 + ctx.rows]
    jge .out

    mov eax, esi
    imul eax, [r15 + ctx.cols]
    add eax, edi
    cmp eax, [r15 + ctx.cell_cap]
    jge .out

    push rbx
    push r12
    push r13
    push r14
    mov ebx, eax
    mov r12d, ecx
    mov r13d, r8d
    mov r14d, r9d
    mov edi, edx
    call render_sanitize_cp

    mov r8, [r15 + ctx.curr_cells]
    shl rbx, 4
    add r8, rbx
    mov dword [r8 + cell.cp], eax
    mov dword [r8 + cell.fg], r12d
    mov dword [r8 + cell.bg], r13d
    mov word  [r8 + cell.flags], r14w
    mov byte  [r8 + cell.width], 1
    mov byte  [r8 + cell.pad], 0
    pop r14
    pop r13
    pop r12
    pop rbx
.out:
    ret

utf8_decode_one:
    test rsi, rsi
    jz .empty
    movzx eax, byte [rdi]
    cmp eax, 0x80
    jb .len1
    cmp eax, 0xC2
    jb .bad1
    cmp eax, 0xE0
    jb .len2
    cmp eax, 0xF0
    jb .len3
    cmp eax, 0xF5
    jb .len4
    jmp .bad1
.len1:
    mov edx, 1
    ret
.len2:
    cmp rsi, 2
    jb .bad1
    movzx ecx, byte [rdi + 1]
    mov r8d, ecx
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    and eax, 0x1F
    shl eax, 6
    and ecx, 0x3F
    or eax, ecx
    mov edx, 2
    ret
.len3:
    cmp rsi, 3
    jb .bad1
    movzx ecx, byte [rdi + 1]
    mov r8d, ecx
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    movzx r9d, byte [rdi + 2]
    mov r8d, r9d
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    and eax, 0x0F
    shl eax, 12
    and ecx, 0x3F
    shl ecx, 6
    or eax, ecx
    and r9d, 0x3F
    or eax, r9d
    cmp eax, 0x800
    jb .bad1
    cmp eax, 0xD800
    jb .l3ok
    cmp eax, 0xDFFF
    jbe .bad1
.l3ok:
    mov edx, 3
    ret
.len4:
    cmp rsi, 4
    jb .bad1
    movzx ecx, byte [rdi + 1]
    mov r8d, ecx
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    movzx r9d, byte [rdi + 2]
    mov r8d, r9d
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    movzx r10d, byte [rdi + 3]
    mov r8d, r10d
    and r8d, 0xC0
    cmp r8d, 0x80
    jne .bad1
    and eax, 0x07
    shl eax, 18
    and ecx, 0x3F
    shl ecx, 12
    or eax, ecx
    and r9d, 0x3F
    shl r9d, 6
    or eax, r9d
    and r10d, 0x3F
    or eax, r10d
    cmp eax, 0x10000
    jb .bad1
    cmp eax, 0x10FFFF
    ja .bad1
    mov edx, 4
    ret
.bad1:
    mov eax, 0xFFFD
    mov edx, 1
    ret
.empty:
    xor eax, eax
    xor edx, edx
    ret

render_put_text_bg:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov rbp, rsp
    sub rsp, 32
    mov [rsp], rdi
    mov [rsp + 8], esi
    mov r12, rdx
    mov r13, rcx
    mov r14d, r8d
    mov ebx, r9d
    mov ecx, [rbp + 48]
    mov [rsp + 12], ecx
    mov dword [rsp + 20], 0
.loop:
    test r13, r13
    jz .done
    cmp [rsp + 20], r14d
    jge .done
    mov rdi, r12
    mov rsi, r13
    call utf8_decode_one
    add r12, rdx
    sub r13, rdx
    cmp eax, 9
    je .tab
    mov edi, [rsp]
    add edi, [rsp + 20]
    mov esi, [rsp + 8]
    mov edx, eax
    mov ecx, ebx
    mov r8d, [rsp + 12]
    xor r9d, r9d
    call render_put_cell
    inc dword [rsp + 20]
    jmp .loop
.tab:
    mov eax, [rsp + 20]
    add eax, 4
    and eax, -4
    mov [rsp + 16], eax
.tab_fill:
    mov eax, [rsp + 20]
    cmp eax, [rsp + 16]
    jge .loop
    cmp eax, r14d
    jge .done
    mov edi, [rsp]
    add edi, eax
    mov esi, [rsp + 8]
    mov edx, ' '
    mov ecx, ebx
    mov r8d, [rsp + 12]
    xor r9d, r9d
    call render_put_cell
    inc dword [rsp + 20]
    jmp .tab_fill
.done:
    mov eax, [rsp + 20]
    xor edx, edx
    test r13, r13
    setnz dl
    mov rsp, rbp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

render_put_text_syntax:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov rbp, rsp
    sub rsp, 48
    mov [rsp], rdi
    mov [rsp + 8], esi
    mov r12, rdx
    mov r13, rcx
    mov r14d, r8d
    mov ebx, r9d
    mov ecx, [rbp + 48]
    mov [rsp + 12], ecx
    mov rax, [rbp + 56]
    mov [rsp + 32], rax
    mov eax, [rbp + 64]
    mov [rsp + 40], rax
    mov rax, [rbp + 72]
    mov [rsp + 24], rax
    mov dword [rsp + 20], 0
.loop:
    test r13, r13
    jz .done
    cmp [rsp + 20], r14d
    jge .done
    mov rdi, r12
    mov rsi, r13
    call utf8_decode_one
    mov r10, [rsp + 24]
    add [rsp + 24], rdx
    add r12, rdx
    sub r13, rdx
    cmp eax, 9
    je .tab
    mov ecx, ebx
    cmp r10, [rsp + 40]
    jae .put
    mov rdx, [rsp + 32]
    movzx r9d, byte [rdx + r10]
    test r9d, r9d
    jz .put
    cmp r9d, SYN_PALETTE_CNT
    jae .put
    lea rdx, [syntax_palette_lut]
    mov ecx, [rdx + r9 * 4]
.put:
    mov edi, [rsp]
    add edi, [rsp + 20]
    mov esi, [rsp + 8]
    mov edx, eax
    mov r8d, [rsp + 12]
    xor r9d, r9d
    call render_put_cell
    inc dword [rsp + 20]
    jmp .loop
.tab:
    mov eax, [rsp + 20]
    add eax, 4
    and eax, -4
    mov [rsp + 16], eax
.tab_fill:
    mov eax, [rsp + 20]
    cmp eax, [rsp + 16]
    jge .loop
    cmp eax, r14d
    jge .done
    mov edi, [rsp]
    add edi, eax
    mov esi, [rsp + 8]
    mov edx, ' '
    mov ecx, ebx
    mov r8d, [rsp + 12]
    xor r9d, r9d
    call render_put_cell
    inc dword [rsp + 20]
    jmp .tab_fill
.done:
    mov eax, [rsp + 20]
    xor edx, edx
    test r13, r13
    setnz dl
    mov rsp, rbp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

utf8_byte_to_col:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    xor ebx, ebx
.loop:
    test r13, r13
    jz .done
    mov rdi, r12
    mov rsi, r13
    call utf8_decode_one
    add r12, rdx
    sub r13, rdx
    cmp eax, 9
    je .tab
    inc ebx
    jmp .loop
.tab:
    add ebx, 4
    and ebx, -4
    jmp .loop
.done:
    mov eax, ebx
    pop r13
    pop r12
    pop rbx
    ret

render_put_num:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 40
    mov r12d, edi
    mov r13d, esi
    mov r14d, ecx
    mov ebx, r8d
    mov rax, rdx
    lea rdi, [rsp + 32]
    xor ecx, ecx
    test rax, rax
    jnz .dloop
    dec rdi
    mov byte [rdi], '0'
    mov ecx, 1
    jmp .print
.dloop:
    xor edx, edx
    mov r10d, 10
    div r10
    add dl, '0'
    dec rdi
    mov [rdi], dl
    inc ecx
    test rax, rax
    jnz .dloop
.print:
    mov [rsp], rbx
    mov [rsp + 8], ecx
    mov rdx, rdi
    mov edi, r12d
    mov esi, r13d
    mov r8d, ecx
    mov r9d, r14d
    call render_put_text_bg
    mov eax, [rsp + 8]
    add rsp, 40
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

render_put_hex32:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 40
    mov r12d, edi
    mov r13d, esi
    mov r14d, ecx
    mov ebx, r8d
    mov eax, edx
    lea rdi, [rsp + 16]
    mov byte [rdi], '0'
    mov byte [rdi + 1], 'x'
    mov ecx, 8
.hloop:
    rol eax, 4
    mov r10d, eax
    and r10d, 0x0F
    cmp r10d, 10
    jb .hd
    add r10d, 'A' - 10
    jmp .hs
.hd:
    add r10d, '0'
.hs:
    mov [rdi + 2], r10b
    inc rdi
    dec ecx
    jnz .hloop
    mov [rsp], rbx
    lea rdx, [rsp + 16]
    mov edi, r12d
    mov esi, r13d
    mov ecx, 10
    mov r8d, 10
    mov r9d, r14d
    call render_put_text_bg
    add rsp, 40
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

render_box:
    cmp edx, 2
    jl .done
    cmp ecx, 2
    jl .done
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12d, edi
    mov r13d, esi
    mov r14d, edx
    mov ebx, ecx
    mov ebp, r8d
    sub rsp, 16
    mov [rsp], r9d

    mov edi, r12d
    mov esi, r13d
    mov edx, 0x250C
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    lea edi, [r12d + r14d - 1]
    mov esi, r13d
    mov edx, 0x2510
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    mov edi, r12d
    lea esi, [r13d + ebx - 1]
    mov edx, 0x2514
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    lea edi, [r12d + r14d - 1]
    lea esi, [r13d + ebx - 1]
    mov edx, 0x2518
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    mov dword [rsp + 8], 1
.horiz:
    mov eax, [rsp + 8]
    lea ecx, [r14d - 1]
    cmp eax, ecx
    jge .vinit
    lea edi, [r12d + eax]
    mov esi, r13d
    mov edx, 0x2500
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    mov eax, [rsp + 8]
    lea edi, [r12d + eax]
    lea esi, [r13d + ebx - 1]
    mov edx, 0x2500
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    inc dword [rsp + 8]
    jmp .horiz

.vinit:
    mov dword [rsp + 8], 1
.vert:
    mov eax, [rsp + 8]
    lea ecx, [ebx - 1]
    cmp eax, ecx
    jge .end
    mov edi, r12d
    lea esi, [r13d + eax]
    mov edx, 0x2502
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    mov eax, [rsp + 8]
    lea edi, [r12d + r14d - 1]
    lea esi, [r13d + eax]
    mov edx, 0x2502
    mov ecx, ebp
    mov r8d, [rsp]
    xor r9d, r9d
    call render_put_cell

    inc dword [rsp + 8]
    jmp .vert

.end:
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
.done:
    ret

out_emit_byte:
    mov rax, [r15 + ctx.out_len]
    cmp rax, [r15 + ctx.out_cap]
    jae .full
    mov rcx, [r15 + ctx.out_buf]
    mov [rcx + rax], dil
    inc rax
    mov [r15 + ctx.out_len], rax
.full:
    ret

out_emit_bytes:
    mov rax, [r15 + ctx.out_len]
    mov rcx, [r15 + ctx.out_cap]
    sub rcx, rax
    cmp rsi, rcx
    jbe .ok
    mov rsi, rcx
.ok:
    test rsi, rsi
    jz .done
    mov rcx, [r15 + ctx.out_buf]
    add rcx, rax
    add [r15 + ctx.out_len], rsi
.cp:
    mov al, [rdi]
    mov [rcx], al
    inc rdi
    inc rcx
    dec rsi
    jnz .cp
.done:
    ret

out_emit_u32:
    sub rsp, 24
    mov eax, edi
    lea r8, [rsp + 16]
    xor ecx, ecx
    test eax, eax
    jnz .loop
    dec r8
    mov byte [r8], '0'
    mov ecx, 1
    jmp .emit
.loop:
    xor edx, edx
    mov r9d, 10
    div r9d
    add dl, '0'
    dec r8
    mov [r8], dl
    inc ecx
    test eax, eax
    jnz .loop
.emit:
    mov rdi, r8
    mov esi, ecx
    call out_emit_bytes
    add rsp, 24
    ret

out_emit_utf8:
    mov eax, edi
    cmp eax, 0x80
    jb .b1
    cmp eax, 0x800
    jb .b2
    cmp eax, 0x10000
    jb .b3
    cmp eax, 0x10FFFF
    ja .bad
    mov ecx, eax
    shr ecx, 18
    or ecx, 0xF0
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    mov ecx, eax
    shr ecx, 12
    and ecx, 0x3F
    or ecx, 0x80
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    and eax, 0x3F
    or eax, 0x80
    mov edi, eax
    jmp out_emit_byte
.b3:
    mov ecx, eax
    shr ecx, 12
    or ecx, 0xE0
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    and eax, 0x3F
    or eax, 0x80
    mov edi, eax
    jmp out_emit_byte
.b2:
    mov ecx, eax
    shr ecx, 6
    or ecx, 0xC0
    mov edi, ecx
    push rax
    call out_emit_byte
    pop rax
    and eax, 0x3F
    or eax, 0x80
    mov edi, eax
    jmp out_emit_byte
.b1:
    jmp out_emit_byte
.bad:
    mov eax, 0xFFFD
    jmp .b3

out_emit_rgb_vals:
    push rbx
    mov ebx, edi
    mov edi, ebx
    shr edi, 16
    and edi, 0xFF
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    mov edi, ebx
    shr edi, 8
    and edi, 0xFF
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    mov edi, ebx
    and edi, 0xFF
    call out_emit_u32
    pop rbx
    ret

render_try_scroll:
    cmp dword [r15 + ctx.full_redraw], 0
    jne .no
    cmp dword [r15 + ctx.inspector_open], 0
    jne .no
    cmp dword [r15 + ctx.debug_overlay], 0
    jne .no
    cmp dword [r15 + ctx.has_file], 0
    jne .src_ok
    cmp dword [r15 + ctx.edit_mode], 0
    je .no
.src_ok:
    mov eax, [r15 + ctx.cols]
    cmp eax, 16
    jl .no
    mov ecx, [r15 + ctx.rows]
    cmp ecx, 9
    jl .no
    imul eax, ecx
    cmp eax, [r15 + ctx.cell_cap]
    jg .no

    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 48

    mov eax, [r15 + ctx.cols]
    mov [rsp + 0], eax
    mov ecx, [r15 + ctx.rows]
    mov [rsp + 4], ecx
    lea edx, [ecx - 5]
    mov [rsp + 8], edx
    shl eax, 4
    mov [rsp + 12], eax
    mov eax, edx
    shr eax, 1
    cmp eax, 8
    jle .ms_ok
    mov eax, 8
.ms_ok:
    mov [rsp + 16], eax
    mov eax, edx
    shr eax, 1
    add eax, 3
    mov [rsp + 20], eax
    mov r12, [r15 + ctx.curr_cells]
    mov r13, [r15 + ctx.prev_cells]

    xor ebx, ebx
    xor ebp, ebp
.d0_loop:
    cmp ebx, [rsp + 8]
    jge .d0_done
    lea eax, [ebx + 3]
    imul eax, [rsp + 12]
    lea rdi, [r12 + rax]
    lea rsi, [r13 + rax]
    call .gutter_eq
    add ebp, eax
    cmp ebp, 2
    jge .fail
    inc ebx
    jmp .d0_loop
.d0_done:

    mov r14d, 1
.k_loop:
    cmp r14d, [rsp + 16]
    jg .fail

    mov eax, [rsp + 20]
    add eax, r14d
    mov ecx, [rsp + 4]
    sub ecx, 2
    cmp eax, ecx
    jge .try_up
    mov edi, [rsp + 20]
    imul edi, [rsp + 12]
    add rdi, r12
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    call .gutter_eq
    test eax, eax
    jz .try_up

    mov edx, [rsp + 8]
    sub edx, r14d
    mov [rsp + 24], edx
    xor ebx, ebx
    xor ebp, ebp
.dn_cnt:
    cmp ebx, [rsp + 24]
    jge .dn_chk
    lea eax, [ebx + 3]
    imul eax, [rsp + 12]
    lea rdi, [r12 + rax]
    lea eax, [ebx + 3]
    add eax, r14d
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    mov ecx, [rsp + 0]
    call .body_eq
    add ebp, eax
    inc ebx
    jmp .dn_cnt
.dn_chk:
    cmp ebp, 3
    jl .try_up
    lea eax, [ebp + ebp]
    cmp eax, [rsp + 24]
    jl .try_up
    mov ebx, r14d
    jmp .apply

.try_up:
    mov eax, [rsp + 20]
    sub eax, r14d
    cmp eax, 3
    jl .next_k
    mov edi, [rsp + 20]
    imul edi, [rsp + 12]
    add rdi, r12
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    call .gutter_eq
    test eax, eax
    jz .next_k

    mov edx, [rsp + 8]
    sub edx, r14d
    mov [rsp + 24], edx
    xor ebx, ebx
    xor ebp, ebp
.up_cnt:
    cmp ebx, [rsp + 24]
    jge .up_chk
    lea eax, [ebx + 3]
    add eax, r14d
    imul eax, [rsp + 12]
    lea rdi, [r12 + rax]
    lea eax, [ebx + 3]
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    mov ecx, [rsp + 0]
    call .body_eq
    add ebp, eax
    inc ebx
    jmp .up_cnt
.up_chk:
    cmp ebp, 3
    jl .next_k
    lea eax, [ebp + ebp]
    cmp eax, [rsp + 24]
    jl .next_k
    mov ebx, r14d
    neg ebx
    jmp .apply

.next_k:
    inc r14d
    jmp .k_loop

.apply:
    lea rdi, [str_sync_begin]
    mov esi, str_sync_begin_len
    call out_emit_bytes

    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, 4
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    mov edi, [rsp + 4]
    sub edi, 2
    call out_emit_u32
    mov edi, 'r'
    call out_emit_byte

    test ebx, ebx
    js .apply_up

    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, [rsp + 4]
    sub edi, 2
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    mov edi, 1
    call out_emit_u32
    mov edi, 'H'
    call out_emit_byte
    mov ebp, ebx
.lf_loop:
    mov edi, 10
    call out_emit_byte
    dec ebp
    jnz .lf_loop

    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, 'r'
    call out_emit_byte

    mov eax, 3
    imul eax, [rsp + 12]
    lea rdi, [r13 + rax]
    lea eax, [ebx + 3]
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    mov ecx, [rsp + 8]
    sub ecx, ebx
    imul ecx, [rsp + 0]
    shl ecx, 1
    rep movsq

    mov eax, [rsp + 4]
    sub eax, 2
    sub eax, ebx
    imul eax, [rsp + 12]
    lea rdi, [r13 + rax]
    mov ecx, ebx
    imul ecx, [rsp + 0]
.inv_dn:
    mov dword [rdi + cell.cp], -1
    add rdi, sizeof.Cell
    dec ecx
    jnz .inv_dn
    jmp .ok

.apply_up:
    neg ebx
    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, 4
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    mov edi, 1
    call out_emit_u32
    mov edi, 'H'
    call out_emit_byte
    mov ebp, ebx
.ri_loop:
    lea rdi, [str_ri]
    mov esi, str_ri_len
    call out_emit_bytes
    dec ebp
    jnz .ri_loop

    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, 'r'
    call out_emit_byte

    mov r14d, [rsp + 8]
    sub r14d, ebx
    dec r14d
.sh_up_loop:
    test r14d, r14d
    js .sh_up_done
    lea eax, [r14d + 3]
    imul eax, [rsp + 12]
    lea rsi, [r13 + rax]
    lea eax, [r14d + 3]
    add eax, ebx
    imul eax, [rsp + 12]
    lea rdi, [r13 + rax]
    mov ecx, [rsp + 0]
    shl ecx, 1
    rep movsq
    dec r14d
    jmp .sh_up_loop
.sh_up_done:

    mov eax, 3
    imul eax, [rsp + 12]
    lea rdi, [r13 + rax]
    mov ecx, ebx
    imul ecx, [rsp + 0]
.inv_up:
    mov dword [rdi + cell.cp], -1
    add rdi, sizeof.Cell
    dec ecx
    jnz .inv_up

.ok:
    mov eax, 1
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail:
    xor eax, eax
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.no:
    xor eax, eax
    ret

.gutter_eq:
    xor r8d, r8d
    mov r9d, 1
.ge_loop:
    cmp r9d, 8
    jge .ge_done
    mov r10, r9
    shl r10, 4
    mov r11d, [rsi + r10 + cell.cp]
    mov r10d, [rdi + r10 + cell.cp]
    cmp r10d, r11d
    jne .ge_no
    cmp r10d, ' '
    je .ge_next
    mov r8d, 1
.ge_next:
    inc r9d
    jmp .ge_loop
.ge_done:
    mov eax, r8d
    ret
.ge_no:
    xor eax, eax
    ret

.body_eq:
    add rdi, 16
    add rsi, 16
    sub ecx, 3
    jle .be_no
    shl ecx, 1
    repe cmpsq
    jne .be_no
    mov eax, 1
    ret
.be_no:
    xor eax, eax
    ret

render_frame:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 64

    mov qword [r15 + ctx.out_len], 0
    mov qword [r15 + ctx.dirty_cells], 0

    mov eax, [r15 + ctx.cols]
    mov [rsp + 0], eax
    mov eax, [r15 + ctx.rows]
    mov [rsp + 4], eax
    mov eax, [r15 + ctx.full_redraw]
    mov [rsp + 8], eax
    mov dword [rsp + 12], -1
    mov dword [rsp + 16], -1
    mov dword [rsp + 20], -1
    mov dword [rsp + 24], -1
    mov dword [rsp + 28], -1
    mov dword [rsp + 32], 0

    mov r12, [r15 + ctx.curr_cells]
    mov r13, [r15 + ctx.prev_cells]
    xor ebx, ebx
    xor ebp, ebp
    xor r14d, r14d
    xor r10d, r10d

    call render_try_scroll
    test eax, eax
    jz .row_loop
    mov r14d, 1

.row_loop:
    cmp ebx, [rsp + 4]
    jge .after_scan
    xor ebp, ebp
.col_loop:
    cmp ebp, [rsp + 0]
    jge .next_row
    mov eax, [rsp + 32]
    cmp eax, [r15 + ctx.cell_cap]
    jge .after_scan

    cmp dword [rsp + 8], 0
    jne .dirty
    mov rax, [r12]
    cmp rax, [r13]
    jne .dirty
    mov rax, [r12 + 8]
    cmp rax, [r13 + 8]
    je .skip_cell

.dirty:
    test r14d, r14d
    jnz .started
    mov r14d, 1
    lea rdi, [str_sync_begin]
    mov esi, str_sync_begin_len
    call out_emit_bytes
.started:
    inc qword [r15 + ctx.dirty_cells]

    cmp ebx, [rsp + 16]
    jne .move_cur_abs
    mov eax, ebp
    sub eax, [rsp + 12]
    jz .cur_ok
    jl .move_cur_abs
    mov [rsp + 36], eax
    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    mov edi, [rsp + 36]
    cmp edi, 1
    jbe .emit_c_final
    call out_emit_u32
.emit_c_final:
    mov edi, 'C'
    call out_emit_byte
    jmp .cur_ok
.move_cur_abs:
    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    lea edi, [ebx + 1]
    call out_emit_u32
    mov edi, ';'
    call out_emit_byte
    lea edi, [ebp + 1]
    call out_emit_u32
    mov edi, 'H'
    call out_emit_byte
.cur_ok:
    xor ecx, ecx
    mov eax, [r12 + cell.fg]
    cmp eax, [rsp + 20]
    je .sgr_chk_bg
    or ecx, 1
.sgr_chk_bg:
    mov eax, [r12 + cell.bg]
    cmp eax, [rsp + 24]
    je .sgr_chk_fl
    or ecx, 2
.sgr_chk_fl:
    movzx eax, word [r12 + cell.flags]
    cmp eax, [rsp + 28]
    je .sgr_emit
    or ecx, 4
.sgr_emit:
    test ecx, ecx
    jz .flags_ok
    mov [rsp + 36], ecx
    mov dword [rsp + 40], 0
    lea rdi, [str_csi]
    mov esi, str_csi_len
    call out_emit_bytes
    test dword [rsp + 36], 1
    jz .sgr_do_bg
    mov eax, [r12 + cell.fg]
    mov [rsp + 20], eax
    lea rdi, [str_sgr_fg_p]
    mov esi, str_sgr_fg_p_len
    call out_emit_bytes
    mov edi, [r12 + cell.fg]
    call out_emit_rgb_vals
    mov dword [rsp + 40], 1
.sgr_do_bg:
    test dword [rsp + 36], 2
    jz .sgr_do_fl
    cmp dword [rsp + 40], 0
    je .sgr_bg_no_sep
    mov edi, ';'
    call out_emit_byte
.sgr_bg_no_sep:
    mov eax, [r12 + cell.bg]
    mov [rsp + 24], eax
    lea rdi, [str_sgr_bg_p]
    mov esi, str_sgr_bg_p_len
    call out_emit_bytes
    mov edi, [r12 + cell.bg]
    call out_emit_rgb_vals
    mov dword [rsp + 40], 1
.sgr_do_fl:
    test dword [rsp + 36], 4
    jz .sgr_end
    cmp dword [rsp + 40], 0
    je .sgr_fl_no_sep
    mov edi, ';'
    call out_emit_byte
.sgr_fl_no_sep:
    movzx eax, word [r12 + cell.flags]
    mov [rsp + 28], eax
    test eax, CELL_BOLD
    jz .sgr_bold_off
    mov edi, '1'
    call out_emit_byte
    jmp .sgr_end
.sgr_bold_off:
    lea rdi, [str_bold_off_p]
    mov esi, str_bold_off_p_len
    call out_emit_bytes
.sgr_end:
    mov edi, 'm'
    call out_emit_byte
.flags_ok:
    mov eax, [rsp + 4]
    dec eax
    cmp ebx, eax
    jne .emit_cp
    mov eax, [rsp + 0]
    dec eax
    cmp ebp, eax
    jne .emit_cp
    lea rdi, [str_el]
    mov esi, str_el_len
    call out_emit_bytes
    jmp .after_cp
.emit_cp:
    mov edi, [r12 + cell.cp]
    call out_emit_utf8
.after_cp:

    mov rax, [r12]
    mov [r13], rax
    mov rax, [r12 + 8]
    mov [r13 + 8], rax

    lea eax, [ebp + 1]
    mov [rsp + 12], eax
    mov [rsp + 16], ebx

.skip_cell:
    add r12, sizeof.Cell
    add r13, sizeof.Cell
    inc dword [rsp + 32]
    inc ebp
    jmp .col_loop
.next_row:
    inc ebx
    jmp .row_loop

.after_scan:
    mov dword [r15 + ctx.full_redraw], 0
    test r14d, r14d
    jz .done

    lea rdi, [str_sync_end]
    mov esi, str_sync_end_len
    call out_emit_bytes

    inc qword [r15 + ctx.frame_count]
    mov rax, [r15 + ctx.out_len]
    mov [r15 + ctx.last_frame_bytes], rax

    mov rax, [r15 + ctx.write_fn]
    test rax, rax
    jz .done
    mov rdi, [r15 + ctx.out_buf]
    mov rsi, [r15 + ctx.out_len]
    call rax

.done:
    xor eax, eax
    xchg eax, [r15 + ctx.alert_pending]
    test eax, eax
    jz .ret_clean
    mov rax, [r15 + ctx.write_fn]
    test rax, rax
    jz .ret_clean
    lea rdi, [str_bel]
    mov esi, 1
    call rax
.ret_clean:
    add rsp, 64
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

str_csi        db 27, '['
str_csi_len    = $ - str_csi
str_el         db 27, '[K'
str_el_len     = $ - str_el
str_sgr_fg_p     db '38;2;'
str_sgr_fg_p_len = $ - str_sgr_fg_p
str_sgr_bg_p     db '48;2;'
str_sgr_bg_p_len = $ - str_sgr_bg_p
str_bold_off_p   db '22'
str_bold_off_p_len = $ - str_bold_off_p
str_sync_begin db 27, '[?2026h'
str_sync_begin_len = $ - str_sync_begin
str_sync_end   db 27, '[?2026l'
str_sync_end_len = $ - str_sync_end
str_ri         db 27, 'M'
str_ri_len     = $ - str_ri
str_bel        db 7
