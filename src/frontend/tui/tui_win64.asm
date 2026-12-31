GENERIC_READ  = 0x80000000
GENERIC_WRITE = 0x40000000
FILE_SHARE_READ  = 1
FILE_SHARE_WRITE = 2
OPEN_EXISTING = 3
INVALID_HANDLE_VALUE = -1

ENABLE_PROCESSED_INPUT  = 0x0001
ENABLE_LINE_INPUT       = 0x0002
ENABLE_ECHO_INPUT       = 0x0004
ENABLE_WINDOW_INPUT     = 0x0008
ENABLE_MOUSE_INPUT      = 0x0010
ENABLE_QUICK_EDIT_MODE  = 0x0040
ENABLE_EXTENDED_FLAGS   = 0x0080
ENABLE_VIRTUAL_TERMINAL_PROCESSING = 0x0004
DISABLE_NEWLINE_AUTO_RETURN        = 0x0008
CP_UTF8                            = 65001
GWL_EXSTYLE                        = -20
WS_EX_LAYERED                      = 0x00080000
LWA_ALPHA                          = 0x02

KEY_EVENT_TYPE                = 0x0001
MOUSE_EVENT_TYPE              = 0x0002
WINDOW_BUFFER_SIZE_EVENT_TYPE = 0x0004

WAIT_OBJECT_0 = 0

MOUSE_MOVED    = 0x0001
MOUSE_WHEELED  = 0x0004
MOUSE_HWHEELED = 0x0008

VK_BACK   = 0x08
VK_TAB    = 0x09
VK_RETURN = 0x0D
VK_ESCAPE = 0x1B
VK_PRIOR  = 0x21
VK_NEXT   = 0x22
VK_END    = 0x23
VK_HOME   = 0x24
VK_LEFT   = 0x25
VK_UP     = 0x26
VK_RIGHT  = 0x27
VK_DOWN   = 0x28
VK_DELETE = 0x2E
VK_F3     = 0x72
VK_F4     = 0x73
VK_F12    = 0x7B

LEFT_ALT_PRESSED   = 0x0002
RIGHT_ALT_PRESSED  = 0x0001
LEFT_CTRL_PRESSED  = 0x0008
RIGHT_CTRL_PRESSED = 0x0004
SHIFT_PRESSED      = 0x0010

tui_write_out:
    mov rdx, rsi
    mov rsi, rdi
    mov rdi, [r15 + ctx.plat_out]
    jmp sys_write_handle

tui_update_size:
    win_enter 32
    mov rcx, [r15 + ctx.plat_out]
    lea rdx, [rbp - 24]
    call [imp_GetConsoleScreenBufferInfo]
    test eax, eax
    jz .fail
    movsx eax, word [rbp - 24 + 14]
    movsx ecx, word [rbp - 24 + 10]
    sub eax, ecx
    inc eax
    cmp eax, 1
    jge .c_ok
    mov eax, 1
.c_ok:
    mov [r15 + ctx.cols], eax
    movsx eax, word [rbp - 24 + 16]
    movsx ecx, word [rbp - 24 + 12]
    sub eax, ecx
    inc eax
    cmp eax, 1
    jge .r_ok
    mov eax, 1
.r_ok:
    mov [r15 + ctx.rows], eax
    xor eax, eax
    win_leave
    ret
.fail:
    mov eax, -1
    win_leave
    ret

tui_sync_buffer_size:
    win_enter 32
    mov rcx, [r15 + ctx.plat_out]
    lea rdx, [rbp - 24]
    call [imp_GetConsoleScreenBufferInfo]
    test eax, eax
    jz .done
    movsx eax, word [rbp - 24 + 0]
    cmp eax, [r15 + ctx.cols]
    jne .apply
    movsx eax, word [rbp - 24 + 2]
    cmp eax, [r15 + ctx.rows]
    je .done
.apply:
    mov ecx, [r15 + ctx.rows]
    shl ecx, 16
    movzx eax, word [r15 + ctx.cols]
    or ecx, eax
    mov edx, ecx
    mov rcx, [r15 + ctx.plat_out]
    call [imp_SetConsoleScreenBufferSize]
.done:
    win_leave
    ret

tui_init:
    win_enter 32
    mov ecx, STD_OUTPUT_HANDLE
    call [imp_GetStdHandle]
    cmp rax, INVALID_HANDLE_VALUE
    je .not_tty
    test rax, rax
    jz .not_tty
    mov [r15 + ctx.plat_out], rax

    mov rcx, rax
    lea rdx, [rbp - 8]
    call [imp_GetConsoleMode]
    test eax, eax
    jz .not_tty
    mov eax, [rbp - 8]
    mov [r15 + ctx.plat_orig_out_mode], eax

    lea rcx, [str_conin_w]
    mov edx, GENERIC_READ or GENERIC_WRITE
    mov r8d, FILE_SHARE_READ or FILE_SHARE_WRITE
    xor r9d, r9d
    mov qword [rsp + 32], OPEN_EXISTING
    mov qword [rsp + 40], 0
    mov qword [rsp + 48], 0
    call [imp_CreateFileW]
    cmp rax, INVALID_HANDLE_VALUE
    je .not_tty
    mov [r15 + ctx.plat_in], rax

    mov rcx, rax
    lea rdx, [rbp - 8]
    call [imp_GetConsoleMode]
    test eax, eax
    jz .close_in
    mov eax, [rbp - 8]
    mov [r15 + ctx.plat_orig_in_mode], eax

    ; turn off quickedit so clicks do not freeze the console, and processed input so ctrl+c does not kill us
    and eax, not (ENABLE_PROCESSED_INPUT or ENABLE_LINE_INPUT or ENABLE_ECHO_INPUT or ENABLE_QUICK_EDIT_MODE)
    or eax, ENABLE_WINDOW_INPUT or ENABLE_MOUSE_INPUT or ENABLE_EXTENDED_FLAGS
    mov rcx, [r15 + ctx.plat_in]
    mov edx, eax
    call [imp_SetConsoleMode]

    call [imp_GetConsoleOutputCP]
    mov [r15 + ctx.plat_orig_cp], eax
    ; force utf-8 output so box chars do not turn into cp866 garbage in conhost
    mov ecx, CP_UTF8
    call [imp_SetConsoleOutputCP]

    mov eax, [r15 + ctx.plat_orig_out_mode]
    or eax, ENABLE_VIRTUAL_TERMINAL_PROCESSING or DISABLE_NEWLINE_AUTO_RETURN
    mov rcx, [r15 + ctx.plat_out]
    mov edx, eax
    call [imp_SetConsoleMode]
    test eax, eax
    jnz .out_mode_ok
    mov eax, [r15 + ctx.plat_orig_out_mode]
    or eax, ENABLE_VIRTUAL_TERMINAL_PROCESSING
    mov rcx, [r15 + ctx.plat_out]
    mov edx, eax
    call [imp_SetConsoleMode]
.out_mode_ok:

    xor ecx, ecx
    xor edx, edx
    xor r8d, r8d
    xor r9d, r9d
    call [imp_CreateEventW]
    mov [r15 + ctx.plat_wake], rax

    call [imp_GetConsoleWindow]
    mov [r15 + ctx.plat_hwnd], rax
    test rax, rax
    jz .alpha_done
    mov rcx, rax
    mov edx, GWL_EXSTYLE
    call [imp_GetWindowLongW]
    test eax, WS_EX_LAYERED
    jz .alpha_done
    mov rcx, [r15 + ctx.plat_hwnd]
    xor edx, edx
    lea r8, [rbp - 8]
    lea r9, [rbp - 16]
    mov dword [rbp - 8], 255
    mov dword [rbp - 16], 0
    call [imp_GetLayeredWindowAttributes]
    test eax, eax
    jz .alpha_done
    movzx eax, byte [rbp - 8]
    mov [r15 + ctx.plat_orig_alpha], eax
    mov dword [r15 + ctx.plat_alpha_saved], 1
    ; disable conhost window transparency while logray is active
    mov rcx, [r15 + ctx.plat_hwnd]
    xor edx, edx
    mov r8d, 255
    mov r9d, LWA_ALPHA
    call [imp_SetLayeredWindowAttributes]
.alpha_done:

    call tui_update_size
    test eax, eax
    jnz .close_wake

    mov rcx, [r15 + ctx.plat_out]
    lea rdx, [rbp - 8]
    mov dword [rbp - 8], 0
    mov dword [rbp - 4], 0
    call [imp_GetConsoleCursorInfo]
    test eax, eax
    jz .cur_done
    mov eax, [rbp - 8]
    mov [r15 + ctx.plat_orig_cur_size], eax
    mov eax, [rbp - 4]
    mov [r15 + ctx.plat_orig_cur_vis], eax
    mov dword [rbp - 8], 1
    mov dword [rbp - 4], 0
    mov rcx, [r15 + ctx.plat_out]
    lea rdx, [rbp - 8]
    call [imp_SetConsoleCursorInfo]
.cur_done:

    lea rax, [tui_write_out]
    mov [r15 + ctx.write_fn], rax
    lea rax, [tui_poll_event]
    mov [r15 + ctx.poll_fn], rax

    lea rdi, [str_tui_enter]
    mov esi, str_tui_enter_len
    call tui_write_out
    call tui_sync_buffer_size

    xor eax, eax
    win_leave
    ret

.close_wake:
    mov rcx, [r15 + ctx.plat_wake]
    test rcx, rcx
    jz .close_in
    call [imp_CloseHandle]
.close_in:
    mov rcx, [r15 + ctx.plat_in]
    call [imp_CloseHandle]
.not_tty:
    lea rdi, [str_not_tty]
    mov esi, str_not_tty_len
    call sys_write_stderr
    mov eax, -1
    win_leave
    ret

tui_shutdown:
    win_enter 16
    mov rax, [r15 + ctx.plat_out]
    test rax, rax
    jz .done
    lea rdi, [str_tui_leave]
    mov esi, str_tui_leave_len
    call tui_write_out

    mov rcx, [r15 + ctx.plat_out]
    mov edx, [r15 + ctx.plat_orig_out_mode]
    call [imp_SetConsoleMode]

    cmp dword [r15 + ctx.plat_orig_cur_size], 0
    je .restore_cp
    mov eax, [r15 + ctx.plat_orig_cur_size]
    mov [rbp - 8], eax
    mov eax, [r15 + ctx.plat_orig_cur_vis]
    mov [rbp - 4], eax
    mov rcx, [r15 + ctx.plat_out]
    lea rdx, [rbp - 8]
    call [imp_SetConsoleCursorInfo]
.restore_cp:

    mov ecx, [r15 + ctx.plat_orig_cp]
    test ecx, ecx
    jz .restore_alpha
    call [imp_SetConsoleOutputCP]

.restore_alpha:
    cmp dword [r15 + ctx.plat_alpha_saved], 0
    je .restore_in
    mov rcx, [r15 + ctx.plat_hwnd]
    test rcx, rcx
    jz .restore_in
    xor edx, edx
    mov r8d, [r15 + ctx.plat_orig_alpha]
    mov r9d, LWA_ALPHA
    call [imp_SetLayeredWindowAttributes]

.restore_in:
    mov rcx, [r15 + ctx.plat_in]
    test rcx, rcx
    jz .wake
    mov edx, [r15 + ctx.plat_orig_in_mode]
    call [imp_SetConsoleMode]
    mov rcx, [r15 + ctx.plat_in]
    call [imp_CloseHandle]
    mov qword [r15 + ctx.plat_in], 0
.wake:
    mov rcx, [r15 + ctx.plat_wake]
    test rcx, rcx
    jz .done
    call [imp_CloseHandle]
    mov qword [r15 + ctx.plat_wake], 0
.done:
    win_leave
    ret

tui_poll_event:
    push rbx
    push r12
    win_enter 400
    mov rbx, rdi
    mov r12d, esi

    mov qword [rbx + 0], 0
    mov qword [rbx + 8], 0
    mov qword [rbx + 16], 0
    mov qword [rbx + 24], 0

    mov rax, [r15 + ctx.plat_in]
    mov [rbp - 16], rax
    mov rax, [r15 + ctx.plat_wake]
    mov [rbp - 8], rax
    mov dword [rbp - 56], 0

.wait_loop:
    mov ecx, 2
    lea rdx, [rbp - 16]
    xor r8d, r8d
    mov r9d, r12d
    call [imp_WaitForMultipleObjects]
    cmp eax, WAIT_OBJECT_0
    je .read_input
    cmp eax, WAIT_OBJECT_0 + 1
    je .wake
    xor eax, eax
    jmp .ret

.wake:
    mov dword [rbx + ev.type], UI_EVENT_WAKE
    mov eax, 1
    jmp .ret

.read_input:
    mov rcx, [r15 + ctx.plat_in]
    lea rdx, [rbp - 48]
    mov r8d, 1
    lea r9, [rbp - 24]
    mov dword [rbp - 24], 0
    call [imp_ReadConsoleInputW]
    test eax, eax
    jz .no_ev
    cmp dword [rbp - 24], 0
    je .no_ev

    movzx eax, word [rbp - 48]
    cmp eax, KEY_EVENT_TYPE
    je .key_ev
    cmp eax, MOUSE_EVENT_TYPE
    je .mouse_ev
    cmp eax, WINDOW_BUFFER_SIZE_EVENT_TYPE
    je .resize_ev
.no_ev:
    mov dword [rbx + ev.type], UI_EVENT_NONE
    inc dword [rbp - 56]
    cmp dword [rbp - 56], 16
    jb .wait_loop
    xor eax, eax
    jmp .ret

.resize_ev:
    call tui_update_size
    call tui_sync_buffer_size
    mov dword [rbx + ev.type], UI_EVENT_RESIZE
    mov eax, [r15 + ctx.cols]
    mov [rbx + ev.x], eax
    mov eax, [r15 + ctx.rows]
    mov [rbx + ev.y], eax
    mov eax, 1
    jmp .ret

.mouse_ev:
    movsx eax, word [rbp - 48 + 4]
    mov [rbx + ev.x], eax
    movsx eax, word [rbp - 48 + 6]
    mov [rbx + ev.y], eax
    xor ecx, ecx
    mov eax, [rbp - 48 + 12]
    test eax, SHIFT_PRESSED
    jz .mm1
    or ecx, MOD_SHIFT
.mm1:
    test eax, LEFT_CTRL_PRESSED or RIGHT_CTRL_PRESSED
    jz .mm2
    or ecx, MOD_CTRL
.mm2:
    mov [rbx + ev.mods], ecx
    mov dword [rbx + ev.type], UI_EVENT_MOUSE
    mov eax, [rbp - 48 + 16]
    test eax, MOUSE_WHEELED
    jnz .wheel
    test eax, MOUSE_HWHEELED
    jnz .no_ev
    test eax, MOUSE_MOVED
    jnz .move
    mov eax, [rbp - 48 + 8]
    test eax, eax
    jz .mup
    mov dword [rbx + ev.code], MOUSE_DOWN
    mov [rbx + ev.extra], eax
    mov eax, 1
    jmp .ret
.mup:
    mov dword [rbx + ev.code], MOUSE_UP
    mov eax, 1
    jmp .ret
.move:
    mov eax, [rbp - 48 + 8]
    test eax, eax
    jnz .move_emit
    cmp dword [r15 + ctx.sb_dragging], 0
    jne .move_emit
    cmp dword [r15 + ctx.text_dragging], 0
    jne .move_emit
    mov rdx, [r15 + ctx.edit_ptr]
    test rdx, rdx
    jz .no_ev
    cmp dword [rdx + ed.text_dragging], 0
    je .no_ev
.move_emit:
    mov [rbx + ev.extra], eax
    mov dword [rbx + ev.code], MOUSE_MOVE
    mov eax, 1
    jmp .ret
.wheel:
    test dword [rbx + ev.mods], MOD_CTRL
    jnz .no_ev
    mov eax, [rbp - 48 + 8]
    sar eax, 16
    test eax, eax
    js .wdown
    mov dword [rbx + ev.code], MOUSE_WHEEL_UP
    mov eax, 1
    jmp .ret
.wdown:
    mov dword [rbx + ev.code], MOUSE_WHEEL_DOWN
    mov eax, 1
    jmp .ret

.key_ev:
    cmp dword [rbp - 48 + 4], 0
    jne .key_down
    cmp word [rbp - 48 + 10], 0x12
    jne .no_ev
    movzx edx, word [rbp - 48 + 14]
    test edx, edx
    jz .no_ev
    xor ecx, ecx
    mov [rbx + ev.mods], ecx
    mov dword [rbx + ev.phys], 0
    jmp .uni_char
.key_down:
    xor ecx, ecx
    mov eax, [rbp - 48 + 16]
    test eax, SHIFT_PRESSED
    jz .m1
    or ecx, MOD_SHIFT
.m1:
    test eax, LEFT_CTRL_PRESSED or RIGHT_CTRL_PRESSED
    jz .m2
    or ecx, MOD_CTRL
.m2:
    test eax, LEFT_ALT_PRESSED or RIGHT_ALT_PRESSED
    jz .m3
    or ecx, MOD_ALT
.m3:
    test eax, RIGHT_ALT_PRESSED
    jz .m4
    test eax, LEFT_CTRL_PRESSED
    jz .m4
    and ecx, not MOD_CTRL
.m4:
    mov [rbx + ev.mods], ecx
    movzx eax, word [rbp - 48 + 10]
    cmp eax, VK_ESCAPE
    je .k_esc
    cmp eax, VK_RETURN
    je .k_enter
    cmp eax, VK_TAB
    je .k_tab
    cmp eax, VK_BACK
    je .k_bs
    cmp eax, VK_UP
    je .k_up
    cmp eax, VK_DOWN
    je .k_down
    cmp eax, VK_LEFT
    je .k_left
    cmp eax, VK_RIGHT
    je .k_right
    cmp eax, VK_HOME
    je .k_home
    cmp eax, VK_END
    je .k_end
    cmp eax, VK_PRIOR
    je .k_pgup
    cmp eax, VK_NEXT
    je .k_pgdn
    cmp eax, VK_DELETE
    je .k_del
    cmp eax, VK_F3
    je .k_f3
    cmp eax, VK_F4
    je .k_f4
    cmp eax, VK_F12
    je .k_f12

    test ecx, MOD_CTRL
    jz .chk_uni
    movzx r8d, word [rbp - 48 + 12]
    cmp r8d, 0x32
    ja .ctrl_vk
    lea r9, [win_sc_qwerty]
    movzx r8d, byte [r9 + r8]
    cmp r8b, 'a'
    jb .ctrl_vk
    cmp r8b, 'z'
    ja .ctrl_vk
    sub r8d, 32
    mov eax, r8d
    jmp .ctrl_key
.ctrl_vk:
    cmp eax, 'A'
    jb .chk_uni
    cmp eax, 'Z'
    jbe .ctrl_key
.chk_uni:
    movzx edx, word [rbp - 48 + 14]
    test edx, edx
    jz .no_ev
    test ecx, MOD_CTRL
    jnz .ctrl_key
.uni_char:

    cmp edx, 0xD800
    jb .char_ok
    cmp edx, 0xDBFF
    jbe .high_sur
    cmp edx, 0xDC00
    jb .no_ev
    cmp edx, 0xDFFF
    jbe .low_sur
    jmp .char_ok

.high_sur:
    mov [r15 + ctx.plat_surrogate], edx
    jmp .no_ev

.low_sur:
    mov eax, [r15 + ctx.plat_surrogate]
    mov dword [r15 + ctx.plat_surrogate], 0
    test eax, eax
    jz .no_ev
    sub eax, 0xD800
    shl eax, 10
    sub edx, 0xDC00
    or edx, eax
    add edx, 0x10000

.char_ok:
    mov dword [rbx + ev.type], UI_EVENT_CHAR
    mov [rbx + ev.code], edx
    mov dword [rbx + ev.phys], 0
    mov dword [rbx + ev.extra], 0
    cmp dword [rbp - 48 + 4], 0
    je .char_sc_done
    movzx eax, word [rbp - 48 + 12]
    cmp eax, 0x35
    ja .char_sc_done
    lea r9, [win_sc_qwerty]
    movzx eax, byte [r9 + rax]
    test eax, eax
    jz .char_sc_done
    cmp al, '/'
    jne .char_sc_alpha
    test dword [rbx + ev.mods], MOD_SHIFT
    jnz .char_sc_done
    mov [rbx + ev.phys], eax
    jmp .char_sc_done
.char_sc_alpha:
    test dword [rbx + ev.mods], MOD_SHIFT
    jz .char_sc_store
    sub eax, 32
.char_sc_store:
    mov [rbx + ev.phys], eax
.char_sc_done:
    cmp edx, 'A'
    jb .chk_bslash
    cmp edx, 'Z'
    jbe .peek_colon
    cmp edx, 'a'
    jb .char_done
    cmp edx, 'z'
    ja .char_done
.peek_colon:
    mov dword [rbp - 60], ':'
    jmp .peek_next_char
.chk_bslash:
    cmp edx, '\'
    jne .char_done
    mov dword [rbp - 60], '\'
.peek_next_char:
    mov rcx, [r15 + ctx.plat_in]
    lea rdx, [rbp - 384]
    mov r8d, 16
    lea r9, [rbp - 24]
    mov dword [rbp - 24], 0
    call [imp_PeekConsoleInputW]
    test eax, eax
    jz .char_done
    mov ecx, [rbp - 24]
    xor r8d, r8d
.pk_loop:
    cmp r8d, ecx
    jae .char_done
    mov eax, r8d
    imul eax, 20
    lea r9, [rbp - 384 + rax]
    cmp word [r9], KEY_EVENT_TYPE
    jne .pk_next
    cmp dword [r9 + 4], 0
    je .pk_next
    movzx eax, word [r9 + 14]
    test eax, eax
    jz .pk_next
    cmp eax, [rbp - 60]
    jne .char_done
    mov dword [rbx + ev.extra], 1
    jmp .char_done
.pk_next:
    inc r8d
    jmp .pk_loop
.char_done:
    mov eax, 1
    jmp .ret

.ctrl_key:
    mov dword [rbx + ev.type], UI_EVENT_KEY
    mov [rbx + ev.code], eax
    mov eax, 1
    jmp .ret

.k_esc:   mov edx, KEY_ESC
          jmp .set_key
.k_enter: mov edx, KEY_ENTER
          jmp .set_key
.k_tab:   mov edx, KEY_TAB
          jmp .set_key
.k_bs:    mov edx, KEY_BACKSPACE
          jmp .set_key
.k_up:    mov edx, KEY_UP
          jmp .set_key
.k_down:  mov edx, KEY_DOWN
          jmp .set_key
.k_left:  mov edx, KEY_LEFT
          jmp .set_key
.k_right: mov edx, KEY_RIGHT
          jmp .set_key
.k_home:  mov edx, KEY_HOME
          jmp .set_key
.k_end:   mov edx, KEY_END
          jmp .set_key
.k_pgup:  mov edx, KEY_PGUP
          jmp .set_key
.k_pgdn:  mov edx, KEY_PGDN
          jmp .set_key
.k_del:   mov edx, KEY_DELETE
          jmp .set_key
.k_f3:    mov edx, KEY_F3
          jmp .set_key
.k_f4:    mov edx, KEY_F4
          jmp .set_key
.k_f12:   mov edx, KEY_F12
.set_key:
    mov dword [rbx + ev.type], UI_EVENT_KEY
    mov [rbx + ev.code], edx
    mov eax, 1

.ret:
    win_leave
    pop r12
    pop rbx
    ret

win_sc_qwerty:
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 'q','w','e','r','t','y','u','i','o','p',0,0,0,0
    db 'a','s','d','f','g','h','j','k','l',0,0,0,0,0
    db 'z','x','c','v','b','n','m',0,0,'/'

align 2
str_conin_w du 'C','O','N','I','N','$',0
str_tui_enter db 27, '[?1049h', 27, '[?25l', 27, '[?7l'
str_tui_enter_len = $ - str_tui_enter
str_tui_leave db 27, '[0m', 27, '[?7h', 27, '[?25h', 27, '[?1049l'
str_tui_leave_len = $ - str_tui_leave
str_not_tty db 'logray: stdout is not a terminal', 10
str_not_tty_len = $ - str_not_tty
