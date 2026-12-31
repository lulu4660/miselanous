"""Balou : ses os, leur prise sur la peau, le sens de son poil et sa robe. python3 habille.py peau.npz dossier [taille de l'image]
Les couleurs sont celles relevées sur ses photos ; les images produites vont dans prive/ et ne quittent jamais cette machine que dans le jeu."""
import sys, json, struct, numpy as np, cv2, scipy.sparse as sp
import sculpte as s
z = np.load(sys.argv[1]); P, T, U = z["P"].astype(np.float64), z["T"], z["U"]; ici = sys.argv[2]; N = int(sys.argv[3]) if len(sys.argv) > 3 else 2048
G = lambda *p: s.dans(p).tolist()
# --- les os : nom, parent, place de l'articulation, volume qui le touche
OS = [("racine", "", (0,.520,-.270)), ("dos1", "racine", (0,.532,-.185)), ("dos2", "dos1", (0,.540,-.060)), ("poitrine", "dos2", (0,.545,.060)), ("cou1", "poitrine", (0,.560,.125)),
      ("cou2", "cou1", (0,.635,.200)), ("tete", "cou2", (0,.722,.262)), ("machoire", "tete", G(*s.GOND)), ("queue1", "racine", (0,.545,-.350))]
OS += [(f"queue{i+1}", f"queue{i}", s.Q[i][:3]) for i in (1, 2, 3)]
for c, k in (("G", 1), ("D", -1)):
    X = lambda x, y, z: (x*k, y, z)
    o = G(.053, .012, -.012); OS += [("oreille"+c, "tete", X(*o)), ("bras"+c, "poitrine", X(.058,.470,.180)), ("avantbras"+c, "bras"+c, X(.078,.345,.098)), ("patte"+c, "avantbras"+c, X(.076,.140,.121)), ("piedav"+c, "patte"+c, X(.077,.040,.139)),
           ("cuisse"+c, "racine", X(.058,.490,-.280)), ("jambe"+c, "cuisse"+c, X(.082,.350,-.208)), ("canon"+c, "jambe"+c, X(.079,.176,-.388)), ("piedar"+c, "canon"+c, X(.080,.042,-.371))]
for c, k in (("G", 1), ("D", -1)): OS += [("epaule"+c, "poitrine", (.058*k,.470,.180)), ("hanche"+c, "racine", (.058*k,.490,-.280))]     # elles tournent moitié moins que la jambe : le pli s'étale
NOMS = [o[0] for o in OS]; n = len(P)
M = np.c_[np.abs(P[:, 0]), P[:, 1:]]; q = s.vers_tete(M); D = s.champ(M)[1]
W = np.zeros((n, len(OS))); plus_pres = np.min([d for d in D.values()], 0)
for nom, d in D.items():
    w = np.exp(-np.maximum(d-plus_pres, 0)/(.020 if nom in ("cuisse", "bras", "racine", "dos1", "poitrine") else .012))
    if nom in ("machoire",): w *= np.clip((q[:, 2]-.026)/.018, 0, 1)
    if nom in NOMS: W[:, NOMS.index(nom)] += w
    else:
        for c, k in (("G", 1), ("D", -1)): W[:, NOMS.index(nom+c)] += w*np.clip(.5+k*P[:, 0]/.020, 0, 1)
# la mâchoire et le museau ne se partagent rien, sauf à la charnière
m = np.clip((q[:, 2]-.040)/.012, 0, 1); j = (D["machoire"] < D["tete"]); jm, jt = NOMS.index("machoire"), NOMS.index("tete")
av = (q[:, 2] > .040); W[av & j, jt] *= (1-m[av & j]); W[av & ~j, jm] *= (1-m[av & ~j]); garde = av
W /= W.sum(1, keepdims=True)
E = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]); E = np.concatenate([E, E[:, ::-1]]); L = np.linalg.norm(P[E[:, 0]]-P[E[:, 1]], axis=1)
A = sp.csr_matrix((1/np.maximum(L, 1e-4), (E[:, 0], E[:, 1])), shape=(n, n)); A = sp.diags(1/np.asarray(A.sum(1)).ravel())@A
fort = np.clip((.62-P[:, 1])/.05, 0, 1)*np.clip((P[:, 1]-.36)/.06, 0, 1)       # l'aine et l'aisselle s'étirent loin
for i in range(34): W2 = .5*W+.5*(A@W); k = 1. if i < 10 else fort[:, None]; W = np.where(garde[:, None], W, W+(W2-W)*k)
J = lambda x: NOMS.index(x)
for c in "GD":
    for mi_, os_, tr in (("hanche", "cuisse", ("racine", "dos1", "dos2", "queue1")), ("epaule", "bras", ("poitrine", "dos2", "cou1"))):
        a, b = W[:, J(os_+c)].copy(), W[:, [J(x) for x in tr]].sum(1); m_ = np.minimum(a, b)*.92; W[:, J(mi_+c)] += 2*m_; W[:, J(os_+c)] -= m_
        for x in tr: W[:, J(x)] *= 1-m_/np.maximum(b, 1e-6)
o4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4[w4 < .02] = 0; w4 /= w4.sum(1, keepdims=True)
# --- normales
F = np.cross(P[T[:, 1]]-P[T[:, 0]], P[T[:, 2]]-P[T[:, 0]]); NO = np.zeros_like(P)
for i in range(3): np.add.at(NO, T[:, i], F)
NO /= np.linalg.norm(NO, axis=1, keepdims=True)
# --- le sens du poil : du nez vers la queue, et vers le bas des pattes
sens = {"racine": (0,-.35,-1), "dos1": (0,-.30,-1), "dos2": (0,-.35,-1), "poitrine": (0,-.75,-.75), "cou1": (0,-1,-.45), "cou2": (0,-.9,-.6), "queue1": (0,-.77,-.77), "queue2": (0,-1,-.44), "queue3": (0,-1,-.24), "queue4": (0,-1,-.28),
        "bras": (0,-1,-.35), "avantbras": (0,-1,0), "patte": (0,-1,.1), "piedav": (0,-.7,.7), "cuisse": (0,-1,-.35), "jambe": (0,-1,-.7), "canon": (0,-1,0), "piedar": (0,-.7,.7)}
S = np.zeros_like(P); nez = s.dans((0,-.004,.178))
for i, nom in enumerate(NOMS):
    cle = nom[:-1] if nom[-1] in "GD" else nom
    if cle in ("tete", "machoire"): v = P-nez; v[:, 0] *= 1.4; v /= np.linalg.norm(v, axis=1, keepdims=True)
    elif cle in ("hanche", "epaule"): v = np.array((0,-1,-.35), float)[None]; v = v/np.linalg.norm(v)
    elif cle == "oreille": v = np.array([.2*(1 if nom[-1] == "G" else -1), 1, 0])[None]
    else: v = np.array(sens[cle], float)[None]; v = v/np.linalg.norm(v)
    S += W[:, i:i+1]*v
for _ in range(12): S = .5*S+.5*(A@S); S -= (S*NO).sum(1, keepdims=True)*NO; S /= np.maximum(np.linalg.norm(S, axis=1, keepdims=True), 1e-6)
# --- la peau dépliée : un point par coin de patron
cle = np.c_[T.reshape(-1), np.round(U.reshape(-1, 2)*8192).astype(int)]; un, prem, inv = np.unique(cle, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
vi = T.reshape(-1)[prem]; UV = U.reshape(-1, 2)[prem]; TT = inv.reshape(-1, 3)
print("points", len(vi), "triangles", len(TT))
# --- la feuille : la place, la normale et le sens de chaque point de l'image
def etale(att):
    R = np.zeros((N, N, att.shape[1]), np.float32); vu = np.zeros((N, N), bool); C = UV*N; C[:, 1] = N-C[:, 1]
    for t in TT:
        a, b, c = C[t]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)-1).astype(int).clip(0); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)+1).astype(int).clip(None, N-1)
        gx, gy = np.meshgrid(np.arange(x0, x1+1)+.5, np.arange(y0, y1+1)+.5); d = (b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d) < 1e-9: continue
        u = ((b[1]-c[1])*(gx-c[0])+(c[0]-b[0])*(gy-c[1]))/d; v = ((c[1]-a[1])*(gx-c[0])+(a[0]-c[0])*(gy-c[1]))/d; w = 1-u-v; k = (u > -.02) & (v > -.02) & (w > -.02)
        if not k.any(): continue
        R[y0:y1+1, x0:x1+1][k] = u[k][:, None]*att[t[0]]+v[k][:, None]*att[t[1]]+w[k][:, None]*att[t[2]]; vu[y0:y1+1, x0:x1+1] |= k
    return R, vu
grp = lambda *l: sum(W[:, NOMS.index(x)] for x in l)
deux = lambda x: grp(x+"G", x+"D")
att = np.concatenate([P, NO, S, np.stack([grp("tete", "machoire"), deux("oreille"), grp("queue1", "queue2", "queue3", "queue4"), deux("piedav")+deux("piedar"), deux("patte")+deux("canon"), grp("machoire")], 1)], 1)[vi]
R, vu = etale(att); I = np.nonzero(vu); X = R[I]; p, no, se, tg = X[:, :3].astype(np.float64), X[:, 3:6], X[:, 6:9], X[:, 9:]
no /= np.linalg.norm(no, axis=1, keepdims=True)+1e-9; se /= np.linalg.norm(se, axis=1, keepdims=True)+1e-9; trav = np.cross(no, se); print("texels", len(p))
def h3(i, j, k, g=0): u = (i*73856093 ^ j*19349663 ^ k*83492791 ^ g*2654435761) & 0xffffffff; u = (u ^ (u >> 13))*1274126177 & 0xffffffff; return ((u ^ (u >> 16)) & 0xffff)/65535.
def bruit(p, g=0):
    f = np.floor(p); r = p-f; r = r*r*(3-2*r); i, j, k = f.astype(np.int64).T; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): o = o+h3(i+a, j+b, k+c, g)*np.where(a, r[:, 0], 1-r[:, 0])*np.where(b, r[:, 1], 1-r[:, 1])*np.where(c, r[:, 2], 1-r[:, 2])
    return o
def meches(p, large, long_, g):  # du bruit étiré le long du poil : des mèches
    ond = (bruit(p/.022, g+7)-.5)*.5; d = se+trav*ond[:, None]; t = 0; pas = np.linspace(-1, 1, 9)
    for x in pas: t = t+bruit((p+d*x*long_)/large, g)
    t = t/len(pas); return (t-t.mean())/t.std()
gros, fin = meches(p, .0024, .008, 1), meches(p, .0010, .006, 2); H = .42*gros+.80*fin
lic = lambda a, b, x: np.clip((x-a)/(b-a), 0, 1)**2*(3-2*np.clip((x-a)/(b-a), 0, 1))
def lin(r, v, b): c = np.array([r, v, b])/255; return np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)
FAUVE, CLAIR, CREME, ROUX, NOIR = lin(150,106,68), lin(178,138,97), lin(208,180,144), lin(128,82,48), lin(22,18,18)
x, y, z_ = np.abs(p[:, 0]), p[:, 1], p[:, 2]; qt = s.vers_tete(np.c_[x, y, z_]); hx, hy, hz = qt.T; te, ore, qu, pi, bas, mach = tg.T
flou = bruit(p/.035, 3)-.5; flou2 = bruit(p/.012, 4)-.5
c = FAUVE[None]*np.ones((len(p), 1)); mix = lambda c, d, k: c+(np.asarray(d)-c)*np.clip(k, 0, 1)[:, None]
tronc = 1-np.clip(te+ore, 0, 1)
c = mix(c, ROUX, lic(.50, .62, y)*tronc*.75); c = mix(c, CLAIR, lic(.50, .38, y)*.85*tronc)
c = mix(c, CREME, np.maximum.reduce([lic(-.2, -.85, no[:, 1])*lic(.14, .02, z_)*lic(.25, .33, y), lic(-.30, -.37, z_)*lic(-.35, -.85, no[:, 2])*lic(.24, .34, y)*(1-qu), lic(.35, .9, -no[:, 0]*np.sign(p[:, 0]))*lic(.45, .35, y)*.7])*.9)   # ventre, arrière des cuisses, dedans des pattes
c = mix(c, CREME, qu*lic(.1, .8, -no[:, 2]*.3-no[:, 1])*.6+qu*lic(-.1, .8, no[:, 2])*.5)
# le noir, poil par poil : il part de la pointe
masque = te*np.maximum(lic(-.085, -.015, hz+.30*np.minimum(hy, .02)+flou*.04), lic(-.045, -.075, hy))
masque = np.maximum(masque, ore*1.0)
devant = lic(.20, .80, no[:, 2]*.95-no[:, 1]*.25+flou*.35)*lic(.345, .40, y+flou*.05)*lic(.100, .062, x-.02*lic(.36, .46, y))*lic(.09, .15, z_)   # la gorge et le poitrail
gorge = lic(.060, .030, x-.05*lic(.60, .50, y))*lic(-.1, .35, no[:, 2]-no[:, 1]*.4+flou*.2)*lic(.44, .52, y)*lic(.10, .20, z_)
noir = np.maximum.reduce([masque, devant*tronc, gorge*tronc])
charbon = np.maximum(.30*lic(.50, .66, y)*lic(-.2, .7, no[:, 1])*tronc, .42*lic(.55, .66, y)*lic(.08, .16, z_)*tronc); charbon = np.maximum(charbon, .13*tronc*lic(.36, .5, y))
charbon = np.maximum(charbon, qu*(.40*lic(0, .8, -no[:, 2])+.95*lic(.30, .235, y)))
doigts = np.maximum(pi*lic(.050, .026, y+flou2*.02), (pi+bas)*lic(.11, .03, y)*lic(.2, .8, no[:, 2])*.60); c0 = tronc*np.clip(lic(.55, .70, y)*.62+lic(.60, .70, y)*.45*lic(.05, .15, z_), 0, .95)
noir = np.maximum.reduce([noir, charbon, doigts, c0])
k = lic(-.42, .42, noir-.5+.30*H*np.clip(1.35*np.minimum(noir, 1-noir)*(1+.9*tronc*lic(.56, .70, y))+.06, 0, .8)+flou2*.12); c = mix(c, NOIR, k)
c = mix(c, lin(74,48,32), te*lic(.018, .050, hy)*lic(.020, -.03, hz)*lic(-.2, .9, H)*.45)            # sur le crâne, des pointes fauves
c = mix(c, lin(104,66,41), te*lic(.034, .055, hx)*lic(.050, -.02, hz)*lic(-.2, 1.1, H)*.50)
c = mix(c, lin(60,41,31), te*lic(.0, .030, hy)*lic(.075, .05, hz)*lic(-.2, 1.3, H)*.45)
c = mix(c, lin(14,11,11), te*np.maximum(lic(.013, .004, np.hypot(hx-.022, hy-.017))*lic(.03, .05, hz), lic(.019, .012, np.sqrt(((qt-np.array(s.OEIL[:3]))**2).sum(1)))*.8))   # le creux sombre au-dessus des yeux            # et aux joues
c = mix(c, lin(225,218,208), lic(.015, .005, np.hypot(x*1.15, (y-.445)*.75)+flou2*.008)*(no[:, 2] > .3)*tronc*lic(-.6, .5, H)*.9)      # sa petite étoile blanche au poitrail
c *= np.exp(.13*H*(1-.5*k)+.05*gros)[:, None]
# dedans l'oreille : la peau, puis les poils sombres du bord
dedans = ore*lic(.35, .80, no[:, 2])*lic(.022, .040, hy)*lic(.092, .058, hy)
c = mix(c, lin(92,62,53), dedans*.62*lic(1.8, -1.2, H)); nu = dedans*.5
# la truffe, les lèvres, l'intérieur de la gueule
truffe = te*(1-mach)*lic(.0016, -.0004, s.rond(qt, ("e", s.V(0,-.0050,.1620), s.V(.0205,.0145,.0130))))*lic(.1600, .1640, hz+.10*np.abs(hy+.004)); c = mix(c, lin(24,21,22), truffe); nu = np.maximum(nu, truffe)
fm = s.ferme(qt); haut = no@s.HA; hm = no@np.array([0, np.cos(s.PENTE-s.OUVRE), np.sin(s.PENTE-s.OUVRE)])
palais = te*(1-mach)*lic(.4, .8, -haut)*lic(.0015, -.0010, s.machoire(np.c_[hx, hy, hz]+[0, .0*0, 0])-.0016)*lic(.03, .045, hz); langue = mach*lic(.45, .8, hm)*lic(.03, .05, hz)
c = mix(c, lin(86,44,46), np.maximum(palais, langue)*lic(.0125, .0085, hx)); c = mix(c, lin(20,16,17), np.maximum(palais, langue)*lic(.0085, .0125, hx)); nu = np.maximum(nu, np.maximum(palais, langue))
pau = te*lic(.0036, .0014, np.abs(np.sqrt(((qt-np.array(s.OEIL[:3]))**2).sum(1))-s.OEIL[3])); c = mix(c, lin(15,12,12), pau); nu = np.maximum(nu, .5*pau)
hv = np.clip(.5+.17*H, 0, 1)*(1-nu)+.5*nu
im = np.zeros((N, N, 4), np.float32); im[I[0], I[1], :3] = np.clip(c, 0, 1); im[I[0], I[1], 3] = hv
dt = np.zeros((N, N, 3), np.float32); dt[I[0], I[1], 0] = nu; dt[I[0], I[1], 1] = truffe
# la pente des mèches, en travers du poil : ce qui les arrondit sous la lumière
def en_travers(e): return (.45*meches(p+trav*e, .0024, .008, 1)+.55*meches(p+trav*e, .0010, .006, 2))
pe = en_travers(.00035)-en_travers(-.00035); dt[I[0], I[1], 2] = np.clip(.5+pe*.16, 0, 1)
trou = (~vu).astype(np.uint8); _, lab = cv2.distanceTransformWithLabels(trou, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); idx = np.zeros(lab.max()+1, int); idx[lab[vu]] = np.flatnonzero(vu); src = idx[lab]
im = im.reshape(-1, 4)[src]; dt = dt.reshape(-1, 3)[src]
sr = lambda c: np.where(c <= .0031308, c*12.92, 1.055*np.maximum(c, 1e-6)**(1/2.4)-.055)
im8 = np.dstack([sr(im[..., 2]), sr(im[..., 1]), sr(im[..., 0]), im[..., 3]]); cv2.imwrite(ici+"/balou_robe.png", (im8*255+.5).astype(np.uint8)); cv2.imwrite(ici+"/balou_peau.png", (dt[..., ::-1]*255+.5).astype(np.uint8))
AO = np.ones(n)
for e, f in ((.008, .20), (.020, .25), (.045, .30), (.090, .25)): d = s.champ((M+np.c_[NO[:, 0]*np.sign(P[:, 0]+1e-9), NO[:, 1:]]*e)*[1, 1, 1])[0]; AO -= f*np.clip(1-d/e, 0, 1)
AO = np.clip(AO, 0, 1); ras = np.clip(W[:, [NOMS.index(x) for x in ("tete", "machoire", "oreilleG", "oreilleD")]].sum(1), 0, 1); print("creux", AO.min(), AO.mean())
# --- tout ce qu'il faut au jeu
json.dump(dict(os=[dict(nom=a, parent=b, ou=[round(float(v), 5) for v in p_]) for a, b, p_ in OS], oeil=G(*s.OEIL[:3]), rayon=s.OEIL[3], ouvre=float(s.OUVRE), pente=float(s.PENTE), points=len(vi), triangles=len(TT)), open(ici+"/balou_os.json", "w"))
# --- quelques milliers de petites mèches qui dépassent : c'est au bord de sa silhouette qu'on voit qu'il a du poil
rg = np.random.default_rng(7); t0, tV = TT, vi[TT]; mi = P[tV].mean(1); aire = np.linalg.norm(np.cross(P[tV[:, 1]]-P[tV[:, 0]], P[tV[:, 2]]-P[tV[:, 0]]), axis=1)/2
Wt = W[tV].mean(1); g_ = lambda *l: Wt[:, [NOMS.index(x) for x in l]].sum(1); d2 = lambda x: g_(x+"G", x+"D")
tet, q1, cou = g_("tete", "machoire"), g_("queue1", "queue2", "queue3", "queue4"), g_("cou1", "cou2", "poitrine")
qm = s.vers_tete(np.c_[np.abs(mi[:, 0]), mi[:, 1:]]); museau = np.clip((qm[:, 2]-.03)/.03, 0, 1)*tet
longueur = .0085+.0065*np.clip(cou, 0, 1)+.0110*q1-.0045*tet-.0040*d2("patte")-.0040*d2("canon"); longueur += .0050*np.clip((-.33-mi[:, 2])/.03, 0, 1)*np.clip((mi[:, 1]-.28)/.08, 0, 1)*(1-q1)
dens = aire*(1+1.2*cou+3.5*q1+1.6*tet)*(1-museau)*(1-.97*np.clip(d2("piedav")+d2("piedar"), 0, 1)); nb = int(sys.argv[4]) if len(sys.argv) > 4 else 9000
ch = rg.choice(len(TT), nb, p=dens/dens.sum()); b = rg.dirichlet((1, 1, 1), nb); ip = lambda a: (a[tV[ch]]*b[..., None]).sum(1)
ro, nn, ff, uv, ao = ip(P), ip(NO), ip(S), (UV[TT[ch]]*b[..., None]).sum(1), (AO[tV[ch]]*b).sum(1); nn /= np.linalg.norm(nn, axis=1, keepdims=True); ff -= (ff*nn).sum(1, keepdims=True)*nn; ff /= np.linalg.norm(ff, axis=1, keepdims=True)+1e-9
tv = np.cross(nn, ff); an = rg.normal(0, .22, nb)[:, None]; ff, tv = ff*np.cos(an)+tv*np.sin(an), tv*np.cos(an)-ff*np.sin(an); lo_ = (longueur[ch]*rg.uniform(.65, 1.35, nb))[:, None]; le = rg.uniform(.16, .52, nb)[:, None]
ro = ro-nn*.0006; PT = np.stack([ro-tv*lo_*.13, ro+tv*lo_*.13, ro+ff*lo_*np.cos(le)+nn*lo_*np.sin(le)], 1).reshape(-1, 3); r3 = lambda a: np.repeat(a, 3, 0)
o4t, w4t = o4[tV[ch, 0]], w4[tV[ch, 0]]
print("mèches", nb, "longueur", lo_.min(), lo_.max())
jeu = [(P[vi], NO[vi], np.c_[S[vi], np.ones(len(vi))], np.c_[UV[:, 0], 1-UV[:, 1]], np.c_[AO, ras, W[:, jm], np.ones(n)][vi], o4[vi], w4[vi], TT[:, [0, 2, 1]]),
       (PT, r3(nn), np.c_[r3(ff), np.ones(3*nb)], r3(np.c_[uv[:, 0], 1-uv[:, 1]]), np.c_[r3(ao), np.zeros(3*nb)+r3(ras[tV[ch, 0]]), np.zeros(3*nb), np.ones(3*nb)], r3(o4t), r3(w4t), np.arange(3*nb).reshape(-1, 3))]
with open(ici+"/balou_peau.bin", "wb") as f:
    for a in jeu:
        for x, t in zip(a, ("<f4",)*5+("<i4", "<f4", "<i4")): f.write(np.asarray(x).astype(t).tobytes())
d = json.load(open(ici+"/balou_os.json")); d["morceaux"] = [[len(a[0]), len(a[7])] for a in jeu]; json.dump(d, open(ici+"/balou_os.json", "w"))
np.savez(ici+"/robe_vue.npz", P=P, T=T, C=im.reshape(N, N, 4)[np.clip(((1-UV[:, 1])*N).astype(int), 0, N-1), np.clip((UV[:, 0]*N).astype(int), 0, N-1), :3][np.unique(vi, return_index=True)[1]])
