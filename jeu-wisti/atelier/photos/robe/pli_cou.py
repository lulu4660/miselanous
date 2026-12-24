# pli_cou.py : contre la mâchoire et la joue, le cou est dans leur ombre et sous leur poil. Distance à la tête, assis, debout et couché -> gorge.npz (o)
import sys; sys.argv=sys.argv[:1]
from pose3 import *; from scipy.spatial import cKDTree
lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); F=R+"modeles/wisti.glb"
M=pieces(F); S=poids(F); G=dict(np.load(R+"atelier/photos/gorge.npz")); P0=pieces(R+"atelier/out/realiste.glb")["Wisti"]["P"].astype(float); ou=cKDTree(P0).query(G["q"])[1]
un=lambda x:x/np.maximum(np.linalg.norm(x,axis=1),1e-9)[:,None]; NO,B,W,Jo=S; tete=(W*np.isin(Jo,[i for i,n in enumerate(NO) if n in("tete","machoire") or n.split(".")[0] in("oreille","paupH","paupB")])).sum(1); print("os",[n for n in NO if "ma" in n or "te" in n][:8]); peau=1-tete
n_=0.; ferme=np.zeros(len(ou))
for v,po in(("F",.6),("debout",.2),("couche",.2)):
    ECOUTE.setdefault(v,[0.,0.,0.]); m=assis(M,S,v)["Wisti"]; X,N=m["P"].astype(float),un(m["N"].astype(float)); j=np.where((tete>.975)&(P0[:,1]<.40)&(P0[:,2]>.29))[0]; d,i=cKDTree(X[j]).query(X[ou],k=8); vers=X[j][i]-X[ou][:,None]; face=(vers*N[ou][:,None]).sum(-1)/np.maximum(d,1e-4); proche=np.exp(-(d.mean(1)/.024)**2); ferme+=po*proche
X=assis(M,S,"F")["Wisti"]["P"].astype(float); I=M["Wisti"]["I"]; zone=np.where((P0[:,2]>.15)&(P0[:,1]>.20)&(P0[:,1]<.43))[0]; r=np.unique((X[zone]/.0012).round().astype(int),axis=0,return_inverse=True)[1].ravel(); Y=np.stack([np.bincount(r,X[zone][:,i]) for i in range(3)],1)/np.bincount(r)[:,None]; sou=np.unique((P0*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); fn=np.cross(X[I[:,1]]-X[I[:,0]],X[I[:,2]]-X[I[:,0]]); SN=np.stack([np.bincount(sou[I].T.ravel(),np.tile(fn[:,j],3),sou.max()+1) for j in range(3)],1); Nl=un(SN)[sou][ou]; t=cKDTree(Y); creux=np.zeros(len(ou))
for s in(.007,.014): d,i=t.query(X[ou],k=700,distance_upper_bound=2.5*s); g=np.exp(-.5*(d/s)**2)*np.isfinite(d); m_=(g[...,None]*Y[np.minimum(i,len(Y)-1)]).sum(1)/np.maximum(g.sum(1),1e-9)[:,None]; creux=np.maximum(creux,((m_-X[ou])*Nl).sum(1)/s)
q0=G["q"]; loin=lisse(np.linalg.norm((q0-[0,.355,.410])/[1.3,1,1],axis=1),.050,.066)*(1-lisse(q0[:,1],.385,.41)); pli=lisse(np.where(creux>1,0,creux),.02,.13)*loin; print("pli",np.quantile(creux,[.5,.9,.97,.99]).round(3))
for a in((.0698,.3524,.3045),(.0655,.3397,.3105),(.0494,.3259,.3187),(.0692,.364,.2987)): i=np.argsort(((q0-a)**2).sum(1))[:4]; print(a,"creux",creux[i].round(2),"tete",tete[ou][i].round(2),"loin",loin[i].round(2))
cou=lisse(peau[ou],.035,.110); f=1-(1-.84*ferme*cou)*(1-.80*pli); o0=G.get("o0",G["o"]); G.update(o0=o0,o=np.minimum(o0,1-f).astype(np.float32)); np.savez_compressed(R+"atelier/photos/gorge.npz",**G); print("cou",(cou>.5).sum(),"points, fermé",np.quantile(f[cou>.5],[.1,.5,.9]).round(2))
