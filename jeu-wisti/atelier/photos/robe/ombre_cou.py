# ombre_cou.py : la lumière qui n'entre pas sous sa mâchoire, lancée par rayons sur sa vraie forme, assis, debout et couché -> gorge.npz (q, o)
import sys; sys.argv=sys.argv[:1]
from pose3 import *; from numba import njit,prange; import time
lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); t0=time.time()
@njit(parallel=True)
def rayons(P,N,A,U,W,D,loin):
    r=np.zeros(len(P))
    for i in prange(len(P)):
        s=0.; t=0.
        for d in range(len(D)):
            a0,a1,a2=D[d,0],D[d,1],D[d,2]; c=a0*N[i,0]+a1*N[i,1]+a2*N[i,2]
            if c<=.05: continue
            t+=c; k0=loin
            for v in range(len(A)):
                u0,u1,u2=U[v,0],U[v,1],U[v,2]; w0,w1,w2=W[v,0],W[v,1],W[v,2]; p0=a1*w2-a2*w1; p1=a2*w0-a0*w2; p2=a0*w1-a1*w0; e=u0*p0+u1*p1+u2*p2
                if abs(e)<1e-14: continue
                o0=P[i,0]+N[i,0]*.0012-A[v,0]; o1=P[i,1]+N[i,1]*.0012-A[v,1]; o2=P[i,2]+N[i,2]*.0012-A[v,2]; x=(o0*p0+o1*p1+o2*p2)/e
                if x<0 or x>1: continue
                q0=o1*u2-o2*u1; q1=o2*u0-o0*u2; q2=o0*u1-o1*u0; y=(a0*q0+a1*q1+a2*q2)/e
                if y<0 or x+y>1: continue
                k=(w0*q0+w1*q1+w2*q2)/e
                if k>0 and k<k0: k0=k
            s+=c*(k0/loin)**.7
        r[i]=s/max(t,1e-9)
    return r
M=pieces(R+"modeles/wisti.glb"); S=poids(R+"modeles/wisti.glb"); P0=pieces(R+"atelier/out/realiste.glb")["Wisti"]["P"].astype(float); I=M["Wisti"]["I"]; u,ou,inv=np.unique((P0*1e5).round().astype(int),axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); n_=len(u)
z,y=P0[ou][:,2],P0[ou][:,1]; k=np.where((z>.15)&(z<.385)&(y>.17)&(y<.405))[0]; g=np.arange(64)+.5; f=np.arccos(1-2*g/64); a=np.pi*(1+5**.5)*g; D=np.c_[np.cos(a)*np.sin(f),np.sin(a)*np.sin(f),np.cos(f)]; tot=0.
for v,po in(("F",.6),("debout",.2),("couche",.2)):
    ECOUTE.setdefault(v,[0.,0.,0.]); X=assis(M,S,v)["Wisti"]["P"].astype(float); T=I[((P0[I][:,:,2]>.12)&(P0[I][:,:,1]>.12)).all(1)]; A,U,W=X[T[:,0]],X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]; fn=np.cross(X[I[:,1]]-X[I[:,0]],X[I[:,2]]-X[I[:,0]]); q=inv[I]; N=np.stack([np.bincount(q.T.ravel(),np.tile(fn[:,j],3),n_) for j in range(3)],1); N/=np.maximum(np.linalg.norm(N,axis=1),1e-15)[:,None]
    r=rayons(X[ou][k],N[k],A,U,W,D,.055); tot=tot+po*r; print(v,len(k),"points",len(T),"triangles",np.quantile(r,[.05,.25,.5,.9]).round(2),round(time.time()-t0,1),"s",flush=True)
o=np.clip((tot-.18)/(.86-.18),0,1); m=lisse(P0[ou][k][:,2],.150,.200)*(1-lisse(P0[ou][k][:,2],.350,.385))*(1-lisse(P0[ou][k][:,1],.372,.402))*lisse(P0[ou][k][:,1],.17,.21); o=1-m*(1-o)
G=dict(np.load(R+"atelier/photos/gorge.npz")); G.update(q=P0[ou][k].astype(np.float32),o=o.astype(np.float32)); np.savez_compressed(R+"atelier/photos/gorge.npz",**G); print("ouvert",np.quantile(o,[.02,.1,.3,.6]).round(2))
