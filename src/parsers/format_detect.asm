parse_line_fields:
    xor eax, eax
    xor r8, r8
.skip:
    cmp r8, rsi
    jae .empty
    movzx r9d, byte [rdi + r8]
    cmp r9b, ' '
    je .inc
    cmp r9b, 9
    je .inc
    cmp r9b, '{'
    je json_parse_fields
    jmp logfmt_parse_fields
.inc:
    inc r8
    jmp .skip
.empty:
    ret
