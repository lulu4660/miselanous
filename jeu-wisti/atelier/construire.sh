#!/bin/bash
# Reconstruit modeles/wisti.glb à partir du chat de base (Blender 5.2 requis, ~15 s).
set -e
cd "$(dirname "$0")"; mkdir -p out
for e in 1_sculpture 2_squelette 3_animations 4_export; do
  echo "== $e"; blender -b -noaudio --python-exit-code 1 --python $e.py > out/$e.log 2>&1 || { tail -20 out/$e.log; exit 1; }
done
python3 5_sens_du_poil.py
[ -n "$SANS_POILS" ] || python3 6_poils.py
