# nuque.py : la nuque ronde. Le contour des photos l'avait poussée en bloc carré derrière les oreilles ; elle revient vers sa forme d'avant puis se lisse dans trois postures.
import sys; C_=sys.argv[1:]; sys.argv=sys.argv[:1]
import gorge as G; from gorge import *
M151=pieces("avant.glb")["Wisti"]["P"]; X0=M["Wisti"]["P"]; assert len(M151)==len(X0)
bo=sum((S[2]*(S[3]==S[0].index("oreille."+c))).sum(1) for c in"LR")
zone=lisse(P0[:,1],.330,.375)*(1-lisse(P0[:,2],.296,.326))*lisse(P0[:,2],.130,.190)*(1-lisse(bo,.05,.45))
def essai(t,f):
    m0=X0+(M151-X0)*(zone*t)[:,None]
    if f:
        for v,k in(("F",1.),("debout",1.),("couche",.5)): m0=lisse_nuque(m0,f*k,v)
    return m0
def cotan():      # lissage fidèle à la surface, quelle que soit la taille des triangles
    p=np.stack([np.bincount(q,P0[:,k]) for k in range(3)],1)/np.bincount(q)[:,None]*1000; I_=I0[(I0[:,0]!=I0[:,1])&(I0[:,1]!=I0[:,2])&(I0[:,2]!=I0[:,0])]; r=[];c=[];w=[]; ar=np.zeros(nq)
    for j in range(3):
        a,b,o=I_[:,j],I_[:,(j+1)%3],I_[:,(j+2)%3]; u,v=p[a]-p[o],p[b]-p[o]; s2=np.linalg.norm(np.cross(u,v),axis=1); ct=np.clip((u*v).sum(1)/np.maximum(s2,1e-6),.02,4)*.5; r+=[a,b]; c+=[b,a]; w+=[ct,ct]; ar+=np.bincount(a,s2/6,nq)
    A=coo_matrix((np.concatenate(w),(np.concatenate(r),np.concatenate(c))),(nq,nq)).tocsr(); L=diags(np.asarray(A.sum(1)).ravel())-A; mi=diags(1/np.maximum(ar,.05)); return L@mi@L,ar
BL,AR=cotan()
def lisse_nuque(m0,fort,v):
    A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v)["Wisti"]; X=A["P"][ou]; w=zone[ou]; K=(identity(nq)+diags(w*fort/np.maximum(AR,.05))@BL).tocsc(); lu=splu(K); Y=np.stack([lu.solve(X[:,j]) for j in range(3)],1); d=(Y-X)[q]; r=np.linalg.solve(A["G"][:,:,:3],d[...,None])[...,0]; return m0+r
for v in("F","debout","couche"): ECOUTE.setdefault(v,[0.,0.,0.])
if __name__=="__main__":
    print("avant/v151 (mm)",(np.linalg.norm(M151-X0,axis=1)[zone>.5]*1000).mean().round(1)); L=[]
    for c in C_:
        t,f=map(float,c.split(":")); m0=essai(t,f); l=[]
        for v,az in(("F",2.4),("F",3.14),("debout",2.5),("debout",1.57),("couche",2.4)):
            A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v); W_=A["Wisti"]; ce=W_["P"][(P0[:,2]>.24)&(P0[:,1]>.34)].mean(0); l.append(terre(A,az,.25,420,ce,.34))
        L.append(np.hstack(l))
    Image.fromarray(np.vstack(L).clip(0,255).astype(np.uint8)).save("nuque.png")
    # le petit pli du cou, sous la joue, avec le même lissage
    m0=essai(1.,20000.); zg=lisse(P0[:,2],.215,.250)*(1-lisse(P0[:,2],.315,.340))*(1-lisse(P0[:,1],.335,.352))*lisse(P0[:,1],.22,.26); zone[:]=np.maximum(zg,zone*.0)
    m0=lisse_nuque(m0,900.,"debout"); m0=lisse_nuque(m0,900.,"F"); d=m0-X0; l=[]
    for v,az,el in(("F",.9,-.1),("debout",1.2,-.1),("F",0,0),("couche",.8,0),("debout",2.6,.3)):
        A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v); ce=A["Wisti"]["P"][(P0[:,2]>.24)&(P0[:,1]>.32)].mean(0); l.append(terre(A,az,el,420,ce,.34))
    Image.fromarray(np.hstack(l).clip(0,255).astype(np.uint8)).save("nuque2.png")
    from scipy.spatial import cKDTree; g=np.linalg.norm(d,axis=1)>3e-5; g|=cKDTree(P0[g]).query(P0)[0]<.012; p,v=P0[g],d[g]; r=np.unique((p*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); n=np.bincount(r); p,v=[np.stack([np.bincount(r,a[:,k])/n for k in range(3)],1) for a in(p,v)]
    np.savez_compressed("nuque.npz",p=p.astype(np.float32),v=v.astype(np.float32)); print("nuque.npz",len(p),"max mm",(np.linalg.norm(v,axis=1).max()*1000).round(1))
