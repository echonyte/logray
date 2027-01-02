indexer_thread_entry:
    push rbx
    push rbp
    push rdi
    push rsi
    push r12
    push r13
    push r14
    push r15
    mov r15, rcx
    sub rsp, 8
    call indexer_run
    add rsp, 8
    xor eax, eax
    pop r15
    pop r14
    pop r13
    pop r12
    pop rsi
    pop rdi
    pop rbp
    pop rbx
    ret

idx_check_cand:
    mov ecx, [r12 + rbp]
    or ecx, 0x20202020
    cmp ecx, 'erro'
    je .pre_err
    cmp ecx, 'warn'
    je .pre_warn
    cmp ecx, 'fata'
    je .pre_fatal
    ret
.pre_err:
    test rbp, rbp
    jz .chk_err_rest
    movzx eax, byte [r12 + rbp - 1]
    call query_is_word_ch
    test eax, eax
    jnz .done
.chk_err_rest:
    lea rax, [rbp + 5]
    cmp rax, r13
    ja .done
    movzx eax, byte [r12 + rbp + 4]
    or al, 0x20
    cmp al, 'r'
    jne .done
    lea rax, [rbp + 5]
    cmp rax, r13
    jae .inc_err
    movzx eax, byte [r12 + rbp + 5]
    call query_is_word_ch
    test eax, eax
    jnz .done
.inc_err:
    inc r9d
    ret
.pre_warn:
    test rbp, rbp
    jz .chk_warn_rest
    movzx eax, byte [r12 + rbp - 1]
    call query_is_word_ch
    test eax, eax
    jnz .done
.chk_warn_rest:
    lea rax, [rbp + 4]
    cmp rax, r13
    jae .inc_warn
    movzx eax, byte [r12 + rbp + 4]
    call query_is_word_ch
    test eax, eax
    jz .inc_warn
    lea rax, [rbp + 7]
    cmp rax, r13
    ja .done
    movzx eax, byte [r12 + rbp + 4]
    or al, 0x20
    cmp al, 'i'
    jne .done
    movzx eax, byte [r12 + rbp + 5]
    or al, 0x20
    cmp al, 'n'
    jne .done
    movzx eax, byte [r12 + rbp + 6]
    or al, 0x20
    cmp al, 'g'
    jne .done
    lea rax, [rbp + 7]
    cmp rax, r13
    jae .inc_warn
    movzx eax, byte [r12 + rbp + 7]
    call query_is_word_ch
    test eax, eax
    jnz .done
.inc_warn:
    inc r10d
    ret
.pre_fatal:
    test rbp, rbp
    jz .chk_fatal_rest
    movzx eax, byte [r12 + rbp - 1]
    call query_is_word_ch
    test eax, eax
    jnz .done
.chk_fatal_rest:
    lea rax, [rbp + 5]
    cmp rax, r13
    ja .done
    movzx eax, byte [r12 + rbp + 4]
    or al, 0x20
    cmp al, 'l'
    jne .done
    lea rax, [rbp + 5]
    cmp rax, r13
    jae .inc_err
    movzx eax, byte [r12 + rbp + 5]
    call query_is_word_ch
    test eax, eax
    jnz .done
    jmp .inc_err
.done:
    ret

idx_scan_flags:
    jmp qword [fn_scan_flags]

idx_scan_flags_scalar:
    push rbp
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    xor r9d, r9d
    xor r10d, r10d
    xor r8d, r8d
    cmp r13, 4
    jb .pack
.loop:
    lea rax, [r8 + 4]
    cmp rax, r13
    ja .pack
    mov rbp, r8
    call idx_check_cand
    cmp r9d, 15
    jb .next
    cmp r10d, 15
    jae .pack
.next:
    inc r8
    jmp .loop
.pack:
    cmp r9d, 15
    jbe .e_ok
    mov r9d, 15
.e_ok:
    cmp r10d, 15
    jbe .w_ok
    mov r10d, 15
.w_ok:
    mov eax, r10d
    shl eax, 4
    or eax, r9d
    pop r13
    pop r12
    pop rbp
    ret

idx_scan_seam:
    push rbx
    push r12
    push r13
    sub rsp, 16
    test esi, esi
    jz .zero
    test rcx, rcx
    jz .zero
    mov rbx, rdi
    mov r12d, esi
    mov r13, rdx
    mov r8, rcx
    movzx eax, byte [rbx + r12 - 1]
    call query_is_word_ch
    test eax, eax
    jz .zero
    movzx eax, byte [r13]
    call query_is_word_ch
    test eax, eax
    jz .zero
    xor r10d, r10d
.sl:
    cmp r10d, r12d
    jae .sl_done
    mov eax, r12d
    dec eax
    sub eax, r10d
    movzx eax, byte [rbx + rax]
    call query_is_word_ch
    test eax, eax
    jz .sl_done
    inc r10d
    cmp r10d, 7
    jae .zero
    jmp .sl
.sl_done:
    xor r11d, r11d
.sr:
    cmp r11, r8
    jae .sr_done
    cmp r11d, 8
    jae .sr_done
    movzx eax, byte [r13 + r11]
    call query_is_word_ch
    test eax, eax
    jz .sr_done
    inc r11d
    jmp .sr
.sr_done:
    lea eax, [r10d + r11d]
    cmp eax, 4
    jb .zero
    cmp eax, 7
    ja .zero
    mov eax, r12d
    sub eax, r10d
    lea rsi, [rbx + rax]
    mov rdi, rsp
    mov ecx, r10d
    rep movsb
    mov rsi, r13
    mov ecx, r11d
    rep movsb
    mov rdi, rsp
    lea esi, [r10d + r11d]
    call idx_scan_flags_scalar
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret

indexer_run:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 144

    call sys_qpc
    mov [rsp + 104], rax
    mov dword [rsp + 128], 0

    lea rdi, [r15 + ctx.cp_arr]
    mov rsi, sizeof.Checkpoint
    call vmem_arr_ensure
    test eax, eax
    jnz .finish

    mov rbx, [r15 + ctx.data_start_offset]
    mov [r15 + ctx.indexed_bytes], rbx
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov [rax + cp.byte_off], rbx
    mov qword [rax + cp.line_num], 0
    mov qword [r15 + ctx.cp_count], 1

    mov [rsp + 0], rbx
    mov qword [rsp + 8], 0
    mov qword [rsp + 16], 0
    mov qword [rsp + 24], 0
    mov qword [rsp + 32], rbx
    mov qword [rsp + 40], rbx
    mov dword [rsp + 48], 0
    mov eax, [r15 + ctx.doc_gen]
    mov [rsp + 56], eax
    call sys_qpf
    xor edx, edx
    mov ecx, 20
    div rcx
    test rax, rax
    jnz .idx_iv_ok
    mov eax, 1
.idx_iv_ok:
    mov [rsp + 64], rax
    call sys_qpc
    mov [rsp + 72], rax

.batch_loop:
    cmp dword [r15 + ctx.quit], 0
    jne .finish
    mov eax, [r15 + ctx.doc_gen]
    cmp eax, [rsp + 56]
    jne .ret
    xor r12d, r12d
    mov r13, [rsp + 0]
.batch_fill:
    cmp r12, IDX_BATCH_SIZE
    jae .batch_filled
    mov rdi, [r15 + ctx.file_handle_idx]
    mov rsi, [r15 + ctx.idx_read_buf]
    add rsi, r12
    mov rdx, IDX_BATCH_SIZE
    sub rdx, r12
    mov rcx, r13
    call sys_pread
    cmp rax, 0
    jle .batch_filled
    add r12, rax
    add r13, rax
    jmp .batch_fill
.batch_filled:
    test r12, r12
    jz .eof
    mov [rsp + 80], r12
    mov qword [rsp + 88], 0

.chunk_loop:
    mov rax, [rsp + 88]
    mov rcx, [rsp + 80]
    cmp rax, rcx
    jae .batch_pub
    sub rcx, rax
    cmp rcx, CHUNK_SIZE
    jbe .cl_ok
    mov rcx, CHUNK_SIZE
.cl_ok:
    mov r12, rcx
    mov rdi, [r15 + ctx.idx_read_buf]
    add rdi, rax
    mov [rsp + 96], rdi
    lea rdx, [rdi + r12 - 1]
    movzx eax, byte [rdx]
    cmp al, 10
    sete [rsp + 48]

    mov rsi, r12
    mov rdx, [r15 + ctx.idx_nl_buf]
    mov rcx, CHUNK_SIZE
    mov rax, [fn_scan_newlines]
    call rax
    mov r13, rax
    cmp r13, CHUNK_SIZE
    jbe .nl_ok
    mov r13, CHUNK_SIZE
.nl_ok:
    test r13, r13
    jz .after_nl
    mov rbx, [r15 + ctx.idx_nl_buf]
    mov r14d, 63
    sub r14, [rsp + 16]
.cp_loop:
    cmp r14, r13
    jae .cp_done
    mov ebp, [rbx + r14 * 4]
    mov [rsp + 52], ebp
    mov rbp, [r15 + ctx.cp_count]
    lea rsi, [rbp + 1]
    shl rsi, 4
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .cp_next
    mov ecx, [rsp + 52]
    inc rcx
    add rcx, [rsp + 0]
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, rbp
    shl rdx, 4
    mov [rax + rdx + cp.byte_off], rcx
    mov r8, [rsp + 8]
    add r8, r14
    inc r8
    mov [rax + rdx + cp.line_num], r8
    inc rbp
    mov [r15 + ctx.cp_count], rbp
    mov [rsp + 32], rcx
.cp_next:
    add r14, 64
    jmp .cp_loop
.cp_done:
    mov eax, [rbx + r13 * 4 - 4]
    lea rcx, [rax + 1]
    add rcx, [rsp + 0]
    mov [rsp + 40], rcx
    add [rsp + 8], r13
    mov rax, [rsp + 16]
    add rax, r13
    and eax, 63
    mov [rsp + 16], rax

.after_nl:
    add [rsp + 0], r12
    add [rsp + 88], r12
    mov rax, [rsp + 0]
    sub rax, [rsp + 32]
    cmp rax, CHUNK_SIZE
    jb .flags

    mov rbp, [r15 + ctx.cp_count]
    lea rsi, [rbp + 1]
    shl rsi, 4
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .flags
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, rbp
    shl rdx, 4
    mov rcx, [rsp + 40]
    cmp rcx, [rsp + 32]
    ja .run_cp_ok
    mov rcx, [rsp + 0]
.run_cp_ok:
    mov [rax + rdx + cp.byte_off], rcx
    mov r8, [rsp + 8]
    mov [rax + rdx + cp.line_num], r8
    inc rbp
    mov [r15 + ctx.cp_count], rbp
    mov [rsp + 32], rcx
    mov qword [rsp + 16], 0

.flags:
    mov rbp, [rsp + 24]
    lea rsi, [rbp + 1]
    lea rdi, [r15 + ctx.flag_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .chk_first_wake
    mov rdi, [rsp + 96]
    mov rsi, r12
    call idx_scan_flags
    mov rcx, qword [r15 + ctx.flag_arr + va.base]
    mov [rcx + rbp], al

    test rbp, rbp
    jz .save_tail
    lea rdi, [rsp + 112]
    mov esi, [rsp + 128]
    mov rdx, [rsp + 96]
    mov rcx, r12
    call idx_scan_seam
    test al, al
    jz .save_tail
    mov rcx, qword [r15 + ctx.flag_arr + va.base]
    or byte [rcx + rbp - 1], al

.save_tail:
    mov rax, r12
    cmp rax, 8
    jbe .st_len_ok
    mov eax, 8
.st_len_ok:
    mov [rsp + 128], eax
    mov rsi, [rsp + 96]
    add rsi, r12
    sub rsi, rax
    lea rdi, [rsp + 112]
    mov ecx, eax
    rep movsb

    inc rbp
    mov [rsp + 24], rbp
    mov [r15 + ctx.chunk_count], rbp

.chk_first_wake:
    cmp rbp, 1
    jne .chunk_loop
    mov rax, [rsp + 0]
    mov [r15 + ctx.indexed_bytes], rax
    mov rax, [rsp + 8]
    mov [r15 + ctx.total_lines], rax
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .chunk_loop
    call sys_set_event
    jmp .chunk_loop

.batch_pub:
    mov rax, [rsp + 0]
    mov [r15 + ctx.indexed_bytes], rax
    mov rax, [rsp + 8]
    mov [r15 + ctx.total_lines], rax
    call sys_qpc
    mov rcx, rax
    sub rcx, [rsp + 72]
    cmp rcx, [rsp + 64]
    jb .batch_loop
    mov [rsp + 72], rax
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .batch_loop
    call sys_set_event
    jmp .batch_loop

.eof:
    mov eax, [rsp + 48]
    mov [r15 + ctx.ends_with_nl], eax
    mov rax, [rsp + 0]
    cmp rax, [r15 + ctx.data_start_offset]
    jbe .finish
    cmp dword [rsp + 48], 0
    jne .finish
    inc qword [rsp + 8]
    mov rax, [rsp + 8]
    mov [r15 + ctx.total_lines], rax

.finish:
    call sys_qpc
    sub rax, [rsp + 104]
    mov rbx, rax
    call sys_qpf
    test rax, rax
    jz .fin_ms_z
    mov rcx, rax
    mov rax, rbx
    mov edx, 1000
    mul rdx
    div rcx
    jmp .fin_ms_st
.fin_ms_z:
    xor eax, eax
.fin_ms_st:
    mov [r15 + ctx.index_ms], rax
    mov rax, [r15 + ctx.indexed_bytes]
    cmp rax, [r15 + ctx.file_size]
    jbe .fin_sz_ok
    mov [r15 + ctx.file_size], rax
.fin_sz_ok:
    mov dword [r15 + ctx.index_done], 1
    mfence
    cmp dword [r15 + ctx.quit], 0
    jne .wake_ui
    cmp dword [r15 + ctx.query_active], 0
    je .wake_ui
    lock inc dword [r15 + ctx.srch_req]
    mov rdi, [r15 + ctx.srch_wake]
    test rdi, rdi
    jz .wake_ui
    call sys_set_event
.wake_ui:
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .ret
    call sys_set_event
.ret:
    add rsp, 144
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

indexer_poll_tail:
    cmp dword [r15 + ctx.has_file], 0
    je .done_fast
    cmp dword [r15 + ctx.index_done], 0
    je .done_fast
    mov rdi, [r15 + ctx.file_handle_ui]
    test rdi, rdi
    jz .done_fast
    call sys_file_size
    cmp rax, -1
    je .done_fast
    cmp rax, [r15 + ctx.file_size]
    jb .truncated
    mov [r15 + ctx.file_size], rax
    cmp [r15 + ctx.indexed_bytes], rax
    jae .done_fast

    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 80
    mov qword [rsp + 24], 0
    mov qword [rsp + 32], 0
    mov rax, [r15 + ctx.chunk_count]
    mov [rsp + 56], rax
    mov rax, [r15 + ctx.indexed_bytes]
    cmp rax, [r15 + ctx.data_start_offset]
    jbe .tail_loop
    cmp dword [r15 + ctx.ends_with_nl], 0
    jne .tail_loop
    cmp qword [r15 + ctx.total_lines], 0
    je .tail_loop
    dec qword [r15 + ctx.total_lines]

.tail_loop:
    mov rax, [r15 + ctx.file_size]
    mov rcx, [r15 + ctx.indexed_bytes]
    cmp rcx, rax
    jae .tail_after
    cmp qword [rsp + 24], 64
    jae .tail_after

    sub rax, rcx
    cmp rax, CHUNK_SIZE
    jbe .rd_len_ok
    mov rax, CHUNK_SIZE
.rd_len_ok:
    mov [rsp + 0], rcx
    mov rdx, rax
    mov rdi, [r15 + ctx.file_handle_idx]
    mov rsi, [r15 + ctx.idx_read_buf]
    call sys_pread
    cmp rax, 0
    jle .tail_after
    mov r12, rax
    or qword [rsp + 32], 1
    mov rdi, [r15 + ctx.idx_read_buf]
    movzx eax, byte [rdi + r12 - 1]
    cmp al, 10
    sete byte [r15 + ctx.ends_with_nl]

    mov rax, [r15 + ctx.total_lines]
    mov [rsp + 8], rax

    mov rbp, [r15 + ctx.cp_count]
    test rbp, rbp
    jz .no_prev_cp
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    lea rdx, [rbp - 1]
    shl rdx, 4
    mov r8, [rcx + rdx + cp.line_num]
    mov rax, [rsp + 8]
    sub rax, r8
    mov [rsp + 16], rax
    jmp .scan_nl
.no_prev_cp:
    mov rax, [rsp + 8]
    mov [rsp + 16], rax

.scan_nl:
    mov rcx, [rsp + 0]
    mov [rsp + 48], rcx
    mov rbp, [r15 + ctx.cp_count]
    test rbp, rbp
    jz .snl_go
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    lea rdx, [rbp - 1]
    shl rdx, 4
    mov rcx, [rax + rdx + cp.byte_off]
    mov [rsp + 48], rcx
.snl_go:
    mov rdi, [r15 + ctx.idx_read_buf]
    mov rsi, r12
    mov rdx, [r15 + ctx.idx_nl_buf]
    mov rcx, CHUNK_SIZE
    mov rax, [fn_scan_newlines]
    call rax
    mov r13, rax
    cmp r13, CHUNK_SIZE
    jbe .nl_ok
    mov r13, CHUNK_SIZE
.nl_ok:
    xor r14d, r14d
    mov rbx, [r15 + ctx.idx_nl_buf]
.nl_loop:
    cmp r14, r13
    jae .after_nl
    mov eax, [rbx + r14 * 4]
    lea rcx, [rax + 1]
    add rcx, [rsp + 0]
    mov [rsp + 48], rcx
    inc qword [rsp + 8]
    inc qword [rsp + 16]
    cmp qword [rsp + 16], 64
    jb .nl_next

    mov [rsp + 40], eax
    mov rbp, [r15 + ctx.cp_count]
    lea rsi, [rbp + 1]
    shl rsi, 4
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .nl_next
    mov ecx, [rsp + 40]
    inc rcx
    add rcx, [rsp + 0]
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, rbp
    shl rdx, 4
    mov [rax + rdx + cp.byte_off], rcx
    mov r8, [rsp + 8]
    mov [rax + rdx + cp.line_num], r8
    inc rbp
    mov [r15 + ctx.cp_count], rbp
    mov qword [rsp + 16], 0

.nl_next:
    inc r14
    jmp .nl_loop

.after_nl:
    mov rbx, [rsp + 0]
    add rbx, r12
    mov [r15 + ctx.indexed_bytes], rbx
    mov rax, [rsp + 8]
    mov [r15 + ctx.total_lines], rax

    mov rbp, [r15 + ctx.cp_count]
    test rbp, rbp
    jz .chk_flags
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    lea rdx, [rbp - 1]
    shl rdx, 4
    mov rax, rbx
    sub rax, [rcx + rdx + cp.byte_off]
    cmp rax, CHUNK_SIZE
    jb .chk_flags
    lea rsi, [rbp + 1]
    shl rsi, 4
    lea rdi, [r15 + ctx.cp_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .chk_flags
    mov rax, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, rbp
    shl rdx, 4
    mov rcx, [rsp + 48]
    test rbp, rbp
    jz .tail_cp_ok
    cmp rcx, [rax + rdx - 16 + cp.byte_off]
    ja .tail_cp_ok
    mov rcx, rbx
.tail_cp_ok:
    mov [rax + rdx + cp.byte_off], rcx
    mov r8, [rsp + 8]
    mov [rax + rdx + cp.line_num], r8
    inc rbp
    mov [r15 + ctx.cp_count], rbp

.chk_flags:
    mov rbx, [rsp + 0]
    sub rbx, [r15 + ctx.data_start_offset]
    shr rbx, 16
    mov rbp, [r15 + ctx.indexed_bytes]
    sub rbp, [r15 + ctx.data_start_offset]
    dec rbp
    shr rbp, 16
    lea rsi, [rbp + 1]
    lea rdi, [r15 + ctx.flag_arr]
    call vmem_arr_ensure
    test eax, eax
    jnz .next_batch
    mov rdi, [r15 + ctx.idx_read_buf]
    mov rsi, r12
    call idx_scan_flags
    test al, 0x0F
    jz .cf_no_err
    or qword [rsp + 32], 2
.cf_no_err:
    mov rcx, qword [r15 + ctx.flag_arr + va.base]
    or byte [rcx + rbx], al
    cmp rbp, rbx
    je .cf_seam
    or byte [rcx + rbp], al
.cf_seam:
    mov rax, [rsp + 0]
    sub rax, [r15 + ctx.data_start_offset]
    jbe .cf_cnt
    test r12, r12
    jz .cf_cnt
    cmp rax, 8
    jbe .cf_take_ok
    mov eax, 8
.cf_take_ok:
    mov rcx, [rsp + 0]
    sub rcx, rax
    mov rdx, rax
    mov rdi, [r15 + ctx.file_handle_idx]
    lea rsi, [rsp + 64]
    call sys_pread
    cmp rax, 0
    jle .cf_cnt
    lea rdi, [rsp + 64]
    mov esi, eax
    mov rdx, [r15 + ctx.idx_read_buf]
    mov rcx, r12
    call idx_scan_seam
    test al, al
    jz .cf_cnt
    test al, 0x0F
    jz .cf_sm_no_err
    or qword [rsp + 32], 2
.cf_sm_no_err:
    mov rdx, [rsp + 0]
    dec rdx
    sub rdx, [r15 + ctx.data_start_offset]
    shr rdx, 16
    mov rcx, qword [r15 + ctx.flag_arr + va.base]
    or byte [rcx + rdx], al
.cf_cnt:
    lea rax, [rbp + 1]
    cmp rax, [r15 + ctx.chunk_count]
    jbe .next_batch
    mov [r15 + ctx.chunk_count], rax

.next_batch:
    inc qword [rsp + 24]
    jmp .tail_loop

.tail_after:
    mov rax, [r15 + ctx.indexed_bytes]
    cmp rax, [r15 + ctx.data_start_offset]
    jbe .ta_chk_work
    cmp dword [r15 + ctx.ends_with_nl], 0
    jne .ta_chk_work
    inc qword [r15 + ctx.total_lines]
.ta_chk_work:
    cmp qword [rsp + 32], 0
    je .tail_ret
    mov rax, [r15 + ctx.indexed_bytes]
    cmp rax, [r15 + ctx.file_size]
    jb .wake_more
    cmp dword [r15 + ctx.query_active], 0
    jne .ta_incr_srch
    test qword [rsp + 32], 2
    jz .scroll
    cmp dword [r15 + ctx.alert_mode], 0
    je .scroll
    cmp dword [r15 + ctx.tail_active], 0
    je .scroll
    mov dword [r15 + ctx.alert_pending], 1
    jmp .scroll
.ta_incr_srch:
    mov rdi, [rsp + 56]
    test rdi, rdi
    jz .ti_zero
    dec rdi
.ti_zero:
    call filter_trigger_incr
    jmp .scroll
.wake_more:
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .scroll
    call sys_set_event
.scroll:
    cmp dword [r15 + ctx.tail_paused], 0
    jne .tail_ret
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .scroll_flt
    mov rax, [r15 + ctx.total_lines]
    test rax, rax
    jz .tail_ret
    dec rax
    mov [r15 + ctx.cur_line], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vh_ok
    mov ecx, 1
.vh_ok:
    cmp rax, rcx
    jb .tz
    sub rax, rcx
    inc rax
    mov [r15 + ctx.top_line], rax
    jmp .tail_ret
.tz:
    mov qword [r15 + ctx.top_line], 0
    jmp .tail_ret
.scroll_flt:
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .tail_ret
    dec rax
    mov [r15 + ctx.filter_cur], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vhf_ok
    mov ecx, 1
.vhf_ok:
    cmp rax, rcx
    jb .tzf
    sub rax, rcx
    inc rax
    mov [r15 + ctx.filter_top], rax
    jmp .tail_ret
.tzf:
    mov qword [r15 + ctx.filter_top], 0
.tail_ret:
    xor eax, eax
    cmp qword [rsp + 32], 0
    setne al
    add rsp, 80
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.done_fast:
    xor eax, eax
    ret
.truncated:
    call file_close_current
    call file_open_current
    test eax, eax
    jz .trunc_ok
    mov dword [r15 + ctx.open_err], 1
    mov dword [r15 + ctx.tail_active], 0
    mov dword [r15 + ctx.full_redraw], 1
    mov eax, 1
    ret
.trunc_ok:
    mov dword [r15 + ctx.open_err], 0
    mov eax, 1
    ret
