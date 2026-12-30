"""Tables à manger, tables basses, bouts de canapé, bureaux, consoles."""
from formes import *
P_,B,T,M,O,S,V,K=0,1,2,3,4,5,6,7
def pose_table(m,h,l,e,rond=False,ep=.05,dur=True):
    """Le plateau : on y pose des choses, un chat y saute."""
    k=.72 if rond else .96; m.corps(-l/2*(.88 if rond else 1),h-ep,-e/2*(.88 if rond else 1),l/2*(.88 if rond else 1),h,e/2*(.88 if rond else 1)); m.pose(h,-l/2*k,-e/2*k,l/2*k,e/2*k)
def pieds(m,l,e,h,genre,zone=1,mx=.06,mz=.06):
    for x in(-1,1):
        for z in(-1,1):
            X,Z=x*(l/2-mx),z*(e/2-mz)
            if genre=="fuseau": m(tube([(X+x*.035,0,Z+z*.03),(X-x*.02,h,Z-z*.02)],[.012,.024],zone,12))
            elif genre=="droit": m.planche(X-.03,0,Z-.03,X+.03,h,Z+.03,zone,.006)
            elif genre=="tourne": m(tourne([(0,0),(.020,0),(.026,.03),(.020,.07),(.032,.13),(.036,h*.38),(.026,h*.58),(.038,h*.66),(.026,h*.70),(.036,h*.76),(.036,h),(0,h)],zone,18),X,0,Z)
            elif genre=="epingle":
                for d in(-.045,.045): m(tube([(X+x*.03,0.006,Z+z*.03),(X-x*.01+(d if 1 else 0),h,Z-z*.01)],.0055,zone,7))
            elif genre=="fin": m.planche(X-.012,0,Z-.012,X+.012,h,Z+.012,zone,.003)
            m.corps(X-.03,0,Z-.03,X+.03,h,Z+.03,vide=True)
def rectangle(l,e,h,genre,ep=.035,ceinture=True,r=.010):
    def f():
        m=Meuble(); m.planche(-l/2,h-ep,-e/2,l/2,h,e/2,0,r); q=h-ep
        if ceinture: [m.planche(-l/2+.07,q-.075,s*(e/2-.075)-.011,l/2-.07,q,s*(e/2-.075)+.011,1,.004) for s in(-1,1)]; [m.planche(s*(l/2-.075)-.011,q-.075,-e/2+.07,s*(l/2-.075)+.011,q,e/2-.07,1,.004) for s in(-1,1)]
        pieds(m,l,e,q,genre); pose_table(m,h,l,e); return m
    return f
def ronde(d,h,genre,ep=.032):
    def f():
        m=Meuble(); m(cylindre(d/2,ep,0,56,.010),0,h-ep,0); q=h-ep; g=min(1,h/.7)
        if genre=="colonne": m(tourne([(0,.05),(.05,.06),(.035,.12),(.055,.20),(.040,.32),(.050,q-.10),(.13,q-.02),(.13,q),(0,q)],1,28)); [m(tube(courbe([(math.cos(a)*d*.36,.02,math.sin(a)*d*.36),(math.cos(a)*d*.22,.055,math.sin(a)*d*.22),(math.cos(a)*.03,.14,math.sin(a)*.03)],5),[.016]*5+[.020]*6,1,10)) for a in(.78,2.35,3.92,5.5)]; m.corps(-.05,.1,-.05,.05,q,.05,vide=True)
        elif genre=="tulipe": m(tourne([(0,0),(d*.27,0),(d*.27,.012),(d*.13,.035),(.032,.13*g+.02),(.024,.32*g),(.034,q-.10*g),(.12*g+.02,q),(0,q)],1,44)); m.corps(-.04,.03,-.04,.04,q,.04,vide=True)
        elif genre=="trepied": [m(tube([(math.cos(a)*d*.42,0,math.sin(a)*d*.42),(math.cos(a)*d*.24,q,math.sin(a)*d*.24)],[.011,.019],1,12)) for a in(.5,2.594,4.689)]
        elif genre=="croix": [m(tube([(math.cos(a)*d*.40,0,math.sin(a)*d*.40),(-math.cos(a)*d*.34,q,-math.sin(a)*d*.34)],.009,1,8)) for a in(.52,2.62,4.71)]
        elif genre=="tambour":
            m.f.pop(); n=tourne(arrondi([(0,0),(d/2,0),(d/2,h),(0,h)],.02,4),0,72); a=np.arctan2(n.p[:,0],n.p[:,2]); k=1-.022*np.clip(np.sin(a*22),0,1)*((n.p[:,1]>.03)&(n.p[:,1]<h-.03)); n.p[:,0]*=k; n.p[:,2]*=k; m(n); m.corps(-d/2*.88,0,-d/2*.88,d/2*.88,h,d/2*.88)
        elif genre=="cage": 
            for y in(.01,h*.5): m(tube([(math.cos(a)*d*.42,y,math.sin(a)*d*.42) for a in np.linspace(0,2*math.pi,40,endpoint=False)],.007,1,6,True))
            [m(tube(courbe([(math.cos(a)*d*.42,.01,math.sin(a)*d*.42),(math.cos(a)*d*.36,h*.5,math.sin(a)*d*.36),(math.cos(a)*d*.46,q,math.sin(a)*d*.46)],6),.005,1,6)) for a in np.linspace(0,2*math.pi,16,endpoint=False)]
        pose_table(m,h,d,d,True); return m
    return f
def treteaux(l,e,h):
    def f():
        m=Meuble(); m.planche(-l/2,h-.030,-e/2,l/2,h,e/2,0,.006)
        for x in(-1,1):
            X=x*(l/2-.24)
            for z in(-1,1): [m(tube([(X+d*.17,0,z*(e/2-.08)),(X+d*.03,h-.05,z*(e/2-.16))],.013,1,8)) for d in(-1,1)]; m(tube([(X-.105,.30,z*(e/2-.11)),(X+.105,.30,z*(e/2-.11))],.010,1,8))
            m.planche(X-.035,h-.075,-e/2+.10,X+.035,h-.030,e/2-.10,1,.006)
        pose_table(m,h,l,e); return m
    return f
def ferme(l,e,h):
    def f():
        m=Meuble(); n=5
        for i in range(n): m.planche(-l/2+.05,h-.045,-e/2+e*i/n+.0015,l/2-.05,h,-e/2+e*(i+1)/n-.0015,0,.007)
        for s in(-1,1): m.planche(s*l/2-(.05 if s>0 else 0),h-.045,-e/2,s*l/2+(.05 if s<0 else 0),h,e/2,0,.007); m(plaque([(-.045,.06),(.045,.06),(.045,h-.10),(-.045,h-.10)],.09,1,.006),s*(l/2-.28),0,0); m.planche(s*(l/2-.28)-.045,0,-e/2+.07,s*(l/2-.28)+.045,.07,e/2-.07,1,.012); m.planche(s*(l/2-.28)-.045,h-.115,-e/2+.10,s*(l/2-.28)+.045,h-.045,e/2-.10,1,.010); [m(tube([(s*(l/2-.28),.10,z*.26),(s*(l/2-.28),h-.16,z*.04)],.022,1,8)) for z in(-1,1)]; m.corps(s*(l/2-.28)-.05,0,-e/2+.07,s*(l/2-.28)+.05,h-.05,e/2-.07,vide=True)
        m.planche(-l/2+.30,.24,-.022,l/2-.30,.33,.022,1,.007); pose_table(m,h,l,e); return m
    return f
def b_coffre():
    m=Meuble(); l,e,h=.96,.52,.40; m.planche(-l/2,.05,-e/2,l/2,h-.05,e/2,0,.010); m.planche(-l/2-.012,h-.05,-e/2-.012,l/2+.012,h,e/2+.012,0,.012)
    for x in(-.32,.32): m.planche(x-.022,.045,-e/2-.006,x+.022,h-.045,e/2+.006,1,.004); m.planche(x-.022,h-.046,-e/2-.018,x+.022,h+.004,e/2+.018,1,.004)
    m.planche(-.05,h-.13,e/2,.05,h-.02,e/2+.016,1,.005); [m(boule(.026,1,12,8),x*(l/2-.06),.026,z*(e/2-.06)) for x in(-1,1) for z in(-1,1)]; m.corps(-l/2,0,-e/2,l/2,h-.02,e/2); pose_table(m,h+.004,l,e); return m
def b_galet():
    m=Meuble(); q=courbe([(-.52,-.05),(-.40,.27),(-.05,.24),(.25,.33),(.54,.12),(.46,-.20),(.12,-.24),(-.22,-.32)],8,True)[:,:2]; f=plaque(q,.04,0,.014); m(f,0,.34,0,tour(-90)); [m(cylindre(.055,.32,1,20,.006,.045),x,0,z) for x,z in((-.30,.02),(.10,.12),(.32,-.08))]; m.corps(-.46,.30,-.24,.46,.36,.24); m.pose(.36,-.40,-.20,.42,.20); return m
def b_verre():
    m=Meuble(); m(boite(1.0,.014,.56,0,.005),0,.383,0); [m(tube([(x*.44,.008,z*.22),(x*.44,.372,z*.22)],.010,1,8)) for x in(-1,1) for z in(-1,1)]; [m(tube([(x*.44,.372,-.22),(x*.44,.372,.22)],.010,1,8)) for x in(-1,1)]; [m(tube([(-.44,.372,z*.22),(.44,.372,z*.22)],.010,1,8)) for z in(-1,1)]; m.planche(-.44,.10,-.22,.44,.125,.22,2,.006); m.pose(.125,-.40,-.19,.40,.19); m.corps(-.45,.09,-.23,.45,.125,.23); pose_table(m,.39,1.0,.56); return m
def b_palette():
    m=Meuble(); 
    for y in(.06,.20): [m.planche(-.50,y+.045,-.33+i*.134,.50,y+.067,-.33+i*.134+.108,0,.004) for i in range(5)]; [m.planche(-.49,y-.01,z-.035,.49,y+.045,z+.035,0,.004) for z in(-.29,0,.29)]
    for x in(-.42,.42): [ (m(cylindre(.032,.022,1,18,.006),x,.018,z,tour(0,0,90)),m.planche(x-.02,.036,z-.02,x+.02,.05,z+.02,1,.003)) for z in(-.26,.26)]
    m.corps(-.50,.04,-.33,.50,.267,.33); m.pose(.267,-.47,-.31,.47,.31); return m
def gigognes():
    m=Meuble()
    for l,e,h,x,z in((.56,.40,.46,0,-.04),(.42,.34,.38,.06,.10)): m.planche(x-l/2,h-.022,z-e/2,x+l/2,h,z+e/2,0,.008); [m(tube([(x+a*(l/2-.02),0,z+b*(e/2-.03)),(x+a*(l/2-.05),h-.02,z+b*(e/2-.06))],[.009,.013],1,10)) for a in(-1,1) for b in(-1,1)]
    m.corps(-.28,.43,-.24,.28,.46,.16); m.corps(-.15,.35,.10,.27,.38,.27); m.pose(.46,-.26,-.22,.26,.14); return m
def chevet(genre):
    def f():
        m=Meuble(); l,e,h=.44,.38,.52
        if genre=="tiroir": m.planche(-l/2,h-.03,-e/2,l/2,h,e/2,0,.008); m.planche(-l/2+.015,h-.21,-e/2+.01,l/2-.015,h-.03,e/2-.02,1,.006); m.planche(-l/2+.035,h-.19,e/2-.025,l/2-.035,h-.05,e/2-.008,0,.008); m(boule(.014,2,12,8),0,h-.12,e/2+.004); pieds(m,l,e,h-.20,"fuseau",1,.05,.05); m.corps(-l/2,h-.21,-e/2,l/2,h,e/2)
        elif genre=="cube": 
            for x0,x1,y0,y1 in((-l/2,-l/2+.022,.06,h),(l/2-.022,l/2,.06,h),(-l/2,l/2,h-.022,h),(-l/2,l/2,.06,.082),(-l/2,l/2,.29,.306)): m.planche(x0,y0,-e/2,x1,y1,e/2,0,.004)
            m.planche(-l/2+.01,.07,-e/2,l/2-.01,h-.01,-e/2+.012,1,.003); m.planche(-l/2+.026,.31,e/2-.022,l/2-.026,h-.026,e/2-.004,1,.006); m(tube([(-.05,.40,e/2+.012),(.05,.40,e/2+.012)],.006,2,8)); [m.planche(x*(l/2-.05)-.02,0,z*(e/2-.05)-.02,x*(l/2-.05)+.02,.06,z*(e/2-.05)+.02,1,.005) for x in(-1,1) for z in(-1,1)]; m.corps(-l/2,0,-e/2,l/2,h,e/2)
        m.pose(h,-l/2+.02,-e/2+.02,l/2-.02,e/2-.02); return m
    return f
def bureau(genre):
    def f():
        m=Meuble(); l,e,h=1.20,.58,.74
        if genre=="simple": m.planche(-l/2,h-.03,-e/2,l/2,h,e/2,0,.010); pieds(m,l,e,h-.13,"fuseau"); m.planche(-l/2+.04,h-.14,-e/2+.03,l/2-.04,h-.03,e/2-.025,1,.006); [ (m.planche(x-.25,h-.128,e/2-.03,x+.25,h-.042,e/2-.013,0,.008),m(boule(.013,2,12,8),x,h-.085,e/2-.002)) for x in(-.28,.28)]; m.corps(-l/2,h-.14,-e/2,l/2,h,e/2)
        elif genre=="ministre":
            m.planche(-l/2,h-.035,-e/2,l/2,h,e/2,0,.010); m.planche(-l/2+.10,h,-e/2+.08,l/2-.10,h+.003,e/2-.06,2,.001)
            for s in(-1,1):
                x=s*(l/2-.21); m.planche(x-.18,.05,-e/2+.03,x+.18,h-.035,e/2-.03,0,.006); m.planche(x-.19,0,-e/2+.02,x+.19,.06,e/2-.02,0,.010); m.corps(x-.19,0,-e/2+.02,x+.19,h-.03,e/2-.02)
                for i in range(3): y=.09+i*.202; m.planche(x-.155,y,e/2-.034,x+.155,y+.185,e/2-.016,0,.010); m(tube(courbe([(x-.04,y+.105,e/2-.014),(x,y+.088,e/2+.008),(x+.04,y+.105,e/2-.014)],5),.004,1,6))
            m.planche(-.20,h-.13,e/2-.06,.20,h-.035,e/2-.04,0,.006); m.planche(-l/2+.2,.12,-e/2+.04,l/2-.2,h-.04,-e/2+.055,0,.003); m.corps(-l/2,h-.04,-e/2,l/2,h,e/2)
        elif genre=="secretaire":
            m.planche(-.46,.0+h-.03,-.25,.46,h,.25,0,.008); pieds(m,.92,.50,h-.13,"fuseau"); m.planche(-.43,h-.14,-.23,.43,h-.03,.23,1,.006)
            for x0,x1,y0,y1 in((-.46,-.438,h,1.12),(.438,.46,h,1.12),(-.46,.46,1.10,1.122),(-.44,.44,.93,.945),(-.15,-.135,h,.93),(.135,.15,h,.93)): m.planche(x0,y0,-.25,x1,y1,-.02,0,.004)
            m.planche(-.45,h,-.25,.45,1.11,-.236,1,.002); [m.planche(x-.135,h+.012,-.035,x+.135,h+.095,-.018,1,.006) for x in(-.295,.295)]; m.corps(-.46,h-.14,-.25,.46,h,.25); m.corps(-.46,h,-.25,.46,1.12,-.02); m.pose(1.122,-.43,-.24,.43,-.03); m.pose(h,-.42,.0,.42,.23); return m
        m.pose(h+(.003 if genre=="ministre" else 0),-l/2+.04,-e/2+.04,l/2-.04,e/2-.04); return m
    return f
def console(genre):
    def f():
        m=Meuble(); l,e,h=1.05,.32,.80; m.planche(-l/2,h-.03,-e/2,l/2,h,e/2,0,.010)
        if genre=="tiroirs": m.planche(-l/2+.03,h-.16,-e/2+.02,l/2-.03,h-.03,e/2-.02,1,.006); [(m.planche(x-.155,h-.148,e/2-.026,x+.155,h-.042,e/2-.010,1,.008),m(boule(.012,2,10,8),x,h-.095,e/2+.002)) for x in(-.325,0,.325)]; pieds(m,l,e,h-.15,"tourne"); m.planche(-l/2+.05,.14,-e/2+.04,l/2-.05,.16,e/2-.04,1,.006); m.pose(.16,-.42,-.10,.42,.10); m.corps(-l/2+.04,.13,-e/2+.03,l/2-.04,.16,e/2-.03); m.corps(-l/2,h-.16,-e/2,l/2,h,e/2)
        elif genre=="metal": [m(tube([(s*(l/2-.04),.0,-e/2+.03),(s*(l/2-.04),h-.03,-e/2+.03)],.010,1,8)) for s in(-1,1)]; [m(tube([(s*(l/2-.04),.0,e/2-.03),(s*(l/2-.04),h-.03,e/2-.03)],.010,1,8)) for s in(-1,1)]; m(tube([(-l/2+.04,.06,-e/2+.03),(l/2-.04,h-.10,-e/2+.03)],.006,1,6)); m(tube([(l/2-.04,.06,-e/2+.03),(-l/2+.04,h-.10,-e/2+.03)],.006,1,6)); m.planche(-l/2+.03,.16,-e/2+.02,l/2-.03,.18,e/2-.02,0,.006); m.pose(.18,-.44,-.12,.44,.12); m.corps(-l/2+.03,.15,-e/2+.02,l/2-.03,.18,e/2-.02); m.corps(-l/2,h-.03,-e/2,l/2,h,e/2)
        else: m.f.pop(); q=[(math.cos(a)*l/2,math.sin(a)*(e+.03)-e/2) for a in np.linspace(0,math.pi,30)]; m(plaque(q,.03,0,.010),0,h-.015,0,tour(90)); m.f[-1].p[:,2]*=1; [m(tube(courbe([(s*.36,h-.03,.02),(s*.40,h-.25,.06),(s*.24,.25,-.04),(s*.30,.0,.02)],7),.014,1,10)) for s in(-1,1)]; m(tube(courbe([(-.26,.22,-.03),(0,.30,.03),(.26,.22,-.03)],8),.009,1,8)); m.corps(-l/2*.8,h-.03,-e/2,l/2*.8,h,e/2*.8)
        m.pose(h,-l/2*.92,-e/2+.02,l/2*.92,e/2-.03); return m
    return f
def coiffeuse():
    m=Meuble(); l,e,h=.92,.42,.74; m.planche(-l/2,h-.028,-e/2,l/2,h,e/2,0,.010); m.planche(-l/2+.03,h-.15,-e/2+.02,l/2-.03,h-.028,e/2-.02,0,.006); [(m.planche(x-.125,h-.138,e/2-.027,x+.125,h-.04,e/2-.008,0,.010),m(boule(.013,1,12,8),x,h-.09,e/2+.004)) for x in(-.285,0,.285)]; pieds(m,l,e,h-.14,"fuseau",0); q=[(math.cos(a)*.27,math.sin(a)*.27) for a in np.linspace(0,2*math.pi,48,endpoint=False)]; m(tube([(x,y+h+.33,-.16) for x,y in q],.016,1,10,True)); m(plaque([(x*.97,y*.97) for x,y in q],.010,2,.002),0,h+.33,-.162); [m(tube([(s*.12,h,-.17),(s*.12,h+.10,-.165)],.012,1,8)) for s in(-1,1)]; m.corps(-l/2,h-.15,-e/2,l/2,h,e/2); m.corps(-.28,h,-.20,.28,h+.60,-.12); m.pose(h,-l/2+.04,-.08,l/2-.04,e/2-.03); return m
WB=[["#C98B50","#C98B50"],["#8A5A3A","#6E4433"],["#E2C08E","#E2C08E"],["#F1EADC","#C98B50"],["#7FA9A3","#C98B50"],["#3A3432","#8A5A3A"]]
MB=[["#C98B50","#3A3432"],["#8A5A3A","#C9A15B"],["#E2C08E","#F1EADC"],["#F0EBE3","#C9A15B"]]
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="tables",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
def liste():
    b=[[B,.3],[B,.25]]; bm=[[B,.3],[M,.6]]; MA=[["#F0EBE3","#F0EBE3"],["#E9DFD2","#C9A15B"],["#8FA39B","#F1EADC"],["#4A4644","#C9A15B"]]
    return [d("table_nordique","Table à manger",180,rectangle(1.40,.80,.74,"fuseau"),b,WB),d("table_tournee","Table aux pieds tournés",220,rectangle(1.50,.82,.75,"tourne"),b,[["#C98B50","#F1EADC"],["#8A5A3A","#8A5A3A"],["#E2C08E","#7FA9A3"],["#C98B50","#3A3432"]]),d("table_ferme","Grande table de ferme",280,ferme(1.80,.84,.75),b,WB),d("table_treteaux","Table sur tréteaux",130,treteaux(1.45,.72,.74),b,[["#E2C08E","#C98B50"],["#F1EADC","#C8553D"],["#C98B50","#3A3432"]]),d("table_epingle","Table aux pieds fins",190,rectangle(1.30,.76,.74,"epingle",.04,False),bm,MB),
    d("table_ronde","Table ronde",170,ronde(1.05,.74,"colonne"),b,WB),d("table_tulipe","Table tulipe",240,ronde(1.0,.73,"tulipe"),[[S,.5],[V,.5]],MA),d("table_bistrot","Guéridon de bistrot",95,ronde(.62,.72,"tulipe",.022),[[S,.5],[M,.5]],[["#F0EBE3","#3A3432"],["#8FA39B","#3A3432"],["#C8553D","#C9A15B"]]),
    d("basse_nordique","Table basse ovale",110,ronde(.86,.40,"trepied"),b,WB),d("basse_rectangle","Table basse",100,rectangle(1.05,.54,.40,"fuseau",.03),b,WB),d("basse_coffre","Malle de voyage",150,b_coffre,[[B,.2],[M,.5]],[["#8A5A3A","#C9A15B"],["#3E6B62","#C9A15B"],["#A2503C","#C9A15B"],["#D8B57A","#4A3A34"]]),d("basse_galet","Table basse galet",160,b_galet,[[S,.4],[V,.4]],[["#F0EBE3","#F0EBE3"],["#D9A98C","#C8826B"],["#8FA39B","#7E9A6A"],["#C98B50","#8A5A3A"]]),d("basse_verre","Table basse en verre",190,b_verre,[[V,.95],[M,.7],[B,.3]],[["#CFE0DC","#C9A15B","#8A5A3A"],["#CFE0DC","#3A3432","#C98B50"]]),d("basse_palette","Table en palettes",50,b_palette,[[B,.1],[M,.3]],[["#D8B57A","#3A3432"],["#F1EADC","#8E8A88"],["#7FA9A3","#3A3432"]]),d("basse_tambour","Table tambour",120,ronde(.66,.38,"tambour"),[[B,.25]],[["#C98B50"],["#8A5A3A"],["#F1EADC"],["#3E6B62"]]),d("basse_cage","Table corbeille",105,ronde(.70,.40,"cage",.022),bm,MB),
    d("bout_trepied","Petit guéridon",55,ronde(.42,.50,"trepied",.026),b,WB),d("bout_tulipe","Bout de canapé tulipe",80,ronde(.44,.52,"tulipe",.02),[[S,.5],[V,.5]],MA),d("bout_croisé".replace("é","e"),"Bout de canapé croisé",70,ronde(.45,.52,"croix",.022),bm,MB),d("gigognes","Tables gigognes",95,gigognes,b,WB),d("chevet","Table de chevet",75,chevet("tiroir"),[[B,.3],[B,.25],[M,.8]],[["#C98B50","#C98B50","#C9A15B"],["#F1EADC","#F1EADC","#C9A15B"],["#8A5A3A","#6E4433","#C9A15B"],["#C98AA0","#F1EADC","#C9A15B"],["#7FA9A3","#F1EADC","#C9A15B"]]),d("chevet_cube","Chevet cube",60,chevet("cube"),[[V,.3],[B,.25],[M,.7]],[["#F1EADC","#C98B50","#C9A15B"],["#E2B04A","#C98B50","#3A3432"],["#3F5C86","#E2C08E","#C9A15B"],["#C98B50","#C98B50","#3A3432"]]),
    d("bureau","Bureau",160,bureau("simple"),[[B,.3],[B,.25],[M,.8]],[["#C98B50","#C98B50","#C9A15B"],["#F1EADC","#E2C08E","#C9A15B"],["#8A5A3A","#6E4433","#C9A15B"],["#7FA9A3","#C98B50","#C9A15B"]]),d("bureau_ministre","Bureau de bibliothèque",340,bureau("ministre"),[[B,.45],[M,.8],[V,.35]],[["#8A4B2E","#C9A15B","#2F6B54"],["#5A3525","#C9A15B","#A2503C"],["#F1EADC","#C9A15B","#B9CBDD"]]),d("secretaire","Secrétaire",240,bureau("secretaire"),[[B,.3],[B,.25]],WB),d("console","Console à tiroirs",140,console("tiroirs"),[[B,.3],[V,.3],[M,.8]],[["#C98B50","#F1EADC","#C9A15B"],["#8A5A3A","#7FA9A3","#C9A15B"],["#8A5A3A","#8A5A3A","#C9A15B"]]),d("console_metal","Console d'atelier",120,console("metal"),bm,MB),d("console_baroque","Console ancienne",210,console("baroque"),[[S,.5],[M,.8]],[["#F0EBE3","#C9A15B"],["#8FA39B","#C9A15B"],["#4A4644","#C9A15B"]]),d("coiffeuse","Coiffeuse",230,coiffeuse,[[V,.35],[M,.8],[8,1.]],[["#F1EADC","#C9A15B","#FFFFFF"],["#E9BBB8","#C9A15B","#FFFFFF"],["#8A5A3A","#C9A15B","#FFFFFF"],["#A9CFC4","#C9A15B","#FFFFFF"]])]
