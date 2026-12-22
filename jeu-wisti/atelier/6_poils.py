# Trace le pelage poil par poil : une texture (textures/pelage.png) et des poils en volume ajoutés au GLB.
# pelage.png : R = hauteur du poil au-dessus de la peau, G = numéro du poil (teinte), B = écart au sens moyen.
import json,struct,os,sys; import numpy as np; from scipy.spatial import cKDTree; from PIL import Image
W=os.path.dirname(os.path.abspath(__file__))+"/"; G=W+"../modeles/wisti.glb"; TX=int(os.environ.get("TAILLE",4096)); NV=int(os.environ.get("VOLUME",36000)); rng=np.random.default_rng(11)
T_={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; N_={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
b=open(G,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); D=b[28+n:]
if any(m["name"]=="Poils" for m in J["meshes"]): sys.exit("poils déjà présents : relancer construire.sh")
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
cf=V[F].mean(1); tete=(cf[:,2]>.30)&(cf[:,1]>.30)   # repère Godot : z avant, y haut
poit=~tete&(np.abs(cf[:,0])<.075)&(cf[:,1]>.12)&(cf[:,1]<.335)&(cf[:,2]>.10); lf=Lg[F].mean(1); vis=np.maximum(lf,.003); repos=(V,Nm,Fl)
for cle,nb,pas in(("corps",400000,9),("tete",230000,9),("poitrail",120000,9)):
    if cle=="poitrail": V,Nm,Fl=assis(); forme(); semis(); mech=cKDTree(Ps[:260000])
    m=dict(tete=tete,poitrail=poit,corps=~tete&~poit)[cle]; mt=1/np.linalg.norm(JU[m],axis=(1,2)).mean()*1.414/SX   # taille d'une maille de texture en mètres
    t,p=tire(nb,ar*m/np.maximum(vis,.004)*(1-Nue[F].mean(1)*.9)+1e-12); w=bary(t,p); L=itp(Lg,t,w)*rng.uniform(.65,1.15,nb); gm,am=meche(p); g=np.clip(.22*gm+.78*rng.random(nb),0,1); hb=rng.uniform(.55,1.,nb)*(.80+.20*gm)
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
im=im.reshape(TX,2,TX,2).transpose(0,2,1,3).reshape(TX,TX,4); h_=((im>>16)&255).astype(np.float32); p_=h_**2+1e-3; p_/=p_.sum(2)[:,:,None]; R=np.stack([.5*h_.max(2)+.5*h_.mean(2),(((im>>8)&255)*p_).sum(2),((im&255)*p_).sum(2)],-1); R[h_.max(2)==0]=(0,90,128); R=np.clip(R,0,255).astype(np.uint8); Image.fromarray(R).save(W+"../textures/pelage.png"); print("rempli",(im>0).mean())
V,Nm,Fl=repos; forme(); semis(); mech=cKDTree(Ps[:260000])
# ---------- les poils en volume ----------
if NV:
    # plus serrés sur la tête, sur le bord des oreilles et dans l'oreille
    k2=K2[F].mean(1)[:,0]; oreille=(k2>.5)&(k2<.9)&tete
    cf_=V[F].mean(1); ment=np.exp(-((cf_[:,0]/.024)**2+((cf_[:,1]-.322)/.013)**2))*(cf_[:,2]>.350); dens=ar*np.where(tete,5.5,1.)*(1+3.5*ment)*(Nue[F].mean(1)<.35); t,p=tire(NV,dens); w=bary(t,p); L=np.maximum(itp(Lg,t,w),.0025)*rng.uniform(.9,1.6,NV); leve=rng.uniform(.10,.42,NV); leve=np.where(tete[t],leve*.85,leve); cc_=V[F].mean(1)[t]; eo=(cc_[:,1]>.432)&tete[t]&(np.abs(cc_[:,0])>.034); L[eo]*=.32; leve[eo]*=.4; cr=(cc_[:,1]>.425)&tete[t]&~eo; leve[cr]=rng.uniform(.15,.42,cr.sum()); L[cr]*=.80; jo=tete[t]&~eo&~cr; L[jo]*=.85; mt_=ment[t]; L=L*(1-mt_*.6)+.0095*mt_*.6; leve=leve+.25*mt_
    cx=V[F].mean(1); bord=np.abs(cx[:,0]); t2,p2=tire(2600,ar*(C[:,1][F].mean(1)>.25)*np.exp(-((bord-(.0455+(cx[:,1]-.44)*.45))/.0075)**2)*(cx[:,1]<.468)+1e-15); L2=rng.uniform(.008,.021,len(t2)); t=np.r_[t,t2];p=np.r_[p,p2];L=np.r_[L,L2];leve=np.r_[leve,rng.uniform(.10,.35,len(t2))]; nt=len(t); touffe=np.r_[np.zeros(NV,bool),np.ones(len(t2),bool)]
    seg=3; gm,am=meche(p); tr=trace(t,p,L,seg+1,am*.10+rng.normal(0,.09,nt)); alea=np.clip(.3*gm+.7*rng.random(nt),0,1); blanc=(rng.random(nt)<.003)&(L>.006); larg=np.where(tete[t],.00016,.00024); blanc=np.where(touffe,rng.uniform(.10,.50,nt)**1.6,np.maximum(blanc,np.r_[mt_,np.zeros(len(t2))]*rng.uniform(0,.22,nt))); larg=np.where(touffe,.00014,larg)
    ws=bary(t,p); ocp=itp(C[:,0],t,ws); idj=A["JOINTS_0"][F[t]].reshape(nt,12); wj=(A["WEIGHTS_0"][F[t]]*np.clip(ws,0,1)[:,:,None]).reshape(nt,12)
    P_=[];N1=[];T1=[];U1=[];C1=[]; pts=[]
    for k,(ti,pi,di,ni,an) in enumerate(tr):
        x=k/seg; pts.append(pi+ni*(L*(leve*x*(1.25-.55*x)+.02))[:,None])
    n0=tr[0][3]
    for k in range(seg+1):
        dv=nrm(pts[min(k+1,seg)]-pts[max(k-1,0)]); ni=tr[k][3]; c=nrm(np.cross(ni,dv))
        for s_ in((-1,1) if k<seg else (0,)):
            P_.append(pts[k]+c*(s_*larg*(1-.75*k/seg))[:,None]); N1.append(nrm(ni)); T1.append(np.c_[dv,np.ones(nt)]); U1.append(np.stack([np.full(nt,s_*.5+.5),np.full(nt,k/seg)],1)); C1.append(np.stack([alea,blanc*1.,larg/.0005,ocp],1))
    ur=itp(U,t,ws); m=len(P_); P_=np.stack(P_,1).reshape(-1,3);N1=np.stack(N1,1).reshape(-1,3);T1=np.stack(T1,1).reshape(-1,4);U1=np.stack(U1,1).reshape(-1,2);C1=np.stack(C1,1).reshape(-1,4)
    f=[]; 
    for k in range(seg-1): f+=[(2*k,2*k+1,2*k+2),(2*k+1,2*k+3,2*k+2)]
    f.append((2*seg-2,2*seg-1,2*seg)); I=(np.arange(nt)[:,None,None]*m+np.array(f)[None]).reshape(-1)
    # quatre os les plus forts
    J4=np.zeros((nt,4),np.uint8);W4=np.zeros((nt,4),np.float32); cum={}
    nb=int(idj.max())+1; M=np.zeros((nt,nb),np.float32); np.add.at(M,(np.repeat(np.arange(nt),12),idj.ravel()),wj.ravel()); o=np.argsort(-M,1)[:,:4]; J4=o.astype(np.uint8); W4=np.take_along_axis(M,o,1); W4/=W4.sum(1)[:,None]
    J4=np.repeat(J4,m,0);W4=np.repeat(W4,m,0)
    blob=bytearray(D[:J["buffers"][0]["byteLength"]])
    def add(X,ty,ct,tgt):
        while len(blob)%4: blob.append(0)
        J["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":X.nbytes,"target":tgt}); blob.extend(X.tobytes()); a={"bufferView":len(J["bufferViews"])-1,"componentType":ct,"count":len(X),"type":ty}
        if ty=="VEC3" and tgt==34962: a["min"]=X.min(0).tolist();a["max"]=X.max(0).tolist()
        J["accessors"].append(a); return len(J["accessors"])-1
    f4=lambda x:x.astype("<f4")
    at={"POSITION":add(f4(P_),"VEC3",5126,34962),"NORMAL":add(f4(N1),"VEC3",5126,34962),"TANGENT":add(f4(T1),"VEC4",5126,34962),"TEXCOORD_0":add(f4(U1),"VEC2",5126,34962),"TEXCOORD_1":add(f4(np.repeat(ur,m,0)),"VEC2",5126,34962),"COLOR_0":add(f4(C1),"VEC4",5126,34962),"JOINTS_0":add(J4,"VEC4",5121,34962),"WEIGHTS_0":add(f4(W4),"VEC4",5126,34962)}
    J["meshes"].append({"name":"Poils","primitives":[{"attributes":at,"indices":add(I.astype("<u4"),"SCALAR",5125,34963)}]})
    ref=[i for i,q in enumerate(J["nodes"]) if q.get("mesh")==mi][0]; J["nodes"].append({"name":"Poils","mesh":len(J["meshes"])-1,"skin":J["nodes"][ref]["skin"]}); ni_=len(J["nodes"])-1
    for q in J["nodes"]:
        if ref in q.get("children",[]): q["children"].append(ni_)
    if ref in J["scenes"][0]["nodes"]: J["scenes"][0]["nodes"].append(ni_)
    while len(blob)%4: blob.append(0)
    J["buffers"][0]["byteLength"]=len(blob); js=json.dumps(J,separators=(",",":")).encode(); js+=b" "*(-len(js)%4)
    open(G,"wb").write(struct.pack("<III",0x46546C67,2,28+len(js)+len(blob))+struct.pack("<II",len(js),0x4E4F534A)+js+struct.pack("<II",len(blob),0x004E4942)+bytes(blob)); print("poils en volume",nt,"triangles",len(I)//3,"GLB Mo",round((28+len(js)+len(blob))/1e6,1))
