; ---------------------------------------------------------------------------
; mouse.asm - drag and drop, rubber-band (lasso) selection, dropped files
;
;  * press on an item and drag: move / copy the selection
;      - onto a folder icon, the other pane, a place, a drive or the Wastebin
;      - same drive = move, other drive = copy; hold Ctrl to copy,
;        Shift to move; Esc cancels
;      - onto another program that accepts files (WM_DROPFILES)
;  * press on empty space and drag: selection rectangle
;      (Ctrl + drag toggles items against the current selection)
;  * files dragged in from File Manager (or any other drag source) are
;    copied / moved into the folder under the mouse
; ---------------------------------------------------------------------------
E_ORIG     equ 24             ; selection before the rectangle started
MS_NONE    equ 0
MS_PRESS   equ 1
MS_DRAG    equ 2
MS_BAND    equ 3
DT_NONE    equ 0
DT_FOLDER  equ 1
DT_APP     equ 2
TIMER_ID   equ 1
WM_TIMER     equ 0113h
WM_CANCELMODE equ 001Fh
WM_DROPFILES equ 0233h
GWL_EXSTYLE  equ -20
WS_EX_ACCEPTFILES equ 10h
MK_SHIFT   equ 4
MK_CONTROL equ 8
VK_ESCAPE  equ 1Bh
CUR_MOVE   equ 1
CUR_COPY   equ 2
CUR_NO     equ 3

section .text

; mouse_init: load the drag cursors, let the panes accept dropped files
mouse_init:
    invoke LoadCursor, word [hinst], 0, CUR_MOVE
    mov [cur_move], ax
    invoke LoadCursor, word [hinst], 0, CUR_COPY
    mov [cur_copy], ax
    invoke LoadCursor, word [hinst], 0, CUR_NO
    mov [cur_no], ax
    invoke LoadCursor, 0, 0, IDC_ARROW
    mov [cur_arrow], ax
    mov word [dh_pane], 0
    mov word [side_drop], 0
    push si
    mov si, panes
    call accept_files
    mov si, panes+PN_SIZE
    call accept_files
    pop si
    ret

accept_files:                       ; SI = pane
    invoke GetWindowLong, word [si+PN_HWND], GWL_EXSTYLE
    or ax, WS_EX_ACCEPTFILES
    invoke SetWindowLong, word [si+PN_HWND], GWL_EXSTYLE, dx, ax
    ret

; pitch: SI = pane -> AX = height of one row of items
pitch:
    mov ax, CELL_H
    cmp byte [viewmode], 0
    je .r
    mov ax, ROW_H
.r: ret

; to_content: BX = client y -> BX = content y (client y + TOP * pitch)
to_content:
    push ax
    push dx
    call pitch
    mul word [si+PN_TOP]
    add bx, ax
    pop dx
    pop ax
    ret

; item_box: AX = index -> ib_x1, ib_y1, ib_x2, ib_y2 in content coordinates
item_box:
    push ax
    push cx
    push dx
    mov cx, ax
    call content_top
    mov [ib_y1], ax
    cmp byte [viewmode], 0
    jne .det
    mov ax, cx
    xor dx, dx
    div word [si+PN_COLS]          ; AX = row, DX = column
    push dx
    mov dx, CELL_H
    mul dx
    add ax, 8
    add [ib_y1], ax
    mov ax, [ib_y1]
    add ax, CELL_H-12
    mov [ib_y2], ax
    pop ax
    mov dx, CELL_W
    mul dx
    add ax, 8+14
    mov [ib_x1], ax
    add ax, CELL_W-28
    mov [ib_x2], ax
    jmp .r
.det:
    mov ax, cx
    mov dx, ROW_H
    mul dx
    add [ib_y1], ax
    mov ax, [ib_y1]
    add ax, ROW_H
    mov [ib_y2], ax
    mov word [ib_x1], 0
    mov word [ib_x2], 236
.r: pop dx
    pop cx
    pop ax
    ret

; ===========================================================================
; button pressed (AX = x, BX = y, CX = key state) - SI = pane
; ===========================================================================
ms_press:
    mov [ms_x0], ax
    mov [ms_y0], bx
    mov [ms_keys], cx
    mov [ms_src], si
    call hit_test
    mov [ms_idx], ax
    cmp ax, -1
    je .band
    mov byte [ms_single], 0
    test word [ms_keys], MK_CONTROL
    jnz .ctrl
    test word [ms_keys], MK_SHIFT
    jnz .shift
    mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
    call ent
    cmp byte [es:bx+E_SEL], 0
    je .one
    mov byte [ms_single], 1        ; already selected: keep the group for dragging
    jmp .press
.one:
    call sel_clear
    mov ax, [ms_idx]
    call ent
    mov byte [es:bx+E_SEL], 1
    jmp .press
.ctrl:
    mov [si+PN_FOCUS], ax
    mov [si+PN_ANCHOR], ax
    call ent
    xor byte [es:bx+E_SEL], 1
    cmp byte [es:bx+E_SEL], 0
    jne .press
    call ms_repaint                 ; deselected: nothing to drag
    ret
.shift:
    mov [si+PN_FOCUS], ax
    call sel_range
.press:
    mov byte [ms_mode], MS_PRESS
    invoke SetCapture, word [si+PN_HWND]
    jmp ms_repaint

.band:
    test word [ms_keys], MK_CONTROL | MK_SHIFT
    jnz .keep
    call sel_clear
.keep:
    ; remember the selection the rectangle starts from
    xor ax, ax
.o: cmp ax, [si+PN_COUNT]
    jae .od
    call ent
    mov dl, [es:bx+E_SEL]
    mov [es:bx+E_ORIG], dl
    inc ax
    jmp .o
.od:
    mov bx, [ms_y0]
    call to_content
    mov [bd_ay], bx
    mov byte [bd_drawn], 0
    mov byte [ms_mode], MS_BAND
    invoke SetCapture, word [si+PN_HWND]
    invoke SetTimer, word [si+PN_HWND], TIMER_ID, 60, 0, 0
    call ms_repaint
    mov ax, [ms_x0]
    mov bx, [ms_y0]
    jmp band_update

ms_repaint:
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    invoke UpdateWindow, word [si+PN_HWND]
    jmp chrome_refresh

; ===========================================================================
; mouse moved (AX = x, BX = y, CX = keys)
; ===========================================================================
ms_move:
    mov [ms_keys], cx
    mov cl, [ms_mode]
    cmp cl, MS_PRESS
    je .press
    cmp cl, MS_DRAG
    je drag_update
    cmp cl, MS_BAND
    je band_update
    ret
.press:
    ; start dragging after the mouse moved a few pixels
    mov dx, ax
    sub dx, [ms_x0]
    jns .p1
    neg dx
.p1: cmp dx, 4
    jae .go
    mov dx, bx
    sub dx, [ms_y0]
    jns .p2
    neg dx
.p2: cmp dx, 4
    jb .r
.go:
    mov byte [ms_mode], MS_DRAG
    mov byte [dt_type], 0FFh        ; force a cursor update
    invoke SetTimer, word [si+PN_HWND], TIMER_ID, 80, 0, 0
    jmp drag_update
.r: ret

; ===========================================================================
; button released
; ===========================================================================
ms_release:
    mov al, [ms_mode]
    cmp al, MS_PRESS
    je .click
    cmp al, MS_DRAG
    je .drop
    cmp al, MS_BAND
    je .band
    ret
.click:
    call ms_end
    cmp byte [ms_single], 0
    je .r
    ; plain click on one of several selected items: select just that one
    call sel_clear
    mov ax, [ms_idx]
    call ent
    mov byte [es:bx+E_SEL], 1
    jmp ms_repaint
.band:
    call band_erase
    call ms_end
    jmp ms_repaint
.drop:
    call drag_target                ; final target with the current keys
    call ms_end
    call drag_clear_hi
    jmp drag_drop
.r: ret

; ms_cancel: Esc or lost capture
ms_cancel:
    cmp byte [ms_mode], MS_NONE
    je .r
    cmp byte [ms_mode], MS_BAND
    jne .d
    call band_erase
.d: call ms_end
    call drag_clear_hi
    jmp ms_repaint
.r: ret

; ms_end: stop capturing and the auto-scroll timer
ms_end:
    mov byte [ms_mode], MS_NONE
    invoke KillTimer, word [si+PN_HWND], TIMER_ID
    apicall ReleaseCapture
    invoke SetCursor, word [cur_arrow]
    ret

; ms_timer: auto-scroll while dragging near the top or bottom edge
ms_timer:
    cmp byte [ms_mode], MS_BAND
    je .band
    cmp byte [ms_mode], MS_DRAG
    jne .r
    ; dragging: scroll the pane under the mouse
    invoke GetCursorPos, ds, ms_pt
    invoke WindowFromPoint, word [ms_pt+2], word [ms_pt]
    cmp ax, [panes+PN_HWND]
    je .dp
    cmp ax, [panes+PN_SIZE+PN_HWND]
    jne .r
.dp: push si
    call pane_of_hwnd
    invoke ScreenToClient, word [si+PN_HWND], ds, ms_pt
    call edge_dir
    or ax, ax
    jz .dn
    add ax, [si+PN_TOP]
    call set_top
    invoke UpdateWindow, word [si+PN_HWND]
.dn: pop si
    ret
.band:
    invoke GetCursorPos, ds, ms_pt
    invoke ScreenToClient, word [si+PN_HWND], ds, ms_pt
    call edge_dir
    or ax, ax
    jz .r
    push ax
    call band_erase
    pop ax
    add ax, [si+PN_TOP]
    call set_top
    invoke UpdateWindow, word [si+PN_HWND]
    mov ax, [ms_pt]
    mov bx, [ms_pt+2]
    jmp band_update
.r: ret

; edge_dir: ms_pt (client) -> AX = -1 near the top, +1 near the bottom, 0
edge_dir:
    call content_top
    add ax, 10
    cmp [ms_pt+2], ax
    jl .up
    mov ax, [si+PN_H]
    sub ax, 10
    cmp [ms_pt+2], ax
    jg .down
    xor ax, ax
    ret
.up: mov ax, -1
    ret
.down:
    mov ax, 1
    ret

; ===========================================================================
; rubber band
; ===========================================================================
; band_update: AX = x, BX = y (client) - re-selects the items it touches
band_update:
    mov [bd_cx], ax
    mov [bd_cy], bx
    call band_erase
    ; rectangle in content coordinates
    mov ax, [ms_x0]
    mov cx, [bd_cx]
    cmp ax, cx
    jle .x
    xchg ax, cx
.x: mov [bd_x1], ax
    mov [bd_x2], cx
    mov bx, [bd_cy]
    call to_content
    mov ax, [bd_ay]
    cmp ax, bx
    jle .y
    xchg ax, bx
.y: mov [bd_y1], ax
    mov [bd_y2], bx
    ; select what intersects it
    mov byte [bd_changed], 0
    xor ax, ax
.l: cmp ax, [si+PN_COUNT]
    jae .done
    call item_box
    xor dl, dl
    mov cx, [ib_x2]
    cmp cx, [bd_x1]
    jl .out
    mov cx, [ib_x1]
    cmp cx, [bd_x2]
    jg .out
    mov cx, [ib_y2]
    cmp cx, [bd_y1]
    jl .out
    mov cx, [ib_y1]
    cmp cx, [bd_y2]
    jg .out
    mov dl, 1
.out:
    call ent
    mov dh, [es:bx+E_ORIG]
    test word [ms_keys], MK_CONTROL
    jz .plain
    xor dl, dh                      ; Ctrl: toggle against the old selection
    jmp .set
.plain:
    or dl, dh                       ; otherwise add (Shift keeps the old ones)
.set:
    cmp dl, [es:bx+E_SEL]
    je .n
    mov [es:bx+E_SEL], dl
    mov byte [bd_changed], 1
    or dl, dl
    jz .n
    mov [si+PN_FOCUS], ax
.n: inc ax
    jmp .l
.done:
    cmp byte [bd_changed], 0
    je .draw
    call ms_repaint
.draw:
    ; the rectangle on screen (client coordinates, clipped to the items area)
    call pitch
    mul word [si+PN_TOP]
    mov cx, ax
    mov ax, [bd_x1]
    mov [bd_rc], ax
    mov ax, [bd_x2]
    mov [bd_rc+4], ax
    mov ax, [bd_y1]
    sub ax, cx
    mov [bd_rc+2], ax
    mov ax, [bd_y2]
    sub ax, cx
    mov [bd_rc+6], ax
    call content_top
    cmp [bd_rc+2], ax
    jge .c1
    mov [bd_rc+2], ax
.c1: mov ax, [si+PN_H]
    cmp [bd_rc+6], ax
    jle .c2
    mov [bd_rc+6], ax
.c2: mov ax, [bd_rc+6]
    cmp ax, [bd_rc+2]
    jle .r
    inc word [bd_rc+4]
    call band_xor
    mov byte [bd_drawn], 1
.r: ret

band_erase:
    cmp byte [bd_drawn], 0
    je .r
    call band_xor
    mov byte [bd_drawn], 0
.r: ret

band_xor:
    invoke GetDC, word [si+PN_HWND]
    push ax
    invoke DrawFocusRect, ax, ds, bd_rc
    pop ax
    invoke ReleaseDC, word [si+PN_HWND], ax
    ret

; ===========================================================================
; drag and drop
; ===========================================================================
; drag_update: works out the drop target, highlights it, sets the cursor
drag_update:
    call drag_target
    ; cursor
    mov ax, [cur_no]
    cmp byte [dt_type], DT_NONE
    je .c
    mov ax, [cur_copy]
    cmp byte [dt_type], DT_APP
    je .c
    cmp byte [dt_op], OP_COPY
    je .c
    mov ax, [cur_move]
.c: invoke SetCursor, ax
    ret

; drag_target: -> dt_type, dt_path, dt_op, dt_hwnd and the highlight
drag_target:
    push di
    mov byte [dt_type], DT_NONE
    mov word [nh_pane], 0
    mov word [nh_idx], -1
    mov word [nh_side], 0
    invoke GetCursorPos, ds, ms_pt
    invoke WindowFromPoint, word [ms_pt+2], word [ms_pt]
    mov [dt_hwnd], ax
    or ax, ax
    jz .done
    cmp ax, [panes+PN_HWND]
    je .pane
    cmp ax, [panes+PN_SIZE+PN_HWND]
    je .pane
    cmp ax, [hwnd_side]
    je .side
    ; another program? (it, or one of its parents, accepts files)
.app:
    mov bx, ax
    invoke GetWindowLong, bx, GWL_EXSTYLE
    test al, WS_EX_ACCEPTFILES
    jnz .isapp
    invoke GetParent, word [dt_hwnd]
    mov [dt_hwnd], ax
    or ax, ax
    jnz .app
    jmp .done
.isapp:
    ; not our own main window
    mov ax, [dt_hwnd]
    cmp ax, [hwnd_main]
    je .done
    mov byte [dt_type], DT_APP
    jmp .done

.pane:
    push si
    call pane_of_hwnd               ; SI = pane under the mouse
    mov [dt_pane], si
    mov ax, [ms_pt]
    mov [ms_cpt], ax
    mov ax, [ms_pt+2]
    mov [ms_cpt+2], ax
    invoke ScreenToClient, word [si+PN_HWND], ds, ms_cpt
    mov ax, [ms_cpt]
    mov bx, [ms_cpt+2]
    call hit_test
    cmp ax, -1
    je .pbg
    call ent
    test byte [es:bx+E_ATTR], A_DIR
    jz .pbg
    cmp si, [ms_src]
    jne .pdir
    cmp byte [es:bx+E_SEL], 0       ; a folder we are dragging
    jne .pbg
.pdir:
    mov [nh_pane], si
    mov [nh_idx], ax
    mov di, dt_path
    call ent_fullpath
    pop si
    jmp .folder
.pbg:
    lea ax, [si+PN_PATH]
    pop si
    push si
    mov si, ax
    mov di, dt_path
    call strcpy
    pop si
    jmp .folder

.side:
    mov ax, [ms_pt]
    mov [ms_cpt], ax
    mov ax, [ms_pt+2]
    mov [ms_cpt+2], ax
    invoke ScreenToClient, word [hwnd_side], ds, ms_cpt
    mov ax, [ms_cpt+2]
    call side_hit
    or di, di
    jz .done
    mov [nh_side], di
    push si
    lea si, [di+SD_PATH]
    mov di, dt_path
    call strcpy
    pop si
    ; fall through
.folder:
    ; dropping into the folder the items are already in does nothing
    push si
    lea si, [si+PN_PATH]
    mov di, dt_path
    call streq
    pop si
    je .none
    mov byte [dt_type], DT_FOLDER
    ; which operation?
    push si
    mov si, dt_path
    call path_name
    mov di, s_wastename
    call streq
    pop si
    jne .op
    mov byte [dt_op], OP_WASTE
    jmp .done
.op:
    mov byte [dt_op], OP_COPY
    invoke GetKeyState, VK_CONTROL
    test ax, 8000h
    jnz .done
    mov byte [dt_op], OP_MOVE
    invoke GetKeyState, VK_SHIFT
    test ax, 8000h
    jnz .done
    mov al, [si+PN_PATH]
    cmp al, [dt_path]
    je .done                        ; same drive: move
    mov byte [dt_op], OP_COPY
    jmp .done
.none:
    mov word [nh_pane], 0
    mov word [nh_idx], -1
    mov word [nh_side], 0
.done:
    call drag_set_hi
    pop di
    ret

; drag_set_hi: moves the drop highlight to nh_pane/nh_idx/nh_side
drag_set_hi:
    push si
    mov ax, [nh_pane]
    cmp ax, [dh_pane]
    jne .ch
    mov ax, [nh_idx]
    cmp ax, [dh_idx]
    je .side
.ch:
    mov si, [dh_pane]
    mov ax, [nh_pane]
    mov [dh_pane], ax
    mov ax, [nh_idx]
    mov [dh_idx], ax
    or si, si
    jz .new
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    invoke UpdateWindow, word [si+PN_HWND]
.new:
    mov si, [dh_pane]
    or si, si
    jz .side
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    invoke UpdateWindow, word [si+PN_HWND]
.side:
    mov ax, [nh_side]
    cmp ax, [side_drop]
    je .r
    mov [side_drop], ax
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    invoke UpdateWindow, word [hwnd_side]
.r: pop si
    ret

drag_clear_hi:
    mov word [nh_pane], 0
    mov word [nh_idx], -1
    mov word [nh_side], 0
    jmp drag_set_hi

; drop_hi_check: pp_idx in pane SI is the drop target -> pp_sel = 1
drop_hi_check:
    cmp si, [dh_pane]
    jne .r
    mov ax, [pp_idx]
    cmp ax, [dh_idx]
    jne .r
    mov byte [pp_sel], 1
.r: ret

; drag_drop: performs the drop worked out by drag_target
drag_drop:
    cmp byte [dt_type], DT_FOLDER
    je .folder
    cmp byte [dt_type], DT_APP
    je drop_to_app
    ret
.folder:
    call job_from_sel
    jc .r
    push si
    mov si, dt_path
    mov di, job_dst
    call strcpy
    pop si
    mov byte [job_newname], 0
    mov al, [dt_op]
    mov [job_op], al
    call run_job
.r: ret

; drop_to_app: sends the selected files to another program (WM_DROPFILES)
drop_to_app:
    push di
    call sel_stats
    ; size: header + each "path\name" + 0, plus the closing 0
    lea di, [si+PN_PATH]
    push si
    mov si, di
    call strlen
    pop si
    inc cx                          ; backslash
    mov [da_plen], cx
    mov word [da_size], 9
    xor ax, ax
.sz: cmp ax, [si+PN_COUNT]
    jae .alloc
    call ent
    cmp byte [es:bx+E_SEL], 0
    je .szn
    push ax
    call ent_name
    push si
    mov si, namebuf
    call strlen
    pop si
    add cx, [da_plen]
    inc cx
    add [da_size], cx
    pop ax
    cmp word [da_size], 60000
    jae .alloc
.szn: inc ax
    jmp .sz
.alloc:
    invoke GlobalAlloc, 2042h, 0, word [da_size]   ; MOVEABLE | SHARE | ZEROINIT
    or ax, ax
    jz .r
    mov [da_hmem], ax
    invoke GlobalLock, ax
    mov [da_seg], dx
    ; header: size, drop point (client coordinates of the target), non-client flag
    mov ax, [ms_pt]
    mov [ms_cpt], ax
    mov ax, [ms_pt+2]
    mov [ms_cpt+2], ax
    invoke ScreenToClient, word [dt_hwnd], ds, ms_cpt
    mov es, [da_seg]
    mov word [es:0], 8
    mov ax, [ms_cpt]
    mov [es:2], ax
    mov ax, [ms_cpt+2]
    mov [es:4], ax
    mov word [es:6], 0
    mov word [da_pos], 8
    xor ax, ax
.fl: cmp ax, [si+PN_COUNT]
    jae .send
    call ent
    cmp byte [es:bx+E_SEL], 0
    je .fn
    push ax
    mov di, tmppath3
    call ent_fullpath
    push si
    mov si, tmppath3
    call strlen
    inc cx
    mov ax, [da_size]
    sub ax, [da_pos]
    dec ax
    cmp cx, ax
    ja .full
    mov es, [da_seg]
    mov di, [da_pos]
    rep movsb
    mov [da_pos], di
    pop si
    pop ax
.fn: inc ax
    jmp .fl
.full:
    pop si
    pop ax
.send:
    invoke GlobalUnlock, word [da_hmem]
    invoke PostMessage, word [dt_hwnd], WM_DROPFILES, word [da_hmem], 0, 0
    or ax, ax
    jnz .r
    invoke GlobalFree, word [da_hmem]
.r: pop di
    ret

; ===========================================================================
; files dropped onto a pane by another program (AX = hDrop) - SI = pane
; ===========================================================================
ms_dropfiles:
    push di
    mov [dr_hmem], ax
    invoke GlobalLock, ax
    or dx, dx
    jz .free
    mov [dr_seg], dx
    mov es, dx
    mov bx, [es:0]
    mov [dr_off], bx
    ; destination: the folder icon under the drop point, else this folder
    mov ax, [es:2]
    mov bx, [es:4]
    call hit_test
    cmp ax, -1
    je .here
    call ent
    test byte [es:bx+E_ATTR], A_DIR
    jz .here
    mov di, dr_dest
    call ent_fullpath
    jmp .count
.here:
    push si
    lea si, [si+PN_PATH]
    mov di, dr_dest
    call strcpy
    pop si
.count:
    ; number of names (for the job list size)
    xor cx, cx
    mov es, [dr_seg]
    mov bx, [dr_off]
.c: cmp byte [es:bx], 0
    je .cd
    inc cx
.cs: inc bx
    cmp byte [es:bx-1], 0
    jne .cs
    jmp .c
.cd:
    mov [dr_total], cx
    jcxz .fx1t
    jmp short .fx1s
.fx1t: jmp .free
.fx1s:
    mov word [job_count], 0
    mov byte [job_src], 0
.next:
    mov es, [dr_seg]
    mov bx, [dr_off]
    cmp byte [es:bx], 0
    je .flush
    ; copy the path into tmppath3
    mov di, tmppath3
    mov cx, PATHLEN
.cp: mov al, [es:bx]
    inc bx
    mov [di], al
    inc di
    or al, al
    jz .cpd
    loop .cp
    mov byte [di-1], 0
.sk: cmp byte [es:bx], 0           ; skip the rest of an over-long path
    je .sk2
    inc bx
    jmp .sk
.sk2: inc bx
.cpd:
    mov [dr_off], bx
    push si
    mov si, tmppath3
    call strupr
    call path_name
    mov di, namebuf3
    mov cx, 13
    call strcpy_n
    mov si, tmppath3
    call path_parent
    pop si
    jc .next                        ; a whole drive: skip
    ; a new source folder starts a new job
    push si
    mov si, tmppath3
    mov di, job_src
    call streq
    pop si
    je .add
    call dr_flush
    mov cx, [dr_total]
    call job_alloc
    jc .free
    mov word [job_count], 0
    push si
    mov si, tmppath3
    mov di, job_src
    call strcpy
    pop si
.add:
    push ds
    pop es
    mov bx, namebuf3
    call job_add_entry
    jmp .next
.flush:
    call dr_flush
.free:
    invoke GlobalUnlock, word [dr_hmem]
    invoke GlobalFree, word [dr_hmem]
    pop di
    ret

; dr_flush: runs the collected job (if any) into dr_dest
dr_flush:
    cmp word [job_count], 0
    je .r
    push si
    mov si, dr_dest
    mov di, job_dst
    call strcpy
    pop si
    mov byte [job_newname], 0
    mov byte [job_op], OP_COPY
    invoke GetKeyState, VK_CONTROL
    test ax, 8000h
    jnz .run
    mov byte [job_op], OP_MOVE
    invoke GetKeyState, VK_SHIFT
    test ax, 8000h
    jnz .run
    mov al, [job_src]
    cmp al, [dr_dest]
    je .run
    mov byte [job_op], OP_COPY
.run:
    ; the job engine owns the list now; keep our place in the drop block
    push word [dr_off]
    call run_job
    pop word [dr_off]
    mov word [job_count], 0
.r: ret

section .bss
cur_move   resw 1
cur_copy   resw 1
cur_no     resw 1
cur_arrow  resw 1
ms_mode    resb 1
ms_single  resb 1
ms_x0      resw 1
ms_y0      resw 1
ms_keys    resw 1
ms_src     resw 1
ms_idx     resw 1
ms_pt      resw 2
ms_cpt     resw 2
bd_ay      resw 1
bd_cx      resw 1
bd_cy      resw 1
bd_x1      resw 1
bd_y1      resw 1
bd_x2      resw 1
bd_y2      resw 1
bd_rc      resw 4
bd_drawn   resb 1
bd_changed resb 1
ib_x1      resw 1
ib_y1      resw 1
ib_x2      resw 1
ib_y2      resw 1
dt_type    resb 1
dt_op      resb 1
dt_hwnd    resw 1
dt_pane    resw 1
dt_path    resb PATHLEN+16
dh_pane    resw 1
dh_idx     resw 1
nh_pane    resw 1
nh_idx     resw 1
nh_side    resw 1
side_drop  resw 1
da_hmem    resw 1
da_seg     resw 1
da_size    resw 1
da_pos     resw 1
da_plen    resw 1
dr_hmem    resw 1
dr_seg     resw 1
dr_off     resw 1
dr_total   resw 1
dr_dest    resb PATHLEN+16
