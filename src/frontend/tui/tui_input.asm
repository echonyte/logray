tui_input_parse:
    push rbx
    push r12
    push r13
    push r14
    push rbp
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov ebp, ecx
    mov dword [r14 + ev.type], UI_EVENT_NONE
    mov dword [r14 + ev.code], 0
    mov dword [r14 + ev.mods], 0
    mov dword [r14 + ev.x], 0
    mov dword [r14 + ev.y], 0
    mov dword [r14 + ev.extra], 0
    mov dword [r14 + ev.phys], 0
    test r13, r13
    jz .ret0

    movzx eax, byte [r12]
    cmp al, 27
    je .esc
    cmp al, 9
    je .tab
    cmp al, 13
    je .enter_cr
    cmp al, 10
    je .enter
    cmp al, 127
    je .bksp
    cmp al, 8
    je .ctrl_bksp
    cmp al, 1
    jb .skip1
    cmp al, 26
    jbe .ctrl
    cmp al, 0x20
    jb .skip1
    cmp al, 0x7E
    jbe .ascii
    cmp al, 0xC0
    jb .skip1

    cmp al, 0xE0
    jb .u8_need2
    cmp al, 0xF0
    jb .u8_need3
    cmp al, 0xF8
    jae .skip1
    cmp r13, 4
    jb .ret0
    jmp .u8_dec
.u8_need3:
    cmp r13, 3
    jb .ret0
    jmp .u8_dec
.u8_need2:
    cmp r13, 2
    jb .ret0
.u8_dec:
    mov rdi, r12
    mov rsi, r13
    call utf8_decode_one
    mov dword [r14 + ev.type], UI_EVENT_CHAR
    mov [r14 + ev.code], eax
    mov eax, edx
    jmp .done

.ascii:
    mov dword [r14 + ev.type], UI_EVENT_CHAR
    mov [r14 + ev.code], eax
    mov eax, 1
    jmp .done

.tab:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_TAB
    mov eax, 1
    jmp .done

.enter_cr:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_ENTER
    mov eax, 1
    cmp r13, 2
    jb .done
    cmp byte [r12 + 1], 10
    jne .done
    mov eax, 2
    jmp .done

.enter:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_ENTER
    mov eax, 1
    jmp .done

.bksp:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_BACKSPACE
    mov eax, 1
    jmp .done

.ctrl_bksp:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_BACKSPACE
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 1
    jmp .done

.ctrl:
    add eax, 'A' - 1
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov [r14 + ev.code], eax
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 1
    jmp .done

.skip1:
    mov eax, 1
    jmp .done

.esc:
    cmp r13, 1
    je .esc_bare
    movzx eax, byte [r12 + 1]
    cmp al, 'O'
    je .ss3
    cmp al, '['
    je .csi
    cmp al, 27
    je .esc_key
    mov dword [r14 + ev.type], UI_EVENT_CHAR
    mov [r14 + ev.code], eax
    mov dword [r14 + ev.mods], MOD_ALT
    mov eax, 2
    jmp .done
.esc_bare:
    test ebp, ebp
    jz .ret0
.esc_key:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_ESC
    mov eax, 1
    jmp .done

.ss3:
    cmp r13, 3
    jb .ret0
    movzx eax, byte [r12 + 2]
    cmp al, 'R'
    je .ss3_f3
    cmp al, 'S'
    je .ss3_f4
    cmp al, 'H'
    je .ss3_home
    cmp al, 'F'
    je .ss3_end
    cmp al, 'a'
    je .ss3_cup
    cmp al, 'b'
    je .ss3_cdn
    cmp al, 'c'
    je .ss3_crt
    cmp al, 'd'
    je .ss3_clf
    mov eax, 3
    jmp .done
.ss3_cup:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_UP
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 3
    jmp .done
.ss3_cdn:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_DOWN
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 3
    jmp .done
.ss3_crt:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_RIGHT
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 3
    jmp .done
.ss3_clf:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_LEFT
    mov dword [r14 + ev.mods], MOD_CTRL
    mov eax, 3
    jmp .done
.ss3_f3:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_F3
    mov eax, 3
    jmp .done
.ss3_f4:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_F4
    mov eax, 3
    jmp .done
.ss3_home:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_HOME
    mov eax, 3
    jmp .done
.ss3_end:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_END
    mov eax, 3
    jmp .done

.csi:
    cmp r13, 3
    jb .ret0
    movzx eax, byte [r12 + 2]
    cmp al, '<'
    je .sgr_mouse
    cmp al, '['
    je .csi_linux_fn
    mov rcx, 2
.csi_scan:
    cmp rcx, r13
    jae .ret0
    movzx eax, byte [r12 + rcx]
    cmp al, 0x40
    jb .csi_next
    cmp al, 0x7E
    jbe .csi_final
.csi_next:
    inc rcx
    jmp .csi_scan

.csi_final:
    mov rbx, rcx
    inc rbx
    cmp rcx, 2
    jne .csi_param
    cmp al, 'A'
    je .k_up
    cmp al, 'B'
    je .k_down
    cmp al, 'C'
    je .k_right
    cmp al, 'D'
    je .k_left
    cmp al, 'H'
    je .k_home
    cmp al, 'F'
    je .k_end
    cmp al, 'Z'
    je .k_stab
    cmp al, 'a'
    je .rx_sup
    cmp al, 'b'
    je .rx_sdn
    cmp al, 'c'
    je .rx_srt
    cmp al, 'd'
    je .rx_slf
    jmp .csi_done
.csi_linux_fn:
    cmp r13, 4
    jb .ret0
    movzx eax, byte [r12 + 3]
    mov ebx, 4
    cmp al, 'C'
    je .k_f3
    cmp al, 'D'
    je .k_f4
    jmp .csi_done
.rx_sup:
    mov dword [r14 + ev.mods], MOD_SHIFT
    jmp .k_up
.rx_sdn:
    mov dword [r14 + ev.mods], MOD_SHIFT
    jmp .k_down
.rx_srt:
    mov dword [r14 + ev.mods], MOD_SHIFT
    jmp .k_right
.rx_slf:
    mov dword [r14 + ev.mods], MOD_SHIFT
    jmp .k_left

.csi_param:
    mov r11d, eax
    lea rdi, [r12 + 2]
    lea rsi, [r12 + rcx]
    call .parse_u32
    mov r8d, eax
    cmp rdi, rsi
    jae .csi_p_disp
    cmp byte [rdi], ';'
    jne .csi_p_disp
    inc rdi
    call .parse_u32
    cmp eax, 2
    jb .csi_p_disp
    dec eax
    xor r9d, r9d
    test eax, 1
    jz .pm_na
    or r9d, MOD_SHIFT
.pm_na:
    test eax, 2
    jz .pm_nc
    or r9d, MOD_ALT
.pm_nc:
    test eax, 4
    jz .pm_set
    or r9d, MOD_CTRL
.pm_set:
    mov [r14 + ev.mods], r9d
.csi_p_disp:
    mov al, r11b
    cmp al, '~'
    je .csi_tilde
    cmp al, 'R'
    je .k_f3
    cmp al, 'S'
    je .k_f4
    cmp al, 'A'
    je .k_up
    cmp al, 'B'
    je .k_down
    cmp al, 'C'
    je .k_right
    cmp al, 'D'
    je .k_left
    cmp al, 'H'
    je .k_home
    cmp al, 'F'
    je .k_end
    jmp .csi_done

.csi_tilde:
    mov eax, r8d
    cmp eax, 1
    je .k_home
    cmp eax, 3
    je .k_del
    cmp eax, 4
    je .k_end
    cmp eax, 5
    je .k_pgup
    cmp eax, 6
    je .k_pgdn
    cmp eax, 7
    je .k_home
    cmp eax, 8
    je .k_end
    cmp eax, 13
    je .k_f3
    cmp eax, 14
    je .k_f4
    cmp eax, 24
    je .k_f12
    cmp eax, 200
    je .k_pstart
    cmp eax, 201
    je .k_pend
    jmp .csi_done

.k_f3:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_F3
    jmp .csi_done
.k_pstart:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_PASTE_START
    jmp .csi_done
.k_pend:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_PASTE_END
    jmp .csi_done

.k_up:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_UP
    jmp .csi_done
.k_down:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_DOWN
    jmp .csi_done
.k_right:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_RIGHT
    jmp .csi_done
.k_left:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_LEFT
    jmp .csi_done
.k_home:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_HOME
    jmp .csi_done
.k_end:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_END
    jmp .csi_done
.k_pgup:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_PGUP
    jmp .csi_done
.k_pgdn:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_PGDN
    jmp .csi_done
.k_del:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_DELETE
    jmp .csi_done
.k_f4:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_F4
    jmp .csi_done
.k_f12:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_F12
    jmp .csi_done
.k_stab:
    mov dword [r14 + ev.type], UI_EVENT_KEY
    mov dword [r14 + ev.code], KEY_TAB
    mov dword [r14 + ev.mods], MOD_SHIFT
.csi_done:
    mov rax, rbx
    jmp .done

.sgr_mouse:
    mov rcx, 3
.sgr_scan:
    cmp rcx, r13
    jae .ret0
    movzx eax, byte [r12 + rcx]
    cmp al, 'M'
    je .sgr_end
    cmp al, 'm'
    je .sgr_end
    inc rcx
    jmp .sgr_scan

.sgr_end:
    mov rbx, rcx
    inc rbx
    mov r11d, eax
    lea rdi, [r12 + 3]
    lea rsi, [r12 + rcx]
    call .parse_u32
    mov r8d, eax
    cmp rdi, rsi
    jae .csi_done
    cmp byte [rdi], ';'
    jne .csi_done
    inc rdi
    call .parse_u32
    mov r9d, eax
    cmp rdi, rsi
    jae .csi_done
    cmp byte [rdi], ';'
    jne .csi_done
    inc rdi
    call .parse_u32
    mov r10d, eax
    test r9d, r9d
    jz .sgr_xok
    dec r9d
.sgr_xok:
    test r10d, r10d
    jz .sgr_yok
    dec r10d
.sgr_yok:
    mov [r14 + ev.x], r9d
    mov [r14 + ev.y], r10d
    xor eax, eax
    test r8d, 4
    jz .sm_ns
    or eax, MOD_SHIFT
.sm_ns:
    test r8d, 8
    jz .sm_na
    or eax, MOD_ALT
.sm_na:
    test r8d, 16
    jz .sm_nc
    or eax, MOD_CTRL
.sm_nc:
    mov [r14 + ev.mods], eax
    cmp r11b, 'm'
    jne .sgr_press
    mov dword [r14 + ev.type], UI_EVENT_MOUSE
    mov dword [r14 + ev.code], MOUSE_UP
    mov dword [r14 + ev.extra], 0
    mov dword [r14 + ev.phys], 0
    jmp .csi_done
.sgr_press:
    test r8d, 64
    jnz .sgr_wheel
    mov dword [r14 + ev.type], UI_EVENT_MOUSE
    test r8d, 32
    jz .sgr_down
    mov dword [r14 + ev.code], MOUSE_MOVE
    jmp .sgr_map_btn
.sgr_down:
    mov dword [r14 + ev.code], MOUSE_DOWN
.sgr_map_btn:
    mov eax, r8d
    and eax, 3
    cmp eax, 1
    je .sgr_mmb
    cmp eax, 2
    je .sgr_rmb
    cmp eax, 3
    je .sgr_none
    mov eax, 1
    jmp .sgr_btn
.sgr_mmb:
    mov eax, 4
    jmp .sgr_btn
.sgr_rmb:
    mov eax, 2
    jmp .sgr_btn
.sgr_none:
    xor eax, eax
.sgr_btn:
    mov [r14 + ev.extra], eax
    jmp .csi_done

.sgr_wheel:
    mov dword [r14 + ev.type], UI_EVENT_MOUSE
    test r8d, 1
    jnz .sgr_wdown
    mov dword [r14 + ev.code], MOUSE_WHEEL_UP
    jmp .csi_done
.sgr_wdown:
    mov dword [r14 + ev.code], MOUSE_WHEEL_DOWN
    jmp .csi_done

.parse_u32:
    xor eax, eax
.pu_loop:
    cmp rdi, rsi
    jae .pu_done
    movzx edx, byte [rdi]
    cmp dl, '0'
    jb .pu_done
    cmp dl, '9'
    ja .pu_done
    imul eax, eax, 10
    sub edx, '0'
    add eax, edx
    inc rdi
    jmp .pu_loop
.pu_done:
    ret

.ret0:
    xor eax, eax
.done:
    pop rbp
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
