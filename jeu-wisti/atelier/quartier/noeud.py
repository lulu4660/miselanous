# Le nœud de fête : un ruban de satin autour de son cou, noué sous la gorge (scripts/surprises/noeud.gd).
# python3 noeud.py [bibou]   écrit out/quartier/noeud[_bibou].json, que range.gd transforme en ressource.
import numpy as np
from harnais import O, ajoute, coupe, doux, ecrit, noms, sangle

RUBAN, NOEUD = 0, 1
LARGE = .0190
K = 1.5  # sa taille


def nappe(f, nu, nv, q, mat=RUBAN):
    """Une surface f(u, v) -> point, avec ses vraies normales."""
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    p = f(u.ravel(), v.ravel())
    e = 1e-4
    n = np.cross(f(u.ravel() + e, v.ravel()) - f(u.ravel() - e, v.ravel()), f(u.ravel(), v.ravel() + e) - f(u.ravel(), v.ravel() - e))
    i = [(a * nv + b, (a + 1) * nv + b, (a + 1) * nv + b + 1) for a in range(nu - 1) for b in range(nv - 1)]
    i += [(a * nv + b, (a + 1) * nv + b + 1, a * nv + b + 1) for a in range(nu - 1) for b in range(nv - 1)]
    ajoute(p, n, np.c_[u.ravel(), v.ravel()], mat, np.tile(q, (len(p), 1)), i)


c1, c2 = O["cou1"], O["cou2"]
axe = (c2 - c1) / np.linalg.norm(c2 - c1)
L = max(coupe(c1 + axe * .030, axe + np.array((0, .22, 0))), key=len)
R = sangle(L, True, 72, 2.4, LARGE)
p, nm = R[0], R[1]
k = int(np.argmax(p[:, 2] - abs(p[:, 0]) * 3 - p[:, 1] * .6))  # sous la gorge
q = R[4][k, 6:]
z = nm[k] + np.array((0, .10, .15))  # vers l'avant
z[0] = 0
z /= np.linalg.norm(z)
x = np.array((1., 0, 0))
y = np.cross(z, x)
o = p[k] + z * .0065
M = lambda a, b, c: o + (np.outer(a, x) + np.outer(b, y) + np.outer(c, z)) * K

for s in (-1, 1):
    def coque(u, v):  # une boucle pleine : elle part du nœud, s'arrondit et y revient
        a = 2 * np.pi * u
        loin = (1 - np.cos(a)) / 2
        l = .0055 + .0118 * loin ** .7
        pli = .0011 * np.sin(v * np.pi * 5) * (1 - loin) ** 1.2
        return M(s * (.002 + .0395 * loin ** .85), (v - .5) * 2 * l + .0055 * loin, .0098 * np.sin(a) * (.35 + .65 * loin) + pli + .0035 * loin)

    def pan(u, v):  # un pan qui tombe, coupé en V
        bas = u * (.0480 + .0085 * abs(2 * v - 1))
        return M(s * (.004 + .024 * u + .0032 * np.sin(u * 5 + s)) + (v - .5) * (.0085 + .0115 * u), -bas - .002, .0015 + .0042 * np.sin(u * 4.2 + s * .8) * u - .0035 * (1 - u))

    nappe(coque, 41, 9, q)
    nappe(pan, 19, 7, q)


def coeur(u, v):
    a, b = 2 * np.pi * u, np.pi * (v - .5)
    r = 1 + .05 * np.cos(4 * a)
    return M(.0076 * np.cos(b) * np.cos(a) * r, .0096 * np.sin(b), .0068 * np.cos(b) * np.sin(a) * r + .0035)


nappe(coeur, 25, 13, q, NOEUD)
ecrit("noeud", o, q)
