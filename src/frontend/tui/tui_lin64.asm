TCGETS      = 0x5401
TCSETS      = 0x5402
TIOCGWINSZ  = 0x5413
SA_RESTORER = 0x04000000
SA_RESTART  = 0x10000000
SIGHUP      = 1
SIGINT      = 2
SIGTERM     = 15
SIGWINCH    = 28

; linux needs a tiny trampoline to return from signal handler
tui_sig_restorer:
    mov eax, SYS_rt_sigreturn
    syscall

tui_on_winch:
    push rax
    push rdi
    push rsi
    push rdx
    push rcx
    push r11
    mov rdi, [tui_sig_winch_fd]
    cmp rdi, 0
    jle .done
    call sys_set_event
.done:
    pop r11
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    pop rax
    ret

tui_on_quit:
    push rax
    push rdi
    push rsi
    push rdx
    push rcx
    push r11
    mov rdi, [tui_sig_quit_fd]
    cmp rdi, 0
    jle .done
    call sys_set_event
.done:
    pop r11
    pop rcx
    pop rdx
    pop rsi
    pop rdi
    pop rax
    ret

tui_install_sig:
    sub rsp, 32
    mov [rsp], rsi
    mov qword [rsp + 8], SA_RESTORER or SA_RESTART
    lea rax, [tui_sig_restorer]
    mov [rsp + 16], rax
    mov qword [rsp + 24], 0
    mov rsi, rsp
    xor edx, edx
    mov r10d, 8
    mov eax, SYS_rt_sigaction
    syscall
    add rsp, 32
    ret

tui_init:
    push rbx
    push r12
    mov qword [r15 + ctx.plat_out], 1
    lea rax, [sys_write_stdout]
    mov [r15 + ctx.write_fn], rax
    lea rax, [tui_poll_event]
    mov [r15 + ctx.poll_fn], rax

    sub rsp, 64
    mov edi, 1
    mov esi, TCGETS
    mov rdx, rsp
    mov eax, SYS_ioctl
    syscall
    add rsp, 64
    test rax, rax
    jnz .not_tty

    mov edi, 0
    sub rsp, 64
    mov esi, TCGETS
    mov rdx, rsp
    mov eax, SYS_ioctl
    syscall
    add rsp, 64
    test rax, rax
    jz .stdin_ok

    lea rdi, [lin_dev_tty]
    mov esi, O_RDONLY
    xor edx, edx
    mov eax, SYS_open
    syscall
    cmp rax, -4096
    ja .not_tty
    mov [tui_tty_fd], rax
    jmp .have_tty
.stdin_ok:
    mov qword [tui_tty_fd], 0

.have_tty:
    mov rdi, [tui_tty_fd]
    mov [r15 + ctx.plat_in], rdi
    mov esi, TCGETS
    lea rdx, [tui_orig_termios]
    mov eax, SYS_ioctl
    syscall
    lea rsi, [tui_orig_termios]
    lea rdi, [tui_raw_termios]
    mov ecx, 64
    rep movsb
    and dword [tui_raw_termios + 0], not (0x0002 or 0x0100 or 0x0400 or 0x0020 or 0x0010 or 0x0200 or 0x0040 or 0x0080)
    and dword [tui_raw_termios + 4], not 1
    and dword [tui_raw_termios + 12], not (0x0008 or 0x0002 or 0x0001 or 0x8000)
    mov byte [tui_raw_termios + 17 + 6], 1
    mov byte [tui_raw_termios + 17 + 5], 0
    mov rdi, [tui_tty_fd]
    mov esi, TCSETS
    lea rdx, [tui_raw_termios]
    mov eax, SYS_ioctl
    syscall

    call sys_create_event
    mov [r15 + ctx.plat_wake], rax
    call sys_create_event
    mov [tui_sig_winch_fd], rax
    call sys_create_event
    mov [tui_sig_quit_fd], rax

    mov edi, SIGWINCH
    lea rsi, [tui_on_winch]
    call tui_install_sig
    mov edi, SIGHUP
    lea rsi, [tui_on_quit]
    call tui_install_sig
    mov edi, SIGINT
    lea rsi, [tui_on_quit]
    call tui_install_sig
    mov edi, SIGTERM
    lea rsi, [tui_on_quit]
    call tui_install_sig

    lea rsi, [lin_enter_seq]
    mov edx, lin_enter_seq_len
    mov edi, 1
    call sys_write_handle

    call tui_query_size
    xor eax, eax
    pop r12
    pop rbx
    ret

.not_tty:
    lea rdi, [lin_not_tty]
    mov esi, lin_not_tty_len
    call sys_write_stderr
    mov eax, 1
    pop r12
    pop rbx
    ret

tui_query_size:
    sub rsp, 8
    mov edi, 1
    mov esi, TIOCGWINSZ
    mov rdx, rsp
    mov eax, SYS_ioctl
    syscall
    test rax, rax
    jnz .try_tty
    movzx eax, word [rsp + 2]
    movzx edx, word [rsp + 0]
    test eax, eax
    jz .try_tty
    test edx, edx
    jz .try_tty
    mov [r15 + ctx.cols], eax
    mov [r15 + ctx.rows], edx
    add rsp, 8
    ret
.try_tty:
    mov rdi, [tui_tty_fd]
    cmp rdi, 0
    jle .fallback
    mov esi, TIOCGWINSZ
    mov rdx, rsp
    mov eax, SYS_ioctl
    syscall
    test rax, rax
    jnz .fallback
    movzx eax, word [rsp + 2]
    movzx edx, word [rsp + 0]
    test eax, eax
    jz .fallback
    test edx, edx
    jz .fallback
    mov [r15 + ctx.cols], eax
    mov [r15 + ctx.rows], edx
    add rsp, 8
    ret
.fallback:
    mov dword [r15 + ctx.cols], 80
    mov dword [r15 + ctx.rows], 24
    add rsp, 8
    ret

tui_consume_bytes:
    mov rsi, [tui_in_len]
    sub rsi, rdi
    mov [tui_in_len], rsi
    test rsi, rsi
    jz .done
    lea rsi, [tui_in_buf + rdi]
    lea rdi, [tui_in_buf]
    mov rcx, [tui_in_len]
    rep movsb
.done:
    ret

tui_poll_event:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13d, esi
    xor r14d, r14d
    mov qword [r12 + 0], 0
    mov qword [r12 + 8], 0
    mov qword [r12 + 16], 0
    mov qword [r12 + 24], 0

.try_buf:
    mov rsi, [tui_in_len]
    test rsi, rsi
    jz .do_poll_clr
    lea rdi, [tui_in_buf]
    mov rdx, r12
    xor ecx, ecx
    call tui_input_parse
    test eax, eax
    jz .need_more
    mov qword [tui_esc_deadline], 0
    mov rdi, rax
    call tui_consume_bytes
    cmp dword [r12 + ev.type], UI_EVENT_NONE
    je .try_buf
    mov eax, 1
    jmp .ok

.need_more:
    sub rsp, 16
    mov edi, CLOCK_MONOTONIC
    mov rsi, rsp
    mov eax, SYS_clock_gettime
    syscall
    mov rax, [rsp]
    imul rax, rax, 1000000000
    add rax, [rsp + 8]
    add rsp, 16
    mov rcx, [tui_esc_deadline]
    test rcx, rcx
    jnz .nm_have_dl
    lea rcx, [rax + 25000000]
    mov [tui_esc_deadline], rcx
.nm_have_dl:
    sub rcx, rax
    jle .nm_flush
    test r13d, r13d
    jz .do_poll
    mov rax, rcx
    xor edx, edx
    mov ecx, 1000000
    div ecx
    inc eax
    mov edx, eax
    cmp r13d, -1
    je .poll_go
    cmp r13d, edx
    jge .poll_go
    mov edx, r13d
    jmp .poll_go
.nm_flush:
    mov qword [tui_esc_deadline], 0
    lea rdi, [tui_in_buf]
    mov rsi, [tui_in_len]
    mov rdx, r12
    mov ecx, 1
    call tui_input_parse
    test eax, eax
    jnz .nm_emit
    mov rdi, 1
    call tui_consume_bytes
    jmp .ret_timeout
.nm_emit:
    mov rdi, rax
    call tui_consume_bytes
    mov eax, 1
    jmp .ok

.do_poll_clr:
    mov qword [tui_esc_deadline], 0
.do_poll:
    mov edx, r13d
.poll_go:
    sub rsp, 32
    mov rax, [tui_tty_fd]
    mov [rsp + 0], eax
    mov word [rsp + 4], POLLIN
    mov word [rsp + 6], 0
    mov rax, [r15 + ctx.plat_wake]
    mov [rsp + 8], eax
    mov word [rsp + 12], POLLIN
    mov word [rsp + 14], 0
    mov rax, [tui_sig_winch_fd]
    mov [rsp + 16], eax
    mov word [rsp + 20], POLLIN
    mov word [rsp + 22], 0
    mov rax, [tui_sig_quit_fd]
    mov [rsp + 24], eax
    mov word [rsp + 28], POLLIN
    mov word [rsp + 30], 0
    mov rdi, rsp
    mov esi, 4
    mov r14d, edx
.poll_syscall:
    mov edx, r14d
    mov eax, SYS_poll
    syscall
    cmp rax, EINTR
    je .poll_syscall
    cmp rax, 0
    jle .poll_timeout
    test word [rsp + 30], POLLIN
    jnz .ev_quit
    test word [rsp + 22], POLLIN
    jnz .ev_winch
    test word [rsp + 6], POLLIN
    jnz .ev_read
    test word [rsp + 6], 0x38
    jnz .ev_hup
    test word [rsp + 14], POLLIN
    jnz .ev_wake
    add rsp, 32
    mov dword [r12 + ev.type], UI_EVENT_NONE
    xor eax, eax
    jmp .ok

.ev_hup:
    add rsp, 32
    jmp .ev_eof

.poll_timeout:
    add rsp, 32
    test r13d, r13d
    jz .ret_timeout
    mov rsi, [tui_in_len]
    test rsi, rsi
    jz .ret_timeout
    cmp qword [tui_esc_deadline], 0
    je .pt_flush
    call sys_qpc
    cmp rax, [tui_esc_deadline]
    jb .ret_timeout
.pt_flush:
    mov qword [tui_esc_deadline], 0
    lea rdi, [tui_in_buf]
    mov rsi, [tui_in_len]
    mov rdx, r12
    mov ecx, 1
    call tui_input_parse
    test eax, eax
    jnz .esc_emit
    mov rdi, 1
    call tui_consume_bytes
    jmp .ret_timeout
.esc_emit:
    mov rdi, rax
    call tui_consume_bytes
    mov eax, 1
    jmp .ok
.ret_timeout:
    mov dword [r12 + ev.type], UI_EVENT_NONE
    xor eax, eax
    jmp .ok

.ev_winch:
    add rsp, 32
    mov rdi, [tui_sig_winch_fd]
    call sys_reset_event
    call tui_query_size
    mov dword [r12 + ev.type], UI_EVENT_RESIZE
    mov eax, [r15 + ctx.cols]
    mov [r12 + ev.x], eax
    mov eax, [r15 + ctx.rows]
    mov [r12 + ev.y], eax
    mov eax, 1
    jmp .ok

.ev_quit:
    add rsp, 32
    mov rdi, [tui_sig_quit_fd]
    call sys_reset_event
    mov dword [r12 + ev.type], UI_EVENT_QUIT
    mov eax, 1
    jmp .ok

.ev_wake:
    add rsp, 32
    mov rdi, [r15 + ctx.plat_wake]
    call sys_reset_event
    mov dword [r12 + ev.type], UI_EVENT_WAKE
    mov eax, 1
    jmp .ok

.ev_read:
    add rsp, 32
    mov rbx, [tui_in_len]
    cmp rbx, 1020
    jb .ev_read_go
    mov rdi, 1
    call tui_consume_bytes
    jmp .try_buf
.ev_read_go:
    mov rdi, [tui_tty_fd]
    lea rsi, [tui_in_buf + rbx]
    mov edx, 1024
    sub edx, ebx
    mov eax, SYS_read
    syscall
    cmp rax, EINTR
    je .ev_read_go
    cmp rax, 0
    je .ev_eof
    jl .ret_timeout
    add [tui_in_len], rax
    jmp .try_buf
.ev_eof:
    mov dword [r12 + ev.type], UI_EVENT_QUIT
    mov eax, 1
    jmp .ok

.ok:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

tui_shutdown:
    lea rsi, [lin_exit_seq]
    mov edx, lin_exit_seq_len
    mov edi, 1
    call sys_write_handle
    mov rdi, [tui_tty_fd]
    cmp rdi, 0
    jl .close_fds
    mov esi, TCSETS
    lea rdx, [tui_orig_termios]
    mov eax, SYS_ioctl
    syscall
    cmp rdi, 0
    je .close_fds
    call sys_close
.close_fds:
    mov rdi, [r15 + ctx.plat_wake]
    call sys_close
    mov rdi, [tui_sig_winch_fd]
    call sys_close
    mov rdi, [tui_sig_quit_fd]
    call sys_close
    ret

lin_dev_tty       db '/dev/tty', 0
lin_not_tty       db 'logray: stdout is not a terminal', 10
lin_not_tty_len   = $ - lin_not_tty
lin_enter_seq     db 27,'[?1049h', 27,'[?25l', 27,'[?7l', 27,'[?1000h', 27,'[?1002h', 27,'[?1006h', 27,'[?2004h'
lin_enter_seq_len = $ - lin_enter_seq
lin_exit_seq      db 27,'[?2004l', 27,'[?1006l', 27,'[?1002l', 27,'[?1000l', 27,'[0m', 27,'[?7h', 27,'[?25h', 27,'[?1049l'
lin_exit_seq_len  = $ - lin_exit_seq
