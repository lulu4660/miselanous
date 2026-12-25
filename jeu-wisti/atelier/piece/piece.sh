#!/bin/bash
# Refait le salon : télécharge les meubles libres (Poly Haven, CC0), assemble, calcule la lumière par rayons (tous les rebonds),
# repeint tout à la gouache et range dans decor/. Une demi-heure sur quatre cœurs.
set -e; cd "$(dirname "$0")"; mkdir -p ../out/cuit
b() { blender -b -noaudio "$@" > ../out/piece_$n.log 2>&1 || { tail -20 ../out/piece_$n.log; exit 1; }; }
python3 -I 0_telecharge.py; python3 dessin_wisti.py
n=assemblage b --python-exit-code 1 --python 1_piece.py
c() { n=$1 b ../out/piece.blend -t 2 --python-exit-code 1 --python 2_cuisson.py -- $1 $2; echo "== $1"; }
{ c murs 20; c sol 20; c vives 24; c jardin; } & p=$!; c meubles 16; c sondes 48; c pano 48; wait $p
python3 gestes.py; for q in murs meubles coussin feuilles sols jardin reste; do python3 3_peinture.py $q; done; python3 4_murs.py; python3 decoupe.py
cd ../..; godot --headless --path . --import > /dev/null 2>&1 || true
xvfb-run -a godot --path . --rendering-method mobile --audio-driver Dummy --script "$PWD/atelier/piece/sondes.gd"      # les sondes demandent un vrai moteur de rendu
