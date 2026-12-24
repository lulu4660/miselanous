#!/bin/bash
# Reconstruit le modèle puis repose sa vraie robe, peinte : WISTI_PHOTOS=/dossier/des/photos ./tout.sh
set -e; cd "$(dirname "$0")"
./construire.sh; photos/photos.sh
