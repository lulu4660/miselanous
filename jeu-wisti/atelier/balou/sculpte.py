"""Balou, berger malinois : son corps sculpté en volumes fondus les uns dans les autres (distances signées), d'après les mesures prises
sur ses photos. python3 sculpte.py SORTIE.npz [pas en mm] ; puis maille.py (Blender) en tire la peau.
Repère : x à sa gauche, y en haut, z devant ; en mètres, debout, 62 cm au garrot. On ne sculpte que x >= 0 : l'autre moitié est son miroir.
La gueule est sculptée ouverte de OUVRE degrés, pour que ses deux lèvres soient bien séparées ; l'os de la mâchoire la referme."""
import sys, numpy as np
from concurrent.futures import ThreadPoolExecutor
V = lambda *a: np.array(a, np.float32)
TETE = V(0, .765, .318)          # le milieu du crâne
PENTE = np.radians(8.)           # le museau pique un peu
OUVRE = np.radians(20.)
GOND = V(0, -.030, .022)         # là où tourne la mâchoire (repère de la tête)
AX = V(1, 0, 0); HA = V(0, np.cos(PENTE), np.sin(PENTE)); AV = V(0, -np.sin(PENTE), np.cos(PENTE))
def dans(p): return TETE+p[0]*AX+p[1]*HA+p[2]*AV      # repère de la tête -> repère du corps
def vers_tete(P): q = P-TETE; return np.stack([q[..., 0], q@HA, q@AV], -1)
def ferme(q, a=OUVRE):           # un point de la mâchoire ouverte -> où il est, gueule fermée (repère de la tête)
    y, z = q[..., 1]-GOND[1], q[..., 2]-GOND[2]; c, s = np.cos(a), np.sin(a)
    return np.stack([q[..., 0], GOND[1]+y*c+z*s, GOND[2]-y*s+z*c], -1)
OEIL = (.0330, .0060, .0580, .0112)
Q = [(0,.545,-.355,.026), (0,.468,-.432,.0275), (0,.368,-.476,.0285), (0,.268,-.500,.026), (0,.200,-.518,.010)]
CORPS, CRANE, MACHOIRE = [], [], []
def boule(l, c, r, k=.02, os=""): l.append(("e", V(*c), V(*(r if hasattr(r, "__len__") else (r,)*3)), k, os))
def cone(l, a, ra, b, rb, k=.02, os=""): l.append(("c", V(*a), ra, V(*b), rb, k, os))
B = CORPS
# le tronc
boule(B, (0,.455,.085), (.086,.146,.170), .03, "poitrine"); boule(B, (0,.486,-.050), (.084,.104,.18), .05, "dos2")
boule(B, (0,.508,-.180), (.066,.076,.14), .05, "dos1"); boule(B, (0,.503,-.285), (.074,.082,.100), .05, "racine")
cone(B, (0,.583,.080), .028, (0,.552,-.310), .028, .055, "dos2"); cone(B, (.030,.580,.095), .024, (.062,.450,.165), .034, .035, "poitrine")
boule(B, (0,.420,.195), (.058,.066,.050), .045, "poitrine")
# le cou : aussi large que sa tête
cone(B, (0,.520,.130), .080, (0,.690,.268), .058, .04, "cou1"); cone(B, (0,.582,.100), .046, (0,.728,.262), .052, .05, "cou2"); cone(B, (0,.470,.195), .054, (0,.672,.298), .050, .04, "cou1")
cone(B, (.022,.600,.180), .046, (.020,.715,.275), .044, .03, "cou2")
for i in range(4): cone(B, Q[i][:3], Q[i][3], Q[i+1][:3], Q[i+1][3], .06, f"queue{i+1}")
# les pattes avant
cone(B, (.062,.455,.185), .044, (.078,.348,.100), .039, .035, "bras"); cone(B, (.079,.348,.100), .035, (.076,.150,.122), .0195, .02, "avantbras"); boule(B, (.081,.300,.107), (.028,.060,.034), .02, "avantbras")
boule(B, (.076,.142,.122), .0215, .012, "avantbras"); cone(B, (.076,.132,.124), .0190, (.077,.046,.138), .0195, .012, "patte")
def pied(x, z, os):
    os = {"patte": "piedav", "canon": "piedar"}[os]; boule(B, (x,.028,z), (.027,.024,.034), .012, os)
    for dx, dz in ((-.0215,.020), (-.0078,.034), (.0078,.034), (.0215,.020)):
        cone(B, (x+dx*.8,.034,z+dz*.4), .013, (x+dx,.0165,z+dz), .0135, .004, os)
pied(.077, .154, "patte")
# les pattes arrière
cone(B, (.062,.480,-.283), .072, (.082,.350,-.207), .048, .04, "cuisse"); boule(B, (.070,.400,-.275), (.040,.100,.076), .04, "cuisse")
cone(B, (.083,.350,-.213), .043, (.080,.182,-.370), .0195, .025, "jambe"); boule(B, (.081,.300,-.275), (.027,.056,.040), .03, "jambe"); cone(B, (.080,.290,-.330), .010, (.079,.190,-.396), .010, .03, "jambe")
boule(B, (.079,.174,-.387), (.0195,.024,.0235), .012, "canon"); cone(B, (.079,.168,-.387), .0195, (.080,.046,-.371), .0185, .012, "canon"); pied(.081, -.353, "canon")
# la tête (dans son repère) : crâne large, front plat, joues, sourcils, museau épais
B = CRANE
boule(B, (0,.008,-.012), (.061,.043,.064), .02); boule(B, (0,.0205,.028), (.047,.0265,.040), .02); boule(B, (.036,-.014,.014), (.027,.032,.044), .02); boule(B, (.027,.0225,.040), (.017,.0090,.013), .014)
cone(B, (0,-.012,.020), .044, (0,-.034,-.050), .050, .03)
cone(B, (.0165,-.007,.060), .0270, (.0145,-.0130,.146), .0190, .02); cone(B, (.006,.004,.058), .021, (.005,-.0010,.152), .0135, .015); cone(B, (.024,-.027,.050), .0190, (.0175,-.0290,.144), .0145, .012)
B = MACHOIRE
cone(B, (.021,-.044,.024), .0150, (.0095,-.0510,.127), .0105, .012); cone(B, (0,-.050,.030), .019, (0,-.0535,.130), .0098, .012)
def lisse(d, e, k):
    if d is None: return e
    h = np.maximum(k-np.abs(d-e), 0)/k; return np.minimum(d, e)-h*h*k*.25
def rond(P, v):
    if v[0] == "e":
        q = P-v[1]; r = v[2]
        if np.ptp(r) < 1e-6: return np.sqrt((q*q).sum(-1))-r[0]
        a = np.sqrt(((q/r)**2).sum(-1)); b = np.sqrt(((q/(r*r))**2).sum(-1)); return a*(a-1)/np.maximum(b, 1e-6)
    _, a, ra, b, rb = v[:5]; ba = b-a; t = np.clip(((P-a)@ba)/(ba@ba), 0, 1); return np.sqrt((((P-a)-t[..., None]*ba)**2).sum(-1))-(ra+(rb-ra)*t)
def machoire(q):                 # gueule fermée, dans le repère de la tête ; le dessus est plat
    m = None
    for v in MACHOIRE: m = lisse(m, rond(q, v), v[-2])
    return -lisse(-m, -(q[..., 1]+.0415+.035*np.clip(q[..., 2]-.03, 0, 1)), .004)
def oreille(q):                  # une feuille creuse et dressée : bord du dehors presque droit, bord du dedans qui penche
    a, b = V(.0570,.0020,-.012), V(.0785,.1090,-.016); ax = b-a; h = np.linalg.norm(ax); ax /= h
    av = V(.34, 0, .94); av -= ax*(av@ax); av /= np.linalg.norm(av); la = np.cross(av, ax); la *= np.sign(la[0])
    p = q-a; t = (p@ax)/h; u = p@la; w = p@av; s = np.clip(t, 0, 1)
    dehors_ = .0265*np.sqrt(np.clip(1-s**3.4, 0, 1))*(.80+.20*np.clip(s/.35, 0, 1)); dedans_ = .0350*np.clip(1-s**1.6, 0, 1)**.80
    bord = np.where(u > 0, u-dehors_, -u-dedans_)
    creux = -.017*np.clip(np.abs(u)/.030, 0, 1.3)**2*-1-.010*(1-s)-.004
    epais = .0036+.0060*(1-s)**2
    e = np.stack([bord*.8, np.abs(w-creux)-epais, np.maximum(-t-.1, t-1)*h*.8]); e = np.sort(e, 0)   # des bords arrondis
    k = .0045; g = np.maximum(k-(e[2]-e[1]), 0)/k; return e[2]+g*g*k*.25-.0012
def champ(P):
    """Rend la distance, et celle de chaque os : le plus proche tire la peau."""
    D = {}; d = None
    for v in CORPS:
        e = rond(P, v); d = lisse(d, e, v[-2]); D[v[-1]] = np.minimum(D[v[-1]], e) if v[-1] in D else e
    q = vers_tete(P); t = None
    for v in CRANE: t = lisse(t, rond(q, v), v[-2])
    D["tete"] = t; o = oreille(q); t = lisse(t, o, .012)
    # le bout du nez, bien dessiné
    t = lisse(t, rond(q, ("e", V(0,-.0050,.1620), V(.0205,.0145,.0130))), .003)
    # la place de la mâchoire fermée, creusée sous le museau
    m0 = np.maximum(machoire(q)-.0012, .030-q[..., 2]); t = -lisse(-t, m0, .003)
    # l'orbite et les paupières, les narines
    c = V(*OEIL[:3]); r = np.sqrt(((q-c)**2).sum(-1)); t = lisse(t, np.abs(r-OEIL[3]-.0010)-.0019, .005)
    fente = np.sqrt(((q-c-V(.0015,.0006,.011))@V(1,-.16,0)/1.20)**2+((q-c-V(.0010,.0000,.011))@V(.16,1,0)*1.05)**2)-.0066
    t = -lisse(-t, np.maximum(fente, -(q[..., 2]-c[2])), .0016); t = np.maximum(t, -(r-OEIL[3]))
    for c, r in ((V(.0098,-.0065,.1745), .0048), (V(.0150,-.0075,.1690), .0030)): t = -lisse(-t, np.sqrt(((q-c)**2).sum(-1))-r, .003)
    m = machoire(ferme(q))
    D["oreille"] = o; D["machoire"] = m
    d = lisse(d, t, .030)
    # la mâchoire ne se fond dans la joue qu'à sa charnière
    k = .004+.016*np.clip((.045-q[..., 2])/.03, 0, 1); d = lisse(d, m, k)
    return np.maximum(d, -P[..., 1]), D
if __name__ == "__main__":
    h = float(sys.argv[2])/1000 if len(sys.argv) > 2 else .003; lo, hi = V(-3*h, -4*h, -.56), V(.120, .915, .530)
    n = np.ceil((hi-lo)/h).astype(int); zs = lo[2]+h*np.arange(n[2])
    x, y = np.meshgrid(lo[0]+h*np.arange(n[0]), lo[1]+h*np.arange(n[1]), indexing="ij")
    def tranche(z): return champ(np.stack([np.abs(x), y, np.full_like(x, z)], -1).astype(np.float32))[0].astype(np.float32)
    with ThreadPoolExecutor(4) as ex: S = np.stack(list(ex.map(tranche, zs)), -1)
    np.savez(sys.argv[1], S=S, lo=lo, h=h); print(S.shape)
