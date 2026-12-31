"""La voix de Balou : ses aboiements (de près, et de loin derrière une vitre), son petit gémissement
quand il veut jouer, son halètement, sa truffe ; et le sifflet qui le rappelle. Tout est calculé
ici, rien n'est enregistré. python3 atelier/ecrans/bruits_chien.py : écrit sons/v_*.wav."""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt

O = os.path.dirname(os.path.abspath(__file__)) + "/../../sons/"
F = 44100
g = np.random.default_rng(23)


def T(d):
    return np.arange(int(d * F)) / F


def passe(x, f, quoi="low", n=2):
    return sosfilt(butter(n, f, quoi, fs=F, output="sos"), x)


def bruit(n, a, b):
    y = passe(g.normal(size=n + 400), [a, b], "band")[400:]
    return y / y.std()


def ecrit(nom, x, crete, f=22050, boucle=False):
    if not boucle:
        n = int(0.008 * F)
        x[-n:] *= np.linspace(1, 0, n)
    x = passe(np.r_[x, x, x] if boucle else x, f * 0.42, "low", 4)
    x = (x[len(x) // 3 : 2 * len(x) // 3] if boucle else x)[:: F // f]
    x = x / np.abs(x).max() * crete
    with wave.open(O + "v_" + nom + ".wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(f)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def resonne(x, formants):
    """La gueule : quelques résonances par-dessus la source."""
    y = np.zeros(len(x))
    for f, large, force in formants:
        r = np.exp(-np.pi * large / F)
        a = [1, -2 * r * np.cos(2 * np.pi * f / F), r * r]
        z = sosfilt([[1 - r, 0, 0, *a]], x)
        y += force * z / (np.abs(z).max() + 1e-9)
    return y


def ouaf(haut, d, rauque):
    """Un aboiement : la gorge s'ouvre d'un coup, la voix monte puis retombe."""
    t = T(d)
    u = t / d
    f = haut * (0.72 + 0.42 * np.sin(np.pi * np.minimum(u * 1.25, 1.0)) ** 0.8 - 0.16 * u)
    f *= 1 + 0.018 * np.interp(t, np.arange(0, d + 0.02, 0.004), g.normal(size=len(np.arange(0, d + 0.02, 0.004))))
    p = 2 * np.pi * np.cumsum(f) / F
    source = sum(np.sin(k * p + 0.6 * k) / k**0.75 for k in range(1, 15))
    source += 0.55 * np.sin(p * 0.5) + rauque * bruit(len(t), 500, 5200) * (0.5 + 0.5 * np.sin(p))
    source = np.tanh(source * 0.9)
    force = np.minimum(t / 0.010, 1) * np.where(u < 0.42, 1, np.exp(-(u - 0.42) * 7.5))
    y = resonne(source * force, [(620, 170, 1.0), (1180, 230, 0.85), (2350, 420, 0.42), (3500, 700, 0.18)])
    coup = np.sin(2 * np.pi * 150 * t) * np.exp(-t * 38) * 0.30
    souffle = bruit(len(t), 900, 6000) * np.exp(-(((u - 0.62) / 0.22) ** 2)) * 0.05
    return y + coup + souffle


def suite(L, d):
    o = np.zeros(int(d * F))
    for t, x in L:
        i = int(t * F)
        o[i : i + len(x)] += x[: len(o) - i]
    return o


def dehors(x, retard=0.11, force=0.16):
    """Un peu d'écho sur les maisons d'à côté."""
    y = np.r_[x, np.zeros(int(0.34 * F))]
    for k in range(1, 4):
        i = int(retard * k * F)
        n = min(len(x), len(y) - i)
        y[i : i + n] += passe(x, 1500 / k)[:n] * force / k
    return y


for i in range(3):
    un = ouaf(g.uniform(430, 480), g.uniform(0.19, 0.23), 0.34)
    ecrit("aboie%d" % i, dehors(un), 0.72)
    # derrière la vitre, ou au bout du jardin : deux ou trois à la suite, assourdis
    L, t = [], 0.0
    for k in range(2 + i % 2):
        L.append((t, ouaf(g.uniform(420, 500), g.uniform(0.18, 0.22), 0.3) * g.uniform(0.8, 1)))
        t += g.uniform(0.27, 0.36)
    ecrit("aboie_loin%d" % i, passe(dehors(suite(L, t + 0.1), 0.15, 0.34), 950, "low", 2), 0.50)
for i in range(2):  # « hmmm ? » : il voudrait bien qu'on joue
    d = 0.52 + 0.14 * i
    t = T(d)
    u = t / d
    f = 640 + 260 * np.sin(np.pi * u**0.8) + 14 * np.sin(2 * np.pi * 17 * t)
    p = 2 * np.pi * np.cumsum(f) / F
    y = np.sin(p) + 0.30 * np.sin(2 * p) + 0.10 * np.sin(3 * p) + 0.05 * bruit(len(t), 700, 3500)
    ecrit("geint%d" % i, y * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.7, 0.34)
t = T(2.4)  # la langue dehors : quatre souffles par seconde, l'un qui entre, l'autre qui sort
y = np.zeros(len(t))
for k in range(20):
    c = 0.06 + k * 0.12
    e = np.exp(-(((t - c) / 0.034) ** 2)) + np.exp(-(((t - c - 2.4) / 0.034) ** 2)) + np.exp(-(((t - c + 2.4) / 0.034) ** 2))
    y += e * (bruit(len(t), 500, 2100) if k % 2 else 0.62 * bruit(len(t), 1100, 3600)) * g.uniform(0.85, 1)
ecrit("halete", y, 0.26, 22050, True)
for i in range(2):  # sa truffe dans l'herbe : trois petits coups secs
    L = []
    for k in range(3 + i):
        d = 0.075
        u = T(d) / d
        L.append((k * g.uniform(0.13, 0.16), bruit(len(u), 1300, 6200) * np.sin(np.pi * u) ** 1.3 * g.uniform(0.7, 1)))
    ecrit("truffe%d" % i, suite(L, 0.72), 0.24)
# au loin, on le rappelle : deux notes sifflées, la seconde monte
t = T(1.05)
f = np.where(t < 0.36, 1560 + 40 * np.sin(np.pi * t / 0.36), 1540 + 720 * np.clip((t - 0.44) / 0.34, 0, 1) ** 1.4)
f *= 1 + 0.004 * np.sin(2 * np.pi * 5.6 * t)
p = 2 * np.pi * np.cumsum(f) / F
e = np.where(t < 0.36, np.sin(np.pi * np.clip(t / 0.36, 0, 1)) ** 0.5, np.sin(np.pi * np.clip((t - 0.44) / 0.58, 0, 1)) ** 0.5)
y = (np.sin(p) + 0.05 * np.sin(2 * p) + 0.10 * bruit(len(t), 1200, 3200)) * e
ecrit("sifflet", passe(dehors(y, 0.17, 0.30), 3000), 0.20)
for i in range(2):  # et le chat qui l'a vu : il crache, la gueule grande ouverte
    d = 0.55 + 0.12 * i
    t = T(d)
    u = t / d
    y = bruit(len(t), 1500, 8500) + 0.5 * bruit(len(t), 700, 2300)
    y *= np.minimum(u / 0.10, 1) * np.exp(-np.maximum(u - 0.35, 0) * 4.5) * (1 + 0.18 * np.sin(2 * np.pi * 31 * t))
    ecrit("feule%d" % i, y, 0.30)
