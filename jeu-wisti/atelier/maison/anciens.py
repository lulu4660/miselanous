"""Les meubles du tout premier salon, peints à la main dans Blender : on les sépare, on les remet droits, et l'on regroupe leurs
peintures dans une seule image (maison/images/salon.webp). Chacun garde sa forme et ses couleurs d'origine. (à lancer seul : python3 anciens.py)"""
import json,struct,os,math,sys; import numpy as np,cv2
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W); from formes import _creux; import fait
DECOR=W+"../../decor/"; OUT=fait.OUT; MOD=fait.MOD
# nom, prix, rayon, pose, de quelles mailles, dans quelle boîte (x0,y0,z0,x1,y1,z1), sauf où, places, dessus, lampe
P=[
 dict(id="ancien_fauteuil",nom="Le fauteuil de la maison",rayon="assises",prix=240,boite=(1.0,0,-.70,2.3,1.2,.48),sauf=[(1.80,0,-1.2,2.4,1.6,-.64)],droit=True),
 dict(id="ancien_buffet",nom="Le buffet de la maison",rayon="rangements",prix=260,boite=(.40,0,-1.95,2.45,.556,-1.46)),
 dict(id="ancienne_lampe",nom="Le lampadaire de la maison",rayon="lumieres",prix=80,boite=(1.80,0,-1.12,2.32,1.6,-.60)),
 dict(id="ancienne_table",nom="Le guéridon de la maison",rayon="tables",prix=85,boite=(-2.30,0,-.75,-1.80,.525,-.15)),
 dict(id="anciennes_pelotes",nom="Corbeille de pelotes",rayon="decors",prix=25,pose="dessus",boite=(-2.20,.515,-.66,-1.93,.76,-.37)),
 dict(id="ancien_coussin",nom="Le coussin rayé",rayon="decors",prix=25,boite=(-.64,0,-1.86,-.08,.46,-1.54)),
 dict(id="ancienne_lanterne",nom="La lanterne",rayon="lumieres",prix=30,boite=(-.67,0,-1.43,-.37,.31,-1.13)),
 dict(id="ancienne_plante",nom="La grande plante",rayon="plantes",prix=130,boite=(-2.30,0,-1.80,-1.50,1.5,-1.00)),
 dict(id="ancien_pot",nom="La plante du pot orange",rayon="plantes",prix=70,boite=(.10,0,-1.72,.90,.85,-1.05),sauf=[(.0,.1,-1.54,2.5,.53,-1.49)]),
 dict(id="ancienne_coupelle",nom="Petite coupelle",rayon="decors",prix=8,boite=(.10,0,-1.81,.32,.2,-1.59)),
 dict(id="ancien_vase",nom="Le vase jaune",rayon="decors",prix=20,pose="dessus",boite=(.99,.545,-1.86,1.17,.90,-1.66)),
 dict(id="ancien_bouquet",nom="Le bouquet de boules jaunes",rayon="plantes",prix=30,pose="dessus",boite=(.74,.545,-1.82,1.03,1.25,-1.55)),
 dict(id="anciens_livres",nom="Les livres de la maison",rayon="decors",prix=12,pose="dessus",boite=(.46,.545,-1.84,.755,.95,-1.55)),
 dict(id="ancien_globe",nom="La lampe ronde",rayon="lumieres",prix=45,pose="dessus",boite=(2.08,.545,-1.86,2.40,.85,-1.56)),
 dict(id="ancien_tableau",nom="Le tableau du salon",rayon="decors",prix=50,pose="mur",boite=(1.03,.80,-2.0,1.87,1.95,-1.93)),
 dict(id="ancienne_frise",nom="La petite guirlande",rayon="decors",prix=15,pose="mur",boite=(.08,.95,-2.0,1.06,1.60,-1.93)),
]
def lit(nom):
    b=open(DECOR+nom,"rb").read(); l=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+l]); B=b[28+l:]
    def acc(i): a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0); n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]; t={5126:"<f4",5123:"<u2",5125:"<u4"}[a["componentType"]]; return np.frombuffer(B,t,a["count"]*n,o).reshape(-1,n)
    return [(m["name"],*(acc(m["primitives"][0]["attributes"][k]).astype(float) for k in("POSITION","NORMAL","TEXCOORD_0")),acc(m["primitives"][0]["indices"]).reshape(-1,3).astype(int)) for m in j["meshes"]]
def morceaux(P_,T,eps=4000):
    k=np.round(P_*eps).astype(np.int64); _,q=np.unique(k,axis=0,return_inverse=True); q=q.reshape(-1); t=q[T]; n=q.max()+1; g=coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),(n,n)); c,la=connected_components(g,False); return c,la[q]
def ilots(U,T): return morceaux(np.concatenate([U,np.zeros((len(U),1))],1),T,40000)
def ecrit(chemin,P_,N,U,U2,C,T):
    I=T.astype("<u2" if len(P_)<65536 else "<u4").reshape(-1); B=b""; vues=[]; acc=[]
    for a,ct,ty,cible,n in((P_.astype("<f4"),5126,"VEC3",34962,0),(N.astype("<f4"),5126,"VEC3",34962,0),(U.astype("<f4"),5126,"VEC2",34962,0),(U2.astype("<f4"),5126,"VEC2",34962,0),(C.astype(np.uint8),5121,"VEC4",34962,1),(I,5123 if I.dtype==np.dtype("<u2") else 5125,"SCALAR",34963,0)):
        d=a.tobytes(); vues.append(dict(buffer=0,byteOffset=len(B),byteLength=len(d),target=cible)); q=dict(bufferView=len(vues)-1,componentType=ct,count=len(a),type=ty)
        if n: q["normalized"]=True
        if not acc: q["min"]=[float(x) for x in P_.min(0)]; q["max"]=[float(x) for x in P_.max(0)]
        acc.append(q); B+=d+b"\0"*((4-len(d)%4)%4)
    j=dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name="Meuble")],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,TEXCOORD_1=3,COLOR_0=4),indices=5)])],accessors=acc,bufferViews=vues,buffers=[dict(byteLength=len(B))]); t=json.dumps(j,separators=(",",":")).encode(); t+=b" "*((4-len(t)%4)%4)
    open(chemin,"wb").write(struct.pack("<III",0x46546C67,2,28+len(t)+len(B))+struct.pack("<II",len(t),0x4E4F534A)+t+struct.pack("<II",len(B),0x004E4942)+B)
if __name__=="__main__":
    I1=cv2.imread(DECOR+"meubles.png"); I2=cv2.imread(DECOR+"feuilles.png"); L=[(n,p,no,u,t,0) for n,p,no,u,t in lit("meubles.glb")]+[(n,p,no,u,t,1) for n,p,no,u,t in lit("vives.glb") if "Feuilles" in n]; C=[]
    for n,p,no,u,t,im in L:
        c,la=morceaux(p,t); 
        for i in range(c): k=la==i; C.append((p[k].min(0),p[k].max(0),L.index(next(x for x in L if x[1] is p)),t[la[t[:,0]]==i]))
    dans=lambda a,b,q,e=.02:all(a[i]>=q[i]-e and b[i]<=q[i+3]+e for i in range(3)); R=[]
    for d in P:
        V=[c for c in C if dans(c[0],c[1],d["boite"]) and not any(dans(c[0],c[1],s) for s in d.get("sauf",[]))]
        if d["id"]=="ancien_buffet": V=[c for c in V if c[0][0]>.42]
        V=[c for c in V if not (d["id"] in("ancien_pot",) and c[1][2]<-1.60 and c[1][1]<.06)]; assert V,d["id"]; Q=[]
        for a,b,l,t in V: n,p,no,u,_,im=L[l]; o=np.unique(t); r=np.full(len(p),-1); r[o]=range(len(o)); Q.append((p[o],no[o],u[o],np.full(len(o),im),r[t]))
        b=0; X=[]
        for q in Q: X.append(q[4]+b); b+=len(q[0])
        R.append([d]+[np.concatenate([q[i] for q in Q]) for i in range(4)]+[np.concatenate(X)])
    # une seule image pour tous : chaque îlot de peinture est recopié à une nouvelle place
    rect={}; 
    for r,(d,p,no,u,im,t) in enumerate(R):
        c,la=ilots(u+im[:,None]*3,t)
        for i in range(c): k=la==i; J=I2 if im[k][0] else I1; h,w=J.shape[:2]; a=np.floor(u[k].min(0)*(w,h)).astype(int)-3; b=np.ceil(u[k].max(0)*(w,h)).astype(int)+4; rect[r,i]=[int(im[k][0]),a,b-a,None]
        R[r].append(la)
    vus={}; LARGE=4096; x=y=ligne=0
    for k in sorted(rect,key=lambda k:-rect[k][2][1]):
        im,a,s,_=rect[k]; q=(im,*a,*s)
        if q in vus: rect[k][3]=vus[q]; continue
        if x+s[0]>LARGE: x=0; y+=ligne; ligne=0
        ligne=max(ligne,int(s[1])); rect[k][3]=(x,y); vus[q]=(x,y); x+=int(s[0])
    H=math.ceil((y+ligne)/256)*256; print("image",LARGE,H,len(vus),"îlots"); A=np.zeros((H,LARGE,3),np.uint8); A[:]=(90,120,150)
    for (im,ax,ay,w,h),(x,y) in vus.items(): J=I2 if im else I1; yy=np.clip(np.arange(ay,ay+h),0,J.shape[0]-1); xx=np.clip(np.arange(ax,ax+w),0,J.shape[1]-1); A[y:y+h,x:x+w]=J[np.ix_(yy,xx)]
    A8=cv2.resize(A,(LARGE*3//4,H*3//4),interpolation=cv2.INTER_AREA); os.makedirs(W+"../../maison/images",exist_ok=True); lin=(A[...,::-1]/255.)**2.2
    i_=np.arange(72)+.5; yy=1-2*i_/72; q_=np.sqrt(1-yy*yy); D=np.stack([q_*np.cos(i_*2.39996323),yy,q_*np.sin(i_*2.39996323)],1); fiches={}
    for r,(d,p,no,u,im,t,la) in enumerate(R):
        v=np.zeros_like(u)
        for i in range(la.max()+1): k=la==i; q=rect[r,i]; J=I2 if q[0] else I1; v[k]=(u[k]*(J.shape[1],J.shape[0])-q[1]+q[3])/(LARGE,H)
        mur=d.get("pose")=="mur"; a=0.
        if d.get("droit"):
            a=math.atan2(-.843,.538); R_=np.array([[math.cos(a),0,math.sin(a)],[0,1,0],[-math.sin(a),0,math.cos(a)]]) # il regardait la fenêtre : on le remet de face
            p=p@R_; no=no@R_
        mn,mx=p.min(0),p.max(0); o=np.array([(mn[0]+mx[0])/2,0 if d.get("pose","sol")=="sol" else mn[1],-2.0 if mur else (mn[2]+mx[2])/2]); 
        if mur: o[1]=(mn[1]+mx[1])/2
        p=p-o; oo=o@R_.T if a else o; d["avant"]=dict(x=round(float(oo[0]),3),y=round(float(oo[1]),3),z=round(float(oo[2]),3),a=round(a,4))
        A_,B_,C_=(p[t[:,i]] for i in range(3)); m=(len(t)+63)//64; lo=np.array([np.minimum(np.minimum(A_[k*64:k*64+64],B_[k*64:k*64+64]),C_[k*64:k*64+64]).min(0) for k in range(m)]); hi=np.array([np.maximum(np.maximum(A_[k*64:k*64+64],B_[k*64:k*64+64]),C_[k*64:k*64+64]).max(0) for k in range(m)])
        n2=no/np.maximum(np.linalg.norm(no,axis=1,keepdims=True),1e-9); ao=_creux(p,n2,A_,B_,C_,D,.55,d.get("pose","sol")=="sol",lo,hi); feu=im>0; ao[feu]=.45+.55*ao[feu]
        zone=np.zeros(len(p)); 
        if d["id"]=="ancienne_lampe": zone[p[:,1]>1.18]=1
        if d["id"]=="ancien_globe": zone[p[:,1]>.045]=1
        if d["id"]=="ancienne_lanterne": q=np.hypot(p[:,0],p[:,2]); zone[(q<.045)&(p[:,1]>.012)&(p[:,1]<.13)]=1
        uv=np.stack([p[:,0]*.9+p[:,2]*.6,p[:,1]+p[:,2]*.3],1); C8=np.stack([zone*32+16,ao*255,np.zeros(len(p)),np.full(len(p),255)],1).clip(0,255); ecrit(MOD+d["id"]+".glb",p,n2,uv,v,C8,t)
        g=(v[t].mean(1)*(LARGE,H)).astype(int).clip(0,[LARGE-1,H-1]); s=np.linalg.norm(np.cross(B_-A_,C_-A_),axis=1); moy=(lin[g[:,1],g[:,0]]*s[:,None]).sum(0)/s.sum()
        mn,mx=p.min(0),p.max(0); f=dict(nom=d["nom"],rayon=d["rayon"],prix=d["prix"],couleurs=[],zones=[[0,0],[0,0,1.6 if d["id"]!="ancienne_lanterne" else 2.4]],pose=d.get("pose","sol"),image="res://maison/images/salon.webp",moyenne=[round(float(q),3) for q in moy],taille=[round(float(q),3) for q in mx-mn],coin=[round(float(q),3) for q in mn],tris=len(t),boites=[],places=[],dessus=[],lampes=[],avant=d["avant"])
        if mur: f["y"]=round(float(o[1]),3)
        if not mur: f["empreinte"]=fait.empreinte(d["id"],p,t,mn,mx)
        fiches[d["id"]]=(f,p); print(d["id"],len(t),f["taille"],f["coin"],d["avant"])
    def b(i,*q,**k): fiches[i][0]["boites"].append(dict(b=[round(v,3) for v in((q[0]+q[3])/2,(q[1]+q[4])/2,(q[2]+q[5])/2,(q[3]-q[0])/2,(q[4]-q[1])/2,(q[5]-q[2])/2,0)],zone=0,**k))
    for i,(f,p) in fiches.items():
        x0,y0,z0=f["coin"]; x1,y1,z1=(a+b_ for a,b_ in zip(f["coin"],f["taille"]))
        if i=="ancien_fauteuil": b(i,x0+.03,0,z0+.04,x1-.03,.52,z1-.05); b(i,x0+.10,.52,z0+.02,x1-.10,1.02,z0+.26); b(i,x0,.40,z0+.15,x0+.16,.64,z1-.14); b(i,x1-.16,.40,z0+.15,x1,.64,z1-.14); f["places"]=[dict(genre="mou",y=.53,r=[-.26,-.10,.26,.36])]
        elif i=="ancien_buffet": b(i,x0,0,z0,x1,.541,z1); f["dessus"]=[[.541,x0+.03,z0+.03,x1-.03,z1-.02]]
        elif i=="ancienne_lampe": b(i,-.15,0,-.15,.15,.04,.15); b(i,-.02,0,-.02,.02,1.25,.02); b(i,-.18,1.24,-.18,.18,1.50,.18,vide=True); f["lampes"]=[dict(ou=[0,1.38,0],r=.05,force=1.,abat=1,couleur=(1.,.60,.30))]
        elif i=="ancienne_table": b(i,x0,.49,z0,x1,y1,z1); b(i,x0,.28,z0,x1,.34,z1); f["dessus"]=[[round(y1,3),x0+.03,z0+.03,x1-.03,z1-.03]]
        elif i=="ancien_globe": b(i,x0,0,z0,x1,y1,z1,vide=True); f["lampes"]=[dict(ou=[0,.12,0],r=.08,force=.5,abat=0,couleur=(1.,.60,.30))]
        elif i=="ancienne_lanterne": b(i,-.07,0,-.07,.07,.21,.07,vide=True); f["lampes"]=[dict(ou=[0,.10,0],r=.02,force=.28,abat=0,couleur=(1.,.55,.24),flamme=True)]
        elif i=="ancienne_plante": b(i,-.21,0,-.21,.21,.54,.21); b(i,-.22,.6,-.22,.22,1.25,.22,vide=True); f["feuillage"]=True
        elif i=="ancien_pot": q=p[p[:,1]<.25]; c=(q.min(0)+q.max(0))/2; b(i,c[0]-.2,0,c[2]-.2,c[0]+.2,.31,c[2]+.2); f["feuillage"]=True
        elif i=="ancien_coussin": b(i,x0+.02,0,z0+.05,x1-.02,.38,z1-.03); f["coussin"]=True
        else: b(i,x0,y0,z0,x1,y1,z1,vide=f["pose"]=="mur")
        json.dump(f,open(OUT+i+".json","w"),ensure_ascii=False)
    # le tapis aux poissons, en quatre couleurs que l'on peut changer
    T=cv2.imread(DECOR+"tapis.png")[...,::-1].astype(np.float32)/255; T=cv2.resize(T,(1536,1296),interpolation=cv2.INTER_AREA); K=np.array([[0xF3,0xE3,0xC4],[0xE0,0x66,0x56],[0xE8,0xAE,0x3E],[0x2C,0x80,0x8C]],np.float32)/255; lu=lambda c:c@np.array([.30,.59,.11],np.float32); f=T.reshape(-1,3); c=f/np.maximum(lu(f)[:,None],.05); kc=K/lu(K)[:,None]; e=((c[:,None]-kc)**2).sum(-1)+.35*(lu(f)[:,None]-lu(K))**2; w=np.exp(-e/.035); w/=np.maximum(w.sum(1,keepdims=True),1e-9); v=lu(f)/np.maximum(lu(w@K),.05); im=np.stack([np.clip(v*.5,0,1),w[:,1]+w[:,3],w[:,2]+w[:,3]],-1).reshape(1296,1536,3)
    cv2.imwrite(W+"../../maison/tapis/bancs.webp",(im[...,::-1]*255+.5).clip(0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,91]); q=json.load(open(W+"../out/revetements.json")); q["tapis/bancs"]=dict(metres=[2.46,2.08],franges=1); json.dump(q,open(W+"../out/revetements.json","w"),ensure_ascii=False)
    cv2.imwrite(W+"../../maison/images/salon.webp",A8,[cv2.IMWRITE_WEBP_QUALITY,93]); print(os.path.getsize(W+"../../maison/images/salon.webp")); print(len(fait.catalogue()),"au catalogue")
