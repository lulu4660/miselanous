"""Les deux petites images de la lettre : un bout de papier déchiré, et l'enveloppe du journal.
python3 atelier/ecrans/lettre.py : écrit textures/ui/morceau.png et textures/ui/lettre.png"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

O = os.path.dirname(os.path.abspath(__file__)) + "/../../textures/ui/"
C, S = 160, 6
TRAIT = (91, 67, 38, 255)


def feuille():
    i = Image.new("RGBA", (C * S, C * S))
    return i, ImageDraw.Draw(i)


def finit(i, nom):
    i = i.resize((C, C), Image.LANCZOS)
    o = Image.new("RGBA", (C, C), (40, 26, 20, 0))
    o.putalpha(i.getchannel("A").point(lambda v: v * 70 // 255).filter(ImageFilter.GaussianBlur(3)))
    o = o.transform(o.size, Image.AFFINE, (1, 0, 0, 0, 1, -4))
    o.alpha_composite(i)
    o.save(O + nom + ".png")


def pose(l):
    return [(x * S, y * S) for x, y in l]


def arrondi(d, l, fond, trait=TRAIT, e=5):
    d.polygon(pose(l), fill=fond)
    d.line(pose(l + l[:2]), fill=trait, width=e * S, joint="curve")


def coeur(d, x, y, l, fond):
    a = np.linspace(0, 2 * math.pi, 90)
    p = [(x + 16 * math.sin(t) ** 3 * l / 32, y - (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * l / 32) for t in a]
    d.polygon(pose(p), fill=fond)


r = np.random.default_rng(3)
i, d = feuille()
bord = [(26, 40), (118, 24), (132, 30)]
bas = [(134 - k * 9.5 + r.uniform(-3, 3), 112 + 14 * math.sin(k * 1.7) + r.uniform(-4, 4)) for k in range(11)]
arrondi(d, bord + [(138, 70)] + bas + [(24, 84)], (253, 246, 230, 255))
for k, (a, b) in enumerate(((42, 116), (40, 122), (42, 104))):
    y = 54 + 17 * k
    d.line(pose([(x, y - (x - 40) * .10 + 2.6 * math.sin(x * .75 + k)) for x in np.arange(a, b, .7)]), fill=(53, 67, 124, 255), width=int(3.4 * S), joint="curve")
finit(i, "morceau")

i, d = feuille()
arrondi(d, [(22, 44), (138, 44), (138, 124), (22, 124)], (253, 246, 230, 255), e=6)
d.line(pose([(26, 122), (68, 84)]), fill=(214, 190, 150, 255), width=4 * S)
d.line(pose([(134, 122), (92, 84)]), fill=(214, 190, 150, 255), width=4 * S)
arrondi(d, [(22, 44), (138, 44), (80, 94)], (249, 232, 200, 255), e=6)
coeur(d, 80, 80, 46, TRAIT)
coeur(d, 80, 80, 36, (226, 72, 86, 255))
finit(i, "lettre")
