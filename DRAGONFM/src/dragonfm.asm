; ===========================================================================
;  DragonFM - a file manager for Windows 3.1
;  16-bit x86 assembly (NASM syntax), linked into an NE executable by
;  build/ne.py.  One code segment, one data segment (DGROUP).
; ===========================================================================
bits 16
cpu 286
[map all dragonfm.map]

%include "defs.inc"

section .text vstart=0
section .data vstart=0 follows=.text align=16
section .bss nobits vfollows=.data valign=16

section .data
    times 16 db 0                     ; instance data - KERNEL owns this
%include "imports.inc"

hinst      dw 0
hprev      dw 0
cmdshow    dw 1
hwnd_main  dw 0
hwnd_side  dw 0
hmenu_bar  dw 0
btn_down   dw -1
btn_hot    db 0
           db 0

s_appname  db "DragonFM",0
s_title    db "DragonFM - ",0
c_main     db "DragonFM",0
c_pane     db "DFMPane",0
c_side     db "DFMSide",0
c_bar      db "DFMBar",0
c_button   db "BUTTON",0
s_ini      db "DRAGONFM.INI",0
k_view     db "View",0
k_split    db "Split",0
k_sort     db "Sort",0
k_hidden   db "Hidden",0
k_left     db "Left",0
k_right    db "Right",0
k_selmode  db "SelColour",0
k_selr     db "SelRed",0
k_selg     db "SelGreen",0
k_selb     db "SelBlue",0
k_devmode  db "DevColour",0
k_devr     db "DevRed",0
k_devg     db "DevGreen",0
k_devb     db "DevBlue",0
k_plcmode  db "PlacesColour",0
k_plcr     db "PlacesRed",0
k_plcg     db "PlacesGreen",0
k_plcb     db "PlacesBlue",0
k_pnlmode  db "PanelColour",0
k_pnlr     db "PanelRed",0
k_pnlg     db "PanelGreen",0
k_pnlb     db "PanelBlue",0
k_fldmode  db "FolderColour",0
k_fldr     db "FolderRed",0
k_fldg     db "FolderGreen",0
k_fldb     db "FolderBlue",0
colour_keys:
    dw k_selmode, k_selr, k_selg, k_selb
    dw k_devmode, k_devr, k_devg, k_devb
    dw k_plcmode, k_plcr, k_plcg, k_plcb
    dw k_pnlmode, k_pnlr, k_pnlg, k_pnlb
    dw k_fldmode, k_fldr, k_fldg, k_fldb
s_commdlg  db "COMMDLG.DLL",0
s_ccname   db "CHOOSECOLOR",0
s_nocommdlg db "COMMDLG.DLL (part of Windows 3.1) could not be loaded, so the colour picker is not available.",0
; colours of the "Custom Colors" boxes (white until the user defines some)
custcols   times 16 dd 00FFFFFFh
s_empty0   db 0
s_open     db "open",0
s_command  db "COMMAND.COM",0
s_notepad  db "NOTEPAD.EXE ",0
s_free     db " free",0
s_total    db "Total ",0
s_items    db " item(s) (",0
s_noselect db "No selection",0
s_sel1     db "Selected 1 item: ",0
s_seln     db "Selected ",0
s_selitems db " items (",0
s_clip     db "   |   Clipboard: ",0
s_clipitems db " item(s)",0
s_filtered db "  [",0
s_rbr      db "]",0
s_noassoc1 db "No program is associated with .",0
s_noassoc2 db " files.",13,10,13,10,"Do you want to choose a program to open them with now?",0
s_noext    db "This file has no extension, so it cannot be associated with a program.",0
s_extensions db "Extensions",0
s_assocfor db "Files with extension:  .",0
s_caret    db " ^.",0
s_cantstart db "Cannot start",0
s_cantrun  db "The file could not be opened.",0
s_freemem  db "Free memory: ",0
s_kbfree   db " KB",0
s_sep      db " > ",0
s_closepar db ")",0

; toolbar: x (0 = anchored to the right edge), glyph, command
toolbar:
    dw 4, G_BACK, CMD_BACK
    dw 32, G_FWD, CMD_FWD
    dw 60, G_UP, CMD_UP
    dw 98, G_COPY, CMD_COPYTO
    dw 126, G_MOVE, CMD_MOVETO
    dw 154, G_DEL, CMD_DELETE
    dw 182, G_NEWDIR, CMD_NEWFOLDER
    dw 220, G_ICONS, CMD_ICONS
    dw 248, G_DETAILS, CMD_DETAILS
    dw 276, G_SPLIT, CMD_SPLIT
    dw 0, G_SEARCH, CMD_FILTER
PATH_X equ 310

; command -> handler
cmd_table:
    dw CMD_OPEN, cmd_open
    dw CMD_OPENSPLIT, cmd_opensplit
    dw CMD_CUT, cmd_cut
    dw CMD_COPY, cmd_copy
    dw CMD_PASTE, cmd_paste
    dw CMD_DELETE, cmd_delete
    dw CMD_RENAME, cmd_rename
    dw CMD_PROPS, cmd_props
    dw CMD_NEWFOLDER, cmd_newfolder
    dw CMD_NEWTEXT, cmd_newtext
    dw CMD_SELALL, cmd_selall
    dw CMD_REFRESH, cmd_refresh
    dw CMD_ICONS, cmd_icons
    dw CMD_DETAILS, cmd_details
    dw CMD_SPLIT, cmd_split
    dw CMD_CLOSESPLIT, close_split
    dw CMD_BACK, cmd_back
    dw CMD_FWD, cmd_fwd
    dw CMD_UP, cmd_up
    dw CMD_EXIT, cmd_exit
    dw CMD_ABOUT, cmd_about
    dw CMD_SORTNAME, cmd_sort
    dw CMD_SORTTYPE, cmd_sort
    dw CMD_SORTSIZE, cmd_sort
    dw CMD_SORTDATE, cmd_sort
    dw CMD_HIDDEN, cmd_hidden
    dw CMD_FILTER, cmd_filter
    dw CMD_COPYTO, cmd_copyto
    dw CMD_MOVETO, cmd_moveto
    dw CMD_OTHERCOPY, cmd_othercopy
    dw CMD_OTHERMOVE, cmd_othermove
    dw CMD_SENDA, cmd_senda
    dw CMD_SENDWASTE, cmd_sendwaste
    dw CMD_DOSPROMPT, cmd_dosprompt
    dw CMD_WASTEBIN, cmd_wastebin
    dw CMD_NOTEPAD, cmd_notepad
    dw CMD_SWITCHPANE, cmd_switchpane
    dw CMD_ADDPLACE, cmd_addplace
    dw CMD_REMPLACE, cmd_remplace
    dw CMD_ASSOC, cmd_assoc
    dw CMD_SELDEF, cmd_colour
    dw CMD_SELSYS, cmd_colour
    dw CMD_SELPICK, cmd_colour
    dw CMD_DEVDEF, cmd_colour
    dw CMD_DEVSYS, cmd_colour
    dw CMD_DEVPICK, cmd_colour
    dw CMD_PLCDEF, cmd_colour
    dw CMD_PLCSYS, cmd_colour
    dw CMD_PLCPICK, cmd_colour
    dw CMD_PNLDEF, cmd_colour
    dw CMD_PNLSYS, cmd_colour
    dw CMD_PNLPICK, cmd_colour
    dw CMD_FLDDEF, cmd_colour
    dw CMD_FLDSYS, cmd_colour
    dw CMD_FLDPICK, cmd_colour
    dw CMD_RESETSYS, cmd_resetsys
    dw CMD_RESETDEF, cmd_resetdef
    dw 0

section .bss
msg        resb 18
pstruct    resb 32
cl_w       resw 1
cl_h       resw 1
box_side   resw 4
box_p0     resw 4
box_p1     resw 4
btn_x      resw NBTN
btn_hwnd   resw NBTN
crumb_n    resw 1
crumb_x1   resw 12
crumb_x2   resw 12
crumb_len  resw 12
cr_x       resw 1
cr_bold    resw 1
cr_seg     resb 16
wc         resb 26
titlebuf   resb PATHLEN+16
statbuf    resb 120
inibuf     resb 8
mmx        resw 1
mmy        resw 1
free_kb    resw 4
cmdline    resb PATHLEN

; ===========================================================================
section .text
start:
    apicall InitTask
    or ax, ax
    jz .fail
    mov [hinst], di
    mov [hprev], si
    mov [cmdshow], dx
    ; command line (ES:BX) -> start folder
    mov di, cmdline
    mov cx, PATHLEN-1
.cl: mov al, [es:bx]
    cmp al, ' '
    jbe .cle
    mov [di], al
    inc di
    inc bx
    loop .cl
.cle:
    mov byte [di], 0
    invoke WaitEvent, 0
    invoke InitApp, word [hinst]
    or ax, ax
    jz .fail
    invoke SetErrorMode, 1
    call app_init
    jc .fail
.loop:
    invoke GetMessage, ds, msg, 0, 0, 0
    or ax, ax
    jz .quit
    invoke TranslateMessage, ds, msg
    invoke DispatchMessage, ds, msg
    jmp .loop
.quit:
    call app_done
    mov ax, [msg+2+2]             ; wParam of WM_QUIT
    mov ah, 4Ch
    int 21h
.fail:
    mov ax, 4C01h
    int 21h

; ---------------------------------------------------------------------------
app_init:
    call gfx_init
    ; Windows drive letter
    invoke GetWindowsDirectory, ds, tmppath, PATHLEN
    mov al, [tmppath]
    call upcase_al
    mov [windrive], al
    cmp word [hprev], 0
    jne .classes_done
    ; ---- window classes
    mov word [wc], 0
    mov word [wc+2], MainProc
    mov [wc+4], cs
    mov word [wc+6], 0
    mov word [wc+8], 0
    mov ax, [hinst]
    mov [wc+10], ax
    invoke LoadIcon, word [hinst], 0, 1
    mov [wc+12], ax
    invoke LoadCursor, 0, 0, IDC_ARROW
    mov [wc+14], ax
    mov word [wc+16], COLOR_BTNFACE+1
    mov word [wc+18], 0
    mov word [wc+20], 0
    mov word [wc+22], c_main
    mov [wc+24], ds
    invoke RegisterClass, ds, wc
    or ax, ax
    jz .err
    ; pane
    mov word [wc], CS_DBLCLKS
    mov word [wc+2], PaneProc
    mov word [wc+12], 0
    invoke GetStockObject, 0      ; WHITE_BRUSH
    mov [wc+16], ax
    mov word [wc+22], c_pane
    invoke RegisterClass, ds, wc
    ; side panel
    mov word [wc], 0
    mov word [wc+2], SideProc
    mov word [wc+22], c_side
    invoke RegisterClass, ds, wc
    ; progress bar
    mov word [wc+2], BarProc
    mov word [wc+22], c_bar
    invoke RegisterClass, ds, wc
.classes_done:
    call load_settings
    call side_build
    ; ---- windows
    call build_menubar
    mov [hmenu_bar], ax
    invoke CreateWindow, ds, c_main, ds, s_appname, WS_OVERLAPPEDWINDOW_HI | WS_CLIPCHILDREN_HI, 0, \
           8000h, 0, 760, 540, 0, word [hmenu_bar], word [hinst], 0, 0
    or ax, ax
    jz .err
    mov [hwnd_main], ax
    call make_buttons
    invoke CreateWindow, ds, c_side, 0, 0, WS_CHILD_HI | WS_VISIBLE_HI, 0, \
           0, 0, 10, 10, word [hwnd_main], 0, word [hinst], 0, 0
    mov [hwnd_side], ax
    mov si, panes
    call pane_init
    invoke CreateWindow, ds, c_pane, 0, 0, WS_CHILD_HI | WS_VISIBLE_HI | WS_VSCROLL_HI, 0, \
           0, 0, 10, 10, word [hwnd_main], 0, word [hinst], ds, panes
    mov si, panes+PN_SIZE
    call pane_init
    invoke CreateWindow, ds, c_pane, 0, 0, WS_CHILD_HI | WS_VSCROLL_HI, 0, \
           0, 0, 10, 10, word [hwnd_main], 0, word [hinst], ds, panes+PN_SIZE
    call mouse_init
    ; ---- start folders
    mov si, panes
    call start_folder
    mov si, panes+PN_SIZE
    call start_folder
    cmp byte [split], 0
    je .ns
    invoke ShowWindow, word [panes+PN_SIZE+PN_HWND], SW_SHOW
.ns:
    invoke ShowWindow, word [hwnd_main], word [cmdshow]
    invoke UpdateWindow, word [hwnd_main]
    mov word [active], 0
    invoke SetFocus, word [panes+PN_HWND]
    call chrome_refresh
    clc
    ret
.err:
    stc
    ret

; start_folder: SI = pane. Path from the command line / settings / root
start_folder:
    push di
    lea di, [si+PN_PATH]
    mov al, [windrive]
    mov [di], al
    mov word [di+1], '\' * 256 + ':'
    mov byte [di+3], 0
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath
    call strcpy
    pop si
    mov di, tmppath
    cmp si, panes
    jne .r1
    cmp byte [cmdline], 0
    je .l0
    mov di, cmdline
    jmp .go
.l0: cmp byte [left_path], 0
    je .go
    mov di, left_path
    jmp .go
.r1: cmp byte [right_path], 0
    je .go
    mov di, right_path
.go:
    mov ax, 1
    call pane_goto
    pop di
    ret

app_done:
    mov si, panes
    call pane_free
    mov si, panes+PN_SIZE
    call pane_free
    call clip_free
    cmp word [h_commdlg], 0
    je .nocd
    invoke FreeLibrary, word [h_commdlg]
.nocd:
    call gfx_done
    ret

; ---------------------------------------------------------------------------
; settings (DRAGONFM.INI in the Windows directory)
; ---------------------------------------------------------------------------
load_settings:
    invoke GetPrivateProfileInt, ds, s_appname, ds, k_view, 0, ds, s_ini
    and al, 1
    mov [viewmode], al
    invoke GetPrivateProfileInt, ds, s_appname, ds, k_split, 0, ds, s_ini
    and al, 1
    mov [split], al
    invoke GetPrivateProfileInt, ds, s_appname, ds, k_sort, 0, ds, s_ini
    and al, 3
    mov [sortmode], al
    invoke GetPrivateProfileInt, ds, s_appname, ds, k_hidden, 0, ds, s_ini
    and al, 1
    mov [showhidden], al
    ; colours: selected files, devices, places
    push si
    push di
    xor bx, bx
.cl: push bx
    mov si, bx
    shl si, 3
    add si, colour_keys                ; mode, red, green, blue key names
    invoke GetPrivateProfileInt, ds, s_appname, ds, word [si], 0, ds, s_ini
    pop bx
    push bx
    cmp ax, 2
    jbe .cm
    xor ax, ax
.cm: mov [selmode+bx], al
    shl bx, 2
    mov di, bx
    add di, selrgb
    invoke GetPrivateProfileInt, ds, s_appname, ds, word [si+2], 192, ds, s_ini
    mov [di], al
    invoke GetPrivateProfileInt, ds, s_appname, ds, word [si+4], 220, ds, s_ini
    mov [di+1], al
    invoke GetPrivateProfileInt, ds, s_appname, ds, word [si+6], 192, ds, s_ini
    mov [di+2], al
    mov byte [di+3], 0
    pop bx
    inc bx
    cmp bx, NTARGETS
    jb .cl
    pop di
    pop si
    call apply_all_colours
    invoke GetPrivateProfileString, ds, s_appname, ds, k_left, ds, s_empty0, ds, left_path, PATHLEN, ds, s_ini
    invoke GetPrivateProfileString, ds, s_appname, ds, k_right, ds, s_empty0, ds, right_path, PATHLEN, ds, s_ini
    ret

save_settings:
    mov al, [viewmode]
    mov bx, k_view
    call save_num
    mov al, [split]
    mov bx, k_split
    call save_num
    mov al, [sortmode]
    mov bx, k_sort
    call save_num
    mov al, [showhidden]
    mov bx, k_hidden
    call save_num
    push si
    push di
    xor si, si
.sc: mov di, si
    shl di, 3
    add di, colour_keys
    mov al, [selmode+si]
    mov bx, [di]
    call save_num
    mov bx, si
    shl bx, 2
    push bx
    mov al, [selrgb+bx]
    mov bx, [di+2]
    call save_byte
    pop bx
    push bx
    mov al, [selrgb+bx+1]
    mov bx, [di+4]
    call save_byte
    pop bx
    mov al, [selrgb+bx+2]
    mov bx, [di+6]
    call save_byte
    inc si
    cmp si, NTARGETS
    jb .sc
    pop di
    pop si
    invoke WritePrivateProfileString, ds, s_appname, ds, k_left, ds, panes+PN_PATH, ds, s_ini
    invoke WritePrivateProfileString, ds, s_appname, ds, k_right, ds, panes+PN_SIZE+PN_PATH, ds, s_ini
    ret

save_byte:                         ; AL = value 0..255, BX = key
    push di
    push bx
    xor ah, ah
    mov di, inibuf
    call utoa16
    pop bx
    pop di
    invoke WritePrivateProfileString, ds, s_appname, ds, bx, ds, inibuf, ds, s_ini
    ret

save_num:                          ; AL = value 0..9, BX = key
    add al, '0'
    mov [inibuf], al
    mov byte [inibuf+1], 0
    invoke WritePrivateProfileString, ds, s_appname, ds, bx, ds, inibuf, ds, s_ini
    ret

; ---------------------------------------------------------------------------
; main window
; ---------------------------------------------------------------------------
MainProc:
    CBPROLOG 0
    mov ax, P_MSG
    cmp ax, WM_PAINT
    je .paint
    cmp ax, WM_SIZE
    je .size
    cmp ax, WM_COMMAND
    je .command
    cmp ax, WM_LBUTTONDOWN
    je .crumbs
    cmp ax, WM_DRAWITEM
    je .drawitem
    cmp ax, WM_QUERYNEWPALETTE
    je .palette
    cmp ax, WM_PALETTECHANGED
    je .palchanged
    cmp ax, WM_INITMENUPOPUP
    je .initmenu
    cmp ax, 0015h                  ; WM_SYSCOLORCHANGE
    je .syscolor
    cmp ax, WM_SETFOCUS
    je .setfocus
    cmp ax, WM_GETMINMAXINFO
    je .minmax
    cmp ax, WM_DESTROY
    je .destroy
.def:
    invoke DefWindowProc, P_HWND, P_MSG, P_WPARAM, P_LPHI, P_LPLO
    jmp .ret
.zero:
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG

.paint:
    invoke BeginPaint, P_HWND, ds, pstruct
    mov [g_hdc], ax
    call paint_chrome
    invoke EndPaint, P_HWND, ds, pstruct
    jmp .zero
.size:
    mov ax, P_LPLO
    mov [cl_w], ax
    mov ax, P_LPHI
    mov [cl_h], ax
    call layout
    jmp .zero
.command:
    cmp P_LPLO, 0                  ; 0 = menu, else a toolbar button
    je .cmdrun
    cmp P_LPHI, 0                  ; BN_CLICKED only
    jne .zero
.cmdrun:
    mov ax, P_WPARAM
    call do_command
    cmp P_LPLO, 0
    je .zero
    ; give the keyboard back to the file pane after a toolbar click
    call act_pane
    invoke SetFocus, word [si+PN_HWND]
    jmp .zero
.drawitem:
    les bx, [bp+6]
    call draw_tool_button
    mov ax, 1
    xor dx, dx
    jmp .ret
.palchanged:
    mov ax, P_WPARAM
    cmp ax, P_HWND
    je .zero
.palette:
    cmp word [hpal], 0
    je .zero
    call repaint_all
    mov ax, 1
    xor dx, dx
    jmp .ret
.syscolor:
    call apply_all_colours
    call repaint_panes
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    jmp .def
.initmenu:
    mov ax, P_WPARAM
    call menu_state
    jmp .zero
.setfocus:
    call act_pane
    invoke SetFocus, word [si+PN_HWND]
    jmp .zero
.minmax:
    les bx, [bp+6]
    mov word [es:bx+12], 540
    mov word [es:bx+14], 340
    jmp .zero
.destroy:
    call save_settings
    invoke PostQuitMessage, 0
    jmp .zero

.crumbs:
    mov ax, P_LPLO
    mov bx, P_LPHI
    call crumb_click
    jmp .zero

; draw_tool_button: ES:BX = DRAWITEMSTRUCT of a toolbar button
draw_tool_button:
    push si
    push di
    mov ax, [es:bx+12]
    mov [g_hdc], ax
    mov cx, [es:bx+8]              ; itemState
    mov dx, [es:bx+2]              ; CtlID = command
    push cx
    mov ax, dx
    call btn_index                 ; DI = index
    pop cx
    cmp di, -1
    je .r
    mov byte [g_dis], 0
    test cl, ODS_DISABLED
    jz .e
    mov byte [g_dis], 1
.e: mov byte [btn_dn], 0
    test cl, ODS_SELECTED
    jz .tog
    mov byte [btn_dn], 1
.tog:
    call btn_toggled
    jnc .nt
    mov byte [btn_dn], 1
.nt:
    call realize
    xor ax, ax
    xor bx, bx
    call button_face
    mov ax, di
    mov cx, 6
    mul cx
    mov bx, ax
    mov si, [toolbar+bx+2]
    mov al, [btn_dn]
    xor ah, ah
    mov bx, ax
    add ax, 6
    add bx, 5
    mov cl, 0
    call shape_at
    mov byte [g_dis], 0
.r: pop di
    pop si
    ret

; btn_index: AX = command -> DI = toolbar index or -1
btn_index:
    xor di, di
    mov bx, toolbar
.l: cmp ax, [bx+4]
    je .f
    add bx, 6
    inc di
    cmp di, NBTN
    jb .l
    mov di, -1
.f: ret

; btn_toggled: DI = index -> CF=1 if the button shows as pushed in
btn_toggled:
    cmp di, 7
    jne .a
    cmp byte [viewmode], 0
    je .y
    jmp .n
.a: cmp di, 8
    jne .b
    cmp byte [viewmode], 1
    je .y
    jmp .n
.b: cmp di, 9
    jne .n
    cmp byte [split], 0
    jne .y
.n: clc
    ret
.y: stc
    ret

; make_buttons: one owner-drawn BUTTON per toolbar entry
make_buttons:
    push si
    push di
    xor di, di
    mov si, toolbar
.l: invoke CreateWindow, ds, c_button, 0, 0, WS_CHILD_HI | WS_VISIBLE_HI, BS_OWNERDRAW, \
           word [si], 4, BTN_W, BTN_H, word [hwnd_main], word [si+4], word [hinst], 0, 0
    mov [btn_hwnd+di], ax
    add si, 6
    add di, 2
    cmp di, NBTN*2
    jb .l
    pop di
    pop si
    ret

; update_buttons: enable Back/Forward, redraw toggles
update_buttons:
    push di
    xor di, di
.l: mov ax, di
    call btn_enabled
    mov ax, 1
    jnc .en
    xor ax, ax
.en: mov bx, di
    shl bx, 1
    push bx
    invoke EnableWindow, word [btn_hwnd+bx], ax
    pop bx
    invoke InvalidateRect, word [btn_hwnd+bx], 0, 0, 0
    inc di
    cmp di, NBTN
    jb .l
    pop di
    ret

; repaint_all: after a palette change
repaint_all:
    invoke InvalidateRect, word [hwnd_main], 0, 0, 1
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    call repaint_panes
    jmp update_buttons

; btn_enabled: AX = button -> CF=1 when it is disabled (back/forward)
btn_enabled:
    push si
    push ax
    call act_pane
    pop ax
    cmp ax, 0
    jne .f
    cmp word [si+PN_HPOS], 0
    je .dis
    jmp .en
.f: cmp ax, 1
    jne .en
    mov bx, [si+PN_HPOS]
    inc bx
    cmp bx, [si+PN_HCNT]
    jae .dis
.en: pop si
    clc
    ret
.dis:
    pop si
    stc
    ret

; ---------------------------------------------------------------------------
; layout: positions the side panel and panes
; ---------------------------------------------------------------------------
layout:
    push si
    push di
    ; toolbar button positions
    xor bx, bx
    mov si, toolbar
.b: mov ax, [si]
    or ax, ax
    jnz .bx
    mov ax, [cl_w]
    sub ax, BTN_W+4
.bx: mov [btn_x+bx], ax
    push bx
    invoke MoveWindow, word [btn_hwnd+bx], ax, 4, BTN_W, BTN_H, 1
    pop bx
    add si, 6
    add bx, 2
    cmp bx, NBTN*2
    jb .b
    ; content area
    mov ax, TB_H+2
    mov [mmy], ax                  ; top
    mov ax, [cl_h]
    sub ax, STATUS_H+2             ; bottom (exclusive)
    cmp ax, [mmy]
    jg .h
    mov ax, [mmy]
    inc ax
.h: mov [mmx], ax
    ; side box
    mov word [box_side], 2
    mov ax, [mmy]
    mov [box_side+2], ax
    mov word [box_side+4], 2+SIDE_W-1
    mov ax, [mmx]
    dec ax
    mov [box_side+6], ax
    mov di, box_side
    mov ax, [hwnd_side]
    call place_child
    ; panes
    mov ax, 2+SIDE_W+3
    mov [box_p0], ax
    mov ax, [mmy]
    mov [box_p0+2], ax
    mov [box_p1+2], ax
    mov ax, [mmx]
    dec ax
    mov [box_p0+6], ax
    mov [box_p1+6], ax
    mov ax, [cl_w]
    sub ax, 3
    mov [box_p0+4], ax
    cmp byte [split], 0
    je .one
    ; two panes side by side
    mov cx, ax
    sub cx, [box_p0]
    sub cx, 3
    shr cx, 1                       ; width of each
    mov ax, [box_p0]
    add ax, cx
    mov [box_p0+4], ax
    add ax, 4
    mov [box_p1], ax
    mov ax, [cl_w]
    sub ax, 3
    mov [box_p1+4], ax
    mov di, box_p1
    mov ax, [panes+PN_SIZE+PN_HWND]
    call place_child
.one:
    mov di, box_p0
    mov ax, [panes+PN_HWND]
    call place_child
    invoke InvalidateRect, word [hwnd_main], 0, 0, 1
    pop di
    pop si
    ret

; place_child: AX = hwnd, DI = box (x1,y1,x2,y2 inclusive, bevel drawn
;              around - the child goes 2 pixels inside)
place_child:
    mov cx, [di+4]
    sub cx, [di]
    sub cx, 3
    jns .w
    xor cx, cx
.w: mov dx, [di+6]
    sub dx, [di+2]
    sub dx, 3
    jns .h
    xor dx, dx
.h: mov bx, [di]
    add bx, 2
    mov si, [di+2]
    add si, 2
    invoke MoveWindow, ax, bx, si, cx, dx, 1
    ret

; ---------------------------------------------------------------------------
; chrome painting: toolbar, path bar, frames, status bar
; ---------------------------------------------------------------------------
paint_chrome:
    push si
    push di
    invoke SelectObject, word [g_hdc], word [hfont]
    ; toolbar background
    FILL 0, 0, [cl_w], TB_H-2, C_GREY
    FILL 0, TB_H-2, [cl_w], TB_H-1, C_DGREY
    FILL 0, TB_H-1, [cl_w], TB_H, C_WHITE
    ; group separators
    mov ax, 91
    call vsep
    mov ax, 213
    call vsep
    mov ax, 305
    call vsep
    ; path bar
    call paint_pathbar
    ; frames around the side panel and panes
    mov si, box_side
    call frame_box
    mov si, box_p0
    call frame_box
    cmp byte [split], 0
    je .nf
    mov si, box_p1
    call frame_box
.nf:
    call paint_status
    pop di
    pop si
    ret

; vsep: AX = x - etched vertical separator in the toolbar
vsep:
    push ax
    mov byte [fillcol], C_DGREY
    mov bx, 5
    mov cx, ax
    inc cx
    mov dx, TB_H-6
    call fill
    pop ax
    inc ax
    mov byte [fillcol], C_WHITE
    mov bx, 5
    mov cx, ax
    inc cx
    mov dx, TB_H-6
    jmp fill

; frame_box: SI = box -> sunken frame
frame_box:
    mov ax, [si]
    mov bx, [si+2]
    mov cx, [si+4]
    mov dx, [si+6]
    jmp sunken_box

paint_pathbar:
    mov ax, PATH_X
    mov bx, 5
    mov cx, [cl_w]
    sub cx, BTN_W+10
    mov dx, 4+BTN_H-1
    call sunken_box
    mov byte [fillcol], C_WHITE
    mov ax, PATH_X+2
    mov bx, 7
    mov cx, [cl_w]
    sub cx, BTN_W+11
    mov dx, 4+BTN_H-2
    call fill
    ; drive glyph
    mov si, G_HDD
    mov ax, PATH_X+5
    mov bx, 9
    mov cl, 0
    call shape_at
    ; breadcrumbs of the active pane's path
    call act_pane
    lea si, [si+PN_PATH]
    mov word [crumb_n], 0
    mov word [cr_x], PATH_X+26
    mov al, C_NAVY
    call set_text
    ; "C:"
    mov ax, [si]
    mov [cr_seg], ax
    mov byte [cr_seg+2], 0
    mov ax, 3
    cmp byte [si+3], 0
    jne .nl
    mov word [cr_bold], 1
    jmp .d1
.nl: mov word [cr_bold], 0
.d1: cmp word [cr_bold], 0
    je .d2
    push ax
    mov al, C_BLACK
    call set_text
    pop ax
.d2: call crumb_seg
    add si, 3
.next:
    cmp byte [si], 0
    je .done
    ; separator
    mov al, C_BLACK
    call set_text
    push si
    mov si, s_sep
    call crumb_text
    pop si
    ; component
    mov di, cr_seg
    mov cx, 13
.c: mov al, [si]
    or al, al
    jz .ce
    cmp al, '\'
    je .ce
    mov [di], al
    inc di
    inc si
    loop .c
.ce: mov byte [di], 0
    mov word [cr_bold], 0
    cmp byte [si], 0
    jne .nb
    mov word [cr_bold], 1
.nb:
    call act_pane_path
    mov ax, si
    sub ax, bx                     ; prefix length
    mov dl, C_NAVY
    cmp word [cr_bold], 0
    je .col
    mov dl, C_BLACK
.col:
    push ax
    mov al, dl
    call set_text
    pop ax
    push si
    call crumb_seg
    pop si
    cmp byte [si], '\'
    jne .done
    inc si
    jmp .next
.done:
    ret

; act_pane_path: BX = address of the active pane's path
act_pane_path:
    push si
    call act_pane
    lea bx, [si+PN_PATH]
    pop si
    ret

; crumb_seg: cr_seg = text, AX = prefix length -> draws + records hit range
crumb_seg:
    push si
    mov bx, [crumb_n]
    cmp bx, 12
    jae .nr
    shl bx, 1
    mov [crumb_len+bx], ax
    mov ax, [cr_x]
    mov [crumb_x1+bx], ax
.nr:
    cmp word [cr_bold], 0
    je .f
    invoke SelectObject, word [g_hdc], word [hfontb]
.f: mov si, cr_seg
    call crumb_text
    invoke SelectObject, word [g_hdc], word [hfont]
    mov bx, [crumb_n]
    cmp bx, 12
    jae .r
    shl bx, 1
    mov ax, [cr_x]
    mov [crumb_x2+bx], ax
    inc word [crumb_n]
.r: pop si
    ret

; crumb_text: SI = text drawn at cr_x (advances cr_x)
crumb_text:
    call text_width
    push ax
    mov ax, [cr_x]
    mov cx, ax
    add cx, 400
    mov bx, 7
    mov dx, 4+BTN_H-2
    mov word [dt_fmt], DT_TEXT
    ; clip to the path bar
    mov di, [cl_w]
    sub di, BTN_W+12
    cmp cx, di
    jbe .ok
    mov cx, di
.ok: call draw_text
    pop ax
    add [cr_x], ax
    ret

; crumb_click: AX = x, BX = y -> opens the clicked path prefix
crumb_click:
    cmp bx, 5
    jb .r
    cmp bx, 4+BTN_H
    jae .r
    xor cx, cx
.l: cmp cx, [crumb_n]
    jae .r
    mov si, cx
    shl si, 1
    cmp ax, [crumb_x1+si]
    jb .n
    cmp ax, [crumb_x2+si]
    jae .n
    ; open the prefix
    mov cx, [crumb_len+si]
    push cx
    call act_pane
    pop cx
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath2
    inc cx
    call strcpy_n
    pop si
    mov di, tmppath2
    call streq_path
    je .r
    mov ax, 1
    call pane_goto
    ret
.n: inc cx
    jmp .l
.r: ret

; streq_path: DI = path, SI = pane -> ZF=1 if equal to the pane's path
streq_path:
    push si
    lea si, [si+PN_PATH]
    call streq
    pop si
    ret

; ---------------------------------------------------------------------------
paint_status:
    push si
    push di
    mov ax, [cl_h]
    sub ax, STATUS_H
    mov [mmy], ax
    FILL 0, [mmy], [cl_w], [cl_h], C_GREY
    call act_pane
    call sel_stats
    ; left: selection
    mov di, statbuf
    mov ax, [sel_count]
    or ax, ax
    jnz .s1
    push si
    mov si, s_noselect
    call strcpy
    pop si
    jmp .s9
.s1: cmp ax, 1
    jne .sn
    push si
    mov si, s_sel1
    call strcpy
    pop si
    mov ax, [sel_first]
    call ent_name
    push si
    mov si, namebuf
    call strcpy
    pop si
    mov ax, [sel_first]
    call ent
    test byte [es:bx+E_ATTR], A_DIR
    jnz .s9
    jmp .ssize
.sn: push si
    mov si, s_seln
    call strcpy
    pop si
    mov ax, [sel_count]
    call utoa16
    push si
    mov si, s_selitems
    call strcpy
    pop si
    jmp .ssz2
.ssize:
    mov byte [di], ' '
    mov byte [di+1], '('
    add di, 2
.ssz2:
    mov ax, [sel_bytes]
    mov dx, [sel_bytes+2]
    call fmt_size
    push si
    mov si, s_closepar
    call strcpy
    pop si
.s9:
    cmp byte [clip_op], 0
    je .s10
    push si
    mov si, s_clip
    call strcpy
    pop si
    mov ax, [clip_count]
    call utoa16
    push si
    mov si, s_clipitems
    call strcpy
    pop si
.s10:
    mov ax, 2
    mov cx, [cl_w]
    sub cx, 2+210+140+6
    call status_box
    ; middle: totals
    mov di, statbuf
    push si
    mov si, s_total
    call strcpy
    pop si
    mov ax, [si+PN_COUNT]
    call utoa16
    push si
    mov si, s_items
    call strcpy
    pop si
    mov ax, [all_bytes]
    mov dx, [all_bytes+2]
    call fmt_size
    push si
    mov si, s_closepar
    call strcpy
    pop si
    ; filter in use?
    cmp word [si+PN_FILTER], '*' + '.' * 256
    jne .flt
    cmp word [si+PN_FILTER+2], '*'
    je .nflt
.flt:
    push si
    lea bx, [si+PN_FILTER]
    mov si, s_filtered
    call strcpy
    mov si, bx
    call strcpy
    mov si, s_rbr
    call strcpy
    pop si
.nflt:
    mov ax, [cl_w]
    sub ax, 210+140+4
    mov cx, ax
    add cx, 210
    call status_box
    ; right: free space
    mov di, statbuf
    mov al, [si+PN_PATH]
    mov [di], al
    mov byte [di+1], ':'
    mov byte [di+2], ' '
    add di, 3
    call pane_index
    mov bx, ax
    shl bx, 2
    mov ax, [free_kb+bx]
    mov dx, [free_kb+bx+2]
    cmp ax, 0FFFFh
    jne .fk
    cmp dx, 0FFFFh
    je .nofree
.fk: ; KB -> bytes for fmt_size: multiply by 1024
    mov cx, 10
.mk: shl ax, 1
    rcl dx, 1
    loop .mk
    call fmt_size
    push si
    mov si, s_free
    call strcpy
    pop si
.nofree:
    mov ax, [cl_w]
    sub ax, 140+2
    mov cx, [cl_w]
    sub cx, 2
    call status_box
    pop di
    pop si
    ret

; status_box: AX = x1, CX = x2 ; statbuf = text
status_box:
    push si
    push ax
    push cx
    mov bx, [cl_h]
    sub bx, STATUS_H-3
    mov dx, [cl_h]
    sub dx, 3
    mov byte [col_tl], C_DGREY
    mov byte [col_br], C_WHITE
    call bevel
    mov al, C_BLACK
    call set_text
    mov word [dt_fmt], DT_TEXT
    pop cx
    pop ax
    add ax, 5
    sub cx, 3
    mov bx, [cl_h]
    sub bx, STATUS_H-4
    mov dx, [cl_h]
    sub dx, 4
    mov si, statbuf
    call draw_text
    pop si
    ret

; chrome_refresh: title, toolbar, path bar, status bar, side panel
chrome_refresh:
    push si
    push di
    mov di, titlebuf
    mov si, s_title
    call strcpy
    call act_pane
    lea si, [si+PN_PATH]
    call strcpy
    invoke SetWindowText, word [hwnd_main], ds, titlebuf
    ; toolbar + status (children are clipped)
    invoke InvalidateRect, word [hwnd_main], 0, 0, 0
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    call update_buttons
    pop di
    pop si
    ret

; update_free: SI = pane -> free_kb[pane] (0FFFFFFFFh when unknown)
update_free:
    push si
    push di
    call pane_index
    mov di, ax
    shl di, 2
    mov word [free_kb+di], 0FFFFh
    mov word [free_kb+di+2], 0FFFFh
    mov dl, [si+PN_PATH]
    sub dl, 'A'-1
    mov ah, 36h
    int 21h
    cmp ax, 0FFFFh
    je .r
    ; KB = AX * CX * BX / 1024
    mul cx                          ; DX:AX = bytes per cluster (fits in AX)
    mov cx, ax
    mov ax, bx
    mul cx                          ; DX:AX = free bytes
    call shr10
    mov [free_kb+di], ax
    mov [free_kb+di+2], dx
.r: pop di
    pop si
    ret

; ---------------------------------------------------------------------------
; commands
; ---------------------------------------------------------------------------
do_command:
    push si
    push di
    mov [cur_cmd], ax
    mov bx, cmd_table
.l: cmp word [bx], 0
    je .r
    cmp ax, [bx]
    je .f
    add bx, 4
    jmp .l
.f: call act_pane
    call [bx+2]
.r: pop di
    pop si
    ret

; sel_target: SI = pane -> AX = focused entry if selected, else first
;             selected one, else -1
sel_target:
    call sel_stats
    mov ax, [si+PN_FOCUS]
    cmp ax, [si+PN_COUNT]
    jae .first
    call ent
    cmp byte [es:bx+E_SEL], 0
    jne .r
.first:
    mov ax, [sel_first]
.r: ret

; target_folder: -> tmppath2 = folder for Open / Open in Split View
;                CF=1 if the target is a file (AX = index) or nothing
target_folder:
    cmp byte [ctx_kind], 2
    jne .sel
    push si
    mov si, ctx_path
    mov di, tmppath2
    call strcpy
    pop si
    clc
    ret
.sel:
    call sel_target
    cmp ax, -1
    je .none
    push ax
    call ent
    test byte [es:bx+E_ATTR], A_DIR
    pop ax
    jz .file
    mov di, tmppath2
    call ent_fullpath
    clc
    ret
.file:
    stc
    ret
.none:
    mov ax, -1
    stc
    ret

cmd_open:
    cmp byte [ctx_kind], 1
    je .r
    call target_folder
    jnc .folder
    cmp ax, -1
    je .r
    ; a file - let Windows open it with its associated program
    mov [open_idx], ax
    mov di, tmppath2
    call ent_fullpath
    ; programs run directly; other files need an association
    mov ax, [open_idx]
    call ent
    cmp byte [es:bx+E_KIND], K_EXE
    je .run
    mov ax, [open_idx]
    call ext_of_index
    jc .run
    call has_assoc
    jc .noassoc
    call open_by_ini
    jnc .r
.run:
    call shell_open
    cmp ax, 32
    ja .r
    cmp ax, 31
    jne .fail
    ; no association: offer to make one (like File Manager's Associate)
    mov ax, [open_idx]
    call ext_of_index
    jc .fail
.noassoc:
    call assoc_question
    cmp ax, IDYES
    jne .r
    call assoc_dialog
    jc .r
    call open_by_ini
    jnc .r
    call shell_open
    cmp ax, 32
    ja .r
.fail:
    push si
    mov si, s_cantrun
    mov ax, MB_OK | MB_ICONEXCLAMATION
    call msgbox
    pop si
.r: ret
.folder:
    push si
    mov si, tmppath2
    call goto_place
    pop si
    ret

; shell_open: opens tmppath2 (in pane SI's folder) -> AX = ShellExecute result
shell_open:
    lea ax, [si+PN_PATH]
    invoke ShellExecute, word [hwnd_main], ds, s_open, ds, tmppath2, 0, 0, ds, ax, SW_SHOWNORMAL
    ret

; ext_of_index: AX = entry -> assoc_ext = its extension ; CF=1 if none
ext_of_index:
    push si
    push di
    call ent_name
    mov si, namebuf
.f: lodsb
    or al, al
    jz .none
    cmp al, '.'
    jne .f
    cmp byte [si], 0
    je .none
    mov di, assoc_ext
    mov cx, 4
    call strcpy_n
    pop di
    pop si
    clc
    ret
.none:
    pop di
    pop si
    stc
    ret

; open_by_ini: runs the WIN.INI [Extensions] command for assoc_ext with
;              tmppath2, as File Manager does ("prog.exe ^.txt" ->
;              "prog.exe C:\DIR\FILE.TXT"). CF=1 if there is no entry or
;              the program could not be started
open_by_ini:
    push si
    push di
    invoke GetProfileString, ds, s_extensions, ds, assoc_ext, ds, s_empty0, ds, cmdbuf, 120
    or ax, ax
    jz .no
    ; cut at '^' (or use the whole entry) and append the file
    mov di, cmdbuf
.c: mov al, [di]
    or al, al
    jz .end
    cmp al, '^'
    je .end
    inc di
    jmp .c
.end:
    mov byte [di], 0
.tr: cmp di, cmdbuf
    je .no
    cmp byte [di-1], ' '
    jne .sp
    dec di
    mov byte [di], 0
    jmp .tr
.sp: mov byte [di], ' '
    inc di
    mov si, tmppath2
    call strcpy
    invoke WinExec, ds, cmdbuf, SW_SHOWNORMAL
    cmp ax, 32
    jb .err
    pop di
    pop si
    clc
    ret
.err:
    push ax
    mov si, s_cantstart
    mov di, cmdbuf
    pop ax
    xor bx, bx
    call error_box
    pop di
    pop si
    clc                         ; reported already
    ret
.no:
    pop di
    pop si
    stc
    ret

; has_assoc: assoc_ext -> CF=1 when neither WIN.INI [Extensions] nor the
;            registration database (REG.DAT) knows the extension
has_assoc:
    invoke GetProfileString, ds, s_extensions, ds, assoc_ext, ds, s_empty0, ds, cellbuf, 32
    or ax, ax
    jnz .yes
    mov byte [keyext], '.'
    push si
    push di
    mov si, assoc_ext
    mov di, keyext+1
    call strcpy
    pop di
    pop si
    mov word [reglen], 32
    mov word [reglen+2], 0
    invoke RegQueryValue, 0, 1, ds, keyext, ds, cellbuf, ds, reglen
    or ax, ax
    jnz .no
    cmp byte [cellbuf], 0
    je .no
.yes: clc
    ret
.no: stc
    ret

; assoc_question: "No program is associated with .EXT files..." -> AX
assoc_question:
    push si
    push di
    mov di, msgbuf
    mov si, s_noassoc1
    call strcpy
    mov si, assoc_ext
    call strcpy
    mov si, s_noassoc2
    call strcpy
    mov si, msgbuf
    mov ax, MB_YESNO | MB_ICONQUESTION
    call msgbox
    pop di
    pop si
    ret

; cmd_assoc: File > Associate... for the selected file's extension
cmd_assoc:
    cmp byte [ctx_kind], 0
    jne .r
    call sel_target
    cmp ax, -1
    je .no
    call ext_of_index
    jc .noext
    call assoc_dialog
.r: ret
.no: jmp beep
.noext:
    push si
    mov si, s_noext
    mov ax, MB_OK | MB_ICONINFO
    call msgbox
    pop si
    ret

; assoc_dialog: edits WIN.INI [Extensions] for assoc_ext (the same place
;               Windows File Manager keeps associations). CF=1 if cancelled
assoc_dialog:
    push si
    push di
    invoke GetProfileString, ds, s_extensions, ds, assoc_ext, ds, s_empty0, ds, editbuf, PATHLEN
    ; show only the program part ("notepad.exe ^.txt" -> "notepad.exe")
    mov di, editbuf
.c: mov al, [di]
    or al, al
    jz .ce
    cmp al, '^'
    je .cut
    inc di
    jmp .c
.cut:
    mov byte [di], 0
.tr: cmp di, editbuf
    je .ce
    cmp byte [di-1], ' '
    jne .ce
    dec di
    mov byte [di], 0
    jmp .tr
.ce:
    call dlg_reset
    mov di, tmppath3
    mov si, s_assocfor
    call strcpy
    mov si, assoc_ext
    call strcpy
    mov word [dlg_t1], tmppath3
    mov word [dlg_edit], editbuf
    mov word [dlg_editmax], PATHLEN-16
    mov ax, IDD_ASSOC
    call run_dialog
    cmp ax, IDOK
    jne .cancel
    cmp byte [editbuf], 0
    jne .set
    invoke WriteProfileString, ds, s_extensions, ds, assoc_ext, 0, 0
    jmp .tell
.set:
    mov di, editbuf
    mov si, s_caret
    call strcat
    mov si, assoc_ext
    call strcat
    invoke WriteProfileString, ds, s_extensions, ds, assoc_ext, ds, editbuf
.tell:
    invoke SendMessage, 0FFFFh, WM_WININICHANGE, 0, ds, s_extensions
    pop di
    pop si
    clc
    ret
.cancel:
    pop di
    pop si
    stc
    ret

; ---- colours: View > Colour > Selected Item / Devices / Places -----------
; cmd_colour: cur_cmd = CMD_SELDEF + 3*target + action
;             action 0 = default, 1 = system, 2 = pick (= the new mode)
cmd_colour:
    mov ax, [cur_cmd]
    sub ax, CMD_SELDEF
    mov cl, 3
    div cl                             ; AL = target, AH = action
    xor bx, bx
    mov bl, al
    mov [col_target], bx
    cmp ah, 2
    je cmd_selpick
    mov [selmode+bx], ah
colour_changed:
    mov bx, [col_target]
    call apply_colour
repaint_colours:
    call repaint_panes
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    jmp update_buttons                 ; New Folder button shows a folder

; Reset to System Colour / Reset to Default Colour: every item at once
cmd_resetsys:
    mov al, 1
    jmp reset_colours
cmd_resetdef:
    xor al, al
reset_colours:
    xor bx, bx
.l: mov [selmode+bx], al
    inc bx
    cmp bx, NTARGETS
    jb .l
    call apply_all_colours
    jmp repaint_colours

; cmd_selpick: the Windows 3.1 colour picker (COMMDLG ChooseColor), loaded
;              by name when first needed
cmd_selpick:
    cmp word [p_choosecol+2], 0
    jne .have
    invoke LoadLibrary, ds, s_commdlg
    cmp ax, 32
    jb .nodll
    mov [h_commdlg], ax
    invoke GetProcAddress, ax, ds, s_ccname
    mov [p_choosecol], ax
    mov [p_choosecol+2], dx
    or dx, dx
    jz .nodll
.have:
    ; CHOOSECOLOR structure
    push di
    push ds
    pop es
    mov di, ccbuf
    mov cx, 16
    xor ax, ax
    rep stosw
    pop di
    mov word [ccbuf], 32               ; lStructSize
    mov ax, [hwnd_main]
    mov [ccbuf+4], ax                  ; hwndOwner
    mov bx, [col_target]
    shl bx, 3
    add bx, col_sel
    cmp word [col_target], T_FOLDERS
    jne .cur
    mov bx, col_folder
.cur:
    mov ax, [bx]
    mov [ccbuf+8], ax                  ; rgbResult = current colour
    mov ax, [bx+2]
    and ax, 00FFh
    mov [ccbuf+10], ax
    mov word [ccbuf+12], custcols      ; lpCustColors
    mov [ccbuf+14], ds
    mov word [ccbuf+16], 1             ; CC_RGBINIT
    push ds
    push ccbuf
    call far [p_choosecol]
    or ax, ax
    jz .r
    mov bx, [col_target]
    mov byte [selmode+bx], 2
    shl bx, 2
    mov ax, [ccbuf+8]
    mov [selrgb+bx], ax
    mov ax, [ccbuf+10]
    and ax, 00FFh
    mov [selrgb+bx+2], ax
    jmp colour_changed
.r: ret
.nodll:
    mov word [p_choosecol+2], 0
    push si
    mov si, s_nocommdlg
    mov ax, MB_OK | MB_ICONEXCLAMATION
    call msgbox
    pop si
    ret

cmd_opensplit:
    call target_folder
    jc .r
    mov ax, [active]
    xor ax, 1
    mov [cs_target], ax
    cmp byte [split], 0
    jne .on
    mov byte [split], 1
    mov word [cs_target], 1
    invoke ShowWindow, word [panes+PN_SIZE+PN_HWND], SW_SHOW
    call layout
.on:
    mov ax, [cs_target]
    mov [active], ax
    call pane_ptr
    mov di, tmppath2
    mov ax, 1
    call pane_goto
    call relayout_panes
    invoke SetFocus, word [si+PN_HWND]
.r: ret

cmd_split:
    cmp byte [split], 0
    jne close_split
    mov byte [split], 1
    mov si, panes+PN_SIZE
    call pane_reload
    invoke ShowWindow, word [panes+PN_SIZE+PN_HWND], SW_SHOW
    call layout
    call relayout_panes
    ret

close_split:
    cmp byte [split], 0
    je .r
    mov byte [split], 0
    mov word [active], 0
    invoke ShowWindow, word [panes+PN_SIZE+PN_HWND], SW_HIDE
    call layout
    call relayout_panes
    invoke SetFocus, word [panes+PN_HWND]
.r: ret

cmd_switchpane:
    cmp byte [split], 0
    je .r
    call other_pane
    invoke SetFocus, word [si+PN_HWND]
.r: ret

; relayout_panes: recompute both panes (header height may have changed)
relayout_panes:
    push si
    mov si, panes
    call pane_layout
    mov si, panes+PN_SIZE
    call pane_layout
    pop si
    call repaint_panes
    call chrome_refresh
    ret

cmd_back:
    mov ax, -1
    jmp hist_go
cmd_fwd:
    mov ax, 1
    jmp hist_go

cmd_up:
    lea di, [si+PN_PATH]
    push si
    mov si, di
    mov di, tmppath2
    call strcpy
    pop si
    ; remember the folder we leave to select it afterwards
    push si
    mov si, tmppath2
    call path_name
    mov di, namebuf2
    mov cx, 13
    call strcpy_n
    mov si, tmppath2
    call path_parent
    pop si
    jc .root
    mov di, tmppath2
    mov ax, 1
    call pane_goto
    jc .r
    call select_by_name
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    call chrome_refresh
.r: ret
.root:
    jmp beep

cmd_refresh:
    call side_build
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    call reload_both
    ret

reload_both:
    push si
    mov si, panes
    call pane_reload
    call update_free
    mov si, panes+PN_SIZE
    call pane_reload
    call update_free
    pop si
    call chrome_refresh
    ret

cmd_icons:
    mov byte [viewmode], 0
    jmp view_changed
cmd_details:
    mov byte [viewmode], 1
view_changed:
    push si
    mov si, panes
    call pane_layout
    call ensure_visible
    mov si, panes+PN_SIZE
    call pane_layout
    call ensure_visible
    pop si
    call repaint_panes
    call chrome_refresh
    ret

cmd_sort:
    mov ax, [cur_cmd]
    sub ax, CMD_SORTNAME
    mov [sortmode], al
    push si
    mov si, panes
    call pane_sort
    mov si, panes+PN_SIZE
    call pane_sort
    pop si
    call repaint_panes
    ret

cmd_hidden:
    xor byte [showhidden], 1
    jmp reload_both

cmd_selall:
    call sel_all
    invoke InvalidateRect, word [si+PN_HWND], 0, 0, 1
    jmp chrome_refresh

cmd_exit:
    invoke PostMessage, word [hwnd_main], WM_CLOSE, 0, 0, 0
    ret

cmd_wastebin:
    mov al, [si+PN_PATH]
    mov di, tmppath3
    call waste_path_drv
    push si
    mov si, tmppath3
    call goto_place
    pop si
    ret

cmd_dosprompt:
    mov dl, [si+PN_PATH]
    sub dl, 'A'
    mov ah, 0Eh
    int 21h
    lea dx, [si+PN_PATH]
    mov ah, 3Bh
    int 21h
    invoke WinExec, ds, s_command, SW_SHOWNORMAL
    ret

cmd_notepad:
    call sel_target
    cmp ax, -1
    je .r
    push ax
    mov di, tmppath3
    push si
    mov si, s_notepad
    call strcpy
    pop si
    pop ax
    mov di, tmppath2
    call ent_fullpath
    mov di, tmppath3
    push si
    mov si, tmppath2
    call strcat
    pop si
    invoke WinExec, ds, tmppath3, SW_SHOWNORMAL
.r: ret

cmd_about:
    call dlg_reset
    invoke GetFreeSpace, 0
    call shr10
    mov di, tmppath3
    push si
    mov si, s_freemem
    call strcpy
    call utoa32
    mov si, s_kbfree
    call strcpy
    pop si
    mov word [dlg_t1], tmppath3
    mov word [dlg_icon], 1
    mov ax, IDD_ABOUT
    call run_dialog
    ret

cmd_filter:
    call dlg_reset
    lea ax, [si+PN_FILTER]
    push si
    mov si, ax
    mov di, editbuf
    call strcpy
    pop si
    mov word [dlg_edit], editbuf
    mov word [dlg_editmax], 12
    mov ax, IDD_FILTER
    call run_dialog
    cmp ax, IDOK
    jne .r
    cmp byte [editbuf], 0
    jne .set
    mov word [editbuf], '*' + '.' * 256
    mov word [editbuf+2], '*'
.set:
    push si
    lea di, [si+PN_FILTER]
    mov si, editbuf
    mov cx, 13
    call strcpy_n
    pop si
    call pane_reload
.r: ret

section .bss
cur_cmd   resw 1
col_target resw 1
p_choosecol resw 2
h_commdlg resw 1
ccbuf     resb 32
open_idx  resw 1
assoc_ext resb 6
keyext    resb 8
cmdbuf    resb 220
reglen    resw 2
cs_target resw 1
left_path  resb PATHLEN
right_path resb PATHLEN
tmppath3  resb PATHLEN+16

section .text
%include "util.asm"
%include "gfx.asm"
%include "pane.asm"
%include "side.asm"
%include "menus.asm"
%include "fileops.asm"
%include "mouse.asm"
