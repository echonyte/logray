SYN_AUTO        = 0
SYN_JSON        = 1
SYN_YAML        = 2
SYN_INI         = 3
SYN_XML         = 4

SYN_BUF_CAP     = 2048

SYN_C_DEF       = 0
SYN_C_MUTED     = 1
SYN_C_KEY       = 2
SYN_C_STR       = 3
SYN_C_NUM       = 4
SYN_C_BOOL      = 5
SYN_C_PUNCT     = 6
SYN_C_INFO      = 7
SYN_C_WARN      = 8
SYN_C_ERR       = 9
SYN_PALETTE_CNT = 10

align 4
syntax_palette_lut:
    dd TH_FG_MAIN
    dd TH_FG_MUTED
    dd TH_JSON_KEY
    dd TH_JSON_STR
    dd TH_JSON_NUM
    dd TH_JSON_BOOL
    dd TH_JSON_PUNCT
    dd TH_LVL_INFO
    dd TH_LVL_WARN
    dd TH_LVL_ERROR

syn_eq_ci:
    cmp rsi, rcx
    jne .no
    xor r8d, r8d
.lp:
    cmp r8, rsi
    jae .yes
    movzx eax, byte [rdi + r8]
    cmp al, 'A'
    jb .c1
    cmp al, 'Z'
    ja .c1
    add al, 32
.c1:
    movzx r9d, byte [rdx + r8]
    cmp r9b, 'A'
    jb .c2
    cmp r9b, 'Z'
    ja .c2
    add r9b, 32
.c2:
    cmp al, r9b
    jne .no
    inc r8
    jmp .lp
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

syn_classify_lvl_word:
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
    cmp r12, 3
    jb .none
    cmp r12, 8
    ja .none
    lea rdx, [syn_kw_error]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_fatal]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_critical]
    mov ecx, 8
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_crit]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_panic]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_err]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .err
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_warn]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .warn
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_warning]
    mov ecx, 7
    call syn_eq_ci
    test eax, eax
    jnz .warn
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_info]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .info
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_debug]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .info
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_trace]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .info
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_notice]
    mov ecx, 6
    call syn_eq_ci
    test eax, eax
    jnz .info
.none:
    xor eax, eax
    pop r12
    pop rbx
    ret
.err:
    mov eax, SYN_C_ERR
    pop r12
    pop rbx
    ret
.warn:
    mov eax, SYN_C_WARN
    pop r12
    pop rbx
    ret
.info:
    mov eax, SYN_C_INFO
    pop r12
    pop rbx
    ret

syn_fill:
    cmp rsi, rdx
    jae .done
    lea rax, [rdi + rsi]
    sub rdx, rsi
.lp:
    mov byte [rax], cl
    inc rax
    dec rdx
    jnz .lp
.done:
    ret

syn_is_alpha:
    cmp al, 'A'
    jb .no
    cmp al, 'Z'
    jbe .yes
    cmp al, 'a'
    jb .no
    cmp al, 'z'
    jbe .yes
.no:
    xor eax, eax
    ret
.yes:
    mov eax, 1
    ret

syn_is_digit:
    cmp al, '0'
    jb .no
    cmp al, '9'
    jbe .yes
.no:
    xor eax, eax
    ret
.yes:
    mov eax, 1
    ret

syn_is_word:
    cmp al, 'A'
    jb .chk_d
    cmp al, 'Z'
    jbe .yes
    cmp al, 'a'
    jb .chk_u
    cmp al, 'z'
    jbe .yes
    xor eax, eax
    ret
.chk_u:
    cmp al, '_'
    je .yes
    xor eax, eax
    ret
.chk_d:
    cmp al, '0'
    jb .chk_p
    cmp al, '9'
    jbe .yes
    xor eax, eax
    ret
.chk_p:
    cmp al, '.'
    je .yes
    cmp al, '-'
    je .yes
    xor eax, eax
    ret
.yes:
    mov eax, 1
    ret

syn_is_number_tok:
    test rsi, rsi
    jz .no
    xor rcx, rcx
    mov al, [rdi]
    cmp al, '-'
    je .sign
    cmp al, '+'
    jne .chk_hex
.sign:
    inc rcx
    cmp rcx, rsi
    jae .no
.chk_hex:
    mov al, [rdi + rcx]
    cmp al, '0'
    jne .dec
    lea r8, [rcx + 2]
    cmp r8, rsi
    jae .dec
    mov dl, [rdi + rcx + 1]
    cmp dl, 'x'
    je .hex
    cmp dl, 'X'
    je .hex
.dec:
    xor r9d, r9d
    mov al, [rdi + rcx]
    cmp al, '.'
    jne .dec_dig
    inc rcx
    cmp rcx, rsi
    jae .no
    mov al, [rdi + rcx]
    call syn_is_digit
    test eax, eax
    jz .no
    mov r9d, 1
    jmp .dlp
.dec_dig:
    call syn_is_digit
    test eax, eax
    jz .no
.dlp:
    cmp rcx, rsi
    jae .yes
    mov al, [rdi + rcx]
    call syn_is_digit
    test eax, eax
    jnz .dnext
    mov al, [rdi + rcx]
    cmp al, '.'
    jne .dexp
    test r9d, r9d
    jnz .no
    mov r9d, 1
    jmp .dnext
.dexp:
    cmp al, 'e'
    je .eok
    cmp al, 'E'
    jne .no
.eok:
    inc rcx
    cmp rcx, rsi
    jae .no
    mov al, [rdi + rcx]
    cmp al, '+'
    je .esign
    cmp al, '-'
    jne .edig
.esign:
    inc rcx
    cmp rcx, rsi
    jae .no
.edig:
    mov al, [rdi + rcx]
    call syn_is_digit
    test eax, eax
    jz .no
.elp:
    inc rcx
    cmp rcx, rsi
    jae .yes
    mov al, [rdi + rcx]
    call syn_is_digit
    test eax, eax
    jz .no
    jmp .elp
.dnext:
    inc rcx
    jmp .dlp
.hex:
    add rcx, 2
    cmp rcx, rsi
    jae .no
.hlp:
    cmp rcx, rsi
    jae .yes
    mov al, [rdi + rcx]
    call syn_is_digit
    test eax, eax
    jnz .hnext
    mov al, [rdi + rcx]
    cmp al, 'a'
    jb .hup
    cmp al, 'f'
    jbe .hnext
    jmp .no
.hup:
    cmp al, 'A'
    jb .no
    cmp al, 'F'
    ja .no
.hnext:
    inc rcx
    jmp .hlp
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

syn_is_bool_tok:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    mov r13d, edx
    cmp r12, 1
    jne .not_tilde
    test r13d, r13d
    jz .no
    cmp byte [rbx], '~'
    je .yes
    jmp .no
.not_tilde:
    lea rdx, [syn_kw_true]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .yes
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_false]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .yes
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_null]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .yes
    test r13d, r13d
    jz .no
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_yes]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .yes
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_no]
    mov ecx, 2
    call syn_eq_ci
    test eax, eax
    jnz .yes
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_on]
    mov ecx, 2
    call syn_eq_ci
    test eax, eax
    jnz .yes
    mov rdi, rbx
    mov rsi, r12
    lea rdx, [syn_kw_off]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .yes
.no:
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret
.yes:
    mov eax, 1
    pop r13
    pop r12
    pop rbx
    ret

syntax_detect_file:
    push rbx
    push r12
    push r13
    mov dword [r15 + ctx.file_syntax], SYN_AUTO
    cmp dword [r15 + ctx.is_pipe], 0
    jne .done
    mov rbx, [r15 + ctx.file_path_u8]
    test rbx, rbx
    jz .done
    mov r12d, [r15 + ctx.file_path_u8_len]
    test r12d, r12d
    jz .done
    mov rcx, r12
.scan_dot:
    test rcx, rcx
    jz .done
    dec rcx
    mov al, [rbx + rcx]
    cmp al, '.'
    je .found_dot
    cmp al, '/'
    je .done
    cmp al, '\'
    je .done
    jmp .scan_dot
.found_dot:
    inc rcx
    lea r13, [rbx + rcx]
    mov rbx, r12
    sub rbx, rcx
    test rbx, rbx
    jz .done
    cmp rbx, 10
    ja .done

    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_json]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_json
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_jsonl]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_json
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_ndjson]
    mov ecx, 6
    call syn_eq_ci
    test eax, eax
    jnz .set_json
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_jsonc]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_json

    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_yml]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_yaml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_yaml]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_yaml

    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_toml]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_ini]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_conf]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_cfg]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_env]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_properties]
    mov ecx, 10
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_service]
    mov ecx, 7
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_socket]
    mov ecx, 6
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_timer]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_target]
    mov ecx, 6
    call syn_eq_ci
    test eax, eax
    jnz .set_ini
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_mount]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_ini

    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_xml]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_html]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_htm]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_svg]
    mov ecx, 3
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_csproj]
    mov ecx, 6
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_props]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_targets]
    mov ecx, 7
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_xaml]
    mov ecx, 4
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
    mov rdi, r13
    mov rsi, rbx
    lea rdx, [syn_ext_axaml]
    mov ecx, 5
    call syn_eq_ci
    test eax, eax
    jnz .set_xml
.done:
    pop r13
    pop r12
    pop rbx
    ret
.set_json:
    mov dword [r15 + ctx.file_syntax], SYN_JSON
    jmp .done
.set_yaml:
    mov dword [r15 + ctx.file_syntax], SYN_YAML
    jmp .done
.set_ini:
    mov dword [r15 + ctx.file_syntax], SYN_INI
    jmp .done
.set_xml:
    mov dword [r15 + ctx.file_syntax], SYN_XML
    jmp .done

syntax_classify_line:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rcx
    mov ebx, edx
    mov eax, r8d
    cmp r13, rax
    jbe .len_ok
    mov r13, rax
.len_ok:
    test r13, r13
    jz .ret0
    mov rdi, r14
    xor eax, eax
    mov rcx, r13
    rep stosb

    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    cmp ebx, SYN_JSON
    je .do_json
    cmp ebx, SYN_YAML
    je .do_yaml
    cmp ebx, SYN_INI
    je .do_ini
    cmp ebx, SYN_XML
    je .do_xml
    call syn_scan_auto
    jmp .ret
.do_json:
    xor ecx, ecx
    call syn_scan_json
    jmp .ret
.do_yaml:
    call syn_scan_yaml
    jmp .ret
.do_ini:
    call syn_scan_ini
    jmp .ret
.do_xml:
    call syn_scan_xml
.ret:
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
.ret0:
    xor eax, eax
    jmp .ret

syn_scan_json:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rbx, rcx
    xor ebp, ebp
.lp:
    cmp rbx, r13
    jae .done
    movzx eax, byte [r12 + rbx]
    cmp al, '/'
    je .chk_cmt
    cmp al, '"'
    je .str
    cmp al, '{'
    je .punct
    cmp al, '}'
    je .punct
    cmp al, '['
    je .punct
    cmp al, ']'
    je .punct
    cmp al, ':'
    je .punct
    cmp al, ','
    je .punct
    cmp al, '-'
    je .chk_num
    call syn_is_digit
    test eax, eax
    jnz .num
    mov al, [r12 + rbx]
    call syn_is_alpha
    test eax, eax
    jnz .ident
    inc rbx
    jmp .lp

.chk_cmt:
    lea rcx, [rbx + 1]
    cmp rcx, r13
    jae .inc_next
    mov al, [r12 + rcx]
    cmp al, '/'
    je .line_cmt
    cmp al, '*'
    jne .inc_next
    lea r8, [rbx + 2]
.bcmt_lp:
    lea rcx, [r8 + 1]
    cmp rcx, r13
    jae .bcmt_eof
    cmp byte [r12 + r8], '*'
    jne .bcmt_i
    cmp byte [r12 + rcx], '/'
    jne .bcmt_i
    lea r8, [rcx + 1]
    jmp .bcmt_fill
.bcmt_i:
    inc r8
    jmp .bcmt_lp
.bcmt_eof:
    mov r8, r13
.bcmt_fill:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r8
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    mov rbx, r8
    jmp .lp
.line_cmt:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r13
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    jmp .done

.punct:
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    inc rbx
    jmp .lp

.str:
    mov r8, rbx
    inc rbx
.str_lp:
    cmp rbx, r13
    jae .str_end
    mov al, [r12 + rbx]
    cmp al, '\'
    jne .str_nq
    add rbx, 2
    jmp .str_lp
.str_nq:
    inc rbx
    cmp al, '"'
    jne .str_lp
.str_end:
    mov r9, rbx
    cmp r9, r13
    jbe .se_ok
    mov r9, r13
.se_ok:
    mov rcx, r9
.la:
    cmp rcx, r13
    jae .str_val
    mov al, [r12 + rcx]
    cmp al, ' '
    je .la_inc
    cmp al, 9
    je .la_inc
    cmp al, ':'
    je .str_key
    jmp .str_val
.la_inc:
    inc rcx
    jmp .la
.str_key:
    mov ecx, SYN_C_KEY
    jmp .str_fill
.str_val:
    mov ecx, SYN_C_STR
    mov rax, r9
    sub rax, r8
    cmp rax, 2
    jb .str_fill
    cmp byte [r12 + r9 - 1], '"'
    jne .str_fill
    lea rdi, [r12 + r8 + 1]
    lea rsi, [rax - 2]
    push r8
    push r9
    call syn_classify_lvl_word
    pop r9
    pop r8
    test eax, eax
    jz .str_str
    mov ecx, eax
    jmp .str_fill
.str_str:
    mov ecx, SYN_C_STR
.str_fill:
    mov rdi, r14
    mov rsi, r8
    mov rdx, r9
    call syn_fill
    mov ebp, 1
    mov rbx, r9
    jmp .lp

.chk_num:
    lea rcx, [rbx + 1]
    cmp rcx, r13
    jae .inc_next
    mov al, [r12 + rcx]
    call syn_is_digit
    test eax, eax
    jz .inc_next
.num:
    mov r8, rbx
    cmp byte [r12 + rbx], '-'
    jne .n_lp
    inc rbx
.n_lp:
    cmp rbx, r13
    jae .n_end
    mov al, [r12 + rbx]
    call syn_is_digit
    test eax, eax
    jnz .n_inc
    mov al, [r12 + rbx]
    cmp al, '.'
    je .n_inc
    cmp al, 'e'
    je .n_inc
    cmp al, 'E'
    je .n_inc
    cmp al, '+'
    je .n_inc
    cmp al, '-'
    je .n_inc
    jmp .n_end
.n_inc:
    inc rbx
    jmp .n_lp
.n_end:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_NUM
    call syn_fill
    mov ebp, 1
    jmp .lp

.ident:
    mov r8, rbx
.id_lp:
    cmp rbx, r13
    jae .id_end
    mov al, [r12 + rbx]
    call syn_is_alpha
    test eax, eax
    jz .id_end
    inc rbx
    jmp .id_lp
.id_end:
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    xor edx, edx
    push r8
    call syn_is_bool_tok
    pop r8
    test eax, eax
    jz .lp
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_BOOL
    call syn_fill
    mov ebp, 1
    jmp .lp

.inc_next:
    inc rbx
    jmp .lp
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_scan_yaml:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor rbx, rbx
    xor ebp, ebp
.skip_ws:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .sw_i
    cmp al, 9
    je .sw_i
    jmp .start
.sw_i:
    inc rbx
    jmp .skip_ws
.start:
    mov al, [r12 + rbx]
    cmp al, '#'
    je .line_cmt
    lea rcx, [rbx + 3]
    cmp rcx, r13
    ja .list_lp
    cmp byte [r12 + rbx], '-'
    jne .chk_dots
    cmp byte [r12 + rbx + 1], '-'
    jne .list_lp
    cmp byte [r12 + rbx + 2], '-'
    jne .list_lp
    jmp .doc_mk
.chk_dots:
    cmp byte [r12 + rbx], '.'
    jne .list_lp
    cmp byte [r12 + rbx + 1], '.'
    jne .list_lp
    cmp byte [r12 + rbx + 2], '.'
    jne .list_lp
.doc_mk:
    cmp rcx, r13
    je .dm_ok
    mov al, [r12 + rcx]
    cmp al, ' '
    je .dm_ok
    cmp al, 9
    jne .list_lp
.dm_ok:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, rcx
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    jmp .done

.line_cmt:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r13
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    jmp .done

.list_lp:
    cmp rbx, r13
    jae .done
    cmp byte [r12 + rbx], '-'
    jne .chk_key
    lea rcx, [rbx + 1]
    cmp rcx, r13
    je .is_dash
    mov al, [r12 + rcx]
    cmp al, ' '
    je .is_dash
    cmp al, 9
    jne .chk_key
.is_dash:
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    inc rbx
.d_ws:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .dw_i
    cmp al, 9
    je .dw_i
    jmp .list_lp
.dw_i:
    inc rbx
    jmp .d_ws

.chk_key:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, '#'
    je .line_cmt
    cmp al, '"'
    je .qkey
    cmp al, 39
    je .qkey
    mov r8, rbx
.uk_lp:
    cmp r8, r13
    jae .val_lp
    mov al, [r12 + r8]
    cmp al, '{'
    je .val_lp
    cmp al, '['
    je .val_lp
    cmp al, '"'
    je .val_lp
    cmp al, 39
    je .val_lp
    cmp al, '#'
    jne .uk_colon
    cmp r8, rbx
    jbe .uk_colon
    mov dl, [r12 + r8 - 1]
    cmp dl, ' '
    je .val_lp
    cmp dl, 9
    je .val_lp
.uk_colon:
    cmp al, ':'
    jne .uk_next
    lea rcx, [r8 + 1]
    cmp rcx, r13
    je .uk_hit
    mov dl, [r12 + rcx]
    cmp dl, ' '
    je .uk_hit
    cmp dl, 9
    je .uk_hit
.uk_next:
    inc r8
    jmp .uk_lp
.uk_hit:
    cmp r8, rbx
    jbe .val_lp
    mov r9, r8
.uk_trim:
    cmp r9, rbx
    jbe .uk_fill
    mov al, [r12 + r9 - 1]
    cmp al, ' '
    je .ut_d
    cmp al, 9
    je .ut_d
    jmp .uk_fill
.ut_d:
    dec r9
    jmp .uk_trim
.uk_fill:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r9
    mov ecx, SYN_C_KEY
    call syn_fill
    mov byte [r14 + r8], SYN_C_PUNCT
    mov ebp, 1
    lea rbx, [r8 + 1]
    jmp .val_lp

.qkey:
    mov r9b, al
    mov r8, rbx
    inc r8
.qk_lp:
    cmp r8, r13
    jae .val_lp
    mov al, [r12 + r8]
    cmp al, '\'
    jne .qk_nq
    cmp r9b, '"'
    jne .qk_nq
    add r8, 2
    jmp .qk_lp
.qk_nq:
    inc r8
    cmp al, r9b
    jne .qk_lp
    cmp r9b, 39
    jne .qk_closed
    cmp r8, r13
    jae .qk_closed
    cmp byte [r12 + r8], 39
    jne .qk_closed
    inc r8
    jmp .qk_lp
.qk_closed:
    mov r10, r8
.qk_ws:
    cmp r8, r13
    jae .val_lp
    mov al, [r12 + r8]
    cmp al, ' '
    je .qk_wsi
    cmp al, 9
    je .qk_wsi
    jmp .qk_col
.qk_wsi:
    inc r8
    jmp .qk_ws
.qk_col:
    cmp al, ':'
    jne .val_lp
    lea rcx, [r8 + 1]
    cmp rcx, r13
    je .qk_hit
    mov al, [r12 + rcx]
    cmp al, ' '
    je .qk_hit
    cmp al, 9
    jne .val_lp
.qk_hit:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r10
    mov ecx, SYN_C_KEY
    call syn_fill
    mov byte [r14 + r8], SYN_C_PUNCT
    mov ebp, 1
    lea rbx, [r8 + 1]

.val_lp:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .v_inc
    cmp al, 9
    je .v_inc
    cmp al, '#'
    je .v_cmt
    cmp al, '"'
    je .v_str
    cmp al, 39
    je .v_str
    cmp al, '!'
    je .v_tag
    cmp al, '&'
    je .v_anc
    cmp al, '*'
    je .v_anc
    cmp al, '{'
    je .v_punct
    cmp al, '}'
    je .v_punct
    cmp al, '['
    je .v_punct
    cmp al, ']'
    je .v_punct
    cmp al, ','
    je .v_punct
    cmp al, ':'
    je .v_colon
    jmp .v_word
.v_colon:
    lea rcx, [rbx + 1]
    cmp rcx, r13
    jae .v_punct
    mov dl, [r12 + rcx]
    cmp dl, ' '
    je .v_punct
    cmp dl, 9
    je .v_punct
    cmp dl, ','
    je .v_punct
    cmp dl, ']'
    je .v_punct
    cmp dl, '}'
    je .v_punct
    jmp .v_word

.v_inc:
    inc rbx
    jmp .val_lp
.v_punct:
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    inc rbx
    jmp .val_lp
.v_cmt:
    test rbx, rbx
    jz .line_cmt
    mov dl, [r12 + rbx - 1]
    cmp dl, ' '
    je .line_cmt
    cmp dl, 9
    je .line_cmt
    jmp .v_word
.v_str:
    mov r9b, al
    mov r8, rbx
    inc rbx
.vs_lp:
    cmp rbx, r13
    jae .vs_end
    mov al, [r12 + rbx]
    cmp al, '\'
    jne .vs_nq
    cmp r9b, '"'
    jne .vs_nq
    add rbx, 2
    jmp .vs_lp
.vs_nq:
    inc rbx
    cmp al, r9b
    jne .vs_lp
    cmp r9b, 39
    jne .vs_end
    cmp rbx, r13
    jae .vs_end
    cmp byte [r12 + rbx], 39
    jne .vs_end
    inc rbx
    jmp .vs_lp
.vs_end:
    cmp rbx, r13
    jbe .vs_ok
    mov rbx, r13
.vs_ok:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_STR
    call syn_fill
    mov ebp, 1
    jmp .val_lp
.v_tag:
    mov r8, rbx
    inc rbx
    cmp rbx, r13
    jae .val_lp
    mov al, [r12 + rbx]
    cmp al, ' '
    je .val_lp
    cmp al, 9
    je .val_lp
.vt_lp:
    cmp rbx, r13
    jae .vt_end
    mov al, [r12 + rbx]
    cmp al, ' '
    je .vt_end
    cmp al, 9
    je .vt_end
    cmp al, ','
    je .vt_end
    cmp al, ']'
    je .vt_end
    cmp al, '}'
    je .vt_end
    inc rbx
    jmp .vt_lp
.vt_end:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_NUM
    call syn_fill
    mov ebp, 1
    jmp .val_lp
.v_anc:
    mov r8, rbx
    inc rbx
    cmp rbx, r13
    jae .val_lp
.va_lp:
    cmp rbx, r13
    jae .va_end
    mov al, [r12 + rbx]
    cmp al, ' '
    je .va_end
    cmp al, 9
    je .va_end
    cmp al, ','
    je .va_end
    cmp al, ']'
    je .va_end
    cmp al, '}'
    je .va_end
    cmp al, ':'
    je .va_end
    inc rbx
    jmp .va_lp
.va_end:
    mov rax, rbx
    sub rax, r8
    cmp rax, 1
    jbe .val_lp
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_BOOL
    call syn_fill
    mov ebp, 1
    jmp .val_lp
.v_word:
    mov r8, rbx
.vw_lp:
    cmp rbx, r13
    jae .vw_end
    mov al, [r12 + rbx]
    cmp al, ' '
    je .vw_end
    cmp al, 9
    je .vw_end
    cmp al, ','
    je .vw_end
    cmp al, ']'
    je .vw_end
    cmp al, '}'
    je .vw_end
    cmp al, '{'
    je .vw_end
    cmp al, '['
    je .vw_end
    cmp al, ':'
    jne .vw_inc
    lea rcx, [rbx + 1]
    cmp rcx, r13
    jae .vw_end
    mov dl, [r12 + rcx]
    cmp dl, ' '
    je .vw_end
    cmp dl, 9
    je .vw_end
    cmp dl, ','
    je .vw_end
    cmp dl, ']'
    je .vw_end
    cmp dl, '}'
    je .vw_end
.vw_inc:
    inc rbx
    jmp .vw_lp
.vw_end:
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    push r8
    call syn_is_number_tok
    pop r8
    test eax, eax
    jnz .vw_num
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    mov edx, 1
    push r8
    call syn_is_bool_tok
    pop r8
    test eax, eax
    jz .val_lp
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_BOOL
    call syn_fill
    mov ebp, 1
    jmp .val_lp
.vw_num:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_NUM
    call syn_fill
    mov ebp, 1
    jmp .val_lp
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_scan_ini:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor rbx, rbx
    xor ebp, ebp
.ws:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .ws_i
    cmp al, 9
    je .ws_i
    jmp .start
.ws_i:
    inc rbx
    jmp .ws
.start:
    mov al, [r12 + rbx]
    cmp al, '#'
    je .cmt
    cmp al, ';'
    je .cmt
    cmp al, '['
    je .sec
    mov r8, rbx
.feq:
    cmp r8, r13
    jae .done
    mov al, [r12 + r8]
    cmp al, '='
    je .eq_hit
    cmp al, '#'
    je .cmt_at
    cmp al, ';'
    je .cmt_at
    cmp al, '"'
    je .done
    cmp al, 39
    je .done
    inc r8
    jmp .feq
.cmt_at:
    mov rbx, r8
.cmt:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r13
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    jmp .done
.sec:
    mov r8, rbx
    inc r8
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    cmp r8, r13
    jae .done
    cmp byte [r12 + r8], '['
    jne .sec_scan
    mov byte [r14 + r8], SYN_C_PUNCT
    inc r8
.sec_scan:
    mov r9, r8
.ss_lp:
    cmp r9, r13
    jae .done
    cmp byte [r12 + r9], ']'
    je .ss_end
    inc r9
    jmp .ss_lp
.ss_end:
    mov rdi, r14
    mov rsi, r8
    mov rdx, r9
    mov ecx, SYN_C_NUM
    call syn_fill
    mov byte [r14 + r9], SYN_C_PUNCT
    inc r9
    cmp r9, r13
    jae .done
    cmp byte [r12 + r9], ']'
    jne .ss_tail
    mov byte [r14 + r9], SYN_C_PUNCT
    inc r9
.ss_tail:
    cmp r9, r13
    jae .done
    mov al, [r12 + r9]
    cmp al, '#'
    je .ss_cmt
    cmp al, ';'
    je .ss_cmt
    inc r9
    jmp .ss_tail
.ss_cmt:
    mov rbx, r9
    jmp .cmt
.eq_hit:
    mov r9, r8
.eq_trim:
    cmp r9, rbx
    jbe .eq_fill
    mov al, [r12 + r9 - 1]
    cmp al, ' '
    je .et_d
    cmp al, 9
    je .et_d
    jmp .eq_fill
.et_d:
    dec r9
    jmp .eq_trim
.eq_fill:
    cmp r9, rbx
    jbe .done
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r9
    mov ecx, SYN_C_KEY
    call syn_fill
    mov byte [r14 + r8], SYN_C_PUNCT
    mov ebp, 1
    lea rbx, [r8 + 1]
.val_lp:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .vi
    cmp al, 9
    je .vi
    cmp al, '#'
    je .cmt
    cmp al, ';'
    je .cmt
    cmp al, '"'
    je .vs
    cmp al, 39
    je .vs
    cmp al, '['
    je .vp
    cmp al, ']'
    je .vp
    cmp al, '{'
    je .vp
    cmp al, '}'
    je .vp
    cmp al, ','
    je .vp
    jmp .vw
.vi:
    inc rbx
    jmp .val_lp
.vp:
    mov byte [r14 + rbx], SYN_C_PUNCT
    inc rbx
    jmp .val_lp
.vs:
    mov r9b, al
    mov r8, rbx
    inc rbx
.vs_lp:
    cmp rbx, r13
    jae .vs_ok
    mov al, [r12 + rbx]
    cmp al, '\'
    jne .vs_nq
    cmp r9b, '"'
    jne .vs_nq
    add rbx, 2
    jmp .vs_lp
.vs_nq:
    inc rbx
    cmp al, r9b
    jne .vs_lp
.vs_ok:
    cmp rbx, r13
    jbe .vs_f
    mov rbx, r13
.vs_f:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_STR
    call syn_fill
    jmp .val_lp
.vw:
    mov r8, rbx
.vw_lp:
    cmp rbx, r13
    jae .vw_e
    mov al, [r12 + rbx]
    cmp al, ' '
    je .vw_e
    cmp al, 9
    je .vw_e
    cmp al, ','
    je .vw_e
    cmp al, ']'
    je .vw_e
    cmp al, '}'
    je .vw_e
    cmp al, '#'
    je .vw_e
    cmp al, ';'
    je .vw_e
    inc rbx
    jmp .vw_lp
.vw_e:
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    push r8
    call syn_is_number_tok
    pop r8
    test eax, eax
    jnz .vw_n
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    mov edx, 1
    push r8
    call syn_is_bool_tok
    pop r8
    test eax, eax
    jz .val_lp
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_BOOL
    call syn_fill
    jmp .val_lp
.vw_n:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_NUM
    call syn_fill
    jmp .val_lp
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_scan_xml:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor rbx, rbx
    xor ebp, ebp
.lp:
    cmp rbx, r13
    jae .done
    cmp byte [r12 + rbx], '<'
    jne .inc
    lea rcx, [rbx + 4]
    cmp rcx, r13
    ja .tag
    cmp byte [r12 + rbx + 1], '!'
    jne .tag
    cmp byte [r12 + rbx + 2], '-'
    jne .tag
    cmp byte [r12 + rbx + 3], '-'
    jne .tag
    mov r8, rbx
    add rbx, 4
.cmt_lp:
    lea rcx, [rbx + 3]
    cmp rcx, r13
    ja .cmt_eof
    cmp byte [r12 + rbx], '-'
    jne .cmt_i
    cmp byte [r12 + rbx + 1], '-'
    jne .cmt_i
    cmp byte [r12 + rbx + 2], '>'
    jne .cmt_i
    add rbx, 3
    jmp .cmt_fill
.cmt_i:
    inc rbx
    jmp .cmt_lp
.cmt_eof:
    mov rbx, r13
.cmt_fill:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    jmp .lp
.tag:
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    inc rbx
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, '/'
    je .t_pfx
    cmp al, '?'
    je .t_pfx
    cmp al, '!'
    jne .t_name
.t_pfx:
    mov byte [r14 + rbx], SYN_C_PUNCT
    inc rbx
.t_name:
    mov r8, rbx
.tn_lp:
    cmp rbx, r13
    jae .tn_end
    mov al, [r12 + rbx]
    call syn_is_word
    test eax, eax
    jnz .tn_i
    mov al, [r12 + rbx]
    cmp al, ':'
    je .tn_i
    jmp .tn_end
.tn_i:
    inc rbx
    jmp .tn_lp
.tn_end:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_BOOL
    call syn_fill
.in_tag:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, '>'
    je .tag_end
    cmp al, '/'
    je .t_p
    cmp al, '?'
    je .t_p
    cmp al, '='
    je .t_p
    cmp al, '"'
    je .t_str
    cmp al, 39
    je .t_str
    call syn_is_word
    test eax, eax
    jnz .t_attr
    inc rbx
    jmp .in_tag
.t_p:
    mov byte [r14 + rbx], SYN_C_PUNCT
    inc rbx
    jmp .in_tag
.tag_end:
    mov byte [r14 + rbx], SYN_C_PUNCT
    inc rbx
    jmp .lp
.t_str:
    mov r9b, al
    mov r8, rbx
    inc rbx
.ts_lp:
    cmp rbx, r13
    jae .ts_f
    mov al, [r12 + rbx]
    inc rbx
    cmp al, r9b
    jne .ts_lp
.ts_f:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_STR
    call syn_fill
    jmp .in_tag
.t_attr:
    mov r8, rbx
.ta_lp:
    cmp rbx, r13
    jae .ta_f
    mov al, [r12 + rbx]
    call syn_is_word
    test eax, eax
    jnz .ta_i
    mov al, [r12 + rbx]
    cmp al, ':'
    je .ta_i
    jmp .ta_f
.ta_i:
    inc rbx
    jmp .ta_lp
.ta_f:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_KEY
    call syn_fill
    jmp .in_tag
.inc:
    inc rbx
    jmp .lp
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_scan_auto:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor rbx, rbx
    xor ebp, ebp
.ws:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .wsi
    cmp al, 9
    je .wsi
    jmp .start
.wsi:
    inc rbx
    jmp .ws
.start:
    cmp byte [r12 + rbx], '{'
    jne .try_brk
    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    mov rcx, rbx
    call syn_scan_json
    mov ebp, eax
    jmp .done

.try_brk:
    cmp byte [r12 + rbx], '['
    jne .try_iso
    mov r8, rbx
    inc r8
    mov r9, rbx
    add r9, 40
    cmp r9, r13
    jbe .tb_lp
    mov r9, r13
.tb_lp:
    cmp r8, r9
    jae .try_iso
    cmp byte [r12 + r8], ']'
    je .tb_chk
    inc r8
    jmp .tb_lp
.tb_chk:
    lea rcx, [rbx + 5]
    cmp rcx, r8
    ja .try_iso
    mov al, [r12 + rbx + 1]
    call syn_is_digit
    test eax, eax
    jz .tb_alpha
    mov al, [r12 + rbx + 2]
    call syn_is_digit
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 3]
    call syn_is_digit
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 4]
    call syn_is_digit
    test eax, eax
    jz .try_iso
    jmp .tb_hit
.tb_alpha:
    lea rcx, [rbx + 8]
    cmp rcx, r8
    ja .try_iso
    mov al, [r12 + rbx + 1]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 2]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 3]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
    cmp byte [r12 + rbx + 4], ' '
    jne .try_iso
    mov al, [r12 + rbx + 5]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 6]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
    mov al, [r12 + rbx + 7]
    call syn_is_alpha
    test eax, eax
    jz .try_iso
.tb_hit:
    mov byte [r14 + rbx], SYN_C_PUNCT
    lea rsi, [rbx + 1]
    mov rdi, r14
    mov rdx, r8
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov byte [r14 + r8], SYN_C_PUNCT
    mov ebp, 1
    lea rbx, [r8 + 1]
    jmp .after_pfx

.try_iso:
    lea rcx, [rbx + 19]
    cmp rcx, r13
    ja .try_syslog
    cmp byte [r12 + rbx + 4], '-'
    jne .try_syslog
    cmp byte [r12 + rbx + 7], '-'
    jne .try_syslog
    mov al, [r12 + rbx + 10]
    cmp al, 'T'
    je .iso_t
    cmp al, 't'
    je .iso_t
    cmp al, ' '
    jne .try_syslog
.iso_t:
    cmp byte [r12 + rbx + 13], ':'
    jne .try_syslog
    cmp byte [r12 + rbx + 16], ':'
    jne .try_syslog
    mov al, [r12 + rbx]
    call syn_is_digit
    test eax, eax
    jz .try_syslog
    mov r8, rbx
    add r8, 19
.iso_ext:
    cmp r8, r13
    jae .iso_fill
    mov al, [r12 + r8]
    call syn_is_digit
    test eax, eax
    jnz .iso_i
    mov al, [r12 + r8]
    cmp al, '.'
    je .iso_i
    cmp al, ','
    je .iso_i
    cmp al, 'Z'
    je .iso_i
    cmp al, 'z'
    je .iso_i
    cmp al, '+'
    je .iso_i
    cmp al, '-'
    je .iso_i
    cmp al, ':'
    je .iso_i
    jmp .iso_fill
.iso_i:
    inc r8
    jmp .iso_ext
.iso_fill:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r8
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    mov rbx, r8
    jmp .after_pfx

.try_syslog:
    lea rcx, [rbx + 15]
    cmp rcx, r13
    ja .after_pfx
    mov al, [r12 + rbx]
    call syn_is_alpha
    test eax, eax
    jz .after_pfx
    mov al, [r12 + rbx + 1]
    call syn_is_alpha
    test eax, eax
    jz .after_pfx
    mov al, [r12 + rbx + 2]
    call syn_is_alpha
    test eax, eax
    jz .after_pfx
    cmp byte [r12 + rbx + 3], ' '
    jne .after_pfx
    lea r8, [rbx + 4]
    cmp r8, r13
    jae .after_pfx
    cmp byte [r12 + r8], ' '
    jne .sys_day
    inc r8
.sys_day:
    cmp r8, r13
    jae .after_pfx
    mov al, [r12 + r8]
    call syn_is_digit
    test eax, eax
    jz .after_pfx
    inc r8
    cmp r8, r13
    jae .after_pfx
    mov al, [r12 + r8]
    call syn_is_digit
    test eax, eax
    jz .sys_dsp
    inc r8
.sys_dsp:
    lea rcx, [r8 + 9]
    cmp rcx, r13
    ja .after_pfx
    cmp byte [r12 + r8], ' '
    jne .after_pfx
    cmp byte [r12 + r8 + 3], ':'
    jne .after_pfx
    cmp byte [r12 + r8 + 6], ':'
    jne .after_pfx
    add r8, 9
.sys_frac:
    cmp r8, r13
    jae .sys_ts
    mov al, [r12 + r8]
    cmp al, '.'
    je .sf_i
    call syn_is_digit
    test eax, eax
    jz .sys_ts
.sf_i:
    inc r8
    jmp .sys_frac
.sys_ts:
    mov rdi, r14
    mov rsi, rbx
    mov rdx, r8
    mov ecx, SYN_C_MUTED
    call syn_fill
    mov ebp, 1
    mov rbx, r8
.sh_ws:
    cmp rbx, r13
    jae .done
    cmp byte [r12 + rbx], ' '
    jne .sh_rd
    inc rbx
    jmp .sh_ws
.sh_rd:
    mov r8, rbx
.sh_lp:
    cmp rbx, r13
    jae .sh_fail
    mov al, [r12 + rbx]
    cmp al, ' '
    je .sh_ok
    cmp al, ':'
    je .sh_fail
    cmp al, '{'
    je .sh_fail
    cmp al, '"'
    je .sh_fail
    cmp al, '='
    je .sh_fail
    inc rbx
    jmp .sh_lp
.sh_fail:
    mov rbx, r8
    jmp .after_pfx
.sh_ok:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_MUTED
    call syn_fill
.su_ws:
    cmp rbx, r13
    jae .done
    cmp byte [r12 + rbx], ' '
    jne .su_rd
    inc rbx
    jmp .su_ws
.su_rd:
    mov r8, rbx
.su_lp:
    cmp rbx, r13
    jae .su_fail
    mov al, [r12 + rbx]
    cmp al, ' '
    je .su_fail
    cmp al, '{'
    je .su_fail
    cmp al, '"'
    je .su_fail
    cmp al, '='
    je .su_fail
    cmp al, '['
    je .su_pid
    cmp al, ':'
    je .su_col
    inc rbx
    jmp .su_lp
.su_fail:
    mov rbx, r8
    jmp .after_pfx
.su_col:
    cmp rbx, r8
    jbe .su_fail
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_INFO
    call syn_fill
    mov byte [r14 + rbx], SYN_C_PUNCT
    inc rbx
    jmp .after_pfx
.su_pid:
    mov r9, rbx
    inc r9
    mov r10, r9
.sp_lp:
    cmp r10, r13
    jae .su_fail
    mov al, [r12 + r10]
    call syn_is_digit
    test eax, eax
    jz .sp_end
    inc r10
    jmp .sp_lp
.sp_end:
    cmp r10, r9
    jbe .su_fail
    lea rcx, [r10 + 1]
    cmp rcx, r13
    jae .su_fail
    cmp byte [r12 + r10], ']'
    jne .su_fail
    cmp byte [r12 + r10 + 1], ':'
    jne .su_fail
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_INFO
    call syn_fill
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov rdi, r14
    mov rsi, r9
    mov rdx, r10
    mov ecx, SYN_C_NUM
    call syn_fill
    mov byte [r14 + r10], SYN_C_PUNCT
    mov byte [r14 + r10 + 1], SYN_C_PUNCT
    lea rbx, [r10 + 2]

.after_pfx:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, ' '
    je .ap_i
    cmp al, 9
    je .ap_i
    jmp .ap_chk
.ap_i:
    inc rbx
    jmp .after_pfx
.ap_chk:
    cmp byte [r12 + rbx], '{'
    jne .ap_body
    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    mov rcx, rbx
    call syn_scan_json
    or ebp, eax
    jmp .done
.ap_body:
    mov rdi, r12
    mov rsi, r13
    mov rdx, r14
    mov rcx, rbx
    call syn_scan_log_body
    or ebp, eax
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_scan_log_body:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rbx, rcx
    xor ebp, ebp
.lp:
    cmp rbx, r13
    jae .done
    mov al, [r12 + rbx]
    cmp al, '['
    je .brk
    cmp al, '"'
    je .qstr
    call syn_is_alpha
    test eax, eax
    jnz .word
    mov al, [r12 + rbx]
    cmp al, '_'
    je .word
    inc rbx
    jmp .lp

.brk:
    mov r8, rbx
    inc r8
.blp:
    cmp r8, r13
    jae .b_inc
    mov al, [r12 + r8]
    cmp al, ']'
    je .bend
    call syn_is_alpha
    test eax, eax
    jz .b_inc
    mov rax, r8
    sub rax, rbx
    cmp rax, 10
    ja .b_inc
    inc r8
    jmp .blp
.bend:
    lea rdi, [r12 + rbx + 1]
    mov rsi, r8
    sub rsi, rbx
    dec rsi
    push r8
    call syn_classify_lvl_word
    pop r8
    test eax, eax
    jz .b_inc
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ecx, eax
    lea rsi, [rbx + 1]
    mov rdi, r14
    mov rdx, r8
    call syn_fill
    mov byte [r14 + r8], SYN_C_PUNCT
    mov ebp, 1
    lea rbx, [r8 + 1]
    jmp .lp
.b_inc:
    inc rbx
    jmp .lp

.qstr:
    mov r8, rbx
    inc rbx
.qslp:
    cmp rbx, r13
    jae .qsend
    mov al, [r12 + rbx]
    cmp al, '\'
    jne .qsnq
    add rbx, 2
    jmp .qslp
.qsnq:
    inc rbx
    cmp al, '"'
    jne .qslp
.qsend:
    cmp rbx, r13
    jbe .qsok
    mov rbx, r13
.qsok:
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_STR
    call syn_fill
    mov ebp, 1
    jmp .lp

.word:
    mov r8, rbx
.wlp:
    cmp rbx, r13
    jae .wend
    mov al, [r12 + rbx]
    call syn_is_word
    test eax, eax
    jz .wend
    inc rbx
    jmp .wlp
.wend:
    test r8, r8
    jz .lb_ok
    mov al, [r12 + r8 - 1]
    cmp al, ' '
    je .lb_ok
    cmp al, 9
    je .lb_ok
    cmp al, ','
    je .lb_ok
    cmp al, '['
    je .lb_ok
    cmp al, '('
    je .lb_ok
    cmp al, ':'
    je .lb_ok
    cmp al, '|'
    je .lb_ok
    jmp .lp
.lb_ok:
    cmp rbx, r13
    jae .chk_lvl
    cmp byte [r12 + rbx], '='
    jne .chk_lvl
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    mov ecx, SYN_C_KEY
    call syn_fill
    mov byte [r14 + rbx], SYN_C_PUNCT
    mov ebp, 1
    inc rbx
    cmp rbx, r13
    jae .done
    cmp byte [r12 + rbx], '"'
    je .qstr
    mov r8, rbx
.vlp:
    cmp rbx, r13
    jae .vend
    mov al, [r12 + rbx]
    cmp al, ' '
    je .vend
    cmp al, 9
    je .vend
    cmp al, ','
    je .vend
    inc rbx
    jmp .vlp
.vend:
    cmp rbx, r8
    jbe .lp
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    push r8
    call syn_classify_lvl_word
    pop r8
    test eax, eax
    jnz .vfill
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    push r8
    call syn_is_number_tok
    pop r8
    test eax, eax
    jz .vbool
    mov eax, SYN_C_NUM
    jmp .vfill
.vbool:
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    xor edx, edx
    push r8
    call syn_is_bool_tok
    pop r8
    test eax, eax
    jz .vstr
    mov eax, SYN_C_BOOL
    jmp .vfill
.vstr:
    mov eax, SYN_C_STR
.vfill:
    mov ecx, eax
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    call syn_fill
    jmp .lp

.chk_lvl:
    cmp rbx, r13
    je .rb_ok
    mov al, [r12 + rbx]
    cmp al, ' '
    je .rb_ok
    cmp al, 9
    je .rb_ok
    cmp al, ':'
    je .rb_ok
    cmp al, '|'
    je .rb_ok
    cmp al, ']'
    je .rb_ok
    cmp al, ','
    je .rb_ok
    jmp .lp
.rb_ok:
    lea rdi, [r12 + r8]
    mov rsi, rbx
    sub rsi, r8
    push r8
    call syn_classify_lvl_word
    pop r8
    test eax, eax
    jz .lp
    mov ecx, eax
    mov rdi, r14
    mov rsi, r8
    mov rdx, rbx
    call syn_fill
    mov ebp, 1
    jmp .lp
.done:
    mov eax, ebp
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret

syn_ext_json       db 'json'
syn_ext_jsonl      db 'jsonl'
syn_ext_ndjson     db 'ndjson'
syn_ext_jsonc      db 'jsonc'
syn_ext_yml        db 'yml'
syn_ext_yaml       db 'yaml'
syn_ext_toml       db 'toml'
syn_ext_ini        db 'ini'
syn_ext_conf       db 'conf'
syn_ext_cfg        db 'cfg'
syn_ext_env        db 'env'
syn_ext_properties db 'properties'
syn_ext_service    db 'service'
syn_ext_socket     db 'socket'
syn_ext_timer      db 'timer'
syn_ext_target     db 'target'
syn_ext_mount      db 'mount'
syn_ext_xml        db 'xml'
syn_ext_html       db 'html'
syn_ext_htm        db 'htm'
syn_ext_svg        db 'svg'
syn_ext_csproj     db 'csproj'
syn_ext_props      db 'props'
syn_ext_targets    db 'targets'
syn_ext_xaml       db 'xaml'
syn_ext_axaml      db 'axaml'

syn_kw_error       db 'error'
syn_kw_fatal       db 'fatal'
syn_kw_critical    db 'critical'
syn_kw_crit        db 'crit'
syn_kw_panic       db 'panic'
syn_kw_err         db 'err'
syn_kw_warn        db 'warn'
syn_kw_warning     db 'warning'
syn_kw_info        db 'info'
syn_kw_debug       db 'debug'
syn_kw_trace       db 'trace'
syn_kw_notice      db 'notice'
syn_kw_true        db 'true'
syn_kw_false       db 'false'
syn_kw_null        db 'null'
syn_kw_yes         db 'yes'
syn_kw_no          db 'no'
syn_kw_on          db 'on'
syn_kw_off         db 'off'
