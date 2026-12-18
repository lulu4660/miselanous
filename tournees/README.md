# Optimisation des tournées

- `data/oyxer.txt` : villages de la tournée OYXER, dans l'ordre de passage actuel.
- `build.py` : place les villages, calcule les temps de route réels (OSRM), optimise l'ordre (OR-Tools) et produit `site/data.json`.
- `site/` : carte interactive (`index.html` + `data.json`).

Relancer : `pip install ortools shapely requests && cd tournees && python3 build.py`
