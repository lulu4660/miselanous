"""Les attaches de la peau au squelette du jeu : huit os par point au plus (chair.py en demande jusqu'à quinze sous le ventre).
Avec quatre, le ventre se déchirait dès que les pattes bougeaient."""
import numpy as np,postures as po; from chair import smooth
NB=8
class Bouts:      # une posture relevée dans le jeu (src/mi_assis.npz) : juste des os
    def __init__(s,f): z=np.load(f); s.R={str(k):r for k,r in zip(z["os"],z["R"])}; s.H={str(k):h for k,h in zip(z["os"],z["H"])}
def larges(C,pend=.5):
    """Poids sans limite d'os. Le ventre pend sous le dos : les pattes le frôlent en marchant, elles ne le tirent qu'un peu,
    et la patte d'un côté ne tire pas le flanc de l'autre."""
    V,nm=C.V,C.nm; x,y,z=V.T; ix=nm.index; par=lambda k:C.B[k][0]; fam=lambda *q:[i for i,k in enumerate(nm) if k.split(".")[0] in q]; patte=fam("epaule","avantbras","main","doigts","cuisse","jambe","meta","pied"); queue=[i for i,k in enumerate(nm) if k.startswith("queue")]
    zone=smooth(z,.9,1.3)*(1-smooth(z,2.3,2.8))*smooth(y,-1.7,-1.3)*(1-smooth(y,1.3,1.7)); T=C.W.copy(); T[:,patte+queue]=0; c=(.6*smooth(z,.9,1.2)*(1-smooth(-y,2.6,2.9)))[:,None]      # T : la part du tronc seul
    for _ in range(150): T=T+(C.A@T-T)*c
    T/=np.maximum(T.sum(1),1e-9)[:,None]
    def rend(W,m,bouts):      # le bout de la patte rend sa part à l'os au-dessus
        W=W.copy()
        for k in bouts:
            for S in"LR": d=W[:,ix(k+"."+S)]*m; W[:,ix(k+"."+S)]-=d; W[:,ix(par(k+"."+S))]+=d
        return W
    def au_tronc(W,i,m): d=W[:,i]*m[:,None]; W=W.copy(); W[:,i]-=d; return W+T*d.sum(1)[:,None]
    W=rend(C.W,zone,("doigts","main","pied","meta"))
    for S,sx in(("L",1),("R",-1)):
        W=au_tronc(W,[ix(k+"."+S) for k in("omo","epaule","avantbras","cuisse","jambe","meta")],zone*smooth(-x*sx,.10,.45)); W=au_tronc(W,[ix(k+"."+S) for k in("omo","epaule","avantbras")],zone*smooth(y,-.35,.55)); W=au_tronc(W,[ix(k+"."+S) for k in("cuisse","jambe")],zone*(1-smooth(y,-.95,-.05)))
    m=(1-smooth(np.abs(x),.40,.78))*(1-smooth(z,1.95,2.5))*smooth(z,1.2,1.5)*smooth(y,-1.5,-1.0)*(1-smooth(y,.75,1.35)); m=C.lisse(m[:,None],.6,12)[:,0]; W=au_tronc(rend(W,np.clip(m*2,0,1),("avantbras","jambe")),patte,m*pend)
    for _ in range(40): W=W+(C.A@W-W)*(.6*zone)[:,None]
    W[:,ix("bassin")]+=(W[:,queue]*zone[:,None]).sum(1); W[:,queue]*=(1-zone)[:,None]; return W/W.sum(1)[:,None]
def postures(n=6):      # de quoi essayer les attaches : toutes les postures, et ce qu'il y a entre elles
    P=[po.ANIMS[a][0](t) for a in po.ANIMS for t in np.linspace(0,.85,n)]+[v[0] for v in po.AUTRES.values()]; Q=[po.mix(po.DEBOUT,k,t) for k in(po.ASSIS,po.COUCHE) for t in(.3,.5,.7)]+[po.mix(po.ASSIS,po.COUCHE,.5)]; return [po.make(p) for p in P+Q]
def huit(C,n=NB,lam=1e-2):
    """n os au plus, au mieux des moindres carrés. Un os qui entre dans la liste d'un point voisin y entre avec une part nulle : pas de cassure."""
    W=larges(C); V=C.V; o=np.argsort(-W,1); top=o[:,:n]; w0=np.maximum(np.take_along_axis(W,top,1)-np.take_along_axis(W,o[:,n:n+1],1),0); w0/=w0.sum(1)[:,None]; A=np.zeros((len(V),n,n)); Q=postures()
    for P in Q: R,t=C.os(P); X=np.einsum("bij,vj->vbi",R,V)+t[None]; D=np.take_along_axis(X,top[:,:,None],1)-np.einsum("vb,vbi->vi",W,X)[:,None]; A+=np.einsum("vai,vbi->vab",D,D)
    A/=len(Q); S=np.sqrt(np.maximum(w0,1e-7)); on=w0>0
    for _ in range(4):
        s=np.where(on,S,0); H=A*s[:,:,None]*s[:,None,:]+lam*np.eye(n); a=np.linalg.solve(H,(lam*w0/S*on)[...,None])[...,0]*s; b=np.linalg.solve(H,s[...,None])[...,0]*s; w=a+b*((1-a.sum(1))/np.maximum(b.sum(1),1e-9))[:,None]; on&=w>0
    w=np.clip(w,0,None); w/=w.sum(1)[:,None]; e=[np.linalg.norm(np.einsum("vb,vbi->vi",W,X)-np.einsum("vb,vbi->vi",w,np.take_along_axis(X,top[:,:,None],1)),axis=1).max() for P in Q[::7] for R,t in[C.os(P)] for X in[np.einsum("bij,vj->vbi",R,V)+t[None]]]; print("attaches :",len(Q),"postures, écart",round(max(e)*10,1),"mm au plus"); return top,w
