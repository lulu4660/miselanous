# Wisti dessiné. Part du chat réaliste (modeles/wisti.glb d'avant, gardé dans atelier/out/realiste.glb) :
#  - ses yeux grandissent d'un cinquième, en douceur, sans rien plier autour ;
#  - une seule nappe de mèches (le contour), les autres ne servent plus ;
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
YEUX=np.array([[s*.024,.3946,.3703] for s in(1,-1)]); GRAND,DEDANS,DEHORS=1.20,.0168,.040
def grandit(p):      # tout près de l'œil, tout grandit pareil (les paupières tournent toujours juste) ; plus loin, plus rien ne bouge
    r=np.zeros_like(p,float)
    for c in YEUX: d=p-c; l=np.linalg.norm(d,axis=1); t=np.clip((l-DEDANS)/(DEHORS-DEDANS),0,1); r+=d*((GRAND-1)*(1-t*t*(3-2*t)))[:,None]
    return r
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
            if data is not None and "min" in a: a["min"],a["max"]=[float(x) for x in d.min(0)],[float(x) for x in d.max(0)]
        neuf[i]=len(acc); acc.append(a); return neuf[i]
    def ajoute(oc,cible=None):
        global taille
        v={"buffer":0,"byteOffset":taille,"byteLength":len(oc)}
        if cible: v["target"]=cible
        oc=oc+b"\0"*(-len(oc)%4); blocs.append(oc); taille+=len(oc); vues.append(v); return len(vues)-1
    garde=[k for k,m in enumerate(j["meshes"]) if m["name"] not in ote]
    for k in garde:
        p=j["meshes"][k]["primitives"][0]; nom=j["meshes"][k]["name"]; P=lit(p["attributes"]["POSITION"]); q=(P+grandit(P)).astype(np.float32); print(nom,"bougé de",(np.linalg.norm(q-P,axis=1).max()*1000).round(2),"mm")
        for a,i in list(p["attributes"].items()): p["attributes"][a]=pose(i,q if a=="POSITION" else None)
        p["indices"]=pose(p["indices"]); p["targets"]=[{a:pose(i) for a,i in t.items()} for t in p.get("targets",[])] or None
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
    p=bouche(np.clip(p,0,1),n2>=0); cv2.imwrite(R+"prive/visage.png",(np.dstack([p[...,::-1],cv2.GaussianBlur(al,(0,0),6)*(al>0)])*255+.5).astype(np.uint8)); print("visage.png",os.path.getsize(R+"prive/visage.png")//1024,"Ko")
