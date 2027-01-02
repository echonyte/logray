editor_col_to_byte:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14d, edx
    xor ebx, ebx
    xor ecx, ecx
.loop:
    cmp ebx, r14d
    jge .done
    cmp rcx, r13
    jae .done
    push rcx
    lea rdi, [r12 + rcx]
    mov rsi, r13
    sub rsi, rcx
    call utf8_decode_one
    pop rcx
    cmp eax, 9
    je .tab
    lea r8d, [ebx + 1]
    cmp r8d, r14d
    jg .done
    mov ebx, r8d
    add rcx, rdx
    jmp .loop
.tab:
    mov r8d, ebx
    add r8d, 4
    and r8d, -4
    cmp r8d, r14d
    jg .done
    mov ebx, r8d
    add rcx, rdx
    jmp .loop
.done:
    mov rax, rcx
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_calc_gutter_w:
    mov rcx, [r15 + ctx.edit_ptr]
    mov rdi, [rcx + ed.doc_lines]
    jmp ui_calc_gutter_w_for_lines

editor_ui_sync_want_col:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .done
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    xor r8, r8
    cmp rcx, rdx
    jbe .ok
    mov r9, [rbx + ed.line_cap]
    dec r9
    cmp rdx, r9
    jae .ok_long
    mov rcx, rdx
    mov [rbx + ed.cur_byte], rcx
    jmp .ok
.ok_long:
    mov r8, rcx
    sub r8, rdx
    mov rcx, rdx
.ok:
    mov rdi, rax
    mov rsi, rcx
    push r8
    call utf8_byte_to_col
    pop r8
    add eax, r8d
    mov [rbx + ed.want_col], eax
.done:
    pop rbx
    ret

editor_ui_clamp_view:
    push rbx
    push r12
    push r13
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .done
    mov rax, [rbx + ed.doc_lines]
    test rax, rax
    jnz .dl_ok
    mov qword [rbx + ed.doc_lines], 1
    mov eax, 1
.dl_ok:
    dec rax
    cmp [rbx + ed.cur_line], rax
    jbe .cl_ok
    mov [rbx + ed.cur_line], rax
.cl_ok:
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vh_ok
    mov ecx, 1
.vh_ok:
    mov rdx, [rbx + ed.cur_line]
    cmp rdx, [rbx + ed.top_line]
    jae .chk_bot
    mov [rbx + ed.top_line], rdx
    jmp .chk_max
.chk_bot:
    mov r8, [rbx + ed.top_line]
    add r8, rcx
    cmp rdx, r8
    jb .chk_max
    sub rdx, rcx
    inc rdx
    mov [rbx + ed.top_line], rdx
.chk_max:
    mov rax, [rbx + ed.doc_lines]
    cmp rax, rcx
    jbe .top_z
    sub rax, rcx
    cmp [rbx + ed.top_line], rax
    jbe .h_clamp
    mov [rbx + ed.top_line], rax
    jmp .h_clamp
.top_z:
    mov qword [rbx + ed.top_line], 0
.h_clamp:
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    xor r8, r8
    cmp rcx, rdx
    jbe .cb_ok
    mov r9, [rbx + ed.line_cap]
    dec r9
    cmp rdx, r9
    jae .cb_long
    mov rcx, rdx
    mov [rbx + ed.cur_byte], rcx
    jmp .cb_ok
.cb_long:
    mov r8, rcx
    sub r8, rdx
    mov rcx, rdx
.cb_ok:
    mov rdi, rax
    mov rsi, rcx
    push r8
    call utf8_byte_to_col
    pop r8
    add eax, r8d
    mov r12d, eax
    call editor_calc_gutter_w
    mov r13d, [r15 + ctx.cols]
    sub r13d, 3
    sub r13d, eax
    cmp r13d, 2
    jge .tw_ok
    mov r13d, 2
.tw_ok:
    mov eax, [rbx + ed.horiz_off]
    cmp r12d, eax
    jae .h_right
    mov [rbx + ed.horiz_off], r12d
    jmp .done
.h_right:
    lea ecx, [eax + r13d - 1]
    cmp r12d, ecx
    jbe .done
    mov edx, r12d
    sub edx, r13d
    inc edx
    mov [rbx + ed.horiz_off], edx
.done:
    pop r13
    pop r12
    pop rbx
    ret

editor_ui_enter_file:
    cmp dword [r15 + ctx.has_file], 0
    je editor_ui_enter_new
    call editor_init_from_file
    cmp eax, -2
    je .cancelled
    test eax, eax
    jnz .fail
    mov dword [r15 + ctx.inspector_open], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    mov dword [r15 + ctx.status_kind], ST_INFO
    mov dword [r15 + ctx.open_err], 0
    call editor_ui_clamp_view
    mov dword [r15 + ctx.full_redraw], 1
    ret
.cancelled:
    mov dword [r15 + ctx.full_redraw], 1
    ret
.fail:
    lea rax, [ed_str_open_fail]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_open_fail_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    ret

editor_ui_enter_new:
    cmp dword [r15 + ctx.is_pipe], 0
    je .chk_file
    mov dword [r15 + ctx.is_pipe], 0
    call pipe_spool_stop
.chk_file:
    cmp dword [r15 + ctx.has_file], 0
    je .init_new
    call file_close_current
.init_new:
    call editor_init_empty
    test eax, eax
    jnz .fail
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.query_active], 0
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.lvl_filter], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 0
    mov dword [r15 + ctx.sb_dragging], 0
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.open_err], 0
    mov dword [r15 + ctx.file_warning], WARN_NONE
    mov dword [r15 + ctx.warn_dismissed], 0
    mov dword [r15 + ctx.file_syntax], SYN_AUTO
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    mov dword [r15 + ctx.full_redraw], 1
.fail:
    ret

editor_ui_exit_to_view:
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz .free
    cmp dword [r15 + ctx.has_file], 0
    je .free
    mov rax, [rcx + ed.cur_line]
    mov [r15 + ctx.cur_line], rax
    mov rax, [rcx + ed.cur_byte]
    mov [r15 + ctx.cur_byte], rax
    mov eax, [rcx + ed.want_col]
    mov [r15 + ctx.want_col], eax
    mov rax, [rcx + ed.top_line]
    mov [r15 + ctx.top_line], rax
    mov eax, [rcx + ed.horiz_off]
    mov [r15 + ctx.horiz_off], eax
.free:
    call editor_free
    mov dword [r15 + ctx.sb_dragging], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    mov dword [r15 + ctx.status_kind], ST_INFO
    cmp dword [r15 + ctx.has_file], 0
    je .done
    mov eax, [r15 + ctx.prev_tail_paused]
    mov [r15 + ctx.tail_paused], eax
    mov dword [r15 + ctx.view_mode], MODE_ALL
    call ui_clamp_scroll
    call ui_view_clamp_horiz
.done:
    mov dword [r15 + ctx.full_redraw], 1
    ret

editor_ui_exec_action:
    cmp edi, 1
    je editor_ui_exit_to_view
    cmp edi, 3
    je .quit
    cmp edi, 4
    je editor_ui_enter_new
    cmp edi, 5
    je .open_prompt
    ret
.open_prompt:
    call editor_ui_exit_to_view
    mov dword [r15 + ctx.input_mode], INPUT_OPEN
    mov dword [r15 + ctx.input_len], 0
    mov dword [r15 + ctx.open_err], 0
    ret
.quit:
    call editor_free
    mov dword [r15 + ctx.quit], 1
    ret

editor_ui_open_save_prompt:
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz .done
    mov [rcx + ed.pending_action], edi
    mov dword [r15 + ctx.input_mode], INPUT_SAVE
    mov dword [r15 + ctx.input_len], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    mov dword [r15 + ctx.status_kind], ST_INFO
    cmp dword [r15 + ctx.has_file], 0
    je .done
    cmp dword [r15 + ctx.is_pipe], 0
    jne .done
    cmp dword [rcx + ed.new_file], 0
    jne .done
    mov ecx, [r15 + ctx.file_path_u8_len]
    cmp ecx, 500
    jbe .cp_ok
    mov ecx, 500
.cp_ok:
    mov [r15 + ctx.input_len], ecx
    test ecx, ecx
    jz .done
    mov rsi, [r15 + ctx.file_path_u8]
    mov rdi, [r15 + ctx.input_buf]
    rep movsb
.done:
    ret

editor_ui_start_confirm:
    cmp dword [r15 + ctx.edit_dirty], 0
    je editor_ui_exec_action
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz editor_ui_exec_action
    mov [rcx + ed.pending_action], edi
    mov dword [r15 + ctx.input_mode], INPUT_CONFIRM_EXIT
    ret

editor_ui_do_save:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 48
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .ret
    mov r12, [r15 + ctx.input_buf]
    mov r13d, [r15 + ctx.input_len]
.trim_l:
    test r13d, r13d
    jz .empty_name
    cmp byte [r12], ' '
    jne .trim_r
    inc r12
    dec r13d
    jmp .trim_l
.trim_r:
    test r13d, r13d
    jz .empty_name
    cmp byte [r12 + r13 - 1], ' '
    jne .strip_q
    dec r13d
    jmp .trim_r
.strip_q:
    cmp r13d, 2
    jb .have_name
    movzx eax, byte [r12]
    cmp al, '"'
    je .sq_end
    cmp al, 39
    jne .have_name
.sq_end:
    cmp al, byte [r12 + r13 - 1]
    jne .have_name
    inc r12
    sub r13d, 2
    test r13d, r13d
    jz .empty_name
    jmp .have_name
.empty_name:
    lea rax, [ed_str_enter_name]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_enter_name_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    mov dword [r15 + ctx.input_mode], INPUT_SAVE
    jmp .ret

.have_name:
    mov rax, [rbx + ed.cur_line]
    mov [rsp + 0], rax
    mov rax, [rbx + ed.cur_byte]
    mov [rsp + 8], rax
    mov rax, [rbx + ed.top_line]
    mov [rsp + 16], rax
    mov eax, [rbx + ed.horiz_off]
    mov [rsp + 24], eax
    mov eax, [rbx + ed.pending_action]
    mov [rsp + 28], eax
    mov rax, [rbx + ed.doc_lines]
    mov [rsp + 32], rax

    mov rdi, r12
    mov rsi, r13
    mov edx, [r15 + ctx.save_flags]
    call editor_save_to_path_u8
    cmp eax, -2
    je .locked
    test eax, eax
    jnz .fail

    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [r15 + ctx.edit_dirty], 0
    mov rdi, r12
    mov esi, r13d
    call file_set_path_from_u8
    mov rdi, [r15 + ctx.file_path_u8]
    mov esi, [r15 + ctx.file_path_u8_len]
    call config_record_recent

    cmp dword [r15 + ctx.is_pipe], 0
    je .reopen
    mov dword [r15 + ctx.is_pipe], 0
    call pipe_spool_stop
.reopen:
    call editor_free
    call file_close_current
    call file_open_current
    test eax, eax
    jnz .reopen_fail

    mov r14d, [rsp + 28]
    cmp r14d, 3
    je .act_quit
    cmp r14d, 4
    je .act_new
    cmp r14d, 5
    je .act_open
    cmp r14d, 1
    je .act_view

    mov rdi, [rsp + 32]
    xor esi, esi
    test dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF
    setnz sil
    xor edx, edx
    test dword [r15 + ctx.save_flags], SAVE_FLAG_BOM
    setnz dl
    call editor_reinit_after_save
    test eax, eax
    jnz .reopen_fail
    mov rbx, [r15 + ctx.edit_ptr]
    mov rax, [rsp + 0]
    mov [rbx + ed.cur_line], rax
    mov rax, [rsp + 8]
    mov [rbx + ed.cur_byte], rax
    mov rax, [rsp + 16]
    mov [rbx + ed.top_line], rax
    mov eax, [rsp + 24]
    mov [rbx + ed.horiz_off], eax
    call editor_ui_clamp_view
    jmp .saved_msg

.act_view:
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov rax, [rsp + 0]
    mov [r15 + ctx.cur_line], rax
    mov rax, [rsp + 16]
    mov [r15 + ctx.top_line], rax
    mov eax, [rsp + 24]
    mov [r15 + ctx.horiz_off], eax
    cmp qword [r15 + ctx.total_lines], 0
    je .saved_msg
    call ui_clamp_scroll
    jmp .saved_msg

.act_new:
    call editor_ui_enter_new
    jmp .saved_msg

.act_open:
    mov dword [r15 + ctx.input_mode], INPUT_OPEN
    mov dword [r15 + ctx.input_len], 0
    mov dword [r15 + ctx.open_err], 0
    mov dword [r15 + ctx.full_redraw], 1
    jmp .ret

.act_quit:
    mov dword [r15 + ctx.quit], 1
    jmp .ret

.saved_msg:
    lea rax, [ed_str_saved]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_saved_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    mov dword [r15 + ctx.full_redraw], 1
    jmp .ret

.reopen_fail:
    lea rax, [ui_str_oerr]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_oerr_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    mov dword [r15 + ctx.open_err], 1
    mov dword [r15 + ctx.full_redraw], 1
    jmp .ret

.locked:
    lea rax, [ed_str_locked]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_locked_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    mov dword [r15 + ctx.input_mode], INPUT_SAVE
    jmp .ret

.fail:
    lea rax, [ed_str_save_fail]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_save_fail_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    mov dword [r15 + ctx.input_mode], INPUT_NONE
.ret:
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_ui_handle_event:
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz editor_ui_exit_to_view
    mov eax, [rdi + ev.type]
    cmp eax, UI_EVENT_QUIT
    je .ev_quit
    cmp eax, UI_EVENT_RESIZE
    je .ev_resize
    cmp eax, UI_EVENT_KEY
    je .ev_key
    cmp eax, UI_EVENT_CHAR
    je .ev_char
    cmp eax, UI_EVENT_MOUSE
    je .ev_mouse
    ret

.ev_quit:
    mov edi, 3
    jmp editor_ui_start_confirm

.ev_resize:
    mov eax, [rdi + ev.x]
    cmp eax, 1
    jge .rx
    mov eax, 1
.rx:
    mov [r15 + ctx.cols], eax
    mov eax, [rdi + ev.y]
    cmp eax, 1
    jge .ry
    mov eax, 1
.ry:
    mov [r15 + ctx.rows], eax
    mov dword [r15 + ctx.full_redraw], 1
    jmp editor_ui_clamp_view

.ev_key:
    mov eax, [rdi + ev.code]
    mov [r15 + ctx.last_key], eax
    mov ecx, [rdi + ev.mods]
    mov [r15 + ctx.last_mods], ecx
    cmp eax, KEY_F12
    je .k_dbg
    cmp eax, KEY_ESC
    je .k_esc
    cmp eax, KEY_F4
    je .k_exit_edit
    cmp eax, KEY_F3
    je .k_f3
    cmp eax, KEY_PASTE_START
    je .k_pstart
    cmp eax, KEY_PASTE_END
    je .k_pend
    cmp eax, KEY_ENTER
    je .k_enter
    cmp eax, KEY_TAB
    je .k_tab
    cmp eax, KEY_BACKSPACE
    je .k_bs
    cmp eax, KEY_DELETE
    je .k_del
    cmp eax, KEY_LEFT
    je .k_left
    cmp eax, KEY_RIGHT
    je .k_right
    cmp eax, KEY_UP
    je .k_up
    cmp eax, KEY_DOWN
    je .k_down
    cmp eax, KEY_HOME
    je .k_home
    cmp eax, KEY_END
    je .k_end
    cmp eax, KEY_PGUP
    je .k_pgup
    cmp eax, KEY_PGDN
    je .k_pgdn
    test ecx, MOD_CTRL
    jz .done
    cmp eax, 'E'
    je .k_exit_edit
    cmp eax, 'e'
    je .k_exit_edit
    cmp eax, 'F'
    je .k_find
    cmp eax, 'f'
    je .k_find
    cmp eax, 'G'
    je .k_goto
    cmp eax, 'g'
    je .k_goto
    cmp eax, 'A'
    je .k_sel_all
    cmp eax, 'a'
    je .k_sel_all
    cmp eax, 'X'
    je .k_cut
    cmp eax, 'x'
    je .k_cut
    cmp eax, 'S'
    je .k_save
    cmp eax, 's'
    je .k_save
    cmp eax, 'Z'
    je .k_undo
    cmp eax, 'z'
    je .k_undo
    cmp eax, 'Y'
    je .k_redo
    cmp eax, 'y'
    je .k_redo
    cmp eax, 'C'
    je .k_copy
    cmp eax, 'c'
    je .k_copy
    cmp eax, 'V'
    je .k_paste
    cmp eax, 'v'
    je .k_paste
    cmp eax, 'D'
    je .k_dup
    cmp eax, 'd'
    je .k_dup
    cmp eax, 'K'
    je .k_delln
    cmp eax, 'k'
    je .k_delln
    cmp eax, 'W'
    je .k_del_wl
    cmp eax, 'w'
    je .k_del_wl
    cmp eax, 'Q'
    je .ev_quit
    cmp eax, 'q'
    je .ev_quit
    cmp eax, 'N'
    je .k_new
    cmp eax, 'n'
    je .k_new
    cmp eax, 'O'
    je .k_open
    cmp eax, 'o'
    je .k_open
.done:
    ret

.k_pstart:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.in_paste], 1
    ret
.k_pend:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.in_paste], 0
    ret
.k_dbg:
    xor dword [r15 + ctx.debug_overlay], 1
    ret
.k_esc:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    mov dword [r15 + ctx.debug_overlay], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    ret
.k_exit_edit:
    mov edi, 1
    jmp editor_ui_start_confirm
.k_f3:
    test ecx, MOD_SHIFT
    jnz .k_f3_prev
    mov edi, 1
    jmp editor_ui_find_match
.k_f3_prev:
    mov edi, -1
    jmp editor_ui_find_match
.k_find:
    mov dword [r15 + ctx.input_mode], INPUT_EDIT_FIND
    mov rax, [r15 + ctx.edit_ptr]
    mov ecx, [rax + ed.find_len]
    cmp ecx, 250
    jbe .kf_ok
    mov ecx, 250
.kf_ok:
    mov [r15 + ctx.input_len], ecx
    test ecx, ecx
    jz .kf_done
    lea rsi, [rax + ed.find_buf]
    mov rdi, [r15 + ctx.input_buf]
    rep movsb
.kf_done:
    ret
.k_goto:
    mov dword [r15 + ctx.input_mode], INPUT_GOTO
    mov dword [r15 + ctx.input_len], 0
    ret
.k_sel_all:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    mov dword [rbx + ed.sel_active], 1
    mov qword [rbx + ed.sel_anchor], 0
    mov rax, [rbx + ed.doc_lines]
    dec rax
    mov [rbx + ed.cur_line], rax
    mov rdi, rax
    call editor_line_span
    mov [rbx + ed.cur_byte], rdx
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.k_save:
    xor edi, edi
    jmp editor_ui_open_save_prompt
.k_new:
    mov edi, 4
    jmp editor_ui_start_confirm
.k_open:
    mov edi, 5
    jmp editor_ui_start_confirm
.k_eol:
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF
    ret
.k_bom:
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_BOM
    ret
.k_copy:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    xor r12d, r12d
    mov rbx, [r15 + ctx.edit_ptr]
    call editor_ui_get_sel_range
    test eax, eax
    jz .kc_line
    sub rdx, rcx
    cmp rdx, ED_CLIP_CAP
    jbe .kc_cap_ok
    mov rdx, ED_CLIP_CAP
    mov r12d, 1
.kc_cap_ok:
    cmp rdx, ED_TMP_CAP
    ja .kc_big
    mov rdi, rcx
    mov rsi, [rbx + ed.tmp_buf]
    call editor_read_range
    mov rdi, [rbx + ed.tmp_buf]
    mov rsi, rax
    call sys_clipboard_set_u8
    jmp .kc_done
.kc_big:
    mov r13, rcx
    mov r14, rdx
    mov rdi, r14
    call sys_alloc
    test rax, rax
    jz .kc_ret
    mov rbp, rax
    mov rdi, r13
    mov rsi, rbp
    mov rdx, r14
    call editor_read_range
    mov rdi, rbp
    mov rsi, rax
    call sys_clipboard_set_u8
    mov rdi, rbp
    call sys_free
    jmp .kc_done
.kc_line:
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rdi, rax
    mov rsi, rdx
    call sys_clipboard_set_u8
.kc_done:
    test r12d, r12d
    jnz .kc_trunc
    lea rax, [ed_str_copied]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_copied_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    jmp .kc_ret
.kc_trunc:
    lea rax, [ed_str_copied_trunc]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_copied_trunc_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.kc_ret:
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.k_cut:
    push rbx
    push rbp
    push r12
    push r13
    sub rsp, 8
    mov rbx, [r15 + ctx.edit_ptr]
    call editor_ui_get_sel_range
    test eax, eax
    jz .kx_line
    mov rax, rdx
    sub rax, rcx
    cmp rax, ED_CLIP_CAP
    ja .kx_too_big
    cmp rax, ED_TMP_CAP
    ja .kx_big
    mov rdx, rax
    mov rdi, rcx
    mov rsi, [rbx + ed.tmp_buf]
    call editor_read_range
    mov rdi, [rbx + ed.tmp_buf]
    mov rsi, rax
    call sys_clipboard_set_u8
    jmp .kx_del
.kx_big:
    mov r12, rcx
    mov r13, rax
    mov rdi, r13
    call sys_alloc
    test rax, rax
    jz .kx_too_big
    mov rbp, rax
    mov rdi, r12
    mov rsi, rbp
    mov rdx, r13
    call editor_read_range
    mov rdi, rbp
    mov rsi, rax
    call sys_clipboard_set_u8
    mov rdi, rbp
    call sys_free
.kx_del:
    call editor_ui_delete_sel
    cmp eax, 2
    je .kx_keep_msg
    jmp .kx_done
.kx_line:
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rdi, rax
    mov rsi, rdx
    call sys_clipboard_set_u8
    call editor_delete_line
    cmp eax, 1
    je .kx_keep_msg
.kx_done:
    add rsp, 8
    pop r13
    pop r12
    pop rbp
    pop rbx
    lea rax, [ed_str_cut]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_cut_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.kx_too_big:
    add rsp, 8
    pop r13
    pop r12
    pop rbp
    pop rbx
    lea rax, [ed_str_cut_big]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_cut_big_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    ret
.kx_keep_msg:
    add rsp, 8
    pop r13
    pop r12
    pop rbp
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.k_paste:
    push rbx
    push r12
    push r13
    mov rbx, [r15 + ctx.edit_ptr]
    mov edi, ED_CLIP_CAP
    call sys_alloc
    test rax, rax
    jz .kp_done
    mov r12, rax
    mov rdi, r12
    mov esi, ED_CLIP_CAP
    call sys_clipboard_get_u8
    test rax, rax
    jz .kp_free
    mov r13, rax
    call editor_ui_delete_sel
    mov rdi, r12
    mov rsi, r13
    call editor_insert_bytes
    mov rdi, r12
    call sys_free
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    pop r13
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.kp_free:
    mov rdi, r12
    call sys_free
.kp_done:
    pop r13
    pop r12
    pop rbx
    ret
.k_dup:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call editor_dup_line
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.k_delln:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call editor_delete_line
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.k_del_wl:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call editor_delete_word_left
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.k_undo:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    call editor_undo
    test eax, eax
    jnz .u_none
    lea rax, [ed_str_undone]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_undone_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.u_none:
    lea rax, [ed_str_no_undo]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_no_undo_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    ret
.k_redo:
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.sel_active], 0
    call editor_redo
    test eax, eax
    jnz .r_none
    lea rax, [ed_str_redone]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_redone_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.r_none:
    lea rax, [ed_str_no_redo]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_no_redo_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    ret

.k_enter:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call editor_ui_delete_sel
    push rbx
    sub rsp, 80
    mov rbx, [r15 + ctx.edit_ptr]
    mov byte [rsp], 10
    mov r10d, 1
    cmp dword [rbx + ed.in_paste], 0
    jne .ke_ins
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov r10d, 1
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .ke_lim
    mov rcx, rdx
.ke_lim:
    xor r9d, r9d
.ke_ind:
    cmp r9, rcx
    jae .ke_ins
    cmp r10d, 65
    jae .ke_ins
    mov dl, [rax + r9]
    cmp dl, ' '
    je .ke_add
    cmp dl, 9
    jne .ke_ins
.ke_add:
    mov [rsp + r10], dl
    inc r10d
    inc r9
    jmp .ke_ind
.ke_ins:
    mov rdi, rsp
    mov esi, r10d
    call editor_insert_bytes
    add rsp, 80
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_tab:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call editor_ui_delete_sel
    lea rdi, [ed_tab_ch]
    mov esi, 1
    call editor_insert_bytes
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_bs:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    push rcx
    call editor_ui_delete_sel
    pop rcx
    test eax, eax
    jnz .k_bs_fin
    test ecx, MOD_CTRL
    jz .k_bs1
    call editor_delete_word_left
    jmp .k_bs_fin
.k_bs1:
    call editor_backspace
.k_bs_fin:
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_del:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    push rcx
    call editor_ui_delete_sel
    pop rcx
    test eax, eax
    jnz .k_del_fin
    test ecx, MOD_CTRL
    jz .k_del1
    call editor_delete_word_right
    jmp .k_del_fin
.k_del1:
    call editor_delete_fwd
.k_del_fin:
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_left:
    push rbx
    push r12
    mov r12d, ecx
    mov edi, r12d
    call editor_ui_sel_before_move
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .kl_ok
    mov rcx, rdx
.kl_ok:
    test rcx, rcx
    jz .kl_prev
    test r12d, MOD_CTRL
    jz .kl_b
    mov r9, rax
.kl_wnw:
    test rcx, rcx
    jz .kl_set
    mov al, [r9 + rcx - 1]
    call editor_is_word_byte
    test eax, eax
    jnz .kl_ww
    dec rcx
    jmp .kl_wnw
.kl_ww:
    test rcx, rcx
    jz .kl_set
    mov al, [r9 + rcx - 1]
    call editor_is_word_byte
    test eax, eax
    jz .kl_set
    dec rcx
    jmp .kl_ww
.kl_b:
    dec rcx
    test rcx, rcx
    jz .kl_set
    movzx r8d, byte [rax + rcx]
    and r8d, 0xC0
    cmp r8d, 0x80
    je .kl_b
.kl_set:
    mov [rbx + ed.cur_byte], rcx
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.kl_prev:
    mov rdi, [rbx + ed.cur_line]
    test rdi, rdi
    jz .kl_done
    dec rdi
    mov [rbx + ed.cur_line], rdi
    call editor_read_line
    mov [rbx + ed.cur_byte], rdx
.kl_done:
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_right:
    push rbx
    push r12
    mov r12d, ecx
    mov edi, r12d
    call editor_ui_sel_before_move
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jae .kr_next
    test r12d, MOD_CTRL
    jz .kr_one
    mov r9, rax
    mov r10, rdx
.kr_ww:
    cmp rcx, r10
    jae .kr_set
    mov al, [r9 + rcx]
    call editor_is_word_byte
    test eax, eax
    jz .kr_wnw
    inc rcx
    jmp .kr_ww
.kr_wnw:
    cmp rcx, r10
    jae .kr_set
    mov al, [r9 + rcx]
    call editor_is_word_byte
    test eax, eax
    jnz .kr_set
    inc rcx
    jmp .kr_wnw
.kr_one:
    lea rdi, [rax + rcx]
    mov rsi, rdx
    sub rsi, rcx
    push rcx
    call utf8_decode_one
    pop rcx
    add rcx, rdx
.kr_set:
    mov [rbx + ed.cur_byte], rcx
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view
.kr_next:
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    cmp [rbx + ed.cur_byte], rdx
    jae .kr_adv_ln
    inc qword [rbx + ed.cur_byte]
    jmp .kr_done
.kr_adv_ln:
    mov rax, [rbx + ed.cur_line]
    inc rax
    cmp rax, [rbx + ed.doc_lines]
    jae .kr_done
    mov [rbx + ed.cur_line], rax
    mov qword [rbx + ed.cur_byte], 0
.kr_done:
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_up:
    push rbx
    push rcx
    mov edi, ecx
    call editor_ui_sel_before_move
    pop rcx
    mov rbx, [r15 + ctx.edit_ptr]
    mov eax, 1
    test ecx, MOD_CTRL
    jz .ku_step
    mov eax, 10
.ku_step:
    mov rdx, [rbx + ed.cur_line]
    test rdx, rdx
    jz .kv_done
    cmp rdx, rax
    ja .ku_sub
    xor edx, edx
    jmp .ku_store
.ku_sub:
    sub rdx, rax
.ku_store:
    mov [rbx + ed.cur_line], rdx
    jmp .kv_apply
.k_down:
    push rbx
    push rcx
    mov edi, ecx
    call editor_ui_sel_before_move
    pop rcx
    mov rbx, [r15 + ctx.edit_ptr]
    mov eax, 1
    test ecx, MOD_CTRL
    jz .kd_step
    mov eax, 10
.kd_step:
    mov rdx, [rbx + ed.doc_lines]
    test rdx, rdx
    jz .kv_done
    dec rdx
    mov rsi, [rbx + ed.cur_line]
    cmp rsi, rdx
    jae .kv_done
    add rsi, rax
    cmp rsi, rdx
    jbe .kd_store
    mov rsi, rdx
.kd_store:
    mov [rbx + ed.cur_line], rsi
.kv_apply:
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rdi, rax
    mov rsi, rdx
    mov edx, [rbx + ed.want_col]
    call editor_col_to_byte
    mov [rbx + ed.cur_byte], rax
.kv_done:
    pop rbx
    jmp editor_ui_clamp_view

.k_home:
    push rcx
    mov edi, ecx
    call editor_ui_sel_before_move
    pop rcx
    mov rdx, [r15 + ctx.edit_ptr]
    test ecx, MOD_CTRL
    jz .kh_ln
    mov qword [rdx + ed.cur_line], 0
.kh_ln:
    mov qword [rdx + ed.cur_byte], 0
    mov dword [rdx + ed.want_col], 0
    jmp editor_ui_clamp_view

.k_end:
    push rbx
    push rcx
    mov edi, ecx
    call editor_ui_sel_before_move
    pop rcx
    mov rbx, [r15 + ctx.edit_ptr]
    test ecx, MOD_CTRL
    jz .ke_ln
    mov rax, [rbx + ed.doc_lines]
    dec rax
    mov [rbx + ed.cur_line], rax
.ke_ln:
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    mov [rbx + ed.cur_byte], rdx
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.k_pgup:
    push rbx
    mov edi, ecx
    call editor_ui_sel_before_move
    mov rbx, [r15 + ctx.edit_ptr]
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .pu_ok
    mov ecx, 1
.pu_ok:
    cmp [rbx + ed.cur_line], rcx
    jbe .pu_z
    sub [rbx + ed.cur_line], rcx
    jmp .kv_apply
.pu_z:
    mov qword [rbx + ed.cur_line], 0
    jmp .kv_apply

.k_pgdn:
    push rbx
    mov edi, ecx
    call editor_ui_sel_before_move
    mov rbx, [r15 + ctx.edit_ptr]
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .pd_ok
    mov ecx, 1
.pd_ok:
    mov rax, [rbx + ed.cur_line]
    add rax, rcx
    mov rdx, [rbx + ed.doc_lines]
    dec rdx
    cmp rax, rdx
    jbe .pd_set
    mov rax, rdx
.pd_set:
    mov [rbx + ed.cur_line], rax
    jmp .kv_apply

.ev_char:
    test dword [rdi + ev.mods], MOD_ALT
    jnz .done
    mov eax, [rdi + ev.code]
    mov [r15 + ctx.last_char], eax
    cmp eax, 0x20
    jb .done
    cmp eax, 0x10FFFF
    ja .done
    sub rsp, 16
    cmp eax, 0x80
    jb .c1
    cmp eax, 0x800
    jb .c2
    cmp eax, 0x10000
    jb .c3
    mov ecx, eax
    shr ecx, 18
    or ecx, 0xF0
    mov [rsp], cl
    mov ecx, eax
    shr ecx, 12
    and ecx, 0x3F
    or ecx, 0x80
    mov [rsp + 1], cl
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov [rsp + 2], cl
    and eax, 0x3F
    or eax, 0x80
    mov [rsp + 3], al
    mov esi, 4
    jmp .c_ins
.c1:
    mov [rsp], al
    mov esi, 1
    jmp .c_ins
.c2:
    mov ecx, eax
    shr ecx, 6
    or ecx, 0xC0
    mov [rsp], cl
    and eax, 0x3F
    or eax, 0x80
    mov [rsp + 1], al
    mov esi, 2
    jmp .c_ins
.c3:
    mov ecx, eax
    shr ecx, 12
    or ecx, 0xE0
    mov [rsp], cl
    mov ecx, eax
    shr ecx, 6
    and ecx, 0x3F
    or ecx, 0x80
    mov [rsp + 1], cl
    and eax, 0x3F
    or eax, 0x80
    mov [rsp + 2], al
    mov esi, 3
.c_ins:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    push rsi
    call editor_ui_delete_sel
    pop rsi
    mov rdi, rsp
    call editor_insert_bytes
    add rsp, 16
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.ev_mouse:
    mov eax, [rdi + ev.x]
    mov [r15 + ctx.mouse_x], eax
    mov ecx, [rdi + ev.y]
    mov [r15 + ctx.mouse_y], ecx
    mov edx, [rdi + ev.code]
    mov [r15 + ctx.last_key], edx
    cmp edx, MOUSE_WHEEL_UP
    je .mw_up
    cmp edx, MOUSE_WHEEL_DOWN
    je .mw_dn
    cmp edx, MOUSE_UP
    je .m_up
    cmp edx, MOUSE_MOVE
    je .m_move
    cmp edx, MOUSE_DOWN
    je .m_click
    ret
.m_up:
    mov dword [r15 + ctx.sb_dragging], 0
    mov rcx, [r15 + ctx.edit_ptr]
    mov dword [rcx + ed.text_dragging], 0
    ret
.m_move:
    cmp dword [r15 + ctx.sb_dragging], 0
    je .mm_chk_txt
    test dword [rdi + ev.extra], 1
    jz .m_up
    jmp .sb_apply
.mm_chk_txt:
    mov r8, [r15 + ctx.edit_ptr]
    cmp dword [r8 + ed.text_dragging], 0
    je .done
    test dword [rdi + ev.extra], 1
    jz .m_up
    mov dword [r8 + ed.sel_active], 1
    cmp ecx, 3
    jge .mt_y0
    cmp qword [r8 + ed.top_line], 0
    je .mt_up_c
    dec qword [r8 + ed.top_line]
.mt_up_c:
    mov ecx, 3
.mt_y0:
    mov edx, [r15 + ctx.rows]
    sub edx, 3
    cmp ecx, edx
    jle .mt_y1
    mov r9d, [r15 + ctx.rows]
    sub r9d, 5
    cmp r9d, 1
    jge .mt_vh
    mov r9d, 1
.mt_vh:
    mov r10, [r8 + ed.doc_lines]
    cmp r10, r9
    jbe .mt_dn_c
    sub r10, r9
    cmp [r8 + ed.top_line], r10
    jae .mt_dn_c
    inc qword [r8 + ed.top_line]
.mt_dn_c:
    mov ecx, edx
.mt_y1:
    jmp .txt_apply
.m_click:
    test ecx, ecx
    jz .top_click
    cmp ecx, 3
    jl .done
    mov edx, [r15 + ctx.rows]
    sub edx, 2
    cmp ecx, edx
    jge .done
    mov r8d, [r15 + ctx.cols]
    cmp r8d, 16
    jl .txt_click
    sub r8d, 2
    cmp eax, r8d
    jge .sb_click
.txt_click:
    test dword [rdi + ev.extra], 1
    jz .done
    push rbx
    push r12
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12d, eax
    sub ecx, 3
    add rcx, [rbx + ed.top_line]
    mov rax, [rbx + ed.doc_lines]
    dec rax
    cmp rcx, rax
    jbe .tc_lok
    mov rcx, rax
.tc_lok:
    mov [rbx + ed.cur_line], rcx
    call editor_calc_gutter_w
    mov r8d, r12d
    sub r8d, 1
    sub r8d, eax
    test r8d, r8d
    jns .tc_cok
    xor r8d, r8d
.tc_cok:
    add r8d, [rbx + ed.horiz_off]
    push r8
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    pop r8
    mov rdi, rax
    mov rsi, rdx
    mov edx, r8d
    call editor_col_to_byte
    mov [rbx + ed.cur_byte], rax
    mov dword [rbx + ed.sel_active], 0
    call editor_ui_get_cur_off
    mov [rbx + ed.sel_anchor], rax
    mov dword [rbx + ed.text_dragging], 1
    mov rdi, [rbx + ed.cur_line]
    mov rsi, [rbx + ed.cur_byte]
    call ui_is_double_click
    test eax, eax
    jz .tc_fin
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rdi, rax
    mov rsi, rdx
    mov rdx, [rbx + ed.cur_byte]
    call ui_find_word_bounds
    mov [rbx + ed.cur_byte], rdx
    mov dword [rbx + ed.text_dragging], 0
    cmp rax, rdx
    jae .tc_fin
    push rax
    mov rdi, [rbx + ed.cur_line]
    call editor_line_to_doc_off
    pop rcx
    add rax, rcx
    mov [rbx + ed.sel_anchor], rax
    mov dword [rbx + ed.sel_active], 1
.tc_fin:
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.txt_apply:
    push rbx
    push r12
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12d, eax
    sub ecx, 3
    add rcx, [rbx + ed.top_line]
    mov rax, [rbx + ed.doc_lines]
    dec rax
    cmp rcx, rax
    jbe .ta_lok
    mov rcx, rax
.ta_lok:
    mov [rbx + ed.cur_line], rcx
    call editor_calc_gutter_w
    mov r8d, r12d
    sub r8d, 1
    sub r8d, eax
    test r8d, r8d
    jns .ta_cok
    xor r8d, r8d
.ta_cok:
    add r8d, [rbx + ed.horiz_off]
    push r8
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    pop r8
    mov rdi, rax
    mov rsi, rdx
    mov edx, r8d
    call editor_col_to_byte
    mov [rbx + ed.cur_byte], rax
    pop r12
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.top_click:
    cmp eax, 1
    jl .done
    cmp eax, 9
    jle .tc_exit_edit
    cmp eax, 11
    jl .done
    cmp eax, 16
    jle .k_eol
    cmp eax, 18
    jl .done
    cmp eax, 24
    jle .k_bom
    cmp eax, 26
    jl .done
    cmp eax, 33
    jg .done
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_STRIP_ANSI
    ret
.tc_exit_edit:
    mov edi, 1
    jmp editor_ui_start_confirm

.sb_click:
    test dword [rdi + ev.extra], 1
    jz .done
    mov dword [r15 + ctx.sb_dragging], 1
.sb_apply:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    mov edi, ecx
    mov rsi, [rbx + ed.doc_lines]
    call ui_calc_sb_drag
    mov [rbx + ed.top_line], rax
    pop rbx
    ret

.mw_up:
    test dword [rdi + ev.mods], MOD_CTRL
    jnz .done
    mov rcx, [r15 + ctx.edit_ptr]
    test dword [rdi + ev.mods], MOD_SHIFT
    jnz .mw_left
    cmp qword [rcx + ed.top_line], 3
    jb .mwu_z
    sub qword [rcx + ed.top_line], 3
    jmp .mw_drag_sync
.mw_left:
    cmp dword [rcx + ed.horiz_off], 4
    jb .mwl_z
    sub dword [rcx + ed.horiz_off], 4
    ret
.mwl_z:
    mov dword [rcx + ed.horiz_off], 0
    ret
.mwu_z:
    mov qword [rcx + ed.top_line], 0
    jmp .mw_drag_sync

.mw_dn:
    test dword [rdi + ev.mods], MOD_CTRL
    jnz .done
    mov rcx, [r15 + ctx.edit_ptr]
    test dword [rdi + ev.mods], MOD_SHIFT
    jnz .mw_right
    mov eax, [r15 + ctx.rows]
    sub eax, 5
    cmp eax, 1
    jge .mwd_ok
    mov eax, 1
.mwd_ok:
    mov rdx, [rcx + ed.doc_lines]
    cmp rdx, rax
    jbe .mwu_z
    sub rdx, rax
    add qword [rcx + ed.top_line], 3
    cmp [rcx + ed.top_line], rdx
    jbe .mw_drag_sync
    mov [rcx + ed.top_line], rdx
.mw_drag_sync:
    cmp dword [rcx + ed.text_dragging], 0
    je .done
    mov dword [rcx + ed.sel_active], 1
    mov eax, [r15 + ctx.mouse_x]
    mov ecx, [r15 + ctx.mouse_y]
    cmp ecx, 3
    jge .mwds_y0
    mov ecx, 3
.mwds_y0:
    mov edx, [r15 + ctx.rows]
    sub edx, 3
    cmp ecx, edx
    jle .mwds_y1
    mov ecx, edx
.mwds_y1:
    jmp .txt_apply
.mw_right:
    add dword [rcx + ed.horiz_off], 4
    ret

editor_ui_draw_viewport:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 128 + SYN_BUF_CAP
    mov [rsp + 0], edi
    mov [rsp + 4], esi
    mov [rsp + 8], edx
    mov [rsp + 12], ecx
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .done
    call editor_calc_gutter_w
    mov [rsp + 16], eax

    call editor_ui_get_sel_range
    mov [rsp + 64], eax
    mov [rsp + 72], rcx
    mov [rsp + 80], rdx

    mov r12, [rbx + ed.top_line]
    mov rdi, r12
    call editor_line_to_doc_off
    mov [rsp + 88], rax
    mov rdi, rax
    mov rsi, [rbx + ed.tmp_buf]
    mov rdx, ED_TMP_CAP
    call editor_read_range
    mov [rsp + 96], rax
    mov qword [rsp + 104], 0

    xor r13d, r13d
.row_loop:
    cmp r13d, [rsp + 12]
    jge .done
    cmp r12, [rbx + ed.doc_lines]
    jae .done

    mov dword [rsp + 112], 0
.scan_win:
    mov r8, [rbx + ed.tmp_buf]
    mov r9, [rsp + 104]
    mov r10, [rsp + 96]
    mov rcx, r9
.sw_nl:
    cmp rcx, r10
    jae .sw_eof
    cmp byte [r8 + rcx], 10
    je .sw_found
    inc rcx
    jmp .sw_nl
.sw_eof:
    mov rax, [rsp + 88]
    add rax, r10
    cmp rax, [rbx + ed.doc_bytes]
    jae .sw_last
    test r9, r9
    jz .sw_long
    add [rsp + 88], r9
    mov rcx, r10
    sub rcx, r9
    mov [rsp + 96], rcx
    mov rdi, r8
    lea rsi, [r8 + r9]
    rep movsb
    mov qword [rsp + 104], 0
    mov rax, [rsp + 96]
    mov rdx, ED_TMP_CAP
    sub rdx, rax
    test rdx, rdx
    jz .sw_long
    mov rdi, [rsp + 88]
    add rdi, rax
    mov rsi, [rbx + ed.tmp_buf]
    add rsi, rax
    call editor_read_range
    add [rsp + 96], rax
    jmp .scan_win
.sw_long:
    mov dword [rsp + 112], 1
    mov rcx, r10
    jmp .sw_last
.sw_found:
    mov rax, rcx
    sub rax, r9
    lea r11, [rcx + 1]
    mov [rsp + 104], r11
    jmp .sw_have
.sw_last:
    mov rax, rcx
    sub rax, r9
    mov [rsp + 104], r10
.sw_have:
    lea rsi, [r8 + r9]
    mov [rsp + 24], rsi
    mov rdx, rax
    test rdx, rdx
    jz .sw_nocr
    cmp byte [rsi + rdx - 1], 13
    jne .sw_nocr
    dec rdx
.sw_nocr:
    mov [rsp + 32], rdx
    mov rax, [rsp + 88]
    add rax, r9
    mov [rsp + 56], rax

    mov r14d, TH_BG_MAIN
    xor r8d, r8d
    cmp r12, [rbx + ed.cur_line]
    jne .not_cur
    mov r14d, TH_BG_SELECT
    mov r8d, 1
.not_cur:
    mov edi, [rsp + 0]
    mov esi, [rsp + 4]
    add esi, r13d
    mov edx, [rsp + 16]
    mov rcx, r12
    call ui_draw_gutter_cell
    mov [rsp + 40], r14d
    mov rdi, [rsp + 24]
    mov rsi, [rsp + 32]
    call vp_classify_line
    mov [rsp + 44], eax
    cmp r14d, TH_BG_SELECT
    jne .fg_ok
    cmp eax, TH_FG_MAIN
    jne .fg_ok
    mov dword [rsp + 44], TH_FG_BRIGHT
.fg_ok:
    mov edi, [rsp + 0]
    add edi, [rsp + 16]
    mov esi, [rsp + 4]
    add esi, r13d
    mov edx, [rsp + 8]
    sub edx, [rsp + 16]
    mov ecx, 1
    mov r8d, r14d
    mov r9d, [rsp + 44]
    call ui_fill_rect

    mov rdi, [rsp + 24]
    mov rsi, [rsp + 32]
    mov r8d, [rbx + ed.horiz_off]
    xor ebp, ebp
.h_step:
    cmp ebp, r8d
    jge .h_ok
    test rsi, rsi
    jz .h_empty
    push r8
    call utf8_decode_one
    pop r8
    add rdi, rdx
    sub rsi, rdx
    cmp eax, 9
    je .h_tab
    inc ebp
    jmp .h_step
.h_tab:
    add ebp, 4
    and ebp, -4
    jmp .h_step
.h_empty:
    xor esi, esi
.h_ok:
    mov dword [rsp + 48], 0
    test rsi, rsi
    jz .chk_cur
    mov r14, rdi
    mov rbp, rsi
    cmp dword [r15 + ctx.syntax_off], 0
    jne .ed_plain
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .ed_plain
    mov rdi, [rsp + 24]
    mov rsi, [rsp + 32]
    mov edx, [r15 + ctx.file_syntax]
    lea rcx, [rsp + 128]
    mov r8d, SYN_BUF_CAP
    call syntax_classify_line
    test eax, eax
    jz .ed_plain
    mov ecx, SYN_BUF_CAP
    mov rax, [rsp + 32]
    cmp rax, rcx
    ja .ed_clen_ok
    mov ecx, eax
.ed_clen_ok:
    mov r10, r14
    sub r10, [rsp + 24]
    sub rsp, 32
    mov eax, [rsp + 32 + 40]
    mov [rsp], eax
    lea rax, [rsp + 32 + 128]
    mov [rsp + 8], rax
    mov [rsp + 16], ecx
    mov [rsp + 24], r10
    mov edi, [rsp + 32 + 0]
    add edi, [rsp + 32 + 16]
    mov esi, [rsp + 32 + 4]
    add esi, r13d
    mov rdx, r14
    mov rcx, rbp
    mov r8d, [rsp + 32 + 8]
    sub r8d, [rsp + 32 + 16]
    mov r9d, [rsp + 32 + 44]
    call render_put_text_syntax
    add rsp, 32
    mov [rsp + 48], edx
    jmp .ed_after_draw
.ed_plain:
    mov rdx, r14
    mov rcx, rbp
    sub rsp, 16
    mov eax, [rsp + 16 + 40]
    mov [rsp], eax
    mov edi, [rsp + 16 + 0]
    add edi, [rsp + 16 + 16]
    mov esi, [rsp + 16 + 4]
    add esi, r13d
    mov r8d, [rsp + 16 + 8]
    sub r8d, [rsp + 16 + 16]
    mov r9d, [rsp + 16 + 44]
    call render_put_text_bg
    add rsp, 16
    mov [rsp + 48], edx
.ed_after_draw:

    cmp dword [rsp + 48], 0
    je .chk_cur
    cmp dword [rsp + 8], 2
    jl .chk_cur
    mov edi, [rsp + 0]
    add edi, [rsp + 8]
    dec edi
    mov esi, [rsp + 4]
    add esi, r13d
    mov edx, 0x00BB
    mov ecx, TH_ACCENT_HI
    mov r8d, [rsp + 40]
    xor r9d, r9d
    call render_put_cell

.chk_cur:
    cmp dword [rsp + 64], 0
    je .no_sel_hl
    mov rcx, [rsp + 72]
    mov rdx, [rsp + 80]
    mov r10, [rsp + 56]
    mov r11, [rsp + 32]
    lea r11, [r10 + r11]
    cmp rdx, r10
    jbe .no_sel_hl
    cmp rcx, r11
    jae .no_sel_hl
    cmp rcx, r10
    jae .sh_s0
    mov rcx, r10
.sh_s0:
    cmp rdx, r11
    jbe .sh_s1
    mov rdx, r11
.sh_s1:
    sub rcx, r10
    sub rdx, r10
    push rcx
    push rdx
    mov rdi, [rsp + 16 + 24]
    mov rsi, rcx
    call utf8_byte_to_col
    pop rdx
    pop rcx
    mov r8d, [rbx + ed.horiz_off]
    cmp eax, r8d
    jge .sh_vis
    push rdx
    mov rdi, [rsp + 8 + 24]
    mov rsi, [rsp + 8 + 32]
    mov edx, r8d
    call editor_col_to_byte
    pop rdx
    mov rcx, rax
    mov eax, [rbx + ed.horiz_off]
.sh_vis:
    cmp rcx, rdx
    jae .no_sel_hl
    sub eax, [rbx + ed.horiz_off]
    mov r9d, [rsp + 8]
    sub r9d, [rsp + 16]
    cmp eax, r9d
    jge .no_sel_hl
    sub r9d, eax
    sub rsp, 16
    mov dword [rsp], TH_SEL_BG
    mov edi, [rsp + 16 + 0]
    add edi, [rsp + 16 + 16]
    add edi, eax
    mov esi, [rsp + 16 + 4]
    add esi, r13d
    mov r8, [rsp + 16 + 24]
    add r8, rcx
    mov r10, rdx
    sub r10, rcx
    mov rdx, r8
    mov rcx, r10
    mov r8d, r9d
    mov r9d, TH_SEL_FG
    call render_put_text_bg
    add rsp, 16
.no_sel_hl:
    cmp r12, [rbx + ed.cur_line]
    jne .next_row
    mov rax, [rsp + 24]
    mov rdx, [rsp + 32]
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .cc_ok
    mov rcx, rdx
.cc_ok:
    mov [rsp + 52], rcx
    mov rdi, rax
    mov rsi, rcx
    call utf8_byte_to_col
    mov r8d, [rbx + ed.horiz_off]
    cmp eax, r8d
    jl .next_row
    sub eax, r8d
    mov r9d, [rsp + 8]
    sub r9d, [rsp + 16]
    cmp eax, r9d
    jge .next_row
    mov [rsp + 116], eax
    mov rcx, [rsp + 52]
    mov rdx, [rsp + 32]
    mov rdi, [rsp + 24]
    mov eax, ' '
    cmp rcx, rdx
    jae .cur_draw
    add rdi, rcx
    mov rsi, rdx
    sub rsi, rcx
    call utf8_decode_one
    cmp eax, 9
    jne .cur_draw
    mov eax, ' '
.cur_draw:
    mov edi, [rsp + 0]
    add edi, [rsp + 16]
    add edi, [rsp + 116]
    mov esi, [rsp + 4]
    add esi, r13d
    mov edx, eax
    mov ecx, TH_BG_BAR
    mov r8d, TH_ACCENT_HI
    xor r9d, r9d
    call render_put_cell

.next_row:
    inc r12
    inc r13d
    cmp dword [rsp + 112], 0
    je .row_loop
    mov rdi, r12
    call editor_line_to_doc_off
    mov [rsp + 88], rax
    mov rdi, rax
    mov rsi, [rbx + ed.tmp_buf]
    mov rdx, ED_TMP_CAP
    call editor_read_range
    mov [rsp + 96], rax
    mov qword [rsp + 104], 0
    jmp .row_loop
.done:
    add rsp, 128 + SYN_BUF_CAP
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

editor_ui_draw_progress:
    cmp qword [r15 + ctx.write_fn], 0
    je .ret0
    cmp dword [r15 + ctx.cols], 36
    jl .ret0
    cmp dword [r15 + ctx.rows], 5
    jl .ret0
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 16
    mov r12d, edi
    mov rax, rsi
    mov rcx, rdx
    test rcx, rcx
    jz .p100
    cmp rax, rcx
    jae .p100
    mov r8, 0x00FFFFFFFFFFFFFF
    cmp rcx, r8
    jbe .calc
    shr rax, 10
    shr rcx, 10
    test rcx, rcx
    jz .p100
.calc:
    imul rax, 100
    xor edx, edx
    div rcx
    cmp eax, 100
    jbe .p_ok
.p100:
    mov eax, 100
.p_ok:
    mov r13d, eax
    mov r14d, [r15 + ctx.rows]
    dec r14d
    xor edi, edi
    mov esi, r14d
    mov edx, [r15 + ctx.cols]
    mov ecx, 1
    mov r8d, TH_BG_SELECT
    mov r9d, TH_FG_BRIGHT
    call ui_fill_rect

    lea rdx, [ed_str_prog_save]
    mov ecx, ed_str_prog_save_len
    test r12d, r12d
    jz .lbl
    lea rdx, [ed_str_prog_idx]
    mov ecx, ed_str_prog_idx_len
.lbl:
    mov dword [rsp], TH_BG_SELECT
    mov edi, 1
    mov esi, r14d
    mov r8d, 11
    mov r9d, TH_ACCENT_HI
    call render_put_text_bg

    mov eax, r13d
    imul eax, 20
    xor edx, edx
    mov ecx, 100
    div ecx
    mov r12d, eax
    xor ebx, ebx
.bar:
    cmp ebx, 20
    jge .bar_done
    mov edx, 0x2500
    mov ecx, TH_BORDER
    cmp ebx, r12d
    jge .b_put
    mov edx, 0x2588
    mov ecx, TH_ACCENT_HI
.b_put:
    lea edi, [ebx + 11]
    mov esi, r14d
    mov r8d, TH_BG_SELECT
    xor r9d, r9d
    call render_put_cell
    inc ebx
    jmp .bar
.bar_done:
    mov edi, 31
    mov esi, r14d
    mov edx, ']'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_SELECT
    xor r9d, r9d
    call render_put_cell

    mov edi, 33
    mov esi, r14d
    mov edx, r13d
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_SELECT
    call render_put_num
    lea edi, [33 + eax]
    mov esi, r14d
    mov edx, '%'
    mov ecx, TH_FG_BRIGHT
    mov r8d, TH_BG_SELECT
    xor r9d, r9d
    call render_put_cell

    call render_frame
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbx
.ret0:
    ret

editor_ui_get_cur_off:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_line_to_doc_off
    add rax, [rbx + ed.cur_byte]
    cmp rax, [rbx + ed.doc_bytes]
    jbe .ok
    mov rax, [rbx + ed.doc_bytes]
.ok:
    pop rbx
    ret

editor_ui_get_sel_range:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .none
    cmp dword [rbx + ed.sel_active], 0
    je .none
    call editor_ui_get_cur_off
    mov rcx, [rbx + ed.sel_anchor]
    mov rdx, rax
    cmp rcx, rdx
    je .none
    jb .ok
    xchg rcx, rdx
.ok:
    mov eax, 1
    pop rbx
    ret
.none:
    xor eax, eax
    pop rbx
    ret

editor_ui_delete_sel:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    call editor_ui_get_sel_range
    test eax, eax
    jz .none
    mov rdi, rcx
    mov rsi, rdx
    sub rsi, rcx
    mov dword [rbx + ed.sel_active], 0
    call editor_delete_range_undoable
    cmp eax, 1
    je .ds_noundo
    cmp eax, -1
    je .ds_fail
    mov eax, 1
    pop rbx
    ret
.ds_noundo:
    mov eax, 2
    pop rbx
    ret
.ds_fail:
    mov eax, -1
    pop rbx
    ret
.none:
    xor eax, eax
    pop rbx
    ret

editor_ui_sel_before_move:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    test edi, MOD_SHIFT
    jz .clr
    cmp dword [rbx + ed.sel_active], 0
    jne .done
    call editor_ui_get_cur_off
    mov [rbx + ed.sel_anchor], rax
    mov dword [rbx + ed.sel_active], 1
    jmp .done
.clr:
    mov dword [rbx + ed.sel_active], 0
.done:
    pop rbx
    ret

editor_ui_find_match:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .miss
    mov r12d, edi
    mov r13d, [rbx + ed.find_len]
    test r13d, r13d
    jz .miss
    mov r14, [rbx + ed.doc_bytes]
    cmp r14, r13
    jb .miss
    mov [rsp + 0], r12d
    mov qword [rsp + 8], 0

    call editor_ui_get_cur_off
    test r12d, r12d
    js .bwd_init
    cmp dword [rbx + ed.sel_active], 0
    jne .fwd_go
    inc rax
    cmp rax, r14
    jb .fwd_go
    xor eax, eax
    mov qword [rsp + 8], 1
.fwd_go:
    mov rbp, rax
    mov [rsp + 16], rbp
.fwd_pass:
    mov rax, rbp
.fwd_loop:
    cmp rax, r14
    jae .fwd_wrap
    mov [rsp + 24], rax
    mov rdi, rax
    mov rsi, [rbx + ed.tmp_buf]
    mov rdx, ED_TMP_CAP
    call editor_read_range
    cmp rax, r13
    jb .fwd_wrap
    mov rdi, [rbx + ed.tmp_buf]
    mov rsi, rax
    lea rdx, [rbx + ed.find_buf]
    mov rcx, r13
    mov r8d, [r15 + ctx.case_sensitive]
    push rax
    call query_find_span
    pop r9
    cmp rax, -1
    jne .found_fwd
    mov rax, [rsp + 24]
    cmp r9, ED_TMP_CAP
    jb .fwd_wrap
    add rax, ED_TMP_CAP
    sub rax, r13
    cmp qword [rsp + 8], 0
    je .fwd_loop
    mov rcx, [rsp + 16]
    add rcx, r13
    cmp rax, rcx
    jae .miss
    jmp .fwd_loop
.found_fwd:
    add rax, [rsp + 24]
    jmp .found
.fwd_wrap:
    cmp qword [rsp + 8], 0
    jne .miss
    mov qword [rsp + 8], 1
    xor ebp, ebp
    jmp .fwd_pass

.bwd_init:
    cmp dword [rbx + ed.sel_active], 0
    je .bi_ok
    mov rcx, [rbx + ed.sel_anchor]
    cmp rcx, rax
    jae .bi_ok
    mov rax, rcx
.bi_ok:
    mov rbp, rax
    mov [rsp + 16], rbp
.bwd_loop:
    test rbp, rbp
    jz .bwd_wrap
    xor eax, eax
    cmp rbp, ED_TMP_CAP
    jbe .bl_off
    mov rax, rbp
    sub rax, ED_TMP_CAP
.bl_off:
    mov [rsp + 24], rax
    mov rdx, rbp
    sub rdx, rax
    cmp rdx, r13
    jb .bwd_wrap
    mov rdi, rax
    mov rsi, [rbx + ed.tmp_buf]
    call editor_read_range
    cmp rax, r13
    jb .bwd_wrap
    mov r9, rax
    xor r10d, r10d
    mov r11, -1
.bl_last:
    mov rax, r9
    sub rax, r10
    cmp rax, r13
    jb .bl_done
    mov rdi, [rbx + ed.tmp_buf]
    add rdi, r10
    mov rsi, rax
    lea rdx, [rbx + ed.find_buf]
    mov rcx, r13
    mov r8d, [r15 + ctx.case_sensitive]
    push r9
    push r10
    push r11
    call query_find_span
    pop r11
    pop r10
    pop r9
    cmp rax, -1
    je .bl_done
    add rax, r10
    mov r11, rax
    lea r10, [rax + 1]
    jmp .bl_last
.bl_done:
    cmp r11, -1
    jne .found_bwd
    mov rax, [rsp + 24]
    test rax, rax
    jz .bwd_wrap
    lea rbp, [rax + r13]
    cmp qword [rsp + 8], 0
    je .bl_no_stop
    mov rcx, [rsp + 16]
    cmp rax, rcx
    jb .miss
.bl_no_stop:
    cmp rbp, r14
    jbe .bwd_loop
    mov rbp, r14
    jmp .bwd_loop
.found_bwd:
    mov rax, r11
    add rax, [rsp + 24]
    jmp .found
.bwd_wrap:
    cmp qword [rsp + 8], 0
    jne .miss
    mov qword [rsp + 8], 1
    mov rbp, r14
    jmp .bwd_loop

.found:
    mov dword [rbx + ed.sel_active], 1
    mov [rbx + ed.sel_anchor], rax
    lea rdi, [rax + r13]
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .f_vh
    mov ecx, 1
.f_vh:
    shr ecx, 1
    cmp rax, rcx
    jbe .f_tz
    sub rax, rcx
    mov [rbx + ed.top_line], rax
    jmp .f_msg
.f_tz:
    mov qword [rbx + ed.top_line], 0
.f_msg:
    cmp qword [rsp + 8], 0
    je .f_clr
    lea rax, [ed_str_wrapped]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    jmp .f_fin
.f_clr:
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
.f_fin:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    call editor_ui_sync_want_col
    jmp editor_ui_clamp_view

.miss:
    lea rax, [ed_str_not_found]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_not_found_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ed_tab_ch             db 9
ed_str_saved          db 'saved'
ed_str_saved_len      = $ - ed_str_saved
ed_str_undone         db 'undone'
ed_str_undone_len     = $ - ed_str_undone
ed_str_no_undo        db 'nothing undo'
ed_str_no_undo_len    = $ - ed_str_no_undo
ed_str_redone         db 'redone'
ed_str_redone_len     = $ - ed_str_redone
ed_str_no_redo        db 'nothing redo'
ed_str_no_redo_len    = $ - ed_str_no_redo
ed_str_copied         db 'copied'
ed_str_copied_len     = $ - ed_str_copied
ed_str_cut            db 'cut'
ed_str_cut_len        = $ - ed_str_cut
ed_str_copied_trunc   db 'copied (16M max)'
ed_str_copied_trunc_len = $ - ed_str_copied_trunc
ed_str_cut_big        db 'too big to cut'
ed_str_cut_big_len    = $ - ed_str_cut_big
ed_str_wrapped        db 'wrapped'
ed_str_wrapped_len    = $ - ed_str_wrapped
ed_str_not_found      db 'not found'
ed_str_not_found_len  = $ - ed_str_not_found
ed_str_prog_save      db 'Saving   ['
ed_str_prog_save_len  = $ - ed_str_prog_save
ed_str_prog_idx       db 'Indexing ['
ed_str_prog_idx_len   = $ - ed_str_prog_idx
ed_str_enter_name     db 'enter name'
ed_str_enter_name_len = $ - ed_str_enter_name
ed_str_locked         db 'file locked'
ed_str_locked_len     = $ - ed_str_locked
ed_str_save_fail      db 'save failed'
ed_str_save_fail_len  = $ - ed_str_save_fail
ed_str_open_fail      db 'edit failed'
ed_str_open_fail_len  = $ - ed_str_open_fail
