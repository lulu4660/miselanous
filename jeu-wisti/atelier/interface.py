# L'interface et l'icône, peintes : boutons en papier découpé, plumeau et menu au crayon, fond doré de l'icône.
# python3 interface.py [dossier du portrait : noir.png et gris.png, le même Wisti (sans photo) sur deux fonds unis]
import sys,os,numpy as np,cv2; ICI=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,ICI+"/piece"); from pinceau import peint
T=ICI+"/../textures/"; rng=np.random.default_rng(8)
def rvb(h): return np.array([int(h[i:i+2],16) for i in(0,2,4)],np.float32)/255
def ecrit(n,a): cv2.imwrite(T+n,(np.clip(a[...,[2,1,0]+([3] if a.shape[2]==4 else [])],0,1)*255+.5).astype(np.uint8)); print(n,a.shape)
def onde(n,k,s): t=np.linspace(0,2*np.pi,n,endpoint=False); return sum(rng.normal()*np.sin(t*i+rng.uniform(0,6.3))/i**.7 for i in range(2,k))*s
def forme(H,W,marge,r,n=900,tremble=1.6):      # un rectangle rond coupé aux ciseaux
    t=np.linspace(0,1,n,endpoint=False); w,h=W/2-marge,H/2-marge; L=[]
    cotes=[((w-r,-h),(w,-h+r)),((w,h-r),(w-r,h)),((-w+r,h),(-w,h-r)),((-w,-h+r),(-w+r,-h))]; c=[(w-r,-h+r),(w-r,h-r),(-w+r,h-r),(-w+r,-h+r)]
    for i in range(4):
        a=np.linspace(-np.pi/2+i*np.pi/2,i*np.pi/2,60); L+=[(c[i][0]+r*np.cos(x),c[i][1]+r*np.sin(x)) for x in a]; b=cotes[(i+1)%4][0]; L+=[tuple(np.array(L[-1])*(1-k)+np.array(b)*k) for k in np.linspace(0,1,120)[1:-1]]
    P=np.array(L); P=np.vstack([P,P[:1]]); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; u=np.linspace(0,s[-1],n,endpoint=False); P=np.stack([np.interp(u,s,P[:,i]) for i in(0,1)],1); d=P/np.maximum(np.linalg.norm(P,axis=1,keepdims=True),1); P=P+d*onde(len(P),16,tremble)[:,None]; return P+np.array([W/2,H/2])
def masque(P,H,W,s=4): m=np.zeros((H*s,W*s),np.uint8); cv2.fillPoly(m,[np.round(P*s*16).astype(np.int32)],255,cv2.LINE_AA,4); return cv2.resize(m,(W,H),interpolation=cv2.INTER_AREA).astype(np.float32)/255
def trait(H,W,P,ep,s=4,ferme=False,pression=.45):      # crayon : la main appuie plus ou moins, le grain du papier accroche
    m=np.zeros((H*s,W*s),np.uint8); P=np.asarray(P,np.float32); P=np.vstack([P,P[:1]]) if ferme else P; k=np.interp(np.arange(len(P)),np.linspace(0,len(P),9),rng.uniform(1-pression,1+pression*.4,9))
    for a,b,e in zip(P[:-1],P[1:],k): cv2.line(m,tuple(np.round(a*s*16).astype(int)),tuple(np.round(b*s*16).astype(int)),255,max(1,int(round(ep*s*e))),cv2.LINE_AA,4)
    g=cv2.GaussianBlur(rng.normal(size=(H,W)).astype(np.float32),(0,0),.8); g=np.clip(.86+g/g.std()*.13,0,1); return cv2.resize(m,(W,H),interpolation=cv2.INTER_AREA).astype(np.float32)/255*g
def peinture(H,W,c,d=.05,R=(16,8),graine=2):
    g=cv2.GaussianBlur(rng.normal(size=(H,W)).astype(np.float32),(0,0),22); g/=g.std(); a=np.clip(c[None,None]*(1+.03*g[...,None]*np.array([1,.8,.3])),0,1).astype(np.float32); return peint(a,np.zeros((H,W),np.int32),[(R[0],4,1,0,d,d*.6,d),(R[1],4,.7,.01,d*.6,d*.5,d)],np.full((H,W),.15,np.float32),graine=graine)[...,:3]
ENCRE=rvb("3b2733")
def papier(nom,c,H=224,W=320,r=74):
    P=forme(H,W,18,r); m=masque(P,H,W); a=peinture(H,W,rvb(c)); l=trait(H,W,P+(np.array([W/2,H/2])-P)*.03,3.4,ferme=True); o=cv2.GaussianBlur(masque(P+[0,6],H,W),(0,0),5)*.28*(1-m)
    r=a*(1-l[...,None]*.85)+ENCRE*l[...,None]*.85; al=m+o; ecrit(nom,np.dstack([np.where(al[...,None]>1e-3,(r*m[...,None]+ENCRE*.6*o[...,None])/np.maximum(al,1e-3)[...,None],r),al]))
papier("papier.png","fbeed2"); papier("papier_corail.png","ee7a55"); papier("papier_appuye.png","f0d3a0"); papier("papier_rond.png","fbeed2",224,224,92); papier("papier_rond_appuye.png","f0d3a0",224,224,92)
def courbe(*p,n=40): p=np.array(p,float); t=np.linspace(0,1,n)[:,None]; return (1-t)**2*p[0]+2*t*(1-t)*p[1]+t*t*p[2]
def dessin(nom,taches,traits,H=160,W=160):
    r=np.tile(ENCRE,(H,W,1)).astype(np.float32); al=np.zeros((H,W),np.float32)
    for P,c in taches: m=masque(np.array(P),H,W); p=peinture(H,W,rvb(c),.10,(8,4)); r=r*(1-m[...,None])+p*m[...,None]; al=al+m*(1-al)
    for P,e in traits: l=trait(H,W,P,e); r=r*(1-l[...,None])+ENCRE*l[...,None]; al=al+l*(1-al)
    ecrit(nom,np.dstack([r,al]))
def plume(b,p,l): b,p=np.array(b,float),np.array(p,float); d=p-b; n=np.array([-d[1],d[0]])/np.hypot(*d)*l; return np.vstack([courbe(b,b+d*.55+n,p),courbe(p,b+d*.55-n,b)])
Q=[(plume((78,76),(22,40),17),"2f8f92"),(plume((80,74),(62,12),17),"f2b33d"),(plume((84,74),(112,18),17),"ee6a48")]
dessin("plumeau.png",Q,[(courbe((82,72),(98,108),(138,146)),7)]+[(np.vstack([P,P[:1]]),2.6) for P,_ in Q]+[(courbe(P[0],P[0]*.5+P[40]*.5+[2,-2],P[34]),1.8) for P,_ in Q])
dessin("menu.png",[],[(courbe((30,48),(80,42),(130,50)),9),(courbe((32,82),(82,88),(126,80)),9),(courbe((30,116),(78,110),(130,118)),9)])
if len(sys.argv)>1:
    D=sys.argv[1]; n,g=[cv2.imread(D+"/"+f)[...,::-1].astype(np.float32)/255 for f in("noir.png","gris.png")]; fg=g[5,5].mean()-n[5,5].mean(); al=np.clip(1-(g-n).mean(-1)/fg,0,1); al[al<.02]=0; c=np.where(al[...,None]>.02,n/np.maximum(al,.02)[...,None],0); H=n.shape[0]
    # le fond : un grand soleil bas derrière lui
    N=864; y,x=np.mgrid[0:N,0:N].astype(np.float32)/N; k=np.clip(y*1.05,0,1)[...,None]; f=rvb("f7a56a")*(1-k)+rvb("ffd98c")*k; d=np.hypot(x-.5,y-.47); f=f*(1-(d<.335)[...,None])+rvb("fff0bd")*(d<.335)[...,None]; b=.80+.03*np.sin(x*7); f=np.where((y>b)[...,None],rvb("2c8f8c"),f); b=.835+.03*np.sin(x*7); f=np.where((y>b)[...,None],rvb("ef7450"),f)
    an=np.arctan2(y-.47,x-.5)+np.pi/2; F=peint(f.astype(np.float32),np.zeros((N,N),np.int32),[(40,4,1,0,.05,.04,.04),(20,4,.9,.02,.05,.04,.04),(9,3.6,.9,.05,.05,.03,.04)],an.astype(np.float32),graine=4)[...,:3]
    def pose(N,ech,cx,cy): M=np.float32([[ech,0,N/2-cx*ech],[0,ech,N/2-cy*ech]]); w=cv2.warpAffine(np.dstack([c*al[...,None],al]).astype(np.float32),M,(N,N),flags=cv2.INTER_AREA if ech<1 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_CONSTANT); return np.clip(w,0,1)
    def reduit(a,n): return cv2.resize(a,(n,n),interpolation=cv2.INTER_AREA)
    cx,cy=.50*H,.51*H; w=pose(N,N*.76/H,cx,cy); ap=reduit(w,432); ecrit("icone_avant.png",np.dstack([np.where(ap[...,3:]>.004,ap[...,:3]/np.maximum(ap[...,3:],.004),0),ap[...,3]])); ecrit("icone_fond.png",reduit(F,432))
    m=reduit(w,432); lum=(m[...,:3]/np.maximum(m[...,3:],.01)); oeil=np.clip((lum[...,1]-lum[...,2]*1.3-.25)*5,0,1); ecrit("icone_mono.png",np.dstack([np.ones((432,432,3)),m[...,3]*(1-oeil)]))
    # l'icône pleine : la même image, au cadre visible des téléphones, coins arrondis
    e=N*.76/H*1.42; M=np.float32([[1.42,0,N/2*(1-1.42)],[0,1.42,N/2*(1-1.42)]]); B=cv2.warpAffine(F,M,(N,N),flags=cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE); w=pose(N,e,cx,cy); I=B*(1-w[...,3:])+w[...,:3]; q=masque(forme(N,N,6,200,tremble=0),N,N,1); ecrit("icone.png",np.dstack([reduit(I,512),reduit(q,512)]))
