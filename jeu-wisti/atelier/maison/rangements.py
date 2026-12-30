"""Étagères, bibliothèques, commodes, armoires, buffets, meubles télé, portants, coffres."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
def livres(m,x0,x1,y,z,h=.24,zones=(3,4,5,6),prof=.15,plein=1.,graine=1,z0=None):
    """Une rangée de livres ; de temps en temps il en penche un, ou il en manque."""
    r=np.random.default_rng(graine); x=x0; k=0
    while x<x1-.02:
        e=r.uniform(.016,.040); hh=h*r.uniform(.66,.98); p=prof*r.uniform(.8,1.)
        if x+e>x1: break
        if r.random()<plein: a=0 if r.random()<.93 or x+e+.06>x1 else 11; m(boite(e-.0015,hh,p,zones[int(r.integers(len(zones)))],.0022,1,.5),x+e/2+(.02 if a else 0),y+hh/2,z-prof/2+p/2+(prof-p),tour(0,0,-a) if a else None); x+=e+(.045 if a else 0)
        else: x+=r.uniform(.05,.12)
def caisson(m,x0,y0,z0,x1,y1,z1,zone=0,ep=.020,fond=1):
    for q in((x0,y0,x0+ep,y1),(x1-ep,y0,x1,y1),(x0,y1-ep,x1,y1),(x0,y0,x1,y0+ep)): m.planche(q[0],q[1],z0,q[2],q[3],z1,zone,.003)
    if fond is not None: m.planche(x0+.004,y0+.004,z0,x1-.004,y1-.004,z0+.008,fond,.002)
def tiroir(m,x0,y0,x1,y1,z,zone=0,poig="boule",zp=2,ep=.018,moulure=True):
    m.planche(x0,y0,z,x1,y1,z+ep,zone,.005); 
    if moulure: m.planche(x0+.025,y0+.025,z+ep-.004,x1-.025,y1-.025,z+ep+.007,zone,.006)
    poignee(m,(x0+x1)/2,(y0+y1)/2,z+ep+.004,poig,zp,(x1-x0))
def poignee(m,x,y,z,genre,zone=2,large=.4,vert=False):
    if genre=="boule":
        for s in((-1,1) if large>.62 else (0,)): m(boule(.013,zone,12,8),x+s*large*.25,y,z+.012)
    elif genre=="barre": q=[(x-.055,y,z),(x-.055,y,z+.022),(x+.055,y,z+.022),(x+.055,y,z)]; m(tube(q if not vert else [(x,y-.075,z),(x,y-.075,z+.022),(x,y+.075,z+.022),(x,y+.075,z)],.005,zone,7))
    elif genre=="coque": m(tourne([(.0,.030),(.022,.022),(.032,0)],zone,18,True,180.),x,y-.006,z,tour(0,90)@tour(0,0,0),(1,1,.75) if False else None)
def porte(m,x0,y0,x1,y1,z,zone=0,genre="panneau",cote=1,zp=2,poig="boule",ep=.020):
    if genre=="vitre":
        for q in((x0,y0,x0+.045,y1),(x1-.045,y0,x1,y1),(x0,y0,x1,y0+.05),(x0,y1-.05,x1,y1)): m.planche(q[0],q[1],z,q[2],q[3],z+ep,zone,.004)
        n=max(1,round((y1-y0)/.34)); [m.planche(x0+.04,y0+(y1-y0)*i/n-.007,z+.004,x1-.04,y0+(y1-y0)*i/n+.007,z+ep-.003,zone,.003) for i in range(1,n)]
    elif genre=="cannage": m.planche(x0,y0,z,x1,y1,z+ep-.004,7,.002); [m.planche(q[0],q[1],z,q[2],q[3],z+ep,zone,.004) for q in((x0,y0,x0+.04,y1),(x1-.04,y0,x1,y1),(x0,y0,x1,y0+.04),(x0,y1-.04,x1,y1))]
    elif genre=="persienne": [m.planche(q[0],q[1],z,q[2],q[3],z+ep,zone,.004) for q in((x0,y0,x0+.04,y1),(x1-.04,y0,x1,y1),(x0,y0,x1,y0+.045),(x0,y1-.045,x1,y1))]; n=round((y1-y0-.09)/.035); [m(boite(x1-x0-.076,.040,.006,zone,0.),(x0+x1)/2,y0+.045+(i+.5)*(y1-y0-.09)/n,z+.010,tour(-38)) for i in range(n)]
    elif genre=="miroir": m.planche(x0,y0,z,x1,y1,z+ep,zone,.005); m.planche(x0+.035,y0+.035,z+ep-.003,x1-.035,y1-.035,z+ep+.002,6,.001)
    else:
        m.planche(x0,y0,z,x1,y1,z+ep,zone,.005)
        if genre=="panneau": m.planche(x0+.05,y0+.05,z+ep-.004,x1-.05,y1-.05,z+ep+.008,zone,.012)
    poignee(m,(x1-.028 if cote>0 else x0+.028),(y0+y1)/2,z+ep,poig,zp,.2,True)
def pieds4(m,l,e,h,genre="fuseau",zone=0,x0=0):
    for x in(-1,1):
        for z in(-1,1):
            X,Z=x0+x*(l/2-.055),z*(e/2-.055)
            if genre=="fuseau": m(tube([(X+x*.022,0,Z+z*.018),(X,h+.01,Z)],[.011,.020],zone,12))
            elif genre=="boule": m(tourne([(0,0),(.022,0),(.036,.022),(.036,h*.6),(.024,h),(0,h)],zone,16),X,0,Z)
            elif genre=="bloc": m.planche(X-.022,0,Z-.022,X+.022,h,Z+.022,zone,.004)
            elif genre=="fin": m(tube([(X,0,Z),(X,h+.005,Z)],.008,zone,8))
def etagere(l,h,e,n,genre="planche",remplie=True,g=1):
    """Une bibliothèque ouverte."""
    def f():
        m=Meuble(); pas=(h-.10)/n
        if genre=="echelle":
            for s in(-1,1): m(tube([(s*(l/2-.012),0,e/2),(s*(l/2-.012),h,-e/2+.03)],.013,0,8)); m(tube([(s*(l/2-.012),0,-e/2+.012),(s*(l/2-.012),h,-e/2+.012)],.013,0,8))
        elif genre=="fer": [m.planche(x*(l/2-.012)-.012,0,z*(e/2-.012)-.012,x*(l/2-.012)+.012,h,z*(e/2-.012)+.012,1,.002) for x in(-1,1) for z in(-1,1)]; m(tube([(-l/2+.02,.1,-e/2+.01),(l/2-.02,h-.08,-e/2+.01)],.005,1,6)); m(tube([(l/2-.02,.1,-e/2+.01),(-l/2+.02,h-.08,-e/2+.01)],.005,1,6))
        else: caisson(m,-l/2,.0,-e/2,l/2,h,e/2,0,.022,1); m.planche(-l/2+.01,0,e/2-.03,l/2-.01,.06,e/2-.012,0,.003)
        r=np.random.default_rng(g)
        for i in range(n+(1 if genre in("fer","echelle") else 0)):
            y=.06+pas*i; pr=e if genre!="echelle" else e*(1-.80*y/h)+.05; z1=-e/2+pr
            if genre!="planche" or i>0 or 1: m.planche(-l/2+.018,y,-e/2+.008,l/2-.018,y+.018,z1-.004,0,.003)
            if remplie and y<h-.15:
                q=r.random(); a,b=-l/2+.03,l/2-.03; hh=min(pas-.05,.27); pp=min(.17,pr-.03); zz=-e/2+.02+pp/2
                if q<.42: livres(m,a,b,y+.018,zz,hh,(3,4,5,6),pp,.88,g*10+i)
                elif q<.78: c=a+(b-a)*r.uniform(.5,.7); livres(m,a,c,y+.018,zz,hh,(3,4,5,6),pp,1.,g*10+i); m(tourne([(0,0),(.035,0),(.055,.05),(.045,.10),(.022,.125),(.028,.15),(0,.15)],int(r.integers(3,7)),20),(c+b)/2+.02,y+.018,zz)
                else: 
                    for k in range(max(1,round(l/.42))): w=(b-a)/max(1,round(l/.42)); m(boite(w-.05,hh*.72,pp+.02,7,.02,2),a+w*(k+.5),y+.02+hh*.36,zz+.01)
            m.corps(-l/2,y,-e/2,l/2,y+.02,z1); 
            if not remplie: m.pose(y+.018,-l/2+.04,-e/2+.02,l/2-.04,z1-.02)
        if genre=="planche": m.corps(-l/2,0,-e/2,l/2,h,e/2)
        else: m.corps(-l/2,0,-e/2,l/2,h,-e/2+.04); m.corps(-l/2,0,-e/2,l/2,h,e/2,vide=True)
        if genre!="echelle": m.pose(h if genre=="planche" else .078+pas*n,-l/2+.03,-e/2+.02,l/2-.03,e/2-.02)
        return m
    return f
def cases(nx,ny,c=.36,e=.36,remplie=True,g=2):
    def f():
        m=Meuble(); l,h=nx*c+.03,ny*c+.03; caisson(m,-l/2,0,-e/2,l/2,h,e/2,0,.030,1); r=np.random.default_rng(g)
        for i in range(1,nx): m.planche(-l/2+i*c+.008,.02,-e/2+.005,-l/2+i*c+.024,h-.02,e/2-.003,0,.002)
        for j in range(1,ny): m.planche(-l/2+.02,j*c+.008,-e/2+.005,l/2-.02,j*c+.024,e/2-.004,0,.002)
        for i in range(nx):
            for j in range(ny):
                x0=-l/2+i*c+.03; y0=j*c+.026; w=c-.035; q=r.random()
                if not remplie: m.pose(y0,x0+.02,-e/2+.02,x0+w-.02,e/2-.02); m.place("nid",y0,x0+.01,-e/2+.02,x0+w-.01,e/2-.02); continue
                if q<.36: livres(m,x0,x0+w,y0,-e/2+.12,.27,(3,4,5,6),.19,.9,g*20+i*7+j)
                elif q<.64: z=int(r.integers(3,7)); m(boite(w-.012,.27,e-.07,z,.014,2),x0+w/2,y0+.137,.012); m.planche(x0+w/2-.04,y0+.19,e/2-.028,x0+w/2+.04,y0+.21,e/2-.020,1,.002)
                elif q<.82: m(tourne([(0,0),(.05,0),(.085,.07),(.07,.15),(.030,.19),(.040,.23),(0,.23)],int(r.integers(3,7)),22),x0+w/2,y0,0)
                else: m.place("nid",y0,x0+.01,-e/2+.02,x0+w-.01,e/2-.02,vide=True)
        for b in((-l/2,-l/2+.03,0,h),(l/2-.03,l/2,0,h)): m.corps(b[0],b[2],-e/2,b[1],b[3],e/2)
        for j in range(ny+1): m.corps(-l/2,max(0,j*c-.0),-e/2,l/2,j*c+.028,e/2)
        m.corps(-l/2,0,-e/2,l/2,h,-e/2+.02); m.corps(-l/2,0,-e/2,l/2,h,e/2,vide=True) if not remplie else m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.03,-e/2+.03,l/2-.03,e/2-.03); return m
    return f
def commode(l,h,e,plan,pg="fuseau",poig="boule",moul=True):
    """plan : pour chaque rangée, combien de tiroirs."""
    def f():
        m=Meuble(); p=.12 if pg!="bloc" else .06; m.planche(-l/2,h-.026,-e/2,l/2,h,e/2,1,.008); m.planche(-l/2+.012,p,-e/2+.008,l/2-.012,h-.026,e/2-.022,0,.005); pieds4(m,l,e,p,pg,1); H=h-.026-p; n=len(plan)
        for j,k in enumerate(plan):
            y0=p+H*j/n; [tiroir(m,-l/2+.022+(l-.044)*i/k+.005,y0+.008,-l/2+.022+(l-.044)*(i+1)/k-.005,y0+H/n-.004,e/2-.026,0,poig,2,moulure=moul) for i in range(k)]
        m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.03,-e/2+.02,l/2-.03,e/2-.02); return m
    return f
def armoire(l,h,e,n,genre="panneau",pg="boule",corniche=True,tir=False):
    def f():
        m=Meuble(); p=.08; pieds4(m,l,e,p,pg,1); b=p+.02
        if genre!="vitre": m.planche(-l/2,p,-e/2,l/2,h-.03,e/2-.022,0,.005)
        else: # derrière les vitres, on voit ce qu'il y a dedans
            caisson(m,-l/2,p,-e/2,l/2,h-.03,e/2-.024,0,.020,1); n_=4; pas=(h-.12-p)/n_
            for k in range(n_):
                y=p+.02+k*pas; k and m.planche(-l/2+.018,y-.016,-e/2+.006,l/2-.018,y,e/2-.05,0,.002)
                if k%2==0: livres(m,-l/2+.04,l*(.08 if k else .30),y,-.02,.24,(3,4,5,6),.16,.95,k+2); [m(tourne([(0,0),(.035,0),(.055,.05),(.045,.10),(.022,.125),(.028,.15),(0,.15)],3+k,20),l*.32,y,0)]
                else: [m(tourne([(0,0),(.030,0),(.042,.03),(.040,.07),(.036,.07),(.036,.03),(0,.008)],3+(j+k)%4,18),x,y,z_) for z_ in(-.06,.06) for j,x in enumerate(np.linspace(-l/2+.10,l/2-.10,5))]
        if corniche: m.planche(-l/2-.035,h-.035,-e/2,l/2+.035,h,e/2+.030,0,.008); m.planche(-l/2-.018,h-.075,-e/2,l/2+.018,h-.035,e/2+.014,0,.008)
        else: m.planche(-l/2-.004,h-.032,-e/2,l/2+.004,h,e/2,1,.004)
        if tir: k=2 if n>1 else 1; [tiroir(m,-l/2+.02+(l-.04)*i/k+.004,b,-l/2+.02+(l-.04)*(i+1)/k-.004,b+.22,e/2-.024,0) for i in range(k)]; b+=.232
        t=h-(.085 if corniche else .04)
        for i in range(n): x0=-l/2+.015+(l-.03)*i/n; porte(m,x0+.003,b,x0+(l-.03)/n-.003,t,e/2-.024,0,genre if not(genre=="miroir" and i!=n//2 and n>1) else "panneau",1 if i%2==0 and n>1 else -1)
        m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.03,-e/2+.03,l/2-.03,e/2-.02); return m
    return f
def buffet(l,h,e,genre,portes_=2,tiroirs=3,vaisselier=False):
    def f():
        m=Meuble(); p=.13; m.planche(-l/2,h-.028,-e/2,l/2,h,e/2,1,.008); m.planche(-l/2+.012,p,-e/2+.008,l/2-.012,h-.028,e/2-.022,0,.005); pieds4(m,l,e,p,"fuseau" if not vaisselier else "boule",1); y=h-.036
        if tiroirs: H=.15; [tiroir(m,-l/2+.022+(l-.044)*i/tiroirs+.005,y-H,-l/2+.022+(l-.044)*(i+1)/tiroirs-.005,y,e/2-.026,0) for i in range(tiroirs)]; y-=H+.008
        for i in range(portes_): x0=-l/2+.022+(l-.044)*i/portes_; porte(m,x0+.004,p+.010,x0+(l-.044)/portes_-.004,y,e/2-.026,0,genre,1 if i%2==0 else -1)
        if vaisselier:
            t=1.86; q=e*.62; z0=-e/2; caisson(m,-l/2+.02,h,z0,l/2-.02,t,z0+q,0,.020,0); m.planche(-l/2-.01,t-.005,z0,l/2+.01,t+.030,z0+q+.03,1,.008)
            for k,y_ in enumerate((h+.33,h+.62)): 
                m.planche(-l/2+.03,y_,z0+.005,l/2-.03,y_+.016,z0+q-.004,0,.003)
                nb=round((l-.2)/.20)
                for i in range(nb): x=-l/2+.10+(l-.2)*(i+.5)/nb; m(tourne([(0,0),(.055,.004),(.085,.018),(.083,.021),(.050,.010),(0,.008)],3+(i+k)%2,24),x,y_+.105,z0+.045,tour(78))
            [m(tourne([(0,0),(.030,0),(.042,.03),(.040,.07),(.036,.07),(.036,.03),(0,.008)],5-(i%3),18),x,h+.001,z0+q*.55) for i,x in enumerate(np.linspace(-l/2+.14,l/2-.14,5))]; m.corps(-l/2+.01,h,z0,l/2-.01,t+.03,z0+q); m.pose(t+.03,-l/2+.04,z0+.03,l/2-.04,z0+q)
            m.corps(-l/2,0,-e/2,l/2,h,e/2); return m
        m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.03,-e/2+.02,l/2-.03,e/2-.02); return m
    return f
def meuble_tele(l,genre):
    def f():
        m=Meuble(); h,e,p=.48,.40,.13; caisson(m,-l/2,p,-e/2,l/2,h,e/2,0,.022,0); pieds4(m,l,e,p,"fuseau",1); w=l/3
        porte(m,-l/2+.024,p+.024,-l/2+w-.003,h-.024,e/2-.024,0,genre,1); porte(m,l/2-w+.003,p+.024,l/2-.024,h-.024,e/2-.024,0,genre,-1); [m.planche(s*(w/2)-.010,p+.02,-e/2+.01,s*(w/2)+.010,h-.02,e/2-.006,0,.002) for s in(-1,1)]; m.planche(-w/2,p+.17,-e/2+.01,w/2,p+.184,e/2-.02,0,.002); livres(m,-w/2+.02,w/2-.10,p+.022,0,.13,(3,4,5),.14,.9,5); m(boite(.30,.055,.22,5,.006),0,p+.214,.02); m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.03,-e/2+.03,l/2-.03,e/2-.02); return m
    return f
def portant():
    m=Meuble(); [m(tube([(s*.50,.03,-.22),(s*.50,.03,.22)],.011,0,8)) for s in(-1,1)]; [m(tube([(s*.50,.03,0),(s*.50,1.55,0)],.012,0,10)) for s in(-1,1)]; m(tube([(-.50,1.55,0),(.50,1.55,0)],.012,0,10)); m.planche(-.49,.10,-.16,.49,.118,.16,1,.004)
    def habit(x,z,l,larg): 
        m(tube(courbe([(x,1.55,-.0),(x+.004,1.51,0),(x,1.485,0)],4),.003,0,5)); q=courbe([(-larg*.5,-l),(-larg*.42,-.35),(-.21,-.12),(-.06,-.0),(.06,0),(.21,-.12),(larg*.42,-.35),(larg*.5,-l)],4)[:,:2]; f=plaque(q,.045,z,.018); f.p[:,2]+=.008*np.sin(f.p[:,0]*42)*np.clip(-f.p[:,1]/.5,0,1); m(f,x,1.49,0,tour(0,78))
    for x,z,l,w in((-.34,2,.78,.34),(-.22,3,.62,.36),(-.10,4,.95,.38),(.04,5,.70,.34),(.17,2,.88,.40),(.30,4,.60,.34)): habit(x,z,l,w)
    [m(boite(.10,.075,.24,3+i%2,.03,3),-.30+i*.13,.155,.0) for i in range(4)]; m.corps(-.50,.09,-.16,.50,.12,.16); m.corps(-.42,.55,-.2,.38,1.55,.2,vide=True); return m
def portemanteau():
    m=Meuble(); m(cylindre(.018,1.66,0,14,.004),0,.05,0); [m(tube(courbe([(math.cos(a)*.24,.012,math.sin(a)*.24),(math.cos(a)*.13,.05,math.sin(a)*.13),(0,.16,0)],5),.012,0,8)) for a in(.4,1.97,3.54,5.11)]; [m(tube(courbe([(0,y,0),(math.cos(a)*.09,y-.02,math.sin(a)*.09),(math.cos(a)*.15,y+.07,math.sin(a)*.15)],5),.009,0,8)) for y,d in((1.62,0),(1.44,.8)) for a in(d,d+1.57,d+3.14,d+4.71)]; m(boule(.026,0,12,8),0,1.73,0)
    def cape(u,v): a=(u-.5)*3.6; r=.05+.11*v**.6*(1+.16*np.sin(a*6)); return .13+np.sin(a)*r,1.50-.72*v,.06+np.cos(a)*r
    m(nappe(cape,34,14,1,True,.6,.7)); m(tourne([(0,.10),(.05,.095),(.075,.03),(.08,0),(.14,-.012),(.135,-.018),(.07,-.008),(0,.0)],2,28),-.12,1.66,.02,tour(0,0,14)); m.corps(-.1,0,-.1,.1,1.7,.1,vide=True); m.corps(-.03,0,-.03,.03,1.7,.03); return m
def coffre(genre):
    def f():
        m=Meuble()
        if genre=="jouets": l,h,e=.80,.42,.42; m.planche(-l/2,.04,-e/2,l/2,h-.03,e/2,0,.012); m.planche(-l/2-.012,h-.03,-e/2-.012,l/2+.012,h,e/2+.012,1,.010); [m(plaque([(math.cos(a)*r,math.sin(a)*r) for a,r in zip(np.linspace(0,2*math.pi,10,endpoint=False)+.314,[.055,.024]*5)],.008,z,.002),x,.22,e/2+.003) for x,z in((-.22,2),(0,3),(.22,4))]; pieds4(m,l,e,.045,"bloc",1)
        elif genre=="osier": l,h,e=.50,.50,.38; m(boite(l,h-.07,e,0,.05,3),0,(h-.07)/2,0); m(boite(l+.02,.06,e+.02,0,.026,3),0,h-.03,0); [m(tube([(x,h-.10,e/2+.004),(x,h-.03,e/2+.016)],.010,1,6)) for x in(-.13,.13)]
        else: l,h,e=.90,.46,.44; m(boite(l,.34,e,0,.012),0,.19,0); m(tourne([(e/2+.005,-l/2-.008),(e/2+.005,l/2+.008)],0,18,True,180),0,.36,0,tour(0,0,90)@tour(0,0),None) if False else m(boite(l+.012,.12,e+.012,0,.055,4),0,.40,0); [m.planche(x-.02,.02,-e/2-.006,x+.02,.44,e/2+.008,1,.004) for x in(-.30,.30)]; m.planche(-.045,.30,e/2,.045,.42,e/2+.016,1,.005)
        m.corps(-l/2,0,-e/2,l/2,h,e/2); m.pose(h,-l/2+.05,-e/2+.04,l/2-.05,e/2-.04); return m
    return f
def murale(genre):
    """Accrochées au mur : z=0 est le mur."""
    def f():
        m=Meuble()
        if genre=="planche": m.planche(-.45,0,0,.45,.026,.22,0,.006); [m(plaque([(0,0),(.16,0),(.02,-.13),(0,-.13)],.022,1,.004),x,0,0,tour(0,-90)) for x in(-.30,.30)]; m.pose(.026,-.43,.02,.43,.20); m.corps(-.45,0,0,.45,.026,.22)
        elif genre=="double": 
            for y in(0,.34): m.planche(-.40,y,0,.40,y+.022,.20,0,.005); m.pose(y+.022,-.38,.02,.38,.18); m.corps(-.40,y,0,.40,y+.022,.20)
            [m(tube([(x,-.03,.19),(x,.58,.19),(x,.62,.0)],.006,1,7)) for x in(-.33,.33)]
        elif genre=="cubes":
            for x,y,s,z in((-.26,.0,.30,0),(.10,.12,.36,1),(-.22,.36,.24,1)): caisson(m,x-s/2,y,0,x+s/2,y+s,.18,z,.018,2); m.pose(y+.018,x-s/2+.03,.02,x+s/2-.03,.16); m.pose(y+s,x-s/2+.02,.02,x+s/2-.02,.16); m.corps(x-s/2,y,0,x+s/2,y+.018,.18); m.corps(x-s/2,y+s-.018,0,x+s/2,y+s,.18)
        elif genre=="nid": 
            r=.21; [(m(tube([(x+math.cos(a)*r/ .866*1.0,y+math.sin(a)*r/.866,.09) for a in np.linspace(math.pi/6,2*math.pi+math.pi/6,6,endpoint=False)],.001,0,3,True)) if False else [m(boite(.245,.018,.18,k%2,.004),x+math.cos(a)*r,y+math.sin(a)*r,.09,tour(0,0,math.degrees(a)+90)) for a in np.linspace(0,2*math.pi,6,endpoint=False)]) for k,(x,y) in enumerate(((0,0),(.43,0),(.215,.372)))]; [m.pose(y-.115,x-.08,.02,x+.08,.16) for x,y in((0,0),(.43,0),(.215,.372))]
        elif genre=="livres": m.planche(-.45,0,0,.45,.024,.20,0,.005); [m.planche(s*.45-(.02 if s>0 else 0),0,0,s*.45+(.02 if s<0 else 0),.26,.20,0,.005) for s in(-1,1)]; livres(m,-.42,.20,.024,.10,.24,(3,4,5,6),.15,.95,7); m.corps(-.45,0,0,.45,.26,.20); m.pose(.024,.24,.02,.42,.18)
        elif genre=="pateres": m.planche(-.40,0,0,.40,.09,.018,0,.006); [(m(tube(courbe([(x,.045,.016),(x,.03,.06),(x,.075,.085)],5),.008,1,8)),m(boule(.013,1,10,8),x,.078,.087)) for x in np.linspace(-.32,.32,5)]
        return m
    return f
L5=["#C8553D","#E2B04A","#3E7F83","#F1EADC"]; L6=["#5E4A70","#C98AA0","#E9D3B4","#7E9A6A"]
def cc(*l): return [list(x)+(L5 if i%2==0 else L6)+["#D8B57A"] for i,x in enumerate(l)]
MO=[["#C98B50","#C98B50","#C9A15B"],["#F1EADC","#C98B50","#C9A15B"],["#8A5A3A","#6E4433","#C9A15B"],["#7FA9A3","#C98B50","#C9A15B"],["#C98AA0","#F1EADC","#C9A15B"],["#3F5C86","#C98B50","#C9A15B"],["#E2B04A","#8A5A3A","#3A3432"]]
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="rangements",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
def liste():
    b=[[B,.25],[B,.2],[M,.8]]+[[0,.1]]*3+[[0,.1],[O,0]]; ob=[[B,.25],[B,.2],[M,.8]]; L=cc(("#C98B50","#C98B50","#C9A15B"),("#F1EADC","#E9DFCE","#C9A15B"),("#8A5A3A","#6E4433","#C9A15B"),("#7FA9A3","#F1EADC","#C9A15B")); F=cc(("#C98B50","#3A3432","#C9A15B"),("#8A5A3A","#C9A15B","#C9A15B"),("#E2C08E","#F1EADC","#C9A15B")); mir=[c+["#C8553D"]*3+["#FFFFFF","#D8B57A"] for c in MO]; zm=ob+[[0,.1]]*3+[[8,1.],[O,0]]; ca=[c+["#C8553D"]*4+["#D8B57A"] for c in MO]
    return [d("bibliotheque","Bibliothèque",210,etagere(.85,1.90,.28,6,g=3),b,L),d("bibliotheque_large","Grande bibliothèque",340,etagere(1.45,1.90,.30,6,g=8),b,L),d("bibliotheque_basse","Bibliothèque basse",130,etagere(1.0,.86,.28,3,g=5),b,L),d("etagere_fer","Étagère d'atelier",180,etagere(.95,1.75,.34,4,"fer",g=6),b,F),d("etagere_echelle","Étagère échelle",110,etagere(.62,1.70,.40,4,"echelle",g=4),b,L),d("etagere_vide","Étagère vide",90,etagere(.80,1.50,.30,4,"planche",False),b,L),
    d("cases_2x2","Meuble à cases carré",90,cases(2,2,g=4),b,L),d("cases_4x2","Meuble à cases",150,cases(4,2,g=6),b,L),d("cases_4x4","Grand meuble à cases",260,cases(4,4,g=9),b,L),d("cases_chat","Cases à chat",140,cases(3,2,.40,.40,False),b,L),
    d("commode","Commode",190,commode(.92,.82,.44,(1,1,2)),ob,MO),d("commode_large","Grande commode",260,commode(1.36,.80,.46,(2,2,2)),ob,MO),d("chiffonnier","Chiffonnier",170,commode(.52,1.22,.40,(1,1,1,1,1)),ob,MO),d("commode_moderne","Commode moderne",220,commode(1.10,.72,.44,(2,2),"fin","barre",False),[[V,.35],[B,.3],[M,.7]],MO),
    d("armoire","Armoire",330,armoire(1.10,1.95,.56,2,tir=True),ob,MO),d("armoire_miroir","Armoire à miroir",420,armoire(1.50,2.0,.56,3,"miroir"),zm,mir),d("armoire_persienne","Armoire à persiennes",350,armoire(1.10,1.90,.54,2,"persienne"),ob,MO),d("armoire_moderne","Penderie moderne",380,armoire(1.40,2.05,.58,3,"lisse","bloc",False),ob,MO),d("bonnetiere","Bonnetière",230,armoire(.62,1.80,.42,1,"panneau",tir=True),ob,MO),
    d("buffet","Buffet",240,buffet(1.40,.78,.42,"panneau",2,3),ob,MO),d("buffet_cannage","Buffet canné",290,buffet(1.50,.74,.42,"cannage",3,0),zm,ca),d("vaisselier","Vaisselier",390,buffet(1.10,.86,.44,"panneau",2,2,True),b,[[c[0],c[1],c[2],"#F1EADC","#8FB0C0","#E9BBB8","#F1EADC","#D8B57A"] for c in MO]),d("vitrine","Vitrine",310,armoire(.80,1.76,.38,2,"vitre"),b,[c+["#C8553D","#E2B04A","#8FB0C0","#F1EADC","#D8B57A"] for c in MO]),
    d("meuble_tele","Meuble télé",160,meuble_tele(1.40,"lisse"),b,L),d("meuble_tele_cannage","Meuble télé canné",200,meuble_tele(1.60,"cannage"),b,L),d("portant","Portant à vêtements",120,portant,[[M,.6],[B,.2]]+[[T,0]]*4,[["#3A3432","#C98B50","#C8553D","#F1EADC","#3F5C86","#E2B04A"],["#C9A15B","#8A5A3A","#C98AA0","#7E9A6A","#F1EADC","#5E4A70"]]),d("portemanteau","Portemanteau",85,portemanteau,[[B,.3],[T,0],[T,0]],[["#8A5A3A","#C8553D","#D8B57A"],["#F1EADC","#3E7F83","#4A3A34"],["#C98B50","#E2B04A","#3F5C86"]]),
    d("coffre_jouets","Coffre à jouets",80,coffre("jouets"),[[V,.25],[B,.25],[0,.2],[0,.2],[0,.2]],[["#F1EADC","#C98B50","#E2B04A","#C8553D","#3E7F83"],["#A9CFC4","#F1EADC","#E2B04A","#C98AA0","#F1EADC"],["#E9BBB8","#C98B50","#F1EADC","#E2B04A","#C4607A"]]),d("malle_osier","Malle en osier",70,coffre("osier"),[[O,0],[V,.4]],[["#D6A868","#6E4433"],["#8A5A3A","#C9A15B"],["#EFE0C4","#B98A4B"]]),d("coffre_ancien","Coffre ancien",150,coffre("ancien"),[[B,.25],[M,.6]],[["#8A5A3A","#C9A15B"],["#C98B50","#3A3432"],["#3E6B62","#C9A15B"]]),
    d("etagere_murale","Étagère murale",35,murale("planche"),ob,MO,"mur",y=1.45),d("etagere_double","Double étagère murale",60,murale("double"),[[B,.25],[M,.6]],[["#C98B50","#C9A15B"],["#8A5A3A","#3A3432"],["#F1EADC","#C9A15B"]],"mur",y=1.30),d("etagere_cubes","Cubes muraux",75,murale("cubes"),[[V,.3],[V,.3],[B,.2]],[["#F1EADC","#C98B50","#E9DFCE"],["#C8553D","#E2B04A","#F1EADC"],["#A9CFC4","#F1EADC","#C98B50"]],"mur",y=1.25),d("etagere_ruche","Étagère en ruche",85,murale("nid"),[[B,.25],[B,.25]],[["#C98B50","#C98B50"],["#E2B04A","#C98B50"],["#F1EADC","#C98AA0"]],"mur",y=1.45),d("etagere_livres","Étagère de livres",65,murale("livres"),b,L,"mur",y=1.45),d("pateres","Patères",30,murale("pateres"),[[B,.25],[M,.8]],[["#C98B50","#C9A15B"],["#F1EADC","#C9A15B"],["#8A5A3A","#3A3432"]],"mur",y=1.55)]
