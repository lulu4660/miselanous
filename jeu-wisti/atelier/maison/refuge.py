"""Les meubles du refuge : les cloisons grillagées, la barrière basse des enclos, l'ardoise. Ils ne se vendent pas."""
from formes import *
B,T,K,M=0,1,2,3
# zones : 0 bois, 1 panneau peint, 2 métal, 3 ardoise
def grille(m,x0,y0,x1,y1,z,pas=.055,trav=.17,axe="x",r=.0024):
    """Des barreaux fins dans un cadre : en travers de x, ou de z."""
    n=max(2,round((x1-x0)/pas)); k=max(1,round((y1-y0)/trav)); p=lambda u,y:(u,y,z) if axe=="x" else (z,y,u)
    for i in range(1,n): u=x0+(x1-x0)*i/n; m(tube([p(u,y0),p(u,y1)],r,K,5))
    for j in range(1,k): y=y0+(y1-y0)*j/k; m(tube([p(x0,y),p(x1,y)],r*1.25,K,5))
def cloison():
    """Entre deux enclos, dans la profondeur : un panneau plein en bas, du grillage au-dessus."""
    m=Meuble(); L=.93; H=1.48; e=.022
    for z in(-L+.025,.02,L-.025): m.planche(-e,0,z-.025,e,H if z<L-.1 else H+.06,z+.025,B,.006)
    m.planche(-e,.0,-L+.05,e,.05,L-.05,B,.005); m.planche(-e,.56,-L+.05,e,.61,L-.05,B,.005); m.planche(-e*1.15,H-.05,-L,e*1.15,H,L-.05,B,.006); m.planche(-.009,.05,-L+.05,.009,.56,L-.05,T,.002)
    for a,b in((-L+.05,-.005),(.045,L-.05)): grille(m,a,.61,b,H-.05,0,.055,.20,"z")
    m(boule(.032,B,18,12),0,H+.085,L-.025); m.corps(-e,0,-L,e,.61,L); m.corps(-e,.61,-L,e,H,-L+.05); m.corps(-e,.61,L-.05,e,H,L); return m
def barriere():
    """Devant : une barrière basse, avec son portillon et son loquet."""
    m=Meuble(); L=.875; H=.27; e=.014
    for x in(-L+.018,-.24,.24,L-.018): m.planche(x-.018,0,-e,x+.018,H+(.03 if abs(x)<.3 else 0),e,B,.005)
    for a,b in((-L+.036,-.258),(.258,L-.036),(-.222,.222)): m.planche(a,.0+(.012 if a==-.222 else 0),-e*.8,b,.045,e*.8,B,.004); m.planche(a,H-.035,-e*.8,b,H,e*.8,B,.004); grille(m,a,.045,b,H-.035,0,.046,.5)
    m(cylindre(.011,.012,K,16),.205,H+.012,e,tour(90)); m(tube([(.205,H+.012,e+.008),(.262,H+.012,e+.008)],.005,K,8)); m.corps(-L,0,-e,L,.045,e); m.corps(-L,H-.035,-e,L,H,e); return m
def ardoise():
    """Au mur : leur nom à la craie."""
    m=Meuble(); l,h=.62,.27; m.planche(-l/2,-h/2,0,l/2,h/2,.012,M,.002)
    for q in((-l/2-.02,h/2-.006,0,l/2+.02,h/2+.022,.024),(-l/2-.02,-h/2-.022,0,l/2+.02,-h/2+.006,.024),(-l/2-.022,-h/2-.02,0,-l/2+.006,h/2+.02,.022),(l/2-.006,-h/2-.02,0,l/2+.022,h/2+.02,.022)): m.planche(*q,B,.004)
    m(cylindre(.006,.05,1,10),.20,-h/2+.012,.034,tour(0,0,90)); m.planche(-.12,-h/2-.030,.012,.30,-h/2-.018,.05,B,.003); m.corps(-l/2,-h/2,0,l/2,h/2,.02); return m
def liste():
    z=[[1,.25],[0,.1],[3,.5],[5,.05]]; c=[["#C99A63","#7FA08A","#B9BEC2","#2E3A38"]]
    d=lambda i,n,f,pose="sol",**k:dict(id=i,nom=n,rayon="refuge",prix=0,fait=f,zones=z,couleurs=c,pose=pose,**k)
    return [d("refuge_cloison","Cloison du refuge",cloison),d("refuge_barriere","Barrière du refuge",barriere),d("refuge_ardoise","Ardoise du refuge",ardoise,"mur",y=1.35)]
