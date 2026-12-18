# Optimisation des tournées

- `data/oyxr.txt` : villages de la tournée OYXR, dans l'ordre de passage actuel.
- `build.py` : place les villages, calcule les temps de route réels (OSRM), optimise l'ordre (OR-Tools) et produit `site/data.json`.
- `site/` : carte interactive (`index.html` + `data.json`).

Relancer : `pip install ortools shapely requests && cd tournees && python3 build.py`

Relief 3D : tuiles d'altitude Terrarium (AWS Open Data) dans `site/dem/`, servies à MapLibre par un protocole `dem://`.
Heures limites : `DEADLINES` dans `build.py` (Viriat avant 12:00, avec 10 min de marge de sécurité).
