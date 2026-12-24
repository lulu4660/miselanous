"""De combien la laisse entre-t-elle dans sa peau ? python3 traverse.py dossier (rempli par essais/traverse.tscn)."""
import glob, sys
import numpy as np
from scipy.spatial import cKDTree

RAYON = 0.0036


def courbe(f, pas=8):
    """La même courbe que dans l'ombreur."""
    t = np.arange(pas)[:, None] / pas
    out = []
    for i in range(len(f) - 3):
        a, b, c, d = f[i : i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return np.concatenate(out)


def lit_peau(nom):
    d = open(nom, "rb").read()
    n, par, os, formes = np.frombuffer(d, "<u4", 4)
    o = 16
    def bloc(t, *f):
        nonlocal o
        a = np.frombuffer(d, t, int(np.prod(f)), o).reshape(f)
        o += a.nbytes
        return a
    p, nor = bloc("<f4", n, 3), bloc("<f4", n, 3)
    b, w = bloc("<i4", n, par), bloc("<f4", n, par)
    return p, nor, b, w, [bloc("<f4", n, 3) for _ in range(formes)], os


P, NOR, OS, POIDS, FORMES, NB = lit_peau(sys.argv[1] + "/peau.bin")
NOMS = [l.split()[0] for l in open(sys.argv[1] + "/os.txt")]
CHEF = OS[np.arange(len(P)), POIDS.argmax(1)]
ou = {}
FACES = np.frombuffer(open(sys.argv[1] + "/faces.bin", "rb").read(), "<i4").reshape(-1, 3)


def tours(x, p):
    """1 dedans, 0 dehors : l'angle sous lequel la peau entière est vue du point."""
    a, b, c_ = (p[FACES[:, k]] - x for k in range(3))
    la, lb, lc = (np.linalg.norm(q, axis=1) for q in (a, b, c_))
    d = la * lb * lc + (a * b).sum(1) * lc + (b * c_).sum(1) * la + (c_ * a).sum(1) * lb
    return abs(np.arctan2((a * np.cross(b, c_)).sum(1), d).sum() / (2 * np.pi))


total, par = [], {}
for nom in sorted(glob.glob(sys.argv[1] + "/*_*.bin")):
    d = open(nom, "rb").read()
    n = np.frombuffer(d, "<u4", 1)[0]
    v = np.frombuffer(d, "<f4", offset=4).astype(float)
    fil = v[: n * 3].reshape(-1, 3)
    T = v[n * 3 : n * 3 + NB * 12].reshape(NB, 4, 3)
    q = P.astype(float)
    for k, f in zip(v[n * 3 + NB * 12 :], FORMES):
        if k:
            q = q + k * (f - P)
    M = np.einsum("ij,ijkl->ikl", POIDS, T[OS])
    p = np.einsum("ij,ijk->ik", q, M[:, :3]) + M[:, 3]
    nor = np.einsum("ij,ijk->ik", NOR, M[:, :3])
    nor /= np.linalg.norm(nor, axis=1)[:, None] + 1e-9
    c = courbe(fil)
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    dist, i = cKDTree(p).query(c, k=6)
    # dehors si la peau la plus proche lui tourne la face
    w = 1.0 / (dist + 1e-4)
    s = (np.einsum("ijk,ijk->ij", c[:, None] - p[i], nor[i]) * w).sum(1) / w.sum(1)
    s = np.where(dist[:, 0] < 0.12, s, 1.0)
    # sous lui, au ras du sol, elle a le droit d'être cachée : il est couché dessus
    dedans = np.where((long > 0.025) & (c[:, 1] > 0.025), np.maximum(0.0, RAYON - s), 0.0)  # l'attache touche le harnais, c'est normal
    for q in np.where(dedans > 0.003)[0]:  # dans un pli, la peau trompe : on regarde combien de fois elle entoure le point
        if tours(c[q], p) < 0.5:
            dedans[q] = 0.0
    pire = int(dedans.argmax())
    for q in np.where(dedans > 0.004)[0]:
        k = nom.split("/")[-1].split("_")[0] + " " + NOMS[CHEF[i[q, 0]]]
        ou.setdefault(k, []).append((dedans[q] * 1000, long[q] * 100))
    total.append((dedans.max(), nom.split("/")[-1], long[pire], np.linalg.norm(np.diff(c, axis=0), axis=1)[dedans[1:] > 0.004].sum(), dist[:6, 0].min()))
    par.setdefault(nom.split("/")[-1].split("_")[0], []).append(total[-1])
for k, l in par.items():
    d = np.array([t[0] for t in l]) * 1000
    print(f"{k:8s} {len(l)} relevés ; entre de plus de 4 mm : {np.mean(d > 4) * 100:.0f} % ; au pire {d.max():.0f} mm ; "
          f"longueur cachée au pire {max(t[3] for t in l) * 100:.0f} cm ; attache à {np.mean([t[4] for t in l]) * 1000:.0f} mm de la peau")
for t in sorted(total, reverse=True)[:6]:
    print(f"   {t[1]} : {t[0] * 1000:.0f} mm, à {t[2] * 100:.0f} cm de l'attache")
for k, l in sorted(ou.items(), key=lambda t: -len(t[1]))[:14]:
    l = np.array(l)
    print(f"   {k:18s} {len(l):5d} points, {l[:, 0].mean():.0f} mm en moyenne, de {l[:, 1].min():.0f} à {l[:, 1].max():.0f} cm de l'attache")
