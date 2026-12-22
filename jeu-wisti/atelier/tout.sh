#!/bin/bash
# Reconstruit le modèle puis repose le vrai pelage : WISTI_PHOTOS=/dossier/des/photos ./tout.sh
set -e; cd "$(dirname "$0")"
SANS_POILS=1 ./construire.sh
python3 6_poils.py & p=$!; sleep 1; photos/photos.sh; wait $p
