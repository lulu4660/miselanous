"""Les bruits des surprises : les lunettes qu'on tapote. Tout est calculé ici, rien n'est enregistré.
python3 atelier/ecrans/bruits_secrets.py : écrit sons/ui_*.wav (joués par scripts/ecrans/bruits.gd)."""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt

O = os.path.dirname(os.path.abspath(__file__)) + "/../../sons/"
F = 44100
g = np.random.default_rng(12)


def temps(d):
    return np.arange(int(d * F)) / F


def passe(x, f, quoi="low", n=2):
    return sosfilt(butter(n, f, quoi, fs=F, output="sos"), x)


def ecrit(nom, x, crete):
    n = int(0.02 * F)
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * crete
    with wave.open(O + nom + ".wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(F)
        w.writeframes((x * 32767).astype("<i2").tobytes())


# un ongle sur un verre de lunettes : un petit choc mat, puis le verre qui tinte à peine
t = temps(0.22)
choc = passe(g.normal(size=len(t)), [1500, 6000], "band") * np.exp(-t * 420)
verre = sum(a * np.sin(2 * np.pi * h * t) * np.exp(-t * q) for h, a, q in ((2350, 1, 34), (3920, 0.5, 52), (6100, 0.22, 90)))
ecrit("ui_tinte", 0.8 * choc + 0.55 * verre * np.minimum(t / 0.0006, 1), 0.36)

# le chiffon sur le verre : deux petits frottements, et un couinement tout au bout
t = temps(0.62)
frotte = passe(g.normal(size=len(t)), [900, 3400], "band") * np.sin(np.pi * np.clip(t / 0.62, 0, 1)) * (0.55 + 0.45 * np.sin(2 * np.pi * 5.2 * t)) ** 2
haut = 1500 + 700 * np.clip((t - 0.40) / 0.16, 0, 1)
couine = np.sin(2 * np.pi * np.cumsum(haut) / F) * np.exp(-(((t - 0.49) / 0.045) ** 2))
ecrit("ui_essuie", frotte + 0.10 * couine, 0.22)


# deux pattes qui se tapent : le poil étouffe, les coussinets claquent à peine
t = temps(0.20)
sourd = np.sin(2 * np.pi * np.cumsum(150 + 170 * np.exp(-t * 60)) / F) * np.exp(-t * 34)
peau = passe(g.normal(size=len(t)), [500, 2600], "band") * np.exp(-t * 95)
ecrit("v_tape_la", 0.75 * sourd + 1.1 * peau, 0.62)

# un éternuement de chat : il prend l'air deux fois, tout petit, puis « tchi ! »
t = temps(0.95)
x = np.zeros(len(t))
for a, d, k in ((0.02, 0.13, 0.12), (0.22, 0.16, 0.2)):
    u = np.clip((t - a) / d, 0, 1)
    x += k * passe(g.normal(size=len(t)), [1800, 5200], "band") * np.sin(np.pi * u) * u
u = t - 0.47
x += passe(g.normal(size=len(t)), [2600, 9000], "band") * np.where(u > 0, np.minimum(u / 0.004, 1) * np.exp(-u * 26), 0) * 1.6
voix = np.sin(2 * np.pi * np.cumsum(900 - 480 * np.clip(u / 0.12, 0, 1)) / F)
voix += 0.5 * np.sin(4 * np.pi * np.cumsum(900 - 480 * np.clip(u / 0.12, 0, 1)) / F)
x += passe(voix, 2600) * np.where(u > 0, np.minimum(u / 0.006, 1) * np.exp(-u * 24), 0) * 0.55
ecrit("ui_atchoum", x, 0.55)

# le clin d'œil du miroir : un petit éclat de cristal, deux notes très hautes
t = temps(0.70)
x = np.zeros(len(t))
for a, h, k in ((0.0, 2093.0, 1.0), (0.075, 3136.0, 0.8), (0.15, 4186.0, 0.4)):
    u = np.maximum(t - a, 0)
    for m, q in ((1, 1.0), (2.76, 0.28), (5.4, 0.1)):
        x += k * q * np.sin(2 * np.pi * h * m * u) * np.exp(-u * (9 + 9 * m)) * (t >= a)
ecrit("ui_eclat", x, 0.30)


# Balou qui ronfle : l'air qui rentre en vibrant un peu dans le nez, un silence, et un long souffle
def ronfle(graine, hauteur):
    r = np.random.default_rng(graine)
    t = temps(2.9)
    entre = np.clip(t / 0.25, 0, 1) * np.clip((1.05 - t) / 0.18, 0, 1)
    sort = np.clip((t - 1.35) / 0.30, 0, 1) * np.exp(-np.clip(t - 1.7, 0, None) * 2.3)
    f = hauteur * (1 + 0.10 * np.sin(np.pi * np.clip(t / 1.05, 0, 1)) + 0.03 * passe(r.normal(size=len(t)), 12) * 8)
    phase = np.cumsum(f) / F
    bat = np.clip(np.sin(2 * np.pi * phase), 0, 1) ** 3  # le voile du palais bat
    x = passe(r.normal(size=len(t)), [180, 900], "band") * bat * entre * 1.5
    x += passe(np.where(np.diff(np.floor(phase), prepend=0) > 0, 1.0, 0.0), [90, 520], "band") * entre * 5
    x += passe(r.normal(size=len(t)), [350, 2200], "band") * sort * 0.55
    return x


ecrit("v_ronfle_chien0", ronfle(3, 31), 0.34)
ecrit("v_ronfle_chien1", ronfle(8, 28), 0.30)


def papier(graine, d, deplie):
    """Du papier qu'on ramasse, ou une lettre qu'on déplie : un froissement, puis des petits craquements."""
    r = np.random.default_rng(graine)
    t = temps(d)
    x = r.normal(0, 1, len(t))
    frotte = passe(passe(x, 1500, "high"), 7500)
    va = np.zeros(len(t))
    for ou, l, f in deplie:
        va += f * np.exp(-(((t - ou) / l) ** 2))
    va *= 0.55 + 0.45 * np.abs(passe(r.normal(0, 1, len(t)), 38)) / 0.05 * 0.6
    y = frotte * va * 0.5
    for _ in range(int(d * 95)):
        k = int(r.uniform(0.01, d - 0.05) * F)
        force = np.interp(k / F, t, va)
        n = int(F * r.uniform(0.0012, 0.0045))
        y[k:k + n] += r.normal(0, 1, n) * np.exp(-np.arange(n) / n * 5) * force * r.uniform(0.3, 1.5)
    return passe(y, 700, "high", 1)


ecrit("ui_papier", papier(4, 0.55, [(0.10, 0.07, 1.0), (0.27, 0.09, 0.6)]), 0.42)
ecrit("ui_deplie", papier(9, 1.5, [(0.14, 0.09, 0.8), (0.48, 0.13, 1.0), (0.92, 0.12, 0.8), (1.2, 0.10, 0.35)]), 0.45)
