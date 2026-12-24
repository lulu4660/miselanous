# Deux petites images que toutes les matières partagent. coup.png : des coups de pinceau (rouge, vert : décalage de chaque coup ; bleu : rayures des poils),
# elles cassent les bords et gardent la peinture nette de près. feuillage.png : l'ombre d'une branche devant le soleil.
import os,numpy as np,cv2; from pinceau import brosses
D=os.path.dirname(os.path.abspath(__file__))+"/../../decor/"; rng=np.random.default_rng(3)
def coup(N=1024):
    B=brosses(12,graine=9); a=np.full((N,N,3),.5,np.float32); 
    for R,n in((26,900),(15,2600),(9,2600)):
        for _ in range(n):
            b=B[rng.integers(len(B))]; L=int(R*rng.uniform(4,7)); l=int(R*2*rng.uniform(.8,1.2)); an=rng.normal(0,.30); m=cv2.resize(b,(l,L)); d=int(np.hypot(L,l))+4; M=cv2.getRotationMatrix2D((l/2,L/2),np.degrees(an)+90,1); M[:,2]+=d/2-np.array((l/2,L/2)); m=cv2.warpAffine(m,M,(d,d)); al=np.clip(m[...,0],0,1)[...,None]; c=np.dstack([np.full((d,d),rng.random()),np.full((d,d),rng.random()),.5+m[...,1]*.13+rng.normal(0,.07)]); y,x=rng.integers(0,N,2); iy,ix=np.arange(y,y+d)%N,np.arange(x,x+d)%N; g=np.ix_(iy,ix); a[g]=a[g]*(1-al)+c*al
    cv2.imwrite(D+"coup.png",(np.clip(a,0,1)[...,::-1]*255+.5).astype(np.uint8))
def feuillage(N=1024):
    """2,4 m de large (se répète), 2,4 m de haut ; blanc = soleil."""
    K=N/2.4; o=np.zeros((N,N*3),np.float32); 
    def feuille(x,y,a,l,f):
        t=np.linspace(0,np.pi,14); w=l*.24*np.sin(t)**.8; u=np.linspace(-.5,.5,14)*l; p=np.concatenate([np.stack([u,w],1),np.stack([u,-w],1)[::-1]]); c,s=np.cos(a),np.sin(a); p=np.stack([x+p[:,0]*c-p[:,1]*s,y+p[:,0]*s+p[:,1]*c],1); m=np.zeros_like(o); q=(p*K*16).astype(np.int32); cv2.fillPoly(m,[q],f,cv2.LINE_AA,4); np.maximum(o,m,out=o)
    for x0,y0,a0,L in((.05,-.05,1.15,2.1),(.45,-.05,1.45,1.3),(.95,-.05,1.9,1.1),(1.45,-.05,1.45,1.7),(1.75,-.05,1.75,.9),(2.2,-.05,1.9,1.9),(2.35,-.05,1.5,2.0)):
        x,y,a=x0,y0,a0
        for k in range(int(L/.05)):
            a+=rng.normal(0,.10)+.018; x2,y2=x+.05*np.cos(a),y+.05*np.sin(a); ep=max(1,int(K*.010*(1-k*.05/L)+1))
            for d in(0,N): cv2.line(o,(int(x*K)+d,int(y*K)),(int(x2*K)+d,int(y2*K)),.9,ep,cv2.LINE_AA)
            x,y=x2,y2
            for c in(-1,1):
                if rng.random()<.86: b=a+c*rng.uniform(.6,1.2); l=rng.uniform(.11,.18)*(1-.35*k*.05/L); [feuille(x+np.cos(b)*l*.62+d*2.4,y+np.sin(b)*l*.62,b,l,float(rng.uniform(.72,1))) for d in(0,1)]
    p=np.maximum(np.maximum(o[:,:N],o[:,N:2*N]),o[:,2*N:]); q=np.hstack([p]*3); f=cv2.GaussianBlur(q,(0,0),5.); g=cv2.GaussianBlur(q,(0,0),11.); h=np.linspace(0,1,N)[:,None]; f=(f*(1-h)+g*h)[:,N:2*N]; cv2.imwrite(D+"feuillage.png",(np.clip(1-f*.80,0,1)*255).astype(np.uint8)); print("ombre moyenne",(1-f*.8).mean().round(2))
coup(); feuillage()
