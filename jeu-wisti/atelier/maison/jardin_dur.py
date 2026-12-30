"""Tout ce qu'on installe au jardin : mobilier, eau, lumières, cabanes, jeux des chats, et les clôtures. Matière 9 : de l'eau."""
from formes import *
from chats import corde,plateau,pompon
P_,B,T,M,O,S,V,K,I,E=0,1,2,3,4,5,6,7,8,9
GROS,PETIT,FLEURI,FRUIT=0,1,2,3
def r_(g): return np.random.default_rng(g)
def rond(r,n=32): return [(math.cos(t)*r,math.sin(t)*r) for t in np.linspace(0,2*math.pi,n,endpoint=False)]
def lattes(m,x0,x1,y,z0,z1,n,ep=.022,zone=0,j=.012,sens="x"):
    """n lattes côte à côte entre z0 et z1 (ou x0 et x1)."""
    for i in range(n):
        if sens=="x": a=z0+(z1-z0)*i/n; m.planche(x0,y-ep,a+j/2,x1,y,a+(z1-z0)/n-j/2,zone,.005)
        else: a=x0+(x1-x0)*i/n; m.planche(a+j/2,y-ep,z0,a+(x1-x0)/n-j/2,y,z1,zone,.005)
def pieds4(m,x,z,h,e=.045,zone=0): [m.planche(a*x-e/2,0,b*z-e/2,a*x+e/2,h,b*z+e/2,zone,.006) for a in(-1,1) for b in(-1,1)]
def eau(m,r,y,zone=3,x=0,z=0): m(tourne([(r,y),(r*.5,y),(0,y)],zone,36),x,0,z)
def boit(m): m.plus["boire"]=True
# ---------------------------------------------------------------- s'asseoir, manger dehors
def banc(genre):
    def f():
        m=Meuble()
        if genre=="bois":
            lattes(m,-.68,.68,.44,-.19,.20,4,.028); 
            for i in range(3): m(boite(1.36,.085,.024,0,.006,2),0,.58+i*.115,-.235-.018*i,tour(-9))
            for s in(-1,1): m.planche(s*.60-.03,0,.12,s*.60+.03,.44,.18,0,.008); m(tube([(s*.60,0,-.20),(s*.60,.44,-.20),(s*.60,.90,-.29)],.026,0,8)); m.planche(s*.60-.035,.62,-.24,s*.60+.035,.65,.20,0,.010); m.planche(s*.60-.022,.42,.12,s*.60+.022,.62,.165,0,.006)
        elif genre=="fer":
            lattes(m,-.60,.60,.43,-.17,.19,5,.024); [m(boite(1.20,.055,.020,0,.006,2),0,.56+i*.085,-.215-.015*i,tour(-9)) for i in range(4)]
            for s in(-1,1): q=courbe([(.21,.0),(.17,.20),(.19,.42),(.24,.60),(.10,.66),(-.10,.62)],6); m(tube([(s*.58,y,z) for z,y in q],.014,1,8)); q=courbe([(-.24,0),(-.17,.25),(-.19,.45),(-.27,.86)],6); m(tube([(s*.58,y,z) for z,y in q],.014,1,8)); m(tube([(s*.58,.42,-.19),(s*.58,.42,.19)],.012,1,8)); q=courbe([(.02,.05),(.10,.14),(.02,.24),(-.06,.14)],6,True); m(tube([(s*.58,y+.06,z) for z,y in q],.007,1,6,True))
        elif genre=="pierre": m(boite(1.30,.09,.42,1,.020,3),0,.435,0); [m(boite(.17,.40,.34,1,.024,3),x,.20,0) for x in(-.44,.44)]; [m(boite(.21,.05,.38,1,.016,2),x,.025,0) for x in(-.44,.44)]
        elif genre=="rondin": f_=tube([(-.65,.38,0),(0,.375,.01),(.65,.38,0)],[.15,.145,.15],0,18); f_.p[:,1]=np.minimum(f_.p[:,1],.43); m(f_); [m(cylindre(.11,.27,0,16,.01),x,0,0) for x in(-.42,.42)]
        y={"bois":.44,"fer":.43,"pierre":.48,"rondin":.43}[genre]; l={"bois":.68,"fer":.60,"pierre":.65,"rondin":.65}[genre]; p=.20 if genre!="rondin" else .13; m.corps(-l,y-.05,-p,l,y,p); [m.corps(s*l*.72-.05,0,-p,s*l*.72+.05,y-.05,p) for s in(-1,1)]; m.place("dur",y,-l+.08,-p+.04,l-.08,p-.03); m.pose(y,-l+.05,-p+.05,l-.05,p-.05)
        if genre in("bois","fer"): m.corps(-l,y,-.32,l,.88,-.20)
        return m
    return f
def chaise(genre):
    def f():
        m=Meuble()
        if genre=="bistrot":
            m(cylindre(.19,.018,0,30,.006),0,.445,.01); [m(tube(courbe([(s*.17,0,.17),(s*.14,.22,.12),(s*.15,.44,.13)],5),.010,1,7)) for s in(-1,1)]; [m(tube(courbe([(s*.18,0,-.19),(s*.15,.44,-.15),(s*.17,.78,-.22)],5),.010,1,7)) for s in(-1,1)]; m(tube(courbe([(-.17,.78,-.22),(0,.92,-.25),(.17,.78,-.22)],7),.010,1,7)); q=courbe([(0,.50),(.10,.62),(.05,.76),(0,.70),(-.05,.76),(-.10,.62)],5,True); m(tube([(x,y,-.17-.06*(y-.5)/.3) for x,y in q],.007,1,6,True)); m.corps(-.17,.02,-.17,.17,.46,.18); m.corps(-.17,.46,-.24,.17,.88,-.16); m.place("dur",.463,-.13,-.12,.13,.15)
        elif genre=="pliante":
            lattes(m,-.20,.20,.45,-.17,.19,5,.018); [m(tube([(s*.19,0,.20),(s*.17,.88,-.24)],.012,1,8)) for s in(-1,1)]; [m(tube([(s*.165,0,-.22),(s*.165,.44,.16)],.012,1,8)) for s in(-1,1)]; [m(boite(.36,.05,.016,0,.005,2),0,.66+.085*i,-.145-.042*i,tour(-26)) for i in range(3)]; m.corps(-.20,.02,-.18,.20,.45,.19); m.corps(-.19,.45,-.25,.19,.88,-.10); m.place("dur",.45,-.15,-.10,.15,.16)
        elif genre=="lattes":      # le grand fauteuil incliné aux larges accoudoirs
            for i in range(6): m(boite(.092,.80,.020,0,.006,2),(i-2.5)*.098,.60+.02*(2.5-abs(i-2.5)),-.27,tour(-22))
            for i in range(5): m(boite(.56,.020,.086,0,.006,2),0,.35-.022*i,-.16+.10*i,tour(-12*0+12))
            for s in(-1,1): m(boite(.13,.022,.72,0,.008,2),s*.355,.56,.0); m.planche(s*.355-.045,0,.27,s*.355+.045,.55,.30,0,.006); m(tube([(s*.30,.0,-.52),(s*.30,.20,-.15),(s*.30,.30,.28)],.022,0,6,plat=.5)); m.planche(s*.33-.02,.10,-.36,s*.33+.02,.55,-.32,0,.006)
            m.corps(-.40,0,-.42,.40,.36,.30); m.corps(-.30,.36,-.50,.30,.95,-.22); m.place("dur",.36,-.24,-.12,.24,.26)
        return m
    return f
def osier(places):
    """Fauteuil, canapé et pouf d'osier, avec leurs gros coussins."""
    def f():
        m=Meuble(); l=.42 if places==0 else .74 if places==1 else 1.46
        if places==0: m(boite(.56,.26,.56,2,.05,3,pas=.08),0,.15,0); m(coussin(.54,.12,.54,1,12),0,.33,0); m.corps(-.27,0,-.27,.27,.385,.27,mou=True); m.place("mou",.385,-.20,-.20,.20,.20); return m
        m(boite(l,.24,.66,2,.05,3,pas=.10),0,.16,.02); m(boite(l,.52,.14,2,.06,4,pas=.10),0,.48,-.30,tour(-8)); [m(boite(.13,.40,.66,2,.055,4,pas=.10),s*(l/2-.02),.38,.02) for s in(-1,1)]; w=(l-.16)/places; [(m(coussin(w-.01,.14,.54,1,12),(i-(places-1)/2)*w,.34,.05),m(coussin(w-.03,.15,.38,1,12),(i-(places-1)/2)*w,.58,-.17,tour(74))) for i in range(places)]
        if places>1: m(oreiller(.34,.34,.12,3),-.46,.55,-.02,tour(66,14)); 
        [m(cylindre(.022,.05,0,10,.004),a*(l/2-.05),0,b*.26) for a in(-1,1) for b in(-1,1)]; m.corps(-l/2,0,-.36,l/2,.40,.35,mou=True); m.corps(-l/2,.40,-.38,l/2,.74,-.24); [m.corps(s*(l/2-.02)-.065,.40,-.30,s*(l/2-.02)+.065,.58,.35) for s in(-1,1)]; m.place("mou",.405,-l/2+.12,-.16,l/2-.12,.30); return m
    return f
def transat():
    m=Meuble()
    for s in(-1,1): m.planche(s*.31-.018,.22,-.86,s*.31+.018,.26,.86,0,.008); [m.planche(s*.31-.02,0,z-.022,s*.31+.02,.23,z+.022,0,.006) for z in(-.62,.62)]
    lattes(m,-.30,.30,.262,-.10,.84,8,.016); m(boite(.58,.09,.92,1,.035,3,pas=.09),0,.315,.38); m(boite(.58,.09,.78,1,.035,3,pas=.09),0,.50,-.40,tour(34)); [m(tube([(s*.27,.26,-.10),(s*.27,.68,-.72)],.012,0,6)) for s in(-1,1)]; m(oreiller(.42,.22,.09,2),0,.70,-.60,tour(34)); m.corps(-.31,.20,-.08,.31,.36,.85,mou=True); m.corps(-.31,.20,-.76,.31,.60,-.12,mou=True); m.place("mou",.36,-.24,.0,.24,.78); return m
def hamac():
    m=Meuble()
    for s in(-1,1): m(tube(courbe([(s*.62,.05,0),(s*.98,.42,0),(s*1.16,1.06,0)],7),.032,0,10)); m(tube([(s*.70,.03,-.42),(s*.70,.03,.42)],.026,0,8)); [m(tube([(s*1.13,1.0,0),(s*.80,.60,z)],.0035,2,4)) for z in np.linspace(-.24,.24,7)]
    m(tube([(-.75,.045,0),(.75,.045,0)],.030,0,10)); m(nappe(lambda u,v:((u-.5)*1.62,.60-.24*np.cos((u-.5)*np.pi)**.8+.10*np.abs(v*2-1)**2.2,(v-.5)*.62*(1-.18*np.abs(u*2-1)**3)),22,10,1,True,1.62,.62)); m(oreiller(.40,.30,.12,3),-.50,.52,0,tour(0,90,0)); m.corps(-.62,.32,-.26,.62,.395,.26,mou=True); m.corps(-.78,0,-.10,.78,.07,.10); [m.corps(s*.70-.05,0,-.42,s*.70+.05,.06,.42) for s in(-1,1)]; m.place("mou",.395,-.40,-.16,.40,.16); return m
def balancelle():
    m=Meuble()
    for s in(-1,1): [m(tube([(s*.98,0,z*.55),(s*.90,1.72,z*.05)],.024,0,8)) for z in(-1,1)]; m(tube([(s*.96,.30,-.45),(s*.96,.30,.45)],.018,0,8)); [m(tube([(s*.70,1.70,0),(s*.72,.50,z)],.004,2,4)) for z in(-.24,.26)]
    m(tube([(-.96,1.72,0),(.96,1.72,0)],.028,0,10)); m(nappe(lambda u,v:((u-.5)*2.05,1.90-.30*np.abs(v-.5)-.12*(v*2-1)**4,(v-.5)*1.10),14,10,1,True,2.05,1.1)); m.planche(-.74,.42,-.24,.74,.46,.28,0,.012); m(coussin(1.42,.13,.50,1,14),0,.51,.02); m(boite(1.44,.46,.05,0,.014,2),0,.70,-.28,tour(-12)); m(coussin(1.36,.12,.40,1,14),0,.74,-.20,tour(76)); [m(oreiller(.34,.34,.12,3),s*.48,.72,-.08,tour(66,-14*s)) for s in(-1,1)]; m.corps(-.74,.40,-.26,.74,.575,.28,mou=True); m.corps(-.74,.575,-.36,.74,.94,-.18); [m.corps(s*.96-.05,0,-.52,s*.96+.05,1.2,.52) for s in(-1,1)]; m.place("mou",.575,-.60,-.12,.60,.22); return m
def table(genre):
    def f():
        m=Meuble()
        if genre=="bistrot": m(cylindre(.32,.022,0,40,.008),0,.70,0); m(tube([(0,.05,0),(0,.70,0)],.020,1,10)); [m(tube(courbe([(0,.16,0),(math.cos(a)*.16,.10,math.sin(a)*.16),(math.cos(a)*.27,.0,math.sin(a)*.27)],5),.013,1,7)) for a in(.5,2.6,4.7)]; m.corps(-.30,.69,-.30,.30,.722,.30); m.corps(-.05,0,-.05,.05,.69,.05); m.place("dur",.722,-.20,-.20,.20,.20); m.pose(.722,-.20,-.20,.20,.20)
        elif genre=="bois": lattes(m,-.75,.75,.73,-.42,.42,6,.026); m.planche(-.70,.65,-.38,.70,.70,-.34,0,.005); m.planche(-.70,.65,.34,.70,.70,.38,0,.005); pieds4(m,.66,.34,.70,.065); m.corps(-.75,.68,-.42,.75,.73,.42); [m.corps(a*.66-.035,0,b*.34-.035,a*.66+.035,.68,b*.34+.035) for a in(-1,1) for b in(-1,1)]; m.place("dur",.73,-.65,-.32,.65,.32); m.pose(.73,-.70,-.37,.70,.37)
        elif genre=="basse": m(boite(.80,.24,.50,2,.04,3,pas=.10),0,.17,0); m(boite(.84,.022,.54,0,.010,2),0,.30,0); m.corps(-.42,0,-.27,.42,.311,.27); m.place("dur",.311,-.32,-.18,.32,.18); m.pose(.311,-.37,-.22,.37,.22)
        elif genre=="piquenique":
            lattes(m,-.80,.80,.72,-.34,.34,5,.030); [lattes(m,-.80,.80,.42,s*.62-.12,s*.62+.12,2,.028) for s in(-1,1)]
            for x in(-.56,.56): [m(boite(.045,.84,.085,0,.006,2),x,.36,s*.33,tour(-s*27)) for s in(-1,1)]; m.planche(x-.02,.34,-.70,x+.02,.40,.70,0,.006); m.planche(x-.02,.64,-.33,x+.02,.69,.33,0,.006)
            m.corps(-.80,.67,-.34,.80,.72,.34); [m.corps(-.80,.38,s*.62-.12,.80,.42,s*.62+.12) for s in(-1,1)]; [m.corps(x-.05,0,-.50,x+.05,.66,.50) for x in(-.56,.56)]; [m.place("dur",.42,-.70,s*.62-.10,.70,s*.62+.10) for s in(-1,1)]; m.place("dur",.72,-.70,-.24,.70,.24); m.pose(.72,-.74,-.28,.74,.28)
        elif genre=="mosaique":
            m(cylindre(.42,.030,1,40,.008),0,.44,0); m(tourne([(.40,.4705),(.30,.4710)],0,40)); m(tourne([(.30,.4712),(.16,.4716)],2,40)); m(tourne([(.16,.4718),(0,.472)],3,30)); [m(tube(courbe([(math.cos(a)*.30,.44,math.sin(a)*.30),(math.cos(a)*.20,.22,math.sin(a)*.20),(math.cos(a)*.32,0,math.sin(a)*.32)],6),.012,4,7)) for a in(.4,1.97,3.54,5.11)]; m.corps(-.38,.43,-.38,.38,.472,.38); [m.corps(math.cos(a)*.28-.02,0,math.sin(a)*.28-.02,math.cos(a)*.28+.02,.43,math.sin(a)*.28+.02) for a in(.4,1.97,3.54,5.11)]; m.place("dur",.472,-.26,-.26,.26,.26); m.pose(.472,-.26,-.26,.26,.26)
        return m
    return f
def parasol(genre):
    def f():
        m=Meuble(); m(tourne([(0,0),(.24,0),(.25,.02),(.24,.05),(.05,.07),(.03,.12),(0,.12)],2,30)); R,H=(1.15,2.15) if genre=="grand" else (.95,1.95); m(cylindre(.022,H+.12,0,12,.006)); n=8 if genre=="grand" else 10
        def toile(u,v): a=u*2*np.pi; k=np.abs(np.sin(a*n/2)); r=v*R*(1-.045*k); return r*np.cos(a),H+.30-.34*v**1.35-.05*v*k-(v>.999)*.07,r*np.sin(a)
        m(nappe(toile,n*6,7,1,True,4.,1.)); m(nappe(lambda u,v:(R*(1-.045*np.abs(np.sin(u*np.pi*n)))*np.cos(u*2*np.pi),H-.04-.05*np.abs(np.sin(u*np.pi*n))-v*.10*(1-.45*np.abs(np.sin(u*np.pi*n*2))),R*(1-.045*np.abs(np.sin(u*np.pi*n)))*np.sin(u*2*np.pi)),n*8,1,3,True,4.,.1)); [m(tube([(0,H+.28,0),(math.cos(a)*R*.95,H-.04,math.sin(a)*R*.95)],.007,0,5)) for a in np.arange(n)*2*math.pi/n]; m(boule(.035,0,14,10),0,H+.33,0); m.corps(-.22,0,-.22,.22,.08,.22); m.corps(-.03,.08,-.03,.03,1.8,.03); m.corps(-R*.75,H-.02,-R*.75,R*.75,H+.10,R*.75,feuille=True,zone=1); m.plus["pied"]=[-.26,-.26,.26,.26]; return m
    return f
def barbecue():
    m=Meuble(); q=[(0,.55),(.12,.56),(.22,.62),(.26,.72),(.265,.73)]; m(tourne(q,1,30)); m(tourne([(.265,.735),(.255,.80),(.20,.90),(.10,.95),(0,.96)],1,30)); m(cylindre(.022,.03,0,12,.006),0,.96,0); [m(tube([(math.cos(a)*.16,.60,math.sin(a)*.16),(math.cos(a)*.27,0,math.sin(a)*.27)],.011,2,7)) for a in(.5,2.6,4.7)]; m(tube([(.26,.76,0),(.33,.76,0),(.33,.76,.0)],.010,0,6)); m.corps(-.25,.52,-.25,.25,.95,.25); m.corps(-.22,0,-.22,.22,.52,.22,vide=True); return m
def brasero():
    m=Meuble(); m(tourne([(0,.10),(.14,.11),(.27,.20),(.32,.31),(.305,.31),(.25,.21),(.12,.14),(0,.135)],0,34)); [m(tube([(math.cos(a)*.18,.14,math.sin(a)*.18),(math.cos(a)*.26,0,math.sin(a)*.26)],.014,0,7)) for a in(.5,2.07,3.64,5.21)]; g=r_(1); [m(tube([(math.cos(a)*.17,.20,math.sin(a)*.17),(-math.cos(a+.5)*.12,.32,-math.sin(a+.5)*.12)],.030,1,9)) for a in(.2,1.5,2.9,4.3)]
    for x,z,h,r in((0,0,.34,.075),(.08,.04,.24,.055),(-.07,.05,.26,.058),(.02,-.08,.22,.05)): m(tourne([(0,0),(r*.7,h*.10),(r,h*.30),(r*.62,h*.62),(r*.16,h*.90),(0,h)],2,12),x,.25,z)
    m.lampe(0,.48,0,.10,1.5,0,(1.,.48,.17)); m.lampes[-1]["flamme"]=True; m.corps(-.26,0,-.26,.26,.32,.26); m.plus["feu"]=True; return m
# ---------------------------------------------------------------- l'eau
def bassin(genre):
    def f():
        m=Meuble(); g=r_(4)
        if genre=="rond": R=.80; m(tourne(arrondi([(R-.12,0),(R+.06,0),(R+.06,.20),(R-.10,.20),(R-.10,.02)],.025,3),0,48)); eau(m,R-.09,.145); [m.corps(math.cos(a)*(R-.02)-.12,0,math.sin(a)*(R-.02)-.12,math.cos(a)*(R-.02)+.12,.20,math.sin(a)*(R-.02)+.12) for a in np.arange(12)*math.pi/6]
        else:      # un étang : des pierres, des roseaux, des nénuphars
            q=courbe([(.92,.05),(.62,.50),(.05,.60),(-.55,.52),(-.95,.10),(-.70,-.42),(-.10,-.56),(.55,-.46)],8,True); c=np.array(q)[:,:2]; k=len(c); f_=plaque(c*.97,.02,3,.0); m(f_,0,.045,0,tour(-90))
            for i in range(26): t=c[int(i*k/26)]*(1.02+.05*g.random()); s=g.uniform(.055,.105); m(boule(1.,0,11,8,(s*g.uniform(.9,1.4),s*.62,s*g.uniform(.8,1.1))),t[0],s*.22,-t[1],tour(0,g.uniform(0,180))); m.corps(t[0]-s,0,-t[1]-s,t[0]+s,s*.7,-t[1]+s) if i%2==0 else None
            for x,z,r in((.30,.16,.095),(.46,-.02,.075),(-.42,-.14,.085),(-.22,.24,.07)): m(tourne([(r,0),(r*.96,.006),(0,.002)],4,22,True,330.),x,.058,z,tour(0,g.uniform(0,360)))
            for x,z in((.32,.15),(-.40,-.13)): [m(boule(1.,5,8,6,(.014,.034,.010)),x+math.cos(a)*.022,.088,z+math.sin(a)*.022,tour(math.sin(a)*34,0,-math.cos(a)*34)) for a in np.arange(8)*.785]; m(boule(.012,6,8,6),x,.085,z)
            m.cartes("roseau",-.62,-.30,4,.95,.55,.16,.10,.0,4,7,7); m.cartes("graminee",.70,-.34,3,.5,.4,.12,.08,.0,4,7,7); m.touffes(PETIT,(.86,.07,.30),(.12,.06,.12),6,.18,4,4,4)
        m.plus["poissons"]=True; boit(m); return m
    return f
def fontaine(genre):
    def f():
        m=Meuble()
        if genre=="vasques":
            m(tourne(arrondi([(.52,0),(.62,0),(.62,.26),(.50,.26),(.50,.05),(0,.05)],.022,3),0,44)); eau(m,.505,.20); m(tourne([(.12,.04),(.10,.20),(.055,.40),(.065,.60),(.30,.70),(.33,.76),(.29,.755),(.20,.72),(0,.71)],0,34)); eau(m,.285,.742); m(tourne([(.05,.70),(.035,.84),(.045,.95),(.155,1.0),(.17,1.04),(.145,1.035),(0,1.0)],0,26)); eau(m,.143,1.026); m(boule(.045,0,14,10,(1,1.3,1)),0,1.08,0)
            for R,y1,y0,n in((.165,1.03,.75,10),(.325,.75,.20,16)): [m(tube(courbe([(math.cos(a)*R,y1,math.sin(a)*R),(math.cos(a)*(R+.035),y1-.06,math.sin(a)*(R+.035)),(math.cos(a)*(R+.06),y0,math.sin(a)*(R+.06))],4),[.004]*4+[.006]*5,4,5)) for a in np.arange(n)*2*math.pi/n]
            [m.corps(math.cos(a)*.55-.10,0,math.sin(a)*.55-.10,math.cos(a)*.55+.10,.26,math.sin(a)*.55+.10) for a in np.arange(10)*math.pi/5]; m.corps(-.12,0,-.12,.12,1.0,.12)
        elif genre=="mur":
            m(boite(.80,1.30,.14,0,.03,3),0,.65,-.22); m(tourne([(.40,1.28),(.40,1.30),(0,1.42)],0,30,True,180.),0,.0,-.22) if False else None; m(boite(.88,.07,.20,0,.02,2),0,1.32,-.22); m(boite(.84,.34,.46,0,.03,3),0,.17,.05); m(boite(.72,.02,.34,3,.004,1),0,.335,.06); m(boule(.10,1,20,14,(1,1,.6)),0,.92,-.14); [m(boule(.028,1,10,8,(1,1,.8)),s*.068,1.005,-.13) for s in(-1,1)]; m(tube(courbe([(0,.885,-.06),(0,.87,-.01),(0,.70,.03),(0,.34,.05)],5),.010,4,7)); m.corps(-.42,0,-.18,.42,.34,.28); m.corps(-.40,0,-.30,.40,1.34,-.14)
        elif genre=="bambou": m(tourne([(0,0),(.20,0),(.25,.10),(.24,.20),(.20,.20),(.18,.09),(0,.08)],0,26)); eau(m,.205,.17); m(tube([(-.34,0,-.05),(-.34,.52,-.05)],.026,1,10)); m(tube([(-.42,.46,-.05),(-.02,.36,-.02)],.020,1,10)); m(tube(courbe([(-.02,.355,-.02),(.03,.31,-.01),(.04,.17,0)],4),.007,4,6)); [m(boule(1.,0,10,7,(s,s*.6,s*.9)),x,s*.4,z) for x,z,s in((.28,.10,.08),(-.22,.20,.07),(.05,.28,.09),(-.30,-.22,.08))]; m.corps(-.24,0,-.24,.24,.20,.24); m.corps(-.37,0,-.08,-.31,.52,-.02)
        boit(m); return m
    return f
def bain_oiseaux():
    m=Meuble(); m(tourne([(0,0),(.16,0),(.17,.03),(.10,.07),(.055,.20),(.05,.48),(.10,.56),(.27,.62),(.30,.665),(.27,.66),(.20,.63),(0,.615)],0,36)); eau(m,.265,.652); m(boule(1.,1,14,10,(.034,.032,.050)),.20,.70,.10,tour(0,40)); m(boule(.022,1,12,8),.225,.735,.13); m(tourne([(0,0),(.006,0),(0,.018)],2,8),.240,.737,.149,tour(90,40)); m(tube([(.17,.695,.065),(.13,.70,.02)],[.012,.006],1,6)); m.corps(-.16,0,-.16,.16,.58,.16); m.corps(-.27,.58,-.27,.27,.665,.27); boit(m); return m
def piscine():
    m=Meuble(); [m(tube([(math.cos(a)*(.62-.01*k),.07+.105*k,math.sin(a)*(.62-.01*k)) for a in np.linspace(0,2*math.pi,44,endpoint=False)],.062,k%2,12,True)) for k in range(3)]; eau(m,.60,.20,3); m(boule(1.,2,20,14,(.075,.060,.10)),.18,.235,.10,tour(0,30)); m(boule(.048,2,16,12),.215,.32,.16); m(boule(1.,4,10,8,(.022,.010,.030)),.24,.312,.205,tour(0,30)); [m(boule(.007,5,8,6),.215+s*.030+.018,.335,.165+.022-s*.016) for s in(-1,1)]; [m.corps(math.cos(a)*.62-.12,0,math.sin(a)*.62-.12,math.cos(a)*.62+.12,.33,math.sin(a)*.62+.12) for a in np.arange(10)*math.pi/5]; m.plus["poissons"]=False; boit(m); return m
def puits():
    m=Meuble(); g=r_(6)
    for y in range(4):
        n=13; [m(boite(.235,.135,.12,0,.030,1,pas=.12),math.sin(a)*.50,.07+.14*y,math.cos(a)*.50,tour(0,math.degrees(a))) for a in (np.arange(n)+.5*(y%2))*2*math.pi/n]
    m(tourne(arrondi([(.42,.56),(.60,.56),(.60,.62),(.42,.62)],.012,2),2,40)); eau(m,.44,.30); [m.planche(s*.52-.035,0,-.035,s*.52+.035,1.55,.035,1,.008) for s in(-1,1)]; m(cylindre(.045,1.0,1,14,.004),-.50,1.15,0,tour(0,0,-90)); m(tube([(.52,1.15,0),(.64,1.15,0),(.64,1.02,0),(.74,1.02,0)],.012,3,6)); 
    for s in(-1,1):
        for k in range(5): m(boite(1.40,.022,.155,2,.005,1,pas=9),0,1.92-.082*k-.03,s*(.045+.115*k),tour(s*35))
    m(tube([(.02,1.10,.03),(.02,.80,.03)],.006,4,5)); m(tourne([(0,0),(.075,0),(.095,.15),(.088,.15),(.07,.012),(0,.012)],1,18),.02,.64,.03); m.corps(-.60,0,-.60,.60,.62,.60); [m.corps(s*.52-.04,.62,-.04,s*.52+.04,1.55,.04) for s in(-1,1)]; m.corps(-.70,1.55,-.50,.70,1.92,.50,feuille=True,zone=2); return m
# ---------------------------------------------------------------- petites maisons
def toit2(m,l,e,y0,h,zone,deb=.10,n=6,ep=.026):
    """Un toit à deux pentes, faîte selon x, en rangées qui se recouvrent."""
    p=e/2+deb; L=math.hypot(p,h); a=math.degrees(math.atan2(h,p))
    for s in(-1,1):
        for k in range(n): t=(k+.5)/n; m(boite(l+2*deb,ep,L/n*1.18,zone,.006,1,pas=9),0,y0+h*(1-t)+.012*(k%1),s*p*t,tour(s*a+s*3))
    m(tube([(-l/2-deb,y0+h+.016,0),(l/2+deb,y0+h+.016,0)],.022,zone,8))
def abri():
    m=Meuble(); l,h,e=1.50,1.45,1.10
    for i in range(12): x=-l/2+(i+.5)*l/12; [m.planche(x-l/24+.004,0,z-.012,x+l/24-.004,h,z+.012,0,.004,seg=1,pas=9) for z in((-e/2,e/2) if not 3<=i<=6 else(-e/2,))]
    for i in range(9): z=-e/2+(i+.5)*e/9; [m.planche(x-.012,0,z-e/18+.004,x+.012,h,z+e/18-.004,0,.004,seg=1,pas=9) for x in(-l/2,l/2)]
    for s in(-1,1): m(plaque([(-e/2,0),(e/2,0),(0,.42)],.024,0,.003),s*l/2,h,0,tour(0,90))
    x0,x1=-l/2+3*l/12,-l/2+7*l/12; m.planche(x0,h-.16,e/2-.012,x1,h,e/2+.012,0,.004,seg=1,pas=9); [m.planche(x0+i*(x1-x0)/4+.004,.02,e/2-.004,x0+(i+1)*(x1-x0)/4-.004,h-.17,e/2+.020,1,.004,seg=1,pas=9) for i in range(4)]; [m.planche(x0+.02,y-.03,e/2+.020,x1-.02,y+.03,e/2+.036,2,.005) for y in(.28,h-.42)]; m(boule(.022,4,10,8),x1-.06,.70,e/2+.05); m.planche(.42,.72,e/2+.008,.70,1.02,e/2+.022,3,.004,seg=1); [m.planche(a,b,e/2+.012,c,d,e/2+.034,2,.004,seg=1) for a,b,c,d in((.40,.70,.72,.73),(.40,1.01,.72,1.04),(.40,.70,.43,1.04),(.69,.70,.72,1.04),(.55,.72,.57,1.02))]
    toit2(m,l,e,h,.45,5,.14,7); m.corps(-l/2,0,-e/2,l/2,h,e/2); m.corps(-l/2-.1,h,-.40,l/2+.1,h+.24,.40); m.place("dur",h+.24+.22,-l/2,-.05,l/2,.05) if False else None; return m
def cabane_chat():
    """Une petite maison pour chat, au toit plat où faire la sieste."""
    m=Meuble(); l,h,e=.62,.40,.52
    for i in range(4): y=.05+i*h/4; [m.planche(-l/2,y+.003,z-.010,l/2,y+h/4-.003,z+.010,0,.005) for z in(-e/2,)]; [m.planche(x-.010,y+.003,-e/2,x+.010,y+h/4-.003,e/2,0,.005) for x in(-l/2,l/2)]
    c=[(-l/2,0),(-.12,0),(-.12,.17)]+[(-.12*math.cos(t),.17+.12*math.sin(t)) for t in np.linspace(.3,math.pi-.3,8)]+[(.12,.17),(.12,0),(l/2,0),(l/2,h),(-l/2,h)]; m(plaque(c,.020,0,.003),0,.05,e/2); m(tube([(-.12,.05,e/2+.012),(-.12,.22,e/2+.012)]+[(-.12*math.cos(t),.22+.12*math.sin(t),e/2+.012) for t in np.linspace(.3,math.pi-.3,8)]+[(.12,.22,e/2+.012),(.12,.05,e/2+.012)],.012,2,6)); m.planche(-l/2,.03,-e/2,l/2,.055,e/2,0,.004); m(coussin(l-.08,.06,e-.08,3,10),0,.085,0); [m.planche(a*(l/2-.05)-.03,0,b*(e/2-.05)-.03,a*(l/2-.05)+.03,.035,b*(e/2-.05)+.03,2,.004) for a in(-1,1) for b in(-1,1)]
    m(boite(l+.14,.030,e+.14,1,.010,2),0,h+.068,0); m(coussin(l-.02,.05,e-.02,3,10),0,h+.105,0); m(plaque(courbe([(0,.03),(.05,.06),(.03,.0),(0,-.03),(-.03,0),(-.05,.06)],4,True)[:,:2],.008,2,.002),0,.395,e/2+.014) if False else None; m.corps(-l/2,0,-e/2,l/2,h+.115,e/2); m.place("nid",.11,-l/2+.04,-e/2+.04,l/2-.04,e/2-.04,entree="z"); m.place("mou",h+.118,-l/2+.04,-e/2+.04,l/2-.04,e/2-.04); return m
def tonnelle():
    m=Meuble(); X,Z,H=1.10,.90,2.15; [m.planche(a*X-.045,0,b*Z-.045,a*X+.045,H,b*Z+.045,0,.010) for a in(-1,1) for b in(-1,1)]; [m.planche(-X-.18,H,b*Z-.030,X+.18,H+.10,b*Z+.030,0,.008) for b in(-1,1)]; [m.planche(x-.022,H+.10,-Z-.18,x+.022,H+.18,Z+.18,0,.006) for x in np.linspace(-X,X,8)]; [m.touffes(FLEURI,(x,H+.20,z),(.34,.13,.30),9,.42,1,2,3) for x in(-.85,-.25,.35,.90) for z in(-.60,.0,.60) if (x,z)!=(-.25,0)]; [m.touffes(FLEURI,(a*X,y,b*Z),(.11,.22,.11),6,.32,1,2,3) for a,b in((-1,-1),(1,-1)) for y in(.35,.80,1.25,1.70,2.05)]; [m.corps(a*X-.05,0,b*Z-.05,a*X+.05,H,b*Z+.05) for a in(-1,1) for b in(-1,1)]; m.corps(-X,H+.08,-Z,X,H+.26,Z,feuille=True,zone=1); m.plus["ajoure"]=True; return m
def serre():
    m=Meuble(); l,h,e=.90,.46,.52; [m.planche(*q,0,.006) for q in((-l/2,0,-e/2,l/2,.10,-e/2+.025),(-l/2,0,e/2-.025,l/2,.10,e/2),(-l/2,0,-e/2,-l/2+.025,.10,e/2),(l/2-.025,0,-e/2,l/2,.10,e/2))]; [m(tube([(x,.10,-e/2),(x,h*.72,-e/2),(x,h,0),(x,h*.72,e/2),(x,.10,e/2)],.010,0,6)) for x in(-l/2+.012,0,l/2-.012)]; [m(tube([(-l/2,y,z),(l/2,y,z)],.009,0,6)) for y,z in((h*.72,-e/2),(h,0),(h*.72,e/2))]; m.planche(-l/2+.03,.02,-e/2+.03,l/2-.03,.08,e/2-.03,4,.006); m.cartes("salade",-.22,0,3,.22,.26,.14,.12,.07,1,2,3); m.cartes("tomate",.22,0,3,.34,.24,.12,.12,.07,1,2,3); m.corps(-l/2,0,-e/2,l/2,h*.8,e/2); return m
# ---------------------------------------------------------------- les bricoles
def brouette(fleurie):
    def f():
        m=Meuble(); q=boite(.56,.24,.66,0,.02,3,pas=.10); k=np.clip((q.p[:,1]+.12)/.24,0,1); q.p[:,0]*=.72+.28*k; q.p[:,2]*=.80+.20*k; m(q,0,.42,0); m.planche(-.24,.53,-.29,.24,.545,.29,4,.005); [m(tube([(s*.20,.30,-.42),(s*.23,.40,.30),(s*.24,.50,.78)],.018,1,8)) for s in(-1,1)]; [m(tube([(s*.21,.33,.22),(s*.22,0,.30)],.014,1,8)) for s in(-1,1)]; m(tube([(0,.16+.155*math.sin(a),-.46+.155*math.cos(a)) for a in np.linspace(0,2*math.pi,28,endpoint=False)],.024,2,8,True)); m(cylindre(.022,.10,1,10,.004),-.05,.16,-.46,tour(0,0,-90)); [m(tube([(0,.16,-.46),(0,.16+.14*math.sin(a),-.46+.14*math.cos(a))],.006,1,5)) for a in np.arange(6)*1.047]; [m(tube([(s*.05,.16,-.46),(s*.20,.33,-.40)],.010,1,6)) for s in(-1,1)]
        if fleurie: m.cartes("geranium",0,0,8,.40,.36,.18,.22,.52,5,6,7); m.cartes("graminee",0,0,3,.5,.36,.16,.2,.52,5,4,4)
        m.corps(-.27,.28,-.32,.27,.545,.32); m.corps(-.05,0,-.62,.05,.32,-.30); [m.corps(s*.22-.02,0,.26,s*.22+.02,.30,.32) for s in(-1,1)]; (m.place("dur",.545,-.18,-.22,.18,.22) if not fleurie else None); return m
    return f
def arrosoir(): m=Meuble(); m(tourne([(0,0),(.105,0),(.115,.01),(.110,.20),(.095,.215),(.045,.225),(0,.225)],0,28)); m(tube(courbe([(.09,.05,0),(.20,.13,0),(.27,.27,0)],6),[.026]*4+[.018]*9,0,10)); m(tourne([(0,0),(.018,0),(.050,.035),(.045,.040),(0,.044)],0,18),.265,.26,0,tour(0,0,-52)); m(tube(courbe([(-.10,.05,0),(-.20,.16,0),(-.10,.30,0),(.05,.22,0)],7),.010,1,8)); m.corps(-.11,0,-.10,.13,.22,.10); return m
def nichoir(genre):
    def f():
        m=Meuble(); H=1.45; m.planche(-.028,0,-.028,.028,H,.028,0,.008)
        if genre=="nichoir": m(boite(.18,.22,.17,1,.008,2),0,H+.10,0); [m(boite(.24,.014,.15,2,.005,2),0,H+.235,s*.060,tour(s*32)) for s in(-1,1)]; m(cylindre(.026,.006,4,18,.001),0,H+.13,.084,tour(90)); m(cylindre(.006,.05,0,8,.001),0,H+.075,.084,tour(90))
        else: m(boite(.36,.022,.30,1,.008,2),0,H+.01,0); [m.planche(a*.15-.009,H+.02,b*.12-.009,a*.15+.009,H+.20,b*.12+.009,0,.003) for a in(-1,1) for b in(-1,1)]; [m(boite(.44,.016,.22,2,.005,2),0,H+.25,s*.090,tour(s*30)) for s in(-1,1)]; g=r_(3); [m(boule(.008,4,6,5),g.uniform(-.13,.13),H+.028,g.uniform(-.10,.10)) for _ in range(26)]
        m(boule(1.,3,16,12,(.036,.040,.056)),.10,H+(.27 if genre=="nichoir" else .055),.10 if genre!="nichoir" else .02,tour(0,-35)) ; X,Y,Zz=(.10,H+.27,.02) if genre=="nichoir" else (.10,H+.055,.10); m(boule(.026,3,12,10),X-.024,Y+.045,Zz+.034); m(tourne([(0,0),(.006,0),(0,.016)],4,8),X-.038,Y+.045,Zz+.054,tour(90,-35)); m(tube([(X+.03,Y,Zz-.04),(X+.066,Y-.006,Zz-.09)],[.014,.008],3,6)); m.corps(-.05,0,-.05,.05,H+.2,.05); m.plus["oiseau"]=True; m.plus["pied"]=[-.12,-.12,.12,.12]; return m
    return f
def boite_lettres(): m=Meuble(); m.planche(-.032,0,-.032,.032,.95,.032,0,.008); q=boite(.20,.20,.36,1,.012,3); k=q.p[:,1]>0; q.p[k,1]=np.sqrt(np.clip(1-(q.p[k,0]/.102)**2,0,1))*.10; m(q,0,1.05,0); m.planche(-.075,1.04,.180,.075,1.06,.186,3,.002); m.planche(.102,1.05,.04,.110,1.24,.07,2,.003); m.planche(.102,1.18,-.03,.110,1.24,.07,2,.003); m.corps(-.05,0,-.05,.05,.95,.05); m.corps(-.10,.95,-.18,.10,1.15,.18); return m
def nain():
    m=Meuble(); m(tourne([(0,0),(.10,0),(.115,.03),(.10,.14),(.080,.22),(0,.24)],0,24)); [m(boule(1.,4,14,10,(.048,.030,.070)),s*.050,.025,.050) for s in(-1,1)]; m(boule(.070,3,20,14),0,.275,.010); m(tourne([(.082,.0),(.072,.03),(.045,.12),(.015,.21),(0,.225)],1,22),0,.300,.0,tour(-8)); b=boule(1.,2,20,14,(.068,.085,.045)); m(b,0,.215,.055); m(boule(.018,3,12,8),0,.283,.080); [m(boule(.007,4,8,6),s*.026,.302,.072) for s in(-1,1)]; [m(tube(courbe([(s*.085,.19,.0),(s*.125,.14,.04),(s*.06,.13,.095)],5),.026,0,9)) for s in(-1,1)]; m(cylindre(.004,.34,5,6,.001),.075,.02,.10); m(boite(.10,.05,.012,5,.004,2),.075,.35,.10) ; m.corps(-.10,0,-.09,.10,.40,.11); return m
def statue(genre):
    def f():
        m=Meuble(); z=0
        if genre=="chat":
            m(boite(.34,.16,.34,z,.02,3),0,.08,0); m(tourne([(0,0),(.105,0),(.125,.05),(.115,.14),(.085,.26),(.062,.34),(0,.36)],z,26),0,.16,-.02,None,(1.,1.,1.15)); m(boule(.074,z,22,16,(1.05,.95,.98)),0,.55,.03); [m(tourne([(.030,0),(.022,.035),(0,.068)],z,4),s*.045,.595,.022,tour(-6,45,-s*12)) for s in(-1,1)]; [m(tube([(s*.040,.17,.10),(s*.040,.30,.085),(s*.045,.40,.055)],[.026,.022,.030],z,10)) for s in(-1,1)]; [m(boule(1.,z,14,10,(.028,.020,.040)),s*.042,.175,.12) for s in(-1,1)]; m(tube(courbe([(.06,.18,-.12),(.17,.175,-.05),(.16,.18,.08),(.08,.18,.14)],6),[.022]*19,z,9)); m(boule(1.,z,12,8,(.030,.022,.026)),0,.532,.095); m.corps(-.17,0,-.17,.17,.16,.17); m.corps(-.11,.16,-.13,.11,.62,.12)
        elif genre=="boule": m(tourne([(0,0),(.17,0),(.18,.03),(.10,.09),(.075,.24),(.09,.60),(.15,.66),(.16,.70),(0,.70)],z,30)); m(boule(.145,1,28,20),0,.84,0); m.corps(-.15,0,-.15,.15,.98,.15)
        elif genre=="cadran": m(tourne([(0,0),(.16,0),(.17,.03),(.09,.09),(.065,.22),(.075,.62),(.17,.68),(.21,.71),(.21,.74),(0,.745)],z,32)); m(plaque([(0,0),(.13,0),(0,.095)],.008,1,.001),-.02,.745,0,tour(0,30)); [m(boite(.006,.003,.05 if i%3==0 else .03,1,.001,1),math.sin(i*.524)*.165,.746,math.cos(i*.524)*.165,tour(0,math.degrees(i*.524))) for i in range(12)]; m.corps(-.17,0,-.17,.17,.745,.17); m.place("dur",.745,-.12,-.12,.12,.12)
        elif genre=="colonne": m(tourne([(0,0),(.17,0),(.175,.05),(.14,.09),(.115,.13),(.105,.66),(.13,.72),(.17,.76),(.175,.82),(0,.82)],z,30)); m.corps(-.16,0,-.16,.16,.82,.16); m.place("dur",.82,-.12,-.12,.12,.12); m.pose(.82,-.12,-.12,.12,.12)
        return m
    return f
def moulin(): 
    m=Meuble(); m(cylindre(.010,.80,0,10,.002)); m(boule(.022,4,12,8),0,.80,.035)
    for i in range(8): a=i*math.pi/4; f=nappe(lambda u,v:(.03+u*.17,(v-.5)*.10*np.sin(np.pi*np.clip(u*.9+.1,0,1))**.7,.035+.03*(v-.5)),5,3,1+i%3,True); f.p=np.stack([f.p[:,0]*math.cos(a)-f.p[:,1]*math.sin(a),f.p[:,0]*math.sin(a)+f.p[:,1]*math.cos(a),f.p[:,2]],1); m(f,0,.80,0)
    m.corps(-.03,0,-.03,.03,.7,.03,vide=True); return m
def linge():
    m=Meuble(); X=1.05; [m(tube([(s*X,0,0),(s*X,1.62,0)],.026,0,8)) for s in(-1,1)]; [m(tube([(s*X,1.58,-.22),(s*X,1.58,.22)],.018,0,8)) for s in(-1,1)]; [m(tube([(x,1.585-.05*(1-(x/X)**2),z) for x in np.linspace(-X,X,13)],.0035,4,4)) for z in(-.18,.18)]
    def drap(x0,l,h,z,zone,g): m(nappe(lambda u,v:(x0+u*l,1.53-.02*np.sin(u*3)-v*h+0*u,z+.020*np.sin(u*l*16+g)*(.3+v)+.05*v*v*np.sin(u*3+g)),18,8,zone,True,l,h)); [m.planche(x-.007,1.50,z-.010,x+.007,1.56,z+.010,0,.002) for x in(x0+.04,x0+l-.04)]
    drap(-.92,.98,.98,.18,1,0); drap(.16,.34,.42,.18,2,2); drap(.58,.34,.42,.18,3,1); drap(-.72,.40,.55,-.18,3,3); drap(-.22,.80,.80,-.18,2,1); [m.corps(s*X-.04,0,-.04,s*X+.04,1.62,.04) for s in(-1,1)]; m.corps(-.9,.56,-.2,.95,1.52,.2,feuille=True,zone=1); return m
def balancoire():
    m=Meuble(); H=1.95; 
    for s in(-1,1): [m(tube([(s*.78,0,z*.62),(s*.66,H,0)],.036,0,9)) for z in(-1,1)]; m(tube([(s*.74,.50,-.47),(s*.74,.50,.47)],.022,0,8))
    m(tube([(-.80,H,0),(.80,H,0)],.040,0,10)); [m(tube([(s*.24,H,0),(s*.24,.44,0)],.010,2,6)) for s in(-1,1)]; m(boite(.60,.030,.24,1,.010,2),0,.44,0); m.corps(-.30,.42,-.12,.30,.455,.12); [m.corps(s*.74-.05,0,-.60,s*.74+.05,.9,.60) for s in(-1,1)]; m.place("dur",.455,-.22,-.08,.22,.08); m.plus["ajoure"]=True; return m
def rochers(genre):
    def f():
        m=Meuble(); g=r_({"gros":3,"groupe":7,"plat":5}[genre]); L={"gros":[(0,0,.42,.40,.34)],"groupe":[(0,0,.32,.30,.27),(.38,.12,.20,.19,.18),(-.30,.18,.17,.14,.16),(.10,.30,.13,.10,.12)],"plat":[(0,0,.52,.17,.38)]}[genre]
        for x,z,a,b,c in L:
            f_=boule(1.,0,26,18); p=f_.p; D=np.array([g.normal(size=3) for _ in range(9)]); D/=np.linalg.norm(D,axis=1,keepdims=True); k=np.ones(len(p))
            for d in D: t=p@d; k=np.minimum(k,np.where(t>.62,.66/np.maximum(t,1e-6),1)+0)
            p=p*k[:,None]; f_.p=p*(a,b,c)*1.12; m(f_,x,b*.62,z,tour(0,g.uniform(0,180))); m.corps(x-a*.80,0,z-c*.80,x+a*.80,b*1.32,z+c*.80); (m.place("dur",b*1.36,x-a*.5,z-c*.5,x+a*.5,z+c*.5) if a>.3 else None)
        m.touffes(PETIT,(L[0][2]*.8,.05,L[0][4]*.8),(.10,.05,.08),6,.16,1,1,1); m.touffes(PETIT,(-L[0][2]*.4,L[0][3]*1.0,L[0][4]*.62),(.10,.05,.03),5,.12,1,1,1); return m
    return f
def dalle(): m=Meuble(); g=r_(8); c=courbe([(math.cos(a)*.24*g.uniform(.86,1.1),math.sin(a)*.20*g.uniform(.86,1.1)) for a in np.arange(8)*math.pi/4],5,True)[:,:2]; m(plaque(c,.030,0,.010),0,.012,0,tour(-90)); return m
def buches():
    m=Meuble(); g=r_(2); r=.068; 
    for y in range(5):
        n=8-(y%2); [m(tube([(x+g.uniform(-.004,.004),r+y*r*1.74,-.17),(x,r+y*r*1.74,.17)],r*g.uniform(.92,1.),0,12)) for x in((i-(n-1)/2)*r*2.02 for i in range(n))]; [m(cylindre(r*.90,.004,1,14,.001),x,r+y*r*1.74,.171,tour(90)) for x in((i-(n-1)/2)*r*2.02 for i in range(n))]
    [m.planche(s*.60-.025,0,-.03,s*.60+.025,.72,.03,0,.006) for s in(-1,1)]; m.corps(-.58,0,-.17,.58,.61,.17,griffe=True); m.place("dur",.615,-.46,-.10,.46,.10); return m
def caisse(): 
    m=Meuble(); l,h,e=.50,.28,.36; [m.planche(-l/2,.01+i*h/3,z-.008,l/2,.01+(i+1)*h/3-.014,z+.008,0,.004) for i in range(3) for z in(-e/2,e/2)]; [m.planche(x-.008,.01+i*h/3,-e/2,x+.008,.01+(i+1)*h/3-.014,e/2,0,.004) for i in range(3) for x in(-l/2,l/2)]; m.planche(-l/2,0,-e/2,l/2,.012,e/2,0,.003); m(coussin(l-.04,.09,e-.04,1,12),0,.07,0); m(nappe(lambda u,v:(-.20+u*.40,.115+.012*np.sin(u*9+v*4)+np.where(v>.8,(v-.8)*.95,0),-.13+v*.34),12,14,2,True,.4,.4)); m.corps(-l/2,0,-e/2,l/2,.115,e/2,mou=True); [m.corps(*q) for q in((-l/2-.01,0,-e/2-.01,l/2+.01,h,-e/2+.01),(-l/2-.01,0,-e/2,-l/2+.01,h,e/2),(l/2-.01,0,-e/2,l/2+.01,h,e/2),(-l/2,0,e/2-.01,l/2,h,e/2+.01))]; m.place("nid",.12,-l/2+.03,-e/2+.03,l/2-.03,e/2-.03); return m
def bac_sable(): m=Meuble(); l=.62; [m.planche(*q,0,.012) for q in((-l,0,-l,l,.16,-l+.05),(-l,0,l-.05,l,.16,l),(-l,0,-l,-l+.05,.16,l),(l-.05,0,-l,l,.16,l))]; m(boite(l*2-.08,.10,l*2-.08,1,.02,2,pas=.09),0,.055,0); g=r_(3); m(boule(1.,1,18,8,(.20,.10,.18)),.22,.10,-.16); m(tourne([(0,0),(.050,0),(.068,.11),(.062,.11),(.046,.010),(0,.010)],2,18),-.26,.105,.20); m(tube(courbe([(-.325,.21,.20),(-.26,.29,.20),(-.195,.21,.20)],5),.005,3,5)); m(tube([(.02,.12,.26),(.16,.13,.34)],.010,3,6)); [m.corps(*q) for q in((-l,0,-l,l,.16,-l+.05),(-l,0,l-.05,l,.16,l),(-l,0,-l,-l+.05,.16,l),(l-.05,0,-l,l,.16,l))]; m.corps(-l+.05,0,-l+.05,l-.05,.105,l-.05,mou=True); m.plus["sable"]=True; m.plus["plat"]=True; return m
def pont():
    m=Meuble(); X=.85; y=lambda x:.10+.26*math.cos(x/X*math.pi/2)
    for i in range(15): x=-X+(i+.5)*2*X/15; m(boite(2*X/15-.010,.026,.60,0,.005,2),x,y(x),0,tour(0,0,math.degrees(math.atan2(y(x+.02)-y(x-.02),.04))))
    for s in(-1,1): m(tube([(x,y(x)-.05,s*.26) for x in np.linspace(-X,X,13)],.030,1,8)); m(tube([(x,y(x)+.40,s*.29) for x in np.linspace(-X*.92,X*.92,13)],.020,1,8)); [m(tube([(x,y(x),s*.29),(x,y(x)+.40,s*.29)],.016,1,8)) for x in np.linspace(-X*.90,X*.90,6)]
    n=9; [m.corps(-X+i*2*X/n,0,-.30,-X+(i+1)*2*X/n,y(-X+(i+.5)*2*X/n)+.013,.30) for i in range(n)]; m.place("dur",y(0)+.013,-.16,-.14,.16,.14); m.plus["pont"]=True; return m
def tunnel_vert():
    m=Meuble(); q=nappe(lambda u,v:((u-.5)*1.20,.01+.26*np.sin(v*np.pi),.27*np.cos(v*np.pi)),20,14,0,True,1.2,.8); m(q); [m.touffes(PETIT,(x,.03+.25*math.sin(a),.26*math.cos(a)),(.16,.05,.05),4,.20,1,2,3) for x in(-.46,-.15,.16,.47) for a in(.25,.85,1.57,2.3,2.9)]; [m.corps(-.6,0,s*.25-.03,.6,.16,s*.25+.03) for s in(-1,1)]; m.corps(-.6,.24,-.16,.6,.30,.16); m.place("nid",.0,-.50,-.18,.50,.18,entree="x",de=dict()) if False else None; return m
def passerelle():
    """Un parcours en bois : on grimpe, on saute, on surveille."""
    m=Meuble(); P=[(-.95,.40,.0,.34,.34),(-.28,.74,-.06,.36,.36),(.42,1.08,.0,.36,.36),(1.02,.62,.08,.34,.34)]
    for i,(x,y,z,l,e) in enumerate(P): m(cylindre(.065,y-.03,0,14,.006),x,0,z); m(boite(l,.035,e,1,.012,2),x,y-.0175,z); m.corps(x-.065,0,z-.065,x+.065,y-.035,z+.065,griffe=True); m.corps(x-l/2,y-.035,z-e/2,x+l/2,y,z+e/2); m.place("dur",y,x-l*.4,z-e*.4,x+l*.4,z+e*.4)
    for (a,b) in((0,1),(1,2)): p,q=np.array(P[a][:3]),np.array(P[b][:3]); m(tube([p-(0,.06,0),q-(0,.06,0)],.018,2,7))
    [corde(m,x,.02,z,.32,.074,2) for x,z in((-.95,0),(.42,0))]; pompon(m,.42+.15,1.045,.14,.20,3); return m
def plateforme():
    m=Meuble(); H=.95; pieds4(m,.40,.34,H,.060); lattes(m,-.50,.50,H+.025,-.42,.42,6,.025); [m.planche(a*.44-.02,H,-.42,a*.44+.02,H+.24,-.38,0,.005) for a in(-1,1)]; m.planche(-.50,H+.18,-.42,.50,H+.23,-.39,0,.006); m(coussin(.56,.08,.50,1,12),.10,H+.06,.02); 
    for i in range(4): y=.20+i*.21; m.planche(-.72-.0+i*.055-.12,y,-.13,-.72+i*.055+.12,y+.022,.13,0,.006); m.corps(-.84+i*.055,y,-.13,-.60+i*.055,y+.022,.13) if False else None
    [m(tube([(-.84,0,s*.13),(-.50,H,s*.13)],.018,0,7)) for s in(-1,1)]; m.corps(-.50,H-.01,-.42,.50,H+.025,.42); [m.corps(a*.40-.03,0,b*.34-.03,a*.40+.03,H,b*.34+.03,griffe=True) for a in(-1,1) for b in(-1,1)]; m.corps(-.18,H+.025,-.23,.38,H+.10,.27,mou=True); m.place("mou",H+.10,-.10,-.17,.30,.21); m.place("dur",.55,-.75,-.08,-.55,.08) if False else None; return m
# ---------------------------------------------------------------- les lumières du jardin
F_=(1.,.60,.28)
def lampe_j(genre):
    def f():
        m=Meuble()
        if genre=="borne": m(cylindre(.035,.40,0,16,.004)); m(cylindre(.040,.12,1,16,.004),0,.40,0); m(cylindre(.055,.018,0,20,.006),0,.52,0); m.lampe(0,.46,0,.035,.42,0,F_); m.corps(-.04,0,-.04,.04,.54,.04,vide=True)
        elif genre=="solaire": m(cylindre(.007,.30,0,8,.001)); m(tourne([(.0,.30),(.030,.30),(.045,.36),(.048,.42),(.0,.42)],1,18)); m(tourne([(.062,.42),(.058,.435),(0,.455)],0,18)); m.lampe(0,.37,0,.03,.22,0,F_); m.corps(-.03,0,-.03,.03,.42,.03,vide=True)
        elif genre=="lampadaire": m(tourne([(0,0),(.12,0),(.13,.03),(.06,.10),(.035,.22),(.028,.24),(.024,1.80),(.045,1.83),(.03,1.87),(0,1.87)],0,20)); m(tourne([(.065,1.88),(.105,2.12),(.0,2.12)],1,6,False)); m(tourne([(.0,1.87),(.075,1.875),(.070,1.895)],0,6,False)); m(tourne([(.135,2.12),(.13,2.14),(.05,2.22),(.02,2.26),(0,2.31)],0,6,False)); m.lampe(0,2.0,0,.07,1.35,0,F_); m.corps(-.06,0,-.06,.06,2.1,.06); m.plus["pied"]=[-.14,-.14,.14,.14]
        elif genre=="pierre":
            m(boite(.30,.07,.30,2,.02,3),0,.035,0); m(boite(.13,.34,.13,2,.02,3),0,.24,0); m(boite(.26,.05,.26,2,.016,3),0,.43,0); [m.planche(a*.085-.018,.455,b*.085-.018,a*.085+.018,.62,b*.085+.018,2,.006) for a in(-1,1) for b in(-1,1)]; m(boite(.13,.14,.13,1,.01,2),0,.54,0); q=tourne([(.24,.62),(.23,.66),(.11,.74),(.04,.80),(0,.80)],2,4,False); m(q,0,0,0,tour(0,45)); m(boule(.030,2,14,10,(1,1.3,1)),0,.82,0); m.lampe(0,.54,0,.07,.6,0,F_); m.corps(-.15,0,-.15,.15,.80,.15); m.place("dur",.80,-.05,-.05,.05,.05) if False else None
        elif genre=="lampions":      # deux mâts, une guirlande de lampions
            X=1.30; [(m(cylindre(.022,2.10,0,12,.004),s*X,0,0),m(tourne([(0,0),(.13,0),(.13,.04),(.03,.07),(0,.07)],2,20),s*X,0,0),m.corps(s*X-.10,0,-.10,s*X+.10,.08,.10),m.corps(s*X-.025,.08,-.025,s*X+.025,2.1,.025)) for s in(-1,1)]; y=lambda x:2.06-.34*(1-(x/X)**2); m(tube([(x,y(x),0) for x in np.linspace(-X,X,21)],.005,2,5))
            for i,x in enumerate(np.linspace(-X*.84,X*.84,7)): q=boule(.105 if i%2 else .125,(1,3,4)[i%3],20,14,(1,.86,1)); a=q.p[:,1]; q.p[:,[0,2]]*=(1+.02*np.sin(a*150))[:,None]; m(q,x,y(x)-.15,0); m.lampe(x,y(x)-.15,0,.10,.42,0,F_) if i%2==0 else None
            m.plus["ajoure"]=True
        elif genre=="guinguette":
            X=1.45; [(m(tube([(s*X,0,0),(s*X*1.0,2.2,0)],.020,0,8)),m(tourne([(0,0),(.12,0),(.12,.04),(.03,.06),(0,.06)],0,18),s*X,0,0),m.corps(s*X-.10,0,-.10,s*X+.10,.07,.10),m.corps(s*X-.025,.07,-.025,s*X+.025,2.2,.025)) for s in(-1,1)]; y=lambda x:2.18-.30*(1-(x/X)**2); m(tube([(x,y(x),0) for x in np.linspace(-X,X,25)],.004,0,5)); [(m(cylindre(.010,.03,0,8,.001),x,y(x)-.035,0),m(boule(.026,1,12,9,(1,1.25,1)),x,y(x)-.062,0)) for x in np.linspace(-X*.93,X*.93,15)]; [m.lampe(x,y(x)-.06,0,.05,.34,0,F_) for x in np.linspace(-X*.75,X*.75,4)]; m.plus["ajoure"]=True
        elif genre=="torche": m(tube([(0,0,0),(0,.98,0)],.017,0,10)); m(tourne([(.018,.90),(.055,1.02),(.060,1.10),(.050,1.10),(0,1.06)],2,18)); m(tourne([(0,1.06),(.032,1.10),(.040,1.15),(.022,1.23),(0,1.30)],1,12)); m.lampe(0,1.18,0,.04,.7,0,(1.,.50,.19)); m.lampes[-1]["flamme"]=True; m.corps(-.05,0,-.05,.05,1.1,.05,vide=True)
        elif genre=="photophore": m(tourne([(0,0),(.055,0),(.060,.01),(.062,.13),(.056,.13),(.052,.012),(0,.012)],2,24)); m(cylindre(.026,.05,3,16,.004),0,.012,0); m(tourne([(0,0),(.0055,.006),(.006,.013),(.003,.026),(0,.036)],1,10),0,.066,0); m(tube(courbe([(-.058,.12,0),(0,.21,0),(.058,.12,0)],6),.003,0,5)); m.lampe(0,.10,0,.03,.16,0,F_); m.lampes[-1]["flamme"]=True
        elif genre=="champignons": 
            for x,z,h,r in((0,0,.22,.085),(.11,.05,.13,.055),(-.09,.07,.10,.045)): m(tourne([(.0,0),(r*.30,0),(r*.24,h*.5),(r*.26,h*.8),(0,h*.8)],3,14),x,0,z); m(tourne([(r*.98,h*.72),(r,h*.78),(r*.80,h*.98),(r*.4,h*1.10),(0,h*1.14)],1,22),x,0,z); [m(boule(r*.10,2,8,6),x+math.cos(a)*r*.55,h*1.02,z+math.sin(a)*r*.55) for a in(.4,2.3,4.4)]
            m.lampe(0,.20,0,.05,.32,0,(1.,.55,.34)); m.corps(-.05,0,-.05,.05,.2,.05,vide=True)
        return m
    return f
# ---------------------------------------------------------------- les clôtures : un pan de 1,20 m, répété tout autour. La face est vers +z.
L_=1.20
def cloture(genre):
    def f():
        m=Meuble(); g=r_(9); pl=lambda *a,**k: m.planche(*a,seg=1,pas=9,**k)
        if genre=="piquets":
            for i in range(9): x=(i-4)*L_/9; m(plaque([(-.045,0),(.045,0),(.045,.84),(0,.92),(-.045,.84)],.018,0,.004),x,0,.012)
            [pl(-L_/2,y-.035,-.026,L_/2,y+.035,.002,0,.004) for y in(.24,.66)]; pl(-L_/2-.040,0,-.06,-L_/2+.040,.98,.02,0,.008); m(tourne([(.060,.98),(0,1.05)],0,4,False),-L_/2,0,-.02,tour(0,45)); H=.92
        elif genre=="planches":
            for i in range(9): x=(i-4)*L_/9; h=1.52+.02*((i*7)%3); pl(x-L_/18+.003,0,-.010,x+L_/18-.003,h,.010,0,.004)
            [pl(-L_/2,y-.04,.010,L_/2,y+.04,.030,1,.004) for y in(.28,1.24)]; pl(-L_/2-.045,0,-.02,-L_/2+.045,1.62,.05,1,.010); H=1.54
        elif genre=="lattes": [pl(-L_/2,.05+i*.128,-.010,L_/2,.05+i*.128+.105,.010,0,.005) for i in range(11)]; pl(-L_/2-.04,0,-.02,-L_/2+.04,1.50,.045,1,.006); H=1.44
        elif genre=="treillage":
            for i in range(-4,10): x0=-L_/2+i*.20; [m(tube([(np.clip(x0+s*0,-L_/2,L_/2),y0,s*.006),(np.clip(x1,-L_/2,L_/2),y1,s*.006)],.010,0,5,plat=.5)) for s,y0,y1,x1 in((1,.72+max(0,-L_/2-x0),min(1.42,.72+(L_/2-x0)),x0+min(.70,L_/2-x0)),) if y1-y0>.05 and x0<L_/2-.02]
            for i in range(-4,10): x0=L_/2-i*.20; [m(tube([(np.clip(x0,-L_/2,L_/2),y0,-.008),(np.clip(x1,-L_/2,L_/2),y1,-.008)],.010,0,5,plat=.5)) for y0,y1,x1 in((.72+max(0,x0-L_/2),min(1.42,.72+(x0+L_/2)),x0-min(.70,x0+L_/2)),) if y1-y0>.05 and x0>-L_/2+.02]
            for i in range(9): x=(i-4)*L_/9; pl(x-L_/18+.003,0,-.010,x+L_/18-.003,.70,.010,0,.004)
            [pl(-L_/2,y-.025,-.022,L_/2,y+.025,.026,1,.006) for y in(.71,1.44)]; pl(-L_/2-.045,0,-.04,-L_/2+.045,1.56,.045,1,.010); [m.touffes(FLEURI,(x,y,.05),(.17,.14,.05),4,.26,2,3,4) for x,y in((-.42,.30),(-.38,.66),(-.10,.95),(.15,1.22),(.42,1.40),(-.45,1.05),(.36,.95))]; H=1.46
        elif genre=="brique":
            n=5; b=L_/n
            for y in range(12):
                for i in range(n): x=(i-(n-1)/2+(.5*(y%2)-.25))*b; q=max(x-b/2+.005,-L_/2); w=min(x+b/2-.005,L_/2); pl(q,y*.075+.004,-.075,w,(y+1)*.075-.004,.075,0,.0) if w-q>.02 else None
            pl(-L_/2,.0,-.066,L_/2,.90,.066,1,.002); m(boite(L_,.055,.21,2,.014,1,pas=9),0,.927,0); H=.955
        elif genre=="pierre":
            for y,h in((0,.21),(.21,.17),(.38,.19),(.57,.15)):
                x=-L_/2; 
                while x<L_/2-.01: w=min(g.uniform(.18,.36),L_/2-x); w=L_/2-x if L_/2-x-w<.12 else w; q=boite(w-.010,h-.010,.24,0,.030,1,pas=.12); q.p+=g.normal(0,.0015,q.p.shape); m(q,x+w/2,y+h/2,g.uniform(-.008,.008)); x+=w
            pl(-L_/2,0,-.10,L_/2,.70,.10,1,.002); 
            for i in range(4): m(boite(L_/4-.008,.075,.30,2,.022,1,pas=9),(i-1.5)*L_/4,.755,0)
            [m.touffes(PETIT,(x,.80,.06),(.11,.03,.06),3,.13,3,4,4) for x in(-.35,.28)]; H=.80
        elif genre=="fer": [m(tube([(x,.05,0),(x,1.12+.05*math.cos(x*5.236),0)],.008,0,6)) for x in np.linspace(-L_/2+.06,L_/2-.06,10)]; [m(tourne([(0,0),(.016,.012),(.010,.05),(0,.075)],0,8),x,1.12+.05*math.cos(x*5.236),0) for x in np.linspace(-L_/2+.06,L_/2-.06,10)]; [pl(-L_/2,y-.010,-.012,L_/2,y+.010,.012,0,.003) for y in(.14,.98)]; m(cylindre(.024,1.26,0,12,.004),-L_/2,0,0); m(boule(.036,0,14,10),-L_/2,1.29,0); [m(tube([(x+.045*math.cos(a),.56+.09*math.sin(a),0) for a in np.linspace(0,2*math.pi,18,endpoint=False)],.006,0,5,True)) for x in(-.30,.30)]; H=1.14
        elif genre=="bambou": [m(cylindre(.024*g.uniform(.85,1.1),1.50+g.uniform(-.05,.05),0,10,.003),(i-11.5)*L_/24,0,g.uniform(-.006,.006)) for i in range(24)]; [m(tube([((i-11.5)*L_/24-.022,y,0),((i-11.5)*L_/24+.022,y,0)],.0265,0,8)) for i in range(0,24,3) for y in(.35+.2*(i%2),.9,1.25)]; [m(tube([(-L_/2,y,.026),(L_/2,y,.026)],.010,1,6)) for y in(.22,.80,1.32)]; H=1.50
        elif genre=="ganivelle":
            for i in range(15): x=(i-7)*L_/15; h=.98+g.uniform(-.05,.05); m(boite(.050*g.uniform(.8,1.1),h,.014,0,.005,1,pas=9),x,h/2,0,tour(0,0,g.uniform(-1.6,1.6)))
            [m(tube([(x,y+.004*math.sin(x*60),.012) for x in np.linspace(-L_/2,L_/2,25)],.003,1,4)) for y in(.24,.55,.84)]; m(cylindre(.032,1.10,0,10,.006),-L_/2,0,-.03); H=1.0
        elif genre in("haie","haie_fleurie"):
            for i in range(3): [m.touffes(PETIT if genre=="haie" else FLEURI,((i-1)*L_/3,y,0),(L_/6*1.1,.26,.19),12,.34,2,3,4) for y in(.25,.68,1.10)]
            pl(-L_/2,0,-.15,L_/2,.02,.15,1,.004); H=1.35
        m.corps(-L_/2,0,-.05,L_/2,H,.05); m.plus["large"]=L_; m.plus["haut"]=H; return m
    return f
def toit():
    """Un mètre vingt d'avant-toit, au-dessus de la façade : tuiles, planche de rive et gouttière."""
    m=Meuble(); a=32; n=8; L=2.3; u=np.array([0,math.sin(math.radians(a)),-math.cos(math.radians(a))]); o=np.array([0,-.10,.42]); pas=L/n
    for k in range(n):
        for i in range(6): x=(i-2.5)*L_/6+(.05 if k%2 else -.05)*0; c=o+u*pas*(k+.5)+np.array([0,.012,0]); m(boite(L_/6-.008,.030,pas*1.20,0,.010,1,pas=9),x,c[1],c[2],tour(a-4))
    m.planche(-L_/2,-.24,.36,L_/2,-.06,.385,1,.0); m.planche(-L_/2,-.10,-.02,L_/2,-.075,.37,1,.0); q=[(math.cos(t)*.055,math.sin(t)*.055) for t in np.linspace(math.pi,2*math.pi,8)]; m(nappe(lambda u_,v:((u_-.5)*L_,-.085+.055*np.sin(math.pi+v*math.pi),.445+.055*np.cos(math.pi+v*math.pi)),1,7,2,True)); m.plus["large"]=L_; return m
# ---------------------------------------------------------------- le catalogue
BO=["#C08A58","#8A5A3A","#EFE8DA","#7E9A8C","#C9543F","#4F7FA0"]
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="dehors",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
def w(*q): return [list(x) for x in q]
def liste():
    bois=[[B,.12],[P_,.25],[T,0]]; bf=[[B,.12],[M,.35],[T,0]]; cb=[[x,"#3F4744","#F1EADC"] for x in BO]; pi=[[S,.05],[S,.05]]; cp=w(("#CFC7B8","#DAD2C3"),("#A9AEAC","#B9BEBC"),("#D0A88A","#DDB9A0"))
    cu=w(("#B98A58","#F1EADC","#C9A06A","#C9543F"),("#8A5A3A","#7FA9A3","#8A6446","#F1EADC"),("#E2C08E","#E9B44C","#E0C79A","#F7F1E4"),("#6E6A66","#D9604F","#8E8A84","#F1EADC")); zu=[[B,.12],[T,0],[O,0],[T,0]]
    ze=[[S,.06],[S,.05],[S,.05],[E,.9],[E,.6]]; ce=w(("#D3CABA","#B4764F","#A9A59A","#3F7F7C","#BFE3E0"),("#A9AEAC","#8E9596","#8E9596","#35707E","#BFE0EA"),("#D8B498","#B4764F","#B08A70","#3F8078","#C6E6DE"))
    cl=lambda i,n,p,f,z,c: dict(id="cloture_"+i,nom=n,rayon="clotures",prix=p,fait=cloture(i),zones=z,couleurs=c,pose="cloture",jardin=True)
    pj=lambda *c:[list(x) for x in c]
    l=[
    d("banc_jardin","Banc de jardin",85,banc("bois"),bois,cb),d("banc_fer","Banc en fer forgé",110,banc("fer"),bf,w(("#A9774A","#3F4744"),("#EFE8DA","#4F7F62"),("#8A5A3A","#F1EADC"))),d("banc_pierre","Banc de pierre",100,banc("pierre"),pi,cp),d("banc_rondin","Banc rondin",50,banc("rondin"),[[B,.03]],w(("#9A7048",),("#7A5A44",))),
    d("chaise_fer","Chaise en fer forgé",40,chaise("bistrot"),[[P_,.3],[M,.35]],w(("#5F9A84","#5F9A84"),("#D9604F","#D9604F"),("#F1EADC","#F1EADC"),("#E9B44C","#E9B44C"),("#3F4744","#3F4744"))),d("chaise_guinguette","Chaise de guinguette",30,chaise("pliante"),bf,w(("#C08A58","#3F4744"),("#5F9A84","#5F9A84"),("#F1EADC","#F1EADC"),("#D9604F","#D9604F"))),d("fauteuil_lattes","Grand fauteuil à lattes",95,chaise("lattes"),bois,cb),
    d("fauteuil_osier","Fauteuil d'osier",130,osier(1),zu,cu),d("canape_osier","Canapé d'osier",220,osier(2),zu,cu),d("pouf_osier","Pouf d'osier",60,osier(0),zu,cu),d("transat","Transat",120,transat,[[B,.12],[T,0,0,1,2],[T,0]],w(("#B98A58","#F1EADC","#4F8FA0"),("#B98A58","#F1EADC","#D9604F"),("#8A5A3A","#F1EADC","#E9B44C"),("#EFE8DA","#F7F1E4","#7E9A6A"))),d("hamac_jardin","Hamac",140,hamac,[[B,.12],[T,0,0,1,3],[O,0],[T,0]],w(("#B98A58","#F1EADC","#D9B47A","#C9543F"),("#8A5A3A","#7FA9A3","#D9B47A","#F1EADC"),("#C98B50","#E9B44C","#D9B47A","#D9604F"))),d("balancelle","Balancelle",260,balancelle,[[B,.12],[T,0,0,1,3],[O,0],[T,0]],w(("#B98A58","#F1EADC","#D9B47A","#5F9A84"),("#EFE8DA","#F7F1E4","#D9B47A","#D9604F"),("#8A5A3A","#8FB0C0","#D9B47A","#F1EADC")),jardin=True),
    d("table_fer","Guéridon de jardin",60,table("bistrot"),[[P_,.3],[M,.35]],w(("#5F9A84","#5F9A84"),("#D9604F","#D9604F"),("#F1EADC","#F1EADC"),("#E9B44C","#E9B44C"),("#3F4744","#3F4744"))),d("table_jardin","Grande table de jardin",140,table("bois"),bois,cb),d("table_osier","Table basse d'osier",70,table("basse"),[[B,.12],[T,0],[O,0]],w(("#B98A58","#F1EADC","#C9A06A"),("#8A5A3A","#F1EADC","#8A6446"),("#E2C08E","#F1EADC","#E0C79A"),("#6E6A66","#F1EADC","#8E8A84"))),d("table_mosaique","Table en mosaïque",95,table("mosaique"),[[V,.5],[V,.5],[V,.5],[V,.5],[M,.35]],w(("#4F9296","#F1EADC","#E9B44C","#D9604F","#3F4744"),("#4F7FB0","#F1EADC","#8FC3BA","#E9B44C","#3F4744"),("#C97F8E","#F6E9DD","#7E9A6A","#E9B44C","#3F4744"))),d("table_piquenique","Table de pique-nique",150,table("piquenique"),bois,cb,jardin=True),
    d("parasol","Parasol",90,parasol("petit"),[[B,.12],[T,0],[S,.05],[T,0]],w(("#C08A58","#F1EADC","#B9B2A6","#F1EADC"),("#C08A58","#D9604F","#B9B2A6","#F6E6D0"),("#C08A58","#5F9A84","#B9B2A6","#F1EADC"),("#C08A58","#E9B44C","#B9B2A6","#F7F1E4")),jardin=True),d("grand_parasol","Grand parasol rayé",130,parasol("grand"),[[B,.12],[T,0,0,1,3],[S,.05],[T,0]],w(("#C08A58","#F7F1E4","#B9B2A6","#D9604F"),("#C08A58","#F7F1E4","#B9B2A6","#4F7FA0"),("#C08A58","#F7F1E4","#B9B2A6","#E9A53B")),jardin=True),
    d("barbecue","Barbecue",110,barbecue,[[B,.12],[V,.6],[M,.4]],w(("#B98A58","#3A3E40","#8E9596"),("#B98A58","#C9543F","#8E9596"),("#B98A58","#5F9A84","#8E9596"))),d("brasero","Brasero",130,brasero,[[M,.25],[B,0],[0,0,3.2]],w(("#4A3A34","#6E4B36","#FFA445"),("#8A5A3A","#5A3E30","#FFA445"))),
    d("etang","Étang aux nénuphars",280,bassin("etang"),[[S,.06],[S,0],[S,0],[E,.9],[0,.1],[0,0],[0,0],[0,0]],w(("#B4AE9F","#B4AE9F","#B4AE9F","#35736A","#6FA84E","#F6B9CB","#F2C84A","#A8794A"),("#8E9596","#8E9596","#8E9596","#2F6B78","#7FAE58","#FBF3EA","#F2C84A","#8A5A3A")),jardin=True),d("bassin_rond","Bassin de pierre",200,bassin("rond"),[[S,.06],[S,.05],[S,.05],[E,.9,0,5,0],[E,.6]],ce,jardin=True),d("fontaine_vasques","Fontaine à vasques",340,fontaine("vasques"),ze,ce),d("fontaine_murale","Fontaine au mur",220,fontaine("mur"),ze,ce),d("fontaine_bambou","Fontaine de bambou",120,fontaine("bambou"),[[S,.06],[P_,.2],[S,0],[E,.9],[E,.6]],w(("#A9A59A","#C9B45F","#A9A59A","#3F7F7C","#BFE3E0"),("#8E9596","#8FA04E","#8E9596","#35707E","#BFE0EA"))),d("bain_oiseaux","Bain d'oiseaux",80,bain_oiseaux,[[S,.06],[P_,.05],[P_,.1],[E,.9]],w(("#D3CABA","#D9604F","#EE9A2A","#3F7F7C"),("#A9AEAC","#4F7FB0","#EE9A2A","#35707E"),("#C9764F","#F2C23A","#C9543F","#3F8078"))),
    d("piscine","Pataugeoire",70,piscine,[[V,.4],[V,.4],[V,.4],[E,.9],[V,.3],[V,.5]],w(("#4FA3C8","#F7F1E4","#F6CF3A","#3F9FB8","#EE8A2C","#2A2A30"),("#EE7F9A","#F7F1E4","#F6CF3A","#3F9FB8","#EE8A2C","#2A2A30"),("#7EB86A","#F6CF3A","#FBF5EA","#3F9FB8","#EE8A2C","#2A2A30"))),d("puits","Puits à souhaits",320,puits,[[S,.05],[B,.06],[B,.05],[E,.8],[O,0]],w(("#BDB4A4","#8A5A3A","#A9563F","#2F5F68","#C9A06A"),("#9AA0A0","#A9774A","#5F6E7A","#2F5F68","#C9A06A")),jardin=True),
    d("cabane_jardin","Cabane de jardin",380,abri,[[B,.05],[B,.05],[P_,.1],[V,.8],[M,.5],[S,.03]],w(("#A8794A","#8A5A3A","#F1EADC","#7FA0A8","#C9A15B","#7A5A50"),("#8FB0A8","#F1EADC","#F1EADC","#7FA0A8","#C9A15B","#6E6A72"),("#C9604A","#F1EADC","#F1EADC","#7FA0A8","#C9A15B","#5A5E66"),("#EFE4CE","#5F9A84","#5F9A84","#7FA0A8","#C9A15B","#A9563F")),jardin=True),d("tonnelle","Tonnelle fleurie",420,tonnelle,[[B,.08],[0,0],[0,0],[0,0]],w(("#F4EFE4","#5F9444","#9A78D0","#F0E6B0"),("#A9774A","#5F9444","#E87F9C","#F6D070"),("#6E8F8A","#6E9A48","#FBF1E8","#F6D070")),jardin=True),d("mini_serre","Petite serre",110,serre,[[B,.08],[0,0],[0,0],[0,0],[S,0]],w(("#F1EADC","#6FA648","#DE402C","#C49A6C","#6E4B36"),("#5F9A84","#6FA648","#F0A030","#C49A6C","#6E4B36"))),
    d("niche_chat","Maisonnette de chat",130,cabane_chat,[[B,.06],[S,.03],[P_,.1],[T,0]],w(("#C08A58","#7A5A50","#F1EADC","#E9D3B4"),("#8FB0C0","#5A5E66","#F1EADC","#F1EADC"),("#C9604A","#5A5E66","#F1EADC","#F1EADC"),("#EFE4CE","#A9563F","#5F9A84","#D9B47A")),chats=True),d("parcours_bois","Parcours de rondins",190,passerelle,[[B,.03],[B,.08],[O,0],[K,0]],w(("#8A6446","#C98B50","#D9B47A","#C9543F"),("#A98660","#E2C08E","#D9B47A","#4F9296")),chats=True,jardin=True),d("mirador","Mirador des chats",170,plateforme,[[B,.08],[T,0]],w(("#B98A58","#F1EADC"),("#8A5A3A","#7FA9A3"),("#EFE8DA","#E9A9B8"),("#5F9A84","#F1EADC")),chats=True,jardin=True),d("caisse_douillette","Caisse douillette",35,caisse,[[B,.05],[T,0],[T,0,0,2,3],[T,0]],w(("#C9A06A","#F1EADC","#D9604F","#F7F1E4"),("#A9774A","#E9D3B4","#4F7FA0","#F7F1E4"),("#EFE8DA","#F1EADC","#7E9A6A","#F7F1E4")),chats=True),d("carre_sable","Bac à sable",60,bac_sable,[[B,.06],[S,0],[V,.4],[V,.3]],w(("#C08A58","#EBD3A4","#D9604F","#E9B44C"),("#8FB0C0","#EBD3A4","#E9B44C","#D9604F")),chats=True),
    d("pont_bois","Petit pont",150,pont,[[B,.08],[P_,.2]],w(("#B98A58","#B4483A"),("#C08A58","#F1EADC"),("#8A5A3A","#8A5A3A")),jardin=True),d("balancoire","Balançoire",140,balancoire,[[B,.08],[P_,.25],[O,0]],w(("#B98A58","#D9604F","#D9B47A"),("#EFE8DA","#4F7FA0","#D9B47A"),("#8A5A3A","#E9B44C","#D9B47A")),jardin=True),d("etendoir","Linge au soleil",80,linge,[[B,.06],[T,0],[T,0,0,1,1],[T,0,0,3,1],[P_,0]],w(("#A9774A","#FBF7EC","#8FB0C8","#E9A9B8","#F1EADC"),("#8A5A3A","#FBF7EC","#E9B44C","#7FA9A3","#F1EADC")),jardin=True),
    d("brouette","Brouette",60,brouette(False),[[P_,.2],[B,.08],[P_,.1],[P_,0],[P_,.1]],w(("#5F9A84","#A9774A","#3F4744","#5F9A84","#5F9A84"),("#C9543F","#A9774A","#3F4744","#C9543F","#C9543F"))),d("brouette_fleurie","Brouette fleurie",90,brouette(True),[[P_,.2],[B,.08],[P_,.1],[P_,0],[S,0],[0,0],[0,0],[0,0]],w(("#5F9A84","#A9774A","#3F4744","#5F9A84","#6E4B36","#5C9450","#E5483C","#F9D08A"),("#C9A06A","#8A5A3A","#5A4A40","#C9A06A","#6E4B36","#5C9450","#F08FB0","#FBE3EA"))),d("arrosoir","Arrosoir",25,arrosoir,[[M,.35],[M,.4]],w(("#8FA6A2","#7E9490"),("#5F9A84","#5F9A84"),("#C9764F","#B4653F"),("#E9B44C","#D9A43B"))),
    d("nichoir","Nichoir",50,nichoir("nichoir"),[[B,.06],[P_,.15],[P_,.15],[P_,.05],[P_,.1]],w(("#A9774A","#D9604F","#F1EADC","#4F7FB0","#3A2E2A"),("#A9774A","#8FC3BA","#C9604A","#E9A53B","#3A2E2A"),("#8A5A3A","#F1EADC","#5F9A84","#D9604F","#3A2E2A"))),d("mangeoire","Mangeoire à oiseaux",55,nichoir("mangeoire"),[[B,.06],[B,.08],[P_,.15],[P_,.05],[P_,.1]],w(("#8A5A3A","#C08A58","#A9563F","#D9604F","#E9C27C"),("#A9774A","#E2C08E","#5F9A84","#4F7FB0","#E9C27C"))),d("boite_lettres","Boîte aux lettres",60,boite_lettres,[[B,.06],[V,.4],[V,.4],[P_,0]],w(("#A9774A","#D9604F","#F1EADC","#4A2A26"),("#F1EADC","#4F7FA0","#D9604F","#26343F"),("#8A5A3A","#5F9A84","#E9B44C","#24382F"))),
    d("nain","Petit jardinier",35,nain,[[P_,.15],[P_,.15],[P_,.1],[P_,.1],[P_,.15],[P_,.1]],w(("#4F7FA0","#D9604F","#FBF7EC","#EBB48C","#3A2E2A","#A9774A"),("#7E9A6A","#E9A53B","#EFE4CE","#EBB48C","#3A2E2A","#A9774A"),("#D9604F","#5F9A84","#FBF7EC","#EBB48C","#3A2E2A","#A9774A"))),d("statue_chat_pierre","Statue de chat en pierre",120,statue("chat"),pi,cp),d("boule_miroir","Boule au jardin",70,statue("boule"),[[S,.05],[M,.95]],w(("#D3CABA","#7FB0C8"),("#A9AEAC","#C98AA8"),("#D3CABA","#D9B45A"))),d("cadran_solaire","Cadran solaire",85,statue("cadran"),[[S,.05],[M,.6]],w(("#D3CABA","#A9854A"),("#A9AEAC","#5F8A7E"))),d("colonne","Colonne de pierre",65,statue("colonne"),pi,cp),d("moulin_vent","Moulin à vent",20,moulin,[[B,.06],[V,.3],[V,.3],[V,.3],[P_,.2]],w(("#A9774A","#D9604F","#F6CF3A","#4F9FB8","#F1EADC"),("#F1EADC","#EE8FB0","#8FC3BA","#F6CF3A","#D9604F"))),
    d("gros_rocher","Gros rocher",45,rochers("gros"),[[S,.04],[0,0]],w(("#B4AE9F","#7FA648"),("#8E9596","#6E9A3C"),("#C9A98A","#7FA648"))),d("rochers","Rochers",55,rochers("groupe"),[[S,.04],[0,0]],w(("#B4AE9F","#7FA648"),("#8E9596","#6E9A3C"),("#C9A98A","#7FA648"))),d("rocher_plat","Pierre au soleil",40,rochers("plat"),[[S,.04],[0,0]],w(("#C4BCAA","#7FA648"),("#9AA0A0","#6E9A3C"),("#D0AE8C","#7FA648")),chaud=True),d("pas_japonais","Pas japonais",8,dalle,[[S,.04]],w(("#C4BCAA",),("#9AA0A0",),("#C99A7C",))),d("buches","Tas de bûches",55,buches,[[B,.02],[B,.02]],w(("#8A6446","#DDB98A"),("#EDE6DA","#E2C496"))),
    d("borne","Borne lumineuse",35,lampe_j("borne"),[[M,.3],[0,.2,2.6]],w(("#3F4744","#FFE0A8"),("#8E9596","#FFE0A8"),("#8A5A3A","#FFE0A8"))),d("lampe_solaire","Petite lampe solaire",15,lampe_j("solaire"),[[M,.3],[0,.2,2.6]],w(("#3F4744","#FFE0A8"),("#B98A58","#FFE0A8"))),d("reverbere","Réverbère",150,lampe_j("lampadaire"),[[M,.35],[0,.2,2.4]],w(("#3A4442","#FFE3B0"),("#4F7F62","#FFE3B0"),("#F1EADC","#FFE3B0"))),d("lanterne_pierre","Lanterne de pierre",110,lampe_j("pierre"),[[S,0],[0,.1,2.2],[S,.05]],w(("#B4AE9F","#FFDC9A","#B4AE9F"),("#8E9596","#FFDC9A","#8E9596"))),
    d("lampions","Lampions",120,lampe_j("lampions"),[[B,.08],[T,0,1.3],[S,.03],[T,0,1.3],[T,0,1.3]],w(("#A9774A","#F6C46A","#6E6A62","#EE8A6A","#F3E2B8"),("#F1EADC","#EE8FB0","#8E9596","#8FC3BA","#F6E3A0"),("#8A5A3A","#F7F1E4","#6E6A62","#F7F1E4","#F7F1E4")),jardin=True),d("guinguette","Guirlande de guinguette",95,lampe_j("guinguette"),[[B,.06],[0,.2,3.0]],w(("#8A5A3A","#FFDC9A"),("#3F4744","#FFC890")),jardin=True),d("torche","Torche de jardin",40,lampe_j("torche"),[[P_,.1],[0,0,3.2],[O,0]],w(("#B99A54","#FFB04A","#A9774A"),("#6E4B36","#FFB04A","#4A3A34"))),d("lanterne_anse","Lanterne à anse",18,lampe_j("photophore"),[[M,.4],[0,0,3.2],[V,.8],[0,0]],w(("#C9A15B","#FFC46A","#A9CFC4","#F6EEDC"),("#4A3A34","#FFC46A","#E9A9B8","#F6EEDC")),"dessus"),d("champignons","Champignons lumineux",45,lampe_j("champignons"),[[P_,0],[V,.3,1.1],[P_,.1],[P_,0,.5]],w(("#F1EADC","#E0563F","#FBF5EA","#F6EAD0"),("#F1EADC","#8E7FD0","#FBF5EA","#F0E6F6"))),
    cl("piquets","Piquets blancs",0,None,[[P_,.12]],w(("#F6F1E6",),("#B98A58",),("#8FB0C0",),("#5F9A84",))),cl("planches","Palissade",120,None,[[B,.05],[B,.05]],w(("#B98A58","#A9774A"),("#8A5A3A","#7A4E32"),("#A9B0A8","#969E96"),("#F1EADC","#F1EADC"),("#5F8A7E","#54796E"))),cl("lattes","Lattes à l'horizontale",180,None,[[B,.08],[B,.08]],w(("#C99A62","#4A4642"),("#8A5A3A","#3F3A36"),("#6E6A66","#4A4642"))),cl("treillage","Treillage fleuri",220,None,[[P_,.1],[P_,.1],[0,0],[0,0],[0,0]],w(("#F4EFE4","#F4EFE4","#5F9444","#E87F9C","#F6D070"),("#A9774A","#8A5A3A","#5F9444","#FBF1E8","#F6D070"),("#6E8F8A","#6E8F8A","#6E9A48","#9A78D0","#F0E6B0"))),cl("ganivelle","Ganivelles",70,None,[[B,.02],[M,.2]],w(("#A98A68","#6E6A62"),("#C9B08A","#6E6A62"))),
    cl("bambou","Bambous",140,None,[[P_,.15],[O,0]],w(("#CDB867","#5A4636"),("#9FAE5A","#5A4636"),("#8A6446","#3A2E28"))),cl("brique","Muret de brique",200,None,[[S,.03],[S,0],[S,.05]],w(("#B9644A","#CFC3AE","#D9CDB8"),("#EFE4D0","#D9CDB8","#C9764F"),("#8E4A3C","#B4AE9F","#A9AEAC"))),cl("pierre","Muret de pierre",240,None,[[S,.03],[S,0],[S,.04],[0,0],[0,0]],w(("#C4B8A0","#7E7464","#D3CABA","#7FA648","#F6CF3A"),("#9AA0A0","#5F6668","#B4BABA","#6E9A3C","#F6CF3A"),("#D0A98A","#8A6A54","#DDBFA4","#7FA648","#F6CF3A"))),cl("fer","Grille en fer forgé",260,None,[[M,.35]],w(("#3A4442",),("#F1EADC",),("#4F7F62",),("#6E5040",))),
    cl("haie","Haie taillée",160,None,[[0,0],[S,0],[0,0],[0,0],[0,0]],w(("#6E4B36","#6E4B36","#5B8A42","#F3EFE0","#F0C24A"),("#6E4B36","#6E4B36","#7FA54A","#F3EFE0","#F0C24A"),("#6E4B36","#6E4B36","#9A4A3C","#F3EFE0","#F0C24A"))),cl("haie_fleurie","Haie en fleurs",240,None,[[0,0],[S,0],[0,0],[0,0],[0,0]],w(("#6E4B36","#6E4B36","#5F9444","#F2A0B4","#F6D070"),("#6E4B36","#6E4B36","#5F9444","#FBF1E8","#F6D070"),("#6E4B36","#6E4B36","#6E9A48","#F2C23A","#F6E6B0"))),
    dict(id="toit",nom="Toit",rayon="facade",prix=0,fait=toit,zones=[[S,.05],[P_,.12],[M,.3]],couleurs=[["#A9563F","#F1EADC","#8E9596"]],pose="toit",jardin=True)]
    eau_=("etang","bassin_rond","fontaine_vasques","fontaine_murale","fontaine_bambou","bain_oiseaux","piscine","puits","pont_bois"); lum=("borne","lampe_solaire","reverbere","lanterne_pierre","lampions","guinguette","torche","lanterne_anse","champignons","brasero"); jeux=("niche_chat","parcours_bois","mirador","caisse_douillette","carre_sable","balancoire","moulin_vent","buches","rocher_plat"); salon=("banc_","chaise_","fauteuil_","canape_","pouf_","transat","hamac","balancelle","table_","parasol","grand_parasol","barbecue")
    for q in l:
        if q["rayon"]=="dehors": q["rayon"]="eau" if q["id"] in eau_ else "lueurs" if q["id"] in lum else "jeux_dehors" if q["id"] in jeux else "salon_jardin" if q["id"].startswith(salon) else "decors_jardin"
    return l
