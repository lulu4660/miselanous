"""La planche des feuillages du jardin -> maison/verdure.png : quatre touffes d'arbre (512 x 512, reprises du quartier), puis 24 plantes (256 x 512).

Comme pour les papiers, une recette et pas des couleurs : rouge = le ton (0 ombre, 1 lumière), vert = une fleur ou un fruit, bleu = son cœur.
Le jeu les teint : un même tulipier se décline ainsi dans toutes les couleurs. python3 verdure.py
"""
import math,os; import numpy as np,cv2
from scipy.ndimage import distance_transform_edt as dist
W=os.path.dirname(os.path.abspath(__file__))+"/"; N=2; w,hh=256*N,512*N; rng=np.random.default_rng(11)
CASES=["herbe","herbe_haute","graminee","marguerite","tulipe","cosmos","lavande","lupin","tournesol","rose_tremiere","rosier","hortensia","narcisse","salade","carotte","tomate","roseau","menthe","geranium","fougere","mais","pensee","pampa","pivoine"]
F=lambda t,f=0.,c=0.:np.array([t,f,c],np.float32)
def ell(im,x,y,a,b,ang,c): cv2.ellipse(im,(int(x*16),int(y*16)),(max(1,int(a*16)),max(1,int(b*16))),float(ang),0,360,(*[float(np.clip(q,0,1)) for q in c],1.),-1,cv2.LINE_AA,4)
def poly(im,l,c): cv2.fillPoly(im,[np.round(np.array(l)*16).astype(np.int32)],(*[float(np.clip(q,0,1)) for q in c],1.),cv2.LINE_AA,4)
def brin(im,x,l,p,e,t0,t1,bas=None):
    """Une tige qui se courbe, du ton t0 au pied au ton t1 en haut ; rend son bout."""
    y0=bas or hh-2; t=np.linspace(0,1,12); p=float(np.clip(x+p*l,.08*w,.92*w)-x)/l; X=x+p*l*t**1.8; Y=y0-l*t*(1-.10*abs(p)*t); E=e*(1-t)**.7*.5+.6
    for i in range(11): m=t[i]; poly(im,((X[i]-E[i],Y[i]),(X[i]+E[i],Y[i]),(X[i+1]+E[i+1],Y[i+1]),(X[i+1]-E[i+1],Y[i+1])),F(t0*(1-m)+t1*m))
    return X[-1],Y[-1]
def touffe(im,n,l0,l1,e=9.,x0=.18,x1=.82):
    for i in range(n): z=i/n; l=rng.uniform(l0,l1)*(1-.35*z); brin(im,rng.uniform(x0,x1)*w,l,rng.normal(0,.28),e*rng.uniform(.7,1.3)*N/2,.10+.25*z,rng.uniform(.35,1.))
def petales(im,x,y,n,r,l,rc,ap=.75,a0=0.,t=.7,coeur=True):
    """Des pétales en rond ; ap : l'aplatissement, la fleur est vue un peu de côté."""
    for i in range(n): a=a0+i*2*math.pi/n+rng.normal(0,.05); lum=t+.22*(-math.sin(a))*-1*.6+rng.uniform(-.10,.10); ell(im,x+math.cos(a)*r*.6,y+math.sin(a)*r*.6*ap,r*.52,l,math.degrees(math.atan2(math.sin(a)*ap,math.cos(a))),F(lum,1))
    if coeur: ell(im,x,y,rc,rc*ap,0,F(.55,1,1)); ell(im,x-rc*.25,y-rc*.3,rc*.5,rc*.4,0,F(.85,1,1))
def feuille(im,x,y,a,l,g,t):
    """Une feuille pointue, sa moitié à l'ombre et sa nervure."""
    k=np.linspace(0,1,9); h=np.sin(np.pi*k**.8)*g/2; c,s=math.cos(a),math.sin(a); P=lambda u,v:(x+u*c-v*s,y+u*s+v*c)
    poly(im,[P(q*l,j) for q,j in zip(k,h)]+[P(q*l,0) for q in k[::-1]],F(t)); poly(im,[P(q*l,-j) for q,j in zip(k,h)]+[P(q*l,0) for q in k[::-1]],F(t*.78)); cv2.line(im,tuple(int(q*16) for q in P(0,0)),tuple(int(q*16) for q in P(l*.92,0)),(*F(min(1,t*1.25)).tolist(),1.),2,cv2.LINE_AA,4)
def feuillu(im,n,y0,y1,l,x0=.2,x1=.8,t0=.12,t1=.95,g=.55):
    """Un buisson : du fond sombre aux feuilles claires du dessus."""
    for i in range(n): z=i/n; u=rng.uniform(-1,1); y=y1+(y0-y1)*rng.random()**(1-.4*z); lar=1-.55*((y1-y)/max(y1-y0,1))**2; feuille(im,((x0+x1)/2+u*(x1-x0)/2*lar)*w,y,rng.uniform(0,6.28) if z<.4 else -math.pi/2+u*1.5+rng.normal(0,.5),l*rng.uniform(.75,1.2),l*g,t0+(t1-t0)*z*rng.uniform(.75,1.1))
def rose(im,x,y,r):
    ell(im,x,y,r,r*.90,0,F(.50,1)); [ell(im,x+math.cos(a)*r*.42,y+math.sin(a)*r*.38,r*.58,r*.42,math.degrees(a)+90,F(.62+.20*(a>3),1)) for a in np.linspace(0,6.28,6)[:-1]]
    for q,t in((.52,.45),(.40,.80),(.27,.42),(.16,.85)): ell(im,x+r*.05,y-r*.06,r*q,r*q*.86,20,F(t,1))
def cases(k):
    im=np.zeros((hh,w,4),np.float32); nom=CASES[k]
    if nom=="herbe":      # la pelouse : des brins larges, en éventail, qui se lisent de loin
        for i in range(17): z=i/17; u=((i*7)%17)/16*2-1; brin(im,w*(.5+.24*u),hh*rng.uniform(.62,.96)*(1-.30*z)*(1-.18*abs(u)),u*.34+rng.normal(0,.10),w*rng.uniform(.10,.15),.24+.22*z,rng.uniform(.55,1.))
    elif nom=="herbe_haute": touffe(im,34,hh*.50,hh*.96,17)
    elif nom=="graminee":
        touffe(im,46,hh*.35,hh*.66,8,.34,.66)
        for i in range(15):
            x,y=brin(im,w*rng.uniform(.36,.64),hh*rng.uniform(.66,.97),rng.normal(0,.26),4,.35,.8)
            for j in range(12): ell(im,x+rng.normal(0,3),y+j*hh*.011,8*(.5+.7*j/12),5,rng.uniform(50,130),F(rng.uniform(.6,1),1))
    elif nom=="marguerite":
        touffe(im,26,hh*.2,hh*.45)
        for i in range(7): x,y=brin(im,w*(.16+.113*i),hh*rng.uniform(.42,.88),rng.normal(0,.12),7,.3,.6); petales(im,x,y,13,46,12,17,.72,t=.88)
    elif nom=="tulipe":
        for i in range(16): a=rng.normal(0,.42); feuille(im,w*rng.uniform(.18,.82),hh*.985,-math.pi/2+a,hh*rng.uniform(.34,.58),44,.25+.045*i)
        for i in range(6):
            x,y=brin(im,w*(.15+.14*i),hh*rng.uniform(.58,.86),rng.normal(0,.05),11,.35,.6); r=40
            for dx,l,t in((0,1.1,.45),(-.55,1.,.62),(.55,1.,.52),(-.20,.96,.86),(.28,.94,.74)): poly(im,[(x+dx*r*.5-r*.62,y-r*.1),(x+dx*r*.5-r*.55,y+r*.55),(x+dx*r*.25,y+r*1.02),(x+dx*r*.5+r*.55,y+r*.55),(x+dx*r*.5+r*.62,y-r*.1),(x+dx*r*1.1+r*.10,y-r*l),(x+dx*r*1.1-r*.10,y-r*l)],F(t,1))
    elif nom=="cosmos":
        for i in range(60): brin(im,w*rng.uniform(.22,.78),hh*rng.uniform(.25,.62),rng.normal(0,.5),4,.25,.7)
        for i in range(8): x,y=brin(im,w*(.16+.10*i),hh*rng.uniform(.45,.86),rng.normal(0,.12),6,.35,.6); petales(im,x,y,8,54,20,13,rng.uniform(.6,.85),rng.uniform(0,6),.78)
    elif nom=="lavande":
        touffe(im,34,hh*.25,hh*.5,8,.25,.75)
        for i in range(24):
            x,y=brin(im,w*rng.uniform(.22,.78),hh*rng.uniform(.55,.93),rng.normal(0,.22),6,.3,.6)
            for j in range(12): v=j/12; ell(im,x+rng.normal(0,4),y+v*hh*.17,12*(.6+.6*v),9,rng.uniform(-40,40),F(rng.uniform(.4,1),1))
    elif nom=="lupin":
        feuillu(im,170,hh*.60,hh*.99,66,.12,.88,g=.30)
        for u,l in((.24,.80),(.40,.95),(.60,.88),(.77,.72),(.50,.70)):
            x,y=brin(im,w*u,hh*l,rng.normal(0,.04),11,.3,.55)
            for j in range(24):
                v=j/24
                for s in(-1,0,1): ell(im,x+s*30*(.25+.75*v**.7)+rng.normal(0,3),y+v*hh*l*.52,17*(.45+.7*v),13*(.45+.7*v),s*25,F((.9 if s else .62)*rng.uniform(.75,1.08),1,1. if s==0 and j%3==0 else 0))
    elif nom=="tournesol":
        x,y=brin(im,w*.5,hh*.80,.04,19,.2,.5); [feuille(im,w*.5,hh*(.94-.09*i),(-.35 if i%2 else math.pi+.35),w*.40,118,.35+.07*i) for i in range(5)]; petales(im,x,y,20,118,19,0,.95,.1,.55,False); petales(im,x,y,18,100,18,56,.95,.3,.85)
        for i in range(90): a=i*2.4; r=50*math.sqrt(i/90); ell(im,x+math.cos(a)*r,y+math.sin(a)*r*.95,4,4,0,F(.25+.5*(i%3==0),1,1))
    elif nom=="rose_tremiere":
        feuillu(im,90,hh*.64,hh*.99,70,.12,.88,g=.8)
        for u,l in((.32,.94),(.62,.84),(.80,.68)):
            x,y=brin(im,w*u,hh*l,rng.normal(0,.03),11,.25,.6)
            for j in range(10): v=j/10; petales(im,x+(-1)**j*24*v+rng.normal(0,4),y+v*hh*l*.62,6,15+34*v,11+17*v,4+8*v,t=rng.uniform(.62,.85))
    elif nom=="rosier":
        feuillu(im,330,hh*.16,hh*.99,62,.08,.92,g=.66)
        for i in range(11): rose(im,w*(.20+.60*((i*.618)%1)),hh*(.20+.62*(i/11)+rng.uniform(-.03,.03)),rng.uniform(30,44))
    elif nom=="hortensia":
        feuillu(im,190,hh*.26,hh*.99,88,.08,.92,g=.70)
        for cx,cy,r in((.28,.42,78),(.62,.34,86),(.80,.60,70),(.44,.64,84),(.20,.74,62),(.66,.80,64)):
            for i in range(60): a=i*2.4; q=r*math.sqrt(i/60); x,y=w*cx+math.cos(a)*q,hh*cy+math.sin(a)*q*.86; t=.50+.42*(-(math.sin(a)*q/r)*.6-(math.cos(a)*q/r)*.35)+rng.uniform(-.1,.1); [ell(im,x+math.cos(b)*7,y+math.sin(b)*7,8,6.5,math.degrees(b),F(t+.06*(b>2),1)) for b in(0,1.57,3.14,4.71)]; ell(im,x,y,2.6,2.6,0,F(.9,1,1))
    elif nom=="narcisse":
        for i in range(26): feuille(im,w*rng.uniform(.2,.8),hh*.985,-math.pi/2+rng.normal(0,.22),hh*rng.uniform(.4,.7),22,.2+.03*i)
        for i in range(6): x,y=brin(im,w*(.17+.135*i),hh*rng.uniform(.60,.90),rng.normal(0,.06),8,.35,.65); petales(im,x,y,6,56,20,0,.85,rng.uniform(0,1),.82,False); ell(im,x,y,23,21,0,F(.62,1,1)); ell(im,x,y,15,13,0,F(.35,1,1)); ell(im,x-3,y-4,8,6,0,F(.9,1,1))
    elif nom=="salade":
        for q in range(4):
            r=1-.2*q
            for i in range(9): a=-math.pi*(i+.5)/9; x,y=w*.5+math.cos(a)*w*.07*r,hh*.94; l=(hh*.25)*r; X,Y=x+math.cos(a)*l*.80,y+math.sin(a)*l*.95; ell(im,(x+X)/2,(y+Y)/2,l*.52,l*.30,math.degrees(math.atan2(Y-y,X-x)),F(.24+.19*q+.05*(i%2))); [ell(im,X+rng.normal(0,18),Y+rng.normal(0,14),15,12,0,F(.42+.17*q)) for _ in range(5)]
        ell(im,w*.5,hh*.86,40,34,0,F(.92)); ell(im,w*.49,hh*.85,24,20,0,F(1))
    elif nom=="carotte":
        for i in range(34):
            p=rng.normal(0,.55); x0=w*rng.uniform(.44,.56); l=hh*rng.uniform(.35,.72); x,y=brin(im,x0,l,p,7,.25,.7)
            for j in range(9): v=j/9; q=1-v*.65; ell(im,x0+(x-x0)*q**1.8+rng.normal(0,10),hh-2-(hh-2-y)*q,rng.uniform(7,13)*(.5+v),4,rng.uniform(0,180),F(rng.uniform(.45,1)))
        poly(im,[(w*.44,hh*.955),(w*.56,hh*.955),(w*.555,hh),(w*.445,hh)],F(.7,1))
    elif nom=="tomate":
        poly(im,[(w*.49,hh*.02),(w*.51,hh*.02),(w*.51,hh),(w*.49,hh)],F(.8,0,1)); feuillu(im,300,hh*.10,hh*.99,62,.14,.86,g=.5)
        for i in range(11): x,y=w*(.24+.52*((i*.618+.2)%1)),hh*(.24+.64*i/11); ell(im,x,y,33,30,0,F(.55,1)); ell(im,x-7,y-7,20,17,0,F(.80,1)); ell(im,x-11,y-12,7,5,0,F(1,1)); [ell(im,x+math.cos(a)*10,y-27+math.sin(a)*4,10,3,math.degrees(a),F(.6)) for a in(0,1,2.1,3.1)]
    elif nom=="roseau":
        touffe(im,54,hh*.5,hh*.92,13,.26,.74)
        for i in range(6): x,y=brin(im,w*rng.uniform(.3,.7),hh*rng.uniform(.8,.98),rng.normal(0,.07),7,.3,.6); ell(im,x,y+hh*.085,15,hh*.055,0,F(.55,1)); ell(im,x-5,y+hh*.08,5,hh*.045,0,F(.85,1))
    elif nom=="menthe":
        feuillu(im,300,hh*.34,hh*.99,42,.12,.88,g=.6)
        for i in range(10):
            x,y=brin(im,w*(.17+.074*i),hh*rng.uniform(.62,.92),rng.normal(0,.08),7,.4,.7); [ell(im,x+rng.normal(0,6),y+j*13,14,9,0,F(rng.uniform(.55,1),1)) for j in range(10)]
    elif nom=="geranium":
        feuillu(im,230,hh*.45,hh*.99,54,.10,.90,g=.9)
        for i in range(11): x,y=rng.uniform(.18,.82)*w,rng.uniform(.34,.76)*hh; [petales(im,x+rng.normal(0,20),y+rng.normal(0,15),5,19,10,3,t=rng.uniform(.6,.9)) for _ in range(10)]
    elif nom=="fougere":
        for i in range(17):
            p=(-1)**i*rng.uniform(.15,1.2)*(1-i/40); l=hh*rng.uniform(.55,.92)*(1-.25*abs(p)); x0=w*.5; t=np.linspace(0,1,30); p2=float(np.clip(x0+p*l,.06*w,.94*w)-x0)/l; X=x0+p2*l*t**1.5; Y=hh-4-l*t*(1-.42*t*min(1,abs(p2)*1.6)); z=i/17
            for j in range(3,30): d=math.atan2(Y[j]-Y[j-1],X[j]-X[j-1]); q=math.sin(math.pi*min(1,t[j]*.94+.06)**.7)*62; [feuille(im,X[j],Y[j],d+s*1.15,q,13,.22+.6*z*(.8 if s<0 else 1.05)+.12*t[j]) for s in(-1,1)]
            [cv2.line(im,(int(X[j]*16),int(Y[j]*16)),(int(X[j+1]*16),int(Y[j+1]*16)),(*F(.5).tolist(),1.),3,cv2.LINE_AA,4) for j in range(29)]
    elif nom=="mais":
        for u,l in((.32,.93),(.66,.98),(.50,.80)):
            x,y=brin(im,w*u,hh*l,rng.normal(0,.02),17,.25,.55)
            for j in range(7): v=(j+1)/8; s=(-1)**j; yy=hh-hh*l*v*.92; t=np.linspace(0,1,10); X=x+s*t*w*.34; Y=yy-hh*.12*np.sin(t*2.2)+hh*.07*t**2; g=13*np.sin(np.pi*np.clip(t*.85+.15,0,1))+1; poly(im,[*zip(X,Y-g),*zip(X[::-1],Y[::-1]+g[::-1])],F(.35+.08*j)); poly(im,[*zip(X,Y-g*.2),*zip(X[::-1],Y[::-1]+g[::-1])],F(.24+.07*j))
            for a in np.linspace(-.7,.7,7): cv2.line(im,(int(x*16),int((y+16)*16)),(int((x+math.sin(a)*52)*16),int((y+16-math.cos(a)*64)*16)),(*F(.8,1).tolist(),1.),6,cv2.LINE_AA,4)
            for s in(1,): yy=hh-hh*l*.48; ell(im,x+s*20,yy,17,54,12,F(.7,1)); ell(im,x+s*15,yy-4,8,44,12,F(.95,1)); feuille(im,x+s*8,yy+52,-math.pi/2+.35,100,38,.6)
    elif nom=="pensee":
        feuillu(im,200,hh*.70,hh*.99,42,.08,.92,g=.6)
        for i in range(13): x,y=w*(.12+.76*((i*.618)%1)),hh*(.62+.30*(i/13)); [ell(im,x+dx,y+dy,24,21,0,F(t,1)) for dx,dy,t in((-15,-14,.50),(15,-14,.56),(-19,6,.74),(19,6,.80),(0,17,.92))]; ell(im,x,y+5,12,9,0,F(.35,1,1)); ell(im,x,y+3,4,4,0,F(1,1,1))
    elif nom=="pampa":
        touffe(im,80,hh*.35,hh*.60,8,.36,.64)
        for i in range(8):
            x,y=brin(im,w*rng.uniform(.42,.58),hh*rng.uniform(.74,.97),rng.normal(0,.16),6,.4,.7)
            for j in range(70): v=j/70; ell(im,x+rng.normal(0,15*math.sin(math.pi*min(1,v*.9+.1))+2),y+v*hh*.27,17,4.5,rng.uniform(60,120),F(.45+.5*rng.random(),1))
    elif nom=="pivoine":
        feuillu(im,240,hh*.38,hh*.99,80,.10,.90,g=.45)
        for cx,cy,r in((.30,.36,72),(.68,.28,78),(.52,.58,68),(.80,.60,56),(.20,.66,54)):
            for q,n,t in((1.,11,.50),(.80,10,.64),(.58,8,.78),(.36,6,.92)): [ell(im,w*cx+math.cos(a)*r*q*.55,hh*cy+math.sin(a)*r*q*.48,r*q*.46,r*q*.30,math.degrees(a)+90,F(t+.10*(-math.sin(a))+rng.uniform(-.05,.05),1)) for a in np.linspace(0,6.28,n+1)[:-1]+q]
            ell(im,w*cx,hh*cy,r*.12,r*.10,0,F(.8,1,1))
    return im
out=np.zeros((4*hh,8*w,4),np.float32); q=cv2.imread(W+"../../decor/quartier/feuilles.png",cv2.IMREAD_UNCHANGED)[...,[2,1,0,3]].astype(np.float32)/255; q[...,2]=0
for k in range(4): s=q[(k//2)*512:(k//2+1)*512,(k%2)*512:(k%2+1)*512]; out[:hh,k*2*w:(k+1)*2*w]=cv2.resize(s,(2*w,hh),interpolation=cv2.INTER_CUBIC)
for k in range(24): y,x=1+k//8,k%8; out[y*hh:(y+1)*hh,x*w:(x+1)*w]=cases(k)
# la pelouse vue de loin : des brins assez fins pour prolonger ceux de gazon.gdshader, assez nombreux pour ne pas disparaître
garde,rng=rng,np.random.default_rng(5); im=np.zeros((hh,w,4),np.float32)
for i in range(34): z=i/34; u=((i*13)%34)/33*2-1; brin(im,w*(.5+.34*u),hh*rng.uniform(.50,.97)*(1-.34*z)*(1-.12*abs(u)),u*.26+rng.normal(0,.20),w*rng.uniform(.052,.080),.08+.26*z,rng.uniform(.45,1.))
out[hh:2*hh,:w]=im; rng=garde
al=np.clip(out[...,3],0,1); i=dist(~(al>.5),return_distances=False,return_indices=True); c=out[i[0],i[1],:3]; ray=cv2.GaussianBlur(rng.normal(size=al.shape).astype(np.float32),(0,0),sigmaX=2.,sigmaY=9.); c[...,0]*=1+.07*ray/ray.std()
im=cv2.resize(np.dstack([c,al]),(2048,2048),interpolation=cv2.INTER_AREA); cv2.imwrite(W+"../../maison/verdure.png",(np.clip(im,0,1)[...,[2,1,0,3]]*255+.5).astype(np.uint8),[cv2.IMWRITE_PNG_COMPRESSION,8])
