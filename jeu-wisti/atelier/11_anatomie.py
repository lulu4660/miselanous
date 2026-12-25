"""L'anatomie des quatre pattes : la chair ne dépend plus de la posture mais des articulations, donc elle est juste dans toutes les positions.
1. au repos, les pieds sont ronds et l'avant-bras s'affine ; 2. des plis de patte très variés (plis.npz) sont simulés avec de vrais volumes (membres.py) ;
3. trente-deux os d'appoint (muscles.py, scripts/muscles.gd) et les attaches de la peau sont réglés pour rendre ces chairs ; 4. les formes de peau des postures ne touchent plus aux pattes.
python3 11_anatomie.py [simule] : dix minutes pour simuler (out/chairs_*.npz), vingt secondes pour le reste."""
import os,sys; os.environ.setdefault("OPENBLAS_NUM_THREADS","1")
import importlib,numpy as np,scipy.sparse as sp,membres as mb,muscles as mu; from scipy.spatial import cKDTree
re_=importlib.import_module("10_retouches"); W=re_.W; smooth=mb.smooth; DEPART=W+"out/avant_anatomie.glb"; CHAINES=(("avant",mb.AVANT,mu.AVANT,.075),("arriere",mb.ARRIERE,mu.ARRIERE,.08))
class Chat:      # la peau du modèle, en décimètres
    def __init__(s,f=DEPART):
        s.M=M=re_.Modele(f); s.os=M.os; o=s.os.index; sk=M.J["skins"][0]; s.IB=M.lit(sk["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1).astype(float); s.G0=np.linalg.inv(s.IB); s.rep=lambda k:s.G0[o(k)][:3,3]*10
        s.mail={m["name"]:m["primitives"][0] for m in M.J["meshes"]}; p=s.mail["Wisti"]; s.V=M.lit(p["attributes"]["POSITION"]).astype(float)*10; s.F=M.lit(p["indices"]).reshape(-1,3).astype(int); s.toile=re_.Toile(s.V/10,s.F); s.W=s.poids(p); s.VS=s.V[s.toile.un]; s.FS=s.toile.F
    def poids(s,p):
        a=p["attributes"]; w=np.concatenate([s.M.lit(a["WEIGHTS_%d"%k]) for k in(0,1)],1).astype(float); j=np.concatenate([s.M.lit(a["JOINTS_%d"%k]) for k in(0,1)],1).astype(int); r=np.zeros((len(w),len(s.os))); np.add.at(r,(np.arange(len(w))[:,None].repeat(8,1),j),w); return r/np.maximum(r.sum(1),1e-9)[:,None]
    def adoucit(s,X,n,a=.5):
        for _ in range(n): X=X+(s.toile.A@X-X)*a
        return X
    def au_repos(s):      # la nouvelle forme des pattes debout (points recousus)
        w=s.W[s.toile.un]; part=lambda *q:w[:,[s.os.index(k) for k in q]].sum(1); return s.VS+s.adoucit(sculpte(s.VS,s.rep,part),6)
def sculpte(V,rep,part):
    """Debout, d'après ses photos : pieds ronds, presque aussi hauts que larges ; avant-bras moins profond près du coude. Rend de combien chaque point bouge."""
    D=np.zeros_like(V)
    for S,s in(("L",1),("R",-1)):
        n=lambda k:k+"."+S; C,M,G=rep(n("avantbras")),rep(n("main")),rep(n("doigts")); u=M-C; l=np.linalg.norm(u); u/=l; lat=np.array([s,0,0.]); lat-=u*(lat@u); lat/=np.linalg.norm(lat); av=np.cross(u,lat); av*=np.sign(av[2])
        q=V-C; t=q@u/l; p=q@av; m=smooth(part(n("avantbras"),n("main"),n("doigts"))+.6*part(n("epaule")),.35,.8)*(V[:,0]*s>0); D+=np.outer(-(p+.19)*.20*smooth(t,-.12,.18)*(1-smooth(t,.45,.95))*m*(p>-.19),av)
        for k,h,z0,z1 in(("doigts",.36,G[2]-.02,G[2]+.20),("pied",.30,rep(n("pied"))[2]+.05,rep(n("pied"))[2]+.30)): D[:,1]+=V[:,1].clip(0)*h*smooth(V[:,2],z0,z1)*smooth(part(n(k)),.3,.8)
    return D
def simule(C):
    from multiprocessing import Pool; global MEM,T; P=np.load(W+"plis.npz"); V2=C.au_repos(); MEM={n:mb.Membre(V2,C.FS,C.rep,ch,pas=p) for n,ch,_,p in CHAINES}; T=[(n,{k:r[i] for i,k in enumerate(ch)}) for n,ch,_,_ in CHAINES for r in P[n]]; C.V2=V2
    with Pool(4) as p: X=p.map(_un,range(len(T)),chunksize=1)
    for n,*_ in CHAINES: np.savez_compressed(W+"out/chairs_%s.npz"%n,X=np.stack([x for x,t in zip(X,T) if t[0]==n]).astype(np.float32),qui=C.toile.un[np.nonzero(MEM[n].dans)[0]].astype(np.int32))      # qui : quels points du modèle, quel que soit l'ordre où on les recoud
def _un(i): n,r=T[i]; return MEM[n].plie(r,REP)
def simplexe(w):      # le plus près de w : positif, de somme 1
    n,k=w.shape; s=-np.sort(-w,1); c=np.cumsum(s,1)-1; i=np.arange(1,k+1); r=np.maximum((s-c/i>0).sum(1),1); return np.maximum(w-(c[np.arange(n),r-1]/r)[:,None],0)
def attaches(V0,Xs,RT,A,w0,force,lam=.06,tours=70,nb=6):
    """Les poids qui rendent au mieux toutes les chairs simulées ; deux voisins se ressemblent ; nb os au plus par point."""
    n,K=len(V0),len(RT[0][0]); H=np.zeros((n,K,K))
    for X,(R,t),f in zip(Xs,RT,force): Y=np.einsum("kij,nj->nki",R,V0)+t[None]-X[:,None]; H+=f*np.einsum("nki,nli->nkl",Y,Y)
    H/=len(Xs); H+=1e-4*np.eye(K); w=w0.copy(); ok=np.ones_like(w,bool); pas=1/(np.linalg.eigvalsh(H)[:,-1]+lam)[:,None]
    for t in range(tours):
        m=A@w; y=w; e=1.
        for _ in range(25): v=simplexe(np.where(ok,y-pas*(np.einsum("nkl,nl->nk",H,y)+lam*(y-m)),-9.)); f=(1+np.sqrt(1+4*e*e))/2; y=v+(e-1)/f*(v-w); w,e=v,f
        if nb<K and t in(tours//2,tours*3//4): s=-np.sort(-w,1)[:,nb-1:nb]; ok=w>=np.maximum(s,.004)
    return w
def douce(C,ix,X,rs,ch):      # la graisse et la peau lâche arrondissent les plis de l'épaule, du flanc et de l'aine ; les pattes, le bas du corps et le relief de repos restent nets
    t=C.toile; w=C.W[t.un]; part=lambda *q:w[:,[C.os.index(k+".L") for k in q]].sum(1); m=(1-smooth(part("avantbras","main","doigts","jambe","meta","pied"),.25,.8))[:,None]; q=lambda x:lisse_(t.A,x,m); d=(C.V2-q(C.V2))[ix]; b=np.c_[1-w[ix][:,[C.os.index(k+".L") for k in ch]].sum(1),w[ix][:,[C.os.index(k+".L") for k in ch]]]; Y=[]
    for x,r in zip(X,rs): z=C.V2.copy(); z[ix]=x; R=np.stack([np.eye(3)]+[r[k][:3,:3] for k in ch]); Y.append(q(z)[ix]+np.einsum("nk,kij,nj->ni",b,R,d))
    return np.stack(Y)
def lisse_(A,x,m,tours=36,a=.62,b=-.52):
    for _ in range(tours):
        for c in(a,b): x=x+(A@x-x)*(c*m)
    return x
def apprend(V0,Xs,rs,w,C,ch,tab,reg,force,ridge=3e-4):
    """Les attaches étant données, de combien chaque muscle doit tourner et glisser en plus, selon les plis (moindres carrés)."""
    nc,na=1+len(ch),len(tab); PH=np.stack([mu.plis({k:r[k][:3,:3] for k in ch},ch) for r in rs]); f=PH.shape[1]; n=na*6*f; G=np.zeros((n,n)); b=np.zeros(n); p0=np.stack([C.rep(j+".L") for _,_,_,j,_ in tab.values()]); wa=w[:,nc:]; V1=V0[:,None]-p0[None]; ix=np.nonzero(wa.sum(1)>.01)[0]
    for r,X,ph,fo in zip(rs,Xs,PH,force):
        R,t=mu.places(r,C.rep,ch,tab,reglage=reg); e=(X-np.einsum("nk,kij,nj->ni",w,R,V0)-w@t)[ix]; J=np.zeros((len(ix),3,na,6)); Ra=R[nc:]
        for a in range(3): u=np.zeros(3); u[a]=1; J[:,:,:,a]=np.einsum("nk,kij,nkj->nik",wa[ix],Ra,np.cross(u,V1[ix])); J[:,:,:,3+a]=wa[ix][:,None,:]*Ra[:,:,a].T[None]
        J=J.reshape(-1,na*6); g=J.T@J; h=J.T@e.ravel(); G+=fo*np.einsum("ij,a,b->iajb",g,ph,ph).reshape(n,n); b+=fo*np.einsum("i,a->ia",h,ph).ravel()
    s=force.sum()*len(ix); x0=reg.reshape(-1); G/=s; b=b/s-ridge*x0; return (x0+np.linalg.solve(G+ridge*np.eye(n),b)).reshape(na,6,f)
def regle(C,dit=True,tours=5,chairs="out/chairs_%s.npz"):      # les attaches de chaque patte gauche, et le réglage de ses muscles
    r={}; P=np.load(W+"plis.npz"); garde={}
    for n,ch,tab,_ in CHAINES:
        import hashlib,inspect; d=np.load(W+chairs%n); ix=C.toile.de[d["qui"]]; cle=hashlib.sha1(b"".join([C.V2[ix].round(5).tobytes(),C.W[C.toile.un][ix].round(5).tobytes(),d["X"].tobytes(),repr((n,ch,tab,tours)).encode(),*(x.tobytes() for x in P[n].ravel()[:0]),open(W+"plis.npz","rb").read(),*(inspect.getsource(x).encode() for x in(regle,attaches,apprend,douce,mu))])).hexdigest()[:16]; memo=W+"out/regle_%s_%s.npz"%(n,cle)
        if os.path.exists(memo): z=np.load(memo); r[n]=(ix,z["w"]); garde[n]=z["reg"]; print(n,"pattes inchangées : réglage déjà fait"); continue      # retoucher le visage ne change pas ses pattes
        d=np.load(W+chairs%n); ix=C.toile.de[d["qui"]]; V0=C.V2[ix]; Xs=d["X"].astype(float); A=C.toile.A.tocsr()[ix][:,ix]; A=sp.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1e-9))@A; fo=P["force_"+n].astype(float) if "force_"+n in P else np.ones(len(Xs)); fo/=fo.mean()
        rs=[{k:x[i].astype(float) for i,k in enumerate(ch)} for x in P[n]]; Xs=douce(C,ix,Xs,rs,ch); w=np.zeros((len(ix),1+len(ch)+len(tab))); w[:,1:1+len(ch)]=C.W[C.toile.un][ix][:,[C.os.index(k+".L") for k in ch]]; w[:,0]=1-w.sum(1); reg=np.zeros((len(tab),6,4*len(ch))); m=np.linalg.norm(Xs-V0[None],axis=2).max(0)>.1
        for t in range(tours):
            if t: reg=apprend(V0,Xs,rs,w,C,ch,tab,reg,fo)
            RT=[mu.places(x,C.rep,ch,tab,reglage=reg) for x in rs]; w=attaches(V0,Xs,RT,A,w,fo,tours=25 if t<tours-1 else 60,nb=6 if t==tours-1 else w.shape[1])
            if dit: E=np.stack([np.linalg.norm(np.einsum("nk,kij,nj->ni",w,R,V0)+w@t_-X,axis=1) for X,(R,t_) in zip(Xs,RT)])[:,m]; print(n,len(Xs),"plis, écart moyen %.1f mm (pondéré %.1f), 95 %% %.1f, 99 %% %.1f, pire pli %.1f en moyenne"%(E.mean()*100,(E.mean(1)*fo).mean()*100,np.percentile(E,95)*100,np.percentile(E,99)*100,E.mean(1).max()*100),flush=True)
        r[n]=(ix,w); garde[n]=reg; np.savez(memo,w=w,reg=reg)
    np.savez_compressed(W+"muscles.npz",**garde); mu.REGLAGE.clear(); mu.REGLAGE.update({n=="avant":v for n,v in garde.items()}); return r
def droite(C,ix,w):      # la patte droite : la gauche en miroir
    n=C.toile.normales(C.V2[C.toile.de]/10)[C.toile.un]; q=np.c_[C.V2,.25*n]; g=q[ix]*[-1,1,1,-1,1,1]; d,k=cKDTree(g).query(q,k=5); p=1/np.maximum(d,.01)**2; p/=p.sum(1)[:,None]; r=(w[k]*p[...,None]).sum(1); f=(1-smooth(d[:,0],.6,1.))*(1-smooth(C.V2[:,0],.10,.30)); r[:,1:]*=f[:,None]; r[:,0]=1-r[:,1:].sum(1); return r
def peau(C,r):
    """Toutes les attaches de la peau : les quatre pattes, puis le dos pour ce qui reste. Rend (points, os) et ce que les pattes tiennent."""
    noms=C.os+mu.NOMS; n=len(C.VS); w=np.zeros((n,len(noms)))
    for nom,ch,tab,_ in CHAINES:
        ix,a=r[nom]; g=np.zeros((n,a.shape[1])); g[ix]=a; g[g.sum(1)<.5,0]=1
        for S,x in(("L",g),("R",C.adoucit(droite(C,ix,a),1))):
            for i,k in enumerate([*ch,*tab]): w[:,noms.index(k+"."+S)]+=x[:,i+1]
    av=smooth(C.V2[:,2],.6,1.2); x0=.22+.20*av; k=(1-smooth(abs(C.V2[:,0]),x0,x0+.28))*smooth(C.V2[:,1],1.0,1.5); k=k[:,None]      # poitrail, ventre et entrejambe : le milieu suit la moyenne des deux côtés, sinon il se creuse
    for _ in range(500): w=w+(C.toile.A@w-w)*k
    s=w.sum(1); w/=np.maximum(s,1)[:,None]; s=w.sum(1); W0=C.W[C.toile.un]; de=lambda q:np.array([k.split(".")[0] in q for k in C.os]); av,ar=W0[:,de(mb.AVANT)].sum(1),W0[:,de(mb.ARRIERE)].sum(1)
    # ce que la patte lâche revient au dos ou au bassin, qui la portent : ni au cou, ni au ventre
    D=W0*~(de(mb.AVANT)|de(mb.ARRIERE)); c=D.sum(1); k=np.maximum(1-s-c,0)/np.maximum(av+ar,1e-9); D*=np.minimum((1-s)/np.maximum(c,1e-9),1.)[:,None]; D[:,C.os.index("dos4")]+=av*k; D[:,C.os.index("bassin")]+=ar*k; w[:,:len(C.os)]+=D; return w/w.sum(1)[:,None],s
def huit(w):      # les huit plus fortes attaches
    k=np.argsort(-w,1)[:,:8]; v=np.take_along_axis(w,k,1); v/=v.sum(1)[:,None]; u=np.round(v*65535).astype(int); u[:,0]+=65535-u.sum(1); k=np.where(u>0,k,0); return k.astype(np.uint8),u.astype(np.uint16)
def meches(P,I):      # à quelle mèche appartient chaque point du poil, et sa racine
    from scipy.sparse.csgraph import connected_components as cc; n=len(P); A=sp.coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),(n,n)); _,l=cc(A,directed=False); _,un=np.unique(l,return_index=True); return un[l]
NOUVELLES=("allonge","etale","pacha")      # ses façons à lui de se coucher ont chacune leur forme de peau
def postures():      # la posture où chaque forme de peau se montre entière, et ce que l'ancien modèle y montrait
    import postures as po; A=po.autres(); f={k:f[0] for k,f in re_.FORMES.items()}|dict(couche=lambda:po.make(po.COUCHE),ventre=lambda:po.make(po.f_ventre(0)),etire=lambda:po.make(po.f_etire(.5)),tapi=lambda:po.make(A["tapi"][0]),campe=lambda:po.make(A["campe"][0]))
    return {k:(v,{k:1.}) for k,v in f.items()}|{k:((lambda k=k:po.make(A[k][0])),dict(couche=.6)) for k in NOUVELLES}
def pose(C,P,noms,w): R,t=re_.matrices(P,noms); return np.einsum("vk,kij->vij",w,R),w@t*10
def finitions(C,w,D0):
    """Le dos, le ventre et le poitrail gardent, dans chaque posture, la forme déjà validée ; les pattes n'ont plus que leur anatomie.
    Rend pour chaque forme : (déplacement dans la posture, normales avant, normales après), points recousus."""
    t=C.toile; W0=C.W[t.un]; de=lambda q:np.array([k.split(".")[0] in q for k in C.os]); m=C.adoucit(1-smooth(W0[:,de((*mb.AVANT[1:],*mb.ARRIERE))].sum(1),.15,.55),5)[:,None]; r={}
    net=(1-smooth(W0[:,de(("avantbras","main","doigts","meta","pied"))].sum(1)+.7*W0[:,de(("jambe",))].sum(1),.25,.75))*(1-smooth(W0[:,de(("tete","oreille","oeil","paupH","paupB"))].sum(1)+W0[:,[k.startswith("queue") for k in C.os]].sum(1),.1,.5)); net=C.adoucit(net,3)[:,None]      # où la graisse et la peau lâche arrondissent les plis
    x,y,z=C.V2.T; poi=(smooth(z,1.6,2.2)*smooth(y,1.4,1.8)*(1-smooth(y,3.2,3.7))*(1-smooth(abs(x),.50,.85)))[:,None]; m=C.adoucit(np.maximum(m,poi),4)      # le poitrail, entre les épaules, et la gorge
    for n,(f,mix) in postures().items():
        P=f(); L,c=pose(C,P,C.os,W0); X0=np.einsum("vij,vj->vi",L,C.VS+sum(D0[k][t.un]*a for k,a in mix.items())*10)+c; L,c=pose(C,P,C.os+mu.NOMS,w); X=np.einsum("vij,vj->vi",L,C.V2)+c; Y=lisse_(t.A,X+C.adoucit((X0-X)*m,2),net,PLIS,b=-.50); Y=comble(t,comble(t,Y,.6*net,30),poi*net,160); r[n]=(Y-X,t.normales(X[t.de]/10),t.normales(Y[t.de]/10),P)
    return r
def comble(t,Y,m,tours):      # la graisse remplit les creux, jamais l'inverse : la peau ne bouge que vers le dehors
    Z=Y
    for _ in range(tours): Z=Z+(t.A@Z-Z)*(.8*m)
    n=t.normales(Y[t.de]/10)[t.un]; d=((Z-Y)*n).sum(1).clip(0); return Y+n*(.9*d)[:,None]
PLIS=int(os.environ.get("PLIS",60))
def monte(C,r,sortie):
    M=C.M; J=M.J; t=C.toile; w_,s=peau(C,r); D=(C.V2-C.VS)[t.de]; n0,n1=t.normales(C.V/10),t.normales(C.V2[t.de]/10); w=w_[t.de]; cibles=next(m for m in J["meshes"] if m["name"]=="Wisti")["extras"]["targetNames"]; F=finitions(C,w_,{c:M.lit(x["POSITION"]).astype(float) for c,x in zip(cibles,C.mail["Wisti"]["targets"])})
    sk=J["skins"][0]; rac=next(i for i,n in enumerate(J["nodes"]) if n.get("name")=="racine"); inv=np.linalg.inv(C.G0[C.os.index("racine")]); IB=list(C.IB); q=J["nodes"][rac].get("rotation",[0,0,0,1]); noms=C.os+mu.NOMS
    for k in mu.NOMS:
        b,S=k.split("."); j=(mu.AVANT|mu.ARRIERE)[b][3]; p=C.rep(j+"."+S)/10; J["nodes"].append({"name":k,"translation":[float(x) for x in(inv@np.r_[p,1])[:3]],"rotation":[-q[0],-q[1],-q[2],q[3]]}); i=len(J["nodes"])-1; J["nodes"][rac]["children"].append(i); sk["joints"].append(i); m=np.eye(4); m[:3,3]=-p; IB.append(m)
    a=J["accessors"][sk["inverseBindMatrices"]]; a["count"]=len(IB); a.pop("min",0); a.pop("max",0); M.v[a["bufferView"]]=np.stack(IB).transpose(0,2,1).astype(np.float32).tobytes(); assert not a.get("byteOffset",0)
    arbre=cKDTree(np.c_[C.V,2.*C.W]); uni=lambda x:x/np.maximum(np.linalg.norm(x,axis=1),1e-9)[:,None]
    for nom in("Wisti","Poils1"):
        p=C.mail[nom]; at=p["attributes"]; X=M.lit(at["POSITION"]).astype(float); N=M.lit(at["NORMAL"]).astype(float); T=M.lit(at["TANGENT"]).astype(float); m=lambda x:x      # le poil prend tout de la peau où il est planté
        if nom!="Wisti": z=meches(X,M.lit(p["indices"]).reshape(-1,3).astype(int)); e,k=arbre.query(np.c_[X*10,2.*C.poids(p)][z],k=4); f=1/np.maximum(e,.01)**2; f/=f.sum(1)[:,None]; m=lambda x:(x[k]*f[...,None]).sum(1)
        d,a0,a1,q=m(D),uni(m(n0)),uni(m(n1)),m(w); X+=d/10; N=uni(re_.tourne(a0,a1,N)); T[:,:3]=re_.tourne(a0,a1,T[:,:3]); jo,po=huit(q); q=np.zeros((len(q),len(noms))); np.put_along_axis(q,jo[:,::-1].astype(int),po[:,::-1]/65535.,1)
        def met(i,x): a=J["accessors"][i]; assert not a.get("byteOffset",0) and "sparse" not in a; M.v[a["bufferView"]]=x.tobytes(); [a.update({c:[float(v) for v in getattr(x,c)(0)]}) for c in("min","max") if c in a]
        met(at["POSITION"],X.astype(np.float32)); met(at["NORMAL"],N.astype(np.float32)); met(at["TANGENT"],T.astype(np.float32))
        for i in(0,1): met(at["JOINTS_%d"%i],jo[:,4*i:4*i+4].copy()); met(at["WEIGHTS_%d"%i],po[:,4*i:4*i+4].copy())
        if nom=="Wisti": rang=cibles.index("gueule"); cibles[rang:rang]=NOUVELLES
        p["targets"][rang:rang]=[{k:M.forme(len(X)) for k in("POSITION","NORMAL")} for c in NOUVELLES]
        next(m for m in J["meshes"] if m["name"]==nom)["extras"]["targetNames"]=cibles; g=next(m for m in J["meshes"] if m["name"]==nom); g["weights"]=[0.]*len(cibles)
        for c,x in zip(cibles,p["targets"]):
            if c not in F: continue
            dy,b0,b1,P=F[c]; L,_=pose(C,P,noms,q); I=np.linalg.inv(L); dy,b0,b1=m(dy[t.de])/10,uni(m(b0)),uni(m(b1)); bouge=(np.linalg.norm(dy,axis=1)>(2e-4 if nom=="Wisti" else 4e-4))[:,None]; M.ecrit(x["POSITION"],np.where(bouge,np.einsum("vij,vj->vi",I,dy),0)); M.ecrit(x["NORMAL"],np.where(bouge,uni(np.einsum("vij,vj->vi",I,re_.tourne(b0,b1,np.einsum("vij,vj->vi",L,N))))-N,0))
    M.range(sortie); print(os.path.basename(sortie),os.path.getsize(sortie)//2**20,"Mo,",len(J["skins"][0]["joints"]),"os")
def ecrit_gd():      # le réglage des muscles, pour scripts/muscles.gd (en mètres)
    v=lambda x:"Vector3(%s)"%", ".join("%.5g"%(round(float(c),6)+0.) for c in x); l=["class_name MusclesRegles","extends RefCounted","## Écrit par atelier/11_anatomie.py : ne pas modifier à la main. Ce que la simulation a appris à","## chaque os d'appoint : de combien il tourne (radians) et glisse (mètres) encore, pour chaque pli."]
    for n,ch,tab,_ in CHAINES:
        r=mu.REGLAGE[n=="avant"]
        for k,o,e in(("TOURNE",0,1.),("GLISSE",3,.1)): l+=["static var %s_%s := PackedVector3Array("%(k,n.upper()),"\t["]+["\t\t%s,"%v(r[i,o:o+3,f]*e) for i in range(r.shape[0]) for f in range(r.shape[2])]+["\t]",")"]
    open(W+"../scripts/muscles_regles.gd","w").write("\n".join(l)+"\n")
if __name__=="__main__":
    C=Chat()
    if "simule" in sys.argv: simule(C)
    C.V2=C.au_repos(); r=regle(C); ecrit_gd(); monte(C,r,os.environ.get("SORTIE",W+"../modeles/wisti.glb"))
