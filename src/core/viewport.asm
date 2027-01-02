VP_READ_SIZE = 262144
VP_DRAW_READ = 32768
VP_GUTTER_W  = 8

vp_find_checkpoint:
    mov r8, [r15 + ctx.cp_count]
    test r8, r8
    jz .zero
    mov r9, qword [r15 + ctx.cp_arr + va.base]
    xor eax, eax
    lea rcx, [r8 - 1]
.bsearch:
    cmp rax, rcx
    jae .done
    mov rdx, rax
    add rdx, rcx
    inc rdx
    shr rdx, 1
    mov r10, rdx
    shl r10, 4
    mov r11, [r9 + r10 + cp.line_num]
    cmp r11, rdi
    jbe .go_right
    lea rcx, [rdx - 1]
    jmp .bsearch
.go_right:
    mov rax, rdx
    jmp .bsearch
.zero:
    xor eax, eax
.done:
    test rax, rax
    jz .ret
    mov r10, rax
    shl r10, 4
    mov r11, [r9 + r10 + cp.line_num]
.left_loop:
    test rax, rax
    jz .ret
    lea rdx, [rax - 1]
    mov r10, rdx
    shl r10, 4
    cmp [r9 + r10 + cp.line_num], r11
    jne .ret
    mov rax, rdx
    jmp .left_loop
.ret:
    ret

vp_classify_line:
    call query_classify_lvl
    cmp eax, 4
    je .ret_err
    cmp eax, 3
    je .ret_warn
    cmp eax, 2
    je .ret_info
    cmp eax, 1
    je .ret_dbg
    mov eax, TH_FG_MAIN
    ret
.ret_err:
    mov eax, TH_LVL_ERROR
    ret
.ret_warn:
    mov eax, TH_LVL_WARN
    ret
.ret_info:
    mov eax, TH_LVL_INFO
    ret
.ret_dbg:
    mov eax, TH_LVL_DEBUG
    ret

vp_read_phys_line:
    push rbx
    push rbp
    push r12
    push r13
    mov r12, rdi
    mov rdi, r12
    call vp_find_checkpoint
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov rbx, [rcx + rax + cp.byte_off]
    mov rbp, [rcx + rax + cp.line_num]

    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_READ_SIZE
    mov rcx, rbx
    call sys_pread
    cmp rax, 0
    jle .fail
    mov r8, [r15 + ctx.ui_read_buf]
    lea r9, [r8 + rax]

.skip:
    cmp rbp, r12
    jae .found_start
    cmp r8, r9
    jae .fail
    cmp byte [r8], 10
    jne .s_inc
    inc rbp
.s_inc:
    inc r8
    jmp .skip

.found_start:
    mov rbx, r8
.find_nl:
    cmp rbx, r9
    jae .eol
    cmp byte [rbx], 10
    je .eol
    inc rbx
    jmp .find_nl
.eol:
    mov rdx, rbx
    sub rdx, r8
    test rdx, rdx
    jz .ok
    cmp byte [r8 + rdx - 1], 13
    jne .ok
    dec rdx
.ok:
    mov rax, r8
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail:
    xor eax, eax
    xor edx, edx
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

vp_read_view_line:
    cmp dword [r15 + ctx.has_file], 0
    je .none
    cmp qword [r15 + ctx.total_lines], 0
    je .none
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .filter
    call vp_read_phys_line
    jmp .ansi_chk
.filter:
    call filter_find_match_line
    cmp rax, -1
    je .none
    mov rdi, rax
    call vp_read_phys_line
.ansi_chk:
    test rax, rax
    jz .none
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .ret_ok
    mov r8, [r15 + ctx.scratch_buf]
    test r8, r8
    jz .ret_ok
    mov rcx, rdx
    cmp rcx, 4096
    jbe .ac_ok
    mov rcx, 4096
.ac_ok:
    xor r9, r9
.ac_scan:
    cmp r9, rcx
    jae .ret_ok
    cmp byte [rax + r9], 27
    je .do_strip
    inc r9
    jmp .ac_scan
.do_strip:
    mov rdi, rax
    mov rsi, rdx
    mov rdx, r8
    mov ecx, 4096
    call ansi_strip_to_buf
    mov rdx, rax
    mov rax, [r15 + ctx.scratch_buf]
    test rdx, rdx
    jz .ret_ok
    cmp byte [rax + rdx - 1], 13
    jne .ret_ok
    dec rdx
.ret_ok:
    ret
.none:
    xor eax, eax
    xor edx, edx
    ret

vp_get_cur_vis_line:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .f
    mov rdi, [r15 + ctx.cur_line]
    jmp vp_read_view_line
.f:
    mov rdi, [r15 + ctx.filter_cur]
    jmp vp_read_view_line

vp_get_sel_range:
    cmp dword [r15 + ctx.sel_active], 0
    je .none
    mov rcx, [r15 + ctx.sel_anchor_line]
    mov rdx, [r15 + ctx.sel_anchor_byte]
    mov r8, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .have_cur
    mov r8, [r15 + ctx.filter_cur]
.have_cur:
    mov r9, [r15 + ctx.cur_byte]
    cmp rcx, r8
    jb .ok
    ja .swap
    cmp rdx, r9
    je .none
    jb .ok
.swap:
    xchg rcx, r8
    xchg rdx, r9
.ok:
    mov eax, 1
    ret
.none:
    xor eax, eax
    ret

vp_get_cur_line:
    cmp dword [r15 + ctx.has_file], 0
    je .none
    cmp qword [r15 + ctx.total_lines], 0
    je .none
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .filter
    mov rdi, [r15 + ctx.cur_line]
    jmp vp_read_phys_line
.filter:
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .none
    mov rdi, rax
    jmp vp_read_phys_line
.none:
    xor eax, eax
    xor edx, edx
    ret

ui_calc_gutter_w_for_lines:
    mov rax, rdi
    mov ecx, 1
.cnt:
    cmp rax, 10
    jb .done
    xor edx, edx
    mov r8d, 10
    div r8
    inc ecx
    jmp .cnt
.done:
    add ecx, 2
    cmp ecx, 6
    jge .min_ok
    mov ecx, 6
.min_ok:
    cmp ecx, 16
    jle .max_ok
    mov ecx, 16
.max_ok:
    mov eax, ecx
    ret

vp_calc_gutter_w:
    mov rdi, [r15 + ctx.total_lines]
    jmp ui_calc_gutter_w_for_lines

ui_draw_gutter_cell:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 24
    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], r8d
    mov r12, rcx
    mov r8d, TH_BG_PANEL
    mov r9d, TH_FG_MUTED
    mov ecx, 1
    call ui_fill_rect
    lea rdx, [r12 + 1]
    mov rax, rdx
    mov ecx, 1
.gn_cnt:
    cmp rax, 10
    jb .gn_done
    push rdx
    xor edx, edx
    mov r8d, 10
    div r8
    pop rdx
    inc ecx
    jmp .gn_cnt
.gn_done:
    mov edi, [rsp + 0]
    add edi, [rsp + 8]
    dec edi
    sub edi, ecx
    cmp edi, [rsp + 0]
    jge .gn_xok
    mov edi, [rsp + 0]
.gn_xok:
    mov esi, [rsp + 4]
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_PANEL
    call render_put_num
    cmp dword [rsp + 12], 0
    je .done
    mov edi, [rsp + 0]
    add edi, [rsp + 8]
    dec edi
    mov esi, [rsp + 4]
    mov edx, '>'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_PANEL
    xor r9d, r9d
    call render_put_cell
.done:
    add rsp, 24
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

vp_draw_one_line:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 80 + SYN_BUF_CAP
    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], rcx
    mov [rsp + 20], r8d
    mov dword [rsp + 36], 0
    mov r12, r9
    mov r13, [rsp + 80 + SYN_BUF_CAP + 48]
    mov rax, [rsp + 80 + SYN_BUF_CAP + 56]
    mov [rsp + 56], rax
    call vp_calc_gutter_w
    mov [rsp + 32], eax

    cmp dword [r15 + ctx.ansi_mode], 0
    jne .no_ansi
    mov rax, [r15 + ctx.scratch_buf]
    test rax, rax
    jz .no_ansi
    mov rcx, r13
    cmp rcx, 4096
    jbe .ascan_ok
    mov rcx, 4096
.ascan_ok:
    xor r8, r8
.ascan:
    cmp r8, rcx
    jae .no_ansi
    cmp byte [r12 + r8], 27
    je .do_ansi
    inc r8
    jmp .ascan
.do_ansi:
    mov rdi, r12
    mov rsi, r13
    mov rdx, rax
    mov ecx, 4096
    call ansi_strip_to_buf
    mov r12, [r15 + ctx.scratch_buf]
    mov r13, rax
    test r13, r13
    jz .no_ansi
    cmp byte [r12 + r13 - 1], 13
    jne .no_ansi
    dec r13
.no_ansi:
    mov [rsp + 40], r12
    mov [rsp + 48], r13

    mov dword [rsp + 24], TH_BG_MAIN
    mov rdi, r12
    mov rsi, r13
    call vp_classify_line
    mov [rsp + 28], eax
.sel_chk:
    cmp dword [rsp + 20], 0
    je .bg_ok
    mov dword [rsp + 24], TH_BG_SELECT
    cmp dword [rsp + 28], TH_FG_MAIN
    jne .bg_ok
    mov dword [rsp + 28], TH_FG_BRIGHT
.bg_ok:
    mov edi, [rsp + 0]
    mov esi, [rsp + 4]
    mov edx, [rsp + 32]
    mov rcx, [rsp + 12]
    mov r8d, [rsp + 20]
    call ui_draw_gutter_cell

    mov edi, [rsp + 0]
    add edi, [rsp + 32]
    mov esi, [rsp + 4]
    mov edx, [rsp + 8]
    sub edx, [rsp + 32]
    mov ecx, 1
    mov r8d, [rsp + 24]
    mov r9d, [rsp + 28]
    call ui_fill_rect

    mov ebx, [r15 + ctx.horiz_off]
    test ebx, ebx
    jz .h_ok
    xor ebp, ebp
.h_step:
    cmp ebp, ebx
    jge .h_ok
    test r13, r13
    jz .after_text
    mov rdi, r12
    mov rsi, r13
    call utf8_decode_one
    add r12, rdx
    sub r13, rdx
    cmp eax, 9
    je .h_tab
    inc ebp
    jmp .h_step
.h_tab:
    add ebp, 4
    and ebp, -4
    jmp .h_step
.h_ok:
    cmp dword [r15 + ctx.syntax_off], 0
    jne .draw_plain
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .draw_plain
    mov rdi, [rsp + 40]
    mov rsi, [rsp + 48]
    mov edx, [r15 + ctx.file_syntax]
    lea rcx, [rsp + 80]
    mov r8d, SYN_BUF_CAP
    call syntax_classify_line
    test eax, eax
    jz .draw_plain
    mov ecx, SYN_BUF_CAP
    mov rax, [rsp + 48]
    cmp rax, rcx
    ja .syn_clen_ok
    mov ecx, eax
.syn_clen_ok:
    mov r10, r12
    sub r10, [rsp + 40]
    sub rsp, 32
    mov eax, [rsp + 32 + 24]
    mov [rsp], eax
    lea rax, [rsp + 32 + 80]
    mov [rsp + 8], rax
    mov [rsp + 16], ecx
    mov [rsp + 24], r10
    mov edi, [rsp + 32 + 0]
    add edi, [rsp + 32 + 32]
    mov esi, [rsp + 32 + 4]
    mov rdx, r12
    mov rcx, r13
    mov r8d, [rsp + 32 + 8]
    sub r8d, [rsp + 32 + 32]
    mov r9d, [rsp + 32 + 28]
    call render_put_text_syntax
    add rsp, 32
    mov [rsp + 36], edx
    jmp .after_draw
.draw_plain:
    sub rsp, 16
    mov eax, [rsp + 40]
    mov [rsp], eax
    mov edi, [rsp + 16]
    add edi, [rsp + 48]
    mov esi, [rsp + 20]
    mov rdx, r12
    mov rcx, r13
    mov r8d, [rsp + 24]
    sub r8d, [rsp + 48]
    mov r9d, [rsp + 44]
    call render_put_text_bg
    add rsp, 16
    mov [rsp + 36], edx
.after_draw:

    cmp dword [r15 + ctx.query_active], 0
    je .after_text
    mov r14d, [r15 + ctx.pos_count]
    test r14d, r14d
    jz .after_text
    xor ebx, ebx
.hl_loop:
    cmp ebx, r14d
    jae .after_text
    lea rax, [r15 + ctx.pos_terms]
    mov ecx, ebx
    shl ecx, 4
    mov rdx, qword [rax + rcx + qt.ptr]
    mov ecx, dword [rax + rcx + qt.len]
    push rdx
    push rcx
    mov rdi, r12
    mov rsi, r13
    mov r8d, [r15 + ctx.case_sensitive]
    call query_find_span
    pop rcx
    pop rdx
    cmp rax, -1
    jne .hl_found
    push rdx
    push rcx
    mov rdi, rdx
    mov rsi, rcx
    call query_term_find_eq
    pop rcx
    pop rdx
    cmp rax, -1
    je .hl_next
    lea rdx, [rdx + rax + 1]
    sub rcx, rax
    dec rcx
    cmp rcx, 2
    jb .hl_find
    cmp byte [rdx], '"'
    jne .hl_find
    cmp byte [rdx + rcx - 1], '"'
    jne .hl_find
    inc rdx
    sub rcx, 2
.hl_find:
    push rdx
    push rcx
    mov rdi, r12
    mov rsi, r13
    mov r8d, [r15 + ctx.case_sensitive]
    call query_find_span
    pop rcx
    pop rdx
    cmp rax, -1
    je .hl_next
.hl_found:
    push rax
    push rcx
    mov rdi, r12
    mov rsi, rax
    call utf8_byte_to_col
    mov r11d, eax
    pop rcx
    pop rax
    mov r10d, [rsp + 8]
    sub r10d, [rsp + 32]
    cmp r11d, r10d
    jge .hl_next
    sub r10d, r11d
    sub rsp, 16
    mov dword [rsp], TH_MATCH_BG
    mov edi, [rsp + 16]
    add edi, [rsp + 48]
    add edi, r11d
    mov esi, [rsp + 20]
    lea rdx, [r12 + rax]
    mov r8d, r10d
    mov r9d, TH_MATCH_FG
    call render_put_text_bg
    add rsp, 16
.hl_next:
    inc ebx
    jmp .hl_loop

.after_text:
    call vp_get_sel_range
    test eax, eax
    jz .chk_caret
    mov r10, [rsp + 56]
    cmp r10, rcx
    jb .chk_caret
    cmp r10, r8
    ja .chk_caret
    xor r11, r11
    cmp r10, rcx
    jne .sel_b0_ok
    mov r11, rdx
.sel_b0_ok:
    mov r14, [rsp + 48]
    cmp r10, r8
    jne .sel_b1_ok
    cmp r9, r14
    jae .sel_b1_ok
    mov r14, r9
.sel_b1_ok:
    cmp r11, r14
    jae .chk_caret
    mov [rsp + 64], r11
    mov [rsp + 72], r14
    mov rdi, [rsp + 40]
    mov rsi, r11
    call utf8_byte_to_col
    mov r8d, [r15 + ctx.horiz_off]
    cmp eax, r8d
    jge .sel_vis
    mov rdi, [rsp + 40]
    mov rsi, [rsp + 48]
    mov edx, r8d
    call editor_col_to_byte
    mov [rsp + 64], rax
    mov eax, [r15 + ctx.horiz_off]
.sel_vis:
    mov rcx, [rsp + 64]
    mov rdx, [rsp + 72]
    cmp rcx, rdx
    jae .chk_caret
    sub eax, [r15 + ctx.horiz_off]
    mov r9d, [rsp + 8]
    sub r9d, [rsp + 32]
    cmp eax, r9d
    jge .chk_caret
    sub r9d, eax
    sub rsp, 16
    mov dword [rsp], TH_SEL_BG
    mov edi, [rsp + 16 + 0]
    add edi, [rsp + 16 + 32]
    add edi, eax
    mov esi, [rsp + 16 + 4]
    mov r8, [rsp + 16 + 40]
    add r8, rcx
    sub rdx, rcx
    mov rcx, rdx
    mov rdx, r8
    mov r8d, r9d
    mov r9d, TH_SEL_FG
    call render_put_text_bg
    add rsp, 16

.chk_caret:
    cmp dword [rsp + 20], 0
    je .done
    mov rcx, [r15 + ctx.cur_byte]
    mov rdx, [rsp + 48]
    cmp rcx, rdx
    jbe .cr_ok
    mov rcx, rdx
.cr_ok:
    mov [rsp + 64], rcx
    mov rdi, [rsp + 40]
    mov rsi, rcx
    call utf8_byte_to_col
    mov r8d, [r15 + ctx.horiz_off]
    cmp eax, r8d
    jl .done
    sub eax, r8d
    mov r9d, [rsp + 8]
    sub r9d, [rsp + 32]
    cmp eax, r9d
    jge .done
    mov [rsp + 72], eax
    mov rcx, [rsp + 64]
    mov rdx, [rsp + 48]
    mov rdi, [rsp + 40]
    mov eax, ' '
    cmp rcx, rdx
    jae .cr_draw
    add rdi, rcx
    mov rsi, rdx
    sub rsi, rcx
    call utf8_decode_one
    cmp eax, 9
    jne .cr_draw
    mov eax, ' '
.cr_draw:
    mov edi, [rsp + 0]
    add edi, [rsp + 32]
    add edi, [rsp + 72]
    mov esi, [rsp + 4]
    mov edx, eax
    mov ecx, TH_BG_BAR
    mov r8d, TH_ACCENT_HI
    xor r9d, r9d
    call render_put_cell

.done:
    cmp dword [rsp + 36], 0
    je .ret
    cmp dword [rsp + 8], 2
    jl .ret
    mov edi, [rsp + 0]
    add edi, [rsp + 8]
    dec edi
    mov esi, [rsp + 4]
    mov edx, 0x00BB
    mov ecx, TH_ACCENT_HI
    mov r8d, [rsp + 24]
    xor r9d, r9d
    call render_put_cell
.ret:
    add rsp, 80 + SYN_BUF_CAP
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

vp_draw_lines:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je vp_draw_filter_lines

    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 64

    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], ecx

    cmp qword [r15 + ctx.total_lines], 0
    je .done
    cmp qword [r15 + ctx.cp_count], 0
    je .done

    mov rdi, [r15 + ctx.top_line]
    call vp_find_checkpoint
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov rbx, [rcx + rax + cp.byte_off]
    mov rbp, [rcx + rax + cp.line_num]

    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_DRAW_READ
    mov rcx, rbx
    mov [rsp + 32], rbx
    call sys_pread
    cmp rax, 0
    jle .done
    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rax]
    add [rsp + 32], rax

    mov r14, [r15 + ctx.top_line]
.skip_lines:
    cmp rbp, r14
    jae .draw_init
    cmp r12, r13
    jb .skip_byte
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_DRAW_READ
    mov rcx, [rsp + 32]
    call sys_pread
    cmp rax, 0
    jle .done
    add [rsp + 32], rax
    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rax]
.skip_byte:
    cmp byte [r12], 10
    jne .skip_inc
    inc rbp
.skip_inc:
    inc r12
    jmp .skip_lines

.draw_init:
    mov dword [rsp + 16], 0
.row_loop:
    mov eax, [rsp + 16]
    cmp eax, [rsp + 12]
    jge .done
    cmp rbp, [r15 + ctx.total_lines]
    jae .done
    cmp r12, r13
    jb .have_data
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_DRAW_READ
    mov rcx, [rsp + 32]
    call sys_pread
    cmp rax, 0
    jle .done
    add [rsp + 32], rax
    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rax]
.have_data:

    mov rbx, r12
.find_eol:
    cmp rbx, r13
    jae .eol_refill
    cmp byte [rbx], 10
    je .eol_found
    inc rbx
    jmp .find_eol
.eol_refill:
    mov rax, [r15 + ctx.ui_read_buf]
    cmp r12, rax
    jbe .eol_found
    mov rcx, r13
    sub rcx, r12
    mov [rsp + 40], rcx
    mov rdi, rax
    mov rsi, r12
    rep movsb
    mov rcx, [rsp + 40]
    mov rdx, VP_READ_SIZE
    sub rdx, rcx
    test rdx, rdx
    jle .eol_eof_partial
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    add rsi, rcx
    mov rcx, [rsp + 32]
    call sys_pread
    mov rcx, [rsp + 40]
    cmp rax, 0
    jle .eol_eof_partial
    add [rsp + 32], rax
    mov r12, [r15 + ctx.ui_read_buf]
    lea rbx, [r12 + rcx]
    lea r13, [rbx + rax]
    jmp .find_eol
.eol_eof_partial:
    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rcx]
    mov rbx, r13
.eol_found:
    mov [rsp + 24], rbx
    mov rcx, rbx
    sub rcx, r12
    test rcx, rcx
    jz .no_cr
    cmp byte [r12 + rcx - 1], 13
    jne .no_cr
    dec rcx
.no_cr:
    xor r8d, r8d
    cmp rbp, [r15 + ctx.cur_line]
    sete r8b

    sub rsp, 16
    mov [rsp], rcx
    mov [rsp + 8], rbp
    mov edi, [rsp + 16]
    mov esi, [rsp + 20]
    add esi, [rsp + 32]
    mov edx, [rsp + 24]
    mov rcx, rbp
    mov r9, r12
    call vp_draw_one_line
    add rsp, 16

    mov r12, [rsp + 24]
    cmp r12, r13
    jb .next_row_go
.skip_to_nl:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_DRAW_READ
    mov rcx, [rsp + 32]
    call sys_pread
    cmp rax, 0
    jle .done
    add [rsp + 32], rax
    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rax]
.scan_rest_nl:
    cmp r12, r13
    jae .skip_to_nl
    cmp byte [r12], 10
    je .next_row_go
    inc r12
    jmp .scan_rest_nl
.next_row_go:
    inc r12
    inc rbp
    inc dword [rsp + 16]
    jmp .row_loop

.done:
    add rsp, 64
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

vp_draw_filter_lines:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 80

    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], ecx

    mov r8, [r15 + ctx.search_state]
    mov r8d, r8d
    test r8, r8
    jz .fdone
    mov r9, qword [r15 + ctx.match_prefix_arr + va.base]
    test r9, r9
    jz .fdone
    mov rdi, [r15 + ctx.filter_top]
    mov rax, [r9 + r8 * 8]
    cmp rdi, rax
    jae .fdone
    mov [rsp + 16], r8
    mov [rsp + 24], r9

    xor eax, eax
    lea rcx, [r8 - 1]
.fbs:
    cmp rax, rcx
    jae .fbs_done
    mov rdx, rax
    add rdx, rcx
    shr rdx, 1
    mov r10, [r9 + rdx * 8 + 8]
    cmp rdi, r10
    jb .fbs_l
    lea rax, [rdx + 1]
    jmp .fbs
.fbs_l:
    mov rcx, rdx
    jmp .fbs
.fbs_done:
    mov rbx, rax
    xor r13d, r13d

.fchunk:
    cmp r13d, [rsp + 12]
    jge .fdone
    cmp rbx, [rsp + 16]
    jae .fdone
    mov r9, [rsp + 24]
    mov r10, [r9 + rbx * 8]
    mov r11, [r9 + rbx * 8 + 8]
    cmp r11, r10
    jbe .fc_skip
    mov [rsp + 32], rbx
    mov [rsp + 40], r10
    mov rdi, rbx
    call filter_find_chunk_start_line
    mov rbp, rax

    mov rcx, [rsp + 32]
    shl rcx, 16
    add rcx, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    cmp qword [rsp + 32], 0
    je .fc_rd
    dec rcx
    inc rdx
.fc_rd:
    mov [rsp + 64], rcx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    call sys_pread
    cmp rax, 0
    jle .fdone

    mov r12, [r15 + ctx.ui_read_buf]
    lea rbx, [r12 + rax]
    mov r10, r12
    add r10, CHUNK_SIZE
    cmp qword [rsp + 32], 0
    je .fc_lim
    inc r10
.fc_lim:
    cmp r10, rbx
    jbe .fc_lim_ok
    mov r10, rbx
.fc_lim_ok:
    mov [rsp + 48], r10
    mov [rsp + 56], rbx

    cmp qword [rsp + 32], 0
    je .fscan
    movzx eax, byte [r12]
    inc r12
    cmp al, 10
    je .fscan
.fc_skip_first:
    cmp r12, [rsp + 48]
    jae .fc_next
    movzx eax, byte [r12]
    inc r12
    cmp al, 10
    jne .fc_skip_first
    inc rbp

.fscan:
    cmp r13d, [rsp + 12]
    jge .fdone
    cmp r12, [rsp + 48]
    jae .fc_next
    mov r14, r12
.ffnl:
    cmp r14, [rsp + 56]
    jae .fenl
    cmp byte [r14], 10
    je .fenl
    inc r14
    jmp .ffnl
.fenl:
    mov rsi, r14
    sub rsi, r12
    test rsi, rsi
    jz .fncr
    cmp byte [r12 + rsi - 1], 13
    jne .fncr
    dec rsi
.fncr:
    cmp r14, [rsp + 56]
    jne .fshort
    mov rax, [rsp + 56]
    sub rax, [r15 + ctx.ui_read_buf]
    add rax, [rsp + 64]
    cmp rax, [r15 + ctx.file_size]
    jae .fshort
    push rsi
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, r12
    sub rsi, [r15 + ctx.ui_read_buf]
    add rsi, [rsp + 8 + 64]
    call filter_match_long_line
    pop rdx
    jmp .fm_res
.fshort:
    mov rdi, r12
    push rsi
    call query_match_line
    pop rdx
.fm_res:
    test eax, eax
    jz .fnext_ln
    mov rax, [rsp + 40]
    inc qword [rsp + 40]
    cmp rax, [r15 + ctx.filter_top]
    jb .fnext_ln
    xor r8d, r8d
    cmp rax, [r15 + ctx.filter_cur]
    sete r8b
    sub rsp, 16
    mov [rsp], rdx
    mov [rsp + 8], rax
    mov edi, [rsp + 16 + 0]
    mov esi, [rsp + 16 + 4]
    add esi, r13d
    mov edx, [rsp + 16 + 8]
    mov rcx, rbp
    mov r9, r12
    call vp_draw_one_line
    add rsp, 16
    inc r13d
.fnext_ln:
    mov r12, r14
    cmp r12, [rsp + 56]
    jae .fc_next
    inc r12
    inc rbp
    jmp .fscan

.fc_next:
    mov rbx, [rsp + 32]
.fc_skip:
    inc rbx
    jmp .fchunk

.fdone:
    add rsp, 80
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
