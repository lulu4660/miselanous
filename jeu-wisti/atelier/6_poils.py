# Trace le duvet poil par poil sur la peau : textures/pelage.png (les mèches en volume viennent de 7_fourrure.py).
# pelage.png : R = hauteur du poil au-dessus de la peau, G = numéro du poil (teinte), B = écart au sens moyen.
import json,struct,os,sys; import numpy as np; from scipy.spatial import cKDTree; from PIL import Image
W=os.path.dirname(os.path.abspath(__file__))+"/"; G=W+"out/sans_poils.glb"; TX=int(os.environ.get("TAILLE",4096)); rng=np.random.default_rng(11)
T_={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; N_={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
b=open(G,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); D=b[28+n:]
def acc(i):
    a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; k=N_[a["type"]]; return np.frombuffer(D,T_[a["componentType"]],a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
mi=[i for i,m in enumerate(J["meshes"]) if m["name"].startswith("Wisti")][0]; pr=J["meshes"][mi]["primitives"][0]; A={k:acc(v) for k,v in pr["attributes"].items()}; F=acc(pr["indices"]).reshape(-1,3).astype(int)
V=A["POSITION"].astype(float); Nm=A["NORMAL"].astype(float); Fl=A["TANGENT"][:,:3].astype(float); U=A["TEXCOORD_0"].astype(float); C=A["COLOR_0"].astype(float)/65535; K2=A["TEXCOORD_1"].astype(float)
Lg=C[:,2]*.020; Nue=C[:,3]
def assis():
    """le poitrail se déplie quand il s'assoit : on y dessine les poils dans une pose proche de la pose assise, sinon ils se tordent"""
    from scipy.spatial.transform import Rotation as Ro
    nd=J["nodes"]; sk=J["skins"][0]; an=[a for a in J["animations"] if a["name"]=="assis"][0]; tr=[dict(translation=np.array(x.get("translation",[0,0,0.])),rotation=np.array(x.get("rotation",[0,0,0,1.])),scale=np.array(x.get("scale",[1,1,1.]))) for x in nd]
    for c in an["channels"]:
        s=an["samplers"][c["sampler"]]; tt=acc(s["input"])[:,0]; tr[c["target"]["node"]][c["target"]["path"]]=acc(s["output"])[min(np.searchsorted(tt,1.),len(tt)-1)].astype(float)
    par={c:i for i,x in enumerate(nd) for c in x.get("children",[])}
    def glob(i): m=np.eye(4); m[:3,:3]=Ro.from_quat(tr[i]["rotation"]).as_matrix()*tr[i]["scale"]; m[:3,3]=tr[i]["translation"]; return glob(par[i])@m if i in par else m
    a=J["accessors"][sk["inverseBindMatrices"]]; v=J["bufferViews"][a["bufferView"]]; ib=np.frombuffer(D,np.float32,a["count"]*16,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,4,4).transpose(0,2,1)
    M=np.stack([glob(j)@ib[k] for k,j in enumerate(sk["joints"])]); M=(M[A["JOINTS_0"].astype(int)]*A["WEIGHTS_0"].astype(float)[...,None,None]).sum(1); P=np.einsum("nij,nj->ni",M,np.c_[V,np.ones(len(V))])[:,:3]
    # ramené au plus près de la pose de repos, puis mélangé : le dessin reste correct debout comme assis
    z=(np.abs(V[:,0])<.06)&(V[:,1]>.10)&(V[:,1]<.32)&(V[:,2]>.12); ca,cb=P[z].mean(0),V[z].mean(0); u,_,w=np.linalg.svd((P[z]-ca).T@(V[z]-cb)); R=(u@np.diag([1,1,np.sign(np.linalg.det(u@w))])@w).T
    f=lambda X:np.einsum("nij,nj->ni",M[:,:3,:3],X)@R.T
    n_=lambda x:x/np.maximum(np.linalg.norm(x,axis=1),1e-9)[:,None]
    return .7*((P-ca)@R.T+cb)+.3*V,n_(.7*n_(f(Nm))+.3*Nm),n_(.7*n_(f(Fl))+.3*Fl)
F0=F; garde=False
def forme():
    global e1,e2,nx,ar,F,g1,g2,JU,ts,Ps,arbre
    F=F0; e1=V[F[:,1]]-V[F[:,0]]; e2=V[F[:,2]]-V[F[:,0]]; nx=np.cross(e1,e2); ar=np.linalg.norm(nx,axis=1)/2; ok=(ar>1e-12)|garde; F=F[ok];e1=e1[ok];e2=e2[ok];nx=nx[ok];ar=ar[ok]
    d11=(e1*e1).sum(1);d12=(e1*e2).sum(1);d22=(e2*e2).sum(1);dt=np.maximum(d11*d22-d12**2,1e-24); g1=(d22[:,None]*e1-d12[:,None]*e2)/dt[:,None]; g2=(d11[:,None]*e2-d12[:,None]*e1)/dt[:,None]
    u1=U[F[:,1]]-U[F[:,0]]; u2=U[F[:,2]]-U[F[:,0]]; JU=u1[:,:,None]*g1[:,None,:]+u2[:,:,None]*g2[:,None,:]   # dUV/dX
def tire(k,p):
    t=rng.choice(len(F),k,p=p/p.sum()); r=rng.random((k,2)); r=np.where(r.sum(1)[:,None]>1,1-r,r); return t,V[F[t,0]]+e1[t]*r[:,:1]+e2[t]*r[:,1:]
def semis():
    global ts,Ps,arbre
    ts,Ps=tire(2600000,ar+1e-9); arbre=cKDTree(Ps)
forme(); semis(); F0=F; garde=True   # ensuite, toujours les mêmes triangles
def bary(t,p):
    q=p-V[F[t,0]]; a=np.clip((q*g1[t]).sum(1),-.1,1.1); c=np.clip((q*g2[t]).sum(1),-.1,1.1); return np.stack([1-a-c,a,c],1)
def itp(X,t,w): return np.einsum("ij,ij...->i...",w,X[F[t]])
def nrm(x): return x/np.maximum(np.linalg.norm(x,axis=1),1e-9)[:,None]
# petites ondulations du sens du poil, continues dans l'espace
kf=rng.normal(size=(26,3)); kf=nrm(kf)*rng.uniform(60,420,26)[:,None]; ph=rng.uniform(0,6.28,26)
def onde(p): return (np.sin(p@kf.T+ph)*(90/np.linalg.norm(kf,axis=1))**.5).sum(1)/4.
def trace(t,p,L,pas,biais):
    """suit la peau dans le sens du poil ; rend triangles, points, directions"""
    o=[]
    for k in range(pas):
        w=bary(t,p); nn=nrm(itp(Nm,t,w)); d=itp(Fl,t,w); d=nrm(d-nn*(d*nn).sum(1)[:,None]); lat=np.cross(nn,d); an=biais+np.where((p[:,2]>.31)&(p[:,1]>.29),.16,.05)*onde(p); d=d*np.cos(an)[:,None]+lat*np.sin(an)[:,None]
        o.append((t,p,d,nn,an)); q=p+d*(L/pas)[:,None]; i=arbre.query(q,workers=-1)[1]; t=ts[i]; fn=nrm(nx[t]); p=q-fn*((q-Ps[i])*fn).sum(1)[:,None]
    return o
# ---------- la texture ----------
SX=TX*2; im=np.zeros(SX*SX,np.uint32)   # dessiné deux fois plus grand puis réduit : poils lisses
mech=cKDTree(Ps[:260000]); mg=rng.random(260000); ma=rng.normal(0,1,260000)   # mèches : les poils voisins vont ensemble
def meche(p): i=mech.query(p,workers=-1)[1]; return mg[i],ma[i]
def touffe(p): i=cKDTree(Ps[-70000:]).query(p,workers=-1)[1]; return mg[i],ma[i]   # le corps : des mèches plus larges, un pelage plus fourni
cf=V[F].mean(1); tete=(cf[:,2]>.30)&(cf[:,1]>.30)   # repère Godot : z avant, y haut
poit=~tete&(np.abs(cf[:,0])<.075)&(cf[:,1]>.12)&(cf[:,1]<.335)&(cf[:,2]>.10); lf=Lg[F].mean(1); vis=np.maximum(lf,.003); repos=(V,Nm,Fl)
for cle,nb,pas in(("corps",400000,9),("tete",230000,9),("poitrail",120000,9)):
    if cle=="poitrail": V,Nm,Fl=assis(); forme(); semis(); mech=cKDTree(Ps[:260000])
    m=dict(tete=tete,poitrail=poit,corps=~tete&~poit)[cle]; mt=1/np.linalg.norm(JU[m],axis=(1,2)).mean()*1.414/SX   # taille d'une maille de texture en mètres
    t,p=tire(nb,ar*m/np.maximum(vis,.004)*(1-Nue[F].mean(1)*.9)+1e-12); w=bary(t,p); L=itp(Lg,t,w)*rng.uniform(.65,1.15,nb); gm,am=meche(p); g=np.clip(.22*gm+.78*rng.random(nb),0,1); hb=rng.uniform(.55,1.,nb)*(.80+.20*gm)
    if cle!="tete": gt,at_=touffe(p); q=np.clip((.40-p[:,2])/.10,0,1)*np.clip(L/.006,0,1); L=L*(1+.32*q); g=np.clip(g+q*.16*(gt-.5),0,1); hb=hb*(1-.26*q*(1-gt)); am=am+q*1.1*at_
    tr=trace(t,p,L,pas,am*.045+rng.normal(0,.05,nb)); sub=int(np.ceil(np.percentile(L,95)/pas/mt/.8)); print(cle,"maille %.2f mm"%(mt*1e3),"sous-pas",sub,"long",L.mean())
    for k,(ti,pi,di,ni,an) in enumerate(tr):
        uv0=itp(U,ti,bary(ti,pi)); du=np.einsum("ijk,ik->ij",JU[ti],di)*(L/pas)[:,None]; la=np.einsum("ijk,ik->ij",JU[ti],np.cross(ni,di)); la=la/np.maximum(np.linalg.norm(la,axis=1),1e-9)[:,None]/SX
        B8=np.clip((np.sin(an)*.9*.5+.5)*255,0,255).astype(np.uint32)
        for s in range(sub):
            x=(k+s/sub)/pas; h=hb*min(1.,(x*2.0)**.65)
            for lat,at in((-.5,1.),(.5,.99)) if x<.75 or cle!="tete" else ((0.,1.),):
                q=uv0+du*(s/sub)+la*lat; ix=np.floor(q*SX).astype(int); g_=(ix>=0).all(1)&(ix<SX).all(1)&(L>.0009)
                val=(np.clip(h*at*255,1,255).astype(np.uint32)<<16)|((g*255).astype(np.uint32)<<8)|B8
                np.maximum.at(im,ix[g_,1]*SX+ix[g_,0],val[g_])
im=im.reshape(TX,2,TX,2).transpose(0,2,1,3).reshape(TX,TX,4); h_=((im>>16)&255).astype(np.float32); p_=h_**2+1e-3; p_/=p_.sum(2)[:,:,None]; R=np.stack([.5*h_.max(2)+.5*h_.mean(2),(((im>>8)&255)*p_).sum(2),((im&255)*p_).sum(2)],-1); R[h_.max(2)==0]=(0,90,128); 
# au bord de chaque morceau de peau, le dessin continue de l'autre côté (comme dans un miroir) : aucune couture sombre
from scipy import ndimage as N_
def ilots():
    from PIL import Image as I_,ImageDraw as D_; m=I_.new("L",(TX*2,TX*2)); d=D_.Draw(m)
    for f in F: d.polygon([tuple(x) for x in (U[f]*TX*2).tolist()],fill=255)
    return np.asarray(m).reshape(TX,2,TX,2).min((1,3))>0
dedans=N_.binary_erosion(ilots(),iterations=3); (iy,ix_)=N_.distance_transform_edt(~dedans,return_distances=False,return_indices=True); yy,xx=np.mgrid[0:TX,0:TX]
my,mx=np.clip(2*iy-yy,0,TX-1),np.clip(2*ix_-xx,0,TX-1); ok_=dedans[my,mx]; my,mx=np.where(ok_,my,iy),np.where(ok_,mx,ix_); R=np.where(dedans[...,None],R,R[my,mx]); print("bords prolongés",round(1-float(dedans.mean()),3))
R=np.clip(R,0,255).astype(np.uint8); Image.fromarray(R).save(W+"../textures/pelage.png"); print("rempli",(im>0).mean())
V,Nm,Fl=repos; forme(); semis(); mech=cKDTree(Ps[:260000])
