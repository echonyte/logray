format ELF64 executable 3
entry start

include 'abi/callconv.inc'
include 'abi/theme.inc'
include 'abi/types.inc'

segment readable executable

start:
    mov rax, [rsp]
    mov [lin_argc], rax
    lea rbx, [rsp + 8]
    mov [lin_argv], rbx
    lea rcx, [rbx + rax * 8 + 8]
    mov [lin_envp], rcx
    and rsp, -16

    lea r15, [app_ctx]
    call simd_init

    mov rdi, 262144 + 64
    call sys_alloc
    mov [r15 + ctx.ui_read_buf], rax

    mov rdi, IDX_BATCH_SIZE + 64
    call sys_alloc
    mov [r15 + ctx.idx_read_buf], rax

    mov rdi, 65536 * 4
    call sys_alloc
    mov [r15 + ctx.idx_nl_buf], rax

    mov rdi, IDX_BATCH_SIZE + 4096 + 64
    call sys_alloc
    mov [r15 + ctx.srch_read_buf], rax

    mov rdi, 256
    call sys_alloc
    mov [r15 + ctx.query_buf], rax

    mov rdi, 512
    call sys_alloc
    mov [r15 + ctx.file_path_u8], rax

    call file_parse_cmdline
    mov r14d, eax
    call cli_check_flags
    test eax, eax
    jz .no_cli_flg
    xor edi, edi
    call sys_exit
.no_cli_flg:

    mov rdi, 512
    call sys_alloc
    mov [r15 + ctx.input_buf], rax

    mov rdi, MAX_FIELDS * sizeof.Field
    call sys_alloc
    mov [r15 + ctx.insp_fields_buf], rax

    mov rdi, 4096
    call sys_alloc
    mov [r15 + ctx.insp_line_buf], rax

    mov rdi, 4096
    call sys_alloc
    mov [r15 + ctx.scratch_buf], rax

    mov rdi, RECENT_MAX * RECENT_STRIDE
    call sys_alloc
    mov [r15 + ctx.recent_buf], rax
    mov eax, DEFAULT_MAX_SPOOL
    mov [r15 + ctx.max_spool], rax
    call config_load

    call sys_create_event
    mov [r15 + ctx.srch_wake], rax

    lea rdi, [searcher_thread_entry]
    mov rsi, r15
    call sys_create_thread
    mov [r15 + ctx.srch_thread], rax

    call tui_init
    test eax, eax
    jnz .fail

    call render_init
    test eax, eax
    jnz .shutdown_fail

    test r14d, r14d
    jz .chk_pipe
    call file_open_current
    test eax, eax
    jz .rec_start
    mov dword [r15 + ctx.open_err], 1
    lea rax, [ui_str_oerr]
    mov [r15 + ctx.status_msg], rax
    mov dword [r15 + ctx.status_msg_len], ui_str_oerr_len
    mov dword [r15 + ctx.status_kind], ST_ERR
    jmp .loop
.rec_start:
    call cli_apply_options
    mov rdi, [r15 + ctx.file_path_u8]
    mov esi, [r15 + ctx.file_path_u8_len]
    call config_record_recent
    jmp .loop
.chk_pipe:
    call sys_get_stdin_type
    cmp eax, FILE_TYPE_PIPE
    jne .loop
    call pipe_spool_start
    test eax, eax
    jnz .loop
    call cli_apply_options

.loop:
    call cli_apply_pending_tail
    call filter_apply_pending_jump
    call ui_draw
    call render_frame
    cmp dword [r15 + ctx.quit], 0
    jne .exit_ok

.poll_wait:
    lea rdi, [ev_buf]
    mov esi, -1
    cmp dword [r15 + ctx.tail_active], 0
    je .poll
    cmp dword [r15 + ctx.is_pipe], 0
    je .poll_tail
    cmp dword [r15 + ctx.pipe_eof], 0
    je .poll_tail
    mov rax, [r15 + ctx.indexed_bytes]
    cmp rax, [r15 + ctx.file_size]
    jae .poll
.poll_tail:
    mov esi, 250
.poll:
    call tui_poll_event
    test eax, eax
    jz .on_timeout
    xor ebx, ebx
    xor ebp, ebp
    cmp dword [ev_buf + ev.type], UI_EVENT_QUIT
    jne .first_not_quit
    mov dword [r15 + ctx.quit], 1
    jmp .exit_ok
.first_not_quit:
    cmp dword [ev_buf + ev.type], UI_EVENT_WAKE
    jne .first_handle
    mov ebp, 1
    jmp .drain_loop
.first_handle:
    mov r12d, dword [ev_buf + ev.type]
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp r12d, UI_EVENT_RESIZE
    je .loop
.drain_loop:
    cmp dword [r15 + ctx.quit], 0
    jne .exit_ok
    cmp ebx, 256
    jae .after_drain
    lea rdi, [ev_buf]
    xor esi, esi
    call tui_poll_event
    test eax, eax
    jz .after_drain
    inc ebx
    cmp dword [ev_buf + ev.type], UI_EVENT_QUIT
    jne .dr_not_quit
    mov dword [r15 + ctx.quit], 1
    jmp .exit_ok
.dr_not_quit:
    cmp dword [ev_buf + ev.type], UI_EVENT_WAKE
    jne .dr_handle
    mov ebp, 1
    jmp .drain_loop
.dr_handle:
    mov r12d, dword [ev_buf + ev.type]
    lea rdi, [ev_buf]
    call ui_handle_event
    cmp r12d, UI_EVENT_RESIZE
    je .loop
    jmp .drain_loop
.after_drain:
    test ebp, ebp
    jz .loop
    cmp dword [r15 + ctx.edit_mode], 0
    jne .loop
    cmp dword [r15 + ctx.is_pipe], 0
    jne .do_tail_poll
    cmp dword [r15 + ctx.tail_active], 0
    je .loop
.do_tail_poll:
    call indexer_poll_tail
    jmp .loop

.on_timeout:
    cmp dword [r15 + ctx.edit_mode], 0
    jne .poll_wait
    cmp dword [r15 + ctx.tail_active], 0
    je .poll_wait
    call indexer_poll_tail
    test eax, eax
    jz .poll_wait
    jmp .loop

.exit_ok:
    lock inc dword [r15 + ctx.srch_req]
    mov rdi, [r15 + ctx.srch_wake]
    test rdi, rdi
    jz .no_sw
    call sys_set_event
.no_sw:
    mov rdi, [r15 + ctx.srch_thread]
    test rdi, rdi
    jz .no_st
    mov esi, -1
    call sys_wait_handle
    mov qword [r15 + ctx.srch_thread], 0
.no_st:
    mov rdi, [r15 + ctx.srch_wake]
    test rdi, rdi
    jz .no_swc
    call sys_close
    mov qword [r15 + ctx.srch_wake], 0
.no_swc:
    call pipe_spool_stop
    call editor_free
    call file_close_current
    call render_free
    call tui_shutdown
    xor edi, edi
    call sys_exit

.shutdown_fail:
    call tui_shutdown
.fail:
    mov edi, 1
    call sys_exit

include 'platform/lin64/sys_lin64.asm'
include 'simd/scan_sse2.asm'
include 'simd/scan_avx2.asm'
include 'simd/dispatch.asm'
include 'core/vmem.asm'
include 'parsers/json_lite.asm'
include 'parsers/logfmt.asm'
include 'parsers/format_detect.asm'
include 'parsers/ansi.asm'
include 'parsers/syntax.asm'
include 'core/query.asm'
include 'core/filter.asm'
include 'core/indexer.asm'
include 'platform/lin64/file_lin64.asm'
include 'core/file_io.asm'
include 'core/pipe_spool.asm'
include 'core/export.asm'
include 'core/editor.asm'
include 'core/config.asm'
include 'frontend/tui/tui_render.asm'
include 'core/viewport.asm'
include 'core/ui_state.asm'
include 'core/ui_draw.asm'
include 'core/editor_ui.asm'
include 'frontend/tui/tui_input.asm'
include 'frontend/tui/tui_lin64.asm'

segment readable writeable

align 16
fn_scan_newlines dq 0
fn_find_span     dq 0
fn_scan_flags    dq 0
lin_argc         dq 0
lin_argv         dq 0
lin_envp         dq 0
lin_clip_ptr     dq 0
lin_clip_cap     dq 0
lin_clip_len     dq 0
tui_esc_deadline dq 0
tui_sig_winch_fd dq -1
tui_sig_quit_fd  dq -1
tui_tty_fd       dq -1
tui_in_len       dq 0
tui_orig_termios rb 64
tui_raw_termios  rb 64
tui_in_buf       rb 1024
lin_spool_path   rb 1024
align 16
app_ctx          rb sizeof.AppCtx
align 16
ev_buf           rb sizeof.UiEvent
