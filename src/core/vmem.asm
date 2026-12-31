VMEM_COMMIT_STEP = 1048576

vmem_arr_init:
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rsi
    mov qword [rbx + va.base], 0
    mov qword [rbx + va.reserved], 0
    mov qword [rbx + va.committed], 0
    mov qword [rbx + va.used], 0
    mov rdi, r12
    call sys_vmem_reserve
    test rax, rax
    jz .fail
    mov [rbx + va.base], rax
    mov [rbx + va.reserved], r12
    xor eax, eax
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r12
    pop rbx
    ret

vmem_arr_ensure:
    push rbx
    push r12
    push r13
    mov rbx, rdi
    mov r12, rsi
    cmp r12, [rbx + va.committed]
    jbe .ok
    cmp r12, [rbx + va.reserved]
    ja .fail
    mov rax, r12
    add rax, VMEM_COMMIT_STEP - 1
    and rax, -VMEM_COMMIT_STEP
    cmp rax, [rbx + va.reserved]
    jbe .clamp_ok
    mov rax, [rbx + va.reserved]
.clamp_ok:
    mov r13, rax
    sub rax, [rbx + va.committed]
    mov rdi, [rbx + va.base]
    add rdi, [rbx + va.committed]
    mov rsi, rax
    call sys_vmem_commit
    test rax, rax
    jz .fail
    mov [rbx + va.committed], r13
.ok:
    xor eax, eax
    pop r13
    pop r12
    pop rbx
    ret
.fail:
    mov eax, -1
    pop r13
    pop r12
    pop rbx
    ret

vmem_arr_free:
    push rbx
    mov rbx, rdi
    mov rdi, [rbx + va.base]
    test rdi, rdi
    jz .zero
    mov rsi, [rbx + va.reserved]
    call sys_vmem_free
.zero:
    mov qword [rbx + va.base], 0
    mov qword [rbx + va.reserved], 0
    mov qword [rbx + va.committed], 0
    mov qword [rbx + va.used], 0
    pop rbx
    ret
