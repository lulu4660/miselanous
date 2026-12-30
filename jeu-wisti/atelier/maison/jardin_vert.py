"""Ce qui pousse au jardin : arbres, buissons, haies, fleurs, potager. Le bois et les pots sont des mailles ; les feuilles et les fleurs, des touffes et des cartes
peintes (verdure.py) que le jeu fait pousser à la même place. Zones : 0 tronc ou bois, 1 pot, 2 feuille, 3 fleur, 4 cœur, 5 terre."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
ZV=[[B,.02],[S,.05],[0,0],[0,0],[0,0],[S,0]]
TERRE="#6E4B36"; BRUN="#7A5338"; POT="#C9764F"
GROS,PETIT,FLEURI,FRUIT=0,1,2,3      # les quatre touffes de verdure.png
def r_(g): return np.random.default_rng(g)
def tronc(m,pts,r0,r1,zone=0,n=11,pied=True):
    """Un tronc qui ondule, évasé au pied ; rend sa ligne."""
    p=courbe(pts,6); k=len(p); t=np.linspace(0,1,k); r=r0+(r1-r0)*t+(r0*.75*np.exp(-t*14) if pied else 0); f=tube(p,r,zone,n); a=np.arctan2(f.p[:,2],f.p[:,0]); f.p[:,[0,2]]*=(1+.05*np.sin(a*5+f.p[:,1]*3))[:,None]; m(f); return p
def branche(m,a,b,r0,r1,zone=0,arc=.10): a,b=np.array(a,float),np.array(b,float); c=(a+b)/2+np.array([0,-arc*np.linalg.norm(b-a),0]); p=courbe([a,c,b],5); m(tube(p,np.linspace(r0,r1,len(p)),zone,7)); return b
def pied(m,r,h=1.9): m.corps(-r,0,-r,r,h,r,griffe=True); m.plus["pied"]=[round(-r-.05,3),round(-r-.05,3),round(r+.05,3),round(r+.05,3)]
def ombre(m,c,r,k=.62): m.corps(c[0]-r[0]*k,c[1]-r[1]*k,c[2]-r[2]*k,c[0]+r[0]*k,c[1]+r[1]*k,c[2]+r[2]*k,feuille=True,zone=2)
def arbre(h,R,esp=GROS,r=.09,n=60,t=.62,plat=.78,penche=.12,graine=1,boules=5,haut=None):
    """Un arbre rond : un tronc, des branches, et une couronne faite de plusieurs boules de feuillage."""
    def f():
        m=Meuble(); g=r_(graine); y=h-R*plat; b0=(haut or y-R*plat*.75); d=g.uniform(-penche,penche,2); p=tronc(m,[(0,0,0),(d[0]*.6,b0*.5,-d[1]*.4),(d[0],b0,d[1]),(d[0]*.6,y,d[1]*.6)],r,r*.42); c0=np.array([d[0]*.6,y,d[1]*.6])
        m.touffes(esp,c0,(R*.72,R*plat*.80,R*.72),int(n*.42),t)
        for i in range(boules): a=i*2*math.pi/boules+g.uniform(-.3,.3); q=c0+np.array([math.cos(a)*R*.55,g.uniform(-.38,.30)*R*plat,math.sin(a)*R*.55]); branche(m,p[int(len(p)*(.62+.06*(i%4)))],q-(0,.05,0),r*.45,r*.14); s=R*g.uniform(.42,.54); m.touffes(esp,q,(s,s*plat,s),int(n*.58/boules),t*.92)
        pied(m,r*1.25,min(b0+.2,2.0)); ombre(m,c0,(R,R*plat,R)); return m
    return f
def conifere(h,R,n=70,t=.46,etages=6,esp=PETIT,r=.06,base=.22):
    def f():
        m=Meuble(); tronc(m,[(0,0,0),(.01,h*.5,0),(0,h*.96,0)],r,r*.2)
        for i in range(etages): k=(i+.5)/etages; y=base+(h-base)*k**.92; s=R*(1-k)**.85+.05; m.touffes(esp,(0,y,0),(s,(h-base)/etages*.62,s),max(4,int(n*(1-k)*2/etages)),t*(1-.55*k))
        pied(m,max(r*1.3,.07),h*.5 if h<1.8 else 1.6); ombre(m,(0,base+(h-base)*.42,0),(R*.8,(h-base)*.45,R*.8)); return m
    return f
def pot_de(m,r,h,z=1,genre="droit"):
    from plantes import pot; return pot(m,r,h,genre,z,True)
def saule():
    m=Meuble(); p=tronc(m,[(0,0,0),(.10,.7,.03),(-.02,1.4,0),(.05,2.0,0)],.13,.06); g=r_(4); m.touffes(PETIT,(.02,2.35,0),(.95,.42,.95),40,.62)
    for i in range(9): a=i*2*math.pi/9; q=(math.cos(a)*.95,2.25,math.sin(a)*.95); branche(m,p[-3],q,.035,.012,arc=-.25)
    for i in range(18):
        a=i*2*math.pi/18+g.uniform(-.1,.1); R=1.05+.16*(i%2); [m.touffes(PETIT,(math.cos(a)*(R+.05*j),2.05-.30*j,math.sin(a)*(R+.05*j)),(.13,.18,.13),2,.44-.05*j) for j in range(3+(i%3))]
    pied(m,.17,1.9); ombre(m,(0,2.2,0),(1.1,.5,1.1)); return m
def bouleau():
    m=Meuble()
    for x,z,h,d in((0,0,3.1,.10),(.22,.10,2.7,-.12),(-.16,.16,2.5,-.16)):
        p=tronc(m,[(x,0,z),(x+d*.4,h*.4,z),(x+d,h*.95,z)],.05,.014); g=r_(int(h*10))
        for i in range(16): y=h*(.22+.05*i)*.9; k=int(len(p)*min(.95,.2+.05*i)); a=g.uniform(0,6.28); q=np.array(p[k]); m(boite(.05,.012+.014*(i%3),.004,1,.001,1),q[0]+math.sin(a)*.043*(1-.6*k/len(p)),q[1],q[2]+math.cos(a)*.043*(1-.6*k/len(p)),tour(0,math.degrees(a)))
        for k,s in((.55,.42),(.72,.46),(.90,.34)): m.touffes(PETIT,(x+d*k+g.uniform(-.1,.1),h*k,z+g.uniform(-.1,.1)),(s,s*.85,s),10,.50)
    pied(m,.10,1.9); ombre(m,(0,2.2,.05),(.7,.8,.7)); return m
def palmier():
    from plantes import feuille
    m=Meuble(); H=2.3; pts=[(0,0,0),(.10,H*.4,0),(.22,H*.8,.02),(.26,H,.02)]; p=courbe(pts,6); n=46; q=np.array([p[int(i*(len(p)-1)/n)]*(1-(i*(len(p)-1)/n)%1)+p[min(len(p)-1,int(i*(len(p)-1)/n)+1)]*((i*(len(p)-1)/n)%1) for i in range(n+1)]); m(tube(q,[(.085-.030*i/n)*(1+.13*(i%2))+.05*math.exp(-i*.5) for i in range(n+1)],0,12))
    for i in range(17): a=i*137.5; e=62-5.2*i; m(feuille((.26,H-.02,.02),a,e,.98+.12*(i%3),.30,95,2,14,"fendue",.10,8))
    [m(boule(.055,3,12,8),.26+.10*math.sin(i*2.1),H-.10,.02+.10*math.cos(i*2.1)) for i in range(4)]; pied(m,.11,1.9); ombre(m,(.26,H,0),(.8,.25,.8)); m.plus["pied"]=[-.16,-.16,.16,.16]; return m
def en_pot(R,h,esp=PETIT,r=.17,H=.34,n=26,t=.34,tige_=.55,genre="terre",caisse=False):
    """Un petit arbre taillé, dans son pot."""
    def f():
        m=Meuble(); hh=H*.88
        if caisse: m(boite(r*2,H,r*2,1,.012,2),0,H/2,0); m(boite(r*1.8,.02,r*1.8,5,.004,1),0,H-.005,0); [m(boule(.025,1,12,8),x*r*.94,H+.02,z*r*.94) for x in(-1,1) for z in(-1,1)]; hh=H
        else: hh=pot_de(m,r,H,1,genre)
        if tige_: tronc(m,[(0,hh-.02,0),(.012,hh+tige_*.5,0),(0,hh+tige_,0)],.020,.014,pied=False)
        y=hh+tige_+R*.8; m.touffes(esp,(0,y,0),(R*.86,R*.86,R*.86),n,t); m.corps(-r,0,-r,r,H,r); ombre(m,(0,y,0),(R,R,R),.7); return m
    return f
def topiaire(boules,socle=None):
    """Un buis taillé : des boules serrées de petites feuilles. boules : (x, y, z, rx, ry, rz, combien)."""
    def f():
        m=Meuble(); m(tourne([(.12,0),(.09,.02),(0,.03)],5,18))
        for x,y,z,a,b,c,n in boules: m.touffes(PETIT,(x,y,z),(a,b,c),n,.17 if max(a,b,c)<.16 else .24)
        x0,x1=min(b[0]-b[3] for b in boules),max(b[0]+b[3] for b in boules); z1=max(abs(b[2])+b[5] for b in boules); y1=max(b[1]+b[4] for b in boules); m.corps(x0*.9,0,-z1*.9,x1*.9,y1*.9,z1*.9,zone=2); return m
    return f
def buisson(R,h,esp,n,t,fl=0):
    def f():
        m=Meuble(); g=r_(int(R*100)); m(tourne([(R*.55,0),(R*.42,.025),(0,.035)],5,20)); [branche(m,(0,0,0),(math.cos(a)*R*.5,h*.5,math.sin(a)*R*.5),.016,.006) for a in(.3,1.6,2.9,4.2,5.4)]; m.touffes(esp,(0,h*.52,0),(R*.74,h*.40,R*.74),n,t); k=.72; m.corps(-R*k,0,-R*k,R*k,h*.80,R*k,zone=2); return m
    return f
def haie(l,h,e,esp=PETIT,n=60,t=.30):
    def f():
        m=Meuble(); m.planche(-l/2,0,-e*.4,l/2,.02,e*.4,5,.004); k=max(1,round(l/.42))
        for i in range(k):
            for j in range(max(1,round(h/.40))): J=max(1,round(h/.40)); m.touffes(esp,((i+.5)*l/k-l/2,(j+.5)*h/J*.98,0),(l/k*.52,h/J*.50,e*.42),max(3,int(n/k/J)),t)
        m.corps(-l/2,0,-e/2,l/2,h*.97,e/2,zone=2); m.place("mou",h*.97,-l/2+.1,-e/2+.04,l/2-.1,e/2-.04) if e>=.42 and h<=1.1 else None; return m
    return f
def motte(m,lx,lz,h=.03): m(boule(1.,5,22,8,(lx,h,lz)),0,0,0)
def touffe(case,h,l,n=3,R=.10,extra=None):
    def f():
        m=Meuble(); motte(m,R+.08,R+.08); m.cartes(case,0,0,n,h,l,R*.6,R*.6,.0); extra and extra(m); m.corps(-R,0,-R,R,h*.5,R,vide=True,feuille=True); return m
    return f
def massif(case,h,l,n,lx=.60,lz=.24,borde=True,extra=None):
    """Une plate-bande : terre, bordure, et une rangée de fleurs serrées."""
    def f():
        m=Meuble(); m.planche(-lx,0,-lz,lx,.035,lz,5,.014)
        if borde:
            g=r_(3); k=round(lx/.075); [m(boule(1.,1,9,6,(.045*g.uniform(.8,1.2),.032*g.uniform(.8,1.2),.036)),(i+.5)*2*lx/k-lx,.02,s*lz) for i in range(k) for s in(-1,1)]; k=round(lz/.075); [m(boule(1.,1,9,6,(.036,.032*g.uniform(.8,1.2),.045)),s*lx,.02,(i+.5)*2*lz/k-lz) for i in range(k) for s in(-1,1)]
        m.cartes(case,0,0,n,h,l,lx-.06,lz-.05,.02); extra and extra(m); m.corps(-lx,0,-lz,lx,.04,lz,vide=True); return m
    return f
def bac(l,h,e,plante,genre="bois"):
    """Une jardinière ; plante(m, y) la garnit."""
    def f():
        m=Meuble()
        if genre=="bois":
            k=max(2,round(h/.10)); [(m.planche(-l/2,i*h/k+.004,z-.012,l/2,(i+1)*h/k-.004,z+.012,0,.004)) for i in range(k) for z in(-e/2,e/2)]; [(m.planche(x-.012,i*h/k+.004,-e/2,x+.012,(i+1)*h/k-.004,e/2,0,.004)) for i in range(k) for x in(-l/2,l/2)]; [m.planche(x*l/2-.022,0,z*e/2-.022,x*l/2+.022,h+.012,z*e/2+.022,0,.004) for x in(-1,1) for z in(-1,1)]; m.planche(-l/2+.01,h-.06,-e/2+.01,l/2-.01,h-.03,e/2-.01,5,.004)
        else: m(boite(l,h,e,1,.018,3),0,h/2,0); m(boite(l+.03,.05,e+.03,1,.012,2),0,h-.02,0); m.planche(-l/2+.04,h-.01,-e/2+.04,l/2-.04,h+.008,e/2-.04,5,.004)
        plante(m,h-.03); m.corps(-l/2,0,-e/2,l/2,h,e/2); return m
    return f
def citrouilles():
    m=Meuble(); motte(m,.42,.34); g=r_(5)
    for x,z,r in((0,.02,.15),(.26,-.06,.10),(-.25,.06,.12),(.08,.22,.075)):
        f=boule(1.,3,40,12); a=np.arctan2(f.p[:,2],f.p[:,0]); k=1-.10*np.abs(np.sin(a*5))**.6; f.p=np.stack([f.p[:,0]*r*k,f.p[:,1]*r*.78*(1-.25*np.exp(-(f.p[:,0]**2+f.p[:,2]**2)*9)),f.p[:,2]*r*k],1); m(f,x,r*.74,z); m(tube([(0,0,0),(.01,r*.30,0),(.04,r*.42,.01)],[.018,.012,.010],0,7),x,r*1.30,z); m.corps(x-r*.85,0,z-r*.85,x+r*.85,r*1.4,z+r*.85)
    [m.touffes(GROS,(x,.07,z),(.10,.04,.10),4,.20) for x,z in((-.05,.28),(.32,.12),(-.34,-.10),(.10,-.20))]; return m
def fraisiers(m,y=.02): m.cartes("pensee",0,0,14,.16,.24,.44,.14,y)
def souche():
    m=Meuble(); q=[(.27,0),(.215,.05),(.19,.14),(.185,.30),(.175,.315),(.0,.32)]; f=tourne(q,0,30); a=np.arctan2(f.p[:,2],f.p[:,0]); k=1+(.10*np.sin(a*5+.4)+.05*np.sin(a*9))*np.clip(1-f.p[:,1]/.25,.15,1); f.p[:,0]*=k; f.p[:,2]*=k; m(f); [m(tube([(math.cos(t)*r,.3225,math.sin(t)*r) for t in np.linspace(0,2*math.pi,26,endpoint=False)],.0022,5,4,True)) for r in(.05,.09,.13)]; m.touffes(PETIT,(.20,.06,.12),(.07,.05,.07),5,.14); m.corps(-.18,0,-.18,.18,.32,.18,griffe=True); m.place("dur",.32,-.13,-.13,.13,.13); m.pose(.32,-.12,-.12,.12,.12); return m
def tronc_couche():
    m=Meuble(); f=tube([(-.75,.17,0),(-.4,.175,.02),(0,.17,0),(.4,.18,-.02),(.75,.175,0)],[.175,.17,.165,.16,.155],0,18); m(f); [m(cylindre(.16-.01*(s>0),.008,1,24,.002),s*.752,.172,0,tour(0,0,-90*s)) for s in(-1,1)]; branche(m,(.25,.25,.06),(.42,.55,.22),.035,.018); branche(m,(-.3,.22,.12),(-.42,.36,.34),.028,.016); m.touffes(PETIT,(-.1,.32,-.05),(.22,.03,.09),7,.13); m.corps(-.75,0,-.155,.75,.33,.155,griffe=True); m.place("dur",.335,-.62,-.10,.62,.10); return m
def arbre_perches():
    """Le grand arbre des chats : de larges planches autour du tronc, et une cabane."""
    m=Meuble(); p=tronc(m,[(0,0,0),(.05,.8,0),(-.04,1.6,.02),(.03,2.4,0)],.15,.07,n=14); 
    for x,y,z,l,e in((.34,.52,.10,.46,.36),(-.34,.92,.06,.46,.38),(.30,1.36,-.04,.44,.38)):
        m(boite(l,.035,e,1,.010,2),x,y-.0175,z); [m.planche(x-l/2+k*l/4+.003,y,z-e/2+.004,x-l/2+(k+1)*l/4-.003,y+.008,z+e/2-.004,1,.003) for k in range(4)]; branche(m,(0,y-.26,0),(x,y-.03,z),.030,.020); m.corps(x-l/2,y-.035,z-e/2,x+l/2,y+.008,z+e/2); m.place("dur",y+.008,x-l*.42,z-e*.42,x+l*.42,z+e*.42)
    c=np.array([0,2.62,0]); m.touffes(GROS,c,(.72,.42,.72),26,.62); [m.touffes(GROS,c+(math.cos(a)*.62,-.05+.12*(i%2),math.sin(a)*.62),(.44,.34,.44),7,.56) for i,a in enumerate(np.arange(6)*1.047)]; m.corps(-.13,0,-.13,.13,2.0,.13,griffe=True); m.plus["pied"]=[-.58,-.24,.58,.30]; ombre(m,c,(1.0,.45,1.0)); return m
def arche():
    """Une arche où grimpent les roses : on passe dessous."""
    m=Meuble(); 
    for z in(-.16,.16): p=[(-.55,0,z),(-.55,1.0,z),(-.55,1.55,z)]+[(-.55*math.cos(a),1.55+.55*math.sin(a),z) for a in np.linspace(.3,math.pi-.3,9)]+[(.55,1.55,z),(.55,1.0,z),(.55,0,z)]; m(tube(p,.016,0,8))
    for y in np.arange(.25,1.7,.24): [m(tube([(x,y,-.16),(x,y,.16)],.009,0,6)) for x in(-.55,.55)]
    [m(tube([(-.55*math.cos(a),1.55+.55*math.sin(a),-.16),(-.55*math.cos(a),1.55+.55*math.sin(a),.16)],.009,0,6)) for a in np.linspace(.3,math.pi-.3,7)]
    for s in(-1,1): [m.touffes(FLEURI,(s*.55,y,0),(.10,.20,.16),5,.30) for y in(.25,.60,.95,1.30,1.62)]
    [m.touffes(FLEURI,(-.55*math.cos(a),1.57+.55*math.sin(a),0),(.13,.10,.16),5,.32) for a in np.linspace(.4,math.pi-.4,6)]; [m.corps(s*.55-.09,0,-.18,s*.55+.09,1.5,.18) for s in(-1,1)]; ombre(m,(0,2.05,0),(.6,.12,.2),.9); return m
def treillis():
    m=Meuble(); 
    for i in range(7): m.planche(-.50+i*.16,0,-.010,-.48+i*.16+.012,1.5,.008,0,.003)
    for i in range(8): m.planche(-.54,.16+i*.18,.006,.54,.19+i*.18,.022,0,.003)
    [m.touffes(FLEURI,(x,y,.04),(.17,.17,.05),5,.28) for x,y in((-.30,.25),(.05,.40),(.32,.30),(-.25,.65),(.20,.80),(-.10,1.02),(.34,1.12),(-.36,1.20),(.05,1.38))]; m.corps(-.54,0,-.04,.54,1.5,.06); return m
def carre(plante,l=1.0,e=.60): return bac(l,.20,e,plante)
def rang(case,h,l,n,k=2,lx=.40,lz=.14):
    return lambda m,y:[m.cartes(case,0,(i-(k-1)/2)*lz*2,n,h,l,lx,.03,y) for i in range(k)]
def epouvantail():
    m=Meuble(); m(cylindre(.022,1.35,0,10,.004)); m(tube([(-.48,1.02,0),(.48,1.02,0)],.018,0,8)); f=boite(.42,.50,.17,1,.06,3,pas=.07); f.p[:,0]*=1-.18*(f.p[:,1]/.25); m(f,0,.86,0); [m(tube([(s*.18,1.03,0),(s*.44,1.01,0)],[.075,.055],1,12)) for s in(-1,1)]; m(boule(.12,3,20,14,(1,1.08,.95)),0,1.26,0); m(tourne([(.21,0),(.205,.012),(.115,.018),(.10,.12),(.05,.15),(0,.155)],4,26),0,1.35,0,tour(-6,0,5)); [m(boule(.014,5,10,8),s*.042,1.285,.108) for s in(-1,1)]; m(tube([(-.045,1.225,.112),(0,1.212,.120),(.045,1.225,.112)],.004,5,5))
    g=r_(2); [m(tube([(s*.45,1.01,0),(s*(.50+g.uniform(0,.06)),1.01+g.uniform(-.05,.05),g.uniform(-.04,.04))],[.004,.002],3,4)) for s in(-1,1) for _ in range(9)]; [m(tube([(x,.62,g.uniform(-.05,.05)),(x*1.1,.52,g.uniform(-.06,.06))],[.004,.002],3,4)) for x in np.linspace(-.18,.18,14)]; m.corps(-.10,0,-.08,.10,1.4,.08); return m
def panneau(m): m.planche(-.012,0,-.008,.012,.26,.008,0,.003); m.planche(-.09,.22,-.012,.09,.32,.010,0,.006)
# ---------------------------------------------------------------- le catalogue
VERT=["#6E9A3C","#5B8A42","#86A844"]
def arb(f,fleur="#F3EFE0",coeur="#F0C24A",t=BRUN,p=POT): return [t,p,f,fleur,coeur,TERRE]
def a(i,n,p,f,c,**k): return dict(id=i,nom=n,rayon="arbres",prix=p,fait=f,zones=ZV,couleurs=c,pose="sol",jardin=True,**k)
def b(i,n,p,f,c,**k): return dict(id=i,nom=n,rayon="arbres",prix=p,fait=f,zones=ZV,couleurs=c,pose="sol",**k)
def l_(i,n,p,f,c,**k): return dict(id=i,nom=n,rayon="fleurs",prix=p,fait=f,zones=ZV,couleurs=c,pose="sol",**k)
def q(i,n,p,f,c,**k): return dict(id=i,nom=n,rayon="potager",prix=p,fait=f,zones=ZV,couleurs=c,pose="sol",**k)
def fl(feuille,*fleurs,bord="#CFC3AE"): return [["#A9794E",bord,feuille,x,y,TERRE] for x,y in fleurs]
ESPECES=[ # id, nom, h, l, prix touffe, feuille, (fleur, cœur)…
 ("tulipe","tulipes",.44,.34,"#5E9450",[("#E8503F","#F0C24A"),("#F2B632","#C9762E"),("#EE8FB0","#F3E3B0"),("#8E5CB0","#F0C24A"),("#F7F1E4","#F0C24A")]),
 ("marguerite","marguerites",.42,.34,"#5F9244",[("#FBF7EA","#F2B72C"),("#F0A8C0","#F2C84A"),("#F2C23A","#8A5A2C")]),
 ("narcisse","jonquilles",.40,.32,"#5C9652",[("#F7D23E","#EE9A2A"),("#FBF5E0","#F2B632")]),
 ("cosmos","cosmos",.66,.46,"#6A9C48",[("#E887B0","#F2C84A"),("#FBF5EC","#F2C84A"),("#C2416E","#F2C84A"),("#F0A050","#7E4A24")]),
 ("lavande","lavande",.46,.42,"#8AA070",[("#8E7CCB","#B9AAE6"),("#6E8FD0","#B9CDEB"),("#C78CC4","#E6C3E2")]),
 ("lupin","lupins",.86,.54,"#5F9450",[("#8468C0","#F0E6B0"),("#E0709A","#F8E3C8"),("#F0B23A","#F8E9B8"),("#5C86D0","#F2EFE0")]),
 ("rose_tremiere","roses trémières",1.45,.72,"#5E8E46",[("#E77A9A","#F9E08A"),("#8E3458","#F2C84A"),("#F6D3A8","#F0B040")]),
 ("tournesol","tournesols",1.35,.66,"#5F9440",[("#F6BE34","#6B4530"),("#D9702C","#4A2E22")]),
 ("rosier","rosiers",.80,.50,"#4F8040",[("#DB3B4A","#F3C060"),("#F2A0B4","#F3C060"),("#FBF3E4","#F3C060"),("#F2B44C","#F3C060")]),
 ("hortensia","hortensias",.74,.62,"#4F8A4A",[("#7F9BDC","#E6EBF6"),("#E88FB4","#FBE6EE"),("#F4F0E2","#D7DDA8"),("#A67CC8","#EBDDF4")]),
 ("pivoine","pivoines",.66,.56,"#4C8046",[("#EE88A8","#F6D070"),("#FBEFE8","#F2C45A"),("#C23A5E","#F2C45A")]),
 ("geranium","géraniums",.42,.38,"#5C9450",[("#E5483C","#F9D08A"),("#F08FB0","#FBE3EA"),("#F6F0EA","#F0C24A")]),
 ("pensee","pensées",.24,.32,"#5E9450",[("#7E5CC0","#F6D23E"),("#F2B632","#5A2E3E"),("#F4EDE4","#8E5CB0"),("#C2476A","#F6D23E")]),
]
def liste():
    L=[]
    V3=[arb(v) for v in VERT]
    L+=[a("pommier","Pommier",260,arbre(2.9,1.05,FRUIT,.095,62,.62,graine=3),[arb("#5E9440","#D8402F"),arb("#7AA544","#F0B63A"),arb("#5E9440","#B9CF4A")]),
    a("cerisier","Cerisier en fleurs",340,arbre(3.0,1.10,FLEURI,.09,70,.60,graine=5),[arb("#7FA85A","#F6BFD0","#E88AA6"),arb("#8DAE5C","#FBEFF2","#F0A8BC"),arb("#7FA85A","#E8708F","#F6D0A0")]),
    a("chene","Grand chêne",420,arbre(3.7,1.45,GROS,.16,96,.74,graine=2,boules=7),V3+[arb("#C98A34"),arb("#B4562C")]),
    a("erable","Érable",380,arbre(3.1,1.10,GROS,.09,66,.60,graine=8),[arb("#C8482E"),arb("#E08A2E"),arb("#8E2F3A"),arb("#6E9A3C")]),
    a("bouleau","Bouleaux",300,bouleau,[["#EDE6DA","#4A423E","#8FB24A","#F3EFE0","#F0C24A",TERRE],["#EDE6DA","#4A423E","#E0B03A","#F3EFE0","#F0C24A",TERRE]]),
    a("saule","Saule pleureur",460,saule,[arb("#93B04C"),arb("#7FA85A")]),
    a("grand_sapin","Grand sapin",280,conifere(3.0,1.0,96,.52,8,r=.08),[arb("#3F7250"),arb("#5C8A86"),arb("#54803E")]),a("petit_sapin","Petit sapin",120,conifere(1.35,.52,60,.32,6,r=.04,base=.12),[arb("#3F7250"),arb("#5C8A86")]),
    a("cypres","Cyprès",220,conifere(3.0,.34,80,.40,9,r=.05,base=.10),[arb("#3E6E44"),arb("#5A8040")]),
    a("grand_olivier","Grand olivier",320,arbre(2.3,.85,PETIT,.12,64,.46,graine=11,penche=.22),[arb("#93A67A","#4A3E4E",t="#8E7A64")]),
    a("magnolia","Magnolia",360,arbre(2.7,.95,FLEURI,.07,50,.70,graine=6,haut=.8),[arb("#6E9A4C","#F4D6DE","#D98AA6"),arb("#6E9A4C","#FBF5EA","#E6C070"),arb("#6E9A4C","#B75A88","#F0C8D6")]),
    a("mimosa","Mimosa",300,arbre(2.6,.95,FLEURI,.07,64,.48,graine=9),[arb("#8EA878","#F6CF3A","#F9E27A")]),
    a("grand_citronnier","Citronnier du verger",240,arbre(2.0,.70,FRUIT,.06,44,.46,graine=4),[arb("#4F8A44","#F6D23E"),arb("#4F8A44","#F0923A")]),
    a("grand_palmier","Grand palmier",380,palmier,[["#A98660",POT,"#6FA04A","#7A4E30","#F0C24A",TERRE]]),
    a("jeune_arbre","Jeune arbre",70,arbre(1.65,.46,GROS,.030,24,.38,graine=7,boules=3,penche=.05),V3+[arb("#C8482E")]),
    a("arbre_perches","Arbre des chats",420,arbre_perches,[[BRUN,"#C98B50","#6E9A3C","#F3EFE0","#F0C24A",TERRE],[BRUN,"#8F5B3A","#C8482E","#F3EFE0","#F0C24A",TERRE],["#8E7A64","#E2C08E","#86A844","#F3EFE0","#F0C24A",TERRE]]),
    a("arche_roses","Arche aux roses",240,arche,[["#F4EFE4",POT,"#5F9444","#E87F9C","#F6D070",TERRE],["#4A5250",POT,"#5F9444","#FBF1E8","#F6D070",TERRE],["#A9794E",POT,"#5F9444","#D8404E","#F6D070",TERRE]]),
    a("treillis","Treillis fleuri",110,treillis,[["#F4EFE4",POT,"#5F9444","#9A78D0","#F6E6B0",TERRE],["#A9794E",POT,"#5F9444","#F2A0B4","#F6D070",TERRE],["#6E8F8A",POT,"#5F9444","#FBF1E8","#F6D070",TERRE]]),
    b("buis_boule","Boule de buis",45,topiaire([(0,.24,0,.22,.22,.22,34)]),[arb("#4F8040"),arb("#6E9A3C")]),b("buis_cone","Cône de buis",60,topiaire([(0,.14,0,.21,.14,.21,18),(0,.34,0,.165,.13,.165,14),(0,.54,0,.115,.12,.115,10),(0,.72,0,.06,.10,.06,6)]),[arb("#4F8040"),arb("#6E9A3C")]),
    b("buis_nuages","Buis en nuages",130,topiaire([(0,.20,0,.24,.13,.22,22),(.16,.52,.02,.17,.10,.16,13),(-.14,.74,0,.15,.09,.14,11),(.04,.98,0,.12,.08,.12,9)]),[arb("#4F8040"),arb("#6E9A3C")]),
    b("buis_chat","Buis en chat",180,topiaire([(0,.21,-.03,.20,.21,.22,30),(0,.44,.03,.14,.15,.14,16),(0,.66,.07,.15,.13,.13,18),(-.095,.82,.06,.030,.055,.03,4),(.095,.82,.06,.030,.055,.03,4),(-.075,.07,.20,.05,.06,.07,4),(.075,.07,.20,.05,.06,.07,4),(.24,.09,-.10,.10,.06,.07,5),(.32,.20,-.12,.05,.12,.05,5)]),[arb("#4F8040"),arb("#6E9A3C"),arb("#3F7250")]),
    b("buis_lapin","Buis en lapin",150,topiaire([(0,.18,-.04,.18,.18,.22,26),(0,.40,.08,.12,.12,.12,14),(-.055,.60,.05,.032,.13,.03,6),(.055,.60,.05,.032,.13,.03,6),(0,.14,-.27,.06,.06,.06,4)]),[arb("#4F8040"),arb("#6E9A3C")]),
    b("buisson","Buisson",40,buisson(.42,.62,GROS,20,.42),V3),b("laurier_rose","Laurier-rose",75,buisson(.48,.95,FLEURI,26,.46),[arb("#5F9450","#F090AC"),arb("#5F9450","#FBF3EA"),arb("#5F9450","#D8404E")]),b("azalee","Azalée",60,buisson(.36,.48,FLEURI,20,.36),[arb("#4F8040","#E0507A"),arb("#4F8040","#F6A07A"),arb("#4F8040","#C48ADA"),arb("#4F8040","#FBF3EA")]),b("houx","Houx",65,buisson(.38,.72,FRUIT,20,.36),[arb("#37693E","#D8302A")]),
    b("haie_basse","Haie basse",50,haie(1.2,.42,.34,PETIT,54,.24),V3),b("haie_large","Haie à sieste",85,haie(1.4,.80,.50,PETIT,84,.30),V3),a("haie_haute","Grande haie",110,haie(1.4,1.55,.44,PETIT,96,.36),V3),a("haie_fleurie","Haie fleurie",120,haie(1.4,1.0,.44,FLEURI,60,.34),[arb("#5F9444","#F2A0B4"),arb("#5F9444","#FBF1E8"),arb("#5F9444","#F2C23A")]),
    b("oranger_caisse","Oranger en caisse",120,en_pot(.36,1.4,FRUIT,.20,.38,28,.32,.52,caisse=True),[[BRUN,"#F1EADC","#4F8A44","#F0923A","#F0C24A",TERRE],[BRUN,"#6E8F8A","#4F8A44","#F6D23E","#F0C24A",TERRE]]),b("laurier_boule","Laurier en boule",80,en_pot(.30,1.3,PETIT,.17,.32,34,.24,.60),[arb("#4F8040"),arb("#6E9A3C",p="#8E9596")]),b("lilas_pot","Lilas en pot",90,en_pot(.34,1.2,FLEURI,.19,.34,28,.32,.30,"rond"),[arb("#6E9A4C","#B9A0E0","#E6DAF4",p="#8FB0C0"),arb("#6E9A4C","#FBF3EA",p=POT)]),
    b("souche","Souche",35,souche,[[ "#8A6446","#C9A578","#6FA648","#F3EFE0","#F0C24A","#5E4030"]]),b("tronc_couche","Tronc couché",70,tronc_couche,[["#7E5B40","#D3AE80","#7FA648","#F3EFE0","#F0C24A",TERRE]])]
    for i,n,h,w,f,c in ESPECES:
        grand=h>.75; nb=4 if h<.6 else 3; L.append(l_("t_"+i,n[0].upper()+n[1:],8 if h<.5 else 12 if h<.8 else 18,touffe(i,h,w,nb,.10 if h<.6 else .14),fl(f,*c)))
        L.append(l_("m_"+i,"Massif de "+n,30 if h<.5 else 42 if h<.8 else 55,massif(i,h,w,round(1.2*(.34/w)*18)+4,.62,.26),fl(f,*c)))
    L+=[l_("t_fougere","Fougère",12,touffe("fougere",.62,.66,3,.08),fl("#5F9A48",("#F3EFE0","#F0C24A"))),l_("t_graminee","Herbes folles",10,touffe("graminee",.70,.46,4,.10),fl("#93AE58",("#E3CC94","#E3CC94"),("#C99AA8","#C99AA8"))),l_("t_pampa","Herbe de la pampa",28,touffe("pampa",1.35,.86,4,.12),fl("#8AA85A",("#F3E6CC","#F3E6CC"),("#E9B9C2","#E9B9C2"))),
    l_("t_menthe","Herbe à chat fleurie",14,touffe("menthe",.42,.42,4,.12),fl("#86AE86",("#C3B2EC","#F2ECFB")),herbe=True),l_("m_menthe","Massif d'herbe à chat",46,massif("menthe",.42,.42,16),fl("#86AE86",("#C3B2EC","#F2ECFB")),herbe=True),
    l_("m_champetre","Massif champêtre",60,massif("cosmos",.66,.46,8,.75,.32,extra=lambda m:(m.cartes("marguerite",0,.05,7,.42,.34,.66,.2,.02,2,1,4),m.cartes("graminee",0,-.1,6,.7,.44,.66,.12,.02,2,4,4),m.cartes("lavande",0,-.05,5,.46,.40,.66,.18,.02,2,0,1))),[["#8E7CCB","#FBF7EA","#6A9C48","#E887B0","#F2C84A",TERRE],["#6E8FD0","#F6D23E","#6A9C48","#F0A050","#F6E6B0",TERRE]]),
    l_("jardiniere_geraniums","Jardinière de géraniums",55,bac(.80,.26,.28,lambda m,y:m.cartes("geranium",0,0,12,.42,.38,.32,.06,y)),fl("#5C9450",("#E5483C","#F9D08A"),("#F08FB0","#FBE3EA"))),l_("jardiniere_lavande","Jardinière de lavande",55,bac(.80,.26,.28,lambda m,y:m.cartes("lavande",0,0,12,.44,.40,.32,.06,y)),fl("#8AA070",("#8E7CCB","#B9AAE6"))),
    l_("vasque_tulipes","Vasque de tulipes",70,bac(.62,.36,.62,lambda m,y:m.cartes("tulipe",0,0,12,.44,.34,.20,.20,y+.02),"pierre"),[["#A9794E","#D8CFC0","#5E9450",*c,TERRE] for c in ESPECES[0][5]]),l_("vasque_hortensia","Vasque d'hortensias",85,bac(.56,.40,.56,lambda m,y:m.cartes("hortensia",0,0,5,.66,.58,.08,.08,y+.02),"pierre"),[["#A9794E","#D8CFC0","#4F8A4A",*c,TERRE] for c in ESPECES[9][5]]),
    q("carre_salades","Carré de salades",45,carre(lambda m,y:[m.cartes("salade",x,z,2,.30,.34,0,0,y) for x in(-.36,-.12,.12,.36) for z in(-.15,.15)]),fl("#7FB04A",("#F3EFE0","#F0C24A"))+fl("#8E4A5A",("#F3EFE0","#F0C24A"))),q("carre_carottes","Carré de carottes",45,carre(rang("carotte",.40,.30,9,3,.42,.09)),fl("#6FA648",("#F08A34","#F0C24A"))),
    q("carre_tomates","Pieds de tomates",60,carre(rang("tomate",.98,.52,4,1,.36,.06)),fl("#5E9040",("#DE402C","#C49A6C"),("#F0A030","#C49A6C"))),q("carre_fraises","Carré de fraisiers",50,carre(lambda m,y:(m.cartes("pensee",0,0,16,.20,.28,.42,.20,y),[m(boule(.022,3,10,8,(1,1.2,1)),x,y+.05,z) for x,z in((-.40,.24),(-.16,.26),(.08,.24),(.34,.25),(.44,-.05),(-.45,-.02))])),fl("#5E9A48",("#E0342C","#F9E9C0"))),
    q("rang_mais","Rang de maïs",60,massif("mais",1.55,.80,6,.62,.16,False),fl("#6E9E44",("#F2C23A","#F2C23A"))),q("citrouilles","Citrouilles",50,citrouilles,[[BRUN,POT,"#5E9040","#EE8A2C","#F0C24A",TERRE],[BRUN,POT,"#5E9040","#E9DFC4","#F0C24A",TERRE]]),q("bac_herbe_a_chat","Bac d'herbe à chat",25,bac(.44,.14,.28,lambda m,y:m.cartes("herbe",0,0,12,.30,.26,.15,.07,y)),fl("#7FB84A",("#F3EFE0","#F0C24A")),herbe=True),
    q("epouvantail","Épouvantail",90,epouvantail,[[BRUN,"#4F7FA0","#5E9040","#E6CB8C","#C98A4A","#4A3428"],[BRUN,"#C2553F","#5E9040","#E6CB8C","#5C7A5A","#4A3428"]])]
    return L
