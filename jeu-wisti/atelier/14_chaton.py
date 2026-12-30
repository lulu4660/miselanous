"""La forme d'un chaton de trois mois, dans le même modèle : une forme de plus (« chaton »), comme celle de Bibou.

Regardé sur des photos de vrais chatons : museau court, menton fin, front bombé, grands yeux, cou mince, ventre levé, pattes fines
aux gros coussinets, queue en pointe. Sa taille, celle de sa tête et de ses oreilles sont données par les os (scripts/croissance.gd).
On peut le relancer : l'ancienne forme est remplacée. Ensuite : fait_paliers et fait_silhouette (essais).
"""
import importlib

import numpy as np

bibou = importlib.import_module("13_bibou")
lisse = bibou.lisse
NOM = "chaton"
YEUX = 1.21
OEIL = np.array([0.0249, 0.3951, 0.3735])
ARRIERE = [(0.034, 0.296, -0.12), (0.050, 0.178, -0.064), (0.033, 0.108, -0.200), (0.030, 0.018, -0.198)]
AVANT = [(0.046, 0.266, 0.246), (0.052, 0.178, 0.184), (0.037, 0.052, 0.208), (0.036, 0.014, 0.216)]
QUEUE = [
    (0, 0.340, -0.155),
    (0, 0.320, -0.198),
    (0, 0.290, -0.245),
    (0, 0.256, -0.290),
    (0, 0.220, -0.333),
    (0, 0.185, -0.376),
    (0, 0.156, -0.421),
    (0, 0.130, -0.462),
]
COU = [(0, 0.292, 0.170), (0, 0.330, 0.235), (0, 0.372, 0.290)]


def autour(p, ligne):
    """Le point le plus proche sur la ligne d'os, et où l'on en est le long d'elle (0 à 1)."""
    ligne = np.array(ligne, float)
    pas = np.linalg.norm(np.diff(ligne, axis=0), axis=1)
    fait = np.concatenate([[0], np.cumsum(pas)]) / pas.sum()
    mieux, ou, la = np.full(len(p), 9.0), np.zeros_like(p), np.zeros(len(p))
    for k in range(len(pas)):
        a, d = ligne[k], ligne[k + 1] - ligne[k]
        t = np.clip((p - a) @ d / (d @ d), 0, 1)
        q = a + t[:, None] * d
        e = np.linalg.norm(p - q, axis=1)
        ici = e < mieux
        mieux[ici], ou[ici], la[ici] = e[ici], q[ici], (fait[k] + t * (fait[k + 1] - fait[k]))[ici]
    return ou, la


def part(at, os, noms):
    """De combien chaque point suit ces os."""
    w, tout = np.zeros(len(at["POSITION"])), 0
    for n in "01":
        if "JOINTS_" + n in at:
            q = np.isin(at["JOINTS_" + n].astype(int), [i for i, o in enumerate(os) if o.split(".")[0] in noms])
            p = at["WEIGHTS_" + n].astype(float)
            w, tout = w + (p * q).sum(1), tout + p.sum(1)
    return w / tout


def visage(p):
    x, y, z = p.T
    u = np.zeros_like(p)
    # le museau : court, étroit, le menton fin
    m = lisse(z, 0.376, 0.396) * (1 - lisse(y, 0.392, 0.412))
    u[:, 2] += -(z - 0.376) * 0.28 * m
    u[:, 0] += -x * 0.13 * m
    u[:, 1] += (0.374 - y) * 0.12 * m
    # les joues et la mâchoire
    j = lisse(z, 0.300, 0.330) * (1 - lisse(z, 0.375, 0.395)) * (1 - lisse(y, 0.372, 0.402))
    u[:, 0] += -x * 0.13 * j
    u[:, 1] += (0.374 - y).clip(0) * 0.14 * j
    # le front bombé, entre les oreilles et les yeux
    f = lisse(y, 0.402, 0.430) * lisse(z, 0.290, 0.335) * np.exp(-((x / 0.030) ** 2))
    u[:, 1] += 0.0045 * f
    u[:, 2] += 0.0035 * f * lisse(z, 0.335, 0.365)
    # de grands yeux : la peau s'écarte autour
    for s in (1, -1):
        d = p - OEIL * [s, 1, 1]
        r = np.linalg.norm(d, axis=1)
        u += d * ((YEUX - 1) * (1 - lisse(r, 0.018, 0.040)))[:, None]
    return u


def corps(at, os):
    p = at["POSITION"].astype(float)
    x, y, z = p.T
    signe = np.sign(x) + (x == 0)
    droit = np.abs(p) * [1, 0, 0] + p * [0, 1, 1]  # le côté droit vaut le gauche
    u = np.zeros_like(p)
    tete = part(at, os, ["tete", "oreille", "oeil", "paupH", "paupB"])
    u += visage(p) * tete[:, None]
    for noms, ligne, haut in (
        (["jambe", "meta", "pied", "flanc", "genou", "tibia", "jarret", "plante"], ARRIERE, 0.92),
        (["avantbras", "main", "doigts", "poitrail", "coude", "radius", "poignet", "paume"], AVANT, 0.93),
    ):
        w = part(at, os, noms)
        q, _ = autour(droit, ligne)
        d = (droit - q) * ((haut - 1) * lisse(y, 0.030, 0.075))[:, None]
        # de gros coussinets sur des pattes fines
        d += (droit - q) * [0.06, 0.03, 0.06] * (1 - lisse(y, 0.025, 0.050))[:, None]
        u += d * w[:, None] * np.stack([signe, np.ones_like(x), np.ones_like(x)], 1)
    w = part(at, os, ["queue%d" % i for i in range(1, 8)])
    q, t = autour(p, QUEUE)
    u += (p - q) * ((np.interp(t, [0, 0.3, 1], [0.92, 0.84, 0.60]) - 1) * w)[:, None]
    # le tronc : moins large, le ventre levé, le dos à sa place
    w = part(
        at,
        os,
        ["bassin", "dos1", "dos2", "dos3", "dos4", "omo", "epaule", "aisselle", "deltoide", "triceps"]
        + ["cuisse", "aine", "fesse", "quadriceps", "racine"],
    )
    tour = np.interp(z, [-0.20, -0.10, 0.02, 0.12, 0.24], [0.90, 0.92, 0.92, 0.90, 0.86])
    u[:, 0] += x * (tour - 1) * w
    bas = np.interp(z, [-0.20, -0.10, 0.02, 0.12, 0.24], [0.97, 0.96, 0.98, 0.95, 0.92])
    u[:, 1] += (y - 0.335).clip(None, 0) * (bas - 1) * w
    # le cou, fin sous une grosse tête
    w = part(at, os, ["cou1", "cou2"])
    q, t = autour(p, COU)
    u += (p - q) * ((np.interp(t, [0, 0.5, 1], [0.84, 0.80, 0.90]) - 1) * w)[:, None]
    return u


def duvet(q):
    """Un poil de bébé, plus long sur le corps et la tête, ras sur les pattes et le museau."""
    x, y, z = q.T
    corps = lisse(y, 0.10, 0.22)
    queue = 1 - lisse(z, -0.24, -0.17)
    museau = lisse(z, 0.36, 0.385)
    return 1 + 0.60 * corps * (1 - queue) * (1 - museau) + 0.10 * queue


def main():
    j, d, lit = bibou.ouvre_le_modele()
    os = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]
    at, faces = lit["Wisti"]
    peau = bibou.Peau(at["POSITION"].astype(float), corps(at, os), faces)
    neuf = {"Wisti": (peau.u, peau.dn)}
    for nom, plus_long in (("Poils1", duvet), ("Moustaches", lambda q: np.full(len(q), 0.88))):
        a, fa = lit[nom]
        neuf[nom] = bibou.suit_son_pied(
            peau, a["POSITION"].astype(float), a["TEXCOORD_0"][:, 1].astype(float), fa, plus_long
        )
    for nom in ("Oeil_L", "Oeil_R"):
        q = lit[nom][0]["POSITION"].astype(float)
        neuf[nom] = (q - OEIL * [1 if nom.endswith("L") else -1, 1, 1]) * (YEUX - 1), np.zeros_like(q)
    bibou.ecrit(j, d, lit, NOM, neuf)


if __name__ == "__main__":
    main()
