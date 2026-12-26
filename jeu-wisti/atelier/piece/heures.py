# Les heures du salon : cinq lumières calculées à part (ciel, soleil d'or, soleil du matin, soleil de midi, lampes), mélangées comme dans la vraie journée.
# La lumière s'ajoute : une fois chaque source lancée par rayons, toutes les heures sont justes sans rien recalculer.
import os,numpy as np; C=os.path.dirname(os.path.abspath(__file__))+"/../out/cuit/"; OR=np.array((1.,.74,.42),np.float32); REBONDS=np.array((1.42,1.56,1.86),np.float32)
f=lambda *a:np.array(a,np.float32)
# combien de chaque lumière ; soleil : la couleur de celui qui frappe droit (1 = celui de la fin d'après-midi), et l'image qui dit où il touche
HEURES={
    "matin":dict(ciel=f(.98,.86,.86),matin=f(1.02,.70,.50),soleil="matin"),
    "jour": dict(ciel=f(1.42,1.34,1.22),midi=f(1.06,.95,.78),soleil="midi"),
    "soir": dict(ciel=f(.36,.25,.40),lampes=f(.92,.92,.92),soleil=None),
    "nuit": dict(ciel=f(.050,.075,.135),lune=f(.055,.085,.150),lampes=f(1.05,1.0,.95),soleil="or"),
    "noire":dict(ciel=f(.074,.108,.185),lune=f(.078,.118,.200),soleil="or")}      # la nuit, lampes éteintes : il n'y a plus que la lune (les yeux s'y font)
lis=lambda n:np.nan_to_num(np.load(C+n+".npy").astype(np.float32))
def melange(parts,heure):      # parts(nom) -> l'image d'une seule lumière
    E=HEURES[heure]; L=0
    for q in("ciel","matin","midi","lampes"):
        if q in E: L=L+parts(q)*E[q]
    if "lune" in E: L=L+np.maximum(parts("or")-parts("ciel"),0)/OR*E["lune"]      # la lune prend le chemin du soleil d'or
    return L
def clarte(nom,heure):
    import cv2
    def parts(q):
        a=lis(nom+("_clarte" if q=="or" else "_"+q))[...,:3]; t=lis(nom+"_clarte").shape[1::-1]; return a if a.shape[1::-1]==t else cv2.resize(a,t,interpolation=cv2.INTER_LINEAR)
    return melange(parts,heure)
def soleil(nom,heure):
    q=HEURES[heure]["soleil"]
    if q is None: return None
    a=lis(nom+("_soleil" if q=="or" else "_%s_soleil"%q)); return a if a.ndim==3 else a[...,None]
# ce qui brille quand les lampes sont allumées : abat-jour, ampoules, flamme, cire, globe (avant REBONDS)
ALLUME={"abatjour":f(2.5,1.62,.86),"ampoule":f(4.6,2.9,1.35),"flamme":f(5.4,3.3,1.3),"cire":f(1.25,.74,.36),"verre":f(3.1,2.15,1.25)}
# ---- ce que l'on voit du milieu du tapis
VERRES=[((2.05,1.37,-.86),.225,f(3.4,2.2,1.15)),((2.24,.678,-1.72),.094,f(4.4,3.0,1.75)),((-.52,.135,-1.28),.022,f(9.,5.2,2.2))]      # abat-jour, globe, flamme (place dans le jeu, rayon, éclat)
def pano(heure,lampes=True):
    P=melange(lambda q:lis("pano" if q=="or" else "pano_"+q)[...,:3],heure)
    if lampes and "lampes" in HEURES[heure]:      # les ampoules elles-mêmes : dans ses yeux et sur le parquet ciré, c'est elles que l'on voit
        H,L=P.shape[:2]; u=(np.arange(L)+.5)/L*2*np.pi; v=(np.arange(H)+.5)/H*np.pi; d=np.stack([np.sin(u)[None]*np.sin(v)[:,None],np.cos(v)[:,None]*np.ones((1,L)),-np.cos(u)[None]*np.sin(v)[:,None]],-1)
        for p,r,c in VERRES: q=np.array(p)-(0,.36,0); l=np.linalg.norm(q); a=np.arccos(np.clip(d@(q/l),-1,1)); P=np.maximum(P,(np.clip((np.arcsin(r/l)-a)/.006+.5,0,1)[...,None]*c).astype(np.float32))
    return P
def sondes(heure):
    z=np.load(C+"sondes_heures.npz"); s=np.load(C+"sondes.npz")["lum"]; return melange(lambda q:np.nan_to_num((s if q=="or" else z[q]).astype(np.float32)),heure)
def sans_vitres(a,jour):      # la pièce sans ses fenêtres ni leur éblouissement ; jour : la vue de fin d'après-midi, qui dit où elles sont
    import cv2; H,W=a.shape[:2]; b,r=jour[...,2],jour[...,0]; m=((b>r*1.15)&(b>.5)).astype(np.uint8); m=cv2.dilate(cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((5,5)),borderType=cv2.BORDER_REPLICATE),np.ones((3,3)))
    w=(1-m).astype(np.float32); pad=30; P=lambda x:np.concatenate([x[:,-pad:],x,x[:,:pad]],1); flou=lambda x,s:cv2.GaussianBlur(P(x),(0,0),s)[:,pad:-pad]; o=np.zeros_like(a); d=np.zeros((H,W))
    for s in(2,4,8,16,32): n,k=flou(a*w[...,None],s),flou(w,s); q=(k>.05)&(d==0); o[q]=(n/np.maximum(k,1e-4)[...,None])[q]; d[q]=1
    return np.minimum(np.where(m[...,None]>0,flou(o,3),a),3.).astype(np.float32)
