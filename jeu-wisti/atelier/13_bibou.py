"""La forme de Bibou, dans le même modèle que Wisti : même squelette, mêmes mouvements, une forme de plus (« bibou »).

bibou/forme.npz dit de combien chaque point de la peau de Wisti se déplace pour devenir celle de Bibou (bibou/bibou.sh :
contours et repères relevés sur cinq photos). Ici, on y ajoute ce qui pousse dessus : les mèches et les moustaches suivent leur pied,
et le poil de sa collerette est plus long. On peut le relancer : l'ancienne forme est remplacée.
"""
import importlib
import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

allege = importlib.import_module("12_allege")
ICI = Path(__file__).parent
GLB = ICI / "../modeles/wisti.glb"
NOM = "bibou"
COLLERETTE = 1.30  # poil du cou et du poitrail
MOUSTACHES = 1.18
YEUX = 1.13  # les siens sont plus grands, et un peu plus bas (forme7.py)
PLUS_BAS = np.array([0.0, -0.0009, -0.0008])


def lisse(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normales(p, faces):
    """Une seule normale par endroit, même là où la peau est cousue."""
    u = np.unique((p * 1e5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    f = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
    n = np.stack([np.bincount(u[faces].T.ravel(), np.tile(f[:, k], 3), u.max() + 1) for k in range(3)], 1)[u]
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-15)[:, None]


class Peau:
    def __init__(self, p, u, faces):
        self.p, self.u, self.arbre = p, u, cKDTree(p)
        self.dn = normales(p + u, faces) - normales(p, faces)

    def en(self, q, k=6):
        d, i = self.arbre.query(q, k=k)
        w = 1 / (d + 2e-4) ** 2
        w /= w.sum(1, keepdims=True)
        return (self.u[i] * w[..., None]).sum(1), (self.dn[i] * w[..., None]).sum(1)


def suit_son_pied(peau, p, avance, faces, plus_long):
    """Chaque mèche se déplace d'un bloc avec son pied, et s'allonge."""
    m = allege.meches(faces, len(p))
    pied = np.zeros((m.max() + 1, 3))
    combien = np.zeros(m.max() + 1)
    bas = np.full(m.max() + 1, 9.0)
    np.minimum.at(bas, m, avance)
    k = avance <= bas[m] + 1e-4
    np.add.at(pied, m[k], p[k])
    np.add.at(combien, m[k], 1)
    pied = (pied / np.maximum(combien, 1)[:, None])[m]
    u, dn = peau.en(pied)
    return u + (p - pied) * (plus_long(pied) - 1)[:, None], dn


def dans_la_collerette(p):
    x, y, z = p.T
    q = lisse(z, 0.150, 0.200) * (1 - lisse(z, 0.310, 0.345)) * lisse(y, 0.200, 0.250) * (1 - lisse(y, 0.335, 0.370))
    return 1 + (COLLERETTE - 1) * q


def main():
    j, d, lit = ouvre_le_modele()
    f = np.load(ICI / "bibou/forme.npz")
    at, faces = lit["Wisti"]
    p = at["POSITION"].astype(float)
    ecart, qui = cKDTree(f["p"].astype(float)).query(p)
    assert ecart.max() < 5e-4, "la peau a changé : relancer bibou/4_forme.py"
    peau = Peau(p, f["u"][qui].astype(float), faces)
    neuf = {"Wisti": (peau.u, peau.dn)}
    for nom, plus_long in (("Poils1", dans_la_collerette), ("Moustaches", lambda q: np.full(len(q), MOUSTACHES))):
        a, fa = lit[nom]
        neuf[nom] = suit_son_pied(peau, a["POSITION"].astype(float), a["TEXCOORD_0"][:, 1].astype(float), fa, plus_long)
    for nom in ("Oeil_L", "Oeil_R"):
        q = lit[nom][0]["POSITION"].astype(float)
        centre = np.array([0.0249 if nom.endswith("L") else -0.0249, 0.3951, 0.3735])
        neuf[nom] = (q - centre) * (YEUX - 1) + PLUS_BAS, np.zeros_like(q)
    ecrit(j, d, lit, NOM, neuf)


def ouvre_le_modele():
    """Le fichier du modèle, et tout ce qu'il contient : attributs et faces de chaque maille."""
    j, d = allege.ouvre(GLB)
    lit = {}
    for maille in j["meshes"]:
        prim = maille["primitives"][0]
        lit[maille["name"]] = {k: allege.lit(j, d, i) for k, i in prim["attributes"].items()}, allege.lit(
            j, d, prim["indices"]
        ).reshape(-1, 3).astype(np.int64)
    return j, d, lit


def ecrit(j, d, lit, forme, neuf):
    """Range cette forme dans le modèle, à la place de l'ancienne s'il y en avait une. neuf : maille -> (déplacement, normale)."""
    e = allege.Ecrit()
    decrit = {"componentType": 5126, "type": "VEC3"}
    for maille in j["meshes"]:
        nom, prim = maille["name"], maille["primitives"][0]
        ancien = dict(prim["attributes"])
        prim["attributes"] = {k: e.pose(v, j["accessors"][ancien[k]], cible=34962) for k, v in lit[nom][0].items()}
        noms = maille.get("extras", {}).get("targetNames", [])
        cibles = [
            {k: e.pose(allege.lit(j, d, i), j["accessors"][i], creux=True) for k, i in t.items()}
            for n, t in zip(noms, prim.get("targets", []))
            if n != forme
        ]
        noms = [n for n in noms if n != forme]
        if nom in neuf:
            u, dn = neuf[nom]
            dn = np.where(np.abs(dn).max(1, keepdims=True) < 0.004, 0, np.round(dn * 4096) / 4096).astype(np.float32)
            t = {"POSITION": e.pose(allege.arrondit(u), decrit, creux=True)}
            if nom != "Moustaches":  # sur une moustache, la normale dit son sens
                t["NORMAL"] = e.pose(dn, decrit, creux=True)
                t["TANGENT"] = e.pose(np.zeros_like(dn), decrit, creux=True)
            cibles.append(t)
            noms.append(forme)
            maille["weights"] = [0.0] * len(noms)
            maille["extras"] = {"targetNames": noms}
            prim["targets"] = cibles
            print(nom, "bouge au plus de", (np.linalg.norm(u, axis=1).max() * 1000).round(1), "mm")
        faces = lit[nom][1]
        t = np.uint16 if len(lit[nom][0]["POSITION"]) < 65536 else np.uint32
        prim["indices"] = e.pose(
            faces.astype(t).reshape(-1, 1), {"componentType": allege.CODES[np.dtype(t)], "type": "SCALAR"}, cible=34963
        )
    for s in j.get("skins", []):
        i = s["inverseBindMatrices"]
        s["inverseBindMatrices"] = e.pose(allege.lit(j, d, i), j["accessors"][i])
    for anim in j.get("animations", []):
        for s in anim["samplers"]:
            for k in ("input", "output"):
                s[k] = e.pose(allege.lit(j, d, s[k]), j["accessors"][s[k]])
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
