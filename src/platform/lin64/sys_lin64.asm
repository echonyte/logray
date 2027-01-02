SYS_read          = 0
SYS_write         = 1
SYS_open          = 2
SYS_close         = 3
SYS_stat          = 4
SYS_fstat         = 5
SYS_poll          = 7
SYS_mmap          = 9
SYS_mprotect      = 10
SYS_munmap        = 11
SYS_rt_sigaction  = 13
SYS_rt_sigreturn  = 15
SYS_ioctl         = 16
SYS_pread64       = 17
SYS_pwrite64      = 18
SYS_nanosleep     = 35
SYS_getpid        = 39
SYS_clone         = 56
SYS_exit          = 60
SYS_fcntl         = 72
F_DUPFD_CLOEXEC   = 1030
LIN_THREAD_TAG    = 0x4000000000000000
SYS_getcwd        = 79
SYS_rename        = 82
SYS_fsync         = 74
SYS_mkdir         = 83
SYS_unlink        = 87
SYS_readlink      = 89
SYS_fchmod        = 91
SYS_futex         = 202
SYS_getdents64    = 217
SYS_fadvise64     = 221
POSIX_FADV_SEQUENTIAL = 2
SYS_clock_gettime = 228
SYS_exit_group    = 231
SYS_eventfd2      = 290

PROT_NONE            = 0
PROT_READ            = 1
PROT_WRITE           = 2
MAP_PRIVATE          = 2
MAP_ANONYMOUS        = 0x20
O_RDONLY             = 0
O_WRONLY             = 1
O_RDWR               = 2
O_CREAT              = 0x40
O_EXCL               = 0x80
O_TRUNC              = 0x200
O_DIRECTORY          = 0x10000
O_NOFOLLOW           = 0x20000
EEXIST               = -17
POLLIN               = 1
POLLOUT              = 4
EFD_NONBLOCK         = 0x800
EFD_CLOEXEC          = 0x80000
FUTEX_WAIT           = 0
CLOCK_MONOTONIC      = 1
EINTR                = -4
EAGAIN               = -11
TCGETS               = 0x5401
INVALID_HANDLE_VALUE = -1
FILE_TYPE_PIPE       = 3

THREAD_STACK_SZ = 1048576
THREAD_GUARD_SZ = 4096
THREAD_MAP_SZ   = THREAD_STACK_SZ + THREAD_GUARD_SZ
CLONE_FLAGS     = 0x100 or 0x200 or 0x400 or 0x800 or 0x10000 or 0x100000 or 0x200000

sys_alloc:
    push rbx
    mov rbx, rdi
    add rbx, 16
    xor edi, edi
    mov rsi, rbx
    mov edx, PROT_READ or PROT_WRITE
    mov r10d, MAP_PRIVATE or MAP_ANONYMOUS
    mov r8, -1
    xor r9d, r9d
    mov eax, SYS_mmap
    syscall
    cmp rax, -4096
    ja .fail
    mov [rax], rbx
    mov qword [rax + 8], 0
    add rax, 16
    pop rbx
    ret
.fail:
    xor eax, eax
    pop rbx
    ret

sys_free:
    test rdi, rdi
    jz .done
    sub rdi, 16
    mov rsi, [rdi]
    mov eax, SYS_munmap
    syscall
.done:
    ret

sys_vmem_reserve:
    mov rsi, rdi
    xor edi, edi
    xor edx, edx
    mov r10d, MAP_PRIVATE or MAP_ANONYMOUS
    mov r8, -1
    xor r9d, r9d
    mov eax, SYS_mmap
    syscall
    cmp rax, -4096
    ja .fail
    ret
.fail:
    xor eax, eax
    ret

sys_vmem_commit:
    push rdi
    mov edx, PROT_READ or PROT_WRITE
    mov eax, SYS_mprotect
    syscall
    pop rdi
    test rax, rax
    jnz .fail
    mov rax, rdi
    ret
.fail:
    xor eax, eax
    ret

sys_vmem_free:
    test rdi, rdi
    jz .done
    mov eax, SYS_munmap
    syscall
.done:
    ret

sys_write_handle:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
.loop:
    test r13, r13
    jz .ok
    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    mov eax, SYS_write
    syscall
    cmp rax, EINTR
    je .loop
    cmp rax, EAGAIN
    je .wait_out
    test rax, rax
    jle .fail
    add r12, rax
    sub r13, rax
    jmp .loop
.wait_out:
    sub rsp, 8
    mov [rsp], ebx
    mov word [rsp + 4], POLLOUT
    mov word [rsp + 6], 0
    mov rdi, rsp
    mov esi, 1
    mov edx, -1
    mov eax, SYS_poll
    syscall
    add rsp, 8
    cmp rax, EINTR
    je .wait_out
    test rax, rax
    jle .fail
    jmp .loop
.ok:
    xor eax, eax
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

sys_write_stdout:
    mov rdx, rsi
    mov rsi, rdi
    mov edi, 1
    jmp sys_write_handle

sys_write_stderr:
    mov rdx, rsi
    mov rsi, rdi
    mov edi, 2
    jmp sys_write_handle

sys_get_stdin_type:
    sub rsp, 160
    xor edi, edi
    mov esi, TCGETS
    mov rdx, rsp
    mov eax, SYS_ioctl
    syscall
    test rax, rax
    jz .is_tty
    xor edi, edi
    mov rsi, rsp
    mov eax, SYS_fstat
    syscall
    test rax, rax
    jnz .unknown
    mov eax, [rsp + 24]
    and eax, 0xF000
    cmp eax, 0x1000
    je .is_pipe
    cmp eax, 0x8000
    je .is_pipe
.unknown:
    xor eax, eax
    add rsp, 160
    ret
.is_tty:
    mov eax, 2
    add rsp, 160
    ret
.is_pipe:
    mov eax, FILE_TYPE_PIPE
    add rsp, 160
    ret

sys_read_stdin:
    push rbx
    push r12
    push r13
    sub rsp, 16
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    test r13, r13
    jle .do_read
    mov dword [rsp], 0
    mov word [rsp + 4], POLLIN
    mov dword [rsp + 8], r13d
    mov word [rsp + 12], POLLIN
.poll_retry:
    mov word [rsp + 6], 0
    mov word [rsp + 14], 0
    mov rdi, rsp
    mov esi, 2
    mov edx, -1
    mov eax, SYS_poll
    syscall
    cmp rax, EINTR
    je .poll_retry
    cmp rax, 0
    jle .eof
    test word [rsp + 14], POLLIN or 0x38
    jnz .eof
    test word [rsp + 6], POLLIN or 0x38
    jz .poll_retry
.do_read:
    xor edi, edi
    mov rsi, rbx
    mov rdx, r12
.retry:
    mov eax, SYS_read
    syscall
    cmp rax, EINTR
    je .retry
    test rax, rax
    jle .eof
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret
.eof:
    xor eax, eax
    add rsp, 16
    pop r13
    pop r12
    pop rbx
    ret

lin_ensure_nonzero_fd:
    test rax, rax
    jnz .ok
    push rbx
    xor edi, edi
    mov esi, F_DUPFD_CLOEXEC
    mov edx, 3
    mov eax, SYS_fcntl
    syscall
    mov rbx, rax
    xor edi, edi
    mov eax, SYS_close
    syscall
    mov rax, rbx
    pop rbx
.ok:
    ret

sys_open_ro_u8:
    mov esi, O_RDONLY
    xor edx, edx
    mov eax, SYS_open
    syscall
    cmp rax, -4096
    ja .fail
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail
    push rax
    sub rsp, 160
    mov rdi, rax
    mov rsi, rsp
    mov eax, SYS_fstat
    syscall
    test rax, rax
    jnz .st_ok
    mov eax, [rsp + 24]
    and eax, 0xF000
    cmp eax, 0x4000
    je .is_dir
.st_ok:
    add rsp, 160
    pop rax
    push rax
    mov rdi, rax
    xor esi, esi
    xor edx, edx
    mov r10d, POSIX_FADV_SEQUENTIAL
    mov eax, SYS_fadvise64
    syscall
    pop rax
    ret
.is_dir:
    add rsp, 160
    pop rdi
    mov eax, SYS_close
    syscall
.fail:
    mov rax, INVALID_HANDLE_VALUE
    ret

sys_open_cur_ro:
    mov rdi, [r15 + ctx.file_path_u8]
    jmp sys_open_ro_u8

sys_unlink_u8:
    sub rsp, 1024
    test rsi, rsi
    jz .fail
    mov rcx, rsi
    cmp rcx, 1020
    jbe .ok
    mov rcx, 1020
.ok:
    mov rsi, rdi
    mov rdi, rsp
    rep movsb
    mov byte [rdi], 0
    mov rdi, rsp
    mov eax, SYS_unlink
    syscall
    add rsp, 1024
    test rax, rax
    js .fail2
    xor eax, eax
    ret
.fail:
    add rsp, 1024
.fail2:
    mov eax, -1
    ret

sys_rename_replace_u8:
    sub rsp, 2048
    test rsi, rsi
    jz .fail
    test rcx, rcx
    jz .fail
    cmp rsi, 1020
    jbe .s_ok
    mov rsi, 1020
.s_ok:
    cmp rcx, 1020
    jbe .d_ok
    mov rcx, 1020
.d_ok:
    mov r8, rdx
    mov r9, rcx
    mov rcx, rsi
    mov rsi, rdi
    mov rdi, rsp
    rep movsb
    mov byte [rdi], 0
    mov rcx, r9
    mov rsi, r8
    lea rdi, [rsp + 1024]
    rep movsb
    mov byte [rdi], 0
    mov rdi, rsp
    lea rsi, [rsp + 1024]
    mov eax, SYS_rename
    syscall
    add rsp, 2048
    test rax, rax
    js .fail2
    xor eax, eax
    ret
.fail:
    add rsp, 2048
.fail2:
    mov eax, -1
    ret

sys_open_create_u8:
    sub rsp, 1024
    mov rcx, rsi
    cmp rcx, 1020
    jbe .ok
    mov rcx, 1020
.ok:
    mov rsi, rdi
    mov rdi, rsp
    rep movsb
    mov byte [rdi], 0
    mov rdi, rsp
    mov esi, O_WRONLY or O_CREAT or O_TRUNC
    mov edx, 0644o
    mov eax, SYS_open
    syscall
    add rsp, 1024
    cmp rax, -4096
    ja .fail
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    ret

sys_close:
    cmp rdi, 0
    jle .done
    bt rdi, 62
    jc .done
    mov eax, SYS_close
    syscall
.done:
    ret

sys_file_size:
    sub rsp, 144
    mov rsi, rsp
    mov eax, SYS_fstat
    syscall
    test rax, rax
    jnz .fail
    mov rax, [rsp + 48]
    add rsp, 144
    ret
.fail:
    add rsp, 144
    mov rax, -1
    ret

sys_pread:
    mov r10, rcx
.retry:
    mov eax, SYS_pread64
    syscall
    cmp rax, EINTR
    je .retry
    test rax, rax
    js .fail
    ret
.fail:
    mov rax, -1
    ret

sys_pwrite:
    mov r10, rcx
.retry:
    mov eax, SYS_pwrite64
    syscall
    cmp rax, EINTR
    je .retry
    test rax, rax
    js .fail
    ret
.fail:
    mov rax, -1
    ret

sys_create_event:
    xor edi, edi
    mov esi, EFD_NONBLOCK or EFD_CLOEXEC
    mov eax, SYS_eventfd2
    syscall
    cmp rax, -4096
    ja .fail
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail
    ret
.fail:
    xor eax, eax
    ret

sys_set_event:
    sub rsp, 8
    mov qword [rsp], 1
.retry:
    mov rsi, rsp
    mov edx, 8
    mov eax, SYS_write
    syscall
    cmp rax, EINTR
    je .retry
    add rsp, 8
    ret

sys_reset_event:
    sub rsp, 8
.retry:
    mov rsi, rsp
    mov edx, 8
    mov eax, SYS_read
    syscall
    cmp rax, EINTR
    je .retry
    add rsp, 8
    ret

sys_sleep_ms:
    sub rsp, 16
    mov rax, rdi
    xor edx, edx
    mov ecx, 1000
    div rcx
    mov [rsp], rax
    imul rdx, rdx, 1000000
    mov [rsp + 8], rdx
.retry:
    mov rdi, rsp
    mov rsi, rsp
    mov eax, SYS_nanosleep
    syscall
    cmp rax, EINTR
    je .retry
    add rsp, 16
    ret

sys_qpc:
    sub rsp, 16
    mov edi, CLOCK_MONOTONIC
    mov rsi, rsp
    mov eax, SYS_clock_gettime
    syscall
    mov rax, [rsp]
    imul rax, rax, 1000000000
    add rax, [rsp + 8]
    add rsp, 16
    ret

sys_qpf:
    mov rax, 1000000000
    ret

sys_create_thread:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    xor edi, edi
    mov esi, THREAD_MAP_SZ
    mov edx, PROT_READ or PROT_WRITE
    mov r10d, MAP_PRIVATE or MAP_ANONYMOUS
    mov r8, -1
    xor r9d, r9d
    mov eax, SYS_mmap
    syscall
    cmp rax, -4096
    ja .fail
    mov rbx, rax
    mov rdi, rbx
    mov esi, THREAD_GUARD_SZ
    xor edx, edx
    mov eax, SYS_mprotect
    syscall
    lea rsi, [rbx + THREAD_MAP_SZ - 32]
    mov dword [rsi], 1
    mov [rsi + 8], r12
    mov [rsi + 16], r13
    mov edi, CLONE_FLAGS
    mov rdx, rsi
    mov r10, rsi
    xor r8d, r8d
    mov eax, SYS_clone
    syscall
    test rax, rax
    js .fail_unmap
    jz .child
    mov rax, LIN_THREAD_TAG
    or rax, rbx
    pop r13
    pop r12
    pop rbx
    ret
.child:
    mov rdi, [rsp + 16]
    mov rcx, rdi
    mov rax, [rsp + 8]
    and rsp, -16
    call rax
    xor edi, edi
    mov eax, SYS_exit
    syscall
.fail_unmap:
    mov rdi, rbx
    mov esi, THREAD_MAP_SZ
    mov eax, SYS_munmap
    syscall
.fail:
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

sys_wait_handle:
    bt rdi, 62
    jc .join_thread
    push rbx
    push r12
    mov rbx, rdi
    mov r12d, esi
.poll_retry:
    sub rsp, 8
    mov [rsp], ebx
    mov word [rsp + 4], POLLIN
    mov word [rsp + 6], 0
    mov rdi, rsp
    mov esi, 1
    mov edx, r12d
    mov eax, SYS_poll
    syscall
    add rsp, 8
    cmp rax, EINTR
    je .poll_retry
    test eax, eax
    jle .ev_to
    mov rdi, rbx
    call sys_reset_event
    xor eax, eax
    pop r12
    pop rbx
    ret
.ev_to:
    mov eax, 1
    pop r12
    pop rbx
    ret
.join_thread:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    btr rbx, 62
    mov r13d, esi
    lea r12, [rbx + THREAD_MAP_SZ - 32]
    cmp r13d, -1
    jne .wait_timed
.wait_inf:
    mov edx, [r12]
    test edx, edx
    jz .joined
    mov rdi, r12
    mov esi, FUTEX_WAIT
    xor r10d, r10d
    xor r8d, r8d
    xor r9d, r9d
    mov eax, SYS_futex
    syscall
    jmp .wait_inf
.wait_timed:
    mov edx, [r12]
    test edx, edx
    jz .joined
    sub rsp, 16
    mov eax, r13d
    xor edx, edx
    mov ecx, 1000
    div ecx
    mov [rsp], rax
    imul rdx, rdx, 1000000
    mov [rsp + 8], rdx
    mov rdi, r12
    mov esi, FUTEX_WAIT
    mov edx, [r12]
    test edx, edx
    jz .joined_sp
    mov r10, rsp
    xor r8d, r8d
    xor r9d, r9d
    mov eax, SYS_futex
    syscall
    add rsp, 16
    cmp dword [r12], 0
    je .joined
    mov eax, 1
    pop r13
    pop r12
    pop rbx
    ret
.joined_sp:
    add rsp, 16
.joined:
    mov rdi, rbx
    mov esi, THREAD_MAP_SZ
    mov eax, SYS_munmap
    syscall
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

sys_cancel_thread_io:
    ret

sys_sync_handle:
.retry:
    mov eax, SYS_fsync
    syscall
    cmp rax, EINTR
    je .retry
    test rax, rax
    js .fail
    xor eax, eax
    ret
.fail:
    mov rax, -1
    ret

sys_exit:
    mov eax, SYS_exit_group
    syscall

sys_env_get:
    push rbx
    mov rbx, [lin_envp]
    test rbx, rbx
    jz .none
.loop:
    mov r8, [rbx]
    test r8, r8
    jz .none
    xor ecx, ecx
.cmp:
    cmp rcx, rsi
    je .chk_eq
    mov al, [r8 + rcx]
    cmp al, [rdi + rcx]
    jne .next
    inc rcx
    jmp .cmp
.chk_eq:
    cmp byte [r8 + rcx], '='
    jne .next
    lea rax, [r8 + rcx + 1]
    pop rbx
    ret
.next:
    add rbx, 8
    jmp .loop
.none:
    xor eax, eax
    pop rbx
    ret

sys_copy_cstr_lim:
    xor ecx, ecx
.loop:
    cmp ecx, edx
    jae .done
    mov al, [rsi + rcx]
    test al, al
    jz .done
    mov [rdi + rcx], al
    inc rcx
    jmp .loop
.done:
    mov eax, ecx
    ret

sys_copy_cstr:
    mov edx, 960
    jmp sys_copy_cstr_lim

sys_config_build_path:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r13d, esi
    lea rdi, [lin_env_xdg]
    mov esi, lin_env_xdg_len
    call sys_env_get
    test rax, rax
    jz .use_home
    cmp byte [rax], 0
    je .use_home
    mov rsi, rax
    mov rdi, rbx
    call sys_copy_cstr
    mov r12d, eax
    test r13d, r13d
    jz .add_app
    mov byte [rbx + r12], 0
    mov rdi, rbx
    mov esi, 0700o
    mov eax, SYS_mkdir
    syscall
    jmp .add_app
.use_home:
    lea rdi, [lin_env_home]
    mov esi, lin_env_home_len
    call sys_env_get
    test rax, rax
    jz .fail
    cmp byte [rax], 0
    je .fail
    mov rsi, rax
    mov rdi, rbx
    call sys_copy_cstr
    mov r12d, eax
    lea rsi, [lin_cfg_dot]
    lea rdi, [rbx + r12]
    call sys_copy_cstr
    add r12d, eax
    test r13d, r13d
    jz .add_app
    mov byte [rbx + r12], 0
    mov rdi, rbx
    mov esi, 0700o
    mov eax, SYS_mkdir
    syscall
.add_app:
    lea rsi, [lin_cfg_dir]
    lea rdi, [rbx + r12]
    call sys_copy_cstr
    add r12d, eax
    test r13d, r13d
    jz .add_file
    mov byte [rbx + r12], 0
    mov rdi, rbx
    mov esi, 0700o
    mov eax, SYS_mkdir
    syscall
.add_file:
    lea rsi, [lin_cfg_file]
    lea rdi, [rbx + r12]
    call sys_copy_cstr
    add r12d, eax
    mov byte [rbx + r12], 0
    mov eax, r12d
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret

sys_config_open_ro:
    sub rsp, 1024
    mov rdi, rsp
    xor esi, esi
    call sys_config_build_path
    test eax, eax
    jz .fail
    mov rdi, rsp
    call sys_open_ro_u8
    add rsp, 1024
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    add rsp, 1024
    ret

sys_config_open_create:
    sub rsp, 1024
    mov rdi, rsp
    mov esi, 1
    call sys_config_build_path
    test eax, eax
    jz .fail
    mov rdi, rsp
    mov esi, O_WRONLY or O_CREAT or O_TRUNC
    mov edx, 0600o
    mov eax, SYS_open
    syscall
    add rsp, 1024
    cmp rax, -4096
    ja .fail2
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail2
    ret
.fail:
    add rsp, 1024
.fail2:
    mov rax, INVALID_HANDLE_VALUE
    ret

sys_open_spool_file:
    push rbx
    push r12
    push r13
    mov r13d, 8
.sp_retry:
    lea rbx, [lin_spool_path]
    lea rdi, [lin_env_tmp]
    mov esi, lin_env_tmp_len
    call sys_env_get
    test rax, rax
    jz .def_tmp
    cmp byte [rax], 0
    jne .have_tmp
.def_tmp:
    lea rax, [lin_tmp_def]
.have_tmp:
    mov rsi, rax
    mov rdi, rbx
    mov edx, 460
    call sys_copy_cstr_lim
    mov r12d, eax
    lea rsi, [lin_spool_pfx]
    lea rdi, [rbx + r12]
    call sys_copy_cstr
    add r12d, eax
    mov eax, SYS_getpid
    syscall
    push rax
    call sys_qpc
    pop rdx
    xor eax, edx
    xor eax, r13d
    mov rcx, 8
.hex:
    rol eax, 4
    mov edx, eax
    and edx, 0x0F
    cmp edx, 10
    jb .hd
    add edx, 'a' - 10
    jmp .hs
.hd:
    add edx, '0'
.hs:
    mov [rbx + r12], dl
    inc r12d
    dec rcx
    jnz .hex
    lea rsi, [lin_spool_ext]
    lea rdi, [rbx + r12]
    call sys_copy_cstr
    add r12d, eax
    mov byte [rbx + r12], 0

    mov rdi, rbx
    mov esi, O_RDWR or O_CREAT or O_EXCL
    mov edx, 0600o
    mov eax, SYS_open
    syscall
    cmp rax, EEXIST
    jne .sp_opened
    dec r13d
    jnz .sp_retry
    jmp .fail
.sp_opened:
    cmp rax, -4096
    ja .fail
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail
    push rax
    mov rdi, [r15 + ctx.file_path_u8]
    mov rsi, rbx
    mov ecx, r12d
    mov [r15 + ctx.file_path_u8_len], ecx
    rep movsb
    mov byte [rdi], 0
    pop rax
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    pop r13
    pop r12
    pop rbx
    ret

sys_unlink_spool_file:
    lea rdi, [lin_spool_path]
    mov eax, SYS_unlink
    syscall
    ret

sys_prepare_save_target_u8:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 1024
    test rsi, rsi
    jz .fail
    mov rbx, rdx
    mov rbp, rcx
    dec rbp
    cmp rbp, 1000
    jbe .cap_ok
    mov rbp, 1000
.cap_ok:
    cmp byte [rdi], '~'
    jne .cp_init
    cmp rsi, 1
    je .exp_t
    cmp byte [rdi + 1], '/'
    jne .cp_init
.exp_t:
    push rdi
    push rsi
    lea rdi, [lin_env_home]
    mov esi, lin_env_home_len
    call sys_env_get
    pop rsi
    pop rdi
    test rax, rax
    jz .cp_init
    cmp byte [rax], 0
    je .cp_init
    push rdi
    push rsi
    mov rsi, rax
    mov rdi, rbx
    mov edx, ebp
    call sys_copy_cstr_lim
    mov r12d, eax
    pop rsi
    pop rdi
    dec rsi
    inc rdi
    test rsi, rsi
    jz .t_nul
    mov rcx, rbp
    sub rcx, r12
    jbe .t_nul
    cmp rcx, rsi
    jbe .t_cp
    mov rcx, rsi
.t_cp:
    push rcx
    mov rsi, rdi
    lea rdi, [rbx + r12]
    rep movsb
    pop rcx
    add r12d, ecx
.t_nul:
    mov byte [rbx + r12], 0
    jmp .res_loop
.cp_init:
    cmp rsi, rbp
    ja .fail
    mov r12, rsi
    mov rcx, rsi
    mov rsi, rdi
    mov rdi, rbx
    rep movsb
    mov byte [rbx + r12], 0
.res_loop:
    mov r14d, 8
.hop:
    test r14d, r14d
    jz .done
    dec r14d
    mov rdi, rbx
    mov rsi, rsp
    mov edx, 1000
    mov eax, SYS_readlink
    syscall
    cmp rax, 0
    jle .done
    mov r13, rax
    cmp byte [rsp], '/'
    jne .rel
    cmp r13, rbp
    ja .done
    mov rcx, r13
    mov rsi, rsp
    mov rdi, rbx
    rep movsb
    mov r12, r13
    mov byte [rbx + r12], 0
    jmp .hop
.rel:
    mov rcx, r12
.find_sl:
    test rcx, rcx
    jz .rel_join
    dec rcx
    cmp byte [rbx + rcx], '/'
    jne .find_sl
    inc rcx
.rel_join:
    lea rax, [rcx + r13]
    cmp rax, rbp
    ja .done
    push rcx
    lea rdi, [rbx + rcx]
    mov rsi, rsp
    add rsi, 8
    mov rcx, r13
    rep movsb
    pop rcx
    lea r12, [rcx + r13]
    mov byte [rbx + r12], 0
    jmp .hop
.done:
    mov rax, r12
    add rsp, 1024
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail:
    xor eax, eax
    add rsp, 1024
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

sys_open_save_tmp_u8:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    sub rsp, 1024 + 160
    mov r12, rdi
    mov r13, rsi
    mov rbx, rdx
    mov rbp, rcx
    cmp r13, 980
    ja .fail

    mov rcx, r13
    mov rsi, r12
    mov rdi, rsp
    rep movsb
    mov byte [rdi], 0
    mov rdi, rsp
    lea rsi, [rsp + 1024]
    mov eax, SYS_stat
    syscall
    mov r14d, 0644o
    test rax, rax
    jnz .mode_ok
    mov r14d, [rsp + 1024 + 24]
    and r14d, 07777o
.mode_ok:
    mov dword [rsp + 1024 + 152], 8
.retry:
    lea rax, [r13 + 20]
    cmp rax, rbp
    jae .fail
    mov rcx, r13
    mov rsi, r12
    mov rdi, rbx
    rep movsb
    lea rsi, [lin_save_pfx]
    mov ecx, lin_save_pfx_len
    rep movsb
    push rdi
    mov eax, SYS_getpid
    syscall
    push rax
    call sys_qpc
    pop rdx
    xor eax, edx
    xor eax, [rsp + 8 + 1024 + 152]
    pop rdi
    mov ecx, 8
.hex:
    rol eax, 4
    mov edx, eax
    and edx, 0x0F
    cmp edx, 10
    jb .hd
    add edx, 'a' - 10
    jmp .hs
.hd:
    add edx, '0'
.hs:
    mov [rdi], dl
    inc rdi
    dec rcx
    jnz .hex
    lea rsi, [lin_spool_ext]
    mov ecx, 4
    rep movsb
    mov byte [rdi], 0
    sub rdi, rbx
    mov [rsp + 1024 + 144], rdi

    mov rdi, rbx
    mov esi, O_WRONLY or O_CREAT or O_EXCL or O_NOFOLLOW
    mov edx, r14d
    mov eax, SYS_open
    syscall
    cmp rax, EEXIST
    jne .opened
    dec dword [rsp + 1024 + 152]
    jnz .retry
    jmp .fail
.opened:
    cmp rax, -4096
    ja .fail
    call lin_ensure_nonzero_fd
    cmp rax, -4096
    ja .fail
    mov rbp, rax
    mov rdi, rbp
    mov esi, r14d
    mov eax, SYS_fchmod
    syscall
    mov rax, rbp
    mov rdx, [rsp + 1024 + 144]
    add rsp, 1024 + 160
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    xor edx, edx
    add rsp, 1024 + 160
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

sys_clipboard_get_u8:
    mov rax, [lin_clip_len]
    test rax, rax
    jz .empty
    mov rcx, [lin_clip_ptr]
    test rcx, rcx
    jz .empty
    cmp rax, rsi
    jbe .cp
    mov rax, rsi
.cp:
    push rax
    mov rsi, rcx
    mov rcx, rax
    rep movsb
    pop rax
    ret
.empty:
    xor eax, eax
    ret

sys_clipboard_set_u8:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    cmp r13, 16777216
    jbe .cl_lim
    mov r13, 16777216
.cl_lim:
    test r13, r13
    jz .store_zero
    cmp r13, [lin_clip_cap]
    jbe .store_cp
    mov rdi, [lin_clip_ptr]
    test rdi, rdi
    jz .cl_alloc
    call sys_free
    mov qword [lin_clip_ptr], 0
    mov qword [lin_clip_cap], 0
.cl_alloc:
    mov rdi, r13
    cmp rdi, 65536
    jae .cl_asz
    mov edi, 65536
.cl_asz:
    mov rbx, rdi
    call sys_alloc
    test rax, rax
    jz .osc52
    mov [lin_clip_ptr], rax
    mov [lin_clip_cap], rbx
.store_cp:
    mov rdi, [lin_clip_ptr]
    mov rsi, r12
    mov rcx, r13
    rep movsb
.store_zero:
    mov [lin_clip_len], r13
.osc52:
    mov r14, [r15 + ctx.scratch_buf]
    test r14, r14
    jz .fail
    test r13, r13
    jz .osc_src_ok
    mov rax, [lin_clip_ptr]
    test rax, rax
    jz .osc_chk_alias
    mov r12, rax
    jmp .osc_src_ok
.osc_chk_alias:
    cmp r12, r14
    je .fail
.osc_src_ok:
    mov byte [r14 + 0], 27
    mov byte [r14 + 1], ']'
    mov byte [r14 + 2], '5'
    mov byte [r14 + 3], '2'
    mov byte [r14 + 4], ';'
    mov byte [r14 + 5], 'c'
    mov byte [r14 + 6], ';'
    lea rdi, [r14 + 7]
    xor rcx, rcx
.b64_loop:
    cmp rcx, r13
    jae .b64_done
    lea rax, [rdi + 4]
    sub rax, r14
    cmp rax, 4088
    jae .b64_done
    movzx r8d, byte [r12 + rcx]
    shl r8d, 16
    xor r9d, r9d
    inc rcx
    cmp rcx, r13
    jae .b64_enc
    movzx eax, byte [r12 + rcx]
    shl eax, 8
    or r8d, eax
    inc r9d
    inc rcx
    cmp rcx, r13
    jae .b64_enc
    movzx eax, byte [r12 + rcx]
    or r8d, eax
    inc r9d
    inc rcx
.b64_enc:
    lea rsi, [lin_b64_tbl]
    mov eax, r8d
    shr eax, 18
    and eax, 63
    mov al, [rsi + rax]
    mov [rdi], al
    mov eax, r8d
    shr eax, 12
    and eax, 63
    mov al, [rsi + rax]
    mov [rdi + 1], al
    mov byte [rdi + 2], '='
    cmp r9d, 1
    jb .b64_eq
    mov eax, r8d
    shr eax, 6
    and eax, 63
    mov al, [rsi + rax]
    mov [rdi + 2], al
.b64_eq:
    mov byte [rdi + 3], '='
    cmp r9d, 2
    jb .b64_adv
    mov eax, r8d
    and eax, 63
    mov al, [rsi + rax]
    mov [rdi + 3], al
.b64_adv:
    add rdi, 4
    jmp .b64_loop
.b64_done:
    mov byte [rdi], 7
    inc rdi
    sub rdi, r14
    mov rsi, rdi
    mov rdi, r14
    call sys_write_stdout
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

lin_b64_tbl   db 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
lin_env_xdg   db 'XDG_CONFIG_HOME'
lin_env_xdg_len = $ - lin_env_xdg
lin_env_home  db 'HOME'
lin_env_home_len = $ - lin_env_home
lin_env_tmp   db 'TMPDIR'
lin_env_tmp_len = $ - lin_env_tmp
lin_tmp_def   db '/tmp', 0
lin_cfg_dot   db '/.config', 0
lin_cfg_dir   db '/logray', 0
lin_cfg_file  db '/recent.txt', 0
lin_spool_pfx db '/logray_', 0
lin_spool_ext db '.tmp', 0
lin_save_pfx  db '.logray.'
lin_save_pfx_len = $ - lin_save_pfx
