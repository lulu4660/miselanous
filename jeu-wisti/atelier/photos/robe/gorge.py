import sys; A_=sys.argv[1:]; sys.argv=sys.argv[:1]+["x"]
from lampe import *
P0=pieces(R+"atelier/out/realiste.glb")["Wisti"]["P"]; x,y,z=P0.T; d=np.c_[x,(y-.335)*.8]; d/=np.maximum(np.linalg.norm(d,axis=1),1e-6)[:,None]
print("gorge, points",len(P0),len(M["Wisti"]["P"]))
def champ_(mode):
    if mode=="avant": return np.zeros_like(P0)
    g0=.0085*lisse(z,.225,.275)*(1-lisse(z,.318,.345))*(1-lisse(y,.300,.342)); r=-g0[:,None]*np.c_[d,np.zeros(len(P0))]
    if mode=="sans": return r
    a=float(mode); m=lisse(z,.235,.290)*(1-lisse(z,.375,.402))*(1-lisse(y,.315,.348)); return r+np.c_[-x*.03*m,a*m,-.25*a*m*(1-lisse(z,.30,.35))]
def terre(m,az,el,h=560,c0=np.array([0,.345,.30]),l=.34):
    D=np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)]); r_=un(np.cross([0,1,0],D)); u_=np.cross(D,r_); zz=np.full((h,h),1e9); im=np.full((h,h,3),70.)
    for nom,k in m.items():
        p=k["P"]-c0; n=k["N"]
        if nom=="Wisti": I_=k["I"]; fn=np.cross(k["P"][I_[:,1]]-k["P"][I_[:,0]],k["P"][I_[:,2]]-k["P"][I_[:,0]]); q=np.unique((P0*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); S_=np.stack([np.bincount(q[I_].T.ravel(),np.tile(fn[:,j],3),q.max()+1) for j in range(3)],1); n=un(S_)[q]
        t,a=trace(h/2+p@r_*h/l,h/2-p@u_*h/l,1-p@D,k["I"],n.astype(float),h); w=t<zz; zz[w]=t[w]; L_=un(r_*-.45+u_*.6+D*.66); im[w]=(np.clip(a[w]@L_,0,1)[:,None]*190+40)*([1,1,1] if nom=="Wisti" else [.8,.9,.3])
    return im
from scipy.sparse import coo_matrix,identity,diags; from scipy.sparse.linalg import splu
q=np.unique((P0*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); nq=q.max()+1; ou=np.unique(q,return_index=True)[1]; I0=q[M["Wisti"]["I"]]; e=np.r_[I0[:,[0,1]],I0[:,[1,2]],I0[:,[2,0]]]; e=e[e[:,0]!=e[:,1]]; Ad=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(nq,nq)).tocsr(); Ad.data[:]=1; Lp=identity(nq)-diags(1/np.asarray(Ad.sum(1)).ravel())@Ad
def lisse_pose(m0,fort,v="F"):      # le pli du collier, défait dans la posture assise puis ramené au repos
    A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v)["Wisti"]; X=A["P"][ou]; p=P0[ou]; w=lisse(p[:,2],.185,.255)*(1-lisse(p[:,2],.330,.372))*(1-lisse(p[:,1],.350,.385))*lisse(p[:,1],.200,.245)
    D=diags(w*fort); K=(identity(nq)+D@Lp@Lp).tocsc(); lu=splu(K); Y=np.stack([lu.solve(X[:,j]) for j in range(3)],1); d=(Y-X)[q]; G=A["G"][:,:,:3]; r=np.linalg.solve(G,d[...,None])[...,0]; print("lissage",fort,"bouge (mm)",(np.quantile(np.linalg.norm(r,axis=1)[w[q]>.3],[.5,.9,1])*1000).round(1)); return m0+r
def tout():
    ECOUTE.setdefault("debout",[0.,0.,0.]); ECOUTE.setdefault("couche",[0.,0.,0.]); m0=M["Wisti"]["P"]+champ_(".015")
    for v,f in(("F",3000.),("debout",600.),("couche",300.),("F",150.)): m0=lisse_pose(m0,f,v)
    return m0
if __name__=="__main__":
    L=[]
    for mode in A_:
        a,b=(mode+":0").split(":")[:2]; m0=M["Wisti"]["P"]+champ_(a); m0=lisse_pose(m0,float(b)) if float(b) else m0; A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,"F"); L.append(np.hstack([terre(A,a_,e_) for a_,e_ in((0,0),(.75,.05),(1.57,0.),(.3,-.35))]))
    Image.fromarray(np.vstack(L).clip(0,255).astype(np.uint8)).save("gorge.png")
