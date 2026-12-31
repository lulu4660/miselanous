"""Le chat de neige du jardin : il n'est pas au catalogue, il apparaît quand il a vraiment neigé (scripts/surprises/chat_de_neige.gd)."""
import math

import numpy as np

from formes import *
from decors import M, d

NEIGE, CHARBON, NEZ, BRINDILLE, LAINE, OR = range(6)


def chat_de_neige():
    m = Meuble()
    m(boule(.205, NEIGE, 30, 20, (1, .92, .97)), 0, .165, -.01)
    m(boule(.150, NEIGE, 28, 18, (1, 1.02, .95)), 0, .325, .012)
    m(boule(.138, NEIGE, 30, 20, (1.10, .95, 1)), 0, .500, .020)
    for s in (-1, 1):
        oreille = tourne([(.056, -.02), (.047, .03), (.030, .075), (.013, .108), (0, .118)], NEIGE, 18)
        m(oreille, s * .083, .588, .012, tour(4, 0, -s * 20))
        m(boule(.047, NEIGE, 18, 12, (1.05, .85, .9)), s * .030, .458, .118)
        m(boule(.060, NEIGE, 18, 12, (.88, .72, 1.5)), s * .072, .040, .180)
        m(boule(.0175, CHARBON, 12, 9, (1, 1.1, .7)), s * .056, .517, .146)
        for k in (-1, 0, 1):
            y = .462 + k * .014
            m(tube(courbe([(s * .045, y, .150), (s * .110, y + k * .012 + .006, .150), (s * .185, y + k * .030, .118)], 4), .0032, BRINDILLE, 5))
        x, y, z = s * .056, .519, .164
        tour_ = [(x + .047 * math.cos(a), y + .047 * math.sin(a), z - .010 * abs(math.cos(a)) * (s * math.cos(a) > 0)) for a in np.linspace(0, 2 * math.pi, 25)[:-1]]
        m(tube(tour_, .0046, OR, 7, True))
        m(tube(courbe([(s * .103, .524, .154), (s * .140, .530, .110), (s * .150, .532, .020)], 5), .0040, OR, 6))
    m(tube(courbe([(-.010, .524, .166), (0, .531, .170), (.010, .524, .166)], 4), .0042, OR, 6))
    m(boule(.0165, NEZ, 12, 9, (1.25, .85, .8)), 0, .482, .164)
    for s in (-1, 1):  # sa bouche : trois petits cailloux de chaque côté
        for k in range(3):
            m(boule(.0062, CHARBON, 8, 6), s * (.004 + .013 * k), .452 - .005 * k + .004 * k * k, .163 - .004 * k)
    # la queue ramenée devant, la mèche de l'écharpe qui pend
    m(tube(courbe([(.10, .055, -.17), (.235, .055, -.09), (.255, .050, .06), (.170, .045, .185), (.110, .040, .215)], 7), .047, NEIGE, 14))
    m(boule(.047, NEIGE, 14, 10), .110, .040, .215)
    cou = [(.122 * math.cos(a), .405 + .010 * math.sin(a * 2), .014 + .122 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 29)[:-1]]
    m(tube(cou, .029, LAINE, 12, True))
    m(boule(.034, LAINE, 14, 10, (1, .9, .8)), .062, .398, .128)
    m(tube(courbe([(.066, .395, .140), (.086, .330, .168), (.092, .245, .186)], 6), .030, LAINE, 12, False, .42))
    m(tube(courbe([(.050, .395, .140), (.040, .345, .172), (.030, .290, .182)], 6), .027, LAINE, 12, False, .42))
    m.corps(-.19, 0, -.19, .19, .40, .20)
    m.corps(-.14, .40, -.12, .14, .64, .15)
    return m


def liste():
    z = [[0, .03], [0, .15], [0, .1], [0, .02], [4, 0], [M, .9]]
    return [d("chat_de_neige", "Chat de neige", 0, chat_de_neige, z, [["#F3F2FF", "#1C1918", "#E88F83", "#5F4433", "#9C3345", "#D8AE55"]], rayon="cache", jardin=True)]
