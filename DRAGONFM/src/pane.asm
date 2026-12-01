; ---------------------------------------------------------------------------
; pane.asm - the file panes (icon and details views, selection, keyboard)
;
; Each pane is a child window of class "DFMPane" with a PANE structure in
; DGROUP.  Directory entries live in one far global block per pane
; (32 bytes per entry, grown on demand).
; ---------------------------------------------------------------------------
section .text

; pane_ptr: AX = pane index -> SI = pane structure
pane_ptr:
    mov si, panes
    or ax, ax
    jz .r
    add si, PN_SIZE
.r: ret

; act_pane: SI = active pane
act_pane:
    mov ax, [active]
    jmp pane_ptr

; other_pane: SI = the inactive pane
other_pane:
    mov ax, [active]
    xor ax, 1
    jmp pane_ptr

; pane_index: SI -> AX = index
pane_index:
    xor ax, ax
    cmp si, panes
    je .r
    inc ax
.r: ret

; pane_of_hwnd: AX = hwnd -> SI = pane
pane_of_hwnd:
    mov si, panes
    cmp ax, [si+PN_HWND]
    je .r
    add si, PN_SIZE
.r: ret

; ent: AX = index -> ES:BX = entry (SI = pane) ; AX preserved
ent:
    mov es, [si+PN_SEG]
    mov bx, ax
    shl bx, E_SHIFT
    ret

; ent_name: AX = index -> namebuf holds the entry name ; DI preserved
ent_name:
    push si
    push di
    call ent
    mov di, namebuf
    mov cx, 13
.l: mov dl, [es:bx]
    mov [di], dl
    inc bx
    inc di
    loop .l
    pop di
    pop si
    ret

; ent_fullpath: AX = index, DI = buffer -> buffer = "<pane path>\<name>"
ent_fullpath:
    call ent_name
    push si
    push di
    lea si, [si+PN_PATH]
    call strcpy
    pop di
    mov si, namebuf
    call path_join
    pop si
    ret

; ---------------------------------------------------------------------------
pane_init:                     ; SI = pane
    invoke GlobalAlloc, GHND, 0, 64*E_LEN
    mov [si+PN_HMEM], ax
    invoke GlobalLock, ax
    mov [si+PN_SEG], dx
    mov word [si+PN_CAP], 64
    mov word [si+PN_COUNT], 0
    mov word [si+PN_FOCUS], 0
    mov word [si+PN_ANCHOR], 0
    mov word [si+PN_COLS], 1
    mov word [si+PN_ROWS], 1
    mov word [si+PN_HPOS], 0
    mov word [si+PN_HCNT], 0
    push di
    lea di, [si+PN_FILTER]
    push si
    mov si, s_starstar
    call strcpy
    pop si
    pop di
    ret

pane_free:
    invoke GlobalUnlock, word [si+PN_HMEM]
    invoke GlobalFree, word [si+PN_HMEM]
    ret

; pane_grow: doubles the entry block. CF=1 if at the limit / no memory
pane_grow:
    mov ax, [si+PN_CAP]
    cmp ax, MAX_ENTRIES
    jae .fail
    shl ax, 1
    cmp ax, MAX_ENTRIES
    jbe .ok
    mov ax, MAX_ENTRIES
.ok:
    push ax
    invoke GlobalUnlock, word [si+PN_HMEM]
    pop ax
    push ax
    mov cx, E_LEN
    mul cx                       ; DX:AX = bytes
    invoke GlobalReAlloc, word [si+PN_HMEM], dx, ax, GMEM_MOVEABLE | GMEM_ZEROINIT
    or ax, ax
    jz .nomem
    mov [si+PN_HMEM], ax
    invoke GlobalLock, ax
    mov [si+PN_SEG], dx
    pop ax
    mov [si+PN_CAP], ax
    clc
    ret
.nomem:
    invoke GlobalLock, word [si+PN_HMEM]
    mov [si+PN_SEG], dx
    pop ax
.fail:
    stc
    ret

; ---------------------------------------------------------------------------
; pane_load: SI = pane. Reads [si+PN_PATH]. CF=1, AX=DOS error on failure.
; ---------------------------------------------------------------------------
pane_load:
    push di
    mov word [si+PN_COUNT], 0
    mov word [si+PN_TOP], 0
    mov word [si+PN_FOCUS], 0
    mov word [si+PN_ANCHOR], 0
    mov dx, dta
    mov ah, 1Ah
    int 21h
    ; pass 1 - folders
    mov di, patbuf
    push si
    lea si, [si+PN_PATH]
    call strcpy
    mov di, patbuf
    mov si, s_starstar
    call path_join
    pop si
    mov cx, A_DIR | A_HIDDEN | A_SYSTEM
    mov dx, patbuf
    mov ah, 4Eh
    int 21h
    jnc .d_loop
    cmp ax, 2
    je .files
    cmp ax, 18
    je .files
    jmp .error
.d_loop:
    test byte [dta+DTA_ATTR], A_DIR
    jz .d_next
    cmp byte [dta+DTA_NAME], '.'
    je .d_next
    call hidden_ok
    jc .d_next
    call add_entry
.d_next:
    mov ah, 4Fh
    int 21h
    jnc .d_loop
.files:
    ; pass 2 - files matching the filter
    mov di, patbuf
    push si
    lea si, [si+PN_PATH]
    call strcpy
    pop si
    mov di, patbuf
    push si
    lea si, [si+PN_FILTER]
    call path_join
    pop si
    mov cx, A_HIDDEN | A_SYSTEM
    mov dx, patbuf
    mov ah, 4Eh
    int 21h
    jnc .f_loop
    cmp ax, 2
    je .done
    cmp ax, 18
    je .done
    jmp .error
.f_loop:
    test byte [dta+DTA_ATTR], A_DIR | A_LABEL
    jnz .f_next
    call hidden_ok
    jc .f_next
    call add_entry
.f_next:
    mov ah, 4Fh
    int 21h
    jnc .f_loop
.done:
    call pane_sort
    pop di
    clc
    ret
.error:
    pop di
    stc
    ret

; hidden_ok: CF=1 if the DTA entry is hidden/system and we are not showing those
hidden_ok:
    cmp byte [showhidden], 0
    jne .ok
    test byte [dta+DTA_ATTR], A_HIDDEN | A_SYSTEM
    jz .ok
    stc
    ret
.ok: clc
    ret

; add_entry: appends the DTA entry to pane SI
add_entry:
    push di
    mov ax, [si+PN_COUNT]
    cmp ax, [si+PN_CAP]
    jb .room
    call pane_grow
    jc .out
.room:
    mov ax, [si+PN_COUNT]
    mov es, [si+PN_SEG]
    mov di, ax
    shl di, E_SHIFT
    push si
    mov si, dta+DTA_NAME
    mov cx, 13
    rep movsb
    pop si
    sub di, 13
    mov al, [dta+DTA_ATTR]
    mov [es:di+E_ATTR], al
    mov byte [es:di+E_SEL], 0
    mov ax, [dta+DTA_SIZE]
    mov [es:di+E_SIZE], ax
    mov ax, [dta+DTA_SIZE+2]
    mov [es:di+E_SIZE+2], ax
    mov ax, [dta+DTA_TIME]
    mov [es:di+E_TIME], ax
    mov ax, [dta+DTA_DATE]
    mov [es:di+E_DATE], ax
    push si
    mov si, dta+DTA_NAME
    mov al, [dta+DTA_ATTR]
    call kind_of
    pop si
    mov es, [si+PN_SEG]
    mov [es:di+E_KIND], al
    inc word [si+PN_COUNT]
.out:
    pop di
    ret

; kind_of: SI = file name (DS), AL = attributes -> AL = icon kind
kind_of:
    test al, A_DIR
    jz .file
    mov al, K_DIR
    ret
.file:
    push di
.f: lodsb
    or al, al
    jz .none
    cmp al, '.'
    jne .f
    ; SI -> extension
    mov di, ext_table
.t: cmp byte [di], 0
    je .none
    mov ax, [si]
    cmp ax, [di]
    jne .n
    mov al, [si+2]
    cmp al, [di+2]
    jne .n
    mov al, [di+3]
    pop di
    ret
.n: add di, 4
    jmp .t
.none:
    mov al, K_TXT
    pop di
    ret

; ---------------------------------------------------------------------------
; sorting (Shell sort over the 32-byte records)
; ---------------------------------------------------------------------------
pane_sort:
    push di
    push bp
    mov cx, [si+PN_COUNT]
    shr cx, 1
    mov [sort_gap], cx
.gap:
    mov cx, [sort_gap]
    jcxz .done
    mov [sort_i], cx
.iloop:
    mov ax, [sort_i]
    cmp ax, [si+PN_COUNT]
    jae .nextgap
    mov [sort_j], ax
.jloop:
    mov ax, [sort_j]
    cmp ax, [sort_gap]
    jb .inext
    mov bp, ax
    sub ax, [sort_gap]           ; AX = j-gap, BP = j
    mov es, [si+PN_SEG]
    mov bx, ax
    shl bx, E_SHIFT
    mov di, bp
    shl di, E_SHIFT
    call cmp_entries              ; > 0 if [bx] after [di]
    jle .inext
    call swap_entries
    mov ax, [sort_j]
    sub ax, [sort_gap]
    mov [sort_j], ax
    jmp .jloop
.inext:
    inc word [sort_i]
    jmp .iloop
.nextgap:
    shr word [sort_gap], 1
    jmp .gap
.done:
    pop bp
    pop di
    ret

; cmp_entries: ES:BX = a, ES:DI = b -> flags as for signed compare a ? b
cmp_entries:
    mov al, [es:bx+E_ATTR]
    mov ah, [es:di+E_ATTR]
    and ax, (A_DIR << 8) | A_DIR
    cmp al, ah
    je .same
    ; folders first
    or al, al
    jnz .less
    jmp .greater
.same:
    mov al, [sortmode]
    cmp al, 1
    je .bytype
    cmp al, 2
    je .bysize
    cmp al, 3
    je .bydate
.byname:
    push si
    push di
    push bx
    mov si, bx
.nl: mov al, [es:si]
    mov ah, [es:di]
    cmp al, ah
    jne .nd
    or al, al
    jz .ne
    inc si
    inc di
    jmp .nl
.nd: pop bx
    pop di
    pop si
    jb .less
    jmp .greater
.ne: pop bx
    pop di
    pop si
.equal:
    xor ax, ax
    cmp ax, ax
    ret
.less:
    mov ax, -1
    cmp ax, 0
    ret
.greater:
    mov ax, 1
    cmp ax, 0
    ret
.bysize:
    test byte [es:bx+E_ATTR], A_DIR
    jnz .byname
    mov ax, [es:bx+E_SIZE+2]
    cmp ax, [es:di+E_SIZE+2]
    jb .less
    ja .greater
    mov ax, [es:bx+E_SIZE]
    cmp ax, [es:di+E_SIZE]
    jb .less
    ja .greater
    jmp .byname
.bydate:                          ; newest first
    mov ax, [es:bx+E_DATE]
    cmp ax, [es:di+E_DATE]
    ja .less
    jb .greater
    mov ax, [es:bx+E_TIME]
    cmp ax, [es:di+E_TIME]
    ja .less
    jb .greater
    jmp .byname
.bytype:
    push si
    push di
    push bx
    ; find extensions
    mov si, bx
    call .ext
    mov bx, si
    mov si, di
    call .ext
    mov di, si
    mov si, bx                  ; SI = ext a, DI = ext b
.tl: mov al, [es:si]
    mov ah, [es:di]
    cmp al, ah
    jne .nd
    or al, al
    jz .te
    inc si
    inc di
    jmp .tl
.te: pop bx
    pop di
    pop si
    jmp .byname
.ext:                             ; ES:SI name -> ES:SI after '.' or at 0
    mov al, [es:si]
    or al, al
    jz .xr
    inc si
    cmp al, '.'
    jne .ext
.xr: ret

; swap_entries: ES:BX <-> ES:DI (32 bytes)
swap_entries:
    push si
    push di
    mov si, bx
    mov cx, E_LEN/2
.l: mov ax, [es:si]
    xchg ax, [es:di]
    mov [es:si], ax
    add si, 2
    add di, 2
    loop .l
    pop di
    pop si
    ret

; ---------------------------------------------------------------------------
; navigation and history
; ---------------------------------------------------------------------------

; pane_goto: SI = pane, DI = new path, AX = 1 to record in history
;            CF=1 if the folder could not be read (old folder kept)
pane_goto:
    push di
    mov [goto_hist], ax
    push si
    push di
    lea si, [si+PN_PATH]
    mov di, oldpath
    call strcpy
    pop si                        ; SI = new path
    pop di                        ; DI = pane
    push di
    lea di, [di+PN_PATH]
    mov cx, PATHLEN
    call strcpy_n
    pop si                        ; SI = pane
    push si
    lea si, [si+PN_PATH]
    call strupr
    pop si
    call pane_load
    jnc .ok
    lea di, [si+PN_PATH]
    push si
    mov si, s_cantopen
    xor bx, bx
    call error_box
    pop si
    push si
    lea di, [si+PN_PATH]
    mov si, oldpath
    call strcpy
    pop si
    call pane_load
    call pane_refresh_view
    pop di
    stc
    ret
.ok:
    cmp word [goto_hist], 0
    je .nohist
    call hist_push
.nohist:
    call pane_refresh_view
    pop di
    clc
    ret

; hist_push: records the pane's current path after HPOS
hist_push:
    push di
    mov ax, [si+PN_HCNT]
    or ax, ax
    jz .first
    mov ax, [si+PN_HPOS]
    inc ax
    cmp ax, HISTMAX
    jb .slot
    ; full - drop the oldest
    push si
    push ds
    pop es
    lea di, [si+PN_HIST]
    lea si, [si+PN_HIST+PATHLEN]
    mov cx, (HISTMAX-1)*PATHLEN
    rep movsb
    pop si
    mov ax, HISTMAX-1
    jmp .slot
.first:
    xor ax, ax
.slot:
    mov [si+PN_HPOS], ax
    inc ax
    mov [si+PN_HCNT], ax
    mov ax, [si+PN_HPOS]
    mov cx, PATHLEN
    mul cx
    lea di, [si+PN_HIST]
    add di, ax
    push si
    lea si, [si+PN_PATH]
    call strcpy
    pop si
    pop di
    ret

; hist_go: SI = pane, AX = +1 forward / -1 back
hist_go:
    push di
    mov bx, [si+PN_HPOS]
    add bx, ax
    js .no
    cmp bx, [si+PN_HCNT]
    jae .no
    mov [si+PN_HPOS], bx
    mov ax, bx
    mov cx, PATHLEN
    mul cx
    lea bx, [si+PN_HIST]
    add bx, ax
    push si
    mov si, bx
    mov di, tmppath
    call strcpy
    pop si
    mov di, tmppath
    xor ax, ax
    call pane_goto
    pop di
    ret
.no:
    call beep
    pop di
    ret

beep:
    invoke MessageBeep, 0
    ret

; pane_refresh_view: re-layout, repaint pane and chrome
pane_refresh_view:
    call pane_layout
    call update_free
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    call chrome_refresh
    ret

; pane_reload: re-read the folder, keeping the scroll position
pane_reload:
    push word [si+PN_TOP]
    push word [si+PN_FOCUS]
    call pane_load
    pop ax
    mov bx, [si+PN_COUNT]
    or bx, bx
    jz .z
    cmp ax, bx
    jb .f
    lea ax, [bx-1]
.f: mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
.z: pop ax
    mov [si+PN_TOP], ax
    call pane_refresh_view
    ret

; select_by_name: SI = pane, namebuf2 = name to select and focus
select_by_name:
    push di
    xor ax, ax
.l: cmp ax, [si+PN_COUNT]
    jae .e
    call ent
    push si
    mov si, namebuf2
    mov di, bx
.c: mov dl, [si]
    cmp dl, [es:di]
    jne .n
    or dl, dl
    jz .hit
    inc si
    inc di
    jmp .c
.n: pop si
    inc ax
    jmp .l
.hit:
    pop si
    mov byte [es:bx+E_SEL], 1
    mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
    call ensure_visible
.e: pop di
    ret

; ---------------------------------------------------------------------------
; selection
; ---------------------------------------------------------------------------
sel_clear:
    xor ax, ax
.l: cmp ax, [si+PN_COUNT]
    jae .e
    call ent
    mov byte [es:bx+E_SEL], 0
    inc ax
    jmp .l
.e: ret

sel_all:
    xor ax, ax
.l: cmp ax, [si+PN_COUNT]
    jae .e
    call ent
    mov byte [es:bx+E_SEL], 1
    inc ax
    jmp .l
.e: ret

; sel_range: selects ANCHOR..FOCUS (inclusive), clearing the rest
sel_range:
    call sel_clear
    mov ax, [si+PN_ANCHOR]
    mov dx, [si+PN_FOCUS]
    cmp ax, dx
    jbe .o
    xchg ax, dx
.o: call ent
    mov byte [es:bx+E_SEL], 1
    cmp ax, dx
    je .e
    inc ax
    jmp .o
.e: ret

; sel_stats: SI = pane -> sel_count, sel_bytes (dword), sel_first
;            all_bytes (dword) for the whole folder
sel_stats:
    xor ax, ax
    mov [sel_count], ax
    mov [sel_bytes], ax
    mov [sel_bytes+2], ax
    mov [all_bytes], ax
    mov [all_bytes+2], ax
    mov word [sel_first], -1
.l: cmp ax, [si+PN_COUNT]
    jae .e
    call ent
    mov cx, [es:bx+E_SIZE]
    mov dx, [es:bx+E_SIZE+2]
    add [all_bytes], cx
    adc [all_bytes+2], dx
    cmp byte [es:bx+E_SEL], 0
    je .n
    cmp word [sel_first], -1
    jne .nf
    mov [sel_first], ax
.nf:
    inc word [sel_count]
    add [sel_bytes], cx
    adc [sel_bytes+2], dx
.n: inc ax
    jmp .l
.e: ret

; ---------------------------------------------------------------------------
; layout, scrolling, hit testing
; ---------------------------------------------------------------------------
; content_top: SI = pane -> AX = y of first item row
content_top:
    xor ax, ax
    cmp byte [split], 0
    je .n
    mov ax, HDR_H
.n: cmp byte [viewmode], 0
    je .r
    add ax, ROW_H                 ; details column header
.r: ret

; pane_layout: computes columns / visible rows and the scroll bar
pane_layout:
    call content_top
    mov cx, [si+PN_H]
    sub cx, ax
    jns .h
    xor cx, cx
.h: cmp byte [viewmode], 0
    jne .det
    ; icons
    mov ax, [si+PN_W]
    sub ax, 8
    jns .w
    xor ax, ax
.w: xor dx, dx
    mov bx, CELL_W
    div bx
    or ax, ax
    jnz .c
    inc ax
.c: mov [si+PN_COLS], ax
    mov ax, cx
    sub ax, 8
    jns .r1
    xor ax, ax
.r1: xor dx, dx
    mov bx, CELL_H
    div bx
    jmp .rows
.det:
    mov word [si+PN_COLS], 1
    mov ax, cx
    xor dx, dx
    mov bx, ROW_H
    div bx
.rows:
    or ax, ax
    jnz .r2
    inc ax
.r2: mov [si+PN_ROWS], ax
    call max_top                  ; AX = highest allowed TOP
    cmp [si+PN_TOP], ax
    jbe .t
    mov [si+PN_TOP], ax
.t: push ax
    invoke SetScrollRange, word [si+PN_HWND], SB_VERT, 0, ax, 1
    pop ax
    or ax, ax
    jz .noscr
    invoke SetScrollPos, word [si+PN_HWND], SB_VERT, word [si+PN_TOP], 1
.noscr:
    ret

; total_rows: AX = rows needed for all entries
total_rows:
    mov ax, [si+PN_COUNT]
    mov cx, [si+PN_COLS]
    add ax, cx
    dec ax
    xor dx, dx
    div cx
    ret

max_top:
    call total_rows
    sub ax, [si+PN_ROWS]
    jns .r
    xor ax, ax
.r: ret

; set_top: AX = new top row (clamped), repaints
set_top:
    or ax, ax
    jns .p
    xor ax, ax
.p: push ax
    call max_top
    pop bx
    cmp bx, ax
    jbe .ok
    mov bx, ax
.ok:
    cmp bx, [si+PN_TOP]
    je .r
    mov [si+PN_TOP], bx
    invoke SetScrollPos, word [si+PN_HWND], SB_VERT, bx, 1
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
.r: ret

; ensure_visible: scrolls so FOCUS is on screen
ensure_visible:
    mov ax, [si+PN_FOCUS]
    xor dx, dx
    div word [si+PN_COLS]          ; AX = row of focus
    cmp ax, [si+PN_TOP]
    jb .up
    mov bx, [si+PN_TOP]
    add bx, [si+PN_ROWS]
    cmp ax, bx
    jb .r
    sub ax, [si+PN_ROWS]
    inc ax
.up: call set_top
.r: ret

; hit_test: AX = x, BX = y -> AX = entry index or -1
hit_test:
    push di
    mov di, ax
    call content_top
    sub bx, ax
    js .none
    cmp byte [viewmode], 0
    jne .det
    sub bx, 8
    js .none
    sub di, 8
    js .none
    mov ax, bx
    xor dx, dx
    mov cx, CELL_H
    div cx
    cmp dx, CELL_H-8              ; gap under the label
    jae .none
    add ax, [si+PN_TOP]
    mov bx, ax                    ; row
    mov ax, di
    xor dx, dx
    mov cx, CELL_W
    div cx                        ; column
    cmp ax, [si+PN_COLS]
    jae .none
    xchg ax, bx
    mul word [si+PN_COLS]
    add ax, bx
    jmp .chk
.det:
    mov ax, bx
    xor dx, dx
    mov cx, ROW_H
    div cx
    add ax, [si+PN_TOP]
.chk:
    cmp ax, [si+PN_COUNT]
    jae .none
    pop di
    ret
.none:
    mov ax, -1
    pop di
    ret

; ---------------------------------------------------------------------------
; painting
; ---------------------------------------------------------------------------
pane_paint:
    push di
    invoke SelectObject, word [g_hdc], word [hfont]
    ; is this pane focused?
    invoke GetFocus
    xor cx, cx
    cmp ax, [si+PN_HWND]
    jne .nf
    inc cx
.nf: mov [pp_focus], cl
    xor ax, ax
    mov [pp_y0], ax
    cmp byte [split], 0
    je .nohdr
    call paint_pane_header
    mov word [pp_y0], HDR_H
.nohdr:
    cmp word [si+PN_COUNT], 0
    jne .items
    mov al, C_DGREY
    call set_text
    mov word [dt_fmt], DT_TEXT
    push si
    mov si, s_empty
    mov ax, 12
    mov bx, [pp_y0]
    add bx, 8
    mov cx, 400
    lea dx, [bx+20]
    call draw_text
    pop si
    jmp .done
.items:
    cmp byte [viewmode], 0
    jne .details
    ; ---- icon view
    mov ax, [si+PN_TOP]
    mul word [si+PN_COLS]
    mov [pp_idx], ax
    mov word [pp_row], 0
.irow:
    mov ax, [pp_row]
    cmp ax, [si+PN_ROWS]
    ja .done                      ; one extra (partial) row is drawn
    mov word [pp_col], 0
.icol:
    mov ax, [pp_idx]
    cmp ax, [si+PN_COUNT]
    jae .done
    mov ax, [pp_col]
    cmp ax, [si+PN_COLS]
    jae .inext
    call paint_icon_cell
    inc word [pp_idx]
    inc word [pp_col]
    jmp .icol
.inext:
    inc word [pp_row]
    jmp .irow
.details:
    call paint_det_header
    mov ax, [si+PN_TOP]
    mov [pp_idx], ax
    mov word [pp_row], 0
.drow:
    mov ax, [pp_row]
    cmp ax, [si+PN_ROWS]
    ja .done
    mov ax, [pp_idx]
    cmp ax, [si+PN_COUNT]
    jae .done
    call paint_det_row
    inc word [pp_idx]
    inc word [pp_row]
    jmp .drow
.done:
    pop di
    ret

; paint_pane_header: path strip shown in split view
paint_pane_header:
    call pane_index
    mov cl, C_GREY
    mov ch, C_BLACK
    cmp ax, [active]
    jne .c
    mov cl, C_PNL
    mov ch, C_PNLTXT
.c: mov [pp_hcol], ch
    mov [fillcol], cl
    xor ax, ax
    xor bx, bx
    mov cx, [si+PN_W]
    mov dx, HDR_H-1
    call fill
    FILL 0, HDR_H-1, [si+PN_W], HDR_H, C_DGREY
    push si
    mov ax, 4
    mov bx, 4
    mov cl, 0
    mov si, G_SDIR
    call shape_at
    pop si
    invoke SelectObject, word [g_hdc], word [hfontb]
    mov al, [pp_hcol]
    call set_text
    mov word [dt_fmt], DT_TEXT
    push si
    lea si, [si+PN_PATH]
    mov ax, 24
    xor bx, bx
    mov cx, 2000
    mov dx, HDR_H-1
    call draw_text
    pop si
    invoke SelectObject, word [g_hdc], word [hfont]
    ; close box on the right pane
    call pane_index
    or ax, ax
    jz .r
    mov ax, [si+PN_W]
    sub ax, 18
    mov [pp_x], ax
    mov byte [col_tl], C_BLACK
    mov byte [col_br], C_BLACK
    mov bx, 3
    mov cx, [pp_x]
    add cx, 14
    mov dx, 16
    call bevel
    mov byte [fillcol], C_GREY
    mov ax, [pp_x]
    inc ax
    mov bx, 4
    mov cx, [pp_x]
    add cx, 14
    mov dx, 16
    call fill
    push si
    mov ax, [pp_x]
    add ax, 4
    mov bx, 6
    mov cl, 0
    mov si, G_CLOSE
    call shape_at
    pop si
.r: ret

; paint_icon_cell: pp_idx at column pp_col, row pp_row
paint_icon_cell:
    mov ax, [pp_col]
    mov cx, CELL_W
    mul cx
    add ax, 8
    mov [pp_x], ax
    mov ax, [pp_row]
    mov cx, CELL_H
    mul cx
    add ax, 8
    add ax, [pp_y0]
    mov [pp_y], ax
    ; icon
    mov ax, [pp_idx]
    call ent
    mov al, [es:bx+E_KIND]
    mov ah, [es:bx+E_SEL]
    mov [pp_sel], ah
    push ax
    call drop_hi_check
    pop ax
    push si
    call kind_shape
    mov ax, [pp_x]
    add ax, (CELL_W-32)/2
    mov bx, [pp_y]
    add bx, 4
    mov cl, 0
    call shape_at
    pop si
    ; label
    mov ax, [pp_idx]
    call ent_name
    push si
    mov si, namebuf
    call text_width
    pop si
    mov [pp_tw], ax
    mov bx, CELL_W
    sub bx, ax
    sar bx, 1
    add bx, [pp_x]
    sub bx, 2
    mov [rc_lbl], bx
    add bx, [pp_tw]
    add bx, 4
    mov [rc_lbl+4], bx
    mov ax, [pp_y]
    add ax, 39
    mov [rc_lbl+2], ax
    add ax, 15
    mov [rc_lbl+6], ax
    mov al, C_BLACK
    cmp byte [pp_sel], 0
    je .ns
    mov byte [fillcol], C_SEL
    mov ax, [rc_lbl]
    mov bx, [rc_lbl+2]
    mov cx, [rc_lbl+4]
    mov dx, [rc_lbl+6]
    call fill
    mov al, C_SELTXT
.ns: call set_text
    mov word [dt_fmt], DT_TEXT | DT_CENTER
    push si
    mov si, namebuf
    mov ax, [rc_lbl]
    mov bx, [rc_lbl+2]
    mov cx, [rc_lbl+4]
    mov dx, [rc_lbl+6]
    call draw_text
    pop si
    call focus_box
    ret

; focus_box: dotted rectangle at rc_lbl when pp_idx is the focused entry
focus_box:
    cmp byte [pp_focus], 0
    je .r
    mov ax, [pp_idx]
    cmp ax, [si+PN_FOCUS]
    jne .r
    invoke DrawFocusRect, word [g_hdc], ds, rc_lbl
.r: ret

; paint_det_header: column headings for the details view
paint_det_header:
    push di
    mov di, det_cols
.l: mov ax, [di]
    cmp ax, -1
    je .e
    mov [pp_x], ax
    mov cx, [di+2]
    cmp cx, -1
    jne .w
    mov cx, [si+PN_W]
.w: mov [pp_x2], cx
    mov bx, [pp_y0]
    mov byte [fillcol], C_GREY
    mov dx, bx
    add dx, ROW_H
    call fill
    mov byte [col_tl], C_WHITE
    mov byte [col_br], C_DGREY
    mov ax, [pp_x]
    mov bx, [pp_y0]
    mov cx, [pp_x2]
    dec cx
    mov dx, bx
    add dx, ROW_H-1
    call bevel
    mov al, C_BLACK
    call set_text
    mov ax, [di+4]
    mov [dt_fmt], ax
    push si
    mov si, [di+6]
    mov ax, [pp_x]
    add ax, 5
    mov bx, [pp_y0]
    mov cx, [pp_x2]
    sub cx, 5
    mov dx, bx
    add dx, ROW_H
    call draw_text
    pop si
    add di, 8
    jmp .l
.e: pop di
    ret

; paint_det_row: entry pp_idx on visible row pp_row
paint_det_row:
    push di
    mov ax, [pp_row]
    mov cx, ROW_H
    mul cx
    add ax, [pp_y0]
    add ax, ROW_H
    mov [pp_y], ax
    mov ax, [pp_idx]
    call ent
    mov al, [es:bx+E_SEL]
    mov [pp_sel], al
    call drop_hi_check
    mov al, [es:bx+E_KIND]
    mov [pp_kind], al
    mov al, C_BLACK
    cmp byte [pp_sel], 0
    je .ns
    mov byte [fillcol], C_SEL
    xor ax, ax
    mov bx, [pp_y]
    mov cx, [si+PN_W]
    lea dx, [bx+ROW_H]
    call fill
    mov al, C_SELTXT
.ns: call set_text
    ; small icon
    push si
    mov al, [pp_kind]
    call kind_shape
    mov ax, 4
    mov bx, [pp_y]
    inc bx
    mov cl, 1
    call shape_at
    pop si
    ; columns
    mov ax, [pp_idx]
    call ent_name
    mov word [dt_fmt], DT_TEXT
    mov ax, 24
    mov cx, 158
    mov di, namebuf
    call det_cell
    ; size
    mov ax, [pp_idx]
    call ent
    mov di, cellbuf
    mov byte [di], 0
    test byte [es:bx+E_ATTR], A_DIR
    jnz .nosz
    mov ax, [es:bx+E_SIZE]
    mov dx, [es:bx+E_SIZE+2]
    call fmt_size
.nosz:
    mov word [dt_fmt], DT_TEXT | DT_RIGHT
    mov ax, 160
    mov cx, 230
    mov di, cellbuf
    call det_cell
    ; type
    mov ax, [pp_idx]
    call type_text
    mov word [dt_fmt], DT_TEXT
    mov ax, 240
    mov cx, 336
    mov di, cellbuf
    call det_cell
    ; date
    mov ax, [pp_idx]
    call ent
    mov ax, [es:bx+E_DATE]
    mov dx, [es:bx+E_TIME]
    mov di, cellbuf
    call fmt_date
    mov ax, 346
    mov cx, 444
    mov di, cellbuf
    call det_cell
    ; attributes
    mov ax, [pp_idx]
    call attr_text
    mov ax, 454
    mov cx, 520
    mov di, cellbuf
    call det_cell
    ; focus
    mov word [rc_lbl], 0
    mov ax, [pp_y]
    mov [rc_lbl+2], ax
    mov ax, [si+PN_W]
    mov [rc_lbl+4], ax
    mov ax, [pp_y]
    add ax, ROW_H
    mov [rc_lbl+6], ax
    call focus_box
    pop di
    ret

; det_cell: DI = text, AX = x1, CX = x2 on row pp_y
det_cell:
    push si
    mov si, di
    mov bx, [pp_y]
    mov dx, bx
    add dx, ROW_H
    call draw_text
    pop si
    ret

; type_text: AX = index -> cellbuf = "Folder" / "Application" / "PDF File"
type_text:
    push di
    call ent
    mov di, cellbuf
    test byte [es:bx+E_ATTR], A_DIR
    jz .f
    push si
    mov si, s_folder
    call strcpy
    pop si
    jmp .r
.f: cmp byte [es:bx+E_KIND], K_EXE
    jne .x
    push si
    mov si, s_app
    call strcpy
    pop si
    jmp .r
.x: ; find the extension
    mov cx, 13
.l: mov al, [es:bx]
    or al, al
    jz .noext
    inc bx
    cmp al, '.'
    je .ext
    loop .l
.noext:
    push si
    mov si, s_file
    call strcpy
    pop si
    jmp .r
.ext:
    mov al, [es:bx]
    or al, al
    jz .sp
    mov [di], al
    inc di
    inc bx
    jmp .ext
.sp: mov byte [di], ' '
    inc di
    push si
    mov si, s_file
    call strcpy
    pop si
.r: pop di
    ret

; attr_text: AX = index -> cellbuf = "RHSA" letters
attr_text:
    push di
    call ent
    mov di, cellbuf
    mov dl, [es:bx+E_ATTR]
    test dl, A_RDONLY
    jz .a
    mov byte [di], 'R'
    inc di
.a: test dl, A_HIDDEN
    jz .b
    mov byte [di], 'H'
    inc di
.b: test dl, A_SYSTEM
    jz .c
    mov byte [di], 'S'
    inc di
.c: test dl, A_ARCH
    jz .d
    mov byte [di], 'A'
    inc di
.d: mov byte [di], 0
    pop di
    ret

; ---------------------------------------------------------------------------
; window procedure
; ---------------------------------------------------------------------------
PaneProc:
    CBPROLOG 4
    mov ax, P_MSG
    cmp ax, WM_CREATE
    jne .notcreate
    les bx, [bp+6]                ; CREATESTRUCT -> lpCreateParams = pane
    mov si, [es:bx]
    mov ax, P_HWND
    mov [si+PN_HWND], ax
    jmp .zero
.notcreate:
    mov ax, P_HWND
    call pane_of_hwnd
    mov ax, P_MSG
    cmp ax, WM_PAINT
    je .paint
    cmp ax, WM_SIZE
    je .size
    cmp ax, WM_LBUTTONDOWN
    je .lbdown
    cmp ax, WM_LBUTTONDBLCLK
    je .dblclk
    cmp ax, WM_MOUSEMOVE
    je .mmove
    cmp ax, WM_LBUTTONUP
    je .lbup
    cmp ax, WM_TIMER
    je .timer
    cmp ax, WM_CANCELMODE
    je .cancelmode
    cmp ax, WM_DROPFILES
    je .dropfiles
    cmp ax, WM_RBUTTONDOWN
    je .rbdown
    cmp ax, WM_RBUTTONUP
    je .rbup
    cmp ax, WM_KEYDOWN
    je .key
    cmp ax, WM_SYSKEYDOWN
    je .syskey
    cmp ax, WM_CHAR
    je .char
    cmp ax, WM_VSCROLL
    je .vscroll
    cmp ax, WM_SETFOCUS
    je .setfocus
    cmp ax, WM_KILLFOCUS
    je .killfocus
.def:
    invoke DefWindowProc, P_HWND, P_MSG, P_WPARAM, P_LPHI, P_LPLO
    jmp .ret
.zero:
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG

.paint:
    invoke BeginPaint, P_HWND, ds, pstruct2
    mov [g_hdc], ax
    call realize
    call pane_paint
    invoke EndPaint, P_HWND, ds, pstruct2
    jmp .zero

.size:
    cmp word [si+PN_HWND], 0
    je .zero
    mov ax, P_LPLO
    mov [si+PN_W], ax
    mov ax, P_LPHI
    mov [si+PN_H], ax
    call pane_layout
    jmp .zero

.setfocus:
    call pane_index
    cmp ax, [active]
    je .sf2
    mov [active], ax
    call repaint_panes
.sf2:
    invoke InvalidateRect, P_HWND, 0, 0, 1
    call chrome_refresh
    jmp .zero
.killfocus:
    invoke InvalidateRect, P_HWND, 0, 0, 1
    jmp .zero

.lbdown:
    invoke SetFocus, P_HWND
    ; header click (close box of the right pane)
    cmp byte [split], 0
    je .lb1
    cmp P_LPHI, HDR_H
    jae .lb1
    call pane_index
    or ax, ax
    jz .zero
    mov ax, [si+PN_W]
    sub ax, 20
    cmp P_LPLO, ax
    jb .zero
    mov ax, CMD_CLOSESPLIT
    call do_command
    jmp .zero
.lb1:
    mov ax, P_LPLO
    mov bx, P_LPHI
    mov cx, P_WPARAM
    call ms_press
    jmp .zero
.mmove:
    mov ax, P_LPLO
    mov bx, P_LPHI
    mov cx, P_WPARAM
    call ms_move
    jmp .zero
.lbup:
    call ms_release
    jmp .zero
.timer:
    call ms_timer
    jmp .zero
.cancelmode:
    call ms_cancel
    jmp .def
.dropfiles:
    mov ax, P_WPARAM
    call ms_dropfiles
    jmp .zero

.dblclk:
    mov ax, P_LPLO
    mov bx, P_LPHI
    call hit_test
    cmp ax, -1
    je .zero
    mov [si+PN_FOCUS], ax
    mov ax, CMD_OPEN
    call do_command
    jmp .zero

.rbdown:
    invoke SetFocus, P_HWND
    mov ax, P_LPLO
    mov bx, P_LPHI
    call hit_test
    cmp ax, -1
    je .zero
    mov [bp-8], ax
    mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
    call ent
    cmp byte [es:bx+E_SEL], 0
    jne .rbd2
    call sel_clear
    mov ax, [bp-8]
    call ent
    mov byte [es:bx+E_SEL], 1
.rbd2:
    invoke InvalidateRect, P_HWND, 0, 0, 1
    invoke UpdateWindow, P_HWND
    call chrome_refresh
    jmp .zero

.rbup:
    mov ax, P_LPLO
    mov bx, P_LPHI
    call hit_test
    mov [bp-8], ax
    mov ax, P_LPLO
    mov [ptmp], ax
    mov ax, P_LPHI
    mov [ptmp+2], ax
    invoke ClientToScreen, P_HWND, ds, ptmp
    mov ax, [bp-8]
    xor cx, cx                    ; 0 = background
    cmp ax, -1
    je .rbm
    call ent
    mov cx, 1                     ; file
    test byte [es:bx+E_ATTR], A_DIR
    jz .rbm
    mov cx, 2                     ; folder
.rbm:
    mov ax, cx

    call context_menu
    jmp .zero

.vscroll:
    mov ax, P_WPARAM
    mov bx, [si+PN_TOP]
    cmp ax, SB_LINEUP
    jne .v1
    dec bx
    jmp .vset
.v1: cmp ax, SB_LINEDOWN
    jne .v2
    inc bx
    jmp .vset
.v2: cmp ax, SB_PAGEUP
    jne .v3
    sub bx, [si+PN_ROWS]
    jmp .vset
.v3: cmp ax, SB_PAGEDOWN
    jne .v4
    add bx, [si+PN_ROWS]
    jmp .vset
.v4: cmp ax, SB_THUMBPOSITION
    je .vthumb
    cmp ax, SB_THUMBTRACK
    jne .zero
.vthumb:
    mov bx, P_LPLO
.vset:
    mov ax, bx
    call set_top
    jmp .zero

.syskey:
    mov ax, P_WPARAM
    cmp ax, VK_LEFT
    jne .sk1
    mov ax, CMD_BACK
    call do_command
    jmp .zero
.sk1: cmp ax, VK_RIGHT
    jne .sk2
    mov ax, CMD_FWD
    call do_command
    jmp .zero
.sk2: cmp ax, VK_UP
    jne .def
    mov ax, CMD_UP
    call do_command
    jmp .zero

.char:
    ; type-ahead: jump to the next entry starting with this letter
    mov ax, P_WPARAM
    cmp al, '!'
    jb .zero
    call upcase_al
    mov [bp-8], al
    mov cx, [si+PN_COUNT]
    jcxz .fx1t
    jmp short .fx1s
.fx1t: jmp .zero
.fx1s:
    mov ax, [si+PN_FOCUS]
.chl:
    inc ax
    cmp ax, [si+PN_COUNT]
    jb .chc
    xor ax, ax
.chc:
    call ent
    mov dl, [es:bx]
    cmp dl, [bp-8]
    je .chhit
    loop .chl
    jmp .zero
.chhit:
    mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
    push ax
    call sel_clear
    pop ax
    call ent
    mov byte [es:bx+E_SEL], 1
    jmp .moved

.key:
    cmp P_WPARAM, VK_ESCAPE
    jne .key1
    cmp byte [ms_mode], 0
    je .key1
    call ms_cancel
    jmp .zero
.key1:
    invoke GetKeyState, VK_CONTROL
    mov [bp-10], ax                ; (stored below the locals' second word)
    and word [bp-10], 8000h
    mov ax, P_WPARAM
    ; control combinations
    cmp word [bp-10], 0
    je .k0
    cmp ax, 'A'
    jne .kc1
    mov ax, CMD_SELALL
    jmp .kcmd
.kc1: cmp ax, 'C'
    jne .kc2
    mov ax, CMD_COPY
    jmp .kcmd
.kc2: cmp ax, 'X'
    jne .kc3
    mov ax, CMD_CUT
    jmp .kcmd
.kc3: cmp ax, 'V'
    jne .k0
    mov ax, CMD_PASTE
    jmp .kcmd
.k0:
    mov bx, cmd_keys
.kt: cmp word [bx], 0
    je .nav
    cmp ax, [bx]
    je .kfound
    add bx, 4
    jmp .kt
.kfound:
    mov ax, [bx+2]
.kcmd:
    call do_command
    jmp .zero
.nav:
    cmp word [si+PN_COUNT], 0
    je .zero
    mov bx, [si+PN_FOCUS]
    mov cx, [si+PN_COLS]
    cmp ax, VK_LEFT
    jne .n1
    cmp byte [viewmode], 0
    jne .zero
    dec bx
    jmp .nset
.n1: cmp ax, VK_RIGHT
    jne .n2
    cmp byte [viewmode], 0
    jne .zero
    inc bx
    jmp .nset
.n2: cmp ax, VK_UP
    jne .n3
    sub bx, cx
    jmp .nset
.n3: cmp ax, VK_DOWN
    jne .n4
    add bx, cx
    jmp .nset
.n4: cmp ax, VK_HOME
    jne .n5
    xor bx, bx
    jmp .nset
.n5: cmp ax, VK_END
    jne .n6
    mov bx, [si+PN_COUNT]
    jmp .nset
.n6: push ax
    mov ax, [si+PN_ROWS]
    mul cx
    mov dx, ax
    pop ax
    cmp ax, VK_PRIOR
    jne .n7
    sub bx, dx
    jmp .nset
.n7: cmp ax, VK_NEXT
    jne .def
    add bx, dx
.nset:
    or bx, bx
    jns .ns1
    xor bx, bx
.ns1:
    cmp bx, [si+PN_COUNT]
    jb .ns2
    mov bx, [si+PN_COUNT]
    dec bx
.ns2:
    mov [si+PN_FOCUS], bx
    invoke GetKeyState, VK_SHIFT
    test ax, 8000h
    jnz .nshift
    cmp word [bp-10], 0
    jne .moved                     ; Ctrl+arrow moves the focus only
    mov ax, [si+PN_FOCUS]
    mov [si+PN_ANCHOR], ax
    call sel_clear
    mov ax, [si+PN_FOCUS]
    call ent
    mov byte [es:bx+E_SEL], 1
    jmp .moved
.nshift:
    call sel_range
.moved:
    call ensure_visible
    invoke InvalidateRect, P_HWND, 0, 0, 1
    call chrome_refresh
    jmp .zero

; repaint_panes: invalidates both panes
repaint_panes:
    push si
    mov si, panes
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    mov si, panes+PN_SIZE
    cmp word [si+PN_HWND], 0
    je .r
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
.r: pop si
    ret

section .data
s_starstar db "*.*",0
s_empty    db "This folder is empty.",0
s_folder   db "Folder",0
s_app      db "Application",0
s_file     db "File",0
s_cantopen db "Cannot open",0
s_hname    db "Name",0
s_hsize    db "Size",0
s_htype    db "Type",0
s_hdate    db "Modified",0
s_hattr    db "Attr",0
; extension -> icon kind
ext_table:
    db "PDF",K_PDF, "RTF",K_DOC, "DOC",K_DOC, "WRI",K_DOC, "HLP",K_DOC
    db "EXE",K_EXE, "COM",K_EXE, "BAT",K_EXE, "PIF",K_EXE
    db "BMP",K_IMG, "PCX",K_IMG, "ICO",K_IMG, "GIF",K_IMG, "JPG",K_IMG
    db "TIF",K_IMG, "PNG",K_IMG
    db 0
; details columns: x1, x2 (-1 = to the right edge), DrawText flags, title
det_cols:
    dw 0, 160, DT_TEXT, s_hname
    dw 160, 236, DT_TEXT | DT_RIGHT, s_hsize
    dw 236, 342, DT_TEXT, s_htype
    dw 342, 450, DT_TEXT, s_hdate
    dw 450, -1, DT_TEXT, s_hattr
    dw -1
; plain keys -> commands
cmd_keys:
    dw VK_RETURN, CMD_OPEN
    dw VK_BACK, CMD_UP
    dw VK_DELETE, CMD_DELETE
    dw VK_F2, CMD_RENAME
    dw VK_F3, CMD_SPLIT
    dw VK_F5, CMD_REFRESH
    dw VK_F7, CMD_NEWFOLDER
    dw VK_TAB, CMD_SWITCHPANE
    dw 0

section .bss
panes     resb 2*PN_SIZE
active    resw 1
split     resb 1
viewmode  resb 1
sortmode  resb 1
showhidden resb 1
dta       resb DTA_LEN
patbuf    resb PATHLEN+16
oldpath   resb PATHLEN
tmppath   resb PATHLEN
namebuf   resb 14
namebuf2  resb 14
cellbuf   resb 32
goto_hist resw 1
sort_gap  resw 1
sort_i    resw 1
sort_j    resw 1
sel_count resw 1
sel_first resw 1
sel_bytes resw 2
all_bytes resw 2
pp_idx    resw 1
pp_row    resw 1
pp_col    resw 1
pp_x      resw 1
pp_x2     resw 1
pp_y      resw 1
pp_y0     resw 1
pp_tw     resw 1
pp_sel    resb 1
pp_kind   resb 1
pp_focus  resb 1
pp_hcol   resb 1
rc_lbl    resw 4
ptmp      resw 2
pstruct2  resb 32
