"""Le corps de Wisti en quelques formes rondes, calées sur sa vraie peau dans toutes ses postures : la laisse glisse dessus.
python3 enveloppe.py dossier   (rempli par essais/traverse.tscn) écrit scripts/balade/enveloppe.gd"""
import glob, os, sys
import numpy as np
from scipy.optimize import least_squares

ICI = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], sys.argv[1]]
D = sys.argv[1]
d = open(D + "/peau.bin", "rb").read()
n, par, nb, nf = (int(x) for x in np.frombuffer(d, "<u4", 4))
b = np.frombuffer(d, "<f4", offset=16)
NOR = b[n * 3 : n * 6].reshape(n, 3).astype(float)
P = b[: n * 3].reshape(n, 3).astype(float)
o = n * 6
OS = np.frombuffer(d, "<i4", n * par, 16 + o * 4).reshape(n, par)
W = b[o + n * par : o + 2 * n * par].reshape(n, par).astype(float)
F = b[o + 2 * n * par :].reshape(nf, n, 3).astype(float)
NOMS, REPOS = [], []
for l in open(D + "/os.txt"):
    q = l.split()
    NOMS.append(q[0]); REPOS.append([float(x) for x in q[1:]])
ID = {k: i for i, k in enumerate(NOMS)}
REPOS = np.array(REPOS)

# nœud : os, décalage depuis cet os, rayon. Les paires n'ont que leur côté gauche, l'autre est son miroir.
MILIEU = {
    "bassin_b": ("bassin", (0, -0.150, 0.03), 0.075),
    "dos_b": ("dos3", (0, -0.140, 0), 0.080),
    "garrot_b": ("cou1", (0, -0.150, 0.0), 0.080),
    "cou": ("cou2", (0, -0.03, 0.0), 0.070), "crane": ("tete", (0, 0.012, 0.045), 0.060), "museau": ("tete", (0, -0.025, 0.105), 0.030),
    "q1": ("queue1", (0, 0, 0), 0.026), "q3": ("queue3", (0, 0, 0), 0.024), "q5": ("queue5", (0, 0, 0), 0.022), "q7": ("queue7", (0, 0, 0), 0.018),
}
PAIRES = {
    "hanche": ("cuisse", (0, -0.03, 0), 0.055), "genou": ("jambe", (0, 0, 0), 0.040), "jarret": ("meta", (0, 0, 0), 0.020), "pied": ("pied", (0, 0, 0.01), 0.018),
    "epaule": ("epaule", (0, 0, 0), 0.050), "coude": ("avantbras", (0, 0, 0), 0.034), "poignet": ("main", (0, 0, 0), 0.020), "main": ("doigts", (0, 0, 0.01), 0.018),
    "oreille": ("oreille", (0, 0.0, 0), 0.028), "pointe": ("oreille", (0.012, 0.045, 0), 0.008),
}
ECHINE = [(0, z) for z in (-0.180, -0.130, -0.075, -0.020, 0.035, 0.090, 0.145)] + [(x, z) for x in (0.048, -0.048) for z in (0.10, 0.15)]  # le long du dos : de vrais points de la peau, leur boule est juste dessous
LIENS = [(f"e{k}", f"e{k + 1}") for k in range(6)] + [("e6", "cou"), ("e7", "e8"), ("e9", "e10"), ("bassin_b", "dos_b"), ("dos_b", "garrot_b"), ("garrot_b", "cou"),
         ("cou", "crane"), ("crane", "museau"), ("e0", "q1"), ("q1", "q3"), ("q3", "q5"), ("q5", "q7")]
LIENS_P = [("hanche", "genou"), ("genou", "jarret"), ("jarret", "pied"), ("epaule", "coude"), ("coude", "poignet"), ("poignet", "main"), ("oreille", "pointe")]

noeuds, x0 = [], []
for k, (os_, e, r) in MILIEU.items():
    noeuds.append((k, os_, 0)); x0 += [*e, r]
for c, s in (("L", 1), ("R", -1)):
    for k, (os_, e, r) in PAIRES.items():
        noeuds.append((k + "." + c, os_ + "." + c, s))
        if s > 0:
            x0 += [*e, r]
x0 = np.array(x0, float)
haut = [int(np.where((np.abs(P[:, 2] - z) < 0.012) & (np.abs(P[:, 0] - x) < 0.012) & (NOR[:, 1] > 0.3), P[:, 1], -1).argmax()) for x, z in ECHINE]
N = [q[0] for q in noeuds] + [f"e{k}" for k in range(len(ECHINE))]
x0 = np.concatenate([x0, np.array([0.085] * 7 + [0.050] * 4)])
L = [(N.index(a), N.index(b_)) for a, b_ in LIENS] + [(N.index(a + c), N.index(b_ + c)) for c in (".L", ".R") for a, b_ in LIENS_P]
A = np.array([l[0] for l in L]); B = np.array([l[1] for l in L])
OSN = np.array([ID[q[1]] for q in noeuds])
nm, np_ = len(MILIEU), len(PAIRES)
nx = 4 * (nm + np_)


def deplie(x):
    x = x[:nx]
    x = x.reshape(-1, 4)
    q = np.concatenate([x, x[nm:] * [-1, 1, 1, 1]])
    q[:nm, 0] = 0
    return REPOS[OSN] + q[:, :3], q[:, 3]


rng = np.random.default_rng(1)
fich = sorted(glob.glob(D + "/*_*.bin"))
fich = fich[:: max(1, len(fich) // 18)]
choix = rng.choice(n, 1000, replace=False)
T, PEAU, LOIN, EH, EN = [], [], [], [], []
DOS = ((NOR[choix, 1] > 0.3) & (P[choix, 1] > 0.33) & (np.abs(P[choix, 2]) < 0.19)).astype(float)  # c'est là qu'elle repose
for f in fich:
    d = open(f, "rb").read()
    k = int(np.frombuffer(d, "<u4", 1)[0]); v = np.frombuffer(d, "<f4", offset=4).astype(float)
    t = v[k * 3 : k * 3 + nb * 12].reshape(nb, 4, 3)
    q = P[choix] + np.einsum("k,kij->ij", v[k * 3 + nb * 12 :], F[:, choix] - P[choix])
    m = np.einsum("ij,ijkl->ikl", W[choix], t[OS[choix]])
    f_ = v[k * 3 + nb * 12 :]
    mh = np.einsum("ij,ijkl->ikl", W[haut], t[OS[haut]])
    ph = P[haut] + np.einsum("k,kij->ij", f_, F[:, haut] - P[haut])
    EH.append(np.einsum("ij,ijk->ik", ph, mh[:, :3]) + mh[:, 3]); EN.append(np.einsum("ij,ijk->ik", NOR[haut], mh[:, :3]))
    T.append(t[OSN]); PEAU.append(np.einsum("ij,ijk->ik", q, m[:, :3]) + m[:, 3])
    v = np.einsum("ij,ijk->ik", NOR[choix], m[:, :3])
    LOIN.append((PEAU[-1] + 0.022 * v / np.linalg.norm(v, axis=1)[:, None])[::2])  # à 2 cm de la peau, il n'y a plus rien
T, PEAU, LOIN, EH, EN = (np.array(q) for q in (T, PEAU, LOIN, EH, EN))


def ecart(x, ou):
    c, r = deplie(x)
    w = np.einsum("ij,pijk->pik", c, T[:, :, :3]) + T[:, :, 3]
    w = np.concatenate([w, EH - EN * x[nx:, None]], axis=1)
    r = np.concatenate([r, x[nx:]])
    a, ab = w[:, A][:, None], (w[:, B] - w[:, A])[:, None]
    ap = ou[:, :, None] - a
    t = np.clip((ap * ab).sum(-1) / ((ab * ab).sum(-1) + 1e-9), 0, 1)
    return (np.linalg.norm(ap - ab * t[..., None], axis=-1) - (r[A] + (r[B] - r[A]) * t)).min(-1)


def reste(x):
    e = ecart(x, PEAU) + 0.001
    return np.concatenate([np.where(e > 0, (5.0 + 1.5 * DOS) * e, (0.7 + 1.3 * DOS) * e).ravel(), 2.0 * np.minimum(ecart(x, LOIN), 0.0).ravel(), (x - x0) * 1.5])


dit = lambda nom, e: print(f"{nom} : dépasse de plus de 5 mm {np.mean(e > .005) * 100:.1f} %, de 10 mm {np.mean(e > .010) * 100:.1f} % ; "
                           f"enveloppe trop large, moitié sous {-np.median(e) * 1000:.0f} mm, 90 % sous {-np.quantile(e, .1) * 1000:.0f} mm")
dit("avant", ecart(x0, PEAU))
libre = np.concatenate([np.tile([0.045, 0.045, 0.045, 0.0], nx // 4), np.zeros(len(ECHINE))])
r0 = np.where((np.arange(len(x0)) % 4 == 3) | (np.arange(len(x0)) >= nx), x0, 0)
borne_b, borne_h = x0 - libre - 0.35 * r0, x0 + libre + 0.6 * r0
s = least_squares(reste, x0, loss="soft_l1", f_scale=0.01, max_nfev=7, bounds=(borne_b, borne_h))
dit("après", ecart(s.x, PEAU)); dit("le dos", ecart(s.x, PEAU)[:, DOS > 0])
print(f"dans le vide : {np.mean(ecart(s.x, LOIN) < 0) * 100:.1f} %")
c, r = deplie(s.x)
v3 = lambda p: "Vector3(%s)" % ", ".join(f"{q:.4f}" for q in p)
t = "class_name Enveloppe\n## Son corps en formes rondes (écrit par atelier/quartier/enveloppe.py) : os, point au repos, rayon.\n\nconst NOEUDS := [\n"
for (nom, os_, _), p, q in zip(noeuds, c, r):
    t += f'\t["{os_}", {v3(p)}],  ## {nom}\n'
t += "]\n## Le long du dos, de vrais points de la peau : point, ses os, leurs poids,\n## et ce que chaque forme le déplace.\nconst ECHINE := [\n"
for k, h in enumerate(haut):
    g = W[h] > 0.02
    w = W[h][g] / W[h][g].sum()
    centre = P[h] - NOR[h] / np.linalg.norm(NOR[h]) * s.x[nx + k]
    t += "\t[\n\t\t" + v3(centre) + ",\n\t\t[" + ", ".join(f'"{NOMS[q]}"' for q in OS[h][g]) + "],\n\t\t[" + ", ".join(f"{q:.4f}" for q in w) + "],\n\t\t[\n"
    t += "".join(f"\t\t\t{v3(F[m, h] - P[h])},\n" for m in range(nf)) + "\t\t]\n\t],\n"
r = np.concatenate([r, s.x[nx:]])
t += "]\n## Qui est relié à qui (les points du dos viennent après les autres).\nconst LIENS: Array[Vector2i] = [\n" + "".join(f"\tVector2i({a}, {b_}),\n" for a, b_ in L) + "]\n"
t += "## Au début et à la fin de chaque lien.\nconst RAYONS: Array[Vector2] = [\n" + "".join(f"\tVector2({r[a]:.4f}, {r[b_]:.4f}),\n" for a, b_ in L) + "]\n"
open(ICI + "/../../scripts/balade/enveloppe.gd", "w").write(t)
print("rayons du dos :", s.x[nx:].round(3)); print(len(N), "nœuds,", len(L), "formes")
