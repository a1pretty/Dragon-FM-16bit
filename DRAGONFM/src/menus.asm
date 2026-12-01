; ---------------------------------------------------------------------------
; menus.asm - menu bar and the right-click (context) menus
;
; Menu lists are tables of words:  id, string   (an item)
;                                  0            (separator)
;                                  -2, title, list   (sub menu)
;                                  -1           (end)
; ---------------------------------------------------------------------------
section .text

; build_popup: SI = list -> AX = popup menu handle
build_popup:
    push si
    push di
    apicall CreatePopupMenu
    mov di, ax
.l: lodsw
    cmp ax, -1
    je .e
    or ax, ax
    jnz .ns
    invoke AppendMenu, di, MF_SEPARATOR, 0, 0, 0
    jmp .l
.ns:
    cmp ax, -2
    jne .item
    lodsw
    mov [bp_title], ax
    lodsw
    push si
    push word [bp_title]
    mov si, ax
    call build_popup
    pop bx
    pop si
    invoke AppendMenu, di, MF_POPUP, ax, ds, bx
    jmp .l
.item:
    mov dx, ax
    lodsw
    invoke AppendMenu, di, MF_STRING, dx, ds, ax
    jmp .l
.e: mov ax, di
    pop di
    pop si
    ret

; build_menubar: creates the main menu -> AX = menu handle
build_menubar:
    push si
    push di
    apicall CreateMenu
    mov di, ax
    mov si, menubar
.l: lodsw
    or ax, ax
    jz .e
    mov bx, ax
    lodsw
    push si
    push bx
    mov si, ax
    call build_popup
    pop bx
    pop si
    invoke AppendMenu, di, MF_POPUP, ax, ds, bx
    jmp .l
.e: mov ax, di
    pop di
    pop si
    ret

; menu_state: AX = menu -> sets check marks and greyed items
menu_state:
    push si
    push di
    mov di, ax
    mov si, check_table
.c: lodsw
    or ax, ax
    jz .g
    mov dx, ax                  ; command
    lodsw                       ; address of byte
    mov bx, ax
    lodsw                       ; value that means "checked"
    mov cx, MF_CHECKED
    cmp [bx], al
    je .cc
    xor cx, cx
.cc: invoke CheckMenuItem, di, dx, cx
    jmp .c
.g:
    ; greyed items
    xor cx, cx
    cmp byte [clip_op], 0
    jne .p
    mov cx, MF_GRAYED
.p: invoke EnableMenuItem, di, CMD_PASTE, cx
    xor cx, cx
    cmp byte [split], 0
    jne .o
    mov cx, MF_GRAYED
.o: push cx
    invoke EnableMenuItem, di, CMD_OTHERCOPY, cx
    pop cx
    invoke EnableMenuItem, di, CMD_OTHERMOVE, cx
    call act_pane
    xor cx, cx
    cmp word [si+PN_HPOS], 0
    jne .b
    mov cx, MF_GRAYED
.b: invoke EnableMenuItem, di, CMD_BACK, cx
    mov ax, [si+PN_HPOS]
    inc ax
    xor cx, cx
    cmp ax, [si+PN_HCNT]
    jb .f
    mov cx, MF_GRAYED
.f: invoke EnableMenuItem, di, CMD_FWD, cx
    mov cx, MF_GRAYED
    mov bx, MF_GRAYED
    cmp byte [ctx_kind], 2
    jne .pl
    xor bx, bx
    mov si, [ctx_item]
    or si, si
    jz .pl
    cmp byte [si+SD_TYPE], 2
    jne .pl
    xor cx, cx                  ; it is a place: may be removed,
    mov bx, MF_GRAYED           ; but not added again
.pl: push bx
    invoke EnableMenuItem, di, CMD_REMPLACE, cx
    pop bx
    cmp byte [ctx_kind], 2
    jne .ap
    invoke EnableMenuItem, di, CMD_ADDPLACE, bx
.ap:
    pop di
    pop si
    ret

; context_menu: AX = 0 background, 1 file, 2 folder, 3 place (ctx_path)
;               ptmp = screen position
context_menu:
    push si
    push di
    mov bx, ax
    shl bx, 1
    mov si, [ctx_lists+bx]
    mov cl, [ctx_kinds+bx]
    mov [ctx_kind], cl
    call build_popup
    mov di, ax
    call menu_state
    invoke TrackPopupMenu, di, TPM_RIGHTBUTTON, word [ptmp], word [ptmp+2], 0, word [hwnd_main], 0, 0
    ; the chosen command is posted to the main window - run it while the
    ; context (ctx_kind / ctx_path) is still valid
    invoke PeekMessage, ds, msg2, word [hwnd_main], WM_COMMAND, WM_COMMAND, PM_REMOVE
    or ax, ax
    jz .none
    mov ax, [msg2+4]
    call do_command
.none:
    mov byte [ctx_kind], 0
    invoke DestroyMenu, di
    pop di
    pop si
    ret

section .data
; ---- strings -------------------------------------------------------------------
m_file     db "&File",0
m_edit     db "&Edit",0
m_view     db "&View",0
m_go       db "&Go",0
m_tools    db "&Tools",0
m_help     db "&Help",0
m_newdir   db "New &Folder",9,"F7",0
m_newdir2  db "&Folder",0
m_newtext  db "New &Text Document",0
m_newtext2 db "&Text Document",0
m_open     db "&Open",9,"Enter",0
m_open2    db "&Open",0
m_opensplit db "Open in &Split View",0
m_notepad  db "Open in &Notepad",0
m_rename   db "Re&name",9,"F2",0
m_rename2  db "Re&name",0
m_delete   db "&Delete",9,"Del",0
m_delete2  db "&Delete",0
m_props    db "P&roperties",0
m_exit     db "E&xit",0
m_cut      db "Cu&t",9,"Ctrl+X",0
m_copy     db "&Copy",9,"Ctrl+C",0
m_paste    db "&Paste",9,"Ctrl+V",0
m_cut2     db "Cu&t",0
m_copy2    db "&Copy",0
m_paste2   db "&Paste",0
m_copyto   db "Copy T&o...",0
m_moveto   db "Mo&ve To...",0
m_othcopy  db "Copy to Other &Panel",0
m_othmove  db "Move to Other P&anel",0
m_selall   db "Select &All",9,"Ctrl+A",0
m_filter   db "F&ilter...",0
m_icons    db "Large &Icons",0
m_details  db "&Details",0
m_split    db "&Split View",9,"F3",0
m_split2   db "&Split View",0
m_arrange  db "&Arrange Icons",0
m_byname   db "by &Name",0
m_bytype   db "by &Type",0
m_bysize   db "by Si&ze",0
m_bydate   db "by &Date",0
m_hidden   db "Show &Hidden Files",0
m_refresh  db "&Refresh",9,"F5",0
m_refresh2 db "&Refresh",0
m_back     db "&Back",9,"Alt+Left",0
m_fwd      db "&Forward",9,"Alt+Right",0
m_up       db "&Up",9,"Backspace",0
m_waste    db "&Wastebin",0
m_dos      db "&DOS Prompt",0
m_about    db "&About DragonFM...",0
m_new      db "Ne&w",0
m_colour   db "&Colour",0
m_colsel   db "Selected &Item",0
m_coldev   db "&Devices",0
m_colplc   db "&Places",0
m_colpnl   db "P&anel",0
m_colfld   db "&Folders",0
m_resetsys db "Reset to &System Colour",0
m_resetdef db "Reset to De&fault Colour",0
m_selsys   db "Use &System Colour",0
m_seldef   db "Use &Default Colour",0
m_selpick  db "Select &New Colour...",0
m_assoc    db "&Associate...",0
m_addplace db "Add to P&laces",0
m_addplace2 db "Add Folder to P&laces",0
m_addplace3 db "Add Current Folder to &Places",0
m_remplace db "&Remove from Places",0
m_sendto   db "Se&nd To",0
m_senda    db "3",0BDh," Floppy (&A:)",0
m_sendw    db "&Wastebin",0

; ---- menu bar ----------------------------------------------------------------------
menubar:
    dw m_file, mn_file, m_edit, mn_edit, m_view, mn_view
    dw m_go, mn_go, m_tools, mn_tools, m_help, mn_help, 0
mn_file:
    dw CMD_NEWFOLDER, m_newdir, CMD_NEWTEXT, m_newtext, 0
    dw CMD_OPEN, m_open, CMD_OPENSPLIT, m_opensplit, CMD_NOTEPAD, m_notepad, 0
    dw CMD_ASSOC, m_assoc, 0
    dw CMD_RENAME, m_rename, CMD_DELETE, m_delete, CMD_PROPS, m_props, 0
    dw CMD_EXIT, m_exit, -1
mn_edit:
    dw CMD_CUT, m_cut, CMD_COPY, m_copy, CMD_PASTE, m_paste, 0
    dw CMD_COPYTO, m_copyto, CMD_MOVETO, m_moveto
    dw CMD_OTHERCOPY, m_othcopy, CMD_OTHERMOVE, m_othmove, 0
    dw CMD_SELALL, m_selall, CMD_FILTER, m_filter, -1
mn_view:
    dw CMD_ICONS, m_icons, CMD_DETAILS, m_details, 0
    dw CMD_SPLIT, m_split, 0
    dw -2, m_arrange, mn_arrange
    dw CMD_HIDDEN, m_hidden, 0
    dw -2, m_colour, mn_colour, 0
    dw CMD_REFRESH, m_refresh, -1
mn_colour:
    dw -2, m_colsel, mn_csel, -2, m_coldev, mn_cdev, -2, m_colplc, mn_cplc
    dw -2, m_colpnl, mn_cpnl, -2, m_colfld, mn_cfld, 0
    dw CMD_RESETSYS, m_resetsys, CMD_RESETDEF, m_resetdef, -1
mn_cpnl:
    dw CMD_PNLSYS, m_selsys, CMD_PNLDEF, m_seldef, 0
    dw CMD_PNLPICK, m_selpick, -1
mn_cfld:
    dw CMD_FLDSYS, m_selsys, CMD_FLDDEF, m_seldef, 0
    dw CMD_FLDPICK, m_selpick, -1
mn_csel:
    dw CMD_SELSYS, m_selsys, CMD_SELDEF, m_seldef, 0
    dw CMD_SELPICK, m_selpick, -1
mn_cdev:
    dw CMD_DEVSYS, m_selsys, CMD_DEVDEF, m_seldef, 0
    dw CMD_DEVPICK, m_selpick, -1
mn_cplc:
    dw CMD_PLCSYS, m_selsys, CMD_PLCDEF, m_seldef, 0
    dw CMD_PLCPICK, m_selpick, -1
mn_arrange:
    dw CMD_SORTNAME, m_byname, CMD_SORTTYPE, m_bytype
    dw CMD_SORTSIZE, m_bysize, CMD_SORTDATE, m_bydate, -1
mn_go:
    dw CMD_BACK, m_back, CMD_FWD, m_fwd, CMD_UP, m_up, 0
    dw CMD_ADDPLACE, m_addplace3, CMD_WASTEBIN, m_waste, -1
mn_tools:
    dw CMD_DOSPROMPT, m_dos, -1
mn_help:
    dw CMD_ABOUT, m_about, -1

; ---- context menus -------------------------------------------------------------------
ctx_lists  dw cx_bg, cx_file, cx_dir, cx_place
ctx_kinds  db 1,0, 0,0, 0,0, 2,0           ; ctx_kind for each list
cx_bg:
    dw -2, m_view, mn_viewsub
    dw -2, m_arrange, mn_arrange
    dw CMD_REFRESH, m_refresh2, 0
    dw CMD_PASTE, m_paste2, 0
    dw -2, m_new, mn_new, 0
    dw CMD_SPLIT, m_split2, CMD_ADDPLACE, m_addplace2, 0
    dw CMD_PROPS, m_props, -1
mn_viewsub:
    dw CMD_ICONS, m_icons, CMD_DETAILS, m_details, -1
mn_new:
    dw CMD_NEWFOLDER, m_newdir2, CMD_NEWTEXT, m_newtext2, -1
mn_send:
    dw CMD_SENDA, m_senda, CMD_SENDWASTE, m_sendw, -1
cx_file:
    dw CMD_OPEN, m_open2, CMD_NOTEPAD, m_notepad, CMD_ASSOC, m_assoc, 0
    dw -2, m_sendto, mn_send, 0
    dw CMD_CUT, m_cut2, CMD_COPY, m_copy2
    dw CMD_OTHERCOPY, m_othcopy, CMD_OTHERMOVE, m_othmove, 0
    dw CMD_DELETE, m_delete2, CMD_RENAME, m_rename2, 0
    dw CMD_PROPS, m_props, -1
cx_dir:
    dw CMD_OPEN, m_open2, CMD_OPENSPLIT, m_opensplit, CMD_ADDPLACE, m_addplace, 0
    dw -2, m_sendto, mn_send, 0
    dw CMD_CUT, m_cut2, CMD_COPY, m_copy2
    dw CMD_OTHERCOPY, m_othcopy, CMD_OTHERMOVE, m_othmove, 0
    dw CMD_DELETE, m_delete2, CMD_RENAME, m_rename2, 0
    dw CMD_PROPS, m_props, -1
cx_place:
    dw CMD_OPEN, m_open2, CMD_OPENSPLIT, m_opensplit, 0
    dw CMD_ADDPLACE, m_addplace, CMD_REMPLACE, m_remplace, 0
    dw CMD_PROPS, m_props, -1

; command, address of a state byte, value that shows a check mark
check_table:
    dw CMD_ICONS, viewmode, 0
    dw CMD_DETAILS, viewmode, 1
    dw CMD_SPLIT, split, 1
    dw CMD_HIDDEN, showhidden, 1
    dw CMD_SORTNAME, sortmode, 0
    dw CMD_SORTTYPE, sortmode, 1
    dw CMD_SORTSIZE, sortmode, 2
    dw CMD_SORTDATE, sortmode, 3
    dw CMD_SELDEF, selmode, 0
    dw CMD_SELSYS, selmode, 1
    dw CMD_SELPICK, selmode, 2
    dw CMD_DEVDEF, selmode+1, 0
    dw CMD_DEVSYS, selmode+1, 1
    dw CMD_DEVPICK, selmode+1, 2
    dw CMD_PLCDEF, selmode+2, 0
    dw CMD_PLCSYS, selmode+2, 1
    dw CMD_PLCPICK, selmode+2, 2
    dw CMD_PNLDEF, selmode+3, 0
    dw CMD_PNLSYS, selmode+3, 1
    dw CMD_PNLPICK, selmode+3, 2
    dw CMD_FLDDEF, selmode+4, 0
    dw CMD_FLDSYS, selmode+4, 1
    dw CMD_FLDPICK, selmode+4, 2
    dw 0

section .bss
bp_title   resw 1
ctx_kind   resb 1
           resb 1
msg2       resb 18
