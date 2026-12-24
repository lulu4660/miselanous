# Wisti dessiné. Part du chat réaliste (modeles/wisti.glb d'avant, gardé dans atelier/out/realiste.glb) :
#  - ses oreilles prennent la forme mesurée sur six photos (photos/5_oreilles.py), et reçoivent leurs longs poils clairs ;
#  - une seule nappe de mèches (le contour), les autres ne servent plus ;
#  - la crête : le long du dos, des touffes qui ne se dressent que lorsqu'il nous retrouve ;
#  - textures/coups_poil.png : un coup de pinceau par touffe, couché dans le sens du poil ;
#  - prive/visage.png : sa vraie robe, relevée sur ses photos, repeinte à la gouache.
# python3 atelier/9_dessin.py [glb] [coups] [visage]
import json,math,os,struct,sys,numpy as np,cv2; W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W+"piece"); from pinceau import *
from numba import njit
SRC=W+"out/realiste.glb"; R=W+"../"; quoi=sys.argv[1:] or ["glb","coups","visage"]
T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
b=open(SRC,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); BIN=b[28+n:]
def lit(i,cle=None):
    a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; t=T[a["componentType"]]; k=NB[a["type"]]; r=np.frombuffer(BIN,t,a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)); return r.reshape(-1,k) if k>1 else r
prim=lambda nom:next(m for m in J["meshes"] if m["name"]==nom)["primitives"][0]
O=np.load(W+"photos/oreille.npz"); lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def grille(K,x):      # place d'un point entre les nœuds, en douceur
    x=np.clip(x,K[0],K[-1]-1e-9); i=np.clip(np.searchsorted(K,x,"right")-1,0,len(K)-2); f=(x-K[i])/(K[i+1]-K[i]); return i,f*f*(3-2*f)*.5+f*.5
OEIL=np.array([.024,.3946,.3703]); AVANCE=np.array([.0009,.0005,.0032])      # relevé sur cinq photos : ses yeux affleurent presque l'arête du nez
def yeux(p):      # les yeux, leurs paupières et ce qui les entoure viennent en avant : son visage est plat et large, pas en coin
    c=np.where(p[:,0]<0,-1.,1.); q=np.c_[p[:,0]*c,p[:,1:]]; e=q-OEIL; w=(1-lisse(np.linalg.norm(e*[.80,1,1],axis=1),.0190,.0400))*lisse(q[:,0],.0015,.0108)*(p[:,2]>.29); d=AVANCE*w[:,None]
    creux=np.exp(-((q[:,0]-.0185)/.0090)**2-((q[:,1]-.4175)/.0075)**2)*lisse(np.linalg.norm(e,axis=1),.0168,.0205)*(p[:,2]>.33); d=d+np.array([.0002,.0004,.0022])*creux[:,None]; d[:,0]*=c; return d      # le creux au-dessus de la paupière
def forme(p):      # ce qui change dans sa tête, en mètres : la même fonction pour la peau, le poil et les yeux
    r=np.zeros_like(p,float); B,a,b=O["B"],O["a"],O["b"]
    for c in(1,-1):
        q=p*[c,1,1]-B; t=q@a/O["H"]; e=q-(q@a)[:,None]*a; s_=e@b*1000; i,f=grille(O["KT"],t); j,g=grille(O["KS"],s_); Q=O["q"]; d=(Q[i,j]*((1-f)*(1-g))[:,None]+Q[i+1,j]*(f*(1-g))[:,None]+Q[i,j+1]*((1-f)*g)[:,None]+Q[i+1,j+1]*(f*g)[:,None])/1000
        k=np.clip((t-.10)/.25,0,1)*(1-lisse(np.linalg.norm(e,axis=1),.030,.042))*lisse(p[:,0]*c,.012,.022)*(q[:,2]+B[2]>.29)
        v=(d[:,:1]*a+d[:,1:]*b)*k[:,None]; m=q+v; v+=np.cross(TOURNE,m)*(lisse(t,.0,.45)*(k>0))[:,None]; r+=v*[c,1,1]
    r[:,1]+=.0060*np.exp(-(p[:,0]/.026)**2-((p[:,2]-.322)/.030)**2)*lisse(p[:,1],.410,.434)*(p[:,2]>.24)      # le dessus du crâne, trop plat entre les oreilles
    oeil=np.linalg.norm(p*[0,1,1]+abs(p)*[1,0,0]-[.024,.3946,.3703],axis=1)
    r[:,0]+=np.sign(p[:,0])*.0050*lisse(oeil,.0195,.034)*lisse(abs(p[:,0]),.030,.052)*lisse(p[:,1],.325,.358)*(1-lisse(p[:,1],.412,.440))*lisse(p[:,2],.235,.290)      # ses joues et ses tempes, plus larges
    return r+yeux(p)
TOURNE=np.radians([2.,1.5,5.])      # l'oreille au repos : la moyenne de ses photos de face
def morceaux(I,n):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
    return cc(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),(n,n)),False)[1]
def meches(p,q):      # sur la tête, les mèches ne frisent plus ; dans l'oreille, l'ancien duvet haché s'en va
    a=p["attributes"]; I=lit(p["indices"]).reshape(-1,3).astype(np.int64); l=morceaux(I,len(q)); v=lit(a["TEXCOORD_0"])[:,1].astype(float); g=lit(a["COLOR_0"])[:,1]; g=g/(np.iinfo(g.dtype).max if g.dtype.kind=="u" else 1.); n=l.max()+1; som=lambda k:np.stack([np.bincount(l[k],q[k,i],n) for i in range(3)],1)/np.maximum(np.bincount(l[k],minlength=n),1)[:,None]
    pied,bout=som(v<.01),som(v>.99); tete=lisse(pied[:,1],.325,.350)*lisse(pied[:,2],.27,.30); droit=pied[l]+(bout-pied)[l]*v[:,None]; q=q+(droit-q)*(.80*tete[l])[:,None]; a_=abs(pied[:,0]); nez=(1-lisse(a_,.012,.024))*lisse(pied[:,2],.352,.366)*(1-lisse(pied[:,1],.408,.432)); tour=1-lisse(np.linalg.norm(np.c_[a_,pied[:,1:]]-OEIL,axis=1),.0175,.0300); ras=1-np.maximum(.78*nez,.55*tour)*(pied[:,2]>.30); q=pied[l]+(q-pied[l])*ras[l][:,None]; hache=(g>.01)&(g<.5)&(pied[l][:,1]>.43); print("duvet ôté",len(np.unique(l[hache])),"mèches"); return q.astype(np.float32),I[~hache[I[:,0]]].ravel().astype(np.uint32)
def nue_douce(p):      # le bord de la peau nue, dans l'oreille, se fond dans le poil ; les paupières, une fois fermées, restent sombres
    a=p["attributes"]; C=lit(a["COLOR_0"]).copy(); JN=[J["nodes"][k]["name"] for k in J["skins"][0]["joints"]]; pp=np.zeros(len(C))
    for s in"01": w=lit(a["WEIGHTS_"+s]); w=w/(np.iinfo(w.dtype).max if w.dtype.kind=="u" else 1.); pp+=(w*np.isin(lit(a["JOINTS_"+s]),[i for i,n in enumerate(JN) if n.startswith("paup")])).sum(1)
    P=lit(a["POSITION"]); q=np.c_[abs(P[:,0]),P[:,1:]]; e=np.linalg.norm(q-OEIL,axis=1); mx=np.iinfo(C.dtype).max if C.dtype.kind=="u" else 1.; k=np.exp(-((q[:,0]-.0165)/.0120)**2-((q[:,1]-.413)/.0120)**2)*(P[:,2]>.33)*lisse(e,.0165,.0190)*(pp<.05); C[:,0]=np.maximum(C[:,0],C[:,0]+(.80*mx-C[:,0].astype(float))*.75*k).astype(C.dtype)      # l'orbite n'est plus creuse : elle n'est plus dans l'ombre
    C[:,0]=(C[:,0]*(1-.78*lisse(pp,.35,.95))).astype(C.dtype); I=lit(p["indices"]).reshape(-1,3).astype(np.int64); u=np.unique((P*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); n=u.max()+1; x=np.bincount(u,C[:,3].astype(float),n)/np.bincount(u,minlength=n); e=np.unique(np.sort(np.concatenate([u[I[:,[0,1]]],u[I[:,[1,2]]],u[I[:,[2,0]]]]),1),axis=0); d=np.bincount(e.ravel(),minlength=n)
    y=x.copy()
    for _ in range(26): y=.5*y+.5*(np.bincount(e[:,0],y[e[:,1]],n)+np.bincount(e[:,1],y[e[:,0]],n))/np.maximum(d,1)
    k=P[:,1]>.425; C[k,3]=np.clip(y[u][k],0,np.iinfo(C.dtype).max if C.dtype.kind=="u" else 1).astype(C.dtype); return C
def bout_rond(q,I):      # la pointe de l'oreille n'a pas d'angle (l'entaille, plus bas, ne bouge pas)
    u=np.unique((q*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); n=u.max()+1; X=np.stack([np.bincount(u,q[:,i],n) for i in range(3)],1)/np.bincount(u,minlength=n)[:,None]; e=np.unique(np.sort(np.concatenate([u[I[:,[0,1]]],u[I[:,[1,2]]],u[I[:,[2,0]]]]),1),axis=0); d=np.maximum(np.bincount(e.ravel(),minlength=n),1)
    m=lisse((X*[1,1,1]*np.c_[np.sign(X[:,0]),np.ones((n,2))]-O["B"])@O["a"]/O["H"],.80,.92)*(X[:,1]>.46)
    for _ in range(5): X=X+(np.stack([np.bincount(e[:,0],X[e[:,1],i],n)+np.bincount(e[:,1],X[e[:,0],i],n) for i in range(3)],1)/d[:,None]-X)*(.6*m)[:,None]
    BOUT[:]=[q,X[u]-q]; return X[u].astype(np.float32)
BOUT=[]
def duvet(par=52,seg=9):      # les longs poils clairs qui partent du bord intérieur de l'oreille et la traversent
    from scipy.spatial import cKDTree
    rng=np.random.default_rng(12); a=prim("Wisti")["attributes"]; P=lit(a["POSITION"]).astype(float); P=P+forme(P); N=lit(a["NORMAL"]).astype(float); nue=lit(a["COLOR_0"])[:,3]; nue=nue/(np.iinfo(nue.dtype).max if nue.dtype.kind=="u" else 1.); g2=lit(a["TEXCOORD_1"])[:,0]; B,ax,tr=O["B"],O["a"],O["b"]; JN=[J["nodes"][k]["name"] for k in J["skins"][0]["joints"]]; o={k:[] for k in("POSITION","NORMAL","TEXCOORD_0","TEXCOORD_1","JOINTS_0","WEIGHTS_0","I")}; n=0
    for c in(1,-1):
        Q=P*[c,1,1]; M=N*[c,1,1]; k=(nue>.5)&(abs(g2-.7)<.1)&(Q[:,0]>0); Q,M=Q[k],M[k]; M/=np.linalg.norm(M,axis=1)[:,None]; q=Q-B; t=q@ax/O["H"]; s_=q@tr*1000; ar=cKDTree(np.c_[t*60,s_]); hautes=np.quantile(t,[.02,.80])
        for h in range(par):
            f=(h+rng.random())/par; tt=hautes[0]+(hautes[1]-hautes[0])*f; bande=abs(t-tt)<.07; s0=np.quantile(s_[bande],.0+.42*rng.random()); i=ar.query([tt*60,s0])[1]; p=Q[i]+M[i]*.0002; nn=M[i]
            d=tr*(.50+.30*rng.random())+ax*(.85-.55*f+.35*rng.random())+nn*(.55+.25*rng.random()); L=(.0200-.0095*f)*(.45+.95*rng.random()); lg=[p]; di=[]
            for u in range(seg-1): d=d/np.linalg.norm(d); di.append(d); p=p+d*L/(seg-1); lg.append(p); d=d+(tr*.10-nn*.14+ax*.05+rng.normal(0,.030,3))
            di.append(d/np.linalg.norm(d)); lg=np.repeat(np.array(lg)*[c,1,1],2,0); di=np.repeat(np.array(di)*[c,1,1],2,0); u=np.linspace(0,1,seg)
            o["POSITION"].append(lg); o["NORMAL"].append(di); o["TEXCOORD_0"].append(np.c_[np.tile([0.,1.],seg),np.repeat(u,2)]); o["TEXCOORD_1"].append(np.c_[np.repeat(.085*(1-u)**.6*(.7+.6*rng.random()),2),np.full(2*seg,.17+.33*rng.random()**1.5)]); w=np.zeros((2*seg,4)); w[:,0]=1; o["WEIGHTS_0"].append(w); w=np.zeros((2*seg,4)); w[:,0]=JN.index("oreille."+"RL"[c>0]); o["JOINTS_0"].append(w); b0=n+np.arange(seg-1)*2; o["I"].append(np.stack([b0,b0+1,b0+2,b0+1,b0+3,b0+2],1).ravel()); n+=2*seg
    print("duvet des oreilles",2*par,"poils"); return {k:np.concatenate(v) for k,v in o.items()}
def plante(P,p):      # chaque moustache suit la peau où elle est plantée
    l=morceaux(lit(p["indices"]).reshape(-1,3).astype(np.int64),len(P)); n=l.max()+1; v=lit(p["attributes"]["TEXCOORD_0"])[:,1]; k=v<.01; pied=np.stack([np.bincount(l[k],P[k,i],n) for i in range(3)],1)/np.maximum(np.bincount(l[k],minlength=n),1)[:,None]; return yeux(pied)[l]
def orientation(P0,P1,N,I):      # la lumière doit voir la nouvelle forme ; sur le visage, elle glisse d'une rondeur à l'autre sans arête
    u=np.unique((P0*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); n=u.max()+1; t=u[I]; som=lambda k,v:np.stack([np.bincount(k,v[:,i],n) for i in range(3)],1); un=lambda v:v/np.maximum(np.linalg.norm(v,axis=1),1e-12)[:,None]
    def geo(P): c=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); return un(sum(som(t[:,k],c) for k in range(3)))
    M=un(un(N)+(geo(P1)-geo(P0))[u]); X=som(u,P1.astype(float))/np.bincount(u,minlength=n)[:,None]; v=un(som(u,M)); e=np.unique(np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1),axis=0); a=abs(X[:,0]); q=np.c_[a,X[:,1:]]
    doux=lisse(X[:,2],.285,.325)*lisse(X[:,1],.335,.355)*(1-lisse(X[:,1],.428,.445))*lisse(np.linalg.norm(q-OEIL-AVANCE,axis=1),.0172,.0195)*(1-(1-lisse(np.linalg.norm((X-[0,.360,.4125])*[1,1,.6],axis=1),.0100,.0180)))      # ni les paupières, ni la truffe
    L=np.linalg.norm(X[e[:,0]]-X[e[:,1]],axis=1); p=1/np.maximum(L,2e-4); d=np.maximum(np.bincount(e[:,0],p,n)+np.bincount(e[:,1],p,n),1e-9); w=v.copy(); tours=int(np.clip((.0050/np.median(L[doux[e[:,0]]>.5]))**2,8,400))
    for _ in range(tours): m=(som(e[:,0],w[e[:,1]]*p[:,None])+som(e[:,1],w[e[:,0]]*p[:,None]))/d[:,None]; w=un(w+(m-w)*(.6*doux)[:,None])
    print("visage adouci",tours,"tours, jusqu'à",np.degrees(np.arccos(np.clip((v*w).sum(1),-1,1))).max().round(1),"°"); return un(M+(w-v)[u]*doux[u][:,None]).astype(np.float32)
def hausse(p,w,j):      # la crête, sur la photo où il nous retrouve : de l'épaule aux reins, juste au milieu du dos ; et toute sa queue
    queue=(w*np.isin(j,[i for i,n in enumerate(NOMS_OS) if n.startswith("queue")])).sum(1); z=p[:,2]; long_=np.interp(z,[-.34,-.24,-.12,.06,.12,.175],[.35,.55,1,1,.6,0]); d=np.exp(-(p[:,0]/.013)**2)*lisse(p[:,1]-np.interp(z,[-.32,-.24,-.16,-.08,0,.08,.16],[.270,.328,.365,.394,.389,.375,.374]),-.018,-.006)*long_
    bout=(w*np.isin(j,[i for i,n in enumerate(NOMS_OS) if n in("queue6","queue7")])).sum(1); return np.maximum(d*(1-queue),queue*(.40+.25*bout))
NOMS_OS=[J["nodes"][k]["name"] for k in J["skins"][0]["joints"]]
def os_de(a): return [np.concatenate([lit(a[c+"_"+s]) for s in"01"],1) for c in("WEIGHTS","JOINTS")]
def frac(x): return x/(np.iinfo(x.dtype).max if x.dtype.kind=="u" else 1.)
def crete(touffes=120,seg=4):      # les poils de la crête : couchés et cachés d'ordinaire, dressés par touffes quand il est ému
    from scipy.spatial import cKDTree
    rng=np.random.default_rng(31); a=prim("Wisti")["attributes"]; P,N,G,U,C=[lit(a[k]).astype(float) for k in("POSITION","NORMAL","TANGENT","TEXCOORD_0","COLOR_0")]; w,j=os_de(a); h=hausse(P,frac(w),j); h[(w*np.isin(j,[i for i,n in enumerate(NOMS_OS) if n.startswith("queue")])).sum(1)>0]=0
    k=np.where(h>.12)[0]; Q=P[k]; ar=cKDTree(Q); o={c:[] for c in("POSITION","NORMAL","TANGENT","TEXCOORD_0","TEXCOORD_1","COLOR_0","JOINTS_0","WEIGHTS_0","JOINTS_1","WEIGHTS_1","I","peau")}; n=0; zs=np.linspace(Q[:,2].min(),Q[:,2].max(),touffes)+rng.normal(0,.0045,touffes)
    for z in zs:
        m=abs(Q[:,2]-z)<.008
        if not m.any(): continue
        x=rng.normal(0,.0035); c=k[np.where(m)[0][np.argmin(abs(Q[m,0]-x)+abs(Q[m,2]-z))]]; L0=(.0095+.0135*rng.random())*(.45+.55*h[c]); penche=rng.normal(0,.22)
        for _ in range(rng.integers(4,8)):
            i=k[ar.query(P[c]+[rng.normal(0,.0032),0,rng.normal(0,.0036)])[1]]; nn=N[i]/np.linalg.norm(N[i]); g=G[i,:3]-nn*(G[i,:3]@nn); g/=np.linalg.norm(g); cote=np.cross(nn,g); t=np.linspace(0,1,seg); L=L0*(.75+.45*rng.random()); r=P[i]+[rng.normal(0,.0010),0,rng.normal(0,.0010)]-nn*.0012; vers=(P[c]-r)@cote
            q=r+np.outer(t,g*L)+np.outer(t**1.5,cote*(penche*L+vers*.7)); q=np.repeat(q,2,0); u=np.c_[np.tile([.02,.98],seg)+rng.integers(0,7)+8*15+128,np.repeat(t,2)]; un=np.ones((2*seg,1)); cou=[rng.random(),0,.24+.20*rng.random(),L/.03]
            for cle,v in(("POSITION",q),("NORMAL",un*nn),("TANGENT",un*[*g,1]),("TEXCOORD_0",u),("TEXCOORD_1",un*U[i]),("COLOR_0",un*cou)): o[cle].append(v)
            o["peau"].append(np.full(2*seg,i))
            for s in"01": o["JOINTS_"+s].append(np.repeat(lit(a["JOINTS_"+s])[i:i+1],2*seg,0)); o["WEIGHTS_"+s].append(np.repeat(lit(a["WEIGHTS_"+s])[i:i+1],2*seg,0))
            b0=n+np.arange(seg-1)*2; o["I"].append(np.stack([b0,b0+1,b0+2,b0+1,b0+3,b0+2],1).ravel()); n+=2*seg
    print("crête",n//(2*seg),"poils"); return {k:np.concatenate(v) for k,v in o.items()}
def epars(i):      # une forme de la peau : les points qui bougent, et de combien
    s=J["accessors"][i]["sparse"]; g=lambda q,t,k:np.frombuffer(BIN,t,s["count"]*k,J["bufferViews"][s[q]["bufferView"]].get("byteOffset",0)+s[q].get("byteOffset",0)); assert "bufferView" not in J["accessors"][i]; return g("indices",T[s["indices"]["componentType"]],1).astype(np.int64),g("values",np.float32,3).reshape(-1,3)
def comme(v,i):      # au format du fichier
    t=T[J["accessors"][i]["componentType"]]; return np.round(v*np.iinfo(t).max).astype(t) if t in(np.uint8,np.uint16) and v.dtype.kind=="f" else v.astype(t)
if "glb" in quoi:
    ote={"Poils2","Poils3"}; j=json.loads(json.dumps(J)); neuf={}; blocs=[]; vues=[]; acc=[]; taille=0
    def pose(i,data=None):
        global taille
        if i in neuf: return neuf[i]
        a=dict(J["accessors"][i]); a.pop("byteOffset",None)
        if "sparse" in a:
            s=json.loads(json.dumps(a["sparse"]))
            for q in("indices","values"):
                v=J["bufferViews"][s[q]["bufferView"]]; o=v.get("byteOffset",0)+s[q].pop("byteOffset",0); c=T[s[q].get("componentType",5126)]; k=1 if q=="indices" else NB[a["type"]]; oc=BIN[o:o+s["count"]*k*np.dtype(c).itemsize]; s[q]["bufferView"]=ajoute(oc)
            a["sparse"]=s; a.pop("bufferView",None) if "bufferView" not in J["accessors"][i] else None
        if "bufferView" in J["accessors"][i]:
            d=lit(i) if data is None else data; a["bufferView"]=ajoute(d.tobytes(),J["bufferViews"][J["accessors"][i]["bufferView"]].get("target"))
            if data is not None:
                a["count"]=len(d)
                if "min" in a: a["min"],a["max"]=[float(x) for x in np.atleast_1d(d.min(0))],[float(x) for x in np.atleast_1d(d.max(0))]
        neuf[i]=len(acc); acc.append(a); return neuf[i]
    def ajoute(oc,cible=None):
        global taille
        v={"buffer":0,"byteOffset":taille,"byteLength":len(oc)}
        if cible: v["target"]=cible
        oc=oc+b"\0"*(-len(oc)%4); blocs.append(oc); taille+=len(oc); vues.append(v); return len(vues)-1
    garde=[k for k,m in enumerate(j["meshes"]) if m["name"] not in ote]; plus=duvet(); epi=crete()
    def suit(n,P): v=proche.query(P)[1]; m=n+(N_-lit(a_["NORMAL"]))[v]*(P[:,1]>.33)[:,None]; return (m/np.maximum(np.linalg.norm(m,axis=1),1e-9)[:,None]).astype(np.float32)      # le poil tourne avec la peau
    def forme_crete(i,k,n0):      # la crête suit la peau dans chacune de ses formes
        q,v=epars(i); a,b=epars(prim("Wisti")["targets"][k[0]][k[1]]); d=np.zeros((J["accessors"][prim("Wisti")["attributes"]["POSITION"]]["count"],3),np.float32); d[a]=b; e=d[epi["peau"]]; b=dict(J["accessors"][i]); b["count"]=n0+len(e); q=np.concatenate([q,n0+np.arange(len(e))]).astype(np.uint32); v=np.concatenate([v,e]).astype(np.float32)
        if "min" in b: z=np.vstack([v,np.zeros((1,3),np.float32)]); b["min"],b["max"]=[float(x) for x in z.min(0)],[float(x) for x in z.max(0)]
        b["sparse"]={"count":len(q),"indices":{"bufferView":ajoute(q.tobytes()),"componentType":5125},"values":{"bufferView":ajoute(v.tobytes())}}; acc.append(b); return len(acc)-1
    from scipy.spatial import cKDTree
    a_=prim("Wisti")["attributes"]; P_=lit(a_["POSITION"]); I_=lit(prim("Wisti")["indices"]).reshape(-1,3).astype(np.int64); N_=orientation(P_,bout_rond(P_+forme(P_),I_),lit(a_["NORMAL"]),I_); BOUT.clear(); proche=cKDTree(P_)
    for k in garde:
        p=j["meshes"][k]["primitives"][0]; nom=j["meshes"][k]["name"]; P=lit(p["attributes"]["POSITION"]); q=(P+(forme(P) if nom!="Moustaches" else plante(P,p))).astype(np.float32); print(nom,"bougé de",(np.linalg.norm(q-P,axis=1).max()*1000).round(2),"mm")
        ind=None
        if nom=="Poils1":      # le poil suit la peau, jusqu'au bout des oreilles
            from scipy.spatial import cKDTree
            k=P[:,1]>.455; q=q.astype(float); q[k]+=BOUT[1][cKDTree(BOUT[0]).query(q[k])[1]]; q,ind=meches(p,q); a=p["attributes"]; w,o=os_de(a); UX=lit(a["TEXCOORD_0"]).copy(); l=morceaux(lit(p["indices"]).reshape(-1,3).astype(np.int64),len(P)); n=l.max()+1; pied=UX[:,1]<.01; h=np.bincount(l[pied],hausse(P[pied].astype(float),frac(w)[pied],o[pied]),n)/np.maximum(np.bincount(l[pied],minlength=n),1); UX[:,0]+=8*np.round(np.clip(h,0,1)*15)[l]; print("poils qui se dressent",int((h>.03).sum())); ind=np.concatenate([ind,epi["I"]+len(P)]).astype(np.uint32)
        if nom=="Wisti": genre=lit(p["attributes"]["TEXCOORD_1"]).copy(); genre[(P[:,1]>.425)&(nue_douce(p)[:,3]>0),0]=.7      # tout ce qui se fond dans l'intérieur de l'oreille en prend la couleur
        if nom=="Wisti": q=bout_rond(q,lit(p["indices"]).reshape(-1,3).astype(np.int64))
        if nom=="Moustaches": ind=np.concatenate([lit(p["indices"]),plus["I"]+len(P)]).astype(np.uint32)
        for a,i in list(p["attributes"].items()):
            d=q if a=="POSITION" else N_ if (nom,a)==("Wisti","NORMAL") else genre if (nom,a)==("Wisti","TEXCOORD_1") else nue_douce(p) if (nom,a)==("Wisti","COLOR_0") else None
            if nom=="Moustaches": d=np.concatenate([q if d is not None else lit(i),plus[a].astype(T[J["accessors"][i]["componentType"]])])
            if nom=="Poils1": d=np.concatenate([q.astype(np.float32) if a=="POSITION" else UX if a=="TEXCOORD_0" else suit(lit(i),P) if a=="NORMAL" else lit(i),comme(epi[a],i)])
            p["attributes"][a]=pose(i,d)
        p["indices"]=pose(p["indices"],ind); p["targets"]=[{a:forme_crete(i,(m,a),len(P)) if nom=="Poils1" else pose(i) for a,i in t.items()} for m,t in enumerate(p.get("targets",[]))] or None
        if p["targets"] is None: p.pop("targets")
    for s in j.get("skins",[]):      # l'œil et ses paupières tournent toujours autour de son centre, qui a avancé
        B=lit(s["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1).copy(); noms=[j["nodes"][k]["name"] for k in s["joints"]]; tete=B[noms.index("tete")][:3,:3].copy()
        for i,nom in enumerate(noms):
            if nom.split(".")[0] in("oeil","paupH","paupB"): d=AVANCE*[1 if nom.endswith(".L") else -1,1,1]; B[i][:3,3]-=B[i][:3,:3]@d; x=j["nodes"][s["joints"][i]]; x["translation"]=[float(t) for t in np.array(x["translation"])+tete@d]
        for x in j.get("animations",[]):      # les films de l'atelier répètent leur place de repos : ces pistes, immobiles, ne servent à rien
            fixe=[c for c in x["channels"] if c["target"]["path"]=="translation" and j["nodes"][c["target"]["node"]]["name"].split(".")[0] in("oeil","paupH","paupB")]; assert all(np.ptp(lit(x["samplers"][c["sampler"]]["output"]),axis=0).max()<1e-5 for c in fixe); x["channels"]=[c for c in x["channels"] if c not in fixe]
        s["inverseBindMatrices"]=pose(s["inverseBindMatrices"],B.transpose(0,2,1).reshape(-1,16).astype(np.float32))
    num={k:i for i,k in enumerate(garde)}; morts={i for i,x in enumerate(j["nodes"]) if x.get("name") in ote}; nn={}; 
    for i in range(len(j["nodes"])):
        if i not in morts: nn[i]=len(nn)
    N=[]
    for i,x in enumerate(j["nodes"]):
        if i in morts: continue
        if "mesh" in x: x["mesh"]=num[x["mesh"]]
        if "children" in x: x["children"]=[nn[c] for c in x["children"] if c in nn]
        N.append(x)
    for s in j["scenes"]: s["nodes"]=[nn[c] for c in s["nodes"] if c in nn]
    for s in j.get("skins",[]):
        s["joints"]=[nn[c] for c in s["joints"]]
        if "skeleton" in s: s["skeleton"]=nn[s["skeleton"]]
    assert not j.get("images"); [[q.update(input=pose(q["input"]),output=pose(q["output"])) for q in x["samplers"]] for x in j.get("animations",[])]; [c["target"].update(node=nn[c["target"]["node"]]) for x in j.get("animations",[]) for c in x["channels"]]; j.update(nodes=N,meshes=[j["meshes"][k] for k in garde],accessors=acc,bufferViews=vues,buffers=[{"byteLength":taille}]); t=json.dumps(j,separators=(",",":")).encode(); t+=b" "*(-len(t)%4); d=b"".join(blocs); open(R+"modeles/wisti.glb","wb").write(struct.pack("<III",0x46546C67,2,28+len(t)+len(d))+struct.pack("<II",len(t),0x4E4F534A)+t+struct.pack("<II",len(d),0x004E4942)+d); print("wisti.glb",os.path.getsize(R+"modeles/wisti.glb")//2**20,"Mo")
if "coups" in quoi or "visage" in quoi:
    p=p0=prim("Wisti")["attributes"]; P,U,G=lit(p["POSITION"]).astype(float),lit(p["TEXCOORD_0"]).astype(float),lit(p["TANGENT"])[:,:3].astype(float); I=lit(prim("Wisti")["indices"]).reshape(-1,3).astype(np.int64); N=4096
    # numéro de morceau : triangles qui se touchent dans l'image
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
    k=np.unique((U*1e6).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); t=k[I]; m=k.max()+1; lab=cc(coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),(m,m)),False)[1][t[:,0]]
    # sens du poil dans l'image, et millimètres par point
    e1,e2=P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]; f1,f2=U[I[:,1]]-U[I[:,0]],U[I[:,2]]-U[I[:,0]]
    @njit(cache=True)
    def champs(U,I,P,G,e1,e2,f1,f2,H):
        ang=np.zeros((H,H),np.float32); dens=np.zeros((H,H),np.float32); lar=np.zeros((H,H),np.float32)
        for k in range(len(I)):
            a11=(e1[k]*e1[k]).sum(); a12=(e1[k]*e2[k]).sum(); a22=(e2[k]*e2[k]).sum(); D=a11*a22-a12*a12
            if D<=1e-20: continue
            x0,x1,x2=U[I[k,0],0]*H-.5,U[I[k,1],0]*H-.5,U[I[k,2],0]*H-.5; y0,y1,y2=U[I[k,0],1]*H-.5,U[I[k,1],1]*H-.5,U[I[k,2],1]*H-.5; d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
            if abs(d)<1e-9: continue
            ppm=np.sqrt(abs(d)/np.sqrt(D))/1000
            for j in range(max(0,int(min(y0,y1,y2))-3),min(H,int(max(y0,y1,y2))+4)):
                for i in range(max(0,int(min(x0,x1,x2))-3),min(H,int(max(x0,x1,x2))+4)):
                    w1=((i-x0)*(y2-y0)-(x2-x0)*(j-y0))/d; w2=((x1-x0)*(j-y0)-(i-x0)*(y1-y0))/d; w0=1-w1-w2; e=-1.5/max(1.,np.sqrt(abs(d)))
                    if w0<e or w1<e or w2<e: continue
                    g=G[I[k,0]]*w0+G[I[k,1]]*w1+G[I[k,2]]*w2; b1=(g*e1[k]).sum(); b2=(g*e2[k]).sum(); u=(b1*a22-b2*a12)/D; v=(b2*a11-b1*a12)/D
                    ang[j,i]=np.arctan2(u*f1[k,1]+v*f2[k,1],u*f1[k,0]+v*f2[k,0]); dens[j,i]=ppm; q=P[I[k,0]]*w0+P[I[k,1]]*w1+P[I[k,2]]*w2; lar[j,i]=q[2] if q[1]>.30 else -1.
        return ang,dens,lar
    num=remplit(np.stack([U[I][...,0],1-U[I][...,1]],-1),lab.astype(np.int32),N,N); ang,dens,avant=champs(U,I,P,G,e1,e2,f1,f2,N); print("morceaux",lab.max()+1,"plein",(num>=0).mean().round(2)); tete=np.clip((avant-.27)/.06,0,1)
if "coups" in quoi:
    H=2048; nu,an,de,te=num[::2,::2],ang[::2,::2],dens[::2,::2]/2,tete[::2,::2]; rng=np.random.default_rng(7); B=brosses(12,graine=21)
    @njit(cache=True,fastmath=True)
    def pose_coups(toile,num,ang,de,te,ordre,B,al,demi,long_):      # chaque coup : deux hasards, une valeur, et les rayures de la brosse
        H=num.shape[0]; nb,BL,Bl,_=B.shape
        for q in range(len(ordre)):
            y,x=int(ordre[q,0]),int(ordre[q,1]); n=num[y,x]
            if n<0 or de[y,x]<=0: continue
            r=al[q]; k=de[y,x]*(1-.52*te[y,x]); w=demi*k*(.75+.5*r[0]); lg=long_*k*(.75+.5*r[1])
            if w<1.1: w=1.1
            a=ang[y,x]+(r[2]-.5)*.35; c,s=np.cos(a),np.sin(a); b=B[int(r[3]*nb)%nb]; ex=abs(c)*lg*.5+abs(s)*w+1; ey=abs(s)*lg*.5+abs(c)*w+1
            for j in range(max(0,int(y-ey)),min(H,int(y+ey)+2)):
                for i in range(max(0,int(x-ex)),min(H,int(x+ex)+2)):
                    if num[j,i]!=n: continue
                    u=((i-x)*c+(j-y)*s)/lg+.5; z=(-(i-x)*s+(j-y)*c)/(2*w)+.5
                    if u<=0 or u>=1 or z<=0 or z>=1: continue
                    bb=b[int(u*(BL-1)),int(z*(Bl-1))]; o=bb[0]
                    if o<.02: continue
                    # une touffe est ronde : ses bords fuient de part et d'autre
                    t0=r[4]*.62+z*.38; t1=r[5]; t2=.5+.13*bb[1]+(r[6]-.5)*.34; t3=u
                    toile[j,i,0]+=(t0-toile[j,i,0])*o; toile[j,i,1]+=(t1-toile[j,i,1])*o; toile[j,i,2]+=(t2-toile[j,i,2])*o; toile[j,i,3]+=(t3-toile[j,i,3])*o
    toile=np.full((H,H,4),.5,np.float32)
    for demi,long_,pas in((4.6,26,1.9),(3.2,20,1.55),(2.3,15,1.35)):      # millimètres
        g=pas*np.median(de[nu>=0]); yy,xx=np.mgrid[0:H:g,0:H:g]; o=np.stack([yy.ravel(),xx.ravel()],1)+rng.uniform(0,g,(yy.size,2)); o=o[(o<H).all(1)]; o=o[nu[o[:,0].astype(int),o[:,1].astype(int)]>=0]; o=o[rng.permutation(len(o))]; o=np.repeat(o,2,0)+rng.normal(0,g,(2*len(o),2)); o=np.clip(o,0,H-1); pose_coups(toile,nu,an,de,te,o,B,rng.random((len(o),8)),demi,long_); print("coups",demi,len(o))
    toile=bouche(toile,nu>=0); cv2.imwrite(R+"textures/coups_poil.png",(np.clip(toile[...,[2,1,0,3]],0,1)*255+.5).astype(np.uint8)); print("coups_poil.png",os.path.getsize(R+"textures/coups_poil.png")//1024,"Ko")
def equilibre(c,al):      # l'éclairage de la photo ne doit pas rester dans sa robe : là où un côté est dans l'ombre, on reprend l'autre, puis les grandes taches s'égalisent
    from scipy.spatial import cKDTree
    H=c.shape[0]; NN=lit(p0["NORMAL"]).astype(float); k=np.where((P[:,1]>.30)&(P[:,2]>.27))[0]; Q,M=P[k],NN[k]; ar=cKDTree(Q); nue_=lit(p0["COLOR_0"])[k,3]>0; flou=lambda x,r:cv2.GaussianBlur(x,(0,0),r); x=np.clip((U[k]*H).astype(int),0,H-1); w=al[x[:,1],x[:,0]]*~nue_
    vois=ar.query(Q,k=160,distance_upper_bound=.016); j=np.minimum(vois[1],len(k)-1); g=np.exp(-(vois[0]/.0060)**2)*np.isfinite(vois[0])*np.clip((M[:,None]*M[j]).sum(2),0,1); T=(g*w[j]).sum(1); sur=lisse(T,.5,3.)
    def grand(c): l=(flou((np.clip(c,0,1)**2.2@np.array([.3,.5,.2],np.float32))*al,4)/np.maximum(flou(al,4),1e-3))[x[:,1],x[:,0]]; return np.exp((g*w[j]*np.log(np.maximum(l[j],2e-4))).sum(1)/np.maximum(T,1e-6))
    l_=np.clip(c,0,1)**2.2@np.array([.3,.5,.2],np.float32); f_=flou(l_*al,16)/np.maximum(flou(al,16),1e-3); c=c*(np.minimum(1,2.1*f_/np.maximum(l_,1e-5))**(1/2.2))[...,None].astype(np.float32)      # un poil isolé ou une poussière qui brille sur la photo ferait un trait
    L=grand(c); m=ar.query(Q*[-1,1,1])[1]; prend=lisse(np.log(L[m]/L),.05,.55)*sur[m]*(~nue_); prend=(g*prend[j]).sum(1)/g.sum(1); prend=np.maximum(prend,(1-sur)*sur[m])
    # point par point, sa place exacte de l'autre côté du visage : le triangle voisin qui contient son reflet
    ici=np.isin(I,k).all(1); cartes=[np.full((H,H),-9.,np.float32) for _ in range(4)]
    for q,z in zip((*Q.T,prend),cartes): G_=np.zeros(len(P)); G_[k]=q; etale(U*H-.5,I[ici],G_,z)
    y_,x_=np.where((cartes[3]>.02)&(cartes[0]>-8)); X=np.stack([-cartes[0][y_,x_],cartes[1][y_,x_],cartes[2][y_,x_]],1).astype(float); A=np.where(ici)[0]; v=A[cKDTree(P[I[A]].mean(1)).query(X,k=8,workers=-1)[1]]; a,b,d=P[I[v,0]],P[I[v,1]],P[I[v,2]]; e_,f_=b-a,d-a; h=X[:,None]-a; s=lambda x,y:(x*y).sum(-1); D=np.maximum(s(e_,e_)*s(f_,f_)-s(e_,f_)**2,1e-18); w1=(s(h,e_)*s(f_,f_)-s(h,f_)*s(e_,f_))/D; w2=(s(h,f_)*s(e_,e_)-s(h,e_)*s(e_,f_))/D
    t=np.minimum(np.minimum(w1,w2),1-w1-w2).argmax(1); n_=np.arange(len(X)); W_=np.clip(np.stack([1-w1-w2,w1,w2],-1)[n_,t],0,1); W_/=W_.sum(1)[:,None]; UV=((U[I[v[n_,t]]]*W_[:,:,None]).sum(1)*H-.5).astype(np.float32); pris=np.concatenate([cv2.remap(np.dstack([c,al]),UV[o:o+30000,:1],UV[o:o+30000,1:],cv2.INTER_LINEAR)[:,0] for o in range(0,len(UV),30000)])
    u=cartes[3][y_,x_]*(pris[:,3]>.5); c=c.copy(); c[y_,x_]+=(pris[:,:3]-c[y_,x_])*u[:,None]; print("repris d'en face",len(X),"points",u.mean().round(2))
    L=grand(c); sym=np.sqrt(L*L[m]); moy=np.exp(np.quantile(np.log(L[sur>.9]),.62)); but=moy*(sym/moy)**.55; gain=np.where(sur*sur[m]>0,np.clip(but/L,.5,2.0),1.); print("robe équilibrée : gains",np.quantile(gain[sur>.9],[.02,.25,.5,.75,.98]).round(2)); G_=np.ones(len(P)); G_[k]=gain*(1+(.12+.75*lisse(np.abs(Q[:,0]),.018,.034))*lisse(.378-Q[:,1],0,.030)*(sur>0)); z=np.ones((H,H),np.float32); etale(U*H-.5,I[np.isin(I,k).all(1)],G_,z)      # la mâchoire n'est pas plus noire que le cou
    # au coin interne des sourcils, la photo a pris un poil clair isolé : deux traits une fois recopié en face
    X_,Y_,Z_=np.abs(cartes[0]),cartes[1],cartes[2]; coin=flou((((X_>.0045)&(X_<.0150)&(Y_>.396)&(Y_<.420)&(Z_>.33))*1).astype(np.float32),5); l_=np.clip(c,0,1)**2.2@np.array([.3,.5,.2],np.float32)
    ouv=flou(cv2.morphologyEx(l_,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(17,17))),6); z=z*(1-coin*(1-np.minimum(1,1.7*ouv/np.maximum(l_,1e-5)))); return np.clip(c*(z**(1/2.2))[...,None],0,1).astype(np.float32)
@njit(cache=True)
def etale(U,I,g,carte):
    H=carte.shape[0]
    for k in range(len(I)):
        a,b,c=I[k]; d=(U[b,0]-U[a,0])*(U[c,1]-U[a,1])-(U[c,0]-U[a,0])*(U[b,1]-U[a,1])
        if abs(d)<1e-9: continue
        e=-2./max(1.,np.sqrt(abs(d)))
        for j in range(max(0,int(min(U[a,1],U[b,1],U[c,1]))-2),min(H,int(max(U[a,1],U[b,1],U[c,1]))+3)):
            for i in range(max(0,int(min(U[a,0],U[b,0],U[c,0]))-2),min(H,int(max(U[a,0],U[b,0],U[c,0]))+3)):
                w1=((i-U[a,0])*(U[c,1]-U[a,1])-(U[c,0]-U[a,0])*(j-U[a,1]))/d; w2=((U[b,0]-U[a,0])*(j-U[a,1])-(i-U[a,0])*(U[b,1]-U[a,1]))/d; w0=1-w1-w2
                if w0>=e and w1>=e and w2>=e: carte[j,i]=min(max(w0*g[a]+w1*g[b]+w2*g[c],min(g[a],g[b],g[c])),max(g[a],g[b],g[c]))
if "visage" in quoi and os.path.exists(R+"prive/source/peau.png"):
    a=cv2.imread(R+"prive/source/peau.png",-1).astype(np.float32)/255; al=a[...,3]; c=equilibre(a[...,2::-1],al); n2=np.where(al>.02,num,-1).astype(np.int32); f=2.2; q=np.clip(c*f,0,1)      # il est très sombre : on peint en clair, puis on redescend
    p=peint(q,n2,[(17,4.2,1,0,.05,.03,.05),(9,4.6,.9,.02,.05,.03,.06),(5,5,.88,.05,.05,.02,.06),(2.8,5,.85,.10,.04,.02,.05)],np.where(dens>0,ang,0).astype(np.float32),graine=5,vague=0,dit=True)/f
    p=p*.55+c*.45; p=bouche(np.clip(p,0,1),n2>=0); cv2.imwrite(R+"prive/visage.png",(np.dstack([p[...,::-1],cv2.GaussianBlur(al,(0,0),6)*(al>0)])*255+.5).astype(np.uint8)); print("visage.png",os.path.getsize(R+"prive/visage.png")//1024,"Ko")
