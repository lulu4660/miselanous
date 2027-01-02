"""Papiers peints, sols et tapis de la maison : leurs motifs sont dessinés ici, leur matière est photographiée (../reel/vraies.py).

Chaque image garde une recette, pas des couleurs : R = clair ou foncé (0,5 : tel quel), G et B = laquelle des quatre
couleurs (0,0 la première ; 1,0 la deuxième ; 0,1 la troisième ; 1,1 la quatrième). Le jeu les mélange : un même motif
se décline ainsi dans toutes les teintes. Les images se répètent sans couture, sauf les tapis.
python3 revetements.py [nom ...]   ->   maison/{sols,papiers,tapis}/*.webp, leur relief (*_relief.webp : pentes, rugosité) et out/revetements.json (taille en mètres)
"""
import json,math,os,sys,time; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W+"../reel"); import vraies
JEU=W+"../../maison/"; CODE=np.array(((0,0),(1,0),(0,1),(1,1)),np.float32); FAITS={}
rng=np.random.default_rng(1)
def toile(N,M=None): im=np.zeros((M or N,N,3),np.float32); im[...,0]=.5; return im
def grille(N,M=None): y,x=np.mgrid[0:M or N,0:N].astype(np.float32); return x+.5,y+.5
def bruit(N,g,s=1.,graine=0,M=None):
    """Nuages qui se répètent : g grains par côté, écart-type 1."""
    M=M or N; r=np.random.default_rng(graine); a=np.pad(r.normal(size=(max(2,round(g*M/N)),g)).astype(np.float32),4,mode="wrap"); a=cv2.GaussianBlur(a,(0,0),s); k=N/g; a=cv2.resize(a,None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC); p=round(4*k); a=a[p:p+M,p:p+N]; return (a-a.mean())/a.std()
def met(im,m,c,v=None):
    """Pose la couleur c (0 à 3) là où le masque m vaut 1, avec la clarté v."""
    m=np.clip(m,0,1)[...,None]; q=np.concatenate([np.full(m.shape,.5 if v is None else v/2.,np.float32) if np.isscalar(v) or v is None else (v/2.)[...,None],np.broadcast_to(CODE[c],m.shape[:2]+(2,))],-1); im[:]=im*(1-m)+q*m
def forme(im,l,c,v=1.,boucle=True,epais=0,ferme=True):
    """Un polygone (ou un trait) en points d'image, redessiné de l'autre côté s'il déborde."""
    H,L=im.shape[:2]; p=np.array(l,np.float32); q=(v/2.,float(CODE[c][0]),float(CODE[c][1]))
    for dy in((-H,0,H) if boucle else(0,)):
        for dx in((-L,0,L) if boucle else(0,)):
            r=p+(dx,dy)
            if r[:,0].max()<-9 or r[:,1].max()<-9 or r[:,0].min()>L+9 or r[:,1].min()>H+9: continue
            e=np.round(r*16).astype(np.int32)
            if epais: cv2.polylines(im,[e],ferme,q,epais,cv2.LINE_AA,4)
            else: cv2.fillPoly(im,[e],q,cv2.LINE_AA,4)
def tourne(l,cx,cy,s=1.,a=0.,mx=1): c,q=math.cos(a),math.sin(a); return [(cx+(x*mx*c-y*q)*s,cy+(x*mx*q+y*c)*s) for x,y in l]
def rond(cx,cy,r,n=40,e=1.,a=0.): return tourne([(math.cos(t)*r,math.sin(t)*r*e) for t in np.linspace(0,2*math.pi,n,endpoint=False)],cx,cy,1,a)
def feuille(cx,cy,l,g,a,n=14): t=np.linspace(0,1,n); h=np.sin(np.pi*t**.8)*g/2; return tourne([*zip(t*l,h),*zip(t[::-1]*l,-h[::-1])],cx,cy,1,a)
def lisse(l,n=8,ferme=True):
    """Une courbe douce par ces points (Catmull-Rom)."""
    p=np.array(l,np.float32); k=len(p); r=[]
    for i in range(k if ferme else k-1):
        a,b,c,d=[p[j%k] if ferme else p[min(max(j,0),k-1)] for j in(i-1,i,i+1,i+2)]
        for t in np.arange(n)/n: r.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return r
# des silhouettes à nous, dessinées à la main (unité : la hauteur)
CHAT_ASSIS=lisse([(-.02,-.50),(-.13,-.40),(-.17,-.50),(-.22,-.36),(-.21,-.24),(-.14,-.15),(-.20,.02),(-.24,.22),(-.23,.42),(-.17,.50),(.10,.50),(.30,.49),(.42,.40),(.44,.24),(.38,.20),(.36,.32),(.26,.38),(.24,.16),(.14,-.04),(.03,-.16),(.06,-.28),(.05,-.40),(.04,-.49)],6)
PATTE=[rond(0,.12,.24,30,.80)]+[rond(x,y,.105,20,1.25,a) for x,y,a in((-.27,-.10,-.35),(-.10,-.27,-.1),(.10,-.27,.1),(.27,-.10,.35))]
POISSON=[lisse([(.50,0),(.30,-.17),(0,-.20),(-.26,-.05),(-.50,-.20),(-.44,0),(-.50,.20),(-.26,.05),(0,.20),(.30,.17)],6)]
TETE=lisse([(0,-.20),(-.16,-.23),(-.33,-.46),(-.38,-.14),(-.41,.10),(-.30,.30),(-.12,.39),(0,.40),(.12,.39),(.30,.30),(.41,.10),(.38,-.14),(.33,-.46),(.16,-.23)],6)
NOM=""; ETAT={}; ANCIENS=json.load(open(W+"../out/revetements.json")) if os.path.exists(W+"../out/revetements.json") else {}
# la matière de chacun : la photo, sa part de clarté, de relief, la rugosité (milieu, part de la photo), le relief des joints, et ce que le bois mélange
BOIS=dict(n="oak_veneer_01",clair=.9,relief=.55,mat=(.40,.5),teinte=.55); EMAIL=dict(n="white_plaster_02",clair=.22,relief=.10,mat=(.16,.25)); PIERRE=dict(n="worn_rock_natural_01",clair=.8,relief=.9,mat=(.66,.5)); PAPIER=dict(n="painted_plaster_wall",clair=.45,relief=.7,mat=(.8,.3)); LAINE=dict(n="Carpet016",clair=.55,relief=.8,mat=(.95,.1))
MATIERES=dict(lames=BOIS,chevrons=BOIS,batons=BOIS|dict(n="oak_veneer_03"),mosaique=BOIS|dict(n="american_walnut_veneer"),lambris=BOIS|dict(clair=.35,relief=.35,mat=(.5,.3),teinte=.2),terrasse=dict(n="oak_veneer_01",clair=1.5,relief=1.6,mat=(.72,.5),teinte=.6),carreaux=EMAIL,damier=EMAIL|dict(n="Marble012",clair=.9,relief=.05),petits_carreaux=EMAIL,hexagones=EMAIL,metro=EMAIL,zelliges=EMAIL|dict(relief=.35,clair=.4),tomettes=dict(n="worn_rock_natural_01",clair=.7,relief=.5,mat=(.5,.5)),terrazzo=dict(n="smooth_concrete_floor",clair=.25,relief=.1,mat=(.24,.4)),beton=dict(n="smooth_concrete_floor",clair=.55,relief=.5,mat=(.38,.9)),pierre=PIERRE|dict(fond=.003,bord=8),paves=PIERRE|dict(fond=.007,bord=15,relief=1.1),briques=dict(n="worn_rock_natural_01",clair=.9,relief=1.3,mat=(.86,.3),fond=.004,bord=6),tatami=dict(n="Wicker013",clair=.9,relief=.9,mat=(.7,.3)),peluche=dict(n="curly_teddy_natural",clair=1.2,relief=1.2,mat=(.97,.05),taille=.45))
def la_matiere(nom,genre=""): return MATIERES.get(nom) or (dict(n="smooth_concrete_floor",clair=.35,relief=.25,mat=(.40,.6)) if nom.startswith("ciment_") else LAINE if nom.startswith("moquette") or nom in TAPIS else PAPIER if nom in PAPIERS else PIERRE)
def combien(im): m=ANCIENS.get(f"{'sols' if NOM in SOLS else 'papiers' if NOM in PAPIERS else 'tapis'}/{NOM}",{}).get("metres",1.2); return m[0] if isinstance(m,(list,tuple)) else m
def peins(im,num=None,ang=None,fin=2.6,vague=.35,boucle=True,dv=.07,graine=3,**k):
    """La vraie matière, morceau par morceau (num), dans le sens du morceau (ang)."""
    m=la_matiere(NOM)|k; q,s,r,c=vraies.pose(m["n"],im.shape,combien(im),num,ang if "teinte" in m else None,m.get("taille"),graine); mo,pa=m["mat"]; im=im.copy(); im[...,0]*=np.clip(1+(q-1)*m["clair"],.25,2.)
    if "teinte" in m: im[...,1]=np.clip(im[...,1]-(q-1)*m["teinte"],0,1)
    ETAT.update(s=s*m["relief"],r=np.clip(mo+(r-r.mean())*pa,.03,1),m=m); return im
def creuse(h,metres=None):
    """Un relief de plus : h en mètres."""
    p=(metres or combien(h))/h.shape[1]; gx=(np.roll(h,-1,1)-np.roll(h,1,1))/2/p; gy=(np.roll(h,-1,0)-np.roll(h,1,0))/2/p; ETAT["s"]=ETAT["s"]+np.stack([gx,gy],-1)
def relief_(genre,nom,forme,propre):
    if not propre or "s" not in ETAT: return
    a=np.concatenate([np.clip(.5+.5*ETAT["s"],0,1),ETAT["r"][...,None]],-1).astype(np.float32); H,L=a.shape[:2]; k=1024/L; a=cv2.resize(a,None,fx=k,fy=k,interpolation=cv2.INTER_AREA) if k<1 else a; cv2.imwrite(f"{JEU}{genre}/{nom}_relief.webp",(a*255+.5).astype(np.uint8)[...,::-1],[cv2.IMWRITE_WEBP_QUALITY,93])
BANDES=("allee_gravier","allee_paves","allee_dalles","allee_copeaux","terrasse_bois","terrasse_carreaux","parterre","parterre_rond","cour_paves","cour_gravier","bac_a_sable")
PROPRES={"lambris","briques","metro","zelliges","panneaux","peluche"}      # les autres papiers et tapis partagent le grain du papier ou de la laine
def range_(genre,nom,im,metres,**k):
    propre=genre=="sols" or nom in PROPRES or k.get("dehors") or nom in BANDES; relief_(genre,nom,im.shape,propre); k.update(relief=1) if propre else None
    os.makedirs(JEU+genre,exist_ok=True); cv2.imwrite(f"{JEU}{genre}/{nom}.webp",(np.clip(im,0,1)*255+.5).astype(np.uint8)[...,::-1],[cv2.IMWRITE_WEBP_QUALITY,91]); FAITS[f"{genre}/{nom}"]=dict(metres=metres,**k); print(genre,nom,im.shape,round(time.time()-T0),"s",flush=True)
def joint(im,d,ep,c,v=1.,graine=9):
    """Un joint : d = distance au bord du carreau, en points."""
    k=im.shape[1]/1024; g=np.clip(.86+.16*bruit(im.shape[1],48,1.,graine,im.shape[0]),.5,1); m=np.clip((ep-d)/1.6+.5,0,1); met(im,m*g,c,v); bo=ETAT.get("m",{}).get("bord",3.5)*k; im[...,0]*=1-.38*np.exp(-np.abs(d-ep)/(1.6*k))*(1-.4*m); b=np.clip((d-ep)/bo,0,1); creuse(ETAT.get("m",{}).get("fond",.0011)*(b*(2-b)).astype(np.float32)); ETAT["r"]=ETAT["r"]*(1-m)+.9*m
def veines(N,num,le_long,travers,k,graine=5):
    """Le fil du bois, planche par planche."""
    r=np.random.default_rng(graine); n=int(num.max())+1; v=cv2.resize(cv2.GaussianBlur(r.normal(size=(512,512)).astype(np.float32),(0,0),1.5),(2048,2048),interpolation=cv2.INTER_CUBIC); v/=v.std(); return v[((travers+r.uniform(0,2048,n)[num])*k%2048).astype(int),((le_long+r.uniform(0,2048,n)[num])*k*.16%2048).astype(int)]
# ---------------------------------------------------------------- les sols
SOLS={}
def sol(f): SOLS[f.__name__]=f; return f
def bois(N,num,le_long,travers,d,ang,metres,nom,ep=2.4):
    r=np.random.default_rng(6); n=int(num.max())+1; im=toile(N); ton=r.uniform(0,1,n)**1.1; im[...,1]=ton[num]; ve=veines(N,num,le_long,travers,1.25); im[...,0]=.5*(1+r.uniform(-.13,.13,n)[num]+0*np.exp(-((d-ep-6)/5)**2)); im=peins(im,num,ang); joint(im,d,ep,2,1.); range_("sols",nom,im,metres,cire=1.)
@sol
def lames(N=2048,rangs=8):
    x,y=grille(N); h=N/rangs; r=np.floor(y/h).astype(int); q=np.random.default_rng(3); num=np.zeros((N,N),int); lg=np.zeros((N,N),np.float32); bout=np.zeros((N,N),np.float32); k=0
    for i in range(rangs):
        dep=q.uniform(0,N); a=q.uniform(.36,.64)*N; m=r==i; X=(x[m]-dep)%N; s=X>a; num[m]=k+s; k+=2; X2=np.where(s,X-a,X); L=np.where(s,N-a,a); lg[m]=X2; bout[m]=np.minimum(X2,L-X2)
    fy=y%h; bois(N,num,lg,fy,np.minimum(np.minimum(fy,h-fy),bout),np.zeros((N,N)),1.2,"lames")
@sol
def chevrons(N=2048,cols=6,rg=11):
    x,y=grille(N); cw=N/cols; ph=N/rg; c=np.floor(x/cw).astype(int); fx=x/cw-c; mont=np.where(c%2==0,fx,1-fx)*cw*.86; q=(y+mont)/ph; r=np.floor(q).astype(int)%rg; fy=q-np.floor(q); num=c*rg+r; d=np.minimum(np.minimum(fy,1-fy)*ph*.76,np.minimum(fx,1-fx)*cw); bois(N,num,fx*cw*1.32,fy*ph,d,np.where(c%2==0,-math.atan(.86),math.atan(.86)),1.2,"chevrons")
@sol
def batons(N=2048,k=8):
    x,y=grille(N); a=N/k; i,j=np.floor(x/a).astype(int),np.floor(y/a).astype(int); L=4      # bâtons rompus : lames de 4 carreaux, posées en escalier
    t=(i-j)%(2*L); hori=t<L; num=np.where(hori,((i-t)%k)*k+j%k,k*k+(i%k)*k+((j-(2*L-1-t)))%k); lg=np.where(hori,x-(i-t)*a,y-(j-(2*L-1-t))*a); tr=np.where(hori,y%a,x%a); d=np.minimum(np.minimum(tr,a-tr),np.minimum(lg,L*a-lg)); _,num=np.unique(num,return_inverse=True); bois(N,num.reshape(N,N),lg,tr,d,np.where(hori,0,math.pi/2),1.2,"batons")
@sol
def mosaique(N=2048,k=6,lm=4):
    x,y=grille(N); a=N/k; i,j=np.floor(x/a).astype(int),np.floor(y/a).astype(int); h=(i+j)%2==0; u,v=x%a,y%a; lg=np.where(h,u,v); tr=np.where(h,v,u); b=a/lm; q=np.floor(tr/b).astype(int); num=(j*k+i)*lm+q; t=tr%b; bois(N,num,lg,t,np.minimum(np.minimum(t,b-t),np.minimum(lg,a-lg)),np.where(h,0,math.pi/2),1.2,"mosaique",2.)
def carrele(nom,k,choix,metres,cire=.8,ep=3.2,N=1024,ang=.6):
    x,y=grille(N); a=N/k; i,j=np.floor(x/a).astype(int),np.floor(y/a).astype(int); num=j*k+i; r=np.random.default_rng(4); im=toile(N); im[...,1:]=CODE[choix(i,j)]; u,v=x%a,y%a; d=np.minimum(np.minimum(u,a-u),np.minimum(v,a-v)); im[...,0]=.5*(1+r.uniform(-.08,.08,k*k)[num]+.05*bruit(N,24,1.2,2)+0*np.exp(-((d-ep-5)/4)**2)); im=peins(im,num,np.full((N,N),ang)+r.uniform(-.5,.5,k*k)[num],vague=.3); joint(im,d,ep,2); range_("sols",nom,im,metres,cire=cire)
@sol
def carreaux(): carrele("carreaux",4,lambda i,j:np.zeros_like(i),1.2)
@sol
def damier(): carrele("damier",4,lambda i,j:(i+j)%2,1.2,1.1)
@sol
def petits_carreaux(): r=np.random.default_rng(8); t=(r.random((12,12))<.22).astype(int); carrele("petits_carreaux",12,lambda i,j:t[j,i],1.2,.7,2.6)
def hexagones_(nom,k,part,metres,cire,ep):
    N=1024; x,y=grille(N); n2=round(k/ (math.sqrt(3)/2)/1)//2*2; w=N/k; h=N/n2; best=np.full((N,N),1e9,np.float32); sec=best.copy(); num=np.zeros((N,N),int)      # le centre le plus proche, et le second : la moitié de l'écart est la distance au joint
    for j in range(-1,n2+1):
        for i in range(-1,k+1):
            cx=(i+.5*(j%2)+.25)*w; cy=(j+.5)*h; q=np.hypot(x-cx,(y-cy)*(w*math.sqrt(3)/2/h)); m=q<best; sec=np.where(m,best,np.minimum(sec,q)); best=np.where(m,q,best); num[m]=(j%n2)*k+(i%k)
    d=(sec-best)/2; r=np.random.default_rng(5); t=(r.random(k*n2)<part).astype(int); im=toile(N); im[...,1:]=CODE[t[num]]; im[...,0]=.5*(1+r.uniform(-.09,.09,k*n2)[num]+.05*bruit(N,24,1.2,2)); im=peins(im,num,r.uniform(-.6,.9,k*n2)[num],vague=.3); joint(im,d,ep,2); range_("sols",nom,im,metres,cire=cire)
@sol
def hexagones(): hexagones_("hexagones",6,.28,1.2,.9,3.)
@sol
def tomettes(): hexagones_("tomettes",9,.35,1.2,.5,2.8)
def ciment_(nom,dessin,k=4,metres=.96):
    N=1024; a=N/k; im=toile(N)
    for j in range(k):
        for i in range(k): dessin(im,(i+.5)*a,(j+.5)*a,a)
    x,y=grille(N); u,v=x%a,y%a; d=np.minimum(np.minimum(u,a-u),np.minimum(v,a-v)); im[...,0]*=1+.05*bruit(N,24,1.2,2); num=(np.floor(y/a)*k+np.floor(x/a)).astype(int); im=peins(im,num,np.full((N,N),.5),2.2,.4,dv=.06); m=np.clip((1.5-d)/1.5+.4,0,.75); im[...,0]*=1-.42*m; range_("sols",nom,im,metres,cire=.6)
@sol
def ciment_etoile():
    def f(im,cx,cy,a):
        for q in range(4): forme(im,rond(cx+(q%2-.5)*a,cy+(q//2-.5)*a,a*.27),1); forme(im,rond(cx+(q%2-.5)*a,cy+(q//2-.5)*a,a*.17),2); forme(im,rond(cx+(q%2-.5)*a,cy+(q//2-.5)*a,a*.08),0)
        for q in range(8): forme(im,feuille(cx,cy,a*.40,a*.15,q*math.pi/4),1 if q%2==0 else 3)
        forme(im,rond(cx,cy,a*.075),2)
    ciment_("ciment_etoile",f)
@sol
def ciment_arcs():
    def f(im,cx,cy,a):
        s=1 if (round(cx/a-.5)+round(cy/a-.5))%2==0 else -1
        for r,c in((.70,1),(.58,0),(.50,3),(.30,0),(.22,2)):
            for q in(-1,1): forme(im,[(cx+q*a/2,cy-s*q*a/2)]+[(cx+q*a/2-q*math.cos(t)*r*a,cy-s*q*a/2+s*q*math.sin(t)*r*a) for t in np.linspace(0,math.pi/2,16)],c)
    N=1024; ciment_("ciment_arcs",f)
@sol
def ciment_fleur():
    def f(im,cx,cy,a):
        forme(im,[(cx-a*.5,cy),(cx,cy-a*.5),(cx+a*.5,cy),(cx,cy+a*.5)],1)
        for q in range(4): t=q*math.pi/2+math.pi/4; forme(im,rond(cx+math.cos(t)*a*.15,cy+math.sin(t)*a*.15,a*.125),0)
        forme(im,rond(cx,cy,a*.07),2)
        for q in range(4): t=q*math.pi/2+math.pi/4; forme(im,feuille(cx+math.cos(t)*a*.70,cy+math.sin(t)*a*.70,a*.32,a*.13,t+math.pi),3)
    ciment_("ciment_fleur",f)
@sol
def terrazzo(N=1024):
    im=toile(N); r=np.random.default_rng(12); im[...,0]*=1+.04*bruit(N,20,1.3,3)
    for i in range(620): s=r.uniform(4,15)*(1.7 if i%9==0 else 1); n=r.integers(5,8); t=np.sort(r.uniform(0,2*math.pi,n)); forme(im,[(cx,cy) for cx,cy in tourne([(math.cos(q)*s*r.uniform(.6,1.1),math.sin(q)*s*r.uniform(.5,.9)) for q in t],r.uniform(0,N),r.uniform(0,N))],1+i%3,r.uniform(.85,1.12))
    range_("sols","terrazzo",peins(im,fin=2.,vague=.6),1.2,cire=1.)
@sol
def pierre(N=1024,n=26):
    x,y=grille(N); r=np.random.default_rng(21); P=[]
    while len(P)<n:
        q=r.uniform(0,N,2)
        if all(np.hypot(*(np.abs(q-p)-N*(np.abs(q-p)>N/2)))>N/n**.5*.72 for p in P): P.append(q)
    best=np.full((N,N),1e9,np.float32); sec=best.copy(); num=np.zeros((N,N),int); wx,wy=x+9*bruit(N,14,1.2,4),y+9*bruit(N,14,1.2,5)
    for k,(cx,cy) in enumerate(P):
        for dx in(-N,0,N):
            for dy in(-N,0,N): q=np.hypot(wx-cx-dx,wy-cy-dy); m=q<best; sec=np.where(m,best,np.minimum(sec,q)); best=np.where(m,q,best); num[m]=k
    d=(sec-best)/2; im=toile(N); im[...,1]=np.clip(r.uniform(0,1,n)[num]+.12*bruit(N,30,1.,6),0,1); im[...,0]=.5*(1+r.uniform(-.1,.1,n)[num]+.07*bruit(N,26,1.,7)+0*np.exp(-((d-10)/6)**2)); im=peins(im,num,r.uniform(-1.5,1.5,n)[num],vague=.5); joint(im,d,5.5,2); range_("sols","pierre",im,1.5,cire=.3)
def tissee(nom,f,metres=.8,N=1024,genre="sols",**k):
    im=toile(N); f(im,N); im[...,0]*=1+.05*bruit(N,60,.8,3); im=peins(im,None,np.full((N,N),1.2),2.2,.8,dv=.10); r=bruit(N,256,.6,8); im[...,0]*=1+.05*r; range_(genre,nom,im,metres,**k)
@sol
def moquette(): tissee("moquette",lambda im,N:met(im,np.clip(bruit(N,90,.8,5)-.9,0,1),1),cire=0.)
@sol
def moquette_etoiles():
    def f(im,N):
        r=np.random.default_rng(31)
        for i in range(34): s=r.uniform(9,26); a=r.uniform(0,1); forme(im,tourne([(math.cos(t)*s*(1 if q%2==0 else .45),math.sin(t)*s*(1 if q%2==0 else .45)) for q,t in enumerate(np.linspace(0,2*math.pi,10,endpoint=False))],r.uniform(0,N),r.uniform(0,N),1,a),1 if i%4 else 2)
    tissee("moquette_etoiles",f,1.2,cire=0.)
@sol
def tatami(N=1024):
    x,y=grille(N); im=toile(N); a=N/2; i=np.floor(x/a).astype(int); u=x%a; im[...,0]=.5*(1+.05*np.sin(y*2*math.pi/8)*np.sign(np.sin(x*2*math.pi/64))+.06*bruit(N,40,.8,3)); im=peins(im,i,np.zeros((N,N)),2.,.08,dv=.05); b=np.minimum(u,a-u); m=np.clip((26-b)/2,0,1); met(im,m,1,1+.05*bruit(N,60,.8,6)); im[...,0]*=1-.35*np.clip((2.5-b)/2,0,1); range_("sols","tatami",im,1.8,cire=.1)
@sol
def beton(N=1024): im=toile(N); im[...,0]=.5*(1+.07*bruit(N,6,1.,3)+.05*bruit(N,22,1.,4)); im[...,1]=np.clip(.35+.3*bruit(N,5,1.,9),0,1); range_("sols","beton",peins(im,vague=1.3),2.4,cire=1.)
# ---------------------------------------------------------------- les papiers peints
PAPIERS={}
def papier(f): PAPIERS[f.__name__]=f; return f
def seme(n,N,ecart,graine):
    """Des places au hasard, jamais trop proches, qui se répètent."""
    r=np.random.default_rng(graine); P=[]; e=0
    while len(P)<n and e<9000:
        e+=1; q=r.uniform(0,N,2)
        if all(np.hypot(*np.minimum(np.abs(q-p),N-np.abs(q-p)))>ecart for p in P): P.append(q)
    return P,r
def imprime(nom,im,metres,**k): im[...,0]*=1+.045*bruit(im.shape[1],10,1.2,17,im.shape[0]); range_("papiers",nom,peins(im,None,np.full(im.shape[:2],1.2),2.,.7,dv=.05),metres,**k)
@papier
def uni(N=1024): im=toile(N); im[...,0]=.5*(1+.055*bruit(N,5,1.,2)+.045*bruit(N,16,1.,3)); im[...,1]=np.clip(.30+.30*bruit(N,4,1.,4),0,1); range_("papiers","uni",peins(im,vague=1.6,dv=.06),2.4)
@papier
def rayures(N=1024): x,y=grille(N); im=toile(N); met(im,np.clip(8*(np.sin(x*2*math.pi*4/N))+.5,0,1),1); imprime("rayures",im,.8)
@papier
def rayures_fines(N=1024):
    x,y=grille(N); im=toile(N)
    for d,l,c in((0,15,1),(38,5,2),(-38,5,2)): q=(x-128-d+128)%256-128; met(im,np.clip((l-abs(q))/1.5+.5,0,1),c)
    imprime("rayures_fines",im,.8)
@papier
def pois(N=1024):
    im=toile(N)
    for j in range(8):
        for i in range(8): forme(im,rond((i+.5*(j%2)+.25)*N/8,(j+.5)*N/8,N*.021),1)
    imprime("pois",im,.8)
@papier
def confettis(N=1024):
    im=toile(N); P,r=seme(74,N,86,3)
    for i,(x,y) in enumerate(P): a=r.uniform(0,math.pi); forme(im,tourne([(-19,-6),(19,-6),(19,6),(-19,6)],x,y,1,a) if i%3 else rond(x,y,10),1+i%3)
    imprime("confettis",im,.9)
@papier
def vichy(N=1024): x,y=grille(N); im=toile(N); a=(np.sin(x*2*math.pi*8/N)>0)*1.; b=(np.sin(y*2*math.pi*8/N)>0)*1.; im[...,1]=(a+b)/2; imprime("vichy",im,.8)
@papier
def feuillage(N=1024):
    im=toile(N); P,r=seme(12,N,235,5)
    for i,(x,y) in enumerate(P):
        a=r.uniform(-.6,.6)-math.pi/2+(math.pi if i%5==4 else 0); L=r.uniform(215,260); c=(1,3,1,2)[i%4]; pli=r.uniform(-.5,.5); tige=lambda t:(x+math.cos(a+pli*(t-.5))*L*(t-.5),y+math.sin(a+pli*(t-.5))*L*(t-.5)); forme(im,[tige(t) for t in np.linspace(0,.95,14)],c,.85,epais=5,ferme=False)
        for k in range(5):
            t=.16+.17*k; q=tige(t)
            for s in(-1,1): forme(im,feuille(q[0],q[1],L*.30*(1-.09*k),L*.105,a+pli*(t-.5)+s*.95),c,1+.10*s)
        forme(im,feuille(*tige(.93),L*.25,L*.10,a+pli*.45),c)
    imprime("feuillage",im,1.2)
@papier
def jungle(N=1024):
    im=toile(N); P,r=seme(15,N,190,8)
    for i,(x,y) in enumerate(P):
        a=r.uniform(-.7,.7)+(math.pi if i%2 else 0); s=r.uniform(120,150); c=1+i%3
        if i%3==0:      # grande feuille en cœur, fendue sur les bords
            forme(im,tourne(lisse([(0,.95),(.26,.72),(.55,.42),(.70,.02),(.58,-.36),(.26,-.52),(0,-.34),(-.26,-.52),(-.58,-.36),(-.70,.02),(-.55,.42),(-.26,.72)],6),x,y,s,a),c)
            for k,(y0,l) in enumerate(((-.18,.40),(.10,.42),(.36,.30))):
                for q in(-1,1): forme(im,tourne(lisse([(q*.80,y0+.10),(q*(.72-l),y0+.10),(q*(.80),y0+.24)],5),x,y,s,a),0)
            forme(im,tourne([(0,-.70),(0,.86)],x,y,s,a),c,1.30,epais=5,ferme=False)
        else:      # palme
            for k in range(9): t=(k-4)/4; forme(im,feuille(*tourne([(0,.5)],x,y,s,a)[0],s*(1.15-.35*abs(t)),s*.16,a-math.pi/2+t*1.25),c,1+.12*(k%2))
    imprime("jungle",im,1.3)
@papier
def fleurs(N=1024):
    im=toile(N); P,r=seme(20,N,170,14)
    for i,(x,y) in enumerate(P):
        s=r.uniform(40,60)
        for k in range(2): a=r.uniform(0,6.28); forme(im,feuille(x,y,s*2.0,s*.62,a),3,.92); forme(im,feuille(x,y,s*1.8,s*.55,a+.8),3,1.08)
        a=r.uniform(0,1)
        for k in range(5): t=a+k*2*math.pi/5; forme(im,rond(x+math.cos(t)*s*.55,y+math.sin(t)*s*.55,s*.42,24,.8,t),1,1+.06*(k%2))
        forme(im,rond(x,y,s*.27),2)
    P,r=seme(26,N,120,15)
    for x,y in P: forme(im,rond(x,y,9),2) if im[int(y),int(x),1]+im[int(y),int(x),2]<.1 else None
    imprime("fleurs",im,1.0)
@papier
def marguerites(N=1024):
    im=toile(N)
    for j in range(4):
        for i in range(4):
            x,y=(i+.5*(j%2)+.25)*N/4,(j+.5)*N/4
            for k in range(11): forme(im,feuille(x,y,66,22,k*2*math.pi/11+i),1,1+.05*(k%2))
            forme(im,rond(x,y,20),2)
    imprime("marguerites",im,.9)
@papier
def losanges(N=1024):
    x,y=grille(N); im=toile(N); u=(x/N*4+y/N*4)%1; v=(x/N*4-y/N*4)%1; d=np.minimum(np.minimum(u,1-u),np.minimum(v,1-v))*N/4*.707; i=(np.floor(x/N*4+y/N*4)+np.floor(x/N*4-y/N*4)).astype(int); met(im,(i%2==0)*1.,1); met(im,np.clip((3.2-d)/1.5+.5,0,1),2); imprime("losanges",im,.8)
def ecaille(nom,l,genre=PAPIERS):
    N=1024; im=toile(N); k=5; a=N/k
    for j in range(-1,2*k+2):
        for i in range(-1,k+1):
            x,y=(i+.5*(j%2)+.5)*a,j*a/2
            for r,c in l: forme(im,rond(x,y,a*r),c,boucle=False)
    return im
@papier
def eventails():
    N=1024; k=5; a=N/k; im=toile(N)
    for j in range(2*k+3):      # de bas en haut, chaque rang recouvre le précédent
        for i in range(-1,k+1):
            x,y=(i+.5*(j%2)+.5)*a,j*a/2-a/2
            for r,c in((.505,2),(.47,0),(.33,1),(.20,0),(.10,2)): forme(im,rond(x,y,a*r,48),c,boucle=False)
    imprime("eventails",im,.9)
@papier
def arcs(N=1024):
    im=toile(N); P,r=seme(12,N,240,19)
    for i,(x,y) in enumerate(P):
        for k,(e,c) in enumerate(((1,1),(.80,0),(.70,2),(.50,0),(.40,3),(.20,0))): forme(im,tourne([(math.cos(t)*88*e,-math.sin(t)*88*e) for t in np.linspace(0,math.pi,26)],x,y+30),c)
    imprime("arcs",im,1.1)
@papier
def nuages(N=1024):
    im=toile(N); P,r=seme(11,N,240,23)
    for i,(x,y) in enumerate(P):
        s=r.uniform(.7,1.15)
        for dx,dy,q in((-62,10,34),(-22,-12,46),(28,-6,40),(66,12,30),(0,16,40)): forme(im,rond(x+dx*s,y+dy*s,q*s),1 if i%3 else 2)
    imprime("nuages",im,1.3)
@papier
def etoiles(N=1024):
    im=toile(N); P,r=seme(46,N,105,27)
    for i,(x,y) in enumerate(P):
        s=r.uniform(12,28); n=5 if i%3 else 4; forme(im,tourne([(math.cos(t)*s*(1 if q%2==0 else .42),math.sin(t)*s*(1 if q%2==0 else .42)) for q,t in enumerate(np.linspace(0,2*math.pi,2*n,endpoint=False))],x,y,1,r.uniform(0,1)),1 if i%4 else 2)
    imprime("etoiles",im,1.1)
@papier
def chats(N=1024):
    im=toile(N)
    for j in range(4):
        for i in range(4):
            x,y=(i+.5*(j%2)+.25)*N/4,(j+.5)*N/4; k=(i+2*j)%4
            if k<2: forme(im,tourne(CHAT_ASSIS,x,y,150,0,1 if k else -1),1)
            elif k==2: [forme(im,tourne(q,x,y,74,.3),2) for q in PATTE]
            else: [forme(im,tourne(q,x,y,104,-.25),3) for q in POISSON]
    imprime("chats",im,1.0)
@papier
def minois(N=1024):
    im=toile(N)
    for j in range(4):
        for i in range(4):
            x,y=(i+.5*(j%2)+.25)*N/4,(j+.5)*N/4; c=1+(i+j)%2; forme(im,tourne(TETE,x,y,150),c)
            for s in(-1,1): forme(im,rond(x+s*26,y+8,8,20,1.3),0); [forme(im,[(x+s*44,y+26+q*7),(x+s*82,y+20+q*14)],0,epais=3,ferme=False) for q in(-1,0,1)]
            forme(im,[(x-7,y+26),(x+7,y+26),(x,y+34)],0)
    imprime("minois",im,1.0)
@papier
def poissons(N=1024):
    im=toile(N)
    for j in range(6):
        for i in range(4):
            x,y=(i+.5*(j%2)+.25)*N/4,(j+.5)*N/6; s=1 if j%2 else -1; c=1+(i+j)%3; forme(im,tourne(POISSON[0],x,y,140,.06*s,s),c)
            for q in(.10,-.06): forme(im,tourne([(q+.03*math.sin(t),.13*math.cos(t)) for t in np.linspace(0,math.pi,9)],x,y,140,.06*s,s),0,epais=4,ferme=False)
            forme(im,rond(*tourne([(.33,-.03)],x,y,140,.06*s,s)[0],6),0)
    imprime("poissons",im,1.0)
@papier
def vagues(N=1024):
    x,y=grille(N); im=toile(N); q=(y+34*np.sin(x*2*math.pi*3/N))/N*8; k=np.floor(q).astype(int)%4; f=q-np.floor(q)
    for c in(1,2,3): met(im,((k==c)*1.),c)
    im[...,0]*=1-.10*np.exp(-(np.minimum(f,1-f)*N/8/3)**2); imprime("vagues",im,1.0)
@papier
def collines(N=1024):
    x,y=grille(N); im=toile(N)
    for k,(h,a,c,g) in enumerate(((.62,.09,1,3),(.74,.07,2,5),(.86,.06,3,7))): l=N*(h+a*(.6*np.sin(x*2*math.pi*(1+k%2)/N+k*2)+.4*np.sin(x*2*math.pi*(2+k)/N+g))); met(im,np.clip(y-l+.5,0,1),c,1+.06*np.clip((y-l)/160,0,1))
    forme(im,rond(N*.7,N*.30,70),1,1.1); imprime("collines",im,2.6,hauteur=2.6)
@papier
def lambris(N=1024):
    x,y=grille(N); a=N/8; u=x%a; d=np.minimum(u,a-u); num=np.floor(x/a).astype(int); r=np.random.default_rng(7); im=toile(N); ve=veines(N,num,y,u,.9); im[...,1]=np.clip(r.uniform(0,.7,8)[num]+.08*ve,0,1); im[...,0]=.5*(1+.04*ve+r.uniform(-.04,.04,8)[num]+0*np.exp(-((d-8)/4)**2)); im=peins(im,num,np.full((N,N),math.pi/2),2.4,.06,dv=.05); joint(im,d,3.4,2); range_("papiers","lambris",im,.8)
@papier
def briques(N=1024,rg=14,k=5):
    x,y=grille(N); h=N/rg; j=np.floor(y/h).astype(int); w=N/k; X=x+(j%2)*w/2; i=np.floor(X/w).astype(int)%k; u,v=X%w,y%h; d=np.minimum(np.minimum(u,w-u),np.minimum(v,h-v))+1.6*bruit(N,80,.8,2); num=j*k+i; r=np.random.default_rng(9); im=toile(N); im[...,1]=np.clip(r.uniform(0,1,rg*k)[num]+.10*bruit(N,40,.9,3),0,1); im[...,0]=.5*(1+r.uniform(-.10,.10,rg*k)[num]+.07*bruit(N,50,.8,4)); im=peins(im,num,np.zeros((N,N)),2.4,.4); joint(im,d,5.,2); range_("papiers","briques",im,1.1)
@papier
def metro(N=1024,rg=10,k=5):
    x,y=grille(N); h=N/rg; j=np.floor(y/h).astype(int); w=N/k; X=x+(j%2)*w/2; i=np.floor(X/w).astype(int)%k; u,v=X%w,y%h; d=np.minimum(np.minimum(u,w-u),np.minimum(v,h-v)); num=j*k+i; r=np.random.default_rng(9); im=toile(N); im[...,0]=.5*(1+r.uniform(-.05,.05,rg*k)[num]+0*np.exp(-((d-12)/6)**2)*(np.where(v<h/2,1,-.8))); im[...,1]=np.clip(r.uniform(-.3,.5,rg*k)[num],0,1); im=peins(im,num,np.zeros((N,N)),2.4,.2,dv=.04); joint(im,d,3.6,2); range_("papiers","metro",im,.8,cire=.5)
@papier
def zelliges(N=1024,k=8): 
    x,y=grille(N); a=N/k; i,j=np.floor(x/a).astype(int),np.floor(y/a).astype(int); u,v=x%a,y%a; d=np.minimum(np.minimum(u,a-u),np.minimum(v,a-v)); num=j*k+i; r=np.random.default_rng(10); im=toile(N); im[...,1]=np.clip(r.normal(.4,.35,k*k)[num],0,1); im[...,0]=.5*(1+r.uniform(-.13,.13,k*k)[num]+.05*bruit(N,30,1.,4)+(u/a-.5)*r.uniform(-.2,.2,k*k)[num]); im=peins(im,num,r.uniform(-1,1,k*k)[num],vague=.4); joint(im,d,3.,2); range_("papiers","zelliges",im,.8,cire=.7)
@papier
def panneaux(N=1024):
    """Boiserie à moulures : deux grands panneaux l'un au-dessus de l'autre."""
    x,y=grille(N); im=toile(N); im[...,0]=.5*(1+.03*bruit(N,14,1.,3))
    MOULE=[]
    def cadre(x0,y0,x1,y1): 
        dx=np.minimum(x-x0,x1-x); dy=np.minimum(y-y0,y1-y); d=np.minimum(dx,dy); hg=((x-x0)<(x1-x))*(dx<dy)+((y-y0)<(y1-y))*(dy<=dx)
        MOULE.append(np.where((d>-6)&(d<24),.011*np.sin(np.clip((d+6)/30,0,1)*math.pi)**.8+.0035*np.cos(np.clip((d+6)/30,0,1)*4*math.pi)*(d>-6)*(d<24)-.0035,0)); im[...,0]*=1-.30*np.exp(-((d-22)/5)**2)-.22*np.exp(-((d+5)/4)**2)
        im[...,1]=np.where((d>20),.25,im[...,1])
    cadre(90,60,N-90,N*.64); cadre(90,N*.72,N-90,N-70); im=peins(im,clair=.25,relief=.4,mat=(.42,.3)); creuse(cv2.GaussianBlur(sum(MOULE).astype(np.float32),(0,0),1.)); range_("papiers","panneaux",im,2.6/2.5,hauteur=2.6)
# ---------------------------------------------------------------- les tapis (W points de large)
# ---------------------------------------------------------------- les sols du jardin
def brins(im,n,l,e,c,graine,v0=.75,v1=1.25,champ=None):
    """Des coups de pinceau courts, comme des brins d'herbe vus d'en haut."""
    N=im.shape[1]; r=np.random.default_rng(graine)
    for i in range(n):
        x,y=r.uniform(0,N,2); a=r.uniform(0,6.28) if champ is None else champ[int(y),int(x)]+r.normal(0,.5); q=l*r.uniform(.6,1.3); forme(im,feuille(x,y,q,e*r.uniform(.7,1.3),a,6),c if np.isscalar(c) else c[int(r.integers(len(c)))],r.uniform(v0,v1))
def pre(nom,metres,herbe=(9000,34,7),fleurs=(),v=.16,N=1024,**k):
    """Une pelouse : le fond en nuages, les brins, puis les petites fleurs : (combien, rayon, couleur, pétales)."""
    im=toile(N); im[...,1]=np.clip(.55+.28*bruit(N,9,1.2,2)+.16*bruit(N,40,.9,3),0,1); im[...,0]=.5*(1+v*.5*bruit(N,16,1.,4)); ch=2.2*bruit(N,7,1.4,5); n,l,e=herbe; brins(im,n//2,l,e,1,11,.62,1.0,ch); brins(im,n//2,l,e,0,12,.80,1.22,ch); r=np.random.default_rng(6)
    for n,ra,c,p in fleurs:
        for i in range(n):
            x,y=r.uniform(0,N,2); a=r.uniform(0,1.2)
            if p: [forme(im,rond(x+math.cos(a+q*6.283/p)*ra*.62,y+math.sin(a+q*6.283/p)*ra*.62,ra*.46,10,1.),c,r.uniform(.92,1.12)) for q in range(p)]
            else: forme(im,rond(x,y,ra,12),c,r.uniform(.85,1.15))
    range_("sols",nom,peins(im,ang=ch,vague=.9,dv=.09,fin=2.2),metres,cire=0.,dehors=True,**k)
def nature(nom,photo,metres,clair=1.,relief=1.,mat=(.85,.3),chute=1.,N=1024,ecrit=True,cire=0.,**k):
    """Un sol pris tel quel en photo : la clarté, et laquelle des deux premières couleurs, d'après sa teinte."""
    q,s,r,c=vraies.pose(photo,(N,N),metres,taille=metres/max(1,round(metres/vraies.TAILLE[photo]))); im=toile(N); im[...,0]=.5*np.clip(1+(q-1)*clair,.12,2.); z=cv2.GaussianBlur(c,(0,0),1.5); h=(z[...,0]-z[...,1]*.5-z[...,2]*.5)/(z.mean(-1)+.01); lo,hi=np.percentile(h,(8,92)); im[...,1]=np.clip((h-lo)/(hi-lo+1e-6),0,1)*chute; ETAT.update(s=s*relief,r=np.clip(mat[0]+(r-r.mean())*mat[1],.05,1),m={})
    if ecrit: range_("sols",nom,im,metres,cire=cire,dehors=True,**k)
    return im
@sol
def gazon(): nature("gazon","Grass004",1.3,1.1,brins=dict(h=.075,serre=62,cases=[0]))
@sol
def prairie(): nature("prairie","Ground037",2.,1.,brins=dict(h=.17,serre=46,cases=[0,1,1,3,5]))
@sol
def trefle(): nature("trefle","Moss001",1.,1.,brins=dict(h=.06,serre=30,cases=[0,3]))
@sol
def mousse(): nature("mousse","Moss002",1.4,1.3)
def cailloux(im,n,r0,r1,cs,graine,v0=.80,v1=1.2,ombre=.5):
    N=im.shape[1]; r=np.random.default_rng(graine)
    for i in range(n):
        x,y=r.uniform(0,N,2); s=r.uniform(r0,r1); a=r.uniform(0,3.14); e=r.uniform(.62,.95); c=cs[int(r.integers(len(cs)))]; v=r.uniform(v0,v1); forme(im,rond(x+s*.16,y+s*.22,s*1.08,12,e,a),c,v*ombre); forme(im,rond(x,y,s,12,e,a),c,v*.92); forme(im,rond(x-s*.18,y-s*.22,s*.62,10,e,a),c,v*1.12)
@sol
def gravier(): nature("gravier","Gravel022",1.1,1.25,1.3)
@sol
def galets(): nature("galets","ganges_river_pebbles",1.6,1.1,1.2,(.55,.5),cire=.04)
@sol
def sable(): nature("sable","Ground054",1.5,1.3,1.5)
@sol
def copeaux(): nature("copeaux","Ground048",1.5,1.15,1.2)
@sol
def terre(): nature("terre","brown_mud_03",1.4,1.1,1.1)
def en_morceaux(N,n,graine,wob=11,serre=.72):
    """Des pierres plates ajustées : qui est où, et à quelle distance du bord."""
    x,y=grille(N); r=np.random.default_rng(graine); P=[]; best=np.full((N,N),1e9,np.float32); sec=best.copy(); num=np.zeros((N,N),int); wx,wy=x+wob*bruit(N,14,1.2,4),y+wob*bruit(N,14,1.2,5)
    while len(P)<n:
        q=r.uniform(0,N,2)
        if all(np.hypot(*(np.abs(q-p)-N*(np.abs(q-p)>N/2)))>N/n**.5*serre for p in P): P.append(q)
    for k,(cx,cy) in enumerate(P):
        for dx in(-N,0,N):
            for dy in(-N,0,N): q=np.hypot(wx-cx-dx,wy-cy-dy); m=q<best; sec=np.where(m,best,np.minimum(sec,q)); best=np.where(m,q,best); num[m]=k
    return (sec-best)/2,num,r
@sol
def dalles_herbe(N=1024):
    d,num,r=en_morceaux(N,15,22,14); d=d+6*bruit(N,30,1.,8); im=toile(N); im[...,1]=np.clip(r.uniform(0,.9,15)[num]+.14*bruit(N,30,1.,6),0,1); im[...,0]=.5*(1+r.uniform(-.09,.10,15)[num]+.08*bruit(N,26,1.,7)+0*np.exp(-((d-24)/8)**2)); im=peins(im,num,r.uniform(-1.5,1.5,15)[num],vague=.5); h=toile(N); h[...,2]=1; h[...,1]=np.clip(.5+.35*bruit(N,40,.9,3),0,1); h[...,0]=.42
    s,r_=ETAT["s"],ETAT["r"]; g=nature("","Grass004",1.9,1.1,ecrit=False); h[...,0]=g[...,0]; h[...,1]=g[...,1]; m=np.clip((17-d)/4+.5+.35*bruit(N,160,.8,9),0,1)[...,None]; b=np.clip((d-15)/16,0,1); ETAT["s"]=s*(1-m)+ETAT["s"]*m; ETAT["r"]=r_*(1-m[...,0])+.95*m[...,0]; creuse(.012*(b*(2-b)).astype(np.float32),1.9); im[...,0]*=.62+.38*np.clip((d-15)/9,0,1); range_("sols","dalles_herbe",im*(1-m)+h*m,1.9,cire=.05,dehors=True)
@sol
def paves(N=1024):
    x,y=grille(N); r=np.random.default_rng(13); n=9; h=N/n; X=x+5*bruit(N,16,1.1,4); Y=y+5*bruit(N,16,1.1,5); l=np.floor(Y/h).astype(int)%n; X=X+(l%2)*h*.62; c=np.floor((X%N)/(N/7)).astype(int)%7; num=l*7+c; u=(X%N)%(N/7); v=Y%h; q=16; dx=np.maximum(np.abs(u-N/14)-N/14+q+6,0); dy=np.maximum(np.abs(v-h/2)-h/2+q+6,0); d=q-np.hypot(dx,dy)
    im=toile(N); im[...,1]=np.clip(r.uniform(0,1,63)[num]+.12*bruit(N,30,1.,6),0,1); im[...,0]=.5*(1+r.uniform(-.12,.12,63)[num]+.07*bruit(N,26,1.,7)+0*np.exp(-((d-9)/6)**2)-.10*((v/h)-.5)); im=peins(im,num,r.uniform(-1.5,1.5,63)[num],vague=.5); joint(im,d,3.,2,.9); range_("sols","paves",im,1.35,cire=.10,dehors=True)
@sol
def terrasse(N=1024):
    x,y=grille(N); r=np.random.default_rng(17); n=8; h=N/n; l=np.floor(y/h).astype(int); v=y%h; num=l; ve=veines(N,num,x,y,1.0,5); im=toile(N); im[...,1]=np.clip(r.uniform(0,.8,n)[num]+.20*ve,0,1); im[...,0]=.5*(1+r.uniform(-.10,.10,n)[num]+.10*ve-.10*(np.cos(v/h*2*math.pi*5)>.72)); d=np.minimum(v,h-v)
    im=peins(im,num,np.zeros((N,N)),vague=.15); joint(im,d,5.,2,.5)
    for i in range(n):
        for k in(.12,.62): forme(im,rond(N*k,(i+.28)*h,5,12),2,.8); forme(im,rond(N*k,(i+.72)*h,5,12),2,.8)
    range_("sols","terrasse",im,1.15,cire=.22,dehors=True)
TAPIS={}
def tapis(f): TAPIS[f.__name__]=f; return f
def bord(im,l,m=0.):
    """Des bandes tout autour : (de, à, couleur) en mètres."""
    H,L=im.shape[:2]; x,y=grille(L,H); K=im.K if hasattr(im,"K") else 1
def tisse(nom,im,metres,rond_=False,**k): H,L=im.shape[:2]; im[...,0]*=1+.04*bruit(L,40,.9,3,H); im=peins(im,None,np.zeros((H,L)),2.2,.5,boucle=False,dv=.08); y=grille(L,H)[1]; im[...,0]*=1+.035*np.sin(y*2*math.pi/5.5)+.03*bruit(L,200,.6,8,H); range_("tapis",nom,im,metres,rond=rond_,**k)
def rect(lx,ly,N=1024): im=toile(N,round(N*ly/lx)); x,y=grille(N,im.shape[0]); K=N/lx; t=lambda s:.0022*bruit(N,24,1.2,s,im.shape[0]); d=np.minimum(np.minimum(x/K,lx-x/K),np.minimum(y/K,ly-y/K))+t(3); return im,x/K,y/K,d,K
@tapis
def bandes():
    im,x,y,d,K=rect(1.9,1.3); q=np.random.default_rng(2)
    X=x+.0022*bruit(1024,24,1.2,4,im.shape[0]); p=0; i=0
    while p<1.9: l=q.uniform(.04,.17); met(im,((X>=p)&(X<p+l))*1.,(0,1,0,2,3,0,2,1)[i%8]); p+=l; i+=1
    tisse("bandes",im,(1.9,1.3),franges=1)
@tapis
def berbere():
    im,x,y,d,K=rect(2.2,1.5); u=(x/.55+y/.5)+.02*bruit(1024,30,1.,4,im.shape[0]); v=(x/.55-y/.5)+.02*bruit(1024,30,1.,5,im.shape[0])
    for q in(u,v): f=abs((q%1)-.5); met(im,np.clip((.035-f)/.012+.5,0,1),1)
    m=np.hypot((u%1)-.0,0); a=np.maximum(abs((u%1)-.5),abs((v%1)-.5)); tisse("berbere",im,(2.2,1.5),franges=1,epais=1)
@tapis
def medaillon():
    im,x,y,d,K=rect(2.3,1.55); met(im,(d<.045)*1.,1); met(im,((d>.06)&(d<.075))*1.,2); met(im,((d>.09)&(d<.22))*1.,3); met(im,((d>.235)&(d<.25))*1.,2); H,L=im.shape[:2]
    for k in range(64):      # une ronde de petites fleurs dans la bordure
        t=(k+.5)/64*2*(2.3+1.55-4*.155); lx,ly=2.3-.31,1.55-.31; px,py=(t,0) if t<lx else (lx,t-lx) if t<lx+ly else (2*lx+ly-t,ly) if t<2*lx+ly else (0,2*(lx+ly)-t); cx,cy=(px+.155)*K,(py+.155)*K
        for q in range(4): forme(im,rond(cx+math.cos(q*1.571+.785)*.017*K,cy+math.sin(q*1.571+.785)*.017*K,.014*K),0 if k%2 else 1,boucle=False)
    cx,cy=L/2,H/2
    for r,c in((.52,1),(.48,2),(.45,3),(.30,0),(.27,1),(.14,2),(.10,0)): n=16; forme(im,lisse([(cx+math.cos(t)*r*K*(1.25)*(1+.10*(q%2)),cy+math.sin(t)*r*K*.92*(1+.10*(q%2))) for q,t in enumerate(np.linspace(0,2*math.pi,n,endpoint=False))],6),c,boucle=False)
    for q in range(12): t=q*math.pi/6; forme(im,feuille(cx+math.cos(t)*.17*K*1.25,cy+math.sin(t)*.17*K*.92,.10*K,.04*K,math.atan2(math.sin(t)*.92,math.cos(t)*1.25)),2 if q%2 else 1,boucle=False)
    for sx in(-1,1):
        for sy in(-1,1):
            X,Y=cx+sx*.86*K,cy+sy*.485*K
            for r,c in((.155,1),(.115,2),(.07,0)): forme(im,rond(X,Y,r*K),c,boucle=False)
    tisse("medaillon",im,(2.3,1.55),franges=1)
@tapis
def carres():
    im,x,y,d,K=rect(1.8,1.8); i,j=np.floor(x/.3).astype(int),np.floor(y/.3).astype(int); q=np.random.default_rng(6).integers(0,4,(7,7)); X=x+.002*bruit(1024,24,1.,3); u,v=abs(X%.3-.15),abs(y%.3-.15); m=np.maximum(u,v); im[...,1:]=CODE[q[j.clip(0,6),i.clip(0,6)]]; im2=CODE[(q[j.clip(0,6),i.clip(0,6)]+1)%4]; im[...,1:]=np.where((m<.075)[...,None],im2,im[...,1:]); tisse("carres",im,(1.8,1.8))
@tapis
def simple(): im,x,y,d,K=rect(2.0,1.4); met(im,((d>.05)&(d<.075))*1.,1); met(im,((d>.095)&(d<.105))*1.,1); tisse("simple",im,(2.0,1.4),epais=1)
@tapis
def feuilles_():
    im,x,y,d,K=rect(2.1,1.4); r=np.random.default_rng(9); met(im,(d<.03)*1.,1)
    for i in range(45): cx,cy=.18+(i%9)*.218+r.uniform(-.03,.03),.20+(i//9)*.25+r.uniform(-.03,.03); a=r.uniform(0,6.28); forme(im,feuille(cx*K,cy*K,.30*K,.12*K,a),1+i%3,boucle=False); forme(im,[(cx*K,cy*K),(cx*K+math.cos(a)*.29*K,cy*K+math.sin(a)*.29*K)],0,epais=3,boucle=False,ferme=False)
    tisse("feuilles",im,(2.1,1.4))
@tapis
def minous():
    im,x,y,d,K=rect(1.9,1.25); met(im,(d<.05)*1.,1); met(im,((d>.07)&(d<.085))*1.,2)
    for i,(cx,cy) in enumerate(((.45,.62),(.95,.62),(1.45,.62))):
        forme(im,tourne(TETE,cx*K,cy*K,.44*K),(1,3,2)[i],boucle=False)
        for s in(-1,1): forme(im,rond((cx+s*.072)*K,(cy+.02)*K,.022*K,20,1.25),0,boucle=False); [forme(im,[((cx+s*.12)*K,(cy+.075+q*.018)*K),((cx+s*.235)*K,(cy+.062+q*.036)*K)],0,epais=4,boucle=False,ferme=False) for q in(-1,0,1)]
        forme(im,[((cx-.02)*K,(cy+.068)*K),((cx+.02)*K,(cy+.068)*K),(cx*K,(cy+.092)*K)],0,boucle=False)
    tisse("minous",im,(1.9,1.25))
def polaire(R,N=1024): im=toile(N); x,y=grille(N); u,v=(x/N-.5)*2,(y/N-.5)*2; t=np.arctan2(v,u); return im,np.hypot(u,v)+.0022*bruit(N,30,1.2,4),t,u,v
@tapis
def cercles():
    im,r,t,u,v=polaire(1)
    for a,b,c in((.0,.16,1),(.22,.36,2),(.42,.60,0),(.60,.66,1),(.72,.84,3),(.92,1.2,1)): met(im,((r>=a)&(r<b))*1.,c)
    tisse("cercles",im,(1.6,1.6),True)
@tapis
def tresse(): im,r,t,u,v=polaire(1); k=np.floor(r*13).astype(int); im[...,1:]=CODE[np.array((0,1,0,2,0,3,0,1,0,2,0,3,0,1,0,2,0))[k.clip(0,16)]]; f=r*13%1; im[...,0]*=1+.12*np.sin(t*(k+1)*9+f*3)-.25*np.exp(-(np.minimum(f,1-f)/.07)**2); tisse("tresse",im,(1.5,1.5),True,epais=1)
@tapis
def marguerite():
    im,r,t,u,v=polaire(1); N=1024; met(im,(r>.93)*1.,1)
    for k in range(14): a=k*2*math.pi/14; forme(im,feuille(N/2+math.cos(a)*N*.05,N/2+math.sin(a)*N*.05,N*.38,N*.125,a,24),1,1+.05*(k%2),boucle=False)
    forme(im,rond(N/2,N/2,N*.105,60),2,boucle=False); tisse("marguerite",im,(1.5,1.5),True)
@tapis
def soleil():
    im,r,t,u,v=polaire(1); k=np.floor((t/math.pi+1)*12).astype(int)%2; met(im,((r>.42)&(r<.88)&(k==0))*1.,1); met(im,(r<.34)*1.,2); met(im,((r>.38)&(r<.42))*1.,1); met(im,(r>.92)*1.,3); tisse("soleil",im,(1.7,1.7),True)
@tapis
def pasteque(): 
    im,r,t,u,v=polaire(1); met(im,(r>.80)*1.,1); met(im,(r>.88)*1.,2); N=1024; q=np.random.default_rng(3)
    for R,n in((.28,7),(.52,13),(.68,17)):
        for k in range(n): a=k*2*math.pi/n+R*3; forme(im,feuille(N/2+math.cos(a)*R*N/2-math.cos(a)*18,N/2+math.sin(a)*R*N/2-math.sin(a)*18,38,20,a),3,boucle=False)
    tisse("pasteque",im,(1.4,1.4),True)
@tapis
def mandala():
    im,r,t,u,v=polaire(1); N=1024; met(im,(r>.94)*1.,3); met(im,((r>.84)&(r<.89))*1.,1)
    for R,L,l,n,c in((.44,.36,.15,16,1),(.30,.30,.13,12,2),(.16,.24,.11,10,3)):
        for k in range(n): a=k*2*math.pi/n+R*2; forme(im,feuille(N/2+math.cos(a)*R*N/2,N/2+math.sin(a)*R*N/2,L*N/2,l*N/2*1.3,a,20),c,boucle=False)
    forme(im,rond(N/2,N/2,N*.09,50),1,boucle=False); forme(im,rond(N/2,N/2,N*.05,50),0,boucle=False); tisse("mandala",im,(1.8,1.8),True)
@tapis
def peluche(N=1024): im=toile(N); im[...,0]=.5*(1+.10*bruit(N,60,.8,3)+.05*bruit(N,14,1.,4)); im[...,1]=np.clip(.2+.25*bruit(N,30,1.,6),0,1); im=peins(im,vague=1.4,dv=.12,fin=2.6); range_("tapis","peluche",im,1.2,epais=2)
# les allées et les parterres : des tapis pour le jardin
def bande(nom,sol,m,rond_=False,N=1024,**k):
    """Un morceau de sol du jardin, à poser où l'on veut."""
    lis=lambda s: cv2.imread(f"{JEU}sols/{sol}{s}.webp")[...,::-1].astype(np.float32)/255
    im,re=lis(""),lis("_relief"); g=FAITS.get(f"sols/{sol}") or json.load(open(W+"../out/revetements.json"))[f"sols/{sol}"]; p=N/max(m); l,h=round(g["metres"]*p),round(g["metres"]*p*im.shape[0]/im.shape[1]); H,L=round(m[1]*p),round(m[0]*p)
    im,re=(np.tile(cv2.resize(x,(l,h),interpolation=cv2.INTER_AREA),(H//h+2,L//l+2,1))[:H,:L] for x in(im,re)); ETAT.update(s=re[...,:2]*2-1,r=re[...,2]); range_("tapis",nom,im,m,rond=rond_,dehors=True,**k)
@tapis
def allee_gravier(): bande("allee_gravier","gravier",(2.0,.9))
@tapis
def allee_paves(): bande("allee_paves","paves",(2.0,.9))
@tapis
def allee_dalles(): bande("allee_dalles","dalles_herbe",(2.0,1.0))
@tapis
def allee_copeaux(): bande("allee_copeaux","copeaux",(2.0,.9))
@tapis
def terrasse_bois(): bande("terrasse_bois","terrasse",(2.4,2.0))
@tapis
def terrasse_carreaux(): bande("terrasse_carreaux","carreaux",(2.4,2.0))
@tapis
def parterre(): bande("parterre","terre",(1.8,.8))
@tapis
def parterre_rond(): bande("parterre_rond","terre",(1.4,1.4),True)
@tapis
def cour_paves(): bande("cour_paves","paves",(2.2,2.2),True)
@tapis
def cour_gravier(): bande("cour_gravier","gravier",(2.2,2.2),True)
@tapis
def bac_a_sable(): bande("bac_a_sable","sable",(1.6,1.6))
T0=time.time()
if __name__=="__main__":
    veut=sys.argv[1:]; os.makedirs(W+"../out",exist_ok=True); j=W+"../out/revetements.json"; tout=json.load(open(j)) if os.path.exists(j) else {}
    for d in(SOLS,PAPIERS,TAPIS):
        for n,f in d.items():
            if not veut or n in veut or n.rstrip('_') in veut: NOM=n.rstrip('_'); ETAT.clear(); f()
    tout=json.load(open(j)) if os.path.exists(j) else {}; tout.update(FAITS); json.dump(tout,open(j,"w"),indent=1)
