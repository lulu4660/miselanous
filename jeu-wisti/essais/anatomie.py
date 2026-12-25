"""Contrôle de l'anatomie de Wisti, sur sa vraie peau, d'après les relevés d'anatomie.gd.
python3 essais/anatomie.py relevé.bin …   (IMAGES=fichier.png : dessine les pires instants)
Articulations (degrés que peut un vrai chat), torsion des poignets et du cou, pattes qui se traversent, sol, appuis, équilibre."""
import os,sys,json,importlib,numpy as np; from multiprocessing import Pool
os.environ.setdefault("OPENBLAS_NUM_THREADS","1"); W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W+"../atelier")
re_=importlib.import_module("10_retouches"); M=re_.Modele(os.environ.get("MODELE",W+"../modeles/wisti.glb")); sk=M.J["skins"][0]; OS=M.os
IB=M.lit(sk["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1).astype(float); REPOS=np.linalg.inv(IB)
_p=next(m for m in M.J["meshes"] if m["name"]=="Wisti"); _q=_p["primitives"][0]; _a=_q["attributes"]; V=M.lit(_a["POSITION"]).astype(float); F=M.lit(_q["indices"]).reshape(-1,3).astype(int)
WG=np.concatenate([M.lit(_a["WEIGHTS_%d"%k]) for k in(0,1)],1).astype(float); WG/=np.maximum(WG.sum(1),1e-9)[:,None]; JT=np.concatenate([M.lit(_a["JOINTS_%d"%k]) for k in(0,1)],1).astype(int); D=np.stack([M.lit(t["POSITION"]) for t in _q["targets"]]).astype(float)
import muscles; _v=np.array([OS.index(muscles.TIENT[k.split(".")[0]]+("."+k.split(".")[1] if muscles.TIENT[k.split(".")[0]] not in("dos4","bassin") else "")) if k in muscles.NOMS else i for i,k in enumerate(OS)])      # un os d'appoint compte pour le vrai os dont il fait partie
_t=np.zeros((len(V),len(OS))); np.add.at(_t,(np.arange(len(V))[:,None].repeat(8,1),_v[JT]),WG); MAJ=_t.argmax(1)      # l'os qui tient le plus chaque point
o=OS.index; par={c:i for i,x in enumerate(M.J["nodes"]) for c in x.get("children",[])}
AXES={k:(o(k),o(e)) for k,e in(("dos1","dos2"),("dos2","dos3"),("dos3","dos4"),("dos4","cou1"),("cou1","cou2"),("cou2","tete"))}
for S in"LR": AXES|={k+"."+S:(o(k+"."+S),o(e+"."+S)) for k,e in(("omo","epaule"),("epaule","avantbras"),("avantbras","main"),("main","doigts"),("cuisse","jambe"),("jambe","meta"),("meta","pied"))}
BOUTS={k+"."+S:(o(k+"."+S),d) for S in"LR" for k,d in(("doigts",.030),("pied",.040))}|{"tete":(o("tete"),.075)}      # os sans suite : longueur
def bout(k): i=BOUTS[k][0]; p=V[MAJ==i]; c=REPOS[i][:3,3]; d=p.mean(0)-c; return c+d/np.linalg.norm(d)*BOUTS[k][1]
FIN={k:IB[BOUTS[k][0]]@np.r_[bout(k),1] for k in BOUTS}
def rayon(k):      # l'épaisseur de la peau autour de l'os (moitié la plus fine : l'os et le muscle, sans le gras)
    i,j=AXES[k] if k in AXES else (BOUTS[k][0],None); a=REPOS[i][:3,3]; b=REPOS[j][:3,3] if j is not None else (REPOS[i]@FIN[k])[:3]; p=V[MAJ==i]; u=b-a; t=np.clip((p-a)@u/(u@u),0,1); d=np.linalg.norm(p-a-t[:,None]*u,axis=1)[(t>0)&(t<1)]; return float(np.percentile(d,35)) if len(d) else .012
R={k:rayon(k) for k in[*AXES,*BOUTS]}
LIMITES=dict(coude=(18,172),genou=(22,172),jarret=(25,178),epaule=(35,178),hanche=(18,178),poignet_plie=(0,152),poignet_ouvert=(0,100),poignet_charge=(0,14),dos=(0,42),cou=(0,68),tete=(0,95),torsion=(0,95))
T_,E0=json.load(open(sys.argv[1]+".json")) if len(sys.argv)>1 else {"tete":37},None; NT=T_["tete"]; NOMS=[]
def ang(u,v): return np.degrees(np.arctan2(np.linalg.norm(np.cross(u,v),axis=-1),(u*v).sum(-1)))
def segments(p1,q1,p2,q2):      # distance entre deux segments, pour tous les instants à la fois
    d1,d2,r=q1-p1,q2-p2,p1-p2; a,e,f=(d1*d1).sum(-1),(d2*d2).sum(-1),(d2*r).sum(-1); c,b=(d1*r).sum(-1),(d1*d2).sum(-1); den=a*e-b*b; s=np.clip(np.where(den>1e-12,(b*f-c*e)/np.maximum(den,1e-12),0),0,1); t=(b*s+f)/np.maximum(e,1e-12); s=np.where(t<0,np.clip(-c/np.maximum(a,1e-12),0,1),np.where(t>1,np.clip((b-c)/np.maximum(a,1e-12),0,1),s)); t=np.clip(t,0,1); return np.linalg.norm(p1+d1*s[...,None]-p2-d2*t[...,None],axis=-1)
def lit(f):
    j=json.load(open(f+".json")); X=np.fromfile(f,np.float32).reshape(-1,NT+12*len(OS)).astype(float); B=X[:,NT:].reshape(len(X),-1,4,3); G=np.zeros((len(X),B.shape[1],4,4)); G[:,:,3,3]=1; G[:,:,:3,:]=B.transpose(0,1,3,2); ordre=[j["os"].index(k) for k in OS]; return j,X[:,:NT],G[:,ordre]
RNG=np.random.default_rng(0); PEAU=np.sort(RNG.choice(len(V),5200,replace=False)); MASSE=dict(bassin=.10,dos1=.10,dos2=.11,dos3=.11,dos4=.12,cou1=.03,cou2=.02,tete=.10,cuisse=.05,jambe=.025,meta=.01,pied=.005,omo=.03,epaule=.025,avantbras=.015,main=.004,doigts=.003)
MS=np.array([MASSE.get(k.split(".")[0],0.) for k in OS]); CTR=np.stack([np.r_[V[MAJ==i].mean(0),1] if (MAJ==i).any() else np.r_[REPOS[i][:3,3],1] for i in range(len(OS))]); CTR=np.einsum("bij,bj->bi",IB,CTR)
def peau(g,w,idx): X=V[idx]+np.einsum("t,tvk->vk",w,D[:len(w),idx]); m=g@IB; return np.einsum("vk,vkij,vj->vi",WG[idx],m[JT[idx]][:,:,:3,:],np.c_[X,np.ones(len(X))])
def sol(q):      # le plus bas de la peau, par partie, et l'écart du poids à ses appuis
    g,w,haut,com=q; P=peau(g,w,PEAU); y=P[:,1]-haut; k=MAJ[PEAU]; fam=lambda *n:np.isin(k,[i for i,x in enumerate(OS) if x.split(".")[0] in n]); q=[y[fam(*n)].min() for n in(("doigts","main"),("pied","meta"),("bassin","cuisse","jambe","dos1"),("dos2","dos3","dos4","omo","epaule"),("tete","cou1","cou2"))]+[y[np.isin(k,[i for i,x in enumerate(OS) if x.startswith("queue")])].min()]
    A=P[(y<.012)&~np.isin(k,[i for i,x in enumerate(OS) if x.startswith("queue")])][:,[0,2]]; e=9.
    if len(A)>2:
        t=np.linspace(0,2*np.pi,72,endpoint=False); n=np.stack([np.cos(t),np.sin(t)],1); e=float((n@com[[0,2]]-(A@n.T).max(0)).max())
    return q+[e]
def bouge(p,t,d=.13):      # la patte vient de se poser, ou va se lever : elle ne porte rien
    r=np.zeros(len(p),bool)
    for s in(-d,d): i=np.clip(np.searchsorted(t,t+s),0,len(t)-1); r|=(np.linalg.norm(p[i]-p,axis=1)>.006)&(np.abs(t[i]-t)<2*d)
    return r
def mesure(f):
    j,H,G=lit(f); P=G[...,:3,3]; r={}; dirs={}
    seg={k:(P[:,a],P[:,b]) for k,(a,b) in AXES.items()}|{k:(P[:,BOUTS[k][0]],np.einsum("nij,j->ni",G[:,BOUTS[k][0]],FIN[k])[:,:3]) for k in BOUTS}; d=lambda k:seg[k][1]-seg[k][0]
    for S in"LR":
        n=lambda k:k+"."+S; r["coude "+S]=180-ang(d(n("epaule")),d(n("avantbras"))); r["genou "+S]=180-ang(d(n("cuisse")),d(n("jambe"))); r["jarret "+S]=180-ang(d(n("jambe")),d(n("meta"))); r["epaule "+S]=180-ang(d(n("omo")),d(n("epaule"))); r["hanche "+S]=ang(-d("dos1")*0+(G[:,o("bassin"),:3,:3]@np.linalg.inv(REPOS[o("bassin")][:3,:3])@np.array([0,0,1.])),d(n("cuisse")))
        h=np.cross(d(n("epaule")),d(n("avantbras"))); h/=np.maximum(np.linalg.norm(h,axis=1),1e-9)[:,None]; a=d(n("avantbras")); m=d(n("main")); s=np.sign((np.cross(a,m)*h).sum(1)); pli=ang(a,m); r["poignet_plie "+S]=np.where(s<0,pli,0); r["poignet_ouvert "+S]=np.where(s>0,pli,0); porte=~bouge(seg[n("doigts")][1],H[:,0])&(H[:,17+"LR".index(S)]<.1)&(seg[n("doigts")][1][:,1]<H[:,8]-H[:,10]+.022)&(d(n("avantbras"))[:,1]<-.05); r["poignet_charge "+S]=np.where((s<0)&porte,pli,0)      # posée et chargée, la patte ne se casse jamais vers l'arrière
        rot=np.einsum("nij,jk->nik",G[:,o(n("avantbras")),:3,:3],np.linalg.inv(REPOS[o(n("avantbras"))][:3,:3])); rm=np.einsum("nij,jk->nik",G[:,o(n("main")),:3,:3],np.linalg.inv(REPOS[o(n("main"))][:3,:3])); q=np.einsum("nji,njk->nik",rot,rm); ax=REPOS[o(n("main"))][:3,3]-REPOS[o(n("avantbras"))][:3,3]; ax=ax/np.linalg.norm(ax); v=np.stack([q[:,2,1]-q[:,1,2],q[:,0,2]-q[:,2,0],q[:,1,0]-q[:,0,1]],1); w=2*np.arctan2(v@ax,1+np.trace(q,axis1=1,axis2=2)); r["torsion "+S]=np.degrees(np.abs((w+np.pi)%(2*np.pi)-np.pi))
    tour=lambda k:np.einsum("nij,jk->nik",G[:,o(k),:3,:3],np.linalg.inv(REPOS[o(k)][:3,:3])); rel=lambda a,b:np.degrees(np.arccos(np.clip((np.einsum("nij,nij->n",tour(a),tour(b))-1)/2,-1,1)))
    for a,b in(("bassin","dos1"),("dos1","dos2"),("dos2","dos3"),("dos3","dos4")): r["dos "+b]=rel(a,b)
    r["cou cou1"]=rel("dos4","cou1"); r["cou cou2"]=rel("cou1","cou2"); r["tete"]=rel("cou2","tete")
    mal={}
    for k,x in r.items():
        lo,hi=LIMITES[k.split()[0]]; mal[k]=np.maximum(lo-x,x-hi)/6.      # 1 = six degrés de trop
    av=lambda S:[k+"."+S for k in("avantbras","main","doigts")]; ar=lambda S:[k+"."+S for k in("jambe","meta","pied")]; croise=lambda A,B:[(a,b) for a in A for b in B]
    paires={"pattes avant l'une dans l'autre":croise(av("L"),av("R")),"pattes arrière l'une dans l'autre":croise(ar("L"),ar("R"))+croise(["cuisse.L"],["meta.R","pied.R"])+croise(["cuisse.R"],["meta.L","pied.L"]),"avant dans arrière":croise(av("L")+av("R"),ar("L")+ar("R")),"patte avant dans la tête":croise(av("L")+av("R"),["tete"]),"patte arrière dans la tête":croise(ar("L")+ar("R"),["tete"]),"patte avant dans le corps":croise(av("L")+av("R"),["dos1","dos2","dos3","dos4","cou1"]),"pied dans le corps":croise(["meta.L","pied.L","meta.R","pied.R"],["dos1","dos2","dos3","dos4","cou1"]),"tête dans le corps":croise(["tete"],["dos1","dos2","dos3"])}
    for k,L in paires.items(): mal[k]=np.max([(R[a]+R[b])-segments(*seg[a],*seg[b]) for a,b in L],0)/.010      # 1 = un centimètre l'une dans l'autre
    com=np.einsum("b,nbij,bj->ni",MS/MS.sum(),G,CTR)[:,:3]; haut=H[:,8]-H[:,10]; formes=H[:,21:37]; pose=(H[:,5]<=0)&(H[:,7]<.5)
    S=np.array([sol((G[i],formes[i],haut[i],com[i])) for i in range(len(H))]); nom=[j["noms"][int(i)] for i in H[:,2]]; bas=S[:,:5].min(1)
    for c,k in enumerate(("doigts","pieds","fesses","poitrine","tête","queue")): mal["sous le sol : "+k]=np.where(pose,-S[:,c]-.004,0)/.008
    assise=np.array([n in("assis","toilette","patte","soin","couche","pain","rond","ventre","allonge","etale","pacha") for n in nom])&(H[:,4]>=1); mal["fesses en l'air"]=np.where(pose&assise,S[:,2]-.006,0)/.012
    mal["flotte"]=np.where(pose,bas-.004,0)/.008; mal["déséquilibre"]=np.where(pose&(H[:,6]<.03)&(S[:,6]<5),S[:,6]-.012,0)/.015
    r["S"]=S; return f,j,H,G,r,mal
def dessine(g,w,cap=0.,taille=230,cote=(1.,.18,.55),cadre=.60,teinte=True):      # un petit croquis ombré, sans le jeu
    from PIL import Image,ImageDraw
    X=peau(g,w,np.arange(len(V))); a=np.array(cote,float); a/=np.linalg.norm(a); dr=np.cross([0,1,0],a); dr/=np.linalg.norm(dr); hau=np.cross(a,dr); c=(X.min(0)+X.max(0))/2; Q=X-c; u,v,z=Q@dr,Q@hau,Q@a; n=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]; vu=np.where(n@a>0)[0]; vu=vu[np.argsort(z[F[vu]].mean(1))]; lum=np.clip(.30+.45*(n@(a*.5+np.array([0,.8,0])+dr*.3)).clip(0),0,1); s=taille/cadre; px=np.stack([taille/2+u*s,taille/2-v*s],1); I=Image.new("RGB",(taille,taille),(168,174,180)); d=ImageDraw.Draw(I); ys=taille/2+(c@hau)*s
    partie=np.array([(.9,.9,.9) if not teinte else (1,.8,.6) if x.endswith(".L") else (.7,.85,1) if x.endswith(".R") else (.9,.9,.9) for x in OS])[MAJ[F[:,0]]]
    for i in vu: d.polygon([tuple(px[k]) for k in F[i]],fill=tuple(int(255*lum[i]*x) for x in partie[i]))
    return I
if __name__=="__main__":
    with Pool(min(4,len(sys.argv)-1)) as p: L=p.map(mesure,sys.argv[1:],chunksize=1)
    pire={}
    for k in L[0][5]:
        for q,(f,j,H,G,r,mal) in enumerate(L):
            for i in np.where(mal[k]>1)[0]:
                cle=(k.split(" ")[0] if k.split(" ")[0] in LIMITES else k,j["noms"][int(H[i,3])] if ">" in j["noms"][int(H[i,3])] else j["noms"][int(H[i,2])]); x=pire.setdefault(cle,[0,0,None,0]); x[3]+=1
                if mal[k][i]>x[0]: x[:3]=[mal[k][i],r[k][i] if k in r else mal[k][i],(q,i)]
    if os.environ.get("TABLE"):      # chaque posture installée : la peau la plus basse, partie par partie (mm), et l'écart du poids à ses appuis
        print("%-9s"%"posture"," ".join("%8s"%x for x in("doigts","pieds","fesses","poitrine","tête","queue","poids","coude","genou","jarret")))
        for n_ in sorted({j["noms"][int(i)] for _,j,H,*_ in L for i in H[:,2]}):
            Z=[np.r_[S_*1000,r["coude L"][i],r["genou L"][i],r["jarret L"][i]] for f,j,H,G,r,mal in L for i,S_ in enumerate(r["S"]) if j["noms"][int(H[i,2])]==n_ and H[i,4]>=1 and H[i,5]<=0 and H[i,7]<.5]
            if Z: print("%-9s"%n_," ".join("%8.0f"%x for x in np.median(Z,0)))
    if os.environ.get("POSTURES"):      # un croquis de chaque posture installée, sous quatre angles
        from PIL import Image,ImageDraw
        noms_=sorted({j["noms"][int(i)] for _,j,H,*_ in L for i in H[:,2]}); t=230; n=3; C=Image.new("RGB",(n*4*t,-(-len(noms_)//n)*(t+14)),"white"); d=ImageDraw.Draw(C)
        for c,n_ in enumerate(noms_):
            q=[(f,j,H,G,i) for f,j,H,G,r,mal in L for i in np.where((H[:,4]>=1)&(H[:,5]<=0))[0] if j["noms"][int(H[i,2])]==n_]
            if not q: continue
            f,j,H,G,i=q[len(q)//2]; g=G[i]; d.text((c%n*4*t+2,c//n*(t+14)+1),n_,fill=0)
            for e,cote in enumerate(((1.,.10,.0),(.0,.12,1.),(.7,.35,.75),(-.6,.3,-.8))): C.paste(dessine(g,H[i,21:37],taille=t,cote=cote,cadre=.62,teinte=False),((c%n*4+e)*t,c//n*(t+14)+14))
        C.save(os.environ["POSTURES"]); print(C.size)
    n=sum(len(x[2]) for x in L); print(n,"instants,",len(pire),"soucis"); T=sorted(pire.items(),key=lambda x:-x[1][0])
    for (k,o_),(m,v,(q,i),nb) in T[:int(os.environ.get("LIGNES",60))]: print("%5.1f  %-34s %-20s %7.1f  %4d fois  %s %.2f s progrès %.2f"%(m,k,o_,v,nb,os.path.basename(L[q][0]),L[q][2][i,0],L[q][2][i,4]))
    if os.environ.get("IMAGES"):
        from PIL import Image,ImageDraw
        vus=[]; [vus.append((k,o_,x[2])) for (k,o_),x in T if not any(a==x[2] for *_,a in vus)]; vus=vus[:int(os.environ.get("NB",24))]; n=6; t=230; C=Image.new("RGB",(n*2*t,-(-len(vus)//n)*(t+16)),"white"); d=ImageDraw.Draw(C)
        for c,(k,o_,(q,i)) in enumerate(vus):
            for e,cote in enumerate(((1.,.18,.35),(.15,.18,1.))): C.paste(dessine(L[q][3][i],L[q][2][i,21:37],taille=t,cote=cote),((c%n*2+e)*t,c//n*(t+16)+16))
            d.text((c%n*2*t+2,c//n*(t+16)+3),"%s | %s"%(k,o_),fill=0)
        C.save(os.environ["IMAGES"]); print(C.size)
