DragonFM 1.37 - File Manager for Windows 3.1
===========================================

DragonFM is a small file manager for Windows 3.1 (and Windows 3.11 / WfW),
written entirely in 16-bit x86 assembly. The program is a single
file, DRAGONFM.EXE (about 30 KB), with no DLLs and no installer.

Installing
----------
1. Copy DRAGONFM.EXE to a folder, for example C:\DRAGONFM.
2. In Program Manager choose File > New > Program Item, and as the
   Command Line enter  C:\DRAGONFM\DRAGONFM.EXE
   You can add a folder after it to open there, e.g.
       C:\DRAGONFM\DRAGONFM.EXE C:\GAMES

Settings (view mode, split view, sort order, hidden files and the last
folders) are saved in DRAGONFM.INI in the Windows directory.

The window
----------
  Toolbar   Back, Forward, Up | Copy To, Move To, Delete, New Folder |
            Large Icons, Details, Split View | path bar | Filter
  Path bar  Click any part of the path (C: > FANTASY > NOTATKI) to jump
            back to that folder.
  Left      Drives (with a usage bar for hard disks), Places and the
            Wastebin.
  Folders   Light violet when Windows runs with 256 colours or more,
            light grey in 16-colour modes.
  Status    Selection, folder total and free space on the drive.
  Colour    View > Colour has a submenu for each coloured part:
              Selected Item  selected files in the panels
              Devices        the current drive in the left panel
              Places         the current place in the left panel
              Panel          the header of the active split panel
              Folders        the folder icons
            Each has Use System Colour (the Windows highlight colour),
            Use Default Colour (light green; folders: violet with 256+
            colours, light grey with 16) and Select New Colour... (the
            Windows colour picker, with Define Custom Colors).
            Reset to System Colour / Reset to Default Colour change all
            of them at once.

Bulk Rename (File menu, right-click, Shift+F2, or F2 with several items)
-----------
Renames all selected files and folders at once.
  New name     pattern for the name:  * = original name, # = number
               e.g. HOLS### gives HOLS001, HOLS002, HOLS003 ...
  Extension    pattern for the extension: * keeps the original
  Find /       replaces text inside the original name first,
  Replace with e.g. Find DSC, Replace with PIC
  Start at     the first number (default 1)
The preview shows every old and new name as you type. Nothing is renamed
if a name would be too long for DOS (8.3), use a character DOS does not
allow, appear twice, or already exist in the folder. Numbers follow the
order the files are shown in.

Arrange Icons (View menu and right-click on empty space)
-------------------------------------------------------
  by Name (A-Z) / (Z-A)          by Type (A-Z) / (Z-A)
  by Size (Smallest / Largest First)
  by Date (Newest / Oldest First)
In Details view you can also click a column heading (Name, Size, Type,
Modified) to sort by it; click it again to reverse the order. An arrow
in the heading shows the sorted column and direction.
Folders are always listed before files. The choice is saved.

Right-click menus
-----------------
  Empty space  View, Arrange Icons, Refresh, Paste, New Folder /
               Text Document, Split View, Add Folder to Places, Properties
  A file       Open, Open in Notepad, Associate..., Send To (Floppy A: / Wastebin),
               Cut, Copy, Copy/Move to Other Panel, Delete, Rename,
               Properties
  A folder     Open, Open in Split View, Add to Places, Send To, Cut, Copy,
               Copy/Move to Other Panel, Delete, Rename, Properties
  Left panel   Open, Open in Split View, Add to / Remove from Places,
               Properties

Selecting with the mouse
------------------------
  Click           select one item
  Ctrl+click      add or remove one item
  Shift+click     select everything from the last clicked item
  Drag on empty space   draw a selection rectangle; everything it touches
                  is selected. Hold Ctrl to toggle items against the
                  current selection, Shift to add to it. Near the top or
                  bottom edge the folder scrolls by itself.

Drag and drop
-------------
Press on a selected item and drag. You can drop on:
  * a folder icon (in either pane)
  * the other pane, in split view (its folder)
  * a drive, a place or the Wastebin in the left panel
  * another program that accepts dropped files (Notepad, Write, ...),
    or another copy of DragonFM
The cursor shows what will happen: document = move, document with + =
copy, crossed circle = cannot drop here. The target folder lights up.
  Same drive   -> move       Other drive -> copy
  Hold Ctrl    -> copy       Hold Shift  -> move       Esc -> cancel
Files dragged in from File Manager or other programs are copied or moved
into the folder under the mouse (same rules).

Places
------
At first Places lists the folders in the root of your Windows drive.
  Add:     right-click a folder > Add to Places, or right-click empty
           space > Add Folder to Places, or Go > Add Current Folder.
  Remove:  right-click the place in the left panel > Remove from Places.
Once you change the list it is kept in DRAGONFM.INI ([Places] section),
up to 14 folders. Deleting the [Places] section restores the default.

Opening files and associations
------------------------------
Double-click (or Enter) opens a file with its associated program, read
from WIN.INI [Extensions] - the same list Windows File Manager uses -
or from the registration database. If no program is associated,
DragonFM asks whether you want to choose one. File > Associate... (also
on a file's right-click menu) sets or removes the program for that file
type, for example  C:\ACROREAD\ACRORD.EXE  for .PDF files. File Manager
and Program Manager see the same associations.

Split view
----------
Press F3, click the Split View button, or right-click a folder and pick
"Open in Split View".  Each pane has its own path strip; the active one
is blue.  Tab switches panes.  Close the right pane with its X button.
Copy To / Move To are pre-filled with the other pane's folder.

Keys
----
  Enter          open           Backspace      up one folder
  Alt+Left/Right back/forward   F2             rename
  F3             split view     F5             refresh
  F7             new folder     Del            delete
  Ctrl+C/X/V     copy/cut/paste Ctrl+A         select all
  Arrows, Home, End, PgUp, PgDn move; Shift extends the selection,
  Ctrl+click adds single items. Typing a letter jumps to the next name
  that starts with it.

Wastebin
--------
Windows 3.1 has no Recycle Bin, so DragonFM keeps deleted items in a
folder called WASTEBIN in the root of the same drive. Delete asks first
and has the "Move to Wastebin" box ticked; hold Shift while pressing Del
to delete for good. Deleting inside the Wastebin always deletes for good.
To restore an item, open the Wastebin and move it back.

Notes and limits
----------------
* Names are DOS 8.3 names. Windows 3.1 has no long file names.
* Copying a file or folder into the folder it already is in makes a
  duplicate named NAME~1.EXT (NAME~2 ... up to ~9).
* Moving a folder to another drive, or to another folder, copies it and
  then removes the original, only if every file copied.
* Up to 2000 items are shown per folder.
* Memory: about 13 KB of data, 2 KB per pane for every 64 entries, and a
  16 KB copy buffer that exists only while a copy is running.

Building from source
--------------------
The source is in SRC\ (NASM syntax). On Linux or similar with NASM and
Python 3:   BUILD\build.sh
build/ne.py is a small linker that writes the Windows NE executable and
its resources (icon, dialogs); build/specs holds the Windows 3.x API
ordinals it uses.
