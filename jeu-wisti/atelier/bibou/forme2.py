# le champ relevé sur les contours, rendu lisse sur toute la peau (plaque mince sur la maille), et prolongé dans le cou
import forme as F; from forme import *; import scipy.sparse as sp, scipy.sparse.linalg as sl
d=np.load("forme.npz",allow_pickle=True); U0=d["U"]; F.tourne.update({tuple(k.split("_")):v for k,v in d["tourne"].item().items()})
nu=len(u); Iu=inv[I]; e=np.unique(np.sort(np.r_[Iu[:,[0,1]],Iu[:,[1,2]],Iu[:,[2,0]]],1),axis=0); e=e[e[:,0]!=e[:,1]]; Pu=P[ix]; lon=np.linalg.norm(Pu[e[:,0]]-Pu[e[:,1]],axis=1); w=1/np.maximum(lon,3e-4)
A=sp.coo_matrix((np.r_[w,w],(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(nu,nu)).tocsr(); dg=np.asarray(A.sum(1)).ravel(); L=sp.diags(1/dg)@(sp.diags(dg)-A); h=np.asarray(A.astype(bool).sum(1)).ravel()/dg      # laplacien, pas local
L=sp.diags(1/np.maximum(h,3e-4)**2*1e-5)@L
def lisse_champ(U_,poids_,force):
    M=sp.diags(poids_)+force*(L.T@L); f=sl.factorized(M.tocsc()); return np.stack([f(poids_*U_[:,j]) for j in range(3)],1)
def evidence(U):      # où les contours ont vraiment parlé
    ps=[]
    for v in VU:
        p,wl,wr,e_,d_,ok,_=contour(posee(P+U,v),v); ps.append(p[ok])
    p=np.concatenate(ps); h_=np.r_[p,p*[-1,1,1]]; return cKDTree(h_).query(Pu)[0]
def final(U):
    m=evidence(U); wo_=wo[ix]; pe=np.exp(-(m/np.where(wo_>.5,.012,.007))**2)*np.where(wo_>.5,1.,.7); z,y=Pu[:,2],Pu[:,1]
    fixe=(z<.13)|((y<.24)&(z<.24))|((y<.20))      # le corps
    oeil=np.linalg.norm(np.c_[abs(Pu[:,0]),Pu[:,1:]]-OEIL,axis=1)<.0205; front=(np.linalg.norm(np.c_[abs(Pu[:,0])*.8,Pu[:,1]-.415],axis=1)<.030)&(z>.33); museau=(z>.385)
    cible=U[ix].copy(); cible[fixe|oeil]=0; pe=np.where(fixe|oeil,30.,pe); pe=np.where(front|museau,np.maximum(pe,3.),pe); cible[(m>.03)&~museau&~front]=0
    return cible,pe
if __name__=="__main__":
    U=U0
    for tour,fo in enumerate((3e-3,1e-3)):
        c,pe=final(U); V_=lisse_champ(c,pe,fo); U=V_[inv]; print(tour,"max",(np.linalg.norm(U,axis=1).max()*1000).round(1),flush=True)
        for k in range(2): dU,md=champ(U,3); U=U+dU*.8; print("  écart",md)
    c,pe=final(U); U=lisse_champ(c,pe,1e-3)[inv]; print("fin",champ(U,3)[1]); np.savez("forme2.npz",U=U)
