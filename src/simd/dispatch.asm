scan_newlines_scalar:
    xor eax, eax
    xor r8d, r8d
.loop:
    cmp r8, rsi
    jae .done
    cmp byte [rdi + r8], 10
    jne .next
    test rdx, rdx
    jz .inc
    cmp rax, rcx
    jae .inc
    mov [rdx + rax * 4], r8d
.inc:
    inc rax
.next:
    inc r8
    jmp .loop
.done:
    ret

simd_init:
    push rbx
    lea rax, [scan_newlines_sse2]
    mov [fn_scan_newlines], rax
    lea rax, [find_span_sse2]
    mov [fn_find_span], rax
    lea rax, [scan_flags_sse2]
    mov [fn_scan_flags], rax
    mov dword [r15 + ctx.simd_level], 1

    mov eax, 1
    xor ecx, ecx
    cpuid
    test ecx, (1 shl 27)
    jz .done
    test ecx, (1 shl 28)
    jz .done

    xor ecx, ecx
    xgetbv
    and eax, 6
    cmp eax, 6
    jne .done

    mov eax, 7
    xor ecx, ecx
    cpuid
    test ebx, (1 shl 5)
    jz .done

    lea rax, [scan_newlines_avx2]
    mov [fn_scan_newlines], rax
    lea rax, [find_span_avx2]
    mov [fn_find_span], rax
    lea rax, [scan_flags_avx2]
    mov [fn_scan_flags], rax
    mov dword [r15 + ctx.simd_level], 2

.done:
    pop rbx
    ret
