STD_OUTPUT_HANDLE = -11
STD_ERROR_HANDLE  = -12
MEM_COMMIT        = 0x1000
MEM_RESERVE       = 0x2000
MEM_RELEASE       = 0x8000
PAGE_NOACCESS     = 0x01
PAGE_READWRITE    = 0x04

GENERIC_READ      = 0x80000000
FILE_SHARE_READ   = 1
FILE_SHARE_WRITE  = 2
FILE_SHARE_DELETE = 4
OPEN_EXISTING     = 3
FILE_ATTRIBUTE_NORMAL = 0x80
FILE_FLAG_SEQUENTIAL_SCAN = 0x08000000
MOVEFILE_REPLACE_EXISTING = 1
INVALID_HANDLE_VALUE  = -1

sys_alloc:
    win_enter 0
    mov rdx, rdi
    xor ecx, ecx
    mov r8d, MEM_COMMIT or MEM_RESERVE
    mov r9d, PAGE_READWRITE
    call [imp_VirtualAlloc]
    win_leave
    ret

sys_vmem_reserve:
    win_enter 0
    mov rdx, rdi
    xor ecx, ecx
    mov r8d, MEM_RESERVE
    mov r9d, PAGE_NOACCESS
    call [imp_VirtualAlloc]
    win_leave
    ret

sys_vmem_commit:
    win_enter 0
    mov rcx, rdi
    mov rdx, rsi
    mov r8d, MEM_COMMIT
    mov r9d, PAGE_READWRITE
    call [imp_VirtualAlloc]
    win_leave
    ret

sys_free:
    win_enter 0
    mov rcx, rdi
    xor edx, edx
    mov r8d, MEM_RELEASE
    call [imp_VirtualFree]
    win_leave
    ret

sys_vmem_free:
    jmp sys_free

sys_open_cur_ro:
    mov rdi, [r15 + ctx.file_path_w]
    jmp sys_open_ro_w

sys_u8_to_w:
    push r12
    push r13
    mov r12, rdx
    xor r13d, r13d
.u_loop:
    test rsi, rsi
    jz .u_done
    cmp r13d, ecx
    jae .u_done
    push rcx
    call utf8_decode_one
    pop rcx
    add rdi, rdx
    sub rsi, rdx
    cmp eax, 0xFFFF
    ja .u_surr
    mov [r12 + r13 * 2], ax
    inc r13d
    jmp .u_loop
.u_surr:
    cmp eax, 0x10FFFF
    ja .u_repl
    lea r8d, [r13d + 1]
    cmp r8d, ecx
    jae .u_done
    sub eax, 0x10000
    mov edx, eax
    shr edx, 10
    add edx, 0xD800
    mov [r12 + r13 * 2], dx
    and eax, 0x3FF
    add eax, 0xDC00
    mov [r12 + r13 * 2 + 2], ax
    add r13d, 2
    jmp .u_loop
.u_repl:
    mov word [r12 + r13 * 2], '?'
    inc r13d
    jmp .u_loop
.u_done:
    mov word [r12 + r13 * 2], 0
    mov eax, r13d
    pop r13
    pop r12
    ret

sys_unlink_u8:
    sub rsp, 1024 + 8
    mov rdx, rsp
    mov ecx, 511
    call sys_u8_to_w
    test eax, eax
    jz .fail
    mov rdi, rsp
    call sys_delete_file_w
    add rsp, 1024 + 8
    test eax, eax
    jz .fail2
    xor eax, eax
    ret
.fail:
    add rsp, 1024 + 8
.fail2:
    mov eax, -1
    ret

sys_move_file_replace_w:
    win_enter 0
    mov rcx, rdi
    mov rdx, rsi
    mov r8d, MOVEFILE_REPLACE_EXISTING
    call [imp_MoveFileExW]
    win_leave
    ret

sys_rename_replace_u8:
    push rbx
    push r12
    sub rsp, 2048 + 8
    mov rbx, rdx
    mov r12, rcx
    mov rdx, rsp
    mov ecx, 511
    call sys_u8_to_w
    test eax, eax
    jz .fail
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [rsp + 1024]
    mov ecx, 511
    call sys_u8_to_w
    test eax, eax
    jz .fail
    mov rdi, rsp
    lea rsi, [rsp + 1024]
    call sys_move_file_replace_w
    add rsp, 2048 + 8
    pop r12
    pop rbx
    test eax, eax
    jz .fail2
    xor eax, eax
    ret
.fail:
    add rsp, 2048 + 8
    pop r12
    pop rbx
.fail2:
    mov eax, -1
    ret

sys_open_create_u8:
    sub rsp, 1024 + 8
    mov rdx, rsp
    mov ecx, 511
    call sys_u8_to_w
    mov rdi, rsp
    call sys_open_create_w
    add rsp, 1024 + 8
    ret

sys_open_create_new_u8:
    sub rsp, 1024 + 8
    mov rdx, rsp
    mov ecx, 511
    call sys_u8_to_w
    mov rdi, rsp
    call sys_open_create_new_w
    add rsp, 1024 + 8
    ret

sys_get_pid:
    win_enter 0
    call [imp_GetCurrentProcessId]
    win_leave
    ret

sys_sync_handle:
    win_enter 0
    mov rcx, rdi
    call [imp_FlushFileBuffers]
    test eax, eax
    jz .fail
    xor eax, eax
    win_leave
    ret
.fail:
    mov rax, -1
    win_leave
    ret

sys_prepare_save_target_u8:
    test rsi, rsi
    jz .fail
    cmp rsi, rcx
    jae .fail
    mov rax, rsi
    push rax
    mov rcx, rsi
    mov rsi, rdi
    mov rdi, rdx
    rep movsb
    mov byte [rdi], 0
    pop rax
    ret
.fail:
    xor eax, eax
    ret

sys_open_save_tmp_u8:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov rbx, rdx
    mov rbp, rcx
    lea rax, [r13 + 20]
    cmp rax, rbp
    jae .fail
    mov r14d, 8
.retry:
    mov rcx, r13
    mov rsi, r12
    mov rdi, rbx
    rep movsb
    lea rsi, [win_save_pfx]
    mov ecx, 8
    rep movsb
    push rdi
    call sys_get_pid
    push rax
    call sys_qpc
    pop rdx
    xor eax, edx
    xor eax, r14d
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
    lea rsi, [win_save_sfx]
    mov ecx, 4
    rep movsb
    mov byte [rdi], 0
    lea rsi, [r13 + 20]
    mov rdi, rbx
    call sys_open_create_new_u8
    cmp rax, INVALID_HANDLE_VALUE
    jne .ok
    dec r14d
    jnz .retry
.fail:
    mov rax, INVALID_HANDLE_VALUE
    xor edx, edx
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.ok:
    lea rdx, [r13 + 20]
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

win_save_pfx db '.logray.'
win_save_sfx db '.tmp'

config_build_path_w:
    push rbx
    push r12
    mov rbx, rdi
    lea rdi, [cfg_env_appdata_w]
    mov rsi, rbx
    mov edx, 440
    call sys_get_env_w
    test eax, eax
    jz .fail
    cmp eax, 440
    jae .fail
    mov r12d, eax

    lea rsi, [cfg_sub_dir_w]
    xor ecx, ecx
.d_loop:
    movzx eax, word [rsi + rcx * 2]
    mov [rbx + r12 * 2], ax
    test ax, ax
    jz .d_done
    inc r12d
    inc ecx
    jmp .d_loop
.d_done:
    mov rdi, rbx
    call sys_create_dir_w

    lea rsi, [cfg_file_w]
    xor ecx, ecx
.f_loop:
    movzx eax, word [rsi + rcx * 2]
    mov [rbx + r12 * 2], ax
    test ax, ax
    jz .ok
    inc r12d
    inc ecx
    jmp .f_loop
.ok:
    mov eax, r12d
    pop r12
    pop rbx
    ret
.fail:
    xor eax, eax
    pop r12
    pop rbx
    ret

sys_config_open_ro:
    sub rsp, 1024 + 8
    mov rdi, rsp
    call config_build_path_w
    test eax, eax
    jz .fail
    mov rdi, rsp
    call sys_open_ro_w
    add rsp, 1024 + 8
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    add rsp, 1024 + 8
    ret

sys_config_open_create:
    sub rsp, 1024 + 8
    mov rdi, rsp
    call config_build_path_w
    test eax, eax
    jz .fail
    mov rdi, rsp
    call sys_open_create_w
    add rsp, 1024 + 8
    ret
.fail:
    mov rax, INVALID_HANDLE_VALUE
    add rsp, 1024 + 8
    ret

sys_open_spool_file:
    push rbx
    push r12
    push r13
    mov r13d, 8
.sp_retry:
    mov rbx, [r15 + ctx.file_path_w]
    mov rdi, rbx
    mov esi, 480
    call sys_get_temp_path_w
    test eax, eax
    jz .fail
    cmp eax, 480
    jae .fail
    mov r12d, eax

    lea rsi, [str_spool_pfx_w]
    xor ecx, ecx
.pfx:
    movzx eax, word [rsi + rcx * 2]
    test ax, ax
    jz .pfx_done
    mov [rbx + r12 * 2], ax
    inc r12d
    inc ecx
    jmp .pfx
.pfx_done:
    win_enter 0
    call [imp_GetCurrentProcessId]
    win_leave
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
    mov [rbx + r12 * 2], dx
    inc r12d
    dec rcx
    jnz .hex

    lea rsi, [str_spool_ext_w]
    xor ecx, ecx
.ext:
    movzx eax, word [rsi + rcx * 2]
    mov [rbx + r12 * 2], ax
    test ax, ax
    jz .ext_done
    inc r12d
    inc ecx
    jmp .ext
.ext_done:
    mov rdi, rbx
    call sys_open_spool_w
    cmp rax, INVALID_HANDLE_VALUE
    jne .sp_ok
    dec r13d
    jnz .sp_retry
    jmp .fail
.sp_ok:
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
    ret

align 2
cfg_env_appdata_w du 'A','P','P','D','A','T','A',0
cfg_sub_dir_w     du '\','l','o','g','r','a','y',0
cfg_file_w        du '\','r','e','c','e','n','t','.','t','x','t',0
str_spool_pfx_w   du 'l','o','g','r','a','y','_',0
str_spool_ext_w   du '.','t','m','p',0

sys_open_ro_w:
    win_enter 32
    mov rcx, rdi
    mov edx, GENERIC_READ
    mov r8d, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE
    xor r9d, r9d
    mov qword [rsp + 32], OPEN_EXISTING
    mov qword [rsp + 40], FILE_ATTRIBUTE_NORMAL
    mov qword [rsp + 48], 0
    call [imp_CreateFileW]
    win_leave
    ret

sys_close:
    win_enter 0
    mov rcx, rdi
    call [imp_CloseHandle]
    win_leave
    ret

sys_delete_file_w:
    win_enter 0
    mov rcx, rdi
    call [imp_DeleteFileW]
    win_leave
    ret

sys_file_size:
    win_enter 16
    mov rcx, rdi
    lea rdx, [rbp - 8]
    mov qword [rbp - 8], 0
    call [imp_GetFileSizeEx]
    test eax, eax
    jz .fail
    mov rax, [rbp - 8]
    win_leave
    ret
.fail:
    mov rax, -1
    win_leave
    ret

sys_pread:
    win_enter 48
    mov qword [rbp - 32], 0
    mov qword [rbp - 24], 0
    mov qword [rbp - 16], 0
    mov qword [rbp - 8], 0
    mov [rbp - 16], rcx
    mov dword [rbp - 40], 0
    mov r8d, edx
    mov rcx, rdi
    mov rdx, rsi
    lea r9, [rbp - 40]
    lea rax, [rbp - 32]
    mov [rsp + 32], rax
    call [imp_ReadFile]
    test eax, eax
    jz .fail
    mov eax, [rbp - 40]
    win_leave
    ret
.fail:
    mov rax, -1
    win_leave
    ret

sys_set_event:
    win_enter 0
    mov rcx, rdi
    call [imp_SetEvent]
    win_leave
    ret

sys_create_event:
    win_enter 0
    xor ecx, ecx
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    call [imp_CreateEventW]
    win_leave
    ret

sys_sleep_ms:
    win_enter 0
    mov ecx, edi
    call [imp_Sleep]
    win_leave
    ret

sys_get_module_filename_w:
    win_enter 0
    xor ecx, ecx
    mov rdx, rdi
    mov r8d, esi
    call [imp_GetModuleFileNameW]
    win_leave
    ret

STD_INPUT_HANDLE          = -10
FILE_TYPE_PIPE            = 3
GENERIC_WRITE             = 0x40000000
CREATE_NEW                = 1
CREATE_ALWAYS             = 2
FILE_ATTRIBUTE_TEMPORARY  = 0x00000100
FILE_FLAG_DELETE_ON_CLOSE = 0x04000000

sys_get_stdin_type:
    win_enter 0
    mov ecx, STD_INPUT_HANDLE
    call [imp_GetStdHandle]
    mov rcx, rax
    call [imp_GetFileType]
    win_leave
    ret

sys_read_stdin:
    push r12
    push r13
    win_enter 16
    mov r12, rdi
    mov r13d, esi
    mov ecx, STD_INPUT_HANDLE
    call [imp_GetStdHandle]
    mov rcx, rax
    mov rdx, r12
    mov r8d, r13d
    lea r9, [rbp - 8]
    mov dword [rbp - 8], 0
    mov qword [rsp + 32], 0
    call [imp_ReadFile]
    test eax, eax
    jz .eof
    mov eax, [rbp - 8]
    win_leave
    pop r13
    pop r12
    ret
.eof:
    xor eax, eax
    win_leave
    pop r13
    pop r12
    ret

sys_open_create_w:
    win_enter 32
    mov rcx, rdi
    mov edx, GENERIC_WRITE
    mov r8d, FILE_SHARE_READ
    xor r9d, r9d
    mov qword [rsp + 32], CREATE_ALWAYS
    mov qword [rsp + 40], FILE_ATTRIBUTE_NORMAL
    mov qword [rsp + 48], 0
    call [imp_CreateFileW]
    win_leave
    ret

sys_open_create_new_w:
    win_enter 32
    mov rcx, rdi
    mov edx, GENERIC_WRITE
    mov r8d, FILE_SHARE_READ
    xor r9d, r9d
    mov qword [rsp + 32], CREATE_NEW
    mov qword [rsp + 40], FILE_ATTRIBUTE_NORMAL
    mov qword [rsp + 48], 0
    call [imp_CreateFileW]
    win_leave
    ret

sys_open_spool_w:
    win_enter 32
    mov rcx, rdi
    mov edx, GENERIC_READ or GENERIC_WRITE
    mov r8d, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE
    xor r9d, r9d
    mov qword [rsp + 32], CREATE_NEW
    mov qword [rsp + 40], FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE
    mov qword [rsp + 48], 0
    call [imp_CreateFileW]
    win_leave
    ret

sys_pwrite:
    win_enter 48
    mov qword [rbp - 32], 0
    mov qword [rbp - 24], 0
    mov qword [rbp - 16], 0
    mov qword [rbp - 8], 0
    mov [rbp - 16], rcx
    mov dword [rbp - 40], 0
    mov r8d, edx
    mov rcx, rdi
    mov rdx, rsi
    lea r9, [rbp - 40]
    lea rax, [rbp - 32]
    mov [rsp + 32], rax
    call [imp_WriteFile]
    test eax, eax
    jz .fail
    mov eax, [rbp - 40]
    win_leave
    ret
.fail:
    mov rax, -1
    win_leave
    ret

sys_get_temp_path_w:
    win_enter 0
    mov ecx, esi
    mov rdx, rdi
    call [imp_GetTempPathW]
    win_leave
    ret

sys_get_env_w:
    win_enter 0
    mov rcx, rdi
    mov r8d, edx
    mov rdx, rsi
    call [imp_GetEnvironmentVariableW]
    win_leave
    ret

sys_create_dir_w:
    win_enter 0
    mov rcx, rdi
    xor edx, edx
    call [imp_CreateDirectoryW]
    win_leave
    ret

sys_find_first_w:
    win_enter 0
    mov rcx, rdi
    mov rdx, rsi
    call [imp_FindFirstFileW]
    win_leave
    ret

sys_find_next_w:
    win_enter 0
    mov rcx, rdi
    mov rdx, rsi
    call [imp_FindNextFileW]
    win_leave
    ret

sys_find_close:
    win_enter 0
    mov rcx, rdi
    call [imp_FindClose]
    win_leave
    ret

sys_qpc:
    win_enter 16
    lea rcx, [rbp - 8]
    mov qword [rbp - 8], 0
    call [imp_QueryPerformanceCounter]
    mov rax, [rbp - 8]
    win_leave
    ret

sys_qpf:
    win_enter 16
    lea rcx, [rbp - 8]
    mov qword [rbp - 8], 0
    call [imp_QueryPerformanceFrequency]
    mov rax, [rbp - 8]
    win_leave
    ret

sys_create_thread:
    win_enter 16
    xor ecx, ecx
    xor edx, edx
    mov r8, rdi
    mov r9, rsi
    mov qword [rsp + 32], 0
    mov qword [rsp + 40], 0
    call [imp_CreateThread]
    win_leave
    ret

sys_wait_handle:
    win_enter 0
    mov rcx, rdi
    mov edx, esi
    call [imp_WaitForSingleObject]
    win_leave
    ret

sys_cancel_thread_io:
    win_enter 0
    mov rcx, rdi
    call [imp_CancelSynchronousIo]
    win_leave
    ret

sys_write_handle:
    push rbx
    push r12
    push r13
    push r14
    win_enter 16
    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    xor r14, r14
.loop:
    cmp r14, r13
    jae .ok
    mov rcx, rbx
    lea rdx, [r12 + r14]
    mov r8, r13
    sub r8, r14
    cmp r8, 0x40000000
    jbe .chunk_ok
    mov r8d, 0x40000000
.chunk_ok:
    lea r9, [rbp - 8]
    mov dword [rbp - 8], 0
    mov qword [rsp + 32], 0
    call [imp_WriteFile]
    test eax, eax
    jz .fail
    mov eax, [rbp - 8]
    test eax, eax
    jz .fail
    add r14, rax
    jmp .loop
.ok:
    mov rax, r14
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov rax, -1
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

sys_write_stdout:
    push r12
    push r13
    win_enter 0
    mov r12, rdi
    mov r13, rsi
    mov ecx, STD_OUTPUT_HANDLE
    call [imp_GetStdHandle]
    mov rdi, rax
    mov rsi, r12
    mov rdx, r13
    win_leave
    pop r13
    pop r12
    jmp sys_write_handle

sys_write_stderr:
    push r12
    push r13
    win_enter 0
    mov r12, rdi
    mov r13, rsi
    mov ecx, STD_ERROR_HANDLE
    call [imp_GetStdHandle]
    mov rdi, rax
    mov rsi, r12
    mov rdx, r13
    win_leave
    pop r13
    pop r12
    jmp sys_write_handle

sys_exit:
    win_enter 0
    mov ecx, edi
    call [imp_ExitProcess]
    win_leave
    ret

sys_clipboard_set_u8:
    push rbx
    push r12
    push r13
    push r14
    win_enter 16
    mov r12, rdi
    mov r13, rsi
    cmp r13, 16777216
    jbe .len_ok
    mov r13, 16777216
.len_ok:
    mov ecx, 0x0002
    lea rdx, [r13 * 2 + 2]
    call [imp_GlobalAlloc]
    test rax, rax
    jz .fail
    mov rbx, rax
    mov rcx, rbx
    call [imp_GlobalLock]
    test rax, rax
    jz .fail_free
    mov r14, rax
    xor rcx, rcx
.conv:
    cmp rcx, r13
    jae .conv_done
    movzx eax, byte [r12 + rcx]
    cmp eax, 0x80
    jb .c1
    cmp eax, 0xC2
    jb .crepl
    cmp eax, 0xE0
    jb .c2
    cmp eax, 0xF0
    jb .c3
    cmp eax, 0xF5
    jb .c4
    jmp .crepl
.c4:
    lea rdx, [rcx + 4]
    cmp rdx, r13
    ja .crepl
    movzx edx, byte [r12 + rcx + 1]
    movzx r8d, byte [r12 + rcx + 2]
    movzx r9d, byte [r12 + rcx + 3]
    and eax, 0x07
    shl eax, 18
    and edx, 0x3F
    shl edx, 12
    or eax, edx
    and r8d, 0x3F
    shl r8d, 6
    or eax, r8d
    and r9d, 0x3F
    or eax, r9d
    cmp eax, 0x10000
    jb .c4_bad
    cmp eax, 0x10FFFF
    ja .c4_bad
    sub eax, 0x10000
    mov edx, eax
    shr edx, 10
    add edx, 0xD800
    mov [r14], dx
    and eax, 0x3FF
    add eax, 0xDC00
    mov [r14 + 2], ax
    add r14, 4
    add rcx, 4
    jmp .conv
.c4_bad:
    mov word [r14], '?'
    add r14, 2
    add rcx, 4
    jmp .conv
.c1:
    mov [r14], ax
    add r14, 2
    inc rcx
    jmp .conv
.c2:
    lea rdx, [rcx + 2]
    cmp rdx, r13
    ja .crepl
    movzx edx, byte [r12 + rcx + 1]
    and eax, 0x1F
    shl eax, 6
    and edx, 0x3F
    or eax, edx
    mov [r14], ax
    add r14, 2
    add rcx, 2
    jmp .conv
.c3:
    lea rdx, [rcx + 3]
    cmp rdx, r13
    ja .crepl
    movzx edx, byte [r12 + rcx + 1]
    movzx r8d, byte [r12 + rcx + 2]
    and eax, 0x0F
    shl eax, 12
    and edx, 0x3F
    shl edx, 6
    or eax, edx
    and r8d, 0x3F
    or eax, r8d
    mov [r14], ax
    add r14, 2
    add rcx, 3
    jmp .conv
.crepl:
    mov word [r14], '?'
    add r14, 2
    inc rcx
    jmp .conv
.conv_done:
    mov word [r14], 0
    mov rcx, rbx
    call [imp_GlobalUnlock]
    xor ecx, ecx
    call [imp_OpenClipboard]
    test eax, eax
    jz .fail_free
    call [imp_EmptyClipboard]
    mov ecx, 13
    mov rdx, rbx
    call [imp_SetClipboardData]
    test rax, rax
    jz .fail_close
    call [imp_CloseClipboard]
    xor eax, eax
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.fail_close:
    call [imp_CloseClipboard]
.fail_free:
    mov rcx, rbx
    call [imp_GlobalFree]
.fail:
    mov eax, -1
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

sys_clipboard_get_u8:
    push rbx
    push r12
    push r13
    push r14
    win_enter 0
    mov r12, rdi
    mov r13, rsi
    xor r14d, r14d
    test r13, r13
    jz .done
    xor ecx, ecx
    call [imp_OpenClipboard]
    test eax, eax
    jz .done
    mov ecx, 13
    call [imp_GetClipboardData]
    test rax, rax
    jz .close
    mov rbx, rax
    mov rcx, rbx
    call [imp_GlobalLock]
    test rax, rax
    jz .close
    mov rsi, rax
    mov rcx, rbx
    call [imp_GlobalSize]
    and rax, -2
    lea r8, [rsi + rax]
.loop:
    cmp rsi, r8
    jae .unlock
    movzx eax, word [rsi]
    test ax, ax
    jz .unlock
    add rsi, 2
    cmp ax, 13
    jne .not_cr
    cmp rsi, r8
    jae .not_cr
    cmp word [rsi], 10
    je .loop
.not_cr:
    cmp eax, 0xD800
    jb .no_sur
    cmp eax, 0xDBFF
    ja .no_sur
    cmp rsi, r8
    jae .unlock
    movzx ecx, word [rsi]
    cmp ecx, 0xDC00
    jb .loop
    cmp ecx, 0xDFFF
    ja .loop
    add rsi, 2
    sub eax, 0xD800
    shl eax, 10
    sub ecx, 0xDC00
    or eax, ecx
    add eax, 0x10000
.no_sur:
    cmp eax, 0x80
    jb .e1
    cmp eax, 0x800
    jb .e2
    cmp eax, 0x10000
    jb .e3
    lea rcx, [r14 + 4]
    cmp rcx, r13
    ja .unlock
    mov edx, eax
    shr edx, 18
    or edx, 0xF0
    mov [r12 + r14], dl
    mov edx, eax
    shr edx, 12
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r14 + 1], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r14 + 2], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r14 + 3], al
    add r14, 4
    jmp .loop
.e1:
    lea rcx, [r14 + 1]
    cmp rcx, r13
    ja .unlock
    mov [r12 + r14], al
    inc r14
    jmp .loop
.e2:
    lea rcx, [r14 + 2]
    cmp rcx, r13
    ja .unlock
    mov edx, eax
    shr edx, 6
    or edx, 0xC0
    mov [r12 + r14], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r14 + 1], al
    add r14, 2
    jmp .loop
.e3:
    lea rcx, [r14 + 3]
    cmp rcx, r13
    ja .unlock
    mov edx, eax
    shr edx, 12
    or edx, 0xE0
    mov [r12 + r14], dl
    mov edx, eax
    shr edx, 6
    and edx, 0x3F
    or edx, 0x80
    mov [r12 + r14 + 1], dl
    and eax, 0x3F
    or eax, 0x80
    mov [r12 + r14 + 2], al
    add r14, 3
    jmp .loop
.unlock:
    mov rcx, rbx
    call [imp_GlobalUnlock]
.close:
    call [imp_CloseClipboard]
.done:
    mov rax, r14
    win_leave
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
