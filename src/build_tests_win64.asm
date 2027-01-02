format PE64 console 5.0
entry start

include 'abi/callconv.inc'
include 'abi/theme.inc'
include 'abi/types.inc'

section '.text' code readable executable

include 'platform/win64/sys_win64.asm'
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
include 'platform/win64/file_win64.asm'
include 'core/file_io.asm'
include 'core/pipe_spool.asm'
include 'core/export.asm'
include 'core/editor.asm'
include 'core/config.asm'
include 'frontend/tui/tui_render.asm'
include 'frontend/tui/tui_input.asm'
include 'core/viewport.asm'
include 'core/ui_state.asm'
include 'core/ui_draw.asm'
include 'core/editor_ui.asm'

cap_write:
    mov rax, [cap_len]
    mov rcx, 262144
    sub rcx, rax
    cmp rsi, rcx
    jbe .ok
    mov rsi, rcx
.ok:
    test rsi, rsi
    jz .done
    lea rdx, [cap_buf + rax]
    add [cap_len], rsi
    mov rcx, rsi
    mov rsi, rdi
    mov rdi, rdx
    rep movsb
.done:
    ret

fail_test:
    mov rsi, rdi
    mov rdi, rbx
    call sys_write_stdout
    mov edi, 1
    call sys_exit

check_contains:
    push rbx
    push r12
    push r13
    push r14
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    cmp r14, r12
    ja .no
    sub r12, r14
    inc r12
.outer:
    test r12, r12
    jz .no
    mov rcx, r14
    mov rsi, rbx
    mov rdi, r13
    repe cmpsb
    je .yes
    inc rbx
    dec r12
    jmp .outer
.yes:
    mov eax, 1
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.no:
    xor eax, eax
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

start:
    and rsp, -16
    lea r15, [app_ctx]

    call simd_init

    lea rdi, [t_sample_name]
    mov esi, t_sample_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_file
    mov rbx, rax
    mov r12d, 120
.mk_sample:
    mov rdi, rbx
    lea rsi, [t_sample_line]
    mov edx, t_sample_line_len
    call sys_write_handle
    dec r12d
    jnz .mk_sample
    mov rdi, rbx
    call sys_close

    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 24
    lea rax, [cap_write]
    mov [r15 + ctx.write_fn], rax

    call render_init
    test eax, eax
    jnz .fail_init

    mov edi, TH_BG_MAIN
    mov esi, TH_FG_MAIN
    call render_clear

    mov edi, 0
    mov esi, 0
    mov edx, 27
    mov ecx, TH_FG_MAIN
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    mov rax, [r15 + ctx.curr_cells]
    cmp dword [rax + cell.cp], '?'
    jne .fail_san

    sub rsp, 16
    mov dword [rsp], TH_BG_MAIN
    mov edi, 0
    mov esi, 1
    lea rdx, [t_tab_str]
    mov ecx, t_tab_len
    mov r8d, 40
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg
    add rsp, 16
    mov rax, [r15 + ctx.curr_cells]
    add rax, 80 * sizeof.Cell
    cmp dword [rax + 0 * sizeof.Cell + cell.cp], 'A'
    jne .fail_tab
    cmp dword [rax + 1 * sizeof.Cell + cell.cp], ' '
    jne .fail_tab
    cmp dword [rax + 4 * sizeof.Cell + cell.cp], 'B'
    jne .fail_tab

    sub rsp, 16
    mov dword [rsp], TH_BG_MAIN
    mov edi, 0
    mov esi, 2
    lea rdx, [t_utf8_str]
    mov ecx, t_utf8_len
    mov r8d, 40
    mov r9d, TH_FG_BRIGHT
    call render_put_text_bg
    add rsp, 16
    mov rax, [r15 + ctx.curr_cells]
    add rax, 160 * sizeof.Cell
    cmp dword [rax + cell.cp], 0x041F
    jne .fail_utf8

    mov qword [cap_len], 0
    call render_frame
    cmp qword [r15 + ctx.frame_count], 1
    jne .fail_diff
    cmp qword [r15 + ctx.dirty_cells], 80 * 24
    jne .fail_diff

    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [str_sync_begin]
    mov ecx, str_sync_begin_len
    call check_contains
    test eax, eax
    jz .fail_diff

    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [str_el]
    mov ecx, str_el_len
    call check_contains
    test eax, eax
    jz .fail_diff

    mov qword [cap_len], 0
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 0
    jne .fail_diff
    cmp qword [cap_len], 0
    jne .fail_diff

    mov edi, 10
    mov esi, 5
    mov edx, 'X'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 1
    jne .fail_diff

    mov edi, 10
    mov esi, 6
    mov edx, 'A'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_PANEL
    mov r9d, CELL_BOLD
    call render_put_cell
    mov edi, 12
    mov esi, 6
    mov edx, 'B'
    mov ecx, TH_ACCENT_HI
    mov r8d, TH_BG_PANEL
    mov r9d, CELL_BOLD
    call render_put_cell
    mov qword [cap_len], 0
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 2
    jne .fail_diff
    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [t_csi_c]
    mov ecx, 3
    call check_contains
    test eax, eax
    jz .fail_diff
    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [t_sgr_comb]
    mov ecx, 6
    call check_contains
    test eax, eax
    jz .fail_diff

    ; DECSTBM scroll-region test (down 1, up 2)
    mov dword [r15 + ctx.has_file], 1
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.debug_overlay], 0
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 24
    mov edi, TH_BG_MAIN
    mov esi, TH_FG_MAIN
    call render_clear
    xor r12d, r12d
.ts_init_row:
    cmp r12d, 19
    jge .ts_init_done
    lea esi, [r12d + 3]
    mov edi, 4
    lea eax, [r12d + 'A']
    mov edx, eax
    mov ecx, TH_FG_MAIN
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    lea esi, [r12d + 3]
    mov edi, 10
    mov edx, 'L'
    mov ecx, TH_FG_MAIN
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    inc r12d
    jmp .ts_init_row
.ts_init_done:
    mov qword [cap_len], 0
    mov dword [r15 + ctx.full_redraw], 1
    call render_frame

    ; shift content UP by 1 line (rows 3..21 get 'B'..'T')
    xor r12d, r12d
.ts_dn_row:
    cmp r12d, 19
    jge .ts_dn_done
    lea esi, [r12d + 3]
    mov edi, 4
    lea eax, [r12d + 'B']
    mov edx, eax
    mov ecx, TH_FG_MAIN
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    inc r12d
    jmp .ts_dn_row
.ts_dn_done:
    mov qword [cap_len], 0
    call render_frame
    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [t_decstbm]
    mov ecx, 7
    call check_contains
    test eax, eax
    jz .fail_diff
    cmp qword [r15 + ctx.dirty_cells], 160
    ja .fail_diff

    ; shift content DOWN by 2 lines (rows 3..21 get 'A'..'S' -> prev had 'B'..'T')
    xor r12d, r12d
.ts_up_row:
    cmp r12d, 19
    jge .ts_up_done
    lea esi, [r12d + 3]
    mov edi, 4
    lea eax, [r12d + '@']
    mov edx, eax
    mov ecx, TH_FG_MAIN
    mov r8d, TH_BG_MAIN
    xor r9d, r9d
    call render_put_cell
    inc r12d
    jmp .ts_up_row
.ts_up_done:
    mov qword [cap_len], 0
    call render_frame
    lea rdi, [cap_buf]
    mov rsi, [cap_len]
    lea rdx, [str_ri]
    mov ecx, str_ri_len
    call check_contains
    test eax, eax
    jz .fail_diff
    cmp qword [r15 + ctx.dirty_cells], 240
    ja .fail_diff

    mov dword [r15 + ctx.has_file], 0
    mov dword [r15 + ctx.full_redraw], 1

    lea rdi, [simd_buf]
    mov byte [rdi + 0], 10
    mov byte [rdi + 15], 10
    mov byte [rdi + 16], 10
    mov byte [rdi + 31], 10
    mov byte [rdi + 32], 10
    mov byte [rdi + 63], 10
    mov byte [rdi + 64], 10
    mov byte [rdi + 4095], 10
    mov byte [rdi + 65535], 10
    mov byte [rdi + 65536], 10

    lea rdi, [simd_buf]
    mov rsi, 65537
    lea rdx, [nl_scalar]
    mov rcx, 64
    call scan_newlines_scalar
    cmp rax, 10
    jne .fail_simd
    mov r12, rax

    lea rdi, [simd_buf]
    mov rsi, 65537
    lea rdx, [nl_sse2]
    mov rcx, 64
    call scan_newlines_sse2
    cmp rax, r12
    jne .fail_simd

    mov rcx, r12
    lea rsi, [nl_scalar]
    lea rdi, [nl_sse2]
    repe cmpsd
    jne .fail_simd

    cmp dword [r15 + ctx.simd_level], 2
    jne .skip_avx2
    lea rdi, [simd_buf]
    mov rsi, 65537
    lea rdx, [nl_avx2]
    mov rcx, 64
    call scan_newlines_avx2
    cmp rax, r12
    jne .fail_simd

    mov rcx, r12
    lea rsi, [nl_scalar]
    lea rdi, [nl_avx2]
    repe cmpsd
    jne .fail_simd
.skip_avx2:

    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, 16 * 1024 * 1024
    call vmem_arr_init
    test eax, eax
    jnz .fail_vmem
    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, 64
    call vmem_arr_ensure
    test eax, eax
    jnz .fail_vmem
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov qword [rax + 0], 0
    mov qword [rax + 8], 0
    mov qword [rax + 16], 100
    mov qword [rax + 24], 50
    mov qword [rax + 32], 500
    mov qword [rax + 40], 200
    mov qword [r15 + ctx.cp_count], 3

    mov rdi, 0
    call vp_find_checkpoint
    cmp rax, 0
    jne .fail_vmem
    mov rdi, 75
    call vp_find_checkpoint
    cmp rax, 1
    jne .fail_vmem
    mov rdi, 999
    call vp_find_checkpoint
    cmp rax, 2
    jne .fail_vmem

    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_free

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_F12
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.debug_overlay], 1
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'i'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.inspector_open], 1
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_MOVE
    mov dword [ev_buf + ev.x], 12
    mov dword [ev_buf + ev.y], 7
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.mouse_x], 12
    jne .fail_ui
    cmp dword [r15 + ctx.mouse_y], 7
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_RESIZE
    mov dword [ev_buf + ev.x], 100
    mov dword [ev_buf + ev.y], 30
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.cols], 100
    jne .fail_ui
    cmp dword [r15 + ctx.rows], 30
    jne .fail_ui
    cmp dword [r15 + ctx.full_redraw], 1
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'q'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 1
    jne .fail_ui

    call ui_draw
    call render_frame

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
    mov rdi, 1024
    call sys_alloc
    mov [r15 + ctx.file_path_w], rax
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

    call file_parse_cmdline
    test eax, eax
    jnz .open_test_file
    lea rdi, [t_sample_q]
    mov esi, t_sample_q_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_file
.open_test_file:
    mov dword [r15 + ctx.quit], 0
    call file_open_current
    test eax, eax
    jnz .fail_file
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .fail_file
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    cmp dword [r15 + ctx.index_done], 1
    jne .fail_file
    cmp qword [r15 + ctx.total_lines], 80
    jb .fail_file
    cmp qword [r15 + ctx.cp_count], 2
    jb .fail_file

    mov dword [r15 + ctx.full_redraw], 1
    call ui_draw
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 0
    je .fail_file

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_query_err]
    mov ecx, t_query_err_len
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 5
    jb .fail_srch
    xor edi, edi
    call filter_find_match_line
    cmp rax, -1
    je .fail_srch
    mov [r15 + ctx.cur_line], rax
    call ui_toggle_mode
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .fail_srch
    call ui_toggle_mode
    cmp dword [r15 + ctx.view_mode], MODE_ALL
    jne .fail_srch

    lea rdi, [t_json_line]
    mov rsi, t_json_line_len
    mov rdx, [r15 + ctx.insp_fields_buf]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    cmp eax, 3
    jb .fail_parse

    lea rdi, [t_logfmt_line]
    mov rsi, t_logfmt_line_len
    mov rdx, [r15 + ctx.insp_fields_buf]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    cmp eax, 3
    jb .fail_parse

    lea rdi, [t_gz_hdr]
    mov rsi, 4
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_ARCHIVE
    jne .fail_parse

    lea rdi, [t_ansi_in]
    mov rsi, t_ansi_in_len
    lea rdx, [t_ansi_out]
    mov ecx, 64
    call ansi_strip_to_buf
    cmp eax, 8
    jne .fail_parse

    lea rdi, [t_osc_in]
    mov rsi, t_osc_in_len
    lea rdx, [t_ansi_out]
    mov ecx, 64
    call ansi_strip_to_buf
    cmp eax, 2
    jne .fail_parse
    cmp word [t_ansi_out], 'ok'
    jne .fail_parse

    lea rdi, [t_json_nest]
    mov rsi, t_json_nest_len
    mov rdx, [r15 + ctx.insp_fields_buf]
    mov ecx, MAX_FIELDS
    call parse_line_fields
    cmp eax, 2
    jne .fail_parse

    lea rdi, [t_json_line]
    mov rsi, t_json_line_len
    call vp_classify_line
    cmp eax, TH_LVL_ERROR
    jne .fail_parse

    lea rdi, [t_logfmt_line]
    mov rsi, t_logfmt_line_len
    call vp_classify_line
    cmp eax, TH_LVL_WARN
    jne .fail_parse

    lea rdi, [t_prio_line]
    mov rsi, t_prio_line_len
    call vp_classify_line
    cmp eax, TH_LVL_ERROR
    jne .fail_parse

    lea rdi, [t_lvl_mixed_err]
    mov rsi, t_lvl_mixed_err_len
    call vp_classify_line
    cmp eax, TH_LVL_ERROR
    jne .fail_parse

    lea rdi, [t_lvl_mixed_wrn]
    mov rsi, t_lvl_mixed_wrn_len
    call vp_classify_line
    cmp eax, TH_LVL_WARN
    jne .fail_parse

    lea rdi, [t_lvl_false]
    mov rsi, t_lvl_false_len
    call vp_classify_line
    cmp eax, TH_FG_MAIN
    jne .fail_parse

    lea rdi, [t_lvl_err_num]
    mov rsi, t_lvl_err_num_len
    call vp_classify_line
    cmp eax, TH_FG_MAIN
    jne .fail_parse

    lea rdi, [t_lvl_false]
    mov rsi, t_lvl_false_len
    call idx_scan_flags
    test eax, eax
    jnz .fail_parse

    lea rdi, [t_lvl_mixed_err]
    mov rsi, t_lvl_mixed_err_len
    call idx_scan_flags
    test eax, 0x0F
    jz .fail_parse

    lea rdi, [t_lvl_warning]
    mov rsi, t_lvl_warning_len
    call idx_scan_flags
    test eax, 0xF0
    jz .fail_parse

    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call idx_scan_flags_scalar
    cmp eax, 0x22
    jne .fail_parse
    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call scan_flags_sse2
    cmp eax, 0x22
    jne .fail_parse
    lea rdi, [t_flags_long]
    mov rsi, t_flags_long_len
    call idx_scan_flags
    cmp eax, 0x22
    jne .fail_parse

    lea rdi, [t_bin_hdr]
    mov rsi, 8
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_BINARY
    jne .fail_parse

    lea rdi, [t_ps_path]
    mov rsi, t_ps_path_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_parse

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_q_quoted]
    mov ecx, t_q_quoted_len
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    lea rdi, [t_logfmt_line]
    mov rsi, t_logfmt_line_len
    call query_match_line
    cmp eax, 1
    jne .fail_srch

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_q_unbal]
    mov ecx, t_q_unbal_len
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    lea rdi, [t_http_line]
    mov rsi, t_http_line_len
    call query_match_line
    cmp eax, 1
    jne .fail_srch

    push qword [r15 + ctx.total_lines]
    mov qword [r15 + ctx.total_lines], 14700000
    call vp_calc_gutter_w
    pop qword [r15 + ctx.total_lines]
    cmp eax, 10
    jne .fail_ui

    lea rdi, [t_ru_tab]
    mov rsi, t_ru_tab_len
    call utf8_byte_to_col
    cmp eax, 4
    jne .fail_utf8

    lea rdi, [t_u16_hdr]
    mov rsi, 4
    call file_sniff_header
    cmp dword [r15 + ctx.file_warning], WARN_UTF16
    jne .fail_parse

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_query_dash]
    mov ecx, 1
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    cmp dword [r15 + ctx.pos_count], 1
    jne .fail_srch
    cmp dword [r15 + ctx.query_active], 1
    jne .fail_srch

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_query_kv]
    mov ecx, t_query_kv_len
    mov [r15 + ctx.query_len], ecx
    rep movsb
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 2
    jb .fail_srch

    mov dword [r15 + ctx.pending_jump], 1
    mov qword [r15 + ctx.search_origin_line], 0
    call filter_apply_pending_jump
    cmp dword [r15 + ctx.pending_jump], 0
    jne .fail_srch

    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov qword [r15 + ctx.cur_line], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'f'
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rdi, [r15 + ctx.total_matches]
    dec rdi
    call filter_find_match_line
    cmp [r15 + ctx.cur_line], rax
    jne .fail_srch
    lea rdi, [ev_buf]
    call ui_handle_event
    xor edi, edi
    call filter_find_match_line
    cmp [r15 + ctx.cur_line], rax
    jne .fail_srch

    mov dword [r15 + ctx.view_mode], MODE_FILTER
    mov qword [r15 + ctx.filter_cur], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rax, [r15 + ctx.total_matches]
    dec rax
    cmp [r15 + ctx.filter_cur], rax
    jne .fail_srch
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.filter_cur], 0
    jne .fail_srch
    mov dword [r15 + ctx.view_mode], MODE_ALL

    mov rax, [r15 + ctx.total_lines]
    dec rax
    mov [r15 + ctx.cur_line], rax
    call filter_jump_next_error
    mov rax, [r15 + ctx.total_lines]
    dec rax
    cmp [r15 + ctx.cur_line], rax
    jae .fail_srch
    call filter_jump_prev_error
    cmp [r15 + ctx.cur_line], rax
    jae .fail_srch
    call filter_jump_next_warn
    mov rax, [r15 + ctx.total_lines]
    cmp [r15 + ctx.cur_line], rax
    jae .fail_srch
    call filter_jump_prev_warn
    mov rax, [r15 + ctx.total_lines]
    cmp [r15 + ctx.cur_line], rax
    jae .fail_srch

    mov dword [r15 + ctx.alert_mode], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'b'
    mov dword [ev_buf + ev.phys], 0
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.alert_mode], 1
    jne .fail_ui
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.alert_mode], 0
    jne .fail_ui

    lea rdi, [t_exp_path]
    mov rsi, t_exp_path_len
    call export_slice_to_path_u8
    test eax, eax
    jnz .fail_export
    lea rdi, [t_exp_path_w]
    call sys_delete_file_w

    mov rdi, [r15 + ctx.input_buf]
    lea rsi, [t_tab_in]
    mov ecx, t_tab_in_len
    mov [r15 + ctx.input_len], ecx
    rep movsb
    call file_tab_complete
    cmp dword [r15 + ctx.input_len], 10
    jb .fail_export

    lea rdi, [t_rec_a]
    mov rsi, t_rec_a_len
    call config_add_recent_mem
    lea rdi, [t_rec_b]
    mov rsi, t_rec_b_len
    call config_add_recent_mem
    lea rdi, [t_rec_a]
    mov rsi, t_rec_a_len
    call config_add_recent_mem
    cmp dword [r15 + ctx.recent_count], 2
    jne .fail_export

    mov dword [r15 + ctx.query_active], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'f'
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rax, [r15 + ctx.total_lines]
    dec rax
    cmp [r15 + ctx.cur_line], rax
    jne .fail_ui
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rax, [r15 + ctx.total_lines]
    dec rax
    cmp [r15 + ctx.cur_line], rax
    jne .fail_ui

    mov dword [r15 + ctx.quit], 0
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'q'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.has_file], 0
    jne .fail_ui
    cmp dword [r15 + ctx.quit], 0
    jne .fail_ui
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 1
    jne .fail_ui

    lea rdi, [t_esc_up]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail_ui
    cmp dword [ev_buf + ev.code], KEY_UP
    jne .fail_ui

    lea rdi, [t_esc_f3]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail_ui
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail_ui

    lea rdi, [t_esc_sf3]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 6
    jne .fail_ui
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail_ui
    cmp dword [ev_buf + ev.mods], MOD_SHIFT
    jne .fail_ui

    lea rdi, [t_ctrl_q]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 1
    jne .fail_ui
    cmp dword [ev_buf + ev.type], UI_EVENT_KEY
    jne .fail_ui
    cmp dword [ev_buf + ev.code], 'Q'
    jne .fail_ui
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail_ui

    lea rdi, [t_sgr_lmb]
    mov esi, 10
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.type], UI_EVENT_MOUSE
    jne .fail_ui
    cmp dword [ev_buf + ev.extra], 1
    jne .fail_ui
    cmp dword [ev_buf + ev.x], 4
    jne .fail_ui
    cmp dword [ev_buf + ev.y], 2
    jne .fail_ui

    lea rdi, [t_char_q]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.type], UI_EVENT_CHAR
    jne .fail_ui
    cmp dword [ev_buf + ev.code], 'q'
    jne .fail_ui
    cmp dword [ev_buf + ev.extra], 0
    jne .fail_ui

    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], 'Q'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 1
    jne .fail_ui

    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.input_mode], INPUT_OPEN
    mov dword [ev_buf + ev.code], 'C'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 0
    jne .fail_ui
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail_ui

    mov dword [r15 + ctx.has_file], 0
    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    mov dword [ev_buf + ev.phys], 0
    mov dword [ev_buf + ev.code], 0x0439
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 1
    jne .fail_ui

    mov dword [r15 + ctx.quit], 0
    mov dword [ev_buf + ev.phys], 'o'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    jne .fail_ui
    mov dword [ev_buf + ev.phys], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE

    lea rdi, [t_sgr_rmb]
    mov esi, 10
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.extra], 2
    jne .fail_ui

    lea rdi, [t_sgr_whl]
    mov esi, 11
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], MOUSE_WHEEL_DOWN
    jne .fail_ui

    lea rdi, [t_esc_bare]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    test eax, eax
    jnz .fail_ui
    lea rdi, [t_esc_bare]
    mov esi, 1
    lea rdx, [ev_buf]
    mov ecx, 1
    call tui_input_parse
    cmp eax, 1
    jne .fail_ui
    cmp dword [ev_buf + ev.code], KEY_ESC
    jne .fail_ui

    lea rdi, [t_ru_tab]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    test eax, eax
    jnz .fail_ui
    lea rdi, [t_ru_tab]
    mov esi, t_ru_tab_len
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 2
    jne .fail_ui
    cmp dword [ev_buf + ev.type], UI_EVENT_CHAR
    jne .fail_ui

    lea rdi, [t_tail_path]
    mov esi, t_tail_path_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_file
    mov rbx, rax
    mov r12d, 6000
.wt_loop:
    mov rdi, rbx
    lea rsi, [t_tail_line]
    mov edx, t_tail_line_len
    call sys_write_handle
    dec r12d
    jnz .wt_loop
    mov rdi, rbx
    call sys_close

    lea rdi, [t_tail_path]
    mov esi, t_tail_path_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail_file
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .t_no_thr
    lock inc dword [r15 + ctx.doc_gen]
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
    mov qword [r15 + ctx.idx_thread], 0
.t_no_thr:
    mov qword [r15 + ctx.indexed_bytes], 0
    mov qword [r15 + ctx.total_lines], 0
    mov qword [r15 + ctx.cp_count], 1
    mov qword [r15 + ctx.chunk_count], 0
    mov qword [r15 + ctx.file_size], 0
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov qword [rax + cp.byte_off], 0
    mov qword [rax + cp.line_num], 0
    mov dword [r15 + ctx.index_done], 1
    call indexer_poll_tail
    mov rax, [r15 + ctx.file_size]
    cmp [r15 + ctx.indexed_bytes], rax
    jne .fail_file
    cmp qword [r15 + ctx.total_lines], 6000
    jne .fail_file
    cmp qword [r15 + ctx.cp_count], 80
    jbe .fail_file
    cmp qword [r15 + ctx.chunk_count], 5
    jb .fail_file
    mov rdi, 5999
    call vp_read_phys_line
    test rax, rax
    jz .fail_file
    test rdx, rdx
    jz .fail_file
    call file_close_current
    lea rdi, [t_tail_path_w]
    call sys_delete_file_w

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
    jne .fail_ui

    sub rsp, 16
    mov dword [rsp], TH_BG_MAIN
    mov edi, 0
    mov esi, 0
    lea rdx, [t_tab_str]
    mov ecx, t_tab_len
    mov r8d, 20
    mov r9d, TH_FG_MAIN
    call render_put_text_bg
    add rsp, 16
    cmp edx, 0
    jne .fail_ui

    mov dword [r15 + ctx.has_file], 1
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov qword [r15 + ctx.total_lines], 100
    mov qword [r15 + ctx.cur_line], 0
    mov dword [r15 + ctx.sel_active], 1
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 25
    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_DOWN
    mov dword [ev_buf + ev.extra], 1
    mov dword [ev_buf + ev.x], 78
    mov dword [ev_buf + ev.y], 22
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.top_line], 75
    jb .fail_ui
    cmp dword [r15 + ctx.sel_active], 1
    jne .fail_ui
    cmp qword [r15 + ctx.cur_line], 0
    jne .fail_ui
    cmp dword [r15 + ctx.sb_dragging], 1
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_MOVE
    mov dword [ev_buf + ev.extra], 1
    mov dword [ev_buf + ev.x], 40
    mov dword [ev_buf + ev.y], 3
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.top_line], 0
    jne .fail_ui
    cmp dword [r15 + ctx.sel_active], 1
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_UP
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sb_dragging], 0
    jne .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_MOUSE
    mov dword [ev_buf + ev.code], MOUSE_MOVE
    mov dword [ev_buf + ev.extra], 1
    mov dword [ev_buf + ev.x], 40
    mov dword [ev_buf + ev.y], 22
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.top_line], 0
    jne .fail_ui
    mov dword [r15 + ctx.sel_active], 0

    mov edi, 0x2705
    call render_sanitize_cp
    cmp eax, 0x25A1
    jne .fail_san
    mov edi, 0xFEFF
    call render_sanitize_cp
    cmp eax, ' '
    jne .fail_san
    mov edi, 0x0306
    call render_sanitize_cp
    cmp eax, ' '
    jne .fail_san

    lea rdi, [t_esc_f4]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail_ed

    lea rdi, [t_esc_f4_t]
    mov esi, 5
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 5
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail_ed

    lea rdi, [t_esc_del]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_DELETE
    jne .fail_ed

    call editor_init_empty
    test eax, eax
    jnz .fail_ed
    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call editor_insert_bytes
    test eax, eax
    jnz .fail_ed
    lea rdi, [t_ed_nl]
    mov esi, 1
    call editor_insert_bytes
    test eax, eax
    jnz .fail_ed
    lea rdi, [t_ed_mir]
    mov esi, t_ed_mir_len
    call editor_insert_bytes
    test eax, eax
    jnz .fail_ed
    cmp dword [r15 + ctx.edit_dirty], 1
    jne .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail_ed
    call editor_backspace
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.cur_byte], 4
    jne .fail_ed
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 5
    call editor_delete_fwd
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 1
    jne .fail_ed
    xor edi, edi
    call editor_read_line
    cmp rdx, 9
    jne .fail_ed
    mov rsi, rax
    lea rdi, [t_ed_join]
    mov ecx, 9
    repe cmpsb
    jne .fail_ed
    call editor_undo
    test eax, eax
    jnz .fail_ed
    call editor_undo
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail_ed
    mov edi, 1
    call editor_read_line
    cmp rdx, t_ed_mir_len
    jne .fail_ed
    call editor_free

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_ed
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
    jnz .fail_ed
    call editor_init_from_file
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.orig_crlf], 1
    jne .fail_ed
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    mov edx, SAVE_FLAG_CRLF or SAVE_FLAG_BOM or SAVE_FLAG_STRIP_ANSI
    call editor_save_to_path_u8
    test eax, eax
    jnz .fail_ed
    call editor_free
    call file_close_current
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_ed
    call file_open_current
    test eax, eax
    jnz .fail_ed
    mov edi, 2
    mov esi, 1
    xor edx, edx
    call editor_reinit_after_save
    test eax, eax
    jnz .fail_ed
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail_ed
    call editor_free
    call file_close_current

    lea rdi, [t_ed_dst_w]
    call sys_open_ro_w
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_ed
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
    jne .fail_ed
    lea rsi, [t_ed_rd_buf]
    lea rdi, [t_ed_exp]
    mov ecx, t_ed_exp_len
    repe cmpsb
    jne .fail_ed
    lea rdi, [t_ed_src_w]
    call sys_delete_file_w
    lea rdi, [t_ed_dst_w]
    call sys_delete_file_w

    mov dword [r15 + ctx.has_file], 0
    mov dword [r15 + ctx.edit_mode], 0
    mov dword [r15 + ctx.input_mode], INPUT_NONE
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_F4
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail_ed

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
    jne .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail_ed
    cmp qword [rbx + ed.cur_line], 1
    jne .fail_ed
    cmp qword [rbx + ed.cur_byte], 1
    jne .fail_ed

    mov dword [r15 + ctx.full_redraw], 1
    call ui_draw
    call render_frame
    cmp qword [r15 + ctx.dirty_cells], 0
    je .fail_ed

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], 'S'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_SAVE
    jne .fail_ed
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
    jne .fail_ed
    mov dword [ev_buf + ev.code], KEY_ESC
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail_ed

    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail_ed
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail_ed

    mov dword [ev_buf + ev.code], KEY_F4
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.input_mode], INPUT_CONFIRM_EXIT
    jne .fail_ed
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'd'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 0
    jne .fail_ed
    cmp dword [r15 + ctx.input_mode], INPUT_NONE
    jne .fail_ed

    lea rdi, [t_csi_cr]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_RIGHT
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail_ed

    lea rdi, [t_csi_sl]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_LEFT
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_SHIFT
    jne .fail_ed

    lea rdi, [t_csi_cdel]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_DELETE
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail_ed

    lea rdi, [t_csi_ps]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_PASTE_START
    jne .fail_ed

    lea rdi, [t_csi_pe]
    mov esi, 6
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_PASTE_END
    jne .fail_ed

    lea rdi, [t_key_cbs]
    mov esi, 1
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp dword [ev_buf + ev.code], KEY_BACKSPACE
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail_ed

    call editor_init_empty
    test eax, eax
    jnz .fail_ed
    lea rdi, [t_ed_hello]
    mov esi, t_ed_hello_len
    call editor_insert_bytes
    call editor_undo
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail_ed
    call editor_redo
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 5
    jne .fail_ed
    call editor_dup_line
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 2
    jne .fail_ed
    call editor_delete_line
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_lines], 1
    jne .fail_ed
    call editor_delete_word_left
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail_ed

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
    jne .fail_ed
    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'Z'
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 4
    jne .fail_ed

    mov rbx, [r15 + ctx.edit_ptr]
    mov word [rbx + ed.find_buf], 'lo'
    mov dword [rbx + ed.find_len], 2
    mov edi, 1
    call editor_ui_find_match
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.sel_active], 1
    jne .fail_ed
    cmp qword [rbx + ed.sel_anchor], 2
    jne .fail_ed
    cmp qword [rbx + ed.cur_byte], 4
    jne .fail_ed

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
    jne .fail_ed
    call editor_undo
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 4
    jne .fail_ed
    call editor_free

    lea rdi, [t_ed_src]
    mov esi, t_ed_src_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_ed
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
    mov dword [r15 + ctx.quit], 0
    call file_open_current
    test eax, eax
    jnz .fail_ed
    call editor_init_from_file
    test eax, eax
    jnz .fail_ed
    mov edi, 64
    call editor_line_to_doc_off
    cmp rax, 640
    jne .fail_ed
    mov edi, 128
    call editor_line_to_doc_off
    cmp rax, 1280
    jne .fail_ed
    mov edi, 135
    call editor_line_to_doc_off
    cmp rax, 1350
    jne .fail_ed
    call editor_free
    call file_close_current
    lea rdi, [t_ed_src_w]
    call sys_delete_file_w

    lea rdi, [t_in_crlf]
    mov esi, 2
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 2
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_ENTER
    jne .fail_ed

    lea rdi, [t_in_altx]
    mov esi, 2
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 2
    jne .fail_ed
    cmp dword [ev_buf + ev.type], UI_EVENT_CHAR
    jne .fail_ed
    cmp dword [ev_buf + ev.code], 'x'
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_ALT
    jne .fail_ed

    lea rdi, [t_in_f3_13]
    mov esi, 5
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 5
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail_ed

    call editor_init_empty
    test eax, eax
    jnz .fail_ed
    lea rdi, [t_crlf_2]
    mov esi, t_crlf_2_len
    call editor_insert_bytes
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.cur_line], 1
    mov qword [rbx + ed.cur_byte], 0
    call editor_delete_line
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 3
    jne .fail_ed
    cmp qword [rbx + ed.doc_lines], 1
    jne .fail_ed
    call editor_free

    call editor_init_empty
    test eax, eax
    jnz .fail_ed
    mov rdi, 9000
    call sys_alloc
    test rax, rax
    jz .fail_ed
    mov r12, rax
    mov rdi, r12
    mov ecx, 9000
    mov al, 'X'
    rep stosb
    mov rdi, r12
    mov esi, 9000
    call editor_insert_bytes
    push rax
    mov rdi, r12
    call sys_free
    pop rax
    test eax, eax
    jnz .fail_ed
    xor edi, edi
    call editor_line_span
    cmp rdx, 9000
    jne .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    mov qword [rbx + ed.cur_line], 0
    mov qword [rbx + ed.cur_byte], 0
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_END
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.cur_byte], 9000
    jne .fail_ed
    lea rdi, [t_ed_hello]
    mov esi, 1
    call editor_insert_bytes
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 9001
    jne .fail_ed
    cmp qword [rbx + ed.cur_byte], 9001
    jne .fail_ed
    call editor_backspace
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 9000
    jne .fail_ed
    cmp qword [rbx + ed.cur_byte], 9000
    jne .fail_ed
    call editor_delete_line
    test eax, eax
    jnz .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail_ed
    call editor_free

    call editor_init_empty
    mov rdi, [r15 + ctx.query_buf]
    mov dword [rdi], 'keep'
    mov dword [r15 + ctx.query_len], 4
    mov dword [r15 + ctx.input_mode], INPUT_EDIT_FIND
    mov rdi, [r15 + ctx.input_buf]
    mov word [rdi], 'hi'
    mov dword [r15 + ctx.input_len], 2
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ENTER
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.query_len], 4
    jne .fail_ed
    mov rdi, [r15 + ctx.query_buf]
    cmp dword [rdi], 'keep'
    jne .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.find_len], 2
    jne .fail_ed
    cmp word [rbx + ed.find_buf], 'hi'
    jne .fail_ed
    call editor_free

    call editor_init_empty
    lea rdi, [t_unterm_csi]
    mov esi, t_unterm_csi_len
    call editor_insert_bytes
    lea rdi, [t_ed_dst]
    mov esi, t_ed_dst_len
    mov edx, SAVE_FLAG_STRIP_ANSI
    call editor_save_to_path_u8
    test eax, eax
    jnz .fail_ed
    call editor_free
    lea rdi, [t_ed_dst_w]
    call sys_open_ro_w
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_ed
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_ed_rd_buf]
    mov edx, 64
    xor ecx, ecx
    call sys_pread
    mov r12, rax
    mov rdi, rbx
    call sys_close
    lea rdi, [t_ed_dst_w]
    call sys_delete_file_w
    cmp r12, t_unterm_exp_len
    jne .fail_ed
    lea rsi, [t_ed_rd_buf]
    lea rdi, [t_unterm_exp]
    mov ecx, t_unterm_exp_len
    repe cmpsb
    jne .fail_ed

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
    jz .fail_srch

    lea rdi, [t_sample_q]
    mov esi, t_sample_q_len
    call file_set_path_from_u8
    call file_open_current
    test eax, eax
    jnz .fail_srch
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .mt_idx_done
    mov esi, 5000
    call sys_wait_handle
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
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
    jnz .fail_srch
    mov rdi, [r15 + ctx.srch_thread]
    call sys_close
    mov qword [r15 + ctx.srch_thread], 0
    mov rdi, [r15 + ctx.srch_wake]
    call sys_close
    mov qword [r15 + ctx.srch_wake], 0
    mov dword [r15 + ctx.quit], 0
    mov dword [r15 + ctx.query_len], 0
    mov dword [r15 + ctx.query_active], 0

    lea rdi, [t_in_escf3]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_F3
    jne .fail_ed

    lea rdi, [t_in_escf4]
    mov esi, 4
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 4
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_F4
    jne .fail_ed

    lea rdi, [t_in_rx_cup]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_UP
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_CTRL
    jne .fail_ed

    lea rdi, [t_in_rx_sdn]
    mov esi, 3
    lea rdx, [ev_buf]
    xor ecx, ecx
    call tui_input_parse
    cmp eax, 3
    jne .fail_ed
    cmp dword [ev_buf + ev.code], KEY_DOWN
    jne .fail_ed
    cmp dword [ev_buf + ev.mods], MOD_SHIFT
    jne .fail_ed

    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    xor r8d, r8d
    call query_find_span_scalar
    mov r12, rax
    cmp r12, 37
    jne .fail_simd

    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    xor r8d, r8d
    call find_span_sse2
    cmp rax, r12
    jne .fail_simd

    cmp dword [r15 + ctx.simd_level], 2
    jne .skip_avx_fs
    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    xor r8d, r8d
    call find_span_avx2
    cmp rax, r12
    jne .fail_simd
.skip_avx_fs:
    lea rdi, [t_simd_hay]
    mov rsi, t_simd_hay_len
    lea rdx, [t_simd_ndl]
    mov rcx, t_simd_ndl_len
    mov r8d, 1
    call query_find_span
    cmp rax, -1
    jne .fail_simd

    lea rdi, [t_simd_sym_h]
    mov rsi, t_simd_sym_h_len
    lea rdx, [t_simd_sym_n]
    mov rcx, 2
    xor r8d, r8d
    call find_span_sse2
    cmp rax, -1
    jne .fail_simd

    cmp dword [r15 + ctx.simd_level], 2
    jne .skip_avx_sym
    lea rdi, [t_simd_sym_h]
    mov rsi, t_simd_sym_h_len
    lea rdx, [t_simd_sym_n]
    mov rcx, 2
    xor r8d, r8d
    call find_span_avx2
    cmp rax, -1
    jne .fail_simd
.skip_avx_sym:
    call editor_init_empty
    lea rdi, [t_crlf_2]
    mov esi, t_crlf_2_len
    call editor_insert_bytes
    mov edi, 1
    call editor_line_to_doc_off
    cmp rax, 5
    jne .fail_ed
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.cache_valid], 1
    jne .fail_ed
    cmp qword [rbx + ed.cache_line], 1
    jne .fail_ed
    cmp qword [rbx + ed.cache_off], 5
    jne .fail_ed
    mov edi, 1
    call editor_line_to_doc_off
    cmp rax, 5
    jne .fail_ed
    mov rdi, 0
    lea rsi, [t_ed_hello]
    mov rdx, 2
    call editor_raw_insert
    mov rbx, [r15 + ctx.edit_ptr]
    cmp dword [rbx + ed.cache_valid], 0
    jne .fail_ed
    mov edi, 1
    call editor_line_to_doc_off
    cmp rax, 7
    jne .fail_ed
    call editor_free

    lea rdi, [t_emoji_path]
    mov esi, t_emoji_path_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_file
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_sample_line]
    mov edx, t_sample_line_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close
    lea rdi, [t_emoji_path]
    mov esi, t_emoji_path_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_file
    call file_open_current
    test eax, eax
    jnz .fail_file
    call file_close_current
    lea rdi, [t_emoji_path]
    mov esi, t_emoji_path_len
    call sys_unlink_u8

    lea rdi, [t_insp_test_name]
    mov esi, t_insp_test_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_file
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
    jz .fail_file
    call file_open_current
    test eax, eax
    jnz .fail_file
    mov rdi, [r15 + ctx.idx_thread]
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
    mov qword [r15 + ctx.idx_thread], 0

    mov dword [r15 + ctx.cols], 60
    mov dword [r15 + ctx.rows], 25
    mov dword [r15 + ctx.inspector_open], 1
    mov dword [r15 + ctx.ansi_mode], 0
    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.top_line], 0
    call ui_draw
    cmp dword [r15 + ctx.insp_field_count], 2
    jl .fail_parse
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
    jne .fail_ui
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
    jne .fail_export
    cmp dword [r15 + ctx.input_len], 0
    jne .fail_export

    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ENTER
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.status_msg_len], ui_str_exported_len
    jne .fail_export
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
    jne .fail_ui
    cmp qword [r15 + ctx.cur_byte], 2
    jne .fail_ui

    mov dword [ev_buf + ev.code], 'C'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.quit], 0
    jne .fail_ui
    cmp dword [r15 + ctx.status_msg_len], ui_str_copied_len
    jne .fail_ui

    mov dword [ev_buf + ev.code], KEY_END
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 0
    jne .fail_ui
    cmp qword [r15 + ctx.cur_byte], 10
    jb .fail_ui

    mov dword [ev_buf + ev.code], KEY_HOME
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.cur_byte], 0
    jne .fail_ui

    mov dword [ev_buf + ev.code], KEY_RIGHT
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp qword [r15 + ctx.cur_byte], 3
    jne .fail_ui

    mov dword [ev_buf + ev.code], KEY_F4
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 1
    jne .fail_ed
    mov rax, [r15 + ctx.edit_ptr]
    cmp qword [rax + ed.cur_byte], 3
    jne .fail_ed
    cmp dword [rax + ed.want_col], 3
    jne .fail_ed

    mov dword [ev_buf + ev.code], 'O'
    mov dword [ev_buf + ev.mods], MOD_CTRL
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.edit_mode], 0
    jne .fail_ed
    cmp dword [r15 + ctx.input_mode], INPUT_OPEN
    jne .fail_ed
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
    jne .fail_ui
    mov dword [ev_buf + ev.code], 'h'
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.horiz_off], 0
    jne .fail_ui

    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.lvl_filter], LVL_BIT_ERR
    mov dword [ev_buf + ev.type], UI_EVENT_KEY
    mov dword [ev_buf + ev.code], KEY_ESC
    mov dword [ev_buf + ev.mods], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.lvl_filter], 0
    jne .fail_ui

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
    jne .fail_ui
    mov rax, [r15 + ctx.sel_anchor_byte]
    cmp [r15 + ctx.cur_byte], rax
    jbe .fail_ui

    mov dword [ev_buf + ev.type], UI_EVENT_CHAR
    mov dword [ev_buf + ev.code], 'g'
    mov dword [ev_buf + ev.mods], 0
    mov dword [ev_buf + ev.extra], 0
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp dword [r15 + ctx.sel_active], 0
    jne .fail_ui

    mov dword [r15 + ctx.cols], 60
    mov dword [r15 + ctx.rows], 7
    mov dword [r15 + ctx.inspector_open], 1
    call ui_draw
    mov r8, [r15 + ctx.curr_cells]
    mov eax, 5 * 60 + 59
    shl eax, 4
    cmp dword [r8 + rax + cell.cp], 0x2518
    jne .fail_ui
    mov eax, 5 * 60 + 40
    shl eax, 4
    cmp dword [r8 + rax + cell.cp], 0x2500
    jne .fail_ui
    mov dword [r15 + ctx.inspector_open], 0
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 25

    call file_close_current
    lea rdi, [t_insp_test_name]
    mov esi, t_insp_test_name_len
    call sys_unlink_u8

    lea rdi, [t_sample_name]
    mov esi, t_sample_name_len
    call sys_unlink_u8

    ; 64KB chunk-boundary word-split flag test ("error" at 65533, "warning" at 131068)
    mov rdi, 132000
    call sys_alloc
    test rax, rax
    jz .fail_srch
    mov r12, rax
    xor ecx, ecx
.sm_fill:
    cmp ecx, 131997
    jae .sm_patch
    mov byte [r12 + rcx], 'o'
    mov byte [r12 + rcx + 1], 'k'
    mov byte [r12 + rcx + 2], 10
    add ecx, 3
    jmp .sm_fill
.sm_patch:
    mov byte [r12 + 65532], 10
    mov byte [r12 + 65533], 'e'
    mov byte [r12 + 65534], 'r'
    mov byte [r12 + 65535], 'r'
    mov byte [r12 + 65536], 'o'
    mov byte [r12 + 65537], 'r'
    mov byte [r12 + 65538], 10
    mov byte [r12 + 131067], 10
    mov byte [r12 + 131068], 'w'
    mov byte [r12 + 131069], 'a'
    mov byte [r12 + 131070], 'r'
    mov byte [r12 + 131071], 'n'
    mov byte [r12 + 131072], 'i'
    mov byte [r12 + 131073], 'n'
    mov byte [r12 + 131074], 'g'
    mov byte [r12 + 131075], 10

    lea rdi, [t_seam_name]
    mov esi, t_seam_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, rbx
    mov rsi, r12
    mov edx, 131100
    call sys_write_handle
    mov rdi, rbx
    call sys_close
    mov rdi, r12
    call sys_free

    lea rdi, [t_seam_name]
    mov esi, t_seam_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_srch
    call file_open_current
    test eax, eax
    jnz .fail_srch
.sm_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .sm_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .sm_wait
.sm_ready:
    mov rax, qword [r15 + ctx.flag_arr + va.base]
    test rax, rax
    jz .fail_srch
    test byte [rax + 0], 0x0F
    jz .fail_srch
    test byte [rax + 1], 0xF0
    jz .fail_srch
    mov qword [r15 + ctx.cur_line], 0
    call filter_jump_next_error
    cmp qword [r15 + ctx.cur_line], 1000
    jbe .fail_srch
    mov qword [r15 + ctx.cur_line], 0
    call filter_jump_next_warn
    cmp qword [r15 + ctx.cur_line], 2000
    jbe .fail_srch
    call file_close_current
    lea rdi, [t_seam_name]
    mov esi, t_seam_name_len
    call sys_unlink_u8

    lea rdi, [t_tseam_name]
    mov esi, t_tseam_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_tseam_p1]
    mov edx, 9
    call sys_write_handle

    lea rdi, [t_tseam_name]
    mov esi, t_tseam_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_srch
    call file_open_current
    test eax, eax
    jnz .fail_srch
.tsm_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .tsm_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .tsm_wait
.tsm_ready:
    mov rax, qword [r15 + ctx.flag_arr + va.base]
    test rax, rax
    jz .fail_srch
    test byte [rax + 0], 0x0F
    jnz .fail_srch
    mov rdi, rbx
    lea rsi, [t_tseam_p2]
    mov edx, 3
    call sys_write_handle
    call indexer_poll_tail
    mov rax, qword [r15 + ctx.flag_arr + va.base]
    test byte [rax + 0], 0x0F
    jz .fail_srch
    mov qword [r15 + ctx.cur_line], 0
    call filter_jump_next_error
    cmp qword [r15 + ctx.cur_line], 2
    jne .fail_srch
    mov rdi, rbx
    call sys_close
    call file_close_current
    lea rdi, [t_tseam_name]
    mov esi, t_tseam_name_len
    call sys_unlink_u8

    lea rdi, [t_lflt_name]
    mov esi, t_lflt_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, 70006
    call sys_alloc
    test rax, rax
    jz .fail_srch
    mov r12, rax
    mov rdi, r12
    mov al, 'A'
    mov ecx, 70000
    rep stosb
    lea rsi, [t_lflt_tail]
    mov ecx, 6
    rep movsb
    mov rdi, rbx
    mov rsi, r12
    mov edx, 70006
    call sys_write_handle
    mov rdi, r12
    call sys_free
    mov rdi, rbx
    call sys_close

    lea rdi, [t_lflt_name]
    mov esi, t_lflt_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_srch
    call file_open_current
    test eax, eax
    jnz .fail_srch
.lflt_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .lflt_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .lflt_wait
.lflt_ready:
    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_lflt_q1]
    mov ecx, 5
    rep movsb
    mov dword [r15 + ctx.query_len], 5
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 1
    jne .fail_srch
    xor edi, edi
    call filter_find_match_line
    test rax, rax
    jnz .fail_srch
    xor edi, edi
    call filter_find_nearest_match
    test rax, rax
    jnz .fail_srch

    mov rdi, [r15 + ctx.query_buf]
    lea rsi, [t_lflt_q2]
    mov ecx, 5
    rep movsb
    mov dword [r15 + ctx.query_len], 5
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 1
    jne .fail_srch

    call file_close_current
    lea rdi, [t_lflt_name]
    mov esi, t_lflt_name_len
    call sys_unlink_u8

    lea rdi, [t_led_name]
    mov esi, t_led_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, 9001
    call sys_alloc
    test rax, rax
    jz .fail_srch
    mov r12, rax
    mov rdi, r12
    mov al, 'A'
    mov ecx, 9000
    rep stosb
    mov byte [r12 + 9000], 10
    mov rdi, rbx
    mov rsi, r12
    mov edx, 9001
    call sys_write_handle
    mov rdi, r12
    call sys_free
    mov rdi, rbx
    call sys_close

    lea rdi, [t_led_name]
    mov esi, t_led_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_srch
    call file_open_current
    test eax, eax
    jnz .fail_srch
.led_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .led_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .led_wait
.led_ready:
    call editor_init_from_file
    test eax, eax
    jnz .fail_srch
    xor edi, edi
    call editor_read_line
    cmp rdx, 9000
    jne .fail_srch
    mov rbx, [r15 + ctx.edit_ptr]
    cmp qword [rbx + ed.line_cap], 9001
    jb .fail_srch
    xor edi, edi
    call editor_line_span
    mov qword [rbx + ed.cur_line], 0
    mov [rbx + ed.cur_byte], rdx
    lea rdi, [t_led_ch]
    mov esi, 1
    call editor_insert_bytes
    xor edi, edi
    call editor_read_line
    cmp rdx, 9001
    jne .fail_srch
    cmp byte [rax + 9000], 'X'
    jne .fail_srch
    cmp byte [rax + 8191], 'A'
    jne .fail_srch
    call editor_backspace
    xor edi, edi
    call editor_read_line
    cmp rdx, 9000
    jne .fail_srch
    call editor_free
    call file_close_current
    lea rdi, [t_led_name]
    mov esi, t_led_name_len
    call sys_unlink_u8

    lea rdi, [t_tflt_name]
    mov esi, t_tflt_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, 131072
    call sys_alloc
    test rax, rax
    jz .fail_srch
    mov r12, rax
    mov rdi, r12
    mov al, 'A'
    mov ecx, 131072
    rep stosb
    mov rdi, rbx
    mov rsi, r12
    mov edx, 131072
    call sys_write_handle
    mov rdi, r12
    call sys_free

    lea rdi, [t_tflt_name]
    mov esi, t_tflt_name_len
    call file_set_path_from_u8
    test eax, eax
    jz .fail_srch
    call file_open_current
    test eax, eax
    jnz .fail_srch
.tflt_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .tflt_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .tflt_wait
.tflt_ready:
    mov rdi, [r15 + ctx.query_buf]
    mov byte [rdi], 'A'
    mov dword [r15 + ctx.query_len], 1
    call query_parse
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 1
    jne .fail_srch
    cmp qword [r15 + ctx.search_state], 2
    jne .fail_srch
    mov rdi, rbx
    lea rsi, [t_tflt_p2]
    mov edx, 4
    call sys_write_handle
    call indexer_poll_tail
    mov qword [r15 + ctx.srch_incr_from], 2
    call filter_run_sync
    cmp qword [r15 + ctx.total_matches], 2
    jne .fail_srch
    cmp qword [r15 + ctx.search_state], 3
    jne .fail_srch
    mov rdi, rbx
    call sys_close
    call file_close_current
    lea rdi, [t_tflt_name]
    mov esi, t_tflt_name_len
    call sys_unlink_u8

    call editor_init_empty
    test eax, eax
    jnz .fail_srch
    mov rdi, 4096
    call sys_alloc
    test rax, rax
    jz .fail_srch
    mov r12, rax
    mov rdi, r12
    mov al, 'Z'
    mov ecx, 4096
    rep stosb
    mov rdi, r12
    mov esi, 4096
    call editor_insert_bytes
    mov rdi, r12
    call sys_free
    call editor_undo
    test eax, eax
    jnz .fail_srch
    mov rbx, [r15 + ctx.edit_ptr]
    mov r12, [rbx + ed.undo_data_len]
    cmp r12, 4096
    jne .fail_srch
    mov r13d, 5
.undo_cyc:
    call editor_redo
    test eax, eax
    jnz .fail_srch
    call editor_undo
    test eax, eax
    jnz .fail_srch
    dec r13d
    jnz .undo_cyc
    cmp [rbx + ed.undo_data_len], r12
    jne .fail_srch
    call editor_redo
    test eax, eax
    jnz .fail_srch
    lea rdi, [t_led_ch]
    mov esi, 1
    call editor_insert_bytes
    call editor_undo
    test eax, eax
    jnz .fail_srch
    call editor_undo
    test eax, eax
    jnz .fail_srch
    cmp qword [rbx + ed.doc_bytes], 0
    jne .fail_srch
    call editor_free

    call cli_parse_reset
    lea rdi, [t_cli_f]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_q]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_qry]
    mov esi, t_cli_qry_len
    call cli_parse_arg
    lea rdi, [t_cli_end]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_weird]
    mov esi, t_cli_weird_len
    call cli_parse_arg
    cmp dword [r15 + ctx.cli_tail], 1
    jne .fail_srch
    cmp dword [r15 + ctx.cli_query_set], 1
    jne .fail_srch
    cmp dword [r15 + ctx.cli_action], 0
    jne .fail_srch
    cmp dword [r15 + ctx.query_len], t_cli_qry_len
    jne .fail_srch
    cmp dword [r15 + ctx.file_path_u8_len], t_cli_weird_len
    jne .fail_srch

    call cli_parse_reset
    lea rdi, [t_cli_help]
    mov esi, 6
    call cli_parse_arg
    cmp dword [r15 + ctx.cli_action], 1
    jne .fail_srch
    call cli_parse_reset
    lea rdi, [t_cli_ver]
    mov esi, 9
    call cli_parse_arg
    cmp dword [r15 + ctx.cli_action], 2
    jne .fail_srch

    lea rdi, [t_cli_name]
    mov esi, t_cli_name_len
    call sys_open_create_u8
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_srch
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [t_cli_data]
    mov edx, t_cli_data_len
    call sys_write_handle
    mov rdi, rbx
    call sys_close

    call cli_parse_reset
    lea rdi, [t_cli_tail]
    mov esi, 6
    call cli_parse_arg
    lea rdi, [t_cli_query]
    mov esi, 7
    call cli_parse_arg
    lea rdi, [t_cli_err]
    mov esi, 3
    call cli_parse_arg
    lea rdi, [t_cli_name]
    mov esi, t_cli_name_len
    call cli_parse_arg
    call file_open_current
    test eax, eax
    jnz .fail_srch
    call cli_apply_options
.cli_wait:
    cmp dword [r15 + ctx.index_done], 0
    jne .cli_ready
    mov edi, 5
    call sys_sleep_ms
    jmp .cli_wait
.cli_ready:
    call filter_run_sync
    cmp dword [r15 + ctx.tail_active], 1
    jne .fail_srch
    cmp dword [r15 + ctx.pending_jump], 0
    jne .fail_srch
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .fail_srch
    cmp dword [r15 + ctx.query_active], 1
    jne .fail_srch
    cmp qword [r15 + ctx.total_matches], 1
    jne .fail_srch
    mov dword [r15 + ctx.cli_tail], 0
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.pending_jump], 0
    mov dword [r15 + ctx.view_mode], MODE_ALL
    call cli_apply_options
    cmp dword [r15 + ctx.pending_jump], 1
    jne .fail_srch
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .fail_srch
    call cli_parse_reset
    lea rdi, [t_cli_q]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_ws]
    mov esi, 3
    call cli_parse_arg
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.pending_jump], 0
    call cli_apply_options
    cmp dword [r15 + ctx.view_mode], MODE_ALL
    jne .fail_srch
    cmp dword [r15 + ctx.query_active], 0
    jne .fail_srch
    cmp dword [r15 + ctx.pending_jump], 0
    jne .fail_srch
    call cli_parse_reset
    lea rdi, [t_cli_q]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_err]
    mov esi, 3
    call cli_parse_arg
    lea rdi, [t_cli_q]
    mov esi, 2
    call cli_parse_arg
    lea rdi, [t_cli_ws]
    xor esi, esi
    call cli_parse_arg
    cmp dword [r15 + ctx.cli_query_set], 0
    jne .fail_srch
    call file_close_current
    lea rdi, [t_cli_name]
    mov esi, t_cli_name_len
    call sys_unlink_u8
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.query_active], 0
    mov dword [r15 + ctx.pending_jump], 0

    mov dword [r15 + ctx.is_pipe], 0
    lea rdi, [t_syn_fn_json]
    mov esi, t_syn_fn_json_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_JSON
    jne .fail_parse

    lea rdi, [t_syn_fn_yml]
    mov esi, t_syn_fn_yml_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_YAML
    jne .fail_parse

    lea rdi, [t_syn_fn_toml]
    mov esi, t_syn_fn_toml_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_INI
    jne .fail_parse

    lea rdi, [t_syn_fn_svc]
    mov esi, t_syn_fn_svc_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_INI
    jne .fail_parse

    lea rdi, [t_syn_fn_xml]
    mov esi, t_syn_fn_xml_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_XML
    jne .fail_parse

    lea rdi, [t_syn_fn_log]
    mov esi, t_syn_fn_log_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_AUTO
    jne .fail_parse

    mov dword [r15 + ctx.is_pipe], 1
    lea rdi, [t_syn_fn_json]
    mov esi, t_syn_fn_json_len
    call file_set_path_from_u8
    call syntax_detect_file
    cmp dword [r15 + ctx.file_syntax], SYN_AUTO
    jne .fail_parse
    mov dword [r15 + ctx.is_pipe], 0

    lea rdi, [t_syn_json]
    mov esi, t_syn_json_len
    mov edx, SYN_JSON
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 2], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 4], SYN_C_PUNCT
    jne .fail_parse
    cmp byte [t_syn_out + 6], SYN_C_STR
    jne .fail_parse
    cmp byte [t_syn_out + 14], SYN_C_NUM
    jne .fail_parse
    cmp byte [t_syn_out + 22], SYN_C_BOOL
    jne .fail_parse

    lea rdi, [t_syn_yaml]
    mov esi, t_syn_yaml_len
    mov edx, SYN_YAML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 0], SYN_C_PUNCT
    jne .fail_parse
    cmp byte [t_syn_out + 2], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 8], SYN_C_NUM
    jne .fail_parse
    cmp byte [t_syn_out + 21], SYN_C_MUTED
    jne .fail_parse

    lea rdi, [t_syn_ini_s]
    mov esi, t_syn_ini_s_len
    mov edx, SYN_INI
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 1], SYN_C_NUM
    jne .fail_parse

    lea rdi, [t_syn_ini_kv]
    mov esi, t_syn_ini_kv_len
    mov edx, SYN_INI
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 0], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 5], SYN_C_PUNCT
    jne .fail_parse
    cmp byte [t_syn_out + 7], SYN_C_NUM
    jne .fail_parse

    lea rdi, [t_syn_xml]
    mov esi, t_syn_xml_len
    mov edx, SYN_XML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 1], SYN_C_BOOL
    jne .fail_parse
    cmp byte [t_syn_out + 6], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 10], SYN_C_STR
    jne .fail_parse
    cmp byte [t_syn_out + 13], SYN_C_MUTED
    jne .fail_parse

    lea rdi, [t_syn_jctl]
    mov esi, t_syn_jctl_len
    mov edx, SYN_AUTO
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 0], SYN_C_MUTED
    jne .fail_parse
    cmp byte [t_syn_out + 20], SYN_C_INFO
    jne .fail_parse
    cmp byte [t_syn_out + 25], SYN_C_NUM
    jne .fail_parse
    cmp byte [t_syn_out + 39], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 44], SYN_C_STR
    jne .fail_parse

    lea rdi, [t_syn_jctl_j]
    mov esi, t_syn_jctl_j_len
    mov edx, SYN_AUTO
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 20], SYN_C_INFO
    jne .fail_parse
    cmp byte [t_syn_out + 30], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 39], SYN_C_ERR
    jne .fail_parse
    cmp byte [t_syn_out + 49], SYN_C_NUM
    jne .fail_parse

    lea rdi, [t_syn_auto_json]
    mov esi, t_syn_auto_json_len
    mov edx, SYN_AUTO
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 2], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 11], SYN_C_ERR
    jne .fail_parse
    cmp byte [t_syn_out + 21], SYN_C_NUM
    jne .fail_parse

    lea rdi, [t_syn_auto_err]
    mov esi, t_syn_auto_err_len
    mov edx, SYN_AUTO
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 20], SYN_C_ERR
    jne .fail_parse

    lea rdi, [t_syn_auto_bjson]
    mov esi, t_syn_auto_bjson_len
    mov edx, SYN_AUTO
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 20], SYN_C_PUNCT
    jne .fail_parse
    cmp byte [t_syn_out + 22], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 30], SYN_C_ERR
    jne .fail_parse

    lea rdi, [t_syn_json]
    mov esi, t_syn_json_len
    mov edx, SYN_JSON
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 25
    sub rsp, 32
    mov dword [rsp], TH_BG_MAIN
    lea rax, [t_syn_out]
    mov [rsp + 8], rax
    mov dword [rsp + 16], t_syn_json_len
    mov qword [rsp + 24], 2
    xor edi, edi
    xor esi, esi
    lea rdx, [t_syn_json + 2]
    mov ecx, t_syn_json_len - 2
    mov r8d, 40
    mov r9d, TH_FG_MAIN
    call render_put_text_syntax
    add rsp, 32
    mov rax, [r15 + ctx.curr_cells]
    cmp dword [rax + 0 * sizeof.Cell + cell.fg], TH_JSON_KEY
    jne .fail_parse
    cmp dword [rax + 12 * sizeof.Cell + cell.fg], TH_JSON_NUM
    jne .fail_parse
    cmp dword [rax + 20 * sizeof.Cell + cell.fg], TH_JSON_BOOL
    jne .fail_parse

    lea rdi, [t_syn_fn_json]
    mov esi, 1
    lea rdx, [t_syn_fn_json]
    mov ecx, 2
    xor r8d, r8d
    call find_span_sse2
    cmp rax, -1
    jne .fail_simd
    lea rdi, [t_syn_fn_json]
    mov esi, 1
    lea rdx, [t_syn_fn_json]
    xor ecx, ecx
    xor r8d, r8d
    call find_span_sse2
    cmp rax, -1
    jne .fail_simd
    cmp dword [r15 + ctx.simd_level], 2
    jne .simd_grd_done
    lea rdi, [t_syn_fn_json]
    mov esi, 1
    lea rdx, [t_syn_fn_json]
    mov ecx, 2
    xor r8d, r8d
    call find_span_avx2
    cmp rax, -1
    jne .fail_simd
    lea rdi, [t_syn_fn_json]
    mov esi, 1
    lea rdx, [t_syn_fn_json]
    xor ecx, ecx
    xor r8d, r8d
    call find_span_avx2
    cmp rax, -1
    jne .fail_simd
.simd_grd_done:

    lea rdi, [t_syn_yml_qsp]
    mov esi, t_syn_yml_qsp_len
    mov edx, SYN_YAML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 1], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 6], SYN_C_PUNCT
    jne .fail_parse

    lea rdi, [t_syn_yml_sq]
    mov esi, t_syn_yml_sq_len
    mov edx, SYN_YAML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 4], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 7], SYN_C_PUNCT
    jne .fail_parse

    lea rdi, [t_syn_yml_url]
    mov esi, t_syn_yml_url_len
    mov edx, SYN_YAML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 0], SYN_C_KEY
    jne .fail_parse
    cmp byte [t_syn_out + 3], SYN_C_PUNCT
    jne .fail_parse
    cmp byte [t_syn_out + 10], SYN_C_DEF
    jne .fail_parse

    lea rdi, [t_syn_yml_flt]
    mov esi, t_syn_yml_flt_len
    mov edx, SYN_YAML
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 8], SYN_C_NUM
    jne .fail_parse
    cmp byte [t_syn_out + 10], SYN_C_NUM
    jne .fail_parse

    lea rdi, [t_syn_jsonc]
    mov esi, t_syn_jsonc_len
    mov edx, SYN_JSON
    lea rcx, [t_syn_out]
    mov r8d, 256
    call syntax_classify_line
    cmp eax, 1
    jne .fail_parse
    cmp byte [t_syn_out + 3], SYN_C_MUTED
    jne .fail_parse
    cmp byte [t_syn_out + 11], SYN_C_NUM
    jne .fail_parse

    call render_free
    lea rdi, [msg_pass]
    mov esi, msg_pass_len
    call sys_write_stdout
    xor edi, edi
    call sys_exit

.fail_init:
    lea rbx, [msg_f_init]
    mov rdi, msg_f_init_len
    jmp fail_test
.fail_san:
    lea rbx, [msg_f_san]
    mov rdi, msg_f_san_len
    jmp fail_test
.fail_tab:
    lea rbx, [msg_f_tab]
    mov rdi, msg_f_tab_len
    jmp fail_test
.fail_utf8:
    lea rbx, [msg_f_utf8]
    mov rdi, msg_f_utf8_len
    jmp fail_test
.fail_diff:
    lea rbx, [msg_f_diff]
    mov rdi, msg_f_diff_len
    jmp fail_test
.fail_simd:
    lea rbx, [msg_f_simd]
    mov rdi, msg_f_simd_len
    jmp fail_test
.fail_vmem:
    lea rbx, [msg_f_vmem]
    mov rdi, msg_f_vmem_len
    jmp fail_test
.fail_ui:
    lea rbx, [msg_f_ui]
    mov rdi, msg_f_ui_len
    jmp fail_test
.fail_file:
    lea rbx, [msg_f_file]
    mov rdi, msg_f_file_len
    jmp fail_test
.fail_srch:
    lea rbx, [msg_f_srch]
    mov rdi, msg_f_srch_len
    jmp fail_test
.fail_parse:
    lea rbx, [msg_f_parse]
    mov rdi, msg_f_parse_len
    jmp fail_test
.fail_export:
    lea rbx, [msg_f_exp]
    mov rdi, msg_f_exp_len
    jmp fail_test
.fail_ed:
    lea rbx, [msg_f_ed]
    mov rdi, msg_f_ed_len
    jmp fail_test

section '.data' data readable writeable
t_tab_str   db 'A', 9, 'B'
t_tab_len   = $ - t_tab_str
t_utf8_str  db 0xD0, 0x9F, 0xD1, 0x80
t_utf8_len  = $ - t_utf8_str

t_syn_out       rb 256
t_syn_fn_json   db 'app.json'
t_syn_fn_json_len = $ - t_syn_fn_json
t_syn_fn_yml    db 'config.yml'
t_syn_fn_yml_len = $ - t_syn_fn_yml
t_syn_fn_toml   db 'cargo.toml'
t_syn_fn_toml_len = $ - t_syn_fn_toml
t_syn_fn_svc    db 'nginx.service'
t_syn_fn_svc_len = $ - t_syn_fn_svc
t_syn_fn_xml    db 'proj.xml'
t_syn_fn_xml_len = $ - t_syn_fn_xml
t_syn_fn_log    db 'app.log'
t_syn_fn_log_len = $ - t_syn_fn_log
t_syn_json      db '{"k":"v","n":42,"ok":true}'
t_syn_json_len  = $ - t_syn_json
t_syn_yaml      db '- type: !type:Entity # note'
t_syn_yaml_len  = $ - t_syn_yaml
t_syn_ini_s     db '[server]'
t_syn_ini_s_len = $ - t_syn_ini_s
t_syn_ini_kv    db 'port = 8080'
t_syn_ini_kv_len = $ - t_syn_ini_kv
t_syn_xml       db '<item id="1"><!-- c -->'
t_syn_xml_len   = $ - t_syn_xml
t_syn_jctl      db 'Jan 02 04:09:12 box sshd[1234]: failed user=root'
t_syn_jctl_len  = $ - t_syn_jctl
t_syn_jctl_j    db 'Jan 02 04:09:12 box app[9]: {"level":"error","n":7}'
t_syn_jctl_j_len = $ - t_syn_jctl_j
t_syn_auto_json db '{"level":"error","n":42}'
t_syn_auto_json_len = $ - t_syn_auto_json
t_syn_auto_err  db 'Jan 02 04:09:12 box ERROR disk full'
t_syn_auto_err_len = $ - t_syn_auto_err
t_syn_auto_bjson db 'Jan 02 04:09:12 box {"level":"error"}'
t_syn_auto_bjson_len = $ - t_syn_auto_bjson
t_syn_yml_qsp   db '"key" : value'
t_syn_yml_qsp_len = $ - t_syn_yml_qsp
t_syn_yml_sq    db "'it''s': value"
t_syn_yml_sq_len = $ - t_syn_yml_sq
t_syn_yml_url   db 'url: https://example.com'
t_syn_yml_url_len = $ - t_syn_yml_url
t_syn_yml_flt   db 'offset: -.5'
t_syn_yml_flt_len = $ - t_syn_yml_flt
t_syn_jsonc     db '/* true */ 1'
t_syn_jsonc_len = $ - t_syn_jsonc
msg_pass    db 'PASS: logray tests ok', 10
msg_pass_len = $ - msg_pass
msg_f_exp   db 'FAIL: export/tab/recent', 10
msg_f_exp_len = $ - msg_f_exp
t_exp_path  db 'build\test_export.tmp'
t_exp_path_len = $ - t_exp_path
t_insp_test_name db 'build\test_insp.tmp'
t_insp_test_name_len = $ - t_insp_test_name
t_insp_test_line db 27,'[31m{"level":"error","msg":"',0xF0,0x9F,0x94,0xA5,' long wrapped inspector preview line for border test","code":500}',27,'[0m',10
t_insp_test_line_len = $ - t_insp_test_line
align 2
t_exp_path_w du 'b','u','i','l','d','\','t','e','s','t','_','e','x','p','o','r','t','.','t','m','p',0
t_tail_path db 'build\test_tail.tmp'
t_tail_path_len = $ - t_tail_path
align 2
t_tail_path_w du 'b','u','i','l','d','\','t','e','s','t','_','t','a','i','l','.','t','m','p',0
t_tail_line db '2026-12-23T21:00:00Z INFO sshd[123]: tail line check ok abcdef', 10
t_tail_line_len = $ - t_tail_line
t_tab_in    db 'sam'
t_tab_in_len = $ - t_tab_in
t_rec_a     db 'a.log'
t_rec_a_len = $ - t_rec_a
t_rec_b     db 'b.log'
t_rec_b_len = $ - t_rec_b
msg_f_parse db 'FAIL: parsers/sniff', 10
msg_f_parse_len = $ - msg_f_parse
t_json_line db '{"level":"error","svc":"auth","status":401}'
t_json_line_len = $ - t_json_line
t_logfmt_line db 'ts=12:00 lvl=warn svc=db msg="slow query"'
t_logfmt_line_len = $ - t_logfmt_line
t_query_kv  db 'svc=auth'
t_query_kv_len = $ - t_query_kv
t_query_dash db '-'
t_gz_hdr    db 0x1F, 0x8B, 0x08, 0x00
t_u16_hdr   db 0xFF, 0xFE, 'a', 0
t_ansi_in   db 27, '[31mERROR', 27, '[0m ok'
t_ansi_in_len = $ - t_ansi_in
t_osc_in    db 27, ']8;;https://x', 7, 'ok', 27, ']8;;', 7
t_osc_in_len = $ - t_osc_in
t_json_nest db '{"meta":{"note":"a}b"},"level":"error"}'
t_json_nest_len = $ - t_json_nest
t_ansi_out  rb 64
t_prio_line db '{"info":"ok","level":"error"}'
t_prio_line_len = $ - t_prio_line
t_lvl_mixed_err db 'Error: connection dropped'
t_lvl_mixed_err_len = $ - t_lvl_mixed_err
t_lvl_mixed_wrn db 'Warn: slow response'
t_lvl_mixed_wrn_len = $ - t_lvl_mixed_wrn
t_lvl_false db 'terror information debut'
t_lvl_false_len = $ - t_lvl_false
t_lvl_err_num db 'error123'
t_lvl_err_num_len = $ - t_lvl_err_num
t_lvl_warning db 'WARNING: disk'
t_lvl_warning_len = $ - t_lvl_warning
t_flags_long     db '0123456789abcd ERROR 012345678 WARNING myerror warned FATAL 0123456789abcdef WARN end'
t_flags_long_len = $ - t_flags_long
t_bin_hdr   db 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 'a', 'b'
t_ps_path   db "& 'sample.log'"
t_ps_path_len = $ - t_ps_path
t_q_quoted  db 'msg="slow query"'
t_q_quoted_len = $ - t_q_quoted
t_q_unbal   db '/static/app.js" status=3'
t_q_unbal_len = $ - t_q_unbal
t_http_line db '2026-12-23T18:00:10.001Z INFO  svc=http msg="GET /static/app.js" status=304 bytes=0'
t_http_line_len = $ - t_http_line
t_ru_tab    db 0xD1,0x85,0xD1,0x83,0xD0,0xB9,9
t_ru_tab_len = $ - t_ru_tab
t_esc_bare  db 27
t_esc_up    db 27,'[A'
t_esc_f3    db 27,'OR'
t_esc_sf3   db 27,'[1;2R'
t_ctrl_q    db 0x11
t_char_q    db 'q'
t_sgr_lmb   db 27,'[<0;5;3M'
t_sgr_rmb   db 27,'[<2;5;3M'
t_sgr_whl   db 27,'[<65;5;3M'
msg_f_file  db 'FAIL: file_io/indexer', 10
msg_f_file_len = $ - msg_f_file
msg_f_srch  db 'FAIL: query/filter', 10
msg_f_srch_len = $ - msg_f_srch
t_query_err db 'ERROR'
t_query_err_len = $ - t_query_err
t_sample_q  db '"sample.log"'
t_sample_q_len = $ - t_sample_q
msg_f_init  db 'FAIL: render_init', 10
msg_f_init_len = $ - msg_f_init
msg_f_san   db 'FAIL: sanitize', 10
msg_f_san_len = $ - msg_f_san
msg_f_tab   db 'FAIL: tab expansion', 10
msg_f_tab_len = $ - msg_f_tab
msg_f_utf8  db 'FAIL: utf8 decode', 10
msg_f_utf8_len = $ - msg_f_utf8
msg_f_diff  db 'FAIL: diff render', 10
msg_f_diff_len = $ - msg_f_diff
msg_f_simd  db 'FAIL: simd parity', 10
msg_f_simd_len = $ - msg_f_simd
msg_f_vmem  db 'FAIL: vmem/bsearch', 10
msg_f_vmem_len = $ - msg_f_vmem
msg_f_ui    db 'FAIL: ui_state', 10
msg_f_ui_len = $ - msg_f_ui
msg_f_ed    db 'FAIL: editor', 10
msg_f_ed_len = $ - msg_f_ed
t_esc_f4    db 27,'OS'
t_esc_f4_t  db 27,'[14~'
t_esc_del   db 27,'[3~'
t_ed_hello  db 'hello'
t_ed_hello_len = $ - t_ed_hello
t_ed_nl     db 10
t_ed_mir    db 0xD0,0xBC,0xD0,0xB8,0xD1,0x80
t_ed_mir_len = $ - t_ed_mir
t_ed_join   db 'hello',0xD0,0xBC,0xD0,0xB8
t_ed_src    db 'build\test_ed_src.tmp'
t_ed_src_len = $ - t_ed_src
t_ed_dst    db 'build\test_ed_dst.tmp'
t_ed_dst_len = $ - t_ed_dst
align 2
t_ed_src_w  du 'b','u','i','l','d','\','t','e','s','t','_','e','d','_','s','r','c','.','t','m','p',0
t_ed_dst_w  du 'b','u','i','l','d','\','t','e','s','t','_','e','d','_','d','s','t','.','t','m','p',0
t_ed_src_data db 27,'[31mERR',27,'[0m',13,10,'ok',13,10
t_ed_src_data_len = $ - t_ed_src_data
t_ed_exp    db 0xEF,0xBB,0xBF,'ERR',13,10,'ok',13,10
t_ed_exp_len = $ - t_ed_exp
t_ed_rd_buf rb 64
t_csi_cr    db 27,'[1;5C'
t_csi_sl    db 27,'[1;2D'
t_csi_cdel  db 27,'[3;5~'
t_csi_ps    db 27,'[200~'
t_csi_pe    db 27,'[201~'
t_csi_c     db 27,'[C'
t_sgr_comb  db ';48;2;'
t_decstbm   db 27,'[4;22r'
t_key_cbs   db 8
t_cp_line   db '012345678', 10
t_in_crlf   db 13, 10
t_in_altx   db 27, 'x'
t_in_f3_13  db 27, '[13~'
t_crlf_2    db 'aaa', 13, 10, 'bbb'
t_crlf_2_len = $ - t_crlf_2
t_unterm_csi db 27, '[31', 10, 'next'
t_unterm_csi_len = $ - t_unterm_csi
t_unterm_exp db 10, 'next'
t_unterm_exp_len = $ - t_unterm_exp
t_in_escf3   db 27, '[[C'
t_in_escf4   db 27, '[[D'
t_in_rx_cup  db 27, 'Oa'
t_in_rx_sdn  db 27, '[b'
t_simd_hay   db '0123456789abcdef0123456789abcdef01234HeLLo_WoRLd_end_tail_padding_1234567890'
t_simd_hay_len = $ - t_simd_hay
t_simd_ndl   db 'hello_world'
t_simd_ndl_len = $ - t_simd_ndl
t_simd_sym_h db '....................................[[....................................'
t_simd_sym_h_len = $ - t_simd_sym_h
t_simd_sym_n db '{{'
t_sample_name db 'sample.log'
t_sample_name_len = $ - t_sample_name
t_seam_name   db 'test_seam_64k.log'
t_seam_name_len = $ - t_seam_name
t_tseam_name  db 'test_tail_seam.log'
t_tseam_name_len = $ - t_tseam_name
t_tseam_p1    db 'ok',10,'ok',10,'err'
t_tseam_p2    db 'or',10
t_lflt_name   db 'test_long_flt.log'
t_lflt_name_len = $ - t_lflt_name
t_lflt_tail   db 'ERROR',10
t_lflt_q1     db 'ERROR'
t_lflt_q2     db '-NOPE'
t_led_name    db 'test_long_ed.log'
t_led_name_len = $ - t_led_name
t_led_ch      db 'X'
t_tflt_name   db 'test_tflt.log'
t_tflt_name_len = $ - t_tflt_name
t_tflt_p2     db 'x',10,'A',10
t_cli_f       db '-f'
t_cli_q       db '-q'
t_cli_end     db '--'
t_cli_tail    db '--tail'
t_cli_query   db '--query'
t_cli_help    db '--help'
t_cli_ver     db '--version'
t_cli_err     db 'ERR'
t_cli_ws      db '   '
t_cli_qry     db '"foo bar" -nope'
t_cli_qry_len = $ - t_cli_qry
t_cli_weird   db '-weird.log'
t_cli_weird_len = $ - t_cli_weird
t_cli_name    db 'test_cli.log'
t_cli_name_len = $ - t_cli_name
t_cli_data    db 'ok',10,'ERR boom',10
t_cli_data_len = $ - t_cli_data
t_sample_line db '2026-01-01T00:00:00Z ERROR svc=auth msg="login failed"', 10
t_sample_line_len = $ - t_sample_line
t_emoji_path db 'build\Reserve Station - ',0xD0,0xB0,0xD0,0xB4,0xD0,0xBC,0xD0,0xB8,0xD0,0xBD,'-',0xD0,0xB7,0xD0,0xBE,0xD0,0xBD,0xD0,0xB0,' - ',0xF0,0x9F,0x92,0xAC,0xE2,0x94,0x82,0xD0,0xB1,0xD0,0xB5,0xD1,0x81,0xD0,0xB5,0xD0,0xB4,0xD0,0xBA,0xD0,0xB0,' [1291325264751628392].txt'
t_emoji_path_len = $ - t_emoji_path

align 16
fn_scan_newlines dq 0
fn_find_span     dq 0
fn_scan_flags    dq 0
align 16
app_ctx   rb sizeof.AppCtx
align 16
ev_buf    rb sizeof.UiEvent
align 32
simd_buf  rb 65537 + 64
align 16
nl_scalar rd 64
nl_sse2   rd 64
nl_avx2   rd 64
cap_len   dq 0
cap_buf   rb 262144

include 'platform/win64/imports_win64.inc'
