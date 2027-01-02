UI_EVENT_NONE   = 0
UI_EVENT_KEY    = 1
UI_EVENT_CHAR   = 2
UI_EVENT_MOUSE  = 3
UI_EVENT_RESIZE = 4
UI_EVENT_WAKE   = 5
UI_EVENT_QUIT   = 6

MOD_SHIFT = 1
MOD_CTRL  = 2
MOD_ALT   = 4

KEY_ESC       = 1
KEY_ENTER     = 2
KEY_TAB       = 3
KEY_BACKSPACE = 4
KEY_UP        = 5
KEY_DOWN      = 6
KEY_LEFT      = 7
KEY_RIGHT     = 8
KEY_HOME      = 9
KEY_END       = 10
KEY_PGUP      = 11
KEY_PGDN      = 12
KEY_F3        = 13
KEY_F12       = 14
KEY_DELETE      = 15
KEY_F4          = 16
KEY_PASTE_START = 17
KEY_PASTE_END   = 18

MOUSE_DOWN       = 1
MOUSE_UP         = 2
MOUSE_MOVE       = 3
MOUSE_WHEEL_UP   = 4
MOUSE_WHEEL_DOWN = 5

CELL_BOLD      = 1
CELL_DIM       = 2
CELL_UNDERLINE = 4

CHUNK_SIZE      = 65536
IDX_BATCH_SIZE  = 1048576
CHUNK_FLAG_ERR  = 1
CHUNK_FLAG_WARN = 2

MODE_ALL     = 0
MODE_FILTER  = 1
INPUT_NONE   = 0
INPUT_OPEN   = 1
INPUT_SEARCH = 2
INPUT_GOTO         = 3
INPUT_EXPORT       = 4
INPUT_SAVE         = 5
INPUT_CONFIRM_EXIT = 6
INPUT_EDIT_FIND    = 7

SAVE_FLAG_CRLF       = 1
SAVE_FLAG_BOM        = 2
SAVE_FLAG_STRIP_ANSI = 4

PIECE_SRC_ORIG = 0
PIECE_SRC_ADD  = 1

UNDO_INS = 1
UNDO_DEL = 2

RECENT_MAX        = 5
RECENT_STRIDE     = 512
DEFAULT_MAX_SPOOL = 2147483648

LVL_BIT_ERR  = 1
LVL_BIT_WARN = 2
LVL_BIT_INFO = 4

MAX_QUERY_TERMS = 8

FLD_STR    = 0
FLD_NUM    = 1
FLD_BOOL   = 2
MAX_FIELDS = 32

WARN_NONE    = 0
WARN_ARCHIVE = 1
WARN_UTF16   = 2
WARN_BINARY  = 3

ST_INFO = 0
ST_WARN = 1
ST_ERR  = 2

TH_SEL_BG = 0x002d4259
TH_SEL_FG = TH_FG_BRIGHT

virtual at 0
    ev.type  dd ?
    ev.mods  dd ?
    ev.code  dd ?
    ev.x     dd ?
    ev.y     dd ?
    ev.extra dd ?
    ev.phys  dd ?
    ev.pad   dd ?
    sizeof.UiEvent = $
end virtual
assert sizeof.UiEvent = 32

virtual at 0
    cell.cp    dd ?
    cell.fg    dd ?
    cell.bg    dd ?
    cell.flags dw ?
    cell.width db ?
    cell.pad   db ?
    sizeof.Cell = $
end virtual
assert sizeof.Cell = 16

virtual at 0
    va.base      dq ?
    va.reserved  dq ?
    va.committed dq ?
    va.used      dq ?
    sizeof.VmemArray = $
end virtual
assert sizeof.VmemArray = 32

virtual at 0
    cp.byte_off dq ?
    cp.line_num dq ?
    sizeof.Checkpoint = $
end virtual
assert sizeof.Checkpoint = 16

virtual at 0
    qt.ptr dq ?
    qt.len dd ?
    qt.pad dd ?
    sizeof.QueryTerm = $
end virtual
assert sizeof.QueryTerm = 16

virtual at 0
    fld.kptr dq ?
    fld.vptr dq ?
    fld.klen dd ?
    fld.vlen dd ?
    fld.kind dd ?
    fld.pad  dd ?
    sizeof.Field = $
end virtual
assert sizeof.Field = 32

virtual at 0
    pc.src    dd ?
    pc.pad    dd ?
    pc.off    dq ?
    pc.len    dq ?
    pc.nl_cnt dq ?
    sizeof.Piece = $
end virtual
assert sizeof.Piece = 32

virtual at 0
    uo.kind    dd ?
    uo.pad     dd ?
    uo.doc_off dq ?
    uo.len     dq ?
    uo.buf_off dq ?
    sizeof.UndoOp = $
end virtual
assert sizeof.UndoOp = 32

virtual at 0
    ed.pieces         rb sizeof.VmemArray
    ed.add_buf        rb sizeof.VmemArray
    ed.undo_ops       rb sizeof.VmemArray
    ed.undo_data      rb sizeof.VmemArray
    ed.redo_ops       rb sizeof.VmemArray
    ed.piece_cnt      dq ?
    ed.add_len        dq ?
    ed.undo_cnt       dq ?
    ed.undo_data_len  dq ?
    ed.redo_cnt       dq ?
    ed.doc_bytes      dq ?
    ed.doc_lines      dq ?
    ed.cur_line       dq ?
    ed.cur_byte       dq ?
    ed.top_line       dq ?
    ed.line_buf       dq ?
    ed.line_cap       dq ?
    ed.tmp_buf        dq ?
    ed.sel_anchor     dq ?
    ed.want_col       dd ?
    ed.horiz_off      dd ?
    ed.orig_crlf      dd ?
    ed.orig_bom       dd ?
    ed.new_file       dd ?
    ed.pending_action dd ?
    ed.sel_active     dd ?
    ed.text_dragging  dd ?
    ed.in_paste       dd ?
    ed.undo_warned    dd ?
    ed.find_len       dd ?
    ed.pad0           dd ?
    ed.find_buf       rb 256
    ed.cache_line     dq ?
    ed.cache_off      dq ?
    ed.cache_valid    dd ?
    ed.cache_pad      dd ?
    sizeof.EditState = $
end virtual
assert sizeof.EditState = 600

virtual at 0
    ctx.cols               dd ?
    ctx.rows               dd ?
    ctx.quit               dd ?
    ctx.debug_overlay      dd ?
    ctx.inspector_open     dd ?
    ctx.full_redraw        dd ?
    ctx.cell_cap           dd ?
    ctx.mouse_x            dd ?
    ctx.mouse_y            dd ?
    ctx.last_key           dd ?
    ctx.last_char          dd ?
    ctx.last_mods          dd ?
    ctx.frame_count        dq ?
    ctx.dirty_cells        dq ?
    ctx.last_frame_bytes   dq ?
    ctx.curr_cells         dq ?
    ctx.prev_cells         dq ?
    ctx.out_buf            dq ?
    ctx.out_cap            dq ?
    ctx.out_len            dq ?
    ctx.write_fn           dq ?
    ctx.plat_in            dq ?
    ctx.plat_out           dq ?
    ctx.plat_wake          dq ?
    ctx.plat_orig_in_mode  dd ?
    ctx.plat_orig_out_mode dd ?
    ctx.plat_surrogate     dd ?
    ctx.plat_orig_cp       dd ?
    ctx.plat_hwnd          dq ?
    ctx.plat_orig_alpha    dd ?
    ctx.plat_alpha_saved   dd ?
    ctx.simd_level         dd ?
    ctx.has_file           dd ?
    ctx.index_done         dd ?
    ctx.ends_with_nl       dd ?
    ctx.file_handle_ui     dq ?
    ctx.file_handle_idx    dq ?
    ctx.idx_thread         dq ?
    ctx.file_size          dq ?
    ctx.data_start_offset  dq ?
    ctx.indexed_bytes      dq ?
    ctx.total_lines        dq ?
    ctx.cp_count           dq ?
    ctx.chunk_count        dq ?
    ctx.top_line           dq ?
    ctx.cur_line           dq ?
    ctx.horiz_off          dd ?
    ctx.sb_dragging        dd ?
    ctx.cp_arr             rb sizeof.VmemArray
    ctx.flag_arr           rb sizeof.VmemArray
    ctx.ui_read_buf        dq ?
    ctx.idx_read_buf       dq ?
    ctx.idx_nl_buf         dq ?
    ctx.scratch_buf        dq ?
    ctx.scratch_pos        dq ?
    ctx.file_path_w        dq ?
    ctx.file_path_u8       dq ?
    ctx.file_path_u8_len   dd ?
    ctx.edit_mode          dd ?
    ctx.input_mode         dd ?
    ctx.open_err           dd ?
    ctx.input_len          dd ?
    ctx.edit_dirty         dd ?
    ctx.input_buf          dq ?
    ctx.view_mode          dd ?
    ctx.case_sensitive     dd ?
    ctx.lvl_filter         dd ?
    ctx.search_gen         dd ?
    ctx.doc_gen            dd ?
    ctx.ack_idx            dd ?
    ctx.ack_srch           dd ?
    ctx.srch_req           dd ?
    ctx.search_state       dq ?
    ctx.total_matches      dq ?
    ctx.filter_top         dq ?
    ctx.filter_cur         dq ?
    ctx.file_handle_srch   dq ?
    ctx.srch_thread        dq ?
    ctx.srch_wake          dq ?
    ctx.srch_read_buf      dq ?
    ctx.match_prefix_arr   rb sizeof.VmemArray
    ctx.query_buf          dq ?
    ctx.query_len          dd ?
    ctx.pos_count          dd ?
    ctx.neg_count          dd ?
    ctx.query_active       dd ?
    ctx.pos_terms          rb MAX_QUERY_TERMS * sizeof.QueryTerm
    ctx.neg_terms          rb MAX_QUERY_TERMS * sizeof.QueryTerm
    ctx.status_msg         dq ?
    ctx.status_msg_len     dd ?
    ctx.save_flags         dd ?
    ctx.search_origin_line dq ?
    ctx.search_origin_top  dq ?
    ctx.cur_match_idx      dq ?
    ctx.pending_jump       dd ?
    ctx.tail_active        dd ?
    ctx.tail_paused        dd ?
    ctx.file_warning       dd ?
    ctx.warn_dismissed     dd ?
    ctx.insp_field_count   dd ?
    ctx.insp_fields_buf    dq ?
    ctx.insp_line_buf      dq ?
    ctx.insp_line_len      dd ?
    ctx.ansi_mode          dd ?
    ctx.is_pipe            dd ?
    ctx.pipe_eof           dd ?
    ctx.pipe_limit_hit     dd ?
    ctx.recent_count       dd ?
    ctx.pipe_handle        dq ?
    ctx.pipe_thread        dq ?
    ctx.spool_size         dq ?
    ctx.max_spool          dq ?
    ctx.recent_buf         dq ?
    ctx.recent_lens        rd 6
    ctx.plat_orig_cur_size dd ?
    ctx.plat_orig_cur_vis  dd ?
    ctx.edit_ptr           dq ?
    ctx.srch_incr_from     dq ?
    ctx.poll_fn            dq ?
    ctx.cur_byte           dq ?
    ctx.sel_anchor_line    dq ?
    ctx.sel_anchor_byte    dq ?
    ctx.want_col           dd ?
    ctx.sel_active         dd ?
    ctx.text_dragging      dd ?
    ctx.pad_sel            dd ?
    ctx.dbl_click_ts       dq ?
    ctx.dbl_click_line     dq ?
    ctx.dbl_click_byte     dq ?
    ctx.pipe_cancel        dq ?
    ctx.status_kind        dd ?
    ctx.prev_tail_paused   dd ?
    ctx.srch_saved_len     dd ?
    ctx.srch_saved_mode    dd ?
    ctx.srch_saved_buf     rb 256
    ctx.alert_mode         dd ?
    ctx.alert_pending      dd ?
    ctx.index_ms           dq ?
    ctx.cli_action         dd ?
    ctx.cli_tail           dd ?
    ctx.cli_query_set      dd ?
    ctx.cli_wait_query     dd ?
    ctx.cli_end_opts       dd ?
    ctx.cli_tail_pending   dd ?
    ctx.syntax_off         dd ?
    ctx.file_syntax        dd ?
    sizeof.AppCtx = $
end virtual
assert (ctx.frame_count and 7) = 0
assert (ctx.curr_cells and 7) = 0
assert (ctx.write_fn and 7) = 0
assert (ctx.plat_hwnd and 7) = 0
assert (ctx.file_handle_ui and 7) = 0
assert (ctx.cp_arr and 7) = 0
assert (ctx.ui_read_buf and 7) = 0
assert (ctx.search_state and 7) = 0
assert (ctx.match_prefix_arr and 7) = 0
assert (ctx.pos_terms and 7) = 0
assert (ctx.search_origin_line and 7) = 0
assert (ctx.insp_fields_buf and 7) = 0
assert (ctx.pipe_handle and 7) = 0
assert (ctx.edit_ptr and 7) = 0
assert (ctx.poll_fn and 7) = 0
assert (ctx.cur_byte and 7) = 0
assert (ctx.dbl_click_ts and 7) = 0
assert (ctx.pipe_cancel and 7) = 0
assert (ctx.index_ms and 7) = 0
assert sizeof.AppCtx = 1440
