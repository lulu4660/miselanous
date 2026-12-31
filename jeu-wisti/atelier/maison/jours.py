"""Les jours de fête : cœurs, ballons, pétales, gâteau. Rien n'est au catalogue, la maison se décore toute seule (scripts/surprises/jour_de_fete.gd)."""
import math

import numpy as np

from formes import *
from decors import M, d
from lumieres import bougie

FIL = 0


def coeur(t, l=1.0):
    """Un cœur de largeur l, la pointe en bas, centré ; t : ses points."""
    a = np.linspace(0, 2 * math.pi, t, endpoint=False)
    x = 16 * np.sin(a) ** 3
    y = 13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a)
    return np.stack([x, y + 2.4], 1) / 32 * l


def coeur_gonfle(l, zone, ep=.30, n=22, m=14):
    """Un cœur tout rond, comme un ballon : chaque tranche du contour se referme en s'arrondissant."""
    c = coeur(n * 2, l)
    P, F = [], []
    for k in range(m + 1):
        f = math.pi * k / m
        r = math.sin(f) ** .86
        P.append(np.c_[c * r + np.array((0, .02 * l)) * (1 - r), np.full(len(c), math.cos(f) * l * ep)])
    q = len(c)
    for k in range(m):
        for i in range(q):
            j = (i + 1) % q
            F += [(k * q + i, (k + 1) * q + j, (k + 1) * q + i), (k * q + i, k * q + j, (k + 1) * q + j)]  # vers dehors
    p = np.concatenate(P)
    return Forme(p, np.array(F), p[:, :2], zone)


def fil(m, large, creux):
    m(tube([(x * large / 2, -creux * (1 - x * x), .016) for x in np.linspace(-1, 1, 25)], .0024, FIL, 5))
    for s in (-1, 1):
        m(boule(.010, FIL, 10, 8), s * large / 2, 0, .012)


def guirlande_coeurs(large=1.02, creux=.15, n=6):
    def f():
        m = Meuble()
        fil(m, large, creux)
        for i in range(n):
            x = -1 + 2 * (i + .5) / n
            y = -creux * (1 - x * x)
            l = (.128, .098, .112)[i % 3]
            pente = math.degrees(math.atan2(2 * creux * x, large / 2))
            c = plaque(coeur(34, l).tolist(), .008, 1 + i % 3, .003)
            m(c, x * large / 2, y - l * .40, .021 + .004 * (i % 2), tour((-3, 4)[i % 2], (7, -9, 4)[i % 3], pente * .55 + (3, -4, 2)[i % 3]))
        return m
    return f


def guirlande_fanions(large=1.02, creux=.15, n=6):
    def f():
        m = Meuble()
        fil(m, large, creux)
        for i in range(n):
            x = -1 + 2 * (i + .5) / n
            y = -creux * (1 - x * x)
            pente = math.degrees(math.atan2(2 * creux * x, large / 2))
            t = plaque([(-.070, 0), (.070, 0), (.004, -.165), (-.004, -.165)], .005, 1 + i % 4, .002)
            m(t, x * large / 2, y + .004, .020, tour((-4, 5)[i % 2], (5, -6, 3)[i % 3], pente))
        return m
    return f


def ballons(genre):
    """Trois ballons au bout de leurs ficelles, tenus par un petit poids en forme de paquet."""
    def f():
        m = Meuble()
        m.planche(-.045, 0, -.045, .045, .062, .045, 4, .006)
        m.planche(-.047, .060, -.010, .047, .066, .010, 5, .002)
        m.planche(-.010, .060, -.047, .010, .066, .047, 5, .002)
        for s in (-1, 1):
            m(boule(.017, 5, 12, 8, (1.25, .75, .6)), s * .019, .076, 0, tour(0, 0, s * 24))
        for k, (x, y, z, l) in enumerate(((-.15, .86, .10, .32), (.13, 1.00, .11, .36), (.045, .70, .22, .27))):
            if genre == "coeur":
                m(coeur_gonfle(l, 1 + k), x, y, z, tour(0, (16, -12, 5)[k], (9, -8, 3)[k]))
                bas = y - l * .46
            else:
                b = boule(l * .43, 1 + k, 26, 18, (1, 1.16, 1))
                g = np.clip(-b.p[:, 1] / (l * .5), 0, 1)
                b.p[:, 0] *= 1 - .22 * g ** 2
                b.p[:, 2] *= 1 - .22 * g ** 2
                m(b, x, y, z, tour(0, 0, (8, -7, 3)[k]))
                bas = y - l * .50
            m(tourne([(0, 0), (.012, -.013), (.002, -.004), (0, .012)], 1 + k, 10), x * .97, bas + .004, z)
            m(tube(courbe([(x * .97, bas, z), (x * .85, lerp(bas, .07, .30), z * .8), (x * .35, lerp(bas, .07, .68), z * .5), (0, .070, 0)], 7), .0014, FIL, 4))
        m.corps(-.05, 0, -.05, .05, .08, .05)
        return m
    return f


def lerp(a, b, t):
    return a + (b - a) * t


def petales():
    """Un grand cœur de pétales de rose, posés par terre, et quelques-uns égarés autour."""
    m = Meuble()
    r = np.random.default_rng(14)
    lieux = []
    for q, l in ((60, .96), (50, .84), (34, .70)):
        lieux += [(x + r.normal(0, .010), -z + r.normal(0, .010)) for x, z in coeur(q, l)]
    lieux += [(r.uniform(-.68, .68), r.uniform(-.58, .58)) for _ in range(12)]
    for i, (x, z) in enumerate(lieux):
        t = r.uniform(.034, .052)
        c = r.uniform(.15, .45)

        def petale(u, v, t=t, c=c):
            w = np.sin(math.pi * np.clip(u * .82 + .13, 0, 1)) ** .55 * (v - .5)
            return w * t * .98, .0035 + t * c * (4 * (w ** 2) + .55 * (u - .45) ** 2), (u - .5) * t
        m(nappe(petale, 3, 2, 1 + i % 3), x, 0, z, tour(r.uniform(-7, 7), r.uniform(0, 360), r.uniform(-7, 7)))
    return m


def gateau():
    """Un gâteau rien que pour des chats : deux étages, une crème rose, des croquettes, un poisson et trois bougies."""
    m = Meuble()
    m(tourne([(0, 0), (.060, 0), (.050, .012), (.022, .030), (.022, .060), (.150, .078), (.156, .084), (.150, .088), (0, .086)], 1, 36))
    for r, y, h in ((.120, .087, .075), (.078, .160, .062)):
        m(cylindre(r, h, 2, 36, .010), 0, y, 0)
        n = int(r * 130)
        for i in range(n):  # la crème qui coule, inégale
            a = 2 * math.pi * i / n
            l = .018 + .014 * abs(math.sin(i * 2.3))
            m(boule(.0145, 3, 12, 8, (1, l / .0145, .62)), math.sin(a) * r, y + h - l * .72, math.cos(a) * r, tour(0, math.degrees(a), 0))
        m(cylindre(r + .006, .012, 3, 36, .006), 0, y + h - .006, 0)
        for i in range(n):  # un rang de croquettes tout en bas
            a = 2 * math.pi * (i + .5) / n
            m(boule(.0095, 4, 9, 6, (1, .75, 1)), math.sin(a) * (r + .006), y + .007, math.cos(a) * (r + .006))
    corps = [(-.040, 0), (-.026, .017), (0, .024), (.022, .016), (.036, .004), (.056, .022), (.052, 0), (.056, -.022), (.036, -.004), (.022, -.016), (0, -.024), (-.026, -.017)]
    m(plaque(courbe([(x, y, 0) for x, y in corps], 3, True)[:, :2].tolist(), .014, 5, .005), 0, .262, 0, tour(0, 0, 14))
    m(boule(.0036, 6, 8, 6), -.024, .260, .008)
    for k, (x, z) in enumerate(((-.050, .010), (.048, .022), (.004, .055))):
        bougie(m, x, .226, z, .0048, .050, 7, 8)
        m.lampe(x, .305, z, .012, .05)
        m.lampes[-1]["flamme"] = True
    m.corps(-.15, 0, -.15, .15, .23, .15)
    return m


def bout_de_lettre():
    """Un morceau de lettre déchirée, un peu gondolé, avec trois lignes d'écriture."""
    m = Meuble()
    r = np.random.default_rng(5)
    bosse = lambda x, z: .006 + .16 * (x + .012) ** 2 + 1.5 * np.maximum(z - .01, 0) ** 2 + .0016 * np.sin(x * 70 + z * 40)
    n = 34
    a = np.linspace(0, 2 * math.pi, n, endpoint=False)
    bord = np.minimum(.078 / np.maximum(abs(np.cos(a)), 1e-3), .056 / np.maximum(abs(np.sin(a)), 1e-3))
    dechire = (a > 1.2) & (a < 5.2)
    bord *= 1 + dechire * r.normal(-.03, .055, n)

    def feuille(u, v):
        k = u * n
        b = np.interp(k, np.arange(n + 1), np.append(bord, bord[0]))
        x, z = np.cos(u * 2 * math.pi) * b * v, np.sin(u * 2 * math.pi) * b * v
        return x, bosse(x, z), z
    m(nappe(feuille, n, 5, 0))
    for k, z in enumerate((-.032, -.010, .012, .033)):
        x0, x1 = -.052 + .004 * k, (.060, .050, .061, .020)[k]
        x = np.linspace(x0, x1, 46)
        w = z + .0042 * np.sin(x * 900 + k) * (.5 + .5 * np.sin(x * 230 + k * 2))
        m(tube(np.stack([x, bosse(x, w) + .0008, w], 1).tolist(), .0011, 1, 4))
    return m


def liste():
    p = [0, .10]
    luit = [0, .42]
    return [
        d("guirlande_coeurs", "Guirlande de cœurs", 0, guirlande_coeurs(), [[4, 0], p, p, p], [["#F3E7D8", "#C4283A", "#E9798A", "#F6D9D6"]], "mur", rayon="cache", y=2.2),
        d("guirlande_fanions", "Guirlande de fanions", 0, guirlande_fanions(), [[4, 0], [4, 0], [4, 0], [4, 0], [4, 0]], [["#F3E7D8", "#E2574C", "#F2B843", "#4FA39A", "#F6E7D3"]], "mur", rayon="cache", y=2.2),
        d("ballons_coeur", "Ballons en cœur", 0, ballons("coeur"), [[4, 0], luit, luit, luit, p, [M, .7]], [["#EFE3D6", "#C8202F", "#EE8093", "#D9354A", "#F6DCD8", "#D9A94A"]], rayon="cache"),
        d("ballons_ronds", "Ballons", 0, ballons("rond"), [[4, 0], luit, luit, luit, p, [M, .7]], [["#EFE3D6", "#E2574C", "#3F9C9A", "#F2B843", "#F6E7D3", "#D9A94A"]], rayon="cache"),
        d("petales", "Pétales de rose", 0, petales, [[0, .08]] * 4, [["#DE4058", "#DE4058", "#F2899A", "#C22A42"]], rayon="cache"),
        d("bout_de_lettre", "Bout de lettre", 0, bout_de_lettre, [[0, .03], [0, .05]], [["#FBF3E1", "#3B4A86"]], rayon="cache"),
        d("gateau_chat", "Gâteau de fête", 0, gateau, [p, luit, [0, .15], [0, .30], [0, .05], [0, .35], [0, .6], [0, .3], [0, 0, 3.]], [["#FFFFFF", "#F4EFE6", "#D9A56B", "#F3A9B4", "#8A5434", "#F08A4B", "#201A18", "#F7EBD0", "#FFD98A"]], rayon="cache"),
    ]
