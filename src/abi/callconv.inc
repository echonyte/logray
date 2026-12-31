macro win_enter extra {
    push rbp
    mov rbp, rsp
    and rsp, -16
    sub rsp, 32 + extra
}

macro win_leave {
    mov rsp, rbp
    pop rbp
}

; win64 starts with rsp = 16n+8, push rbp aligns it to 16n, so extra must be 16*k
macro assert_align16 extra {
    assert (extra and 15) = 0
}
