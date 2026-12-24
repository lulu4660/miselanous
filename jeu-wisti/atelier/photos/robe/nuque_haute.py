# releve.py : quand il relève la tête, la peau de sa nuque se tend en courbe jusqu'aux épaules, sans creux -> nuque_haute.npz (p, v)
import sys; RE_=sys.argv[1:]; sys.argv=sys.argv[:1]
import nuque as Q; from nuque import *; from postures import planche
X1=M["Wisti"]["P"]
def lisse_haut(m0,fort,v,z_):
    A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v)["Wisti"]; X=A["P"][ou]; w=z_[ou]; K=(identity(nq)+diags(w*fort/np.maximum(AR,.05))@BL).tocsc(); lu=splu(K); Y=np.stack([lu.solve(X[:,j]) for j in range(3)],1); d=(Y-X)[q]; return np.linalg.solve(A["G"][:,:,:3],d[...,None])[...,0]
def zone_haut(a,b): return lisse(P0[:,2],a,a+.07)*(1-lisse(P0[:,2],.285,.318))*lisse(P0[:,1],b,b+.05)*(1-lisse(bo,.05,.45))
z_=zone_haut(-.04,.22); d=np.zeros_like(P0)
for tour in range(2):
    e=np.zeros_like(P0)
    for v,p in(("co",.35),("pa",.35),("r1",.15),("ve",.15)): ECOUTE.setdefault(v,[0.,0.,0.]); e+=p*lisse_haut(X1+d,(1e7,2e6)[tour],v,z_)
    d+=e; print("tour",tour,"max mm",(np.linalg.norm(d,axis=1).max()*1000).round(1))
print("symétrie avant",np.abs(d[:,0].sum()))
# symétrique : la moyenne avec son reflet
from scipy.spatial import cKDTree
dd,i=cKDTree(P0).query(P0*[-1,1,1],k=6); g=np.exp(-.5*(dd/np.maximum(dd[:,:1]*1.2,.001))**2); mi=(g[...,None]*d[i]).sum(1)/g.sum(1)[:,None]*[-1,1,1]; d=.5*(d+mi)
for v in("r1","r2","co","co2","pa","ve","et","to","re","ma","ca","de","as","as2"):
    D=json.load(open(f"pose/os_{v}.json")); T=np.array(D["dos4"]).reshape(3,4)[:,:3]; C1=np.array(D["dos3"]).reshape(3,4)[:,:3]; a=T@[0,0,1.]; print(v,"tangage dos4/tête",np.degrees(np.arcsin(-a[1])).round(0),"lacet",np.degrees(np.arctan2(a[0],a[2])).round(0),"dos3",np.degrees(np.arcsin(-(C1@[0,0,1.])[1])).round(0))
np.save("releve_d.npy",d)
def norm_repos(m0,v):      # la normale de la peau pliée, ramenée au repos
    A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v)["Wisti"]; I_=M["Wisti"]["I"]; f=np.cross(A["P"][I_[:,1]]-A["P"][I_[:,0]],A["P"][I_[:,2]]-A["P"][I_[:,0]]); n=np.stack([np.bincount(q[I_].T.ravel(),np.tile(f[:,j],3),nq) for j in range(3)],1)[q]; return un(np.einsum("nji,nj->ni",A["G"][:,:,:3],un(n)))
dn=(norm_repos(X1+d,"co")-norm_repos(X1,"co"))*lisse(np.linalg.norm(d,axis=1),.0003,.0020)[:,None]; mi=(g[...,None]*dn[i]).sum(1)/g.sum(1)[:,None]*[-1,1,1]; dn=.5*(dn+mi)
k=np.linalg.norm(d,axis=1)>3e-5; k|=cKDTree(P0[k]).query(P0)[0]<.012; r=np.unique((P0[k]*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); c=np.bincount(r); m_=lambda a:np.stack([np.bincount(r,a[k][:,j])/c for j in range(3)],1).astype(np.float32)
np.savez_compressed("nuque_haute.npz",p=m_(P0),v=m_(d),n=m_(dn)); print("points",len(c),"normales",np.quantile(np.linalg.norm(dn[k],axis=1),[.5,.9,1]).round(2))
