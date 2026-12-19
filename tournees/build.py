"""Construit les données de la carte des tournées.

Entrée : data/oyxr.txt (villages du secteur, dans l'ordre de passage habituel)
et data/journees.json (journées réelles : villages, nombre d'arrêts, heures).
Sortie : site/data.json (points, temps et trajets routiers entre chaque paire de points,
communes du secteur) et site/dem/ (relief). L'ordre de passage est calculé dans la page,
pour les villages cochés du jour.
"""
import json, math, os, time, requests
import networkx as nx, polyline
from shapely.geometry import shape, box, mapping, Point, LineString

OSRM = "https://router.project-osrm.org"
DEPART = "10:15"
SERVICE_S = 120   # temps par arrêt
ENTRE_S = 150     # trajet entre deux arrêts d'un même village (mesuré le 17/12/2026)
PAUSE_MIN = 30    # pause déjeuner, prise après 12:30
MARGE_S = 600     # marge de sécurité visée avant une heure limite
# Heures limites de livraison
DEADLINES = {"Viriat / Bourg": "12:00", "Viriat Village": "12:00"}
DEPOT = {"nom": "Dépôt Bellignat", "lon": 5.629294, "lat": 46.237914}  # 1230 rue de l'Ange

# Points retenus : mairie de la commune, sauf hypothèses notées.
OVERRIDES = {
    "Viriat / Bourg": (5.232, 46.226, "Zones d'activités du sud de Viriat : Norelan, La Neuve, Fleyriat"),
    "Viriat Village": (5.2166, 46.2533, None),
    "Cras-sur-Reyssouze": (5.1651, 46.3076, "Commune déléguée de Bresse Vallons"),
    "Nanc-lès-Saint-Amour": (5.3568, 46.4226, "Commune déléguée des Trois-Châteaux"),
    "Les Trois-Châteaux": (5.3436, 46.4047, "Placé à Chazelles (Nanc est listé à part) : à confirmer"),
    "Val-Revermont": (5.3849, 46.3230, "Placé à Pressiat (Treffort et Cuisiat sont listés à part) : à confirmer"),
    "Treffort": (5.3685, 46.2714, "Commune déléguée de Val-Revermont"),
    "Cuisiat": (5.3879, 46.2989, "Commune déléguée de Val-Revermont"),
    "Chavannes-sur-Suran": (5.4266, 46.2643, "Commune déléguée de Nivigne et Suran"),
    "Nivigne et Suran": (5.4486, 46.3102, "Placé à Germagnat (Chavannes est listé à part) : à confirmer"),
}


def geocode(names):
    pts = []
    for n in names:
        if n in OVERRIDES:
            lon, lat, note = OVERRIDES[n]
        else:
            r = requests.get("https://geo.api.gouv.fr/communes", params={
                "nom": n, "fields": "nom,codeDepartement,centre,mairie", "limit": 5}, timeout=20).json()
            c = [c for c in r if c["codeDepartement"] in ("01", "39", "71")][0]
            lon, lat = (c.get("mairie") or c["centre"])["coordinates"]
            note = None
        pts.append({"nom": n, "lon": lon, "lat": lat, "note": note, "avant": DEADLINES.get(n)})
    return pts


def all_legs(pts):
    """Trajet routier pour chaque paire de points, en peu de requêtes.

    Toutes les paires sont parcourues dans un circuit eulérien, découpé en itinéraires
    de 40 étapes : chaque étape d'un itinéraire donne le trajet d'une paire.
    """
    n = len(pts)
    g = nx.complete_graph(n)
    odd = [v for v in g if g.degree(v) % 2]
    extra = list(zip(odd[0::2], odd[1::2]))  # retirées pour rendre le graphe eulérien
    g.remove_edges_from(extra)
    seq = [u for u, _ in nx.eulerian_circuit(g, source=0)] + [0]
    chains = [seq[i:i + 40] for i in range(0, len(seq) - 1, 39)]
    if extra:
        chains.append([v for e in extra for v in e])
    legs = {}
    for chain in chains:
        coords = ";".join(f"{pts[i]['lon']},{pts[i]['lat']}" for i in chain)
        for _ in range(5):
            r = requests.get(f"{OSRM}/route/v1/driving/{coords}",
                             params={"overview": "false", "steps": "true", "geometries": "geojson"}, timeout=120).json()
            if r.get("code") == "Ok":
                break
            print("OSRM :", r.get("code"), r.get("message"))
            time.sleep(15)
        else:
            raise RuntimeError("OSRM ne répond pas")
        for a, b, leg in zip(chain, chain[1:], r["routes"][0]["legs"]):
            key = (min(a, b), max(a, b))
            if key in legs:
                continue
            line = [c for st in leg["steps"] for c in st["geometry"]["coordinates"]]
            if len(line) > 2:
                line = list(LineString(line).simplify(0.00008).coords)
            if a > b:
                line = line[::-1]
            legs[key] = {"s": round(leg["duration"]), "m": round(leg["distance"]),
                         "g": polyline.encode([(y, x) for x, y in line], 5)}
        time.sleep(1)
    assert len(legs) == n * (n - 1) // 2, len(legs)
    return legs


def sector(bbox, pts):
    """Contours des communes où se trouve au moins un village de la tournée."""
    area = box(*bbox)
    stops = [Point(p["lon"], p["lat"]) for p in pts[1:]]
    feats = []
    for dep in ("01", "39", "71"):
        gj = requests.get(f"https://geo.api.gouv.fr/departements/{dep}/communes",
                          params={"fields": "nom,code", "format": "geojson", "geometry": "contour"}, timeout=120).json()
        for f in gj["features"]:
            g = shape(f["geometry"])
            if not g.intersects(area) or not any(g.contains(s) for s in stops):
                continue
            g = g.simplify(0.0006, preserve_topology=True)
            m = json.loads(json.dumps(mapping(g)), parse_float=lambda x: round(float(x), 5))
            feats.append({"n": f["properties"]["nom"], "g": m})
    return feats


def tile_xy(lon, lat, z):
    n = 2 ** z
    x = int((lon + 180) / 360 * n)
    y = int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n)
    return x, y


def dem(bbox, zmax=11):
    """Tuiles d'altitude (format Terrarium, AWS Open Data) pour le relief 3D."""
    for z in range(5, zmax + 1):
        x0, y1 = tile_xy(bbox[0] - 0.1, bbox[1] - 0.1, z)
        x1, y0 = tile_xy(bbox[2] + 0.1, bbox[3] + 0.1, z)
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                f = f"site/dem/{z}/{x}/{y}.png"
                if os.path.exists(f):
                    continue
                os.makedirs(os.path.dirname(f), exist_ok=True)
                r = requests.get(f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png", timeout=60)
                r.raise_for_status()
                open(f, "wb").write(r.content)


if __name__ == "__main__":
    names = [l.strip() for l in open("data/oyxr.txt", encoding="utf-8") if l.strip()]
    pts = [DEPOT | {"note": None, "avant": None}] + geocode(names)
    n = len(pts)
    legs = all_legs(pts)
    lons = [p["lon"] for p in pts]; lats = [p["lat"] for p in pts]
    bbox = (min(lons) - 0.08, min(lats) - 0.05, max(lons) + 0.08, max(lats) + 0.05)
    pairs = [(i, j) for i in range(n) for j in range(i + 1, n)]
    out = {
        "genere": time.strftime("%Y-%m-%d"),
        "tournee": "OYXR",
        "depart": DEPART,
        "arret_s": SERVICE_S,
        "marge_s": MARGE_S,
        "entre_s": ENTRE_S,
        "pause_min": PAUSE_MIN,
        # Journées réelles relevées, pour comparer le calcul à la réalité
        "journees": json.load(open("data/journees.json", encoding="utf-8")),
        "points": pts,
        # Une valeur par paire (i, j), i < j, dans l'ordre (0,1), (0,2) ... (n-2, n-1)
        "s": [legs[p]["s"] for p in pairs],
        "m": [legs[p]["m"] for p in pairs],
        "g": [legs[p]["g"] for p in pairs],
        "secteur": sector(bbox, pts),
        "bbox": bbox,
    }
    dem(bbox)
    json.dump(out, open("site/data.json", "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print(n, "points,", len(pairs), "trajets,", len(out["secteur"]), "communes du secteur")
