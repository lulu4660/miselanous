#!/bin/bash
# Refait le salon : télécharge les meubles libres (Poly Haven, CC0), assemble, calcule la lumière, range dans decor/. ~5 min.
set -e; cd "$(dirname "$0")"; mkdir -p ../out/cuit
b() { blender -b -noaudio "$@" > ../out/piece_$n.log 2>&1 || { tail -20 ../out/piece_$n.log; exit 1; }; }
python3 -I 0_telecharge.py
n=assemblage b --python-exit-code 1 --python 1_piece.py
c() { n=$1 b ../out/piece.blend -t 2 --python-exit-code 1 --python 2_cuisson.py -- $1 $2; echo "== $1"; }
{ c sol 160; c ombres; } & p=$!; c decor 200; c jardin; c pano 64; wait $p
python3 3_range.py
