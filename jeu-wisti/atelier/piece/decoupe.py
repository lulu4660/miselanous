"""Découpe les meubles, les feuilles et les rideaux en objets séparés : ce qui est hors du champ n'est plus dessiné.

Dernière étape après la peinture de la pièce ; on peut la relancer sans risque.
"""
import json
import struct
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

DECOR = Path(__file__).resolve().parents[2] / "decor"
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
TAILLES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
# des repères dans la pièce : chaque morceau va avec le plus proche
COINS = {
    "Meubles": {
        "fauteuil": (1.65, 0.5, -0.15),
        "buffet": (1.4, 0.4, -1.75),
        "tableaux": (1.0, 1.4, -1.97),
        "pot": (0.46, 0.15, -1.42),
        "coussin": (-0.36, 0.2, -1.7),
        "plante": (-1.85, 0.3, -1.45),
        "table": (-2.05, 0.5, -0.55),
        "tringle": (-0.95, 2.2, -1.86),
    },
    "Feuilles": {"grande": (-1.85, 1.0, -1.45), "petite": (0.55, 0.6, -1.45)},
    "Rideaux": {"gauche": (-1.75, 1.2, -1.9), "droite": (-0.1, 1.2, -1.9)},
}


def ouvre(f):
    b = f.read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20 : 20 + n]), b[28 + n :]


def lit(j, d, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    t, n = TYPES[a["componentType"]], TAILLES[a["type"]]
    ou = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(d, t, a["count"] * n, ou).reshape(a["count"], n), a


def coupe(nom, at, faces):
    """Les triangles de chaque objet ; ce qui se tient reste ensemble."""
    p = at["POSITION"][0]
    u, k = np.unique(np.round(p, 5), axis=0, return_inverse=True)
    f = k.ravel()[faces]
    paires = np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]]
    n, l = connected_components(coo_matrix((np.ones(2 * len(f)), paires), shape=(len(u), len(u))), directed=False)
    bas, haut = np.full((n, 3), 9.0), np.full((n, 3), -9.0)
    np.minimum.at(bas, l, u)
    np.maximum.at(haut, l, u)
    coins = COINS[nom]
    qui = np.linalg.norm((bas + haut)[:, None] / 2 - np.array(list(coins.values())), axis=2).argmin(1)
    return {f"{nom}_{c}": faces[qui[l[f[:, 0]]] == i] for i, c in enumerate(coins)}


def main():
    for fichier in ("meubles", "vives"):
        f = DECOR / f"{fichier}.glb"
        j, d = ouvre(f)
        if not any(n["name"] in COINS for n in j["nodes"]):
            print(fichier, ": déjà découpé")
            continue
        o, vues, acc, mailles, noeuds = bytearray(), [], [], [], []

        def pose(x, a, cible):
            while len(o) % 4:
                o.append(0)
            vues.append({"buffer": 0, "byteOffset": len(o), "byteLength": x.nbytes, "target": cible})
            o.extend(x.tobytes())
            b = {k: v for k, v in a.items() if k in ("componentType", "type", "normalized")}
            b.update(bufferView=len(vues) - 1, count=len(x))
            if "min" in a:
                b.update(min=x.min(0).tolist(), max=x.max(0).tolist())
            acc.append(b)
            return len(acc) - 1

        for n in j["nodes"]:
            prim = j["meshes"][n["mesh"]]["primitives"][0]
            at = {k: lit(j, d, i) for k, i in prim["attributes"].items()}
            faces = lit(j, d, prim["indices"])[0].reshape(-1, 3).astype(np.int64)
            for nom, t in coupe(n["name"], at, faces).items():
                garde, neuf = np.unique(t, return_inverse=True)
                q = dict(prim)
                q["attributes"] = {k: pose(v[garde], a, 34962) for k, (v, a) in at.items()}
                genre = np.uint16 if len(garde) < 65536 else np.uint32
                code = {"componentType": 5123 if genre is np.uint16 else 5125, "type": "SCALAR"}
                q["indices"] = pose(neuf.astype(genre).reshape(-1, 1), code, 34963)
                mailles.append({"name": nom, "primitives": [q]})
                noeuds.append({**n, "name": nom, "mesh": len(mailles) - 1})
                print(f"{nom:20s} {len(t):6d} triangles {len(garde):6d} points")
        while len(o) % 4:
            o.append(0)
        j.update(nodes=noeuds, meshes=mailles, accessors=acc, bufferViews=vues, buffers=[{"byteLength": len(o)}])
        j["scenes"] = [{**j["scenes"][0], "nodes": list(range(len(noeuds)))}]
        t = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
        t += b" " * (-len(t) % 4)
        tete = struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(o)) + struct.pack("<I4s", len(t), b"JSON") + t
        f.write_bytes(tete + struct.pack("<I4s", len(o), b"BIN\0") + bytes(o))


main()
