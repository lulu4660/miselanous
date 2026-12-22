"""La chair de Wisti comme un vrai volume : on remplit la peau de petits tétraèdres élastiques, les os entraînent ceux qui les
touchent, et le reste suit en gardant sa forme et son volume (« as-rigid-as-possible » + incompressibilité, résolu par alternance).
Sert à calculer ce que la peau doit faire à chaque articulation ; le jeu, lui, ne reçoit que des os d'appoint et des poids."""
import numpy as np, scipy.sparse as sp, scipy.sparse.linalg as sl
from scipy import ndimage as nd
from scipy.spatial import cKDTree
CUBE=np.array([[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]])
PAIR=np.array([[0,1,3,4],[1,2,3,6],[1,5,4,6],[3,4,7,6],[1,3,4,6]]); IMPAIR=np.array([[0,1,2,5],[0,2,3,7],[0,5,7,4],[2,5,6,7],[0,2,7,5]])
def interieur(V,T,org,pas,dim):
    """Points de grille à l'intérieur de la peau : parité des traversées, votée sur trois directions."""
    vote=np.zeros(dim,np.int8)
    for ax in range(3):
        u,v=[a for a in range(3) if a!=ax]; P=V[T]; compte=np.zeros(dim,np.int32); mn=np.ceil((P[:,:,[u,v]].min(1)-org[[u,v]])/pas-1e-9).astype(int); mx=np.floor((P[:,:,[u,v]].max(1)-org[[u,v]])/pas+1e-9).astype(int); mn=np.maximum(mn,0); mx=np.minimum(mx,np.array(dim)[[u,v]]-1)
        n=np.maximum(mx-mn+1,0); tot=n.prod(1); ti=np.repeat(np.arange(len(T)),tot); k=np.arange(tot.sum())-np.repeat(np.cumsum(tot)-tot,tot); i=mn[ti,0]+k//np.maximum(n[ti,1],1); j=mn[ti,1]+k%np.maximum(n[ti,1],1)
        e=1e-5*np.array([1.,.618]); x=org[u]+i*pas+e[0]; y=org[v]+j*pas+e[1]; A,B,C=P[ti,0],P[ti,1],P[ti,2]; d=(B[:,u]-A[:,u])*(C[:,v]-A[:,v])-(C[:,u]-A[:,u])*(B[:,v]-A[:,v]); ok=np.abs(d)>1e-12; d=np.where(ok,d,1)
        b=((x-A[:,u])*(C[:,v]-A[:,v])-(C[:,u]-A[:,u])*(y-A[:,v]))/d; c=((B[:,u]-A[:,u])*(y-A[:,v])-(x-A[:,u])*(B[:,v]-A[:,v]))/d; s=ok&(b>=0)&(c>=0)&(b+c<1); z=A[:,ax]+b*(B[:,ax]-A[:,ax])+c*(C[:,ax]-A[:,ax]); h=np.clip(np.ceil((z-org[ax])/pas).astype(int),0,dim[ax]); s&=h<dim[ax]
        idx=[None]*3; idx[u],idx[v],idx[ax]=i[s],j[s],h[s]; np.add.at(compte,tuple(idx),1); vote+=((np.cumsum(compte,axis=ax)%2)==1).astype(np.int8)
    return vote>=2
class Volume:
    def __init__(s,V,T,os_,pas=.085,rayons=None,boite=None):
        """os_ : nom -> (tête, bout). rayons : nom -> rayon de l'os. boite : ne garder qu'une région (min,max)."""
        s.V=V; mn,mx=(V.min(0),V.max(0)) if boite is None else map(np.asarray,boite); org=mn-2*pas; dim=tuple(np.ceil((mx-mn)/pas).astype(int)+5); D=interieur(V,T,org,pas,dim)
        c=np.zeros(tuple(d-1 for d in dim),np.int8)
        for o in CUBE: c+=D[o[0]:dim[0]-1+o[0],o[1]:dim[1]-1+o[1],o[2]:dim[2]-1+o[2]]
        g=c>=3; sv=np.floor((V-org)/pas).astype(int); d=((sv>=0)&(sv<np.array(dim)-1)).all(1); s.dans=d; g[tuple(sv[d].T)]=True      # toute la peau est couverte
        I=np.stack(np.nonzero(g),1); N=-np.ones(dim,int); co=(I[:,None]+CUBE[None]).reshape(-1,3); u=np.unique(co,axis=0); N[tuple(u.T)]=np.arange(len(u)); s.X0=org+u*pas; H=N[tuple(co.T)].reshape(-1,8); p=I.sum(1)%2==0; s.tet=np.concatenate([H[p][:,PAIR].reshape(-1,4),H[~p][:,IMPAIR].reshape(-1,4)])
        X=s.X0; Dm=np.stack([X[s.tet[:,k]]-X[s.tet[:,0]] for k in(1,2,3)],2); s.vol=np.linalg.det(Dm)/6; f=s.vol<0; s.tet[f]=s.tet[f][:,[0,2,1,3]]; Dm=np.stack([X[s.tet[:,k]]-X[s.tet[:,0]] for k in(1,2,3)],2); s.vol=np.linalg.det(Dm)/6; s.inv=np.linalg.inv(Dm)
        nt,n=len(s.tet),len(X); g3=s.inv; G=np.concatenate([-g3.sum(1)[:,None],g3],1); s.g=G; r=np.repeat(np.arange(nt*3),4); k=np.repeat(s.tet[:,None],3,1).reshape(-1); s.G=sp.csr_matrix((G.transpose(0,2,1).reshape(-1),(r,k)),shape=(nt*3,n)); s.M=sp.diags(np.repeat(s.vol,3))
        s.noms=list(os_); d=np.full(n,9.); s.qui=np.zeros(n,int)
        for i,k in enumerate(s.noms):
            a,b=map(np.asarray,os_[k]); t=np.clip((X-a)@(b-a)/max((b-a)@(b-a),1e-9),0,1); e=np.linalg.norm(X-a-t[:,None]*(b-a),axis=1)-(rayons or {}).get(k,.10); m=e<d; d[m]=e[m]; s.qui[m]=i
        s.fixe=d<0
        l=np.floor((V[s.dans]-org)/pas).astype(int); f=(V[s.dans]-org)/pas-l; w=np.stack([np.prod(np.where(c>0,f,1-f),1) for c in CUBE],1); s.S=sp.csr_matrix((w.ravel(),(np.repeat(np.arange(len(l)),8),N[tuple((l[:,None]+CUBE[None]).reshape(-1,3).T)])),shape=(len(l),n))
    def attache(s,lisse): s.libre=np.nonzero(~s.fixe)[0]; s.tenu=np.nonzero(s.fixe)[0]; K=(s.G.T@s.M@s.G).tocsr(); s.K=K; s.lu=sl.splu((K[s.libre][:,s.libre]*(1+s.nu)+1e-9*sp.eye(len(s.libre))).tocsc()); return s
    nu=1.5      # poids de la conservation du volume
    def pose(s,R,t,depart,iters=60):
        """R[os],t[os] : où va chaque os (x -> R x + t). depart : première idée de la position des points."""
        X=depart.copy(); f=s.tenu; q=s.qui[f]; X[f]=np.einsum("nij,nj->ni",R[q],s.X0[f])+t[q]; B=s.G.T@s.M; Kf=s.K[s.libre][:,f]@X[f]*(1+s.nu)
        for it in range(iters):
            F=(s.G@X).reshape(-1,3,3).transpose(0,2,1); U,S_,Vt=np.linalg.svd(F); d=np.sign(np.linalg.det(U)*np.linalg.det(Vt)); U[:,:,2]*=d[:,None]; S_[:,2]*=d; Rm=U@Vt
            S2=np.maximum(S_,.15)
            for _ in range(6): c=S2.prod(1)-1; gr=np.stack([S2[:,1]*S2[:,2],S2[:,0]*S2[:,2],S2[:,0]*S2[:,1]],1); D=S2-S_; lam=((gr*D).sum(1)-c)/np.maximum((gr**2).sum(1),1e-9); S2=np.clip(S_+gr*lam[:,None],.1,4)      # plus proche déformation de volume 1
            Pv=(U*S2[:,None])@Vt; b=B@((Rm+s.nu*Pv).transpose(0,2,1).reshape(-1,3)); X[s.libre]=s.lu.solve(b[s.libre]-Kf)
        return X
    def volume(s,X): D=np.stack([X[s.tet[:,k]]-X[s.tet[:,0]] for k in(1,2,3)],2); return np.linalg.det(D)/6
