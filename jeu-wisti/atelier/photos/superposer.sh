#!/bin/bash
# Superpose le chat du jeu et ses photos. Usage : WISTI_PHOTOS=/dossier ./superposer.sh "A E" "B D"
# Chaque groupe est un rendu séparé ; deux à la fois au maximum. Résultat : atelier/out/calques.jpg
set -e; cd "$(dirname "$0")"; ICI=$PWD; S=$ICI/../out; python3 -I superposer.py cameras; cd ../..
for g in "$@"; do
	for v in $g; do rm -f "$S/jeu_$v.png"; done
	timeout 170 xvfb-run -a -s "-screen 0 1200x1300x24" godot --path . --rendering-method mobile --fixed-fps 30 --audio-driver Dummy --resolution "${R:-640x640}" res://essais/superpose.tscn -- "$S/cameras.json" "$S" $g 2>&1 | { grep -iE "SCRIPT|SHADER|photo" || true; } &
done; wait
python3 -I "$ICI/superposer.py" $*
