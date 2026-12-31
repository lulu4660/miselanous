# Le harnais de promenade : deux sangles qui font vraiment le tour de son corps, une sur le dos, une sous le poitrail.
# python3 harnais.py [bibou]   lit modeles/wisti.glb (maillage, os, formes) et écrit out/quartier/harnais[_bibou].json, que range.gd transforme en ressource.
import os,sys,json,struct,numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d as doux
W=os.path.dirname(os.path.abspath(__file__))+"/"; f=open(W+"../../modeles/wisti.glb","rb"); f.read(12); n,_=struct.unpack("<II",f.read(8)); G=json.loads(f.read(n)); n,_=struct.unpack("<II",f.read(8)); B=f.read(n)
def lu(i):
    a=G["accessors"][i]; t={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}[a["componentType"]]; k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    if "bufferView" in a:
        v=G["bufferViews"][a["bufferView"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0); p=v.get("byteStride",0) or k*t().itemsize; r=np.lib.stride_tricks.as_strided(np.frombuffer(B,np.uint8,offset=o),(a["count"],k*t().itemsize),(p,1)).copy().view(t).reshape(-1,k)
    else: r=np.zeros((a["count"],k),t)
    if "sparse" in a:
        s=a["sparse"]; vi=G["bufferViews"][s["indices"]["bufferView"]]; ti={5121:np.uint8,5123:np.uint16,5125:np.uint32}[s["indices"]["componentType"]]; ix=np.frombuffer(B,ti,s["count"],vi.get("byteOffset",0)+s["indices"].get("byteOffset",0)); vv=G["bufferViews"][s["values"]["bufferView"]]; r=r.copy(); r[ix]=np.frombuffer(B,t,s["count"]*k,vv.get("byteOffset",0)+s["values"].get("byteOffset",0)).reshape(-1,k)
    return r.astype(np.float64)/({np.uint16:65535.}.get(t,1.) if a.get("normalized") else 1.)
m=next(m for m in G["meshes"] if m["name"]=="Wisti"); pr=m["primitives"][0]; A=pr["attributes"]; P=lu(A["POSITION"]); N=lu(A["NORMAL"]); T=lu(pr["indices"]).astype(int).reshape(-1,3)
S=G["skins"][0]; noms=[G["nodes"][k]["name"] for k in S["joints"]]; ib=lu(S["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1); O={k:np.linalg.inv(ib[i])[:3,3] for i,k in enumerate(noms)}
X=np.zeros((len(P),len(noms)))
for a in("0","1"): j=lu(A["JOINTS_"+a]).astype(int); w=lu(A["WEIGHTS_"+a]); np.add.at(X,(np.arange(len(P))[:,None],j),w)
X/=X.sum(1,keepdims=True); F=np.stack([np.c_[lu(t["POSITION"]),lu(t["NORMAL"]) if "NORMAL" in t else np.zeros_like(P)] for t in pr["targets"]],1); C=lu(A["COLOR_0"]); LUI="_bibou" if "bibou" in sys.argv else ""; kb=m["extras"]["targetNames"].index("bibou")
if LUI: P=P+F[:,kb,:3]; N=N+F[:,kb,3:]; N/=np.linalg.norm(N,axis=1,keepdims=True)     # taillé sur Bibou, plus costaud
F[:,kb]=0
nu=C[:,3]>.5
Q=np.c_[P,N,X,F.reshape(len(P),-1)]; arbre=cKDTree(P[~nu]); Pn,Nn=P[~nu],N[~nu]
for k in("cou1","cou2","tete","dos4","dos3","dos2","epaule.L","avantbras.L","omo.L"): print(k,O[k].round(3),end="  ")
print("\nboîte",P.min(0).round(3),P.max(0).round(3))
def coupe(c,n):     # la peau coupée par un plan : lignes fermées, chaque point garde ses os et ses formes
    n=n/np.linalg.norm(n); d=(P-c)@n; s=d[T]>0; t=T[(s.any(1))&(~s.all(1))]; pts={}; seg=[]; cle={}; _,un=np.unique(np.round(P*2e5).astype(np.int64),axis=0,return_inverse=True); un=un.ravel()
    for tri in t:
        e=[]
        for a,b in((0,1),(1,2),(2,0)):
            i,j=tri[a],tri[b]
            if (d[i]>0)!=(d[j]>0): k=tuple(sorted((un[i],un[j]))); pts.setdefault(k,(i,j,d[i]/(d[i]-d[j]))); e.append(k)
        if len(e)==2: seg.append(e)
    v={}
    for a,b in seg: v.setdefault(a,[]).append(b); v.setdefault(b,[]).append(a)
    lignes=[]; vu=set()
    for k in v:
        if k in vu: continue
        l=[k]; vu.add(k)
        while True:
            s=[q for q in v[l[-1]] if q not in vu]
            if not s: break
            l.append(s[0]); vu.add(s[0])
        if len(l)>12: lignes.append(np.array([Q[i]*(1-t)+Q[j]*t for i,j,t in(pts[q] for q in l)]))
    return lignes
def regulier(L,n,ferme):
    if ferme: L=np.r_[L,L[:1]]
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L[:,:3],axis=0),axis=1))]; t=np.linspace(0,s[-1],n,endpoint=not ferme); return np.stack([np.interp(t,s,L[:,k]) for k in range(L.shape[1])],1),s[-1]
sorties=dict(p=[],n=[],u=[],m=[],q=[],i=[]); nb=0
def ajoute(p,n,u,mat,q,i):
    global nb
    sorties["p"].append(p); sorties["n"].append(n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)); sorties["u"].append(u); sorties["m"].append(np.full(len(p),mat)); sorties["q"].append(q); sorties["i"].append(np.asarray(i).ravel()+nb); nb+=len(p)
HAUT=.0042; LARGE=.0105; EPAIS=.0021
def dehors(p,h):    # jamais dans la peau
    _,k=arbre.query(p,k=6); v=((p[:,None]-Pn[k])*Nn[k]).sum(-1).mean(1); nm=Nn[k].mean(1); nm/=np.linalg.norm(nm,axis=1,keepdims=True); return p+nm*np.maximum(h-v,0)[:,None]
def sangle(L,ferme,n,lisse,large=LARGE):
    L,long=regulier(L,n,ferme); mode="wrap" if ferme else "nearest"; L=doux(L,lisse,axis=0,mode=mode); p,nm=L[:,:3],L[:,3:6]; nm=nm/np.linalg.norm(nm,axis=1,keepdims=True)
    for _ in range(3): p=dehors(p,HAUT); p=doux(p,lisse*.7,axis=0,mode=mode)
    p=dehors(p,HAUT); t=(np.roll(p,-1,0)-np.roll(p,1,0)) if ferme else np.gradient(p,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); nm=nm-t*(nm*t).sum(1,keepdims=True); nm/=np.linalg.norm(nm,axis=1,keepdims=True); b=np.cross(t,nm)
    prof=[(-.5,-.6,-1,.2,0),(-.5,.55,-.75,.6,.04),(-.40,1,-.15,1,.12),(.40,1,.15,1,.88),(.5,.55,.75,.6,.96),(.5,-.6,1,.2,1)]; k=len(prof); pts=[];nn=[];uu=[]
    for x,h,nb_,nh,v in prof:
        q=p+b*x*large; q=dehors(q,HAUT*.9); q=doux(q,lisse*.4,axis=0,mode=mode); pts.append(q+nm*h*EPAIS); nn.append(b*nb_+nm*nh); uu.append(np.c_[np.arange(n)*long/n,np.full(n,v)])
    m=n if ferme else n-1; i=[]
    for a in range(m):
        c=(a+1)%n
        for j in range(k-1): i+=[(a+j*n,c+j*n,c+(j+1)*n),(a+j*n,c+(j+1)*n,a+(j+1)*n)]
    if ferme:   # la longueur ne recommence pas à zéro au milieu d'une maille
        pts=[np.r_[q,q[:1]] for q in pts]; nn=[np.r_[q,q[:1]] for q in nn]; uu=[np.r_[q,[[long,q[0,1]]]] for q in uu]; L=np.r_[L,L[:1]]; n+=1; i=[(a+j*n,a+1+j*n,a+1+(j+1)*n) for a in range(n-1) for j in range(k-1)]+[(a+j*n,a+1+(j+1)*n,a+(j+1)*n) for a in range(n-1) for j in range(k-1)]
    ajoute(np.concatenate(pts),np.concatenate(nn),np.concatenate(uu),0,np.tile(L[:,6:],(k,1)),i); return p,nm,t,b,L
def anneau(c,ax,r,e,q,mat=1,aplati=1.,cote=None):       # anneau de métal : c centre, ax axe
    ax=ax/np.linalg.norm(ax); u=np.cross(ax,(0,1.,0) if cote is None else cote); u/=np.linalg.norm(u); v=np.cross(ax,u); a=np.linspace(0,2*np.pi,25); b=np.linspace(0,2*np.pi,9); p=[];n=[]
    for x in b: d=np.cos(a)[:,None]*u+np.sin(a)[:,None]*v*aplati; w=d*np.cos(x)+ax*np.sin(x); p.append(c+d*r+w*e); n.append(w)
    i=[]
    for k in range(8):
        for j in range(24): i+=[(k*25+j,k*25+j+1,k*25+j+26),(k*25+j,k*25+j+26,k*25+j+25)]
    ajoute(np.concatenate(p),np.concatenate(n),np.zeros((225,2)),mat,np.tile(q,(225,1)),i)
def pastille(c,ax,r,e,q,mat):       # médaille ronde
    ax=ax/np.linalg.norm(ax); u=np.cross(ax,(0,0,1.) if abs(ax[2])<.9 else(1.,0,0)); u/=np.linalg.norm(u); v=np.cross(ax,u); a=np.linspace(0,2*np.pi,25); d=np.cos(a)[:,None]*u+np.sin(a)[:,None]*v; p=[];n=[];uv=[]
    for x,h,nr,nh in((0,-1,0,-1),(.88,-1,.1,-1),(1,-.4,1,-.3),(1,.4,1,.3),(.88,1,.1,1),(0,1,0,1)): p.append(c+d*r*x+ax*h*e); n.append(d*nr+ax*nh); uv.append(np.c_[np.cos(a),np.sin(a)]*x)
    i=[]
    for k in range(5):
        for j in range(24): i+=[(k*25+j,k*25+j+1,k*25+j+26),(k*25+j,k*25+j+26,k*25+j+25)]
    ajoute(np.concatenate(p),np.concatenate(n),np.concatenate(uv),mat,np.tile(q,(150,1)),i)
def boucle(c,nm,t,b,q,l=.0085,h=.0085,e=.0013):         # petite boucle carrée
    for x,y,dx,dy in((-1,0,.18,1),(1,0,.18,1),(0,-1,1,.18),(0,1,1,.18)):
        o=c+t*x*l*.82+b*y*h*.82; a,bb,cc=t*l*dx,b*h*dy,nm*e; p=[];n=[];i=[]
        for ax,u,v in((cc,a,bb),(a,bb,cc),(-a,cc,bb),(bb,cc,a),(-bb,a,cc)):
            k=len(p); p+=[o+ax-u-v,o+ax+u-v,o+ax+u+v,o+ax-u+v]; n+=[ax/np.linalg.norm(ax)+.25*w/np.linalg.norm(w) for w in(-u-v,u-v,u+v,v-u)]; i+=[(k,k+1,k+2),(k,k+2,k+3)]
        p=np.array(p); i=np.array(i); n=np.array(n); g=np.cross(p[i[:,1]]-p[i[:,0]],p[i[:,2]]-p[i[:,0]]); z=(g*n[i[:,0]]).sum(1)<0; i[z]=i[z][:,[0,2,1]]; ajoute(p,n,np.zeros((len(p),2)),1,np.tile(q,(len(p),1)),i)
def ecrit(nom,attache,qa):
    Z={k:np.concatenate(v) for k,v in sorties.items()}; q=Z["q"]; w=q[:,:len(noms)]; o=np.argsort(-w,axis=1)[:,:8]; ww=np.take_along_axis(w,o,1); ww/=ww.sum(1,keepdims=True); f=q[:,len(noms):].reshape(len(q),-1,6); K=f.shape[1]
    tri=Z["i"].reshape(-1,3); g=np.cross(Z["p"][tri[:,1]]-Z["p"][tri[:,0]],Z["p"][tri[:,2]]-Z["p"][tri[:,0]]); s=(g*Z["n"][tri].mean(1)).sum(1)>0; tri[s]=tri[s][:,[0,2,1]]      # Godot : sens des aiguilles
    r=lambda a,n=6:np.round(a,n).ravel().tolist()
    json.dump(dict(p=r(Z["p"]),n=r(Z["n"],4),u=r(Z["u"],5),m=Z["m"].astype(int).tolist(),os=o.ravel().tolist(),w=r(ww,5),i=tri.ravel().tolist(),formes=[r(f[:,k,:3]) for k in range(K)],attache=attache.round(5).tolist(),attache_os=[noms[k] for k in np.argsort(-qa[:len(noms)])[:1]]),open(W+"../out/quartier/"+nom+LUI+".json","w"))
    print(nom,len(Z["p"]),"points",len(tri),"triangles, attache",attache.round(3),noms[int(np.argmax(qa[:len(noms)]))])
if __name__=="__main__":
    c1,c2=O["cou1"],O["cou2"]; axe=c2-c1; axe/=np.linalg.norm(axe)
    ou=json.load(open(W+"harnais_reglage.json")) if os.path.exists(W+"harnais_reglage.json") else {}
    cc=c1+axe*ou.get("cou",.004); na=axe+np.array((0,ou.get("cou_y",-.30),0)); l=coupe(cc,na); print("cou",[(len(x),np.ptp(x[:,:3],axis=0).round(3).tolist()) for x in l]); L1=max(l,key=len)
    coude=O["avantbras.L"]; cv=np.array((0,O["dos3"][1]-.04,coude[2]-ou.get("ventre",.030))); nv=np.array((0,ou.get("ventre_y",.22),1.)); l=coupe(cv,nv); print("ventre",[(len(x),np.ptp(x[:,:3],axis=0).round(3).tolist()) for x in l]); L2=max(l,key=lambda x:np.ptp(x[:,0]))
    R1=sangle(L1,True,72,2.2); R2=sangle(L2,True,84,2.2)
    l=max(coupe(np.array((.0004,0,0)),np.array((1.,0,0))),key=lambda x:np.ptp(x[:,2]))
    def entre(haut):
        a=R1[0][np.argmax(R1[0][:,1]*(1 if haut else -1)-abs(R1[0][:,0])*3)]; b=R2[0][np.argmax(R2[0][:,1]*(1 if haut else -1)-abs(R2[0][:,0])*3)]; i=np.argmin(np.linalg.norm(l[:,:3]-a,axis=1)); j=np.argmin(np.linalg.norm(l[:,:3]-b,axis=1)); k1=l[min(i,j):max(i,j)+1]; k2=np.r_[l[max(i,j):],l[:min(i,j)+1]]; return min((k1,k2),key=lambda k:np.linalg.norm(np.diff(k[:,:3],axis=0),axis=1).sum())
    for h in(True,False): s=entre(h); print("sangle",len(s),np.linalg.norm(np.diff(s[:,:3],axis=0),axis=1).sum().round(3)); sangle(s,False,26,1.6)
    def lieu(R,cle): k=np.argmax(cle(R[0],R[1])); return k,R[0][k],R[1][k],R[2][k],R[3][k],R[4][k,6:]
    k,p,nm,t,b,q=lieu(R2,lambda p,n:p[:,1]-abs(p[:,0])*3); attache=p+nm*.0125; anneau(p+nm*.0095,t,.0068,.00105,q,cote=nm); qa=q
    for R,x in((R1,.7),(R2,.6)): k,p,nm,t,b,q=lieu(R,lambda p,n:-abs(n[:,0]-x)-(n[:,1]<0)*2.); boucle(p+nm*(EPAIS+.0006),nm,t,b,q)
    k,p,nm,t,b,q=lieu(R1,lambda p,n:p[:,2]-abs(p[:,0])*3-p[:,1]*.6); anneau(p+nm*.0035+np.array((0,-.0085,.001)),np.array((1.,0,0)),.0040,.0007,q,cote=(0,0,1.)); pastille(p+nm*.0045+np.array((0,-.0215,.0015)),np.array((0,.10,1.)),.0098,.0011,q,2)
    ecrit("harnais",attache,qa)
