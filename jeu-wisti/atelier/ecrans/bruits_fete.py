"""Les bruits de fête : la fusée qui monte, le bouquet qui s'ouvre (doux, comme de loin : ce sont des
feux d'artifice pour chats), les étincelles qui crépitent, le compte à rebours et le carillon de
minuit. Tout est calculé ici, rien n'est enregistré.
python3 atelier/ecrans/bruits_fete.py : écrit sons/v_*.wav (joués par scripts/bruitages.gd)."""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt

O = os.path.dirname(os.path.abspath(__file__)) + "/../../sons/"
F = 44100
g = np.random.default_rng(2027)


def temps(d):
    return np.arange(int(d * F)) / F


def passe(x, f, quoi="low", n=2):
    return sosfilt(butter(n, f, quoi, fs=F, output="sos"), x)


def souffle(d, a, b, n=1):
    y = passe(g.normal(size=int(d * F) + 800), [a, b], "band", n)[800:]
    return y / y.std()


def colle(morceaux, d):
    o = np.zeros(int(d * F))
    for t, x in morceaux:
        i = int(t * F)
        m = min(len(x), len(o) - i)
        if m > 0:
            o[i : i + m] += x[:m]
    return o


def ecrit(nom, x, crete, f=22050):
    n = min(len(x), int(0.02 * F))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * crete
    x = passe(x, f * 0.42, "low", 4)[:: F // f]
    with wave.open(O + "v_" + nom + ".wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(f)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def fusee(h0, h1, d=1.0):
    """Un petit sifflement rond qui grimpe, dans un souffle de poudre."""
    t = temps(d)
    k = t / d
    f = h0 * (h1 / h0) ** (k**0.7) * (1 + 0.012 * np.sin(2 * np.pi * 7 * t))
    voix = np.sin(2 * np.pi * np.cumsum(f) / F)
    monte = np.minimum(t / 0.12, 1) * (1 - k) ** 0.8
    return 0.30 * voix * monte + 0.22 * souffle(d, 700, 3600) * monte


def crepite(d, combien, a, b):
    o = np.zeros(int((d + 0.1) * F))
    for _ in range(combien):
        q = temps(g.uniform(0.004, 0.012))
        x = g.normal(size=len(q)) * np.exp(-q * g.uniform(420, 900))
        x += 0.5 * np.sin(2 * np.pi * g.uniform(a, b) * q) * np.exp(-q * 500)
        i = int(d * g.beta(1.6, 2.2) * F)
        o[i : i + len(x)] += x * g.uniform(0.15, 1) ** 2
    return o


def bouquet(grave, d=2.6, eclats=160):
    """Un gros « pouf » rond qui roule sur les toits, puis les étincelles."""
    t = temps(d)
    f = grave * (1 + 1.1 * np.exp(-t * 26))
    coup = np.sin(2 * np.pi * np.cumsum(f) / F) * np.exp(-t * 7.5) * np.minimum(t / 0.004, 1)
    roule = souffle(d, 45, 260)[: len(t)] * np.exp(-t * 3.2) * np.minimum(t / 0.012, 1)
    echo = np.roll(roule, int(0.23 * F)) * (t > 0.23) * 0.45
    fin = passe(crepite(1.7, eclats, 1800, 4600), 5200)
    return 1.1 * coup + 0.42 * roule + 0.3 * echo + colle([(0.28, 0.20 * fin)], d)


def cloche(h, d, dur=3.0):
    t = temps(d)
    r = ((1, 1, 1.0), (2.0, 0.5, 1.5), (3.01, 0.26, 2.2), (4.17, 0.14, 3.4), (5.43, 0.08, 5.0))
    x = sum(a * np.sin(2 * np.pi * h * k * t + g.uniform(0, 6)) * np.exp(-t * dur * q) for k, a, q in r)
    return x * np.minimum(t / 0.002, 1)


for i, (a, b) in enumerate(((620, 1500), (520, 1180), (700, 1750))):
    ecrit("fusee%d" % i, fusee(a, b, 0.95 + 0.1 * i), 0.22)
for i, h in enumerate((58, 50, 66, 74)):
    ecrit("bouquet%d" % i, bouquet(h, 2.6, 110 + 60 * i), 0.62)
ecrit("etincelles", passe(crepite(2.2, 520, 1900, 5200), 6500), 0.26)
# le compte à rebours : une petite note de verre ; et minuit, tout un accord qui s'ouvre
ecrit("decompte", cloche(880, 0.7, 6.0), 0.30)
NOTES = (523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0)
suite = [(0.085 * k, cloche(h, 3.4, 1.5) * (0.95 - 0.09 * k)) for k, h in enumerate(NOTES)]
suite += [(0.62, 0.8 * cloche(261.63, 3.4, 1.1)), (0.62, 0.55 * cloche(1046.5, 3.0, 1.6))]
ecrit("minuit", colle(suite, 4.2), 0.50, F)
