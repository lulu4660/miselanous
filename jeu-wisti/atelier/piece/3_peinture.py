# Repeint à la gouache tout ce que 2_cuisson.py a calculé, et range le décor du jeu dans decor/.
# python3 3_peinture.py murs|meubles|coussin|feuilles|sols|jardin|reste   (meubles lumiere : la lumière seule)
# --heure matin|jour|soir|nuit|noire (lampes éteintes) : seulement la lumière de cette heure-là (heures.py), avec les mêmes coups de pinceau.
import os,sys,time,shutil,numpy as np,cv2; from pinceau import *; from jardin import h,fondu; from coutures import lisse,comble,maille,carte,Plat,rentre
W=os.path.dirname(os.path.abspath(__file__))+"/"; C=W+"../out/cuit/"; D=W+"../../decor/"; HEURE=sys.argv[sys.argv.index("--heure")+1] if "--heure" in sys.argv else None; sys.argv=[a for a in sys.argv if a not in("--heure",HEURE)]; quoi=sys.argv[1]; t0=time.time()
import heures
dit=lambda *a:print("PEINT",quoi,*a,round(time.time()-t0),"s",flush=True); LMAX,SMAX=4.,2.9
lis=lambda n:np.load(C+n+".npy").astype(np.float32)
clarte=lambda n:heures.clarte(n,HEURE) if HEURE else np.nan_to_num(lis(n+"_clarte"))[...,:3]
def direct(n,H=None,l=None):
    S=heures.soleil(n,HEURE) if HEURE else np.nan_to_num(lis(n+"_soleil")); return np.zeros((H,l),np.float32) if S is None else S[...,0]
DOUX=HEURE in("soir","nuit","noire")      # sans soleil franc, la lumière n'a rien de fin : des images deux fois plus petites suffisent
def range_(nom,a):
    if HEURE:
        r,e=os.path.splitext(nom); nom="heures/%s_%s%s"%(r,HEURE,e); os.makedirs(D+"heures",exist_ok=True)
        if DOUX and "_lumiere" in nom and quoi!="meubles": a=cv2.resize(a.astype(np.float32),(a.shape[1]//2,a.shape[0]//2),interpolation=cv2.INTER_AREA)
    a=(np.clip(a,0,1)*255+.5).astype(np.uint8); a=a[...,[2,1,0]+([3] if a.shape[2]==4 else [])]; cv2.imwrite(D+nom,a,[cv2.IMWRITE_PNG_COMPRESSION,7] if nom.endswith("png") else [cv2.IMWRITE_JPEG_QUALITY,93]); dit(nom,a.shape,os.path.getsize(D+nom)//1024,"Ko")
def humeur(L):      # l'ombre d'un peintre n'est jamais grise : elle glisse vers le bleu-violet, la clarté vers le miel
    l=(L@np.array((.3,.59,.11),np.float32))[...,None]; t=np.clip(np.log2(np.maximum(l,.01)/.16)/3.2+.5,0,1); teinte=np.array((.90,.93,1.22),np.float32)*(1-t)+np.array((1.05,1.0,.92),np.float32)*t; return (l*.12+L*.88)*teinte*(1.16-.16*t)
def cache(a,seuil,large):    # ce qui est caché (derrière un cadre, sous un pot) est noir : on y prolonge le bord, sinon le pinceau tire du noir dehors
    from scipy.ndimage import distance_transform_edt as dist,binary_dilation as gros,binary_opening as net
    noir=gros(net(a[...,:3].max(-1)<seuil,iterations=2),iterations=large); i=dist(noir,return_distances=False,return_indices=True); b=a[i[0],i[1]]; f=cv2.GaussianBlur(b,(0,0),3); return np.where(noir[...,None],f,a).astype(np.float32)
def lumiere(nom,sortie,num,defaut,couches,taille=None,graine=5,L=None):
    L=clarte(nom) if L is None else L; L=cache(L[...,:3].astype(np.float32),.035*(float(L.mean())/.223 if HEURE else 1.),9) if nom=="murs" else L; L=L[...,:3].astype(np.float32); S=direct(nom,*L.shape[:2])
    taille=taille or L.shape[1::-1]; L=cv2.resize(L,taille,interpolation=cv2.INTER_CUBIC) if L.shape[1::-1]!=taille else L; S=cv2.resize(S,taille,interpolation=cv2.INTER_AREA) if S.shape[1::-1]!=taille else S
    if num is None: num=np.zeros(L.shape[:2],np.int32)
    q=np.sqrt(np.clip(humeur(np.maximum(L,0)),0,LMAX)/LMAX); p=peint(q,num,couches,defaut,graine=graine,dit=True); p=np.dstack([np.clip(p,0,1),np.sqrt(np.clip(cv2.GaussianBlur(S,(0,0),.7)/SMAX,0,1))]); range_(sortie,bouche(p,num>=0) if (num<0).any() else p)
def directions(num):      # le sens naturel de chaque morceau : sa longueur
    y,x=np.nonzero(num>=0); n=num[y,x]; k=n.max()+1; c=np.maximum(np.bincount(n,minlength=k),1); mx,my=np.bincount(n,x,k)/c,np.bincount(n,y,k)/c; dx,dy=x-mx[n],y-my[n]; a,b,d=[np.bincount(n,q,k)/c for q in(dx*dx,dx*dy,dy*dy)]; an=.5*np.arctan2(2*b,a-d); r=np.zeros(num.shape,np.float32); r[y,x]=an[n]; return r
if quoi=="murs":
    H,L_=lis("murs_couleur").shape[:2]; num=((np.arange(H)*3//H)[:,None]*np.ones((1,L_),int)).astype(np.int32)
    if not HEURE:
        a=cache(srgb(lis("murs_couleur"))[...,:3].astype(np.float32),.05,3); rng=np.random.default_rng(1)
        b=[cv2.resize(cv2.GaussianBlur(rng.normal(size=(H//16,L_//16)).astype(np.float32),(0,0),s),(L_,H),interpolation=cv2.INTER_CUBIC) for s in(9,4)]; b=[x/x.std() for x in b]; a=a*(1+.022*b[0]+.014*b[1])[...,None]*(1+np.stack([.010*b[1],0*b[0],-.022*b[1]],-1))
        p=peint(a,num,[(40,3.8,1,0,.022,.030,.025),(20,3.8,.8,.010,.020,.026,.03),(8,3.4,.8,.05,.025,.02,.03)],np.full((H,L_),.9,np.float32),graine=3,vague=.9,dit=True); range_("murs.png",p)
    lumiere("murs","murs_lumiere.png",num[::2,::2],np.full((H//2,L_//2),1.1,np.float32),[(16,3.4,1,0,.03,.03,.03),(8,3.4,.85,.02,.03,.03,.03),(4,3.2,.8,.05,.02,.02,.02)])
    if not HEURE: shutil.copy(C+"murs.glb",D)
elif quoi=="meubles":
    z=np.load(C+"meubles_ilots.npz"); noms=[str(n) for n in z["noms"]]; seule=bool(HEURE) or sys.argv[2:]==["lumiere"]
    if not seule: a=srgb(lis("meubles_couleur")); N=a.shape[0]; num=remplit(z["uv"].astype(np.float64),z["ilot"].astype(np.int32),N,N); dit("morceaux",num.max()+1,"plein",(num>=0).mean().round(2)); d=directions(num); p=peint(a,num,[(20,4,1,0,.06,.06,.04),(10,4,.92,.03,.06,.06,.05),(5,3.8,.9,.085,.06,.05,.05),(2.6,3.4,.9,.17,.05,.03,.04)],d,graine=6,vague=.22,dit=True); dit("peint")
    if not seule: ar=np.load(C+"meubles_aretes.npy"); ar=ar[ar[:,4]>.004]; mat=remplit(z["uv"].astype(np.float64),z["matiere"].astype(np.int32),N//2,N//2); tissu=noms.index("raye"); mi=(ar[:,:2]+ar[:,2:4])/2; ar=ar[mat[np.clip(((1-mi[:,1])*N/2).astype(int),0,N//2-1),np.clip((mi[:,0]*N/2).astype(int),0,N//2-1)]!=tissu]; p=crayon(p,ar[:,:4],2,.62); p=bouche(np.clip(p,0,1),num>=0); range_("meubles.png",p);
    n2,mat=[remplit(z["uv"].astype(np.float64),z[q].astype(np.int32),2048,2048) for q in("ilot","matiere")]; L,x,y=comble(clarte("meubles"),C+"meubles.glb",np.isin(mat,[noms.index(q) for q in("blanc","side_table_01")])); dit("noirs",x,"comblés",y)
    if HEURE in("soir","nuit"):      # les lampes sont allumées : leur verre, leur papier et leur flamme brillent
        for q,v in heures.ALLUME.items():
            if q in noms: L[cv2.dilate((mat==noms.index(q)).astype(np.uint8),np.ones((3,3)))>0]=v
    lumiere("meubles","meubles_lumiere.png",n2,directions(n2),[(12,3.2,1,0,.035,.04,.03),(6,3.2,.9,.03,.035,.03,.03),(3,3.,.85,.07,.025,.02,.03)],L=L)
    if not HEURE: shutil.copy(C+"meubles.glb",D)
elif quoi=="coussin":      # après meubles : le tissu rayé, peint à plat, sans couture
    from scipy.ndimage import distance_transform_edt as dist; z=np.load(C+"meubles_ilots.npz"); P_,N_,U,I=maille(C+"meubles.glb"); t=[str(n) for n in z["noms"]].index("raye"); clair=lisse(clarte("meubles"),C+"meubles.glb",np.where(remplit(z["uv"].astype(np.float64),z["matiere"].astype(np.int32),2048,2048)==t,.040,0.))
    for nom,H,src,net,couches,g in(("meubles.png",4096,srgb(lis("meubles_couleur"))[...,:3],9,[(20,4,1,0,.06,.06,.04),(10,4,.92,.03,.06,.06,.05),(5,3.8,.9,.085,.06,.05,.05),(2.6,3.4,.9,.17,.05,.03,.04)],6),("meubles_lumiere.png",2048,np.sqrt(np.clip(humeur(np.maximum(clair,0)),0,LMAX)/LMAX),5,[(16,3.4,1,0,.03,.03,.03),(8,3.4,.9,.02,.03,.03,.03)],7)):
        if HEURE and "lumiere" not in nom: continue
        tout=remplit(z["uv"].astype(np.float64),z["matiere"].astype(np.int32),H,H); c,plein=carte(U.astype(np.float64),I,P_,N_,H); m=plein&(tout==t); s=Plat(c,m,900*H/4096); dit(nom,m.sum(),s.taille)
        plats=[np.clip(peint(p,np.zeros(s.taille,np.int32),couches,np.full(s.taille,.05,np.float32),graine=g+k,vague=.18),0,1) for k,p in enumerate(s.etale(src,net))]
        a=cv2.imread(D+("heures/meubles_lumiere_%s.png"%HEURE if HEURE else nom),-1); rvb=[2,1,0]+list(range(3,a.shape[2])); a=s.recoud(a[...,rvb].astype(np.float32)/255,plats); bord=(tout<0)|((tout==t)&~plein); i=dist(bord,return_distances=False,return_indices=True); v=bord&m[i[0],i[1]]; a[v,:3]=a[i[0][v],i[1][v],:3]; range_(nom,a)
    if not HEURE: dit("bords rentrés",rentre(C+"meubles.glb",D+"meubles.glb",np.ones(len(I),bool),1.7/4096))
elif quoi=="feuilles":
    r=[]
    for k in(0,1):
        a=np.load(C+"feuille%d.npy"%k).astype(np.float32); al=a[...,3]; n=np.where(al>.35,0,-1).astype(np.int32); n[n>=0]=cv2.connectedComponents((al>.35).astype(np.uint8))[1][n>=0]; c=bouche(a[...,:3],al>.6); c=np.clip(c*1.02,0,1); p=peint(c,n,[(18,3.6,1,0,.06,.07,.05),(9,3.6,.92,.05,.06,.06,.05),(4.5,3.4,.9,.11,.05,.05,.05),(2.4,3.2,.9,.18,.04,.03,.04)],directions(n),graine=k+2,vague=.3); bord=cv2.GaussianBlur((n>=0).astype(np.float32),(0,0),2.2); p=p*(1-.42*np.clip((.86-bord)/.4,0,1))[...,None]; r.append(np.dstack([bouche(np.clip(p,0,1),n>=0),cv2.GaussianBlur((n>=0).astype(np.float32),(0,0),1.1)]))
    range_("feuilles.png",np.hstack(r))
elif quoi=="sols":
    if not HEURE: from sols import parquet,tapis; range_("parquet.jpg",parquet()); range_("tapis.png",tapis())
    lumiere("sol","sol_lumiere.png",None,None,[(18,3.6,1,0,.03,.03,.03),(9,3.6,.85,.02,.03,.03,.03),(4,3.4,.85,.05,.02,.02,.02)],(2048,1963)); lumiere("tapis","tapis_lumiere.png",None,None,[(16,3.4,1,0,.02,.02,.02),(8,3.4,.9,.02,.02,.02,.02)],(1024,865))
elif quoi=="jardin":
    from jardin import vue,terrasse
    if sys.argv[2:]!=["terrasse"]: range_("jardin.jpg",np.vstack([vue(0,HEURE or "or"),vue(1,HEURE or "or")]))
    range_("terrasse.jpg",terrasse(HEURE or "or"))
elif quoi=="reste":
    P=heures.pano(HEURE) if HEURE else lis("pano")[...,:3]; dit("pano moyen",P.mean((0,1)).round(2))
    # sondes : lumière venue de six côtés -> une moyenne et une pente par couleur, rangées pour le jeu (nombres à virgule, 16 bits)
    z=np.load(C+"sondes.npz"); L=humeur(heures.sondes(HEURE) if HEURE else z["lum"].astype(np.float32)); clos=z["clos"]; from scipy.ndimage import distance_transform_edt as dist,gaussian_filter as g; i=dist(clos,return_distances=False,return_indices=True); L=np.stack([l[i[0],i[1],i[2]] for l in L]); L=g(L,(0,.35,.5,.5,0)); moy=L.mean(0); pente=np.stack([(L[2*k]-L[2*k+1])/2 for k in range(3)],-1)      # z,y,x,rvb,axe
    a=np.stack([np.concatenate([pente[...,c,:],moy[...,c:c+1]],-1) for c in range(3)]).astype(np.float16); dit("sondes",a.shape,"moyenne",moy.mean((0,1,2)).round(3))
    # la même vue pour ses yeux et pour son poil, tournée comme les ombreurs la lisent (la porte au milieu) ; pour le poil, sans les vitres ni les lampes, calculées à part
    tour=lambda P:np.roll(cv2.resize(P,(256,128),interpolation=cv2.INTER_AREA),128,1); T=tour(P); M=heures.sans_vitres(tour(heures.pano(HEURE,False) if HEURE else P),tour(lis("pano")[...,:3]))
    if not HEURE: cv2.imwrite(D+"salon.hdr",T[...,::-1]); cv2.imwrite(D+"murs.hdr",M[...,::-1])
    R=np.sqrt(np.clip(cv2.GaussianBlur(P,(0,0),1.2),0,8)/8); R=cv2.resize(R,(256,128),interpolation=cv2.INTER_AREA); M=cv2.resize(M,(128,64),interpolation=cv2.INTER_AREA); t=np.load(W+"../out/teintes.npz")
    t=np.stack([(t[q]*heures.HEURES[HEURE].get(q,0)) if HEURE and not(q=="or") else (t[q]*(heures.HEURES[HEURE].get("lune",0)/heures.OR) if HEURE else t[q]*float(q in("ciel","or"))) for q in("ciel","or","matin","midi","lampes")])
    np.concatenate([q.astype(np.float32).ravel() for q in(a,T,M,R,t)]).tofile(W+"../out/heure_%s.bin"%(HEURE or "or")); dit("rangé",a.size,T.size,M.size,R.size,t.round(2).tolist())
