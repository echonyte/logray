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
    mov rsi, [r15 + ctx.file_path_u8]
    mov ecx, [r15 + ctx.file_path_u8_len]
    cmp ecx, 2
    je .len2
    cmp ecx, 6
    je .len6
    cmp ecx, 9
    je .len9
    xor eax, eax
    ret
.len2:
    cmp byte [rsi], '-'
    jne .none
    mov al, [rsi + 1]
    cmp al, 'h'
    je .show_help
    cmp al, 'v'
    je .show_ver
    cmp al, 'V'
    je .show_ver
    jmp .none
.len6:
    lea rdi, [cli_flg_help]
    mov r8d, 6
    call .eq
    test eax, eax
    jnz .show_help
    jmp .none
.len9:
    lea rdi, [cli_flg_ver]
    mov r8d, 9
    call .eq
    test eax, eax
    jnz .show_ver
.none:
    xor eax, eax
    ret
.eq:
    xor r9d, r9d
.eq_loop:
    cmp r9d, r8d
    jae .eq_yes
    mov al, [rsi + r9]
    cmp al, [rdi + r9]
    jne .eq_no
    inc r9d
    jmp .eq_loop
.eq_yes:
    mov eax, 1
    ret
.eq_no:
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

cli_flg_help db '--help'
cli_flg_ver  db '--version'
cli_str_ver  db 'logray '
             file '../../VERSION'
cli_str_ver_len = $ - cli_str_ver
cli_str_help db 'Usage: logray [file]', 10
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

