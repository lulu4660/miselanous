"""Tout ce qui éclaire : suspensions, lampes à poser, lampadaires, appliques, bougies, guirlandes."""
from formes import *
CH=(1.,.60,.30)
B,T,M,O,V=1,2,3,4,6      # bois, tissu, métal, osier, verni
def ampoule(m,x,y,z,r=.032,zone=0): m(boule(r,zone,16,10,(1,1.18,1)),x,y,z)
def fil_plafond(m,bas,zone=1,x=0.,z=0.): m(cylindre(.055,.022,zone,24,.006),x,-.022,z); m(cylindre(.0035,-bas-.02,zone,6,0),x,bas,z)
def abat(m,x,y,z,r0,r1,h,zone=0,n=36,ep=.004): m(tourne([(r0,0),(r1,h),(r1-ep,h),(r0-ep,0),(r0,0)],zone,n,False),x,y,z)
def bougie(m,x,y,z,r=.022,h=.07,zone=0,flamme=2): m(cylindre(r,h,zone,16,.004),x,y,z); m(cylindre(.0016,.012,flamme,5,0),x,y+h,z); m(tourne([(0,0),(.0055,.006),(.006,.013),(.003,.026),(0,.036)],flamme,10),x,y+h+.006,z)
def s_ampoule():
    m=Meuble(); fil_plafond(m,-.42); m(cylindre(.019,.055,1,14,.003),0,-.475,0); ampoule(m,0,-.505,0,.036); m.lampe(0,-.505,0,.036,.52); return m
def s_globe():
    m=Meuble(); fil_plafond(m,-.40); m(cylindre(.045,.04,1,20,.006),0,-.42,0); m(boule(.165,0,32,20),0,-.575,0); m.lampe(0,-.575,0,.165,.62); return m
def s_cloche():
    m=Meuble(); fil_plafond(m,-.45); m(cylindre(.030,.07,1,16,.005),0,-.50,0); m(tourne([(.03,.0),(.07,-.02),(.15,-.09),(.215,-.19),(.225,-.205),(.218,-.205),(.145,-.095),(.066,-.028),(.03,-.008)],0,40),0,-.50,0); ampoule(m,0,-.63,0,.038,2); m.lampe(0,-.66,0,.04,.60,0); return m
def s_osier():
    m=Meuble(); fil_plafond(m,-.34)
    m(tourne([(.05,0),(.17,-.06),(.25,-.17),(.265,-.26),(.258,-.26),(.243,-.17),(.165,-.066),(.05,-.008)],0,40),0,-.34,0); m(tube([(math.cos(a)*.262,-.60,math.sin(a)*.262) for a in np.linspace(0,2*math.pi,40,endpoint=False)],.008,0,6,True)); ampoule(m,0,-.47,0,.04,2); m.lampe(0,-.50,0,.045,.60,1); return m
def s_papier():
    m=Meuble(); fil_plafond(m,-.30); pr=[(math.sin(a)*.23*(1+.018*math.cos(a*26)),-math.cos(a)*.20) for a in np.linspace(.18,math.pi-.18,53)]; m(tourne(pr,0,36),0,-.50,0); m.lampe(0,-.50,0,.20,.60); return m
def s_lustre():
    m=Meuble(); fil_plafond(m,-.34); m(tourne([(0,-.30),(.018,-.27),(.034,-.22),(.016,-.18),(.030,-.12),(.016,-.06),(.020,0),(0,.01)],1,20),0,-.34,0)
    for k in range(6):
        a=k*math.pi/3; c,s=math.cos(a),math.sin(a); m(tube(courbe([(.015,-.56),(.12,-.61),(.22,-.57),(.255,-.51)],6),.006,1,8).plie(lambda x,y,z:(x*c-z*s,y,x*s+z*c)) if False else tube([(r*c,y,r*s) for r,y in courbe([(.015,-.56),(.12,-.61),(.22,-.57),(.255,-.51)],6)],.006,1,8)); m(cylindre(.026,.008,1,16,.003),.255*c,-.515,.255*s); m(cylindre(.010,.06,2,10,.002),.255*c,-.507,.255*s); ampoule(m,.255*c,-.428,.255*s,.014)
    m.lampe(0,-.44,0,.24,.62); return m
def s_rail():
    m=Meuble(); m.planche(-.45,-.03,-.02,.45,0,.02,1,.004)
    for x in(-.33,0,.33): m(cylindre(.006,.06,1,8,0),x,-.09,0); m(cylindre(.036,.10,1,18,.004,.028),x,-.185,.03,tour(-24)); ampoule(m,x,-.187,.048,.022); m.lampe(x,-.20,.055,.025,.20)
    return m
def l_abat(r0,r1,h,pied,haut,force=.17):
    def f():
        m=Meuble(); y=pied(m); m(cylindre(.004,haut-y+.02,1,6,0),0,y,0); abat(m,0,haut,0,r0,r1,h); ampoule(m,0,haut+h*.40,0,.024,0); m.lampe(0,haut+h*.42,0,.04,force,1); e=max(.06,r0*.62); m.corps(-e,0,-e,e,haut+h,e,vide=True); return m
    return f
def pied_boule(m): m(cylindre(.062,.012,1,28,.004)); m(boule(.072,2,28,18,(1,.95,1)),0,.080,0); m(cylindre(.014,.03,1,12,.002),0,.146,0); return .17
def pied_galet(m): 
    y=.0
    for r,h,x in((.075,.045,0),(.060,.040,.006),(.044,.034,-.004)): m(boule(r,2,24,14,(1,h/r/1.0*.62,.92)),x,y+h*.55,0); y+=h*.98
    return y
def pied_bois(m): m(tourne([(0,0),(.066,0),(.070,.012),(.030,.026),(.018,.05),(.030,.095),(.036,.13),(.020,.165),(.013,.19),(0,.19)],2,28)); return .185
def pied_bouteille(m): m(tourne([(0,0),(.055,0),(.060,.01),(.060,.11),(.050,.145),(.020,.175),(.018,.205),(0,.205)],2,28)); return .20
def l_banquier():
    m=Meuble(); m(cylindre(.085,.018,1,32,.006)); m(cylindre(.010,.30,1,12,.002),0,.015,0); m(tube(courbe([(0,.30,0),(0,.33,.01),(0,.34,.05)],5),.008,1,8))
    f=boite(.24,.075,.13,2,.035); f.p[:,1]+=.012*np.cos(f.p[:,0]/.12*1.5); m(f,0,.345,.05); m.planche(-.10,.302,.0,.10,.310,.10,0,.003); m.lampe(0,.29,.05,.04,.15,0); return m
def l_architecte():
    m=Meuble(); m(cylindre(.075,.022,1,28,.005)); m(tube([(0,.02,0),(-.05,.27,0)],.007,1,8)); m(boule(.014,1,12,8),-.05,.27,0); m(tube([(-.05,.27,0),(.14,.46,0)],.007,1,8)); m(boule(.014,1,12,8),.14,.46,0); m(tourne([(.018,.05),(.028,.04),(.065,-.035),(.062,-.035),(.025,.036)],0,28),.165,.435,0,tour(0,0,24)); ampoule(m,.176,.41,0,.022,2); m.lampe(.185,.39,0,.03,.17); return m
def l_lune():
    m=Meuble(); m(cylindre(.055,.016,1,24,.004)); m(tube([(.085*math.cos(a),.12+.085*math.sin(a),0) for a in np.linspace(-1.35,3.6,24)],.006,1,8)); m(boule(.066,0,26,16),0,.115,0); m.lampe(0,.115,0,.066,.13); return m
def l_champignon():
    m=Meuble(); m(tourne([(0,0),(.055,0),(.052,.02),(.030,.07),(.027,.13),(.036,.17),(0,.17)],2,24)); m(tourne([(.0,.265),(.055,.255),(.098,.215),(.118,.165),(.110,.150),(.085,.158),(.036,.165)],0,36)); m.lampe(0,.19,0,.06,.14,1); return m
def l_lave():
    m=Meuble(); m(tourne([(0,0),(.062,0),(.058,.02),(.036,.095),(0,.095)],1,24)); m(tourne([(0,.09),(.036,.095),(.062,.17),(.034,.35),(0,.35)],0,28)); m(tourne([(0,.34),(.034,.35),(.024,.39),(0,.395)],1,24))
    for x,y,r in((.008,.14,.030),(-.012,.21,.022),(.006,.28,.014)): m(boule(r,2,14,10),x,y,0)
    m.lampe(0,.22,0,.05,.10); return m
def l_guirlande_bocal():
    m=Meuble(); m(tourne([(0,0),(.055,0),(.060,.01),(.060,.13),(.045,.155),(.045,.175),(.041,.175),(.041,.15),(.055,.125),(.055,.012),(0,.008)],2,26)); h=np.random.default_rng(3)
    p=[(math.cos(i*1.9)*.035*(.5+.5*h.random()),.02+i*.0065,math.sin(i*1.9)*.035*(.5+.5*h.random())) for i in range(20)]; m(tube(courbe(p,3),.0016,1,4)); [m(boule(.007,0,8,6),*q) for q in p]; m.lampe(0,.09,0,.04,.09); return m
def b_bougie(): m=Meuble(); m(tourne([(0,0),(.055,0),(.062,.008),(.060,.014),(.030,.010),(0,.010)],1,24)); bougie(m,0,.010,0,.024,.085); m.lampe(0,.13,0,.013,.07); m.lampes[-1]["flamme"]=True; return m
def b_trio():
    m=Meuble(); m.planche(-.15,0,-.05,.15,.016,.05,1,.006)
    for x,h,r in((-.09,.10,.024),(.0,.065,.028),(.085,.13,.022)): bougie(m,x,.016,0,r,h); m.lampe(x,.016+h+.03,0,.013,.05); m.lampes[-1]["flamme"]=True
    return m
def b_chandelier():
    m=Meuble(); m(tourne([(0,0),(.060,0),(.062,.010),(.022,.03),(.013,.07),(.020,.11),(.010,.16),(.010,.24),(0,.24)],1,24)); m(tube(courbe([(-.12,.27,0),(-.10,.22,0),(0,.205,0),(.10,.22,0),(.12,.27,0)],6),.007,1,8))
    for x,y in((-.12,.265),(0,.24),(.12,.265)): m(cylindre(.022,.012,1,16,.003),x,y,0); bougie(m,x,y+.012,0,.012,.11); m.lampe(x,y+.15,0,.012,.05); m.lampes[-1]["flamme"]=True
    return m
def b_photophore():
    m=Meuble(); m(tourne([(0,0),(.042,0),(.048,.01),(.050,.075),(.046,.075),(.044,.012),(0,.010)],2,24)); bougie(m,0,.010,0,.026,.022); m.lampe(0,.06,0,.02,.06); m.lampes[-1]["flamme"]=True; return m
def b_lanterne():
    m=Meuble()
    for x in(-.07,.07):
        for z in(-.07,.07): m.planche(x-.008,.02,z-.008,x+.008,.245,z+.008,1,.003)
    m.planche(-.088,0,-.088,.088,.024,.088,1,.005); m.planche(-.088,.24,-.088,.088,.258,.088,1,.005); m(tourne([(.115,0),(.05,.055),(.03,.075),(0,.08)],1,4,False),0,.256,0,tour(0,45)); m(tube([(.035*math.cos(a),.345+.035*math.sin(a),0) for a in np.linspace(-.6,math.pi+.6,16)],.004,1,6)); bougie(m,0,.024,0,.030,.08); m.lampe(0,.14,0,.014,.10); m.lampes[-1]["flamme"]=True; m.corps(-.09,0,-.09,.09,.33,.09,vide=True); return m
def d_droit():
    m=Meuble(); m(cylindre(.14,.022,1,36,.006)); m(cylindre(.011,1.36,1,12,.002),0,.02,0); abat(m,0,1.26,0,.215,.165,.27); m(cylindre(.0025,.10,1,5,0),.06,1.17,0); m(boule(.009,1,10,8),.06,1.165,0); ampoule(m,0,1.38,0,.035); m.lampe(0,1.385,0,.05,.66,1); m.corps(-.13,0,-.13,.13,1.2,.13,vide=True); return m
def d_trepied():
    m=Meuble()
    for k in range(3): a=k*2*math.pi/3+.5; m(tube([(math.cos(a)*.26,0,math.sin(a)*.26),(math.cos(a)*.030,1.08,math.sin(a)*.030)],[.016,.013],1,10))
    m(cylindre(.045,.04,2,20,.006),0,1.06,0); abat(m,0,1.14,0,.23,.19,.28); m(cylindre(.006,.12,2,8,0),0,1.08,0); ampoule(m,0,1.26,0,.035); m.lampe(0,1.27,0,.05,.66,1); m.corps(-.20,0,-.20,.20,1.1,.20,vide=True); return m
def d_arc():
    m=Meuble(); m(boite(.30,.07,.24,2,.012),-.46,.035,0); m(tube(courbe([(-.46,.06,0),(-.47,.9,0),(-.30,1.55,0),(.05,1.80,0),(.36,1.68,0),(.44,1.52,0)],10),.013,1,10)); m(tourne([(.02,.13),(.09,.10),(.165,.0),(.160,.0),(.085,.092),(.02,.12)],0,36),.44,1.40,0); ampoule(m,.44,1.43,0,.036,3); m.lampe(.44,1.40,0,.05,.62); m.corps(-.62,0,-.13,-.30,.10,.13); m.corps(-.50,0,-.03,-.42,1.4,.03,vide=True); return m
def d_liseuse():
    m=Meuble(); m(cylindre(.12,.02,1,32,.005)); m(cylindre(.009,1.22,1,10,.002),0,.018,0); m(tube(courbe([(0,1.22,0),(.02,1.32,0),(.12,1.36,0),(.20,1.30,0)],8),.008,1,8)); m(tourne([(.014,.10),(.035,.085),(.060,0),(.056,0),(.030,.08)],0,26),.225,1.21,0,tour(0,0,12)); ampoule(m,.232,1.23,0,.024,2); m.lampe(.24,1.20,0,.03,.42); m.corps(-.11,0,-.11,.11,1.25,.11,vide=True); return m
def d_papier():
    m=Meuble()
    for a in range(3): t=a*2*math.pi/3; m(tube([(math.cos(t)*.13,0,math.sin(t)*.13),(math.cos(t)*.11,.10,math.sin(t)*.11)],.009,1,8))
    pr=[(.02,.09)]+[(.145*(1+.03*math.cos(y*95))*(1-.10*math.cos(y*4.6)),y) for y in np.linspace(.10,1.18,60)]+[(.02,1.19)]; m(tourne(pr,0,30)); m.lampe(0,.65,0,.15,.42); m.corps(-.14,0,-.14,.14,1.19,.14); return m
def d_etageres():
    m=Meuble()
    for x in(-.14,.14):
        for z in(-.14,.14): m.planche(x-.012,0,z-.012,x+.012,1.30,z+.012,1,.004)
    for y in(.12,.48): m.planche(-.15,y,-.15,.15,y+.018,.15,1,.004); m.pose(y+.018,-.13,-.13,.13,.13)
    for z in(-.14,.14): m.planche(-.13,.82,z-.003,.13,1.28,z+.003,0,.002)
    for x in(-.14,.14): m.planche(x-.003,.82,-.13,x+.003,1.28,.13,0,.002)
    m.planche(-.155,1.29,-.155,.155,1.31,.155,1,.005); m.pose(1.31,-.14,-.14,.14,.14); m.lampe(0,1.04,0,.10,.46); m.corps(-.15,0,-.15,.15,1.31,.15); return m
def a_applique():
    m=Meuble(); m(cylindre(.05,.016,1,24,.004),0,0,0,tour(90)); m(tube(courbe([(0,0,.015),(0,-.02,.07),(0,.02,.10)],6),.008,1,8)); abat(m,0,.02,.10,.095,.065,.14); ampoule(m,0,.08,.10,.022); m.lampe(0,.09,.10,.04,.24,1); return m
def a_globe():
    m=Meuble(); m(cylindre(.045,.016,1,24,.004),0,0,0,tour(90)); m(tube([(0,0,.014),(0,0,.09)],.008,1,8)); m(cylindre(.024,.03,1,16,.003),0,0,.09); m(boule(.075,0,24,16),0,.095,.09); m.lampe(0,.095,.09,.075,.24); return m
def a_bras():
    m=Meuble(); m(cylindre(.045,.016,1,24,.004),0,0,0,tour(90)); m(tube([(0,0,.012),(0,.10,.16)],.007,1,8)); m(boule(.012,1,10,8),0,.10,.16); m(tube([(0,.10,.16),(0,.02,.34)],.007,1,8)); m(tourne([(.016,.06),(.030,.05),(.070,-.03),(.066,-.03),(.026,.045)],0,26),0,-.005,.35,tour(-20)); ampoule(m,0,-.02,.35,.022,2); m.lampe(0,-.04,.355,.03,.26); return m
def g_guirlande(large,creux,n,force=.0106):
    def f():
        m=Meuble(); p=[(x*large/2,-creux*(1-x*x)+.01*math.sin(x*9),.02) for x in np.linspace(-1,1,28)]; m(tube(p,.003,1,5)); m.plus["halos"]=[]
        for i in range(n): x=-1+2*(i+.5)/n; y=-creux*(1-x*x); m(cylindre(.007,.022,1,8,.001),x*large/2,y-.026,.022); m(boule(.015,0,12,8,(1,1.3,1)),x*large/2,y-.042,.022); m.plus["halos"].append([round(x*large/2,3),round(y-.042,3),.024,.075,.55])
        for x in(-.5,0,.5): m.lampe(x*large,-creux*(1-(2*x)**2)*1.-.03,.03,.10,force*n/3)
        return m
    return f
def a_neon(genre):
    def f():
        m=Meuble()
        if genre=="chat":
            l=courbe([(-.16,-.10,.02),(-.17,.06,.02),(-.155,.18,.02),(-.07,.12,.02),(.07,.12,.02),(.155,.18,.02),(.17,.06,.02),(.16,-.10,.02),(0,-.15,.02)],8,True); m(tube(l,.008,0,8,True))
            for s in(-1,1): m(tube([(s*.075+math.cos(a)*.022,.01+math.sin(a)*.022,.02) for a in np.linspace(0,math.pi,8)],.006,0,6)); [m(tube([(s*.05,-.055+d*.4,.02),(s*.13,-.05+d,.02)],.005,0,6)) for d in(-.018,.018)]
        elif genre=="lune": m(tube(courbe([(.03,.17,.02),(-.10,.12,.02),(-.14,0,.02),(-.10,-.12,.02),(.03,-.17,.02),(-.03,-.09,.02),(-.05,0,.02),(-.03,.09,.02)],8,True),.009,0,8,True)); m(tube([(.09+math.cos(a)*(.045 if i%2 else .018),.05+math.sin(a)*(.045 if i%2 else .018),.02) for i,a in enumerate(np.linspace(0,2*math.pi,10,endpoint=False)+.31)],.006,0,6,True))
        else: m(tube(courbe([(0,-.14,.02),(-.16,.02,.02),(-.13,.14,.02),(-.03,.12,.02),(0,.07,.02),(.03,.12,.02),(.13,.14,.02),(.16,.02,.02)],8,True),.010,0,8,True))
        for s in(-1,1): m(cylindre(.004,.018,1,6,0),s*.12,.06,0,tour(90))
        m.lampe(0,0,.26,.10,.12,0,(1.,.42,.50) if genre!="lune" else (1.,.72,.34)); return m
    return f
A=[["#FFE3B0","#4A3A34"],["#FFE3B0","#C9A15B"],["#FFE3B0","#F2ECE0"]]
AB=[["#F6E3BE","#B98A4B","#3F7F86"],["#F3C7B0","#8A5A3A","#E9DFCB"],["#CFE0D2","#C9A15B","#7E9A6A"],["#F0D27C","#4A3A34","#B4533C"],["#E8D9F0","#C9A15B","#6A5284"],["#F7F1E4","#4A3A34","#2E3A4A"]]
G=[["#F6EBD6","#C9A15B"],["#F6EBD6","#3A3432"],["#FBE3D2","#B4533C"]]
def d(i,n,p,f,z,c,pose="sol",**k): return dict(id=i,nom=n,rayon="lumieres",prix=p,fait=f,zones=z,couleurs=c,pose=pose,**k)
GL=[0,.3,0,0]
def liste():
    P="plafond"; L=1.5; ab=[[T,0.,1.15],[M,.6],[V,.5]]; me=[[M,.55],[M,.55],[0,0,2.2]]
    return [
    d("ampoule","Simple ampoule",0,s_ampoule,[[0,.2,2.6],[V,.3]],A,P),
    d("globe","Suspension globe",70,s_globe,[[0,.3,1.2],[M,.6]],G,P),
    d("cloche","Suspension d'atelier",85,s_cloche,[[V,.4],[M,.5],[0,0,2.4]],[["#3F6B62","#2E2A28","#FFE3B0"],["#B4533C","#2E2A28","#FFE3B0"],["#E9B44C","#4A3A34","#FFE3B0"],["#2F3B4C","#C9A15B","#FFE3B0"],["#F2ECE0","#C9A15B","#FFE3B0"]],P),
    d("suspension_osier","Suspension en osier",95,s_osier,[[O,0,.45],[V,.2],[0,0,2.4]],[["#D6A868","#8A5A3A","#FFE3B0"],["#A9713F","#4A3A34","#FFE3B0"],["#EFE0C4","#B98A4B","#FFE3B0"]],P),
    d("boule_papier","Boule de papier",40,s_papier,[[0,0,1.0],[V,.2]],[["#F8EEDC","#4A3A34"],["#F4C9B8","#4A3A34"],["#CFE3DA","#4A3A34"],["#F6D98A","#4A3A34"]],P),
    d("lustre","Lustre à six branches",240,s_lustre,[[0,0,2.4],[M,.75],[0,0,.1]],[["#FFE3B0","#C9A15B","#F6EBD6"],["#FFE3B0","#3A3432","#F6EBD6"],["#FFE3B0","#B9BDBE","#F6EBD6"]],P),
    d("rail_spots","Rail de trois spots",130,s_rail,[[0,0,2.4],[V,.4]],[["#FFE3B0","#F2ECE0"],["#FFE3B0","#3A3432"],["#FFE3B0","#C9A15B"]],P),
    d("lampe_boule","Lampe au pied rond",45,l_abat(.125,.085,.15,pied_boule,.20),ab,AB,"dessus"),
    d("lampe_galets","Lampe aux galets",55,l_abat(.12,.10,.15,pied_galet,.15),[[T,0,1.15],[M,.5],[5,.2]],[["#F6E3BE","#B98A4B","#A79F95"],["#F7F1E4","#4A3A34","#D9CFC0"],["#CFE0D2","#C9A15B","#77716C"]],"dessus"),
    d("lampe_bois","Lampe en bois tourné",50,l_abat(.13,.075,.16,pied_bois,.21),[[T,0,1.15],[M,.5],[B,.25]],[["#F6E3BE","#C9A15B","#B9793F"],["#F3C7B0","#C9A15B","#6E4433"],["#F0D27C","#4A3A34","#DDB37A"]],"dessus"),
    d("lampe_bouteille","Lampe bouteille",48,l_abat(.12,.09,.14,pied_bouteille,.225),[[T,0,1.15],[M,.5],[V,.8]],AB,"dessus"),
    d("lampe_banquier","Lampe de bibliothèque",80,l_banquier,[[0,0,1.6],[M,.8],[V,.8,.5]],[["#FFF0C8","#C9A15B","#2F6B4C"],["#FFF0C8","#C9A15B","#2F4F7C"],["#FFF0C8","#8A7A68","#A2503C"]],"dessus"),
    d("lampe_architecte","Lampe d'architecte",60,l_architecte,[[V,.4],[M,.6],[0,0,2.4]],[["#B4533C","#4A3A34","#FFE3B0"],["#3F6B62","#4A3A34","#FFE3B0"],["#E9B44C","#8A8A88","#FFE3B0"],["#F2ECE0","#C9A15B","#FFE3B0"]],"dessus"),
    d("lampe_lune","Lampe pleine lune",75,l_lune,[[5,0,1.3],[M,.8]],[["#F8EBCB","#C9A15B"],["#F2EDE6","#3A3432"]],"dessus"),
    d("lampe_champignon","Lampe champignon",65,l_champignon,[[V,.5,.75],[V,.5],[V,.4]],[["#D9553F","#F2ECE0","#F6EBD6"],["#E9B44C","#F2ECE0","#F6EBD6"],["#7FA9A3","#F2ECE0","#F6EBD6"],["#E8A5B0","#F2ECE0","#F6EBD6"]],"dessus"),
    d("lampe_bulles","Lampe à bulles",90,l_lave,[[V,.8,1.0],[M,.7],[0,0,1.6]],[["#F2A65A","#B9BDBE","#D9553F"],["#B99AD9","#B9BDBE","#6A4EA0"],["#8CCFC0","#C9A15B","#2F8F86"]],"dessus"),
    d("bocal_lucioles","Bocal à lucioles",70,l_guirlande_bocal,[[0,0,2.6],[M,.4],[V,.9,.35]],[["#E8F08A","#4A3A34","#BFD6CE"],["#FFE3B0","#4A3A34","#D9DED6"]],"dessus"),
    d("bougie","Bougie",15,b_bougie,[[0,.2,.55],[M,.7],[0,0,3.]],[["#F6EBD6","#C9A15B","#FFC36A"],["#D98A72","#C9A15B","#FFC36A"],["#8FAE9A","#8A7A68","#FFC36A"]],"dessus"),
    d("bougies_trio","Trois bougies",35,b_trio,[[0,.2,.5],[B,.2],[0,0,3.]],[["#F6EBD6","#8A5A3A","#FFC36A"],["#E8B0A0","#D9B48A","#FFC36A"],["#A9B9D0","#6E4433","#FFC36A"]],"dessus"),
    d("chandelier","Chandelier",60,b_chandelier,[[0,.2,.5],[M,.8],[0,0,3.]],[["#F6EBD6","#C9A15B","#FFC36A"],["#F6EBD6","#3A3432","#FFC36A"],["#A2503C","#B9BDBE","#FFC36A"]],"dessus"),
    d("photophore","Photophore",20,b_photophore,[[0,.2,.5],[M,.7],[V,.9,.55]],[["#F6EBD6","#C9A15B","#E9B44C"],["#F6EBD6","#C9A15B","#C4607A"],["#F6EBD6","#C9A15B","#4F9A94"]],"dessus"),
    d("lanterne","Lanterne",55,b_lanterne,[[0,.2,.5],[V,.4],[0,0,3.]],[["#F6EBD6","#4A3A34","#FFC36A"],["#F6EBD6","#F2ECE0","#FFC36A"],["#F6EBD6","#B4533C","#FFC36A"],["#F6EBD6","#C9A15B","#FFC36A"]]),
    d("lampadaire","Lampadaire droit",120,d_droit,[[T,0,1.05],[M,.6]],[["#F6E3BE","#4A3A34"],["#F3C7B0","#C9A15B"],["#CFE0D2","#C9A15B"],["#F7F1E4","#3A3432"],["#F0D27C","#8A5A3A"]]),
    d("lampadaire_trepied","Lampadaire trépied",150,d_trepied,[[T,0,1.05],[B,.25],[M,.6]],[["#F7F1E4","#B9793F","#C9A15B"],["#F6E3BE","#6E4433","#C9A15B"],["#3F5C66","#DDB37A","#C9A15B"],["#E9B49C","#8A5A3A","#4A3A34"]]),
    d("lampadaire_arc","Grand lampadaire arc",220,d_arc,[[M,.6],[M,.8],[5,.4],[0,0,2.4]],[["#C9A15B","#C9A15B","#F0E9DF","#FFE3B0"],["#3A3432","#3A3432","#77716C","#FFE3B0"],["#D9DAD6","#D9DAD6","#3A3432","#FFE3B0"]]),
    d("liseuse","Liseuse",110,d_liseuse,[[V,.4],[M,.6],[0,0,2.4]],[["#3F6B62","#C9A15B","#FFE3B0"],["#E9B44C","#4A3A34","#FFE3B0"],["#F2ECE0","#C9A15B","#FFE3B0"],["#B4533C","#4A3A34","#FFE3B0"]]),
    d("colonne_papier","Colonne de papier",90,d_papier,[[0,0,.85],[B,.2]],[["#F8EEDC","#8A5A3A"],["#F6D9C4","#4A3A34"],["#DCE8DC","#8A5A3A"]]),
    d("lampadaire_etagere","Lampadaire étagère",140,d_etageres,[[T,0,.85],[B,.25]],[["#F6EBD6","#6E4433"],["#F6EBD6","#DDB37A"],["#F6EBD6","#3A3432"]]),
    d("applique","Applique abat-jour",50,a_applique,[[T,0,1.15],[M,.7]],[["#F6E3BE","#C9A15B"],["#F3C7B0","#4A3A34"],["#CFE0D2","#C9A15B"],["#F7F1E4","#3A3432"]],"mur",y=1.55),
    d("applique_globe","Applique boule",55,a_globe,[[0,.3,1.2],[M,.7]],G,"mur",y=1.60),
    d("applique_bras","Applique articulée",70,a_bras,[[V,.4],[M,.6],[0,0,2.4]],[["#3A3432","#C9A15B","#FFE3B0"],["#B4533C","#4A3A34","#FFE3B0"],["#F2ECE0","#C9A15B","#FFE3B0"]],"mur",y=1.50),
    d("guirlande","Guirlande lumineuse",45,g_guirlande(1.5,.16,12),[[0,0,2.8],[V,.2]],[["#FFDC9A","#4A3A34"],["#FFC2A0","#F2ECE0"],["#FFF3D6","#3F6B62"]],"mur",y=2.25),
    d("guirlande_longue","Grande guirlande",80,g_guirlande(2.8,.26,22),[[0,0,2.8],[V,.2]],[["#FFDC9A","#4A3A34"],["#FFF3D6","#F2ECE0"]],"mur",y=2.35),
    d("enseigne_chat","Enseigne tête de chat",130,a_neon("chat"),[[0,0,2.6],[M,.6]],[["#FF9AA8","#4A3A34"],["#8FE0D0","#4A3A34"],["#FFD27A","#4A3A34"]],"mur",y=1.70),
    d("enseigne_lune","Enseigne lune et étoile",130,a_neon("lune"),[[0,0,2.6],[M,.6]],[["#FFD27A","#4A3A34"],["#BFD0FF","#4A3A34"]],"mur",y=1.75),
    d("enseigne_coeur","Enseigne cœur",110,a_neon("coeur"),[[0,0,2.6],[M,.6]],[["#FF8FA0","#4A3A34"],["#FFD27A","#4A3A34"]],"mur",y=1.70),
    ]
