; ---------------------------------------------------------------------------
; DragonFM - definitions, Windows constants and macros
; Assembled with NASM, linked into a Win16 NE file by build/ne.py
;
; Register convention for DragonFM's own near routines (same as the
; Windows API): AX BX CX DX ES are scratch, SI DI BP DS are preserved.
; DS = SS = DGROUP everywhere.
; ---------------------------------------------------------------------------

; ---- call a Windows API (PASCAL: arguments pushed left to right) ----------
%macro invoke 1-*
%rep %0-1
%rotate 1
    push %1
%endrep
%rotate 1
    call far [imp_%1]
%endmacro

%macro apicall 1
    call far [imp_%1]
%endmacro

; push a COLORREF (RGB) as a far/dword argument
%define RGBHI(r,g,b) (b)
%define RGBLO(r,g,b) ((g)*256+(r))

; ---- callback prolog/epilog ("smart callback": DS loaded from SS) ---------
; frame: [bp+6] lParam lo  [bp+8] lParam hi  [bp+10] wParam
;        [bp+12] msg       [bp+14] hwnd
; locals start at [bp-8]
%define P_HWND   word [bp+14]
%define P_MSG    word [bp+12]
%define P_WPARAM word [bp+10]
%define P_LPLO   word [bp+6]
%define P_LPHI   word [bp+8]

%macro CBPROLOG 1
    inc bp
    push bp
    mov bp, sp
    push ds
    mov ax, ss
    mov ds, ax
    push si
    push di
%if %1 > 0
    sub sp, %1
%endif
%endmacro

%macro CBEPILOG 0
    lea sp, [bp-6]
    pop di
    pop si
    pop ds
    pop bp
    dec bp
    retf 10
%endmacro

; ---- Windows messages --------------------------------------------------------
WM_CREATE        equ 0001h
WM_DESTROY       equ 0002h
WM_SIZE          equ 0005h
WM_SETFOCUS      equ 0007h
WM_KILLFOCUS     equ 0008h
WM_PAINT         equ 000Fh
WM_CLOSE         equ 0010h
WM_ERASEBKGND    equ 0014h
WM_SETCURSOR     equ 0020h
WM_GETMINMAXINFO equ 0024h
WM_KEYDOWN       equ 0100h
WM_CHAR          equ 0102h
WM_SYSKEYDOWN    equ 0104h
WM_INITDIALOG    equ 0110h
WM_DRAWITEM      equ 002Bh
WM_WININICHANGE  equ 001Ah
WM_QUERYNEWPALETTE equ 030Fh
WM_PALETTECHANGED equ 0311h
BS_OWNERDRAW     equ 000Bh
ODS_SELECTED     equ 0001h
ODS_DISABLED     equ 0004h
WM_COMMAND       equ 0111h
WM_VSCROLL       equ 0115h
WM_INITMENUPOPUP equ 0117h
WM_MOUSEMOVE     equ 0200h
WM_LBUTTONDOWN   equ 0201h
WM_LBUTTONUP     equ 0202h
WM_LBUTTONDBLCLK equ 0203h
WM_RBUTTONDOWN   equ 0204h
WM_RBUTTONUP     equ 0205h
WM_USER          equ 0400h
STM_SETICON      equ WM_USER+0
EM_SETSEL        equ WM_USER+1
EM_LIMITTEXT     equ WM_USER+21

; ---- styles ------------------------------------------------------------------
WS_OVERLAPPEDWINDOW_HI equ 00CFh
WS_CHILD_HI      equ 4000h
WS_VISIBLE_HI    equ 1000h
WS_CLIPCHILDREN_HI equ 0200h
WS_VSCROLL_HI    equ 0020h
CS_VREDRAW       equ 1
CS_HREDRAW       equ 2
CS_DBLCLKS       equ 8

SW_HIDE          equ 0
SW_SHOWNORMAL    equ 1
SW_SHOW          equ 5

SB_VERT          equ 1
SB_LINEUP        equ 0
SB_LINEDOWN      equ 1
SB_PAGEUP        equ 2
SB_PAGEDOWN      equ 3
SB_THUMBPOSITION equ 4
SB_THUMBTRACK    equ 5
SB_TOP           equ 6
SB_BOTTOM        equ 7

MF_STRING        equ 0000h
MF_GRAYED        equ 0001h
MF_CHECKED       equ 0008h
MF_POPUP         equ 0010h
MF_SEPARATOR     equ 0800h
TPM_RIGHTBUTTON  equ 0002h

MB_OK            equ 0000h
MB_OKCANCEL      equ 0001h
MB_YESNO         equ 0004h
MB_ICONHAND      equ 0010h
MB_ICONQUESTION  equ 0020h
MB_ICONEXCLAMATION equ 0030h
MB_ICONINFO      equ 0040h
IDOK             equ 1
IDCANCEL         equ 2
IDYES            equ 6
IDNO             equ 7

DT_LEFT          equ 0000h
DT_CENTER        equ 0001h
DT_RIGHT         equ 0002h
DT_VCENTER       equ 0004h
DT_SINGLELINE    equ 0020h
DT_NOPREFIX      equ 0800h
DT_TEXT          equ DT_SINGLELINE | DT_VCENTER | DT_NOPREFIX

VK_BACK   equ 08h
VK_TAB    equ 09h
VK_RETURN equ 0Dh
VK_SHIFT  equ 10h
VK_CONTROL equ 11h
VK_PRIOR  equ 21h
VK_NEXT   equ 22h
VK_END    equ 23h
VK_HOME   equ 24h
VK_LEFT   equ 25h
VK_UP     equ 26h
VK_RIGHT  equ 27h
VK_DOWN   equ 28h
VK_DELETE equ 2Eh
VK_F2     equ 71h
VK_F3     equ 72h
VK_F5     equ 74h
VK_F7     equ 76h

GMEM_MOVEABLE    equ 0002h
GMEM_ZEROINIT    equ 0040h
GHND             equ 0042h

TRANSPARENT      equ 1
NULL_BRUSH       equ 5
NULL_PEN         equ 8
ANSI_VAR_FONT    equ 12
SYSTEM_FONT      equ 13
IDC_ARROW        equ 32512
IDC_WAIT         equ 32514
IDI_QUESTION     equ 32514
IDI_EXCLAMATION  equ 32515
IDI_ASTERISK     equ 32516
COLOR_BTNFACE    equ 15

PM_REMOVE        equ 1

; ---- DOS -----------------------------------------------------------------------
A_RDONLY  equ 01h
A_HIDDEN  equ 02h
A_SYSTEM  equ 04h
A_LABEL   equ 08h
A_DIR     equ 10h
A_ARCH    equ 20h

; DTA layout
DTA_ATTR  equ 21
DTA_TIME  equ 22
DTA_DATE  equ 24
DTA_SIZE  equ 26
DTA_NAME  equ 30
DTA_LEN   equ 44

; ---- entry record (32 bytes) in a pane's far entry block ---------------------
E_NAME    equ 0      ; 13 bytes
E_ATTR    equ 13
E_SEL     equ 14
E_KIND    equ 15
E_SIZE    equ 16     ; dword
E_TIME    equ 20
E_DATE    equ 22
E_LEN     equ 32
E_SHIFT   equ 5

MAX_ENTRIES equ 2000

; icon kinds
K_DIR  equ 0
K_PDF  equ 1
K_DOC  equ 2
K_EXE  equ 3
K_TXT  equ 4
K_IMG  equ 5

; ---- pane structure ------------------------------------------------------------
PATHLEN    equ 80
HISTMAX    equ 8
PN_HWND    equ 0
PN_PATH    equ 2                      ; PATHLEN
PN_HMEM    equ PN_PATH+PATHLEN        ; global handle of entries
PN_SEG     equ PN_HMEM+2              ; selector of entries
PN_CAP     equ PN_SEG+2
PN_COUNT   equ PN_CAP+2
PN_TOP     equ PN_COUNT+2             ; first visible row
PN_FOCUS   equ PN_TOP+2
PN_ANCHOR  equ PN_FOCUS+2
PN_COLS    equ PN_ANCHOR+2            ; columns in icon view
PN_ROWS    equ PN_COLS+2              ; visible rows
PN_W       equ PN_ROWS+2
PN_H       equ PN_W+2
PN_FILTER  equ PN_H+2                 ; 14 bytes
PN_HPOS    equ PN_FILTER+14
PN_HCNT    equ PN_HPOS+2
PN_HIST    equ PN_HCNT+2              ; HISTMAX*PATHLEN
PN_SIZE    equ PN_HIST+HISTMAX*PATHLEN

; ---- layout --------------------------------------------------------------------
TB_H       equ 32
STATUS_H   equ 24
SIDE_W     equ 164
HDR_H      equ 20
CELL_W     equ 96
CELL_H     equ 64
ROW_H      equ 18
BTN_W      equ 26
BTN_H      equ 24
NBTN       equ 11

; ---- colour indices (brush/pen tables) -------------------------------------------
C_BLACK  equ 0
C_WHITE  equ 1
C_GREY   equ 2
C_DGREY  equ 3
C_NAVY   equ 4
C_RED    equ 5
C_LIGHT  equ 6
C_GREEN  equ 7
C_BLUE   equ 8
C_DGREEN equ 9
C_FOLDER equ 10
C_FOLDERL equ 11
C_SEL    equ 12
C_SELTXT equ 13
C_DEV    equ 14
C_DEVTXT equ 15
C_PLC    equ 16
C_PLCTXT equ 17
C_PNL    equ 18
C_PNLTXT equ 19
NCOLORS  equ 20
NTARGETS equ 5            ; files, devices, places, panel, folders
T_FOLDERS equ 4
C_NONE   equ 0FFh

; ---- dialog resources -----------------------------------------------------------
IDD_PROGRESS equ 1
IDD_DELETE   equ 2
IDD_MOVE     equ 3
IDD_NEWDIR   equ 4
IDD_REPLACE  equ 5
IDD_PROPS    equ 6
IDD_FILTER   equ 7
IDD_ABOUT    equ 8
IDC_TEXT1    equ 100
IDC_TEXT2    equ 101
IDC_EDIT     equ 102
IDC_CHECK    equ 103
IDC_BAR      equ 104
IDC_YESALL   equ 105
IDC_TEXT3    equ 106
IDC_TEXT4    equ 107
IDC_TEXT5    equ 108
IDC_ICON     equ 109
IDC_RO       equ 110
IDC_HID      equ 111
IDC_ARC      equ 112
IDC_SYS      equ 113

; ---- commands (menus, toolbar, keys) -------------------------------------------
CMD_OPEN      equ 300
CMD_OPENSPLIT equ 301
CMD_CUT       equ 302
CMD_COPY      equ 303
CMD_PASTE     equ 304
CMD_DELETE    equ 305
CMD_RENAME    equ 306
CMD_PROPS     equ 307
CMD_NEWFOLDER equ 308
CMD_SELALL    equ 309
CMD_REFRESH   equ 310
CMD_ICONS     equ 311
CMD_DETAILS   equ 312
CMD_SPLIT     equ 313
CMD_BACK      equ 314
CMD_FWD       equ 315
CMD_UP        equ 316
CMD_EXIT      equ 317
CMD_ABOUT     equ 318
CMD_SORTNAME  equ 319
CMD_SORTTYPE  equ 320
CMD_SORTSIZE  equ 321
CMD_SORTDATE  equ 322
CMD_HIDDEN    equ 323
CMD_FILTER    equ 324
CMD_COPYTO    equ 325
CMD_MOVETO    equ 326
CMD_SENDA     equ 327
CMD_SENDWASTE equ 328
CMD_DOSPROMPT equ 329
CMD_WASTEBIN  equ 330
CMD_NEWTEXT   equ 331
CMD_OTHERCOPY equ 332
CMD_OTHERMOVE equ 333
CMD_NOTEPAD   equ 334
CMD_CLOSESPLIT equ 335
CMD_SWITCHPANE equ 336
CMD_ADDPLACE  equ 337
CMD_SORTREV   equ 338
CMD_ASSOC     equ 339
CMD_REMPLACE  equ 340
CMD_SELDEF    equ 341
CMD_SELSYS    equ 342
CMD_SELPICK   equ 343
CMD_DEVDEF    equ 344
CMD_DEVSYS    equ 345
CMD_DEVPICK   equ 346
CMD_PLCDEF    equ 347
CMD_PLCSYS    equ 348
CMD_PLCPICK   equ 349
CMD_PNLDEF    equ 350
CMD_PNLSYS    equ 351
CMD_PNLPICK   equ 352
CMD_FLDDEF    equ 353
CMD_FLDSYS    equ 354
CMD_FLDPICK   equ 355
CMD_RESETSYS  equ 356
CMD_RESETDEF  equ 357
IDD_ASSOC    equ 9

; job operations
OP_COPY   equ 1
OP_MOVE   equ 2
OP_DELETE equ 3
OP_WASTE  equ 4

; ---- drawing macros (see gfx.asm) ----
; FILL x1,y1,x2,y2,colour -> fill
%macro FILL 5
    mov byte [fillcol], %5
    mov ax, %1
    mov bx, %2
    mov cx, %3
    mov dx, %4
    call fill
%endmacro

%macro BEVEL 6
    mov byte [col_tl], %5
    mov byte [col_br], %6
    mov ax, %1
    mov bx, %2
    mov cx, %3
    mov dx, %4
    call bevel
%endmacro

