"""Lits et berceaux."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
def literie(m,l,L,y,couette=2,drap=3,oreil=2,plaid=None,z0=None,tombe=.24,bout=True):
    """Matelas, drap, couette qui déborde, oreillers. y : le haut du sommier."""
    z=-L/2 if z0 is None else z0; m(coussin(l-.03,.20,L-.04,drap,14,.05,0,.002,3),0,y+.10,z+L/2); h=y+.20
    def c(u,v): X=(u-.5)*2; s=np.abs(X); w=l/2+.035; d=tombe; a=np.clip((s*(w+d)-w)/d,0,1); x=np.sign(X)*np.where(s*(w+d)<w,s*(w+d),w+.012*np.sin(v*30+u*9)); Z=z+L*.30+v*(L*.70+(.05 if bout else -.02)); b=np.clip((Z-(z+L))/.05,0,1); return x,h+.045-.030*np.abs(X)**6-a*d-b*.0+.012*np.sin(v*17+X*5)*np.sin(X*7+v*4)*(1-a),Z
    m(nappe(c,44,30,couette,True,l+.4,L*.75)); bout and m(nappe(lambda u,v:((u-.5)*(l+.07),h+.05-.030*np.abs((u-.5)*2)**6-v*(tombe+.02),z+L+.045+.010*np.sin(u*26)*v),30,4,couette,True,l,.28))
    f=nappe(lambda u,v:((u-.5)*(l+.055),h+.058-.030*np.abs((u-.5)*2)**6+.018*np.sin(v*np.pi),z+L*.30-.03+v*.20),30,5,drap,True,l,.2); m(f); n=max(1,round(l/.68))
    for i in range(n):
        x=(i+.5)*l/n-l/2; m(oreiller(min(.64,l/n-.04),.40,.17,drap,12,.05,4+i),x,h+.085,z+.24,tour(16))
        if oreil is not None: m(oreiller(.40,.40,.15,oreil,12,.09,8+i),x+.03,h+.20,z+.35,tour(52,4-8*i))
    if plaid is not None: 
        def p(u,v): X=(u-.5)*2; s=np.abs(X); w=l/2+.05; d=tombe+.06; q=s*(w+d); return np.sign(X)*np.where(q<w,q,w+.008*np.sin(v*22)),h+.066-.030*np.minimum(s*1.2,1)**6-np.clip(q-w,0,d)+.010*np.sin(v*9+X*6),z+L*.70+v*L*.24
        m(nappe(p,44,12,plaid,True,l+.6,L*.24))
    m.corps(-l/2,0,z,l/2,h+.03,z+L,mou=True); e=l/max(1,round(l/.62)); [m.place("mou",h+.05,-l/2+i*e+.03,z+L*(.38+.31*j),-l/2+(i+1)*e-.03,z+L*(.38+.31*j)+.50) for i in range(max(1,round(l/.62))) for j in(0,1)]; m.plus["assise"]=h+.05; return h
def bois(l,genre):
    def f():
        m=Meuble(); L=1.90; y=.24; zt=-L/2-.03; zp=L/2+.03
        if genre=="arrondi": q=[(-l/2-.03,.0),(l/2+.03,0),(l/2+.03,.62)]+[(math.cos(a)*(l/2+.03),.62+math.sin(a)*.34) for a in np.linspace(.05,math.pi-.05,22)]+[(-l/2-.03,.62)]; m(plaque(q,.045,0,.016),0,0,zt); m.planche(-l/2-.03,.10,-L/2,-l/2,.30,L/2,0,.010); m.planche(l/2,.10,-L/2,l/2+.03,.30,L/2,0,.010); m.planche(-l/2-.03,.0,zp-.02,l/2+.03,.34,zp+.02,0,.016); H=.96
        elif genre=="barreaux":
            for z,h in((zt,1.02),(zp,.58)): [m(tourne([(0,0),(.028,0),(.028,h-.10),(.036,h-.08),(.022,h-.05),(.040,h-.005),(.030,h+.03),(0,h+.045)],0,16),x*(l/2+.0),0,z) for x in(-1,1)]; [m.planche(-l/2,a,z-.012,l/2,a+.05,z+.012,0,.006) for a in(.26,h-.16)]; [m(tube([(x,.30,z),(x,h-.12,z)],.009,0,7)) for x in np.linspace(-l/2+.11,l/2-.11,max(4,round(l/.14)))]
            [m.planche(s*l/2-.014,.14,-L/2,s*l/2+.014,.28,L/2,0,.007) for s in(-1,1)]; H=1.02
        elif genre=="plateforme": m.planche(-l/2-.12,.10,-L/2-.06,l/2+.12,.18,L/2+.10,0,.012); [m.planche(x-.05,0,z-.05,x+.05,.10,z+.05,0,.008) for x in(-l/2+.12,l/2-.12) for z in(-.7,.7)]; m.planche(-l/2-.30,.14,zt-.03,l/2+.30,.74,zt+.01,0,.012); [m.planche(s*(l/2+.30)-(.30 if s>0 else 0),.30,zt+.01,s*(l/2+.30)+(.30 if s<0 else 0),.33,zt+.33,0,.006) for s in(-1,1)]; [m.pose(.33,s*(l/2+.15)-.13,zt+.03,s*(l/2+.15)+.13,zt+.31) for s in(-1,1)]; H=.74; y=.18
        elif genre=="capitonne":
            t=boite(l+.14,.88,.12,1,.045,3,pas=.05); n=max(4,round(l/.19)); c=[(-l/2+l*(i+(.5 if j%2 else 0)+.25)/n,.12+(j+.5)*.17-.44+.10) for j in range(4) for i in range(n)]; q=np.array(c); e=np.min((t.p[:,0][:,None]-q[:,0])**2+(t.p[:,1][:,None]-q[:,1])**2,1); t.p[:,2]-=np.where(t.p[:,2]>0,.016*np.exp(-e/.0012)+.008*np.exp(-e/.006),0); m(t,0,.64,zt-.02); [m(boule(.010,1,8,6),x,yy+.64,zt+.028) for x,yy in c]; m(boite(l+.06,.24,L+.02,1,.035,3),0,.20,0); [m(cylindre(.026,.09,0,14,.004),x*(l/2-.08),0,z*(L/2-.10)) for x in(-1,1) for z in(-1,1)]; H=1.08; y=.30
        elif genre=="fer":
            for z,h in((zt,1.05),(zp,.66)): [m(tube([(x*l/2,0,z),(x*l/2,h,z)],.016,0,10)) for x in(-1,1)]; [m(boule(.032,1,14,10),x*l/2,h+.02,z) for x in(-1,1)]; m(tube(courbe([(-l/2,h-.10,z),(-l/4,h+.02,z),(0,h+.07,z),(l/4,h+.02,z),(l/2,h-.10,z)],8),.012,0,8)); m(tube([(-l/2,.34,z),(l/2,.34,z)],.010,0,8)); [m(tube([(x,.34,z),(x,h-.10+.17*(1-(2*x/l)**2)**.8,z)],.006,0,6)) for x in np.linspace(-l/2+.13,l/2-.13,max(3,round(l/.2)))]
            [m.planche(s*l/2-.010,.20,-L/2,s*l/2+.010,.25,L/2,0,.003) for s in(-1,1)]; H=1.05
        elif genre=="baldaquin": [m.planche(x*(l/2+.02)-.028,0,z-.028,x*(l/2+.02)+.028,1.98,z+.028,0,.007) for x in(-1,1) for z in(zt,zp)]; [m.planche(-l/2-.04,1.93,z-.02,l/2+.04,1.98,z+.02,0,.006) for z in(zt,zp)]; [m.planche(s*(l/2+.02)-.02,1.93,zt,s*(l/2+.02)+.02,1.98,zp,0,.006) for s in(-1,1)]; m.planche(-l/2,.16,zt-.015,l/2,.92,zt+.015,0,.010); [m.planche(s*(l/2+.01)-.015,.14,-L/2,s*(l/2+.01)+.015,.28,L/2,0,.006) for s in(-1,1)]; m.planche(-l/2,.14,zp-.015,l/2,.30,zp+.015,0,.006); H=.92; [m(nappe(lambda u,v,s=s,z=z,k=k:(s*(l/2+.03)+.022*np.sin(u*30+v*2),1.94-v*1.78,z+k*u*(.34-.16*np.sin(v*np.pi)**2)),22,14,4,True,.4,1.8)) for s in(-1,1) for z,k in((zt+.03,1),(zp-.03,-1))]
        h=literie(m,l,L,y,2,3,2 if genre!="fer" else 4,4 if genre in("arrondi","capitonne","barreaux","plateforme") else None,None,dict(arrondi=.17,barreaux=.17,baldaquin=.17,capitonne=.16).get(genre,.22),genre in("plateforme","capitonne")); m.corps(-l/2-.03,0,zt-.03,l/2+.03,H,-L/2,vide=False); return m
    return f
def futon():
    m=Meuble(); m.planche(-.80,.02,-1.0,.80,.07,1.0,0,.008); [m.planche(-.78,.0,z-.03,.78,.03,z+.03,0,.004) for z in(-.8,0,.8)]; literie(m,1.4,1.9,.06,2,3,2,None,None,.17); return m
def cabane():
    m=Meuble(); l,L=.90,1.90; Y=1.30
    for z in(-L/2-.03,L/2+.03):
        [m.planche(x*(l/2+.02)-.025,0,z-.025,x*(l/2+.02)+.025,Y,z+.025,0,.006) for x in(-1,1)]; [m(boite(.05,.72,.05,0,.006),x*.235,Y+.215,z,tour(0,0,x*47)) for x in(-1,1)]
    m.planche(-.025,Y+.43,-L/2-.05,.025,Y+.48,L/2+.05,0,.006); [m.planche(s*(l/2+.02)-.02,Y-.045,-L/2,s*(l/2+.02)+.02,Y,L/2,0,.006) for s in(-1,1)]; [m.planche(s*(l/2+.02)-.015,.14,-L/2,s*(l/2+.02)+.015,.32,L/2,0,.006) for s in(-1,1)]; [m.planche(-l/2,.14,z-.012,l/2,.34,z+.012,0,.006) for z in(-L/2-.03,L/2+.03)]
    literie(m,l,L,.24,2,3,2,4,None,.13,False); p=courbe([(-.0+.02,Y+.42,-L/2),(.02,Y+.30,-.3),(.02,Y+.30,.3),(.02,Y+.42,L/2)],7); m(tube(p,.003,1,5)); [m(plaque([(-.05,0),(.05,0),(0,-.11)],.006,2+(i%2)*2,.001),q[0],q[1],q[2],tour(0,90)) for i,q in enumerate(p[2:-2:2])]; return m
C1=[["#C98B50","#C9A15B","#7FA9A3","#F6F1E7","#E2B04A"],["#8A5A3A","#C9A15B","#C8826B","#F6F1E7","#F1EADC"],["#F1EADC","#C9A15B","#E9BBB8","#FBF7EF","#C98AA0"],["#6E4433","#C9A15B","#3F5C86","#EFE9DD","#B9CBDD"],["#E2C08E","#C9A15B","#8FA37A","#F6F1E7","#F1D98A"]]
C2=[["#4A3A34","#C98AA0","#F3E3E0","#FBF7EF","#C98AA0"],["#4A3A34","#3E8A8C","#E9E2D3","#F6F1E7","#E2B04A"],["#C98B50","#B9B4AC","#6E7F92","#F6F1E7","#E3C9A0"],["#4A3A34","#6A5284","#E8DDF0","#FBF7EF","#C9A15B"]]
C3=[["#3A3432","#C9A15B","#7E9A6A","#F6F1E7","#F1EADC"],["#F1EADC","#C9A15B","#B9CBDD","#FBF7EF","#E9BBB8"],["#C9A15B","#C9A15B","#C4607A","#F6F1E7","#F3E3E0"]]
def liste():
    z=[[B,.3],[M,.8],[T,0],[T,0],[T,0]]; r=[]
    for l,k,n,p in((1.40,"2","Grand lit",0),(.90,"1","Lit",-90)):
        r+=[("arrondi",n+" arrondi",330,C1,z),("barreaux",n+" à barreaux",300,C1,z),("plateforme",n+" plateforme",390,C1,z),("capitonne",n+" capitonné",450,C2,[[B,.3],[7,.05],[T,0],[T,0],[T,0]]),("fer",n+" en fer",310,C3,[[V,.3],[M,.8],[T,0,0,1,4],[T,0],[T,0]])] if k=="2" else [("arrondi",n+" arrondi",330,C1,z),("barreaux",n+" à barreaux",300,C1,z),("fer",n+" en fer",310,C3,[[V,.3],[M,.8],[T,0,0,1,4],[T,0],[T,0]])]
        for i in range(len(r)):
            if len(r[i])==5: g,a,b,c,zz=r[i]; r[i]=dict(id="lit_"+g+"_"+k,nom=a,rayon="lits",prix=b+p,fait=bois(l,g),zones=zz,couleurs=c,pose="sol")
    r.append(dict(id="lit_baldaquin",nom="Lit à baldaquin",rayon="lits",prix=620,fait=bois(1.40,"baldaquin"),zones=z,couleurs=[["#8A5A3A","#C9A15B","#C4607A","#F6F1E7","#F3E3E0"],["#F1EADC","#C9A15B","#B9CBDD","#FBF7EF","#FBF7EF"],["#C98B50","#C9A15B","#8FA37A","#F6F1E7","#F1EADC"]],pose="sol"))
    r.append(dict(id="lit_futon",nom="Futon",rayon="lits",prix=190,fait=futon,zones=z,couleurs=C1,pose="sol")); r.append(dict(id="lit_cabane",nom="Lit cabane",rayon="lits",prix=360,fait=cabane,zones=z,couleurs=C1,pose="sol")); return r
