"""Les soirs de pleine lune, ils chantent « Au clair de la lune » (chanson populaire du XVIIIe siècle,
à tout le monde). Chaque note est un vrai miaulement, dont on ne change que la hauteur et la durée.

python3 -I atelier/ecrans/chant.py : écrit sons/v_chant_haut.wav et sons/v_chant_bas.wav, d'après les
voix du jeu ; et prive/chant_wisti.wav, d'après la sienne, si elle est là. Les notes vont avec
scripts/surprises/clair_de_lune.gd.
"""
import os

import numpy as np
from scipy import signal
from scipy.io import wavfile

ICI = os.path.dirname(os.path.abspath(__file__)) + "/../../"
SR = 32000
NOIRE = 0.46
DO, RE, MI, SOL = 523.25, 587.33, 659.26, 392.0
AIR = [(DO, 1), (DO, 1), (DO, 1), (RE, 1), (MI, 2), (RE, 2), (DO, 1), (MI, 1), (RE, 1), (RE, 1), (DO, 4)]
DESSOUS = [(SOL, 1), (SOL, 1), (SOL, 1), (SOL, 1), (DO, 2), (SOL, 2), (SOL, 1), (DO, 1), (SOL, 1), (SOL, 1), (DO / 2 * 1.5, 4)]
g = np.random.default_rng(4)


def lit(f):
    sr, x = wavfile.read(ICI + f)
    x = x.astype(float) / 32768
    x = x if x.ndim == 1 else x.mean(1)
    return signal.resample_poly(x, SR, sr) if sr != SR else x


def hauteur(x):
    """f0 toutes les 5 ms, lissée ; 0 où ce n'est pas une voix."""
    n, pas = int(0.024 * SR), int(0.005 * SR)
    y = np.pad(x, n)
    r, forces = [], []
    for i in range(0, len(x), pas):
        w = y[i : i + 2 * n] * np.hanning(2 * n)
        a = signal.fftconvolve(w, w[::-1])[2 * n - 1 :]
        lo, hi = int(SR / 1000), int(SR / 340)
        k = lo + int(np.argmax(a[lo:hi]))
        r.append(SR / k if a[k] > 0.45 * a[0] else 0.0)
        forces.append(np.sqrt((w**2).mean()))
    r, forces = np.array(r), np.array(forces)
    r[forces < 0.12 * forces.max()] = 0
    bon = r > 0
    med = np.median(r[bon])
    bon &= (r > med / 1.45) & (r < med * 1.45)
    return np.interp(np.arange(len(r)), np.nonzero(bon)[0], signal.medfilt(r[bon], 5)), np.nonzero(bon)[0][[0, -1]] * pas, pas


def reperes(x):
    """Une marque par battement de la voix, toujours au même endroit de l'onde."""
    f, (a, b), pas = hauteur(x)
    y = signal.sosfiltfilt(signal.butter(2, [300, 1000], "band", fs=SR, output="sos"), x)
    m, i = [], a
    while i < b:
        p = SR / f[min(int(i / pas), len(f) - 1)]
        u, v = int(max(i - 0.3 * p, 0)), int(min(i + 0.3 * p + 1, len(y)))
        k = u + int(np.argmax(y[u:v]))
        m.append((k, p))
        i = k + p
    return m


def note(x, marques, f, duree):
    """Le même miaulement, à cette hauteur et de cette longueur ; il glisse un peu en y arrivant."""
    n = int(duree * SR)
    s = np.zeros(n + 2000)
    t = 0.0
    k0, k1 = marques[0][0], marques[-1][0]
    ks = np.array([k for k, _ in marques])
    while t < duree:
        u = t / duree
        glisse = -1.6 * np.exp(-t / 0.045) - 1.1 * np.clip((u - 0.86) / 0.14, 0, 1)
        vibre = 0.28 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.30) / 0.25, 0, 1)
        h = f * 2 ** ((glisse + vibre) / 12)
        ou = k0 + (k1 - k0) * (0.55 * np.clip(u / 0.35, 0, 1) + 0.15 * u + 0.30 * np.clip((u - 0.72) / 0.28, 0, 1))
        k, p = marques[int(np.argmin(np.abs(ks - ou)))]
        l = int(min(p, SR / h * 1.15))
        grain = x[max(k - l, 0) : k + l]
        grain = grain * np.hanning(len(grain))
        i = int(t * SR)
        a = min(len(grain), len(s) - i)
        s[i : i + a] += grain[:a]
        t += 1 / h
    s = s[:n]
    e = np.sqrt(np.convolve(s**2, np.hanning(960) / 480, "same")) + 1e-4
    s = s / np.maximum(e, 0.25 * e.max())  # une note tenue ne retombe pas comme un cri
    t = np.arange(n) / SR
    return s * np.minimum(t / 0.030, 1) * np.minimum((duree - t) / 0.090, 1) * (0.85 + 0.15 * np.sin(np.pi * t / duree))


def chante(voix, air, retard, faux):
    x = np.zeros(int((sum(d for _, d in air) * NOIRE + 0.6) * SR))
    prets = [(v, reperes(v)) for v in voix]
    t = 0.0
    for i, (f, d) in enumerate(air):
        v, m = prets[(i * 2 + 1) % len(prets)] if d < 2 else max(prets, key=lambda q: len(q[1]))
        s = note(v, m, f * 2 ** (g.uniform(-faux, faux) / 1200), d * NOIRE * (0.88 if d < 4 else 0.95))
        a = int((t + retard + g.uniform(0, 0.02)) * SR)
        x[a : a + len(s)] += s[: len(x) - a]
        t += d * NOIRE
    return x


def ecrit(f, x, crete=0.62):
    # la nuit, dehors : un tout petit écho sur les façades
    y = x.copy()
    for d, k in ((0.071, 0.16), (0.113, 0.11), (0.187, 0.07)):
        n = int(d * SR)
        y[n:] += k * signal.sosfilt(signal.butter(1, 2200, fs=SR, output="sos"), x)[:-n]
    y = y / np.abs(y).max() * crete
    wavfile.write(ICI + f, SR, np.round(y * 32767).astype(np.int16))
    print(f, round(len(y) / SR, 2), "s")
    return y


if __name__ == "__main__":
    jeu = [lit("sons/miaou%d.wav" % i) for i in (1, 2, 4)]
    ecrit("sons/v_chant_haut.wav", chante(jeu, AIR, 0.0, 12))
    ecrit("sons/v_chant_bas.wav", chante(jeu, DESSOUS, 0.05, 18), 0.55)
    if os.path.exists(ICI + "prive/miaou_wisti1.wav"):
        ecrit("prive/chant_wisti.wav", chante([lit("prive/miaou_wisti%d.wav" % i) for i in (1, 2, 3, 4)], AIR, 0.0, 12))
