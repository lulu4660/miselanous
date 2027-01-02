"""Le soleil tamisé par un feuillage (maison/ombrage.webp), image qui se répète : python3 ombrage.py

Entre les feuilles, chaque trou projette une image du soleil : un disque mou. On dessine des feuilles
au hasard, à trois hauteurs, puis on étale chacune d'un disque d'autant plus large qu'elle est haute.
"""
import os

import cv2
import numpy as np

N = 512  # pour 3,2 m
ICI = os.path.dirname(os.path.abspath(__file__))


def feuilles(g, combien, taille, nue):
    """Des feuilles sur un carré qui se répète ; nue : là où il n'en pousse pas."""
    c = np.zeros((N * 3, N * 3), np.uint8)
    faites = 0
    while faites < combien:
        x, y = g.uniform(0, N, 2)
        if g.uniform() < nue[int(y), int(x)]:
            continue
        faites += 1
        t = taille * g.uniform(0.6, 1.3)
        a = g.uniform(0, 360)
        for i in range(3):
            for j in range(3):
                centre = (int((x + N * i) * 16), int((y + N * j) * 16))
                cv2.ellipse(c, centre, (int(t * 16), int(t * 8)), a, 0, 360, 255, -1, cv2.LINE_AA, 4)
    return c.astype(np.float32) / 255


def disque(c, r):
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1)).astype(np.float32)
    return cv2.GaussianBlur(cv2.filter2D(c, -1, k / k.sum()), (0, 0), r * 0.25)


def nuages(g, ordre):
    """Un hasard très doux, qui se répète, de 0 à 1."""
    f = np.fft.rfft2(g.normal(size=(N, N)))
    ky = np.fft.fftfreq(N)[:, None] * N
    k = np.hypot(ky, np.fft.rfftfreq(N)[None] * N)
    r = np.fft.irfft2(f * np.exp(-((k - ordre) ** 2) / 1.6), s=(N, N))
    return np.clip(0.5 + r / r.std() * 0.33, 0, 1)


if __name__ == "__main__":
    g = np.random.default_rng(14)
    nue = nuages(g, 3.0) * 0.8
    passe = np.ones((N * 3, N * 3), np.float32)
    for combien, taille, r in [(115, 21, 5), (130, 23, 9), (120, 27, 14)]:
        passe *= 1.0 - 0.88 * disque(feuilles(g, combien, taille, nue), r)
    passe = passe[N : 2 * N, N : 2 * N]
    bas, haut = np.percentile(passe, [2, 90])
    passe = np.clip((passe - bas) / (haut - bas), 0, 1)
    ou = os.path.join(ICI, "../../maison/ombrage.webp")
    cv2.imwrite(ou, (passe * 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 88])
    print(passe.mean().round(2), os.path.getsize(ou))
