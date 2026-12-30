#!/usr/bin/env python3
"""La vraie voix de Wisti : son ronron en boucle et ses petits miaulements, tirés de ses
enregistrements. Ils restent privés (prive/, hors du dépôt), comme ses photos.

    python3 -I atelier/voix.py ronron.wav miaou.wav prive

ronron.wav, miaou.wav : les enregistrements, en mono (ffmpeg -i x.m4a -ac 1 -ar 48000 x.wav).
"""
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 48000
SORT = 32000
N = 2048
P = 128


def lit(chemin):
    sr, x = wavfile.read(chemin)
    assert sr == SR and x.ndim == 1
    return x.astype(float) / 32768


def ecrit(chemin, x, niveau):
    """niveau : la force moyenne voulue (dB), sans jamais saturer."""
    y = signal.resample_poly(x, SORT, SR, padtype="line")
    y *= 10 ** (niveau / 20) / np.sqrt((y**2).mean())
    y /= max(np.abs(y).max() / 0.92, 1.0)
    bruit = (np.random.default_rng(1).random(len(y)) - np.random.default_rng(2).random(len(y))) / 65536
    wavfile.write(chemin, SORT, np.round((y + bruit) * 32767).astype(np.int16))
    return len(y) / SORT


def passe(x, quoi, f, ordre=2):
    return signal.sosfiltfilt(signal.butter(ordre, f, quoi, fs=SR, output="sos"), x)


# ---------------------------------------------------------------- le ronron


def creux(x, vers):
    """Entre deux respirations, l'instant le plus silencieux près de là (s)."""
    e = np.sqrt(np.convolve(passe(x, "high", 60) ** 2, np.ones(720) / 720, "same"))
    a = int((vers - 0.08) * SR)
    return a + int(np.argmin(e[a : a + int(0.16 * SR)]))


def souffle(x):
    """Au-dessus de 600 Hz, l'enregistrement est haché par la compression du téléphone. On en garde
    un peu, et on refait le reste : un souffle de la même couleur, qui bat avec chaque battement."""
    haut = passe(x, "high", 600)
    f, t, Z = signal.stft(haut, SR, nperseg=1024, noverlap=768)
    couleur = np.sqrt((np.abs(Z) ** 2).mean(1))
    couleur = np.convolve(couleur, np.hanning(9) / np.hanning(9).sum(), "same")
    lent = np.sqrt(np.convolve(haut**2, np.hanning(9600) / 4800, "same"))
    grave = np.abs(signal.hilbert(passe(x, "band", [120, 600])))
    grave = passe(grave, "low", 140)
    battre = np.clip(grave / (np.convolve(grave, np.ones(4800) / 4800, "same") + 1e-9), 0.05, 3) ** 1.3
    bruit = np.random.default_rng(7).standard_normal(len(x))
    B = signal.stft(bruit, SR, nperseg=1024, noverlap=768)[2]
    neuf = signal.istft(B * couleur[:, None], SR, nperseg=1024, noverlap=768)[1][: len(x)]
    neuf = neuf / np.sqrt((neuf**2).mean()) * battre * lent
    return 0.5 * haut + 1.9 * neuf


def ronron(x, de, a):
    """Quatre respirations entières, qui se raccordent sans couture."""
    i, j = creux(x, de), creux(x, a)
    fond = int(0.030 * SR)
    marge = SR // 4
    y = x[i - marge : j + marge]
    y = passe(y, "high", 32)
    # tout contre lui, le téléphone prend surtout les graves ; un haut-parleur ne les rend pas
    y = passe(y, "low", 650) + 1.5 * passe(passe(y, "low", 650), "high", 300, 1) + souffle(y)
    e = np.sqrt(np.convolve(y**2, np.hanning(9600) / 4800, "same"))
    y = y / np.maximum(e, e.max() * 0.03) ** 0.45  # il inspire bien plus doucement qu'il ne souffle
    y = y / np.sqrt((y**2).mean())
    y = np.tanh(y * 0.26) / 0.26  # quelques harmoniques : les battements s'entendent partout
    k = np.linspace(0, 1, 2 * fond)
    corps = y[marge - fond : marge + (j - i) + fond]
    debut, fin = corps[: 2 * fond].copy(), corps[-2 * fond :].copy()
    joint = debut * np.sin(k * np.pi / 2) + fin * np.cos(k * np.pi / 2)
    return np.concatenate([joint, corps[2 * fond : -2 * fond]])


# ---------------------------------------------------------------- les miaulements


def note(x, t, bas=430.0, haut=660.0):
    """Sa hauteur à cet instant (Hz) : celle dont les harmoniques portent le plus."""
    n = 2880
    s = x[t - n // 2 : t + n // 2] * np.hanning(n)
    S = np.abs(np.fft.rfft(s, 1 << 15))
    pas = SR / (1 << 15)
    f = np.arange(bas, haut, 2.0)
    flou = np.convolve(S, np.hanning(25) / 12, "same")
    v = sum(flou[np.round(f * h / pas).astype(int)] / h**0.3 for h in (1, 2, 4))
    return f[np.argmax(v)], v.max()


def isole(x, de, a, calme):
    """Seulement lui : ce qui est autour de ses harmoniques, moins le bruit de fond."""
    m = int(0.12 * SR)
    i, j = int(de * SR), int(a * SR)
    s = passe(x[i - m : j + m], "high", 300, 4)
    f, t, Z = signal.stft(s, SR, nperseg=N, noverlap=N - P)
    fond = passe(x[int(calme[0] * SR) : int(calme[1] * SR)], "high", 300, 4)
    B = np.abs(signal.stft(fond, SR, nperseg=N, noverlap=N - P)[2]).mean(1)[:, None]
    notes = np.array([note(x, i - m + int(q * SR))[0] for q in t])
    notes = signal.medfilt(notes, 61)
    notes = np.convolve(np.pad(notes, 30, "edge"), np.hanning(61) / np.hanning(61).sum(), "valid")
    A = np.abs(Z)
    gain = np.clip(1 - (1.8 * B / (A + 1e-9)) ** 2, 0.0, 1) ** 0.5
    rang = np.maximum(np.round(f[:, None] / notes), 1)
    ecart = np.abs(f[:, None] - rang * notes)
    large = 110 + 14 * rang
    gain *= np.clip(1.6 - ecart / large, 0.04, 1)
    gain = signal.convolve2d(gain, np.ones((3, 9)) / 27, "same")
    y = signal.istft(Z * gain, SR, nperseg=N, noverlap=N - P)[1][: len(s)]
    y = y[m - int(0.02 * SR) : len(y) - m + int(0.02 * SR)]
    bord = np.ones(len(y))
    k = int(0.022 * SR)
    bord[:k] = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
    q = int(0.05 * SR)
    bord[-q:] = np.cos(np.linspace(0, np.pi / 2, q)) ** 2
    return y * bord, notes


def eclaire(y):
    """Le téléphone coupe ses aigus : on les lui rend à partir de ses propres harmoniques."""
    haut = passe(y, "band", [900, 2600])
    neuf = passe(np.sign(haut) * haut**2 / (np.abs(haut).max() + 1e-9), "band", [2600, 7500])
    return y + 0.8 * passe(y, "high", 900, 1) + 0.55 * neuf


def deforme(y, duree, hauteur):
    """La même voix, dite autrement. duree : fois plus longue ; hauteur : courbe de rapports."""
    n = len(y)
    sortie = int(n * duree)
    u = np.linspace(0, 1, sortie)
    r = np.interp(u, np.linspace(0, 1, len(hauteur)), hauteur)
    r = np.convolve(np.pad(r, 2400, "edge"), np.hanning(4801) / np.hanning(4801).sum(), "valid")
    trajet = np.concatenate([[0], np.cumsum(r)[:-1]])  # où on lit dans la version étirée
    etire = etirement(y, trajet[-1] / n)
    return np.interp(trajet, np.arange(len(etire)), etire)


def etirement(y, k):
    """Vocodeur de phase : plus long ou plus court, sans changer la hauteur."""
    n, p = 2048, 256
    x = np.pad(y, n)
    w = np.hanning(n)
    pas = np.arange(0, len(x) - n - p, p / k)
    phase = None
    sortie = np.zeros(int(len(x) * k) + 2 * n)
    poids = np.zeros_like(sortie)
    attendu = 2 * np.pi * p * np.arange(n // 2 + 1) / n
    for i, a in enumerate(pas):
        a = int(a)
        A = np.fft.rfft(x[a : a + n] * w)
        B = np.fft.rfft(x[a + p : a + p + n] * w)
        if phase is None:
            phase = np.angle(A)
        s = np.fft.irfft(np.abs(A) * np.exp(1j * phase)) * w
        sortie[i * p : i * p + n] += s
        poids[i * p : i * p + n] += w**2
        d = np.angle(B) - np.angle(A) - attendu
        phase = phase + attendu + (d + np.pi) % (2 * np.pi) - np.pi
    sortie /= np.maximum(poids, 0.3)
    return sortie[int(n * k) : int(n * k) + int(len(y) * k) + 1]


def main(ici_ronron, ici_miaou, ou):
    r = ronron(lit(ici_ronron), 17.46, 26.90)
    print("ronron %.2f s" % ecrit(ou + "/ronron_wisti.wav", r, -15.0))
    x = lit(ici_miaou)
    vrai, notes = isole(x, 3.80, 4.23, (3.56, 3.74))
    print("miaou : %.0f a %.0f Hz" % (notes.min(), notes.max()))
    vrai = eclaire(vrai)
    for i, (duree, hauteur) in enumerate(
        [
            (1.0, [1.0, 1.0]),
            (0.86, [0.97, 1.0, 1.04, 1.12]),  # une petite question
            (1.32, [1.0, 1.05, 1.0, 0.90]),  # plus long, il retombe
            (0.64, [1.05, 1.08, 1.02]),  # un tout petit
        ]
    ):
        print("miaou %d %.2f s" % (i + 1, ecrit("%s/miaou_wisti%d.wav" % (ou, i + 1), deforme(vrai, duree, hauteur) if i else vrai, -17.5)))
    petit, notes = isole(x, 16.52, 16.72, (16.2, 16.5))
    print("mrr : %.0f a %.0f Hz" % (notes.min(), notes.max()))
    petit = eclaire(petit)
    for i, (duree, hauteur) in enumerate([(1.0, [1.0, 1.0]), (1.35, [0.95, 1.12]), (0.8, [1.1, 1.0])]):
        print("mrr %d %.2f s" % (i + 1, ecrit("%s/rrr_wisti%d.wav" % (ou, i + 1), deforme(petit, duree, hauteur) if i else petit, -19.0)))


if __name__ == "__main__":
    main(*sys.argv[1:4])
