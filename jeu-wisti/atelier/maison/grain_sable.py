"""Les grains de la litière, vus de près : une image qui se répète, de quelques centimètres de côté.

Rouge et vert : la pente du grain. Bleu : sa clarté. Transparence : le creux entre les grains.
"""
import sys
import numpy as np
from PIL import Image

COTE = 512
COMBIEN = 2300


def grains(cote=COTE, combien=COMBIEN, graine=11):
    g = np.random.default_rng(graine)
    p = g.uniform(0, cote, (combien, 2))
    for _ in range(3):  # ils se poussent un peu : ni amas, ni trous
        d = p[:, None] - p[None]
        d -= cote * np.round(d / cote)
        l = np.hypot(d[..., 0], d[..., 1]) + 1e-6
        pousse = np.where(l < 11.5, (11.5 - l) * 0.30, 0)
        np.fill_diagonal(pousse, 0)
        p = (p + (d / l[..., None] * pousse[..., None]).sum(1)) % cote
    haut = np.full((cote, cote), -9.0)
    qui = np.zeros((cote, cote), int)
    r = g.uniform(4.6, 7.8, combien)
    a = g.uniform(0, np.pi, combien)
    e = g.uniform(0.72, 1.0, combien)
    leve = g.uniform(0, 2.6, combien)
    for i in range(combien):
        x0, y0 = p[i]
        ix = np.arange(int(x0) - 9, int(x0) + 11)
        iy = np.arange(int(y0) - 9, int(y0) + 11)
        X, Y = np.meshgrid(ix - x0, iy - y0)
        u = (X * np.cos(a[i]) + Y * np.sin(a[i])) / r[i]
        v = (Y * np.cos(a[i]) - X * np.sin(a[i])) / (r[i] * e[i])
        # une petite pierre un peu carrée, plutôt qu'une bille
        q = (np.abs(u) ** 2.6 + np.abs(v) ** 2.6) ** (1 / 2.6)
        h = np.where(q < 1, r[i] * 0.8 * np.sqrt(np.clip(1 - q * q, 0, 1)) + leve[i], -9)
        yy, xx = np.meshgrid(iy % cote, ix % cote, indexing="ij")
        mieux = h > haut[yy, xx]
        haut[yy[mieux], xx[mieux]] = h[mieux]
        qui[yy[mieux], xx[mieux]] = i
    haut = np.maximum(haut, -1.5)
    gx = (np.roll(haut, -1, 1) - np.roll(haut, 1, 1)) * 0.5
    gy = (np.roll(haut, -1, 0) - np.roll(haut, 1, 0)) * 0.5
    n = 1 / np.sqrt(gx**2 + gy**2 + 1.4)
    ton = g.normal(0.60, 0.13, combien)
    ton[g.uniform(size=combien) < 0.055] = 0.13  # quelques grains sombres
    ton[g.uniform(size=combien) < 0.05] = 0.97  # et de tout clairs
    b = np.where(haut > -1.4, ton[qui], 0.35)
    creux = np.clip((haut + 1.5) / 7.0, 0, 1)
    im = np.stack([0.5 - 0.5 * gx * n, 0.5 - 0.5 * gy * n, b, creux], -1)
    return (np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8)


if __name__ == "__main__":
    Image.fromarray(grains()).resize((256, 256), Image.LANCZOS).save(sys.argv[1])
