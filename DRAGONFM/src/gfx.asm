; ---------------------------------------------------------------------------
; gfx.asm - colours, bevels and the tiny vector-icon interpreter
;
; Icons and toolbar glyphs are stored as byte code instead of bitmaps:
;   0                       end
;   1 fill pen x1 y1 x2 y2  rectangle (inclusive corners)
;   2 fill pen n x,y * n    polygon
;   3 pen x1 y1 x2 y2       line (end point exclusive)
;   4 fill pen x1 y1 x2 y2  ellipse
; Coordinates are scaled by >> g_shift (0 = 32px icons, 1 = 16px icons)
; and offset by g_ox/g_oy.  Colour 0FFh = hollow / no outline.
; ---------------------------------------------------------------------------
section .text

; gfx_init: create the solid brushes and pens
gfx_init:
    push si
    push di
    call detect_colors
    mov si, colortab
    mov di, 0
.l: invoke CreateSolidBrush, word [si+2], word [si]
    mov [brushes+di], ax
    invoke CreatePen, 0, 1, word [si+2], word [si]
    mov [pens+di], ax
    add si, 4
    add di, 2
    cmp di, NCOLORS*2
    jb .l
    invoke GetStockObject, NULL_BRUSH
    mov [nullbrush], ax
    invoke GetStockObject, NULL_PEN
    mov [nullpen], ax
    invoke GetStockObject, ANSI_VAR_FONT
    mov [hfont], ax
    invoke GetStockObject, SYSTEM_FONT
    mov [hfontb], ax
    pop di
    pop si
    ret

; detect_colors: with 256 or more colours the folders become light violet.
;   On palette (256-colour) displays a 2-entry logical palette is created so
;   the colour is shown solid instead of dithered.
VIO_R  equ 200
VIO_G  equ 170
VIO_B  equ 250
VIOD_R equ 130
VIOD_G equ 90
VIOD_B equ 200
detect_colors:
    push si
    invoke GetDC, 0
    mov si, ax
    invoke GetDeviceCaps, si, 12        ; BITSPIXEL
    push ax
    invoke GetDeviceCaps, si, 14        ; PLANES
    pop cx
    mul cx
    mov [color_bits], ax
    invoke GetDeviceCaps, si, 38        ; RASTERCAPS
    mov [rastercaps], ax
    invoke ReleaseDC, 0, si
    cmp word [color_bits], 8
    jb .r                               ; 16 colours: keep grey folders
    mov word [col_folder], VIO_G*256+VIO_R
    mov word [col_folder+2], VIO_B
    mov word [col_folder+4], VIOD_G*256+VIOD_R
    mov word [col_folder+6], VIOD_B
    cmp word [color_bits], 8            ; only true 256-colour modes use a
    jne .r                              ; palette; high colour gets plain RGB
    test word [rastercaps], 100h        ; RC_PALETTE
    jz .r
    invoke CreatePalette, ds, logpal
    mov [hpal], ax
    or ax, ax
    jz .r
    ; PALETTERGB: match the colours in our logical palette
    or byte [col_folder+3], 02h
    or byte [col_folder+7], 02h
.r: ; keep the default folder colours for "Use Default Colour"
    mov ax, [col_folder]
    mov [fold_def], ax
    mov ax, [col_folder+2]
    mov [fold_def+2], ax
    mov ax, [col_folder+4]
    mov [fold_def+4], ax
    mov ax, [col_folder+6]
    mov [fold_def+6], ax
    pop si
    ret

; apply_colour: BX = 0 selected files, 1 devices, 2 places.
;   selmode[BX]: 0 = default light green, 1 = Windows highlight colour,
;   2 = selrgb[BX]. Sets the background/text pair and rebuilds its brush.
;   BX = 3 is the active split-panel header, BX = 4 the folder icons.
apply_colour:
    cmp bx, T_FOLDERS
    jne .slot
    jmp apply_folder_colour
.slot:
    push si
    push di
    mov si, bx
    mov di, bx
    shl di, 3
    add di, col_sel                     ; DI = background, DI+4 = text
    mov al, [selmode+si]
    cmp al, 1
    je .sys
    cmp al, 2
    je .cust
    mov ax, 0DCC0h                      ; light green (192,220,192)
    mov dx, 00C0h
    cmp word [color_bits], 8
    jae .auto
    mov ax, 0FF00h                      ; 16 colours: pure light green
    xor dx, dx
    jmp .auto
.cust:
    mov bx, si
    shl bx, 2
    mov ax, [selrgb+bx]
    mov dx, [selrgb+bx+2]
    jmp .auto
.sys:
    invoke GetSysColor, 13              ; COLOR_HIGHLIGHT
    mov [di], ax
    mov [di+2], dx
    invoke GetSysColor, 14              ; COLOR_HIGHLIGHTTEXT
    mov [di+4], ax
    mov [di+6], dx
    jmp .brush
.auto:
    mov [di], ax
    mov [di+2], dx
    ; black text on light colours, white text on dark ones
    push ax
    xor ah, ah
    mov cx, 30
    mul cx
    mov bx, ax                          ; R*30
    pop ax
    mov al, ah
    xor ah, ah
    mov cx, 59
    mul cx
    add bx, ax                          ; + G*59
    mov al, [di+2]
    xor ah, ah
    mov cx, 11
    mul cx
    add bx, ax                          ; + B*11
    xor ax, ax
    xor dx, dx
    cmp bx, 12800
    jae .txt
    mov ax, 0FFFFh
    mov dx, 00FFh
.txt:
    mov [di+4], ax
    mov [di+6], dx
.brush:
    mov bx, si
    shl bx, 2                           ; brush slot = (C_SEL + 2*k) * 2
    add bx, C_SEL*2
    mov ax, [brushes+bx]
    or ax, ax
    jz .nb
    push bx
    invoke DeleteObject, ax
    pop bx
.nb:
    push bx
    invoke CreateSolidBrush, word [di+2], word [di]
    pop bx
    mov [brushes+bx], ax
    pop di
    pop si
    ret

; apply_all_colours: all three slots
apply_all_colours:
    xor bx, bx
.l: push bx
    call apply_colour
    pop bx
    inc bx
    cmp bx, NTARGETS
    jb .l
    ret

; apply_folder_colour: folder face + a darker line colour for the icons
apply_folder_colour:
    push si
    push di
    mov al, [selmode+T_FOLDERS]
    cmp al, 1
    je .sys
    cmp al, 2
    je .cust
    ; default: what detect_colors chose (violet / light grey)
    mov ax, [fold_def]
    mov [col_folder], ax
    mov ax, [fold_def+2]
    mov [col_folder+2], ax
    mov ax, [fold_def+4]
    mov [col_folder+4], ax
    mov ax, [fold_def+6]
    mov [col_folder+6], ax
    jmp .pal
.sys:
    invoke GetSysColor, 13              ; COLOR_HIGHLIGHT
    jmp .set
.cust:
    mov ax, [selrgb+T_FOLDERS*4]
    mov dx, [selrgb+T_FOLDERS*4+2]
.set:
    mov [col_folder], ax
    and dx, 00FFh
    mov [col_folder+2], dx
    ; the line is the same colour at two thirds of the brightness
    mov di, col_folder
    mov bx, 0
.dk: mov al, [di+bx]
    xor ah, ah
    shl ax, 1
    mov cl, 3
    div cl
    mov [di+bx+4], al
    inc bx
    cmp bx, 3
    jb .dk
    mov byte [col_folder+7], 0
.pal:
    ; palette (256-colour) displays: put both colours in our logical palette
    cmp word [hpal], 0
    je .brush
    mov ax, [col_folder]
    mov [palent], ax
    mov al, [col_folder+2]
    mov [palent+2], al
    mov byte [palent+3], 0
    mov ax, [col_folder+4]
    mov [palent+4], ax
    mov al, [col_folder+6]
    mov [palent+6], al
    mov byte [palent+7], 0
    invoke SetPaletteEntries, word [hpal], 0, 2, ds, palent
    invoke UnrealizeObject, word [hpal]
    or byte [col_folder+3], 02h         ; PALETTERGB
    or byte [col_folder+7], 02h
.brush:
    mov si, C_FOLDER*2
    mov di, col_folder
    call remake_brush_pen
    mov si, C_FOLDERL*2
    mov di, col_folder+4
    call remake_brush_pen
    pop di
    pop si
    ret

; remake_brush_pen: SI = slot*2, DI = COLORREF -> new brush and pen
remake_brush_pen:
    mov ax, [brushes+si]
    or ax, ax
    jz .b
    invoke DeleteObject, ax
.b: invoke CreateSolidBrush, word [di+2], word [di]
    mov [brushes+si], ax
    mov ax, [pens+si]
    or ax, ax
    jz .p
    invoke DeleteObject, ax
.p: invoke CreatePen, 0, 1, word [di+2], word [di]
    mov [pens+si], ax
    ret

; realize: selects and realizes the palette into g_hdc (palette displays)
realize:
    cmp word [hpal], 0
    je .r
    invoke SelectPalette, word [g_hdc], word [hpal], 0
    invoke RealizePalette, word [g_hdc]
.r: ret

gfx_done:
    push di
    xor di, di
.l: invoke DeleteObject, word [brushes+di]
    invoke DeleteObject, word [pens+di]
    add di, 2
    cmp di, NCOLORS*2
    jb .l
    cmp word [hpal], 0
    je .np
    invoke DeleteObject, word [hpal]
.np:
    pop di
    ret

; fill: AX=x1 BX=y1 CX=x2 DX=y2 (exclusive), [fillcol] = colour index
;       paints into g_hdc
fill:
    mov [rc_tmp], ax
    mov [rc_tmp+2], bx
    mov [rc_tmp+4], cx
    mov [rc_tmp+6], dx
    mov bl, [fillcol]
    xor bh, bh
    shl bx, 1
    invoke FillRect, word [g_hdc], ds, rc_tmp, word [brushes+bx]
    ret

; bevel: draws a 1-pixel frame. AX=x1 BX=y1 CX=x2 DX=y2 (inclusive)
;        [col_tl] colour of top/left, [col_br] colour of bottom/right
bevel:
    push si
    push di
    mov si, ax
    mov di, bx
    mov [bv_x2], cx
    mov [bv_y2], dx
    mov al, [col_tl]
    mov [fillcol], al
    ; top
    mov ax, si
    mov bx, di
    mov cx, [bv_x2]
    mov dx, di
    inc dx
    call fill
    ; left
    mov ax, si
    mov bx, di
    mov cx, si
    inc cx
    mov dx, [bv_y2]
    call fill
    mov al, [col_br]
    mov [fillcol], al
    ; bottom
    mov ax, si
    mov bx, [bv_y2]
    mov cx, [bv_x2]
    inc cx
    mov dx, bx
    inc dx
    call fill
    ; right
    mov ax, [bv_x2]
    mov bx, di
    mov cx, ax
    inc cx
    mov dx, [bv_y2]
    call fill
    pop di
    pop si
    ret

; sunken_box: AX=x1 BX=y1 CX=x2 DX=y2 (inclusive) - Win3.1 style sunken
;             field: dgrey/white outer, black inner top-left
sunken_box:
    push si
    push di
    mov si, ax
    mov di, bx
    push cx
    push dx
    mov byte [col_tl], C_DGREY
    mov byte [col_br], C_WHITE
    call bevel
    pop dx
    pop cx
    inc si
    inc di
    dec cx
    dec dx
    mov ax, si
    mov bx, di
    mov byte [col_tl], C_BLACK
    mov byte [col_br], C_GREY
    call bevel
    pop di
    pop si
    ret

; button_face: AX=x BX=y (top-left), [btn_dn]=1 when pressed - 26x24 button
button_face:
    push si
    push di
    mov si, ax
    mov di, bx
    ; black outline
    mov byte [col_tl], C_BLACK
    mov byte [col_br], C_BLACK
    lea cx, [si+BTN_W-1]
    lea dx, [di+BTN_H-1]
    call bevel
    ; face
    mov al, C_GREY
    cmp byte [btn_dn], 0
    je .f
    mov al, C_LIGHT
.f: mov [fillcol], al
    lea ax, [si+1]
    lea bx, [di+1]
    lea cx, [si+BTN_W-1]
    lea dx, [di+BTN_H-1]
    call fill
    mov byte [col_tl], C_WHITE
    mov byte [col_br], C_DGREY
    cmp byte [btn_dn], 0
    je .u
    mov byte [col_tl], C_DGREY
    mov byte [col_br], C_WHITE
.u: lea ax, [si+1]
    lea bx, [di+1]
    lea cx, [si+BTN_W-2]
    lea dx, [di+BTN_H-2]
    call bevel
    pop di
    pop si
    ret

; ---------------------------------------------------------------------------
; draw_shape: SI = byte code ; uses g_hdc, g_ox, g_oy, g_shift, g_dis
; ---------------------------------------------------------------------------
draw_shape:
    push si
    push di
.next:
    lodsb
    or al, al
    jz .done
    cmp al, 1
    je .rect
    cmp al, 2
    je .poly
    cmp al, 4
    je .rect
    cmp al, 5
    je .frect
    ; 3 = line
    lodsb
    call sel_pen
    call rd_xy
    invoke MoveTo, word [g_hdc], ax, dx
    call rd_xy
    invoke LineTo, word [g_hdc], ax, dx
    jmp .next
.rect:
    mov [sh_op], al
    lodsb
    call sel_brush
    lodsb
    call sel_pen
    call rd_xy
    mov [sh_x1], ax
    mov [sh_y1], dx
    call rd_xy
    inc ax
    inc dx
    cmp byte [sh_op], 4
    je .ell
    invoke Rectangle, word [g_hdc], word [sh_x1], word [sh_y1], ax, dx
    jmp .next
.ell:
    invoke Ellipse, word [g_hdc], word [sh_x1], word [sh_y1], ax, dx
    jmp .next
.poly:
    lodsb
    call sel_brush
    lodsb
    call sel_pen
    lodsb
    xor ah, ah
    mov [sh_n], ax
    mov cx, ax
    mov di, ptbuf
.pl:
    push cx
    call rd_xy
    mov [di], ax
    mov [di+2], dx
    add di, 4
    pop cx
    loop .pl
    invoke Polygon, word [g_hdc], ds, ptbuf, word [sh_n]
    jmp .next
.frect:                             ; 5 colour x1 y1 x2 y2 : FillRect
    lodsb
    call dis_map
    xor ah, ah
    mov bx, ax
    shl bx, 1
    push word [brushes+bx]
    call rd_xy
    mov [rc_tmp], ax
    mov [rc_tmp+2], dx
    call rd_xy
    inc ax
    inc dx
    mov [rc_tmp+4], ax
    mov [rc_tmp+6], dx
    pop ax
    invoke FillRect, word [g_hdc], ds, rc_tmp, ax
    jmp .next
.done:
    pop di
    pop si
    ret

; rd_xy: reads x,y bytes at SI -> AX = x, DX = y (scaled + origin)
rd_xy:
    mov cl, [g_shift]
    lodsb
    xor ah, ah
    shr ax, cl
    add ax, [g_ox]
    push ax
    lodsb
    xor ah, ah
    shr ax, cl
    add ax, [g_oy]
    mov dx, ax
    pop ax
    ret

; map colour AL for disabled drawing
dis_map:
    cmp byte [g_dis], 0
    je .r
    cmp al, C_BLACK
    jne .a
    mov al, C_DGREY
    ret
.a: cmp al, C_DGREY
    jne .b
    mov al, C_LIGHT
    ret
.b: cmp al, C_NAVY
    jne .r
    mov al, C_DGREY
.r: ret

sel_brush:
    cmp al, C_NONE
    jne .c
    mov ax, [nullbrush]
    jmp .s
.c: call dis_map
    xor ah, ah
    mov bx, ax
    shl bx, 1
    mov ax, [brushes+bx]
.s: invoke SelectObject, word [g_hdc], ax
    ret

sel_pen:
    cmp al, C_NONE
    jne .c
    mov ax, [nullpen]
    jmp .s
.c: call dis_map
    xor ah, ah
    mov bx, ax
    shl bx, 1
    mov ax, [pens+bx]
.s: invoke SelectObject, word [g_hdc], ax
    ret

; shape_at: SI = shape, AX = x, BX = y, CL = shift
shape_at:
    mov [g_ox], ax
    mov [g_oy], bx
    mov [g_shift], cl
    jmp draw_shape

; kind_shape: AL = kind -> SI = 32px icon shape
kind_shape:
    xor ah, ah
    mov bx, ax
    shl bx, 1
    mov si, [kind_shapes+bx]
    ret

; text helpers ---------------------------------------------------------------
; set_text: AL = colour index for text, transparent background
set_text:
    xor ah, ah
    mov bx, ax
    shl bx, 2
    push bx
    invoke SetBkMode, word [g_hdc], TRANSPARENT
    pop bx
    invoke SetTextColor, word [g_hdc], word [colortab+bx+2], word [colortab+bx]
    ret

; draw_text: SI = string, AX=x1 BX=y1 CX=x2 DX=y2, [dt_fmt] = DrawText flags
draw_text:
    mov [rc_tmp], ax
    mov [rc_tmp+2], bx
    mov [rc_tmp+4], cx
    mov [rc_tmp+6], dx
    invoke DrawText, word [g_hdc], ds, si, -1, ds, rc_tmp, word [dt_fmt]
    ret

; text_width: SI = string -> AX = width in pixels (current font)
text_width:
    push cx
    call strlen
    invoke GetTextExtent, word [g_hdc], ds, si, cx
    pop cx
    ret

section .data
; COLORREF table: low word, high word (0x00BBGGRR)
colortab:
    dw 0000h, 0000h       ; black
    dw 0FFFFh, 00FFh      ; white
    dw 0C0C0h, 00C0h      ; grey
    dw 8080h, 0080h       ; dark grey
    dw 0000h, 0080h       ; navy
    dw 00FFh, 0000h       ; red
    dw 0DFDFh, 00DFh      ; light grey
    dw 0FF00h, 0000h      ; green
    dw 8000h, 00FFh       ; sky blue (0,128,255)
    dw 8000h, 0000h       ; dark green
col_folder:
    dw 0DFDFh, 00DFh      ; folder face  (light violet with 256+ colours)
    dw 8080h, 0080h       ; folder line  (violet with 256+ colours)
col_sel:                  ; background + text, set by apply_colour
    dw 0DCC0h, 00C0h, 0, 0    ; selected files
    dw 0DCC0h, 00C0h, 0, 0    ; devices (left panel)
    dw 0DCC0h, 00C0h, 0, 0    ; places (left panel)
    dw 0DCC0h, 00C0h, 0, 0    ; active split panel header
; logical palette used on 256-colour (palette) displays
logpal:
    dw 0300h, 2
    db VIO_R, VIO_G, VIO_B, 0
    db VIOD_R, VIOD_G, VIOD_B, 0

kind_shapes dw I_DIR, I_PDF, I_DOC, I_EXE, I_TXT, I_IMG

; ---- 32 px icons ---------------------------------------------------------------
I_DIR:  db 5, C_FOLDER, 1,4, 11,26
        db 5, C_FOLDER, 12,5, 12,6
        db 5, C_FOLDER, 12,7, 30,26
        db 2, C_NONE, C_BLACK, 6, 0,3, 11,3, 13,6, 31,6, 31,27, 0,27
        db 3, C_FOLDERL, 1,10, 31,10
        db 0
%macro PAGE 0
        db 2, C_WHITE, C_BLACK, 5, 2,0, 21,0, 29,8, 29,31, 2,31
        db 2, C_GREY, C_BLACK, 3, 21,0, 21,8, 29,8
%endmacro
I_PDF:  PAGE
        db 3, C_DGREY, 6,6, 19,6
        db 3, C_DGREY, 6,10, 25,10
        db 3, C_DGREY, 6,14, 25,14
        db 1, C_RED, C_RED, 5,18, 26,26
        db 0
I_DOC:  PAGE
        db 3, C_NAVY, 6,7, 19,7
        db 3, C_NAVY, 6,11, 26,11
        db 3, C_NAVY, 6,15, 26,15
        db 3, C_NAVY, 6,19, 26,19
        db 3, C_NAVY, 6,23, 21,23
        db 0
I_TXT:  PAGE
        db 3, C_DGREY, 6,7, 19,7
        db 3, C_DGREY, 6,11, 26,11
        db 3, C_DGREY, 6,15, 26,15
        db 3, C_DGREY, 6,19, 26,19
        db 3, C_DGREY, 6,23, 21,23
        db 0
I_EXE:  db 1, C_WHITE, C_BLACK, 0,2, 31,29
        db 1, C_NAVY, C_NAVY, 1,3, 30,8
        db 1, C_GREY, C_BLACK, 4,12, 14,25
        db 3, C_DGREY, 18,14, 29,14
        db 3, C_DGREY, 18,18, 29,18
        db 3, C_DGREY, 18,22, 26,22
        db 0
I_IMG:  PAGE
        db 1, C_BLUE, C_BLACK, 5,7, 26,24
        db 2, C_DGREEN, C_DGREEN, 5, 6,24, 12,14, 17,20, 21,16, 26,24
        db 0

; ---- 16 px glyphs (toolbar, sidebar) -------------------------------------------------
G_BACK:  db 2, C_DGREY, C_BLACK, 7, 6,0, 6,3, 14,3, 14,9, 6,9, 6,12, 0,6, 0
G_FWD:   db 2, C_DGREY, C_BLACK, 7, 8,0, 8,3, 0,3, 0,9, 8,9, 8,12, 14,6, 0
G_UP:    db 2, C_DGREY, C_BLACK, 7, 6,0, 12,6, 9,6, 9,14, 3,14, 3,6, 0,6, 0
G_COPY:  db 1, C_WHITE, C_BLACK, 1,1, 9,11
         db 1, C_WHITE, C_BLACK, 6,4, 14,14
         db 3, C_NAVY, 8,8, 13,8
         db 3, C_NAVY, 8,10, 13,10
         db 3, C_NAVY, 8,12, 12,12, 0
G_MOVE:  db 1, C_WHITE, C_BLACK, 1,1, 9,11
         db 2, C_RED, C_BLACK, 7, 8,8, 11,8, 11,5, 15,9, 11,13, 11,10, 8,10, 0
G_DEL:   db 2, C_RED, C_RED, 4, 1,3, 3,1, 13,11, 11,13
         db 2, C_RED, C_RED, 4, 11,1, 13,3, 3,13, 1,11, 0
G_NEWDIR: db 5, C_FOLDER, 1,4, 5,12
         db 5, C_FOLDER, 6,6, 11,12
         db 2, C_NONE, C_BLACK, 6, 0,3, 5,3, 6,5, 12,5, 12,13, 0,13
         db 1, C_BLACK, C_BLACK, 12,0, 13,6
         db 1, C_BLACK, C_BLACK, 10,2, 15,3, 0
G_ICONS: db 1, C_NAVY, C_NAVY, 1,1, 5,5
         db 1, C_NAVY, C_NAVY, 9,1, 13,5
         db 1, C_NAVY, C_NAVY, 1,9, 5,13
         db 1, C_NAVY, C_NAVY, 9,9, 13,13, 0
G_DETAILS: db 1, C_NAVY, C_NAVY, 1,1, 3,2
         db 1, C_NAVY, C_NAVY, 6,1, 13,2
         db 1, C_NAVY, C_NAVY, 1,6, 3,7
         db 1, C_NAVY, C_NAVY, 6,6, 13,7
         db 1, C_NAVY, C_NAVY, 1,11, 3,12
         db 1, C_NAVY, C_NAVY, 6,11, 13,12, 0
G_SPLIT: db 1, C_WHITE, C_BLACK, 0,0, 15,13
         db 1, C_NAVY, C_NAVY, 1,1, 14,3
         db 3, C_BLACK, 8,4, 8,13, 0
G_SEARCH: db 4, C_WHITE, C_BLACK, 1,1, 9,9
         db 2, C_BLACK, C_BLACK, 4, 8,9, 9,8, 14,13, 13,14, 0
G_CLOSE: db 2, C_BLACK, C_BLACK, 4, 0,1, 1,0, 7,6, 6,7
         db 2, C_BLACK, C_BLACK, 4, 6,0, 7,1, 1,7, 0,6, 0
G_HDD:   db 1, C_GREY, C_BLACK, 0,2, 15,10
         db 1, C_GREEN, C_GREEN, 12,7, 13,8, 0
G_FLOPPY: db 1, C_GREY, C_BLACK, 0,2, 15,10
         db 1, C_BLACK, C_BLACK, 3,5, 12,6, 0
G_CDROM: db 1, C_GREY, C_BLACK, 0,2, 15,10
         db 4, C_WHITE, C_BLACK, 5,3, 10,8, 0
G_NET:   db 1, C_GREY, C_BLACK, 0,1, 15,9
         db 3, C_BLACK, 4,10, 4,13
         db 3, C_BLACK, 12,10, 12,13
         db 3, C_BLACK, 3,13, 14,13, 0
G_SDIR:  db 5, C_FOLDER, 1,2, 5,11
         db 5, C_FOLDER, 6,4, 14,11
         db 2, C_NONE, C_BLACK, 6, 0,1, 5,1, 6,3, 15,3, 15,12, 0,12, 0
G_WASTE: db 2, C_GREY, C_BLACK, 4, 3,3, 13,3, 12,14, 4,14
         db 3, C_BLACK, 2,3, 15,3
         db 3, C_BLACK, 6,1, 11,1
         db 3, C_DGREY, 6,5, 6,13
         db 3, C_DGREY, 10,5, 10,13, 0

section .bss
hpal      resw 1
selmode   resb NTARGETS
          resb 1
selrgb    resw 2*NTARGETS
fold_def  resw 4
palent    resb 8
color_bits resw 1
rastercaps resw 1
brushes   resw NCOLORS
pens      resw NCOLORS
nullbrush resw 1
nullpen   resw 1
hfont     resw 1
hfontb    resw 1
g_hdc     resw 1
g_ox      resw 1
g_oy      resw 1
g_shift   resb 1
g_dis     resb 1
fillcol   resb 1
col_tl    resb 1
col_br    resb 1
btn_dn    resb 1
sh_op     resb 1
          resb 1
sh_x1     resw 1
sh_y1     resw 1
sh_n      resw 1
bv_x2     resw 1
bv_y2     resw 1
dt_fmt    resw 1
rc_tmp    resw 4
ptbuf     resw 32
