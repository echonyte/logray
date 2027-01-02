SRCH_READ_PAD = 4096
SRCH_LONG_INIT_CAP = 262144
SRCH_LONG_LINE_MAX = 16777216
MATCH_PREFIX_RESERVE = 268435456

filter_quiesce:
    lock inc dword [r15 + ctx.search_gen]
    cmp qword [r15 + ctx.srch_thread], 0
    je .fq_done
    mov ecx, [r15 + ctx.srch_req]
    mov edx, 4000
.fq_spin:
    cmp [r15 + ctx.ack_srch], ecx
    je .fq_done
    pause
    dec edx
    jnz .fq_spin
.fq_wait:
    cmp [r15 + ctx.ack_srch], ecx
    je .fq_done
    push rcx
    mov edi, 1
    call sys_sleep_ms
    pop rcx
    jmp .fq_wait
.fq_done:
    ret

filter_trigger:
    call filter_quiesce
    call query_parse
    mfence
    mov qword [r15 + ctx.srch_incr_from], 0
    mov qword [r15 + ctx.search_state], 0
    mov qword [r15 + ctx.total_matches], 0
    mov qword [r15 + ctx.filter_top], 0
    mov qword [r15 + ctx.filter_cur], 0
    cmp dword [r15 + ctx.has_file], 0
    je .done
    cmp dword [r15 + ctx.index_done], 0
    je .done
    lock inc dword [r15 + ctx.srch_req]
    mov rdi, [r15 + ctx.srch_wake]
    test rdi, rdi
    jz .done
    call sys_set_event
    call filter_wait_short
.done:
    ret

filter_trigger_incr:
    push rbx
    mov rbx, rdi
    call filter_quiesce
    mov [r15 + ctx.srch_incr_from], rbx
    lock inc dword [r15 + ctx.srch_req]
    mov rdi, [r15 + ctx.srch_wake]
    test rdi, rdi
    jz .ti_done
    call sys_set_event
    call filter_wait_short
.ti_done:
    pop rbx
    ret

filter_wait_short:
    cmp qword [r15 + ctx.srch_thread], 0
    je .done
    mov ecx, [r15 + ctx.srch_req]
    mov edx, 2000
.spin:
    cmp [r15 + ctx.ack_srch], ecx
    je .done
    pause
    dec edx
    jnz .spin
    mov edx, 12
.slp:
    cmp [r15 + ctx.ack_srch], ecx
    je .done
    push rcx
    push rdx
    mov edi, 1
    call sys_sleep_ms
    pop rdx
    pop rcx
    dec edx
    jnz .slp
.done:
    ret

filter_match_long_line:
    xor edx, edx
filter_match_long_line_cached:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov [rsp + 0], rdi
    mov [rsp + 8], rsi
    mov [rsp + 24], rdx
    test rdx, rdx
    jz .lm_alloc
    mov rax, [rdx]
    test rax, rax
    jz .lm_alloc
    mov rbx, rax
    mov r13, [rdx + 8]
    xor r12d, r12d
    jmp .lm_loop
.lm_alloc:
    mov r13, SRCH_LONG_INIT_CAP
    mov rdi, r13
    call sys_alloc
    test rax, rax
    jz .lm_ret0
    mov rbx, rax
    mov rdx, [rsp + 24]
    test rdx, rdx
    jz .lm_init_len
    mov [rdx], rbx
    mov [rdx + 8], r13
.lm_init_len:
    xor r12d, r12d
.lm_loop:
    cmp r12, r13
    jb .lm_read
    cmp r13, SRCH_LONG_LINE_MAX
    jae .lm_match
    mov r14, r13
    shl r14, 1
    cmp r14, SRCH_LONG_LINE_MAX
    jbe .lm_cap_ok
    mov r14, SRCH_LONG_LINE_MAX
.lm_cap_ok:
    mov rdi, r14
    call sys_alloc
    test rax, rax
    jz .lm_match
    mov rbp, rax
    mov rdi, rbp
    mov rsi, rbx
    mov rcx, r12
    rep movsb
    mov rdi, rbx
    call sys_free
    mov rbx, rbp
    mov r13, r14
    mov rdx, [rsp + 24]
    test rdx, rdx
    jz .lm_read
    mov [rdx], rbx
    mov [rdx + 8], r13
.lm_read:
    mov rdi, [rsp + 0]
    lea rsi, [rbx + r12]
    mov rdx, r13
    sub rdx, r12
    mov rcx, [rsp + 8]
    add rcx, r12
    call sys_pread
    cmp rax, 0
    jle .lm_match
    xor ecx, ecx
    lea rdx, [rbx + r12]
.lm_scan:
    cmp rcx, rax
    jae .lm_more
    cmp byte [rdx + rcx], 10
    je .lm_eol
    inc rcx
    jmp .lm_scan
.lm_more:
    add r12, rax
    jmp .lm_loop
.lm_eol:
    add r12, rcx
.lm_match:
    test r12, r12
    jz .lm_nocr
    cmp byte [rbx + r12 - 1], 13
    jne .lm_nocr
    dec r12
.lm_nocr:
    mov rdi, rbx
    mov rsi, r12
    call query_match_line
    mov [rsp + 16], eax
    cmp qword [rsp + 24], 0
    jne .lm_no_free
    mov rdi, rbx
    call sys_free
.lm_no_free:
    mov eax, [rsp + 16]
    jmp .lm_done
.lm_ret0:
    xor eax, eax
.lm_done:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

filter_run_sync:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 160
    mov qword [rsp + 144], 0
    mov qword [rsp + 152], 0

    cmp dword [r15 + ctx.has_file], 0
    je .done
    cmp dword [r15 + ctx.query_active], 0
    je .done

    mov eax, [r15 + ctx.search_gen]
    mov [rsp + 0], eax
    mov eax, [r15 + ctx.doc_gen]
    mov [rsp + 4], eax

    mov rbx, [r15 + ctx.chunk_count]
    test rbx, rbx
    jz .done
    mov [rsp + 8], rbx

    lea rdi, [r15 + ctx.match_prefix_arr]
    lea rsi, [rbx + 1]
    shl rsi, 3
    call vmem_arr_ensure
    test eax, eax
    jnz .done

    mov rax, qword [r15 + ctx.match_prefix_arr + va.base]
    mov qword [rax], 0

    mov qword [rsp + 120], -1
    cmp qword [r15 + ctx.search_state], 0
    je .no_prev_m
    mov rdx, [r15 + ctx.total_matches]
    mov [rsp + 120], rdx
.no_prev_m:
    xor r10d, r10d
    xchg r10, [r15 + ctx.srch_incr_from]
    mov qword [rsp + 16], 0
    mov qword [rsp + 24], 0
    mov dword [rsp + 48], 0
    mov dword [rsp + 136], 0
    test r10, r10
    jz .init_pf
    cmp r10, [r15 + ctx.search_state]
    ja .init_pf
    cmp r10, rbx
    jae .init_pf
    mov [rsp + 16], r10
    mov rax, qword [r15 + ctx.match_prefix_arr + va.base]
    mov rcx, [rax + r10 * 8]
    mov [rsp + 24], rcx
    mov dword [rsp + 136], 1

.init_pf:
    mov qword [rsp + 80], 0
    mov qword [rsp + 88], 0
    mov r14d, [r15 + ctx.pos_count]
    xor ebx, ebx
.pf_sel_loop:
    cmp ebx, r14d
    jae .init_wake_clk
    lea rax, [r15 + ctx.pos_terms]
    mov ecx, ebx
    shl ecx, 4
    mov rdi, qword [rax + rcx + qt.ptr]
    mov esi, dword [rax + rcx + qt.len]
    push rdi
    push rsi
    call query_term_find_eq
    pop rsi
    pop rdi
    cmp rax, -1
    jne .pf_sel_next
    cmp rsi, [rsp + 88]
    jbe .pf_sel_next
    mov [rsp + 80], rdi
    mov [rsp + 88], rsi
.pf_sel_next:
    inc ebx
    jmp .pf_sel_loop

.init_wake_clk:
    call sys_qpf
    xor edx, edx
    mov ecx, 20
    div rcx
    test rax, rax
    jnz .flt_iv_ok
    mov eax, 1
.flt_iv_ok:
    mov [rsp + 64], rax
    call sys_qpc
    mov [rsp + 72], rax

.batch_loop:
    cmp dword [r15 + ctx.quit], 0
    jne .done
    mov eax, [r15 + ctx.doc_gen]
    cmp eax, [rsp + 4]
    jne .done
    mov eax, [r15 + ctx.search_gen]
    cmp eax, [rsp + 0]
    jne .done
    mov rbx, [rsp + 16]
    cmp rbx, [rsp + 8]
    jae .finish

    mov [rsp + 32], rbx
    lea rcx, [rbx + 16]
    cmp rcx, [rsp + 8]
    jbe .be_ok
    mov rcx, [rsp + 8]
.be_ok:
    mov [rsp + 104], rcx
    xor r8d, r8d
    test rbx, rbx
    jz .lead_ok
    mov r8d, 1
.lead_ok:
    mov [rsp + 112], r8
    mov r13, rbx
    shl r13, 16
    add r13, [r15 + ctx.data_start_offset]
    sub r13, r8
    mov [rsp + 128], r13
    sub rcx, rbx
    shl rcx, 16
    add rcx, SRCH_READ_PAD
    add rcx, r8
    mov r14, rcx
    xor r12d, r12d
.batch_fill:
    cmp r12, r14
    jae .batch_filled
    mov rdi, [r15 + ctx.file_handle_srch]
    mov rsi, [r15 + ctx.srch_read_buf]
    add rsi, r12
    mov rdx, r14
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
    jz .finish
    mov rax, [r15 + ctx.srch_read_buf]
    add rax, r12
    mov [rsp + 96], rax

.chunk_loop:
    cmp dword [r15 + ctx.quit], 0
    jne .done
    mov eax, [r15 + ctx.doc_gen]
    cmp eax, [rsp + 4]
    jne .done
    mov eax, [r15 + ctx.search_gen]
    cmp eax, [rsp + 0]
    jne .done
    mov rbx, [rsp + 16]
    cmp rbx, [rsp + 104]
    jae .batch_loop

    mov rcx, rbx
    sub rcx, [rsp + 32]
    shl rcx, 16
    add rcx, [rsp + 112]
    mov r12, [r15 + ctx.srch_read_buf]
    add r12, rcx
    mov rdx, [rsp + 96]
    cmp r12, rdx
    jae .store_chunk
    lea r10, [r12 + CHUNK_SIZE]
    cmp r10, rdx
    jbe .lim_ok
    mov r10, rdx
.lim_ok:
    mov [rsp + 40], r10
    lea r13, [r12 + CHUNK_SIZE + SRCH_READ_PAD]
    cmp r13, rdx
    jbe .end_ok
    mov r13, rdx
.end_ok:
    mov dword [rsp + 56], 0

    test rbx, rbx
    jz .line_dispatch
    cmp byte [r12 - 1], 10
    je .line_dispatch
.skip_first:
    cmp r12, [rsp + 40]
    jae .store_chunk
    movzx eax, byte [r12]
    inc r12
    cmp al, 10
    jne .skip_first

.line_dispatch:
    cmp qword [rsp + 88], 0
    jne .pf_loop

.line_start:
    cmp r12, [rsp + 40]
    jae .store_chunk
    mov r14, r12
.find_nl:
    cmp r14, r13
    jae .nl_end
    cmp byte [r14], 10
    je .nl_end
    inc r14
    jmp .find_nl
.nl_end:
    cmp r14, r13
    jne .nl_short
    mov rax, r13
    sub rax, [r15 + ctx.srch_read_buf]
    add rax, [rsp + 128]
    cmp rax, [r15 + ctx.file_size]
    jae .nl_short
    mov rdi, [r15 + ctx.file_handle_srch]
    mov rsi, r12
    sub rsi, [r15 + ctx.srch_read_buf]
    add rsi, [rsp + 128]
    lea rdx, [rsp + 144]
    call filter_match_long_line_cached
    test eax, eax
    jz .next_line
    inc qword [rsp + 24]
    jmp .next_line
.nl_short:
    mov rsi, r14
    sub rsi, r12
    test rsi, rsi
    jz .no_cr
    cmp byte [r12 + rsi - 1], 13
    jne .no_cr
    dec rsi
.no_cr:
    mov rdi, r12
    call query_match_line
    test eax, eax
    jz .next_line
    inc qword [rsp + 24]
.next_line:
    inc dword [rsp + 56]
    test dword [rsp + 56], 63
    jnz .nl_no_chk
    cmp dword [r15 + ctx.quit], 0
    jne .done
    mov eax, [r15 + ctx.search_gen]
    cmp eax, [rsp + 0]
    jne .done
.nl_no_chk:
    mov r12, r14
    cmp r12, r13
    jae .store_chunk
    inc r12
    jmp .line_start

.pf_loop:
    cmp r12, [rsp + 40]
    jae .store_chunk
    mov rsi, r13
    sub rsi, r12
    mov rdi, r12
    mov rdx, [rsp + 80]
    mov rcx, [rsp + 88]
    mov r8d, [r15 + ctx.case_sensitive]
    call query_find_span
    cmp rax, -1
    je .pf_no_hit
    lea rbp, [r12 + rax]
    mov r14, rbp
.pf_back:
    cmp rbp, r12
    jbe .pf_back_done
    cmp byte [rbp - 1], 10
    je .pf_back_done
    dec rbp
    jmp .pf_back
.pf_back_done:
    cmp rbp, [rsp + 40]
    jae .store_chunk
.pf_fwd:
    cmp r14, r13
    jae .pf_fwd_done
    cmp byte [r14], 10
    je .pf_fwd_done
    inc r14
    jmp .pf_fwd
.pf_fwd_done:
    cmp r14, r13
    jne .pf_short
    mov rax, r13
    sub rax, [r15 + ctx.srch_read_buf]
    add rax, [rsp + 128]
    cmp rax, [r15 + ctx.file_size]
    jae .pf_short
    mov rdi, [r15 + ctx.file_handle_srch]
    mov rsi, rbp
    sub rsi, [r15 + ctx.srch_read_buf]
    add rsi, [rsp + 128]
    lea rdx, [rsp + 144]
    call filter_match_long_line_cached
    test eax, eax
    jz .pf_next
    inc qword [rsp + 24]
    jmp .pf_next
.pf_short:
    mov rsi, r14
    sub rsi, rbp
    test rsi, rsi
    jz .pf_no_cr
    cmp byte [rbp + rsi - 1], 13
    jne .pf_no_cr
    dec rsi
.pf_no_cr:
    mov rdi, rbp
    call query_match_line
    test eax, eax
    jz .pf_next
    inc qword [rsp + 24]
.pf_next:
    inc dword [rsp + 56]
    test dword [rsp + 56], 63
    jnz .pf_no_chk
    cmp dword [r15 + ctx.quit], 0
    jne .done
    mov eax, [r15 + ctx.search_gen]
    cmp eax, [rsp + 0]
    jne .done
.pf_no_chk:
    cmp r14, r13
    jae .store_chunk
    lea r12, [r14 + 1]
    jmp .pf_loop

.pf_no_hit:
    mov rax, r13
    sub rax, [r15 + ctx.srch_read_buf]
    add rax, [rsp + 128]
    cmp rax, [r15 + ctx.file_size]
    jae .store_chunk
    mov rbp, r13
.pf_nh_back:
    cmp rbp, r12
    jbe .pf_nh_done
    cmp byte [rbp - 1], 10
    je .pf_nh_done
    dec rbp
    jmp .pf_nh_back
.pf_nh_done:
    cmp rbp, [rsp + 40]
    jae .store_chunk
    mov rdi, [r15 + ctx.file_handle_srch]
    mov rsi, rbp
    sub rsi, [r15 + ctx.srch_read_buf]
    add rsi, [rsp + 128]
    lea rdx, [rsp + 144]
    call filter_match_long_line_cached
    test eax, eax
    jz .store_chunk
    inc qword [rsp + 24]

.store_chunk:
    mov eax, [r15 + ctx.search_gen]
    cmp eax, [rsp + 0]
    jne .done
    mov rbx, [rsp + 16]
    mov rax, qword [r15 + ctx.match_prefix_arr + va.base]
    mov rcx, [rsp + 24]
    mov [rax + rbx * 8 + 8], rcx
    inc rbx
    mov [rsp + 16], rbx
    cmp dword [rsp + 136], 0
    je .pub_chunk
    cmp rbx, [r15 + ctx.search_state]
    jb .chunk_loop
.pub_chunk:
    mov [r15 + ctx.search_state], rbx
    mov [r15 + ctx.total_matches], rcx
    test rcx, rcx
    jz .chk_per
    cmp dword [rsp + 48], 0
    jne .chk_per
    mov dword [rsp + 48], 1
    jmp .wake_mid
.chk_per:
    test rbx, 31
    jnz .chunk_loop
    call sys_qpc
    mov rcx, rax
    sub rcx, [rsp + 72]
    cmp rcx, [rsp + 64]
    jb .chunk_loop
    mov [rsp + 72], rax
.wake_mid:
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .chunk_loop
    call sys_set_event
    jmp .chunk_loop

.finish:
    cmp dword [r15 + ctx.tail_active], 0
    je .fin_wake
    cmp dword [r15 + ctx.alert_mode], 0
    je .fin_chk_scroll
    mov rax, [rsp + 120]
    cmp rax, -1
    je .fin_chk_scroll
    cmp [rsp + 24], rax
    jbe .fin_chk_scroll
    mov dword [r15 + ctx.alert_pending], 1
.fin_chk_scroll:
    cmp dword [r15 + ctx.tail_paused], 0
    jne .fin_wake
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .fin_wake
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .fin_wake
    dec rax
    mov [r15 + ctx.filter_cur], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .fin_vh
    mov ecx, 1
.fin_vh:
    cmp rax, rcx
    jb .fin_tz
    sub rax, rcx
    inc rax
    mov [r15 + ctx.filter_top], rax
    jmp .fin_wake
.fin_tz:
    mov qword [r15 + ctx.filter_top], 0
.fin_wake:
    mov rdi, [r15 + ctx.plat_wake]
    test rdi, rdi
    jz .done
    call sys_set_event
.done:
    mov rdi, [rsp + 144]
    test rdi, rdi
    jz .done_nf
    call sys_free
.done_nf:
    add rsp, 160
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

searcher_thread_entry:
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
    xor ebx, ebx
.loop:
    mov eax, [r15 + ctx.srch_req]
    cmp eax, ebx
    jne .run
    mov eax, ebx
    xchg [r15 + ctx.ack_srch], eax
    cmp dword [r15 + ctx.quit], 0
    jne .exit
    mov rdi, [r15 + ctx.srch_wake]
    mov esi, 0xFFFFFFFF
    call sys_wait_handle
    jmp .loop
.run:
    mov ebx, eax
    cmp dword [r15 + ctx.quit], 0
    jne .loop
    cmp dword [r15 + ctx.has_file], 0
    je .loop
    cmp dword [r15 + ctx.query_active], 0
    je .loop
    call filter_run_sync
    jmp .loop
.exit:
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

filter_find_chunk_start_line:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    shl rbx, 16
    add rbx, [r15 + ctx.data_start_offset]

    mov r8, [r15 + ctx.cp_count]
    test r8, r8
    jz .zero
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
    mov r11, [r9 + r10 + cp.byte_off]
    cmp r11, rbx
    jbe .bs_r
    lea rcx, [rdx - 1]
    jmp .bs
.bs_r:
    mov rax, rdx
    jmp .bs
.bs_done:
    shl rax, 4
    mov r12, [r9 + rax + cp.byte_off]
    mov r13, [r9 + rax + cp.line_num]
.cnt_loop:
    cmp r12, rbx
    jae .ret_line
    mov rdx, rbx
    sub rdx, r12
    cmp rdx, 65536
    jbe .len_ok
    mov rdx, 65536
.len_ok:
    push rdx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rcx, r12
    call sys_pread
    pop rdx
    cmp rax, 0
    jle .ret_line
    add r12, rax
    push rax
    mov rdi, [r15 + ctx.ui_read_buf]
    mov rsi, rax
    xor edx, edx
    xor ecx, ecx
    mov rax, [fn_scan_newlines]
    call rax
    add r13, rax
    pop rax
    jmp .cnt_loop
.ret_line:
    mov rax, r13
    pop r13
    pop r12
    pop rbx
    ret
.zero:
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

filter_find_match_line:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 48

    mov [rsp + 0], rdi
    mov r8, [r15 + ctx.search_state]
    mov r8d, r8d
    test r8, r8
    jz .not_found
    mov r9, qword [r15 + ctx.match_prefix_arr + va.base]
    test r9, r9
    jz .not_found
    mov rax, [r9 + r8 * 8]
    cmp rdi, rax
    jae .not_found

    xor eax, eax
    lea rcx, [r8 - 1]
.bs:
    cmp rax, rcx
    jae .bs_done
    mov rdx, rax
    add rdx, rcx
    shr rdx, 1
    mov r10, [r9 + rdx * 8 + 8]
    cmp rdi, r10
    jb .bs_l
    lea rax, [rdx + 1]
    jmp .bs
.bs_l:
    mov rcx, rdx
    jmp .bs
.bs_done:
    mov rbx, rax
    mov [rsp + 8], rbx
    mov rdx, [r9 + rbx * 8]
    sub [rsp + 0], rdx

    mov rdi, rbx
    call filter_find_chunk_start_line
    mov rbp, rax

    mov rcx, [rsp + 8]
    shl rcx, 16
    add rcx, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    cmp qword [rsp + 8], 0
    je .fm_read
    dec rcx
    inc rdx
.fm_read:
    mov [rsp + 24], rcx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    call sys_pread
    cmp rax, 0
    jle .not_found

    mov r12, [r15 + ctx.ui_read_buf]
    lea r13, [r12 + rax]
    mov r10, r12
    add r10, CHUNK_SIZE
    cmp qword [rsp + 8], 0
    je .fm_lim_ok
    inc r10
.fm_lim_ok:
    cmp r10, r13
    jbe .fm_lim_set
    mov r10, r13
.fm_lim_set:
    mov [rsp + 16], r10

    cmp qword [rsp + 8], 0
    je .scan_lines
    movzx eax, byte [r12]
    inc r12
    cmp al, 10
    je .scan_lines
.skip_first:
    cmp r12, [rsp + 16]
    jae .not_found
    movzx eax, byte [r12]
    inc r12
    cmp al, 10
    jne .skip_first
    inc rbp

.scan_lines:
    cmp r12, [rsp + 16]
    jae .not_found
    mov r14, r12
.find_nl:
    cmp r14, r13
    jae .nl_end
    cmp byte [r14], 10
    je .nl_end
    inc r14
    jmp .find_nl
.nl_end:
    cmp r14, r13
    jne .fm_short
    mov rax, r13
    sub rax, [r15 + ctx.ui_read_buf]
    add rax, [rsp + 24]
    cmp rax, [r15 + ctx.file_size]
    jae .fm_short
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, r12
    sub rsi, [r15 + ctx.ui_read_buf]
    add rsi, [rsp + 24]
    call filter_match_long_line
    test eax, eax
    jz .next_line
    cmp qword [rsp + 0], 0
    je .found
    dec qword [rsp + 0]
    jmp .next_line
.fm_short:
    mov rsi, r14
    sub rsi, r12
    test rsi, rsi
    jz .no_cr
    cmp byte [r12 + rsi - 1], 13
    jne .no_cr
    dec rsi
.no_cr:
    mov rdi, r12
    call query_match_line
    test eax, eax
    jz .next_line
    cmp qword [rsp + 0], 0
    je .found
    dec qword [rsp + 0]
.next_line:
    mov r12, r14
    cmp r12, r13
    jae .not_found
    inc r12
    inc rbp
    jmp .scan_lines

.found:
    mov rax, rbp
    jmp .ret
.not_found:
    mov rax, -1
.ret:
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

filter_anchor_to_filter:
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .zero
    xor ecx, ecx
    dec rax
    mov r8, [r15 + ctx.cur_line]
    push rbx
    push r12
    mov rbx, rax
    mov r12, r8
.bs:
    cmp rcx, rbx
    jae .bs_done
    mov rdx, rcx
    add rdx, rbx
    shr rdx, 1
    push rcx
    push rdx
    mov rdi, rdx
    call filter_find_match_line
    pop rdx
    pop rcx
    cmp rax, -1
    je .bs_l
    cmp rax, r12
    jae .bs_l
    lea rcx, [rdx + 1]
    jmp .bs
.bs_l:
    mov rbx, rdx
    jmp .bs
.bs_done:
    mov [r15 + ctx.filter_cur], rcx
    mov eax, [r15 + ctx.rows]
    sub eax, 5
    cmp eax, 1
    jge .vh_ok
    mov eax, 1
.vh_ok:
    shr eax, 1
    cmp rcx, rax
    jbe .top_zero
    sub rcx, rax
    mov [r15 + ctx.filter_top], rcx
    pop r12
    pop rbx
    ret
.top_zero:
    mov qword [r15 + ctx.filter_top], 0
    pop r12
    pop rbx
    ret
.zero:
    mov qword [r15 + ctx.filter_cur], 0
    mov qword [r15 + ctx.filter_top], 0
    ret

filter_anchor_to_all:
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .done
    mov [r15 + ctx.cur_line], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .vh_ok
    mov ecx, 1
.vh_ok:
    shr ecx, 1
    cmp rax, rcx
    jbe .top_zero
    sub rax, rcx
    mov [r15 + ctx.top_line], rax
    ret
.top_zero:
    mov qword [r15 + ctx.top_line], 0
.done:
    ret

filter_find_nearest_match:
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .none
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 48
    mov [rsp + 32], rcx
    mov r12, rdi
    mov r8, [r15 + ctx.search_state]
    mov r8d, r8d
    test r8, r8
    jz .none_pop
    mov r9, qword [r15 + ctx.match_prefix_arr + va.base]
    test r9, r9
    jz .none_pop

    mov rdi, r12
    call vp_find_checkpoint
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov rax, [rcx + rax + cp.byte_off]
    sub rax, [r15 + ctx.data_start_offset]
    shr rax, 16
    cmp rax, r8
    jb .fn_c_ok
    xor eax, eax
.fn_c_ok:
    mov rbx, rax
    mov [rsp + 8], r8
    mov [rsp + 16], r9
.fn_chunk_loop:
    mov [rsp + 0], rbx
    mov r10, [r9 + rbx * 8]
    mov r11, [r9 + rbx * 8 + 8]
    cmp r11, r10
    jbe .fn_after_chunk

    mov [rsp + 24], r10
    mov rdi, rbx
    call filter_find_chunk_start_line
    mov rbp, rax
    mov rcx, [rsp + 0]
    shl rcx, 16
    add rcx, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    cmp qword [rsp + 0], 0
    je .fn_rd
    dec rcx
    inc rdx
.fn_rd:
    mov [rsp + 32], rcx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    call sys_pread
    cmp rax, 0
    jle .fn_after_chunk
    mov r13, [r15 + ctx.ui_read_buf]
    lea r14, [r13 + rax]
    mov r10, r13
    add r10, CHUNK_SIZE
    cmp qword [rsp + 0], 0
    je .fn_lim
    inc r10
.fn_lim:
    cmp r10, r14
    jbe .fn_lim_ok
    mov r10, r14
.fn_lim_ok:
    cmp qword [rsp + 0], 0
    je .fn_scan
    movzx eax, byte [r13]
    inc r13
    cmp al, 10
    je .fn_scan
.fn_skip:
    cmp r13, r10
    jae .fn_after_chunk
    movzx eax, byte [r13]
    inc r13
    cmp al, 10
    jne .fn_skip
    inc rbp
.fn_scan:
    cmp r13, r10
    jae .fn_after_chunk
    mov rbx, r13
.fn_nl:
    cmp rbx, r14
    jae .fn_enl
    cmp byte [rbx], 10
    je .fn_enl
    inc rbx
    jmp .fn_nl
.fn_enl:
    cmp rbx, r14
    jne .fn_short
    mov rax, r14
    sub rax, [r15 + ctx.ui_read_buf]
    add rax, [rsp + 32]
    cmp rax, [r15 + ctx.file_size]
    jae .fn_short
    push r10
    push rbx
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, r13
    sub rsi, [r15 + ctx.ui_read_buf]
    add rsi, [rsp + 16 + 32]
    call filter_match_long_line
    pop rbx
    pop r10
    test eax, eax
    jz .fn_nxt
    cmp rbp, r12
    jae .fn_found_here
    inc qword [rsp + 24]
    jmp .fn_nxt
.fn_short:
    mov rsi, rbx
    sub rsi, r13
    test rsi, rsi
    jz .fn_ncr
    cmp byte [r13 + rsi - 1], 13
    jne .fn_ncr
    dec rsi
.fn_ncr:
    mov rdi, r13
    push r10
    push rbx
    call query_match_line
    pop rbx
    pop r10
    test eax, eax
    jz .fn_nxt
    cmp rbp, r12
    jae .fn_found_here
    inc qword [rsp + 24]
.fn_nxt:
    mov r13, rbx
    cmp r13, r14
    jae .fn_after_chunk
    inc r13
    inc rbp
    jmp .fn_scan
.fn_found_here:
    mov rax, [rsp + 24]
    jmp .fn_ret

.fn_after_chunk:
    mov rbx, [rsp + 0]
    mov r8, [rsp + 8]
    mov r9, [rsp + 16]
    mov r10, [r9 + rbx * 8 + 8]
    cmp r10, [r9 + r8 * 8]
    jae .fn_wrap0
    inc rbx
    cmp rbx, r8
    jb .fn_chunk_loop
    mov rax, r10
    jmp .fn_ret
.fn_wrap0:
    xor eax, eax
.fn_ret:
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.none_pop:
    add rsp, 48
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
.none:
    mov rax, -1
    ret

filter_apply_pending_jump:
    cmp dword [r15 + ctx.pending_jump], 0
    je .done
    cmp qword [r15 + ctx.total_matches], 0
    je .done
    mov dword [r15 + ctx.pending_jump], 0
    mov rdi, [r15 + ctx.search_origin_line]
    call filter_find_nearest_match
    cmp rax, -1
    je .done
    mov [r15 + ctx.cur_match_idx], rax
    push rax
    mov rdi, rax
    call filter_find_match_line
    pop rcx
    cmp rax, -1
    je .done
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .in_flt
    mov [r15 + ctx.cur_line], rax
    mov edx, [r15 + ctx.rows]
    sub edx, 5
    cmp edx, 1
    jge .vh_ok
    mov edx, 1
.vh_ok:
    shr edx, 1
    cmp rax, rdx
    jbe .tz
    sub rax, rdx
    mov [r15 + ctx.top_line], rax
    ret
.tz:
    mov qword [r15 + ctx.top_line], 0
    ret
.in_flt:
    mov [r15 + ctx.filter_cur], rcx
    mov edx, [r15 + ctx.rows]
    sub edx, 5
    cmp edx, 1
    jge .fvh_ok
    mov edx, 1
.fvh_ok:
    shr edx, 1
    cmp rcx, rdx
    jbe .ftz
    sub rcx, rdx
    mov [r15 + ctx.filter_top], rcx
    ret
.ftz:
    mov qword [r15 + ctx.filter_top], 0
.done:
    ret

filter_jump_match:
    push rbx
    push r12
    mov r12, rdi
    mov rax, [r15 + ctx.total_matches]
    test rax, rax
    jz .done
    mov rbx, rax
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    je .in_filter

    mov rdi, [r15 + ctx.cur_line]
    test r12, r12
    js .all_prev
    push rdi
    inc rdi
    call filter_find_nearest_match
    pop r8
    cmp rax, -1
    je .done
    mov [r15 + ctx.cur_match_idx], rax
    push r8
    mov rdi, rax
    call filter_find_match_line
    pop r8
    cmp rax, -1
    je .done
    cmp rbx, 1
    jbe .all_set
    cmp rax, r8
    ja .all_set
    lea rcx, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rcx
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    jmp .all_set
.all_prev:
    push rdi
    lea rdi, [rbx - 1]
    call filter_find_match_line
    pop r8
    cmp rax, -1
    je .done
    cmp rax, r8
    jae .prev_near
    lea rax, [rbx - 1]
    mov [r15 + ctx.cur_match_idx], rax
    jmp .all_go
.prev_near:
    mov rdi, r8
    call filter_find_nearest_match
    cmp rax, 0
    jle .wrap_last
    dec rax
    mov [r15 + ctx.cur_match_idx], rax
    jmp .all_go
.wrap_last:
    lea rax, [rbx - 1]
    mov [r15 + ctx.cur_match_idx], rax
    lea rcx, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rcx
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.all_go:
    mov rdi, [r15 + ctx.cur_match_idx]
    call filter_find_match_line
    cmp rax, -1
    je .done
.all_set:
    mov [r15 + ctx.cur_line], rax
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .c_ok
    mov ecx, 1
.c_ok:
    shr ecx, 1
    cmp rax, rcx
    jbe .tz
    sub rax, rcx
    mov [r15 + ctx.top_line], rax
    jmp .done
.tz:
    mov qword [r15 + ctx.top_line], 0
    jmp .done

.in_filter:
    test r12, r12
    js .f_prev
    mov rcx, [r15 + ctx.filter_cur]
    inc rcx
    cmp rcx, rbx
    jb .f_set
    xor ecx, ecx
    lea rdx, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rdx
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.f_set:
    mov [r15 + ctx.filter_cur], rcx
    mov [r15 + ctx.cur_match_idx], rcx
    jmp .done
.f_prev:
    mov rcx, [r15 + ctx.filter_cur]
    test rcx, rcx
    jz .f_wrap_last
    dec rcx
    jmp .f_set
.f_wrap_last:
    lea rcx, [rbx - 1]
    lea rdx, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rdx
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
    jmp .f_set
.done:
    pop r12
    pop rbx
    ret

filter_jump_next_error:
    mov edi, 0x0F
    mov esi, LVL_BIT_ERR
    jmp filter_jump_next_lvl

filter_jump_next_warn:
    mov edi, 0xF0
    mov esi, LVL_BIT_WARN

filter_jump_next_lvl:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov qword [rsp + 0], 0
    mov [rsp + 16], edi
    mov [rsp + 20], esi
    cmp qword [r15 + ctx.chunk_count], 0
    je .done
    mov rbx, qword [r15 + ctx.flag_arr + va.base]
    test rbx, rbx
    jz .done

    mov rdi, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .start_ok
    cmp qword [r15 + ctx.total_matches], 0
    je .start_ok
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .done
    mov rdi, rax
.start_ok:
    inc rdi
    cmp rdi, [r15 + ctx.total_lines]
    jb .find_cp
    xor edi, edi
    mov qword [rsp + 0], 1
.find_cp:
    mov r13, rdi
    call vp_find_checkpoint
    shl rax, 4
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov r14, [rcx + rax + cp.byte_off]
    sub r14, [r15 + ctx.data_start_offset]
    shr r14, 16

.scan_flags:
    cmp r14, [r15 + ctx.chunk_count]
    jae .try_wrap
    movzx eax, byte [rbx + r14]
    test eax, [rsp + 16]
    jnz .read_chunk
    inc r14
    jmp .scan_flags

.try_wrap:
    cmp qword [rsp + 0], 0
    jne .done
    test r13, r13
    jz .done
    mov qword [rsp + 0], 1
    xor r13d, r13d
    xor r14d, r14d
    jmp .scan_flags

.read_chunk:
    mov rdi, r14
    call filter_find_chunk_start_line
    mov rbp, rax
    mov r12, r14
    shl r12, 16
    add r12, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    test r14, r14
    jz .rc_rd
    dec r12
    inc rdx
.rc_rd:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rcx, r12
    call sys_pread
    cmp rax, 0
    jle .next_chunk
    mov r8, [r15 + ctx.ui_read_buf]
    lea r9, [r8 + rax]
    mov r10, r8
    add r10, CHUNK_SIZE
    test r14, r14
    jz .ll_ok
    inc r10
.ll_ok:
    cmp r10, r9
    jbe .ll_set
    mov r10, r9
.ll_set:
    test r14, r14
    jz .ls
    movzx eax, byte [r8]
    inc r8
    cmp al, 10
    je .ls
    mov r11, r8
.rc_p_nl:
    cmp r11, r9
    jae .rc_p_chk
    cmp byte [r11], 10
    je .rc_p_chk
    inc r11
    jmp .rc_p_nl
.rc_p_chk:
    cmp rbp, r13
    jb .rc_p_next
    mov rsi, r11
    sub rsi, r8
    push r8
    push r9
    push r10
    push r11
    mov rdi, r8
    call query_line_lvl_bit
    pop r11
    pop r10
    pop r9
    pop r8
    test eax, [rsp + 20]
    jnz .found
.rc_p_next:
    mov r8, r11
    cmp r8, r10
    jae .next_chunk
    cmp r8, r9
    jae .next_chunk
    inc r8
    inc rbp
.ls:
    cmp r8, r10
    jae .next_chunk
    mov r11, r8
.fnl:
    cmp r11, r9
    jae .enl
    cmp byte [r11], 10
    je .enl
    inc r11
    jmp .fnl
.enl:
    cmp rbp, r13
    jb .ls_next
    mov rsi, r11
    sub rsi, r8
    push r8
    push r9
    push r10
    push r11
    mov rdi, r8
    call query_line_lvl_bit
    pop r11
    pop r10
    pop r9
    pop r8
    test eax, [rsp + 20]
    jnz .found
.ls_next:
    mov r8, r11
    cmp r8, r9
    jae .next_chunk
    inc r8
    inc rbp
    jmp .ls
.next_chunk:
    inc r14
    jmp .scan_flags

.found:
    cmp qword [rsp + 0], 0
    je .f_no_wrap
    lea rax, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.f_no_wrap:
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov [r15 + ctx.cur_line], rbp
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .fc_ok
    mov ecx, 1
.fc_ok:
    shr ecx, 1
    cmp rbp, rcx
    jbe .ftz
    sub rbp, rcx
    mov [r15 + ctx.top_line], rbp
    jmp .done
.ftz:
    mov qword [r15 + ctx.top_line], 0
.done:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

filter_jump_prev_error:
    mov edi, 0x0F
    mov esi, LVL_BIT_ERR
    jmp filter_jump_prev_lvl

filter_jump_prev_warn:
    mov edi, 0xF0
    mov esi, LVL_BIT_WARN

filter_jump_prev_lvl:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 32
    mov qword [rsp + 0], 0
    mov [rsp + 16], edi
    mov [rsp + 20], esi
    cmp qword [r15 + ctx.chunk_count], 0
    je .done
    cmp qword [r15 + ctx.total_lines], 0
    je .done
    mov rbx, qword [r15 + ctx.flag_arr + va.base]
    test rbx, rbx
    jz .done

    mov rdi, [r15 + ctx.cur_line]
    cmp dword [r15 + ctx.view_mode], MODE_FILTER
    jne .start_ok
    cmp qword [r15 + ctx.total_matches], 0
    je .start_ok
    mov rdi, [r15 + ctx.filter_cur]
    call filter_find_match_line
    cmp rax, -1
    je .done
    mov rdi, rax
.start_ok:
    test rdi, rdi
    jz .wrap_end
    dec rdi
    mov r13, rdi
    call vp_find_checkpoint
    mov rcx, qword [r15 + ctx.cp_arr + va.base]
    mov rdx, [r15 + ctx.cp_count]
.ub_loop:
    inc rax
    cmp rax, rdx
    jae .ub_last
    mov r8, rax
    shl r8, 4
    cmp [rcx + r8 + cp.line_num], r13
    jbe .ub_loop
    mov r14, [rcx + r8 + cp.byte_off]
    sub r14, [r15 + ctx.data_start_offset]
    shr r14, 16
    mov rax, [r15 + ctx.chunk_count]
    dec rax
    cmp r14, rax
    jbe .scan_flags
    mov r14, rax
    jmp .scan_flags
.ub_last:
    mov r14, [r15 + ctx.chunk_count]
    dec r14
    jmp .scan_flags
.wrap_end:
    mov qword [rsp + 0], 1
    mov r13, [r15 + ctx.total_lines]
    dec r13
    mov r14, [r15 + ctx.chunk_count]
    dec r14

.scan_flags:
    movzx eax, byte [rbx + r14]
    test eax, [rsp + 16]
    jnz .read_chunk
    test r14, r14
    jz .try_wrap
    dec r14
    jmp .scan_flags

.try_wrap:
    cmp qword [rsp + 0], 0
    jne .done
    mov qword [rsp + 0], 1
    mov r13, [r15 + ctx.total_lines]
    dec r13
    mov r14, [r15 + ctx.chunk_count]
    dec r14
    jmp .scan_flags

.read_chunk:
    mov qword [rsp + 8], -1
    mov rdi, r14
    call filter_find_chunk_start_line
    mov rbp, rax
    mov r12, r14
    shl r12, 16
    add r12, [r15 + ctx.data_start_offset]
    mov rdx, CHUNK_SIZE + SRCH_READ_PAD
    test r14, r14
    jz .rc_rd
    dec r12
    inc rdx
.rc_rd:
    mov rdi, [r15 + ctx.file_handle_ui]
    mov rsi, [r15 + ctx.ui_read_buf]
    mov rcx, r12
    call sys_pread
    cmp rax, 0
    jle .next_chunk
    mov r8, [r15 + ctx.ui_read_buf]
    lea r9, [r8 + rax]
    mov r10, r8
    add r10, CHUNK_SIZE
    test r14, r14
    jz .ll_ok
    inc r10
.ll_ok:
    cmp r10, r9
    jbe .ll_set
    mov r10, r9
.ll_set:
    test r14, r14
    jz .ls
    movzx eax, byte [r8]
    inc r8
    cmp al, 10
    je .ls
    mov r11, r8
.rc_p_nl:
    cmp r11, r9
    jae .rc_p_chk
    cmp byte [r11], 10
    je .rc_p_chk
    inc r11
    jmp .rc_p_nl
.rc_p_chk:
    cmp rbp, r13
    ja .rc_done
    mov rsi, r11
    sub rsi, r8
    push r8
    push r9
    push r10
    push r11
    mov rdi, r8
    call query_line_lvl_bit
    pop r11
    pop r10
    pop r9
    pop r8
    test eax, [rsp + 20]
    jz .rc_p_next
    mov [rsp + 8], rbp
.rc_p_next:
    mov r8, r11
    cmp r8, r10
    jae .rc_done
    cmp r8, r9
    jae .rc_done
    inc r8
    inc rbp
.ls:
    cmp r8, r10
    jae .rc_done
    cmp rbp, r13
    ja .rc_done
    mov r11, r8
.fnl:
    cmp r11, r9
    jae .enl
    cmp byte [r11], 10
    je .enl
    inc r11
    jmp .fnl
.enl:
    mov rsi, r11
    sub rsi, r8
    push r8
    push r9
    push r10
    push r11
    mov rdi, r8
    call query_line_lvl_bit
    pop r11
    pop r10
    pop r9
    pop r8
    test eax, [rsp + 20]
    jz .ls_next
    mov [rsp + 8], rbp
.ls_next:
    mov r8, r11
    cmp r8, r9
    jae .rc_done
    inc r8
    inc rbp
    jmp .ls
.rc_done:
    mov rax, [rsp + 8]
    cmp rax, -1
    je .next_chunk
    mov rbp, rax
    jmp .found
.next_chunk:
    test r14, r14
    jz .try_wrap
    dec r14
    jmp .scan_flags

.found:
    cmp qword [rsp + 0], 0
    je .f_no_wrap
    lea rax, [ui_str_wrapped]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_wrapped_len
    mov dword [r15 + ctx.status_kind], ST_WARN
.f_no_wrap:
    mov dword [r15 + ctx.view_mode], MODE_ALL
    mov [r15 + ctx.cur_line], rbp
    mov ecx, [r15 + ctx.rows]
    sub ecx, 5
    cmp ecx, 1
    jge .fc_ok
    mov ecx, 1
.fc_ok:
    shr ecx, 1
    cmp rbp, rcx
    jbe .ftz
    sub rbp, rcx
    mov [r15 + ctx.top_line], rbp
    jmp .done
.ftz:
    mov qword [r15 + ctx.top_line], 0
.done:
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
