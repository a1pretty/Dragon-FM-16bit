; ---------------------------------------------------------------------------
; side.asm - the left panel: drives, places (root folders), Wastebin
; ---------------------------------------------------------------------------
SD_TYPE   equ 0          ; 0 = heading, 1 = item
SD_PCT    equ 1          ; drive fill percent, 0FFh = no bar
SD_GLYPH  equ 2
SD_LABEL  equ 4          ; 18 bytes
SD_PATH   equ 22         ; 64 bytes
SD_LEN    equ 86
SD_MAX    equ 44
SD_ROW    equ 20
SD_HEAD   equ 24
SD_BARROW equ 28

section .text

; side_add: AL = type, BX = glyph, SI = label, DI = path (or 0)
;           -> DI = new item (0 when the list is full) ; BX preserved
side_add:
    push si
    mov dx, di
    mov cx, [side_count]
    cmp cx, SD_MAX
    jae .full
    push ax
    push dx
    mov ax, SD_LEN
    mul cx
    add ax, side_items
    mov di, ax
    pop dx
    pop ax
    inc word [side_count]
    mov [di+SD_TYPE], al
    mov byte [di+SD_PCT], 0FFh
    mov [di+SD_GLYPH], bx
    push di
    push dx
    lea di, [di+SD_LABEL]
    mov cx, 18
    call strcpy_n
    pop si
    pop di
    mov byte [di+SD_PATH], 0
    or si, si
    jz .np
    push di
    lea di, [di+SD_PATH]
    mov cx, 64
    call strcpy_n
    pop di
.np:
    pop si
    ret
.full:
    xor di, di
    pop si
    ret

; side_build: enumerate drives and root folders
side_build:
    push si
    push di
    mov word [side_count], 0
    mov al, 0
    xor bx, bx
    mov si, s_drives
    xor di, di
    call side_add
    mov word [sb_drv], 0
.drv:
    invoke GetDriveType, word [sb_drv]
    or ax, ax
    jz .nextdrv
    mov [sb_type], ax
    ; label "X: ..."
    mov di, sb_label
    mov al, [sb_drv]
    add al, 'A'
    mov [di], al
    mov byte [di+1], ':'
    mov byte [di+2], ' '
    add di, 3
    mov [sb_path], al
    mov word [sb_path+1], '\' * 256 + ':'
    mov byte [sb_path+3], 0
    ; CD-ROM? (MSCDEX)
    mov ax, 150Bh
    mov cx, [sb_drv]
    xor bx, bx
    int 2Fh
    cmp bx, 0ADADh
    jne .notcd
    or ax, ax
    jz .notcd
    mov si, s_cdrom
    mov bx, G_CDROM
    jmp .addit
.notcd:
    mov ax, [sb_type]
    cmp ax, 2
    jne .nf
    mov si, s_floppy
    mov bx, G_FLOPPY
    jmp .addit
.nf: cmp ax, 4
    jne .fixed
    mov si, s_network
    mov bx, G_NET
    jmp .addit
.fixed:
    call volume_label           ; DI = where to write
    mov si, 0
    mov bx, G_HDD
.addit:
    or si, si
    jz .lbl
    push bx
    call strcpy
    pop bx
.lbl:
    mov al, 1
    mov si, sb_label
    mov di, sb_path
    call side_add
    or di, di
    jz .nextdrv
    cmp word [sb_type], 3
    jne .nextdrv
    cmp bx, G_HDD
    jne .nextdrv
    call drive_pct
    mov [di+SD_PCT], al
.nextdrv:
    inc word [sb_drv]
    cmp word [sb_drv], 26
    jb .drv
    ; ---- places: folders in the root of the Windows drive
    mov al, 0
    xor bx, bx
    mov si, s_places
    xor di, di
    call side_add
    mov ax, [side_count]
    mov [sb_first], ax
    ; places chosen by the user (DRAGONFM.INI [Places]) ?
    invoke GetPrivateProfileInt, ds, s_placessec, ds, k_count, -1, ds, s_ini
    cmp ax, -1
    je .scan
    cmp ax, 14
    jbe .cnt
    mov ax, 14
.cnt:
    mov [sb_n], ax
    mov word [sb_i], 1
.il:
    mov ax, [sb_i]
    cmp ax, [sb_n]
    ja .wastebin
    call place_key
    invoke GetPrivateProfileString, ds, s_placessec, ds, keybuf, ds, s_empty0, ds, sb_path, PATHLEN, ds, s_ini
    cmp byte [sb_path], 0
    je .inext
    mov si, sb_path
    call strupr
    call path_is_root
    je .lroot
    call path_name
.lroot:
    mov al, 2
    mov bx, G_SDIR
    mov di, sb_path
    call side_add
.inext:
    inc word [sb_i]
    jmp .il
.scan:
    mov dx, dta
    mov ah, 1Ah
    int 21h
    mov di, patbuf
    mov al, [windrive]
    mov [di], al
    mov si, s_rootstar
    inc di
    call strcpy
    mov cx, A_DIR
    mov dx, patbuf
    mov ah, 4Eh
    int 21h
    jc .waste
.pl:
    test byte [dta+DTA_ATTR], A_DIR
    jz .pn
    test byte [dta+DTA_ATTR], A_HIDDEN | A_SYSTEM
    jnz .pn
    cmp byte [dta+DTA_NAME], '.'
    je .pn
    mov si, dta+DTA_NAME
    mov di, s_wastename
    call streq
    je .pn
    mov ax, [side_count]
    sub ax, [sb_first]
    cmp ax, 14
    jae .waste
    mov di, sb_path
    mov al, [windrive]
    mov [di], al
    mov word [di+1], '\' * 256 + ':'
    mov byte [di+3], 0
    mov si, dta+DTA_NAME
    call path_join
    mov al, 2
    mov bx, G_SDIR
    mov si, dta+DTA_NAME
    mov di, sb_path
    call side_add
    ; side_add may have changed the DTA? no - restore anyway
.pn:
    mov ah, 4Fh
    int 21h
    jnc .pl
.waste:
    call side_sort_places
.wastebin:
    mov di, sb_path
    call waste_path
    mov al, 3
    mov bx, G_WASTE
    mov si, s_wastebin
    mov di, sb_path
    call side_add
    pop di
    pop si
    ret

; place_key: AX = number -> keybuf = "PlaceN"
place_key:
    push si
    push di
    push ax
    mov di, keybuf
    mov si, s_placekey
    call strcpy
    pop ax
    call utoa16
    pop di
    pop si
    ret

; save_places: writes the Places list to DRAGONFM.INI
;              DI = item to leave out (or 0), SI = path to add (or 0)
save_places:
    push si
    push di
    mov [sv_skip], di
    mov [sv_add], si
    invoke WritePrivateProfileString, ds, s_placessec, 0, 0, 0, 0, ds, s_ini
    mov word [sb_i], 0
    mov di, side_items
    mov cx, [side_count]
.l: jcxz .add
    push cx
    cmp byte [di+SD_TYPE], 2
    jne .n
    cmp di, [sv_skip]
    je .n
    lea si, [di+SD_PATH]
    call write_place
.n: pop cx
    add di, SD_LEN
    dec cx
    jmp .l
.add:
    mov si, [sv_add]
    or si, si
    jz .cnt
    call write_place
.cnt:
    mov ax, [sb_i]
    mov di, keybuf
    call utoa16
    invoke WritePrivateProfileString, ds, s_placessec, ds, k_count, ds, keybuf, ds, s_ini
    pop di
    pop si
    ret

write_place:                    ; SI = path
    inc word [sb_i]
    mov ax, [sb_i]
    call place_key
    invoke WritePrivateProfileString, ds, s_placessec, ds, keybuf, ds, si, ds, s_ini
    ret

; place_count: -> AX = number of Places ; place_find: SI = path -> CF=1 if listed
place_find:
    push di
    xor dx, dx
    mov di, side_items
    mov cx, [side_count]
.l: jcxz .no
    cmp byte [di+SD_TYPE], 2
    jne .n
    inc dx
    push di
    lea di, [di+SD_PATH]
    call streq
    pop di
    je .yes
.n: add di, SD_LEN
    loop .l
.no: mov ax, dx
    pop di
    clc
    ret
.yes:
    pop di
    stc
    ret

; cmd_addplace: adds the target folder to Places
cmd_addplace:
    cmp byte [ctx_kind], 1
    jne .t
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath2
    call strcpy
    pop si
    jmp .have
.t: call target_folder
    jnc .have
    cmp byte [ctx_kind], 0
    jne .no
    ; nothing selected: the current folder
    push si
    lea si, [si+PN_PATH]
    mov di, tmppath2
    call strcpy
    pop si
.have:
    push si
    mov si, tmppath2
    call place_find
    jc .dup
    cmp ax, 14
    jae .full
    xor di, di
    call save_places
    pop si
    jmp side_rebuild
.dup:
    pop si
.no: jmp beep
.full:
    mov si, s_placesfull
    mov ax, MB_OK | MB_ICONINFO
    call msgbox
    pop si
    ret

; cmd_remplace: removes the right-clicked place
cmd_remplace:
    cmp byte [ctx_kind], 2
    jne .no
    mov di, [ctx_item]
    or di, di
    jz .no
    cmp byte [di+SD_TYPE], 2
    jne .no
    push si
    xor si, si
    call save_places
    pop si
    jmp side_rebuild
.no: jmp beep

side_rebuild:
    call side_build
    invoke InvalidateRect, word [hwnd_side], 0, 0, 1
    ret

; waste_path: DI = buffer -> "X:\WASTEBIN" for the Windows drive
waste_path:
    mov al, [windrive]
; waste_path_drv: AL = drive letter, DI = buffer
waste_path_drv:
    mov [di], al
    mov word [di+1], '\' * 256 + ':'
    mov byte [di+3], 0
    push si
    mov si, s_wastename
    call path_join
    pop si
    ret

; volume_label: drive sb_drv; writes the label (or "Hard disk") at DI
volume_label:
    push di
    mov dx, dta
    mov ah, 1Ah
    int 21h
    mov di, patbuf
    mov al, [sb_path]
    mov [di], al
    inc di
    push si
    mov si, s_rootstar
    call strcpy
    pop si
    mov cx, A_LABEL
    mov dx, patbuf
    mov ah, 4Eh
    int 21h
    pop di
    jc .none
    test byte [dta+DTA_ATTR], A_LABEL
    jz .none
    push si
    mov si, dta+DTA_NAME
.c: lodsb
    or al, al
    jz .e
    cmp al, '.'
    je .c                         ; labels are stored as 8.3 - drop the dot
    mov [di], al
    inc di
    jmp .c
.e: mov byte [di], 0
    pop si
    ret
.none:
    push si
    mov si, s_harddisk
    call strcpy
    pop si
    ret

; drive_pct: drive sb_drv -> AL = percent used
drive_pct:
    push bx
    mov dl, [sb_drv]
    inc dl
    mov ah, 36h
    int 21h
    cmp ax, 0FFFFh
    je .no
    or dx, dx
    jz .no
    ; used = (DX - BX) * 100 / DX
    mov ax, dx
    sub ax, bx
    mov cx, 100
    push dx
    mul cx
    pop cx
    div cx
    pop bx
    ret
.no:
    mov al, 0FFh
    pop bx
    ret

; side_sort_places: alphabetical bubble sort of the places items
side_sort_places:
    push si
    push di
.pass:
    xor dx, dx                    ; swapped?
    mov cx, [side_count]
    sub cx, [sb_first]
    cmp cx, 2
    jb .done
    dec cx
    mov ax, [sb_first]
    push dx
    mov bx, SD_LEN
    mul bx
    pop dx
    add ax, side_items
    mov si, ax
.l: lea di, [si+SD_LEN]
    push si
    push di
    lea si, [si+SD_LABEL]
    lea di, [di+SD_LABEL]
.cmp:
    mov al, [si]
    cmp al, [di]
    jne .d
    or al, al
    jz .eq
    inc si
    inc di
    jmp .cmp
.d: pop di
    pop si
    jbe .ns
    ; swap SD_LEN bytes
    push cx
    push si
    push di
    mov cx, SD_LEN
.sw: mov al, [si]
    xchg al, [di]
    mov [si], al
    inc si
    inc di
    loop .sw
    pop di
    pop si
    pop cx
    mov dx, 1
    jmp .ns
.eq: pop di
    pop si
.ns:
    add si, SD_LEN
    loop .l
    or dx, dx
    jnz .pass
.done:
    pop di
    pop si
    ret

; side_item_y: walks the list; for each item calls back? -> simple helpers below
; side_row_h: DI = item -> AX = row height
side_row_h:
    mov ax, SD_HEAD
    cmp byte [di+SD_TYPE], 0
    je .r
    mov ax, SD_ROW
    cmp byte [di+SD_PCT], 0FFh
    je .r
    mov ax, SD_BARROW
.r: ret

; side_hit: AX = y -> DI = item or 0
side_hit:
    mov dx, ax
    mov cx, [side_count]
    mov di, side_items
    mov bx, 4                     ; top margin
.l: jcxz .none
    push dx
    call side_row_h
    pop dx
    add ax, bx
    cmp dx, bx
    jb .none
    cmp dx, ax
    jb .hit
    mov bx, ax
    add di, SD_LEN
    dec cx
    jmp .l
.hit:
    cmp byte [di+SD_TYPE], 0
    je .none
    ret
.none:
    xor di, di
    ret

side_paint:
    push si
    push di
    invoke SelectObject, word [g_hdc], word [hfont]
    call act_pane
    lea ax, [si+PN_PATH]
    mov [sp_cur], ax
    mov di, side_items
    mov word [sp_y], 4
    mov cx, [side_count]
.l: jcxz .fx2t
    jmp short .fx2s
.fx2t: jmp .done
.fx2s:
    push cx
    cmp byte [di+SD_TYPE], 0
    jne .item
    ; heading
    invoke SelectObject, word [g_hdc], word [hfontb]
    mov al, C_NAVY
    call set_text
    mov word [dt_fmt], DT_TEXT
    lea si, [di+SD_LABEL]
    mov ax, 6
    mov bx, [sp_y]
    add bx, 4
    mov cx, [side_w]
    mov dx, bx
    add dx, SD_HEAD-4
    call draw_text
    invoke SelectObject, word [g_hdc], word [hfont]
    jmp .next
.item:
    ; highlighted when it is the active pane's folder
    lea si, [di+SD_PATH]
    push di
    mov di, [sp_cur]
    call streq
    pop di
    je .hi
    cmp di, [side_drop]
    mov al, C_BLACK
    jne .nh
.hi:
    mov al, C_DEV                   ; drives: Devices colour
    cmp byte [di+SD_TYPE], 1
    je .hc
    mov al, C_PLC                   ; places and Wastebin: Places colour
.hc:
    mov [fillcol], al
    push ax
    mov ax, 2
    mov bx, [sp_y]
    mov cx, [side_w]
    sub cx, 2
    mov dx, bx
    add dx, SD_ROW
    call fill
    pop ax
    inc al                          ; matching text colour
.nh:
    call set_text
    push si
    mov si, [di+SD_GLYPH]
    mov ax, 6
    mov bx, [sp_y]
    add bx, 3
    mov cl, 0
    call shape_at
    pop si
    mov word [dt_fmt], DT_TEXT
    lea si, [di+SD_LABEL]
    mov ax, 28
    mov bx, [sp_y]
    mov cx, [side_w]
    mov dx, bx
    add dx, SD_ROW
    call draw_text
    ; usage bar
    cmp byte [di+SD_PCT], 0FFh
    je .next
    mov ax, 28
    mov bx, [sp_y]
    add bx, SD_ROW
    mov cx, [side_w]
    sub cx, 8
    mov [sp_x2], cx
    mov dx, bx
    add dx, 5
    mov byte [col_tl], C_BLACK
    mov byte [col_br], C_BLACK
    call bevel
    ; filled part
    mov ax, [sp_x2]
    sub ax, 29
    xor dx, dx
    mov bl, [di+SD_PCT]
    xor bh, bh
    mul bx
    mov bx, 100
    div bx
    add ax, 29
    mov cx, ax
    mov ax, 29
    mov bx, [sp_y]
    add bx, SD_ROW+1
    mov dx, bx
    add dx, 4
    mov byte [fillcol], C_DGREY
    call fill
.next:
    call side_row_h
    add [sp_y], ax
    add di, SD_LEN
    pop cx
    dec cx
    jmp .l
.done:
    pop di
    pop si
    ret

SideProc:
    CBPROLOG 0
    mov ax, P_MSG
    cmp ax, WM_PAINT
    je .paint
    cmp ax, WM_SIZE
    je .size
    cmp ax, WM_LBUTTONDOWN
    je .click
    cmp ax, WM_RBUTTONUP
    je .rclick
.def:
    invoke DefWindowProc, P_HWND, P_MSG, P_WPARAM, P_LPHI, P_LPLO
    jmp .ret
.zero:
    xor ax, ax
    xor dx, dx
.ret:
    CBEPILOG
.paint:
    invoke BeginPaint, P_HWND, ds, pstruct3
    mov [g_hdc], ax
    call realize
    call side_paint
    invoke EndPaint, P_HWND, ds, pstruct3
    jmp .zero
.size:
    mov ax, P_LPLO
    mov [side_w], ax
    jmp .zero
.click:
    mov ax, P_LPHI
    call side_hit
    or di, di
    jz .zero
    lea si, [di+SD_PATH]
    call goto_place
    jmp .zero
.rclick:
    mov ax, P_LPHI
    call side_hit
    or di, di
    jz .zero
    mov [ctx_item], di
    lea si, [di+SD_PATH]
    push di
    mov di, ctx_path
    call strcpy
    pop di
    mov ax, P_LPLO
    mov [ptmp], ax
    mov ax, P_LPHI
    mov [ptmp+2], ax
    invoke ClientToScreen, P_HWND, ds, ptmp
    mov ax, 3
    call context_menu
    jmp .zero

; goto_place: SI = folder path ; opens it in the active pane (creates the
;             Wastebin when needed)
goto_place:
    push si
    push di
    mov di, tmppath2
    call strcpy
    call ensure_waste_dir
    call act_pane
    mov di, tmppath2
    mov ax, 1
    call pane_goto
    invoke SetFocus, word [si+PN_HWND]
    pop di
    pop si
    ret

; ensure_waste_dir: creates tmppath2 if it is a Wastebin folder
ensure_waste_dir:
    push si
    mov si, tmppath2
    call path_name
    mov di, s_wastename
    call streq
    jne .r
    mov dx, tmppath2
    mov ah, 39h
    int 21h
.r: pop si
    ret

section .data
s_drives    db "Drives",0
s_places    db "Places",0
s_floppy    db "(floppy)",0
s_cdrom     db "(CD-ROM)",0
s_network   db "(network)",0
s_harddisk  db "Hard disk",0
s_wastebin  db "Wastebin",0
s_wastename db "WASTEBIN",0
s_rootstar  db ":\*.*",0
s_placessec db "Places",0
s_placekey  db "Place",0
k_count     db "Count",0
s_placesfull db "Places can hold up to 14 folders. Remove one first.",0

section .bss
side_items resb SD_LEN*SD_MAX
side_count resw 1
side_w     resw 1
sb_drv     resw 1
sb_type    resw 1
sb_first   resw 1
sb_n       resw 1
sb_i       resw 1
sv_skip    resw 1
sv_add     resw 1
ctx_item   resw 1
keybuf     resb 16
sb_label   resb 40
sb_path    resb PATHLEN
sp_y       resw 1
sp_x2      resw 1
sp_cur     resw 1
windrive   resb 1
           resb 1
ctx_path   resb PATHLEN
tmppath2   resb PATHLEN
pstruct3   resb 32
