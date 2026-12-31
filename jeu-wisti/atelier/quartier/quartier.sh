#!/bin/bash
# Refait le quartier : plan, matières, bâti, lumière par rayons, peinture, ressources du jeu. Cinq minutes sur quatre cœurs.
set -e; cd "$(dirname "$0")"; python3 plan.py
if [ "$1" != "sans-matieres" ]; then (for q in paves dalles terre pierre tuiles bois herbe; do python3 matieres.py $q; done) & (for q in terreau crepi ecorce eau feuilles plantes ciel; do python3 matieres.py $q; done) & wait; fi
python3 batit.py
c() { blender -b -noaudio -t 2 --python-exit-code 1 --python cuit.py -- "$@" 2>&1 | grep -E "CUIT|Error|error"; }
(c petits 20; c cartes 16; c sol 48) & (c sondes 32; c plantes 10; c grands 32) & wait
python3 range.py lumiere & python3 range.py mailles & python3 harnais.py & python3 harnais.py bibou & wait; python3 noeud.py & python3 noeud.py bibou & wait; python3 autour.py
cd ../..; godot --headless --path . --import > /dev/null 2>&1 || true
xvfb-run -a godot --path . --rendering-method mobile --audio-driver Dummy --script "$PWD/atelier/quartier/range.gd" | grep -v "^0" || true
