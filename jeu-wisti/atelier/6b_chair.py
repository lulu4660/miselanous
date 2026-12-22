# Pour chaque grande posture, calcule la peau telle qu'elle devrait être (chair.py) : 7_fourrure.py en tire des formes que le jeu mélange.
import os; os.environ.setdefault("OPENBLAS_NUM_THREADS","1")
import numpy as np,ossature,postures as po,chair; from multiprocessing import Pool
W=os.path.dirname(os.path.abspath(__file__))+"/"; z=np.load(W+"out/chair.npz",allow_pickle=True); V=z["V"]; nm=[str(k) for k in z["nm"]]
CLES=dict(assis=("assis",0.),couche=("couche",0.),ventre=("ventre",0.),etire=("etire",.5),toilette=("toilette",.5),patte=("patte",.335))      # forme : (animation, instant)
B=ossature.os_corps(); po.charge(B); T=np.array([(p[0],p[i],p[i+1]) for p in z["F"] for i in range(1,len(p)-1)]); C=chair.Chair(V,T,z["E"],z["W"],nm,B)
def une(k): a,t=CLES[k]; P=po.make(po.ANIMS[a][0](t)); R,tt=C.os(P); return R,tt,C.cible(P)
if __name__=="__main__":
    with Pool(3) as p: Z=p.map(une,CLES,chunksize=1)
    np.savez(W+"out/formes.npz",noms=np.array(list(CLES)),os=np.array(nm),V=V,T=T,R=np.stack([x[0] for x in Z]),t=np.stack([x[1] for x in Z]),Y=np.stack([x[2] for x in Z])); print("formes",list(CLES),[round(float(np.abs(x[2]-V).max()),2) for x in Z])
