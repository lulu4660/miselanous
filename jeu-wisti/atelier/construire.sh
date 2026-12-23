#!/bin/bash
# Reconstruit modeles/wisti.glb à partir du chat de base (Blender 5.2 requis). SANS_DUVET=1 : ne redessine pas pelage.png.
set -e
cd "$(dirname "$0")"; mkdir -p out
for e in 1_sculpture 2_squelette 3_animations 4_export; do
  echo "== $e"; blender -b -noaudio --python-exit-code 1 --python $e.py > out/$e.log 2>&1 || { tail -20 out/$e.log; exit 1; }
done
python3 5_sens_du_poil.py
cp ../modeles/wisti.glb out/sans_poils.glb
[ -n "$SANS_DUVET" ] || python3 6_poils.py
python3 texture_meches.py; python3 6b_chair.py
python3 7_fourrure.py
python3 8_poses.py      # les postures, pour le mouvement en direct (scripts/poses.gd)
