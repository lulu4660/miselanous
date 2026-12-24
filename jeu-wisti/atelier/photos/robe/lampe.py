# lampe.py : d'où vient la lumière sur la photo de base ? (forme et sens du poil du jeu, reflet de poil du jeu, on cherche les sources)
import sys; ARG=sys.argv[1:]; sys.argv=sys.argv[:1]+["x"]
from pose3 import *; from essai2 import propre,lisse; from scipy.optimize import nnls; from PIL import Image
F=R+"modeles/wisti.glb"; M=pieces(F); S=poids(F); J,lit=glb(F); a=[m for m in J["meshes"] if m["name"]=="Wisti"][0]["primitives"][0]["attributes"]; TG=lit(a["TANGENT"])[:,:3].astype(float)
def carte(v,n=500):
    A=assis(M,S,v); m=A["Wisti"]; G=m["G"][:,:,:3]; tg=np.einsum("nij,nj->ni",G,TG); C=M["Wisti"]["C"]; mx=np.iinfo(C.dtype).max if C.dtype.kind=="u" else 1
    zz,q,I=silhouette(A,v,n,np.c_[m["P"],m["N"],tg,M["Wisti"]["U2"][:,:1],C[:,[0,3]]/mx]); return A,zz,q,I
un=lambda x:x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-9)
def reflet(t,n,v,l,ec,b):
    tv=(t*v).sum(-1); tl=(t*l).sum(-1); s=(tl+tv-ec)/b; cone=(.86*np.exp(-.5*s*s)+.14*np.exp(-.055*s*s))/(b*2.9); vp=v-t*tv[...,None]; lp=l-t*tl[...,None]
    tour=np.sqrt(np.maximum(.5+.5*(vp*lp).sum(-1)/np.sqrt(np.maximum((vp*vp).sum(-1)*(lp*lp).sum(-1),1e-5)),0))*.25; k=1-np.sqrt(np.clip(.5+.5*(v*l).sum(-1),0,1)); f=.046+.954*k**5; x=np.clip(((n*l).sum(-1)+.22)/.82,0,1); return (.06+tour)*cone*f*x*x*(3-2*x)
def ciel(n=220): g=np.arange(n)+.5; ph=np.arccos(1-2*g/n); th=np.pi*(1+5**.5)*g; return np.c_[np.cos(th)*np.sin(ph),np.cos(ph),np.sin(th)*np.sin(ph)]
def ombres(A,P,D,h=220):      # la tête se cache-t-elle la lumière venue de D ?
    X=np.concatenate([m["P"] for m in A.values()]); o=0; I=[]
    for m in A.values(): I.append(m["I"]+o); o+=len(m["P"])
    I=np.concatenate(I); c=X[I].mean(1); I=I[(c[:,1]>.24)&(c[:,2]>.10)]; V=np.zeros((len(D),len(P)),np.float32); c0=np.array([0,.38,.33])
    for k,d in enumerate(D):
        r=un(np.cross([0,1,0] if abs(d[1])<.95 else [1,0,0],d)); u=np.cross(d,r); f=lambda Q:((Q-c0)@r*h/.36+h/2,(Q-c0)@u*h/.36+h/2,1-(Q-c0)@d); x,y,z=f(X); zb,_=trace(x,y,z,I,np.zeros((len(X),1)),h); a,b,e=f(P); zb[zb>1e8]=9; g=0
        for i in(-1,0,1):
            for j in(-1,0,1): g=g+(e<zb[np.clip(b.round().astype(int)+j,0,h-1),np.clip(a.round().astype(int)+i,0,h-1)]+.006)
        V[k]=g/9
    return V
if __name__=="__main__":
    n=500
    for v in(ARG or ["F"]):
        A,zz,q,I=carte(v,n); im,cf,_,mq,_=propre(v); L=cv2.resize(np.asarray(im@np.array([.3,.5,.2]),np.float32),(n,n),interpolation=cv2.INTER_AREA); W=cv2.resize(cf.astype(np.float32),(n,n),interpolation=cv2.INTER_AREA)
        ok=(q==1)&(I[...,9]>.9)&(I[...,11]<.3)&(W>.8); lis=lambda x,s:cv2.GaussianBlur((x*ok).astype(np.float32),(0,0),s)/np.maximum(cv2.GaussianBlur(ok.astype(np.float32),(0,0),s),1e-3); Lb=lis(L,3.)
        yy,xx=np.mgrid[0:n,0:n]; k=ok&(yy%4==0)&(xx%4==0)&(I[...,1]>.33); P=I[k][:,:3]; Nn=un(I[k][:,3:6]); T=I[k][:,6:9]; T=un(T-Nn*(T*Nn).sum(1)[:,None]); V=un(np.array(CAM[v]["position"])-P); y=Lb[k]; D=ciel(); Vi=ombres(A,P,D); print(v,"points",k.sum(),"clarté",np.quantile(y,[.05,.5,.95]).round(4))
        best=None
        for b in(.18,.24,.30,.38):
            for ec in(-.25,-.10,.05): 
                B=np.stack([reflet(T,Nn,V,d,ec,b)*Vi[i] for i,d in enumerate(D)],1); B=np.c_[B,Vi.T@np.clip(D[:,1:2]*0+1,0,1)/len(D)*.003]; w=1/(y+.004); x,_=nnls(B*w[:,None],y*w); p=B@x; r=np.corrcoef(np.log(p+.001),np.log(y+.001))[0,1]; best=max(best,(r,b,ec,x,p),key=lambda t:t[0]) if best else (r,b,ec,x,p); print("largeur",b,"écart",ec,"ressemblance",round(r,3))
        r,b,ec,x,p=best; o=np.argsort(-x[:-1])[:8]; print("sources",[(D[i].round(2).tolist(),round(x[i],1)) for i in o if x[i]>0],"fond",x[-1].round(2))
        g=np.full((n,n),0.); g[k]=p; h=np.full((n,n),0.); h[k]=y; e=lambda a:cv2.resize(np.clip(srgb(a[::4,::4]),0,1)**.7,(700,700),interpolation=cv2.INTER_LINEAR); Image.fromarray((np.hstack([e(h),e(g)])*255).astype(np.uint8)).save(f"lampe_{v}.png"); np.savez(f"lampe_{v}.npz",D=D,x=x,b=b,ec=ec)
