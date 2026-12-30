"""Plantes vertes, fleurs, petits arbres."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
def feuille(base,az,elev,long,large,courbe_=60.,zone=2,seg=6,forme="ovale",creux=.25,vrille=0.):
    """Une feuille : elle part de base vers az (degrés), monte de elev puis retombe de courbe_ degrés jusqu'au bout."""
    t=np.linspace(0,1,seg+1); e=np.radians(elev-courbe_*t); dt=long/seg; r=np.concatenate([[0],np.cumsum(np.cos((e[1:]+e[:-1])/2)*dt)]); y=np.concatenate([[0],np.cumsum(np.sin((e[1:]+e[:-1])/2)*dt)])
    w={"ovale":np.sin(np.pi*t**.75)**.8,"lance":np.sin(np.pi*np.clip(t*.92+.08,0,1)**.55),"sabre":np.clip(1-t**2.6,0,1)*(.72+.28*np.sin(np.pi*t)),"coeur":np.sin(np.pi*np.clip(t*.86+.14,0,1)**1.0)**.75,"ronde":np.sqrt(np.clip(1-(2*t-1)**2,0,1)),"fendue":np.sin(np.pi*np.clip(t*.86+.14,0,1))**.7*(1-.62*(np.sin(t*np.pi*seg/2.0*1.0)**2)*(t>.12)*(t<.9))}[forme]*large/2; w[-1]=0
    a=math.radians(az); d=np.array([math.sin(a),0,math.cos(a)]); g=np.array([math.cos(a),0,-math.sin(a)]); up=np.stack([-np.sin(e)*d[0],np.cos(e),-np.sin(e)*d[2]],1)
    def f(u,v):
        i=np.round(u*seg).astype(int); s=(v-.5)*2; W=w[i]*s; k=np.radians(vrille)*u; q=r[i][...,None]*d+W[...,None]*np.cos(k)[...,None]*g; h=up[i]*(np.abs(W)*creux+W*np.sin(k))[...,None]; q=q+h; q[...,1]+=y[i]; q=q+np.array(base); return q[...,0],q[...,1],q[...,2]
    n=nappe(f,seg,2,zone,True,long,large); n.ar=np.where(np.abs(n.uv[:,1]-large/2)<1e-6,.35,0); return n
def pot(m,r,h,genre="droit",zone=0,terre=True):
    if genre=="droit": p=[(0,0),(r*.74,0),(r,h),(r*.90,h),(r*.86,h*.88),(0,h*.88)]
    elif genre=="rond": p=[(0,0),(r*.5,0),(r*.92,h*.28),(r,h*.55),(r*.86,h),(r*.77,h),(r*.80,h*.86),(0,h*.86)]
    elif genre=="cache": p=[(0,0),(r*.96,0),(r,h*.04),(r,h),(r*.92,h),(r*.92,h*.88),(0,h*.88)]
    elif genre=="terre": p=[(0,0),(r*.68,0),(r*.88,h*.76),(r,h*.76),(r,h),(r*.88,h),(r*.86,h*.90),(0,h*.90)]
    elif genre=="vase": p=[(0,0),(r*.55,0),(r,h*.34),(r*.82,h*.66),(r*.42,h*.86),(r*.50,h),(r*.42,h),(r*.34,h*.86),(0,h*.80)]
    elif genre=="bouteille": p=[(0,0),(r*.9,0),(r,h*.08),(r,h*.42),(r*.36,h*.62),(r*.32,h*.94),(r*.40,h),(r*.30,h),(r*.24,h*.9),(0,h*.8)]
    m(tourne(arrondi(p,min(r,h)*.06,2),zone,32)); hh=h*(.87 if genre!="terre" else .89)
    if terre and genre not in("vase","bouteille"): m(tourne([(r*.90,hh),(0,hh+.012)],1,20))
    return hh
def trois_pieds(m,r,h,H,zone=4): [m(tube([(math.cos(a)*r*1.06,0,math.sin(a)*r*1.06),(math.cos(a)*r*1.01,H,math.sin(a)*r*1.01)],[.010,.013],zone,10)) for a in(.6,2.17,3.74,5.31)]; [m(tube([(math.cos(a)*r,h,math.sin(a)*r),(-math.cos(a)*r,h,-math.sin(a)*r)],.009,zone,8)) for a in(.6,2.17)]
def tige(m,a,b,r,zone=4,arc=.0,n=5,k=7):
    a,b=np.array(a,float),np.array(b,float); c=(a+b)/2+np.array([0,arc,0]); p=courbe([a,c,b],n); m(tube(p,np.linspace(r,r*.55,len(p)),zone,k)); return p
def fin(m,x,h,vide=False,z=None): z=z or x; m.corps(-x,0,-z,x,h,z); return m
def monstera():
    m=Meuble(); r=np.random.default_rng(3); h=pot(m,.17,.28)
    for i in range(13): a=i*137.5; H=.30+.55*((i%13)/12)**.8+r.uniform(-.04,.04); d=.12+.20*r.random(); b=(math.sin(math.radians(a))*d,h+H,math.cos(math.radians(a))*d); tige(m,(math.sin(math.radians(a))*.03,h,math.cos(math.radians(a))*.03),b,.007,3,.06); g=r.uniform(.24,.32)*(1 if i>3 else .8); m(feuille(b,a,18+r.uniform(-15,15),g,g*.92,75,2+(i%3==0),16,"fendue",.12))
    return fin(m,.16,.45)
def ficus():
    m=Meuble(); r=np.random.default_rng(5); h=pot(m,.16,.26,"cache"); 
    for k,(dx,H) in enumerate(((-.02,1.30),(.03,1.02),(.0,.72))):
        p=courbe([(dx*.5,h,0),(dx*2,h+H*.5,.02*(k-1)),(dx*3.2,h+H,.05*(k-1))],8); m(tube(p,np.linspace(.013,.006,len(p)),4,8)); n=int(H*14)
        for i in range(n): t=.18+.82*i/(n-1); q=p[int(t*(len(p)-1))]; a=i*137.5+k*60; m(feuille(q,a,48-20*(1-t)+r.uniform(-8,8),.20+.05*r.random(),.125,62,2+(i%4==0),6,"ovale",.22))
    return fin(m,.15,.40)
def palmier(H=.55,n=15,L=.78,pots="terre",r0=.18,h0=.30):
    def f():
        m=Meuble(); r=np.random.default_rng(8); h=pot(m,r0,h0,pots); p=courbe([(0,h-.02,0),(.02,h+H*.5,.01),(0,h+H,0)],5); m(tube(p,[.034+.006*(i%2) for i in range(len(p))],4,12))
        for i in range(n):
            a=i*137.5; e=78-i*4.5; b=np.array([0,h+H,0]); g=L*(.75+.25*r.random()); C=95; t=np.linspace(0,1,9); el=np.radians(e-C*t); R=np.concatenate([[0],np.cumsum(np.cos((el[1:]+el[:-1])/2)*g/8)]); Y=np.concatenate([[0],np.cumsum(np.sin((el[1:]+el[:-1])/2)*g/8)]); A=math.radians(a); q=np.stack([np.sin(A)*R,Y,np.cos(A)*R],1)+b; m(tube(q,np.linspace(.006,.002,9),3,5)); u=np.linspace(.14,1,13)
            for v in u: x=np.array([np.interp(v,t,q[:,j]) for j in range(3)]); l=g*.30*math.sin(math.pi*min(1,v*.80+.16))**.7; [m(feuille(x,a+s*(62-28*v),math.degrees(np.interp(v,t,el))*.6-6,l,.026,46,2,3,"lance",.10)) for s in(-1,1)]
        return fin(m,.15,.42)
    return f
def cactus(): 
    m=Meuble(); h=pot(m,.13,.19,"terre")
    def bras(q,r):
        q=courbe(q,7); f=tube(q,[r*(.55+.45*min(1,min(i,len(q)-1-i)/2.5)**.6) if i<len(q)-1 else r*.18 for i in range(len(q))],2,24); c=np.repeat(np.arange(len(q)),25); i=np.arange(len(q)*25); j=np.tile(np.arange(25),len(q)); d=f.p[:len(i)]-q[c]; f.p[:len(i)]=q[c]+d*(1-.12*(j%2))[:,None]; f.ar[:len(i)]=(1-j%2)*.6; m(f)
    bras([(0,h-.01,0),(0,h+.4,0),(0,h+.80,0),(0,h+.88,0)],.075); bras([(.04,h+.30,0),(.14,h+.33,0),(.19,h+.42,0),(.19,h+.62,0),(.19,h+.66,0)],.045); bras([(-.04,h+.42,0),(-.13,h+.45,.02),(-.17,h+.53,.02),(-.17,h+.70,.02),(-.17,h+.73,.02)],.040); [m(feuille((0,h+.87,0),a,55,.07,.035,30,5,4,"ovale")) for a in range(0,360,45)]; m(boule(.018,6,10,8),0,h+.885,0); m.corps(-.12,0,-.12,.12,.9,.12); m.plus["pique"]=True; return m
def cactus_mini():
    m=Meuble()
    for x,z,r,k in((-.10,.0,.045,0),(.0,.03,.050,1),(.105,-.01,.045,2)):
        m(tourne(arrondi([(0,0),(r*.72,0),(r,.07),(r*.88,.07),(r*.84,.062),(0,.062)],.004,2),(0,4,0)[k],24),x,0,z); m(tourne([(r*.86,.060),(0,.066)],1,16),x,0,z)
        if k==0: f=boule(.040,2,24,12,(1,1.15,1)); a=np.arctan2(f.p[:,0],f.p[:,2]); f.p*=(1-.09*(np.cos(a*12)<0))[:,None]; m(f,x,.100,z); [m(feuille((x,.143,z),a_,50,.028,.014,20,5,3)) for a_ in range(0,360,60)]
        elif k==1: [m(feuille((x,.066,z),i*137.5,75-i*3.2,.075-.0012*i,.024,16,2+(i%3==0),4,"lance",.45)) for i in range(16)]
        else: m(tourne([(0,0),(.018,0),(.022,.03),(.021,.09),(.012,.115),(0,.12)],3,16),x,.062,z); m(tourne([(0,0),(.012,0),(.013,.03),(0,.05)],3,12),x+.022,.10,z,tour(0,0,-34))
    return m
def sansevieria():
    m=Meuble(); r=np.random.default_rng(2); h=pot(m,.12,.20,"cache"); [m(feuille((math.sin(i*2.4)*.045*(i%4)/2,h,math.cos(i*2.4)*.045*(i%4)/2),i*137.5,86-6*(i%4),.42+.30*r.random(),.062,8+10*r.random(),2+(i%2),8,"sabre",.35,60*r.uniform(-1,1))) for i in range(16)]; return fin(m,.11,.60)
def pilea():
    m=Meuble(); r=np.random.default_rng(4); h=pot(m,.085,.12,"rond")
    for i in range(22): a=math.radians(i*137.5); e=.05+.12*(i/21); b=(math.sin(a)*e,h+.17-.10*(i/21)+r.uniform(-.01,.02),math.cos(a)*e); tige(m,(0,h,0),b,.0022,3,.03,4,5); m(feuille((b[0]-math.sin(a)*.03,b[1],b[2]-math.cos(a)*.03),math.degrees(a),16,.070,.070,34,2+(i%4==0),6,"ronde",.10))
    return m
def fougere(suspendue=False):
    def f():
        m=Meuble(); r=np.random.default_rng(6); h=pot(m,.13,.17,"rond"); n=26
        for i in range(n):
            a=i*137.5; e=82-i*2.0; g=.40+.10*r.random(); C=118; t=np.linspace(0,1,8); el=np.radians(e-C*t); R=np.concatenate([[0],np.cumsum(np.cos((el[1:]+el[:-1])/2)*g/7)]); Y=np.concatenate([[0],np.cumsum(np.sin((el[1:]+el[:-1])/2)*g/7)]); A=math.radians(a); q=np.stack([np.sin(A)*R,Y+h,np.cos(A)*R],1); w=lambda u,v:tuple(np.interp(u,t,q[:,j])+(v-.5)*.115*np.sin(np.pi*np.clip(u*.88+.12,0,1))**.8*(.55+.45*np.abs(np.sin(u*np.pi*11)))*(math.cos(A),0,-math.sin(A))[j] for j in range(3)); m(nappe(w,22,2,2+(i%3==0),True,g,.1))
        if suspendue: cordes(m,.13,h+.02,1.0); return m
        return fin(m,.12,.25)
    return f
def cordes(m,r,h,L):
    """Pend du plafond : le haut des cordes est à y=0, tout descend."""
    [m(tube([(math.cos(a)*r*.96,h,math.sin(a)*r*.96),(math.cos(a)*.01,h+L*.62,math.sin(a)*.01),(0,h+L*.68,0)],.0035,4,5)) for a in(.5,2.594,4.689)]; m(tube([(0,h+L*.68,0),(0,h+L,0)],.004,4,5)); m(boule(.014,4,10,8),0,h+L*.68,0); m(cylindre(.024,.012,4,16,.003),0,h+L-.012,0)
    for q in m.f: q.p[:,1]-=h+L
def pothos(suspendu=True):
    def f():
        m=Meuble(); r=np.random.default_rng(9); R=.12 if suspendu else .085; h=pot(m,R,.15 if suspendu else .11,"rond" if suspendu else "cache"); n=11 if suspendu else 7
        for k in range(n):
            a=k*2*math.pi/n+r.uniform(-.2,.2); L=(.35+.55*r.random()) if suspendu else .22+.25*r.random(); q=courbe([(0,h,0),(math.sin(a)*R*.8,h+.06,math.cos(a)*R*.8),(math.sin(a)*(R+.05),h-.02,math.cos(a)*(R+.05)),(math.sin(a)*(R+.055+.03*r.random()),h-L*.6,math.cos(a)*(R+.055)),(math.sin(a+.2)*(R+.05),h-L,math.cos(a+.2)*(R+.05))],6) if suspendu else courbe([(0,h,0),(math.sin(a)*R*.9,h+.07,math.cos(a)*R*.9),(math.sin(a)*(R+.08),h+.02,math.cos(a)*(R+.08)),(math.sin(a)*(R+L*.7),max(.012,h-.10),math.cos(a)*(R+L*.7))],6); m(tube(q,.0025,3,5))
            for i in range(2,len(q),2 if suspendu else 3): s=1 if i%4<2 else -1; m(feuille(q[i],math.degrees(a)+s*58+r.uniform(-14,14),6 if i<9 else -22,.085,.070,48,2+(r.random()<.3),6,"coeur",.16))
        [m(feuille((0,h,0),i*137.5,62-i*3,.10,.075,60,2+(i%3==0),6,"coeur",.16)) for i in range(9)]
        if suspendu: cordes(m,R,h+.01,.80)
        return m
    return f
def petit_arbre(genre):
    def f():
        m=Meuble(); r=np.random.default_rng({"olivier":3,"citronnier":7,"bonsai":5,"boule":1}[genre])
        if genre=="bonsai":
            m(boite(.26,.055,.17,0,.014,2),0,.034,0); [m.planche(x*.10-.014,0,z*.06-.012,x*.10+.014,.012,z*.06+.012,0,.003) for x in(-1,1) for z in(-1,1)]; m(boite(.235,.012,.145,1,.005),0,.062,0); p=courbe([(-.03,.062,0),(.02,.12,.01),(-.03,.18,0),(.04,.24,.01)],6); m(tube(p,np.linspace(.019,.007,len(p)),4,10)); tige(m,(.0,.14,0),(.10,.19,.03),.007); tige(m,(-.02,.18,0),(-.11,.22,-.01),.006); C=[(.04,.27,.01,.075),(.10,.20,.03,.055),(-.11,.235,-.01,.055)]
        elif genre=="boule": h=pot(m,.15,.27,"droit"); m(tube([(0,h,0),(0,h+.45,0)],.013,4,9)); C=[(0,h+.62,0,.20)]
        else: h=pot(m,.17,.29,"terre" if genre=="citronnier" else "droit"); H=h+.62; p=courbe([(0,h,0),(.03,h+.25,.01),(-.01,h+.45,0),(.01,H,0)],6); m(tube(p,np.linspace(.024,.014,len(p)),4,10)); B_=[(math.cos(a)*.20,H+.16+.10*math.sin(a*2),math.sin(a)*.18) for a in(.3,1.6,2.8,4.1,5.3)]+[(0,H+.36,0)]; [tige(m,(.0,H-.03*i%3,0),b,.008) for i,b in enumerate(B_)]; C=[(x,y,z,.15) for x,y,z in B_]
        for x,y,z,R in C:
            n=int(260*(R/.2)**1.4) if genre!="bonsai" else 60; k=np.arange(n)+.5; cy=1-2*k/n; s=np.sqrt(1-cy*cy); L=.075 if genre!="bonsai" else .034
            if genre in("boule","bonsai"): m(boule(R*.86,3,14,9,(1,1 if genre=="boule" else .55,1)),x,y,z)
            for i in range(n):
                q=(x+s[i]*math.cos(i*2.39996)*R*.86,y+cy[i]*R*(.86 if genre!="bonsai" else .5),z+s[i]*math.sin(i*2.39996)*R*.86)
                if genre in("olivier","citronnier") and i%(3 if genre=="olivier" else 2): continue
                m(feuille(q,math.degrees(math.atan2(math.cos(i*2.39996),math.sin(i*2.39996)))+r.uniform(-30,30),math.degrees(math.asin(cy[i]))*.7+r.uniform(-20,20),L*(1.3 if genre=="citronnier" else 1),L*(.28 if genre=="olivier" else .62),40,2+(r.random()<.35),3,"ovale",.2))
        if genre=="citronnier": [m(boule(.030,5,12,10,(1,1.25,1)),x+dx,y-.13,z+dz) for (x,y,z,R),dx,dz in zip(C,(.05,-.04,.0,.06,-.05),(.09,.10,.10,-.05,.05))]
        if genre=="bonsai": return m
        return fin(m,.14,.40)
    return f
def fleurs(genre):
    def f():
        m=Meuble(); r=np.random.default_rng(len(genre))
        if genre=="tulipes":
            pot(m,.055,.20,"vase"); 
            for i in range(9): a=i*2.39996; d=.02+.012*i; b=(math.sin(a)*d,.31+.05*r.random()-.004*i,math.cos(a)*d); tige(m,(0,.16,0),b,.0032,3,.01,4,6); f_=tourne([(0,0),(.013,.003),(.019,.018),(.017,.034),(.010,.046),(.004,.044)],5+(i%3==0),12); m(f_,*b,tour(math.degrees(d)*math.cos(a)*4,0,-math.degrees(d)*math.sin(a)*4)); i%2 or m(feuille((0,.17,0),math.degrees(a)+40,74,.17,.026,55,2,5,"lance",.3))
        elif genre=="tournesols":
            pot(m,.06,.21,"bouteille")
            for i in range(5): a=i*2.39996; d=.035+.022*i; b=np.array((math.sin(a)*d,.42-.02*i,math.cos(a)*d)); tige(m,(0,.17,0),b,.0045,3,.01,4,6); R=tour(62 if i else 25,math.degrees(a)); m(cylindre(.026,.010,6,18,.004),*b,R); [m(feuille((0,.004,0),k*360/16,14,.042,.017,16,5,3,"ovale").bouge(0,0,0,R).bouge(*b)) for k in range(16)]; m(feuille((b*.75)+(0,.05,0),math.degrees(a)+90,20,.10,.065,50,2,5,"coeur"))
        elif genre=="pampas": pot(m,.08,.34,"bouteille"); [ (lambda b,a: (tige(m,(0,.28,0),b,.0025,4,.0,4,5),m(tube(courbe([b,b+(math.sin(a)*.05,.16,math.cos(a)*.05),b+(math.sin(a)*.16,.26,math.cos(a)*.16)],6),[.004,.012,.018,.022,.024,.025,.024,.022,.019,.015,.011,.007,.003],5+(i%2),9))))(np.array((math.sin(i*2.4)*.06,.56+.03*(i%3),math.cos(i*2.4)*.06)),i*2.4) for i in range(8)]
        elif genre=="eucalyptus":
            pot(m,.065,.22,"vase")
            for i in range(7): a=i*2.39996; q=courbe([(0,.18,0),(math.sin(a)*.05,.34,math.cos(a)*.05),(math.sin(a)*.16,.46+.03*(i%3),math.cos(a)*.16)],6); m(tube(q,.0025,4,5)); [m(feuille(q[j],math.degrees(a)+s*80,22,.042,.040,20,2+(j%3==0),4,"ronde")) for j in range(4,len(q),2) for s in(-1,1)]
        elif genre=="orchidee":
            h=pot(m,.062,.10,"cache"); [m(feuille((0,h,0),a,38,.17,.055,62,2,6,"lance",.25)) for a in(20,110,205,290)]
            for k,s in enumerate((-1,1)):
                q=courbe([(0,h,0),(.01*s,h+.20,.01),(.06*s,h+.34,.02),(.15*s,h+.36,.04)],7); m(tube(q,.0026,3,6))
                for j in range(12,len(q),3): c=q[j]+(0,-.008,.022); [m(feuille(c,0,0,.030,.030 if i%2 else .022,10,5,3,"ronde").bouge(0,0,0)) if False else m(nappe(lambda u,v,i=i,c=c:(c[0]+np.sin(i*1.2566)*(u*.030)+np.cos(i*1.2566)*(v-.5)*.028*np.sin(np.pi*np.clip(u*.8+.2,0,1)),c[1]+np.cos(i*1.2566)*(u*.030)-np.sin(i*1.2566)*(v-.5)*.028*np.sin(np.pi*np.clip(u*.8+.2,0,1)),c[2]+.006*np.sin(u*3)),4,2,5,True)) for i in range(5)]; m(boule(.006,6,8,6),*(c+(0,-.002,.006)))
        elif genre=="lavande": h=pot(m,.075,.12,"terre"); [(lambda b:(tige(m,(math.sin(i*2.4)*.03,h,math.cos(i*2.4)*.03),b,.0018,3,.0,3,4),m(tourne([(0,0),(.007,.004),(.009,.018),(.007,.036),(0,.050)],5+(i%3==0),7),*b)))((math.sin(i*2.4)*(.03+.0032*i),h+.17+.05*r.random()-.0012*i,math.cos(i*2.4)*(.03+.0032*i))) for i in range(34)]; [m(feuille((0,h,0),i*137.5,70-i,.11,.010,35,2,4,"sabre")) for i in range(30)]
        elif genre=="marguerites":
            h=pot(m,.08,.13,"terre"); [m(feuille((0,h,0),i*137.5,55-i,.10,.030,60,2+(i%3==0),4,"lance")) for i in range(22)]
            for i in range(13): a=i*2.39996; d=.02+.0085*i; b=np.array((math.sin(a)*d,h+.16-.005*i+.02*r.random(),math.cos(a)*d)); tige(m,(0,h,0),b,.002,3,.01,3,5); R=tour(12+4*i,math.degrees(a)); m(boule(.0085,6,10,6,(1,.6,1)),*b); [m(feuille((0,0,0),k*30,6,.024,.011,10,5,2,"ovale").bouge(0,0,0,R).bouge(*b)) for k in range(12)]
        return m
    return f
def herbe():
    m=Meuble(); r=np.random.default_rng(1); m(boite(.26,.075,.13,0,.012,2),0,.0375,0); m(boite(.235,.010,.105,1,.003),0,.073,0); [m(feuille((r.uniform(-.105,.105),.074,r.uniform(-.042,.042)),r.uniform(0,360),86-r.random()*16,.10+.07*r.random(),.0075,20+50*r.random(),2+(i%3==0),4,"sabre",.2)) for i in range(120)]; m.plus["herbe"]=True; m.corps(-.13,0,-.065,.13,.08,.065); return m
def aloe():
    m=Meuble(); h=pot(m,.10,.15,"terre"); [m(feuille((0,h,0),i*137.5,80-i*3.4,.26-.003*i,.048,28,2+(i%4==0),6,"sabre",.55)) for i in range(18)]; return fin(m,.09,.25)
def terrarium():
    m=Meuble(); r=np.random.default_rng(4); R=.13; k=6
    m(tourne([(0,0),(R*.92,0),(R,.02),(R*1.02,.055),(0,.062)],1,24)); a=[i*math.pi/3 for i in range(6)]; h=.24
    for i in range(6): p=lambda j,y,q=1.:(math.cos(a[j%6])*R*q,y,math.sin(a[j%6])*R*q); [m(tube(s_,.0035,4,5)) for s_ in([p(i,.0,.96),p(i+1,.0,.96)],[p(i,.12,1.16),p(i+1,.12,1.16)],[p(i,h,.80),p(i+1,h,.80)],[p(i,0,.96),p(i,.12,1.16)],[p(i,.12,1.16),p(i,h,.80)],[p(i,h,.80),(0,h+.07,0)])]
    m(cylindre(R*.98,.018,0,6,.002)); [m(feuille((math.sin(i*2.4)*.05,.06,math.cos(i*2.4)*.05),i*137.5,70-i,.11,.026,60,2+(i%3==0),5,"lance")) for i in range(16)]; [m(boule(.018+.004*i,5,10,7,(1,.6,1)),(-.05,.055,.01)[i],.066,(.04,.03,-.06)[i]) for i in range(3)]; return m
def jardiniere():
    m=Meuble(); r=np.random.default_rng(6); l=.90; m(boite(l,.20,.24,0,.010,2),0,.42,0); [m.planche(s*(l/2-.05)-.02,0,z*.08-.02,s*(l/2-.05)+.02,.34,z*.08+.02,4,.004) for s in(-1,1) for z in(-1,1)]; m(boite(l-.03,.014,.21,1,.004),0,.515,0)
    for x in np.linspace(-.36,.36,7):
        [m(feuille((x,.515,0),i*137.5+x*300,72-i*2.6,.17+.05*r.random(),.050,72,2+(i%3==0),5,"ovale")) for i in range(16)]
        for i in range(5): a=r.uniform(0,6.28); b=np.array((x+math.sin(a)*.05,.66+.05*r.random(),math.cos(a)*.07)); tige(m,(x,.52,0),b,.002,3,.0,3,5); R=tour(30*r.random()+15,math.degrees(a)); m(boule(.007,6,8,6),*b); [m(feuille((0,0,0),k*60,10,.026,.024,14,5,2,"ronde").bouge(0,0,0,R).bouge(*b)) for k in range(6)]
    m.corps(-l/2,0,-.12,l/2,.52,.12); return m
def sapin():
    m=Meuble(); r=np.random.default_rng(12); h=pot(m,.14,.20,"cache"); m(tube([(0,h,0),(0,1.62,0)],[.026,.008],4,10)); k=0
    for e in range(13):
        t=e/12; y=.36+1.20*t; R=.50*(1-t)**.85+.05; n=max(6,int(26*(1-t)+7))
        for i in range(n): m(feuille((0,y+.02*(i%2),0),i*360/n+e*23,8-24*(1-t)+30*t,R*(1+.10*r.uniform(-1,1)),.105*(1-.45*t),18,2+((i+e)%3==0),7,"lance",-.35))
        if e<12 and e%1==0:
            for i in range(max(2,int(7*(1-t)))): k+=1; a=i*2*math.pi/max(2,int(7*(1-t)))+e*1.9; q=R*.86; m(boule(.024,5+k%2,12,8),math.sin(a)*q,y-.045-.10*(1-t),math.cos(a)*q)
    q=[(math.cos(a)*x,math.sin(a)*x) for a,x in zip(np.linspace(0,2*math.pi,10,endpoint=False)+math.pi/2,[.085,.036]*5)]; m(plaque(q,.018,7,.005),0,1.68,0)
    for i in range(34): t=i/33; y=.42+1.10*t; R=(.50*(1-t)**.85+.05)*.90; a=i*2.05; m(boule(.0095,7,8,6),math.sin(a)*R,y-.07*(1-t),math.cos(a)*R)
    m.lampe(0,.9,.45,.05,.35,0,(1.,.62,.30)); m.corps(-.13,0,-.13,.13,.22,.13); m.corps(-.30,.25,-.30,.30,.85,.30,vide=True); m.corps(-.03,.2,-.03,.03,1.6,.03); return m
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="plantes",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
def liste():
    q=[[S,.25],[0,0],[0,.35],[0,.35],[B,.1],[0,.1],[0,.2]]; E="#5A4034"; V1,V2="#4E8C4A","#7DB35A"
    def c(*pots,v=(V1,V2),t="#8A6A48",fl=("#E9A9B8","#F1D05A")): return [[a,E,v[0],v[1],b if b else t,fl[0],fl[1]] for a,b in pots]
    P1=(("#F1EADC",None),("#C8704A",None),("#4A6A70",None),("#E2B04A",None),("#C98AA0",None)); W=(("#F1EADC","#C98B50"),("#4A6A70","#8A5A3A"),("#C8704A","#C98B50"))
    return [d("monstera","Monstera",95,monstera,q,c(*P1,v=("#3F7F4C","#5FA052"))),d("ficus","Ficus",110,ficus,q,c(*P1,v=("#3E7A48","#86B85E"))),d("palmier","Palmier",140,palmier(),q,c(*P1,v=("#5E9E4C","#8FBF5A"),t="#A07A50")),d("palmier_nain","Petit palmier",75,palmier(.16,12,.50,"rond",.13,.18),q,c(*P1,v=("#5E9E4C","#8FBF5A"),t="#A07A50")),d("cactus","Grand cactus",60,cactus,q,c(*P1,v=("#5E9464","#7DB35A"),fl=("#E8709A","#F1D05A"))),d("cactus_mini","Trois petites grasses",30,cactus_mini,q,c(("#F1EADC","#C8704A"),("#E2B04A","#4A6A70"),("#A9CFC4","#E9BBB8"),v=("#5E9464","#8FBF8A"),fl=("#E8709A","#F1D05A")),"dessus"),d("sansevieria","Sansevière",55,sansevieria,q,c(*P1,v=("#4E8458","#A8BE62"))),d("pilea","Pilea",25,pilea,q,c(*P1,v=("#5A9E56","#86B85E")),"dessus"),d("fougere","Fougère",50,fougere(),q,c(*P1,v=("#5AA04C","#86BE58"))),d("fougere_suspendue","Fougère suspendue",70,fougere(True),q,c(*P1,v=("#5AA04C","#86BE58"),t="#E3D2B0"),"plafond"),d("pothos_suspendu","Plante suspendue",65,pothos(),q,c(*P1,v=("#4E9450","#A8CC6A"),t="#E3D2B0"),"plafond"),d("pothos","Lierre retombant",30,pothos(False),q,c(*P1,v=("#4E9450","#A8CC6A")),"dessus"),
    d("olivier","Olivier",160,petit_arbre("olivier"),q,c(*P1,v=("#7E9870","#A3B78C"),t="#8E7A66")),d("citronnier","Citronnier",180,petit_arbre("citronnier"),q,c(("#C8704A",None),("#F1EADC",None),("#4A6A70",None),v=("#4A8A44","#79AE4E"),fl=("#F2CE3C","#FFFFFF"))),d("buis","Boule de buis",90,petit_arbre("boule"),q,c(*P1,v=("#4C8A46","#6FA850"))),d("bonsai","Bonsaï",85,petit_arbre("bonsai"),q,c(("#3F5C86",None),("#8A4B2E",None),("#5A6A5E",None),v=("#4E8E4C","#6FA850"),t="#6E4F3A"),"dessus"),
    d("tulipes","Bouquet de tulipes",20,fleurs("tulipes"),q,c(("#8FB0C0",None),("#F1EADC",None),("#E9BBB8",None),v=("#6FA658","#8FBF6A"),fl=("#E5637A","#F2B84A")),"dessus"),d("tournesols","Tournesols",25,fleurs("tournesols"),q,c(("#4A7A8C",None),("#F1EADC",None),("#C8704A",None),v=("#6A9E4C","#86B050"),fl=("#F2B62E","#5E3C22")),"dessus"),d("pampas","Herbes de la pampa",40,fleurs("pampas"),q,c(("#F1EADC","#C9A878"),("#C8826B","#C9A878"),("#4A4644","#C9A878"),fl=("#EAD8BA","#DDBFA0")),"dessus"),d("eucalyptus","Eucalyptus",20,fleurs("eucalyptus"),q,c(("#F1EADC",None),("#C8826B",None),("#8FA39B",None),v=("#86A894","#A3BEA6"),t="#8E6A5A"),"dessus"),d("orchidee","Orchidée",45,fleurs("orchidee"),q,c(("#F1EADC",None),("#8FB0C0",None),("#C98AA0",None),v=("#4C8A4A","#7A9A50"),fl=("#E9A3C8","#E8C23C"))+c(("#F1EADC",None),v=("#4C8A4A","#7A9A50"),fl=("#F7F1F4","#E8C23C")),"dessus"),d("lavande","Lavande",20,fleurs("lavande"),q,c(("#C8704A",None),("#F1EADC",None),("#8FA39B",None),v=("#8CA68A","#9CB48A"),fl=("#8E78C8","#A894DA")),"dessus"),d("marguerites","Marguerites",15,fleurs("marguerites"),q,c(("#C8704A",None),("#E2B04A",None),("#8FB0C0",None),fl=("#FBF7EE","#F2B62E")),"dessus"),
    d("herbe_a_chat","Herbe à chat",10,herbe,q,c(("#F1EADC",None),("#C98B50",None),("#A9CFC4",None),v=("#6FB848","#96D05C")),"dessus"),d("aloe","Aloe vera",30,aloe,q,c(*P1,v=("#6FA07A","#8FB88C")),"dessus"),d("terrarium","Terrarium",60,terrarium,q,c(("#C98B50","#C9A15B"),("#4A4644","#3A3432"),fl=("#C9BFB2","#8E8A88")),"dessus"),d("jardiniere","Jardinière fleurie",80,jardiniere,[[B,.2]]+q[1:],c(("#C98B50","#8A5A3A"),("#F1EADC","#C98B50"),("#7FA9A3","#8A5A3A"),fl=("#E8708C","#F1D05A"))+c(("#C98B50","#8A5A3A"),fl=("#F7F1E4","#F1B83A"))),d("sapin","Sapin de fête",150,sapin,q+[[0,.3,1.2]],[["#C8553D",E,"#2F6B48","#3F8A56","#6E4F3A","#D9483B","#E8B93C","#FFD98A"],["#F1EADC",E,"#2F6B48","#3F8A56","#6E4F3A","#8FB0C0","#F3EDE2","#FFE9BA"],["#C98AA0",E,"#4A7F62","#6FA07A","#6E4F3A","#E9A3C8","#F1D98A","#FFD9A0"]])]
