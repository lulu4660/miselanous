# Pour chaque grande posture, calcule la peau telle qu'elle devrait être (chair.py) : 7_fourrure.py en tire des formes que le jeu mélange.
import os; os.environ.setdefault("OPENBLAS_NUM_THREADS","1")
import numpy as np,ossature,postures as po,chair,attaches; from multiprocessing import Pool
W=os.path.dirname(os.path.abspath(__file__))+"/"; z=np.load(W+"out/chair.npz",allow_pickle=True); V=z["V"]; nm=[str(k) for k in z["nm"]]
CLES=dict(assis=("assis",0.),couche=("couche",0.),ventre=("ventre",0.),etire=("etire",.5),toilette=("toilette",.5),patte=("patte",.335),tapi=("tapi",0.),frotte=("frotte",0.),campe=("campe",0.),soin=("soin",0.),mi_assis=("",0.))      # mi_assis : à moitié assis, relevé dans le jeu, pour s'asseoir et se relever ; forme : (animation, instant)
B=ossature.os_corps(); po.charge(B); T=np.array([(p[0],p[i],p[i+1]) for p in z["F"] for i in range(1,len(p)-1)]); C=chair.Chair(V,T,z["E"],z["W"],nm,B)
SEULES=os.environ.get("SEULES","").split() or list(CLES)      # SEULES="tapi" : ne refait que celle-ci, garde les autres
# lu d'avance : les processus ne partagent pas le fichier
AN=dict(np.load(W+"src/anatomie.npz")); DE=dict(assis="assis",toilette="assis",frotte="assis",patte="assis",couche="couche"); BASE=dict(assis=po.ASSIS_VRAI,couche=po.COUCHE_VRAI)      # postures relevées sur de vrais chats
def retouche(b):      # oreilles et ventre retouchés après coup (silhouette.py) : la même chose sur les postures relevées
    d=V-AN["repos"]; d=d*np.where(V[:,2]>4,1.,.5 if b=="assis" else 0.)[:,None]; R,_=C.os(po.make(BASE[b])); return np.einsum("vb,bij,vj->vi",C.W,R,d,optimize=True)
def une(k):
    a,t=CLES[k]; P=attaches.Bouts(W+"src/mi_assis.npz") if k=="mi_assis" else po.make(po.frotte() if a=="frotte" else po.AUTRES[a][0] if a in po.AUTRES else po.ANIMS[a][0](t)); R,tt=C.os(P); b=DE.get(k)
    Y=C.vraie(P,po.make(BASE[b]),AN[b].astype(float)+retouche(b)) if b in AN and len(AN[b])==len(V) else C.cible(P)
    return R,tt,(C.echine(P,Y) if k=="couche" else Y)
if __name__=="__main__":
    with Pool(3) as p: Z=dict(zip(SEULES,p.map(une,SEULES,chunksize=1)))
    if len(Z)<len(CLES): A=np.load(W+"out/formes.npz"); Z={**{str(n):(A["R"][i],A["t"][i],A["Y"][i]) for i,n in enumerate(A["noms"])},**Z}
    Z=[Z[k] for k in CLES]; top,poids=attaches.huit(C)      # et les attaches de la peau au squelette
    np.savez(W+"out/formes.npz",noms=np.array(list(CLES)),os=np.array(nm),attache=top,poids=poids,V=V,T=T,R=np.stack([x[0] for x in Z]),t=np.stack([x[1] for x in Z]),Y=np.stack([x[2] for x in Z])); print("formes",list(CLES),[round(float(np.abs(x[2]-V).max()),2) for x in Z])
