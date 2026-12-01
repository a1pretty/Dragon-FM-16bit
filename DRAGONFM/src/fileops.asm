; ---------------------------------------------------------------------------
; fileops.asm - copy / move / delete engine, clipboard, dialogs
;
; A "job" is a list of 13-byte names (far block) from one source folder
; plus an operation and a destination.  run_job walks folders recursively
; with a 44-byte DTA on the stack per level, so memory use stays tiny:
; one 16 KB copy buffer is allocated only while a job runs.
; ---------------------------------------------------------------------------
COPYBUF  equ 16384
W_COUNT  equ 0
W_COPY   equ 1
W_DELETE equ 2

section .text

; ===========================================================================
; dialogs
; ===========================================================================
dlg_reset:
    push di
    push ds
    pop es
    mov di, dlg_vars
    mov cx, dlg_vars_end - dlg_vars
    xor al, al
    rep stosb
    pop di
    ret

; run_dialog: AX = template id -> AX = button pressed
run_dialog:
    invoke DialogBoxParam, word [hinst], 0, ax, word [hwnd_main], cs, GenDlgProc, 0, 0
    ret

; center_window: AX = hwnd - centres it over the main window
center_window:
    push si
    mov si, ax
    invoke GetWindowRect, si, ds, rc_a
    invoke GetWindowRect, word [hwnd_main], ds, rc_b
    mov cx, [rc_a+4]
    sub cx, [rc_a]                ; width
    mov dx, [rc_a+6]
    sub dx, [rc_a+2]              ; height
    mov ax, [rc_b+4]
    add ax, [rc_b]
    sub ax, cx
    sar ax, 1
    mov bx, [rc_b+6]
    add bx, [rc_b+2]
    sub bx, dx
    sar bx, 1
    invoke MoveWindow, si, ax, bx, cx, dx, 0
    pop si
    ret

GenDlgProc:
    CBPROLOG 0
    mov ax, P_MSG
    cmp ax, WM_INITDIALOG
    je .init
    cmp ax, WM_COMMAND
    je .cmd
.false:
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG
.true:
    mov ax, 1
    xor dx, dx
    jmp .ret

.init:
    mov ax, P_HWND
    call center_window
    cmp word [dlg_caption], 0
    je .c1
    invoke SetWindowText, P_HWND, ds, word [dlg_caption]
.c1:
    ; static texts
    xor si, si
.tl: mov ax, [dlg_t1+si]
    or ax, ax
    jz .tn
    invoke SetDlgItemText, P_HWND, word [text_ids+si], ds, ax
.tn: add si, 2
    cmp si, 10
    jb .tl
    ; edit field
    cmp word [dlg_edit], 0
    je .ne
    invoke SendDlgItemMessage, P_HWND, IDC_EDIT, EM_LIMITTEXT, word [dlg_editmax], 0, 0
    invoke SetDlgItemText, P_HWND, IDC_EDIT, ds, word [dlg_edit]
.ne:
    ; check boxes
    xor si, si
.cl: mov bx, si
    shr bx, 1
    mov al, [dlg_checks]
    mov cl, bl
    shr al, cl
    and ax, 1
    invoke CheckDlgButton, P_HWND, word [check_ids+si], ax
    add si, 2
    cmp si, 10
    jb .cl
    test byte [dlg_flags], 1
    jz .f2
    invoke GetDlgItem, P_HWND, IDC_CHECK
    invoke EnableWindow, ax, 0
.f2: test byte [dlg_flags], 2
    jz .f3
    mov si, 2
.dl: invoke GetDlgItem, P_HWND, word [check_ids+si]
    invoke EnableWindow, ax, 0
    add si, 2
    cmp si, 10
    jb .dl
.f3:
    ; icon
    mov ax, [dlg_icon]
    or ax, ax
    jz .noicon
    cmp ax, 1
    jne .sysicon
    invoke LoadIcon, word [hinst], 0, 1
    jmp .seticon
.sysicon:
    mov bx, IDI_QUESTION
    cmp ax, 2
    je .si2
    mov bx, IDI_EXCLAMATION
.si2: invoke LoadIcon, 0, 0, bx
.seticon:
    invoke SendDlgItemMessage, P_HWND, IDC_ICON, STM_SETICON, ax, 0, 0
.noicon:
    cmp word [dlg_edit], 0
    je .true
    invoke GetDlgItem, P_HWND, IDC_EDIT
    invoke SetFocus, ax
    invoke SendDlgItemMessage, P_HWND, IDC_EDIT, EM_SETSEL, 0, 7FFFh, 0
    jmp .false

.cmd:
    mov ax, P_WPARAM
    cmp ax, IDCANCEL
    je .end
    cmp ax, IDNO
    je .end
    cmp ax, IDOK
    je .read
    cmp ax, IDYES
    je .read
    cmp ax, IDC_YESALL
    jne .false
.read:
    cmp word [dlg_edit], 0
    je .rc
    mov cx, [dlg_editmax]
    inc cx
    invoke GetDlgItemText, P_HWND, IDC_EDIT, ds, word [dlg_edit], cx
.rc:
    mov byte [dlg_checks], 0
    mov si, 8
.rl: invoke IsDlgButtonChecked, P_HWND, word [check_ids+si]
    shl byte [dlg_checks], 1
    or ax, ax
    jz .rn
    or byte [dlg_checks], 1
.rn: sub si, 2
    jns .rl
.end:
    invoke EndDialog, P_HWND, P_WPARAM
    jmp .true

; ---- progress window --------------------------------------------------------------
ProgDlgProc:
    CBPROLOG 0
    mov ax, P_MSG
    cmp ax, WM_INITDIALOG
    je .init
    cmp ax, WM_COMMAND
    je .cmd
.false:
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG
.init:
    mov ax, P_HWND
    call center_window
    invoke SetWindowText, P_HWND, ds, word [job_caption]
    mov ax, 1
    xor dx, dx
    jmp .ret
.cmd:
    cmp P_WPARAM, IDCANCEL
    jne .false
    mov byte [job_cancel], 1
    mov ax, 1
    xor dx, dx
    jmp .ret

BarProc:
    CBPROLOG 0
    cmp P_MSG, WM_PAINT
    je .paint
    invoke DefWindowProc, P_HWND, P_MSG, P_WPARAM, P_LPHI, P_LPLO
    jmp .ret
.paint:
    invoke BeginPaint, P_HWND, ds, pstruct4
    mov [g_hdc], ax
    invoke GetClientRect, P_HWND, ds, rc_a
    mov byte [col_tl], C_DGREY
    mov byte [col_br], C_WHITE
    xor ax, ax
    xor bx, bx
    mov cx, [rc_a+4]
    dec cx
    mov dx, [rc_a+6]
    dec dx
    call bevel
    mov ax, [rc_a+4]
    sub ax, 2
    mov cl, [prog_pct]
    xor ch, ch
    mul cx
    mov cx, 100
    div cx
    inc ax
    mov cx, ax
    mov byte [fillcol], C_NAVY
    mov ax, 1
    mov bx, 1
    mov dx, [rc_a+6]
    dec dx
    call fill
    invoke EndPaint, P_HWND, ds, pstruct4
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG

; ===========================================================================
; job lists
; ===========================================================================

; job_alloc: CX = name count -> job_seg, job_hmem (old block freed)
job_alloc:
    push cx
    call job_free
    pop cx
    mov ax, 13
    mul cx
    add ax, 13
    invoke GlobalAlloc, GHND, 0, ax
    or ax, ax
    jz .err
    mov [job_hmem], ax
    invoke GlobalLock, ax
    mov [job_seg], dx
    clc
    ret
.err:
    stc
    ret

job_free:
    mov ax, [job_hmem]
    or ax, ax
    jz .r
    push ax
    invoke GlobalUnlock, ax
    apicall GlobalFree
    mov word [job_hmem], 0
.r: ret

; job_from_sel: SI = pane -> job list from the selected entries
;               CF=1 when nothing is selected
job_from_sel:
    push di
    call sel_stats
    mov cx, [sel_count]
    jcxz .none
    call job_alloc
    jc .none
    mov word [job_count], 0
    xor ax, ax
.l: cmp ax, [si+PN_COUNT]
    jae .done
    call ent
    cmp byte [es:bx+E_SEL], 0
    je .n
    call job_add_entry
.n: inc ax
    jmp .l
.done:
    push si
    lea si, [si+PN_PATH]
    mov di, job_src
    call strcpy
    pop si
    pop di
    clc
    ret
.none:
    pop di
    stc
    ret

; job_from_index: SI = pane, AX = entry -> one-name job
job_from_index:
    push di
    push ax
    mov cx, 1
    call job_alloc
    pop ax
    jc .e
    mov word [job_count], 0
    call ent
    call job_add_entry
    push si
    lea si, [si+PN_PATH]
    mov di, job_src
    call strcpy
    pop si
.e: pop di
    ret

; job_add_entry: ES:BX = entry name -> appended to the job list
job_add_entry:
    push ax
    push si
    push di
    push ds
    mov ax, [job_count]
    mov cx, 13
    mul cx
    mov di, ax
    mov si, bx
    mov ax, es
    mov dx, [job_seg]
    mov es, dx
    mov ds, ax
    mov cx, 13
    rep movsb
    pop ds
    inc word [job_count]
    pop di
    pop si
    pop ax
    ret

; job_name: AX = index -> jobname (DS) = name
job_name:
    push si
    push di
    push ds
    mov cx, 13
    mul cx
    mov si, ax
    mov di, jobname
    push ds
    pop es
    mov ds, [job_seg]
    mov cx, 13
    rep movsb
    pop ds
    pop di
    pop si
    ret

; ===========================================================================
; clipboard (DragonFM's own, holds names + their folder)
; ===========================================================================
clip_free:
    mov ax, [clip_hmem]
    or ax, ax
    jz .r
    push ax
    invoke GlobalUnlock, ax
    apicall GlobalFree
    mov word [clip_hmem], 0
.r: mov byte [clip_op], 0
    mov word [clip_count], 0
    ret

cmd_copy:
    mov al, OP_COPY
    jmp clip_set
cmd_cut:
    mov al, OP_MOVE
clip_set:
    cmp byte [ctx_kind], 0
    jne .r
    push ax
    call job_from_sel
    pop ax
    jc .no
    push ax
    call clip_free
    pop ax
    mov [clip_op], al
    ; the job block becomes the clipboard
    mov ax, [job_hmem]
    mov [clip_hmem], ax
    mov ax, [job_seg]
    mov [clip_seg], ax
    mov ax, [job_count]
    mov [clip_count], ax
    mov word [job_hmem], 0
    push si
    mov si, job_src
    mov di, clip_dir
    call strcpy
    pop si
    call chrome_refresh
.r: ret
.no: jmp no_selection

cmd_paste:
    cmp byte [clip_op], 0
    je .no
    call job_free
    mov ax, [clip_seg]
    mov [job_seg], ax
    mov ax, [clip_count]
    mov [job_count], ax
    push si
    mov si, clip_dir
    mov di, job_src
    call strcpy
    pop si
    ; destination: the active pane's folder
    push si
    lea si, [si+PN_PATH]
    mov di, job_dst
    call strcpy
    pop si
    mov byte [job_newname], 0
    mov al, [clip_op]
    mov [job_op], al
    call run_job
    cmp byte [job_op], OP_MOVE
    jne .r
    cmp byte [job_cancel], 0
    jne .r
    call clip_free             ; cut + paste done: the clipboard is spent
    call chrome_refresh
.r: ret
.no: jmp no_clip

; ===========================================================================
; commands that start jobs
; ===========================================================================

; in_waste: -> CF=1 if job_src is inside its drive's Wastebin
in_waste:
    push si
    push di
    mov al, [job_src]
    mov di, wastepath
    call waste_path_drv
    mov si, job_src
    mov di, wastepath
    call path_is_inside
    pop di
    pop si
    ret

cmd_delete:
    cmp byte [ctx_kind], 0
    jne .r
    call job_from_sel
    jc .no
    call dlg_reset
    mov word [dlg_icon], 2
    ; "Delete NAME?" / "Delete N items?"
    mov di, tmppath3
    push si
    mov si, s_delq
    call strcpy
    pop si
    cmp word [job_count], 1
    jne .many
    xor ax, ax
    call job_name
    push si
    mov si, jobname
    call strcpy
    pop si
    jmp .q
.many:
    mov ax, [job_count]
    call utoa16
    push si
    mov si, s_items2
    call strcpy
    pop si
.q: mov byte [di], '?'
    mov byte [di+1], 0
    mov word [dlg_t1], tmppath3
    mov word [dlg_t2], job_src
    ; Wastebin on by default, unless Shift is held or we are inside it
    mov byte [dlg_checks], 1
    call in_waste
    jnc .nw
    mov byte [dlg_checks], 0
    mov byte [dlg_flags], 1
.nw:
    invoke GetKeyState, VK_SHIFT
    test ax, 8000h
    jz .ns
    mov byte [dlg_checks], 0
.ns:
    mov ax, IDD_DELETE
    call run_dialog
    cmp ax, IDYES
    je .go
    cmp ax, IDC_YESALL
    jne .r
.go:
    mov byte [job_op], OP_DELETE
    test byte [dlg_checks], 1
    jz .run
    mov byte [job_op], OP_WASTE
.run:
    call run_job
.r: ret
.no: jmp no_selection

cmd_sendwaste:
    cmp byte [ctx_kind], 0
    jne .r
    call job_from_sel
    jc .no
    call in_waste
    jc cmd_delete              ; already in the Wastebin: real delete, asked
    mov byte [job_op], OP_WASTE
    call run_job
.r: ret
.no: jmp no_selection

cmd_senda:
    mov word [job_dst], 'A' + ':' * 256
    mov word [job_dst+2], '\'
    mov al, OP_COPY
    jmp job_to_dst

cmd_othercopy:
    mov al, OP_COPY
    jmp other_job
cmd_othermove:
    mov al, OP_MOVE
other_job:
    cmp byte [split], 0
    je .no
    push ax
    push si
    call other_pane
    lea si, [si+PN_PATH]
    mov di, job_dst
    call strcpy
    pop si
    pop ax
    jmp job_to_dst
.no: jmp no_split

; job_to_dst: AL = op, job_dst set -> selection of pane SI
job_to_dst:
    cmp byte [ctx_kind], 0
    jne .r
    mov [job_op], al
    call job_from_sel
    jc .no
    mov byte [job_newname], 0
    call run_job
.r: ret
.no: jmp no_selection

cmd_copyto:
    mov al, OP_COPY
    mov bx, s_copyto
    jmp ask_dest
cmd_moveto:
    mov al, OP_MOVE
    mov bx, s_moveto
; ask_dest: asks for a destination folder (pre-filled with the other pane)
ask_dest:
    cmp byte [ctx_kind], 0
    jne .r
    mov [job_op], al
    mov [ad_caption], bx
    call job_from_sel
    jc .no
    call dlg_reset
    mov ax, [ad_caption]
    mov [dlg_caption], ax
    ; "N item(s) from C:\X"
    mov di, tmppath3
    mov ax, [job_count]
    call utoa16
    push si
    mov si, s_itemsfrom
    call strcpy
    mov si, job_src
    call strcpy
    pop si
    mov word [dlg_t1], tmppath3
    push si
    cmp byte [split], 0
    je .same
    call other_pane
.same:
    lea si, [si+PN_PATH]
    mov di, editbuf
    call strcpy
    pop si
    mov word [dlg_edit], editbuf
    mov word [dlg_editmax], PATHLEN-16
    mov ax, IDD_MOVE
    call run_dialog
    cmp ax, IDOK
    jne .r
    call resolve_dest
    jc .r
    call run_job
.r: ret
.no: jmp no_selection

; resolve_dest: editbuf -> job_dst (+ job_newname for a single item)
;               CF=1 on error (already reported)
resolve_dest:
    push si
    mov si, editbuf
    call strupr
    ; relative? make it relative to the source folder
    cmp byte [editbuf+1], ':'
    je .abs
    mov di, tmppath3
    mov si, job_src
    call strcpy
    mov di, tmppath3
    mov si, editbuf
    call path_join
    mov si, tmppath3
    mov di, editbuf
    call strcpy
.abs:
    ; strip a trailing backslash (but keep "X:\")
    mov si, editbuf
    call strlen
    cmp cx, 3
    jbe .nt
    mov bx, cx
    cmp byte [editbuf+bx-1], '\'
    jne .nt
    mov byte [editbuf+bx-1], 0
.nt:
    mov byte [job_newname], 0
    mov dx, editbuf
    call is_dir
    jnc .dir
    ; not a folder: for one item it is "folder\newname"
    cmp word [job_count], 1
    jne .bad
    mov si, editbuf
    mov di, job_dst
    call strcpy
    mov si, job_dst
    call path_parent
    jc .bad
    mov dx, job_dst
    call is_dir
    jc .bad
    mov si, editbuf
    call path_name
    mov di, job_newname
    mov cx, 13
    call strcpy_n
    pop si
    clc
    ret
.dir:
    mov si, editbuf
    mov di, job_dst
    call strcpy
    pop si
    clc
    ret
.bad:
    mov si, s_cantfind
    mov di, editbuf
    mov ax, 3
    xor bx, bx
    call error_box
    pop si
    stc
    ret

; is_dir: DX = path -> CF=0 if it is an existing folder (or a drive root)
is_dir:
    push si
    mov si, dx
    call path_is_root
    pop si
    je .root
    mov ax, 4300h
    int 21h
    jc .no
    test cl, A_DIR
    jz .no
    clc
    ret
.root:
    ; check the drive answers
    push si
    push dx
    mov si, dx
    mov dl, [si]
    sub dl, 'A'-1
    mov ah, 36h
    int 21h
    pop dx
    pop si
    cmp ax, 0FFFFh
    je .no
    clc
    ret
.no:
    stc
    ret

cmd_rename:
    cmp byte [ctx_kind], 0
    jne .r
    call sel_target
    cmp ax, -1
    je .no
    push ax
    call job_from_index
    pop ax
    call dlg_reset
    mov word [dlg_caption], s_rename
    xor ax, ax
    call job_name
    mov di, tmppath3
    push si
    mov si, s_current
    call strcpy
    mov si, jobname
    call strcpy
    mov si, jobname
    mov di, editbuf
    call strcpy
    pop si
    mov word [dlg_t1], tmppath3
    mov word [dlg_edit], editbuf
    mov word [dlg_editmax], PATHLEN-16
    mov ax, IDD_MOVE
    call run_dialog
    cmp ax, IDOK
    jne .r
    cmp byte [editbuf], 0
    je .r
    push si
    mov si, editbuf
    call strupr
    mov di, jobname
    call streq
    pop si
    je .r
    ; a plain name renames in place, a path moves
    mov byte [job_op], OP_MOVE
    mov di, editbuf
.scan:
    mov al, [di]
    or al, al
    jz .plain
    cmp al, '\'
    je .path
    cmp al, ':'
    je .path
    inc di
    jmp .scan
.plain:
    push si
    mov si, job_src
    mov di, job_dst
    call strcpy
    mov si, editbuf
    mov di, job_newname
    mov cx, 13
    call strcpy_n
    pop si
    jmp .go
.path:
    call resolve_dest
    jc .r
.go:
    call run_job
    ; select the renamed item
    cmp byte [job_cancel], 0
    jne .r
    push si
    mov si, job_newname
    cmp byte [si], 0
    jne .sel
    mov si, jobname
.sel:
    mov di, namebuf2
    call strcpy
    pop si
    push si
    call act_pane
    call sel_clear
    call select_by_name
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    pop si
    call chrome_refresh
.r: ret
.no: jmp no_selection

cmd_newfolder:
    call dlg_reset
    mov word [editbuf], 'N' + 'E' * 256
    mov word [editbuf+2], 'W'
    mov di, namebuf3
    push si
    mov si, editbuf
    call strcpy
    pop si
    lea di, [si+PN_PATH]
    call make_unique
    push si
    mov si, namebuf3
    mov di, editbuf
    call strcpy
    pop si
    mov word [dlg_edit], editbuf
    mov word [dlg_editmax], 12
    mov ax, IDD_NEWDIR
    call run_dialog
    cmp ax, IDOK
    jne .r
    cmp byte [editbuf], 0
    je .r
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath3
    call strcpy
    pop si
    push si
    mov si, editbuf
    call strupr
    mov di, tmppath3
    call path_join
    pop si
    mov dx, tmppath3
    mov ah, 39h
    int 21h
    jnc .ok
    push si
    mov si, s_cantmkdir
    mov di, tmppath3
    xor bx, bx
    call error_box
    pop si
    ret
.ok:
    push si
    mov si, editbuf
    mov di, namebuf2
    call strcpy
    pop si
    jmp reload_select
.r: ret

cmd_newtext:
    push si
    mov si, s_newtxt
    mov di, namebuf3
    call strcpy
    pop si
    lea di, [si+PN_PATH]
    call make_unique
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath3
    call strcpy
    mov si, namebuf3
    mov di, tmppath3
    call path_join
    pop si
    mov dx, tmppath3
    xor cx, cx
    mov ah, 3Ch
    int 21h
    jc .err
    mov bx, ax
    mov ah, 3Eh
    int 21h
    push si
    mov si, namebuf3
    mov di, namebuf2
    call strcpy
    pop si
    call reload_select
    ; let the user name it straight away
    mov byte [ctx_kind], 0
    call act_pane
    jmp cmd_rename
.err:
    push si
    mov si, s_cantcreate
    mov di, tmppath3
    xor bx, bx
    call error_box
    pop si
    ret

; reload_select: reloads the active pane and selects namebuf2
reload_select:
    push si
    call act_pane
    call pane_reload
    call sel_clear
    call select_by_name
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    pop si
    jmp chrome_refresh

; make_unique: DI = folder, namebuf3 = wanted name -> namebuf3 is a name
;              that does not exist there yet (NAME~1.EXT ... NAME~9.EXT)
make_unique:
    push si
    mov [mu_dir], di
    mov si, namebuf3
    mov di, mu_orig
    call strcpy
    mov byte [mu_n], '0'
.try:
    mov si, [mu_dir]
    mov di, tmppath4
    call strcpy
    mov si, namebuf3
    mov di, tmppath4
    call path_join
    mov dx, tmppath4
    mov ax, 4300h
    int 21h
    jc .free
    inc byte [mu_n]
    cmp byte [mu_n], '9'
    ja .free
    ; base (max 6 chars) + "~n" + extension
    mov si, mu_orig
    mov di, namebuf3
    mov cx, 6
.b: mov al, [si]
    or al, al
    jz .tilde
    cmp al, '.'
    je .tilde
    mov [di], al
    inc si
    inc di
    loop .b
.skip:
    mov al, [si]
    or al, al
    jz .tilde
    cmp al, '.'
    je .tilde
    inc si
    jmp .skip
.tilde:
    mov byte [di], '~'
    mov al, [mu_n]
    mov [di+1], al
    add di, 2
    call strcpy                    ; extension (with its dot) or nothing
    jmp .try
.free:
    pop si
    ret

; ===========================================================================
; properties
; ===========================================================================
cmd_props:
    call dlg_reset
    mov word [pr_index], -1
    cmp byte [ctx_kind], 2
    je .path
    cmp byte [ctx_kind], 1
    je .curdir
    call sel_stats
    mov ax, [sel_count]
    or ax, ax
    jz .curdir
    cmp ax, 1
    jne .multi
    mov ax, [sel_first]
    mov [pr_index], ax
    mov di, pr_path
    call ent_fullpath
    jmp .single
.curdir:
    push si
    lea si, [si+PN_PATH]
    mov di, pr_path
    call strcpy
    pop si
    jmp .single
.path:
    push si
    mov si, ctx_path
    mov di, pr_path
    call strcpy
    pop si
.single:
    ; name and location
    push si
    mov si, pr_path
    mov di, pr_loc
    call strcpy
    mov si, pr_path
    call path_is_root
    jne .nr
    mov si, pr_path
    mov di, pr_name
    call strcpy
    mov byte [pr_loc], 0
    or byte [dlg_flags], 2
    mov byte [pr_attr], A_DIR
    mov byte [pr_date_ok], 0
    jmp .info_done
.nr:
    mov si, pr_path
    call path_name
    mov di, pr_name
    mov cx, 14
    call strcpy_n
    mov si, pr_loc
    call path_parent
    ; attributes, size, date
    mov dx, pr_path
    call get_info
    jc .missing
    mov al, [dta_info+DTA_ATTR]
    mov [pr_attr], al
    mov byte [pr_date_ok], 1
    jmp .info_done
.missing:
    pop si
    mov si, s_cantopen
    mov di, pr_path
    xor bx, bx
    call error_box
    ret
.info_done:
    pop si
    mov word [dlg_t1], pr_name
    mov word [dlg_t2], pr_loc
    ; size / contents
    test byte [pr_attr], A_DIR
    jnz .folder
    mov ax, [dta_info+DTA_SIZE]
    mov dx, [dta_info+DTA_SIZE+2]
    mov di, pr_size
    call size_text
    mov word [dlg_t3], pr_size
    mov word [dlg_t5], s_dash
    jmp .date
.folder:
    push si
    mov si, pr_path
    mov di, srcpath
    call strcpy
    pop si
    call count_tree
    mov ax, [prog_total]
    mov dx, [prog_total+2]
    mov di, pr_size
    call size_text
    mov word [dlg_t3], pr_size
    call contains_text
    mov word [dlg_t5], pr_cont
.date:
    mov word [dlg_t4], s_dash
    cmp byte [pr_date_ok], 0
    je .attrs
    mov ax, [dta_info+DTA_DATE]
    mov dx, [dta_info+DTA_TIME]
    mov di, pr_date
    call fmt_date
    mov word [dlg_t4], pr_date
.attrs:
    ; check boxes: bit1 RO, bit2 hidden, bit3 archive, bit4 system
    mov al, [pr_attr]
    xor ah, ah
    test al, A_RDONLY
    jz .a1
    or ah, 2
.a1: test al, A_HIDDEN
    jz .a2
    or ah, 4
.a2: test al, A_ARCH
    jz .a3
    or ah, 8
.a3: test al, A_SYSTEM
    jz .a4
    or ah, 16
.a4: mov [dlg_checks], ah
    mov [pr_checks], ah
    mov ax, IDD_PROPS
    call run_dialog
    cmp ax, IDOK
    jne .r
    test byte [dlg_flags], 2
    jnz .r
    mov al, [dlg_checks]
    and al, 1Eh
    cmp al, [pr_checks]
    je .r
    ; new attributes
    xor cx, cx
    test al, 2
    jz .b1
    or cl, A_RDONLY
.b1: test al, 4
    jz .b2
    or cl, A_HIDDEN
.b2: test al, 8
    jz .b3
    or cl, A_ARCH
.b3: test al, 16
    jz .b4
    or cl, A_SYSTEM
.b4: mov dx, pr_path
    mov ax, 4301h
    int 21h
    jnc .reload
    push si
    mov si, s_cantattr
    mov di, pr_path
    xor bx, bx
    call error_box
    pop si
.reload:
    call reload_both
.r: ret

.multi:
    mov byte [job_cancel], 0
    call job_from_sel
    jc .r
    mov di, pr_name
    mov ax, [job_count]
    call utoa16
    push si
    mov si, s_items3
    call strcpy
    pop si
    mov word [dlg_t1], pr_name
    mov word [dlg_t2], job_src
    ; total over all selected items
    xor ax, ax
    mov [prog_total], ax
    mov [prog_total+2], ax
    mov [prog_files], ax
    mov [prog_dirs], ax
    mov [pr_i], ax
.ml:
    mov ax, [pr_i]
    cmp ax, [job_count]
    jae .mdone
    call job_name
    push si
    mov si, job_src
    mov di, srcpath
    call strcpy
    mov si, jobname
    mov di, srcpath
    call path_join
    pop si
    mov dx, srcpath
    call get_info
    jc .mn
    test byte [dta_info+DTA_ATTR], A_DIR
    jz .mfile
    inc word [prog_dirs]
    mov byte [walk_mode], W_COUNT
    call walk
    jmp .mn
.mfile:
    inc word [prog_files]
    mov ax, [dta_info+DTA_SIZE]
    mov dx, [dta_info+DTA_SIZE+2]
    add [prog_total], ax
    adc [prog_total+2], dx
.mn: inc word [pr_i]
    jmp .ml
.mdone:
    mov ax, [prog_total]
    mov dx, [prog_total+2]
    mov di, pr_size
    call size_text
    mov word [dlg_t3], pr_size
    call contains_text
    mov word [dlg_t5], pr_cont
    mov word [dlg_t4], s_dash
    mov byte [dlg_flags], 2
    mov ax, IDD_PROPS
    call run_dialog
    ret

; count_tree: srcpath = folder -> prog_total, prog_files, prog_dirs
count_tree:
    mov byte [job_cancel], 0
    xor ax, ax
    mov [prog_total], ax
    mov [prog_total+2], ax
    mov [prog_files], ax
    mov [prog_dirs], ax
    mov byte [walk_mode], W_COUNT
    call walk
    ret

; size_text: DX:AX bytes -> "1,234,567 bytes (1.2 MB)" at DI
size_text:
    push ax
    push dx
    call utoa32c
    push si
    mov si, s_bytes
    call strcpy
    pop si
    pop dx
    pop ax
    call fmt_size
    mov byte [di], ')'
    mov byte [di+1], 0
    ret

; contains_text: -> pr_cont = "N files, M folders"
contains_text:
    mov di, pr_cont
    mov ax, [prog_files]
    call utoa16
    push si
    mov si, s_files
    call strcpy
    pop si
    mov ax, [prog_dirs]
    call utoa16
    push si
    mov si, s_folders
    call strcpy
    pop si
    ret

; get_info: DX = path -> dta_info filled (CF=1 if not found)
get_info:
    push dx
    mov dx, dta_info
    mov ah, 1Ah
    int 21h
    pop dx
    mov cx, A_DIR | A_HIDDEN | A_SYSTEM | A_RDONLY
    mov ah, 4Eh
    int 21h
    ret

no_clip:
    push si
    mov si, s_noclip
    jmp nsel_box
no_split:
    push si
    mov si, s_nosplit
    jmp nsel_box
; no_selection: tells the user what is missing instead of a silent beep
no_selection:
    push si
    mov si, s_nosel
nsel_box:
    mov ax, MB_OK | MB_ICONINFO
    call msgbox
    pop si
    ret

; ===========================================================================
; the job engine
; ===========================================================================

; item_paths: AX = index -> jobname, srcpath, dstpath for the item
item_paths:
    push si
    call job_name
    mov si, job_src
    mov di, srcpath
    call strcpy
    mov si, jobname
    mov di, srcpath
    call path_join
    mov byte [dstpath], 0
    mov al, [job_op]
    cmp al, OP_DELETE
    je .r
    cmp al, OP_WASTE
    jne .cm
    mov al, [job_src]
    mov di, dstpath
    call waste_path_drv
    jmp .nm
.cm:
    mov si, job_dst
    mov di, dstpath
    call strcpy
.nm:
    mov si, jobname
    cmp byte [job_newname], 0
    je .j
    mov si, job_newname
.j: mov di, dstpath
    call path_join
.r: pop si
    ret

run_job:
    push si
    push di
    xor ax, ax
    mov [job_cancel], al
    mov [job_yesall], al
    mov [prog_total], ax
    mov [prog_total+2], ax
    mov [prog_done], ax
    mov [prog_done+2], ax
    mov [prog_files], ax
    mov [prog_fdone], ax
    mov [prog_dirs], ax
    mov byte [prog_pct], 0
    ; copy buffer
    invoke GlobalAlloc, GHND, 0, COPYBUF
    or ax, ax
    jnz .mem
    mov si, s_nomem
    mov ax, MB_OK | MB_ICONHAND
    call msgbox
    jmp .out
.mem:
    mov [buf_hmem], ax
    invoke GlobalLock, ax
    mov [buf_seg], dx
    ; caption
    mov bl, [job_op]
    xor bh, bh
    shl bx, 1
    mov ax, [op_captions+bx]
    mov [job_caption], ax
    mov ax, [op_errors+bx]
    mov [job_errpfx], ax
    ; the Wastebin must exist
    cmp byte [job_op], OP_WASTE
    jne .scan
    mov al, [job_src]
    mov di, wastepath
    call waste_path_drv
    mov dx, wastepath
    mov ah, 39h
    int 21h
    ; ---- pass 1: count bytes and files for the progress bar
.scan:
    invoke LoadCursor, 0, 0, IDC_WAIT
    invoke SetCursor, ax
    mov word [job_i], 0
.sl:
    mov ax, [job_i]
    cmp ax, [job_count]
    jae .sdone
    call item_paths
    mov dx, srcpath
    call get_info
    jc .sn
    test byte [dta_info+DTA_ATTR], A_DIR
    jz .sf
    mov byte [walk_mode], W_COUNT
    call walk
    jmp .sn
.sf: inc word [prog_files]
    mov ax, [dta_info+DTA_SIZE]
    mov dx, [dta_info+DTA_SIZE+2]
    add [prog_total], ax
    adc [prog_total+2], dx
.sn: inc word [job_i]
    jmp .sl
.sdone:
    ; ---- progress window, main window disabled while we work
    invoke CreateDialogParam, word [hinst], 0, IDD_PROGRESS, word [hwnd_main], cs, ProgDlgProc, 0, 0
    mov [hprog], ax
    invoke EnableWindow, word [hwnd_main], 0
    call pump
    ; ---- pass 2: do it
    mov word [job_i], 0
.il:
    mov ax, [job_i]
    cmp ax, [job_count]
    jae .idone
    cmp byte [job_cancel], 0
    jne .idone
    call item_paths
    mov byte [item_fail], 0
    mov dx, srcpath
    call get_info
    jnc .have
    mov si, [job_errpfx]
    mov di, srcpath
    mov ax, 2
    mov bx, 1
    call report
    jmp .inext
.have:
    mov al, [dta_info+DTA_ATTR]
    mov [cur_attr], al
    mov ax, [dta_info+DTA_SIZE]
    mov [cur_size], ax
    mov ax, [dta_info+DTA_SIZE+2]
    mov [cur_size+2], ax
    mov al, [job_op]
    cmp al, OP_COPY
    jne .i1
    call do_copy_item
    jmp .inext
.i1: cmp al, OP_MOVE
    jne .i2
    call do_move_item
    jmp .inext
.i2: cmp al, OP_WASTE
    jne .i3
    call do_waste_item
    jmp .inext
.i3: call do_delete_item
.inext:
    inc word [job_i]
    jmp .il
.idone:
    invoke EnableWindow, word [hwnd_main], 1
    invoke DestroyWindow, word [hprog]
    mov word [hprog], 0
    invoke GlobalUnlock, word [buf_hmem]
    invoke GlobalFree, word [buf_hmem]
.out:
    invoke LoadCursor, 0, 0, IDC_ARROW
    invoke SetCursor, ax
    call reload_both
    call act_pane
    invoke SetFocus, word [si+PN_HWND]
    pop di
    pop si
    ret

; report: SI = prefix, DI = path, AX = DOS error, BX = 1 to allow Cancel
;         marks the item failed; Cancel stops the job
report:
    mov byte [item_fail], 1
    cmp byte [job_cancel], 0
    jne .r
    push si
    push di
    call error_box
    pop di
    pop si
    cmp ax, IDCANCEL
    jne .r
    mov byte [job_cancel], 1
.r: ret

do_copy_item:
    ; copying onto itself? (paste into the same folder) -> make a duplicate
    mov si, srcpath
    mov di, dstpath
    call streq
    jne .ok
    mov si, jobname
    mov di, namebuf3
    call strcpy
    mov di, job_dst
    call make_unique
    mov si, job_dst
    mov di, dstpath
    call strcpy
    mov si, namebuf3
    mov di, dstpath
    call path_join
.ok:
    test byte [cur_attr], A_DIR
    jz .file
    mov si, dstpath
    mov di, srcpath
    call path_is_inside
    jnc .tree
    mov si, [job_errpfx]
    mov di, srcpath
    mov ax, 1000
    mov bx, 1
    jmp report
.tree:
    mov byte [walk_mode], W_COPY
    jmp walk
.file:
    jmp copy_file

do_move_item:
    mov si, srcpath
    mov di, dstpath
    call streq
    je .r                           ; already there
    test byte [cur_attr], A_DIR
    jz .file
    mov si, dstpath
    mov di, srcpath
    call path_is_inside
    jnc .dir
    mov si, [job_errpfx]
    mov di, srcpath
    mov ax, 1000
    mov bx, 1
    jmp report
.dir:
    ; same drive and destination free: try a plain rename first
    mov al, [srcpath]
    cmp al, [dstpath]
    jne .tree
    mov dx, dstpath
    mov ax, 4300h
    int 21h
    jnc .tree                       ; exists - merge by copying
    call prog_file_text
    call dos_rename
    jnc .renamed
.tree:
    mov byte [walk_mode], W_COPY
    call walk
    cmp byte [item_fail], 0
    jne .r
    cmp byte [job_cancel], 0
    jne .r
    mov byte [walk_mode], W_DELETE
    jmp walk
.renamed:
    mov ax, [cur_size]
    mov dx, [cur_size+2]
    jmp prog_add
.file:
    mov al, [srcpath]
    cmp al, [dstpath]
    jne .xdrive
    jmp move_file
.xdrive:
    call copy_file
    cmp byte [item_fail], 0
    jne .r
    cmp byte [job_cancel], 0
    jne .r
    jmp delete_file
.r: ret

do_waste_item:
    ; items already inside the Wastebin are deleted for good
    mov si, srcpath
    mov di, wastepath
    call path_is_inside
    jc do_delete_item
    ; replace an older item of the same name in the Wastebin
    mov dx, dstpath
    call get_info
    jc .move
    push word [cur_attr]
    push word [dta_info+DTA_ATTR]
    mov si, srcpath
    mov di, tmppath4
    call strcpy
    mov si, dstpath
    mov di, srcpath
    call strcpy
    pop ax
    test al, A_DIR
    jz .oldfile
    mov byte [walk_mode], W_DELETE
    call walk
    jmp .back
.oldfile:
    call delete_file_q
.back:
    mov si, tmppath4
    mov di, srcpath
    call strcpy
    pop ax
    mov [cur_attr], al
    mov byte [item_fail], 0
.move:
    mov byte [job_yesall], 1
    jmp do_move_item

do_delete_item:
    test byte [cur_attr], A_DIR
    jz delete_file
    mov byte [walk_mode], W_DELETE
    jmp walk

; ---------------------------------------------------------------------------
; walk: recursive folder walker over srcpath (and dstpath for copies)
; ---------------------------------------------------------------------------
WK_DTA  equ DTA_LEN
WK_SLEN equ DTA_LEN+2
WK_DLEN equ DTA_LEN+4

walk:
    push si
    push di
    push bp
    mov bp, sp
    sub sp, WK_DLEN
    mov si, srcpath
    call strlen
    mov [bp-WK_SLEN], cx
    mov si, dstpath
    call strlen
    mov [bp-WK_DLEN], cx
    cmp byte [walk_mode], W_COPY
    jne .find
    ; create the destination folder
    call prog_file_text
    mov dx, dstpath
    mov ah, 39h
    int 21h
    jnc .find
    push ax
    mov dx, dstpath
    call is_dir
    pop ax
    jnc .find                       ; already there - copy into it
    mov si, [job_errpfx]
    mov di, dstpath
    mov bx, 1
    call report
    jmp .done
.find:
    cmp byte [walk_mode], W_COUNT
    je .f2
    call pump
.f2:
    lea dx, [bp-WK_DTA]
    mov ah, 1Ah
    int 21h
    mov si, srcpath
    mov di, patbuf
    call strcpy
    mov di, patbuf
    mov si, s_starstar
    call path_join
    mov cx, A_DIR | A_HIDDEN | A_SYSTEM | A_RDONLY
    mov dx, patbuf
    mov ah, 4Eh
    int 21h
    jc .post
.loop:
    cmp byte [bp-WK_DTA+DTA_NAME], '.'
    je .next
    ; room for "\name"?
    mov ax, [bp-WK_SLEN]
    cmp ax, PATHLEN-14
    jae .toolong
    mov ax, [bp-WK_DLEN]
    cmp ax, PATHLEN-14
    jae .toolong
    lea si, [bp-WK_DTA+DTA_NAME]
    mov di, srcpath
    call path_join
    cmp byte [walk_mode], W_COPY
    jne .nd
    lea si, [bp-WK_DTA+DTA_NAME]
    mov di, dstpath
    call path_join
.nd:
    test byte [bp-WK_DTA+DTA_ATTR], A_DIR
    jz .file
    cmp byte [walk_mode], W_COUNT
    jne .rec
    inc word [prog_dirs]
.rec:
    call walk
    jmp .restore
.file:
    mov al, [bp-WK_DTA+DTA_ATTR]
    mov [cur_attr], al
    mov ax, [bp-WK_DTA+DTA_SIZE]
    mov [cur_size], ax
    mov ax, [bp-WK_DTA+DTA_SIZE+2]
    mov [cur_size+2], ax
    mov al, [walk_mode]
    cmp al, W_COUNT
    jne .w1
    inc word [prog_files]
    mov ax, [cur_size]
    mov dx, [cur_size+2]
    add [prog_total], ax
    adc [prog_total+2], dx
    jmp .restore
.w1: cmp al, W_COPY
    jne .w2
    call copy_file
    jmp .restore
.w2: call delete_file
.restore:
    mov bx, [bp-WK_SLEN]
    mov byte [srcpath+bx], 0
    mov bx, [bp-WK_DLEN]
    mov byte [dstpath+bx], 0
    cmp byte [job_cancel], 0
    jne .done
    lea dx, [bp-WK_DTA]
    mov ah, 1Ah
    int 21h
.next:
    mov ah, 4Fh
    int 21h
    jnc .loop
.post:
    cmp byte [walk_mode], W_DELETE
    jne .done
    call remove_dir
.done:
    mov sp, bp
    pop bp
    pop di
    pop si
    ret
.toolong:
    mov si, [job_errpfx]
    mov di, srcpath
    mov ax, 1002
    mov bx, 1
    call report
    cmp byte [job_cancel], 0
    jne .done
    jmp .next

; ---------------------------------------------------------------------------
; single-file operations (srcpath / dstpath)
; ---------------------------------------------------------------------------

; confirm_replace: dstpath exists -> CF=1 to skip it (or cancel)
confirm_replace:
    cmp byte [job_yesall], 0
    jne .yes
    call dlg_reset
    mov word [dlg_t1], dstpath
    mov word [dlg_icon], 2
    mov ax, IDD_REPLACE
    call run_dialog
    cmp ax, IDYES
    je .yes
    cmp ax, IDC_YESALL
    jne .no
    mov byte [job_yesall], 1
.yes:
    ; clear read-only so it can be replaced
    mov dx, dstpath
    xor cx, cx
    mov ax, 4301h
    int 21h
    clc
    ret
.no:
    cmp ax, IDCANCEL
    jne .skip
    mov byte [job_cancel], 1
.skip:
    mov byte [item_fail], 1
    stc
    ret

copy_file:
    call prog_file_text
    mov si, srcpath
    mov di, dstpath
    call streq
    jne .diff
    mov si, [job_errpfx]
    mov di, srcpath
    mov ax, 1001
    mov bx, 1
    jmp report
.diff:
    mov dx, dstpath
    mov ax, 4300h
    int 21h
    jc .open
    test cl, A_DIR
    jz .exists
    mov ax, 80
    jmp .err_nohandle
.exists:
    call confirm_replace
    jnc .open
    jmp prog_skip
.open:
    mov dx, srcpath
    mov ax, 3D00h
    int 21h
    jc .err_nohandle
    mov [h_src], ax
    mov dx, srcpath
    mov ax, 4300h
    int 21h
    jnc .at
    xor cx, cx
.at: mov [cur_attr], cl
    mov dx, dstpath
    xor cx, cx
    mov ah, 3Ch
    int 21h
    jc .err_src
    mov [h_dst], ax
.rd:
    mov bx, [h_src]
    mov cx, COPYBUF
    xor dx, dx
    push ds
    mov ds, [buf_seg]
    mov ah, 3Fh
    int 21h
    pop ds
    jc .err_both
    or ax, ax
    jz .eof
    mov [n_read], ax
    mov cx, ax
    mov bx, [h_dst]
    xor dx, dx
    push ds
    mov ds, [buf_seg]
    mov ah, 40h
    int 21h
    pop ds
    jc .err_both
    cmp ax, [n_read]
    jae .wr_ok
    mov ax, 39                      ; disk full
    jmp .err_both
.wr_ok:
    xor dx, dx
    call prog_add
    cmp byte [job_cancel], 0
    jne .cancel
    jmp .rd
.eof:
    mov bx, [h_src]
    mov ax, 5700h
    int 21h
    mov bx, [h_dst]
    mov ax, 5701h
    int 21h
    mov bx, [h_dst]
    mov ah, 3Eh
    int 21h
    mov bx, [h_src]
    mov ah, 3Eh
    int 21h
    xor cx, cx
    mov cl, [cur_attr]
    and cl, A_RDONLY | A_HIDDEN | A_SYSTEM
    or cl, A_ARCH
    mov dx, dstpath
    mov ax, 4301h
    int 21h
    inc word [prog_fdone]
    ret
.cancel:
    mov byte [item_fail], 1
    mov ax, 0
    jmp .cleanup
.err_both:
.cleanup:
    push ax
    mov bx, [h_dst]
    mov ah, 3Eh
    int 21h
    mov dx, dstpath
    mov ah, 41h
    int 21h
    pop ax
.err_src2:
    push ax
    mov bx, [h_src]
    mov ah, 3Eh
    int 21h
    pop ax
    or ax, ax
    jz .r
    jmp .err_nohandle
.err_src:                           ; the destination could not be created
    push ax
    mov bx, [h_src]
    mov ah, 3Eh
    int 21h
    pop ax
    mov si, s_cantcreate
    mov di, dstpath
    mov bx, 1
    jmp report
.err_nohandle:
    mov si, [job_errpfx]
    mov di, srcpath
    mov bx, 1
    call report
.r: ret

; move_file: same drive - rename, replacing after confirmation
move_file:
    call prog_file_text
    mov dx, dstpath
    mov ax, 4300h
    int 21h
    jc .ren
    test cl, A_DIR
    jz .ex
    mov ax, 80
    jmp .err
.ex:
    call confirm_replace
    jc prog_skip
    mov dx, dstpath
    mov ah, 41h
    int 21h
    jc .err
.ren:
    call dos_rename
    jc .err
    mov ax, [cur_size]
    mov dx, [cur_size+2]
    call prog_add
    inc word [prog_fdone]
    ret
.err:
    mov si, [job_errpfx]
    mov di, srcpath
    mov bx, 1
    jmp report

; dos_rename: srcpath -> dstpath (CF, AX = error)
dos_rename:
    push di
    push ds
    pop es
    mov dx, srcpath
    mov di, dstpath
    mov ah, 56h
    int 21h
    pop di
    ret

; delete_file: deletes srcpath (clearing read-only first)
delete_file:
    call prog_file_text
    call delete_file_q
    jnc .ok
    mov si, [job_errpfx]
    mov di, srcpath
    mov bx, 1
    jmp report
.ok:
    inc word [prog_fdone]
    mov ax, [cur_size]
    mov dx, [cur_size+2]
    jmp prog_add

; delete_file_q: quiet delete of srcpath -> CF, AX
delete_file_q:
    mov dx, srcpath
    xor cx, cx
    mov ax, 4301h
    int 21h
    mov dx, srcpath
    mov ah, 41h
    int 21h
    ret

; remove_dir: removes the (now empty) folder srcpath
remove_dir:
    mov dx, srcpath
    mov ah, 3Ah
    int 21h
    jnc .r
    ; hidden / read-only folders: clear and retry
    mov dx, srcpath
    xor cx, cx
    mov ax, 4301h
    int 21h
    mov dx, srcpath
    mov ah, 3Ah
    int 21h
    jnc .r
    mov si, [job_errpfx]
    mov di, srcpath
    mov bx, 1
    jmp report
.r: ret

; ---------------------------------------------------------------------------
; progress
; ---------------------------------------------------------------------------

; prog_skip: a skipped file still counts as done
prog_skip:
    mov ax, [cur_size]
    mov dx, [cur_size+2]
    inc word [prog_fdone]
    ; fall through
; prog_add: DX:AX bytes done -> updates the bar, keeps Windows responsive
prog_add:
    add [prog_done], ax
    adc [prog_done+2], dx
    cmp word [hprog], 0
    je .r
    ; percent = done * 100 / total
    mov ax, [prog_done]
    mov dx, [prog_done+2]
    mov bx, [prog_total]
    mov cx, [prog_total+2]
.norm:
    or cx, cx
    jz .n1
    shr cx, 1
    rcr bx, 1
    shr dx, 1
    rcr ax, 1
    jmp .norm
.n1: or bx, bx
    jnz .n2
    ; no bytes to copy (empty files / deletes) - use file counts
    mov ax, [prog_fdone]
    mov bx, [prog_files]
    or bx, bx
    jz .full
    xor dx, dx
.n2: or dx, dx
    jnz .full
    cmp ax, bx
    jae .full
    mov cx, 100
    mul cx
    div bx
    jmp .set
.full:
    mov ax, 100
.set:
    cmp al, [prog_pct]
    je .pump
    mov [prog_pct], al
    invoke GetDlgItem, word [hprog], IDC_BAR
    invoke InvalidateRect, ax, 0, 0, 0
.pump:
    call pump
.r: ret

; prog_file_text: shows srcpath / dstpath and "File n of m"
prog_file_text:
    cmp word [hprog], 0
    je .r
    push si
    push di
    mov di, pt_buf
    mov si, s_from
    call strcpy
    mov si, srcpath
    call strcpy
    invoke SetDlgItemText, word [hprog], IDC_TEXT1, ds, pt_buf
    mov di, pt_buf
    mov byte [di], 0
    cmp byte [dstpath], 0
    je .nt
    mov si, s_to
    call strcpy
    mov si, dstpath
    call strcpy
.nt: invoke SetDlgItemText, word [hprog], IDC_TEXT2, ds, pt_buf
    mov di, pt_buf
    mov si, s_file2
    call strcpy
    mov ax, [prog_fdone]
    inc ax
    cmp ax, [prog_files]
    jbe .c
    mov ax, [prog_files]
.c: call utoa16
    mov si, s_of
    call strcpy
    mov ax, [prog_files]
    call utoa16
    invoke SetDlgItemText, word [hprog], IDC_TEXT3, ds, pt_buf
    call pump
    pop di
    pop si
.r: ret

; pump: processes pending messages so the screen and Cancel keep working
pump:
    push si
.l: invoke PeekMessage, ds, msg3, 0, 0, 0, PM_REMOVE
    or ax, ax
    jz .r
    mov ax, [hprog]
    or ax, ax
    jz .tr
    invoke IsDialogMessage, ax, ds, msg3
    or ax, ax
    jnz .l
.tr: invoke TranslateMessage, ds, msg3
    invoke DispatchMessage, ds, msg3
    jmp .l
.r: pop si
    ret

section .data
text_ids   dw IDC_TEXT1, IDC_TEXT2, IDC_TEXT3, IDC_TEXT4, IDC_TEXT5
check_ids  dw IDC_CHECK, IDC_RO, IDC_HID, IDC_ARC, IDC_SYS
op_captions dw 0, s_copying, s_moving, s_deleting, s_deleting
op_errors  dw 0, s_cantcopy, s_cantmove, s_cantdel, s_cantdel
s_copying  db "Copying",0
s_moving   db "Moving",0
s_deleting db "Deleting",0
s_cantcopy db "Cannot copy",0
s_cantmove db "Cannot move",0
s_cantdel  db "Cannot delete",0
s_cantmkdir db "Cannot create the folder",0
s_cantcreate db "Cannot create",0
s_cantfind db "Cannot find the folder",0
s_cantattr db "Cannot change the attributes of",0
s_nomem    db "There is not enough memory to start the operation.",0
s_delq     db "Delete ",0
s_items2   db " items",0
s_items3   db " items selected",0
s_itemsfrom db " item(s) from ",0
s_copyto   db "Copy To",0
s_moveto   db "Move To",0
s_rename   db "Rename",0
s_current  db "Current: ",0
s_newtxt   db "NEW.TXT",0
s_from     db "From: ",0
s_to       db "To: ",0
s_file2    db "File ",0
s_of       db " of ",0
s_bytes    db " bytes (",0
s_files    db " files, ",0
s_folders  db " folders",0
s_dash     db "-",0
s_noclip   db "Nothing to paste. Use Copy or Cut on some files first.",0
s_nosplit  db "Open Split View (F3) to use the other pane.",0
s_nosel    db "Select one or more files or folders first (click an icon; Ctrl+click or Shift+click to select several).",0

section .bss
dlg_vars:
dlg_caption resw 1
dlg_t1     resw 1
dlg_t2     resw 1
dlg_t3     resw 1
dlg_t4     resw 1
dlg_t5     resw 1
dlg_edit   resw 1
dlg_editmax resw 1
dlg_icon   resw 1
dlg_checks resb 1
dlg_flags  resb 1
dlg_vars_end:
editbuf    resb PATHLEN
rc_a       resw 4
rc_b       resw 4
pstruct4   resb 32
msg3       resb 18
job_hmem   resw 1
job_seg    resw 1
job_count  resw 1
job_i      resw 1
job_op     resb 1
job_cancel resb 1
job_yesall resb 1
item_fail  resb 1
walk_mode  resb 1
cur_attr   resb 1
cur_size   resw 2
job_caption resw 1
job_errpfx resw 1
ad_caption resw 1
job_src    resb PATHLEN
job_dst    resb PATHLEN
job_newname resb 14
jobname    resb 14
srcpath    resb PATHLEN+16
dstpath    resb PATHLEN+16
wastepath  resb PATHLEN
tmppath4   resb PATHLEN+16
namebuf3   resb 16
mu_orig    resb 16
mu_dir     resw 1
mu_n       resb 1
           resb 1
clip_hmem  resw 1
clip_seg   resw 1
clip_count resw 1
clip_op    resb 1
           resb 1
clip_dir   resb PATHLEN
hprog      resw 1
buf_hmem   resw 1
buf_seg    resw 1
h_src      resw 1
h_dst      resw 1
n_read     resw 1
prog_total resw 2
prog_done  resw 2
prog_files resw 1
prog_fdone resw 1
prog_dirs  resw 1
prog_pct   resb 1
           resb 1
pt_buf     resb PATHLEN+16
dta_info   resb DTA_LEN
pr_path    resb PATHLEN
pr_loc     resb PATHLEN
pr_name    resb 24
pr_size    resb 48
pr_cont    resb 40
pr_date    resb 20
pr_attr    resb 1
pr_date_ok resb 1
pr_checks  resb 1
           resb 1
pr_index   resw 1
pr_i       resw 1
