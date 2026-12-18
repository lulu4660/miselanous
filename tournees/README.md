# Optimisation des tournées

- `data/oyxr.txt` : villages de la tournée OYXR, dans l'ordre de passage habituel.
- `build.py` : place les villages, calcule les temps et tracés de route réels entre chaque paire de villages (OSRM) et produit `site/data.json`.
- `site/solver.js` : optimisation de l'ordre dans le navigateur (2-opt, or-opt, perturbations), relancée à chaque changement des villages du jour.
- `site/index.html` : carte interactive (MapLibre), 3D/2D, thème clair/sombre.

## Reconstruire

```
pip install shapely requests networkx pmtiles
cd tournees
python3 build.py            # site/data.json
python3 extract_basemap.py  # cache/*.pmtiles (carte OpenStreetMap / Protomaps de la zone)
python3 pack_basemap.py     # site/basemap/ (non versionné, ~46 Mo) et site/fonts.json
```

`pack_basemap.py` attend les polices Noto Sans (`.pbf` des glyphes MapLibre) dans `cache/fonts/<police>/<plage>.pbf`.

Relief 3D : tuiles d'altitude Terrarium (AWS Open Data) dans `site/dem/`, servies à MapLibre par un protocole `dem://`.
Heures limites : `DEADLINES` dans `build.py` (Viriat avant 12:00, avec 10 min de marge de sécurité).
