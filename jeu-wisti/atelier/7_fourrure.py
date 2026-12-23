# Les poils du contour : des mèches fines couchées dans le sens du poil (textures/meches.png). La peau (pelage.png et la photo) porte le détail,
# les mèches n'apparaissent que là où le corps tourne : elles adoucissent sa silhouette sans cacher son vrai poil.
# Trois maillages Poils1, Poils2, Poils3 : un téléphone lent peut en cacher un ou deux.
import os,sys,struct,json,numpy as np; from scipy.spatial import cKDTree; from surface import Surface,nrm
from ossature import QUEUE
# la queue de Wisti est épaisse, presque jusqu'au bout (sur ses photos : un tiers de la largeur des hanches)
AXE=np.array([(0,z,-y) for y,z in QUEUE])*.1; GROS=float(os.environ.get("QUEUE",1.))
def sur_axe(p):      # où l'on est le long de la queue (0 à la base, 7 au bout) et le point de l'axe le plus proche
    a,d=AXE[:-1],np.diff(AXE,axis=0); t=((p[:,None]-a)*d).sum(2)/(d*d).sum(1); t=np.clip(t,0,[1]*6+[1.6]); q=a+d*t[...,None]; k=np.linalg.norm(p[:,None]-q,axis=2).argmin(1); i=np.arange(len(p)); return k+t[i,k],q[i,k]
def part_queue(s): n=[s.J["nodes"][i]["name"].startswith("queue") for i in s.J["skins"][0]["joints"]]; return (np.array(n,float)[s.A["JOINTS_0"].astype(int)]*s.A["WEIGHTS_0"]).sum(1)/np.maximum(s.A["WEIGHTS_0"].sum(1),1e-9)
def queue_epaisse(s):
    V=s.V0.copy(); pq=part_queue(s); i=np.nonzero(pq>.05)[0]; u,q=sur_axe(V[i]); f=np.interp(u,[.3,.9,1.6,3,4,5,6,6.6,7.2],[0,.09,.22,.31,.35,.39,.46,.56,.50])*GROS*np.clip((pq[i]-.05)/.6,0,1); V[i]+=(V[i]-q)*f[:,None]; return V
W=os.path.dirname(os.path.abspath(__file__))+"/"; S=Surface(W+"out/sans_poils.glb",bouge=queue_epaisse); rng=np.random.default_rng(5); COL=7   # 7 dessins de mèche, 8e case = poil seul
c=S.cf; tete=(c[:,2]>.30)&(c[:,1]>.30); L_=S.face(S.Lg); nue=S.face(S.Nue); k2=S.face(S.K)[:,0]; oreille=tete&(c[:,1]>.432)&(np.abs(c[:,0])>.034); dessous=S.fn[:,1]<-.55
os_=[S.J["nodes"][i]["name"] for i in S.J["skins"][0]["joints"]]; lv=np.array([1. if "paup" in o else 0. for o in os_]); f0_=np.load(W+"out/formes.npz"); d0_,i0_=cKDTree(np.stack([f0_["V"][:,0],f0_["V"][:,2],-f0_["V"][:,1]],1)*.1).query(S.V0); sur_=d0_<2e-5; NOS=f0_["poids"].shape[1]
# huit os par point au lieu de quatre (attaches.py) ; les paupières gardent le leur
_j=np.zeros((len(S.V),NOS),np.uint8); _w=np.zeros((len(S.V),NOS),np.float32); _j[:,:4]=S.A["JOINTS_0"]; _w[:,:4]=S.A["WEIGHTS_0"]; _j[sur_]=np.array([os_.index(str(k)) for k in f0_["os"]])[f0_["attache"]][i0_[sur_]]; _w[sur_]=f0_["poids"][i0_[sur_]]; _j[_w<=0]=0; S.A["JOINTS_0"],S.A["WEIGHTS_0"]=_j,_w/np.maximum(_w.sum(1),1e-9)[:,None]
paup=((lv[S.A["JOINTS_0"].astype(int)]*S.A["WEIGHTS_0"]).sum(1))[S.F].max(1)>.3
# aucun poil à cheval entre les deux lèvres, ni dans la bouche : ils feraient des fils quand elle s'ouvre
import bouche; wm_,po_=bouche.machoire(f0_["V"].astype(float),f0_["T"]); wm_=np.where(d0_<2e-5,wm_[i0_],0.)[S.F]; levres=(np.ptp(wm_,axis=1)>.12)|((d0_<2e-5)&po_[i0_])[S.F].any(1); S.ar=np.where(levres,0.,S.ar); print("entre les lèvres :",int(levres.sum()),"triangles sans poil")
long_=np.where(oreille,np.minimum(L_,.0060),np.maximum(L_,.0026)); long_=np.where(tete&~oreille,long_*1.18,long_); large=np.where(tete,np.interp(long_,[.003,.012],[.00050,.00085]),np.interp(long_,[.005,.016],[.00092,.00153]))
long_=np.where(dessous&~tete,np.minimum(long_*.80,.0100),long_)      # le ventre reste net
poche=dessous&~tete&(c[:,1]<.24)&(c[:,2]<.03)&(c[:,2]>-.16)&(np.abs(c[:,0])<.07); long_=np.where(poche,.0145,long_)      # sauf la poche devant les cuisses, qui fait des mèches
# pelage bien fourni : plus long et plus gonflé sur le corps, à peine sur le visage pour garder ses traits
EP=float(os.environ.get("EPAIS",1.7)); corps=S.face(np.where((S.V[:,2]>.30)&(S.V[:,1]>.30),0.,1.)[:,None])[:,0]; long_=long_*np.where(oreille,1.,1+EP*(.08+.20*corps))
# visage plus poilu : joues, menton, haut du crâne et pied des oreilles ; rien autour des yeux ni sur le museau, ce sont eux qui le font reconnaître
VP=float(os.environ.get("VISAGE",1.)); doux=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); loin=lambda q:np.linalg.norm((c-q)*[1,1,1],axis=1)
poilu=VP*tete*~oreille*doux(np.minimum(loin([.024,.3946,.372]),loin([-.024,.3946,.372])),.015,.034)*doux(loin([0,.362,.400]),.024,.044); poilu=poilu*(1-.90*doux(c[:,1],.400,.420)*doux(np.abs(c[:,0]),.022,.032)); crane=doux(c[:,1],.425,.440); court_=long_.copy(); long_=long_*(1+.90*poilu*(1-.60*crane)); large=large*(1-.38*poilu)      # fines et couchées, sinon il est ébouriffé
# le bout de la queue : un pinceau de poils qui prolonge l'axe, pas un bouchon
qz=[i for i,o in enumerate(os_) if o.startswith("queue")]; pq=np.zeros(len(S.V)); [np.add.at(pq,np.arange(len(S.V)),np.where(S.A["JOINTS_0"][:,j]==max(qz,key=lambda i:os_[i]),S.A["WEIGHTS_0"][:,j],0)) for j in range(NOS)]
Vq=S.V[pq>.5]; bq=S.V[pq>.05].mean(0); boutq=Vq[np.argmax(np.linalg.norm(Vq-bq,axis=1))]; rq=np.linalg.norm(Vq-boutq,axis=1); arr=Vq[(rq>.014)&(rq<.026)].mean(0); axeq=nrm((boutq-arr)[None])[0]; boutq=arr+axeq*((boutq-arr)@axeq); print("bout de queue",boutq.round(3),axeq.round(2))
def pinceau(p): h=(p-boutq)@axeq; r=np.linalg.norm(p-boutq-h[:,None]*axeq,axis=1); return np.clip((h+.022)/.018,0,1)*(r<.02)*(h>-.03)
fq=pinceau(c); long_=long_*(1-.30*fq)
# poils de la queue : plus longs, plus relevés, plus serrés
uq=sur_axe(c)[0]; touffu=S.face(part_queue(S)[:,None])[:,0]*np.interp(uq,[.4,1.6],[0,1])*GROS; print("poils de la queue",np.median(long_[touffu>.9]).round(4)); long_=long_*(1-.14*touffu)
fo_=np.load(W+"out/formes.npz"); aire=lambda X:np.linalg.norm(np.cross(X[fo_["T"][:,1]]-X[fo_["T"][:,0]],X[fo_["T"][:,2]]-X[fo_["T"][:,0]]),axis=1); r0=aire(fo_["V"]); et=np.max([aire(y)/np.maximum(r0,1e-7) for y in fo_["Y"]],0); m_=fo_["V"][fo_["T"]].mean(1); m_=np.stack([m_[:,0],m_[:,2],-m_[:,1]],1)*.1
etire=np.clip(np.median(et[cKDTree(m_).query(c,8)[1]],1),1,2.4)**.9; etire[tete]=1      # plus serrées là où la peau s'étire dans une posture (cuisse assise, dos rond)
def nappe(nb,couv):      # nb mèches réparties pour couvrir partout pareil
    d=S.ar*couv*etire/(long_*large)*(nue<.35)*~paup*np.where(dessous&~tete,.70,1.)*(1+1.2*fq); t,p=S.tire(nb,d); return t,p
couv=np.where(tete,np.where(oreille,.9,1.35),1.)*(1+1.5*poilu)*(1+4.2*touffu); D_=[]
NB=int(os.environ.get("MECHES",25500)); t,p=nappe(NB,couv); w=S.bary(t,p); te=tete[t]; L=long_[t]*rng.uniform(.80,1.25,NB); la=large[t]*np.where(te,.85,.44)*rng.uniform(.8,1.25,NB)
# grandes mèches : les poils voisins penchent ensemble et leurs pointes se rejoignent
def groupes(n):
    tg,pg=S.tire(n,S.ar*np.where(tete,4.,1.)); return cKDTree(pg),pg,rng.random(n),rng.normal(0,1,n)
A1,P1,g1,a1=groupes(16000); A2,P2,g2,a2=groupes(120000)
def biais(p): i,j=A1.query(p,workers=-1)[1],A2.query(p,workers=-1)[1]; return i,.55*g1[i]+.45*g2[j],a1[i]*.09+a2[j]*.06
i1,ton,bi=biais(p); leve=np.where(te,rng.uniform(.12,.28,NB),rng.uniform(.08+.06*EP,.20+.10*EP,NB))+.05*(g1[i1]-.5); leve[oreille[t]]*=.35; leve=leve*(1+(-.10-.30*crane[t])*poilu[t])*(1+.32*touffu[t]); L=np.where(oreille[t],L*.6,L)
nbs=7500; ts,ps=S.tire(nbs,S.ar*np.where(tete,np.where(oreille,1.2,7.),1.)*(nue<.35)*~paup); Ls=np.where(tete[ts],court_[ts],long_[ts])*np.where(tete[ts],rng.uniform(.70,1.15,nbs),rng.uniform(1.0,1.4,nbs)); ls=np.where(tete[ts],.00016,.00022); is_,tos,bis=biais(ps); les=rng.uniform(.22,.55,nbs); les[oreille[ts]]*=.30      # poils de garde, seuls, plus relevés
C=S.C; bord=np.abs(c[:,0]); tt,pt=S.tire(2400,S.ar*(S.face(C[:,1:2])[:,0]>.25)*np.exp(-((bord-(.0455+(c[:,1]-.44)*.45))/.0075)**2)*(c[:,1]<.468)+1e-15); nt=len(tt)      # touffe claire dans l'oreille
ment=np.exp(-((c[:,0]/.024)**2+((c[:,1]-.322)/.013)**2))*(c[:,2]>.350); tm,pm=S.tire(1000,S.ar*ment*(nue<.35)+1e-15); nm=len(tm)      # menton duveteux
NJ=int(S.A["JOINTS_0"].max())+1
def bloc(t,p,L,la,leve,ton,bi,blanc,seg,col,i=None,tire=0.):
    n=len(t); tr=S.trace(t,p,L,seg,bi+rng.normal(0,.07,n)); pts=[]; fz=pinceau(p); ray=p-boutq; ray=ray-(ray@axeq)[:,None]*axeq; nz=nrm(ray+np.array([0,.0012,0]))
    for k,(ti,pi,di,ni) in enumerate(tr):
        x=k/seg; q=pi+ni*(L*(leve*x*(1.30-.62*x)+.012))[:,None]
        if i is not None: v=P1[i]-p; d0,n0=tr[0][2],tr[0][3]; v=v-d0*(v*d0).sum(1)[:,None]-n0*(v*n0).sum(1)[:,None]; q=q+v*(tire*x**1.6)
        if fz.any(): q=np.where(fz[:,None]>0,q*(1-fz[:,None])+fz[:,None]*(p+L[:,None]*x*axeq-ray*(.55*x*x)),q)
        pts.append(q)
    w0=S.bary(t,p); u0=S.itp(S.U,t,w0); occ=S.itp(S.C[:,0],t,w0); P=[];N=[];T=[];U=[];U2=[];K=[]; saut=np.zeros(n,bool); us=[]
    for ti,pi,_,_ in tr: u=S.itp(S.U,ti,S.bary(ti,pi)); us.append(u)
    for a,b in zip(us[:-1],us[1:]): saut|=np.linalg.norm(b-a,axis=1)>12*L/seg      # la mèche change d'îlot de texture : elle garde la couleur de sa racine
    seul=col>=COL; sf=S.itp(S.C[:,2],t,w0); sf=np.clip((sf-.45)/.20,0,1); sf=sf*sf*(3-2*sf); vert=np.where(blanc>.02,.45*np.minimum(blanc,1),np.where(sf>0,.55+.45*sf,0))      # même souffle que la peau
    for k in range(seg+1):
        dv=nrm(pts[min(k+1,seg)]-pts[max(k-1,0)]); u=np.where(saut[:,None],u0,us[k])
        lat=nrm(np.cross(dv,tr[k][3])); ul=S.itp(S.U,tr[k][0],S.bary(tr[k][0],tr[k][1]+lat*la[:,None]*.5))-us[k]; ul*=np.minimum(1,(la*6)/np.maximum(np.linalg.norm(ul,axis=1),1e-9))[:,None]*(~saut)[:,None]
        for e in(0.,1.):
            P.append(pts[k]); N.append(nrm(tr[k][3]*(1-.75*fz[:,None])+nz*.75*fz[:,None])); T.append(np.c_[dv,np.where(seul,-1.,1.)]); U.append(np.stack([(col+.02+.96*e),np.full(n,k/seg)],1)); U2.append(u+(2*e-1)*ul); K.append(np.stack([ton,vert,la/.003,occ],1))
    m=2*(seg+1); f=np.array([q for k in range(seg) for q in((2*k,2*k+1,2*k+2),(2*k+1,2*k+3,2*k+2))]); I=(np.arange(n)[:,None,None]*m+f[None]).reshape(n,-1)
    r=lambda X:np.stack(X,1).reshape(n*m,-1)
    # chaque point de la mèche suit la peau juste sous lui : quand il s'assoit, le poil se plie avec le poitrail
    js,ws,ft,fb=[],[],[],[]
    for ti,pi,_,_ in tr:
        wt=np.clip(S.bary(ti,pi),0,1); J=S.A["JOINTS_0"][S.F[ti]].reshape(n,3*NOS); wj=(S.A["WEIGHTS_0"][S.F[ti]]*wt[:,:,None]).reshape(n,3*NOS); M=np.zeros((n,NJ),np.float32); np.add.at(M,(np.repeat(np.arange(n),3*NOS),J.ravel()),wj.ravel()); o=np.argsort(-M,1)[:,:NOS]; w4=np.take_along_axis(M,o,1); w4/=w4.sum(1)[:,None]; js+=[o.astype(np.uint8)]*2; ws+=[w4]*2; ft+=[ti]*2; fb+=[wt]*2
    return dict(P=r(P),N=r(N),T=r(T),U=r(U),U2=r(U2),K=r(K),J=np.stack(js,1).reshape(n*m,NOS),W=r(ws),FT=np.stack(ft,1).reshape(n*m),FB=r(fb),I=I,n=n,m=m)
z=lambda n:np.zeros(n); B=[]; court=L<.0075; ic=rng.integers(0,COL,NB).astype(float); tire=np.where(te,.08,.20)
def pris(m,seg,q): i=np.nonzero(m)[0]; return [(bloc(t[i],p[i],L[i],la[i],leve[i],ton[i],bi[i],z(len(i)),seg,ic[i],i1[i],tire[i][:,None]),q)]
rang=rng.random(NB); niv=np.where(rang<.45,0,np.where(rang<.75,1,2))
rond=poilu[t]>.25      # les poils du visage, vus de près, ont une vraie courbe
for q in range(3): B+=pris(court&~rond&(niv==q),2,q)+pris(~court&~rond&(niv==q),2,q)+pris(rond&(niv==q),4,q)
bl=(rng.random(nbs)<.004)*tete[ts]*rng.uniform(.2,.5,nbs); les=np.where(tete[ts],les*.45,les)      # couchés comme les autres, et courbes : jamais en crochet
for m_,sg in((tete[ts],4),(~tete[ts],2)): i=np.nonzero(m_)[0]; B.append((bloc(ts[i],ps[i],Ls[i],ls[i],les[i],tos[i],bis[i],bl[i],sg,np.full(len(i),float(COL))),0))
B.append((bloc(tt,pt,rng.uniform(.008,.021,nt),np.full(nt,.00020),rng.uniform(.10,.35,nt),rng.random(nt),rng.normal(0,.12,nt),rng.uniform(.10,.50,nt)**1.6,2,np.full(nt,float(COL))),0))
B.append((bloc(tm,pm,rng.uniform(.006,.011,nm),np.full(nm,.00017),rng.uniform(.30,.60,nm),rng.random(nm),rng.normal(0,.15,nm),rng.uniform(0,.2,nm),2,np.full(nm,float(COL))),0))
# ---------- formes : dans chaque grande posture, la peau et les poils rejoignent la chair idéale (6b_chair.py)
fo=np.load(W+"out/formes.npz"); FORMES=[str(x) for x in fo["noms"]]+["gueule"]; gl=lambda X:np.stack([X[...,0],X[...,2],-X[...,1]],-1)      # Blender -> Godot
tr_=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); fV=gl(fo["V"])*.1; dq,iq=cKDTree(fV).query(S.V0); libre=dq<2e-5; ios=[os_.index(str(k)) for k in fo["os"]]
def moy_(X): i=np.unique(np.round(S.V*1e5).astype(int),axis=0,return_inverse=True)[1].ravel(); o=np.zeros((i.max()+1,3)); np.add.at(o,i,X); return nrm(o)[i]      # points dédoublés par les UV : même valeur
def pose(k):
    if FORMES[k]=="gueule": return np.tile(np.eye(3),(len(os_),1,1)),np.zeros((len(os_),3))
    R=np.tile(np.eye(3),(len(os_),1,1)); t=np.zeros((len(os_),3)); R[ios]=tr_@fo["R"][k]@tr_.T; t[ios]=gl(fo["t"][k])*.1; h=os_.index("tete")
    for i,x in enumerate(os_):
        if x.startswith(("oeil","paup")): R[i],t[i]=R[h],t[h]
    return R,t
def melange(R,t,J,Wj): Wj=Wj/np.maximum(Wj.sum(1),1e-9)[:,None]; return np.einsum("nk,nkij->nij",Wj,R[J]),np.einsum("nk,nki->ni",Wj,t[J])
def au_repos(M,t,V,X):      # le déplacement, avant l'armature, qui amène V en X après elle
    d=X-np.einsum("nij,nj->ni",M,V)-t; A=np.einsum("nki,nkj->nij",M,M)+.03*np.eye(3); e=np.linalg.solve(A,np.einsum("nki,nk->ni",M,d)[...,None])[...,0]; l=np.linalg.norm(e,axis=1)[:,None]; return V+e*np.minimum(1,.100/np.maximum(l,1e-6))      # jamais plus de 10 cm : l'épaule d'une patte levée ne doit pas exploser
def dir_repos(M,X): A=np.einsum("nki,nkj->nij",M,M)+.03*np.eye(3); return nrm(np.linalg.solve(A,np.einsum("nki,nk->ni",M,X)[...,None])[...,0])
def repere(N,D): D=nrm(D-N*(D*N).sum(1)[:,None]); return np.stack([N,D,np.cross(N,D)],2)
import bouche; Y_=list(fo["Y"])+[bouche.ouvre(fo["V"].astype(float),bouche.machoire(fo["V"].astype(float),fo["T"])[0])]      # la gueule ouverte
Sj,Sw=S.A["JOINTS_0"].astype(int),S.A["WEIGHTS_0"].astype(float); Sw=Sw/np.maximum(Sw.sum(1),1e-9)[:,None]; peau=[]
for k in range(len(FORMES)):
    R,t=pose(k); M,tt=melange(R,t,Sj,Sw); X=np.einsum("nij,nj->ni",M,S.V)+tt; X[libre]=gl(Y_[k])[iq[libre]]*.1+np.einsum("nij,nj->ni",M,S.V-S.V0)[libre]; f=np.cross(X[S.F[:,1]]-X[S.F[:,0]],X[S.F[:,2]]-X[S.F[:,0]]); N=np.zeros_like(X); [np.add.at(N,S.F[:,i],f) for i in range(3)]; N=moy_(N)
    G=np.einsum("ni,nj->nij",X[S.F[:,1]]-X[S.F[:,0]],S.g1)+np.einsum("ni,nj->nij",X[S.F[:,2]]-X[S.F[:,0]],S.g2); D=np.zeros_like(X); [np.add.at(D,S.F[:,i],np.einsum("nij,nj->ni",G,S.Fl[S.F[:,i]])*S.ar[:,None]) for i in range(3)]; D=moy_(D)      # sens du poil entraîné par la peau
    lid=~libre; N[lid]=nrm(np.einsum("nij,nj->ni",M[lid],S.Nm[lid])); D[lid]=nrm(np.einsum("nij,nj->ni",M[lid],S.Fl[lid])); Fr=repere(N,D); peau.append((R,t,X,Fr)); print(FORMES[k],"peau déplacée de",(np.linalg.norm(X-np.einsum("nij,nj->ni",M,S.V)-tt,axis=1)*1e3).mean().round(2),"mm")
F0=repere(S.Nm,S.Fl)
def formes_peau(k): R,t,X,Fr=peau[k]; M,tt=melange(R,t,Sj,Sw); return au_repos(M,tt,S.V,X),dir_repos(M,Fr[:,:,0]),dir_repos(M,Fr[:,:,1])
def formes_poils(k,P,N,T,J,Wj,ft,fb):
    R,t,X,Fr=peau[k]; tri=S.F[ft]; b=fb/fb.sum(1)[:,None]; pied0=np.einsum("nk,nki->ni",b,S.V[tri]); pied=np.einsum("nk,nki->ni",b,X[tri]); a=np.einsum("nk,nkij->nij",b,F0[tri]); c=np.einsum("nk,nkij->nij",b,Fr[tri]); a=repere(nrm(a[:,:,0]),a[:,:,1]); c=repere(nrm(c[:,:,0]),c[:,:,1]); Q=c@a.transpose(0,2,1)
    M,tt=melange(R,t,J.astype(int),Wj); return au_repos(M,tt,P,pied+np.einsum("nij,nj->ni",Q,P-pied0)),dir_repos(M,np.einsum("nij,nj->ni",Q,N)),dir_repos(M,np.einsum("nij,nj->ni",Q,T[:,:3]))
# ---------- ajout au GLB
J=S.J; blob=bytearray(S.D[:J["buffers"][0]["byteLength"]]); _a=J["accessors"][J["meshes"][S.mi]["primitives"][0]["attributes"]["POSITION"]]; _v=J["bufferViews"][_a["bufferView"]]; _o=_v.get("byteOffset",0)+_a.get("byteOffset",0); _b=S.V.astype("<f4").tobytes(); assert _a["componentType"]==5126 and _v.get("byteStride",12)==12; blob[_o:_o+len(_b)]=_b; _a["min"]=S.V.min(0).tolist(); _a["max"]=S.V.max(0).tolist(); ref=[i for i,q in enumerate(J["nodes"]) if q.get("mesh")==S.mi][0]; total=0; nv=0
u16=lambda X:(np.clip(X,0,1)*65535+.5).astype("<u2")      # deux fois plus léger, sans perte visible
def add(X,ty,ct,tgt):
    while len(blob)%4: blob.append(0)
    J["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":X.nbytes,"target":tgt}); blob.extend(X.tobytes()); a={"bufferView":len(J["bufferViews"])-1,"componentType":ct,"count":len(X),"type":ty}
    if ct==5123: a["normalized"]=True
    if ty=="VEC3" and tgt==34962: a["min"]=X.min(0).tolist();a["max"]=X.max(0).tolist()
    J["accessors"].append(a); return len(J["accessors"])-1
def attache(J_,W_): return {k_+str(i):v for i in range(NOS//4) for k_,v in(("JOINTS_",add(np.ascontiguousarray(J_[:,4*i:4*i+4]).astype(np.uint8),"VEC4",5121,34962)),("WEIGHTS_",add(u16(W_[:,4*i:4*i+4]),"VEC4",5123,34962)))}
def creux(X,vit):      # accesseur « creux » : on n'écrit que les points qui bougent
    i=np.nonzero(vit)[0].astype("<u4"); v=[]; q=X[i].astype("<f4")
    for Y in(i,q):
        while len(blob)%4: blob.append(0)
        J["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":Y.nbytes}); blob.extend(Y.tobytes()); v.append(len(J["bufferViews"])-1)
    J["accessors"].append({"componentType":5126,"count":len(X),"type":"VEC3","min":X.min(0).tolist(),"max":X.max(0).tolist(),"sparse":{"count":len(i),"indices":{"bufferView":v[0],"componentType":5125},"values":{"bufferView":v[1]}}}); return len(J["accessors"])-1
def cibles(P,N,T,f):
    L=[]
    for k in range(len(FORMES)):
        p,n,t=f(k); p,n,t=[(a-b).astype("<f4") for a,b in((p,P),(n,N),(t,T))]; vp,vn,vt=[np.linalg.norm(x,axis=1)>u for x,u in((p,1.5e-4),(n,.10),(t,.10))]; [x.__setitem__(~v,0) for x,v in((p,vp),(n,vn),(t,vt))]; L.append({"POSITION":creux(p,vp),"NORMAL":creux(n,vn),"TANGENT":creux(t,vt)})
    return L
pm=J["meshes"][S.mi]; pm["primitives"][0]["attributes"].update(attache(S.A["JOINTS_0"],S.A["WEIGHTS_0"])); pm["primitives"][0]["targets"]=cibles(S.V,S.Nm,S.Fl,formes_peau); pm["extras"]={"targetNames":FORMES}; pm["weights"]=[0]*len(FORMES)
for q in range(3):
    b=[x for x,k in B if k==q]; o=np.cumsum([0]+[len(x["P"]) for x in b]); cat=lambda k:np.concatenate([x[k] for x in b]).astype("<f4"); I=np.concatenate([(x["I"]+o[i]).reshape(-1) for i,x in enumerate(b)]); total+=len(I)//3; nv+=o[-1]
    at={"POSITION":add(cat("P"),"VEC3",5126,34962),"NORMAL":add(cat("N"),"VEC3",5126,34962),"TANGENT":add(cat("T"),"VEC4",5126,34962),"TEXCOORD_0":add(cat("U"),"VEC2",5126,34962),"TEXCOORD_1":add(u16(cat("U2")),"VEC2",5123,34962),"COLOR_0":add(u16(cat("K")),"VEC4",5123,34962),**attache(np.concatenate([x["J"] for x in b]),cat("W"))}
    tg=cibles(cat("P"),cat("N"),cat("T")[:,:3],lambda k:formes_poils(k,*[np.concatenate([x[c_] for x in b]).astype(float if c_ not in("J","FT") else int) for c_ in("P","N","T","J","W","FT","FB")])) if True else None
    J["meshes"].append({"name":f"Poils{q+1}","primitives":[{"attributes":at,"indices":add(I.astype("<u4"),"SCALAR",5125,34963),"targets":tg}],"extras":{"targetNames":FORMES},"weights":[0]*len(FORMES)}); J["nodes"].append({"name":f"Poils{q+1}","mesh":len(J["meshes"])-1,"skin":J["nodes"][ref]["skin"]}); ni=len(J["nodes"])-1
    for x in J["nodes"]:
        if ref in x.get("children",[]): x["children"].append(ni)
    if ref in J["scenes"][0]["nodes"]: J["scenes"][0]["nodes"].append(ni)
# ---------- moustaches : un ruban par poil, que l'ordinateur graphique tourne vers nous (shaders/moustaches.gdshader)
mm=[m for m in J["meshes"] if m["name"].startswith("Moust")][0]["primitives"][0]; lit=lambda i:(lambda a,v:np.frombuffer(S.D,{5121:np.uint8,5123:np.uint16,5126:np.float32}[a["componentType"]],a["count"]*{"VEC3":3,"VEC4":4}[a["type"]],v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(a["count"],-1))(J["accessors"][i],J["bufferViews"][J["accessors"][i]["bufferView"]])
q=lit(mm["attributes"]["POSITION"]).astype(float); assert len(q)%39==0,len(q); q=q.reshape(-1,13,3,3).mean(2); nw=len(q); 
# la moustache sort de la peau puis passe au-dessus du poil, jamais dedans
_k=cKDTree(S.V)
for _ in range(12):
    dd,ii=_k.query(q.reshape(-1,3),k=6); w_=1/np.maximum(dd,1e-5)**2; w_/=w_.sum(1,keepdims=True); n_=nrm((S.Nm[ii]*w_[...,None]).sum(1)); h_=(((q.reshape(-1,1,3)-S.V[ii])*n_[:,None]).sum(2)*w_).sum(1); pres=(dd[:,0]<.012)
    veut=np.tile(np.interp(np.arange(13),[0,1,3,12],[-.0004,.0012,.0032,.0040]),nw); f_=np.where(pres,np.maximum(veut-h_,0),0).reshape(nw,13); f_=np.maximum(f_,np.apply_along_axis(lambda x:np.convolve(np.pad(x,1,mode="edge"),[.25,.5,.25],"valid"),1,f_)); f_[:,0]=np.clip(f_[:,0],0,.0005); q+=(n_.reshape(nw,13,3)*f_[...,None])*.6
d=nrm(np.gradient(q,axis=1).reshape(-1,3)).reshape(nw,13,3); sourcil=(q[:,0,1]>.405); print("moustaches",nw,"dont sourcils",int(sourcil.sum()))
t_=np.linspace(0,1,13); ep=np.where(sourcil,.00009,.00016)[:,None]*(1-t_[None])**.55*rng.uniform(.85,1.15,nw)[:,None]; un=np.where(sourcil,.45,1.)[:,None]*rng.uniform(.75,1.,nw)[:,None]*np.ones((1,13))
P_=np.repeat(q.reshape(-1,3),2,0); N_2=np.repeat(d.reshape(-1,3),2,0); cote=np.tile([0.,1.],nw*13); uv=np.c_[cote,np.repeat(np.tile(t_,nw),2)]; uv2=np.c_[np.repeat(ep.ravel(),2)/.001,np.repeat(un.ravel(),2)]
b0=(np.arange(nw)[:,None]*26+np.arange(12)[None]*2).ravel(); I_=np.stack([b0,b0+1,b0+2,b0+1,b0+3,b0+2],1).ravel(); j0=lit(mm["attributes"]["JOINTS_0"])[0]; w0_=lit(mm["attributes"]["WEIGHTS_0"])[0].astype(float); w0_/=w0_.sum()
mm["attributes"]={"POSITION":add(P_.astype("<f4"),"VEC3",5126,34962),"NORMAL":add(N_2.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":add(uv.astype("<f4"),"VEC2",5126,34962),"TEXCOORD_1":add(uv2.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":add(np.tile(j0.astype(np.uint8),(len(P_),1)),"VEC4",5121,34962),"WEIGHTS_0":add(np.tile(w0_.astype("<f4"),(len(P_),1)),"VEC4",5126,34962)}; mm["indices"]=add(I_.astype("<u4"),"SCALAR",5125,34963)
while len(blob)%4: blob.append(0)
J["buffers"][0]["byteLength"]=len(blob); js=json.dumps(J,separators=(",",":")).encode(); js+=b" "*(-len(js)%4)
open(W+"../modeles/wisti.glb","wb").write(struct.pack("<III",0x46546C67,2,28+len(js)+len(blob))+struct.pack("<II",len(js),0x4E4F534A)+js+struct.pack("<II",len(blob),0x004E4942)+bytes(blob))
print("mèches",NB,"poils seuls",nbs+nt+nm,"triangles",total,"sommets",nv,"Mo",round(len(blob)/1e6,1))
