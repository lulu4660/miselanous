"""Extrait le fond de carte (rues, routes, lieux) du secteur depuis Protomaps (OpenStreetMap).

Produit cache/loin.pmtiles et cache/rues.pmtiles (convertis ensuite par pack_basemap.py), lu par la carte sans connexion à un service externe.
"""
import functools, json, math, sys, requests
from concurrent.futures import ThreadPoolExecutor
from pmtiles.reader import Reader, zxy_to_tileid
from pmtiles.writer import Writer

BUILD = requests.get("https://build-metadata.protomaps.dev/builds.json", timeout=30).json()[-1]["key"]
URL = f"https://build.protomaps.com/{BUILD}"
BBOX = (4.90, 46.10, 5.75, 46.58)
ZMAX = 14
# Le niveau le plus détaillé (rues des villages) seulement autour des villages de la tournée.
BBOX_DETAIL = (5.00, 46.17, 5.66, 46.52)
BBOX_LARGE = (4.45, 45.85, 6.25, 46.85)
BBOX_TRES_LARGE = (4.5, 45.85, 6.25, 46.85)
S = requests.Session()

@functools.lru_cache(maxsize=4096)
def get_bytes(offset, length):
    for _ in range(4):
        try:
            r = S.get(URL, headers={"Range": f"bytes={offset}-{offset + length - 1}"}, timeout=60)
            if r.status_code == 206:
                return r.content
        except requests.RequestException:
            pass
    raise RuntimeError("lecture impossible")

def tile_range(z):
    n = 2 ** z
    # Plus on dézoome, plus la zone couverte est large : la vue 3D voit loin vers l'horizon.
    b = BBOX_DETAIL if z == ZMAX else BBOX if z >= 11 else BBOX_LARGE if z == 10 else BBOX_TRES_LARGE
    fx = lambda lon: int((lon + 180) / 360 * n)
    fy = lambda lat: int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n)
    return range(fx(b[0]), fx(b[2]) + 1), range(fy(b[3]), fy(b[1]) + 1)

rd = Reader(get_bytes)
header, meta = rd.header(), rd.metadata()
want = [(z, x, y) for z in range(ZMAX + 1) for xs, ys in [tile_range(z)] for x in xs for y in ys]
print(BUILD, len(want), "tuiles", file=sys.stderr)
with ThreadPoolExecutor(12) as ex:
    data = list(ex.map(lambda t: (t, rd.get(*t)), want))
def write(name, tiles):
    tiles = sorted(((zxy_to_tileid(*t), d) for t, d in tiles if d), key=lambda e: e[0])
    with open(f"cache/{name}.pmtiles", "wb") as f:
        w = Writer(f)
        for tid, d in tiles:
            w.write_tile(tid, d)
        h = dict(header)
        h.update(min_lon_e7=int(BBOX[0] * 1e7), min_lat_e7=int(BBOX[1] * 1e7), max_lon_e7=int(BBOX[2] * 1e7),
                 max_lat_e7=int(BBOX[3] * 1e7), center_zoom=10,
                 center_lon_e7=int((BBOX[0] + BBOX[2]) / 2 * 1e7), center_lat_e7=int((BBOX[1] + BBOX[3]) / 2 * 1e7))
        w.finalize(h, meta)
    print(name, len(tiles), "tuiles", file=sys.stderr)

# Deux fichiers (32 Mo au plus chacun) : vue éloignée (zoom 0 à 10) et rues (zoom 11 à 14).
write("loin", [(t, d) for t, d in data if t[0] <= 10])
write("rues", [(t, d) for t, d in data if t[0] >= 11])
