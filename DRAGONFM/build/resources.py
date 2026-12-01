"""Resources for DRAGONFM.EXE: program icon and dialog templates.

Dialog templates use the Windows 3.x binary DLGTEMPLATE format with
DS_SETFONT (MS Sans Serif 8), in dialog units.  IDs here must match the
IDD_* / IDC_* equates in DRAGONFM.ASM.
"""
import struct

RT_ICON, RT_DIALOG, RT_GROUP_ICON = 3, 5, 14

# ---- window styles ---------------------------------------------------------
WS_POPUP, WS_CHILD, WS_VISIBLE = 0x80000000, 0x40000000, 0x10000000
WS_CAPTION, WS_SYSMENU, WS_BORDER = 0x00C00000, 0x00080000, 0x00800000
WS_TABSTOP, WS_GROUP = 0x00010000, 0x00020000
DS_MODALFRAME, DS_SETFONT = 0x80, 0x40
ES_AUTOHSCROLL, ES_UPPERCASE = 0x80, 0x08
BS_PUSHBUTTON, BS_DEFPUSHBUTTON, BS_AUTOCHECKBOX = 0, 1, 3
SS_LEFT, SS_ICON, SS_LEFTNOWORDWRAP = 0, 3, 0xC
SS_BLACKFRAME = 7

BUTTON, EDIT, STATIC = 0x80, 0x81, 0x82

DLG_STYLE = WS_POPUP | WS_CAPTION | WS_SYSMENU | DS_MODALFRAME | DS_SETFONT


def _sz(s):
    return s.encode("latin-1") + b"\0"


def dialog(caption, w, h, items, style=DLG_STYLE):
    out = struct.pack("<IBHHHH", style, len(items), 0, 0, w, h)
    out += b"\0" + b"\0" + _sz(caption)          # no menu, default class
    out += struct.pack("<H", 8) + _sz("MS Sans Serif")
    for cls, text, cid, x, y, cw, ch, st in items:
        out += struct.pack("<HHHHHI", x, y, cw, ch, cid, WS_CHILD | WS_VISIBLE | st)
        out += bytes([cls]) if isinstance(cls, int) else _sz(cls)
        out += _sz(text) + b"\0"
    return out


def label(text, x, y, w, h=8, cid=-1):
    return (STATIC, text, cid & 0xFFFF, x, y, w, h, SS_LEFTNOWORDWRAP)


def button(text, cid, x, y, w=50, h=14, default=False):
    return (BUTTON, text, cid, x, y, w, h,
            WS_TABSTOP | (BS_DEFPUSHBUTTON if default else BS_PUSHBUTTON))


def check(text, cid, x, y, w, h=10):
    return (BUTTON, text, cid, x, y, w, h, WS_TABSTOP | BS_AUTOCHECKBOX)


def edit(cid, x, y, w, h=12, extra=0):
    return (EDIT, "", cid, x, y, w, h, WS_TABSTOP | WS_BORDER | ES_AUTOHSCROLL | extra)


# control ids shared with the assembly source
IDOK, IDCANCEL, IDYES, IDNO = 1, 2, 6, 7
IDC_TEXT1, IDC_TEXT2, IDC_EDIT, IDC_CHECK, IDC_BAR, IDC_YESALL = 100, 101, 102, 103, 104, 105
IDC_RO, IDC_HID, IDC_ARC, IDC_SYS, IDC_TEXT3, IDC_TEXT4, IDC_TEXT5 = 110, 111, 112, 113, 106, 107, 108
IDC_ICON = 109


def dialogs():
    d = {}
    # 1 - copy / move / delete progress (modeless)
    d[1] = dialog("Copying", 200, 70, [
        (STATIC, "", IDC_ICON, 8, 8, 20, 20, SS_ICON),
        label("From:", 34, 8, 160, cid=IDC_TEXT1),
        label("To:", 34, 18, 160, cid=IDC_TEXT2),
        ("DFMBar", "", IDC_BAR, 8, 32, 184, 9, 0),
        label("", 8, 44, 120, cid=IDC_TEXT3),
        button("Cancel", IDCANCEL, 75, 54, 50, 13),
    ], style=WS_POPUP | WS_CAPTION | DS_MODALFRAME | DS_SETFONT | WS_VISIBLE)
    # 2 - confirm delete
    d[2] = dialog("Confirm Delete", 210, 74, [
        (STATIC, "", IDC_ICON, 8, 8, 20, 20, SS_ICON),
        label("Delete?", 36, 8, 166, cid=IDC_TEXT1),
        label("", 36, 18, 166, cid=IDC_TEXT2),
        check("&Move to Wastebin instead of deleting", IDC_CHECK, 36, 34, 166),
        button("&Yes", IDYES, 26, 54, 50, 14, True),
        button("Yes to &All", IDC_YESALL, 80, 54, 50, 14),
        button("&No", IDNO, 134, 54, 50, 14),
    ])
    # 3 - move / rename
    d[3] = dialog("Move / Rename", 220, 62, [
        label("Current:", 8, 8, 150, cid=IDC_TEXT1),
        label("&To:", 8, 22, 150),
        edit(IDC_EDIT, 8, 32, 150, 12, ES_UPPERCASE),
        button("OK", IDOK, 164, 6, 48, 14, True),
        button("Cancel", IDCANCEL, 164, 24, 48, 14),
    ])
    # 4 - new folder
    d[4] = dialog("New Folder", 200, 50, [
        label("Folder &name (up to 8 characters + extension):", 8, 8, 184),
        edit(IDC_EDIT, 8, 20, 130, 12, ES_UPPERCASE),
        button("OK", IDOK, 144, 18, 48, 14, True),
        button("Cancel", IDCANCEL, 144, 34, 48, 14),
    ])
    # 5 - overwrite confirmation
    d[5] = dialog("Confirm Replace", 216, 66, [
        (STATIC, "", IDC_ICON, 8, 8, 20, 20, SS_ICON),
        label("This file already exists:", 36, 8, 172),
        label("", 36, 18, 172, cid=IDC_TEXT1),
        label("Do you want to replace it?", 36, 30, 172),
        button("&Yes", IDYES, 8, 46, 46, 14, True),
        button("Yes to &All", IDC_YESALL, 58, 46, 46, 14),
        button("&No", IDNO, 108, 46, 46, 14),
        button("Cancel", IDCANCEL, 158, 46, 50, 14),
    ])
    # 6 - properties
    d[6] = dialog("Properties", 200, 120, [
        label("Name:", 8, 8, 40), label("", 52, 8, 140, cid=IDC_TEXT1),
        label("Location:", 8, 20, 40), label("", 52, 20, 140, cid=IDC_TEXT2),
        label("Size:", 8, 32, 40), label("", 52, 32, 140, cid=IDC_TEXT3),
        label("Contains:", 8, 44, 40), label("", 52, 44, 140, cid=IDC_TEXT5),
        label("Modified:", 8, 56, 40), label("", 52, 56, 140, cid=IDC_TEXT4),
        check("&Read only", IDC_RO, 8, 72, 80), check("&Hidden", IDC_HID, 100, 72, 80),
        check("&Archive", IDC_ARC, 8, 84, 80), check("&System", IDC_SYS, 100, 84, 80),
        button("OK", IDOK, 46, 100, 50, 14, True),
        button("Cancel", IDCANCEL, 104, 100, 50, 14),
    ])
    # 7 - filter (search)
    d[7] = dialog("Filter Files", 200, 50, [
        label("Show only files &matching (for example *.PDF):", 8, 8, 184),
        edit(IDC_EDIT, 8, 20, 130, 12, ES_UPPERCASE),
        button("OK", IDOK, 144, 18, 48, 14, True),
        button("Cancel", IDCANCEL, 144, 34, 48, 14),
    ])
    # 8 - about
    d[8] = dialog("About DragonFM", 180, 76, [
        (STATIC, "", IDC_ICON, 8, 8, 20, 20, SS_ICON),
        label("DragonFM 1.3", 36, 8, 136),
        label("File manager for Windows 3.1", 36, 18, 136),
        label("Written in 16-bit assembly.", 36, 28, 136),
        label("", 36, 42, 136, cid=IDC_TEXT1),
        button("OK", IDOK, 65, 56, 50, 14, True),
    ])
    # 9 - associate (like File Manager's File > Associate)
    d[9] = dialog("Associate", 230, 84, [
        label("Files with extension:", 8, 8, 214, cid=IDC_TEXT1),
        label("&Associate with (program, e.g. C:\\ACROREAD\\ACRORD.EXE):", 8, 22, 214),
        edit(IDC_EDIT, 8, 34, 214, 12),
        label("Leave empty to remove the association.", 8, 50, 214),
        button("OK", IDOK, 118, 64, 50, 14, True),
        button("Cancel", IDCANCEL, 172, 64, 50, 14),
    ])
    return d


# ---- program icon (32x32, 16 colours) --------------------------------------
PAL = {  # standard VGA 16-colour palette indices
    ".": 15, "k": 0, "g": 7, "d": 8, "w": 15, "r": 12, "R": 4, "y": 14, "n": 1,
}

ICON = [
    "................................",
    "................................",
    "................................",
    "...kkkkkkkk.....................",
    "..kwwwwwwwwk....................",
    ".kwgggggggggkkkkkkkkkkkkkkkkk...",
    ".kwgggggggggwwwwwwwwwwwwwwwwgk..",
    ".kwggggggggggggggggggggggggggdk.",
    ".kddddddddddddddddddddddddddddk.",
    ".kwggggggggggggggggggggggggggdk.",
    ".kwggggggggggggggggggrrrggggggdk",
    ".kwggggggggggggggggrrrrrrgggggdk",
    ".kwgggggggggggggggrrkrrrRrggggdk",
    ".kwggggggggggggggrrrrrrrRRrgggdk",
    ".kwggggggggggggggrrrrrRRggggggdk",
    ".kwgggggggggggggrrrrRRgggggggdk.",
    ".kwgggggggggggggrrrRRggggggggdk.",
    ".kwggggggggggggrrrRRgggyygggggdk",
    ".kwgggggggggggrrrrRgggyyyyggggdk",
    ".kwggggggggggrrrrrRRggyyyggggdk.",
    ".kwgggggggrrrrrrrrrRRggyygggggdk",
    ".kwgggggrrrrrrrrrrrrRRgggggggdk.",
    ".kwgggrrrrRRRRRrrrrrrRggggggggdk",
    ".kwggrrRRRgggggRRrrrrRgggggggdk.",
    ".kwgggggggggggggggRRRRggggggggdk",
    ".kwggggggggggggggggggggggggggdk.",
    ".kwggggggggggggggggggggggggggdk.",
    ".kdddddddddddddddddddddddddddk..",
    "..kkkkkkkkkkkkkkkkkkkkkkkkkkk...",
    "................................",
    "................................",
    "................................",
]

VGA = [(0, 0, 0), (128, 0, 0), (0, 128, 0), (128, 128, 0), (0, 0, 128), (128, 0, 128),
       (0, 128, 128), (192, 192, 192), (128, 128, 128), (255, 0, 0), (0, 255, 0),
       (255, 255, 0), (0, 0, 255), (255, 0, 255), (0, 255, 255), (255, 255, 255)]
# map our letters to the BGR palette order used in DIBs
IDX = {".": 15, "k": 0, "g": 7, "d": 8, "w": 15, "r": 9, "R": 1, "y": 11, "n": 4}


def icon_image():
    """32x32, 16 colours (standard VGA palette): the dragon from dragon_icon.py"""
    import dragon_icon
    px = dragon_icon.pixels()
    hdr = struct.pack("<IiiHHIIiiII", 40, 32, 64, 1, 4, 0, 32 * 16 + 32 * 4, 0, 0, 16, 0)
    pal = b"".join(struct.pack("<BBBB", b, g, r, 0) for r, g, b in VGA)
    xor = b""
    andm = b""
    for row in reversed(px):
        vals = [0 if v is None else v for v in row]
        xor += bytes((vals[i] << 4) | vals[i + 1] for i in range(0, 32, 2))
        bits = 0
        for v in row:
            bits = (bits << 1) | (1 if v is None else 0)
        andm += struct.pack(">I", bits)
    return hdr + pal + xor + andm


# ---- drag cursors (32x32 monochrome) -------------------------------------------
# '.' transparent, 'k' black, 'w' white
ARROW = [
    "k...........",
    "kk..........",
    "kwk.........",
    "kwwk........",
    "kwwwk.......",
    "kwwwwk......",
    "kwwwwwk.....",
    "kwwwwwwk....",
    "kwwwwwwwk...",
    "kwwwwwwwwk..",
    "kwwwwwkkkkk.",
    "kwwkwwk.....",
    "kwk.kwwk....",
    "kk..kwwk....",
    "k....kwwk...",
    ".....kwwk...",
    "......kk....",
]
DOC = [
    "kkkkkkkkk...",
    "kwwwwwwwkk..",
    "kwkkkkwwkwk.",
    "kwwwwwwwkkkk",
    "kwkkkkkkkwwk",
    "kwwwwwwwwwwk",
    "kwkkkkkkkkwk",
    "kwwwwwwwwwwk",
    "kwkkkkkkkkwk",
    "kwwwwwwwwwwk",
    "kkkkkkkkkkkk",
]
PLUS = [
    "kkkkkkk",
    "kwwkwwk",
    "kwwkwwk",
    "kkkkkkk",
    "kwwkwwk",
    "kwwkwwk",
    "kkkkkkk",
]
NOSIGN = []
for y in range(20):
    row = ""
    for x in range(20):
        dx, dy = x - 9.5, y - 9.5
        d = (dx * dx + dy * dy) ** 0.5
        on_ring = 6.5 <= d <= 9.5
        on_bar = abs(dx - dy) <= 2.0 and d <= 8.0
        inside = d < 6.5
        row += "k" if (on_ring or on_bar) else ("w" if inside else ".")
    NOSIGN.append(row)


def stamp(canvas, art, ox, oy):
    for y, line in enumerate(art):
        for x, c in enumerate(line):
            if c != ".":
                canvas[oy + y][ox + x] = c


def cursor_image(layers, hot):
    canvas = [["."] * 32 for _ in range(32)]
    for art, ox, oy in layers:
        stamp(canvas, art, ox, oy)
    hdr = struct.pack("<IiiHHIIiiII", 40, 32, 64, 1, 1, 0, 0, 0, 0, 2, 0)
    pal = struct.pack("<BBBBBBBB", 0, 0, 0, 0, 255, 255, 255, 0)
    xor = b""
    andm = b""
    for row in reversed(canvas):
        xb = ab = 0
        for c in row:
            xb = (xb << 1) | (1 if c == "w" else 0)
            ab = (ab << 1) | (1 if c == "." else 0)
        xor += struct.pack(">I", xb)
        andm += struct.pack(">I", ab)
    return struct.pack("<HH", *hot) + hdr + pal + xor + andm


def cursors():
    return {
        1: cursor_image([(ARROW, 0, 0), (DOC, 10, 17)], (0, 0)),                   # move
        2: cursor_image([(ARROW, 0, 0), (DOC, 10, 17), (PLUS, 22, 25)], (0, 0)),   # copy
        3: cursor_image([(NOSIGN, 6, 6)], (15, 15)),                              # no drop
    }


def build():
    res = []
    for cid, img in sorted(cursors().items()):
        res.append((1, 0x100 + cid, img))                    # RT_CURSOR
        grp = struct.pack("<HHH", 0, 2, 1) + struct.pack("<HHHHIH", 32, 64, 1, 1, len(img), 0x100 + cid)
        res.append((12, cid, grp))                           # RT_GROUP_CURSOR
    img = icon_image()
    res.append((RT_ICON, 1, img))
    grp = struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHIH", 32, 32, 16, 0, 1, 4, len(img), 1)
    res.append((RT_GROUP_ICON, 1, grp))
    for i, blob in sorted(dialogs().items()):
        res.append((RT_DIALOG, i, blob))
    return res
