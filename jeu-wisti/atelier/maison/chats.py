"""Tout pour les chats : arbres, griffoirs, paniers, étagères à grimper, jeux, gamelles."""
from formes import *
from plantes import feuille
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
# zones : 0 bois, 1 peluche, 2 corde, 3 coussin, 4 accent, 5 accent 2
def corde(m,x,y0,z,y1,r=.045,zone=2):
    """Un poteau entouré de corde : on voit chaque tour."""
    n=max(4,int((y1-y0)/.022)); q=[]; [q.extend([(r*.90,y0+(y1-y0)*i/n),(r,y0+(y1-y0)*(i+.5)/n)]) for i in range(n)]; q.append((r*.90,y1)); f=tourne(q,zone,14); f.uv=np.stack([f.uv[:,1]*6,f.uv[:,0]*.4],1); f.ar=np.tile(np.repeat([0,.5],15),n+1)[:len(f.p)]; m(f,x,0,z); m.corps(x-r,y0,z-r,x+r,y1,z+r,genre="corde",vide=True)
def plateau(m,x,y,z,l,e,ep=.035,zone=1,rond=False):
    """Une planche couverte de peluche ; le chat s'y pose."""
    if rond: m(tourne(arrondi([(0,0),(l/2,0),(l/2,ep),(0,ep)],ep*.45,3),zone,30),x,y-ep,z)
    else: m(boite(l,ep,e,zone,ep*.42,3,pas=.10),x,y-ep/2,z)
    k=.36 if rond else .47; m.corps(x-l/2*(.9 if rond else 1),y-ep,z-e/2*(.9 if rond else 1),x+l/2*(.9 if rond else 1),y,z+e/2*(.9 if rond else 1)); m.place("mou",y,x-l*k,z-e*k,x+l*k,z+e*k)
def niche(m,x,y,z,l,h,e,zone=1,trou=.105,cote="z"):
    """Une boîte de peluche avec une entrée ronde."""
    a=np.linspace(0,2*math.pi,32,endpoint=False); W,H=l/2,h/2; Q=[]
    for t in a: c,s=math.cos(t),math.sin(t); k=min(W/max(abs(c),1e-6),H/max(abs(s),1e-6)); Q.append((c*k,s*k))
    Q=np.array(Q); R=np.stack([np.cos(a)*trou,np.sin(a)*trou-.01],1); n=32; F=[]; f0=tour(0,0) if cote=="z" else tour(0,90); d=(e if cote=="z" else l)/2; P=np.concatenate([np.concatenate([q,np.full((n,1),w)],1) for q,w in((Q,d),(R,d),(R,d-.025),(Q*.94,d-.025))])
    for g in(0,1,2):
        for i in range(n): j=(i+1)%n; F+=[(g*n+i,(g+1)*n+j,(g+1)*n+i),(g*n+i,g*n+j,(g+1)*n+j)]
    f=Forme(P,F,P[:,:2],zone); no=f.normales(); f.t=f.t if no[:n,2].mean()>0 else f.t[:,::-1]; m(f,x,y+h/2,z,f0)
    for q in((x-l/2,y,z-e/2,x-l/2+.02,y+h,z+e/2),(x+l/2-.02,y,z-e/2,x+l/2,y+h,z+e/2),(x-l/2,y,z-e/2,x+l/2,y+.02,z+e/2),(x-l/2,y+h-.02,z-e/2,x+l/2,y+h,z+e/2),(x-l/2,y,z-e/2,x+l/2,y+h,z-e/2+.02)): m.planche(*q,zone,.008)
    m(tube([(math.cos(t)*(trou+.006),math.sin(t)*(trou+.006)-.01,d+.002) for t in a],.010,4,7,True),x,y+h/2,z,f0); m.corps(x-l/2,y,z-e/2,x+l/2,y+h,z+e/2); m.place("nid",y+.02,x-l/2+.03,z-e/2+.03,x+l/2-.03,z+e/2-.03,entree=cote)
def panier(m,x,y,z,r,zone=1,dedans=3,h=.10):
    m(tourne([(0,0),(r*.80,0),(r*.97,h*.35),(r,h*.70),(r*.94,h),(r*.84,h*.92),(r*.78,h*.45),(r*.60,h*.32),(0,h*.36)],zone,34),x,y,z); m(tourne([(r*.74,h*.34),(r*.66,h*.52),(0,h*.58)],dedans,26),x,y,z); m.place("mou",y+h*.55,x-r*.62,z-r*.62,x+r*.62,z+r*.62); m.corps(x-r*.85,y,z-r*.85,x+r*.85,y+h*.55,z+r*.85)
def pompon(m,x,y0,z,l,zone=4): m(tube([(x,y0,z),(x+.004,y0-l*.5,z+.002),(x,y0-l,z)],.0022,2,5)); m(boule(.024,zone,14,10),x,y0-l-.02,z)
def arbre(genre):
    def f():
        m=Meuble()
        if genre=="petit": plateau(m,0,.04,0,.46,.46,.04); corde(m,0,.04,0,.52); plateau(m,0,.56,0,.40,.36); pompon(m,.16,.525,.14,.16)
        elif genre=="moyen": plateau(m,0,.045,0,.56,.46,.045); corde(m,-.18,.045,-.12,.44); corde(m,.18,.045,-.12,1.02); corde(m,-.18,.045,.12,.44) ; niche(m,-.06,.44,0,.40,.30,.40); m.f and plateau(m,-.06,.775,0,.42,.42); corde(m,-.18,.775,-.10,1.02); plateau(m,.03,1.06,-.08,.50,.34); panier(m,.10,1.06,-.08,.20); pompon(m,-.19,1.03,.05,.14)
        elif genre=="grand":
            plateau(m,0,.05,0,.72,.52,.05); corde(m,-.27,.05,-.17,1.36); corde(m,.27,.05,-.17,1.62); corde(m,.27,.05,.16,.56); corde(m,-.27,.05,.16,.34); plateau(m,-.18,.37,.02,.36,.46); niche(m,.17,.56,-.02,.36,.30,.40); plateau(m,.17,.895,-.02,.38,.42); corde(m,.05,.895,-.14,1.36); plateau(m,-.14,1.13,-.10,.36,.34); [m.f] ; plateau(m,-.12,1.40,-.12,.44,.36); panier(m,-.14,1.40,-.12,.19); plateau(m,.22,1.66,-.13,.40,.36); m(tube([(.27,1.10,.10),(.27,.93,.10)],.003,2,5)); pompon(m,.02,1.095,.05,.15); pompon(m,-.30,.335,.20,.12,5)
        elif genre=="bois":
            m(cylindre(.26,.05,0,36,.012),0,0,0); p=courbe([(0,.04,0),(.03,.35,.01),(-.04,.75,0),(.02,1.18,-.02),(.0,1.36,-.02)],7); m(tube(p,np.linspace(.048,.026,len(p)),0,12)); [m(tube(courbe([p[i],p[i]+(dx*.5,.05,dz*.5),(dx+p[i][0],p[i][1]+dy,dz+p[i][2])],5),[.026]*4+[.02]*7,0,10)) for i,dx,dy,dz in((8,.24,.12,.05),(14,-.25,.10,.06),(20,.22,.12,-.04))]; f=[(.27,.53,.05),(-.29,.86,.06),(.25,1.17,-.06)]
            for x,y,z in f: m(cylindre(.19,.022,0,32,.006),x,y-.022,z); m(tourne([(.175,0),(.175,.018),(.15,.028),(0,.028)],1,28),x,y,z); m.place("mou",y+.028,x-.135,z-.135,x+.135,z+.135) ; m.corps(x-.16,y-.022,z-.16,x+.16,y+.028,z+.16)
            panier(m,0,1.37,-.02,.21,1,3,.09); corde(m,0,.0,0,.0+.30,.056); m.corps(-.2,0,-.2,.2,.05,.2); m.corps(-.05,.05,-.05,.05,1.36,.05); [m(feuille(p[-6+j],a,20,.13,.07,50,4,5)) for j,a in((0,60),(1,190),(2,310),(3,120))]
        elif genre=="cactus":
            plateau(m,0,.04,0,.48,.48,.04,1,True)
            for q,r in(([(0,.04,0),(0,.5,0),(0,.92,0),(0,.99,0)],.062),([(.05,.40,0),(.16,.42,0),(.20,.50,0),(.20,.72,0),(.20,.75,0)],.045),([(-.05,.56,0),(-.15,.58,0),(-.19,.66,0),(-.19,.84,0),(-.19,.87,0)],.040)): q=courbe(q,16); f=tube(q,[r*(1-.10*(i%2))*(1 if i<len(q)-1 else .3) for i in range(len(q))],2,14); f.ar[:]=0; m(f)
            for (x,y),g in zip(((0,1.0),(.20,.76),(-.19,.88)),(.10,.07,.07)): [m(feuille((x,y,0),a,40,g*.7,g*.55,30,4,4)) for a in range(0,360,45)]; m(boule(g*.22,5,10,8),x,y+.012,0)
            m.corps(-.06,.04,-.06,.06,.98,.06,genre="corde",vide=True); m.corps(-.05,.04,-.05,.05,.98,.05)
        elif genre=="fleur":
            plateau(m,0,.04,0,.52,.52,.04,1,True); corde(m,0,.04,0,.62,.05)
            for k in range(8): a=k*math.pi/4; m(boite(.19,.05,.15,4,.024,3),math.sin(a)*.24,.66,math.cos(a)*.24,tour(-14,math.degrees(a)))
            m(tourne(arrondi([(0,0),(.20,0),(.20,.05),(0,.05)],.02,3),3,30),0,.63,0); m.corps(-.22,.62,-.22,.22,.68,.22); m.place("mou",.68,-.19,-.19,.19,.19); [m(feuille((0,.25+.12*i,0),a,30,.20,.11,55,5,6)) for i,a in enumerate((70,250))]
        elif genre=="chateau":
            plateau(m,0,.05,0,.80,.50,.05); niche(m,-.18,.05,0,.40,.36,.42); niche(m,.24,.05,-.02,.28,.62,.38,1,.09); plateau(m,-.18,.445,0,.42,.44); plateau(m,.24,.705,-.02,.32,.42); corde(m,-.32,.445,-.14,1.02); corde(m,.18,.705,-.14,1.02); plateau(m,-.10,1.06,-.10,.60,.34)
            for x,y in((-.34,1.06),(.14,1.06)): m(tourne([(.085,0),(.085,.16),(0,.16)],1,18),x,y,-.19); m(tourne([(.11,0),(0,.19)],4,18),x,y+.16,-.19); m(plaque([(0,0),(.10,.025),(0,.05)],.004,5,.001),x,y+.36,-.19); m(tube([(x,y+.33,-.19),(x,y+.42,-.19)],.003,0,5))
            [m.planche(x-.025,.48,.20,x+.025,.53,.225,1,.006) for x in np.arange(-.36,.02,.09)]
        return m
    return f
def griffoir(genre):
    def f():
        m=Meuble()
        if genre=="poteau": plateau(m,0,.04,0,.42,.42,.04); corde(m,0,.04,0,.66,.05); m(tourne(arrondi([(0,0),(.07,0),(.07,.03),(0,.03)],.012,2),1,22),0,.66,0); pompon(m,.055,.67,.0,.14); m.boites[-1]["vide"]=False
        elif genre=="planche": 
            R=tour(0,0); m.planche(-.15,0,-.30,.15,.02,.30,0,.006); q=boite(.24,.03,.60,2,.010,2,pas=.03); a=q.p; a[:,1]+=.03+(a[:,2]*-.42+.12); q.uv=q.uv[:,::-1]*np.array([1,3]); m(q); m.planche(-.12,.02,-.30,.12,.25,-.27,0,.005); m.corps(-.15,0,-.30,.15,.10,.30); m.corps(-.12,.0,-.30,.12,.27,-.10)
        elif genre=="vague": x=np.linspace(-.40,.40,40); h=.09+.055*np.cos(x*14.5)+.10*np.abs(x)/.4; q=[(a,b) for a,b in zip(x,h)]+[(.40,0),(-.40,0)]; f=plaque(q,.26,2,.006,0); m(f); m.corps(-.40,0,-.13,.40,.10,.13); m.place("dur",.10,-.17,-.12,.17,.12)
        elif genre=="arche": 
            q=[(math.cos(a)*.23,math.sin(a)*.34) for a in np.linspace(0,math.pi,40)]; m.planche(-.28,0,-.17,.28,.03,.17,0,.008); m(tube([(x,y+.03,0) for x,y in q],[.040*(.93+.07*(i%2)) for i in range(40)],2,12)); m(tourne([(0,0),(.012,0),(.014,.008),(0,.02)],4,10),0,.30,0); pompon(m,0,.335,0,.10); m.corps(-.28,0,-.17,.28,.03,.17); [m.corps(s*.23-.04,.03,-.04,s*.23+.04,.25,.04,genre="corde") for s in(-1,1)]
        elif genre=="tonneau": 
            m(tourne([(.0,0),(.19,0),(.20,.01),(.20,.03),(0,.03)],1,30)); corde(m,0,.02,0,.40,.20); m(tourne(arrondi([(0,.40),(.205,.40),(.205,.44),(0,.44)],.015,3),1,30)); m(tube([(math.cos(a)*.09,math.sin(a)*.09+.20,.203) for a in np.linspace(0,2*math.pi,28,endpoint=False)],.010,1,7,True)); q=[(math.cos(a)*.088,math.sin(a)*.088) for a in np.linspace(0,2*math.pi,28,endpoint=False)]; m(plaque(q,.004,4,.001),0,.20,.200); m.boites.pop(); m.corps(-.19,0,-.19,.19,.44,.19,genre="corde"); m.place("mou",.44,-.17,-.17,.17,.17)
        elif genre=="mural": m.planche(-.13,0,0,.13,.62,.018,0,.008); q=boite(.20,.56,.02,2,.006,1,pas=.04); q.uv=q.uv*np.array([3,1]); m(q,0,.31,.022); m.corps(-.13,0,0,.13,.62,.035,genre="corde")
        return m
    return f
def couchage(genre):
    def f():
        m=Meuble()
        if genre=="panier": m(tourne([(0,0),(.235,0),(.265,.05),(.270,.13),(.255,.15),(.240,.13),(.225,.04),(0,.03)],0,40)); m(coussin(.42,.09,.42,3,10,.35,.02,.01,3),0,.075,0); m.f[-1].p[:,[0,2]]*=np.minimum(1,.205/np.maximum(np.hypot(m.f[-1].p[:,0],m.f[-1].p[:,2]),1e-6))[:,None]; m.place("mou",.115,-.18,-.18,.18,.18); m.corps(-.24,0,-.24,.24,.11,.24); m.plus["cylindre"]=True
        elif genre=="donut": m(tube([(math.cos(a)*.21,.075,math.sin(a)*.21) for a in np.linspace(0,2*math.pi,36,endpoint=False)],.075,1,16,True)); m(tourne([(.19,.02),(.16,.055),(0,.065)],3,28)); m.place("mou",.068,-.18,-.18,.18,.18); m.corps(-.24,0,-.24,.24,.065,.24)
        elif genre=="igloo":
            def s(u,v): a=u*2*np.pi; b=v*np.pi/2; k=np.cos(b)**.72; return np.sin(a)*.26*k,.02+.36*np.sin(b),np.cos(a)*.26*k
            f=nappe(s,48,18,1,True,1.6,.6); q=f.p[f.t].mean(1); k=(q[:,2]>0)&(np.hypot(q[:,0],q[:,1]-.12)<.115); f.t=f.t[~k]; o=len(f.p)//2; m(f); f.p[o:]-=0; m(tube([(math.cos(a)*.118,.125+math.sin(a)*.112,.245-.30*max(0,math.sin(a)*.112+.02)**1.0*.55-.25*(math.cos(a)*.118)**2/.1*.3) for a in np.linspace(0,2*math.pi,36,endpoint=False)],.014,4,8,True)); m(tourne([(0,0),(.25,0),(.26,.02),(.22,.045),(0,.05)],3,32)); [m(plaque([(-.05,0),(.05,0),(.012,.085),(-.012,.085)],.026,1,.010),s_*.10,.335,.02,tour(0,0,-s_*18)) for s_ in(-1,1)]; m.place("nid",.05,-.18,-.18,.18,.18,entree="z"); m.corps(-.24,0,-.24,.24,.36,.24)
        elif genre=="nuage": q=[]; [q.extend([(math.cos(b)*r+x,math.sin(b)*r+z) for b in np.linspace(a0,a1,9)[:-1]]) for x,z,r,a0,a1 in((.20,.06,.13,-1.2,1.3),(.05,.16,.14,.2,2.4),(-.13,.12,.12,.9,3.2),(-.22,-.02,.11,1.8,4.4),(-.07,-.13,.12,3.4,5.6),(.12,-.11,.12,4.0,6.3))]; f=plaque(q,.12,1,.045); m(f,0,.06,0,tour(-90)); m.place("mou",.115,-.19,-.17,.19,.17); m.corps(-.26,0,-.20,.26,.11,.20)
        elif genre=="tipi":
            H=.86; a=[math.pi/4+i*math.pi/2 for i in range(4)]; R=.38; [m(tube([(math.cos(b)*R,0,math.sin(b)*R),(-math.cos(b)*R*.16,H+.10,-math.sin(b)*R*.16)],.010,0,8)) for b in a]; k=.80
            for i in(1,2,3): p=lambda b,t:np.array((math.cos(b)*R*(1-1.10*t),H*t,math.sin(b)*R*(1-1.10*t))); A,B_=a[i],a[(i+1)%4]; m(nappe(lambda u,v,A=A,B_=B_:tuple((p(A,0)[j]*(1-u)+p(B_,0)[j]*u)*(1-v*.86*1.10)+(H*v*.86 if j==1 else 0)-(np.sin(u*np.pi)*.02*(1-v)*(math.cos((A+(B_ if B_>A else B_+2*math.pi))/2),0,math.sin((A+(B_ if B_>A else B_+2*math.pi))/2))[j]) for j in range(3)),8,8,1,True,.5,.8))
            for s_ in(-1,1): m(nappe(lambda u,v:(s_*(R*.7071*(1-v*.95)-u*(R*.7071)*(1-v*.95)*(.42+.58*v)),H*v*.86,(R*.7071*(1-v*.95))+.012*np.sin(u*9)*(1-v)),8,8,1,True,.3,.8))
            f=boite(.48,.05,.48,3,.022,3,pas=.1); m(f,0,.027,0); m.place("nid",.052,-.18,-.18,.18,.18,entree="z"); m.corps(-.26,0,-.26,.26,.05,.26); [m(plaque([(-.030,0),(.030,0),(0,-.06)],.003,4+i%2,.001),x,H*.80-.02-.05*math.cos(x*8),.115+.02) for i,x in enumerate(np.linspace(-.07,.07,3))]
        elif genre=="hamac_sol":
            for s_ in(-1,1): m(tube([(s_*.24,.0,-.22),(s_*.24,.30,.0),(s_*.24,.0,.22)],.011,0,8)); m(tube([(s_*.24,.02,-.20),(s_*.24,.02,.20)],.008,0,7))
            m(tube([(-.24,.28,0),(.24,.28,0)],.0,0,4)); m.f.pop(); m(nappe(lambda u,v:((u-.5)*.47,.27-.13*(1-(2*u-1)**4)*(1-.35*(2*v-1)**2)*1.0+.04*np.abs(2*v-1)**2,(v-.5)*.38),14,12,3,True,.5,.4)); [m(tube([(s_*.235,.27,z*.17),(s_*.24,.29,0)],.004,2,5)) for s_ in(-1,1) for z in(-1,1)]; m.place("mou",.155,-.17,-.17,.17,.17); m.corps(-.24,0,-.2,.24,.14,.2,vide=True); [m.corps(s_*.24-.02,0,-.2,s_*.24+.02,.26,.2) for s_ in(-1,1)]
        elif genre=="lit": 
            m.planche(-.27,.05,-.20,.27,.08,.20,0,.006); [m.planche(-.28,.0,s_*.20-.012,.28,.26 if s_<0 else .13,s_*.20+.012,0,.010) for s_ in(-1,1)][:0]; m.planche(-.29,0,-.20,-.265,.27,.20,0,.010); m.planche(.265,0,-.20,.29,.16,.20,0,.010); m(coussin(.50,.09,.38,1,12,.10,0,.004,2),0,.12,0); m(oreiller(.13,.30,.06,3,10,.06,2),-.18,.175,0,tour(0,0,0)); m(nappe(lambda u,v:(-.02+u*.275,.170-.0+np.where(np.abs(v-.5)>.40,-(np.abs(v-.5)-.40)*.9,0)+.004*np.sin(u*20+v*9),(np.clip(v-.5,-.42,.42))*.46),16,18,4,True,.3,.5)); m.place("mou",.17,-.22,-.17,.24,.17); m.corps(-.29,0,-.2,.29,.165,.2)
        elif genre=="canape": 
            m(boite(.58,.10,.34,1,.03,3),0,.09,.01); m(boite(.60,.24,.09,1,.04,3),0,.20,-.15); [m(boite(.09,.17,.36,1,.04,3),s_*.27,.155,.0) for s_ in(-1,1)]; m(coussin(.44,.06,.29,3,10,.2,0,.004,3),0,.165,.02); [m(cylindre(.014,.045,0,10,.003,.018),x*.24,0,z*.13) for x in(-1,1) for z in(-1,1)]; m.place("mou",.195,-.21,-.12,.21,.16); m.corps(-.30,0,-.19,.30,.19,.18); m.corps(-.30,.19,-.19,.30,.32,-.11)
        elif genre=="maison": 
            l,h,e=.46,.34,.42; niche(m,0,.02,0,l,h,e,0,.11); [m(boite(.34,.02,e+.10,4,.005),s_*.135,h+.105,0,tour(0,0,-s_*38)) for s_ in(-1,1)]; [m(plaque([(-l/2,0),(l/2,0),(0,.18)],.018,0,.003),0,h+.018,z) for z in(-e/2+.01,e/2-.01)]; m(plaque([(math.cos(a)*r,math.sin(a)*r) for a,r in zip(np.linspace(0,2*math.pi,20,endpoint=False),[.026]*20)],.006,5,.001),0,h+.085,e/2+.004)
        return m
    return f
def murale(genre):
    def f():
        m=Meuble()
        if genre=="marche": m.planche(-.20,0,0,.20,.025,.30,0,.008); m(boite(.36,.014,.26,1,.006,2),0,.030,.15); [m(plaque([(0,0),(.18,0),(.02,-.10),(0,-.10)],.018,0,.004),x,0,0,tour(0,-90)) for x in(-.12,.12)]; m.corps(-.20,0,0,.20,.037,.30); m.place("mou",.037,-.18,.02,.18,.28)
        elif genre=="longue": m.planche(-.50,0,0,.50,.028,.30,0,.008); m(boite(.96,.014,.26,1,.006,2),0,.034,.15); [m(plaque([(0,0),(.18,0),(.02,-.11),(0,-.11)],.020,0,.004),x,0,0,tour(0,-90)) for x in(-.36,.36)]; m.corps(-.50,0,0,.50,.041,.30); [m.place("mou",.041,x-.22,.02,x+.22,.28) for x in(-.25,.25)]
        elif genre=="hamac": m.planche(-.24,.10,0,.24,.17,.02,0,.006); [m(tube(courbe([(s_*.22,.135,.01),(s_*.22,.10,.16),(s_*.22,.115,.33)],5),.011,0,8)) for s_ in(-1,1)]; m(nappe(lambda u,v:((u-.5)*.44,.105-.085*(1-(2*u-1)**4),.03+v*.30),14,8,3,True,.5,.3)); m.place("mou",.03,-.16,.03,.16,.32); m.corps(-.24,0,0,.24,.03,.33)
        elif genre=="niche": niche(m,0,0,.17,.40,.32,.34,0,.10); m.place("mou",.32,-.18,.02,.18,.32)
        elif genre=="pont": [m.planche(s_*.42-.10,0,0,s_*.42+.10,.025,.28,0,.008) for s_ in(-1,1)]; n=9; [m(boite(.055,.018,.25,0,.006),x,.010-.075*(1-(x/.33)**2),.14,tour(0,0,math.degrees(math.atan(2*.075*x/.1089)))) for x in np.linspace(-.29,.29,n)]; [m(tube([(x,.022-.075*(1-(x/.33)**2),z) for x in np.linspace(-.33,.33,12)],.005,2,6)) for z in(.03,.25)]; [m.corps(s_*.42-.10,0,0,s_*.42+.10,.025,.28) for s_ in(-1,1)]; m.corps(-.32,-.08,0,.32,-.03,.28); m.place("dur",-.045,-.20,.02,.20,.26)
        elif genre=="nuages": 
            for x,y in((-.42,0),(.02,.26),(.46,.52)): q=[(math.cos(b)*r+cx,math.sin(b)*r+cz) for cx,cz,r,a0,a1 in((.10,.06,.09,-1.5,1.2),(0,.12,.10,.3,2.8),(-.10,.06,.09,2.0,4.7)) for b in np.linspace(a0,a1,8)]; f=plaque([(a,-b) for a,b in q],.03,0,.010); m(f,x,y+.015,.10,tour(-90)); m(boite(.26,.012,.18,1,.005,2),x,y+.034,.13); m.corps(x-.18,y,0,x+.18,y+.04,.26); m.place("mou",y+.04,x-.17,.0,x+.17,.25)
        return m
    return f
def tunnel():
    m=Meuble(); f=nappe(lambda u,v:((u-.5)*1.0,.135+.128*np.sin(v*2*np.pi)*(1+.045*np.cos(u*2*np.pi*12)),.128*np.cos(v*2*np.pi)*(1+.045*np.cos(u*2*np.pi*12))),72,24,1,True,1.,.8); m(f); [m(tube([(s_*.5,.135+.130*math.sin(a),.130*math.cos(a)) for a in np.linspace(0,2*math.pi,28,endpoint=False)],.010,4,7,True)) for s_ in(-1,1)]; pompon(m,.47,.24,0,.05,5); m.corps(-.50,0,-.13,.50,.27,.13); m.place("nid",.012,-.35,-.10,.35,.10,entree="x"); return m
def fontaine(): m=Meuble(); m(tourne([(0,0),(.095,0),(.105,.02),(.105,.09),(.115,.11),(.108,.115),(.095,.10),(0,.095)],0,34)); m(tourne([(.095,.103),(0,.105)],5,28)); m(tourne([(.030,.10),(.022,.13),(.045,.155),(.040,.16),(0,.150)],4,20)); m(tourne([(.036,.155),(0,.168)],5,18)); m.corps(-.10,0,-.10,.10,.12,.10); m.plus["boire"]=True; return m
def gamelles(): m=Meuble(); m.planche(-.20,.07,-.10,.20,.095,.10,0,.010); [m.planche(s_*.17-.012,0,-.09,s_*.17+.012,.075,.09,0,.006) for s_ in(-1,1)]; [(m(tourne([(0,.045),(.045,.045),(.070,.090),(.080,.098),(.078,.103),(.066,.096),(.042,.055),(0,.055)],1,28),x,0,0),m(tourne([(.060,.083),(0,.086 if x<0 else .094)],2 if x<0 else 3,22),x,0,0)) for x in(-.095,.095)]; m.corps(-.20,0,-.10,.20,.10,.10); return m
def toilette_():
    m=Meuble(); l,h,e=.44,.40,.52; m(boite(l,.15,e,0,.035,3),0,.075,0); q=boite(l*.97,.26,e*.97,1,.05,4,pas=.08); a=q.p; k=np.clip((a[:,1]+.13)/.26,0,1); a[:,0]*=1-.10*k; a[:,2]*=1-.10*k; m(q,0,.27,0); c=[(math.cos(t)*.105,math.sin(t)*.105) for t in np.linspace(0,2*math.pi,32,endpoint=False)]; m(plaque(c,.02,2,.004),0,.23,e/2-.022,tour(-6)); m(tube([(x,y,0) for x,y in c],.010,0,7,True),0,.23,e/2-.012,tour(-6)); m(tube([(-.06,.395,0),(-.055,.43,0),(.055,.43,0),(.06,.395,0)],.009,0,8)); m.corps(-l/2,0,-e/2,l/2,.40,e/2); m.place("mou",.40,-.18,-.20,.18,.20); return m
def jeux(genre):
    def f():
        m=Meuble()
        if genre=="panier_jouets": m(tourne([(0,0),(.12,0),(.14,.13),(.150,.145),(.132,.14),(.112,.02),(0,.015)],0,30)); [m(boule(.035+.006*(i%2),1+i%4,16,10),math.sin(i*2.4)*.065,.10+.028*(i%3),math.cos(i*2.4)*.065) for i in range(8)]; m(tube([(.05,.10,0),(.17,.36,.05)],.004,0,6)); [m(feuille((.17,.36,.05),a,50,.11,.030,60,1+k%4,5,"lance")) for k,a in enumerate(range(0,360,60))]
        elif genre=="poisson": q=courbe([(-.15,.0),(-.06,.062),(.06,.066),(.15,.012),(.06,-.055),(-.06,-.055)],6,True)[:,:2]; f=plaque(q,.10,1,.046); m(f,0,.058,0,tour(0,0,0)); m(plaque(courbe([(0,.012),(-.06,.062),(-.085,.055),(-.066,0),(-.085,-.055),(-.06,-.058),(0,-.012)],4)[:,:2],.05,3,.016),-.135,.062,0); m(plaque([(-.05,0),(.05,0),(.01,.045),(-.03,.040)],.03,3,.010),0,.118,0); [m(boule(.011,2,10,8),.095,.075,z) for z in(-.046,.046)]
        elif genre=="roue": 
            R=.46; m.planche(-.26,0,-.20,.26,.05,.20,0,.010); [m(plaque([(-.20,.04),(-.13,.04),(.03,R+.06),(-.03,R+.06)],.022,0,.004),0,0,z) for z in(-.175,)]; [m(plaque([(.20,.04),(.13,.04),(-.03,R+.06),(.03,R+.06)][::-1],.022,0,.004),0,0,z) for z in(-.175,)]; n=56; [m(nappe(lambda u,v,k=k:(np.cos(u*2*np.pi)*(R-.012*k),R+.065+np.sin(u*2*np.pi)*(R-.012*k),(v-.5)*.28),n,2,k,True,2.6,.28)) for k in(0,1)]; [m(tube([(math.cos(a)*R,R+.065+math.sin(a)*R,z) for a in np.linspace(0,2*math.pi,n,endpoint=False)],.013,0,7,True)) for z in(-.14,.14)]; [m(tube([(0,R+.065,-.15),(math.cos(a)*R,R+.065+math.sin(a)*R,-.14)],.009,0,7)) for a in np.linspace(0,2*math.pi,6,endpoint=False)]; m(cylindre(.04,.06,4,18,.006),0,R+.065,-.19,tour(90)); m.corps(-.26,0,-.20,.26,.09,.20); m.corps(-.42,.1,-.2,.42,2*R+.06,.16,vide=True)
        return m
    return f
Z=[[B,.25],[K,0],[O,0],[T,0],[K,0],[K,0]]
C=[["#C98B50","#EFE4D0","#D9B47A","#F6F1E7","#C8553D","#E2B04A"],["#8A5A3A","#8E8A88","#D9B47A","#E9DFD2","#3E7F83","#F1EADC"],["#E2C08E","#C98AA0","#E3C79A","#F6F1E7","#7E9A6A","#E9D3B4"],["#F1EADC","#8FB0C0","#D9B47A","#FBF7EF","#E2B04A","#C98AA0"],["#6E4433","#5E4A70","#C9A06A","#E9D3B4","#E2B04A","#C98AA0"],["#C98B50","#7E9A6A","#D9B47A","#F1EADC","#E9A9B8","#F1EADC"]]
def d(i,n,p,f,z=None,c=None,pose="sol",**k): return dict(id=i,nom=n,rayon="chats",prix=p,fait=f,zones=z or Z,couleurs=c or C,pose=pose,**k)
def liste():
    os_=[[O,0],[K,0],[O,0],[T,0]]; CO=[["#D6A868","#EFE4D0","#D9B47A","#F1EADC"],["#8A5A3A","#EFE4D0","#D9B47A","#C8553D"],["#EFE0C4","#EFE4D0","#D9B47A","#8FB0C0"]]; cac=[["#C98B50","#EFE4D0","#6FA060","#F6F1E7","#E8709A","#F1D05A"],["#C98B50","#E9D3B4","#5E9464","#F6F1E7","#F1D05A","#C8553D"]]; ca=[["#C98B50","#EFE4D0","#C9A06A","#F6F1E7","#C8553D","#E2B04A"],["#F1EADC","#8FB0C0","#D9B47A","#F6F1E7","#E2B04A","#C98AA0"]]
    ti=[[B,.25],[T,0],[O,0],[K,0],[T,0],[T,0]]; fo=[[V,.6],[0,0],[0,0],[0,0],[S,.4],[V,1.]]
    return [d("arbre_petit","Petit arbre à chat",60,arbre("petit")),d("arbre_moyen","Arbre à chat",140,arbre("moyen")),d("arbre_grand","Grand arbre à chat",260,arbre("grand")),d("arbre_bois","Arbre de la forêt",280,arbre("bois"),[[B,.2],[K,0],[O,0],[T,0],[T,0]],[["#A9794E","#7E9A6A","#D9B47A","#F1EADC","#5FA052"],["#8A5A3A","#EFE4D0","#D9B47A","#E9A9B8","#7DB35A"]]),d("arbre_cactus","Griffoir cactus",90,arbre("cactus"),None,cac),d("arbre_fleur","Perchoir fleur",120,arbre("fleur"),None,[["#C98B50","#7E9A6A","#D9B47A","#F2C84A","#F6F1E7","#6FA858"],["#C98B50","#EFE4D0","#D9B47A","#F2C84A","#E9A9B8","#6FA858"],["#C98B50","#8E8A88","#D9B47A","#8A5A3A","#F2B62E","#6FA858"]]),d("arbre_chateau","Château à chat",320,arbre("chateau"),None,[["#C98B50","#C9C2D6","#D9B47A","#F6F1E7","#6A5284","#E2B04A"],["#C98B50","#E9B9C0","#D9B47A","#F6F1E7","#C4607A","#F1EADC"],["#C98B50","#EFE4D0","#D9B47A","#F6F1E7","#3E7F83","#C8553D"]]),
    d("griffoir_poteau","Griffoir",30,griffoir("poteau")),d("griffoir_planche","Planche à griffer",20,griffoir("planche")),d("griffoir_vague","Vague à griffer",25,griffoir("vague"),[[0,0],[K,0],[O,0]],[["#C9A06A","#EFE4D0","#D9B47A"],["#8A5A3A","#EFE4D0","#C98B50"]]),d("griffoir_arche","Arche à gratter",40,griffoir("arche")),d("griffoir_tonneau","Tonneau à griffer",70,griffoir("tonneau"),None,[c_[:4]+["#4A342A"] for c_ in C]),d("griffoir_mural","Griffoir mural",25,griffoir("mural"),None,None,"mur",y=.35),
    d("panier_chat","Panier en osier",35,couchage("panier"),os_,CO),d("panier_donut","Coussin tout doux",30,couchage("donut")),d("igloo","Igloo en feutre",55,couchage("igloo")),d("coussin_nuage","Coussin nuage",40,couchage("nuage"),None,[["#C98B50","#F6F1E7"]+C[0][2:],["#C98B50","#C9DCE8"]+C[0][2:],["#C98B50","#F0C9D2"]+C[0][2:],["#C98B50","#8E8A98"]+C[0][2:]]),d("tipi","Tipi",75,couchage("tipi"),ti,[["#C98B50","#F1E6D2","#D9B47A","#C98AA0","#C8553D","#E2B04A"],["#C98B50","#A9CFC4","#D9B47A","#F6F1E7","#E2B04A","#F1EADC"],["#8A5A3A","#4A6A70","#D9B47A","#E9D3B4","#E2B04A","#C8553D"]]),d("hamac_chat","Hamac de chat",45,couchage("hamac_sol"),[[B,.25],[K,0],[O,0],[T,0]],[c_[:4] for c_ in C]),d("lit_chat","Petit lit de chat",65,couchage("lit"),[[B,.3],[T,0],[O,0],[T,0],[T,0,0,2,3]],[["#C98B50","#F6F1E7","#D9B47A","#F6F1E7","#C8553D"],["#F1EADC","#F6F1E7","#D9B47A","#FBF7EF","#8FB0C0"],["#8A5A3A","#F6F1E7","#D9B47A","#F1D98A","#7E9A6A"]]),d("canape_chat","Petit canapé de chat",80,couchage("canape"),[[B,.3],[T,0],[O,0],[T,0]],[["#8A5A3A","#3E8A8C","#D9B47A","#F1EADC"],["#C98B50","#C98AA0","#D9B47A","#F6F1E7"],["#8A5A3A","#E2B04A","#D9B47A","#F1EADC"],["#C98B50","#C8553D","#D9B47A","#E9D3B4"]]),d("maison_chat","Maisonnette",85,couchage("maison"),[[B,.2],[K,0],[O,0],[T,0],[B,.25],[V,.3]],ca),
    d("marche_chat","Marche à grimper",25,murale("marche"),None,None,"mur",y=.55),d("marche_longue","Longue passerelle",45,murale("longue"),None,None,"mur",y=1.0),d("hamac_mural","Hamac perché",40,murale("hamac"),None,None,"mur",y=.75),d("niche_murale","Niche perchée",60,murale("niche"),[[B,.25],[K,0],[O,0],[T,0],[B,.2]],ca,"mur",y=.70),d("pont_mural","Pont de corde",70,murale("pont"),None,None,"mur",y=1.05),d("nuages_muraux","Marches nuages",75,murale("nuages"),[[V,.25],[K,0]],[["#F6F3EA","#C9DCE8"],["#F0C9D2","#F6F1E7"],["#C98B50","#EFE4D0"]],"mur",y=.50),
    d("tunnel","Tunnel",40,tunnel,[[B,.2],[T,0,0,1,3],[O,0],[T,0],[T,0],[K,0]],[["#C98B50","#C8553D","#D9B47A","#F1EADC","#3E7F83","#E2B04A"],["#C98B50","#7E9A6A","#D9B47A","#E9D3B4","#8A5A3A","#E9A9B8"],["#C98B50","#5E4A70","#D9B47A","#C98AA0","#E2B04A","#F1EADC"]]),d("fontaine_chat","Fontaine à eau",50,fontaine,fo,[["#F1EADC","#F1EADC","#F1EADC","#F1EADC","#8FB0C0","#BFE0E4"],["#E9BBB8","#F1EADC","#F1EADC","#F1EADC","#F1EADC","#BFE0E4"],["#4A6A70","#F1EADC","#F1EADC","#F1EADC","#C9A15B","#BFE0E4"]]),d("gamelles","Gamelles sur pied",30,gamelles,[[B,.25],[V,.7],[0,0],[V,1.]],[["#C98B50","#F1EADC","#8A5A3A","#BFE0E4"],["#F1EADC","#C8553D","#8A5A3A","#BFE0E4"],["#8A5A3A","#8FB0C0","#8A5A3A","#BFE0E4"]]),d("bac_ferme","Maison de toilette",45,toilette_,[[V,.4],[V,.4],[V,.5]],[["#4A6A70","#F1EADC","#8FB0C0"],["#C98AA0","#F1EADC","#E9BBB8"],["#8A5A3A","#EFE0C4","#C98B50"]]),d("panier_jouets","Panier de jouets",20,jeux("panier_jouets"),[[O,0]]+[[K,0]]*4,[["#D6A868","#C8553D","#E2B04A","#3E7F83","#C98AA0"],["#8A5A3A","#7E9A6A","#F1EADC","#C98AA0","#5E4A70"]]),d("poisson_peluche","Poisson en peluche",10,jeux("poisson"),[[B,0],[K,0],[V,.8],[K,0]],[["#C98B50","#8FB0C0","#2A2422","#C8553D"],["#C98B50","#E9A9B8","#2A2422","#E2B04A"],["#C98B50","#E2B04A","#2A2422","#3E7F83"]]),d("roue_chat","Roue à courir",190,jeux("roue"),[[B,.25],[K,0],[O,0],[T,0],[V,.4]],[c_[:5] for c_ in C])]
