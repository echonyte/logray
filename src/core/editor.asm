ED_PIECES_RES = 16777216
ED_ADD_RES    = 67108864
ED_UNDO_RES   = 4194304
ED_UDATA_RES  = 67108864
ED_UDATA_WARN = 50331648
ED_LINE_CAP   = 8192
ED_LINE_MAX   = 16777216
ED_TMP_CAP    = 65536
ED_CLIP_CAP   = 16777216
ED_SAVE_BUF   = 1048576

editor_alloc_state:
    push rbx
    call editor_free
    mov rdi, sizeof.EditState
    call sys_alloc
    test rax, rax
    jz .fail
    mov rbx, rax
    mov [r15 + ctx.edit_ptr], rbx

    lea rdi, [rbx + ed.pieces]
    mov rsi, ED_PIECES_RES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free

    lea rdi, [rbx + ed.add_buf]
    mov rsi, ED_ADD_RES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free

    lea rdi, [rbx + ed.undo_ops]
    mov rsi, ED_UNDO_RES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free

    lea rdi, [rbx + ed.undo_data]
    mov rsi, ED_UDATA_RES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free

    lea rdi, [rbx + ed.redo_ops]
    mov rsi, ED_UNDO_RES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free

    mov rdi, ED_LINE_CAP
    call sys_alloc
    test rax, rax
    jz .fail_free
    mov [rbx + ed.line_buf], rax
    mov qword [rbx + ed.line_cap], ED_LINE_CAP

    mov rdi, ED_TMP_CAP
    call sys_alloc
    test rax, rax
    jz .fail_free
    mov [rbx + ed.tmp_buf], rax

    xor eax, eax
    pop rbx
    ret
.fail_free:
    call editor_free
.fail:
    mov eax, -1
    pop rbx
    ret

editor_free:
    push rbx
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .done
    mov rdi, [rbx + ed.line_buf]
    test rdi, rdi
    jz .f1
    call sys_free
.f1:
    mov rdi, [rbx + ed.tmp_buf]
    test rdi, rdi
    jz .f2
    call sys_free
.f2:
    lea rdi, [rbx + ed.pieces]
    call vmem_arr_free
    lea rdi, [rbx + ed.add_buf]
    call vmem_arr_free
    lea rdi, [rbx + ed.undo_ops]
    call vmem_arr_free
    lea rdi, [rbx + ed.undo_data]
    call vmem_arr_free
    lea rdi, [rbx + ed.redo_ops]
    call vmem_arr_free
    mov rdi, rbx
    call sys_free
    mov qword [r15 + ctx.edit_ptr], 0
.done:
    mov dword [r15 + ctx.edit_mode], 0
    mov dword [r15 + ctx.edit_dirty], 0
    pop rbx
    ret

editor_init_empty:
    push rbx
    call editor_alloc_state
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.piece_cnt], 0
    mov qword [rbx + ed.add_len], 0
    mov qword [rbx + ed.undo_cnt], 0
    mov qword [rbx + ed.undo_data_len], 0
    mov qword [rbx + ed.redo_cnt], 0
    mov qword [rbx + ed.doc_bytes], 0
    mov qword [rbx + ed.doc_lines], 1
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 0
    mov qword [rbx + ed.top_line], 0
    mov qword [rbx + ed.sel_anchor], 0
    mov dword [rbx + ed.want_col], 0
    mov dword [rbx + ed.horiz_off], 0
    mov dword [rbx + ed.orig_crlf], 0
    mov dword [rbx + ed.orig_bom], 0
    mov dword [rbx + ed.new_file], 1
    mov dword [rbx + ed.pending_action], 0
    mov dword [rbx + ed.sel_active], 0
    mov dword [rbx + ed.text_dragging], 0
    mov dword [rbx + ed.in_paste], 0
    mov dword [rbx + ed.undo_warned], 0
    mov dword [rbx + ed.find_len], 0
    mov dword [rbx + ed.cache_valid], 0
    mov dword [r15 + ctx.save_flags], 0
    mov dword [r15 + ctx.edit_mode], 1
    mov dword [r15 + ctx.edit_dirty], 0
    xor eax, eax
    pop rbx
    ret
.fail:
    mov eax, -1
    pop rbx
    ret

editor_reinit_after_save:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13d, esi
    mov r14d, edx
    call editor_alloc_state
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    mov [rbx + ed.orig_crlf], r13d
    mov [rbx + ed.orig_bom], r14d
    mov dword [rbx + ed.new_file], 0
    mov qword [rbx + ed.redo_cnt], 0
    mov qword [rbx + ed.sel_anchor], 0
    mov dword [rbx + ed.want_col], 0
    mov dword [rbx + ed.pending_action], 0
    mov dword [rbx + ed.sel_active], 0
    mov dword [rbx + ed.text_dragging], 0
    mov dword [rbx + ed.in_paste], 0
    mov dword [rbx + ed.undo_warned], 0
    mov dword [rbx + ed.cache_valid], 0
    test r12, r12
    jnz .dl_ok
    mov r12d, 1
.dl_ok:
    mov rax, [r15 + ctx.file_size]
    mov rcx, [r15 + ctx.data_start_offset]
    cmp rax, rcx
    ja .have_bytes
    xor r8d, r8d
    mov qword [rbx + ed.piece_cnt], 0
    jmp .set_meta
.have_bytes:
    sub rax, rcx
    mov r8, rax
    lea r9, [r12 - 1]
    push rcx
    push r8
    push r9
    lea rdi, [rbx + ed.pieces]
    mov esi, sizeof.Piece
    call vmem_arr_ensure
    pop r9
    pop r8
    pop rcx
    test eax, eax
    jnz .fail_free
    mov rax, qword [rbx + ed.pieces + va.base]
    mov dword [rax + pc.src], PIECE_SRC_ORIG
    mov dword [rax + pc.pad], 0
    mov [rax + pc.off], rcx
    mov [rax + pc.len], r8
    mov [rax + pc.nl_cnt], r9
    mov qword [rbx + ed.piece_cnt], 1
.set_meta:
    mov [rbx + ed.doc_bytes], r8
    mov [rbx + ed.doc_lines], r12
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 0
    mov qword [rbx + ed.top_line], 0
    mov dword [rbx + ed.horiz_off], 0
    mov dword [r15 + ctx.edit_mode], 1
    mov dword [r15 + ctx.edit_dirty], 0
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail_free:
    call editor_free
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_init_from_file:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov ebp, [r15 + ctx.tail_paused]
    cmp dword [r15 + ctx.has_file], 0
    je .fail
    call filter_quiesce
    mov dword [r15 + ctx.tail_paused], 1
    cmp dword [r15 + ctx.index_done], 0
    jne .idx_ok
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .idx_ok
.idx_wait:
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, 50
    call sys_wait_handle
    test eax, eax
    jz .idx_done
    mov edi, 1
    mov rsi, [r15 + ctx.indexed_bytes]
    mov rdx, [r15 + ctx.file_size]
    call editor_ui_draw_progress
    cmp qword [r15 + ctx.poll_fn], 0
    je .idx_wait
    sub rsp, 48
.idx_ev_loop:
    mov rdi, rsp
    xor esi, esi
    mov rax, [r15 + ctx.poll_fn]
    call rax
    test eax, eax
    jz .idx_ev_done
    cmp dword [rsp + ev.type], UI_EVENT_QUIT
    je .idx_abort_quit
    cmp dword [rsp + ev.type], UI_EVENT_KEY
    jne .idx_ev_loop
    mov eax, [rsp + ev.code]
    cmp eax, KEY_ESC
    je .idx_abort_esc
    test dword [rsp + ev.mods], MOD_CTRL
    jz .idx_ev_loop
    cmp eax, 'C'
    je .idx_abort_quit
    cmp eax, 'c'
    je .idx_abort_quit
    cmp eax, 'Q'
    je .idx_abort_quit
    cmp eax, 'q'
    je .idx_abort_quit
    jmp .idx_ev_loop
.idx_abort_quit:
    add rsp, 48
    mov dword [r15 + ctx.quit], 1
    jmp .fail
.idx_abort_esc:
    add rsp, 48
    jmp .fail_cancel
.idx_ev_done:
    add rsp, 48
    jmp .idx_wait
.idx_done:
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
    mov qword [r15 + ctx.idx_thread], 0
.idx_ok:
    call editor_alloc_state
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    mov dword [rbx + ed.orig_crlf], 0
    mov dword [rbx + ed.orig_bom], 0
    mov dword [rbx + ed.new_file], 0
    mov dword [r15 + ctx.save_flags], 0
    cmp qword [r15 + ctx.data_start_offset], 3
    jne .sniff_eol
    mov dword [rbx + ed.orig_bom], 1
    or dword [r15 + ctx.save_flags], SAVE_FLAG_BOM
.sniff_eol:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rbx + ed.tmp_buf]
    mov rdx, 4096
    mov rcx, [r15 + ctx.data_start_offset]
    call sys_pread
    cmp rax, 2
    jl .make_piece
    mov rcx, rax
    dec rcx
    mov rdi, [rbx + ed.tmp_buf]
    xor r8, r8
.cr_scan:
    cmp r8, rcx
    jae .make_piece
    cmp byte [rdi + r8], 13
    jne .cr_next
    cmp byte [rdi + r8 + 1], 10
    jne .cr_next
    mov dword [rbx + ed.orig_crlf], 1
    or dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF
    jmp .make_piece
.cr_next:
    inc r8
    jmp .cr_scan

.make_piece:
    mov r12, [r15 + ctx.indexed_bytes]
    test r12, r12
    jnz .mp_have_sz
    mov r12, [r15 + ctx.file_size]
.mp_have_sz:
    mov r13, [r15 + ctx.data_start_offset]
    cmp r12, r13
    ja .have_bytes
    xor r12d, r12d
    xor r14d, r14d
    mov qword [rbx + ed.piece_cnt], 0
    jmp .set_meta
.have_bytes:
    sub r12, r13
    mov r14, [r15 + ctx.total_lines]
    cmp dword [r15 + ctx.ends_with_nl], 0
    jne .nl_ok
    test r14, r14
    jz .nl_ok
    dec r14
.nl_ok:
    lea rdi, [rbx + ed.pieces]
    mov esi, sizeof.Piece
    call vmem_arr_ensure
    test eax, eax
    jnz .fail_free
    mov rax, qword [rbx + ed.pieces + va.base]
    mov dword [rax + pc.src], PIECE_SRC_ORIG
    mov dword [rax + pc.pad], 0
    mov [rax + pc.off], r13
    mov [rax + pc.len], r12
    mov [rax + pc.nl_cnt], r14
    mov qword [rbx + ed.piece_cnt], 1
.set_meta:
    mov [rbx + ed.doc_bytes], r12
    lea rax, [r14 + 1]
    mov [rbx + ed.doc_lines], rax
    mov rcx, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .cl_chk
    cmp qword [r15 + ctx.total_matches], 0
    je .cl_chk
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .cl_chk
    mov rcx, rax
.cl_chk:
    cmp rcx, r14
    jbe .cl_ok
    mov rcx, r14
.cl_ok:
    mov [rbx + ed.cur_line], rcx
    mov rdi, rcx
    call editor_line_span
    mov rax, [r15 + ctx.cur_byte]
    cmp rax, rdx
    jbe .cb_init_ok
    mov rax, rdx
.cb_init_ok:
    mov [rbx + ed.cur_byte], rax
    mov eax, [r15 + ctx.want_col]
    mov [rbx + ed.want_col], eax
    mov rax, [rbx + ed.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .center_top
    mov rax, [r15 + ctx.top_line]
    mov [rbx + ed.top_line], rax
    jmp .top_set
.center_top:
    mov rax, [rbx + ed.cur_line]
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .ct_vh
    mov ecx, 1
.ct_vh:
    shr ecx, 1
    cmp rax, rcx
    jbe .ct_z
    sub rax, rcx
    mov [rbx + ed.top_line], rax
    jmp .top_set
.ct_z:
    mov qword [rbx + ed.top_line], 0
.top_set:
    mov eax, [r15 + ctx.horiz_off]
    mov [rbx + ed.horiz_off], eax
    mov qword [rbx + ed.redo_cnt], 0
    mov qword [rbx + ed.sel_anchor], 0
    mov dword [rbx + ed.pending_action], 0
    mov dword [rbx + ed.sel_active], 0
    mov dword [rbx + ed.text_dragging], 0
    mov dword [rbx + ed.in_paste], 0
    mov dword [rbx + ed.undo_warned], 0
    mov dword [rbx + ed.find_len], 0
    mov dword [rbx + ed.cache_valid], 0
    mov dword [r15 + ctx.edit_mode], 1
    mov dword [r15 + ctx.edit_dirty], 0
    mov [r15 + ctx.prev_tail_paused], ebp
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail_free:
    call editor_free
.fail:
    mov [r15 + ctx.tail_paused], ebp
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail_cancel:
    mov [r15 + ctx.tail_paused], ebp
    mov eax, -2
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

editor_orig_byte_to_line:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    cmp r12, [r15 + ctx.data_start_offset]
    jbe .zero
    mov r8, [r15 + ctx.cp_count]
    test r8, r8
    jz .from_start
    mov r9, qword [r15 + ctx.cp_arr + va.base]
    xor eax, eax
    lea rcx, [r8 - 1]
.bs:
    cmp rax, rcx
    jae .bs_done
    mov rdx, rax
    add rdx, rcx
    inc rdx
    shr rdx, 1
    mov r10, rdx
    shl r10, 4
    cmp [r9 + r10 + cp.byte_off], r12
    jbe .bs_r
    lea rcx, [rdx - 1]
    jmp .bs
.bs_r:
    mov rax, rdx
    jmp .bs
.bs_done:
    shl rax, 4
    mov r13, [r9 + rax + cp.byte_off]
    mov r14, [r9 + rax + cp.line_num]
    jmp .scan
.from_start:
    mov r13, [r15 + ctx.data_start_offset]
    xor r14d, r14d
.scan:
    cmp r13, r12
    jae .ret_line
    mov rdx, r12
    sub rdx, r13
    cmp rdx, ED_TMP_CAP
    jbe .len_ok
    mov rdx, ED_TMP_CAP
.len_ok:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rbx + ed.tmp_buf]
    mov rcx, r13
    call sys_pread
    cmp rax, 0
    jle .ret_line
    add r13, rax
    mov rdi, [rbx + ed.tmp_buf]
    mov rsi, rax
    xor edx, edx
    xor ecx, ecx
    mov rax, [fn_scan_newlines]
    call rax
    add r14, rax
    jmp .scan
.ret_line:
    mov rax, r14
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_count_nl_span:
    test rdx, rdx
    jz .zero
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rsi
    mov r13, rdx
    cmp edi, PIECE_SRC_ADD
    jne .orig
    mov rdi, qword [rbx + ed.add_buf + va.base]
    add rdi, r12
    mov rsi, r13
    xor edx, edx
    xor ecx, ecx
    mov rax, [fn_scan_newlines]
    call rax
    jmp .done
.orig:
    cmp r13, ED_TMP_CAP
    jbe .orig_small
    cmp qword [r15 + ctx.cp_count], 0
    je .orig_small
    mov rdi, r12
    add rdi, r13
    call editor_orig_byte_to_line
    mov r14, rax
    mov rdi, r12
    call editor_orig_byte_to_line
    sub r14, rax
    mov rax, r14
    jmp .done
.orig_small:
    xor r14d, r14d
.os_loop:
    test r13, r13
    jz .os_done
    mov rdx, r13
    cmp rdx, ED_TMP_CAP
    jbe .os_len
    mov rdx, ED_TMP_CAP
.os_len:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rbx + ed.tmp_buf]
    mov rcx, r12
    call sys_pread
    cmp rax, 0
    jle .os_done
    add r12, rax
    sub r13, rax
    mov rdi, [rbx + ed.tmp_buf]
    mov rsi, rax
    xor edx, edx
    xor ecx, ecx
    mov rax, [fn_scan_newlines]
    call rax
    add r14, rax
    jmp .os_loop
.os_done:
    mov rax, r14
.done:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    ret

editor_split_at:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov rbp, [rbx + ed.piece_cnt]
    xor r13d, r13d
    xor r14d, r14d
.walk:
    cmp r13, rbp
    jae .ret_end
    mov r8, qword [rbx + ed.pieces + va.base]
    mov r9, r13
    shl r9, 5
    add r8, r9
    cmp r14, r12
    je .ret_idx
    mov r10, [r8 + pc.len]
    lea r11, [r14 + r10]
    cmp r12, r11
    jb .split_here
    mov r14, r11
    inc r13
    jmp .walk
.ret_end:
    mov rax, rbp
    jmp .ret
.ret_idx:
    mov rax, r13
    jmp .ret
.split_here:
    mov rax, r12
    sub rax, r14
    mov [rsp + 0], rax
    mov ecx, [r8 + pc.src]
    mov [rsp + 8], ecx
    mov rax, [r8 + pc.off]
    mov [rsp + 16], rax
    mov rax, [r8 + pc.len]
    mov [rsp + 24], rax

    lea rsi, [rbp + 1]
    shl rsi, 5
    lea rdi, [rbx + ed.pieces]
    call vmem_arr_ensure
    test eax, eax
    jnz .fail

    mov rdi, [rsp + 8]
    mov rsi, [rsp + 16]
    mov rdx, [rsp + 0]
    call editor_count_nl_span
    mov r14, rax

    mov r8, qword [rbx + ed.pieces + va.base]
    mov r9, r13
    shl r9, 5
    add r8, r9
    mov r10, [r8 + pc.nl_cnt]
    sub r10, r14

    mov rcx, rbp
    sub rcx, r13
    dec rcx
    test rcx, rcx
    jz .write_pair
    shl rcx, 2
    lea rsi, [r8 + sizeof.Piece]
    lea rdi, [rsi + sizeof.Piece]
    lea rax, [rcx * 8 - 8]
    add rsi, rax
    add rdi, rax
    std
    rep movsq
    cld
.write_pair:
    mov rax, [rsp + 0]
    mov [r8 + pc.len], rax
    mov [r8 + pc.nl_cnt], r14
    mov ecx, [rsp + 8]
    mov dword [r8 + sizeof.Piece + pc.src], ecx
    mov dword [r8 + sizeof.Piece + pc.pad], 0
    mov rdx, [rsp + 16]
    add rdx, rax
    mov [r8 + sizeof.Piece + pc.off], rdx
    mov rdx, [rsp + 24]
    sub rdx, rax
    mov [r8 + sizeof.Piece + pc.len], rdx
    mov [r8 + sizeof.Piece + pc.nl_cnt], r10
    inc qword [rbx + ed.piece_cnt]
    lea rax, [r13 + 1]
    jmp .ret
.fail:
    mov rax, -1
.ret:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

editor_read_range:
    test rdx, rdx
    jz .zero
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov qword [rsp + 0], 0
    mov rbp, [rbx + ed.piece_cnt]
    xor r8d, r8d
    xor r9d, r9d
.loop:
    test r14, r14
    jz .done
    cmp r8, rbp
    jae .done
    mov r10, qword [rbx + ed.pieces + va.base]
    mov r11, r8
    shl r11, 5
    add r10, r11
    mov rax, [r10 + pc.len]
    lea rcx, [r9 + rax]
    cmp r12, rcx
    jae .next_piece
    mov rsi, r12
    sub rsi, r9
    mov rdx, rax
    sub rdx, rsi
    cmp rdx, r14
    jbe .take_ok
    mov rdx, r14
.take_ok:
    mov [rsp + 8], r8
    mov [rsp + 16], rcx
    mov [rsp + 24], rdx
    cmp dword [r10 + pc.src], PIECE_SRC_ADD
    jne .read_orig
    mov rax, qword [rbx + ed.add_buf + va.base]
    add rax, [r10 + pc.off]
    add rax, rsi
    mov rsi, rax
    mov rdi, r13
    mov rcx, rdx
    rep movsb
    mov rax, rdx
    jmp .after_copy
.read_orig:
    mov rcx, [r10 + pc.off]
    add rcx, rsi
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, r13
    call sys_pread
.after_copy:
    mov r8, [rsp + 8]
    mov rcx, [rsp + 16]
    mov rdx, [rsp + 24]
    cmp rax, 0
    jle .done
    add r13, rax
    add r12, rax
    sub r14, rax
    add [rsp + 0], rax
.next_piece:
    mov r9, rcx
    inc r8
    jmp .loop
.done:
    mov rax, [rsp + 0]
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.zero:
    xor eax, eax
    ret

editor_raw_insert:
    test rdx, rdx
    jz .ok0
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov [rsp + 0], rsi
    mov r13, rdx
    cmp r12, [rbx + ed.doc_bytes]
    jbe .off_ok
    mov r12, [rbx + ed.doc_bytes]
.off_ok:
    mov r14, [rbx + ed.add_len]
    lea rsi, [r14 + r13]
    lea rdi, [rbx + ed.add_buf]
    call vmem_arr_ensure
    test eax, eax
    jnz .fail
    mov rdi, qword [rbx + ed.add_buf + va.base]
    add rdi, r14
    mov rsi, [rsp + 0]
    mov rcx, r13
    rep movsb
    lea rax, [r14 + r13]
    mov [rbx + ed.add_len], rax

    mov edi, PIECE_SRC_ADD
    mov rsi, r14
    mov rdx, r13
    call editor_count_nl_span
    mov [rsp + 8], rax

    mov rbp, [rbx + ed.piece_cnt]
    xor r8d, r8d
    xor r9d, r9d
.coal_walk:
    cmp r8, rbp
    jae .no_coal
    mov r10, qword [rbx + ed.pieces + va.base]
    mov r11, r8
    shl r11, 5
    add r10, r11
    add r9, [r10 + pc.len]
    cmp r9, r12
    jne .cw_next
    cmp dword [r10 + pc.src], PIECE_SRC_ADD
    jne .no_coal
    mov rax, [r10 + pc.off]
    add rax, [r10 + pc.len]
    cmp rax, r14
    jne .no_coal
    add [r10 + pc.len], r13
    mov rax, [rsp + 8]
    add [r10 + pc.nl_cnt], rax
    add [rbx + ed.doc_bytes], r13
    add [rbx + ed.doc_lines], rax
    mov dword [rbx + ed.cache_valid], 0
    xor eax, eax
    jmp .ret
.cw_next:
    cmp r9, r12
    ja .no_coal
    inc r8
    jmp .coal_walk

.no_coal:
    mov rdi, r12
    call editor_split_at
    cmp rax, -1
    je .fail
    mov r12, rax
    mov rbp, [rbx + ed.piece_cnt]
    lea rsi, [rbp + 1]
    shl rsi, 5
    lea rdi, [rbx + ed.pieces]
    call vmem_arr_ensure
    test eax, eax
    jnz .fail
    mov r8, qword [rbx + ed.pieces + va.base]
    mov r9, r12
    shl r9, 5
    add r8, r9
    mov rcx, rbp
    sub rcx, r12
    test rcx, rcx
    jz .ins_here
    shl rcx, 2
    mov rsi, r8
    lea rdi, [r8 + sizeof.Piece]
    lea rax, [rcx * 8 - 8]
    add rsi, rax
    add rdi, rax
    std
    rep movsq
    cld
.ins_here:
    mov dword [r8 + pc.src], PIECE_SRC_ADD
    mov dword [r8 + pc.pad], 0
    mov [r8 + pc.off], r14
    mov [r8 + pc.len], r13
    mov rax, [rsp + 8]
    mov [r8 + pc.nl_cnt], rax
    inc qword [rbx + ed.piece_cnt]
    add [rbx + ed.doc_bytes], r13
    add [rbx + ed.doc_lines], rax
    mov dword [rbx + ed.cache_valid], 0
    xor eax, eax
    jmp .ret
.fail:
    mov eax, -1
.ret:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.ok0:
    xor eax, eax
    ret

editor_raw_delete:
    test rsi, rsi
    jz .ok0
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov r13, rsi
    mov rax, [rbx + ed.doc_bytes]
    cmp r12, rax
    jae .ok_pop
    sub rax, r12
    cmp r13, rax
    jbe .len_ok
    mov r13, rax
.len_ok:
    mov rdi, r12
    call editor_split_at
    cmp rax, -1
    je .fail
    mov r14, rax
    lea rdi, [r12 + r13]
    call editor_split_at
    cmp rax, -1
    je .fail
    mov rbp, rax
    cmp rbp, r14
    jbe .ok_pop

    mov r8, qword [rbx + ed.pieces + va.base]
    xor r9d, r9d
    mov r10, r14
.sum_nl:
    cmp r10, rbp
    jae .shift
    mov r11, r10
    shl r11, 5
    add r9, [r8 + r11 + pc.nl_cnt]
    inc r10
    jmp .sum_nl
.shift:
    mov rcx, [rbx + ed.piece_cnt]
    sub rcx, rbp
    test rcx, rcx
    jz .upd
    shl rcx, 2
    mov rdi, r14
    shl rdi, 5
    add rdi, r8
    mov rsi, rbp
    shl rsi, 5
    add rsi, r8
    rep movsq
.upd:
    mov rax, rbp
    sub rax, r14
    sub [rbx + ed.piece_cnt], rax
    sub [rbx + ed.doc_bytes], r13
    sub [rbx + ed.doc_lines], r9
    cmp qword [rbx + ed.doc_lines], 1
    jae .rd_inv
    mov qword [rbx + ed.doc_lines], 1
.rd_inv:
    mov dword [rbx + ed.cache_valid], 0
.ok_pop:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.ok0:
    xor eax, eax
    ret

editor_line_to_doc_off:
    test rdi, rdi
    jz .fast_zero
    mov rax, [r15 + ctx.edit_ptr]
    cmp dword [rax + ed.cache_valid], 0
    je .miss_cache
    cmp rdi, [rax + ed.cache_line]
    jne .miss_cache
    mov rax, [rax + ed.cache_off]
    ret
.fast_zero:
    xor eax, eax
    ret
.miss_cache:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov [rsp + 24], rdi
    mov rbp, [rbx + ed.piece_cnt]
    xor r8d, r8d
    xor r9d, r9d
    xor r10d, r10d
.walk:
    cmp r8, rbp
    jae .ret_end
    mov r11, qword [rbx + ed.pieces + va.base]
    mov rax, r8
    shl rax, 5
    add r11, rax
    mov rcx, [r11 + pc.nl_cnt]
    lea rdx, [r10 + rcx]
    cmp r12, rdx
    jbe .inside
    mov r10, rdx
    add r9, [r11 + pc.len]
    inc r8
    jmp .walk
.inside:
    mov r13, r12
    sub r13, r10
    test r13, r13
    jz .ret_r9
    mov r14, [r11 + pc.off]
    mov [rsp + 0], r14
    mov rax, [r11 + pc.len]
    mov [rsp + 8], rax
    mov [rsp + 16], r9
    cmp dword [r11 + pc.src], PIECE_SRC_ADD
    jne .scan_orig
    mov rdi, qword [rbx + ed.add_buf + va.base]
    add rdi, r14
    mov rsi, rax
    xor ecx, ecx
.sa_loop:
    cmp rcx, rsi
    jae .ret_end
    cmp byte [rdi + rcx], 10
    jne .sa_next
    dec r13
    jnz .sa_next
    lea rax, [r9 + rcx + 1]
    jmp .ret
.sa_next:
    inc rcx
    jmp .sa_loop

.scan_orig:
    mov r12, r14
    mov rbp, [rsp + 8]
    cmp r13, 64
    jbe .so_loop
    cmp qword [r15 + ctx.cp_count], 0
    je .so_loop
    mov rdi, r14
    call editor_orig_byte_to_line
    mov r10, rax
    push r10
    lea rdi, [r10 + r13]
    call vp_find_checkpoint
    pop r10
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, [rcx + rax + cp.byte_off]
    mov r8, [rcx + rax + cp.line_num]
    cmp rdx, r14
    jb .so_loop
    mov r11, [rsp + 0]
    add r11, [rsp + 8]
    cmp rdx, r11
    ja .so_loop
    sub r8, r10
    cmp r8, r13
    ja .so_loop
    je .so_exact
    sub r13, r8
    mov rax, rdx
    sub rax, r14
    mov r12, rdx
    sub rbp, rax
    jmp .so_loop
.so_exact:
    mov rax, rdx
    sub rax, [rsp + 0]
    add rax, [rsp + 16]
    jmp .ret

.so_loop:
    test rbp, rbp
    jz .ret_end
    mov rdx, rbp
    cmp rdx, ED_TMP_CAP
    jbe .so_len
    mov rdx, ED_TMP_CAP
.so_len:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rbx + ed.tmp_buf]
    mov rcx, r12
    call sys_pread
    cmp rax, 0
    jle .ret_end
    mov rdi, [rbx + ed.tmp_buf]
    xor ecx, ecx
.so_b:
    cmp rcx, rax
    jae .so_next_buf
    cmp byte [rdi + rcx], 10
    jne .so_inc
    dec r13
    jnz .so_inc
    lea rax, [r12 + rcx + 1]
    sub rax, [rsp + 0]
    add rax, [rsp + 16]
    jmp .ret
.so_inc:
    inc rcx
    jmp .so_b
.so_next_buf:
    add r12, rax
    sub rbp, rax
    jmp .so_loop

.ret_r9:
    mov rax, r9
    jmp .ret
.ret_end:
    mov rax, [rbx + ed.doc_bytes]
    jmp .ret
.zero:
    xor eax, eax
.ret:
    mov rcx, [rsp + 24]
    mov [rbx + ed.cache_line], rcx
    mov [rbx + ed.cache_off], rax
    mov dword [rbx + ed.cache_valid], 1
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

editor_doc_off_to_line_byte:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    cmp r12, [rbx + ed.doc_bytes]
    jbe .off_ok
    mov r12, [rbx + ed.doc_bytes]
.off_ok:
    mov rbp, [rbx + ed.piece_cnt]
    xor r8d, r8d
    xor r9d, r9d
    xor r13d, r13d
.walk:
    cmp r8, rbp
    jae .have_line
    mov r11, qword [rbx + ed.pieces + va.base]
    mov rax, r8
    shl rax, 5
    add r11, rax
    mov rcx, [r11 + pc.len]
    lea rdx, [r9 + rcx]
    cmp r12, rdx
    jb .inside
    mov r9, rdx
    add r13, [r11 + pc.nl_cnt]
    inc r8
    jmp .walk
.inside:
    mov rdx, r12
    sub rdx, r9
    test rdx, rdx
    jz .have_line
    mov edi, [r11 + pc.src]
    mov rsi, [r11 + pc.off]
    call editor_count_nl_span
    add r13, rax
.have_line:
    mov r14, r13
    mov rdi, r14
    call editor_line_to_doc_off
    mov rdx, r12
    sub rdx, rax
    mov rax, r14
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

editor_read_line:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    call editor_line_span
    mov r12, rax
    mov r13, rdx
    mov rax, ED_LINE_MAX - 1
    cmp r13, rax
    jbe .rl_len_ok
    mov r13, rax
.rl_len_ok:
    mov rax, [rbx + ed.line_cap]
    cmp r13, rax
    jb .rl_have_buf
    lea r14, [r13 + 1 + 4095]
    and r14, -4096
    mov rcx, rax
    shl rcx, 1
    cmp r14, rcx
    jae .rl_cap_grow
    mov r14, rcx
.rl_cap_grow:
    cmp r14, ED_LINE_MAX
    jbe .rl_cap_ok
    mov r14, ED_LINE_MAX
.rl_cap_ok:
    mov rdi, r14
    call sys_alloc
    test rax, rax
    jz .rl_oom
    push rax
    mov rdi, [rbx + ed.line_buf]
    test rdi, rdi
    jz .rl_no_old
    call sys_free
.rl_no_old:
    pop rax
    mov [rbx + ed.line_buf], rax
    mov [rbx + ed.line_cap], r14
    jmp .rl_have_buf
.rl_oom:
    mov r13, [rbx + ed.line_cap]
    dec r13
.rl_have_buf:
    test r13, r13
    jz .rl_empty
    mov rdi, r12
    mov rsi, [rbx + ed.line_buf]
    mov rdx, r13
    call editor_read_range
    mov rdx, rax
    jmp .rl_done
.rl_empty:
    xor edx, edx
.rl_done:
    mov rax, [rbx + ed.line_buf]
    mov byte [rax + rdx], 0
    mov r8, r12
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_line_span:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 16
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    call editor_line_to_doc_off
    mov r13, rax
    lea r14, [r12 + 1]
    cmp r14, [rbx + ed.doc_lines]
    jae .ls_last
    mov rdi, r14
    call editor_line_to_doc_off
    mov r14, rax
    sub r14, r13
    mov rdx, r14
    test rdx, rdx
    jz .ls_done
    cmp rdx, 2
    jae .ls_rd2
    lea rdi, [r13 + r14 - 1]
    mov rsi, rsp
    mov edx, 1
    call editor_read_range
    mov rdx, r14
    test rax, rax
    jz .ls_done
    cmp byte [rsp], 10
    jne .ls_done
    dec rdx
    jmp .ls_done
.ls_rd2:
    lea rdi, [r13 + r14 - 2]
    mov rsi, rsp
    mov edx, 2
    call editor_read_range
    mov rdx, r14
    cmp rax, 2
    jne .ls_done
    cmp byte [rsp + 1], 10
    jne .ls_done
    dec rdx
    cmp byte [rsp], 13
    jne .ls_done
    dec rdx
    jmp .ls_done
.ls_last:
    mov r14, [rbx + ed.doc_bytes]
    cmp r14, r13
    jae .ls_lsub
    xor r14d, r14d
    jmp .ls_ldone
.ls_lsub:
    sub r14, r13
.ls_ldone:
    mov rdx, r14
.ls_done:
    mov rax, r13
    mov rcx, r14
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_push_undo_raw:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    mov r8, rcx
    mov r10, [rbx + ed.undo_cnt]
    lea rsi, [r10 + 1]
    shl rsi, 5
    lea rdi, [rbx + ed.undo_ops]
    push r8
    call vmem_arr_ensure
    pop r8
    test eax, eax
    jnz .fail
    mov r9, qword [rbx + ed.undo_ops + va.base]
    mov r10, [rbx + ed.undo_cnt]
    mov r11, r10
    shl r11, 5
    add r9, r11
    mov dword [r9 + uo.kind], r12d
    mov dword [r9 + uo.pad], 0
    mov [r9 + uo.doc_off], r13
    mov [r9 + uo.len], r14
    mov [r9 + uo.buf_off], r8
    inc qword [rbx + ed.undo_cnt]
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_push_redo_raw:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    mov r8, rcx
    mov r10, [rbx + ed.redo_cnt]
    lea rsi, [r10 + 1]
    shl rsi, 5
    lea rdi, [rbx + ed.redo_ops]
    push r8
    call vmem_arr_ensure
    pop r8
    test eax, eax
    jnz .fail
    mov r9, qword [rbx + ed.redo_ops + va.base]
    mov r10, [rbx + ed.redo_cnt]
    mov r11, r10
    shl r11, 5
    add r9, r11
    mov dword [r9 + uo.kind], r12d
    mov dword [r9 + uo.pad], 0
    mov [r9 + uo.doc_off], r13
    mov [r9 + uo.len], r14
    mov [r9 + uo.buf_off], r8
    inc qword [rbx + ed.redo_cnt]
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_push_undo:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.redo_cnt], 0
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    mov r8, rcx
    cmp r12d, UNDO_INS
    jne .new_op
    cmp r14, 4
    ja .new_op
    mov rax, [rbx + ed.undo_cnt]
    test rax, rax
    jz .new_op
    mov r9, qword [rbx + ed.undo_ops + va.base]
    lea r10, [rax - 1]
    shl r10, 5
    add r9, r10
    cmp dword [r9 + uo.kind], UNDO_INS
    jne .new_op
    cmp qword [r9 + uo.buf_off], -1
    jne .new_op
    mov r11, [r9 + uo.doc_off]
    add r11, [r9 + uo.len]
    cmp r11, r13
    jne .new_op
    mov rax, [r9 + uo.len]
    add rax, r14
    cmp rax, 64
    ja .new_op
    mov [r9 + uo.len], rax
    xor eax, eax
    jmp .ret
.new_op:
    mov edi, r12d
    mov rsi, r13
    mov rdx, r14
    mov rcx, r8
    call editor_push_undo_raw
.ret:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_insert_bytes:
    test rsi, rsi
    jz .ok0
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov r13, rsi
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .cb_ok
    mov rcx, rdx
.cb_ok:
    lea r14, [rax + rcx]
    mov rdi, r14
    mov rsi, r12
    mov rdx, r13
    call editor_raw_insert
    test eax, eax
    jnz .fail
    mov edi, UNDO_INS
    mov rsi, r14
    mov rdx, r13
    mov rcx, -1
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    lea rdi, [r14 + r13]
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    xor eax, eax
    jmp .ret
.fail:
    mov eax, -1
.ret:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.ok0:
    xor eax, eax
    ret

editor_save_undo_bytes:
    push rbx
    push r12
    push r13
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov r13, rsi
    mov r8, [rbx + ed.undo_data_len]
    lea rsi, [r8 + r13]
    lea rdi, [rbx + ed.undo_data]
    push r8
    call vmem_arr_ensure
    pop r8
    test eax, eax
    jnz .fail
    mov rsi, qword [rbx + ed.undo_data + va.base]
    add rsi, r8
    mov rdi, r12
    mov rdx, r13
    push r8
    call editor_read_range
    pop r8
    cmp rax, r13
    jne .fail
    lea rax, [r8 + r13]
    mov [rbx + ed.undo_data_len], rax
    cmp dword [rbx + ed.undo_warned], 0
    jne .uw_done
    cmp rax, ED_UDATA_WARN
    jb .uw_done
    mov dword [rbx + ed.undo_warned], 1
    lea rcx, [ed_str_undo_warn]
    mov [r15 + ctx.status_msg], rcx
    mov dword [r15 + ctx.status_msg_len], ed_str_undo_warn_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.uw_done:
    mov rax, r8
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov rax, -1
    pop r13
    pop r12
    pop rbx
    ret

editor_backspace:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 16
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .cb_ok
    mov rcx, rdx
.cb_ok:
    test rcx, rcx
    jz .join_prev
    lea r12, [rax + rcx]
    mov r13, rcx
    cmp r13, 4
    jbe .bs_rd_ok
    mov r13d, 4
.bs_rd_ok:
    mov rdi, r12
    sub rdi, r13
    mov rsi, rsp
    mov rdx, r13
    call editor_read_range
    test rax, rax
    jz .ok
    mov r14, rax
    mov rcx, rax
.utf_back:
    dec r14
    test r14, r14
    jz .del_in_line
    movzx r9d, byte [rsp + r14]
    and r9d, 0xC0
    cmp r9d, 0x80
    je .utf_back
.del_in_line:
    mov r13, rcx
    sub r13, r14
    sub r12, r13
    mov rdi, r12
    mov rsi, r13
    call editor_save_undo_bytes
    cmp rax, -1
    je .fail
    mov r14, rax
    mov rdi, r12
    mov rsi, r13
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov edi, UNDO_DEL
    mov rsi, r12
    mov rdx, r13
    mov rcx, r14
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    mov rdi, r12
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    xor eax, eax
    jmp .ret
.join_prev:
    mov rdi, [rbx + ed.cur_line]
    test rdi, rdi
    jz .ok
    dec rdi
    call editor_line_span
    lea r12, [rax + rdx]
    mov r13, rcx
    sub r13, rdx
    test r13, r13
    jz .ok
.sep_ok:
    mov rdi, r12
    mov rsi, r13
    call editor_save_undo_bytes
    cmp rax, -1
    je .fail
    mov r14, rax
    mov rdi, r12
    mov rsi, r13
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov edi, UNDO_DEL
    mov rsi, r12
    mov rdx, r13
    mov rcx, r14
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    mov rdi, r12
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
.ok:
    xor eax, eax
    jmp .ret
.fail:
    mov eax, -1
.ret:
    add rsp, 16
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_delete_fwd:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov r9, [rbx + ed.cur_byte]
    cmp r9, rdx
    jbe .cb_ok
    mov r9, rdx
.cb_ok:
    cmp r9, rdx
    jae .join_next
    lea r12, [r8 + r9]
    lea rdi, [rax + r9]
    mov rsi, rdx
    sub rsi, r9
    call utf8_decode_one
    mov r13d, edx
    test r13d, r13d
    jz .ok
    jmp .do_del
.join_next:
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    cmp [rbx + ed.cur_byte], rdx
    jb .ok
    mov r10, [rbx + ed.cur_line]
    inc r10
    cmp r10, [rbx + ed.doc_lines]
    jae .ok
    lea r12, [rax + rdx]
    mov r13, rcx
    sub r13, rdx
    test r13, r13
    jz .ok
.do_del:
    mov rdi, r12
    mov rsi, r13
    call editor_save_undo_bytes
    cmp rax, -1
    je .fail
    mov r14, rax
    mov rdi, r12
    mov rsi, r13
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov edi, UNDO_DEL
    mov rsi, r12
    mov rdx, r13
    mov rcx, r14
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    mov rdi, r12
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
.ok:
    xor eax, eax
    jmp .ret
.fail:
    mov eax, -1
.ret:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_undo:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov rax, [rbx + ed.undo_cnt]
    test rax, rax
    jz .empty
    dec rax
    mov r8, qword [rbx + ed.undo_ops + va.base]
    shl rax, 5
    add r8, rax
    mov r12d, [r8 + uo.kind]
    mov r13, [r8 + uo.doc_off]
    mov r14, [r8 + uo.len]
    mov r9, [r8 + uo.buf_off]
    cmp r12d, UNDO_INS
    jne .undo_del_pop
    cmp r9, -1
    jne .undo_ins_have
    mov rdi, r13
    mov rsi, r14
    call editor_save_undo_bytes
    cmp rax, -1
    je .fail
    mov r9, rax
.undo_ins_have:
    dec qword [rbx + ed.undo_cnt]
    mov edi, UNDO_INS
    mov rsi, r13
    mov rdx, r14
    mov rcx, r9
    call editor_push_redo_raw
    mov rdi, r13
    mov rsi, r14
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov rdi, r13
    jmp .set_cur
.undo_del_pop:
    dec qword [rbx + ed.undo_cnt]
.undo_del:
    push r9
    mov edi, UNDO_DEL
    mov rsi, r13
    mov rdx, r14
    mov rcx, r9
    call editor_push_redo_raw
    pop r9
    mov rsi, qword [rbx + ed.undo_data + va.base]
    add rsi, r9
    mov rdi, r13
    mov rdx, r14
    call editor_raw_insert
    test eax, eax
    jnz .fail
    lea rdi, [r13 + r14]
.set_cur:
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    cmp qword [rbx + ed.undo_cnt], 0
    jne .ok
    mov dword [r15 + ctx.edit_dirty], 0
.ok:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.empty:
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_redo:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov rax, [rbx + ed.redo_cnt]
    test rax, rax
    jz .empty
    dec rax
    mov [rbx + ed.redo_cnt], rax
    mov r8, qword [rbx + ed.redo_ops + va.base]
    shl rax, 5
    add r8, rax
    mov r12d, [r8 + uo.kind]
    mov r13, [r8 + uo.doc_off]
    mov r14, [r8 + uo.len]
    mov r9, [r8 + uo.buf_off]
    cmp r12d, UNDO_INS
    jne .redo_del
    mov rsi, qword [rbx + ed.undo_data + va.base]
    add rsi, r9
    push r9
    mov rdi, r13
    mov rdx, r14
    call editor_raw_insert
    pop r9
    test eax, eax
    jnz .fail
    mov edi, UNDO_INS
    mov rsi, r13
    mov rdx, r14
    mov rcx, r9
    call editor_push_undo_raw
    lea rdi, [r13 + r14]
    jmp .set_cur
.redo_del:
    push r9
    mov rdi, r13
    mov rsi, r14
    call editor_raw_delete
    pop r9
    test eax, eax
    jnz .fail
    mov edi, UNDO_DEL
    mov rsi, r13
    mov rdx, r14
    mov rcx, r9
    call editor_push_undo_raw
    mov rdi, r13
.set_cur:
    mov dword [r15 + ctx.edit_dirty], 1
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.empty:
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_is_word_byte:
    cmp al, 0x80
    jae .yes
    cmp al, '_'
    je .yes
    cmp al, '0'
    jb .no
    cmp al, '9'
    jbe .yes
    cmp al, 'A'
    jb .no
    cmp al, 'Z'
    jbe .yes
    cmp al, 'a'
    jb .no
    cmp al, 'z'
    jbe .yes
.no:
    xor eax, eax
    ret
.yes:
    mov eax, 1
    ret

editor_delete_range_undoable:
    test rsi, rsi
    jz .ok0
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, rdi
    mov r13, rsi
    call editor_save_undo_bytes
    cmp rax, -1
    je .no_undo
    mov r14, rax
    mov rdi, r12
    mov rsi, r13
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov edi, UNDO_DEL
    mov rsi, r12
    mov rdx, r13
    mov rcx, r14
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    mov rdi, r12
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.no_undo:
    mov rdi, r12
    mov rsi, r13
    call editor_raw_delete
    test eax, eax
    jnz .fail
    mov qword [rbx + ed.undo_cnt], 0
    mov qword [rbx + ed.redo_cnt], 0
    mov qword [rbx + ed.undo_data_len], 0
    mov dword [rbx + ed.undo_warned], 0
    mov dword [r15 + ctx.edit_dirty], 1
    mov rdi, r12
    call editor_doc_off_to_line_byte
    mov [rbx + ed.cur_line], rax
    mov [rbx + ed.cur_byte], rdx
    lea rax, [ed_str_del_no_undo]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_del_no_undo_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    mov eax, 1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.ok0:
    xor eax, eax
    ret

editor_delete_word_left:
    push rbx
    push r12
    push r13
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .cb_ok
    mov rcx, rdx
.cb_ok:
    test rcx, rcx
    jz .bs
    mov r12, rcx
    mov r13, rax
.skip_nw:
    test r12, r12
    jz .del
    mov al, [r13 + r12 - 1]
    call editor_is_word_byte
    test eax, eax
    jnz .skip_w
    dec r12
    jmp .skip_nw
.skip_w:
    test r12, r12
    jz .del
    mov al, [r13 + r12 - 1]
    call editor_is_word_byte
    test eax, eax
    jz .del
    dec r12
    jmp .skip_w
.del:
    lea rdi, [r8 + r12]
    mov rsi, rcx
    sub rsi, r12
    call editor_delete_range_undoable
    pop r13
    pop r12
    pop rbx
    ret
.bs:
    pop r13
    pop r12
    pop rbx
    jmp editor_backspace

editor_delete_word_right:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_read_line
    mov rcx, [rbx + ed.cur_byte]
    cmp rcx, rdx
    jbe .cb_ok
    mov rcx, rdx
.cb_ok:
    cmp rcx, rdx
    jae .dfwd
    mov r12, rcx
    mov r13, rax
    mov r14, rdx
.skip_w:
    cmp r12, r14
    jae .del
    mov al, [r13 + r12]
    call editor_is_word_byte
    test eax, eax
    jz .skip_nw
    inc r12
    jmp .skip_w
.skip_nw:
    cmp r12, r14
    jae .del
    mov al, [r13 + r12]
    call editor_is_word_byte
    test eax, eax
    jnz .del
    inc r12
    jmp .skip_nw
.del:
    lea rdi, [r8 + rcx]
    mov rsi, r12
    sub rsi, rcx
    call editor_delete_range_undoable
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.dfwd:
    pop r14
    pop r13
    pop r12
    pop rbx
    jmp editor_delete_fwd

editor_dup_line:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    mov r12, rax
    mov r13, rdx
    lea rax, [r13 + 1]
    cmp rax, ED_TMP_CAP
    jbe .dl_tmp
    mov rdi, rax
    call sys_alloc
    test rax, rax
    jz .fail
    mov r14, rax
    mov byte [r14], 10
    mov rdi, r12
    lea rsi, [r14 + 1]
    mov rdx, r13
    call editor_read_range
    lea rdi, [r12 + r13]
    mov rsi, r14
    lea rdx, [r13 + 1]
    push rdi
    push rdx
    call editor_raw_insert
    pop rdx
    pop rdi
    push rax
    push rdi
    push rdx
    mov rdi, r14
    call sys_free
    pop rdx
    pop rdi
    pop rax
    jmp .dl_after
.dl_tmp:
    mov r14, [rbx + ed.tmp_buf]
    mov byte [r14], 10
    test r13, r13
    jz .ins
    mov rdi, r12
    lea rsi, [r14 + 1]
    mov rdx, r13
    call editor_read_range
.ins:
    lea rdi, [r12 + r13]
    mov rsi, r14
    lea rdx, [r13 + 1]
    push rdi
    push rdx
    call editor_raw_insert
    pop rdx
    pop rdi
.dl_after:
    test eax, eax
    jnz .fail
    mov rsi, rdi
    mov edi, UNDO_INS
    mov rcx, -1
    call editor_push_undo
    mov dword [r15 + ctx.edit_dirty], 1
    inc qword [rbx + ed.cur_line]
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

editor_delete_line:
    push rbx
    push r12
    push r13
    sub rsp, 16
    mov rbx, [r15 + ctx.edit_ptr]
    mov rdi, [rbx + ed.cur_line]
    call editor_line_span
    mov r12, rax
    mov r13, rcx
    mov r10, [rbx + ed.cur_line]
    inc r10
    cmp r10, [rbx + ed.doc_lines]
    jb .del_go
    test r12, r12
    jz .del_go
    cmp r12, 2
    jae .dl_chk2
    dec r12
    inc r13
    jmp .del_go
.dl_chk2:
    lea rdi, [r12 - 2]
    mov rsi, rsp
    mov edx, 2
    call editor_read_range
    cmp rax, 2
    jne .dl_sub1
    cmp byte [rsp + 1], 10
    jne .del_go
    cmp byte [rsp], 13
    jne .dl_sub1
    sub r12, 2
    add r13, 2
    jmp .del_go
.dl_sub1:
    dec r12
    inc r13
.del_go:
    mov rdi, r12
    mov rsi, r13
    call editor_delete_range_undoable
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret

editor_save_to_path_u8:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 544 + 128
    mov rbx, [r15 + ctx.edit_ptr]
    test rbx, rbx
    jz .fail
    test rsi, rsi
    jz .fail
    cmp rsi, 496
    ja .fail
    mov [rsp + 544 + 0], rdi
    mov [rsp + 544 + 8], rsi
    mov [rsp + 544 + 16], edx
    mov qword [rsp + 544 + 32], 0
    mov qword [rsp + 544 + 40], 0
    mov dword [rsp + 544 + 48], 0
    mov dword [rsp + 544 + 52], 0
    mov qword [rsp + 544 + 80], 0
    mov qword [rsp + 544 + 88], 0
    mov qword [rsp + 544 + 96], 0
    mov qword [rsp + 544 + 104], 0
    mov qword [rsp + 544 + 112], 4194304
    mov dword [rsp + 544 + 120], 0

    mov eax, [rbx + ed.orig_crlf]
    mov ecx, edx
    and ecx, SAVE_FLAG_CRLF
    test eax, eax
    setnz al
    test ecx, ecx
    setnz cl
    cmp al, cl
    jne .no_direct
    test edx, SAVE_FLAG_STRIP_ANSI
    jnz .no_direct
    mov dword [rsp + 544 + 120], 1
.no_direct:

    mov rdi, [rsp + 544 + 0]
    mov rsi, [rsp + 544 + 8]
    mov rdx, rsp
    mov ecx, 540
    call sys_prepare_save_target_u8
    test rax, rax
    jz .fail
    mov [rsp + 544 + 0], rsp
    mov [rsp + 544 + 8], rax
    mov [rsp + 544 + 24], rax

    mov rdi, ED_SAVE_BUF
    call sys_alloc
    test rax, rax
    jz .in_fallback
    mov [rsp + 544 + 32], rax
    mov qword [rsp + 544 + 80], ED_SAVE_BUF
    jmp .alloc_out
.in_fallback:
    mov rdi, ED_TMP_CAP
    call sys_alloc
    test rax, rax
    jz .fail
    mov [rsp + 544 + 32], rax
    mov qword [rsp + 544 + 80], ED_TMP_CAP

.alloc_out:
    mov rdi, ED_SAVE_BUF
    call sys_alloc
    test rax, rax
    jz .out_fallback
    mov [rsp + 544 + 88], rax
    mov qword [rsp + 544 + 96], ED_SAVE_BUF
    mov r13, rax
    jmp .open_tmp
.out_fallback:
    mov r13, [rbx + ed.tmp_buf]
    mov qword [rsp + 544 + 96], ED_TMP_CAP

.open_tmp:
    mov rdi, 544
    call sys_alloc
    test rax, rax
    jz .fail_free_bufs
    mov [rsp + 544 + 0], rax
    push rax
    mov rdi, rsp
    add rdi, 8
    mov rsi, [rsp + 8 + 544 + 8]
    mov rdx, rax
    mov ecx, 540
    call sys_open_save_tmp_u8
    pop rcx
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_free_tpath
    mov [rsp + 544 + 24], rdx
    mov rbp, rax

    mov rax, [rbx + ed.doc_bytes]
    cmp rax, 1048576
    jb .no_prog0
    xor edi, edi
    xor esi, esi
    mov rdx, rax
    call editor_ui_draw_progress
.no_prog0:

    xor r14d, r14d
    test dword [rsp + 544 + 16], SAVE_FLAG_BOM
    jz .pieces_start
    mov byte [r13 + 0], 0xEF
    mov byte [r13 + 1], 0xBB
    mov byte [r13 + 2], 0xBF
    mov r14d, 3

.pieces_start:
    mov qword [rsp + 544 + 56], 0
.piece_loop:
    mov r8, [rsp + 544 + 56]
    cmp r8, [rbx + ed.piece_cnt]
    jae .eof_flush
    mov rax, qword [rbx + ed.pieces + va.base]
    mov rcx, r8
    shl rcx, 5
    add rax, rcx
    mov edx, [rax + pc.src]
    mov [rsp + 544 + 64], edx
    mov rcx, [rax + pc.off]
    mov [rsp + 544 + 72], rcx
    mov r12, [rax + pc.len]
    inc qword [rsp + 544 + 56]

    cmp dword [rsp + 544 + 120], 0
    je .chunk_loop
    cmp dword [rsp + 544 + 64], PIECE_SRC_ORIG
    jne .chunk_loop
    cmp dword [rsp + 544 + 48], 0
    jne .chunk_loop
    test r14d, r14d
    jz .dir_loop
    mov rdi, rbp
    mov rsi, r13
    mov edx, r14d
    call sys_write_handle
    cmp rax, -1
    je .fail_close
    xor r14d, r14d

.dir_loop:
    test r12, r12
    jz .piece_loop
    mov rdx, r12
    cmp rdx, [rsp + 544 + 80]
    jbe .dl_ok
    mov rdx, [rsp + 544 + 80]
.dl_ok:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rsp + 544 + 32]
    mov rcx, [rsp + 544 + 72]
    call sys_pread
    cmp rax, 0
    jle .fail_close
    push rax
    mov rdi, rbp
    mov rsi, [rsp + 8 + 544 + 32]
    mov rdx, rax
    call sys_write_handle
    pop rcx
    cmp rax, -1
    je .fail_close
    add [rsp + 544 + 72], rcx
    sub r12, rcx
    add [rsp + 544 + 104], rcx
    mov rax, [rsp + 544 + 104]
    cmp rax, [rsp + 544 + 112]
    jb .dir_loop
    add qword [rsp + 544 + 112], 4194304
    xor edi, edi
    mov rsi, rax
    mov rdx, [rbx + ed.doc_bytes]
    call editor_ui_draw_progress
    jmp .dir_loop

.chunk_loop:
    test r12, r12
    jz .piece_loop
    cmp dword [rsp + 544 + 64], PIECE_SRC_ADD
    jne .rd_orig
    mov rsi, qword [rbx + ed.add_buf + va.base]
    add rsi, [rsp + 544 + 72]
    mov rax, r12
    add [rsp + 544 + 72], rax
    sub r12, rax
    jmp .proc_chunk
.rd_orig:
    mov rdx, r12
    cmp rdx, [rsp + 544 + 80]
    jbe .rd_len
    mov rdx, [rsp + 544 + 80]
.rd_len:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [rsp + 544 + 32]
    mov rcx, [rsp + 544 + 72]
    call sys_pread
    cmp rax, 0
    jle .fail_close
    add [rsp + 544 + 72], rax
    sub r12, rax
    mov rsi, [rsp + 544 + 32]

.proc_chunk:
    add [rsp + 544 + 104], rax
    mov r8, [rsp + 544 + 96]
    sub r8, 4
    xor ecx, ecx
    mov r9d, [rsp + 544 + 48]
    mov r10d, [rsp + 544 + 52]
    mov r11d, [rsp + 544 + 16]
    test r11d, SAVE_FLAG_STRIP_ANSI
    jnz .ansi_loop

.fast_loop:
    cmp rcx, rax
    jae .chunk_done
    movzx edx, byte [rsi + rcx]
    inc rcx
    cmp dl, 13
    je .f_cr
    cmp dl, 10
    je .f_lf
    test r9d, r9d
    jz .f_emit
    mov byte [r13 + r14], 13
    inc r14d
    xor r9d, r9d
.f_emit:
    mov [r13 + r14], dl
    inc r14d
    jmp .f_chk
.f_cr:
    test r9d, r9d
    jz .f_set_cr
    mov byte [r13 + r14], 13
    inc r14d
.f_set_cr:
    mov r9d, 1
    jmp .f_chk
.f_lf:
    xor r9d, r9d
    test r11d, SAVE_FLAG_CRLF
    jz .f_lf_only
    mov byte [r13 + r14], 13
    inc r14d
.f_lf_only:
    mov byte [r13 + r14], 10
    inc r14d
.f_chk:
    cmp r14, r8
    jb .fast_loop
    mov [rsp + 544 + 40], rcx
    mov [rsp + 544 + 48], r9d
    mov [rsp + 544 + 52], r10d
    push rax
    push rsi
    push r8
    mov rdi, rbp
    mov rsi, r13
    mov edx, r14d
    call sys_write_handle
    mov rdx, rax
    pop r8
    pop rsi
    pop rax
    cmp rdx, -1
    je .fail_close
    xor r14d, r14d
    mov rcx, [rsp + 544 + 40]
    mov r9d, [rsp + 544 + 48]
    mov r10d, [rsp + 544 + 52]
    mov r11d, [rsp + 544 + 16]
    jmp .fast_loop

.ansi_loop:
    cmp rcx, rax
    jae .chunk_done
    movzx edx, byte [rsi + rcx]
    inc rcx
    test r10d, r10d
    jz .as_norm
    cmp r10d, 1
    je .as_esc
    cmp r10d, 2
    je .as_csi
    cmp r10d, 3
    je .as_osc
    cmp dl, 10
    je .as_nl_break
    xor r10d, r10d
    cmp dl, '\'
    je .ansi_loop
    mov r10d, 3
    jmp .ansi_loop
.as_esc:
    cmp dl, '['
    je .as_to_csi
    cmp dl, ']'
    je .as_to_osc
    xor r10d, r10d
    jmp .a_put_esc_then
.as_to_csi:
    mov r10d, 2
    jmp .ansi_loop
.as_to_osc:
    mov r10d, 3
    jmp .ansi_loop
.as_csi:
    cmp dl, 10
    je .as_nl_break
    cmp dl, 0x40
    jb .ansi_loop
    cmp dl, 0x7E
    ja .ansi_loop
    xor r10d, r10d
    jmp .ansi_loop
.as_osc:
    cmp dl, 10
    je .as_nl_break
    cmp dl, 7
    je .as_osc_end
    cmp dl, 27
    jne .ansi_loop
    mov r10d, 4
    jmp .ansi_loop
.as_nl_break:
    xor r10d, r10d
    jmp .a_emit_dl
.as_osc_end:
    xor r10d, r10d
    jmp .ansi_loop
.as_norm:
    cmp dl, 27
    jne .a_emit_dl
    mov r10d, 1
    jmp .ansi_loop
.a_put_esc_then:
    test r9d, r9d
    jz .ap_e
    mov byte [r13 + r14], 13
    inc r14d
    xor r9d, r9d
.ap_e:
    mov byte [r13 + r14], 27
    inc r14d
.a_emit_dl:
    cmp dl, 13
    je .a_cr
    cmp dl, 10
    je .a_lf
    test r9d, r9d
    jz .a_put
    mov byte [r13 + r14], 13
    inc r14d
    xor r9d, r9d
.a_put:
    mov [r13 + r14], dl
    inc r14d
    jmp .a_chk
.a_cr:
    test r9d, r9d
    jz .a_set_cr
    mov byte [r13 + r14], 13
    inc r14d
.a_set_cr:
    mov r9d, 1
    jmp .a_chk
.a_lf:
    xor r9d, r9d
    test r11d, SAVE_FLAG_CRLF
    jz .a_lf_only
    mov byte [r13 + r14], 13
    inc r14d
.a_lf_only:
    mov byte [r13 + r14], 10
    inc r14d
.a_chk:
    cmp r14, r8
    jb .ansi_loop
    mov [rsp + 544 + 40], rcx
    mov [rsp + 544 + 48], r9d
    mov [rsp + 544 + 52], r10d
    push rax
    push rsi
    push r8
    mov rdi, rbp
    mov rsi, r13
    mov edx, r14d
    call sys_write_handle
    mov rdx, rax
    pop r8
    pop rsi
    pop rax
    cmp rdx, -1
    je .fail_close
    xor r14d, r14d
    mov rcx, [rsp + 544 + 40]
    mov r9d, [rsp + 544 + 48]
    mov r10d, [rsp + 544 + 52]
    mov r11d, [rsp + 544 + 16]
    jmp .ansi_loop

.chunk_done:
    mov [rsp + 544 + 48], r9d
    mov [rsp + 544 + 52], r10d
    mov rax, [rsp + 544 + 104]
    cmp rax, [rsp + 544 + 112]
    jb .chunk_loop
    add qword [rsp + 544 + 112], 4194304
    xor edi, edi
    mov rsi, rax
    mov rdx, [rbx + ed.doc_bytes]
    call editor_ui_draw_progress
    jmp .chunk_loop

.eof_flush:
    cmp dword [rsp + 544 + 48], 0
    je .ef_chk
    mov byte [r13 + r14], 13
    inc r14d
.ef_chk:
    test r14d, r14d
    jz .ef_close
    mov rdi, rbp
    mov rsi, r13
    mov edx, r14d
    call sys_write_handle
    cmp rax, -1
    je .fail_close
.ef_close:
    mov rdi, rbp
    call sys_sync_handle
    cmp rax, -1
    je .fail_close
    mov rdi, rbp
    call sys_close
    mov rax, [rbx + ed.doc_bytes]
    cmp rax, 1048576
    jb .ef_free
    xor edi, edi
    mov rsi, rax
    mov rdx, rax
    call editor_ui_draw_progress
.ef_free:
    mov rdi, [rsp + 544 + 88]
    test rdi, rdi
    jz .ef_fi
    call sys_free
    mov qword [rsp + 544 + 88], 0
.ef_fi:
    mov rdi, [rsp + 544 + 32]
    test rdi, rdi
    jz .do_ren
    call sys_free
    mov qword [rsp + 544 + 32], 0
.do_ren:
    mov rdi, [rsp + 544 + 0]
    mov rsi, [rsp + 544 + 24]
    mov rdx, rsp
    mov rcx, [rsp + 544 + 8]
    call sys_rename_replace_u8
    test eax, eax
    jz .ok_free_tp

    cmp dword [r15 + ctx.has_file], 0
    je .fail_unlink
    cmp dword [r15 + ctx.is_pipe], 0
    jne .fail_unlink
    mov ecx, [r15 + ctx.file_path_u8_len]
    cmp rcx, [rsp + 544 + 8]
    jne .fail_unlink
    mov rsi, [r15 + ctx.file_path_u8]
    mov rdi, rsp
    repe cmpsb
    jne .fail_unlink
    call filter_quiesce
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .rc_ui
    lock inc dword [r15 + ctx.doc_gen]
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
    mov qword [r15 + ctx.idx_thread], 0
.rc_ui:
    mov rdi, [r15 + ctx.file_handle_ui]
    test rdi, rdi
    jz .rc_idx
    call sys_close
    mov qword [r15 + ctx.file_handle_ui], 0
.rc_idx:
    mov rdi, [r15 + ctx.file_handle_idx]
    test rdi, rdi
    jz .rc_srch
    call sys_close
    mov qword [r15 + ctx.file_handle_idx], 0
.rc_srch:
    mov rdi, [r15 + ctx.file_handle_srch]
    test rdi, rdi
    jz .retry_ren
    call sys_close
    mov qword [r15 + ctx.file_handle_srch], 0
.retry_ren:
    mov rdi, [rsp + 544 + 0]
    mov rsi, [rsp + 544 + 24]
    mov rdx, rsp
    mov rcx, [rsp + 544 + 8]
    call sys_rename_replace_u8
    test eax, eax
    jz .ok_free_tp
    push qword [r15 + ctx.cur_line]
    push qword [r15 + ctx.top_line]
    mov eax, [r15 + ctx.horiz_off]
    push rax
    push rax
    call file_close_current
    call file_open_current
    mov r8d, eax
    pop rax
    pop rax
    mov [r15 + ctx.horiz_off], eax
    pop qword [r15 + ctx.top_line]
    pop qword [r15 + ctx.cur_line]
    test r8d, r8d
    jnz .fail_unlink
    mov dword [r15 + ctx.tail_paused], 1
.ro_done:
    mov rdi, [rsp + 544 + 0]
    mov rsi, [rsp + 544 + 24]
    call sys_unlink_u8
    mov rdi, [rsp + 544 + 0]
    call sys_free
    mov eax, -2
    jmp .ret

.fail_close:
    mov rdi, rbp
    call sys_close
.fail_unlink:
    mov rdi, [rsp + 544 + 0]
    mov rsi, [rsp + 544 + 24]
    call sys_unlink_u8
.fail_free_tpath:
    mov rdi, [rsp + 544 + 0]
    test rdi, rdi
    jz .fail_free_bufs
    call sys_free
.fail_free_bufs:
    mov rdi, [rsp + 544 + 88]
    test rdi, rdi
    jz .ff_in
    call sys_free
    mov qword [rsp + 544 + 88], 0
.ff_in:
    mov rdi, [rsp + 544 + 32]
    test rdi, rdi
    jz .fail
    call sys_free
    mov qword [rsp + 544 + 32], 0
.fail:
    mov eax, -1
    jmp .ret
.ok_free_tp:
    mov rdi, [rsp + 544 + 0]
    test rdi, rdi
    jz .ok
    call sys_free
.ok:
    xor eax, eax
.ret:
    add rsp, 544 + 128
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ed_tmp_ext          db '.logray.tmp'
ed_tmp_ext_len      = $ - ed_tmp_ext
ed_utf8_bom         db 0xEF, 0xBB, 0xBF
ed_nl_lf            db 10
ed_nl_crlf          db 13, 10
ed_str_undo_warn    db 'undo nearly full'
ed_str_undo_warn_len = $ - ed_str_undo_warn
ed_str_del_no_undo  db 'deleted (no undo)'
ed_str_del_no_undo_len = $ - ed_str_del_no_undo
