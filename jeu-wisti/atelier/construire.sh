#!/bin/bash
# Reconstruit modeles/wisti.glb à partir du chat de base (Blender 5.2 requis).
set -e
cd "$(dirname "$0")"; mkdir -p out
for e in 1_sculpture 2_squelette 3_animations 4_export; do
  echo "== $e"; blender -b -noaudio --python-exit-code 1 --python $e.py > out/$e.log 2>&1 || { tail -20 out/$e.log; exit 1; }
done
python3 5_sens_du_poil.py
cp ../modeles/wisti.glb out/sans_poils.glb
python3 6b_chair.py
python3 7_fourrure.py
python3 8_poses.py      # les postures, pour le mouvement en direct (scripts/poses.gd)
cp ../modeles/wisti.glb out/realiste.glb
python3 9_dessin.py glb coups      # le même chat, dessiné : grands yeux, coups de pinceau
cp ../modeles/wisti.glb out/dessine.glb
python3 10_retouches.py      # assis, la silhouette d'un vrai chat
cp ../modeles/wisti.glb out/avant_anatomie.glb
python3 11_anatomie.py simule      # la vraie anatomie : la chair suit les os dans toutes les positions
python3 12_allege.py      # moins de points, la même image
python3 13_bibou.py      # la forme de Bibou, dans le même modèle
