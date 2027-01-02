ui_clamp_scroll:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .filter
    mov rax, [r15 + ctx.total_lines]
    test rax, rax
    jz .zero_all
    dec rax
    cmp [r15 + ctx.cur_line], rax
    jbe .cur_ok
    mov [r15 + ctx.cur_line], rax
.cur_ok:
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vh_ok
    mov ecx, 1
.vh_ok:
    mov rdx, [r15 + ctx.cur_line]
    cmp rdx, [r15 + ctx.top_line]
    jae .chk_bot
    mov [r15 + ctx.top_line], rdx
    jmp .chk_max_top
.chk_bot:
    mov r8, [r15 + ctx.top_line]
    add r8, rcx
    cmp rdx, r8
    jb .chk_max_top
    sub rdx, rcx
    inc rdx
    mov [r15 + ctx.top_line], rdx
.chk_max_top:
    mov rax, [r15 + ctx.total_lines]
    cmp rax, rcx
    jbe .top_z
    sub rax, rcx
    cmp [r15 + ctx.top_line], rax
    jbe .done
    mov [r15 + ctx.top_line], rax
    ret
.top_z:
    mov qword [r15 + ctx.top_line], 0
.done:
    ret
.zero_all:
    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.top_line], 0
    ret

.filter:
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .zero_flt
    dec rax
    cmp [r15 + ctx.filter_cur], rax
    jbe .fcur_ok
    mov [r15 + ctx.filter_cur], rax
.fcur_ok:
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .fvh_ok
    mov ecx, 1
.fvh_ok:
    mov rdx, [r15 + ctx.filter_cur]
    cmp rdx, [r15 + ctx.filter_top]
    jae .fchk_bot
    mov [r15 + ctx.filter_top], rdx
    jmp .fchk_max
.fchk_bot:
    mov r8, [r15 + ctx.filter_top]
    add r8, rcx
    cmp rdx, r8
    jb .fchk_max
    sub rdx, rcx
    inc rdx
    mov [r15 + ctx.filter_top], rdx
.fchk_max:
    mov rax, [r15 + ctx.total_matches]
    cmp rax, rcx
    jbe .ft_z
    sub rax, rcx
    cmp [r15 + ctx.filter_top], rax
    jbe .done
    mov [r15 + ctx.filter_top], rax
    ret
.ft_z:
    mov qword [r15 + ctx.filter_top], 0
    ret
.zero_flt:
    mov qword [r15 + ctx.filter_cur], 0
    mov qword [r15 + ctx.filter_top], 0
    ret

ui_find_word_bounds:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    test r13, r13
    jz .zero
    mov rbx, rdx
    cmp rbx, r13
    jb .off_ok
    lea rbx, [r13 - 1]
.off_ok:
    movzx eax, byte [r12 + rbx]
    call editor_is_word_byte
    test eax, eax
    jnz .word
    movzx eax, byte [r12 + rbx]
    cmp al, ' '
    je .ws
    cmp al, 9
    je .ws
    lea rdi, [r12 + rbx]
    mov rsi, r13
    sub rsi, rbx
    call utf8_decode_one
    mov rax, rbx
    add rdx, rbx
    pop r13
    pop r12
    pop rbx
    ret
.word:
    mov r8, rbx
.wl:
    test r8, r8
    jz .wr_init
    movzx eax, byte [r12 + r8 - 1]
    call editor_is_word_byte
    test eax, eax
    jz .wr_init
    dec r8
    jmp .wl
.wr_init:
    mov r9, rbx
.wr:
    cmp r9, r13
    jae .done
    movzx eax, byte [r12 + r9]
    call editor_is_word_byte
    test eax, eax
    jz .done
    inc r9
    jmp .wr
.ws:
    mov r8, rbx
.wsl:
    test r8, r8
    jz .wsr_init
    mov al, [r12 + r8 - 1]
    cmp al, ' '
    je .wsl_d
    cmp al, 9
    jne .wsr_init
.wsl_d:
    dec r8
    jmp .wsl
.wsr_init:
    mov r9, rbx
.wsr:
    cmp r9, r13
    jae .done
    mov al, [r12 + r9]
    cmp al, ' '
    je .wsr_i
    cmp al, 9
    jne .done
.wsr_i:
    inc r9
    jmp .wsr
.done:
    mov rax, r8
    mov rdx, r9
    pop r13
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    xor edx, edx
    pop r13
    pop r12
    pop rbx
    ret

ui_is_double_click:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    call sys_qpc
    mov rbx, rax
    call sys_qpf
    mov rcx, rax
    shl rax, 1
    xor edx, edx
    mov r8d, 5
    div r8
    mov r9, [r15 + ctx.dbl_click_ts]
    test r9, r9
    jz .no
    mov r10, rbx
    sub r10, r9
    cmp r10, rax
    ja .no
    cmp [r15 + ctx.dbl_click_line], r12
    jne .no
    mov r10, [r15 + ctx.dbl_click_byte]
    sub r10, r13
    cmp r10, -1
    jl .no
    cmp r10, 1
    jg .no
    mov qword [r15 + ctx.dbl_click_ts], 0
    mov eax, 1
    pop r13
    pop r12
    pop rbx
    ret
.no:
    mov [r15 + ctx.dbl_click_ts], rbx
    mov [r15 + ctx.dbl_click_line], r12
    mov [r15 + ctx.dbl_click_byte], r13
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

ui_calc_sb_drag:
    test rsi, rsi
    jz .zero
    mov eax, edi
    sub eax, 3
    test eax, eax
    jns .y0
    xor eax, eax
.y0:
    mov r9d, [r15 + ctx.rows]
    sub r9d, 5
    cmp r9d, 1
    jge .h_ok
    mov r9d, 1
.h_ok:
    mov r10d, r9d
    dec r10d
    cmp r10d, 1
    jge .d_ok
    mov r10d, 1
.d_ok:
    cmp eax, r10d
    jle .yc
    mov eax, r10d
.yc:
    movsxd r11, r9d
    cmp rsi, r11
    jbe .tz
    mov r8, rsi
    sub r8, r11
    movsxd rax, eax
    mov r11, rax
    imul rax, r8
    xor edx, edx
    movsxd r10, r10d
    div r10
    mov rdx, rax
    add rdx, r11
    lea r8, [rsi - 1]
    cmp rdx, r8
    jbe .ok
    mov rdx, r8
.ok:
    ret
.tz:
    movsxd rdx, eax
    lea r8, [rsi - 1]
    cmp rdx, r8
    jbe .tz_ok
    mov rdx, r8
.tz_ok:
    xor eax, eax
    ret
.zero:
    xor eax, eax
    xor edx, edx
    ret

ui_view_sel_before_move:
    test edi, MOD_SHIFT
    jz .clr
    cmp dword [r15 + ctx.sel_active], 0
    jne .done
    mov rax, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .have
    mov rax, [r15 + ctx.filter_cur]
.have:
    mov [r15 + ctx.sel_anchor_line], rax
    mov rax, [r15 + ctx.cur_byte]
    mov [r15 + ctx.sel_anchor_byte], rax
    mov dword [r15 + ctx.sel_active], 1
.done:
    ret
.clr:
    mov dword [r15 + ctx.sel_active], 0
    ret

ui_view_sync_want_col:
    call vp_get_cur_vis_line
    test rax, rax
    jz .zero
    mov rcx, [r15 + ctx.cur_byte]
    cmp rcx, rdx
    jbe .ok
    mov rcx, rdx
    mov [r15 + ctx.cur_byte], rcx
.ok:
    mov rdi, rax
    mov rsi, rcx
    call utf8_byte_to_col
    mov [r15 + ctx.want_col], eax
    ret
.zero:
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    ret

ui_view_clamp_horiz:
    push rbx
    push r12
    call vp_get_cur_vis_line
    test rax, rax
    jz .done
    mov rcx, [r15 + ctx.cur_byte]
    cmp rcx, rdx
    jbe .ok
    mov rcx, rdx
    mov [r15 + ctx.cur_byte], rcx
.ok:
    mov rdi, rax
    mov rsi, rcx
    call utf8_byte_to_col
    mov r12d, eax
    call ui_calc_main_width
    mov ebx, eax
    call vp_calc_gutter_w
    sub ebx, 3
    sub ebx, eax
    cmp ebx, 2
    jge .tw_ok
    mov ebx, 2
.tw_ok:
    mov eax, [r15 + ctx.horiz_off]
    cmp r12d, eax
    jae .chk_r
    mov [r15 + ctx.horiz_off], r12d
    jmp .done
.chk_r:
    lea ecx, [eax + ebx - 1]
    cmp r12d, ecx
    jbe .done
    mov edx, r12d
    sub edx, ebx
    inc edx
    mov [r15 + ctx.horiz_off], edx
.done:
    pop r12
    pop rbx
    ret

ui_view_apply_want_col:
    call vp_get_cur_vis_line
    test rax, rax
    jz .zero
    mov rdi, rax
    mov rsi, rdx
    mov edx, [r15 + ctx.want_col]
    call editor_col_to_byte
    mov [r15 + ctx.cur_byte], rax
    jmp ui_view_clamp_horiz
.zero:
    mov qword [r15 + ctx.cur_byte], 0
    jmp ui_view_clamp_horiz

VP_COPY_CAP = 16777216

ui_toggle_mode:
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    cmp dword [r15 + ctx.view_mode], MODE_ALL
    je .to_filter
    mov dword [r15 + ctx.view_mode], MODE_ALL
    call filter_anchor_to_all
    ret
.to_filter:
    mov dword [r15 + ctx.view_mode], MODE_FILTER
    call filter_anchor_to_filter
    ret

ui_copy_cur_line:
    call vp_get_sel_range
    test eax, eax
    jnz .copy_sel
    call vp_get_cur_vis_line
    test rax, rax
    jz .done
    mov rdi, rax
    mov rsi, rdx
    call sys_clipboard_set_u8
    lea rax, [ui_str_copied]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_copied_len
    mov dword [r15 + ctx.status_kind], ST_INFO
.done:
    ret
.copy_sel:
    cmp rcx, r8
    jne .cs_multi
    push rbx
    push r12
    push r13
    mov r12, rdx
    mov r13, r9
    mov rdi, rcx
    call vp_read_view_line
    test rax, rax
    jz .cs1_out
    cmp r13, rdx
    jbe .cs1_ok
    mov r13, rdx
.cs1_ok:
    cmp r12, r13
    jae .cs1_out
    lea rdi, [rax + r12]
    mov rsi, r13
    sub rsi, r12
    call sys_clipboard_set_u8
    lea rax, [ui_str_copied]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_copied_len
    mov dword [r15 + ctx.status_kind], ST_INFO
.cs1_out:
    pop r13
    pop r12
    pop rbx
    ret

.cs_multi:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 64
    mov [rsp + 0], rcx
    mov [rsp + 8], rdx
    mov [rsp + 16], r8
    mov [rsp + 24], r9
    mov dword [rsp + 32], 0
    mov edi, VP_COPY_CAP
    call sys_alloc
    test rax, rax
    jz .cs_out
    mov rbx, rax
    xor ebp, ebp
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .cs_flt_init
    cmp qword [r15 + ctx.cp_count], 0
    je .cs_flt_init

    mov rdi, [rsp + 0]
    call vp_find_checkpoint
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov r14, [rcx + rax + cp.byte_off]
    mov r12, [rcx + rax + cp.line_num]
    mov [rsp + 40], r14
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_READ_SIZE
    mov rcx, r14
    call sys_pread
    cmp rax, 0
    jle .cs_send
    add [rsp + 40], rax
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
.cs_skip:
    cmp r12, [rsp + 0]
    jae .cs_stream
    cmp r13, r14
    jb .cs_sk_b
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_READ_SIZE
    mov rcx, [rsp + 40]
    call sys_pread
    cmp rax, 0
    jle .cs_send
    add [rsp + 40], rax
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
.cs_sk_b:
    cmp byte [r13], 10
    jne .cs_sk_inc
    inc r12
.cs_sk_inc:
    inc r13
    jmp .cs_skip

.cs_stream:
    cmp r12, [rsp + 16]
    ja .cs_send
    cmp r13, r14
    jb .cs_have
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_READ_SIZE
    mov rcx, [rsp + 40]
    call sys_pread
    cmp rax, 0
    jle .cs_send
    add [rsp + 40], rax
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
.cs_have:
    mov r8, r13
.cs_fnl:
    cmp r8, r14
    jae .cs_refill
    cmp byte [r8], 10
    je .cs_eol
    inc r8
    jmp .cs_fnl
.cs_refill:
    mov rax, [r15 + ctx.ui_read_buf]
    cmp r13, rax
    jbe .cs_eol
    mov rcx, r14
    sub rcx, r13
    mov [rsp + 48], rcx
    mov rdi, rax
    mov rsi, r13
    rep movsb
    mov rcx, [rsp + 48]
    mov rdx, VP_READ_SIZE
    sub rdx, rcx
    test rdx, rdx
    jle .cs_eof_part
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    add rsi, rcx
    mov rcx, [rsp + 40]
    call sys_pread
    mov rcx, [rsp + 48]
    cmp rax, 0
    jle .cs_eof_part
    add [rsp + 40], rax
    mov r13, [r15 + ctx.ui_read_buf]
    lea r8, [r13 + rcx]
    lea r14, [r8 + rax]
    jmp .cs_fnl
.cs_eof_part:
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rcx]
    mov r8, r14
.cs_eol:
    mov [rsp + 56], r8
    mov rax, r13
    mov rdx, r8
    sub rdx, r13
    test rdx, rdx
    jz .cs_ncr
    cmp byte [rax + rdx - 1], 13
    jne .cs_ncr
    dec rdx
.cs_ncr:
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .cs_slice
    mov r9, [r15 + ctx.scratch_buf]
    test r9, r9
    jz .cs_slice
    mov rcx, rdx
    cmp rcx, 4096
    jbe .cs_asc
    mov rcx, 4096
.cs_asc:
    xor r10d, r10d
.cs_ascan:
    cmp r10, rcx
    jae .cs_slice
    cmp byte [rax + r10], 27
    je .cs_astrip
    inc r10
    jmp .cs_ascan
.cs_astrip:
    mov [rsp + 48], r14
    mov rdi, rax
    mov rsi, rdx
    mov rdx, r9
    mov ecx, 4096
    call ansi_strip_to_buf
    mov r14, [rsp + 48]
    mov rdx, rax
    mov rax, [r15 + ctx.scratch_buf]
    test rdx, rdx
    jz .cs_slice
    cmp byte [rax + rdx - 1], 13
    jne .cs_slice
    dec rdx
.cs_slice:
    xor r9d, r9d
    cmp r12, [rsp + 0]
    jne .cs_sb_ok
    mov r9, [rsp + 8]
.cs_sb_ok:
    mov r10, rdx
    cmp r12, [rsp + 16]
    jne .cs_eb_ok
    mov rcx, [rsp + 24]
    cmp rcx, r10
    jae .cs_eb_ok
    mov r10, rcx
.cs_eb_ok:
    cmp r9, r10
    jae .cs_snl
    mov rcx, r10
    sub rcx, r9
    mov edx, VP_COPY_CAP
    sub edx, ebp
    cmp rcx, rdx
    jbe .cs_scp
    mov rcx, rdx
    mov dword [rsp + 32], 1
.cs_scp:
    lea rdi, [rbx + rbp]
    lea rsi, [rax + r9]
    add rbp, rcx
    rep movsb
    cmp dword [rsp + 32], 0
    jne .cs_send
.cs_snl:
    cmp r12, [rsp + 16]
    jae .cs_send
    cmp ebp, VP_COPY_CAP
    jb .cs_put_nl
    mov dword [rsp + 32], 1
    jmp .cs_send
.cs_put_nl:
    mov byte [rbx + rbp], 10
    inc ebp
    mov r13, [rsp + 56]
    cmp r13, r14
    jb .cs_adv_nl
.cs_skip_rest:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, VP_READ_SIZE
    mov rcx, [rsp + 40]
    call sys_pread
    cmp rax, 0
    jle .cs_send
    add [rsp + 40], rax
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
.cs_sr_scan:
    cmp r13, r14
    jae .cs_skip_rest
    cmp byte [r13], 10
    je .cs_adv_nl
    inc r13
    jmp .cs_sr_scan
.cs_adv_nl:
    inc r13
    inc r12
    jmp .cs_stream

.cs_flt_init:
    mov r12, [rsp + 0]
.cs_loop:
    cmp r12, [rsp + 16]
    ja .cs_send
    cmp ebp, VP_COPY_CAP
    jb .cs_flt_rd
    mov dword [rsp + 32], 1
    jmp .cs_send
.cs_flt_rd:
    mov rdi, r12
    call vp_read_view_line
    test rax, rax
    jz .cs_nl
    xor r13, r13
    cmp r12, [rsp + 0]
    jne .cs_b0
    mov r13, [rsp + 8]
.cs_b0:
    mov r14, rdx
    cmp r12, [rsp + 16]
    jne .cs_b1
    mov rcx, [rsp + 24]
    cmp rcx, r14
    jae .cs_b1
    mov r14, rcx
.cs_b1:
    cmp r13, r14
    jae .cs_nl
    mov rcx, r14
    sub rcx, r13
    mov edx, VP_COPY_CAP
    sub edx, ebp
    cmp rcx, rdx
    jbe .cs_cp
    mov rcx, rdx
    mov dword [rsp + 32], 1
.cs_cp:
    lea rdi, [rbx + rbp]
    lea rsi, [rax + r13]
    add rbp, rcx
    rep movsb
    cmp dword [rsp + 32], 0
    jne .cs_send
.cs_nl:
    cmp r12, [rsp + 16]
    jae .cs_next
    cmp ebp, VP_COPY_CAP
    jb .cs_fnl_put
    mov dword [rsp + 32], 1
    jmp .cs_send
.cs_fnl_put:
    mov byte [rbx + rbp], 10
    inc ebp
.cs_next:
    inc r12
    jmp .cs_loop
.cs_send:
    mov rdi, rbx
    mov rsi, rbp
    call sys_clipboard_set_u8
    mov rdi, rbx
    call sys_free
    cmp dword [rsp + 32], 0
    jne .cs_trunc
    lea rax, [ui_str_copied]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_copied_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    jmp .cs_out
.cs_trunc:
    lea rax, [ed_str_copied_trunc]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ed_str_copied_trunc_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.cs_out:
    add rsp, 64
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

ui_append_field_query:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13d, esi
    mov rbx, [r15 + ctx.query_buf]
    mov r14d, [r15 + ctx.query_len]
    call filter_quiesce
    test r14d, r14d
    jz .no_sp
    cmp r14d, 240
    jae .done
    mov byte [rbx + r14], ' '
    inc r14d
.no_sp:
    test r13d, r13d
    jz .k_copy
    cmp r14d, 240
    jae .done
    mov byte [rbx + r14], '-'
    inc r14d
.k_copy:
    mov rsi, qword [r12 + fld.kptr]
    mov ecx, dword [r12 + fld.klen]
    lea eax, [r14d + ecx + 1]
    cmp eax, 248
    jae .done
    lea rdi, [rbx + r14]
    add r14d, ecx
    rep movsb
    mov byte [rbx + r14], '='
    inc r14d
    mov rsi, qword [r12 + fld.vptr]
    mov ecx, dword [r12 + fld.vlen]
    xor eax, eax
    xor r8d, r8d
.fq_scan:
    cmp r8d, ecx
    jae .fq_done
    mov dl, [rsi + r8]
    cmp dl, ' '
    je .fq_yes
    cmp dl, 9
    je .fq_yes
    inc r8d
    jmp .fq_scan
.fq_yes:
    mov eax, 1
.fq_done:
    test eax, eax
    jz .fv_plain
    lea edx, [r14d + ecx + 2]
    cmp edx, 250
    jae .done
    mov byte [rbx + r14], '"'
    inc r14d
    lea rdi, [rbx + r14]
    add r14d, ecx
    rep movsb
    mov byte [rbx + r14], '"'
    inc r14d
    jmp .fv_done
.fv_plain:
    lea eax, [r14d + ecx]
    cmp eax, 250
    jae .done
    lea rdi, [rbx + r14]
    add r14d, ecx
    rep movsb
.fv_done:
    mov [r15 + ctx.query_len], r14d
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov dword [r15 + ctx.pending_jump], 1
    call filter_trigger
.done:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

ui_handle_event:
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne ui_handle_input_event
    cmp dword [r15 + ctx.edit_mode], 0
    jne editor_ui_handle_event
    mov eax, [rdi + ev.type]
    cmp eax, UI_EVENT_QUIT
    je .quit
    cmp eax, UI_EVENT_RESIZE
    je .resize
    cmp eax, UI_EVENT_KEY
    je .key
    cmp eax, UI_EVENT_CHAR
    je .char
    cmp eax, UI_EVENT_MOUSE
    je .mouse
    ret

.quit_or_close:
    cmp dword [r15 + ctx.has_file], 0
    je .quit
    cmp dword [r15 + ctx.is_pipe], 0
    je .qc_close
    mov dword [r15 + ctx.is_pipe], 0
    call pipe_spool_stop
.qc_close:
    call file_close_current
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.query_active], 0
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.lvl_filter], 0
    mov qword [r15 + ctx.cur_match_idx], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 0
    mov dword [r15 + ctx.alert_mode], 0
    mov dword [r15 + ctx.alert_pending], 0
    mov dword [r15 + ctx.sb_dragging], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.insp_field_count], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    mov dword [r15 + ctx.open_err], 0
    mov dword [r15 + ctx.file_warning], WARN_NONE
    mov dword [r15 + ctx.warn_dismissed], 0
    mov dword [r15 + ctx.full_redraw], 1
    ret

.quit:
    mov dword [r15 + ctx.quit], 1
    ret

.resize:
    mov eax, [rdi + ev.x]
    cmp eax, 1
    jge .rx_ok
    mov eax, 1
.rx_ok:
    mov [r15 + ctx.cols], eax
    mov eax, [rdi + ev.y]
    cmp eax, 1
    jge .ry_ok
    mov eax, 1
.ry_ok:
    mov [r15 + ctx.rows], eax
    mov dword [r15 + ctx.full_redraw], 1
    ret

.key:
    mov eax, [rdi + ev.code]
    mov [r15 + ctx.last_key], eax
    mov ecx, [rdi + ev.mods]
    mov [r15 + ctx.last_mods], ecx
    cmp eax, KEY_F12
    je .toggle_debug
    cmp eax, KEY_ESC
    je .esc
    cmp eax, KEY_TAB
    je ui_toggle_mode
    cmp eax, KEY_ENTER
    je .enter_normal
    cmp eax, KEY_F3
    je .f3
    cmp eax, KEY_F4
    je editor_ui_enter_file
    cmp eax, KEY_UP
    je .nav_up
    cmp eax, KEY_DOWN
    je .nav_down
    cmp eax, KEY_PGUP
    je .nav_pgup
    cmp eax, KEY_PGDN
    je .nav_pgdn
    cmp eax, KEY_HOME
    je .nav_home
    cmp eax, KEY_END
    je .nav_end
    cmp eax, KEY_LEFT
    je .nav_left
    cmp eax, KEY_RIGHT
    je .nav_right
    test ecx, MOD_CTRL
    jz .done
    cmp eax, 'Q'
    je .quit
    cmp eax, 'q'
    je .quit_or_close
    cmp eax, 'O'
    je .open_prompt
    cmp eax, 'o'
    je .open_prompt
    cmp eax, 'F'
    je .search_prompt
    cmp eax, 'f'
    je .search_prompt
    cmp eax, 'G'
    je .goto_prompt
    cmp eax, 'g'
    je .goto_prompt
    cmp eax, 'E'
    je editor_ui_enter_file
    cmp eax, 'e'
    je editor_ui_enter_file
    cmp eax, 'N'
    je editor_ui_enter_new
    cmp eax, 'n'
    je editor_ui_enter_new
    cmp eax, 'C'
    je .ctrl_c_view
    cmp eax, 'c'
    je .ctrl_c_view
    cmp eax, 'A'
    je .ctrl_a_view
    cmp eax, 'a'
    je .ctrl_a_view
.done:
    ret

.ctrl_c_view:
    cmp dword [r15 + ctx.has_file], 0
    je .quit
    jmp ui_copy_cur_line

.ctrl_a_view:
    cmp dword [r15 + ctx.has_file], 0
    je .done
    mov rax, [r15 + ctx.total_lines]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .ca_cnt
    mov rax, [r15 + ctx.total_matches]
.ca_cnt:
    test rax, rax
    jz .done
    dec rax
    mov dword [r15 + ctx.sel_active], 1
    mov qword [r15 + ctx.sel_anchor_line], 0
    mov qword [r15 + ctx.sel_anchor_byte], 0
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .ca_all
    mov [r15 + ctx.filter_cur], rax
    jmp .ca_eol
.ca_all:
    mov [r15 + ctx.cur_line], rax
.ca_eol:
    call vp_get_cur_vis_line
    mov [r15 + ctx.cur_byte], rdx
    call ui_view_sync_want_col
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz

.enter_normal:
    cmp dword [r15 + ctx.file_warning], WARN_NONE
    je .en_srch
    cmp dword [r15 + ctx.warn_dismissed], 0
    jne .en_srch
    mov dword [r15 + ctx.warn_dismissed], 1
    ret
.en_srch:
    cmp dword [r15 + ctx.query_active], 0
    je .done
    jmp .next_match

.f3:
    test ecx, MOD_SHIFT
    jnz .prev_match
.next_match:
    mov dword [r15 + ctx.sel_active], 0
    cmp dword [r15 + ctx.query_active], 0
    je .nm_go
    cmp qword [r15 + ctx.total_matches], 0
    je .no_match_msg
.nm_go:
    mov edi, 1
    call filter_jump_match
    jmp ui_clamp_scroll
.prev_match:
    mov dword [r15 + ctx.sel_active], 0
    cmp dword [r15 + ctx.query_active], 0
    je .pm_go
    cmp qword [r15 + ctx.total_matches], 0
    je .no_match_msg
.pm_go:
    mov edi, -1
    call filter_jump_match
    jmp ui_clamp_scroll
.no_match_msg:
    lea rax, [ui_str_no_match]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_no_match_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    ret

.toggle_debug:
    xor dword [r15 + ctx.debug_overlay], 1
    ret

.esc:
    cmp dword [r15 + ctx.sel_active], 0
    je .esc_chk_flt
    mov dword [r15 + ctx.sel_active], 0
    ret
.esc_chk_flt:
    cmp dword [r15 + ctx.query_active], 0
    jne .esc_clr_flt
    cmp dword [r15 + ctx.lvl_filter], 0
    jne .esc_clr_flt
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .esc_clr_flt
.esc_clr:
    mov dword [r15 + ctx.debug_overlay], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    ret
.esc_clr_flt:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .ecf_go
    call filter_anchor_to_all
.ecf_go:
    call filter_quiesce
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.lvl_filter], 0
    mov dword [r15 + ctx.pending_jump], 0
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.sel_active], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    call filter_trigger
    jmp ui_clamp_scroll

.open_prompt:
    mov dword [r15 + ctx.input_mode], INPUT_OPEN
    mov dword [r15 + ctx.input_len], 0
    mov dword [r15 + ctx.open_err], 0
    ret

.search_prompt:
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov rax, [r15 + ctx.top_line]
    mov [r15 + ctx.search_origin_top], rax
    mov eax, [r15 + ctx.view_mode]
    mov [r15 + ctx.srch_saved_mode], eax
    mov ecx, [r15 + ctx.query_len]
    cmp ecx, 255
    jbe .sp_sl
    mov ecx, 255
.sp_sl:
    mov [r15 + ctx.srch_saved_len], ecx
    test ecx, ecx
    jz .sp_saved
    mov rsi, [r15 + ctx.query_buf]
    lea rdi, [r15 + ctx.srch_saved_buf]
    rep movsb
.sp_saved:
    mov dword [r15 + ctx.input_mode], INPUT_SEARCH
    mov ecx, [r15 + ctx.query_len]
    mov [r15 + ctx.input_len], ecx
    test ecx, ecx
    jz .sp_done
    mov rsi, [r15 + ctx.query_buf]
    mov rdi, [r15 + ctx.input_buf]
    rep movsb
.sp_done:
    ret

.goto_prompt:
    mov dword [r15 + ctx.input_mode], INPUT_GOTO
    mov dword [r15 + ctx.input_len], 0
    ret

.export_prompt:
    cmp dword [r15 + ctx.has_file], 0
    je .done
    mov dword [r15 + ctx.input_mode], INPUT_EXPORT
    mov dword [r15 + ctx.input_len], 0
    ret

.toggle_tail:
    mov dword [r15 + ctx.sel_active], 0
    cmp dword [r15 + ctx.query_active], 0
    je .tt_normal
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .tt_normal
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .tt_match_flt

    push rbx
    push r12
    lea rbx, [rax - 1]
    mov rdi, rbx
    call filter_find_match_line
    cmp rax, -1
    je .tt_fallback
    mov r12, rax
    cmp [r15 + ctx.cur_line], r12
    jne .tt_go_last
    xor edi, edi
    call filter_find_match_line
    cmp rax, -1
    je .tt_ret
    mov [r15 + ctx.cur_line], rax
    mov qword [r15 + ctx.cur_match_idx], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 1
    jmp .tt_center
.tt_go_last:
    mov [r15 + ctx.cur_line], r12
    mov [r15 + ctx.cur_match_idx], rbx
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 0
.tt_center:
    mov rax, [r15 + ctx.cur_line]
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .tt_vh
    mov ecx, 1
.tt_vh:
    shr ecx, 1
    cmp rax, rcx
    jbe .tt_tz
    sub rax, rcx
    mov [r15 + ctx.top_line], rax
    jmp .tt_pop
.tt_tz:
    mov qword [r15 + ctx.top_line], 0
.tt_pop:
    pop r12
    pop rbx
    jmp ui_clamp_scroll
.tt_ret:
    pop r12
    pop rbx
    ret
.tt_fallback:
    pop r12
    pop rbx
.tt_normal:
    mov dword [r15 + ctx.sel_active], 0
    xor ecx, ecx
    xor dword [r15 + ctx.tail_active], 1
    cmp dword [r15 + ctx.tail_active], 0
    je .tt_off
    mov dword [r15 + ctx.tail_paused], 0
    jmp .nav_file_end
.tt_off:
    mov dword [r15 + ctx.tail_paused], 0
    ret
.tt_match_flt:
    dec rax
    cmp [r15 + ctx.filter_cur], rax
    jne .tt_mf_last
    mov qword [r15 + ctx.filter_cur], 0
    mov qword [r15 + ctx.cur_match_idx], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 1
    jmp ui_clamp_scroll
.tt_mf_last:
    mov [r15 + ctx.filter_cur], rax
    mov [r15 + ctx.cur_match_idx], rax
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 0
    jmp ui_clamp_scroll

.nav_up:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    mov eax, 1
    test ecx, MOD_CTRL
    jz .nu_step
    mov eax, 10
.nu_step:
    cmp dword [r15 + ctx.tail_active], 0
    je .nu_go
    mov dword [r15 + ctx.tail_paused], 1
.nu_go:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .nu_f
    mov rdx, [r15 + ctx.cur_line]
    cmp rdx, rax
    ja .nu_sub
    xor edx, edx
    jmp .nu_store
.nu_sub:
    sub rdx, rax
.nu_store:
    mov [r15 + ctx.cur_line], rdx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.nu_f:
    mov rdx, [r15 + ctx.filter_cur]
    cmp rdx, rax
    ja .nu_fsub
    xor edx, edx
    jmp .nu_fstore
.nu_fsub:
    sub rdx, rax
.nu_fstore:
    mov [r15 + ctx.filter_cur], rdx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col

.nav_down:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    mov eax, 1
    test ecx, MOD_CTRL
    jz .nd_step
    mov eax, 10
.nd_step:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .nd_f
    add [r15 + ctx.cur_line], rax
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.nd_f:
    add [r15 + ctx.filter_cur], rax
    call ui_clamp_scroll
    jmp ui_view_apply_want_col

.nav_pgup:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    cmp dword [r15 + ctx.tail_active], 0
    je .pu_go
    mov dword [r15 + ctx.tail_paused], 1
.pu_go:
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .pu_ok
    mov ecx, 1
.pu_ok:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .pu_f
    cmp [r15 + ctx.cur_line], rcx
    jbe .pu_z
    sub [r15 + ctx.cur_line], rcx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.pu_z:
    mov qword [r15 + ctx.cur_line], 0
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.pu_f:
    cmp [r15 + ctx.filter_cur], rcx
    jbe .pu_fz
    sub [r15 + ctx.filter_cur], rcx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.pu_fz:
    mov qword [r15 + ctx.filter_cur], 0
    call ui_clamp_scroll
    jmp ui_view_apply_want_col

.nav_pgdn:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .pd_ok
    mov ecx, 1
.pd_ok:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .pd_f
    add [r15 + ctx.cur_line], rcx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col
.pd_f:
    add [r15 + ctx.filter_cur], rcx
    call ui_clamp_scroll
    jmp ui_view_apply_want_col

.nav_home:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    test ecx, MOD_CTRL
    jnz .nav_file_home
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    jmp ui_view_clamp_horiz

.nav_file_home:
    cmp dword [r15 + ctx.tail_active], 0
    je .nh_go
    mov dword [r15 + ctx.tail_paused], 1
.nh_go:
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .nh_f
    mov qword [r15 + ctx.cur_line], 0
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz
.nh_f:
    mov qword [r15 + ctx.filter_cur], 0
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz

.nav_end:
    push rcx
    mov edi, ecx
    call ui_view_sel_before_move
    pop rcx
    test ecx, MOD_CTRL
    jnz .nav_file_end
    call vp_get_cur_vis_line
    mov [r15 + ctx.cur_byte], rdx
    call ui_view_sync_want_col
    jmp ui_view_clamp_horiz

.nav_file_end:
    mov dword [r15 + ctx.tail_paused], 0
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .ne_f
    mov rax, [r15 + ctx.total_lines]
    test rax, rax
    jz .done
    dec rax
    mov [r15 + ctx.cur_line], rax
    jmp .ne_fin
.ne_f:
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .done
    dec rax
    mov [r15 + ctx.filter_cur], rax
.ne_fin:
    call ui_clamp_scroll
    call vp_get_cur_vis_line
    mov [r15 + ctx.cur_byte], rdx
    call ui_view_sync_want_col
    jmp ui_view_clamp_horiz

.nav_left:
    push rbx
    push r12
    mov r12d, ecx
    mov edi, r12d
    call ui_view_sel_before_move
    call vp_get_cur_vis_line
    test rax, rax
    jz .vl_done
    mov rcx, [r15 + ctx.cur_byte]
    cmp rcx, rdx
    jbe .vl_ok
    mov rcx, rdx
.vl_ok:
    test rcx, rcx
    jz .vl_prev
    test r12d, MOD_CTRL
    jz .vl_b
    mov r9, rax
.vl_wnw:
    test rcx, rcx
    jz .vl_set
    mov al, [r9 + rcx - 1]
    call editor_is_word_byte
    test eax, eax
    jnz .vl_ww
    dec rcx
    jmp .vl_wnw
.vl_ww:
    test rcx, rcx
    jz .vl_set
    mov al, [r9 + rcx - 1]
    call editor_is_word_byte
    test eax, eax
    jz .vl_set
    dec rcx
    jmp .vl_ww
.vl_b:
    dec rcx
    test rcx, rcx
    jz .vl_set
    movzx r8d, byte [rax + rcx]
    and r8d, 0xC0
    cmp r8d, 0x80
    je .vl_b
.vl_set:
    mov [r15 + ctx.cur_byte], rcx
    jmp .vl_done
.vl_prev:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .vl_pf
    mov rax, [r15 + ctx.cur_line]
    test rax, rax
    jz .vl_done
    dec rax
    mov [r15 + ctx.cur_line], rax
    jmp .vl_peol
.vl_pf:
    mov rax, [r15 + ctx.filter_cur]
    test rax, rax
    jz .vl_done
    dec rax
    mov [r15 + ctx.filter_cur], rax
.vl_peol:
    call vp_get_cur_vis_line
    mov [r15 + ctx.cur_byte], rdx
.vl_done:
    pop r12
    pop rbx
    call ui_view_sync_want_col
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz

.nav_right:
    push rbx
    push r12
    mov r12d, ecx
    mov edi, r12d
    call ui_view_sel_before_move
    call vp_get_cur_vis_line
    test rax, rax
    jz .vr_done
    mov rcx, [r15 + ctx.cur_byte]
    cmp rcx, rdx
    jae .vr_next
    test r12d, MOD_CTRL
    jz .vr_one
    mov r9, rax
    mov r10, rdx
.vr_ww:
    cmp rcx, r10
    jae .vr_set
    mov al, [r9 + rcx]
    call editor_is_word_byte
    test eax, eax
    jz .vr_wnw
    inc rcx
    jmp .vr_ww
.vr_wnw:
    cmp rcx, r10
    jae .vr_set
    mov al, [r9 + rcx]
    call editor_is_word_byte
    test eax, eax
    jnz .vr_set
    inc rcx
    jmp .vr_wnw
.vr_one:
    lea rdi, [rax + rcx]
    mov rsi, rdx
    sub rsi, rcx
    push rcx
    call utf8_decode_one
    pop rcx
    add rcx, rdx
.vr_set:
    mov [r15 + ctx.cur_byte], rcx
    jmp .vr_done
.vr_next:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .vr_nf
    mov rax, [r15 + ctx.cur_line]
    inc rax
    cmp rax, [r15 + ctx.total_lines]
    jae .vr_done
    mov [r15 + ctx.cur_line], rax
    mov qword [r15 + ctx.cur_byte], 0
    jmp .vr_done
.vr_nf:
    mov rax, [r15 + ctx.filter_cur]
    inc rax
    cmp rax, [r15 + ctx.total_matches]
    jae .vr_done
    mov [r15 + ctx.filter_cur], rax
    mov qword [r15 + ctx.cur_byte], 0
.vr_done:
    pop r12
    pop rbx
    call ui_view_sync_want_col
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz

.char:
    mov ecx, [rdi + ev.mods]
    test ecx, MOD_ALT
    jnz .done
    mov eax, [rdi + ev.code]
    mov [r15 + ctx.last_char], eax
    mov [r15 + ctx.last_mods], ecx
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    cmp eax, '"'
    je .maybe_drop
    cmp eax, 39
    je .maybe_drop
    cmp dword [rdi + ev.extra], 0
    jne .maybe_drop
    call ui_map_cmd_char
    cmp eax, 'q'
    je .quit_or_close
    cmp eax, 'i'
    je .toggle_inspector
    cmp eax, 'o'
    je .open_prompt
    cmp eax, '/'
    je .search_prompt
    cmp eax, 'n'
    je .next_match
    cmp eax, 'N'
    je .prev_match
    cmp eax, 'e'
    je .char_e
    cmp eax, 'E'
    je .char_E
    cmp eax, 'w'
    je .char_w
    cmp eax, 'W'
    je .char_W
    cmp eax, 'f'
    je .toggle_tail
    cmp eax, 'F'
    je .tt_normal
    cmp eax, 'c'
    je .toggle_case
    cmp eax, 'a'
    je .toggle_ansi
    cmp eax, 's'
    je .toggle_syntax
    cmp eax, 'b'
    je .toggle_alert
    cmp eax, 'y'
    je ui_copy_cur_line
    cmp eax, 'x'
    je .export_prompt
    cmp eax, '1'
    jl .not_recent
    cmp eax, '5'
    jg .not_recent
    cmp dword [r15 + ctx.has_file], 0
    jne .not_recent
    sub eax, '1'
.open_recent_idx:
    cmp eax, [r15 + ctx.recent_count]
    jae .done
    mov ecx, eax
    mov esi, [r15 + ctx.recent_lens + rcx * 4]
    imul eax, RECENT_STRIDE
    mov rdi, [r15 + ctx.recent_buf]
    add rdi, rax
    call file_set_path_from_u8
    test eax, eax
    jz .done
    call file_open_current
    test eax, eax
    jz .recent_ok
    mov dword [r15 + ctx.open_err], 1
    lea rax, [ui_str_oerr]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_oerr_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    ret
.recent_ok:
    mov rdi, [r15 + ctx.file_path_u8]
    mov esi, [r15 + ctx.file_path_u8_len]
    call config_record_recent
    mov dword [r15 + ctx.open_err], 0
    mov dword [r15 + ctx.full_redraw], 1
    ret
.not_recent:
    xor ecx, ecx
    cmp eax, 'j'
    je .nav_down
    cmp eax, 'k'
    je .nav_up
    cmp eax, 'h'
    je .hl_left
    cmp eax, 'l'
    je .hl_right
    cmp eax, 'g'
    je .char_g
    cmp eax, 'G'
    je .char_G
    ret
.char_e:
    mov dword [r15 + ctx.sel_active], 0
    jmp filter_jump_next_error
.char_E:
    mov dword [r15 + ctx.sel_active], 0
    jmp filter_jump_prev_error
.char_w:
    mov dword [r15 + ctx.sel_active], 0
    jmp filter_jump_next_warn
.char_W:
    mov dword [r15 + ctx.sel_active], 0
    jmp filter_jump_prev_warn
.char_g:
    mov dword [r15 + ctx.sel_active], 0
    jmp .nav_file_home
.char_G:
    mov dword [r15 + ctx.sel_active], 0
    jmp .nav_file_end
.hl_left:
    mov eax, [r15 + ctx.horiz_off]
    cmp eax, 8
    jb .hl_zero
    sub eax, 8
    mov [r15 + ctx.horiz_off], eax
    ret
.hl_zero:
    mov dword [r15 + ctx.horiz_off], 0
    ret
.hl_right:
    add dword [r15 + ctx.horiz_off], 8
    ret

.maybe_drop:
    mov dword [r15 + ctx.input_mode], INPUT_OPEN
    mov dword [r15 + ctx.input_len], 1
    mov rcx, [r15 + ctx.input_buf]
    mov [rcx], al
    ret

.toggle_inspector:
    xor dword [r15 + ctx.inspector_open], 1
    cmp dword [r15 + ctx.inspector_open], 0
    je .ti_ret
    cmp dword [r15 + ctx.cols], 60
    jge .ti_ret
    lea rax, [ui_str_narrow]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_narrow_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.ti_ret:
    ret

.toggle_case:
    xor dword [r15 + ctx.case_sensitive], 1
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov dword [r15 + ctx.pending_jump], 1
    jmp filter_trigger

.toggle_ansi:
    xor dword [r15 + ctx.ansi_mode], 1
    cmp dword [r15 + ctx.ansi_mode], 0
    jne .ta_raw
    lea rax, [ui_str_ansi_strip]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_ansi_strip_len
    jmp .ta_kind
.ta_raw:
    lea rax, [ui_str_ansi_raw]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_ansi_raw_len
.ta_kind:
    mov dword [r15 + ctx.status_kind], ST_INFO
    ret

.toggle_syntax:
    xor dword [r15 + ctx.syntax_off], 1
    cmp dword [r15 + ctx.syntax_off], 0
    jne .ts_off
    lea rax, [ui_str_syn_on]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_syn_on_len
    jmp .ts_kind
.ts_off:
    lea rax, [ui_str_syn_off]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_syn_off_len
.ts_kind:
    mov dword [r15 + ctx.status_kind], ST_INFO
    ret

.toggle_alert:
    xor dword [r15 + ctx.alert_mode], 1
    mov dword [r15 + ctx.alert_pending], 0
    cmp dword [r15 + ctx.alert_mode], 0
    jne .tal_on
    lea rax, [ui_str_alert_off]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_alert_off_len
    jmp .tal_kind
.tal_on:
    lea rax, [ui_str_alert_on]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_alert_on_len
.tal_kind:
    mov dword [r15 + ctx.status_kind], ST_INFO
    ret

.toggle_err:
    xor dword [r15 + ctx.lvl_filter], LVL_BIT_ERR
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov dword [r15 + ctx.pending_jump], 1
    jmp filter_trigger

.toggle_warn:
    xor dword [r15 + ctx.lvl_filter], LVL_BIT_WARN
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov dword [r15 + ctx.pending_jump], 1
    jmp filter_trigger

.toggle_info:
    xor dword [r15 + ctx.lvl_filter], LVL_BIT_INFO
    mov rax, [r15 + ctx.cur_line]
    mov [r15 + ctx.search_origin_line], rax
    mov dword [r15 + ctx.pending_jump], 1
    jmp filter_trigger

.mouse:
    mov eax, [rdi + ev.x]
    mov [r15 + ctx.mouse_x], eax
    mov ecx, [rdi + ev.y]
    mov [r15 + ctx.mouse_y], ecx
    mov edx, [rdi + ev.code]
    mov [r15 + ctx.last_key], edx
    cmp edx, MOUSE_WHEEL_UP
    je .w_up
    cmp edx, MOUSE_WHEEL_DOWN
    je .w_down
    cmp edx, MOUSE_DOWN
    je .m_click
    cmp edx, MOUSE_MOVE
    je .m_move
    cmp edx, MOUSE_UP
    je .m_up
    ret
.m_up:
    mov dword [r15 + ctx.sb_dragging], 0
    mov dword [r15 + ctx.text_dragging], 0
    ret
.m_move:
    cmp dword [r15 + ctx.sb_dragging], 0
    je .mm_chk_txt
    cmp dword [r15 + ctx.has_file], 0
    je .m_up
    test dword [rdi + ev.extra], 1
    jz .m_up
    jmp .sb_apply
.mm_chk_txt:
    cmp dword [r15 + ctx.text_dragging], 0
    je .done
    cmp dword [r15 + ctx.has_file], 0
    je .m_up
    test dword [rdi + ev.extra], 1
    jz .m_up
    mov dword [r15 + ctx.sel_active], 1
    cmp ecx, 3
    jge .mt_y0
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .mt_up_f
    cmp qword [r15 + ctx.top_line], 0
    je .mt_up_c
    dec qword [r15 + ctx.top_line]
    jmp .mt_up_c
.mt_up_f:
    cmp qword [r15 + ctx.filter_top], 0
    je .mt_up_c
    dec qword [r15 + ctx.filter_top]
.mt_up_c:
    mov ecx, 3
.mt_y0:
    mov edx, [r15 + ctx.rows]
    sub edx, 3
    cmp ecx, edx
    jle .mt_y1
    mov r8d, [r15 + ctx.rows]
    sub r8d, 5
    cmp r8d, 1
    jge .mt_vh
    mov r8d, 1
.mt_vh:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .mt_dn_f
    mov r9, [r15 + ctx.total_lines]
    cmp r9, r8
    jbe .mt_dn_c
    sub r9, r8
    cmp [r15 + ctx.top_line], r9
    jae .mt_dn_c
    inc qword [r15 + ctx.top_line]
    jmp .mt_dn_c
.mt_dn_f:
    mov r9, [r15 + ctx.total_matches]
    cmp r9, r8
    jbe .mt_dn_c
    sub r9, r8
    cmp [r15 + ctx.filter_top], r9
    jae .mt_dn_c
    inc qword [r15 + ctx.filter_top]
.mt_dn_c:
    mov ecx, edx
.mt_y1:
    jmp .vp_apply
.m_click:
    test ecx, ecx
    jz .bar_click
    cmp ecx, 3
    jl .done
    mov edx, [r15 + ctx.rows]
    sub edx, 2
    cmp ecx, edx
    jge .done
    cmp dword [r15 + ctx.file_warning], WARN_NONE
    je .mc_no_warn
    cmp dword [r15 + ctx.warn_dismissed], 0
    jne .mc_no_warn
    mov dword [r15 + ctx.warn_dismissed], 1
    ret
.mc_no_warn:

    cmp dword [r15 + ctx.has_file], 0
    jne .mc_has_file
    mov eax, ecx
    sub eax, 11
    cmp eax, [r15 + ctx.recent_count]
    jae .done
    jmp .open_recent_idx
.mc_has_file:
    push rax
    call ui_calc_main_width
    mov r8d, eax
    pop rax
    cmp r8d, [r15 + ctx.cols]
    jge .mc_chk_sb
    cmp eax, r8d
    jge .insp_click
.mc_chk_sb:
    cmp r8d, 16
    jl .vp_click
    sub r8d, 2
    cmp eax, r8d
    jge .sb_click
    jmp .vp_click

.sb_click:
    test dword [rdi + ev.extra], 1
    jz .done
    mov dword [r15 + ctx.sb_dragging], 1
.sb_apply:
    mov edi, ecx
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .sb_flt
    mov rsi, [r15 + ctx.total_lines]
    call ui_calc_sb_drag
    mov [r15 + ctx.top_line], rax
    mov dword [r15 + ctx.tail_paused], 1
    ret
.sb_flt:
    mov rsi, [r15 + ctx.total_matches]
    call ui_calc_sb_drag
    mov [r15 + ctx.filter_top], rax
    mov dword [r15 + ctx.tail_paused], 1
    ret

.vp_click:
    test dword [rdi + ev.extra], 1
    jz .done
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 1
    call .vp_apply
    mov rdi, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .vc_anc
    mov rdi, [r15 + ctx.filter_cur]
.vc_anc:
    mov rsi, [r15 + ctx.cur_byte]
    mov [r15 + ctx.sel_anchor_line], rdi
    mov [r15 + ctx.sel_anchor_byte], rsi
    call ui_is_double_click
    test eax, eax
    jz .vc_done
    call vp_get_cur_vis_line
    test rax, rax
    jz .vc_done
    mov rdi, rax
    mov rsi, rdx
    mov rdx, [r15 + ctx.cur_byte]
    call ui_find_word_bounds
    mov [r15 + ctx.sel_anchor_byte], rax
    mov [r15 + ctx.cur_byte], rdx
    mov dword [r15 + ctx.text_dragging], 0
    cmp rax, rdx
    jae .vc_done
    mov dword [r15 + ctx.sel_active], 1
    jmp ui_view_sync_want_col
.vc_done:
    ret

.vp_apply:
    push r12
    mov r12d, eax
    sub ecx, 3
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .mc_f
    add rcx, [r15 + ctx.top_line]
    mov rax, [r15 + ctx.total_lines]
    test rax, rax
    jz .va_done
    dec rax
    cmp rcx, rax
    jbe .mc_aok
    mov rcx, rax
.mc_aok:
    mov [r15 + ctx.cur_line], rcx
    jmp .va_col
.mc_f:
    add rcx, [r15 + ctx.filter_top]
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .va_done
    dec rax
    cmp rcx, rax
    jbe .mc_fok
    mov rcx, rax
.mc_fok:
    mov [r15 + ctx.filter_cur], rcx
.va_col:
    call vp_calc_gutter_w
    mov r8d, r12d
    sub r8d, 1
    sub r8d, eax
    test r8d, r8d
    jns .va_cok
    xor r8d, r8d
.va_cok:
    add r8d, [r15 + ctx.horiz_off]
    push r8
    call vp_get_cur_vis_line
    pop r8
    test rax, rax
    jz .va_zero
    mov rdi, rax
    mov rsi, rdx
    mov edx, r8d
    call editor_col_to_byte
    mov [r15 + ctx.cur_byte], rax
    jmp .va_fin
.va_zero:
    mov qword [r15 + ctx.cur_byte], 0
.va_fin:
    pop r12
    call ui_view_sync_want_col
    call ui_clamp_scroll
    jmp ui_view_clamp_horiz
.va_done:
    pop r12
    ret

.insp_click:
    mov edx, [r15 + ctx.rows]
    sub edx, 2
    cmp ecx, edx
    jge .done
    mov r8d, ecx
    sub r8d, 10
    test r8d, r8d
    js .done
    cmp r8d, [r15 + ctx.insp_field_count]
    jge .done
    mov r9, [r15 + ctx.insp_fields_buf]
    test r9, r9
    jz .done
    shl r8d, 5
    add r9, r8
    mov esi, [rdi + ev.extra]
    test esi, 2
    setnz sil
    movzx esi, sil
    mov rdi, r9
    jmp ui_append_field_query

.density_click:
    mov r8, [r15 + ctx.total_lines]
    test r8, r8
    jz .done
    mov r9d, [r15 + ctx.cols]
    cmp r9d, 2
    jb .done
    movsxd rax, eax
    test rax, rax
    jns .dc_pos
    xor eax, eax
.dc_pos:
    imul rax, r8
    xor edx, edx
    div r9
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov [r15 + ctx.cur_line], rax
    jmp ui_clamp_scroll

.bar_click:
    cmp eax, 1
    jl .done
    cmp eax, 12
    jle ui_toggle_mode
    cmp eax, 14
    jl .done
    cmp eax, 17
    jle .toggle_case
    cmp eax, 19
    jl .done
    cmp eax, 23
    jle .toggle_err
    cmp eax, 24
    jl .done
    cmp eax, 28
    jle .toggle_warn
    cmp eax, 29
    jl .done
    cmp eax, 33
    jle .toggle_info
    cmp eax, 35
    jl .done
    cmp eax, 41
    jle .tt_normal
    ret

.w_up:
    test dword [rdi + ev.mods], MOD_CTRL
    jnz .done
    test dword [rdi + ev.mods], MOD_SHIFT
    jnz .w_left
    cmp dword [r15 + ctx.tail_active], 0
    je .wu_go
    mov dword [r15 + ctx.tail_paused], 1
.wu_go:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .wu_f
    cmp qword [r15 + ctx.top_line], 3
    jb .wu_z
    sub qword [r15 + ctx.top_line], 3
    jmp .w_drag_sync
.wu_z:
    mov qword [r15 + ctx.top_line], 0
    jmp .w_drag_sync
.wu_f:
    cmp qword [r15 + ctx.filter_top], 3
    jb .wuf_z
    sub qword [r15 + ctx.filter_top], 3
    jmp .w_drag_sync
.wuf_z:
    mov qword [r15 + ctx.filter_top], 0
    jmp .w_drag_sync
.w_left:
    cmp dword [r15 + ctx.horiz_off], 4
    jb .wl_z
    sub dword [r15 + ctx.horiz_off], 4
    ret
.wl_z:
    mov dword [r15 + ctx.horiz_off], 0
    ret
.w_down:
    test dword [rdi + ev.mods], MOD_CTRL
    jnz .done
    test dword [rdi + ev.mods], MOD_SHIFT
    jnz .w_right
    mov eax, [r15 + ctx.rows]
    sub eax, 5
    cmp eax, 1
    jge .wd_vh
    mov eax, 1
.wd_vh:
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .wd_f
    mov rdx, [r15 + ctx.total_lines]
    cmp rdx, rax
    jbe .wu_z
    sub rdx, rax
    add qword [r15 + ctx.top_line], 3
    cmp [r15 + ctx.top_line], rdx
    jbe .w_drag_sync
    mov [r15 + ctx.top_line], rdx
    jmp .w_drag_sync
.wd_f:
    mov rdx, [r15 + ctx.total_matches]
    cmp rdx, rax
    jbe .wuf_z
    sub rdx, rax
    add qword [r15 + ctx.filter_top], 3
    cmp [r15 + ctx.filter_top], rdx
    jbe .w_drag_sync
    mov [r15 + ctx.filter_top], rdx
.w_drag_sync:
    cmp dword [r15 + ctx.text_dragging], 0
    je .done
    cmp dword [r15 + ctx.has_file], 0
    je .done
    mov dword [r15 + ctx.sel_active], 1
    mov eax, [r15 + ctx.mouse_x]
    mov ecx, [r15 + ctx.mouse_y]
    cmp ecx, 3
    jge .wds_y0
    mov ecx, 3
.wds_y0:
    mov edx, [r15 + ctx.rows]
    sub edx, 3
    cmp ecx, edx
    jle .wds_y1
    mov ecx, edx
.wds_y1:
    jmp .vp_apply
.w_right:
    add dword [r15 + ctx.horiz_off], 4
    ret

ui_sync_search_query:
    call filter_quiesce
    mov ecx, [r15 + ctx.input_len]
    cmp ecx, 250
    jbe .ok
    mov ecx, 250
.ok:
    mov [r15 + ctx.query_len], ecx
    test ecx, ecx
    jz .trig
    mov rsi, [r15 + ctx.input_buf]
    mov rdi, [r15 + ctx.query_buf]
    rep movsb
.trig:
    mov dword [r15 + ctx.pending_jump], 1
    jmp filter_trigger

ui_handle_input_event:
    cmp dword [r15 + ctx.input_mode], INPUT_CONFIRM_EXIT
    je .ce_event
    mov eax, [rdi + ev.type]
    cmp eax, UI_EVENT_QUIT
    je .in_quit
    cmp eax, UI_EVENT_RESIZE
    je .in_resize
    cmp eax, UI_EVENT_KEY
    je .in_key
    cmp eax, UI_EVENT_CHAR
    je .in_char
    ret

.in_quit:
    cmp dword [r15 + ctx.edit_mode], 0
    je .iq_now
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov edi, 3
    jmp editor_ui_start_confirm
.iq_now:
    mov dword [r15 + ctx.quit], 1
    ret

.ce_event:
    mov eax, [rdi + ev.type]
    cmp eax, UI_EVENT_QUIT
    je .ce_force_quit
    cmp eax, UI_EVENT_RESIZE
    je .in_resize
    cmp eax, UI_EVENT_KEY
    je .ce_key
    cmp eax, UI_EVENT_CHAR
    je .ce_char
    ret
.ce_key:
    mov eax, [rdi + ev.code]
    cmp eax, KEY_ESC
    je .ce_cancel
    cmp eax, KEY_ENTER
    je .ce_save
    test dword [rdi + ev.mods], MOD_CTRL
    jz .in_ret
    cmp eax, 'Q'
    je .ce_force_quit
    cmp eax, 'q'
    je .ce_force_quit
    cmp eax, 'C'
    je .ce_cancel
    cmp eax, 'c'
    je .ce_cancel
    ret
.ce_char:
    call ui_map_cmd_char
    cmp eax, 's'
    je .ce_save
    cmp eax, 'S'
    je .ce_save
    cmp eax, 'd'
    je .ce_discard
    cmp eax, 'D'
    je .ce_discard
    ret
.ce_cancel:
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz .in_ret
    mov dword [rcx + ed.pending_action], 0
    ret
.ce_save:
    mov rcx, [r15 + ctx.edit_ptr]
    xor edi, edi
    test rcx, rcx
    jz .cs_go
    mov edi, [rcx + ed.pending_action]
.cs_go:
    jmp editor_ui_open_save_prompt
.ce_discard:
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov rcx, [r15 + ctx.edit_ptr]
    xor edi, edi
    test rcx, rcx
    jz .in_ret
    mov edi, [rcx + ed.pending_action]
    jmp editor_ui_exec_action
.ce_force_quit:
    call editor_free
    mov dword [r15 + ctx.quit], 1
    ret

.in_resize:
    mov eax, [rdi + ev.x]
    cmp eax, 1
    jge .irx
    mov eax, 1
.irx:
    mov [r15 + ctx.cols], eax
    mov eax, [rdi + ev.y]
    cmp eax, 1
    jge .iry
    mov eax, 1
.iry:
    mov [r15 + ctx.rows], eax
    mov dword [r15 + ctx.full_redraw], 1
    ret

.in_key:
    mov eax, [rdi + ev.code]
    cmp eax, KEY_ESC
    je .in_cancel
    cmp eax, KEY_BACKSPACE
    je .in_bs
    cmp eax, KEY_ENTER
    je .in_enter
    cmp eax, KEY_TAB
    je .in_tab
    test dword [rdi + ev.mods], MOD_CTRL
    jz .in_ret
    cmp eax, 'Q'
    je .in_quit
    cmp eax, 'q'
    je .in_quit
    cmp eax, 'C'
    je .in_cancel
    cmp eax, 'c'
    je .in_cancel
    cmp eax, 'U'
    je .in_clear
    cmp eax, 'u'
    je .in_clear
    cmp eax, 'W'
    je .in_bs_word
    cmp eax, 'w'
    je .in_bs_word
    cmp eax, 'V'
    je .in_paste
    cmp eax, 'v'
    je .in_paste
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    jne .in_ret
    cmp eax, 'L'
    je .is_eol
    cmp eax, 'l'
    je .is_eol
    cmp eax, 'B'
    je .is_bom
    cmp eax, 'b'
    je .is_bom
    cmp eax, 'A'
    je .is_ansi
    cmp eax, 'a'
    je .is_ansi
.in_ret:
    ret
.in_clear:
    mov dword [r15 + ctx.input_len], 0
    mov dword [r15 + ctx.status_msg_len], 0
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je ui_sync_search_query
    ret
.is_eol:
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF
    ret
.is_bom:
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_BOM
    ret
.is_ansi:
    xor dword [r15 + ctx.save_flags], SAVE_FLAG_STRIP_ANSI
    ret

.in_tab:
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    je file_tab_complete
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    je file_tab_complete
    cmp dword [r15 + ctx.input_mode], INPUT_EXPORT
    je file_tab_complete
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    jne .in_ret
    jmp ui_toggle_mode

.in_cancel:
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    jne .ic_chk_srch
    mov rcx, [r15 + ctx.edit_ptr]
    test rcx, rcx
    jz .ic_close
    mov dword [rcx + ed.pending_action], 0
    jmp .ic_close
.ic_chk_srch:
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    jne .ic_close
    mov ecx, [r15 + ctx.srch_saved_len]
    cmp ecx, 255
    jbe .ics_len
    mov ecx, 255
.ics_len:
    cmp ecx, [r15 + ctx.query_len]
    jne .ics_changed
    test ecx, ecx
    jz .ics_same
    lea rsi, [r15 + ctx.srch_saved_buf]
    mov rdi, [r15 + ctx.query_buf]
    repe cmpsb
    jne .ics_changed
.ics_same:
    mov eax, [r15 + ctx.srch_saved_mode]
    mov [r15 + ctx.view_mode], eax
    mov dword [r15 + ctx.pending_jump], 0
    mov rax, [r15 + ctx.search_origin_line]
    mov [r15 + ctx.cur_line], rax
    mov rax, [r15 + ctx.search_origin_top]
    mov [r15 + ctx.top_line], rax
    jmp .ic_close
.ics_changed:
    call filter_quiesce
    mov ecx, [r15 + ctx.srch_saved_len]
    cmp ecx, 255
    jbe .ics_len2
    mov ecx, 255
.ics_len2:
    mov [r15 + ctx.query_len], ecx
    test ecx, ecx
    jz .ics_mode
    lea rsi, [r15 + ctx.srch_saved_buf]
    mov rdi, [r15 + ctx.query_buf]
    rep movsb
.ics_mode:
    mov eax, [r15 + ctx.srch_saved_mode]
    mov [r15 + ctx.view_mode], eax
    mov dword [r15 + ctx.pending_jump], 0
    mov rax, [r15 + ctx.search_origin_line]
    mov [r15 + ctx.cur_line], rax
    mov rax, [r15 + ctx.search_origin_top]
    mov [r15 + ctx.top_line], rax
    call filter_trigger
.ic_close:
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [r15 + ctx.status_msg_len], 0
    ret

.in_bs:
    mov ecx, [r15 + ctx.input_len]
    test ecx, ecx
    jz .in_ret
    test dword [rdi + ev.mods], MOD_CTRL
    jnz .in_bs_word
    mov rdx, [r15 + ctx.input_buf]
.bs_loop:
    dec ecx
    test ecx, ecx
    jz .bs_store
    movzx eax, byte [rdx + rcx]
    and eax, 0xC0
    cmp eax, 0x80
    je .bs_loop
.bs_store:
    mov [r15 + ctx.input_len], ecx
    mov dword [r15 + ctx.status_msg_len], 0
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je ui_sync_search_query
    ret

.in_bs_word:
    mov ecx, [r15 + ctx.input_len]
    test ecx, ecx
    jz .in_ret
    mov rdx, [r15 + ctx.input_buf]
.bw_skip:
    test ecx, ecx
    jz .bs_store
    mov al, [rdx + rcx - 1]
    cmp al, ' '
    je .bw_sd
    cmp al, '/'
    je .bw_sd
    cmp al, '\'
    jne .bw_del
.bw_sd:
    dec ecx
    jmp .bw_skip
.bw_del:
    test ecx, ecx
    jz .bs_store
    mov al, [rdx + rcx - 1]
    cmp al, ' '
    je .bs_store
    cmp al, '/'
    je .bs_store
    cmp al, '\'
    je .bs_store
    dec ecx
    jmp .bw_del

.in_paste:
    sub rsp, 512
    mov rdi, rsp
    mov esi, 500
    call sys_clipboard_get_u8
    test rax, rax
    jz .ip_done
    mov rdx, [r15 + ctx.input_buf]
    mov ecx, [r15 + ctx.input_len]
    xor r8d, r8d
.ip_cp:
    cmp r8, rax
    jae .ip_fin
    cmp ecx, 500
    jae .ip_fin
    mov r9b, [rsp + r8]
    cmp r9b, 10
    je .ip_fin
    cmp r9b, 13
    je .ip_fin
    mov [rdx + rcx], r9b
    inc ecx
    inc r8
    jmp .ip_cp
.ip_fin:
    mov [r15 + ctx.input_len], ecx
    mov dword [r15 + ctx.status_msg_len], 0
    add rsp, 512
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je ui_sync_search_query
    ret
.ip_done:
    add rsp, 512
    ret

.in_enter:
    mov eax, [r15 + ctx.input_mode]
    cmp eax, INPUT_SAVE
    je editor_ui_do_save
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    cmp eax, INPUT_EDIT_FIND
    je .enter_edit_find
    cmp eax, INPUT_OPEN
    je .enter_open
    cmp eax, INPUT_SEARCH
    je .enter_search
    cmp eax, INPUT_GOTO
    je .enter_goto
    cmp eax, INPUT_EXPORT
    je .enter_export
    ret

.enter_export:
    push rbx
    push r12
    sub rsp, 2048 + 8
    mov rbx, [r15 + ctx.input_buf]
    mov r12d, [r15 + ctx.input_len]
.ee_tl:
    test r12d, r12d
    jz .ee_def
    mov al, [rbx]
    cmp al, ' '
    je .ee_tl_inc
    cmp al, 9
    jne .ee_tr
.ee_tl_inc:
    inc rbx
    dec r12d
    jmp .ee_tl
.ee_tr:
    test r12d, r12d
    jz .ee_def
    mov al, [rbx + r12 - 1]
    cmp al, ' '
    je .ee_tr_dec
    cmp al, 9
    jne .ee_q
.ee_tr_dec:
    dec r12d
    jmp .ee_tr
.ee_q:
    cmp r12d, 2
    jb .ee_copy
    mov al, [rbx]
    cmp al, '"'
    je .ee_qe
    cmp al, 39
    jne .ee_copy
.ee_qe:
    cmp al, [rbx + r12 - 1]
    jne .ee_copy
    inc rbx
    sub r12d, 2
    test r12d, r12d
    jz .ee_def
.ee_copy:
    cmp r12d, 960
    jbe .ee_cp_ok
    mov r12d, 960
.ee_cp_ok:
    mov rdi, rsp
    mov rsi, rbx
    mov ecx, r12d
    rep movsb
    mov al, [rsp + r12 - 1]
    cmp al, '/'
    je .ee_app_def
    cmp al, '\'
    jne .ee_prep
.ee_app_def:
    lea rdi, [rsp + r12]
    lea rsi, [ui_str_exp_def]
    mov ecx, ui_str_exp_def_len
    rep movsb
    add r12d, ui_str_exp_def_len
    jmp .ee_prep
.ee_def:
    mov rdi, rsp
    lea rsi, [ui_str_exp_def]
    mov ecx, ui_str_exp_def_len
    rep movsb
    mov r12d, ui_str_exp_def_len
.ee_prep:
    mov rdi, rsp
    mov esi, r12d
    lea rdx, [rsp + 1024]
    mov ecx, 1024
    call sys_prepare_save_target_u8
    test rax, rax
    jz .ee_fail
    lea rdi, [rsp + 1024]
    mov rsi, rax
    call export_slice_to_path_u8
    test eax, eax
    jnz .ee_fail
    add rsp, 2048 + 8
    pop r12
    pop rbx
    lea rax, [ui_str_exported]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_exported_len
    mov dword [r15 + ctx.status_kind], ST_INFO
    ret
.ee_fail:
    add rsp, 2048 + 8
    pop r12
    pop rbx
    lea rax, [ui_str_exp_fail]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_exp_fail_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    ret

.enter_search:
    call ui_sync_search_query
    ret

.enter_edit_find:
    mov rax, [r15 + ctx.edit_ptr]
    test rax, rax
    jz .ef_ret
    mov ecx, [r15 + ctx.input_len]
    cmp ecx, 250
    jbe .ef_ok
    mov ecx, 250
.ef_ok:
    mov [rax + ed.find_len], ecx
    test ecx, ecx
    jz .ef_ret
    mov rsi, [r15 + ctx.input_buf]
    lea rdi, [rax + ed.find_buf]
    rep movsb
    mov edi, 1
    jmp editor_ui_find_match
.ef_ret:
    ret

.enter_open:
    push rbx
    sub rsp, 528
    mov ebx, [r15 + ctx.file_path_u8_len]
    mov [rsp + 512], ebx
    mov rsi, [r15 + ctx.file_path_u8]
    test rsi, rsi
    jz .eo_no_save
    mov rdi, rsp
    mov ecx, ebx
    cmp ecx, 511
    jbe .eo_cp
    mov ecx, 511
.eo_cp:
    rep movsb
.eo_no_save:
    mov rdi, [r15 + ctx.input_buf]
    mov esi, [r15 + ctx.input_len]
    call file_set_path_from_u8
    test eax, eax
    jz .in_open_fail_restore
    call file_try_open_resolved
    cmp rax, INVALID_HANDLE_VALUE
    je .in_open_fail_restore
    mov rdi, rax
    call sys_close
    cmp dword [r15 + ctx.is_pipe], 0
    je .eo_close
    mov dword [r15 + ctx.is_pipe], 0
    call pipe_spool_stop
.eo_close:
    call file_close_current
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.query_active], 0
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.lvl_filter], 0
    mov qword [r15 + ctx.cur_match_idx], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.tail_paused], 0
    mov dword [r15 + ctx.alert_mode], 0
    mov dword [r15 + ctx.alert_pending], 0
    mov dword [r15 + ctx.sb_dragging], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.want_col], 0
    mov dword [r15 + ctx.insp_field_count], 0
    mov qword [r15 + ctx.status_msg], 0
    mov dword [r15 + ctx.status_msg_len], 0
    call file_open_current
    test eax, eax
    jz .in_open_ok
.in_open_fail_restore:
    cmp dword [r15 + ctx.has_file], 0
    je .in_open_fail
    mov esi, [rsp + 512]
    test esi, esi
    jz .in_open_fail
    mov rdi, rsp
    call file_set_path_from_u8
.in_open_fail:
    add rsp, 528
    pop rbx
    mov dword [r15 + ctx.open_err], 1
    lea rax, [ui_str_oerr]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_oerr_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    mov dword [r15 + ctx.full_redraw], 1
    ret
.in_open_ok:
    add rsp, 528
    pop rbx
    mov rdi, [r15 + ctx.file_path_u8]
    mov esi, [r15 + ctx.file_path_u8_len]
    call config_record_recent
    mov dword [r15 + ctx.open_err], 0
    mov dword [r15 + ctx.full_redraw], 1
    ret

.enter_goto:
    mov rsi, [r15 + ctx.input_buf]
    mov ecx, [r15 + ctx.input_len]
    xor eax, eax
    xor r8d, r8d
.g_loop:
    cmp r8d, ecx
    jae .g_done
    cmp r8d, 18
    jae .g_done
    movzx edx, byte [rsi + r8]
    cmp dl, '0'
    jb .g_done
    cmp dl, '9'
    ja .g_done
    imul rax, 10
    sub dl, '0'
    movzx edx, dl
    add rax, rdx
    inc r8d
    jmp .g_loop
.g_done:
    test rax, rax
    jnz .g_have
    cmp dword [r15 + ctx.input_len], 0
    je .in_ret
    lea rax, [ui_str_bad_line]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_bad_line_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    ret
.g_have:
    dec rax
    cmp dword [r15 + ctx.edit_mode], 0
    je .g_view
    mov r8, [r15 + ctx.edit_ptr]
    mov rcx, [r8 + ed.doc_lines]
    dec rcx
    cmp rax, rcx
    jbe .ge_ok
    mov rax, rcx
.ge_ok:
    mov [r8 + ed.cur_line], rax
    mov qword [r8 + ed.cur_byte], 0
    mov dword [r8 + ed.want_col], 0
    mov dword [r8 + ed.sel_active], 0
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .ge_vh
    mov ecx, 1
.ge_vh:
    shr ecx, 1
    cmp rax, rcx
    jbe .ge_tz
    sub rax, rcx
    mov [r8 + ed.top_line], rax
    jmp editor_ui_clamp_view
.ge_tz:
    mov qword [r8 + ed.top_line], 0
    jmp editor_ui_clamp_view
.g_view:
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.tail_paused], 1
    mov [r15 + ctx.cur_line], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .gt_vh
    mov ecx, 1
.gt_vh:
    shr ecx, 1
    cmp rax, rcx
    jbe .gt_tz
    sub rax, rcx
    mov [r15 + ctx.top_line], rax
    jmp ui_clamp_scroll
.gt_tz:
    mov qword [r15 + ctx.top_line], 0
    jmp ui_clamp_scroll

.in_char:
    mov eax, [rdi + ev.code]
    cmp eax, 0x20
    jb .in_ret
    mov rcx, [r15 + ctx.input_buf]
    mov edx, [r15 + ctx.input_len]
    cmp edx, 500
    jae .in_ret
    cmp eax, 0x80
    jb .ic1
    cmp eax, 0x800
    jb .ic2
    cmp eax, 0x10000
    jb .ic3
    cmp eax, 0x10FFFF
    ja .in_ret
    cmp edx, 496
    ja .in_ret
    mov r8d, eax
    shr r8d, 18
    or r8d, 0xF0
    mov [rcx + rdx], r8b
    mov r8d, eax
    shr r8d, 12
    and r8d, 0x3F
    or r8d, 0x80
    mov [rcx + rdx + 1], r8b
    mov r8d, eax
    shr r8d, 6
    and r8d, 0x3F
    or r8d, 0x80
    mov [rcx + rdx + 2], r8b
    and eax, 0x3F
    or eax, 0x80
    mov [rcx + rdx + 3], al
    add edx, 4
    mov [r15 + ctx.input_len], edx
    jmp .ic_after
.ic1:
    mov [rcx + rdx], al
    inc edx
    mov [r15 + ctx.input_len], edx
    jmp .ic_after
.ic2:
    mov r8d, eax
    shr r8d, 6
    or r8d, 0xC0
    mov [rcx + rdx], r8b
    and eax, 0x3F
    or eax, 0x80
    mov [rcx + rdx + 1], al
    add edx, 2
    mov [r15 + ctx.input_len], edx
    jmp .ic_after
.ic3:
    mov r8d, eax
    shr r8d, 12
    or r8d, 0xE0
    mov [rcx + rdx], r8b
    mov r8d, eax
    shr r8d, 6
    and r8d, 0x3F
    or r8d, 0x80
    mov [rcx + rdx + 1], r8b
    and eax, 0x3F
    or eax, 0x80
    mov [rcx + rdx + 2], al
    add edx, 3
    mov [r15 + ctx.input_len], edx
.ic_after:
    mov dword [r15 + ctx.status_msg_len], 0
    cmp dword [r15 + ctx.input_mode], INPUT_SEARCH
    je ui_sync_search_query
    ret

ui_map_cmd_char:
    mov eax, [rdi + ev.phys]
    test eax, eax
    jnz .done
    mov eax, [rdi + ev.code]
    cmp eax, 0x0410
    jb .done
    cmp eax, 0x044F
    ja .done
    lea rdx, [ru_cmd_map]
    movzx ecx, byte [rdx + rax - 0x0410]
    test ecx, ecx
    jz .done
    mov eax, ecx
.done:
    ret

ru_cmd_map:
    db 'F',0,'D','U','L','T',0,'P','B','Q','R','K','V','Y','J','G'
    db 'H','C','N','E','A',0,'W','X','I','O',0,'S','M',0,0,'Z'
    db 'f',0,'d','u','l','t',0,'p','b','q','r','k','v','y','j','g'
    db 'h','c','n','e','a',0,'w','x','i','o',0,'s','m',0,0,'z'

