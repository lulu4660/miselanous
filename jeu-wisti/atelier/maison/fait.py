"""Fabrique les meubles : une maille par modèle (maison/modeles/*.glb) et leur fiche (out/meubles/*.json), puis le catalogue (maison/meubles.json).
python3 fait.py [morceau de nom ...]   (rien : tout)"""
import json,os,sys,time,importlib,glob; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W); from formes import *; from formes import _creux
MOD=W+"../../maison/modeles/"; OUT=W+"../out/meubles/"; os.makedirs(OUT,exist_ok=True); os.makedirs(MOD,exist_ok=True)
MODULES=["ouvertures","assises","tables","rangements","lits","lumieres","plantes","decors","neige","jours","cuisine","bain","chats","litiere","rideaux","jardin_vert","jardin_dur","refuge"]
def tout():
    l=[]
    for n in MODULES:
        if os.path.exists(W+n+".py"): l+=importlib.import_module(n).liste()
    return l
SANS_BOITE={"papillons"}  # si fins et si épars : une boîte teinterait tout le mur derrière eux
def fabrique(d):
    np.random.seed(abs(hash(d["id"]))%2**31 if False else sum(map(ord,d["id"]))); m=d["fait"](); P,N,U,Z,ao,A,T=m.maille(72,sol=d.get("pose","sol")=="sol"); C=np.stack([(Z*32+16),ao*255,np.clip(A,0,1)*255,np.full(len(Z),255)],1).clip(0,255); q=soude(P,N,U,C,T); ecrit_glb(MOD+d["id"]+".glb",*q); mn,mx=P.min(0),P.max(0); E=m.etendue()
    if len(E): mn,mx=np.minimum(mn,E.min(0)),np.maximum(mx,E.max(0))
    f={k:v for k,v in d.items() if k!="fait"}; f.update(taille=[round(float(x),3) for x in mx-mn],coin=[round(float(x),3) for x in mn],tris=len(q[4]),boites=m.boites,places=m.places,dessus=m.dessus,lampes=m.lampes,**m.plus)
    # ce que la lumière en sait : une couleur par boîte, prise à la surface qui domine
    a,b,c=(P[T[:,i]] for i in range(3)); s=np.linalg.norm(np.cross(b-a,c-a),axis=1)/2; z=Z[T[:,0]].astype(int); g=(a+b+c)/3
    for k in f["boites"]:
        x,y,w,hx,hy,hz,an=k["b"]; e=g-(x,y,w); an=math.radians(an); e=np.stack([e[:,0]*math.cos(an)-e[:,2]*math.sin(an),e[:,1],e[:,0]*math.sin(an)+e[:,2]*math.cos(an)],1); i=(np.abs(e)<=np.array([hx,hy,hz])+.03).all(1); k.setdefault("zone",int(np.bincount(z[i],s[i]).argmax()) if i.any() else 0)
    if d.get("pose","sol") in("sol","dessus"): f["empreinte"]=empreinte(d["id"],P,T,P.min(0),P.max(0))
    if d["id"] in SANS_BOITE: f["boites"]=[]
    json.dump(f,open(OUT+d["id"]+".json","w"),ensure_ascii=False); return f
CASE=64; BORD=.14
def empreinte(i,P,T,mn,mx):
    """L'ombre au pied du meuble, vue de dessus : des rayons lancés du sol vers le haut, pas plus loin que 35 cm."""
    x0,z0,x1,z1=mn[0]-BORD,mn[2]-BORD,mx[0]+BORD,mx[2]+BORD; k=max(x1-x0,z1-z0); nx,nz=(max(8,round((CASE-2)*v/k)) for v in(x1-x0,z1-z0)); X,Z=np.meshgrid(x0+(np.arange(nx)+.5)/nx*(x1-x0),z0+(np.arange(nz)+.5)/nz*(z1-z0)); Q=np.stack([X.ravel(),np.full(X.size,mn[1] if mn[1]>-.02 else 0.),Z.ravel()],1)
    n=np.arange(72)+.5; y=1-n/72; q=np.sqrt(1-y*y); D=np.stack([q*np.cos(n*2.39996323),y,q*np.sin(n*2.39996323)],1); a,b,c=(P[T[:,j]] for j in range(3)); m=(len(a)+63)//64; lo=np.array([np.minimum(np.minimum(a[j*64:j*64+64],b[j*64:j*64+64]),c[j*64:j*64+64]).min(0) for j in range(m)]); hi=np.array([np.maximum(np.maximum(a[j*64:j*64+64],b[j*64:j*64+64]),c[j*64:j*64+64]).max(0) for j in range(m)])
    r=_creux(Q,np.tile([0.,1.,0.],(len(Q),1)),a,b,c,D,.35,False,lo,hi).reshape(nz,nx); im=np.ones((CASE,CASE)); im[1:nz+1,1:nx+1]=.12+.88*cv2.GaussianBlur(np.clip(r,0,1)**.8,(0,0),.5); np.save(OUT+i+".npy",(im*255).astype(np.uint8)); return dict(r=[round(float(v),3) for v in(x0,z0,x1,z1)],n=[nx,nz])
def catalogue():
    ordre=[d["id"] for d in tout()]; R={}
    for i in ordre+sorted(os.path.basename(f)[:-5] for f in glob.glob(OUT+"*.json")):
        p=OUT+i+".json"
        if i not in R and os.path.exists(p): d=json.load(open(p)); d.pop("id",None); R[i]=d
    E=[i for i in R if "empreinte" in R[i] and np.load(OUT+i+".npy").shape==(CASE,CASE)]; at=np.full((max(1,math.ceil(len(E)/16))*CASE,16*CASE),255,np.uint8)
    for k,i in enumerate(E): y,x=k//16*CASE,k%16*CASE; at[y:y+CASE,x:x+CASE]=np.load(OUT+i+".npy"); R[i]["empreinte"]["ou"]=[x+1,y+1]
    cv2.imwrite(W+"../../maison/empreintes.png",at)
    json.dump(R,open(W+"../../maison/meubles.json","w"),ensure_ascii=False,separators=(",",":")); import coussins; coussins.tout(); return R  # sans les hauteurs d'assise mesurées, ils flottent sur les canapés
if __name__=="__main__":
    t=time.time(); q=sys.argv[1:]; n=0; s=0
    for d in tout():
        if not q or any(x in d["id"] or x==d["rayon"] for x in q): f=fabrique(d); n+=1; s+=f["tris"]; print(d["id"],f["tris"],f["taille"],round(time.time()-t,1),flush=True)
    print(n,"meubles,",s,"triangles ;",len(catalogue()),"au catalogue")
