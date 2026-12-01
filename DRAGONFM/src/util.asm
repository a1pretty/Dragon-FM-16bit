; ---------------------------------------------------------------------------
; util.asm - strings, numbers, dates, paths
; ---------------------------------------------------------------------------
section .text

; strlen: SI = string -> CX = length
strlen:
    push di
    push ax
    push es
    push ds
    pop es
    mov di, si
    xor al, al
    mov cx, 0FFFFh
    repne scasb
    not cx
    dec cx
    pop es
    pop ax
    pop di
    ret

; strcpy: SI -> DI ; returns DI pointing at the terminating 0 (SI preserved)
strcpy:
    push si
.l: lodsb
    mov [di], al
    or al, al
    jz .e
    inc di
    jmp .l
.e: pop si
    ret

; strcpy_n: copy at most CX-1 chars SI -> DI, always terminates
strcpy_n:
    push si
    dec cx
.l: jcxz .e
    lodsb
    or al, al
    jz .e
    mov [di], al
    inc di
    dec cx
    jmp .l
.e: mov byte [di], 0
    pop si
    ret

; strend: DI = string -> DI at terminator
strend:
    cmp byte [di], 0
    je .e
    inc di
    jmp strend
.e: ret

; strcat: append SI to string at DI ; DI -> new terminator
strcat:
    call strend
    jmp strcpy

; streq: SI, DI -> ZF set if equal (case insensitive)
streq:
    push si
    push di
.l: mov al, [si]
    mov ah, [di]
    call upcase_al
    xchg al, ah
    call upcase_al
    cmp al, ah
    jne .ne
    or al, al
    jz .eq
    inc si
    inc di
    jmp .l
.eq: xor al, al            ; ZF=1
.ne: pop di
    pop si
    ret

upcase_al:
    cmp al, 'a'
    jb .r
    cmp al, 'z'
    ja .r
    sub al, 20h
.r: ret

; strupr: uppercase string at SI in place
strupr:
    push si
.l: mov al, [si]
    or al, al
    jz .e
    call upcase_al
    mov [si], al
    inc si
    jmp .l
.e: pop si
    ret

; ---------------------------------------------------------------------------
; path helpers - paths are absolute "X:\DIR\SUB", root is "X:\"
; ---------------------------------------------------------------------------

; path_join: DI = buffer holding a directory path, SI = name
;            appends "\name" (no doubled backslash) ; DI -> terminator
path_join:
    call strend
    cmp byte [di-1], '\'
    je .n
    mov byte [di], '\'
    inc di
.n: jmp strcpy

; path_parent: SI = path ; truncates to parent. CF=1 if already root
path_parent:
    push di
    mov di, si
    call strend
    cmp di, si
    je .root
    cmp byte [di-1], '\'
    jne .scan
    ; "X:\" -> already root
    lea ax, [si+3]
    cmp di, ax
    jbe .root
.scan:
    dec di
    cmp di, si
    jbe .root
    cmp byte [di], '\'
    jne .scan
    ; DI at last backslash
    lea ax, [si+2]
    cmp di, ax
    jne .cut
    inc di                  ; keep "X:\"
.cut:
    mov byte [di], 0
    pop di
    clc
    ret
.root:
    pop di
    stc
    ret

; path_name: SI = path -> SI points at the last component
path_name:
    push di
    mov di, si
.l: mov al, [di]
    or al, al
    jz .e
    inc di
    cmp al, '\'
    jne .l
    mov si, di
    jmp .l
.e: pop di
    ret

; path_is_root: SI -> ZF=1 if path is "X:\"
path_is_root:
    cmp byte [si+2], '\'
    jne .r
    cmp byte [si+3], 0
.r: ret

; path_is_inside: SI = candidate, DI = folder -> CF=1 if SI == DI or SI is below DI
path_is_inside:
    push si
    push di
.l: mov al, [di]
    or al, al
    jz .end
    mov ah, [si]
    cmp al, ah
    jne .no
    inc si
    inc di
    jmp .l
.end:
    mov al, [si]
    or al, al
    jz .yes
    cmp al, '\'
    je .yes
    cmp byte [di-1], '\'
    je .yes
.no: pop di
    pop si
    clc
    ret
.yes:
    pop di
    pop si
    stc
    ret

; ---------------------------------------------------------------------------
; numbers
; ---------------------------------------------------------------------------

; utoa32: DX:AX -> decimal at DI ; DI -> terminator
utoa32:
    push bx
    push cx
    push si
    mov si, sp
    mov cx, 10
.d: mov bx, ax              ; divide DX:AX by 10
    mov ax, dx
    xor dx, dx
    div cx
    xchg ax, bx
    div cx                  ; AX = low quotient, DX = remainder
    push dx
    mov dx, bx
    or bx, ax
    jnz .d
.o: pop ax
    add al, '0'
    mov [di], al
    inc di
    cmp sp, si
    jne .o
    mov byte [di], 0
    pop si
    pop cx
    pop bx
    ret

; utoa16: AX -> decimal at DI
utoa16:
    xor dx, dx
    jmp utoa32

; utoa32c: DX:AX -> decimal with thousands separators at DI
utoa32c:
    push si
    push bx
    push di
    mov di, numtmp
    call utoa32
    mov si, numtmp
    call strlen             ; CX = digit count
    pop di
    mov bx, cx
.l: lodsb
    or al, al
    jz .e
    mov [di], al
    inc di
    dec bx
    jz .l
    mov ax, bx
    mov cl, 3
    div cl
    or ah, ah
    jnz .l
    mov byte [di], ','
    inc di
    jmp .l
.e: mov byte [di], 0
    pop bx
    pop si
    ret

; fmt_size: DX:AX bytes -> "84 KB" / "1.2 MB" / "3.4 GB" at DI
fmt_size:
    push si
    push bx
    add ax, 1023
    adc dx, 0
    call shr10              ; DX:AX = KB (rounded up)
    or dx, dx
    jnz .big
    cmp ax, 1024
    jae .big
    call utoa16
    mov si, s_kb
    call strcpy
    jmp .done
.big:
    mov bx, s_mb
    cmp dx, 16              ; >= 1 GB ?
    jb .t
    call shr10              ; DX:AX = MB
    mov bx, s_gb
.t: call print_tenths
.done:
    pop bx
    pop si
    ret

; shr10: DX:AX >>= 10
shr10:
    mov cx, 10
.l: shr dx, 1
    rcr ax, 1
    loop .l
    ret

; print_tenths: DX:AX value -> "value/1024" with one decimal + suffix BX at DI
print_tenths:
    call mul10_32
    add ax, 512
    adc dx, 0
    call shr10              ; DX:AX = tenths
    call div10_32           ; DX:AX = whole, CX = tenth
    push cx
    call utoa32
    pop ax
    mov byte [di], '.'
    inc di
    add al, '0'
    mov [di], al
    inc di
    push si
    mov si, bx
    call strcpy
    pop si
    ret

; mul10_32: DX:AX *= 10
mul10_32:
    push bx
    push cx
    mov bx, ax
    mov cx, dx
    shl ax, 1
    rcl dx, 1
    shl ax, 1
    rcl dx, 1
    add ax, bx
    adc dx, cx
    shl ax, 1
    rcl dx, 1
    pop cx
    pop bx
    ret

; div10_32: DX:AX /= 10 ; CX = remainder
div10_32:
    push bx
    mov cx, 10
    mov bx, ax
    mov ax, dx
    xor dx, dx
    div cx
    xchg ax, bx
    div cx
    mov cx, dx
    mov dx, bx
    pop bx
    ret

; fmt_date: AX = DOS date, DX = DOS time -> "dd/mm/yy hh:mm" at DI
fmt_date:
    push bx
    mov bx, ax
    and ax, 1Fh
    call two_digits
    mov byte [di], '/'
    inc di
    mov ax, bx
    shr ax, 5
    and ax, 0Fh
    call two_digits
    mov byte [di], '/'
    inc di
    mov ax, bx
    shr ax, 9
    add ax, 80
    push dx
    xor dx, dx
    mov cx, 100
    div cx
    mov ax, dx
    pop dx
    call two_digits
    mov byte [di], ' '
    inc di
    mov bx, dx
    mov ax, bx
    shr ax, 11
    call two_digits
    mov byte [di], ':'
    inc di
    mov ax, bx
    shr ax, 5
    and ax, 3Fh
    call two_digits
    mov byte [di], 0
    pop bx
    ret

; two_digits: AX (0..99) -> 2 chars at DI
two_digits:
    push dx
    push cx
    xor dx, dx
    mov cx, 10
    div cx
    add al, '0'
    add dl, '0'
    mov [di], al
    mov [di+1], dl
    add di, 2
    pop cx
    pop dx
    ret

; ---------------------------------------------------------------------------
; message boxes
; ---------------------------------------------------------------------------

; msgbox: SI = text, AX = style -> AX = result
msgbox:
    push ax
    mov ax, [hwnd_main]
    pop cx
    invoke MessageBox, ax, ds, si, ds, s_appname, cx
    ret

; error_box: SI = message prefix, DI = path (or 0), AX = DOS error,
;            BX = 1 for OK + Cancel buttons -> AX = IDOK / IDCANCEL
error_box:
    push si
    push di
    push bx
    push ax
    push di
    mov di, msgbuf
    call strcpy
    pop si
    or si, si
    jz .np
    mov byte [di], ' '
    inc di
    call strcpy
.np:
    mov si, s_crlf2
    call strcpy
    pop ax
    call dos_reason
    call strcpy
    pop bx
    mov ax, MB_OK | MB_ICONEXCLAMATION
    or bx, bx
    jz .one
    mov ax, MB_OKCANCEL | MB_ICONEXCLAMATION
.one:
    mov si, msgbuf
    call msgbox
    pop di
    pop si
    ret

; dos_reason: AX = DOS error code -> SI = text
dos_reason:
    mov si, err_table
.l: mov cx, [si]
    or cx, cx
    jz .def
    cmp cx, ax
    je .f
    add si, 4
    jmp .l
.f: mov si, [si+2]
    ret
.def:
    mov si, e_generic
    ret

section .data
s_kb      db " KB",0
s_mb      db " MB",0
s_gb      db " GB",0
s_crlf2   db 13,10,13,10,0
err_table:
    dw 2, e_notfound
    dw 3, e_pathnf
    dw 4, e_toomany
    dw 5, e_access
    dw 15, e_drive
    dw 16, e_curdir
    dw 17, e_samedev
    dw 18, e_notfound
    dw 19, e_wprotect
    dw 21, e_notready
    dw 29, e_write
    dw 30, e_read
    dw 32, e_sharing
    dw 39, e_full
    dw 80, e_exists
    dw 82, e_cantmake
    dw 1000, e_inside
    dw 1001, e_same
    dw 1002, e_toolong
    dw 0
e_notfound db "The file or folder was not found.",0
e_pathnf   db "The path was not found.",0
e_toomany  db "Too many files are open.",0
e_access   db "Access denied. The item may be read-only, in use, or a folder that is not empty.",0
e_drive    db "The drive is not valid.",0
e_curdir   db "A folder in use cannot be removed.",0
e_samedev  db "Not the same drive.",0
e_wprotect db "The disk is write-protected.",0
e_notready db "The drive is not ready. Insert a disk and try again.",0
e_write    db "A write error occurred.",0
e_read     db "A read error occurred.",0
e_sharing  db "The file is in use by another program.",0
e_full     db "The disk is full.",0
e_exists   db "An item with that name already exists.",0
e_cantmake db "The item could not be created.",0
e_inside   db "A folder cannot be copied or moved into itself.",0
e_same     db "The source and destination are the same.",0
e_toolong  db "The path is too long.",0
e_generic  db "The operation could not be completed.",0

section .bss
numtmp  resb 16
msgbuf  resb 320
