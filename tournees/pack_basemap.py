"""Convertit le fond de carte (cache/*.pmtiles) en paquets JSON servis avec la page.

Chaque paquet regroupe 4 x 4 tuiles d'un même zoom : basemap/{z}/{x//4}-{y//4}.json,
{"x/y": tuile vectorielle compressée gzip, en base64}. La carte ne charge que les paquets affichés.
Les polices des étiquettes vont dans fonts.json, de la même façon.
"""
import base64, collections, glob, json, os
from pmtiles.reader import Reader, MmapSource, all_tiles

blocks = collections.defaultdict(dict)
for f in glob.glob("cache/*.pmtiles"):
    with open(f, "rb") as fh:
        src = MmapSource(fh)
        assert Reader(src).header()["tile_compression"].value == 2  # gzip
        for (z, x, y), data in all_tiles(src):
            blocks[(z, x // 4, y // 4)][f"{x}/{y}"] = base64.b64encode(data).decode()
for (z, bx, by), tiles in blocks.items():
    os.makedirs(f"site/basemap/{z}", exist_ok=True)
    json.dump(tiles, open(f"site/basemap/{z}/{bx}-{by}.json", "w"), separators=(",", ":"))
json.dump(sorted(f"{z}/{bx}-{by}" for z, bx, by in blocks), open("site/basemap/index.json", "w"))
print(len(blocks), "paquets,", sum(len(t) for t in blocks.values()), "tuiles")

fonts = {}
for f in sorted(glob.glob("cache/fonts/*/*.pbf")):
    stack, rng = f.split("/")[-2:]
    fonts[f"{stack}/{rng[:-4]}"] = base64.b64encode(open(f, "rb").read()).decode()
json.dump(fonts, open("site/fonts.json", "w"), separators=(",", ":"))
print(len(fonts), "plages de caractères")
