"""De vraies feuilles, de vrais brins et de vraies fleurs (photos CC0 d'ambientCG) à poser dans les planches de feuillages.

Chaque dessin est une recette : rouge = le ton (0 ombre, 1 lumière), vert = une fleur ou un fruit, bleu = son cœur (sur une feuille d'arbre : sa nuance, de bleutée à jaunie), puis ce qui est plein.
Les photos donnent la découpe et les nervures ; le jeu garde ses couleurs. Importé par atelier/maison/verdure.py et planches.py.
"""
import glob,math,os; import numpy as np,cv2
L=os.environ.get("LIBRE",os.path.dirname(os.path.abspath(__file__))+"/../out/libre")+"/acg/"; rng=np.random.default_rng(11)
# où est le pied de la feuille sur la photo : bas, gauche, droite
PIED={"LeafSet005":"bas","LeafSet016":"bas","LeafSet022":"bas","LeafSet023":"gauche","LeafSet024":"bas","LeafSet029":"gauche","LeafSet030":"droite","Foliage005":"gauche","Foliage008":"gauche","Foliage001":"bas","Foliage006":"bas","FlowerSet001":"bas"}
_garde={}
def decoupe(nom,mini=900):
    """Les sujets d'une photo, un par un, pied à gauche : [couleur (h,l,3), plein (h,l)]."""
    if nom in _garde: return _garde[nom]
    c=cv2.imread(glob.glob(L+nom+"/*_Color.jpg")[0])[...,::-1].astype(np.float32)/255; a=cv2.imread(glob.glob(L+nom+"/*_Opacity.jpg")[0],0).astype(np.float32)/255; n,num,st,_=cv2.connectedComponentsWithStats((a>.5).astype(np.uint8)); r=[]
    for i in range(1,n):
        x,y,w,h,s=st[i]
        if s<mini: continue
        m=(a*cv2.dilate((num==i).astype(np.uint8),np.ones((3,3))))[y:y+h,x:x+w]; q=c[y:y+h,x:x+w]; t={"bas":3,"gauche":0,"droite":2}[PIED[nom]]; r.append([np.rot90(q,t).copy(),np.rot90(m,t).copy()])
    _garde[nom]=r; return r
def tons(nom,force=1.):
    """Les mêmes, en tons autour de 1 (les nervures et les reflets, sans la couleur)."""
    k=(nom,force)
    if k in _garde: return _garde[k]
    r=[]
    for c,m in decoupe(nom):
        g=c@np.array((.30,.59,.11),np.float32); moy=(g*m).sum()/m.sum(); r.append((np.clip(1+(g/moy-1)*force,.45,1.7)*(m>.3)+(m<=.3),m))
    _garde[k]=r; return r
def pose(im,ton,plein,M,t,fleur=0.,coeur=0.,ombre=.30,flou=5,plie=.14):
    """Pose un sujet par sa matrice 2x3 ; dessous, son ombre portée ; une moitié un peu plus claire que l'autre."""
    H,W=im.shape[:2]; h,l=ton.shape; c=np.array([[0,0,1],[l,0,1],[0,h,1],[l,h,1]])@M.T; b=flou*3+4; x0,y0=np.maximum(np.floor(c.min(0))-b,0).astype(int); x1,y1=np.minimum(np.ceil(c.max(0))+b,(W,H)).astype(int)
    if x1<=x0+2 or y1<=y0+2: return
    N=M.copy().astype(np.float64); N[0,2]-=x0; N[1,2]-=y0; d=(int(x1-x0),int(y1-y0)); red=math.hypot(M[0,0],M[1,0])
    if red<.5: z=max(1,int(l*red*2)),max(1,int(h*math.hypot(M[0,1],M[1,1])*2)); f=np.array((l/z[0],h/z[1])); ton=cv2.resize(ton,z,interpolation=cv2.INTER_AREA); plein=cv2.resize(plein,z,interpolation=cv2.INTER_AREA); fleur,coeur=(cv2.resize(u,z,interpolation=cv2.INTER_AREA) if isinstance(u,np.ndarray) else u for u in(fleur,coeur)); N[:,0]*=f[0]; N[:,1]*=f[1]; h,l=ton.shape
    if plie: ton=ton*np.where(np.arange(h)[:,None]<h/2,1+plie,1-plie).astype(np.float32)
    a=cv2.warpAffine(plein,N,d,flags=cv2.INTER_LINEAR); v=cv2.warpAffine(ton,N,d,flags=cv2.INTER_LINEAR,borderValue=1.); q=im[y0:y1,x0:x1]
    if ombre: o=cv2.GaussianBlur(a,(0,0),flou); o=np.roll(np.roll(o,int(flou*.7),0),int(flou*.4),1); q[...,0]*=1-ombre*o
    g=lambda u:cv2.warpAffine(u,N,d,flags=cv2.INTER_LINEAR) if isinstance(u,np.ndarray) else u
    for k,val in((0,np.clip(t*v,0,1)),(1,g(fleur)),(2,g(coeur)),(3,1.)): q[...,k]=q[...,k]*(1-a)+val*a
def axe(x,y,a,l,g,forme):
    """La matrice qui couche une photo (pied au milieu du bord gauche) le long de l'angle a."""
    h,w=forme; c,s=math.cos(a),math.sin(a); sx,sy=l/w,g/h; return np.array([[c*sx,-s*sy,x+s*sy*h/2],[s*sx,c*sy,y-c*sy*h/2]])
ESPECE=["LeafSet024"]
def feuille(im,x,y,a,l,g,t,force=1.1,ombre=.30,nuance=0.):
    """Une vraie feuille : le pied en (x, y), la pointe à l'angle a."""
    nom=ESPECE[0]; S=tons(nom,force); ton,m=S[int(rng.integers(len(S)))]; f=rng.choice((-1,1)); ton,m=ton[::f],m[::f]; pose(im,ton,m,axe(x,y,a,l,g,ton.shape),t*rng.uniform(.92,1.08),0.,nuance*m if nuance else 0.,ombre,max(2,int(l*.06)))
def courbe(im,X,Y,E,T,ombre=.25):
    """Un brin : la photo d'un vrai brin d'herbe, cousue le long d'une courbe de demi-largeur E et de ton T."""
    S=tons("Foliage008",1.5)+tons("Foliage006",1.2)[:4]; ton,_=S[int(rng.integers(len(S)))]; rang=ton[ton.shape[0]//2-3:ton.shape[0]//2+4].mean(0); m=len(rang); rang=cv2.GaussianBlur(rang[None,int(m*.16):int(m*.94)],(0,0),m*.05)[0]; rang=rang/rang.mean(); k=np.linspace(0,1,36); u=np.linspace(0,1,len(X)); X,Y,E,T=(np.interp(k,u,cv2.GaussianBlur(np.asarray(q,np.float32)[None],(0,0),.01)[0]) for q in(X,Y,E,T)); n=36; pl=1 if rng.random()<.5 else -1
    if ombre: p=[*zip(X+E*1.1+2,Y+3),*zip((X-E*1.1+2)[::-1],(Y+3)[::-1])]; k=np.round(np.array(p)*16).astype(np.int32); x0,y0=np.maximum(k.min(0)//16-4,0); x1,y1=k.max(0)//16+5; q=im[y0:y1,x0:x1,0]; o=np.zeros(q.shape,np.float32); o.size and cv2.fillPoly(o,[k-np.array((x0,y0))*16],1.,cv2.LINE_AA,4); q*=1-ombre*o if o.size else 1
    for (u0,u1,f) in((-1,-.10,1+.16*pl),(-.12,.14,.80),(.12,1,1-.16*pl)):
        for i in range(n-1):
            v=float(np.clip(T[i]*f*rang[int(i/n*len(rang))],0,1)); p=np.array(((X[i]+E[i]*u0,Y[i]),(X[i]+E[i]*u1,Y[i]),(X[i+1]+E[i+1]*u1,Y[i+1]),(X[i+1]+E[i+1]*u0,Y[i+1]))); cv2.fillPoly(im,[np.round(p*16).astype(np.int32)],(v,0.,0.,1.),cv2.LINE_AA,4)
def _petale(n=96,ride=.10,creux=.35):
    """Un pétale : il s'élargit, des veines fines, le fond plus sombre, le bord qui prend le jour."""
    k=("petale",ride,creux)
    if k in _garde: return _garde[k]
    r=[]
    for g in range(5):
        q=np.random.default_rng(g+3); u=(np.arange(n*2)+.5)/(n*2); v=(np.arange(n)+.5)/n*2-1; U,V=np.meshgrid(u,v); l=np.clip(np.sin(np.pi*np.clip(U,0,1)**.72),0,1)**.55*(.86+.10*np.sin(U*9+g)); m=np.clip((l-np.abs(V)-.06*np.abs(np.sin(V*7+g))*(U>.8))*16,0,1)
        f=cv2.GaussianBlur(q.normal(size=(n,1)).astype(np.float32),(0,0),1.4); f=f/f.std(); t=(1+ride*f*(.3+U))*(1-creux*np.exp(-U*5))*(1+.10*U-.10*V*V); r.append((t.astype(np.float32),m.astype(np.float32)))
    _garde[k]=r; return r
def petale(im,x,y,a,l,g,t,coeur=0.,ombre=.34,creux=.35):
    """Un pétale du pied (x, y) vers l'angle a."""
    S=_petale(creux=creux); ton,m=S[int(rng.integers(5))]; pose(im,ton,m,axe(x,y,a,l,g,ton.shape),t,1.,coeur,ombre,max(2,int(l*.05)),.06)
def marguerite(im,x,y,r,ap,t=.92):
    """Une vraie marguerite photographiée ; son cœur jaune est reconnu à sa couleur."""
    S=decoupe("FlowerSet001"); c,m=S[int(rng.integers(len(S)))]; g=c.max(2); jaune=np.clip((c[...,0]-c[...,2]-.22)*6,0,1); ton=np.where(jaune>.5,g/max((g*jaune).sum()/max(jaune.sum(),1),.01)*.62,np.clip((g-.35)/.55,0,1.05)); h,w=ton.shape; a=rng.uniform(0,6.28); k=2*r/w
    M=np.array([[k*math.cos(a),-k*math.sin(a),0],[ap*k*math.sin(a),ap*k*math.cos(a),0.]]); M[:,2]=np.array((x,y))-M[:,:2]@np.array((w/2,h/2)); pose(im,ton.astype(np.float32),m,M,t,1.,jaune.astype(np.float32),.3,4,0)
def boule(im,x,y,a,b,ang,c):
    """Un grain, un fruit, une graine : rond, éclairé d'en haut à gauche."""
    k="boule"
    if k not in _garde: v=(np.arange(64)+.5)/32-1; X,Y=np.meshgrid(v,v); d=X*X+Y*Y; z=np.sqrt(np.clip(1-d,0,1)); _garde[k]=(np.clip(.52+.50*(z*.62-Y*.62-X*.42)+.45*np.clip(z*.55-Y*.66-X*.45,0,1)**18,.2,1.5).astype(np.float32),np.clip((1-np.sqrt(d))*26,0,1).astype(np.float32))
    ton,m=_garde[k]; r=math.radians(ang); M=np.array([[math.cos(r)*a/32,-math.sin(r)*b/32,0],[math.sin(r)*a/32,math.cos(r)*b/32,0.]]); M[:,2]=np.array((x,y))-M[:,:2]@np.array((32,32)); pose(im,ton,m,M,float(c[0])*1.12,float(c[1]),float(c[2]),.28 if a>10 else 0,max(2,int(a*.22)),0)
