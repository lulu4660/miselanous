"""Le coin des chats : le bac à litière aux petites oreilles, le sac de litière, la pelle et la balayette au mur.
Et ce qu'on tient quand on le nettoie : le bac sans son sable (Sable s'en occupe), les mottes, la vraie pelle, le seau."""
from formes import *
P_,B,T,M,O,S,V,K=range(8)
def _tour(a,b,r,n=240):
    """Un rectangle aux coins ronds, parcouru à pas égaux en partant du milieu du devant : u (0 à 1) -> x, z."""
    q=[]
    for cx,cz,a0 in((a-r,b-r,90),(a-r,-b+r,0),(-a+r,-b+r,-90),(-a+r,b-r,-180)):
        for t in np.linspace(a0,a0-90,24): q.append((cx+math.cos(math.radians(t))*r,cz+math.sin(math.radians(t))*r))
    q=np.array([(0,b)]+q+[(0,b)]); d=np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]; d/=d[-1]
    return lambda u:(np.interp(np.mod(u,1),d,q[:,0]),np.interp(np.mod(u,1),d,q[:,1]))
A_,B_,SABLE=.235,.325,.075  # demi-largeur, demi-profondeur, hauteur du sable
def _bord(x,z):
    """Le haut du bac : bas devant pour entrer, plus haut derrière, avec deux oreilles."""
    k=np.clip((z+.02)/(B_-.02),0,1); k=k*k*(3-2*k); y=.185-.078*k
    o=np.clip(1-np.abs(np.abs(x)-.135)/.050,0,1); return y+.062*o**.85*np.clip((-z-B_*.80)/(B_*.12),0,1)
def bac(sable_=True):
    m=Meuble(); c=_tour(A_,B_,.085); bas=_tour(A_*.86,B_*.90,.075); n=88
    def paroi(e):
        d=_tour(A_-e,B_-e,.085-e); f=_tour(A_*.86-e,B_*.90-e,.075-e)
        def g(u,v):
            x,z=d(u); X,Z=f(u); k=np.sin(np.clip(v,0,1)*np.pi/2)**.8; return X+(x-X)*k,(.004 if e==0 else .010)+(_bord(x,z)-.006)*v,Z+(z-Z)*k
        return g
    f=nappe(paroi(0),n,7,0,False,1.8,.2); f.t=f.t[:,::-1]; m(f); m(nappe(paroi(.009),n,5,1,False,1.8,.2))
    u=np.linspace(0,1,n,endpoint=False); x,z=_tour(A_-.0045,B_-.0045,.08)(u); m(tube(np.stack([x,_bord(x,z),z],1).tolist(),.0085,1,6,True))
    rng=np.random.default_rng(4); fr=[(rng.uniform(-1,1,2)*q,rng.uniform(0,6.28),1/q) for q in(14,14,24,24,38,38,60,60) for _ in(0,1)]
    def sable(u,v):
        x,z=_tour(A_*.955,B_*.965,.07)(u); r=np.sqrt(np.clip(v,0,1)); x,z=x*r,z*r; y=sum(np.sin(x*w[0]+z*w[1]+p)*a for w,p,a in fr)*.022
        return x,SABLE+y+.020*np.clip(r-.62,0,1)**1.4*2,z
    if sable_: m(nappe(sable,72,18,2,False,1.4,.5))
    else: m.planche(-A_*.80,.012,-B_*.84,A_*.80,.018,B_*.84,1,.003)
    m(boite(.10,.052,.006,3,.020,4),0,.060,B_-.0085,tour(-12)); q=[(math.cos(t)*.0150,math.sin(t)*.0115) for t in np.linspace(0,2*math.pi,14,endpoint=False)]
    m(plaque(q,.004,4,.001),0,.052,B_-.0050,tour(-12)); [m(plaque([(a*.40,b*.60) for a,b in q],.004,4,.001),X,.068+Y,B_-.0022,tour(-12)) for X,Y in((-.0180,-.004),(-.0064,.003),(.0064,.003),(.0180,-.004))]
    m.corps(-A_,0,-B_,A_,.075,B_); [m.corps(x-.008,.075,-B_,x+.008,.13,B_) for x in(-A_+.01,A_-.01)]; m.corps(-A_,.075,-B_,A_,.18,-B_+.018); m.place("nid",SABLE,-.17,-.25,.17,.25,entree="z",bac=1); return m
def sac():
    m=Meuble(); l,h,e=.30,.40,.15; f=boite(l,h,e,0,.03,4,pas=.035); p=f.p; v=(p[:,1]+h/2)/h; k=np.clip((v-.62)/.38,0,1)
    p[:,2]*=(1+.16*np.sin(np.pi*np.clip(v*1.2,0,1)))*(1-.86*k**1.5); p[:,0]*=1+.03*np.sin(v*9)+.02*np.sin(p[:,1]*40+p[:,2]*30); p[:,1]+=.006*np.sin(p[:,0]*46)*k+.010*k*np.cos(p[:,0]*11); m(f,0,h/2,0,tour(-3))
    m(boite(l*.99,.050,.026,1,.010,3),0,h-.012,.010,tour(-6)); m(boite(l*.90,.004,.030,3,.002),0,h-.034,.012,tour(-6))
    o=[(math.cos(t)*.092,math.sin(t)*.092) for t in np.linspace(0,2*math.pi,36,endpoint=False)]; g=.088; R=tour(-1)
    m(plaque(o,.010,2,.003),0,.185,g,R)  # l'étiquette ronde : une tête de chat
    t=[(math.cos(a)*.052,math.sin(a)*.043-.010) for a in np.linspace(math.radians(-218),math.radians(38),26)]; t=t+[(.046,.062),(.020,.034),(-.020,.034),(-.046,.062)]
    m(plaque(t,.006,3,.002),0,.183,g+.006,R)
    y=[(math.cos(a)*.0072,math.sin(a)*.0092) for a in np.linspace(0,2*math.pi,14,endpoint=False)]; [m(plaque(y,.004,2,.001),X,.183,g+.0095,R) for X in(-.021,.021)]
    m(plaque([(-.006,.003),(.006,.003),(0,-.005)],.004,4,.001),0,.170,g+.0095,R)
    m.corps(-l/2,0,-e/2-.01,l/2,.32,e/2+.01); m.corps(-l/2,.32,-.03,l/2,.41,.05); return m
def crochets():
    """Au mur : une planchette, la pelle à trous et la balayette, pendues par leur ruban."""
    m=Meuble(); m(boite(.40,.075,.018,0,.012,3),0,.0,.009); X=(-.105,.105)
    for x in X: m(cylindre(.0075,.045,0,14),x,-.004,.014,tour(90)); m(boule(.0125,0,14,10),x,-.004,.062)
    def ruban(x,y): m(tube(courbe([(x,.004,.044),(x-.017,-.030,.040),(x,y,.036),(x+.017,-.030,.040)],6,True),.0028,3,6,True))
    x=X[0]; ruban(x,-.075); m(tube(courbe([(x,-.070,.034),(x,-.12,.032),(x,-.17,.032)],6),.0105,1,10)); m(boule(.0125,1,12,8),x,-.068,.034)
    def fond(u,v):  # la pelle : creuse, le bout arrondi
        a=(u-.5)*2; L=.115; w=.052*(1-.10*v**3); z=.026+.028*np.abs(a)**3.2*(1-.5*v); return x+a*w,-.168-L*v*(1-.16*np.abs(a)**3),z+.012*(1-v)**4
    m(nappe(fond,20,12,1,True,.3,.3)); f2=nappe(fond,20,12,1,True,.3,.3); f2.p[:,2]-=.0035; m(f2)
    for i in range(5):  # ses fentes
        a=(i-2)*.0165; m(boite(.0062,.060-.006*abs(i-2),.0020,2,.0008),x+a,-.232,.0292+.028*abs(a/.05)**3.2*.7)
    x=X[1]; ruban(x,-.075); m(tube(courbe([(x,-.070,.034),(x,-.11,.034),(x,-.15,.034)],6),.0100,0,10)); m(boule(.0120,0,12,8),x,-.068,.034); m(boite(.105,.036,.030,1,.010,3),x,-.168,.036)
    rng=np.random.default_rng(2)
    for i in range(15):
        for j in range(3): a=(i-7)*.0066; z=.026+j*.010; m(tube([(x+a,-.182,z),(x+a*1.22+rng.normal()*.002,-.252+rng.normal()*.004,z+rng.normal()*.002)],.0034,4,5))
    m.corps(-.20,-.04,0,.20,.04,.02); m.corps(-.16,-.28,.02,-.05,-.06,.05); m.corps(.045,-.26,.02,.165,-.06,.055); return m
def _caillou(r,e,bosse,graine,zone,n=22):
    """Une petite boule de terre : ronde, un peu cabossée, piquée de grains."""
    f=boule(r,zone,n,14,e); g=np.random.default_rng(graine); k=1+0*f.p[:,0]
    for q,a in((38,1),(70,.6),(130,.4)):
        for _ in(0,1,2): w=g.normal(size=3); w=w/np.linalg.norm(w)*q; k+=np.sin(f.p@w+g.uniform(0,6))*a*bosse
    f.p*=k[:,None]; return f
def _grains(m,surface,n,graine,zone,r=.0026):
    g=np.random.default_rng(graine); q=surface.p; c=q.mean(0)
    for i in g.integers(0,len(q),n): d=(q[i]-c)/max(np.linalg.norm(q[i]-c),1e-6); m(boule(r*g.uniform(.6,1.25),zone,6,4),*(q[i]+d*r*.25))
def motte():
    """Le pipi, pris en boule dans la litière."""
    m=Meuble(); f=_caillou(.0265,(1.12,.66,.96),.030,3,0,24); m(f); _grains(m,f,46,5,1); return m
def crotte():
    """Trois petits boudins, roulés dans le sable comme il faut."""
    m=Meuble(); g=np.random.default_rng(8)
    for (a,b,c),r in((((-.026,0,-.006),(-.006,.004,-.012),(.022,.001,-.006)),.0098),(((-.012,.001,.012),(.004,.003,.016),(.020,0,.011)),.0088),(((-.008,.014,.001),(.003,.017,.004),(.012,.014,.002)),.0070)):
        q=np.array(courbe([a,b,c],7)); t=np.linspace(0,1,len(q)); f=tube(q.tolist(),r,0,12); d=f.p-q[np.argmin(np.linalg.norm(f.p[:,None]-q[None],axis=2),1)]
        k=np.argmin(np.linalg.norm(f.p[:,None]-q[None],axis=2),1); f.p=q[k]+d*(np.sin(np.pi*np.clip(t[k]*.86+.07,0,1))**.55*(1+.10*np.sin(t[k]*22)))[:,None]; m(f)
        for e in(0,-1): m(boule(r*.47,0,10,7),*q[e])
        _grains(m,f,20,int(r*1e5),1,.0022)
    return m
def pelle():
    """Celle qu'on a en main : le bout vers le fond (-z), le manche vers nous ; ses fentes laissent passer le sable."""
    m=Meuble(); L,l,e=.112,.052,.0028  # longueur, demi-largeur, épaisseur
    for i in range(9): x=(i-4)*.0112; k=(x/l)**2; z0=-L*(1-.13*k*k); m(boite(.0058,e*1.5,abs(z0)-.012,0,.0012,2),x,.002+.004*k,z0/2-.004)
    for z in(-.006,-.050): m(boite(l*1.9,e*1.6,.008,0,.001,2),0,.0012,z)
    b=[(math.sin(a)*l*(.985 if abs(math.sin(a))>.9 else 1),.0035+.0045*abs(math.sin(a))**4,-L*.52-math.cos(a)*L*.50) for a in np.linspace(math.radians(-90),math.radians(90),22)]
    m(tube(b,.0036,0,8))
    for s_ in(-1,1): m(nappe(lambda u,v,s_=s_:(s_*(l-.002+.006*v),.002+.026*v*(1-.75*np.clip((u-.35)/.65,0,1)**1.3),-L*.56*u+.004),10,3,0,True,.1,.03)); m(tube([(s_*(l+.004),.028*(1-.75*max((u-.35)/.65,0)**1.3)+.001,-L*.56*u+.004) for u in np.linspace(0,1,9)],.0026,0,6))
    m(nappe(lambda u,v:((2*u-1)*(l+.002),.002+.030*v,.004+.006*v),14,3,0,True,.1,.03)); m(tube([(-l-.003,.031,.010),(0,.034,.011),(l+.003,.031,.010)],.0030,0,7))
    q=courbe([(0,.018,.006),(0,.040,.034),(0,.074,.090),(0,.100,.150),(0,.108,.176)],6); m(tube(q,.0095,1,12)); m(boule(.0108,1,14,10),0,.108,.178); m(tube([(0,.022,.006),(0,.030,.020)],.0125,0,12)); m(tourne([(.0060,-.002),(.0088,0),(.0060,.002)],0,16),0,.1015,.158,tour(60))
    return m
def seau():
    """Le petit seau, son sac bien rabattu, deux oreilles : tout finit là."""
    m=Meuble(); m(tourne([(0,0),(.070,0),(.074,.006),(.086,.165),(.089,.170),(.086,.174)],0,40)); m(tourne([(.0905,.120),(.0925,.150),(.0935,.172),(.090,.178),(.084,.172),(.074,.060),(.050,.028),(0,.024)],1,40))
    f=m.f[-1]; a=np.arctan2(f.p[:,0],f.p[:,2]); r=np.hypot(f.p[:,0],f.p[:,2]); k=1+.016*np.sin(a*17)*np.clip((.150-f.p[:,1])/.03,0,1)*(r>.088); f.p[:,0]*=k; f.p[:,2]*=k; f.p[:,1]-=.006*np.sin(a*9)*((f.p[:,1]<.13)&(r>.088))
    for s_ in(-1,1): m(plaque([(-.026,-.004),(.026,-.004),(.004,.044),(-.004,.044)],.008,0,.003),s_*.050,.172,-.066,tour(-8,-s_*37)); m(plaque([(-.014,.002),(.014,.002),(0,.030)],.004,2,.001),s_*.0475,.172,-.0615,tour(-8,-s_*37))
    q=[(math.cos(t)*.0155,math.sin(t)*.0120) for t in np.linspace(0,2*math.pi,16,endpoint=False)]; m(plaque(q,.004,2,.001),0,.052,.0785,tour(-4)); [m(plaque([(u*.40,v*.60) for u,v in q],.004,2,.001),X,.069+Y,.0785,tour(-4,X*650)) for X,Y in((-.0185,-.004),(-.0066,.003),(.0066,.003),(.0185,-.004))]
    return m
def liste():
    d=lambda i,n,p,f,z,c,pose="sol",**k:dict(id=i,nom=n,prix=p,fait=f,zones=z,couleurs=c,pose=pose,**{"rayon":"chats",**k})
    return [d("bac_litiere","Bac à litière aux oreilles",35,bac,[[V,.55],[V,.45],[S,.0],[V,.5],[V,.5]],
              [["#3F8F92","#F4EBDA","#DCCBAE","#F4EBDA","#E4705A"],["#E48A72","#FBEFE0","#DCCBAE","#FBEFE0","#3F8F92"],["#8C86B8","#F2ECF4","#DCCBAE","#F2ECF4","#E2B04A"],["#F1E7D4","#C98B50","#DCCBAE","#C98B50","#F1E7D4"]],bac=1),
        d("sac_litiere","Sac de litière",10,sac,[[P_,.06],[P_,.06],[P_,.10],[P_,.10],[P_,.12]],[["#D8B98C","#C9A674","#F8F0E0","#2F6F74","#E4705A"],["#EADFCB","#DCCDB2","#FFFAF0","#7A5A86","#E2B04A"]]),
        d("crochets_litiere","Pelle et balayette",12,crochets,[[B,.25],[V,.5],[P_,0],[T,0],[O,0]],[["#C98B50","#E4705A","#7E3528","#3F8F92","#E0BE84"],["#EADBC0","#3F8F92","#1E4B4D","#E4705A","#E0BE84"]],"mur",y=1.05)]+[d(i,n,0,f,z,c,pose,rayon="facade") for i,n,f,z,c,pose in(
        ("bac_vide","Bac sans son sable",lambda:bac(False),[[V,.55],[V,.45],[S,.0],[V,.5],[V,.5]],[["#3F8F92","#F4EBDA","#DCCBAE","#F4EBDA","#E4705A"]],"sol"),
        ("motte","Motte",motte,[[S,0],[S,0]],[["#A8926F","#D9C7A6"]],"dessus"),("crotte","Crotte",crotte,[[P_,.12],[S,0]],[["#6A4630","#D9C7A6"]],"dessus"),
        ("pelle_main","Pelle",pelle,[[V,.45],[B,.25]],[["#E4705A","#D9A566"]],"dessus"),("seau_litiere","Seau",seau,[[V,.5],[P_,.12],[P_,.1]],[["#3F8F92","#F6EFDF","#E4705A"]],"sol"))]
