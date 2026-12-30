"""Les robes des autres chats du refuge : peintes par calcul sur la peau du modèle, sans aucune photo.
python3 robes.py taille dossier [nom ...]  ->  dossier/nom.webp (rvb : ce que le poil diffuse) et nom_dessus.webp... tout en un PNG RVBA"""
import os, sys
ICI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.environ.get("GL", ICI + "/bibou"))
from gl import *
from numba import njit, prange
from PIL import Image
from scipy import ndimage as nd

N, OU = int(sys.argv[1]), sys.argv[2]
lisse = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
g = Glb(); NO = g.os(); P = g.at("Wisti", "POSITION").astype(float); I = g.tri("Wisti"); Wp, Jp = g.poids("Wisti")
G2 = g.at("Wisti", "TEXCOORD_1").astype(float)[:, 0]; UV = g.at("Wisti", "TEXCOORD_0").astype(float)
T4 = g.at("Wisti", "TANGENT").astype(float)[:, :3]; COL = g.at("Wisti", "COLOR_0").astype(float); COL /= 65535 if COL.max() > 255 else 255
_, t_, b_ = raster(UV * N, np.ones(len(UV)), I, N, N); ok = t_ >= 0; ti = I[t_[ok]]; bb = b_[ok].astype(np.float32)
ip = lambda A: (A[ti] * bb.reshape(len(ti), 3, *([1] * (A.ndim - 1)))).sum(1).astype(np.float32)
os_ = lambda *l: ip((Wp * np.isin(Jp, [k for k, n in enumerate(NO) if any(n.startswith(m) for m in l)])).sum(1) / Wp.sum(1))
p = ip(P); n = ip(normales(P, I)); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-9; tg = ip(T4); tg /= np.linalg.norm(tg, axis=1)[:, None] + 1e-9
ore = ip(np.where(abs(G2 - .7) < .1, 1., 0.)); truf = ip(np.where(abs(G2) < .1, 1., 0.) * (P[:, 1] > .33)); cous = ip(np.where(abs(G2 - .35) < .1, 1., 0.)); bou = ip(np.where(G2 < -.5, 1., 0.)); nue = ip(COL[:, 3])
pau = os_("paup"); queue = os_("queue"); oreille = os_("oreille")

@njit(parallel=True, cache=True)
def fils(p, t, cell, lon, ns, seed):  # un hasard par poil, étiré dans le sens du poil
    r = np.empty(len(p), np.float32)
    for i in prange(len(p)):
        s = 0.
        for k in range(ns):
            a = (k / max(ns - 1, 1) - .5) * lon; x = (p[i, 0] + t[i, 0] * a) / cell + 1000.; y = (p[i, 1] + t[i, 1] * a) / cell + 1000.; z = (p[i, 2] + t[i, 2] * a) / cell + 1000.
            X = int(x); Y = int(y); Z = int(z); u = x - X; v = y - Y; w = z - Z; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w); c = 0.
            for d in range(8):
                h = np.uint32((X + (d & 1)) * 73856093) ^ np.uint32((Y + ((d >> 1) & 1)) * 19349663) ^ np.uint32((Z + (d >> 2)) * 83492791) ^ np.uint32(seed * 7919)
                h = np.uint32((h ^ (h >> np.uint32(13))) * np.uint32(1274126177)); h = h ^ (h >> np.uint32(16))
                c += (float(h & np.uint32(65535)) / 65535.) * ((u if d & 1 else 1 - u) * (v if (d >> 1) & 1 else 1 - v) * (w if d >> 2 else 1 - w))
            s += c
        r[i] = s / ns
    return r
def egal(h): s = np.sort(h[::37]); return np.searchsorted(s, h).astype(np.float32) / len(s)
fin, moy, gros = egal(fils(p, tg, .00042, .010, 14, 1)), egal(fils(p, tg, .0012, .018, 14, 2)), egal(fils(p, tg, .0040, .030, 10, 3))
tache = lambda cell, seed: egal(fils(p, tg, cell, .012, 5, seed) * .7 + fils(p, tg, cell * .45, .012, 5, seed + 1) * .3)
x, y, z = p.T; ax = abs(x); C = lambda *c: np.array(c, np.float32)
mele = lambda a, b, k: a * (1 - k[:, None]) + b * k[:, None]
oeil_ = np.linalg.norm(np.c_[ax, p[:, 1:]] - C(.0249, .3942, .3727), axis=1)
tete = lisse(z, .255, .285) * lisse(y, .30, .325)
haut = lambda: .25 + .5 * moy * .6 + .5 * fin * .4 + .05

def rayures(seed):
    """Tigré : bandes en travers du corps, anneaux aux pattes et à la queue, traits sur le front et les joues."""
    v = (gros - .5) * .010 + (tache(.05, seed) - .5) * .020
    f = lambda s, pas, plein: lisse(np.sin(2 * np.pi * s / pas) + (moy - .5) * .9, .62 - plein, 1.05 - plein)
    corps = f(z + v + .22 * (y - .2) * np.sign(.05 - z), .040, .22) * lisse(y, .125, .18)
    pattes = f(y + v * .7, .030, .05) * (1 - lisse(y, .13, .17)) * lisse(n[:, 2] * .6 + ax * 6, -.2, .3) * .8
    dos = lisse(ax, .013, .004) * lisse(y, .24, .26) * (1 - tete)
    front = f(x + (gros - .5) * .002, .0165, .25) * lisse(y, .408, .418) * lisse(z, .40, .372) * lisse(ax, .034, .024)
    joues = f(y - .55 * (.36 - z) * 1.0 + (gros - .5) * .003, .019, .10) * lisse(ax, .026, .036) * lisse(y, .335, .345) * lisse(y, .402, .390)
    qz = f(z + v * .5, .034, .25)
    r = np.where(tete > .5, np.maximum(front, joues), np.maximum(corps, np.maximum(pattes, dos)))
    return np.clip(r * (1 - queue) + qz * queue, 0, 1)

def lunettes():
    """Le tour clair de l'oeil : un trait qui s'affine, plus marque dessus et dessous."""
    d = oeil_ + (gros - .5) * .0022; a = np.abs(y - .3942) / (oeil_ + 1e-4)
    return lisse(d, .0232, .0190) * lisse(d, .0160, .0175) * (.30 + .70 * a) * tete

def fini(c, h, truffe, peau, coussin):
    """Truffe, oreilles, coussinets, bouche et bord des yeux, communs à tous."""
    c = c * (.80 + .22 * fin + .18 * moy)[:, None]
    c = mele(c, np.asarray(peau, np.float32) * (.55 + .9 * moy)[:, None], lisse(ore, .35, .75) * lisse(nue, .25, .7))
    c = mele(c, np.asarray(coussin, np.float32) * (.8 + .4 * gros)[:, None], lisse(cous, .3, .7)); c = mele(c, np.asarray(truffe, np.float32) * (.85 + .3 * gros)[:, None], lisse(truf, .3, .7))
    c = mele(c, C(.05, .03, .03) * np.ones((len(c), 1), np.float32), lisse(bou, .3, .7)); c = c * (1 - .97 * np.maximum(lisse(pau * nue, .2, .6), lisse(oeil_, .0168, .0148)))[:, None]
    A = np.zeros((N, N, 4), np.float32); A[ok] = np.c_[np.clip(c, 0, 1), np.clip(h, 0, 1)]; i = nd.distance_transform_edt(~ok, return_distances=False, return_indices=True); return A[i[0], i[1]]

def blanc_du_bas(large=0.):
    """Menton, poitrail, ventre et chaussettes."""
    b = lisse(y + (gros - .5) * .012, .060 + large, .050 + large) * (1 - queue)
    poitrail = lisse(ax + (gros - .5) * .011 + (moy - .5) * .006, .040 + large * .3, .028 + large * .3) * lisse(n[:, 2], -.1, .3) * lisse(y, .13, .16) * lisse(y + (gros - .5) * .026 + (moy - .5) * .014, .325, .285) * lisse(z, .10, .14)
    ventre = lisse(n[:, 1] + (gros - .5) * .14, -.45, -.80) * lisse(y, .10, .13) * (1 - tete)
    museau = lisse(np.hypot(ax * .9, (y - .350)) + (gros - .5) * .004, .029, .023) * lisse(z, .372, .388)
    liste = lisse(ax + (gros - .5) * .003, .0075, .0035) * lisse(y, .36, .37) * lisse(y, .425, .405) * lisse(z, .37, .38)
    return np.clip(np.maximum.reduce([b, poitrail, ventre, museau, liste * (large > 0)]), 0, 1)

def roux():
    r = rayures(11); c = mele(C(.74, .37, .135) * np.ones((len(p), 1), np.float32), C(.47, .155, .040), r * .92)
    pale = np.maximum(lisse(n[:, 1], -.2, -.7) * (1 - tete) * .7, lisse(np.hypot(ax, y - .345), .034, .022) * lisse(z, .37, .39)); c = mele(c, C(.86, .68, .47), pale)
    c = mele(c, C(.88, .72, .52), lunettes() * .55); return fini(c, haut() + .10 - .25 * r * .5, (.60, .30, .25), (.42, .20, .16), (.52, .27, .22))
def gris():
    c = np.ones((len(p), 1), np.float32) * C(.128, .148, .178); c = c * (.86 + .30 * tache(.05, 5))[:, None]; c = mele(c, C(.23, .25, .28), lisse(n[:, 1], -.3, -.8) * .35)
    return fini(c, haut(), (.075, .075, .088), (.13, .095, .095), (.12, .105, .115))
def ecaille():
    a, b = tache(.062, 21), tache(.055, 33); r = rayures(14)
    orange = mele(C(.72, .34, .115) * np.ones((len(p), 1), np.float32), C(.48, .165, .045), r * .7); c = mele(np.ones((len(p), 1), np.float32) * C(.020, .017, .015), orange, lisse(a + (moy - .5) * .03, .50, .53))
    bl = np.maximum(blanc_du_bas(.055), lisse(b - np.clip((y - .17) * 4.5, -.3, .6), .66, .70) * (1 - tete)); c = mele(c, C(.83, .82, .78), bl); h = haut() + .15 * bl
    return fini(c, h, (.62, .34, .32), (.40, .20, .18), (.50, .28, .25))
def tigre():
    r = rayures(17); c = mele(C(.285, .205, .128) * np.ones((len(p), 1), np.float32), C(.022, .018, .015), r); c = mele(c, C(.42, .33, .23), lisse(n[:, 1], -.2, -.7) * (1 - tete) * .6)
    bl = blanc_du_bas(); c = mele(c, C(.82, .81, .77), bl); c = mele(c, C(.62, .54, .43), lunettes() * .6 * (1 - bl)); return fini(c, haut() + .10 * bl, (.42, .20, .18), (.30, .17, .15), (.09, .07, .065))

if __name__ == "__main__":
    s = lambda a: np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-9) ** (1 / 2.4) - .055)
    for nom in sys.argv[3:] or ["roux", "gris", "ecaille", "tigre"]:
        A = globals()[nom](); o = np.concatenate([s(A[..., :3]), A[..., 3:]], -1)
        Image.fromarray((o * 255 + .5).astype(np.uint8), "RGBA").save(f"{OU}/{nom}.png"); print(nom)
