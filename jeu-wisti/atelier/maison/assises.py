"""Canapés, fauteuils, chaises, tabourets, poufs, bancs."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
def pied(m,x,z,h,genre="bois",zone=1,cx=0,cz=0):
    """Un pied ; cx, cz : vers où il s'écarte."""
    if genre=="bois": m(tube([(x+cx*.10*h/.14,0,z+cz*.10*h/.14),(x,h+.01,z)],[.012,.021],zone,12))
    elif genre=="boule": m(tourne([(0,0),(.022,0),(.034,.02),(.036,.045),(.022,.07),(.028,h),(0,h)],zone,18),x,0,z)
    elif genre=="fin": m(tube([(x,0,z),(x,h+.01,z)],.009,zone,8))
    elif genre=="bloc": m.planche(x-.028,0,z-.028,x+.028,h,z+.028,zone,.006)
    elif genre=="patin": m(tube([(x,.008,z-.30*cz),(x,.008,z+.30*cz)],.009,zone,8))
def lisere(m,x0,x1,y,z,zone=0,r=.006): m(tube([(x0,y,z),(x1,y,z)],r,zone,6))
def places_assises(m,y,x0,x1,z0,z1,n): 
    e=(x1-x0)/n
    for i in range(n): m.place("mou",y,x0+i*e+.02,z0+.02,x0+(i+1)*e-.02,z1-.02)
def doux(n,l,coussins=True):
    """Des bras ronds comme des boudins, de gros coussins, de petits pieds."""
    def f():
        m=Meuble(); e=.90; b=.21; h=.13; L=l
        for x in(-1,1):
            for z in(-1,1): pied(m,x*(L/2-.12),z*(e/2-.11),h,"bois",1,x*.35,z*.35)
        m(boite(L-.10,.17,e-.08,0,.05,3),0,h+.085,0)
        for s in(-1,1): m(coussin(b,.45,e-.04,0,8,.12,0,.008,3+s),s*(L/2-b/2),h+.265,.01)
        m(coussin(L-b*.9,.62,.24,0,10,.10,0,.006,9),0,h+.43,-e/2+.13,tour(-9))
        w=(L-2*b+.02)/n
        for i in range(n):
            x=-L/2+b-.01+w*(i+.5); m(coussin(w-.008,.17,e-.26,0,10,.26,.012,.010,20+i),x,h+.245,.095)
            if coussins: m(coussin(w-.02,.42,.17,0,10,.30,0,.014,30+i),x,h+.51,-e/2+.27,tour(-14))
        m.corps(-L/2,0,-e/2,L/2,.44,e/2,mou=True); m.corps(-L/2,.44,-e/2,L/2,.88,-e/2+.26,mou=True)
        for s in(-1,1): m.corps(s*L/2-(b if s>0 else 0),.44,-e/2,s*L/2+(b if s<0 else 0),.61,e/2,mou=True)
        places_assises(m,.455,-L/2+b,L/2-b,-e/2+.30,e/2,n); m.plus["assise"]=.455; return m
    return f
def nordique(n,l):
    """Un cadre de bois fin, des coussins posés dessus."""
    def f():
        m=Meuble(); e=.80; L=l
        for s in(-1,1):
            x=s*(L/2-.02); m(tube([(x+s*.02,0,e/2-.05),(x,.58,e/2-.09)],[.013,.017],1,10)); m(tube([(x+s*.02,0,-e/2+.02),(x,.36,-e/2+.10),(x,.80,-e/2+.0)],[.013,.018,.013],1,10)); m(plaque([(-e/2+.03,.565),(e/2-.02,.585),(e/2-.02,.610),(e/2-.10,.612),(-e/2+.03,.592)],.05,1,.008),x,0,0,tour(0,-90)); m(tube([(x,.27,e/2-.08),(x,.25,-e/2+.10)],.014,1,8))
        for z in(e/2-.09,-e/2+.12): m.planche(-L/2+.02,.25,z-.016,L/2-.02,.295,z+.016,1,.007)
        for i in range(max(3,round(L/.11))): x=-L/2+.06+(L-.12)*(i+.5)/max(3,round(L/.11)); m(tube([(x,.29,-e/2+.10),(x,.79,-e/2+.015)],.007,1,6))
        m(tube([(-L/2+.02,.80,-e/2),(L/2-.02,.80,-e/2)],.017,1,10)); w=(L-.08)/n
        for i in range(n): x=-L/2+.04+w*(i+.5); m(coussin(w-.01,.13,e-.16,0,10,.20,.010,.008,3+i),x,.36,.02); m(coussin(w-.02,.44,.13,0,10,.24,0,.012,13+i),x,.62,-e/2+.15,tour(-10))
        m.corps(-L/2,.0,-e/2,L/2,.42,e/2,mou=True); m.corps(-L/2,.42,-e/2,L/2,.82,-e/2+.20,mou=True); places_assises(m,.425,-L/2+.04,L/2-.04,-e/2+.23,e/2-.02,n); m.plus["assise"]=.425; return m
    return f
def capitonne(n,l):
    """Dossier et bras roulés à la même hauteur, boutons enfoncés, pieds tournés."""
    def f():
        m=Meuble(); e=.90; L=l; h=.11; H=.72; bt=[]
        for x in(-1,1):
            for z in(-1,1): pied(m,x*(L/2-.11),z*(e/2-.09),h,"boule",1)
        m(boite(L-.14,.19,e-.10,0,.03),0,h+.095,0)
        def creuse(f,x0,x1,y0,y1,pas,ax):      # des boutons en quinconce
            nx=max(2,round((x1-x0)/pas)); ny=3; c=[(x0+(x1-x0)*(i+.5+(.5 if j%2 else 0)-.25)/nx,y0+(y1-y0)*(j+.5)/ny) for j in range(ny) for i in range(nx)]; q=np.array(c); u=f.p[:,ax]; d=np.min((u[:,None]-q[:,0])**2+(f.p[:,1][:,None]-q[:,1])**2,1); return q,.020*np.exp(-d/.0011)+.010*np.exp(-d/.0050)
        d=boite(L-.06,H-.20,.17,0,.05,3,pas=.045); d.p+=(0,h+.10+(H-.20)/2,-e/2+.12); q,k=creuse(d,-L/2+.16,L/2-.16,h+.24,H-.04,.17,0); d.p[:,2]-=np.where(d.p[:,2]>-e/2+.17,k,0); m(d); [m(boule(.011,0,8,6),x,y,-e/2+.198) for x,y in q]
        m(tube([(-L/2+.02,H,-e/2+.10),(L/2-.02,H,-e/2+.10)],.075,0,16))
        for s in(-1,1):
            m(boite(.13,H-.22,e-.10,0,.04,3),s*(L/2-.085),h+.09+(H-.22)/2,.01); m(tube([(s*(L/2-.075),H,-e/2+.06),(s*(L/2-.075),H,e/2-.045)],.078,0,18)); m(tourne([(0,.0),(.05,.004),(.066,-.002),(.070,-.012)],0,20),s*(L/2-.075),H,e/2-.045,tour(90)); m(boule(.012,1,10,8),s*(L/2-.075),H,e/2-.036)
        w=(L-.32)/n
        for i in range(n): m(coussin(w-.008,.15,e-.24,0,10,.18,.008,.006,5+i),-L/2+.16+w*(i+.5),h+.255,.075)
        m.corps(-L/2,0,-e/2,L/2,.43,e/2,mou=True); m.corps(-L/2,.43,-e/2,L/2,H+.07,-e/2+.21,mou=True)
        for s in(-1,1): m.corps(s*L/2-(.16 if s>0 else 0),.43,-e/2,s*L/2+(.16 if s<0 else 0),H+.07,e/2,mou=True)
        places_assises(m,.44,-L/2+.16,L/2-.16,-e/2+.22,e/2-.04,n); m.plus["assise"]=.44; return m
    return f
def moderne(n,l,angle=0):
    """Bas et net ; angle : une grande méridienne d'un côté."""
    def f():
        m=Meuble(); e=.92; L=l; h=.10; b=.16
        for x in(-1,1):
            for z in(-1,1): pied(m,x*(L/2-.10),z*(e/2-.10),h,"fin",1)
        m(boite(L,.18,e,0,.02),0,h+.09,0); s0=-1 if angle<0 else 1
        for s in(-1,1): m(boite(b,.34,e if not(angle and s==s0) else e,0,.03),s*(L/2-b/2),h+.35,0)
        m(boite(L-2*b+.01,.44,.17,0,.03),0,h+.38,-e/2+.085); w=(L-2*b)/n
        for i in range(n):
            x=-L/2+b+w*(i+.5); pr=e-.18
            if angle and i==(n-1 if s0>0 else 0): m(boite(w+b-.02,.18,.74,0,.02),x+s0*b/2,h+.09,e/2+.36); pied(m,x+s0*(w/2+b-.08),e/2+.64,h,"fin",1); pied(m,x-s0*(w/2-.08),e/2+.64,h,"fin",1); m(coussin(w-.006,.16,e-.18+.72,0,14,.16,.008,.006,5+i),x,h+.255,.09+.36); m.corps(x-w/2,0,e/2,x+w/2+(b if s0>0 else 0),.43,e/2+.73,mou=True) if s0>0 else m.corps(x-w/2-b,0,e/2,x+w/2,.43,e/2+.73,mou=True); m.place("mou",.435,x-w/2+.03,-e/2+.24,x+w/2-.03,e/2+.70)
            else: m(coussin(w-.006,.16,pr,0,10,.16,.008,.006,5+i),x,h+.255,.09); m.place("mou",.435,x-w/2+.02,-e/2+.24,x+w/2-.02,e/2-.02)
            m(coussin(w-.02,.40,.15,0,10,.22,0,.010,15+i),x,h+.52,-e/2+.225,tour(-12))
        m.corps(-L/2,0,-e/2,L/2,.43,e/2,mou=True); m.corps(-L/2,.43,-e/2,L/2,.80,-e/2+.22,mou=True)
        for s in(-1,1): m.corps(s*L/2-(b if s>0 else 0),.43,-e/2,s*L/2+(b if s<0 else 0),.62,e/2,mou=True)
        m.plus["assise"]=.435; return m
    return f
def campagne(n,l):
    """Une housse qui tombe jusqu'au sol, un dossier arrondi, deux petits coussins."""
    def f():
        m=Meuble(); e=.88; L=l; b=.19
        def jupe(u,v): t=u*4; k=np.floor(t)%4; q=t-np.floor(t); X=np.select([k==0,k==1,k==2,k==3],[-1+2*q,1+0*q,1-2*q,-1+0*q]); Z=np.select([k==0,k==1,k==2,k==3],[1+0*q,1-2*q,-1+0*q,-1+2*q]); o=1+.010*np.sin(u*2*np.pi*46)*v; return X*(L/2-.012)*o,.30-.29*v,Z*(e/2-.012)*o
        m(nappe(jupe,184,3,0,False,2*(L+e),.3)); m(boite(L-.03,.14,e-.03,0,.04,3),0,.32,0)
        for s in(-1,1): m(coussin(b,.34,e-.06,0,8,.14,0,.006,3+s),s*(L/2-b/2),.47,.0); m(tube([(s*(L/2-b/2),.62,-e/2+.06),(s*(L/2-b/2),.62,e/2-.05)],.092,0,14))
        d=boite(L-.05,.56,.18,0,.06,3,pas=.08); d.p[:,1]+=np.where(d.p[:,1]>0,.07*np.cos(d.p[:,0]/(L/2)*1.5),0); m(d,0,.64,-e/2+.11,tour(-7)); w=(L-2*b+.02)/n
        for i in range(n): x=-L/2+b-.01+w*(i+.5); m(coussin(w-.008,.16,e-.24,0,10,.24,.010,.010,5+i),x,.44,.08)
        for s in((-1,1) if n>1 else (0,)): m(oreiller(.40,.40,.16,1,12,.10,4+s),s*(L/2-b-.18),.66,-e/2+.32,tour(68,s*-14))
        m.corps(-L/2,0,-e/2,L/2,.46,e/2,mou=True); m.corps(-L/2,.46,-e/2,L/2,.92,-e/2+.24,mou=True)
        for s in(-1,1): m.corps(s*L/2-(b if s>0 else 0),.46,-e/2,s*L/2+(b if s<0 else 0),.70,e/2,mou=True)
        places_assises(m,.465,-L/2+b,L/2-b,-e/2+.27,e/2-.03,n); m.plus["assise"]=.465; return m
    return f
def haricot(l):
    """Tout en courbe, sans un seul angle."""
    def f():
        m=Meuble(); R=l*.72; A=l/R/2*.92
        def courbe_(q,z0,k=1.): t=q[:,0]/(l/2)*A; r=R-(q[:,2]-z0)*k; return np.stack([np.sin(t)*r,q[:,1],R-np.cos(t)*r-R*.0],1)
        # le cercle passe devant nous : le canapé s'ouvre vers la pièce
        a=boite(l,.30,.80,0,.11,4,pas=.10); a.p[:,2]*=np.sqrt(np.clip(1-(np.abs(a.p[:,0])/(l/2))**5,.12,1)); a.p=courbe_(a.p,0); m(a,0,.27,-.10)
        d=boite(l*.96,.40,.26,0,.12,4,pas=.10); d.p[:,1]+=-.10*(np.abs(d.p[:,0])/(l/2))**3; d.p[:,2]-=.30; d.p=courbe_(d.p,0); m(d,0,.56,-.10)
        for t in(-.8,0,.8): m(cylindre(.030,.13,1,14,.004),math.sin(t*A)*R,0,R-math.cos(t*A)*R-.10)
        for s in(-1,1): m(boule(.13,2,18,12),s*l*.24,.55,.06)
        zc=R-math.cos(A)*R; m.corps(-l/2*.8,0,-.48,l/2*.8,.42,.32,mou=True); m.corps(-l/2*.8,.42,-.52,l/2*.8,.74,-.20,mou=True); [m.corps(s*l*.46-.18,0,-.20,s*l*.46+.18,.42,.50,mou=True) for s in(-1,1)]; places_assises(m,.425,-l*.38,l*.38,-.16,.28,2); m.plus["assise"]=.425; return m
    return f
def oreilles():
    """Le grand fauteuil à oreilles, au coin du feu."""
    m=Meuble(); L=.80; e=.84
    for x in(-1,1): pied(m,x*.31,.33,.16,"bois",1,x*.2,.2); pied(m,x*.30,-.33,.16,"bois",1,x*.2,-.5)
    m(boite(L-.10,.16,e-.10,0,.04,3),0,.24,0); m(coussin(.56,.16,.62,0,10,.28,.012,.010,3),0,.385,.07); d=boite(.62,.78,.16,0,.06,3,pas=.08); d.p[:,1]+=np.where(d.p[:,1]>0,.05*np.cos(d.p[:,0]*4),0); d.p[:,2]+=.035*(d.p[:,0]/.31)**2; m(d,0,.74,-.29,tour(-9))
    for s in(-1,1):
        o=[(-.42,.30),(.36,.30),(.38,.50),(.34,.575),(.02,.60),(-.10,.72),(-.13,.95),(-.20,1.09),(-.33,1.12),(-.44,1.06)]; q=courbe(o,5,True)[:,:2]; w=plaque([(z,y) for z,y in q],.11,0,.030); w.p[:,2]*=1; m(w,s*(L/2-.055),0,0,tour(0,-90)); m(tube(courbe([(s*(L/2-.055),.42,.37),(s*(L/2-.055),.56,.34),(s*(L/2-.055),.595,.05),(s*(L/2-.055),.70,-.09)],5),.055,0,12))
    m(oreiller(.38,.38,.15,1,12,.1,5),.02,.60,-.10,tour(66,6)); m.corps(-L/2,0,-e/2,L/2,.44,e/2,mou=True); m.corps(-L/2,.44,-e/2,L/2,1.12,-.20,mou=True); [m.corps(s*L/2-(.12 if s>0 else 0),.44,-.2,s*L/2+(.12 if s<0 else 0),.62,.38,mou=True) for s in(-1,1)]; m.place("mou",.455,-.27,-.20,.27,.36); m.plus["assise"]=.455; return m
def coque():
    """Une coque ronde qui enveloppe, sur un pied qui tourne."""
    m=Meuble(); m(cylindre(.24,.02,1,36,.006)); m(cylindre(.026,.24,1,16,.003),0,.02,0)
    def co(u,v): a=(u-.5)*math.radians(300); h=.32+.50*np.clip(np.cos(a*.62),0,1)**1.3; y=.24+v*h; r=(.20+.24*np.sin(np.clip(v*1.9,0,1)*np.pi/2))*(1+.10*v); return np.sin(a)*r*1.02,y,-np.cos(a)*r*.98+.03
    n=nappe(co,44,14,0,False); p=n.p.copy(); c=np.array([0,0,.03]); q=p-c; q[:,1]=0; l=np.linalg.norm(q,axis=1,keepdims=True); ex=p+q/l*.05; ex[:,1]-=.015; k=len(p); bord=[45*0]; i=np.arange(45*15).reshape(45,15); lig=np.concatenate([i[:,14],i[::-1,0][:0]]); T_=[*n.t[:,::-1].tolist(),*(n.t+k).tolist()]
    for a,b in[(i[j,14],i[j+1,14]) for j in range(44)]: T_+=[(a,b,b+k),(a,b+k,a+k)]
    for e_ in(0,44):
        for j in range(14): a,b=i[e_,j],i[e_,j+1]; T_+=[(a,b,b+k),(a,b+k,a+k)] if e_ else [(a,b+k,b),(a,a+k,b+k)]
    f=Forme(np.concatenate([p,ex]),T_,np.concatenate([n.uv,n.uv]),0); m(f); g=Forme(f.p.copy(),np.array(T_)[:,::-1],f.uv,0); m(g); m(cylindre(.24,.05,0,30,.02),0,.225,.03); m(tourne([(0,.10),(.20,.095),(.30,.06),(.32,.0),(.25,-.05),(0,-.055)][::-1],2,32),0,.36,.05)
    m.corps(-.40,.2,-.42,.40,.44,.40,mou=True); m.corps(-.40,.44,-.44,.40,.95,-.22,mou=True); m.corps(-.22,0,-.22,.22,.2,.22,vide=True); m.place("mou",.45,-.26,-.18,.26,.34); m.plus["assise"]=.45; return m
def bascule():
    """Le fauteuil à bascule."""
    m=Meuble()
    for s in(-1,1):
        x=s*.27; m(tube([(x,.52-math.cos(a)*.50,.04+math.sin(a)*.86-.02) for a in np.linspace(-.62,.52,18)],.015,1,8)); m(tube([(x,.055,.26),(x,.60,.30)],.015,1,8)); m(tube([(x,.06,-.24),(x,.40,-.20),(x*.92,1.08,-.40)],[.015,.017,.013],1,8)); m(plaque(courbe([(-.36,.595),(.36,.60),(.40,.615),(.36,.632),(-.36,.625)],3,True)[:,:2],.055,1,.008),x*1.04,0,0,tour(0,-90)); m(tube([(x,.60,-.27),(x,.60,-.30)],.012,1,6))
    m.planche(-.27,.37,-.23,.27,.40,.29,1,.010); [m(tube([(k*.075,.40,-.21),(k*.070,1.03,-.385)],.008,1,6)) for k in range(-2,3)]; d=boite(.58,.12,.028,1,.012,2,pas=.06); d.p[:,2]-=.03*(1-(d.p[:,0]/.29)**2); m(d,0,1.06,-.385,tour(-14)); m(coussin(.50,.08,.48,0,10,.3,.008,.01,4),0,.435,.03); m(coussin(.42,.30,.07,0,8,.3,0,.01,5),0,.66,-.24,tour(-14))
    m.corps(-.30,0,-.30,.30,.45,.32,mou=True); m.corps(-.30,.45,-.44,.30,1.10,-.18,mou=True); m.place("mou",.465,-.24,-.16,.24,.26); m.plus["assise"]=.465; return m
def oeuf_osier():
    """Un œuf d'osier suspendu à son arceau."""
    m=Meuble(); m(tube([(math.cos(a)*.42,.012,math.sin(a)*.42) for a in np.linspace(0,2*math.pi,40,endpoint=False)],.014,1,8,True)); m(tube(courbe([(0,.012,-.42),(0,.6,-.62),(0,1.35,-.56),(0,1.80,-.20),(0,1.76,.0)],8),.018,1,10)); m(tube([(0,1.76,0),(0,1.60,0)],.005,1,6))
    def oe(u,v): a=(u-.5)*2*np.pi*.70; t=.10+v*.90; y=.36+1.24*t; r=.40*np.sin(np.pi*np.clip(t,0,1)**.85)**.62+.02; return np.sin(a)*r*1.0,y,-np.cos(a)*r+.0
    n=nappe(oe,48,24,0,True); m(n); m(tube([tuple(q) for q in np.stack(oe(np.zeros(25),np.linspace(0,1,25)),1)],.016,0,8)); m(tube([tuple(q) for q in np.stack(oe(np.ones(25),np.linspace(0,1,25)),1)],.016,0,8)); m(tourne([(0,.40),(.22,.42),(.33,.52),(.31,.53),(.20,.44),(0,.43)],0,30)); m(coussin(.62,.17,.58,2,10,.42,.02,.012,4),0,.52,.04); m(coussin(.46,.44,.14,2,10,.36,0,.012,6),0,.80,-.21,tour(-12))
    m.corps(-.40,.38,-.40,.40,.58,.34,mou=True); m.corps(-.40,.58,-.42,.40,1.45,-.24,mou=True); m.corps(-.05,0,-.62,.05,1.8,-.5,vide=True); m.place("mou",.60,-.26,-.18,.26,.28); m.plus["assise"]=.60; return m
def meridienne():
    m=Meuble(); L=1.62; e=.70
    for x in(-1,1):
        for z in(-1,1): pied(m,x*(L/2-.10),z*(e/2-.08),.15,"boule",1)
    m(boite(L-.04,.14,e-.04,0,.04,3),0,.22,0); m(coussin(L-.10,.16,e-.03,0,16,.20,.0,.008,3),.03,.355,0); m(tube(courbe([(-L/2+.02,.30,0),(-L/2-.03,.52,0),(-L/2-.02,.70,0),(-L/2+.05,.80,0)],6),.001,0,4)); d=boite(.15,.56,e-.03,0,.06,3,pas=.08); d.p[:,0]-=.10*np.clip((d.p[:,1]+.1)/.38,0,1)**2; m(d,-L/2+.10,.58,0); m(tube([(-L/2-.02,.85,-e/2+.03),(-L/2-.02,.85,e/2-.03)],.055,0,14)); m(tube([(-L/2+.29,.485,-.27),(-L/2+.29,.485,.27)],.085,1,16)); m.corps(-L/2,0,-e/2,L/2,.43,e/2,mou=True); m.corps(-L/2-.08,.43,-e/2,-L/2+.20,.9,e/2,mou=True); m.place("mou",.44,-.40,-.30,.22,.30); m.place("mou",.44,.24,-.30,.78,.30); m.plus["assise"]=.44; return m
def pouf(genre):
    def f():
        m=Meuble()
        if genre=="tricot":
            r,h=.27,.36; f_=tourne([(math.sin(a)**.75*r,h/2-math.cos(a)*h/2) for a in np.linspace(0,math.pi,30)],0,72); a=np.arctan2(f_.p[:,0],f_.p[:,2]); y=f_.p[:,1]/h; k=1+.045*np.sin(a*18+y*16)*np.sin(np.pi*y)**.5+.012*np.sin(y*np.pi*2*11); f_.p[:,0]*=k; f_.p[:,2]*=k; m(f_); y=h
        elif genre=="rond": m(tourne(arrondi([(0,.05),(.29,.05),(.30,.40),(0,.42)],.07,6),0,40)); m(tube([(math.cos(a)*.297,.225,math.sin(a)*.297) for a in np.linspace(0,2*math.pi,40,endpoint=False)],.008,1,6,True)); [m(cylindre(.020,.06,1,12,.003),x*.17,0,z*.17) for x in(-1,1) for z in(-1,1)]; y=.41
        elif genre=="cube": m(boite(.44,.40,.44,0,.05,3,pas=.10),0,.20,0); y=.40
        elif genre=="poire":
            f_=tourne([(math.sin(a)**.7*.42*(1-.42*(1-math.cos(a))/2*1.),.33-math.cos(a)*.34) for a in np.linspace(0,math.pi,34)],0,56); a=np.arctan2(f_.p[:,0],f_.p[:,2]); y=f_.p[:,1]; f_.p[:,1]-=np.exp(-((f_.p[:,0]/.22)**2+((f_.p[:,2]-.14)/.22)**2))*np.clip((y-.25)/.3,0,1)*.17; k=1+.018*np.sin(a*7+y*9); f_.p[:,0]*=k; f_.p[:,2]*=k; m(f_); y=.45
        elif genre=="coussin_sol": m(coussin(.62,.16,.62,0,14,.34,.006,.012,4),0,.085,0); m(coussin(.56,.13,.56,1,14,.34,.006,.012,5),.01,.175,.0,tour(0,9)); y=.235
        elif genre=="coffre": m(boite(.62,.30,.40,0,.02),0,.20,0); m(coussin(.64,.10,.42,1,10,.2,0,.006,6),0,.39,0); [pied(m,x*.26,z*.15,.06,"bloc",2) for x in(-1,1) for z in(-1,1)]; y=.435
        r=dict(tricot=.25,rond=.28,cube=.21,poire=.38,coussin_sol=.30,coffre=.31)[genre]; rz=.20 if genre=="coffre" else r; m.corps(-r,0,-rz,r,y,rz,mou=True); m.place("mou",y,-r*.8,-rz*.86,r*.8,rz*.86); m.plus["assise"]=y; return m
    return f
def chaise(genre):
    def f():
        m=Meuble(); h=.45; l=.42; e=.42
        if genre=="paille":
            for s in(-1,1): m(tube([(s*.18,0,.18),(s*.185,h+.02,.18)],.015,1,10)); m(tube([(s*.17,0,-.19),(s*.17,h,-.18),(s*.165,.90,-.25)],[.014,.016,.013],1,10)); [m(tube([(s*.18,y,.18),(s*.17,y,-.185)],.010,1,8)) for y in(.17,.30)]
            for y in(.20,.32): m(tube([(-.18,y,.18),(.18,y,.18)],.010,1,8)); m(tube([(-.17,y,-.185),(.17,y,-.185)],.010,1,8))
            for y in(.60,.72,.84): d=boite(.33,.062,.016,1,.007,2,pas=.05); d.p[:,2]-=.022*(1-(d.p[:,0]/.165)**2); m(d,0,y,-.205-(y-.45)*.14,tour(-8))
            a=boite(.41,.045,.40,0,.018,3,pas=.05); a.p[:,1]-=.012*np.exp(-((a.p[:,0]/.14)**2+(a.p[:,2]/.14)**2)); m(a,0,h,0)
        elif genre=="barreaux":
            for x in(-1,1): m(tube([(x*.20,0,.20),(x*.14,h-.02,.12)],[.011,.016],1,10)); m(tube([(x*.20,0,-.22),(x*.14,h-.02,-.12)],[.011,.016],1,10)); m(tube([(x*.185,.17,.18),(x*.185,.17,-.18)],.009,1,8))
            m(tube([(-.18,.17,0),(.18,.17,0)],.009,1,8)); s_=boite(.44,.034,.42,1,.014,2,pas=.05); s_.p[:,1]-=.010*np.exp(-((s_.p[:,0]/.13)**2+(s_.p[:,2]/.13)**2))*(s_.p[:,1]>0); m(s_,0,h-.005,0); [m(tube([(k*.058,h,-.17),(k*.072,.86,-.25)],.007,1,7)) for k in range(-3,4)]; m(tube(courbe([(-.235,.84,-.215),(-.20,.875,-.245),(0,.90,-.268),(.20,.875,-.245),(.235,.84,-.215)],6),.017,1,10))
        elif genre=="coque": 
            for x in(-1,1): m(tube([(x*.20,0,.20),(x*.10,h-.05,.10)],[.010,.015],1,10)); m(tube([(x*.20,0,-.21),(x*.10,h-.05,-.10)],[.010,.015],1,10))
            def c(u,v): x=(u-.5)*2; t=v; z=.24-.46*np.clip(t*1.75,0,1)-.10*np.clip(t*1.75-1,0,1); y=h-.03+.05*np.clip(.2-t,0,1)*-1+.44*np.clip((t-.48)/.52,0,1)**1.15+.035*x*x*np.clip(1-abs(t-.45)*1.3,0,1); w=.235*(1-.18*np.clip((t-.7)/.3,0,1)**2)*np.sqrt(np.clip(1-np.clip(np.abs(t*2-1)-.82,0,1)**2*22,.05,1)); return x*w,y+.05*np.abs(x)**2.4*np.clip(1-np.abs(t-.5)*1.6,0,1),z
            a=nappe(c,16,26,0,False); k=len(a.p); nn=a.normales(); s_=1 if nn[len(nn)//4][1]>0 else -1; b=Forme(a.p-nn*s_*.012,a.t[:,::-1],a.uv,0); a.t=a.t if s_>0 else a.t[:,::-1]; b.t=b.t if s_>0 else b.t[:,::-1]; m(a); m(b); i=np.arange(17*27).reshape(17,27); bo=np.concatenate([i[:,0],i[-1,1:],i[-2::-1,-1],i[0,-2:0:-1]]); m(tube(((a.p+b.p)/2)[bo],.0075,0,6,True)); m(coussin(.34,.05,.33,2,8,.3,.004,.008,5),0,h+.015,.045)
        elif genre=="velours":
            for x in(-1,1): m(tube([(x*.19,0,.19),(x*.16,h-.03,.15)],[.008,.012],1,8)); m(tube([(x*.19,0,-.20),(x*.16,h-.03,-.14)],[.008,.012],1,8))
            m(coussin(.47,.12,.45,0,10,.20,.004,.004,4),0,h,0); d=boite(.46,.44,.075,0,.034,3,pas=.05); d.p[:,2]+=.10*(d.p[:,0]/.23)**2; d.p[:,0]*=1-.12*np.clip(d.p[:,1]/.22,0,1); m(d,0,.68,-.21,tour(-9))
        elif genre=="bistrot":
            for x in(-1,1): m(tube([(x*.17,0,.17),(x*.15,h,.13)],[.012,.014],1,10)); m(tube(courbe([(x*.19,0,-.20),(x*.165,h,-.15),(x*.17,.72,-.21),(x*.12,.86,-.25),(0,.90,-.262)],7),.013,1,10)); m(tube(courbe([(x*.155,h+.01,-.16),(x*.10,.66,-.205),(x*.05,.76,-.225),(0,.785,-.23)],6),.009,1,8))
            m(cylindre(.205,.03,1,36,.01),0,h-.02,0); m(cylindre(.165,.012,0,32,.004),0,h+.008,0); m(tube([(math.cos(a)*.15,.22,math.sin(a)*.15) for a in np.linspace(0,2*math.pi,32,endpoint=False)],.008,1,7,True))
        elif genre=="pliante":
            for x in(-1,1): m(tube([(x*.19,0,.20),(x*.19,.86,-.20)],.011,1,8)); m(tube([(x*.165,0,-.20),(x*.165,h,.17)],.011,1,8))
            [m.planche(-.19,h-.008,z-.022,.19,h+.010,z+.022,0,.005) for z in(-.14,-.085,-.03,.025,.08,.135)]; [m(boite(.38,.05,.016,0,.005),0,y,-.185-(y-.8)*.4,tour(-25)) for y in(.70,.79)]; m(tube([(-.19,.86,-.2),(.19,.86,-.2)],.010,1,8))
        y=h+(.03 if genre in("velours","coque") else .02); m.corps(-l/2,.0 if False else h-.08,-e/2,l/2,h+.01,e/2,mou=genre in("velours","coque")); m.corps(-l/2,h,-e/2-.05,l/2,.88,-e/2+.05); [m.corps(x*.18-.02,0,z*.17-.02,x*.18+.02,h-.08,z*.17+.02,vide=True) for x in(-1,1) for z in(-1,1)]; m.place("mou" if genre in("velours","coque","paille") else "dur",y,-.18,-.13,.18,.20); m.plus["assise"]=y; return m
    return f
def tabouret(genre):
    def f():
        m=Meuble()
        if genre=="trois_pieds": h=.44; m(cylindre(.165,.035,1,36,.010),0,h-.035,0); [m(tube([(math.cos(a)*.19,0,math.sin(a)*.19),(math.cos(a)*.10,h-.02,math.sin(a)*.10)],[.012,.017],1,10)) for a in(.5,2.6,4.7)]; r=.165
        elif genre=="haut":
            h=.72; m(cylindre(.165,.035,1,36,.010),0,h-.035,0); m(tourne([(0,.05),(.13,.046),(.155,.02),(.15,0),(0,0)][::-1],0,32),0,h,0); q=[(math.cos(a)*.21,math.sin(a)*.21) for a in(.785,2.356,3.927,5.498)]; [m(tube([(x,0,z),(x*.5,h-.02,z*.5)],[.012,.016],1,10)) for x,z in q]; [m(tube([(q[i][0]*.83,.25,q[i][1]*.83),(q[(i+1)%4][0]*.83,.25,q[(i+1)%4][1]*.83)],.009,1,8)) for i in range(4)]; h+=.05; r=.16
        elif genre=="tournant": h=.50; m(cylindre(.012,.30,1,12,0),0,.17,0); [m(tube([(math.cos(a)*.24,.0,math.sin(a)*.24),(0,.20,0)],[.010,.014],1,8)) for a in(0,1.5708,3.1416,4.7124)]; m(tourne(arrondi([(0,0),(.17,0),(.18,.07),(0,.08)],.03,4),0,36),0,h-.075,0); r=.17
        else: h=.24; m.planche(-.20,h-.03,-.13,.20,h,.13,1,.008); [m(plaque([(-.11,0),(-.05,0),(-.035,.06),(.035,.06),(.05,0),(.11,0),(.095,.212),(-.095,.212)],.022,1,.004),x,0,0,tour(0,90)) for x in(-.15,.15)]; m.planche(-.15,.13,-.012,.15,.19,.012,1,.004); r=.19
        m.corps(-r,h-.06,-r if genre!="marchepied" else -.13,r,h,r if genre!="marchepied" else .13); m.corps(-r,0,-r*.8,r,h-.06,r*.8,vide=True); m.place("dur" if genre in("trois_pieds","marchepied") else "mou",h,-r*.85,-min(r,.15)*.85,r*.85,min(r,.15)*.85); m.plus["assise"]=h
        if genre in("trois_pieds","marchepied"): m.pose(h,-r*.7,-.10,r*.7,.10)
        return m
    return f
def banc(genre):
    def f():
        m=Meuble(); L=1.15; h=.45
        if genre=="bois": m.planche(-L/2,h-.04,-.17,L/2,h,.17,1,.010); [m(plaque([(-.15,0),(-.09,0),(-.06,.10),(.06,.10),(.09,0),(.15,0),(.11,h-.03),(-.11,h-.03)],.035,1,.006),x,0,0,tour(0,90)) for x in(-L/2+.14,L/2-.14)]; m.planche(-L/2+.14,.20,-.016,L/2-.14,.26,.016,1,.005); m.place("dur",h,-.50,-.15,.02,.15); m.place("dur",h,.02,-.15,.50,.15)
        elif genre=="coffre":
            m(boite(L,.36,.40,1,.012),0,.22,0); m.planche(-L/2-.01,.40,-.21,L/2+.01,.43,.21,1,.010); m(coussin(L-.02,.07,.40,0,14,.22,0,.006,4),0,.465,0); [m.planche(x-.25,.09,.195,x+.25,.36,.208,1,.012) for x in(-.28,.28)]; [pied(m,x*(L/2-.05),z*.15,.045,"bloc",1) for x in(-1,1) for z in(-1,1)]; h=.50; m.place("mou",h,-.50,-.17,.02,.17); m.place("mou",h,.02,-.17,.50,.17)
        else: h=.46; m(coussin(L,.12,.42,0,14,.16,0,.004,4),0,.40,0); [m(tube([(x*(L/2-.06),0,z*.17),(x*(L/2-.10),.35,z*.15)],[.008,.012],1,8)) for x in(-1,1) for z in(-1,1)]; m(tube([(-L/2+.09,.345,0),(L/2-.09,.345,0)],.010,1,8)); m.place("mou",h,-.52,-.18,.02,.18); m.place("mou",h,.02,-.18,.52,.18)
        m.corps(-L/2,h-.12 if genre!="coffre" else 0,-.20,L/2,h,.20,mou=genre!="bois"); m.plus["assise"]=h; return m
    return f
def fauteuil_club():
    m=Meuble(); 
    def t(p,z=0): m(tourne(p,z,48))
    a=boite(.86,.46,.82,0,.16,5,pas=.06); q=a.p; q[:,1]+=np.where(q[:,1]>0,.0,0); m(a,0,.36,0); m(coussin(.48,.17,.60,0,10,.24,.012,.010,5),0,.50,.13)
    d=boite(.84,.34,.26,0,.12,4,pas=.07); d.p[:,2]+=.10*(d.p[:,0]/.42)**2; m(d,0,.68,-.27,tour(-6)); [m(tube(courbe([(s*.335,.60,-.26),(s*.345,.615,0),(s*.335,.585,.28),(s*.33,.50,.36)],6),[.09]*13+[.09]*6 if False else .088,0,14)) for s in(-1,1)]; [m(cylindre(.030,.13,1,14,.004),x*.30,0,z*.28) for x in(-1,1) for z in(-1,1)]
    m.corps(-.43,0,-.41,.43,.50,.41,mou=True); m.corps(-.43,.5,-.42,.43,.86,-.14,mou=True); [m.corps(s*.43-(.17 if s>0 else 0),.5,-.2,s*.43+(.17 if s<0 else 0),.69,.38,mou=True) for s in(-1,1)]; m.place("mou",.59,-.23,-.13,.23,.40); m.plus["assise"]=.59; return m
def hamac():
    m=Meuble(); [m(tube(courbe([(s*1.05,.02,0),(s*1.02,.06,0),(s*.92,.5,0),(s*.90,1.02,0),(s*.98,1.14,0)],6),.024,1,10)) for s in(-1,1)]; [m(tube(courbe([(s*1.05,.024,-.42),(s*1.10,.024,0),(s*1.05,.024,.42)],6),.022,1,10)) for s in(-1,1)]; m(tube([(-1.05,.024,0),(1.05,.024,0)],.022,1,10))
    def h(u,v): x=(u-.5)*1.56; c=1-(x/.78)**2; w=.10+.32*np.clip(c,0,1)**.55; return x,.98-.50*c+.10*np.abs((v-.5)*2)**2*c+.01*np.sin(v*40)*(1-c),(v-.5)*2*w
    m(nappe(h,36,16,0,True,1.6,.8)); [[m(tube([(s*.78,.98+.0,(v-.5)*.2),(s*.965,1.12,0)],.003,1,4)) for v in np.linspace(0,1,7)] for s in(-1,1)]; m(oreiller(.36,.26,.10,2,10,.1,3),-.42,.70,0,tour(0,90,0)@tour(0,0,0) if False else tour(0,0,-32)); m.corps(-.6,.44,-.36,.6,.56,.36,mou=True,vide=True); m.corps(-1.1,0,-.42,-.86,.1,.42); m.corps(.86,0,-.42,1.1,.1,.42); m.corps(-.98,.1,-.04,-.88,1.1,.04,vide=True); m.corps(.88,.1,-.04,.98,1.1,.04,vide=True); m.place("mou",.50,-.30,-.24,.30,.24); m.plus["assise"]=.50; return m
CA=[["#3E8A8C","#8A5A3A"],["#D9775A","#6E4433"],["#E3C9A0","#8A5A3A"],["#7E9A6A","#6E4433"],["#C98AA0","#8A5A3A"],["#3F5C86","#C9A15B"],["#8E8A88","#4A3A34"],["#E2B04A","#6E4433"],["#6A5284","#C9A15B"],["#F1EADC","#B98A4B"]]
CK=[["#6E3F2A","#4A2A1E"],["#2F6B54","#4A2A1E"],["#A2503C","#4A2A1E"],["#2F3F66","#6E4433"],["#C9A98A","#6E4433"],["#C4607A","#6E4433"],["#3A3432","#C9A15B"]]
CC=[["#F1EADC","#C8826B"],["#CFDCD2","#7E9A6A"],["#D9C3E0","#8A6AA0"],["#E9D3B4","#3E8A8C"],["#B9CBDD","#E2B04A"],["#F0C9BE","#A2503C"]]
CB=[["#C8553D","#C98B50"],["#3E8A8C","#C98B50"],["#E2B04A","#8A5A3A"],["#7E9A6A","#C98B50"],["#F1EADC","#6E4433"],["#3F5C86","#DDB37A"],["#8E8A88","#4A3A34"]]
CH_=[["#D8B57A","#A9713F"],["#D8B57A","#6E4433"],["#D8B57A","#F1EADC"],["#D8B57A","#7FA9A3"],["#D8B57A","#C8553D"]]
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="assises",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
def liste():
    t=[[T,0],[B,.25]]; v=[[7,.05],[B,.4]]; r=[]
    for n,l,nom,p in((3,2.06,"Grand canapé",420),(2,1.56,"Canapé",320),(1,.98,"Fauteuil",190)):
        k={3:"3",2:"2",1:"1"}[n]; f="" if n==1 else ""
        r+=[d("doux_"+k,nom+" tout doux",p,doux(n,l),v,CA),d("nordique_"+k,nom+" nordique",p-40,nordique(n,l-.12 if n>1 else .76),[[T,0],[B,.25]],CB),d("capitonne_"+k,nom+" capitonné",p+140,capitonne(n,l+.02),[[V,.45],[V,.5]],CK),d("moderne_"+k,nom+" moderne",p+40,moderne(n,l),[[T,0],[M,.6]],[["#B9B4AC","#3A3432"],["#4C5A66","#C9A15B"],["#D9775A","#3A3432"],["#E3C9A0","#C9A15B"],["#2F6B66","#C9A15B"],["#C98AA0","#C9A15B"]]),d("campagne_"+k,nom+" de campagne",p-20,campagne(n,l),[[T,0],[T,0,0,2,0]],CC)]
    r+=[d("angle_droit","Canapé d'angle à droite",620,moderne(3,2.5,1),[[T,0],[M,.6]],r[3]["couleurs"]),d("angle_gauche","Canapé d'angle à gauche",620,moderne(3,2.5,-1),[[T,0],[M,.6]],r[3]["couleurs"]),d("haricot","Canapé haricot",560,haricot(2.0),[[7,.05],[B,.3],[7,.05]],[["#F1EADC","#8A5A3A","#C8826B"],["#C98AA0","#8A5A3A","#F1EADC"],["#7E9A6A","#6E4433","#E2B04A"],["#D9775A","#6E4433","#F1EADC"]]),
    d("bergere","Fauteuil à oreilles",260,oreilles,[[T,0],[B,.4]],[["#2F6B66","#C8826B"],["#C8826B","#F1EADC"],["#8C9160","#E2B04A"],["#6A5284","#D9C3E0"],["#B9CBDD","#3F5C86"]]),d("club","Fauteuil club",280,fauteuil_club,[[V,.4],[B,.4]],CK),d("coque","Fauteuil coque",230,coque,[[7,.05],[M,.8],[7,.05]],[["#E2B04A","#C9A15B","#F1EADC"],["#C98AA0","#C9A15B","#C98AA0"],["#3E8A8C","#C9A15B","#3E8A8C"],["#F1EADC","#3A3432","#F1EADC"]]),
    d("bascule","Fauteuil à bascule",170,bascule,[[T,0,0,2,1],[B,.3]],[["#E9D3B4","#A9713F"],["#C8553D","#6E4433"],["#7FA9A3","#F1EADC"],["#C4607A","#DDB37A"]]),d("oeuf","Œuf suspendu",340,oeuf_osier,[[O,0],[M,.4],[T,0]],[["#D6A868","#4A3A34","#F1EADC"],["#EFE0C4","#C9A15B","#C8826B"],["#8A5A3A","#3A3432","#7E9A6A"]]),d("meridienne","Méridienne",290,meridienne,[[7,.05],[V,.5]],[["#C4607A","#C9A15B"],["#2F6B54","#C9A15B"],["#E3C9A0","#6E4433"],["#3F5C86","#C9A15B"]]),d("hamac","Hamac",250,hamac,[[T,0,0,1,1],[B,.2],[T,0]],[["#F1EADC","#C98B50","#C8553D"],["#E2B04A","#8A5A3A","#F1EADC"],["#7FA9A3","#C98B50","#F1EADC"]]),
    d("pouf_tricot","Pouf en tricot",70,pouf("tricot"),[[7,0]],[["#E2B04A"],["#C98AA0"],["#8E8A88"],["#3E8A8C"],["#F1EADC"],["#C8553D"]]),d("pouf_rond","Pouf rond",80,pouf("rond"),[[7,.05],[M,.8]],[["#2F6B66","#C9A15B"],["#C98AA0","#C9A15B"],["#D9775A","#C9A15B"],["#F1EADC","#C9A15B"]]),d("pouf_cube","Pouf cube",60,pouf("cube"),[[T,0,0,2,1],[T,0]],[["#D9775A","#F1EADC"],["#3F5C86","#F1EADC"],["#7E9A6A","#F1EADC"],["#C4607A","#F0C9BE"]]),d("pouf_poire","Gros pouf poire",120,pouf("poire"),[[T,0]],[["#7E9A6A"],["#D9775A"],["#3F5C86"],["#E2B04A"],["#8E8A88"]]),d("coussins_sol","Coussins de sol",45,pouf("coussin_sol"),[[T,0,0,1,1],[T,0]],[["#E2B04A","#F1EADC"],["#C98AA0","#F1EADC"],["#3E8A8C","#E9D3B4"],["#A2503C","#E2B04A"]]),d("pouf_coffre","Pouf coffre",95,pouf("coffre"),[[T,0],[T,0],[B,.3]],[["#B9B4AC","#8E8A88","#4A3A34"],["#E9D3B4","#C8826B","#8A5A3A"],["#3E8A8C","#2F6B66","#6E4433"]])]
    for i,n,p,z,c in(("paille","Chaise en paille",55,[[O,0],[B,.25]],CH_),("barreaux","Chaise à barreaux",60,[[B,.25],[B,.25]],[[a,a] for a in("#C98B50","#6E4433","#F1EADC","#7FA9A3","#C8553D","#E2B04A","#3A3432")]),("coque","Chaise coque",70,[[V,.35],[B,.3],[T,0]],[["#F1EADC","#C98B50","#C8826B"],["#7FA9A3","#C98B50","#F1EADC"],["#E2B04A","#8A5A3A","#F1EADC"],["#C98AA0","#C98B50","#F1EADC"],["#3A3432","#8A5A3A","#E2B04A"]]),("velours","Chaise en velours",90,[[7,.05],[M,.8]],[["#2F6B66","#C9A15B"],["#C98AA0","#C9A15B"],["#E2B04A","#3A3432"],["#6A5284","#C9A15B"]]),("bistrot","Chaise de bistrot",65,[[O,0],[B,.35]],CH_),("pliante","Chaise pliante",35,[[B,.2],[B,.2]],[["#C98B50","#C98B50"],["#7FA9A3","#7FA9A3"],["#E2B04A","#4A3A34"],["#C8553D","#F1EADC"]])): r.append(d("chaise_"+i,n,p,chaise(i),z,c))
    bo=[["#F1EADC","#C98B50"],["#C8553D","#6E4433"],["#7FA9A3","#F1EADC"],["#E2B04A","#4A3A34"]]
    r+=[d("tabouret","Tabouret à trois pieds",30,tabouret("trois_pieds"),[[B,.25],[B,.25]],[[a,a] for a in("#C98B50","#6E4433","#F1EADC","#C8553D")]),d("tabouret_haut","Tabouret haut",55,tabouret("haut"),[[V,.3],[B,.25]],bo),d("tabouret_piano","Tabouret tournant",65,tabouret("tournant"),[[V,.35],[M,.6]],[["#3A3432","#C9A15B"],["#A2503C","#3A3432"],["#2F6B54","#C9A15B"]]),d("marchepied","Petit marchepied",25,tabouret("marchepied"),[[B,.25],[B,.25]],[[a,a] for a in("#C98B50","#7FA9A3","#F1EADC","#C98AA0")]),d("banc","Banc de bois",75,banc("bois"),[[B,.25],[B,.25]],[[a,a] for a in("#C98B50","#6E4433","#F1EADC","#7E9A6A")]),d("banc_coffre","Banc coffre",130,banc("coffre"),[[T,0],[B,.25]],[["#C8826B","#F1EADC"],["#3E8A8C","#C98B50"],["#E2B04A","#6E4433"],["#B9CBDD","#F1EADC"]]),d("banc_velours","Bout de lit en velours",110,banc("velours"),[[7,.05],[M,.8]],[["#C98AA0","#C9A15B"],["#2F6B66","#C9A15B"],["#E3C9A0","#3A3432"]])]
    return r
