# Dernières retouches de la chair, posture par posture : le modèle dessiné (out/dessine.glb) est mis dans la posture, corrigé là où il se voit,
# puis la correction retourne dans la forme de peau. Rien d'autre ne bouge. Trois secondes : on peut juger, corriger, recommencer.
import os,sys,json,struct,numpy as np,ossature,postures as po,attaches,muscles,scipy.sparse as sp; from scipy.interpolate import CubicSpline; from scipy.spatial import cKDTree
W=os.path.dirname(os.path.abspath(__file__))+"/"; T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
A=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); B=ossature.os_corps(); po.charge(B)      # repère de l'atelier -> repère du jeu
def lisse(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class Modele:
    def __init__(s,f):
        b=open(f,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; s.J=json.loads(b[20:20+n]); D=b[28+n:]; s.v=[D[v.get("byteOffset",0):v.get("byteOffset",0)+v["byteLength"]] for v in s.J["bufferViews"]]; s.os=[s.J["nodes"][i]["name"] for i in s.J["skins"][0]["joints"]]
    def lit(s,i):
        a=s.J["accessors"][i]; k,t=NB[a["type"]],T[a["componentType"]]; X=np.frombuffer(s.v[a["bufferView"]],t,a["count"]*k,a.get("byteOffset",0)).reshape(-1,k).copy() if "bufferView" in a else np.zeros((a["count"],k),t)
        if "sparse" in a: q=a["sparse"]; X[np.frombuffer(s.v[q["indices"]["bufferView"]],T[q["indices"]["componentType"]],q["count"])]=np.frombuffer(s.v[q["values"]["bufferView"]],t,q["count"]*k).reshape(-1,k)
        return X
    def ecrit(s,i,X):      # une forme : seulement les points qui bougent
        a=s.J["accessors"][i]; q=a["sparse"]; k=np.where(np.abs(X).max(1)>2e-5)[0].astype(np.uint32); x=X[k].astype(np.float32); q["count"]=len(k); q["indices"]["componentType"]=5125; s.v[q["indices"]["bufferView"]]=k.tobytes(); s.v[q["values"]["bufferView"]]=x.tobytes(); z=np.vstack([x,np.zeros((1,3),np.float32)]); a["min"],a["max"]=[float(c) for c in z.min(0)],[float(c) for c in z.max(0)]
    def forme(s,n):      # une forme de peau de plus, vide
        k=len(s.v); s.v+=[b"",b""]; s.J["bufferViews"]+=[{"buffer":0,"byteLength":0},{"buffer":0,"byteLength":0}]; s.J["accessors"].append({"componentType":5126,"count":n,"type":"VEC3","min":[0,0,0],"max":[0,0,0],"sparse":{"count":0,"indices":{"bufferView":k,"componentType":5125},"values":{"bufferView":k+1}}}); return len(s.J["accessors"])-1
    def range(s,f):
        o=0; bl=[]
        for v,d in zip(s.J["bufferViews"],s.v): v["byteOffset"],v["byteLength"]=o,len(d); d=bytes(d)+b"\0"*(-len(d)%4); bl.append(d); o+=len(d)
        s.J["buffers"]=[{"byteLength":o}]; t=json.dumps(s.J,separators=(",",":")).encode(); t+=b" "*(-len(t)%4); open(f,"wb").write(struct.pack("<III",0x46546C67,2,28+len(t)+o)+struct.pack("<II",len(t),0x4E4F534A)+t+struct.pack("<II",o,0x004E4942)+b"".join(bl))
def matrices(P,noms):      # de la peau au repos à la posture, dans le repère du jeu
    g=lambda k:k if k in P.R else "tete"; R=np.stack([P.R[g(k)] for k in noms]); H=np.stack([P.H[g(k)] for k in noms]); r=np.stack([np.array(B[g(k)][1],float) for k in noms]); t=H-np.einsum("bij,bj->bi",R,r); return muscles.complete(noms,np.einsum("ij,bjk,lk->bil",A,R,A),.1*t@A.T,lambda k:.1*A@np.array(B[k][1],float))
# ---------------- assis ----------------
# De face, sa largeur ne fait qu'augmenter du cou aux hanches : 1,08 tête au bas du cou, 1,30 au poitrail, 1,49 aux coudes, 1,59 aux cuisses
# (mesuré sur ses deux photos de face, et sur onze vrais chats assis de face). Hauteurs en mètres ; corps : le tronc et les cuisses, bras : la patte avant d'un seul tenant.
Y_=(.00,.04,.08,.12,.16,.20,.24,.28,.32,.36,.40,.44); CORPS=(1.10,1.15,1.18,1.18,1.18,1.22,1.27,1.20,1.05,.93,.97,1.); BRAS=(1.,1.,.995,.98,.95,.91,.87,.84,.82,.84,.95,1.)
courbe=lambda k:CubicSpline(Y_,k)
def assis(X,part,force=1.,cote=1.):
    """X : points dans la posture ; part(os...) : ce que ces os tiennent de chaque point. Rend les points à leur juste place."""
    x,y,z=X.T; h=np.clip(y,0,.44); kc=courbe(CORPS)(h); bras=np.maximum(lisse(part("epaule","avantbras","main","doigts"),.10,.75),lisse(z,-.10,.09)*lisse(y,.16,.28)); pied=part("meta","pied"); reste=(1-part("tete","oreille","oeil","paupH","paupB"))*(1-part(*["queue%d"%i for i in range(1,8)]))*(1-pied)
    k=(kc*np.where(kc>1,cote,1.)+(1-np.where(kc>1,cote,1.)))*(1-bras)+courbe(BRAS)(h)*bras; return np.c_[x*(1+(k-1)*reste*force),y,z]
def patte_fine(X,O,part,f=.90):      # l'avant-bras, un peu plus fin que dans la posture debout
    r=X.copy()
    for S in"LR":
        a,b=O["avantbras."+S],O["main."+S]; u=(b-a)/np.linalg.norm(b-a); h=(X-a)@u/np.linalg.norm(b-a); m=part("avantbras."+S,"main."+S)*lisse(h,.0,.45)*(1-lisse(h,1.,1.35)); p=a+np.outer((X-a)@u,u); r+=(X-p)*((f-1)*m)[:,None]
    return r
class Toile:      # la peau, points jumeaux recousus : qui touche qui
    def __init__(s,V,F):
        _,s.un,s.de=np.unique(np.round(V*1e5).astype(np.int64),axis=0,return_index=True,return_inverse=True); s.de=s.de.ravel(); s.F=s.de[F]; s.F=s.F[(s.F[:,0]!=s.F[:,1])&(s.F[:,1]!=s.F[:,2])&(s.F[:,0]!=s.F[:,2])]; n=len(s.un); e=np.concatenate([s.F[:,[0,1]],s.F[:,[1,2]],s.F[:,[2,0]]]); A_=sp.coo_matrix((np.ones(2*len(e)),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(n,n)).tocsr(); A_.data[:]=1; s.A=sp.diags(1/np.maximum(np.asarray(A_.sum(1)).ravel(),1))@A_
    def detend(s,X,m,tours,a=.62,b=-.60):      # les plis s'effacent, le volume reste
        x,k=X[s.un],m[s.un][:,None]
        for _ in range(tours):
            for c in(a,b): x=x+(s.A@x-x)*(c*k)
        return x[s.de]
    def normales(s,X): x=X[s.un]; f=np.cross(x[s.F[:,1]]-x[s.F[:,0]],x[s.F[:,2]]-x[s.F[:,0]]); n=np.zeros_like(x); [np.add.at(n,s.F[:,i],f) for i in range(3)]; return (n/np.maximum(np.linalg.norm(n,axis=1),1e-15)[:,None])[s.de]
def plis(X,part):      # où la peau se détend : ventre, flancs et cuisses ; ni les pattes, ni la tête, ni la queue
    return lisse(part("bassin","dos1","dos2","dos3","dos4","cuisse","jambe","omo"),.35,.85)*(1-lisse(part("epaule","avantbras","main","doigts"),.15,.5))*(1-part("meta","pied"))*(1-lisse(X[:,1],.24,.33))
def giron(X,part):      # et surtout là où le ventre se pose sur les cuisses : il y faisait un pli net
    return plis(X,part)*lisse(X[:,1],.08,.13)*(1-lisse(X[:,1],.20,.26))*lisse(X[:,2],-.13,-.02)
def tourne(a,b,n):      # n suit la rotation qui mène de a vers b
    c=np.cross(a,b); d=(a*b).sum(1)[:,None]; return n*d+np.cross(c,n)+c*(c*n).sum(1)[:,None]/np.maximum(1+d,.05)
FORMES=dict(assis=(lambda:po.make(po.ASSIS),1.,1.),toilette=(lambda:po.make(po.f_toilette(.5)),1.,1.),patte=(lambda:po.make(po.f_patte(.335)),1.,1.),frotte=(lambda:po.make(po.frotte()),1.,1.),soin=(lambda:po.make(po.AUTRES["soin"][0]),1.,.3),mi_assis=(lambda:attaches.Bouts(W+"src/mi_assis.npz"),.5,1.))
PIEDS=("tapi","campe","etire","soin","mi_assis")      # dans ces formes, la plante était tassée (le pied flottait de 2 cm) : c'est la posture qui le met au sol, pas sa peau
def retouche(M,noms=FORMES,dit=True):
    ordre=sorted((m for m in M.J["meshes"] if m.get("extras",{}).get("targetNames")),key=lambda m:m["name"]!="Wisti"); trace={}      # la peau d'abord : le poil la suit
    for m in ordre:
        cibles=m["extras"]["targetNames"]; peau=m["name"]=="Wisti"
        p=m["primitives"][0]; a=p["attributes"]; w=np.concatenate([M.lit(a["WEIGHTS_%d"%k]) for k in(0,1)],1).astype(float); w/=np.maximum(w.sum(1),1e-9)[:,None]; j=np.concatenate([M.lit(a["JOINTS_%d"%k]) for k in(0,1)],1).astype(int); V=M.lit(a["POSITION"]).astype(float); N=M.lit(a["NORMAL"]).astype(float)
        part=lambda *q:(w*np.array([o in q or o.split(".")[0] in q for o in M.os])[j]).sum(1); plante=lisse(part("pied","doigts"),.25,.75)[:,None]
        if peau: toile=Toile(V,M.lit(p["indices"]).reshape(-1,3).astype(int)); arbre=cKDTree(V)
        else: d,pres=arbre.query(V,k=4); g=1/np.maximum(d,5e-4)**2; g/=g.sum(1)[:,None]
        for n in PIEDS: i=p["targets"][cibles.index(n)]; M.ecrit(i["POSITION"],M.lit(i["POSITION"])*(1-plante)); M.ecrit(i["NORMAL"],M.lit(i["NORMAL"])*(1-plante))
        for n in noms:
            pose,force,cote=FORMES[n]; P=pose(); R,t=matrices(P,M.os); L=np.einsum("vk,vkij->vij",w,R[j]); c=np.einsum("vk,vkj->vj",w,t[j]); O={k:.1*A@h for k,h in P.H.items()}; i=p["targets"][cibles.index(n)]
            D,E=M.lit(i["POSITION"]).astype(float),M.lit(i["NORMAL"]).astype(float); X=np.einsum("vij,vj->vi",L,V+D)+c; Y=patte_fine(assis(X,part,force,cote),O,part,1-.10*force)
            if peau: Z=toile.detend(toile.detend(Y,giron(Y,part),70,b=-.40),plis(Y,part),TOURS); trace[n]=(Z-Y,toile.normales(X),toile.normales(Z)); Y=Z
            else: Y=Y+(trace[n][0][pres]*g[...,None]).sum(1)
            inv=np.linalg.inv(L); D2=D+np.einsum("vij,vj->vi",inv,Y-X); q=np.einsum("vij,vj->vi",L,N+E); lon=np.linalg.norm(N+E,axis=1)[:,None]
            q=tourne(*(trace[n][1:] if peau else [(x[pres]*g[...,None]).sum(1) for x in trace[n][1:]]),q); q=np.einsum("vij,vj->vi",inv,q); q*=lon/np.maximum(np.linalg.norm(q,axis=1),1e-9)[:,None]      # la lumière voit la nouvelle forme
            bouge=np.linalg.norm(Y-X,axis=1)>2e-5; M.ecrit(i["POSITION"],np.where(bouge[:,None],D2,D)); M.ecrit(i["NORMAL"],np.where(bouge[:,None],q-N,E))
            if dit: print(m["name"],n,int(bouge.sum()),"points, jusqu'à %.1f mm"%(np.linalg.norm(Y-X,axis=1).max()*1000))
TOURS=int(os.environ.get("TOURS",24))
if __name__=="__main__": M=Modele(W+"out/dessine.glb"); retouche(M); M.range(W+"../modeles/wisti.glb"); print("wisti.glb",os.path.getsize(W+"../modeles/wisti.glb")//2**20,"Mo")
