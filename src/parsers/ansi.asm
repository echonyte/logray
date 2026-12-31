ansi_strip_to_buf:
    xor eax, eax
    xor r8, r8
.loop:
    cmp r8, rsi
    jae .done
    cmp rax, rcx
    jae .done
    movzx r9d, byte [rdi + r8]
    cmp r9b, 27
    jne .emit
    lea r10, [r8 + 1]
    cmp r10, rsi
    jae .emit
    cmp byte [rdi + r10], '['
    je .is_csi
    cmp byte [rdi + r10], ']'
    jne .emit
    add r8, 2
.skip_osc:
    cmp r8, rsi
    jae .done
    movzx r9d, byte [rdi + r8]
    inc r8
    cmp r9b, 7
    je .loop
    cmp r9b, 27
    jne .skip_osc
    cmp r8, rsi
    jae .done
    cmp byte [rdi + r8], '\'
    jne .skip_osc
    inc r8
    jmp .loop
.is_csi:
    add r8, 2
.skip_csi:
    cmp r8, rsi
    jae .done
    movzx r9d, byte [rdi + r8]
    inc r8
    cmp r9b, 0x40
    jb .skip_csi
    cmp r9b, 0x7E
    ja .skip_csi
    jmp .loop
.emit:
    mov [rdx + rax], r9b
    inc rax
    inc r8
    jmp .loop
.done:
    ret
