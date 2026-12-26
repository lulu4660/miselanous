#!/bin/bash
# Refait le salon : télécharge les meubles libres (Poly Haven, CC0), assemble, calcule la lumière par rayons (tous les rebonds),
# repeint tout à la gouache et range dans decor/. Une heure et demie sur quatre cœurs.
set -e; cd "$(dirname "$0")"; mkdir -p ../out/cuit
b() { blender -b -noaudio "$@" > ../out/piece_$n.log 2>&1 || { tail -20 ../out/piece_$n.log; exit 1; }; }
python3 -I 0_telecharge.py; python3 dessin_wisti.py
n=assemblage b --python-exit-code 1 --python 1_piece.py
c() { n=$1 b ../out/piece.blend -t 2 --python-exit-code 1 --python 2_cuisson.py -- $1 $2; echo "== $1"; }
{ c murs 20; c sol 20; c vives 24; c jardin; } & p=$!; c meubles 16; c sondes 48; c pano 48; wait $p
# puis les autres lumières de la journée, chacune à part : le ciel, le matin, midi, les lampes (heures.py les mélange)
h() { n=heures_$1 b ../out/piece.blend -t 2 --python-exit-code 1 --python 2_cuisson.py -- $1 $2 --heures; echo "== $1, les heures"; }
{ h meubles 14; h vives 14; } & p=$!; { h pano 32; h sondes 40; h sol 14; h murs 14; }; wait $p
python3 gestes.py; for q in murs meubles coussin feuilles sols jardin; do python3 3_peinture.py $q; done; python3 5_vives.py; python3 decoupe.py; python3 3_peinture.py reste
for e in matin jour soir nuit noire; do for q in murs meubles coussin sols reste; do python3 3_peinture.py $q --heure $e; done; [ $e = noire ] || python3 3_peinture.py jardin --heure $e; done
python3 importe.py; cd ../..; godot --headless --path . --import > /dev/null 2>&1 || true
godot --headless --path . -s atelier/piece/6_range.gd < /dev/null
