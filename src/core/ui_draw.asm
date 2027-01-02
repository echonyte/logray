ui_calc_main_width:
    mov eax, [r15 + ctx.cols]
    cmp dword [r15 + ctx.inspector_open], 0
    je .done
    cmp eax, 60
    jl .done
    mov ecx, eax
    push rdx
    xor edx, edx
    mov r8d, 3
    div r8d
    pop rdx
    cmp eax, 28
    jge .min_ok
    mov eax, 28
.min_ok:
    mov r8d, ecx
    sub r8d, eax
    cmp r8d, 32
    jge .ok
    mov eax, ecx
    sub eax, 32
.ok:
    sub ecx, eax
    mov eax, ecx
.done:
    ret

ui_fill_rect:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 16
    mov r12d, edi
    mov r13d, esi
    mov r14d, edx
    mov ebx, ecx
    mov ebp, r8d
    mov [rsp], r9d
    xor r10d, r10d
.y_loop:
    cmp r10d, ebx
    jge .done
    xor r11d, r11d
.x_loop:
    cmp r11d, r14d
    jge .next_y
    mov [rsp + 4], r10d
    mov [rsp + 8], r11d
    lea edi, [r12d + r11d]
    lea esi, [r13d + r10d]
    mov edx, ' '
    mov ecx, [rsp]
    mov r8d, ebp
    xor r9d, r9d
    call render_put_cell
    mov r10d, [rsp + 4]
    mov r11d, [rsp + 8]
    inc r11d
    jmp .x_loop
.next_y:
    inc r10d
    jmp .y_loop
.done:
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_draw_density_bar:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12d, [r15 + ctx.cols]
    xor edi, edi
    mov esi, 1
    mov edx, r12d
    mov ecx, 1
    mov r8d, TH_BG_PANEL
    mov r9d, TH_BORDER
    call ui_fill_rect

    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    je .h_save
    cmp dword [r15 + ctx.input_mode], INPUT_EXPORT
    je .h_exp
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    je .h_open
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je .h_srch
    cmp dword [r15 + ctx.input_mode], INPUT_EDIT_FIND
    je .h_efind
    cmp dword [r15 + ctx.input_mode], INPUT_GOTO
    je .h_goto
    cmp dword [r15 + ctx.edit_mode], 0
    jne .h_edit
    cmp r12d, 102
    jl .h_view_s
    lea rdx, [ui_str_hints]
    mov ecx, ui_str_hints_len
    jmp .h_draw
.h_view_s:
    lea rdx, [ui_str_hints_s]
    mov ecx, ui_str_hints_s_len
    jmp .h_draw
.h_save:
    lea rdx, [ui_str_save_hints]
    mov ecx, ui_str_save_hints_len
    jmp .h_draw
.h_exp:
    lea rdx, [ui_str_exp_hints]
    mov ecx, ui_str_exp_hints_len
    jmp .h_draw
.h_open:
    lea rdx, [ui_str_open_hints]
    mov ecx, ui_str_open_hints_len
    jmp .h_draw
.h_srch:
    lea rdx, [ui_str_srch_hints]
    mov ecx, ui_str_srch_hints_len
    jmp .h_draw
.h_efind:
    lea rdx, [ui_str_efind_hints]
    mov ecx, ui_str_efind_hints_len
    jmp .h_draw
.h_goto:
    lea rdx, [ui_str_goto_hints]
    mov ecx, ui_str_goto_hints_len
    jmp .h_draw
.h_edit:
    cmp r12d, 100
    jl .h_edit_s
    lea rdx, [ui_str_edit_hints]
    mov ecx, ui_str_edit_hints_len
    jmp .h_draw
.h_edit_s:
    lea rdx, [ui_str_edit_hints_s]
    mov ecx, ui_str_edit_hints_s_len
.h_draw:
    sub rsp, 16
    mov dword [rsp], TH_BG_PANEL
    mov edi, 1
    mov esi, 1
    lea r8d, [r12d - 2]
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_draw_scrollbar:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 48
    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    cmp edx, 1
    jl .sb_done

    cmp dword [r15 + ctx.edit_mode], 0
    je .sb_view_src
    mov r8, [r15 + ctx.edit_ptr]
    test r8, r8
    jz .sb_done
    mov r12, [r8 + ed.doc_lines]
    mov r13, [r8 + ed.top_line]
    jmp .sb_calc
.sb_view_src:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .sb_flt
    mov r12, [r15 + ctx.total_lines]
    mov r13, [r15 + ctx.top_line]
    jmp .sb_calc
.sb_flt:
    mov r12, [r15 + ctx.total_matches]
    mov r13, [r15 + ctx.filter_top]

.sb_calc:
    mov eax, [rsp + 8]
    movsxd rcx, eax
    cmp r12, rcx
    jbe .sb_full
    mov rax, rcx
    imul rax, rcx
    xor edx, edx
    div r12
    cmp rax, 1
    jae .th_min
    mov eax, 1
.th_min:
    cmp eax, [rsp + 8]
    jle .th_ok
    mov eax, [rsp + 8]
.th_ok:
    mov [rsp + 12], eax
    mov r14d, [rsp + 8]
    sub r14d, eax
    test r14d, r14d
    jz .ty_zero
    mov rax, r12
    movsxd rcx, dword [rsp + 8]
    sub rax, rcx
    test rax, rax
    jz .ty_zero
    mov rbx, rax
    mov rax, r13
    movsxd rdx, r14d
    imul rax, rdx
    mov rdx, rbx
    shr rdx, 1
    add rax, rdx
    xor edx, edx
    div rbx
    cmp eax, r14d
    jle .ty_ok
    mov eax, r14d
.ty_ok:
    mov [rsp + 16], eax
    jmp .sb_loop
.sb_full:
    mov eax, [rsp + 8]
    mov [rsp + 12], eax
.ty_zero:
    mov dword [rsp + 16], 0

.sb_loop:
    xor ebx, ebx
.row_loop:
    cmp ebx, [rsp + 8]
    jge .sb_done

    xor r14d, r14d
    cmp dword [r15 + ctx.edit_mode], 0
    jne .pick_glyph
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .pick_glyph
    mov rcx, [r15 + ctx.chunk_count]
    test rcx, rcx
    jz .pick_glyph
    mov r8, qword [r15 + ctx.flag_arr + va.base]
    test r8, r8
    jz .pick_glyph
    movsxd rax, ebx
    imul rax, rcx
    xor edx, edx
    movsxd r9, dword [rsp + 8]
    div r9
    mov r10, rax
    lea eax, [ebx + 1]
    movsxd rax, eax
    imul rax, rcx
    xor edx, edx
    div r9
    cmp rax, r10
    ja .c1_ok
    lea rax, [r10 + 1]
.c1_ok:
    cmp rax, rcx
    jbe .c1_clamped
    mov rax, rcx
.c1_clamped:
.fl_scan:
    cmp r10, rax
    jae .pick_glyph
    or r14b, [r8 + r10]
    test r14b, 0x0F
    jnz .pick_glyph
    inc r10
    jmp .fl_scan

.pick_glyph:
    mov eax, [rsp + 16]
    cmp ebx, eax
    jl .not_thumb
    add eax, [rsp + 12]
    cmp ebx, eax
    jge .not_thumb
    mov edx, 0x2588
    mov ecx, TH_FG_MUTED
    cmp dword [r15 + ctx.sb_dragging], 0
    je .draw_cell
    mov ecx, TH_ACCENT_HI
    jmp .draw_cell
.not_thumb:
    mov edx, 0x2502
    test r14b, 0x0F
    jz .chk_warn
    mov ecx, TH_LVL_ERROR
    jmp .draw_cell
.chk_warn:
    test r14b, 0xF0
    jz .track
    mov ecx, TH_LVL_WARN
    jmp .draw_cell
.track:
    mov ecx, TH_BORDER
.draw_cell:
    mov edi, [rsp + 0]
    mov esi, [rsp + 4]
    add esi, ebx
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    inc ebx
    jmp .row_loop

.sb_done:
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_status_color:
    mov r9d, TH_LVL_INFO
    cmp dword [r15 + ctx.status_kind], ST_WARN
    jne .chk_err
    mov r9d, TH_LVL_WARN
    ret
.chk_err:
    cmp dword [r15 + ctx.status_kind], ST_ERR
    jne .done
    mov r9d, TH_LVL_ERROR
.done:
    ret

ui_draw_path_trunc:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov [rsp + 8], edi
    mov [rsp + 12], esi
    mov [rsp + 16], r8d
    mov [rsp + 20], r9d
    mov rbx, rdx
    mov r12d, ecx
    test r8d, r8d
    jle .ret
    test ecx, ecx
    jz .ret
    mov rdi, rbx
    mov esi, r12d
    call utf8_byte_to_col
    mov ecx, [rsp + 16]
    cmp rax, rcx
    jbe .plain
    cmp ecx, 5
    jl .plain
    lea r13d, [rcx - 3]
.skip:
    mov rdi, rbx
    mov esi, r12d
    call utf8_byte_to_col
    cmp rax, r13
    jbe .draw_tail
    mov rdi, rbx
    mov esi, r12d
    call utf8_decode_one
    test edx, edx
    jz .draw_tail
    mov edx, edx
    add rbx, rdx
    sub r12d, edx
    jnz .skip
.draw_tail:
    mov dword [rsp], TH_BG_BAR
    mov edi, [rsp + 8]
    mov esi, [rsp + 12]
    lea rdx, [ui_str_dots]
    mov ecx, 3
    mov r8d, 3
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    mov dword [rsp], TH_BG_BAR
    mov edi, [rsp + 8]
    add edi, 3
    mov esi, [rsp + 12]
    mov rdx, rbx
    mov ecx, r12d
    mov r8d, r13d
    mov r9d, [rsp + 20]
    call render_put_text_bg
    jmp .ret
.plain:
    mov dword [rsp], TH_BG_BAR
    mov edi, [rsp + 8]
    mov esi, [rsp + 12]
    mov rdx, rbx
    mov ecx, r12d
    mov r8d, [rsp + 16]
    mov r9d, [rsp + 20]
    call render_put_text_bg
.ret:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_draw:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 64

    mov r12d, [r15 + ctx.cols]
    mov r13d, [r15 + ctx.rows]
    mov edi, TH_BG_MAIN
    mov esi, TH_FG_MAIN
    call render_clear

    cmp r12d, 10
    jl .done
    cmp r13d, 5
    jl .done

    xor edi, edi
    xor esi, esi
    mov edx, r12d
    mov ecx, 1
    mov r8d, TH_BG_BAR
    mov r9d, TH_FG_MAIN
    call ui_fill_rect

    cmp dword [r15 + ctx.edit_mode], 0
    je .top_view_mode
    cmp dword [r15 + ctx.edit_dirty], 0
    je .ed_clean
    lea rdx, [ui_str_edit_dirty]
    mov ecx, ui_str_edit_dirty_len
    mov r9d, TH_LVL_WARN
    jmp .ed_pill_draw
.ed_clean:
    lea rdx, [ui_str_edit_pill]
    mov ecx, ui_str_edit_pill_len
    mov r9d, TH_ACCENT_HI
.ed_pill_draw:
    mov dword [rsp], TH_BG_BAR
    mov edi, 1
    xor esi, esi
    mov r8d, 9
    call render_put_text_bg

    test dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF
    jz .ed_lf
    lea rdx, [ui_str_crlf]
    mov ecx, ui_str_crlf_len
    mov r9d, TH_ACCENT_HI
    jmp .ed_eol_draw
.ed_lf:
    lea rdx, [ui_str_lf]
    mov ecx, ui_str_lf_len
    mov r9d, TH_LVL_INFO
.ed_eol_draw:
    mov dword [rsp], TH_BG_BAR
    mov edi, 11
    xor esi, esi
    mov r8d, 6
    call render_put_text_bg

    test dword [r15 + ctx.save_flags], SAVE_FLAG_BOM
    jz .ed_nobom
    lea rdx, [ui_str_bom]
    mov ecx, ui_str_bom_len
    mov r9d, TH_ACCENT_HI
    jmp .ed_bom_draw
.ed_nobom:
    lea rdx, [ui_str_utf8]
    mov ecx, ui_str_utf8_len
    mov r9d, TH_FG_MUTED
.ed_bom_draw:
    mov dword [rsp], TH_BG_BAR
    mov edi, 18
    xor esi, esi
    mov r8d, 7
    call render_put_text_bg

    test dword [r15 + ctx.save_flags], SAVE_FLAG_STRIP_ANSI
    jz .ed_kansi
    lea rdx, [ui_str_noansi]
    mov ecx, ui_str_noansi_len
    mov r9d, TH_ACCENT_HI
    jmp .ed_ansi_draw
.ed_kansi:
    lea rdx, [ui_str_ansi]
    mov ecx, ui_str_ansi_len
    mov r9d, TH_FG_MUTED
.ed_ansi_draw:
    mov dword [rsp], TH_BG_BAR
    mov edi, 26
    xor esi, esi
    mov r8d, 8
    call render_put_text_bg

    cmp r12d, 38
    jl .top_done
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz .top_done
    cmp dword [rcx + ed.new_file], 0
    je .ed_path_file
    lea rdx, [ui_str_untitled]
    mov ecx, ui_str_untitled_len
    jmp .ed_path_draw
.ed_path_file:
    mov rdx, [r15 + ctx.file_path_u8]
    mov ecx, [r15 + ctx.file_path_u8_len]
.ed_path_draw:
    mov edi, 35
    xor esi, esi
    lea r8d, [r12d - 36]
    mov r9d, TH_FG_MUTED
    call ui_draw_path_trunc
    jmp .top_done

.top_view_mode:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .pill_flt
    lea rdx, [ui_str_all]
    mov ecx, ui_str_all_len
    mov r9d, TH_FG_BRIGHT
    jmp .draw_mode_pill
.pill_flt:
    lea rdx, [ui_str_flt]
    mov ecx, ui_str_flt_len
    mov r9d, TH_ACCENT_HI
.draw_mode_pill:
    mov dword [rsp], TH_BG_BAR
    mov edi, 1
    xor esi, esi
    mov r8d, 12
    call render_put_text_bg

    mov r9d, TH_FG_MUTED
    cmp dword [r15 + ctx.case_sensitive], 0
    je .dc
    mov r9d, TH_ACCENT_HI
.dc:
    mov dword [rsp], TH_BG_BAR
    mov edi, 14
    xor esi, esi
    lea rdx, [ui_str_aa]
    mov ecx, ui_str_aa_len
    mov r8d, 5
    call render_put_text_bg

    mov r9d, TH_FG_MUTED
    test dword [r15 + ctx.lvl_filter], LVL_BIT_ERR
    jz .de
    mov r9d, TH_LVL_ERROR
.de:
    mov dword [rsp], TH_BG_BAR
    mov edi, 19
    xor esi, esi
    lea rdx, [ui_str_err]
    mov ecx, ui_str_err_len
    mov r8d, 5
    call render_put_text_bg

    mov r9d, TH_FG_MUTED
    test dword [r15 + ctx.lvl_filter], LVL_BIT_WARN
    jz .dw
    mov r9d, TH_LVL_WARN
.dw:
    mov dword [rsp], TH_BG_BAR
    mov edi, 24
    xor esi, esi
    lea rdx, [ui_str_wrn]
    mov ecx, ui_str_wrn_len
    mov r8d, 5
    call render_put_text_bg

    mov r9d, TH_FG_MUTED
    test dword [r15 + ctx.lvl_filter], LVL_BIT_INFO
    jz .di
    mov r9d, TH_LVL_INFO
.di:
    mov dword [rsp], TH_BG_BAR
    mov edi, 29
    xor esi, esi
    lea rdx, [ui_str_inf]
    mov ecx, ui_str_inf_len
    mov r8d, 5
    call render_put_text_bg

    mov r9d, TH_FG_MUTED
    lea rdx, [ui_str_tail]
    mov ecx, ui_str_tail_len
    cmp dword [r15 + ctx.is_pipe], 0
    je .dt_chk
    cmp dword [r15 + ctx.pipe_eof], 0
    je .dt_chk
    lea rdx, [ui_str_eof]
    mov ecx, ui_str_eof_len
    jmp .dt
.dt_chk:
    cmp dword [r15 + ctx.tail_active], 0
    je .dt
    mov r9d, TH_LVL_INFO
    cmp dword [r15 + ctx.tail_paused], 0
    je .dt
    mov r9d, TH_LVL_WARN
    lea rdx, [ui_str_pause]
    mov ecx, ui_str_pause_len
.dt:
    mov dword [rsp], TH_BG_BAR
    mov edi, 35
    xor esi, esi
    mov r8d, 7
    call render_put_text_bg

    cmp dword [r15 + ctx.has_file], 0
    je .top_done
    cmp r12d, 45
    jl .top_done
    mov edi, 43
    xor esi, esi
    mov rdx, [r15 + ctx.file_path_u8]
    mov ecx, [r15 + ctx.file_path_u8_len]
    lea r8d, [r12d - 44]
    mov r9d, TH_FG_MUTED
    call ui_draw_path_trunc
.top_done:

    call ui_draw_density_bar

    call ui_calc_main_width
    mov r14d, eax
    cmp r14d, r12d
    jge .main_box
    mov eax, r12d
    sub eax, r14d
    mov ebx, r14d

    mov edi, ebx
    mov esi, 2
    mov edx, eax
    lea ecx, [r13d - 3]
    mov r8d, TH_BG_PANEL
    mov r9d, TH_FG_MAIN
    call ui_fill_rect

    mov edi, ebx
    mov esi, 2
    mov edx, r12d
    sub edx, ebx
    lea ecx, [r13d - 3]
    mov r8d, TH_BORDER
    mov r9d, TH_BG_PANEL
    call render_box

    mov r8d, r12d
    sub r8d, ebx
    sub r8d, 3
    lea rdx, [ui_str_insp]
    mov ecx, ui_str_insp_len
    cmp r8d, ui_str_insp_len
    jge .insp_hdr_go
    lea rdx, [ui_str_insp_s]
    mov ecx, ui_str_insp_s_len
.insp_hdr_go:
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 2
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg

    cmp dword [r15 + ctx.has_file], 0
    je .insp_clr
    call vp_get_cur_line
    test rax, rax
    jnz .icp_have
.insp_clr:
    mov dword [r15 + ctx.insp_field_count], 0
    jmp .main_box
.icp_have:
    mov rdi, [r15 + ctx.insp_line_buf]
    test rdi, rdi
    jz .main_box
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .icp_raw
    mov rdi, rax
    mov rsi, rdx
    mov rdx, [r15 + ctx.insp_line_buf]
    mov ecx, 4000
    call ansi_strip_to_buf
    mov [r15 + ctx.insp_line_len], eax
    jmp .icp_parse
.icp_raw:
    mov rcx, rdx
    cmp rcx, 4000
    jbe .icp_ok
    mov rcx, 4000
.icp_ok:
    mov [r15 + ctx.insp_line_len], ecx
    mov rsi, rax
    mov rdi, [r15 + ctx.insp_line_buf]
    rep movsb

.icp_parse:
    mov rdi, [r15 + ctx.insp_line_buf]
    mov esi, [r15 + ctx.insp_line_len]
    mov rdx, [r15 + ctx.insp_fields_buf]
    test rdx, rdx
    jz .main_box
    mov ecx, MAX_FIELDS
    call parse_line_fields
    mov [r15 + ctx.insp_field_count], eax

    mov r10d, r12d
    sub r10d, ebx
    sub r10d, 3
    cmp r10d, 4
    jl .main_box
    mov [rsp + 28], r10d

    mov rsi, [r15 + ctx.insp_line_buf]
    mov ecx, [r15 + ctx.insp_line_len]
    mov [rsp + 16], rsi
    mov [rsp + 24], ecx
    mov dword [rsp + 32], 0
.insp_wrap_row:
    mov eax, [rsp + 32]
    cmp eax, 4
    jge .insp_after_wrap
    lea ecx, [eax + 4]
    lea edx, [r13d - 2]
    cmp ecx, edx
    jge .insp_after_wrap
    mov ecx, [rsp + 24]
    test ecx, ecx
    jz .insp_after_wrap
    mov rsi, [rsp + 16]
    mov r10d, [rsp + 28]
    xor r11d, r11d
    mov [rsp + 40], rsi
    mov [rsp + 48], ecx
.iw_step:
    cmp dword [rsp + 48], 0
    je .iw_emit
    mov rdi, [rsp + 40]
    mov esi, [rsp + 48]
    call utf8_decode_one
    cmp eax, 9
    je .iw_tab
    lea ecx, [r11d + 1]
    cmp ecx, [rsp + 28]
    jg .iw_emit
    mov r11d, ecx
    add [rsp + 40], rdx
    sub [rsp + 48], edx
    jmp .iw_step
.iw_tab:
    mov ecx, r11d
    add ecx, 4
    and ecx, -4
    cmp ecx, [rsp + 28]
    jg .iw_emit
    mov r11d, ecx
    add [rsp + 40], rdx
    sub [rsp + 48], edx
    jmp .iw_step
.iw_emit:
    mov rcx, [rsp + 40]
    sub rcx, [rsp + 16]
    test rcx, rcx
    jnz .iw_draw
    mov rdi, [rsp + 16]
    mov esi, [rsp + 24]
    call utf8_decode_one
    mov rcx, rdx
    add [rsp + 40], rdx
    sub [rsp + 48], edx
.iw_draw:
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 4
    add esi, [rsp + 32]
    mov rdx, [rsp + 16]
    mov r8d, [rsp + 28]
    mov r9d, TH_FG_MAIN
    call render_put_text_bg
    mov rax, [rsp + 40]
    mov [rsp + 16], rax
    mov eax, [rsp + 48]
    mov [rsp + 24], eax
    inc dword [rsp + 32]
    jmp .insp_wrap_row
.insp_after_wrap:
    cmp dword [rsp + 32], 0
    je .insp_hdr_f
    cmp dword [rsp + 24], 0
    je .insp_hdr_f
    mov edi, ebx
    add edi, 2
    add edi, [rsp + 28]
    dec edi
    mov esi, 3
    add esi, [rsp + 32]
    mov edx, 0x00BB
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_PANEL
    xor r9d, r9d
    call render_put_cell
.insp_hdr_f:
    lea ecx, [r13d - 2]
    cmp ecx, 9
    jle .main_box
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 9
    lea rdx, [ui_str_fields]
    mov ecx, ui_str_fields_len
    mov r8d, [rsp + 28]
    mov r9d, TH_ACCENT_HI
    call render_put_text_bg

    cmp dword [r15 + ctx.insp_field_count], 0
    jne .insp_have_f
    lea ecx, [r13d - 2]
    cmp ecx, 10
    jle .main_box
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 10
    lea rdx, [ui_str_no_fields]
    mov ecx, ui_str_no_fields_len
    mov r8d, [rsp + 28]
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    jmp .main_box

.insp_have_f:
    xor r11d, r11d
.fld_loop:
    cmp r11d, [r15 + ctx.insp_field_count]
    jge .main_box
    lea eax, [r11d + 10]
    lea ecx, [r13d - 2]
    cmp eax, ecx
    jge .main_box
    mov r8, [r15 + ctx.insp_fields_buf]
    mov r9d, r11d
    shl r9d, 5
    add r8, r9
    mov [rsp + 16], r8
    mov [rsp + 24], r11d

    mov r10d, [rsp + 28]
    mov eax, r10d
    shr eax, 1
    cmp eax, 4
    jge .km_min
    mov eax, 4
.km_min:
    cmp eax, 14
    jle .km_max
    mov eax, 14
.km_max:
    cmp eax, r10d
    jle .km_ok
    mov eax, r10d
.km_ok:
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    lea esi, [r11d + 10]
    mov rdx, qword [r8 + fld.kptr]
    mov ecx, dword [r8 + fld.klen]
    mov r8d, eax
    mov r9d, TH_JSON_KEY
    call render_put_text_bg
    mov [rsp + 32], eax

    mov r8, [rsp + 16]
    mov r11d, [rsp + 24]
    mov r10d, [rsp + 28]
    mov eax, [rsp + 32]
    lea ecx, [eax + 1]
    cmp ecx, r10d
    jge .fld_next
    lea edi, [ebx + 2 + eax]
    lea esi, [r11d + 10]
    mov edx, ':'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_PANEL
    xor r9d, r9d
    call render_put_cell

    mov r8, [rsp + 16]
    mov r11d, [rsp + 24]
    mov r10d, [rsp + 28]
    mov eax, [rsp + 32]
    mov r9d, TH_JSON_STR
    cmp dword [r8 + fld.kind], FLD_NUM
    jne .fk_bool
    mov r9d, TH_JSON_NUM
    jmp .fk_draw
.fk_bool:
    cmp dword [r8 + fld.kind], FLD_BOOL
    jne .fk_draw
    mov r9d, TH_JSON_BOOL
.fk_draw:
    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + eax + 4]
    lea esi, [r11d + 10]
    mov rdx, qword [r8 + fld.vptr]
    mov ecx, dword [r8 + fld.vlen]
    mov r8d, r10d
    sub r8d, eax
    sub r8d, 2
    cmp r8d, 1
    jl .fld_next
    call render_put_text_bg
.fld_next:
    mov r11d, [rsp + 24]
    inc r11d
    jmp .fld_loop

.main_box:
    xor edi, edi
    mov esi, 2
    mov edx, r14d
    lea ecx, [r13d - 3]
    mov r8d, TH_BORDER
    mov r9d, TH_BG_MAIN
    call render_box

    cmp dword [r15 + ctx.edit_mode], 0
    jne .draw_edit_vp
    cmp dword [r15 + ctx.has_file], 0
    je .draw_welcome

    cmp dword [r15 + ctx.file_warning], WARN_NONE
    je .draw_vp
    cmp dword [r15 + ctx.warn_dismissed], 0
    jne .draw_vp
    cmp dword [r15 + ctx.file_warning], WARN_ARCHIVE
    je .w_arch
    cmp dword [r15 + ctx.file_warning], WARN_UTF16
    je .w_u16
    lea rdx, [ui_str_w_bin]
    mov ecx, ui_str_w_bin_len
    jmp .w_draw
.w_arch:
    lea rdx, [ui_str_w_arch]
    mov ecx, ui_str_w_arch_len
    jmp .w_draw
.w_u16:
    lea rdx, [ui_str_w_u16]
    mov ecx, ui_str_w_u16_len
.w_draw:
    mov dword [rsp], TH_BG_MAIN
    mov edi, 3
    mov esi, 5
    lea r8d, [r14d - 5]
    mov r9d, TH_LVL_WARN
    call render_put_text_bg
    jmp .draw_status

.draw_vp:
    cmp r14d, 16
    jl .draw_vp_narrow
    lea eax, [r13d - 5]
    cmp eax, 2
    jl .draw_vp_narrow
    mov edi, 1
    mov esi, 3
    lea edx, [r14d - 3]
    mov ecx, eax
    call vp_draw_lines
    lea edi, [r14d - 2]
    mov esi, 3
    lea edx, [r13d - 5]
    call ui_draw_scrollbar
    jmp .draw_status
.draw_vp_narrow:
    mov edi, 1
    mov esi, 3
    lea edx, [r14d - 2]
    lea ecx, [r13d - 5]
    call vp_draw_lines
    jmp .draw_status

.draw_edit_vp:
    cmp r14d, 16
    jl .draw_edit_narrow
    lea eax, [r13d - 5]
    cmp eax, 2
    jl .draw_edit_narrow
    mov edi, 1
    mov esi, 3
    lea edx, [r14d - 3]
    mov ecx, eax
    call editor_ui_draw_viewport
    lea edi, [r14d - 2]
    mov esi, 3
    lea edx, [r13d - 5]
    call ui_draw_scrollbar
    jmp .draw_status
.draw_edit_narrow:
    mov edi, 1
    mov esi, 3
    lea edx, [r14d - 2]
    lea ecx, [r13d - 5]
    call editor_ui_draw_viewport
    jmp .draw_status

.draw_welcome:
    mov dword [rsp], TH_BG_MAIN
    mov edi, 3
    mov esi, 4
    lea rdx, [ui_str_ready]
    mov ecx, ui_str_ready_len
    lea r8d, [r14d - 5]
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg

    mov dword [rsp], TH_BG_MAIN
    mov edi, 3
    mov esi, 6
    lea rdx, [ui_str_usage]
    mov ecx, ui_str_usage_len
    lea r8d, [r14d - 5]
    mov r9d, TH_ACCENT_HI
    call render_put_text_bg

    mov dword [rsp], TH_BG_MAIN
    mov edi, 3
    mov esi, 8
    lea rdx, [ui_str_keys]
    mov ecx, ui_str_keys_len
    lea r8d, [r14d - 5]
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    cmp dword [r15 + ctx.recent_count], 0
    je .draw_status
    mov dword [rsp], TH_BG_MAIN
    mov edi, 3
    mov esi, 10
    lea rdx, [ui_str_recent]
    mov ecx, ui_str_recent_len
    lea r8d, [r14d - 5]
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg
    xor r11d, r11d
.rec_loop:
    cmp r11d, [r15 + ctx.recent_count]
    jge .draw_status
    lea eax, [r11d + 11]
    lea ecx, [r13d - 2]
    cmp eax, ecx
    jge .draw_status
    lea edx, [r11d + '1']
    mov edi, 3
    lea esi, [r11d + 11]
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    mov edi, 4
    lea esi, [r11d + 11]
    mov edx, '.'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    mov eax, r11d
    imul eax, RECENT_STRIDE
    mov rdx, [r15 + ctx.recent_buf]
    add rdx, rax
    mov ecx, [r15 + ctx.recent_lens + r11 * 4]
    mov dword [rsp], TH_BG_MAIN
    mov edi, 6
    lea esi, [r11d + 11]
    lea r8d, [r14d - 8]
    mov r9d, TH_FG_MAIN
    mov [rsp + 16], r11d
    call render_put_text_bg
    mov r11d, [rsp + 16]
    inc r11d
    jmp .rec_loop

.draw_status:
    xor edi, edi
    lea esi, [r13d - 1]
    mov edx, r12d
    mov ecx, 1
    mov r8d, TH_BG_BAR
    mov r9d, TH_FG_MUTED
    call ui_fill_rect

    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    je .normal_status
    xor edi, edi
    lea esi, [r13d - 1]
    mov edx, r12d
    mov ecx, 1
    mov r8d, TH_BG_SELECT
    mov r9d, TH_FG_BRIGHT
    call ui_fill_rect

    cmp dword [r15 + ctx.input_mode], INPUT_CONFIRM_EXIT
    je .p_confirm
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    je .p_open
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je .p_srch
    cmp dword [r15 + ctx.input_mode], INPUT_EDIT_FIND
    je .p_srch
    cmp dword [r15 + ctx.input_mode], INPUT_EXPORT
    je .p_exp_out
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    je .p_exp
    lea rdx, [ui_str_goto_p]
    mov ecx, ui_str_goto_p_len
    jmp .p_draw
.p_confirm:
    mov dword [rsp], TH_BG_SELECT
    mov edi, 1
    lea esi, [r13d - 1]
    lea rdx, [ui_str_confirm]
    mov ecx, ui_str_confirm_len
    lea r8d, [r12d - 2]
    mov r9d, TH_LVL_WARN
    call render_put_text_bg
    jmp .after_status
.p_exp_out:
    mov dword [rsp], TH_BG_SELECT
    xor edi, edi
    lea esi, [r13d - 1]
    lea rdx, [ui_str_exp_out_p]
    mov ecx, ui_str_exp_out_p_len
    mov r8d, 8
    mov r9d, TH_ACCENT_HI
    call render_put_text_bg
    jmp .p_text
.p_exp:
    lea rdx, [ui_str_exp_p]
    mov ecx, ui_str_exp_p_len
    jmp .p_draw
.p_open:
    lea rdx, [ui_str_open_p]
    mov ecx, ui_str_open_p_len
    jmp .p_draw
.p_srch:
    lea rdx, [ui_str_srch_p]
    mov ecx, ui_str_srch_p_len
.p_draw:
    mov dword [rsp], TH_BG_SELECT
    mov edi, 1
    lea esi, [r13d - 1]
    mov r8d, 8
    mov r9d, TH_ACCENT_HI
    call render_put_text_bg
.p_text:

    mov rdx, [r15 + ctx.input_buf]
    mov ecx, [r15 + ctx.input_len]
    lea r8d, [r12d - 10]
    cmp r8d, 1
    jl .after_status
    cmp ecx, r8d
    jbe .in_vis_ok
    mov eax, ecx
    sub eax, r8d
    add rdx, rax
    mov ecx, r8d
.in_skip_cont:
    test ecx, ecx
    jz .in_vis_ok
    movzx eax, byte [rdx]
    and eax, 0xC0
    cmp eax, 0x80
    jne .in_vis_ok
    inc rdx
    dec ecx
    jmp .in_skip_cont
.in_vis_ok:
    mov dword [rsp], TH_BG_SELECT
    mov edi, 8
    lea esi, [r13d - 1]
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg
    lea edi, [8 + eax]
    lea esi, [r13d - 1]
    mov edx, '_'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_SELECT
    xor r9d, r9d
    call render_put_cell
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    jne .p_exp_ph
    cmp dword [r15 + ctx.status_msg_len], 0
    je .p_exp_ph
    cmp r12d, 40
    jl .p_exp_ph
    mov ecx, [r15 + ctx.status_msg_len]
    cmp ecx, 20
    jbe .ps_len
    mov ecx, 20
.ps_len:
    mov dword [rsp], TH_BG_SELECT
    mov r8d, ecx
    mov edi, r12d
    sub edi, ecx
    dec edi
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.status_msg]
    call ui_status_color
    call render_put_text_bg
.p_exp_ph:
    cmp dword [r15 + ctx.input_mode], INPUT_EXPORT
    jne .after_status
    cmp dword [r15 + ctx.input_len], 0
    jne .after_status
    cmp r12d, 11
    jle .after_status
    mov dword [rsp], TH_BG_SELECT
    mov edi, 9
    lea esi, [r13d - 1]
    lea rdx, [ui_str_exp_def]
    mov ecx, ui_str_exp_def_len
    lea r8d, [r12d - 10]
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    jmp .after_status

.normal_status:
    cmp dword [r15 + ctx.edit_mode], 0
    jne .status_edit_mode
    cmp dword [r15 + ctx.has_file], 0
    je .status_no_file
    mov dword [rsp], TH_BG_BAR
    mov edi, 1
    lea esi, [r13d - 1]
    lea rdx, [ui_str_lines]
    mov ecx, ui_str_lines_len
    mov r8d, 6
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov edi, 8
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.total_lines]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_BAR
    call render_put_num

    mov dword [rsp], TH_BG_BAR
    mov edi, 20
    lea esi, [r13d - 1]
    lea rdx, [ui_str_cur]
    mov ecx, ui_str_cur_len
    mov r8d, 5
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov edi, 26
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.total_lines]
    test rdx, rdx
    jz .cl_zero
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .cl_all
    cmp qword [r15 + ctx.total_matches], 0
    je .cl_all
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .cl_all
    lea rdx, [rax + 1]
    mov edi, 26
    lea esi, [r13d - 1]
    jmp .cl_zero
.cl_all:
    mov rdx, [r15 + ctx.cur_line]
    inc rdx
.cl_zero:
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_BAR
    call render_put_num

    cmp dword [r15 + ctx.query_active], 0
    je .st_idx_chk
    mov dword [rsp], TH_BG_BAR
    mov edi, 37
    lea esi, [r13d - 1]
    lea rdx, [ui_str_match]
    mov ecx, ui_str_match_len
    mov r8d, 6
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov rdx, [r15 + ctx.total_matches]
    test rdx, rdx
    jz .m_zero
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .m_flt
    mov rdx, [r15 + ctx.cur_match_idx]
    inc rdx
    jmp .m_zero
.m_flt:
    mov rdx, [r15 + ctx.filter_cur]
    inc rdx
.m_zero:
    mov edi, 44
    lea esi, [r13d - 1]
    mov ecx, TH_MATCH_FG
    mov r8d, TH_BG_BAR
    call render_put_num
    lea ebx, [44 + eax]

    mov edi, ebx
    lea esi, [r13d - 1]
    mov edx, '/'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell

    lea edi, [ebx + 1]
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.total_matches]
    mov ecx, TH_MATCH_FG
    mov r8d, TH_BG_BAR
    call render_put_num

.st_idx_chk:
    cmp r12d, 52
    jl .status_simd
    cmp dword [r15 + ctx.status_msg_len], 0
    je .st_pipe_lim
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 26]
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.status_msg]
    mov ecx, [r15 + ctx.status_msg_len]
    mov r8d, 19
    call ui_status_color
    call render_put_text_bg
    jmp .status_simd
.st_pipe_lim:
    cmp dword [r15 + ctx.pipe_limit_hit], 0
    je .st_rdy
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 15]
    lea esi, [r13d - 1]
    lea rdx, [ui_str_pipe_lim]
    mov ecx, ui_str_pipe_lim_len
    mov r8d, 7
    mov r9d, TH_LVL_WARN
    call render_put_text_bg
    jmp .status_simd
.st_rdy:
    cmp dword [r15 + ctx.index_done], 0
    je .st_idx
    cmp dword [r15 + ctx.is_pipe], 0
    jne .st_rdy_plain
    cmp r12d, 64
    jl .st_rdy_plain
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 21]
    lea esi, [r13d - 1]
    lea rdx, [ui_str_rdy]
    mov ecx, ui_str_rdy_len
    mov r8d, 5
    mov r9d, TH_LVL_INFO
    call render_put_text_bg

    mov rax, [r15 + ctx.index_ms]
    cmp rax, 1000
    jae .st_rdy_sec
    mov rdx, rax
    lea edi, [r12d - 15]
    lea esi, [r13d - 1]
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    call render_put_num
    lea ebx, [r12d - 15 + eax]
    mov edi, ebx
    lea esi, [r13d - 1]
    mov edx, 'm'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    lea edi, [ebx + 1]
    lea esi, [r13d - 1]
    mov edx, 's'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    jmp .status_simd

.st_rdy_sec:
    xor edx, edx
    mov ecx, 100
    div rcx
    xor edx, edx
    mov ecx, 10
    div rcx
    cmp rax, 9999
    jbe .st_sec_ok
    mov eax, 9999
.st_sec_ok:
    mov ebp, edx
    mov rdx, rax
    lea edi, [r12d - 15]
    lea esi, [r13d - 1]
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    call render_put_num
    lea ebx, [r12d - 15 + eax]
    mov edi, ebx
    lea esi, [r13d - 1]
    mov edx, '.'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    lea edi, [ebx + 1]
    lea esi, [r13d - 1]
    lea edx, [ebp + '0']
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    lea edi, [ebx + 2]
    lea esi, [r13d - 1]
    mov edx, 's'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    jmp .status_simd

.st_rdy_plain:
    lea rdx, [ui_str_rdy]
    mov ecx, ui_str_rdy_len
    mov r9d, TH_LVL_INFO
    jmp .st_draw
.st_idx:
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 15]
    lea esi, [r13d - 1]
    lea rdx, [ui_str_idx]
    mov ecx, ui_str_idx_len
    mov r8d, 3
    mov r9d, TH_LVL_WARN
    call render_put_text_bg

    mov rax, [r15 + ctx.indexed_bytes]
    mov rcx, [r15 + ctx.file_size]
    test rcx, rcx
    jz .idx_pct_z
    cmp rax, rcx
    jae .idx_pct_99
    mov r8, 0x00FFFFFFFFFFFFFF
    cmp rcx, r8
    jbe .idx_pct_div
    shr rax, 10
    shr rcx, 10
    test rcx, rcx
    jz .idx_pct_z
.idx_pct_div:
    imul rax, 100
    xor edx, edx
    div rcx
    cmp eax, 99
    jbe .idx_pct_draw
.idx_pct_99:
    mov eax, 99
    jmp .idx_pct_draw
.idx_pct_z:
    xor eax, eax
.idx_pct_draw:
    mov edx, eax
    lea edi, [r12d - 11]
    lea esi, [r13d - 1]
    mov ecx, TH_LVL_WARN
    mov r8d, TH_BG_BAR
    call render_put_num
    lea edi, [r12d - 11 + eax]
    lea esi, [r13d - 1]
    mov edx, '%'
    mov ecx, TH_LVL_WARN
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell
    jmp .status_simd
.st_draw:
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 14]
    lea esi, [r13d - 1]
    mov r8d, 6
    call render_put_text_bg
    jmp .status_simd

.status_edit_mode:
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .status_no_file
    mov dword [rsp], TH_BG_BAR
    mov edi, 1
    lea esi, [r13d - 1]
    lea rdx, [ui_str_lines]
    mov ecx, ui_str_lines_len
    mov r8d, 6
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov edi, 8
    lea esi, [r13d - 1]
    mov rdx, [rbx + ed.doc_lines]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_BAR
    call render_put_num

    mov dword [rsp], TH_BG_BAR
    mov edi, 20
    lea esi, [r13d - 1]
    lea rdx, [ui_str_ln]
    mov ecx, ui_str_ln_len
    mov r8d, 3
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov edi, 24
    lea esi, [r13d - 1]
    mov rdx, [rbx + ed.cur_line]
    inc rdx
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_BAR
    call render_put_num

    mov dword [rsp], TH_BG_BAR
    mov edi, 35
    lea esi, [r13d - 1]
    lea rdx, [ui_str_col]
    mov ecx, ui_str_col_len
    mov r8d, 4
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    xor edx, edx
    cmp qword [rbx + ed.cur_byte], 0
    je .sc_draw
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .sc_ok
    mov rcx, rdx
.sc_ok:
    mov rdi, rax
    mov rsi, rcx
    call utf8_byte_to_col
    mov rdx, rax
.sc_draw:
    inc rdx
    mov edi, 40
    lea esi, [r13d - 1]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_BAR
    call render_put_num

    cmp dword [r15 + ctx.status_msg_len], 0
    je .se_tag
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 26]
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.status_msg]
    mov ecx, [r15 + ctx.status_msg_len]
    mov r8d, 19
    call ui_status_color
    call render_put_text_bg
    jmp .status_simd
.se_tag:
    cmp dword [r15 + ctx.edit_dirty], 0
    je .se_clean
    lea rdx, [ui_str_edit_st_d]
    mov ecx, ui_str_edit_st_d_len
    mov r9d, TH_LVL_WARN
    jmp .se_draw
.se_clean:
    lea rdx, [ui_str_edit_st]
    mov ecx, ui_str_edit_st_len
    mov r9d, TH_ACCENT_HI
.se_draw:
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 14]
    lea esi, [r13d - 1]
    mov r8d, 6
    call render_put_text_bg
    jmp .status_simd

.status_no_file:
    mov dword [rsp], TH_BG_BAR
    mov edi, 1
    lea esi, [r13d - 1]
    lea rdx, [ui_str_sz_pfx]
    mov ecx, ui_str_sz_pfx_len
    mov r8d, 14
    mov r9d, TH_FG_MUTED
    call render_put_text_bg

    mov edi, 15
    lea esi, [r13d - 1]
    mov edx, r12d
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_BAR
    call render_put_num
    lea ebx, [15 + eax + 1]

    mov edi, ebx
    lea esi, [r13d - 1]
    mov edx, 'x'
    mov ecx, TH_FG_MUTED
    mov r8d, TH_BG_BAR
    xor r9d, r9d
    call render_put_cell

    lea edi, [ebx + 2]
    lea esi, [r13d - 1]
    mov edx, r13d
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_BAR
    call render_put_num

    cmp dword [r15 + ctx.status_msg_len], 0
    je .status_simd
    cmp r12d, 52
    jl .status_simd
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 26]
    lea esi, [r13d - 1]
    mov rdx, [r15 + ctx.status_msg]
    mov ecx, [r15 + ctx.status_msg_len]
    mov r8d, 19
    call ui_status_color
    call render_put_text_bg

.status_simd:
    cmp dword [r15 + ctx.simd_level], 2
    je .s_avx2
    lea rdx, [ui_str_sse2]
    mov ecx, ui_str_sse2_len
    jmp .s_draw
.s_avx2:
    lea rdx, [ui_str_avx2]
    mov ecx, ui_str_avx2_len
.s_draw:
    mov dword [rsp], TH_BG_BAR
    lea edi, [r12d - 6]
    lea esi, [r13d - 1]
    mov r8d, 5
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
.after_status:

    cmp dword [r15 + ctx.debug_overlay], 0
    je .done
    cmp r12d, 36
    jl .done
    cmp r13d, 12
    jl .done

    lea ebx, [r12d - 32]
    mov edi, ebx
    mov esi, 3
    mov edx, 30
    mov ecx, 8
    mov r8d, TH_BG_PANEL
    mov r9d, TH_FG_BRIGHT
    call ui_fill_rect

    mov edi, ebx
    mov esi, 3
    mov edx, 30
    mov ecx, 8
    mov r8d, TH_ACCENT
    mov r9d, TH_BG_PANEL
    call render_box

    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 4
    lea rdx, [ui_str_dbg_f]
    mov ecx, ui_str_dbg_f_len
    mov r8d, 10
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    lea edi, [ebx + 10]
    mov esi, 4
    mov rdx, [r15 + ctx.frame_count]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    call render_put_num

    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 5
    lea rdx, [ui_str_dbg_d]
    mov ecx, ui_str_dbg_d_len
    mov r8d, 10
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    lea edi, [ebx + 10]
    mov esi, 5
    mov rdx, [r15 + ctx.dirty_cells]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    call render_put_num

    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 6
    lea rdx, [ui_str_dbg_b]
    mov ecx, ui_str_dbg_b_len
    mov r8d, 10
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    lea edi, [ebx + 10]
    mov esi, 6
    mov rdx, [r15 + ctx.last_frame_bytes]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    call render_put_num

    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 7
    lea rdx, [ui_str_dbg_m]
    mov ecx, ui_str_dbg_m_len
    mov r8d, 10
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    lea edi, [ebx + 10]
    mov esi, 7
    mov edx, [r15 + ctx.mouse_x]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    call render_put_num
    lea edi, [ebx + 16]
    mov esi, 7
    mov edx, [r15 + ctx.mouse_y]
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    call render_put_num

    mov dword [rsp], TH_BG_PANEL
    lea edi, [ebx + 2]
    mov esi, 8
    lea rdx, [ui_str_dbg_k]
    mov ecx, ui_str_dbg_k_len
    mov r8d, 10
    mov r9d, TH_FG_MUTED
    call render_put_text_bg
    lea edi, [ebx + 10]
    mov esi, 8
    mov edx, [r15 + ctx.last_char]
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_PANEL
    call render_put_hex32

    lea edi, [ebx + 22]
    mov esi, 8
    mov edx, [r15 + ctx.last_char]
    test edx, edx
    jz .done
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_PANEL
    xor r9d, r9d
    call render_put_cell

.done:
    add rsp, 64
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_str_all         db '[All|filter]'
ui_str_all_len     = $ - ui_str_all
ui_str_flt         db '[all|Filter]'
ui_str_flt_len     = $ - ui_str_flt
ui_str_wrapped     db 'wrapped'
ui_str_wrapped_len = $ - ui_str_wrapped
ui_str_aa          db '[Aa]'
ui_str_aa_len      = $ - ui_str_aa
ui_str_err         db '[ERR]'
ui_str_err_len     = $ - ui_str_err
ui_str_wrn         db '[WRN]'
ui_str_wrn_len     = $ - ui_str_wrn
ui_str_inf         db '[INF]'
ui_str_inf_len     = $ - ui_str_inf
ui_str_tail        db '[Tail]'
ui_str_tail_len    = $ - ui_str_tail
ui_str_hints       db 'jk/hl:move  /:find  Tab:filter  ^C:copy  F4:edit  f:tail  i:info  x:export  ^O:open  q:close ^Q:quit'
ui_str_hints_len   = $ - ui_str_hints
ui_str_hints_s     db '/:find Tab:flt ^C:copy F4:edit f:tail i:info x:exp ^O:open q:close ^Q:quit'
ui_str_hints_s_len = $ - ui_str_hints_s
ui_str_edit_hints  db '^S:save ^F:find ^G:goto ^Z/^Y:undo/redo ^X/^C/^V:cut/cp/pst ^O:open F4/^E:view ^Q:quit'
ui_str_edit_hints_len = $ - ui_str_edit_hints
ui_str_edit_hints_s db '^S:save ^F:find ^G:goto ^Z/^Y:undo/redo ^C/^V:cp/pst F4/^E:view ^Q:quit'
ui_str_edit_hints_s_len = $ - ui_str_edit_hints_s
ui_str_save_hints  db 'Enter:save  Tab:complete  ^L:LF/CRLF  ^B:BOM  ^A:ANSI  ^U:clear  Esc:cancel'
ui_str_save_hints_len = $ - ui_str_save_hints
ui_str_exp_hints   db 'Enter:export (empty=logray_export.log)  Tab:complete  ^U:clear  Esc:cancel'
ui_str_exp_hints_len = $ - ui_str_exp_hints
ui_str_open_hints  db 'Enter:open  Tab:complete  ^U:clear  Esc:cancel'
ui_str_open_hints_len = $ - ui_str_open_hints
ui_str_srch_hints  db 'Enter:find  Tab:All/Filter  ^U:clear  Esc:cancel'
ui_str_srch_hints_len = $ - ui_str_srch_hints
ui_str_efind_hints db 'Enter:find  ^U:clear  Esc:cancel'
ui_str_efind_hints_len = $ - ui_str_efind_hints
ui_str_goto_hints  db 'Enter:go to line  ^U:clear  Esc:cancel'
ui_str_goto_hints_len = $ - ui_str_goto_hints
ui_str_dots        db '...'
ui_str_pause       db '[Pause]'
ui_str_pause_len   = $ - ui_str_pause
ui_str_eof         db '[EOF]'
ui_str_eof_len     = $ - ui_str_eof
ui_str_insp_s      db 'Inspector (L/R:flt)'
ui_str_insp_s_len  = $ - ui_str_insp_s
ui_str_no_match    db 'no matches'
ui_str_no_match_len = $ - ui_str_no_match
ui_str_bad_line    db 'bad line'
ui_str_bad_line_len = $ - ui_str_bad_line
ui_str_ansi_strip  db 'ansi: strip'
ui_str_ansi_strip_len = $ - ui_str_ansi_strip
ui_str_ansi_raw    db 'ansi: raw'
ui_str_ansi_raw_len = $ - ui_str_ansi_raw
ui_str_syn_on      db 'syntax: on'
ui_str_syn_on_len  = $ - ui_str_syn_on
ui_str_syn_off     db 'syntax: off'
ui_str_syn_off_len = $ - ui_str_syn_off
ui_str_alert_on    db 'alert: on'
ui_str_alert_on_len = $ - ui_str_alert_on
ui_str_alert_off   db 'alert: off'
ui_str_alert_off_len = $ - ui_str_alert_off
ui_str_narrow      db 'width < 60'
ui_str_narrow_len  = $ - ui_str_narrow
ui_str_edit_pill   db '[EDIT]'
ui_str_edit_pill_len = $ - ui_str_edit_pill
ui_str_edit_dirty  db '[EDIT *]'
ui_str_edit_dirty_len = $ - ui_str_edit_dirty
ui_str_edit_st     db 'EDIT'
ui_str_edit_st_len = $ - ui_str_edit_st
ui_str_edit_st_d   db 'EDIT*'
ui_str_edit_st_d_len = $ - ui_str_edit_st_d
ui_str_lf          db '[LF]'
ui_str_lf_len      = $ - ui_str_lf
ui_str_crlf        db '[CRLF]'
ui_str_crlf_len    = $ - ui_str_crlf
ui_str_utf8        db '[UTF-8]'
ui_str_utf8_len    = $ - ui_str_utf8
ui_str_bom         db '[BOM]'
ui_str_bom_len     = $ - ui_str_bom
ui_str_ansi        db '[ANSI]'
ui_str_ansi_len    = $ - ui_str_ansi
ui_str_noansi      db '[noANSI]'
ui_str_noansi_len  = $ - ui_str_noansi
ui_str_untitled    db '[untitled]'
ui_str_untitled_len = $ - ui_str_untitled
ui_str_confirm     db 'Unsaved changes:  [s]ave   [d]iscard   [Esc] cancel'
ui_str_confirm_len = $ - ui_str_confirm
ui_str_ln          db 'Ln:'
ui_str_ln_len      = $ - ui_str_ln
ui_str_col         db 'Col:'
ui_str_col_len     = $ - ui_str_col
ui_str_insp        db 'Inspector (LMB:k=v RMB:-k=v)'
ui_str_insp_len    = $ - ui_str_insp
ui_str_fields      db '--- Fields ---'
ui_str_fields_len  = $ - ui_str_fields
ui_str_no_fields   db '(no JSON / key=val)'
ui_str_no_fields_len = $ - ui_str_no_fields
ui_str_w_arch      db 'Archive file (.gz/.zst/.zip) - press Enter to view raw'
ui_str_w_arch_len  = $ - ui_str_w_arch
ui_str_w_u16       db 'UTF-16 file detected - press Enter to view raw'
ui_str_w_u16_len   = $ - ui_str_w_u16
ui_str_w_bin       db 'Binary file detected - press Enter to view raw'
ui_str_w_bin_len   = $ - ui_str_w_bin
ui_str_ready       db 'logray 1.1'
ui_str_ready_len   = $ - ui_str_ready
ui_str_usage       db 'Usage: logray <file>   OR press o and type path / drop file'
ui_str_usage_len   = $ - ui_str_usage
ui_str_keys        db 'Search: /   Filter: Tab   Edit: F4/^E   New: ^N   Open: o   Quit: q'
ui_str_keys_len    = $ - ui_str_keys
ui_str_open_p      db 'Open:  '
ui_str_open_p_len  = $ - ui_str_open_p
ui_str_srch_p      db 'Find:  '
ui_str_srch_p_len  = $ - ui_str_srch_p
ui_str_goto_p      db 'Line:  '
ui_str_goto_p_len  = $ - ui_str_goto_p
ui_str_exp_p       db 'Save:  '
ui_str_exp_p_len   = $ - ui_str_exp_p
ui_str_exp_out_p   db 'Export: '
ui_str_exp_out_p_len = $ - ui_str_exp_out_p
ui_str_exp_def     db 'logray_export.log'
ui_str_exp_def_len = $ - ui_str_exp_def
ui_str_exported    db 'exported'
ui_str_exported_len = $ - ui_str_exported
ui_str_exp_fail    db 'export failed'
ui_str_exp_fail_len = $ - ui_str_exp_fail
ui_str_recent      db 'Recent files (press 1-5):'
ui_str_recent_len  = $ - ui_str_recent
ui_str_copied      db 'copied'
ui_str_copied_len  = $ - ui_str_copied
ui_str_match       db 'match:'
ui_str_match_len   = $ - ui_str_match
ui_str_oerr        db 'open failed'
ui_str_oerr_len    = $ - ui_str_oerr
ui_str_sz_pfx      db 'logray  term: '
ui_str_sz_pfx_len  = $ - ui_str_sz_pfx
ui_str_lines       db 'lines:'
ui_str_lines_len   = $ - ui_str_lines
ui_str_cur         db 'line:'
ui_str_cur_len     = $ - ui_str_cur
ui_str_idx         db 'IDX'
ui_str_idx_len     = $ - ui_str_idx
ui_str_rdy         db 'READY'
ui_str_rdy_len     = $ - ui_str_rdy
ui_str_pipe_lim    db '2GB LIM'
ui_str_pipe_lim_len = $ - ui_str_pipe_lim
ui_str_avx2        db 'AVX2'
ui_str_avx2_len    = $ - ui_str_avx2
ui_str_sse2        db 'SSE2'
ui_str_sse2_len    = $ - ui_str_sse2
ui_str_dbg_f       db 'frames:'
ui_str_dbg_f_len   = $ - ui_str_dbg_f
ui_str_dbg_d       db 'dirty:'
ui_str_dbg_d_len   = $ - ui_str_dbg_d
ui_str_dbg_b       db 'bytes:'
ui_str_dbg_b_len   = $ - ui_str_dbg_b
ui_str_dbg_m       db 'mouse:'
ui_str_dbg_m_len   = $ - ui_str_dbg_m
ui_str_dbg_k       db 'char:'
ui_str_dbg_k_len   = $ - ui_str_dbg_k
