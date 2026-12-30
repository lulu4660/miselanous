"""Fenêtres et portes : l'encadrement, les battants, les petits bois, la poignée. Origine : au milieu, en bas, sur le mur ; z vers la pièce."""
from formes import *
E=.17      # l'épaisseur du mur
def cadre(m,l,h,bas,ep=.075,saille=.022,appui=True,z=0):
    """La moulure autour du trou, côté pièce, et l'appui."""
    for s in(-1,1): m.planche(s*(l/2)-(ep if s<0 else 0),bas-(0 if appui else 0),0,s*(l/2)+(ep if s>0 else 0),bas+h+ep,saille,z,.007)
    m.planche(-l/2-ep-.012,bas+h,0,l/2+ep+.012,bas+h+ep+.012,saille+.010,z,.007)
    if appui: m.planche(-l/2-ep-.03,bas-.035,-.02,l/2+ep+.03,bas,.075,z,.010); m.planche(-l/2-ep*.6,bas-.095,0,l/2+ep*.6,bas-.035,.020,z,.006)
def tableau(m,l,h,bas,z=0):
    """L'épaisseur du mur, tout autour du trou."""
    for x0,x1,y0,y1 in((-l/2-.02,-l/2,bas-.02,bas+h+.02),(l/2,l/2+.02,bas-.02,bas+h+.02),(-l/2,l/2,bas+h,bas+h+.02),(-l/2,l/2,bas-.02,bas)): m.planche(x0,y0,-E,x1,y1,.004,z,.001)
def battants(m,l,h,bas,cx,cy,nb=2,z=0,m_=.052,bois=.024,zv=-.085,plein=0.):
    """Les battants, avec leurs petits bois. plein : le bas de la porte est en bois."""
    b=l/nb
    for i in range(nb):
        x0,x1=-l/2+i*b,-l/2+(i+1)*b
        for a,c in((x0,x0+m_),(x1-m_,x1)): m.planche(a,bas,zv-.022,c,bas+h,zv+.022,z,.006)
        for a,c in((bas,bas+m_*1.25),(bas+h-m_,bas+h)): m.planche(x0+m_,a,zv-.021,x1-m_,c,zv+.021,z,.006)
        n=cx//nb if cx>=nb else 1
        for k in range(1,n): x=x0+b*k/n; m.planche(x-bois/2,bas+m_,zv-.014,x+bois/2,bas+h-m_,zv+.014,z,.005)
        for k in range(1,cy): y=bas+h*k/cy; m.planche(x0+m_,y-bois/2,zv-.013,x1-m_,y+bois/2,zv+.013,z,.005)
        if plein: m.planche(x0+m_,bas+m_,zv-.012,x1-m_,bas+plein,zv+.012,z,.006); m.planche(x0+m_+.05,bas+m_+.05,zv+.006,x1-m_-.05,bas+plein-.05,zv+.020,z,.010)
    if nb==2: poignee(m,m_*.55,bas+h*(.47 if h>1.6 else .42),zv+.022)
def poignee(m,x,y,z,zone=1,s=1): m(cylindre(.016,.012,zone,14),x,y,z,tour(90)); m(tube([(x,y,z+.010),(x,y,z+.032),(x+s*.03,y-.004,z+.036),(x+s*.085,y-.010,z+.034)],[.007,.007,.0075,.0065],zone,8))
def fenetre(l,h,bas,cx,cy,nb=2,**k):
    def f():
        m=Meuble(); tableau(m,l,h,bas); cadre(m,l,h,bas,appui=bas>.1); battants(m,l,h,bas,cx,cy,nb,**k); m.plus=dict(large=l,haut=h,bas=bas,carreaux=[cx,cy],passe=round(.92-.012*cx*cy*2.4/(l*h),3)); return m
    return f
def porte(genre):
    def f():
        l,h=.84,2.06; m=Meuble(); tableau(m,l,h,0); cadre(m,l,h,0,appui=False,ep=.085); z=-.055
        if genre=="vitree": battants(m,l,h,.0,2,5,1,zv=z,m_=.095,plein=.62)
        elif genre=="lames":
            for i in range(6): x=-l/2+l*i/6; m.planche(x+.002,.006,z-.02,x+l/6-.002,h-.004,z+.018,0,.006)
            for y in(.34,1.62): m.planche(-l/2+.03,y,z+.016,l/2-.03,y+.11,z+.038,0,.007)
        elif genre=="chatiere":
            m.planche(-l/2+.004,.40,z-.02,l/2-.004,h-.004,z+.02,0,.006)
            for a,b in((-l/2+.004,-.13),(.13,l/2-.004)): m.planche(a,.006,z-.02,b,.40,z+.02,0,.006)
            m.planche(-.13,.006,z-.02,.13,.05,z+.02,0,.005); m.planche(-.125,.055,z-.004,.125,.345,z+.004,2,.004); [m.planche(*q,z+.032,1,.006) for q in((-.165,.02,z+.018,-.125,.40),(.125,.02,z+.018,.165,.40),(-.165,.36,z+.018,.165,.40))]
            for y0,y1 in((.52,1.02),(1.14,1.90)): m.planche(-.30,y0,z+.012,.30,y1,z+.030,0,.012)
        else:
            m.planche(-l/2+.004,.006,z-.02,l/2-.004,h-.004,z+.02,0,.006)
            for y0,y1 in(((.16,.80),(.94,1.90)) if genre=="panneaux" else ()):
                for x0,x1 in((-.32,-.035),(.035,.32)): m.planche(x0,y0,z+.012,x1,y1,z+.030,0,.013)
        poignee(m,l/2-.075,.98,z+.024,1,-1); m.plus=dict(large=l,haut=h,bas=0.,porte=True); return m
    return f
CL_,CH_,CB_=.26,.31,.035      # la chatière : large, haute, et son seuil
def arche(l,h,r,n=8): return [(-l/2,0),(l/2,0)]+[(l/2-r+r*math.cos(a),h-r+r*math.sin(a)) for a in np.linspace(0,math.pi/2,n)]+[(-l/2+r-r*math.sin(a),h-r+r*math.cos(a)) for a in np.linspace(0,math.pi/2,n)]
def chatiere():
    """Un cadre à sa taille, dans l'épaisseur du mur. Le battant est une pièce à part : il se balance."""
    m=Meuble(); l,h,b=CL_,CH_,CB_; tableau(m,l,h,b)
    for s in(-1,1): m.planche(s*l/2-(.05 if s<0 else 0),b-.03,0,s*l/2+(.05 if s>0 else 0),b+h+.05,.020,0,.008); m(boule(.007,1,10,6,(1,1,.5)),s*(l/2+.025),b+.02,.020); m(boule(.007,1,10,6,(1,1,.5)),s*(l/2+.025),b+h+.02,.020)
    m.planche(-l/2-.05,b+h,0,l/2+.05,b+h+.05,.024,0,.010); m.planche(-l/2-.05,b-.03,-.01,l/2+.05,b,.034,0,.009)
    m.plus=dict(large=l,haut=h,bas=b,porte=True,battant="chatiere_battant",gond=round(h-.012,3)); return m
def battant():
    """Origine : ses gonds. Il pend, une patte en relief de chaque côté."""
    m=Meuble(); l,h=CL_-.014,CH_-.026; m(plaque(arche(l,h,.004),.010,0,.003),0,-h,0)
    m.planche(-l/2,-h-.004,-.007,l/2,-h+.014,.007,2,.004); m(cylindre(.006,l,2,10),-l/2,0,0,tour(0,0,-90))
    for z in(-1,1):
        m(boule(1,1,18,10,(.034,.027,.005)),0,-h*.60,z*.005)
        for x,y,a in((-.040,.020,.4),(-.015,.040,.12),(.015,.040,-.12),(.040,.020,-.4)): m(boule(1,1,14,8,(.0115,.016,.0045)),x,-h*.60+y,z*.005,tour(0,0,math.degrees(a)))
    m.plus=dict(large=l,haut=h); return m
B,P,M_=1,0,3      # bois, peint, métal
FE=dict(zones=[[6,.35],[3,.7]])
CL=[["#F4EFE4","#C9A15B"],["#C98B50","#8A7A68"],["#6E4433","#C9A15B"],["#7FA9A3","#C9A15B"],["#3E4A52","#B9B4AA"],["#C4607A","#D9C08A"]]
CH=[["#F4EFE4","#C9A15B","#EE9E4E","#C9702F","#F6E3C2"],["#C98B50","#8A7A68","#F4E3C4","#A9774A","#C98B50"],["#6E4433","#C9A15B","#8FB8A8","#F1EADC","#5F8A7E"],["#7FA9A3","#C9A15B","#F1EADC","#7FA9A3","#C9A15B"],["#3E4A52","#B9B4AA","#C9D3D6","#5A6A74","#8E9596"],["#C4607A","#D9C08A","#F6D3DA","#C4607A","#F1EADC"]]
def liste():
    r=[("fenetre_campagne","Fenêtre à six carreaux",120,fenetre(1.42,1.34,.78,2,3)),("porte_fenetre","Porte-fenêtre",320,fenetre(1.44,2.09,.03,4,4)),("fenetre_simple","Fenêtre à deux battants",90,fenetre(1.0,1.2,.88,2,2)),("fenetre_haute","Haute fenêtre",180,fenetre(.80,1.86,.34,2,5)),("fenetre_bandeau","Fenêtre en bandeau",140,fenetre(2.0,.72,1.24,4,1,nb=1)),("petite_fenetre","Petite fenêtre",60,fenetre(.70,.80,1.12,2,2,nb=1)),("grande_baie","Grande baie vitrée",560,fenetre(2.6,2.1,.03,4,1)),("verriere","Verrière d'atelier",480,fenetre(2.3,1.5,.72,6,4,nb=1,bois=.018)),("fenetre_carree","Grand carreau",150,fenetre(1.25,1.25,.74,1,1,nb=1))]
    r+=[("porte_panneaux","Porte à panneaux",80,porte("panneaux")),("porte_lisse","Porte lisse",60,porte("lisse")),("porte_vitree","Porte vitrée",140,porte("vitree")),("porte_lames","Porte de grange",130,porte("lames")),("porte_chatiere","Porte à chatière",190,porte("chatiere"))]
    return [dict(id=i,nom=n,rayon="ouvertures",prix=p,fait=f,pose="mur",couleurs=CL,**(dict(zones=FE["zones"]+[[0,.2]]) if "porte_" in i and i!="porte_fenetre" else FE)) for i,n,p,f in r]+[
        dict(id="chatiere",nom="Chatière",rayon="ouvertures",prix=70,fait=chatiere,pose="mur",zones=[[6,.35],[3,.5],[0,.3]],couleurs=CH),dict(id="chatiere_battant",nom="Battant",rayon="facade",prix=0,fait=battant,pose="mur",zones=[[0,.35],[0,.3],[0,.4]],couleurs=[[c[2],c[3],c[4]] for c in CH])]
