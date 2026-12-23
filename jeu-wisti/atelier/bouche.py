"""La mâchoire de Wisti : de combien chaque point de la peau descend quand il ouvre la gueule, et quels points sont l'intérieur de la bouche."""
import math,numpy as np,scipy.sparse as sp; from scipy.sparse.linalg import spsolve
CHARNIERE=np.array([0,-3.28,3.56]); ANGLE=24.      # l'articulation, sous l'oreille ; ouverture de la forme « gueule » (degrés)
doux=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def machoire(V,T):      # V : peau debout (repère d'ossature.py), T : triangles
    n=len(V); c=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); N=np.zeros_like(V); [np.add.at(N,T[:,i],c) for i in range(3)]; N/=np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]
    x,y,z=np.abs(V[:,0]),V[:,1],V[:,2]; poche=(y<-3.62)&(y>-4.075)&(z>3.33)&(z<3.475)&(x<.33)
    # la poche est à l'intérieur : en partant tout droit de sa surface, on rencontre tout de suite l'autre lèvre
    m=V[T].mean(1); t=T[(np.abs(m[:,0])<.45)&(m[:,1]<-3.4)&(m[:,2]>3.2)&(m[:,2]<3.6)]; A,e1,e2=V[t[:,0]],V[t[:,1]]-V[t[:,0]],V[t[:,2]]-V[t[:,0]]; cand=(y<-3.60)&(y>-4.085)&(z>3.30)&(z<3.49)&(x<.35); face=np.zeros(n,bool)
    for i in np.nonzero(cand)[0]:
        o,d=V[i]+N[i]*.003,N[i]; h=np.cross(d,e2); a=(e1*h).sum(1); a=np.where(np.abs(a)<1e-12,1e-12,a); s=o-A; u=(s*h).sum(1)/a; q=np.cross(s,e1); v=(q@d)/a; k=(q*e2).sum(1)/a; face[i]=bool(((u>-.01)&(v>-.01)&(u+v<1.01)&(k>0)&(k<.16)).any())
    poche=cand
    face|=(N[:,2]>.55)|((N[:,2]<-.6)&(z>3.425)&(y>-4.06)); poche&=face; haut=poche&(N[:,2]<-.2); bas=poche&(N[:,2]>.2); w=np.full(n,np.nan)
    w[(z>3.50)|(y>-3.02)|(z<2.85)]=0; w[(~poche)&(z>3.462)&(y<-3.60)]=0; w[haut&(y<-3.76)]=0; w[bas&(y<-3.76)]=1; w[(~poche)&(z<3.40)&(y<-3.72)&(x<.27)&(N[:,2]<.5)]=1
    E=np.unique(np.sort(np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),1),axis=0); g=1/np.maximum(np.linalg.norm(V[E[:,0]]-V[E[:,1]],axis=1),1e-4); K=sp.coo_matrix((np.r_[g,g],(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(n,n)).tocsr(); L=sp.diags(np.asarray(K.sum(1)).ravel())-K
    f=np.isnan(w); u=np.nonzero(f)[0]; q=np.nonzero(~f)[0]; w[u]=spsolve(L[u][:,u].tocsc()+1e-9*sp.eye(len(u)),-L[u][:,q]@w[q]); return np.clip(w,0,1),poche
def ouvre(V,w,degres=ANGLE):
    a=math.radians(degres)*w; r=V-CHARNIERE; c,s=np.cos(a),np.sin(a); return np.c_[V[:,0],CHARNIERE[1]+r[:,1]*c-r[:,2]*s,CHARNIERE[2]+r[:,1]*s+r[:,2]*c]
