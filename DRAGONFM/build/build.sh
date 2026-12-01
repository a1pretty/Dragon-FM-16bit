#!/bin/sh
# Builds DRAGONFM.EXE from ../src (needs nasm and python3)
set -e
cd "$(dirname "$0")"
SRC=../src
python3 ne.py prepare $SRC/*.asm $SRC/imports.inc specs
(cd $SRC && python3 ../build/fixjumps.py dragonfm.asm >/dev/null)
(cd $SRC && nasm -f bin -o ../build/dragonfm.bin dragonfm.asm)
mv $SRC/dragonfm.map .
python3 ne.py link dragonfm.bin dragonfm.map $SRC/imports.inc.lst DRAGONFM.EXE
