# Repeint la lumière à la gouache et range tout pour le jeu : python3 range.py lumiere|lampes|mailles   (puis range.gd, dans Godot)
import sys,os,json,numpy as np,cv2; W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W+"../piece"); O=W+"../out/quartier/"; D=W+"../../decor/quartier/"
from scipy.ndimage import distance_transform_edt as dist,gaussian_filter as flou
def humeur(L):      # l'ombre glisse vers le bleu-violet, la clarté vers le miel
    l=(L@np.array((.3,.59,.11),np.float32))[...,None]; t=np.clip(np.log2(np.maximum(l,.01)/.20)/3.+.5,0,1); teinte=np.array((.94,.92,1.16),np.float32)*(1-t)+np.array((1.04,1.0,.94),np.float32)*t; return (l*.15+L*.85)*teinte
rac=lambda a:np.sqrt(np.clip(a,0,1)); SM=2.9
def douces():      # les sondes : une moyenne et une pente par couleur, sans fuite des endroits clos
    z=np.load(O+"sondes_lum.npz"); cl=z["clos"]; cl[:,3]=cl[:,2]; i=dist(cl,return_distances=False,return_indices=True,sampling=(1,3,1))
    def pentes(L): L=np.stack([l[i[0],i[1],i[2]] for l in L]); L=flou(L,(0,.6,.3,.6,0)); moy=L.mean(0); pe=np.stack([(L[2*k]-L[2*k+1])/2 for k in range(3)],-1); return np.stack([np.concatenate([pe[...,c,:],moy[...,c:c+1]],-1) for c in range(L.shape[-1])]).transpose(0,2,1,3,4)
    return z,pentes
if sys.argv[1]=="lampes":      # la nuit : ce que donnent les réverbères et les fenêtres allumées, en blanc
    from pinceau import peint
    for nom,vers,T in(("sol","sol",(1000,800)),("grands","murs",(1024,1024))):
        q=cv2.medianBlur(np.nan_to_num(np.load(O+nom+"_lampes.npy").astype(np.float32)),5); H,L=q.shape
        if nom=="grands": n=cv2.dilate((cv2.blur(q,(9,9))<1e-5).astype(np.uint8),np.ones((3,3)))>0; i=dist(n,return_distances=False,return_indices=True); q=q[i[0],i[1]]
        q=np.sqrt(np.clip(cv2.GaussianBlur(q,(0,0),1.6)/2.4,0,1)); p=peint(np.dstack([q]*3),np.zeros((H,L),np.int32),[(10,3.4,1,0,.02,.02,.02),(5,3.4,.9,.02,.02,.02,.02)],np.full((H,L),.5,np.float32),graine=5,vague=.6)[...,0]; p=cv2.resize(np.clip(p,0,1),T,interpolation=cv2.INTER_AREA); os.makedirs(D+"heures",exist_ok=True); cv2.imwrite(D+"heures/%s_lampes.png"%vers,(p*255+.5).astype(np.uint8)); print(nom,p.shape,p.mean().round(3),p.max().round(2))
    z,pentes=douces(); a=pentes(np.load(O+"sondes_lampes.npz")["jour"].astype(np.float32).mean(-1,keepdims=True)); a.astype(np.float32).tofile(O+"sondes_lampes.bin"); print("sondes",a.shape,a[...,3].mean().round(4),a[...,3].max().round(3))
elif sys.argv[1]=="lumiere":
    from pinceau import peint
    for nom,T in(("sol",(2000,1600)),("grands",(2048,2048))):
        z=np.load(O+nom+"_lum.npz"); J=np.nan_to_num(z["jour"].astype(np.float32)); S=np.nan_to_num(z["soleil"].astype(np.float32)); J=np.dstack([cv2.medianBlur(J[...,k],5) for k in range(3)]); H,L=J.shape[:2]; num=np.zeros((H,L),np.int32)
        if nom=="grands":      # chaque panneau est peint pour lui : le pinceau ne déborde pas
            d=np.load(O+"dur.npz"); l=d["L"]; k=l[:,0,0]>=0; from pinceau import remplit; u=l[k].astype(np.float64); u[...,1]=1-u[...,1]; q=np.repeat(np.arange(k.sum()//2),2) if False else np.zeros(k.sum(),np.int32); g=(np.round(u[:,0]*4096).astype(int)); q=np.arange(k.sum())//2; num=remplit(u,q.astype(np.int32),H,L); i=dist(num<0,return_distances=False,return_indices=True); num=num[i[0],i[1]]
        if nom=="grands":      # sous un volet ou un cadre il fait noir : on y prolonge la lumière d'à côté, sinon une tache dépasse
            l=J@np.array((.3,.59,.11),np.float32); m=cv2.blur(l*(l>.012),(61,61))/np.maximum(cv2.blur((l>.012).astype(np.float32),(61,61)),.02); noir=cv2.dilate((l<m*.50).astype(np.uint8),np.ones((7,7)))>0
            i=dist(noir,return_distances=False,return_indices=True); f=J[i[0],i[1]]; J=np.where(noir[...,None],cv2.GaussianBlur(f,(0,0),3),J); print("caché",noir.mean().round(3))
        q=rac(humeur(cv2.GaussianBlur(J,(0,0),1.1) if nom=="sol" else J)); p=peint(q,num,[(10,3.4,1,0,.03,.03,.03),(5,3.4,.9,.02,.03,.03,.03),(2.6,3.,.85,.05,.02,.02,.02)],np.full((H,L),.5,np.float32),graine=5,vague=.6); p=cv2.resize(np.clip(p,0,1),T,interpolation=cv2.INTER_CUBIC); a=np.dstack([p[...,::-1],rac(cv2.GaussianBlur(S,(0,0),.8)/SM)]); cv2.imwrite(D+{"sol":"sol","grands":"murs"}[nom]+"_lumiere.png",(np.clip(a,0,1)*255+.5).astype(np.uint8)); print(nom,a.shape)
    a=cv2.imread(D+"libre.png"); z=np.load(O+"sol_lum.npz")["soleil"]; a[...,1]=(np.clip(cv2.resize(np.nan_to_num(z.astype(np.float32)),(a.shape[1],a.shape[0]),interpolation=cv2.INTER_AREA)/1.346,0,1)*255).astype(np.uint8); cv2.imwrite(D+"libre.png",a)      # libre.png : place (rouge), soleil (vert), vue dégagée (bleu)
else:
    sortie=[]; f=open(O+"mailles.bin","wb")
    def ecrit(genre,nom,**k):
        e={"genre":genre,"nom":nom}
        for c,a in k.items(): a=np.asarray(a); a=a.astype(np.int32 if a.dtype.kind in "iu" else np.float32); e[c]=[f.tell(),a.size]; f.write(a.tobytes())
        sortie.append(e)
    # ---- le dur : une surface par matière et par quartier de la carte
    z=np.load(O+"dur.npz"); P,N,U,T,M,L=[z[k] for k in "PNUTML"]; J=np.zeros((len(P),3,4),np.float32); q=np.load(O+"petits_lum.npz"); J[q["k"],:,:3]=rac(humeur(q["jour"].astype(np.float32))); J[q["k"],:,3]=rac(q["soleil"]/SM); g=P.mean(1); case=np.clip(((g[:,0]+20)/10).astype(int),0,3)+4*np.clip(((g[:,2]+16)/16).astype(int),0,1)
    v=M=="vitre"; m=P[v].reshape(-1,6,3).mean(1); T=T.copy(); T[v]=np.repeat((((np.sin(m[:,0]*12.9898+m[:,1]*78.233+m[:,2]*37.719)*43758.5453)%1<.66).astype(np.float32)),2)[:,None] if T.ndim==2 else 0      # COLOR d'une vitre : 1 si la pièce est allumée la nuit
    s=lambda c:np.where(c<.0031308,c*12.92,1.055*np.power(np.maximum(c,1e-9),1/2.4)-.055)
    for c in range(8):
        for m in sorted(set(M)):
            k=(M==m)&(case==c)
            if not k.any(): continue
            a=np.concatenate([P[k],N[k],U[k],np.broadcast_to(s(T[k])[:,None],P[k].shape),L[k],J[k]],-1).reshape(-1,17); cle=np.round(a[:,:13]*np.array([2000]*3+[60]*3+[2000]*2+[250]*3+[8192]*2)).astype(np.int64); _,i,inv=np.unique(cle,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); b=a[i].copy(); n=np.bincount(inv); b[:,13:]=np.stack([np.bincount(inv,a[:,13+j])/n for j in range(4)],1); t=inv.reshape(-1,3)[:,[0,2,1]]
            ecrit("dur","%s_%d"%(m,c),p=b[:,:3],n=b[:,3:6],u=b[:,6:8],c=np.c_[b[:,8:11],np.ones(len(b))],l=b[:,11:13],j=b[:,13:17],i=t.ravel())
    z=np.load(O+"sol.npz"); p=np.c_[z["P"][:,0],np.zeros(len(z["P"])),z["P"][:,1]]; t=z["T"].copy(); cr=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])[:,1]; t[cr>0]=t[cr>0][:,[0,2,1]]; ecrit("sol","sol",p=p,n=np.broadcast_to((0,1.,0),p.shape),i=t.ravel())
    # ---- les touffes de feuilles : quatre coins au même endroit, le jeu les tourne vers nous
    C=np.load(O+"cartes.npy"); q=np.load(O+"cartes_lum.npz"); j=np.c_[rac(humeur(q["jour"].astype(np.float32))),rac(q["soleil"]/2.865)]; r=np.random.default_rng(4).random(len(C)); e=np.array(((-1,-1),(1,-1),(1,1),(-1,1.))); case=np.clip(((C[:,0]+20)/10).astype(int),0,3)+4*np.clip(((C[:,2]+16)/16).astype(int),0,1)
    for c in range(8):
        k=np.nonzero(case==c)[0]; X=C[k]; n=len(k); co,si=np.cos(X[:,8]),np.sin(X[:,8]); m=np.sign(r[k]-.5)[:,None]; ex,ey=np.broadcast_to(e[:,0],(n,4))*m,np.broadcast_to(e[:,1],(n,4)); u=np.stack([(e[None,:,0]*.5+.5+(X[:,7:8]%2))/2,(.5-e[None,:,1]*.5+(X[:,7:8]//2))/2],-1); o=np.stack([(ex*co[:,None]-ey*si[:,None]),(ex*si[:,None]+ey*co[:,None])],-1)*X[:,6][:,None,None]*.62; f4=lambda a:np.repeat(a[:,None],4,1).reshape(-1,a.shape[-1]); b=np.arange(n)[:,None]*4
        ecrit("cartes","feuillage_%d"%c,p=f4(X[:,:3]),n=f4(X[:,3:6]),u=u.reshape(-1,2),l=o.reshape(-1,2),c=f4(np.c_[X[:,10],r[k],X[:,9]/8+.0625,np.ones(n)]),j=f4(j[k]),i=(b+np.array([[0,1,2,0,2,3]])).ravel())
    # ---- l'herbe et les fleurs, par carrés de cinq mètres
    X=np.load(O+"plantes.npy"); q=np.load(O+"plantes_lum.npz"); j=np.c_[rac(humeur(q["jour"].astype(np.float32))),rac(q["soleil"]/2.865)]; k=np.clip(((X[:,0]+20)/5).astype(int),0,7)+8*np.clip(((X[:,2]+16)/5.34).astype(int),0,5); r=np.random.default_rng(5); X=np.c_[X,r.random(len(X))]
    for c in range(48):
        i=np.nonzero(k==c)[0]
        if not len(i): continue
        i=i[np.argsort((X[i,5]<3).astype(float)+r.random(len(i))*.9)]; x=X[i]; c_,s_=np.cos(x[:,3])*x[:,4],np.sin(x[:,3])*x[:,4]; o=np.zeros(len(i)); T_=np.stack([c_,o,s_,x[:,0], o,x[:,4],o,x[:,1], -s_,o,c_,x[:,2]],1); ecrit("plantes","plantes_%d"%c,b=np.concatenate([T_,j[i],np.stack([x[:,5],x[:,8],x[:,4],(x[:,1]>.2).astype(float)],1)],1))
    f.close(); json.dump(sortie,open(O+"mailles.json","w"))
    z,pentes=douces(); a=pentes(humeur(z["jour"].astype(np.float32))).astype(np.float16); a.tofile(O+"sondes.bin"); print("mailles",len(sortie),os.path.getsize(O+"mailles.bin")//1024,"Ko ; sondes",a.shape)
