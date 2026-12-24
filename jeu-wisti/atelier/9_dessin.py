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
def forme(p):      # ce qui change dans sa tête, en mètres : la même fonction pour la peau, le poil et les yeux
    r=np.zeros_like(p,float); B,a,b=O["B"],O["a"],O["b"]
    for c in(1,-1):
        q=p*[c,1,1]-B; t=q@a/O["H"]; e=q-(q@a)[:,None]*a; s_=e@b*1000; i,f=grille(O["KT"],t); j,g=grille(O["KS"],s_); Q=O["q"]; d=(Q[i,j]*((1-f)*(1-g))[:,None]+Q[i+1,j]*(f*(1-g))[:,None]+Q[i,j+1]*((1-f)*g)[:,None]+Q[i+1,j+1]*(f*g)[:,None])/1000
        k=np.clip((t-.10)/.25,0,1)*(1-lisse(np.linalg.norm(e,axis=1),.030,.042))*lisse(p[:,0]*c,.012,.022)*(q[:,2]+B[2]>.29)
        v=(d[:,:1]*a+d[:,1:]*b)*k[:,None]; m=q+v; v+=np.cross(TOURNE,m)*(lisse(t,.0,.45)*(k>0))[:,None]; r+=v*[c,1,1]
    r[:,1]+=.0060*np.exp(-(p[:,0]/.026)**2-((p[:,2]-.322)/.030)**2)*lisse(p[:,1],.410,.434)*(p[:,2]>.24)      # le dessus du crâne, trop plat entre les oreilles
    oeil=np.linalg.norm(p*[0,1,1]+abs(p)*[1,0,0]-[.024,.3946,.3703],axis=1)
    r[:,0]+=np.sign(p[:,0])*.0050*lisse(oeil,.0195,.034)*lisse(abs(p[:,0]),.030,.052)*lisse(p[:,1],.325,.358)*(1-lisse(p[:,1],.412,.440))*lisse(p[:,2],.235,.290)      # ses joues et ses tempes, plus larges
    return r
TOURNE=np.radians([2.,1.5,5.])      # l'oreille au repos : la moyenne de ses photos de face
def morceaux(I,n):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components as cc
    return cc(coo_matrix((np.ones(len(I)*2),(np.r_[I[:,0],I[:,1]],np.r_[I[:,1],I[:,2]])),(n,n)),False)[1]
def meches(p,q):      # sur la tête, les mèches ne frisent plus ; dans l'oreille, l'ancien duvet haché s'en va
    a=p["attributes"]; I=lit(p["indices"]).reshape(-1,3).astype(np.int64); l=morceaux(I,len(q)); v=lit(a["TEXCOORD_0"])[:,1].astype(float); g=lit(a["COLOR_0"])[:,1]; g=g/(np.iinfo(g.dtype).max if g.dtype.kind=="u" else 1.); n=l.max()+1; som=lambda k:np.stack([np.bincount(l[k],q[k,i],n) for i in range(3)],1)/np.maximum(np.bincount(l[k],minlength=n),1)[:,None]
    pied,bout=som(v<.01),som(v>.99); tete=lisse(pied[:,1],.325,.350)*lisse(pied[:,2],.27,.30); droit=pied[l]+(bout-pied)[l]*v[:,None]; q=q+(droit-q)*(.80*tete[l])[:,None]; hache=(g>.01)&(g<.5)&(pied[l][:,1]>.43); print("duvet ôté",len(np.unique(l[hache])),"mèches"); return q.astype(np.float32),I[~hache[I[:,0]]].ravel().astype(np.uint32)
def nue_douce(p):      # le bord de la peau nue, dans l'oreille, se fond dans le poil ; les paupières, une fois fermées, restent sombres
    a=p["attributes"]; C=lit(a["COLOR_0"]).copy(); JN=[J["nodes"][k]["name"] for k in J["skins"][0]["joints"]]; pp=np.zeros(len(C))
    for s in"01": w=lit(a["WEIGHTS_"+s]); w=w/(np.iinfo(w.dtype).max if w.dtype.kind=="u" else 1.); pp+=(w*np.isin(lit(a["JOINTS_"+s]),[i for i,n in enumerate(JN) if n.startswith("paup")])).sum(1)
    C[:,0]=(C[:,0]*(1-.78*lisse(pp,.35,.95))).astype(C.dtype); P=lit(a["POSITION"]); I=lit(p["indices"]).reshape(-1,3).astype(np.int64); u=np.unique((P*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); n=u.max()+1; x=np.bincount(u,C[:,3].astype(float),n)/np.bincount(u,minlength=n); e=np.unique(np.sort(np.concatenate([u[I[:,[0,1]]],u[I[:,[1,2]]],u[I[:,[2,0]]]]),1),axis=0); d=np.bincount(e.ravel(),minlength=n)
    y=x.copy()
    for _ in range(7): y=.5*y+.5*(np.bincount(e[:,0],y[e[:,1]],n)+np.bincount(e[:,1],y[e[:,0]],n))/np.maximum(d,1)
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
    def forme_crete(i,k,n0):      # la crête suit la peau dans chacune de ses formes
        q,v=epars(i); a,b=epars(prim("Wisti")["targets"][k[0]][k[1]]); d=np.zeros((J["accessors"][prim("Wisti")["attributes"]["POSITION"]]["count"],3),np.float32); d[a]=b; e=d[epi["peau"]]; b=dict(J["accessors"][i]); b["count"]=n0+len(e); q=np.concatenate([q,n0+np.arange(len(e))]).astype(np.uint32); v=np.concatenate([v,e]).astype(np.float32)
        if "min" in b: z=np.vstack([v,np.zeros((1,3),np.float32)]); b["min"],b["max"]=[float(x) for x in z.min(0)],[float(x) for x in z.max(0)]
        b["sparse"]={"count":len(q),"indices":{"bufferView":ajoute(q.tobytes()),"componentType":5125},"values":{"bufferView":ajoute(v.tobytes())}}; acc.append(b); return len(acc)-1
    for k in garde:
        p=j["meshes"][k]["primitives"][0]; nom=j["meshes"][k]["name"]; P=lit(p["attributes"]["POSITION"]); q=(P+forme(P)*(nom!="Moustaches")).astype(np.float32); print(nom,"bougé de",(np.linalg.norm(q-P,axis=1).max()*1000).round(2),"mm")
        ind=None
        if nom=="Poils1":      # le poil suit la peau, jusqu'au bout des oreilles
            from scipy.spatial import cKDTree
            k=P[:,1]>.455; q=q.astype(float); q[k]+=BOUT[1][cKDTree(BOUT[0]).query(q[k])[1]]; q,ind=meches(p,q); a=p["attributes"]; w,o=os_de(a); UX=lit(a["TEXCOORD_0"]).copy(); l=morceaux(lit(p["indices"]).reshape(-1,3).astype(np.int64),len(P)); n=l.max()+1; pied=UX[:,1]<.01; h=np.bincount(l[pied],hausse(P[pied].astype(float),frac(w)[pied],o[pied]),n)/np.maximum(np.bincount(l[pied],minlength=n),1); UX[:,0]+=8*np.round(np.clip(h,0,1)*15)[l]; print("poils qui se dressent",int((h>.03).sum())); ind=np.concatenate([ind,epi["I"]+len(P)]).astype(np.uint32)
        if nom=="Wisti": q=bout_rond(q,lit(p["indices"]).reshape(-1,3).astype(np.int64))
        if nom=="Moustaches": ind=np.concatenate([lit(p["indices"]),plus["I"]+len(P)]).astype(np.uint32)
        for a,i in list(p["attributes"].items()):
            d=q if a=="POSITION" else nue_douce(p) if (nom,a)==("Wisti","COLOR_0") else None
            if nom=="Moustaches": d=np.concatenate([q if d is not None else lit(i),plus[a].astype(T[J["accessors"][i]["componentType"]])])
            if nom=="Poils1": d=np.concatenate([q.astype(np.float32) if a=="POSITION" else UX if a=="TEXCOORD_0" else lit(i),comme(epi[a],i)])
            p["attributes"][a]=pose(i,d)
        p["indices"]=pose(p["indices"],ind); p["targets"]=[{a:forme_crete(i,(m,a),len(P)) if nom=="Poils1" else pose(i) for a,i in t.items()} for m,t in enumerate(p.get("targets",[]))] or None
        if p["targets"] is None: p.pop("targets")
    for s in j.get("skins",[]): s["inverseBindMatrices"]=pose(s["inverseBindMatrices"])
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
    p=prim("Wisti")["attributes"]; P,U,G=lit(p["POSITION"]).astype(float),lit(p["TEXCOORD_0"]).astype(float),lit(p["TANGENT"])[:,:3].astype(float); I=lit(prim("Wisti")["indices"]).reshape(-1,3).astype(np.int64); N=4096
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
if "visage" in quoi and os.path.exists(R+"prive/source/peau.png"):
    a=cv2.imread(R+"prive/source/peau.png",-1).astype(np.float32)/255; al=a[...,3]; c=a[...,2::-1]; n2=np.where(al>.02,num,-1).astype(np.int32); f=2.2; q=np.clip(c*f,0,1)      # il est très sombre : on peint en clair, puis on redescend
    p=peint(q,n2,[(17,4.2,1,0,.05,.03,.05),(9,4.6,.9,.02,.05,.03,.06),(5,5,.88,.05,.05,.02,.06),(2.8,5,.85,.10,.04,.02,.05)],np.where(dens>0,ang,0).astype(np.float32),graine=5,vague=0,dit=True)/f
    p=p*.55+c*.45; p=bouche(np.clip(p,0,1),n2>=0); cv2.imwrite(R+"prive/visage.png",(np.dstack([p[...,::-1],cv2.GaussianBlur(al,(0,0),6)*(al>0)])*255+.5).astype(np.uint8)); print("visage.png",os.path.getsize(R+"prive/visage.png")//1024,"Ko")
