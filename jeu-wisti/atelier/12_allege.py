"""Allège modeles/wisti.glb sans changer l'image : moins de points à déplacer, à garder en mémoire et à télécharger.

- les mèches qui ne se voient jamais (poils.gdshader les cache toujours) s'en vont, comme les points que rien n'utilise ;
- une mèche presque droite n'a pas besoin de ses rangs du milieu : on ne les garde que s'ils s'écartent de plus de
  ECART de la ligne droite, dans la forme de départ ou dans une des formes de sa chair ;
- les positions sont arrondies au cent-millième : elles se compressent bien mieux.
On peut le relancer sans risque : la deuxième fois, il n'y a plus rien à enlever.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

ICI = Path(__file__).parent
GLB = Path(sys.argv[1]) if len(sys.argv) > 1 else ICI / "../modeles/wisti.glb"
ECART = 0.0003  # m
PAS = 2.0**-16  # 15 millièmes de millimètre
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
CODES = {np.dtype(v): k for k, v in TYPES.items()}
TAILLES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def ouvre(chemin):
    b = chemin.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20 : 20 + n]), b[20 + n + 8 :]


def lit(j, d, i):
    a = j["accessors"][i]
    t, n, c = TYPES[a["componentType"]], TAILLES[a["type"]], a["count"]

    def bloc(o, t, n, c):
        v = j["bufferViews"][o["bufferView"]]
        return np.frombuffer(d, t, c * n, v.get("byteOffset", 0) + o.get("byteOffset", 0)).reshape(c, n)

    x = bloc(a, t, n, c).copy() if "bufferView" in a else np.zeros((c, n), t)
    if "sparse" in a:
        s = a["sparse"]
        ou = bloc(s["indices"], TYPES[s["indices"]["componentType"]], 1, s["count"]).ravel()
        x[ou] = bloc(s["values"], t, n, s["count"])
    return x


class Ecrit:
    """Range les nouvelles données bout à bout."""

    def __init__(self):
        self.o, self.vues, self.acc = bytearray(), [], []

    def vue(self, x, cible=None):
        while len(self.o) % 4:
            self.o.append(0)
        v = {"buffer": 0, "byteOffset": len(self.o), "byteLength": x.nbytes}
        if cible:
            v["target"] = cible
        self.o += x.tobytes()
        self.vues.append(v)
        return len(self.vues) - 1

    def pose(self, x, modele, creux=False, cible=None):
        a = {k: v for k, v in modele.items() if k in ("componentType", "type", "normalized", "name")}
        a["count"] = len(x)
        if a["componentType"] == 5126 and ("min" in modele or creux):
            a["min"], a["max"] = [[float(v) for v in f(0)] for f in (x.min, x.max)]
        ici = np.flatnonzero(np.any(x != 0, 1)).astype(np.uint32) if creux else None
        if creux and len(ici) < 0.72 * len(x):
            if len(ici):
                a["sparse"] = {
                    "count": len(ici),
                    "indices": {"bufferView": self.vue(ici), "componentType": 5125},
                    "values": {"bufferView": self.vue(x[ici])},
                }
        else:
            a["bufferView"] = self.vue(x, cible)
        self.acc.append(a)
        return len(self.acc) - 1


def arrondit(x):
    return (np.round(x / PAS) * PAS).astype(np.float32)


def meches(faces, n):
    """Le numéro de la mèche de chaque point (-1 : aucune face ne s'en sert)."""
    m = np.arange(n)
    while True:
        bas = m[faces].min(1)
        neuf = m.copy()
        for k in range(3):
            np.minimum.at(neuf, faces[:, k], bas)
        if np.array_equal(neuf, m):
            break
        m = neuf
    sert = np.zeros(n, bool)
    sert[faces] = True
    return np.where(sert, m, -1)


def taille_les_poils(at, formes, faces):
    """Les points à garder, et les faces refaites entre eux."""
    p, uv, g = at["POSITION"], at["TEXCOORD_0"], at["COLOR_0"][:, 1] / 65535.0
    m = meches(faces, len(p))
    code = np.floor(uv[:, 0])
    crete = code >= 128
    seul = np.mod(np.where(crete, code - 128, code), 8) >= 6.5
    jamais = seul & (g <= 0.01) & ~crete  # poils.gdshader : « un poil isolé ferait une rayure dans le dessin »
    ordre = np.lexsort((uv[:, 0], uv[:, 1], m))
    ordre = ordre[(m[ordre] >= 0) & ~jamais[ordre]]
    debut = np.flatnonzero(np.r_[True, np.diff(m[ordre]) != 0])
    combien = np.diff(np.r_[debut, len(ordre)])
    garde, neuves, total = [], [], 0
    for n in np.unique(combien):
        l = ordre[debut[combien == n][:, None] + np.arange(n)]  # une ligne par mèche, deux points par rang
        a = uv[l[:, ::2], 1]
        ecart = np.zeros(a.shape)
        for f in [None, *formes]:
            q = (p if f is None else p + f["POSITION"])[l[:, ::2]]
            ecart = np.maximum(ecart, np.linalg.norm(q - q[:, :1] * (1 - a[..., None]) - q[:, -1:] * a[..., None], axis=2))
        rangs = n // 2
        choix = [(np.zeros(len(l), bool), list(range(rangs)))]
        droite = (ecart.max(1) < ECART) & ~crete[l[:, 0]]
        choix.append((droite, [0, rangs - 1]))
        if rangs == 5:  # un seul pli au milieu suffit-il ?
            milieu = (np.abs(ecart[:, 1] - 0.5 * ecart[:, 2]) < ECART) & (np.abs(ecart[:, 3] - 0.5 * ecart[:, 2]) < ECART)
            choix.append((milieu & ~droite & ~crete[l[:, 0]], [0, 2, 4]))
        choix[0] = (~np.any([c for c, _ in choix[1:]], 0), choix[0][1])
        for qui, r in choix:
            k = l[qui][:, np.ravel([[2 * i, 2 * i + 1] for i in r])]
            garde.append(k.ravel())
            base = total + np.arange(len(k))[:, None] * k.shape[1]
            for i in range(len(r) - 1):
                b = base + 2 * i
                neuves.append(np.hstack([b, b + 1, b + 2, b + 1, b + 3, b + 2]).reshape(-1, 3))
            total += k.size
    return np.concatenate(garde), np.concatenate(neuves)


def main():
    j, d = ouvre(GLB)
    e = Ecrit()
    for maille in j["meshes"]:
        for prim in maille["primitives"]:
            at = {k: lit(j, d, i) for k, i in prim["attributes"].items()}
            formes = [{k: lit(j, d, i) for k, i in f.items()} for f in prim.get("targets", [])]
            faces = lit(j, d, prim["indices"]).reshape(-1, 3).astype(np.int64)
            avant = len(at["POSITION"]), len(faces)
            if maille["name"].startswith("Poils"):
                garde, faces = taille_les_poils(at, formes, faces)
                at = {k: v[garde] for k, v in at.items()}
                formes = [{k: v[garde] for k, v in f.items()} for f in formes]
            if formes:
                at["POSITION"] = arrondit(at["POSITION"])
                for f in formes:
                    f["POSITION"] = arrondit(f["POSITION"])
                    for k in {"NORMAL", "TANGENT"} & f.keys():
                        f[k] = np.where(np.abs(f[k]).max(1, keepdims=True) < 0.004, 0, np.round(f[k] * 4096) / 4096).astype(np.float32)
            print(f"{maille['name']} : {avant[0]} -> {len(at['POSITION'])} points, {avant[1]} -> {len(faces)} triangles")
            ancien = dict(prim["attributes"])
            prim["attributes"] = {k: e.pose(v, j["accessors"][ancien[k]], cible=34962) for k, v in at.items()}
            if formes:
                prim["targets"] = [
                    {k: e.pose(v, j["accessors"][prim["targets"][i][k]], creux=True) for k, v in f.items()}
                    for i, f in enumerate(formes)
                ]
            t = np.uint16 if len(at["POSITION"]) < 65536 else np.uint32
            prim["indices"] = e.pose(
                faces.astype(t).reshape(-1, 1), {"componentType": CODES[np.dtype(t)], "type": "SCALAR"}, cible=34963
            )
    for peau in j.get("skins", []):
        i = peau["inverseBindMatrices"]
        peau["inverseBindMatrices"] = e.pose(lit(j, d, i), j["accessors"][i])
    assert not j.get("images"), "ce modèle ne devait pas avoir d'images"
    for anim in j.get("animations", []):
        for s in anim["samplers"]:
            for k in ("input", "output"):
                i = s[k]
                s[k] = e.pose(lit(j, d, i), j["accessors"][i])
    while len(e.o) % 4:
        e.o.append(0)
    j["accessors"], j["bufferViews"], j["buffers"] = e.acc, e.vues, [{"byteLength": len(e.o)}]
    t = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    t += b" " * (-len(t) % 4)
    tout = struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(e.o)) + struct.pack("<I4s", len(t), b"JSON") + t
    avant = GLB.stat().st_size
    GLB.write_bytes(tout + struct.pack("<I4s", len(e.o), b"BIN\0") + bytes(e.o))
    print(f"{avant / 1e6:.1f} -> {GLB.stat().st_size / 1e6:.1f} Mo")


if __name__ == "__main__":
    main()
