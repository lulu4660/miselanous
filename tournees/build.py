"""Construit les données de la carte des tournées.

Entrée : data/oyxr.txt (villages dans l'ordre de passage actuel).
Sortie : site/data.json (points, matrice, itinéraires actuel et optimisé, fond de carte).
"""
import json, math, os, time, requests
from shapely.geometry import shape, box, mapping, Point
from ortools.constraint_solver import pywrapcp, routing_enums_pb2

OSRM = "https://router.project-osrm.org"
DEPART = "10:15"
SERVICE_S = 120  # temps par arrêt
# Heures limites de livraison
DEADLINES = {"Viriat / Bourg": "12:00", "Viriat Village": "12:00"}
DEPOT = {"nom": "Dépôt Bellignat", "lon": 5.626866, "lat": 46.235499}

# Points retenus : mairie de la commune, sauf hypothèses notées.
OVERRIDES = {
    "Viriat / Bourg": (5.221, 46.229, "Placé entre Viriat et Bourg-en-Bresse : adresse exacte à confirmer"),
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
            r = [c for c in r if c["codeDepartement"] in ("01", "39", "71")]
            c = r[0]
            lon, lat = (c.get("mairie") or c["centre"])["coordinates"]
            note = None
        pts.append({"nom": n, "lon": lon, "lat": lat, "note": note, "avant": DEADLINES.get(n)})
    return pts

def osrm_table(pts):
    coords = ";".join(f"{p['lon']},{p['lat']}" for p in pts)
    r = requests.get(f"{OSRM}/table/v1/driving/{coords}", params={"annotations": "duration,distance"}, timeout=60).json()
    assert r["code"] == "Ok", r
    return r["durations"], r["distances"]

def osrm_route(pts, order):
    coords = ";".join(f"{pts[i]['lon']},{pts[i]['lat']}" for i in order)
    r = requests.get(f"{OSRM}/route/v1/driving/{coords}", params={"overview": "full", "geometries": "geojson"}, timeout=60).json()
    assert r["code"] == "Ok", r
    rt = r["routes"][0]
    line = [[round(x, 5), round(y, 5)] for x, y in rt["geometry"]["coordinates"]]
    legs = [{"s": round(l["duration"]), "m": round(l["distance"])} for l in rt["legs"]]
    return {"line": line, "legs": legs, "s": round(rt["duration"]), "m": round(rt["distance"])}

def hm_s(t):
    h, m = map(int, t.split(":")); return (h * 60 + m) * 60

def solve_tsp(dur, pts, marge=0):
    n = len(dur)
    mgr = pywrapcp.RoutingIndexManager(n, 1, 0)
    rt = pywrapcp.RoutingModel(mgr)
    def transit(a, b):
        i, j = mgr.IndexToNode(a), mgr.IndexToNode(b)
        return int(dur[i][j]) + (SERVICE_S if i else 0)
    cb = rt.RegisterTransitCallback(transit)
    rt.SetArcCostEvaluatorOfAllVehicles(cb)
    rt.AddDimension(cb, 0, 24 * 3600, True, "temps")
    tdim = rt.GetDimensionOrDie("temps")
    for i, p in enumerate(pts):
        if p.get("avant"):
            tdim.CumulVar(mgr.NodeToIndex(i)).SetMax(hm_s(p["avant"]) - hm_s(DEPART) - marge)
    prm = pywrapcp.DefaultRoutingSearchParameters()
    prm.first_solution_strategy = routing_enums_pb2.FirstSolutionStrategy.PATH_CHEAPEST_ARC
    prm.local_search_metaheuristic = routing_enums_pb2.LocalSearchMetaheuristic.GUIDED_LOCAL_SEARCH
    prm.time_limit.seconds = 30
    # Solution de départ : l'ordre actuel (il respecte déjà les heures limites).
    rt.CloseModelWithParameters(prm)
    init = rt.ReadAssignmentFromRoutes([list(range(1, n))], True)
    sol = rt.SolveFromAssignmentWithParameters(init, prm)
    assert sol, "aucune solution ne respecte les heures limites"
    i, order = rt.Start(0), []
    while not rt.IsEnd(i):
        order.append(mgr.IndexToNode(i)); i = sol.Value(rt.NextVar(i))
    return order + [0]

def basemap(bbox, pts):
    area = box(*bbox)
    stops = [Point(p["lon"], p["lat"]) for p in pts[1:]]
    feats = []
    for dep in ("01", "39", "71"):
        gj = requests.get(f"https://geo.api.gouv.fr/departements/{dep}/communes",
                          params={"fields": "nom,code", "format": "geojson", "geometry": "contour"}, timeout=120).json()
        for f in gj["features"]:
            g = shape(f["geometry"])
            if not g.intersects(area):
                continue
            served = any(g.contains(s) for s in stops)
            g = g.simplify(0.0012, preserve_topology=True)
            m = json.loads(json.dumps(mapping(g)), parse_float=lambda x: round(float(x), 4))
            feats.append({"n": f["properties"]["nom"], "d": dep, "s": int(served), "g": m})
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
    pts = [DEPOT | {"note": None}] + geocode(names)
    dur, dist = osrm_table(pts)
    current = list(range(len(pts))) + [0]
    # La matrice est un peu optimiste par rapport à l'itinéraire réel : on ajoute
    # une marge jusqu'à ce que l'itinéraire réel respecte les heures limites.
    for marge in range(600, 3601, 300):  # au moins 10 min de sécurité
        best = solve_tsp(dur, pts, marge)
        r_best = osrm_route(pts, best)
        t, ok = 0, True
        for leg, a, b in zip(r_best["legs"], best, best[1:]):
            t += leg["s"]
            if pts[b].get("avant") and t > hm_s(pts[b]["avant"]) - hm_s(DEPART) - 600:
                ok = False
            t += SERVICE_S
        if ok:
            break
    print("marge appliquée :", marge // 60, "min")
    lons = [p["lon"] for p in pts]; lats = [p["lat"] for p in pts]
    bbox = (min(lons) - 0.08, min(lats) - 0.05, max(lons) + 0.08, max(lats) + 0.05)
    out = {
        "genere": time.strftime("%Y-%m-%d"),
        "depart": DEPART,
        "arret_s": SERVICE_S,
        "points": pts,
        "tournees": [{
            "id": "OYXR",
            "actuel": {"ordre": current, **osrm_route(pts, current)},
            "optimise": {"ordre": best, **r_best},
        }],
        "fond": basemap((bbox[0] - .25, bbox[1] - .2, bbox[2] + .25, bbox[3] + .2), pts),
        "bbox": bbox,
    }
    dem(bbox)
    json.dump(out, open("site/data.json", "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    for k in ("actuel", "optimise"):
        t = out["tournees"][0][k]
        print(k, f"{t['m']/1000:.1f} km, {t['s']/60:.0f} min de route")
    print("ordre optimisé :", " > ".join(pts[i]["nom"] for i in best))
