"""Les vrais volumes des meubles, pour que les chats ne passent pas à travers un pied de table.

Les boîtes écrites à la main (meubles.json) disent l'essentiel : le plateau, l'assise, le dossier.
Ici on cherche ce qu'elles oublient, dans la maille elle-même : pieds, barreaux, traverses, toile
d'une tente, bord d'un bassin. On découpe ce qui reste en petites boîtes, toujours là où cela fait
perdre le plus de vide, et on écrit maison/volumes.json : {meuble: [[x, y, z, demi-tailles]]}.

    godot --headless --path . -s atelier/maison/mailles.gd -- DOSSIER
    python3 atelier/maison/volumes.py DOSSIER
"""

import heapq
import json
import math
import os
import sys
from multiprocessing import Pool

import numpy as np

H = 0.02          # une case (m)
BAS, HAUT = 0.03, 0.62   # à hauteur de chat
PRES = 0.022      # déjà dans une boîte, à peu près
AU_PLUS = 14
GAIN = 0.0007     # m3 : une coupe qui gagne moins ne vaut pas la peine
MOLLES = {"plantes", "fleurs"}


def points(tri):
    """Des points serrés sur toute la surface."""
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    l = np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1))
    l = np.maximum(l, np.linalg.norm(c - b, axis=1))
    out = [a, b, c]
    n = np.ceil(l / (H * 0.8)).astype(int)
    for k in np.unique(n):
        if k < 2:
            continue
        s = n == k
        k = min(k, 90)
        for i in range(k + 1):
            for j in range(k + 1 - i):
                u, v = i / k, j / k
                out.append(a[s] + (b[s] - a[s]) * u + (c[s] - a[s]) * v)
    return np.concatenate(out)


def hors_des_boites(p, boites):
    garde = np.ones(len(p), bool)
    for b in boites:
        x, y, z, dx, dy, dz, a = b["b"][:7]
        q = p - np.array([x, y, z])
        t = math.radians(a)
        c, s = math.cos(t), math.sin(t)
        u = q[:, 0] * c - q[:, 2] * s
        w = q[:, 0] * s + q[:, 2] * c
        haut, large = dy + PRES, PRES
        if b.get("mou"):  # la toile d'un hamac, un coussin : cela se creuse sous lui
            haut, large = np.where(q[:, 1] > 0, dy + 0.22, haut), 0.06
        garde &= ~((abs(u) < dx + large) & (abs(q[:, 1]) < haut) & (abs(w) < dz + large))
    return p[garde]


def hors_des_places(p, ce):
    """Là où il se couche et là où il se pose, rien : le coussin se creuse sous lui."""
    libre = np.zeros(len(p), bool)
    for q in ce.get("places", []):
        x0, z0, x1, z1 = q["r"]
        dedans = (p[:, 0] > x0 - 0.06) & (p[:, 0] < x1 + 0.06)
        dedans &= (p[:, 2] > z0 - 0.06) & (p[:, 2] < z1 + 0.06)
        libre |= dedans & (p[:, 1] > q["y"] - 0.14) & (p[:, 1] < q["y"] + 0.22)
    for d in ce.get("dessus", []):
        dedans = (p[:, 0] > d[1]) & (p[:, 0] < d[3]) & (p[:, 2] > d[2]) & (p[:, 2] < d[4])
        libre |= dedans & (abs(p[:, 1] - d[0]) < 0.06)
    return p[~libre]


def taille(p):
    lo, hi = p.min(0) - H / 2, p.max(0) + H / 2
    return lo, hi, float(np.prod(hi - lo))


def coupe(p):
    """La meilleure coupe de ces cases en deux : (gain, gauche, droite)."""
    lo, hi, v = taille(p)
    mieux = (0.0, None, None)
    for axe in range(3):
        o = np.argsort(p[:, axe], kind="stable")
        q = p[o]
        n = len(q)
        if n < 2:
            continue
        g_lo, g_hi = np.minimum.accumulate(q, 0), np.maximum.accumulate(q, 0)
        d_lo = np.minimum.accumulate(q[::-1], 0)[::-1]
        d_hi = np.maximum.accumulate(q[::-1], 0)[::-1]
        i = np.nonzero(np.diff(q[:, axe]) > H / 2)[0]
        if not len(i):
            continue
        vg = np.prod(g_hi[i] - g_lo[i] + H, axis=1)
        vd = np.prod(d_hi[i + 1] - d_lo[i + 1] + H, axis=1)
        k = int(np.argmin(vg + vd))
        gain = v - float(vg[k] + vd[k])
        if gain > mieux[0]:
            mieux = (gain, q[: i[k] + 1], q[i[k] + 1:])
    return mieux


def volumes(p, eau=False):
    cases = np.unique(np.round(p / H).astype(int), axis=0) * H
    if len(cases) < 3:
        return []
    n = 0
    tas = []

    def pousse(q):
        nonlocal n
        g = coupe(q)
        heapq.heappush(tas, (-g[0], n, q, g))
        n += 1

    pousse(cases)
    while len(tas) < AU_PLUS and -tas[0][0] > GAIN:
        _, _, _, g = heapq.heappop(tas)
        pousse(g[1])
        pousse(g[2])
    out = []
    for _, _, q, _ in tas:
        lo, hi, _ = taille(q)
        if eau:  # l'eau est presque au ras du sol, mais un chat n'y marche pas
            hi[1] = max(hi[1], 0.10)
        if len(q) < 3 or (hi[1] - lo[1] < 0.05 and hi[1] < 0.08):
            continue
        c, d = (lo + hi) / 2, (hi - lo) / 2
        out.append([round(float(x), 3) for x in [*c, *d]])
    return out


def d_un(dossier, i, ce):
    tri = np.fromfile(os.path.join(dossier, i + ".bin"), np.float32).reshape(-1, 3, 3).astype(float)
    bas = 0.10 if ce["rayon"] == "arbres" else BAS
    tri = tri[(tri[:, :, 1].min(1) < HAUT) & (tri[:, :, 1].max(1) > bas)]
    if not len(tri):
        return []
    p = points(tri)
    p = hors_des_boites(p[(p[:, 1] > bas) & (p[:, 1] < HAUT)], ce["boites"])
    p = hors_des_places(p, ce)
    return volumes(p, ce["rayon"] == "eau") if len(p) else []


def main():
    ici = os.path.dirname(os.path.abspath(__file__))
    racine = os.path.join(ici, "..", "..")
    fiches = json.load(open(os.path.join(racine, "maison", "meubles.json")))
    dossier = sys.argv[1]
    noms = [n[:-4] for n in sorted(os.listdir(dossier))]
    noms = [n for n in noms if fiches[n]["rayon"] not in MOLLES and fiches[n].get("boites")]
    with Pool() as bassin:
        trouve = bassin.starmap(d_un, [(dossier, n, fiches[n]) for n in noms], 4)
    tout = {n: v for n, v in zip(noms, trouve) if v}
    combien = [(len(v), n) for n, v in tout.items()]
    with open(os.path.join(racine, "maison", "volumes.json"), "w") as f:
        json.dump(tout, f, separators=(",", ":"))
    print(len(tout), "meubles complétés,", sum(n for n, _ in combien), "volumes")
    print(sorted(combien, reverse=True)[:12])


main()
