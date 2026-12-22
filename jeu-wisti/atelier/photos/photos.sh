#!/bin/bash
# Pose le vrai pelage et les vrais iris de Wisti sur le modèle.
# Usage : WISTI_PHOTOS=/dossier/des/photos ./photos.sh   (à relancer après construire.sh)
# Les photos et le résultat (prive/) ne vont jamais sur GitHub ; sans eux, le jeu utilise le pelage calculé.
set -e; cd "$(dirname "$0")"
python3 -I 2_peau.py; python3 -I 3_iris.py; python3 -I 4_iris_fin.py
