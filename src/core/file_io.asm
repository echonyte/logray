CP_RESERVE_BYTES   = 536870912
FLAG_RESERVE_BYTES = 67108864

file_sniff_header:
    mov dword [r15 + ctx.file_warning], WARN_NONE
    mov qword [r15 + ctx.data_start_offset], 0
    cmp rsi, 2
    jb .done
    cmp byte [rdi], 0x1F
    jne .chk_zstd
    cmp byte [rdi + 1], 0x8B
    je .arch
.chk_zstd:
    cmp rsi, 4
    jb .chk_bom
    cmp byte [rdi], 0x28
    jne .chk_zip
    cmp byte [rdi + 1], 0xB5
    jne .chk_zip
    cmp byte [rdi + 2], 0x2F
    jne .chk_zip
    cmp byte [rdi + 3], 0xFD
    je .arch
.chk_zip:
    cmp byte [rdi], 0x50
    jne .chk_bom
    cmp byte [rdi + 1], 0x4B
    jne .chk_bom
    cmp byte [rdi + 2], 0x03
    jne .chk_bom
    cmp byte [rdi + 3], 0x04
    je .arch
.chk_bom:
    cmp byte [rdi], 0xFF
    jne .chk_be
    cmp byte [rdi + 1], 0xFE
    je .utf16
.chk_be:
    cmp byte [rdi], 0xFE
    jne .chk_utf8_bom
    cmp byte [rdi + 1], 0xFF
    je .utf16
.chk_utf8_bom:
    cmp rsi, 3
    jb .scan_bin
    cmp byte [rdi], 0xEF
    jne .scan_bin
    cmp byte [rdi + 1], 0xBB
    jne .scan_bin
    cmp byte [rdi + 2], 0xBF
    jne .scan_bin
    mov qword [r15 + ctx.data_start_offset], 3
.scan_bin:
    xor ecx, ecx
    xor r8d, r8d
    xor r9d, r9d
.b_loop:
    cmp rcx, rsi
    jae .b_eval
    movzx eax, byte [rdi + rcx]
    test al, al
    jnz .not_nul
    inc r8d
    jmp .b_next
.not_nul:
    cmp al, 0x20
    jae .b_next
    cmp al, 9
    je .b_next
    cmp al, 10
    je .b_next
    cmp al, 13
    je .b_next
    cmp al, 27
    je .b_next
    inc r9d
.b_next:
    inc rcx
    jmp .b_loop
.b_eval:
    mov rax, r9
    imul rax, 10
    cmp rax, rsi
    ja .bin
    mov rax, r8
    imul rax, 4
    cmp rax, rsi
    ja .utf16
    lea rax, [r8 + r9]
    imul rax, 10
    cmp rax, rsi
    ja .bin
.done:
    ret
.arch:
    mov dword [r15 + ctx.file_warning], WARN_ARCHIVE
    ret
.utf16:
    mov dword [r15 + ctx.file_warning], WARN_UTF16
    ret
.bin:
    mov dword [r15 + ctx.file_warning], WARN_BINARY
    ret

file_open_current:
    call file_try_open_resolved
    cmp rax, INVALID_HANDLE_VALUE
    je .fail
    mov [r15 + ctx.file_handle_ui], rax

    call sys_open_cur_ro
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_close_ui
    mov [r15 + ctx.file_handle_idx], rax

    call sys_open_cur_ro
    cmp rax, INVALID_HANDLE_VALUE
    je .fail_close_both
    mov [r15 + ctx.file_handle_srch], rax

    mov rdi, [r15 + ctx.file_handle_ui]
    call sys_file_size
    cmp rax, -1
    je .fail_close_both
    mov [r15 + ctx.file_size], rax

    mov qword [r15 + ctx.data_start_offset], 0
    mov dword [r15 + ctx.file_warning], WARN_NONE
    mov dword [r15 + ctx.warn_dismissed], 0
    mov dword [r15 + ctx.tail_paused], 0
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rdx, 4096
    xor ecx, ecx
    call sys_pread
    cmp rax, 0
    jle .init_arrs
    mov rdi, [r15 + ctx.ui_read_buf]
    mov rsi, rax
    call file_sniff_header

.init_arrs:
    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, CP_RESERVE_BYTES
    call vmem_arr_init
    test eax, eax
    jnz .fail_close_both

    lea rdi, [r15 + ctx.flag_arr]
    mov rsi, FLAG_RESERVE_BYTES
    call vmem_arr_init
    test eax, eax
    jnz .fail_free_cp

    lea rdi, [r15 + ctx.match_prefix_arr]
    mov rsi, MATCH_PREFIX_RESERVE
    call vmem_arr_init
    test eax, eax
    jnz .fail_free_flag

    mov qword [r15 + ctx.indexed_bytes], 0
    mov qword [r15 + ctx.total_lines], 0
    mov qword [r15 + ctx.cp_count], 0
    mov qword [r15 + ctx.chunk_count], 0
    mov qword [r15 + ctx.top_line], 0
    mov qword [r15 + ctx.cur_line], 0
    mov qword [r15 + ctx.cur_byte], 0
    mov qword [r15 + ctx.sel_anchor_line], 0
    mov qword [r15 + ctx.sel_anchor_byte], 0
    mov dword [r15 + ctx.want_col], 0
    mov dword [r15 + ctx.sel_active], 0
    mov dword [r15 + ctx.text_dragging], 0
    mov qword [r15 + ctx.filter_top], 0
    mov qword [r15 + ctx.filter_cur], 0
    mov qword [r15 + ctx.search_state], 0
    mov qword [r15 + ctx.total_matches], 0
    mov dword [r15 + ctx.horiz_off], 0
    mov qword [r15 + ctx.index_ms], 0
    mov dword [r15 + ctx.index_done], 0
    mov dword [r15 + ctx.has_file], 1
    mov dword [r15 + ctx.full_redraw], 1

    lea rdi, [indexer_thread_entry]
    mov rsi, r15
    call sys_create_thread
    test rax, rax
    jz .fail_free_mp
    mov [r15 + ctx.idx_thread], rax
    call syntax_detect_file
    xor eax, eax
    ret

.fail_free_mp:
    mov dword [r15 + ctx.has_file], 0
    lea rdi, [r15 + ctx.match_prefix_arr]
    call vmem_arr_free
.fail_free_flag:
    lea rdi, [r15 + ctx.flag_arr]
    call vmem_arr_free
.fail_free_cp:
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_free
.fail_close_both:
    mov rdi, [r15 + ctx.file_handle_srch]
    test rdi, rdi
    jz .fcb_idx
    call sys_close
    mov qword [r15 + ctx.file_handle_srch], 0
.fcb_idx:
    mov rdi, [r15 + ctx.file_handle_idx]
    call sys_close
    mov qword [r15 + ctx.file_handle_idx], 0
.fail_close_ui:
    mov rdi, [r15 + ctx.file_handle_ui]
    call sys_close
    mov qword [r15 + ctx.file_handle_ui], 0
.fail:
    mov eax, -1
    ret

cli_check_flags:
    mov eax, [r15 + ctx.cli_action]
    cmp eax, 1
    je .show_help
    cmp eax, 2
    je .show_ver
    xor eax, eax
    ret
.show_ver:
    lea rdi, [cli_str_ver]
    mov esi, cli_str_ver_len
    call sys_write_stdout
    mov eax, 1
    ret
.show_help:
    lea rdi, [cli_str_help]
    mov esi, cli_str_help_len
    call sys_write_stdout
    mov eax, 1
    ret

cli_parse_reset:
    mov dword [r15 + ctx.cli_action], 0
    mov dword [r15 + ctx.cli_tail], 0
    mov dword [r15 + ctx.cli_query_set], 0
    mov dword [r15 + ctx.cli_wait_query], 0
    mov dword [r15 + ctx.cli_end_opts], 0
    mov dword [r15 + ctx.cli_tail_pending], 0
    mov dword [r15 + ctx.file_path_u8_len], 0
    mov dword [r15 + ctx.query_len], 0
    ret

cli_parse_arg:
    push rbx
    push r12
    mov rbx, rdi
    mov r12d, esi
    cmp dword [r15 + ctx.cli_wait_query], 0
    jne .query
    cmp dword [r15 + ctx.cli_end_opts], 0
    jne .pos_arg

    lea rdx, [cli_flg_end]
    mov ecx, cli_flg_end_len
    call .eq
    test eax, eax
    jnz .end_opts
    lea rdx, [cli_flg_help]
    mov ecx, cli_flg_help_len
    call .eq
    test eax, eax
    jnz .help
    lea rdx, [cli_flg_h]
    mov ecx, cli_flg_h_len
    call .eq
    test eax, eax
    jnz .help
    lea rdx, [cli_flg_ver]
    mov ecx, cli_flg_ver_len
    call .eq
    test eax, eax
    jnz .ver
    lea rdx, [cli_flg_v]
    mov ecx, cli_flg_v_len
    call .eq
    test eax, eax
    jnz .ver
    lea rdx, [cli_flg_v_cap]
    mov ecx, cli_flg_v_cap_len
    call .eq
    test eax, eax
    jnz .ver
    lea rdx, [cli_flg_tail]
    mov ecx, cli_flg_tail_len
    call .eq
    test eax, eax
    jnz .tail
    lea rdx, [cli_flg_f]
    mov ecx, cli_flg_f_len
    call .eq
    test eax, eax
    jnz .tail
    lea rdx, [cli_flg_query]
    mov ecx, cli_flg_query_len
    call .eq
    test eax, eax
    jnz .want_query
    lea rdx, [cli_flg_q]
    mov ecx, cli_flg_q_len
    call .eq
    test eax, eax
    jnz .want_query

.pos_arg:
    cmp dword [r15 + ctx.file_path_u8_len], 0
    jne .done
    mov rdi, rbx
    mov esi, r12d
    call file_set_path_from_u8
    jmp .done
.end_opts:
    mov dword [r15 + ctx.cli_end_opts], 1
    jmp .done
.help:
    mov dword [r15 + ctx.cli_action], 1
    jmp .done
.ver:
    mov dword [r15 + ctx.cli_action], 2
    jmp .done
.tail:
    mov dword [r15 + ctx.cli_tail], 1
    jmp .done
.want_query:
    mov dword [r15 + ctx.cli_wait_query], 1
    jmp .done
.query:
    mov dword [r15 + ctx.cli_wait_query], 0
    mov ecx, r12d
    cmp ecx, 255
    jbe .query_len
    mov ecx, 255
.query_len:
    mov [r15 + ctx.query_len], ecx
    mov rdi, [r15 + ctx.query_buf]
    mov rsi, rbx
    rep movsb
    mov byte [rdi], 0
    mov dword [r15 + ctx.cli_query_set], 0
    cmp dword [r15 + ctx.query_len], 0
    je .done
    mov dword [r15 + ctx.cli_query_set], 1
.done:
    pop r12
    pop rbx
    ret
.eq:
    cmp r12d, ecx
    jne .eq_no
    xor eax, eax
.eq_loop:
    cmp eax, ecx
    jae .eq_yes
    mov r8b, [rbx + rax]
    cmp r8b, [rdx + rax]
    jne .eq_no
    inc eax
    jmp .eq_loop
.eq_yes:
    mov eax, 1
    ret
.eq_no:
    xor eax, eax
    ret

cli_apply_options:
    cmp dword [r15 + ctx.cli_tail], 0
    je .query
    mov dword [r15 + ctx.tail_active], 1
    mov dword [r15 + ctx.tail_paused], 0
    mov dword [r15 + ctx.cli_tail_pending], 1
.query:
    cmp dword [r15 + ctx.cli_query_set], 0
    je .done
    call query_parse
    cmp dword [r15 + ctx.query_active], 0
    je .done
    mov dword [r15 + ctx.view_mode], MODE_FILTER
    cmp dword [r15 + ctx.tail_active], 0
    jne .trig
    mov dword [r15 + ctx.pending_jump], 1
    mov qword [r15 + ctx.search_origin_line], 0
.trig:
    call filter_trigger
.done:
    ret

cli_apply_pending_tail:
    cmp dword [r15 + ctx.cli_tail_pending], 0
    je .done
    cmp dword [r15 + ctx.has_file], 0
    je .clear
    cmp dword [r15 + ctx.tail_active], 0
    je .clear
    cmp dword [r15 + ctx.tail_paused], 0
    jne .clear
    cmp dword [r15 + ctx.index_done], 0
    je .done
    mov rax, [r15 + ctx.total_lines]
    test rax, rax
    jz .done
    mov dword [r15 + ctx.cli_tail_pending], 0
    cmp dword [r15 + ctx.view_mode], MODE_ALL
    jne .done
    dec rax
    mov [r15 + ctx.cur_line], rax
    inc rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vh_ok
    mov ecx, 1
.vh_ok:
    cmp rax, rcx
    jbe .top_z
    sub rax, rcx
    mov [r15 + ctx.top_line], rax
    ret
.top_z:
    mov qword [r15 + ctx.top_line], 0
    ret
.clear:
    mov dword [r15 + ctx.cli_tail_pending], 0
.done:
    ret

cli_flg_end  db '--'
cli_flg_end_len = $ - cli_flg_end
cli_flg_help db '--help'
cli_flg_help_len = $ - cli_flg_help
cli_flg_h    db '-h'
cli_flg_h_len = $ - cli_flg_h
cli_flg_ver  db '--version'
cli_flg_ver_len = $ - cli_flg_ver
cli_flg_v    db '-v'
cli_flg_v_len = $ - cli_flg_v
cli_flg_v_cap db '-V'
cli_flg_v_cap_len = $ - cli_flg_v_cap
cli_flg_tail db '--tail'
cli_flg_tail_len = $ - cli_flg_tail
cli_flg_f    db '-f'
cli_flg_f_len = $ - cli_flg_f
cli_flg_query db '--query'
cli_flg_query_len = $ - cli_flg_query
cli_flg_q    db '-q'
cli_flg_q_len = $ - cli_flg_q

cli_str_ver  db 'logray '
             file '../../VERSION'
cli_str_ver_len = $ - cli_str_ver
cli_str_help db 'Usage: logray [options] [file]', 10
             db '       logray -f | --tail [file]', 10
             db '       logray -q <query> | --query <query> [file]', 10
             db '       logray -h | --help', 10
             db '       logray -v | -V | --version', 10
             db '       command | logray', 10
cli_str_help_len = $ - cli_str_help

file_close_current:
    mov dword [r15 + ctx.has_file], 0
    lock inc dword [r15 + ctx.doc_gen]
    lock inc dword [r15 + ctx.search_gen]
    mov rdi, [r15 + ctx.idx_thread]
    test rdi, rdi
    jz .wait_srch
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    mov rdi, [r15 + ctx.idx_thread]
    call sys_close
    mov qword [r15 + ctx.idx_thread], 0
.wait_srch:
    call filter_quiesce
.srch_idle:
    mov qword [r15 + ctx.chunk_count], 0
    mov qword [r15 + ctx.total_lines], 0
    mov rdi, [r15 + ctx.file_handle_ui]
    test rdi, rdi
    jz .no_ui
    call sys_close
    mov qword [r15 + ctx.file_handle_ui], 0
.no_ui:
    mov rdi, [r15 + ctx.file_handle_idx]
    test rdi, rdi
    jz .no_idx
    call sys_close
    mov qword [r15 + ctx.file_handle_idx], 0
.no_idx:
    mov rdi, [r15 + ctx.file_handle_srch]
    test rdi, rdi
    jz .no_srch
    call sys_close
    mov qword [r15 + ctx.file_handle_srch], 0
.no_srch:
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_free
    lea rdi, [r15 + ctx.flag_arr]
    call vmem_arr_free
    lea rdi, [r15 + ctx.match_prefix_arr]
    call vmem_arr_free
    mov dword [r15 + ctx.has_file], 0
    ret

