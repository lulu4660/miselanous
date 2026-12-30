# Découpe Wisti et Bibou photographiés par marcheurs.gd, pour l'intro. python3 marcheurs.py wisti|bibou DOSSIER -> ../../prive/marche_*.png et assis_*.png
import sys,os,glob,numpy as np,cv2
ICI=os.path.dirname(os.path.abspath(__file__)); P=ICI+"/../../prive/"; qui,D=sys.argv[1:3]; W,H=440,330
def decoupe(n):
    """Le même chat sur fond noir et sur fond gris : ce que le gris ajoute dit ce qui est transparent."""
    a,b=(cv2.imread(f"{D}/{n}_{f}.png").astype(np.float32)/255 for f in("noir","gris")); g=b[2:20,2:20].reshape(-1,3).mean(0)-a[2:20,2:20].reshape(-1,3).mean(0)
    al=np.clip(1-((b-a)/g).mean(2),0,1); al[al<.02]=0; c=a/np.maximum(al,.02)[...,None]; return np.dstack([np.clip(c,0,1)*al[...,None],al])
def eclaire(L):
    """Pris à contre-jour, son blanc est gris : on le remonte jusqu'à un blanc crème. Le noir, lui, garde sa profondeur."""
    c=np.concatenate([x[x[...,3]>.95][:,:3] for x in L]); l=c.mean(1); b=np.percentile(c[l>np.percentile(l,99 if qui=="wisti" else 96)],60,axis=0); g=np.array([.86,.92,.96])/b if qui=="bibou" else np.full(3,1.35); print("gain",g.round(2)); r=[]
    for x in L: a=x[...,3:]; k=x[...,:3]/np.maximum(a,1/255); m=np.clip((k.mean(2,keepdims=True)-.06)/.14,0,1); k=k*(1.3*(1-m)+g*m); k=np.where(k>.8,.8+.2*np.tanh((k-.8)/.2),k); r.append(np.dstack([k*a,a]))
    return r
def reduit(x,w,h): x=cv2.resize(x,(w,h),interpolation=cv2.INTER_AREA); al=x[...,3:]; c=x[...,:3]/np.maximum(al,1/255); return np.dstack([c,al])
def ecrit(n,x): cv2.imwrite(P+n,(np.clip(x,0,1)*255+.5).astype(np.uint8)); print(n,x.shape)
L=eclaire([decoupe(f"pas_{k:02d}") for k in range(12)]); ecrit(f"marche_{qui}.png",np.vstack([np.hstack([reduit(x,W,H) for x in L[4*k:4*k+4]]) for k in range(3)]))
a,=eclaire([decoupe("assis")]); y,x=np.nonzero(a[...,3]>.3); print("assis",x.min(),x.max(),y.min(),y.max()); a=a[max(0,y.min()-6):y.max()+6,x.min()-6:x.max()+6]; ecrit(f"assis_{qui}.png",np.dstack([a[...,:3]/np.maximum(a[...,3:],1/255),a[...,3:]]))
