format ELF64 executable 3
entry start

include 'abi/callconv.inc'
include 'abi/theme.inc'
include 'abi/types.inc'

segment readable executable

cap_write_fn:
    push r12
    mov r12, [cap_len]
    lea rax, [r12 + rsi]
    cmp rax, 262144
    ja .done
    mov rcx, rsi
    mov rsi, rdi
    lea rdi, [cap_buf + r12]
    rep movsb
    add [cap_len], rax
    sub [cap_len], r12
.done:
    pop r12
    ret

start:
    mov rax, [rsp]
    mov [lin_argc], rax
    lea rbx, [rsp + 8]
    mov [lin_argv], rbx
    lea rcx, [rbx + rax * 8 + 8]
    mov [lin_envp], rcx
    and rsp, -16

    lea r15, [app_ctx]
    call simd_init

    mov rdi, 262144 + 64
    call sys_alloc
    mov [r15 + ctx.ui_read_buf], rax
    mov rdi, IDX_BATCH_SIZE + 64
    call sys_alloc
    mov [r15 + ctx.idx_read_buf], rax
    mov rdi, 65536 * 4
    call sys_alloc
    mov [r15 + ctx.idx_nl_buf], rax
    mov rdi, IDX_BATCH_SIZE + 4096 + 64
    call sys_alloc
    mov [r15 + ctx.srch_read_buf], rax
    mov rdi, 256
    call sys_alloc
    mov [r15 + ctx.query_buf], rax
    mov rdi, 512
    call sys_alloc
    mov [r15 + ctx.file_path_u8], rax
    mov rdi, 512
    call sys_alloc
    mov [r15 + ctx.input_buf], rax
    mov rdi, MAX_FIELDS * sizeof.Field
    call sys_alloc
    mov [r15 + ctx.insp_fields_buf], rax
    mov rdi, 4096
    call sys_alloc
    mov [r15 + ctx.insp_line_buf], rax
    mov rdi, 4096
    call sys_alloc
    mov [r15 + ctx.scratch_buf], rax
    mov rdi, RECENT_MAX * RECENT_STRIDE
    call sys_alloc
    mov [r15 + ctx.recent_buf], rax

    call render_init
    test eax, eax
    jnz .fail
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 25
    lea rax, [cap_write_fn]
    mov [r15 + ctx.write_fn], rax

    sub rsp, 16
    mov dword [rsp], TH_BG_MAIN
    mov edi, 0
    mov esi, 0
    lea rdx, [t_http_line]
    mov ecx, t_http_line_len
    mov r8d, 5
    mov r9d, TH_FG_MAIN
    call render_put_text_bg
    add rsp, 16
    cmp edx, 1
    jne .fail

    lea rdi, [t_ru_tab]
    mov rsi, t_ru_tab_len
    call utf8_byte_to_col
    cmp eax, 4
    jne .fail

    lea rdi, [t_esc_up]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_UP
    jne .fail

    lea rdi, [t_esc_f3]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail

    lea rdi, [t_ctrl_q]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], 'Q'
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail

    lea rdi, [t_sgr_lmb]
    mov esi, 10
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.extra], 1
    jne .fail

    lea rdi, [t_char_q]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.type], UI_EVENT_CHAR
    jne .fail
    cmp dword [ev_buf + ev.code], 'q'
    jne .fail
    cmp dword [ev_buf + ev.extra], 0
    jne .fail

    lea rdi, [t_sgr_rmb]
    mov esi, 10
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.extra], 2
    jne .fail

    lea rdi, [t_sgr_whl]
    mov esi, 11
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], MOUSE_WHEEL_DOWN
    jne .fail

    lea rdi, [t_sgr_drag]
    mov esi, 11
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.type], UI_EVENT_MOUSE
    jne .fail
    cmp dword [ev_buf + ev.code], MOUSE_MOVE
    jne .fail
    cmp dword [ev_buf + ev.extra], 1
    jne .fail
    cmp dword [ev_buf + ev.x], 4
    jne .fail
    cmp dword [ev_buf + ev.y], 7
    jne .fail

    lea rdi, [t_sgr_up]
    mov esi, 10
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.type], UI_EVENT_MOUSE
    jne .fail
    cmp dword [ev_buf + ev.code], MOUSE_UP
    jne .fail
    cmp dword [ev_buf + ev.extra], 0
    jne .fail

    lea rdi, [t_esc_bare]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    test eax, eax
    jnz .fail
    lea rdi, [t_esc_bare]
    mov esi, 1
    lea rdx, [ev_buf]
    mov ecx, 1
    call tui_input_parse
    cmp eax, 1
    jne .fail

    lea rdi, [simd_buf]
    mov byte [rdi + 0], 10
    mov byte [rdi + 31], 10
    mov byte [rdi + 64], 10
    mov byte [rdi + 4095], 10
    mov byte [rdi + 65536], 10
    mov rsi, 65537
    lea rdx, [nl_scalar]
    mov rcx, 64
    call scan_newlines_scalar
    cmp rax, 5
    jne .fail
    mov r12, rax
    lea rdi, [simd_buf]
    mov rsi, 65537
    lea rdx, [nl_sse2]
    mov rcx, 64
    call scan_newlines_sse2
    cmp rax, r12
    jne .fail
    mov rcx, r12
    lea rsi, [nl_scalar]
    lea rdi, [nl_sse2]
    repe cmpsd
    jne .fail
    cmp dword [r15 + ctx.simd_level], 2
    jne .skip_avx2
    lea rdi, [simd_buf]
    mov rsi, 65537
    lea rdx, [nl_avx2]
    mov rcx, 64
    call scan_newlines_avx2
    cmp rax, r12
    jne .fail
    mov rcx, r12
    lea rsi, [nl_scalar]
    lea rdi, [nl_avx2]
    repe cmpsd
    jne .fail
.skip_avx2:

    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, 16 * 1024 * 1024
    call vmem_arr_init
    test eax, eax
    jnz .fail
    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, 64
    call vmem_arr_ensure
    test eax, eax
    jnz .fail
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov qword [rax + 0], 0
    mov qword [rax + 8], 0
    mov qword [rax + 16], 100
    mov qword [rax + 24], 50
    mov qword [r15 + ctx.cp_count], 2
    mov rdi, 75
    call vp_find_checkpoint
    cmp rax, 1
    jne .fail
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_free

    lea rdi, [t_json_nest]
    mov rsi, t_json_nest_len
    mov rdx, [r15 + ctx.insp_fields_buf]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    cmp eax, 2
    jne .fail
    lea rdi, [t_logfmt_line]
    mov rsi, t_logfmt_line_len
    mov rdx, [r15 + ctx.insp_fields_buf]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    cmp eax, 3
    jb .fail
    lea rdi, [t_osc_in]
    mov rsi, t_osc_in_len
    lea rdx, [t_ansi_out]
    mov ecx, 64
    call ansi_strip_to_buf
    cmp eax, 2
    jne .fail
    lea rdi, [t_gz_hdr]
    mov rsi, 4
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_ARCHIVE
    jne .fail
    lea rdi, [t_u16_hdr]
    mov rsi, 4
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_UTF16
    jne .fail
    lea rdi, [t_bin_hdr]
    mov rsi, 8
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_BINARY
    jne .fail

    lea rdi, [t_lvl_mixed_err]
    mov rsi, t_lvl_mixed_err_len
    call vp_classify_line
    cmp eax, TH_LVL_ERROR
    jne .fail
    lea rdi, [t_lvl_false]
    mov rsi, t_lvl_false_len
    call vp_classify_line
    cmp eax, TH_FG_MAIN
    jne .fail

    lea rdi, [t_lvl_err_num]
    mov rsi, t_lvl_err_num_len
    call vp_classify_line
    cmp eax, TH_FG_MAIN
    jne .fail

    lea rdi, [t_lvl_false]
    mov rsi, t_lvl_false_len
    call idx_scan_flags
    test eax, eax
    jnz .fail

    lea rdi, [t_lvl_mixed_err]
    mov rsi, t_lvl_mixed_err_len
    call idx_scan_flags
    test eax, 0x0F
    jz .fail

    lea rdi, [t_lvl_warning]
    mov rsi, t_lvl_warning_len
    call idx_scan_flags
    test eax, 0xF0
    jz .fail

    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call idx_scan_flags_scalar
    cmp eax, 0x22
    jne .fail
    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call scan_flags_sse2
    cmp eax, 0x22
    jne .fail
    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call idx_scan_flags
    cmp eax, 0x22
    jne .fail

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_query_dash]
    mov ecx, 1
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    cmp dword [r15 + ctx.pos_count], 1
    jne .fail

    lea rax, [t_fake_envp]
    mov [lin_envp], rax
    lea rdi, [t_cfg_buf]
    xor esi, esi
    call sys_config_build_path
    cmp eax, 35
    jne .fail

    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov r12d, 120
.wl:
    mov rdi, rbx
    lea rsi, [t_log_err]
    mov edx, t_log_err_len
    call sys_write_handle
    dec r12d
    jnz .wl
    mov rdi, rbx
    call sys_close

    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call file_set_path_from_u8
    cmp eax, 1
    jne .fail
    call file_open_current
    test eax, eax
    jnz .fail
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, -1
    call sys_wait_handle
    mov qword [r15 + ctx.idx_thread], 0
    cmp qword [r15 + ctx.total_lines], 120
    jne .fail

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_query_kv]
    mov ecx, t_query_kv_len
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 120
    jne .fail

    lea rdi, [t_tmp_exp]
    mov esi, t_tmp_exp_len
    call export_slice_to_path_u8
    test eax, eax
    jnz .fail

    call file_close_current
    lea rdi, [t_tmp_log_z]
    mov eax, SYS_unlink
    syscall
    lea rdi, [t_tmp_exp_z]
    mov eax, SYS_unlink
    syscall

    mov edi, 0x2705
    call render_sanitize_cp
    cmp eax, 0x25A1
    jne .fail
    mov edi, 0xFEFF
    call render_sanitize_cp
    cmp eax, ' '
    jne .fail
    mov edi, 0x0306
    call render_sanitize_cp
    cmp eax, ' '
    jne .fail

    lea rdi, [t_esc_f4]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail

    lea rdi, [t_esc_f4_t]
    mov esi, 5
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 5
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail

    lea rdi, [t_esc_del]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_DELETE
    jne .fail

    call editor_init_empty
    test eax, eax
    jnz .fail
    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call editor_insert_bytes
    test eax, eax
    jnz .fail
    lea rdi, [t_ed_nl]
    mov esi, 1
    call editor_insert_bytes
    test eax, eax
    jnz .fail
    lea rdi, [t_ed_mir]
    mov esi, t_ed_mir_len
    call editor_insert_bytes
    test eax, eax
    jnz .fail
    cmp dword [r15 + ctx.edit_dirty], 1
    jne .fail
    call editor_backspace
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.cur_byte], 4
    jne .fail
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 5
    call editor_delete_fwd
    test eax, eax
    jnz .fail
    xor edi, edi
    call editor_read_line
    cmp rdx, 9
    jne .fail
    mov rsi, rax
    lea rdi, [t_ed_join]
    mov ecx, 9
    repe cmpsb
    jne .fail
    call editor_undo
    test eax, eax
    jnz .fail
    call editor_undo
    test eax, eax
    jnz .fail
    mov edi, 1
    call editor_read_line
    cmp rdx, t_ed_mir_len
    jne .fail
    call editor_free

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_ed_src_data]
    mov edx, t_ed_src_data_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, -1
    call sys_wait_handle
    mov qword [r15 + ctx.idx_thread], 0
    call editor_init_from_file
    test eax, eax
    jnz .fail
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    mov edx, SAVE_FLAG_CRLF or SAVE_FLAG_BOM or SAVE_FLAG_STRIP_ANSI
    call editor_save_to_path_u8
    test eax, eax
    jnz .fail
    call editor_free
    call file_close_current
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail
    call file_open_current
    test eax, eax
    jnz .fail
    mov edi, 2
    mov esi, 1
    xor edx, edx
    call editor_reinit_after_save
    test eax, eax
    jnz .fail
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail
    call editor_free
    call file_close_current

    lea rdi, [t_ed_dst_z]
    call sys_open_ro_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_ed_rd_buf]
    mov edx, 64
    xor ecx, ecx
    call sys_pread
    mov r12, rax
    mov rdi, rbx
    call sys_close
    cmp r12, t_ed_exp_len
    jne .fail
    lea rsi, [t_ed_rd_buf]
    lea rdi, [t_ed_exp]
    mov ecx, t_ed_exp_len
    repe cmpsb
    jne .fail
    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_unlink_u8
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    call sys_unlink_u8

    mov dword [r15 + ctx.has_file], 0
    mov dword [r15 + ctx.edit_mode], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_F4
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'A'
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.code], 0x041F
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ENTER
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'B'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_dirty], 1
    jne .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail
    cmp qword [rbx + ed.cur_line], 1
    jne .fail
    cmp qword [rbx + ed.cur_byte], 1
    jne .fail

    mov dword [r15 + ctx.full_redraw], 1
    call ui_draw
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 0
    je .fail

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], 'S'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    jne .fail
    mov dword [ev_buf + ev.code], 'L'
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.code], 'B'
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.code], 'A'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.save_flags], SAVE_FLAG_CRLF or SAVE_FLAG_BOM or SAVE_FLAG_STRIP_ANSI
    jne .fail
    mov dword [ev_buf + ev.code], KEY_ESC
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail

    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail

    mov dword [ev_buf + ev.code], KEY_F4
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_CONFIRM_EXIT
    jne .fail
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'd'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 0
    jne .fail
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail

    lea rdi, [t_csi_cr]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_RIGHT
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail

    lea rdi, [t_csi_sl]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_LEFT
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_SHIFT
    jne .fail

    lea rdi, [t_csi_cdel]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_DELETE
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail

    lea rdi, [t_csi_ps]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_PASTE_START
    jne .fail

    lea rdi, [t_csi_pe]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_PASTE_END
    jne .fail

    lea rdi, [t_key_cbs]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_BACKSPACE
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail

    call editor_init_empty
    test eax, eax
    jnz .fail
    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call editor_insert_bytes
    call editor_undo
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail
    call editor_redo
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 5
    jne .fail
    call editor_dup_line
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail
    call editor_delete_line
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 1
    jne .fail
    call editor_delete_word_left
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail

    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call editor_insert_bytes
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 0
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_RIGHT
    mov dword [ev_buf + ev.mods], MOD_SHIFT
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.sel_active], 1
    jne .fail
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'Z'
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 4
    jne .fail

    mov rbx, [r15 + ctx.edit_ptr]
    mov word [rbx + ed.find_buf], 'lo'
    mov dword [rbx + ed.find_len], 2
    mov edi, 1
    call editor_ui_find_match
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.sel_active], 1
    jne .fail
    cmp qword [rbx + ed.sel_anchor], 2
    jne .fail
    cmp qword [rbx + ed.cur_byte], 4
    jne .fail

    xor edi, edi
    mov esi, 50
    mov edx, 100
    call editor_ui_draw_progress

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], 'A'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [ev_buf + ev.code], 'X'
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail
    call editor_undo
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 4
    jne .fail
    call editor_free

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov r12d, 150
.cp_wl:
    mov rdi, rbx
    lea rsi, [t_cp_line]
    mov edx, 10
    call sys_write_handle
    dec r12d
    jnz .cp_wl
    mov rdi, rbx
    call sys_close

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, -1
    call sys_wait_handle
    mov qword [r15 + ctx.idx_thread], 0
    call editor_init_from_file
    test eax, eax
    jnz .fail
    mov edi, 64
    call editor_line_to_doc_off
    cmp rax, 640
    jne .fail
    mov edi, 128
    call editor_line_to_doc_off
    cmp rax, 1280
    jne .fail
    mov edi, 135
    call editor_line_to_doc_off
    cmp rax, 1350
    jne .fail
    call editor_free
    call file_close_current
    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_unlink_u8

    lea rdi, [t_in_crlf]
    mov esi, 2
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 2
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_ENTER
    jne .fail

    lea rdi, [t_in_altx]
    mov esi, 2
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 2
    jne .fail
    cmp dword [ev_buf + ev.type], UI_EVENT_CHAR
    jne .fail
    cmp dword [ev_buf + ev.code], 'x'
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_ALT
    jne .fail

    lea rdi, [t_in_f3_13]
    mov esi, 5
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 5
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail

    call editor_init_empty
    lea rdi, [t_crlf_2]
    mov esi, t_crlf_2_len
    call editor_insert_bytes
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.cur_line], 1
    mov qword [rbx + ed.cur_byte], 0
    call editor_delete_line
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 3
    jne .fail
    cmp qword [rbx + ed.doc_lines], 1
    jne .fail
    call editor_free

    lea rdi, [t_dir_tmp_z]
    call sys_open_ro_u8
    cmp rax, INVALID_HANDLE_VALUE
    jne .fail

    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call sys_clipboard_set_u8
    lea rdi, [t_ed_rd_buf]
    mov esi, 64
    call sys_clipboard_get_u8
    cmp rax, t_ed_hello_len
    jne .fail
    lea rsi, [t_ed_rd_buf]
    lea rdi, [t_ed_hello]
    mov ecx, t_ed_hello_len
    repe cmpsb
    jne .fail

    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_log_err]
    mov edx, t_log_err_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close
    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail
    call editor_init_from_file
    test eax, eax
    jnz .fail
    mov rbx, [r15 + ctx.edit_ptr]
    mov dword [rbx + ed.sel_active], 1
    mov qword [rbx + ed.sel_anchor], 0
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 5
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], 'V'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    xor edi, edi
    call editor_read_line
    mov rsi, rax
    lea rdi, [t_ed_hello]
    mov ecx, t_ed_hello_len
    repe cmpsb
    jne .fail
    call editor_free
    call file_close_current
    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call sys_unlink_u8

    call sys_create_event
    mov [r15 + ctx.srch_wake], rax
    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.ack_srch], 0
    mov dword [r15 + ctx.srch_req], 0
    lea rdi, [searcher_thread_entry]
    mov rsi, r15
    call sys_create_thread
    mov [r15 + ctx.srch_thread], rax
    test rax, rax
    jz .fail

    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_log_err]
    mov edx, t_log_err_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close

    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .mt_idx_done
    mov esi, 5000
    call sys_wait_handle
    mov qword [r15 + ctx.idx_thread], 0
.mt_idx_done:
    mov rdi, [r15 + ctx.query_buf]
    mov dword [rdi], 'ERRO'
    mov byte [rdi + 4], 'R'
    mov dword [r15 + ctx.query_len], 5
    call filter_trigger
    mov edi, 20
    call sys_sleep_ms
    call file_close_current
    mov dword [r15 + ctx.quit], 1
    lock inc dword [r15 + ctx.srch_req]
    mov rdi, [r15 + ctx.srch_wake]
    call sys_set_event
    mov rdi, [r15 + ctx.srch_thread]
    mov esi, 5000
    call sys_wait_handle
    test eax, eax
    jnz .fail
    mov qword [r15 + ctx.srch_thread], 0
    mov rdi, [r15 + ctx.srch_wake]
    call sys_close
    mov qword [r15 + ctx.srch_wake], 0
    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.query_active], 0
    lea rdi, [t_tmp_log]
    mov esi, t_tmp_log_len
    call sys_unlink_u8

    lea rdi, [t_in_escf3]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail

    lea rdi, [t_in_escf4]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail

    lea rdi, [t_in_rx_cup]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_UP
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail

    lea rdi, [t_in_rx_sdn]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail
    cmp dword [ev_buf + ev.code], KEY_DOWN
    jne .fail
    cmp dword [ev_buf + ev.mods], MOD_SHIFT
    jne .fail

    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    xor r8d, r8d
    call find_span_sse2
    cmp rax, 37
    jne .fail

    cmp dword [r15 + ctx.simd_level], 2
    jne .skip_avx_fs
    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    xor r8d, r8d
    call find_span_avx2
    cmp rax, 37
    jne .fail
.skip_avx_fs:
    lea rdi, [t_simd_sym_h]
    mov rsi, t_simd_sym_h_len
    lea rdx, [t_simd_sym_n]
    mov rcx, 2
    xor r8d, r8d
    call find_span_sse2
    cmp rax, -1
    jne .fail

    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 24
    mov edi, TH_BG_MAIN
    mov esi, TH_FG_MAIN
    call render_clear
    mov qword [cap_len], 0
    mov dword [r15 + ctx.full_redraw], 1
    call render_frame
    mov rsi, [cap_len]
    cmp rsi, 6
    jb .fail
    lea rdi, [cap_buf]
    xor ecx, ecx
.chk_el_loop:
    lea rax, [rcx + 3]
    cmp rax, rsi
    ja .fail
    cmp byte [rdi + rcx], 27
    jne .chk_el_next
    cmp byte [rdi + rcx + 1], '['
    jne .chk_el_next
    cmp byte [rdi + rcx + 2], 'K'
    je .chk_el_ok
.chk_el_next:
    inc rcx
    jmp .chk_el_loop
.chk_el_ok:

    lea rdi, [t_insp_test_name]
    mov esi, t_insp_test_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_insp_test_line]
    mov edx, t_insp_test_line_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close

    lea rdi, [t_insp_test_name]
    mov esi, t_insp_test_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail
    call file_open_current
    test eax, eax
    jnz .fail
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, -1
    call sys_wait_handle
    mov qword [r15 + ctx.idx_thread], 0

    mov dword [r15 + ctx.cols], 60
    mov dword [r15 + ctx.rows], 25
    mov dword [r15 + ctx.inspector_open], 1
    mov dword [r15 + ctx.ansi_mode], 0
    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.top_line], 0
    call ui_draw
    cmp dword [r15 + ctx.insp_field_count], 2
    jl .fail
    mov r8, [r15 + ctx.curr_cells]
    mov r9d, 3
.chk_insp_bdr:
    cmp r9d, 22
    jg .chk_insp_bdr_ok
    mov eax, r9d
    imul eax, 60
    add eax, 59
    shl eax, 4
    cmp dword [r8 + rax + cell.cp], 0x2502
    jne .fail
    inc r9d
    jmp .chk_insp_bdr
.chk_insp_bdr_ok:
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.cols], 80

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'x'
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_EXPORT
    jne .fail
    cmp dword [r15 + ctx.input_len], 0
    jne .fail

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ENTER
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.status_msg_len], ui_str_exported_len
    jne .fail
    lea rdi, [ui_str_exp_def]
    mov esi, ui_str_exp_def_len
    call sys_unlink_u8

    mov dword [r15 + ctx.quit], 0
    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_RIGHT
    mov dword [ev_buf + ev.mods], MOD_SHIFT
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 1
    jne .fail
    cmp qword [r15 + ctx.cur_byte], 2
    jne .fail

    mov dword [ev_buf + ev.code], 'C'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 0
    jne .fail
    cmp dword [r15 + ctx.status_msg_len], ui_str_copied_len
    jne .fail

    mov dword [ev_buf + ev.code], KEY_END
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 0
    jne .fail
    cmp qword [r15 + ctx.cur_byte], 10
    jb .fail

    mov dword [ev_buf + ev.code], KEY_HOME
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.cur_byte], 0
    jne .fail

    mov dword [ev_buf + ev.code], KEY_RIGHT
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.cur_byte], 3
    jne .fail

    mov dword [ev_buf + ev.code], KEY_F4
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail
    mov rax, [r15 + ctx.edit_ptr]
    cmp qword [rax + ed.cur_byte], 3
    jne .fail
    cmp dword [rax + ed.want_col], 3
    jne .fail

    mov dword [ev_buf + ev.code], 'O'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 0
    jne .fail
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    jne .fail
    mov dword [r15 + ctx.input_mode], INPUT_NONE

    mov dword [r15 + ctx.horiz_off], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'l'
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.x], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.horiz_off], 8
    jne .fail
    mov dword [ev_buf + ev.code], 'h'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.horiz_off], 0
    jne .fail

    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.lvl_filter], LVL_BIT_ERR
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ESC
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.lvl_filter], 0
    jne .fail

    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.top_line], 0
    mov qword [r15 + ctx.dbl_click_ts], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_DOWN
    mov dword [ev_buf + ev.extra], 1
    mov dword [ev_buf + ev.x], 10
    mov dword [ev_buf + ev.y], 3
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 1
    jne .fail
    mov rax, [r15 + ctx.sel_anchor_byte]
    cmp [r15 + ctx.cur_byte], rax
    jbe .fail

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'g'
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 0
    jne .fail

    mov dword [r15 + ctx.cols], 60
    mov dword [r15 + ctx.rows], 7
    mov dword [r15 + ctx.inspector_open], 1
    call ui_draw
    mov r8, [r15 + ctx.curr_cells]
    mov eax, 5 * 60 + 59
    shl eax, 4
    cmp dword [r8 + rax + cell.cp], 0x2518
    jne .fail
    mov eax, 5 * 60 + 40
    shl eax, 4
    cmp dword [r8 + rax + cell.cp], 0x2500
    jne .fail
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 25

    mov dword [r15 + ctx.sel_active], 1
    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_DOWN
    mov dword [ev_buf + ev.extra], 1
    mov dword [ev_buf + ev.x], 78
    mov dword [ev_buf + ev.y], 22
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 1
    jne .fail
    mov dword [ev_buf + ev.code], MOUSE_UP
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov dword [r15 + ctx.sel_active], 0

    call file_close_current
    lea rdi, [t_insp_test_name]
    mov esi, t_insp_test_name_len
    call sys_unlink_u8

    mov dword [r15 + ctx.has_file], 0
    mov dword [r15 + ctx.quit], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    mov dword [ev_buf + ev.phys], 0
    mov dword [ev_buf + ev.code], 0x0439
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 1
    jne .fail

    mov dword [r15 + ctx.quit], 0
    mov dword [ev_buf + ev.phys], 'o'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    jne .fail
    mov dword [ev_buf + ev.phys], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE

    mov dword [r15 + ctx.alert_mode], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'b'
    mov dword [ev_buf + ev.phys], 0
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.alert_mode], 1
    jne .fail
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.alert_mode], 0
    jne .fail

    call render_free
    lea rdi, [msg_pass]
    mov esi, msg_pass_len
    call sys_write_stdout
    xor edi, edi
    call sys_exit

.fail:
    lea rdi, [msg_fail]
    mov esi, msg_fail_len
    call sys_write_stderr
    mov edi, 1
    call sys_exit

include 'platform/lin64/sys_lin64.asm'
include 'simd/scan_sse2.asm'
include 'simd/scan_avx2.asm'
include 'simd/dispatch.asm'
include 'core/vmem.asm'
include 'parsers/json_lite.asm'
include 'parsers/logfmt.asm'
include 'parsers/format_detect.asm'
include 'parsers/ansi.asm'
include 'parsers/syntax.asm'
include 'core/query.asm'
include 'core/filter.asm'
include 'core/indexer.asm'
include 'platform/lin64/file_lin64.asm'
include 'core/file_io.asm'
include 'core/pipe_spool.asm'
include 'core/export.asm'
include 'core/editor.asm'
include 'core/config.asm'
include 'frontend/tui/tui_render.asm'
include 'core/viewport.asm'
include 'core/ui_state.asm'
include 'core/ui_draw.asm'
include 'core/editor_ui.asm'
include 'frontend/tui/tui_input.asm'

segment readable writeable

align 16
fn_scan_newlines dq 0
fn_find_span     dq 0
fn_scan_flags    dq 0
lin_argc         dq 0
lin_argv         dq 0
lin_envp         dq 0
lin_clip_ptr     dq 0
lin_clip_cap     dq 0
lin_clip_len     dq 0
lin_spool_path   rb 1024
align 16
app_ctx          rb sizeof.AppCtx
align 16
ev_buf           rb sizeof.UiEvent
align 32
simd_buf         rb 65537 + 64
align 16
nl_scalar        rd 64
nl_sse2          rd 64
nl_avx2          rd 64
cap_len          dq 0
cap_buf          rb 262144
t_ansi_out       rb 64
t_cfg_buf        rb 256

t_ru_tab         db 0xD1,0x85,0xD1,0x83,0xD0,0xB9,9
t_ru_tab_len     = $ - t_ru_tab
t_esc_bare       db 27
t_esc_up         db 27,'[A'
t_esc_f3         db 27,'OR'
t_ctrl_q         db 0x11
t_char_q         db 'q'
t_sgr_lmb        db 27,'[<0;5;3M'
t_sgr_rmb        db 27,'[<2;5;3M'
t_sgr_whl        db 27,'[<65;5;3M'
t_sgr_drag       db 27,'[<32;5;8M'
t_sgr_up         db 27,'[<0;5;8m'
t_http_line      db '2026-12-23T18:00:10.001Z INFO svc=http msg="GET /static/app.js" status=304'
t_http_line_len  = $ - t_http_line
t_json_nest      db '{"meta":{"note":"a}b"},"level":"error"}'
t_json_nest_len  = $ - t_json_nest
t_logfmt_line    db 'ts=12:00 lvl=warn svc=db msg="slow query"'
t_logfmt_line_len = $ - t_logfmt_line
t_osc_in         db 27,']8;;https://x',7,'ok',27,']8;;',7
t_osc_in_len     = $ - t_osc_in
t_gz_hdr         db 0x1F,0x8B,0x08,0x00
t_u16_hdr        db 0xFF,0xFE,'a',0
t_bin_hdr        db 0x00,0x01,0x02,0x03,0x04,0x05,'a','b'
t_lvl_mixed_err  db 'Error: connection dropped'
t_lvl_mixed_err_len = $ - t_lvl_mixed_err
t_lvl_false      db 'terror information debut'
t_lvl_false_len  = $ - t_lvl_false
t_lvl_err_num    db 'error123'
t_lvl_err_num_len = $ - t_lvl_err_num
t_lvl_warning    db 'WARNING: disk'
t_lvl_warning_len = $ - t_lvl_warning
t_flags_long     db '0123456789abcd ERROR 012345678 WARNING myerror warned FATAL 0123456789abcdef WARN end'
t_flags_long_len = $ - t_flags_long
t_query_dash     db '-'
t_query_kv       db 'svc=auth'
t_query_kv_len   = $ - t_query_kv
t_env_xdg        db 'XDG_CONFIG_HOME=', 0
t_env_home       db 'HOME=/tmp/test', 0
align 8
t_fake_envp      dq t_env_xdg, t_env_home, 0
t_tmp_log        db '/tmp/logray_lin_test.tmp'
t_tmp_log_len    = $ - t_tmp_log
t_tmp_log_z      db '/tmp/logray_lin_test.tmp', 0
t_tmp_exp        db '/tmp/logray_lin_exp.tmp'
t_tmp_exp_len    = $ - t_tmp_exp
t_tmp_exp_z      db '/tmp/logray_lin_exp.tmp', 0
t_log_err        db '2026-01-01T00:00:00Z ERROR svc=auth msg="login failed"', 10
t_log_err_len    = $ - t_log_err
msg_pass         db 'PASS: logray lin64 tests ok', 10
msg_pass_len     = $ - msg_pass
msg_fail         db 'FAIL: logray lin64 tests', 10
msg_fail_len     = $ - msg_fail
t_esc_f4         db 27,'OS'
t_esc_f4_t       db 27,'[14~'
t_esc_del        db 27,'[3~'
t_ed_hello       db 'hello'
t_ed_hello_len   = $ - t_ed_hello
t_ed_nl          db 10
t_ed_mir         db 0xD0,0xBC,0xD0,0xB8,0xD1,0x80
t_ed_mir_len     = $ - t_ed_mir
t_ed_join        db 'hello',0xD0,0xBC,0xD0,0xB8
t_ed_src         db '/tmp/logray_lin_ed_src.tmp'
t_ed_src_len     = $ - t_ed_src
t_ed_dst         db '/tmp/logray_lin_ed_dst.tmp'
t_ed_dst_len     = $ - t_ed_dst
t_ed_dst_z       db '/tmp/logray_lin_ed_dst.tmp', 0
t_ed_src_data    db 27,'[31mERR',27,'[0m',13,10,'ok',13,10
t_ed_src_data_len = $ - t_ed_src_data
t_ed_exp         db 0xEF,0xBB,0xBF,'ERR',13,10,'ok',13,10
t_ed_exp_len     = $ - t_ed_exp
t_ed_rd_buf      rb 64
t_csi_cr         db 27,'[1;5C'
t_csi_sl         db 27,'[1;2D'
t_csi_cdel       db 27,'[3;5~'
t_csi_ps         db 27,'[200~'
t_csi_pe         db 27,'[201~'
t_key_cbs        db 8
t_cp_line        db '012345678', 10
t_in_crlf        db 13, 10
t_in_altx        db 27, 'x'
t_in_f3_13       db 27, '[13~'
t_crlf_2         db 'aaa', 13, 10, 'bbb'
t_crlf_2_len     = $ - t_crlf_2
t_dir_tmp_z      db '/tmp', 0
t_in_escf3       db 27, '[[C'
t_in_escf4       db 27, '[[D'
t_in_rx_cup      db 27, 'Oa'
t_in_rx_sdn      db 27, '[b'
t_simd_hay       db '0123456789abcdef0123456789abcdef01234HeLLo_WoRLd_end_tail_padding_1234567890'
t_simd_hay_len   = $ - t_simd_hay
t_simd_ndl       db 'hello_world'
t_simd_ndl_len   = $ - t_simd_ndl
t_simd_sym_h     db '....................................[[....................................'
t_simd_sym_h_len = $ - t_simd_sym_h
t_simd_sym_n     db '{{'
t_insp_test_name db '/tmp/logray_lin_insp.tmp'
t_insp_test_name_len = $ - t_insp_test_name
t_insp_test_line db 27,'[31m{"level":"error","msg":"',0xF0,0x9F,0x94,0xA5,' long wrapped inspector preview line for border test","code":500}',27,'[0m',10
t_insp_test_line_len = $ - t_insp_test_line
