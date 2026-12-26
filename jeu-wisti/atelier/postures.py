"""Postures et mouvements de Wisti, sans Blender : chaque fonction donne la position de tous les os (repère d'ossature.py)."""
import math,numpy as np
V=lambda *a: np.array(a,float)
def uni(v): return v/max(float(np.linalg.norm(v)),1e-12)
def _r(d,i,j): c,s=math.cos(math.radians(d)),math.sin(math.radians(d)); m=np.eye(3); m[i,i]=m[j,j]=c; m[i,j]=-s; m[j,i]=s; return m
def rx(d): return _r(-d,1,2)      # + = lève le nez
def ry(d): return _r(-d,0,2)
def rz(d): return _r(d,0,1)       # + = tourne la tête vers sa gauche
def fr(d,p): d=uni(d); y=uni(p-d*(p@d)); return np.stack([d,y,np.cross(d,y)],1)
RB={}      # nom : (parent, tête, queue)
def charge(B):
    RB.clear(); RB.update({k:(p,V(*h),V(*t)) for k,(p,h,t) in B.items()})
    for d in(DEBOUT,ASSIS,MARCHE,RENIFLE): d.update(colonne(d))
    pose_les_pattes()
DOS_=("dos1","dos2","dos3","dos4")
class Pose:
    def __init__(s): s.R={};s.H={}
    def head(s,b): p,h,_=RB[b]; return h.copy() if p is None else s.H[p]+s.R[p]@(h-RB[p][1])
    def put(s,b,R,H=None): s.H[b]=H if H is not None else s.head(b); s.R[b]=R; return s
    def aim(s,b,d,pole_rest,pole): s.put(b,fr(d,pole)@fr(RB[b][2]-RB[b][1],pole_rest).T)
    def ik2(s,a,b,T,pole):
        "deux os vers la cible T ; pole = direction du genou/coude"
        A=s.head(a); l1=np.linalg.norm(RB[a][2]-RB[a][1]); l2=np.linalg.norm(RB[b][2]-RB[b][1]); v=T-A; lv=float(np.linalg.norm(v)); L=min(lv,(l1+l2)*.997); s.tendu=max(getattr(s,"tendu",0),lv/(l1+l2)); d=uni(v)
        c=max(-1,min(1,(l1*l1+L*L-l2*l2)/(2*l1*L))); p=uni(pole-d*(pole@d)); K=A+d*l1*c+p*l1*math.sqrt(1-c*c)
# la charnière (axe du coude ou du genou) est commune aux deux os : jamais de demi-tour quand l'os passe dans l'axe du pôle
        d0=uni(RB[b][2]-RB[a][1]); r0=RB[a][2]-RB[a][1]; c0=uni(np.cross(d0,r0-d0*(r0@d0))); c1=uni(np.cross(d,p)); f=lambda x,h: np.stack([uni(x),h,np.cross(uni(x),h)],1)
        s.put(a,f(K-A,c1)@f(r0,c0).T); s.put(b,f(A+d*L-K,c1)@f(RB[b][2]-RB[b][1],c0).T)
MAIN,DOIGT=(0,-.08,-.38),(0,-.33,-.07); PIED,ORTEIL=(0,-.02,-.90),(0,-.44,-.11)
def autour(ax,a): x,y,z=ax; K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]); return np.eye(3)+math.sin(a)*K+(1-math.cos(a))*K@K
def torsion(Rf,Rm,axe):
    "de combien la main est tournée autour de l'avant-bras (radians), sans compter le pli du poignet"
    R=Rf.T@Rm; w=1+np.trace(R); q=V(R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]); a=2*math.atan2(float(q@uni(axe)),w); return (a+math.pi)%(2*math.pi)-math.pi
def make(P):
    """P: paramètres -> Pose"""
    o=Pose(); g=lambda k,d: P.get(k,d); o.affale=g("affale",0.); o.surledos="RT" in P; o.put("racine",np.eye(3))
    RT=g("RT",np.eye(3)); base=RB["bassin"][1]+V(*g("bp",(0,0,0))); R=RT@rz(g("by",0))@ry(g("br",0))@rx(g("b",0)); o.put("bassin",R,base)
    sp=g("sp",(0,)*4); sy=g("sy",(0,)*4); sr=g("sr",(0,)*4)
    for i,k in enumerate(DOS_): R=R@rz(sy[i])@ry(sr[i])@rx(sp[i]); o.put(k,R)
    Rd=R; n=g("cou",(0,0)); ny=g("couy",(0,0)); Rn=R
    for i,k in enumerate(("cou1","cou2")): Rn=Rn@rz(ny[i])@rx(n[i]); o.put(k,Rn)
    if "teteW" in P: a=P["teteW"]; o.put("tete",RT@rz(a[1])@rx(a[0])@ry(a[2]))
    else: a=g("tete",(0,0,0)); o.put("tete",Rn@rz(a[1])@rx(a[0])@ry(a[2]))
    Rq=o.R["bassin"]; q=g("q",(0,)*7); qy=g("qy",(0,)*7)
    if "qW" in P:   # directions monde de la queue
        for i in range(7): o.aim(f"queue{i+1}",V(*P["qW"][i]),V(0,.3,1),V(*g("qpole",(0,.05,1))))
    else:
        for i in range(7): Rq=Rq@rz(qy[i])@rx(-q[i]); o.put(f"queue{i+1}",Rq)
    for S,s in(("L",1),("R",-1)):
        e=g("oreille",(0,0)); o.put("oreille."+S,o.R["tete"]@rx(e[0])@rz(-s*e[1]))
        for k in("oeil.","paupH.","paupB."):
            if k+S in RB: o.put(k+S,o.R["tete"])
        om=g("omo"+S,(0,0)); o.put("omo."+S,Rd@ry(s*om[1])@rx(om[0]))      # l'omoplate glisse sur les côtes : + = l'épaule avance
        w=V(*g("av"+S,(s*.37,-2.08,.52))); o.ik2("epaule."+S,"avantbras."+S,w,RT@V(*g("coude"+S,(s*.10,1,-.15))))
        o.aim("main."+S,V(*g("main"+S,MAIN)),V(0,-1,0),V(*g("mpole"+S,(0,-1,.001)))); o.aim("doigts."+S,V(*g("doigt"+S,DOIGT)),V(0,0,1),V(*g("dpole"+S,(0,0,1))))
        if "vrille"+S in P:      # la main tournée : l'avant-bras en prend une part, le poignet ne fait que plier
            f,m="avantbras."+S,"main."+S; ax=uni(o.R[f]@(RB[f][2]-RB[f][1])); a=torsion(o.R[f],o.R[m],RB[f][2]-RB[f][1])*P["vrille"+S]; o.R[f]=autour(ax,a)@o.R[f]; o.pris={**getattr(o,"pris",{}),S:a}
        gp=V(*P["genouW"+S]) if "genouW"+S in P else RT@V(*g("genou"+S,(s*.12,-1,.1))); o.ik2("cuisse."+S,"jambe."+S,V(*g("jar"+S,(s*.33,2.00,1.08))),gp)
        pw=V(*g("pied"+S,(s*.30,1.98,.18))); o.aim("meta."+S,pw-o.head("meta."+S),V(0,1,0),V(*g("tpole"+S,(0,1,.001)))); o.aim("pied."+S,V(*g("orteil"+S,ORTEIL)),V(0,0,1),V(*g("opole"+S,(0,0,1))))
    return o
def lerp(a,b,t): return tuple(lerp(x,y,t) for x,y in zip(a,b)) if isinstance(a,(tuple,list)) else a+(b-a)*t
S3=lambda t:(lambda t:t*t*(3-2*t))(max(0,min(1,t)))
s2=lambda t,p=0: math.sin(2*math.pi*(t+p))
# ---------------- POSES ----------------
def colonne(d,cotes="LR"):
    "vue de face, la patte avant est d'un seul tenant : épaule, coude, poignet et doigts sur la même ligne"
    d=dict(d)
    for S in cotes:
        s=1 if S=="L" else -1; k=d.get("coude"+S,(0,1,-.15)); d["coude"+S]=(0,k[1],k[2])
        for _ in range(3):
            o=make(d); e,p,w=o.H["epaule."+S],o.H["doigts."+S],o.H["main."+S]; t=(p[0]-e[0])/(e[2]-p[2]); m=d.get("main"+S,MAIN); d["main"+S]=(-t*m[2],m[1],m[2]); d["av"+S]=(p[0]-t*(w[2]-p[2]),*d["av"+S][1:])
        q=d.get("doigt"+S,DOIGT); d["doigt"+S]=(0,q[1],q[2])
    return d
def appuie(d,cotes="LR",plus=6.):
    "patte posée : le poignet porte, il ne se casse jamais vers l'arrière. La main prolonge l'avant-bras ou s'aplatit devant lui ; la plante ne bouge pas"
    d=dict(d); a=lambda v: math.degrees(math.atan2(-v[1],-v[2]))
    for S in cotes:
        for _ in range(12):
            o=make(d); p,w=o.H["doigts."+S],o.H["main."+S]; m=d.get("main"+S,MAIN); l=math.hypot(m[1],m[2]); f=a(w-o.H["avantbras."+S]); h=min(max(a(m),f+plus),88)
            if h-a(m)<.05: break
            h=a(m)+.8*(h-a(m)); m=(m[0],-l*math.sin(math.radians(h)),-l*math.cos(math.radians(h))); d["main"+S]=m; d["av"+S]=tuple(p-uni(V(*m))*np.linalg.norm(p-w))
        q=d.get("doigt"+S,DOIGT); n=math.hypot(q[1],q[2]); h=max(a(q),min(a(d.get("main"+S,MAIN))+4,90)); d["doigt"+S]=(q[0],-n*math.sin(math.radians(h)),-n*math.cos(math.radians(h)))
    return d
def cheville(d,cotes="LR",jeu=12.):
    "la cheville d'un chat plie, elle ne tourne presque pas : le pied garde le sens du tibia, et se pose sur sa tranche quand la jambe est couchée"
    d=dict(d)
    for S in cotes:
        o=make(d); u=RB["pied."+S][1]-RB["meta."+S][1]; ax=uni(o.R["meta."+S]@u); trop=torsion(o.R["jambe."+S],o.R["meta."+S],u); trop-=max(-math.radians(jeu),min(math.radians(jeu),trop)); R=autour(ax,-trop); d["tpole"+S]=tuple(R@o.R["meta."+S]@V(0,1,0)); d["orteil"+S]=tuple(R@V(*d.get("orteil"+S,ORTEIL))); d["opole"+S]=tuple(R@V(*d.get("opole"+S,(0,0,1))))
    return d
DEBOUT=dict(b=0,sp=(0,)*4,cou=(4,4),teteW=(0,0,0),avL=(.36,-2.13,.52),avR=(-.36,-2.01,.52),jarL=(.33,1.94,1.08),jarR=(-.33,2.10,1.08),piedL=(.31,1.92,.18),piedR=(-.31,2.08,.18),q=(-26,-20,-10,2,12,18,20),qy=(0,)*7)
def assis():      # calculé sur un vrai chat assis reconstruit en volume : bassin posé, dos rond, genoux près des coudes
    d=dict(b=88.7,sp=(-16.8,-8.0,-31.2,-15.4),cou=(20,14),teteW=(0,0,0),bp=(0,-0.78,-2.51))
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*0.26,-1.34,.52); d["omo"+S]=(-15.0,0); d["coude"+S]=(s*.20,1,-.1)
        d["jar"+S]=(s*0.44,0.14,0.21); d["pied"+S]=(s*0.49,-0.76,.15); d["genou"+S]=(s*0.72,-1.,0.87); d["orteil"+S]=(s*.05,-.44,-.05); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((.10,.90,-.55),(.45,.86,-.16),(.88,.42,-.02),(1,-.20,0),(.80,-.70,0),(.35,-1,0),(-.05,-1,.03)); return d
ASSIS_VRAI=assis()      # la posture du chat reconstruit : c'est d'elle que part la chair (6b_chair.py)
def assis_droit():      # Wisti se tient bien droit : poitrail haut, pattes avant en colonnes, un petit écart entre les deux, l'une à peine devant l'autre
    d=dict(ASSIS_VRAI,b=86.5,sp=(-15.5,-8.,-26.,-11.),cou=(14,8),bp=(0,-.72,-2.51))
    for S,s in(("L",1),("R",-1)): d["av"+S]=(s*.37,-1.60-.05*s,.52); d["omo"+S]=(-11.,0); d["coude"+S]=(0,1,-.05); d["main"+S]=(0,-.08,-.38); d["doigt"+S]=(0,-.33,-.07); d["jar"+S]=(s*.52,.14,.21); d["pied"+S]=(s*.64,-.74,.15); d["genou"+S]=(s*.80,-1.,.87); d["orteil"+S]=(s*.12,-.42,-.05)      # les pieds arrière dépassent de chaque côté des pattes avant, un peu tournés vers l'extérieur
    return d
ASSIS=assis_droit()
def couche():      # calculé sur un vrai chat couché en sphinx reconstruit en volume
    d=dict(b=50.5,sp=(-36.7,-19.2,3.5,-0.9),cou=(6,14),teteW=(0,0,0),bp=(0,-0.35,-2.33))
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*0.46,-2.68,.18); d["omo"+S]=(-9.06,0); d["main"+S]=(-s*.02,-.38,-.03); d["mpole"+S]=(0,0,1); d["coude"+S]=(s*.22,1,-.9); d["doigt"+S]=(0,-.33,-.03)
        d["jar"+S]=(s*0.48,0.9,0.17); d["pied"+S]=(s*0.56,-0.0,.15); d["genou"+S]=(s*0.42,-1.,0.93); d["orteil"+S]=(s*.03,-.44,-.05); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((0.1, 0.8, -0.85), (0.4, 0.75, -0.62), (0.86, 0.45, -0.16), (1, -0.1, 0.0), (0.85, -0.55, 0), (0.45, -0.9, 0), (0.05, -1, 0.03)); return d
COUCHE_VRAI=couche()      # la posture du chat reconstruit : c'est d'elle que part la chair (6b_chair.py)
def couche_detendu():      # Wisti couché : dos bombé, poitrail plein posé au sol, coudes sous les épaules, la tête au-dessus des pattes
    d=dict(COUCHE_VRAI,b=56,sp=(-30,-22,-10,-2),cou=(30,28),bp=(0,-.55,-2.33))
    for S,s in(("L",1),("R",-1)): d["av"+S]=(s*.34,-2.82,.17); d["omo"+S]=(1.,0); d["coude"+S]=(s*.20,1,.2)
    return d
COUCHE=couche_detendu()
def f_debout(t): d=dict(DEBOUT); d["bp"]=(0.02*s2(t),0,-.01+.012*s2(t,.2)); d["q"]=tuple(x+4*s2(t,-i*.1) for i,x in enumerate(d["q"])); d["qy"]=tuple(3*s2(t,-i*.09) for i in range(7)); return d
def f_assis(t):
    d=dict(ASSIS); a=d["sp"]; d["sp"]=(a[0]+.5*s2(t),a[1],a[2],a[3]+.6*s2(t)); q=[list(x) for x in d["qW"]]; q[5][2]+=.10+.10*s2(t); q[6][2]+=.35+.35*s2(t,-.1); q[6][0]+=.3*s2(t,.2); d["qW"]=tuple(map(tuple,q)); return d
def f_couche(t): d=dict(COUCHE); a=d["sp"]; d["sp"]=(a[0]+.5*s2(t),a[1],a[2],a[3]+.5*s2(t)); return d
PAS=1.9      # longueur d'appui de chaque patte ; le corps avance de PAS/.64 par cycle (chat.gd)
def f_marche(t):      # amplitude et angles relevés sur la photo d'un vrai chat qui marche de profil
    d=dict(DEBOUT); duty=.64; st=PAS
    def foot(ph):      # (avancée de la patte : -1 devant, +1 derrière ; levée ; fin d'appui)
        u=(t+ph)%1.
        if u<duty: v=u/duty; return -1+2*v, 0., S3((v-.72)/.28)
        v=(u-duty)/(1-duty); return 1-2*S3(v), math.sin(math.pi*v)**.8, (1-S3(v/.35))
    d["bp"]=(.03*s2(t),-.02,-.09+.03*s2(2*t,.1)); d["b"]=-1; d["br"]=2*s2(t,.05); d["by"]=3*s2(t,.25); d["sy"]=(-2*s2(t,.25),-1.5*s2(t,.25),-1.*s2(t,.25),-1.*s2(t,.25)); d["sr"]=(-1*s2(t),-1.*s2(t),-1.*s2(t),-1.*s2(t))
    d["cou"]=(-14+1.5*s2(2*t),-4); d["teteW"]=(-5+1.2*s2(2*t,.3),0,0)
    for S,s,ph,pf in(("L",1,0,.25),("R",-1,.5,.75)):
        y,h,f=foot(-pf); d["omo"+S]=(-y*9,0); d["av"+S]=(s*.27,-2.10+y*st/2+.05*h,.52+.16*f+.42*h); d["main"+S]=(0,-.08+.10*f+.42*h,-.38+.02*f+.06*h); d["doigt"+S]=(0,-.33+.10*f+.20*h,-.07-.14*f-.22*h); d["mpole"+S]=(0,-1,-.6*h+.001)
        y2,h2,f2=foot(-ph); py=1.72+y2*st/2; d["pied"+S]=(s*.24,py,.18+.05*f2+.30*h2); d["jar"+S]=(s*.28,py+.36-.34*y2+.16*h2,1.00+.10*y2+.10*f2+.24*h2); d["orteil"+S]=(0,-.44+.10*f2+.10*h2,-.11-.10*f2-.22*h2)
    d["q"]=(-10,-4,2,2,2,-6,-10); d["qy"]=tuple(4*s2(t,.3-i*.08) for i in range(7)); return d
def mix(A,B,t):
    C=dict(A)
    for k in set(A)|set(B): C[k]=lerp(A[k],B[k],t) if k in A and k in B else A.get(k,B.get(k))
    return C
def f_etire(t):      # relevé sur de vrais chats : pattes avant presque droites, de l'épaule au bout des doigts, coudes décollés du sol
    k=S3(t/.32)*(1-S3((t-.70)/.30)); d=mix(DEBOUT,dict(bp=(0,.38,-.10),b=-15,sp=(-8,-5,-1,3),cou=(20,16),teteW=(6,0,0),avL=(.36,-4.20,.52),avR=(-.36,-4.12,.52),jarL=(.35,2.06,1.02),jarR=(-.35,2.12,1.02),piedL=(.35,1.92,.18),piedR=(-.35,2.04,.18),q=(34,18,8,0,-8,-12,-14),qy=(0,)*7),k)
    for S,s in(("L",1),("R",-1)): d["omo"+S]=(18*k,0); d["coude"+S]=(s*.12,1,-.15-.2*k); d["mpole"+S]=(0,-1+.5*k,.001+.9*k)
    d["oreille"]=(-18*k,12*k); return appuie(d,plus=5*k) if RB else d
def _patte_au_visage(d,tete,cou,point,ecart,n,dm,casse,coude,avance=0.,roule=0.):
    """la patte avant droite touche le visage : point (repère de la tête au repos), ecart vers l'extérieur, n : côté du dessus de la patte,
    dm : direction de la main, casse : pli des doigts, roule : la main tourne sur elle-même vers le côté du pouce"""
    d=dict(d,teteW=tete,cou=cou); o=make(d); R=o.R["tete"]; C=o.H["tete"]+R@(V(*point)-RB["tete"][1])+R@V(*ecart); n=uni(V(*n)); dm=uni(V(*dm)); n=autour(dm,math.radians(roule))@n; n=uni(n-dm*(n@dm)); a=math.radians(casse)
    d["avR"]=tuple(C-n*.15-dm*.30); d["mainR"]=tuple(dm); d["mpoleR"]=tuple(n); d["doigtR"]=tuple(dm*math.cos(a)-n*math.sin(a)); d["dpoleR"]=tuple(n*math.cos(a)+dm*math.sin(a)); d["coudeR"]=coude; d["omoR"]=(8.+avance,0); d["vrilleR"]=.55; return d
def assise_toilette():      # tout le poids passe sur la patte gauche, ramenée sous lui
    d=dict(ASSIS); d.update(avL=(.20,-1.66,.52),coudeL=(.05,1,-.05),br=1.5,bp=(.05,-.70,-2.51)); a=ASSIS["sp"]; d["sp"]=(a[0],a[1],a[2]-3,a[3]-5); return appuie(colonne(d,"L"),"L",2)
# la toilette : il lèche le dessus de sa patte, repliée devant sa bouche ; puis il la passe derrière l'oreille et la ramène sur l'œil et la joue
# le poignet ne fait que plier : la patte pend en crochet, le pouce contre le visage ; plus de torsion que ce qu'un chat peut faire (80° en tout)
def leche(): return _patte_au_visage(assise_toilette(),(-27,-9,-7),(4,-4),(0,-4.20,3.50),(-.02,-.06,-.03),(0,-.4,.9),(.20,-.85,-.35),35,(-.35,.45,-1))
def frotte1(): return _patte_au_visage(assise_toilette(),(-36,-10,-30),(0,-8),(-.52,-3.02,4.30),(.04,.06,.02),(-.45,.45,.75),(.80,-.35,.10),30,(-.6,-.5,-1),roule=-55)
def frotte2(): return _patte_au_visage(assise_toilette(),(-38,-8,-26),(-4,-10),(-.44,-3.62,4.16),(.10,-.06,.08),(-.45,-.35,.80),(.65,-.60,-.35),30,(-.5,-.6,-1),roule=-55)
def frotte3(): return _patte_au_visage(assise_toilette(),(-31,-6,-16),(0,-7),(-.26,-4.02,3.62),(.06,-.08,.14),(-.45,-.85,.25),(.55,-.35,-.75),30,(-.35,-.5,-1),roule=-65)
def frotte(): return mix(frotte1(),frotte2(),.45)      # la chair de la patte levée
def f_toilette(t):
    k=S3(t/.14)*(1-S3((t-.86)/.14)); return mix(ASSIS,leche(),k)
def f_patte(t):      # deux coups de patte rapides
    k=S3(t/.18)*(1-S3((t-.80)/.20)); w=k*math.sin(2*math.pi*2*max(0,min(1,(t-.18)/.62))); d=dict(ASSIS)
    d["avL"]=lerp(ASSIS["avL"],(.28-.36*w,-2.95-.10*abs(w),2.45-.32*w),k); d["mainL"]=lerp(MAIN,(-.18*w-.02,-.36,.08-.20*w),k); d["doigtL"]=lerp(DOIGT,(-.1*w,-.30,-.13),k); d["mpoleL"]=(0,-1+1.0*k,.001+1*k); d["coudeL"]=lerp((.20,1,-.1),(.14,.25,-1),k); d["omoL"]=lerp(ASSIS["omoL"],(14,0),k); d["vrilleL"]=.55*k
    a=ASSIS["sp"]; d["b"]=ASSIS["b"]-3*k; d["sp"]=(*a[:3],a[3]-3*k); a=ASSIS["cou"]; d["cou"]=(a[0]-3*k,a[1]-2*k); d["teteW"]=(-2+3*k,-4*w,3*w); d["oreille"]=(8*k,-6*k); return d
def f_ventre(t):      # sur le dos, pattes en l'air (photo du tapis)
    d=dict(RT=ry(172),b=0,sp=(2,-2,-4,-6),cou=(-20,-22),tete=(-34,8,10+3*s2(t)),bp=(0,0,-2.65))
    for S,s in(("L",1),("R",-1)):
        m=.12*s2(t,.25*(s+1)); x=-s
        d["omo"+S]=(4,-4); d["vrille"+S]=.55; d["av"+S]=(x*(.50+.1*m),-2.66+m,2.15+.06*s2(t,.1*s)); d["coude"+S]=(s*.35,1,-.1); d["main"+S]=(x*.02,-.34,.12+.08*s2(t,.2*s)); d["mpole"+S]=(0,-.3,-1.0); d["doigt"+S]=(0,-.30,.02+.08*s2(t,.3*s)); d["dpole"+S]=(0,-.1,-1)
        d["jar"+S]=(x*.66,1.30+m*.6,2.10); d["genouW"+S]=(x*.55,-.70,.75); d["pied"+S]=(x*.68,.52+m,2.46); d["tpole"+S]=(0,.35,1); d["orteil"+S]=(x*.03,-.42,.09); d["opole"+S]=(0,-.1,-1)
    d["qW"]=((.1,.95,-.40),(.25,.95,-.20),(.5,.85,-.05),(.75,.6,0),(.9,.3,.02+.05*s2(t)),(.9,.1,.05+.15*s2(t)),(.8,-.1,.1+.25*s2(t,-.1))); d["qpole"]=(0,-.05,-1); return d
def flanc(a=88.):      # couché sur son côté gauche, à mi-chemin entre le ventre et le dos : les pattes se détendent devant lui, celles du dessous sur le tapis
    d=dict(b=14,sp=(-9,-8,-7,-5),cou=(4,6),tete=(-14,0,-12),bp=(0,-.25,-2.33),RT=ry(a)); d["qW"]=((-.25,.95,-.10),(-.5,.85,-.10),(-.7,.7,-.02),(-.8,.55,0),(-.75,.65,0),(-.6,.8,0),(-.4,.9,.02)); d["qpole"]=(1,0,.1)
    T=d["RT"]; c=RB["bassin"][1]+V(*d["bp"]); w=lambda p: tuple(c+T@(V(*p)-RB["bassin"][1])); u=lambda v: tuple(T@V(*v))
    for S,s in(("L",1),("R",-1)):      # dans le repère du corps : L dessous, R dessus ; les deux pattes retombent vers le sol
        g=S=="L"; d["omo"+S]=(2,0); d["coude"+S]=(s*.12,1,-.2); d["av"+S]=w((.52,-2.75,1.55) if g else (-.02,-2.35,1.30)); d["main"+S]=u((0,-.30,-.22)); d["mpole"+S]=u((0,-.6,.8)); d["doigt"+S]=u((0,-.20,-.26)); d["dpole"+S]=u((0,-.7,.6)); d["vrille"+S]=.55
        p=V(.52,.55,1.35) if g else V(-.05,.95,1.15); j=p+.9*uni(V(0,.72,.62)); d["pied"+S]=w(p); d["jar"+S]=w(j); d["genouW"+S]=u((s*.14,-1,.35)); d["tpole"+S]=u((0,.7,-.7)); d["orteil"+S]=u((0,-.35,-.28)); d["opole"+S]=u((0,-.6,.8))
    return d
ANIMS=dict(debout=(f_debout,4,True,4),assis=(f_assis,4,True,4),couche=(f_couche,4,True,4),marche=(f_marche,1.0,True,1),etire=(f_etire,3.4,False,3),toilette=(f_toilette,5,False,2),patte=(f_patte,1.5,False,1),ventre=(f_ventre,3.2,True,3))
# ---------------- POSES CALCULÉES EN DIRECT DANS LE JEU (8_poses.py) ----------------
MARCHE=dict(DEBOUT,bp=(0,-.02,-.09),b=-1,cou=(-14,-4),teteW=(-5,0,0),avL=(.27,-2.10,.52),avR=(-.27,-2.10,.52),piedL=(.24,1.80,.18),piedR=(-.24,1.80,.18),jarL=(.28,2.08,1.02),jarR=(-.28,2.08,1.02),q=(-10,-4,2,2,2,-6,-10))
def cote(d,**k):      # mêmes valeurs à gauche et à droite : la première coordonnée change de signe
    for n,v in k.items():
        for S,s in(("L",1),("R",-1)): d[n+S]=(s*v[0],*v[1:]) if isinstance(v,tuple) and len(v)==3 else v
    return d
# ramassé : avant un saut, à la réception, à l'affût. Les omoplates dépassent du dos, la tête reste dans sa ligne.
TAPI=cote(dict(DEBOUT,bp=(0,.02,-1.28),b=1,sp=(1,0,-2,-3),cou=(-27,-19),teteW=(0,0,0),q=(-34,-14,14,16,8,2,0)),av=(.34,-2.10,.50),coude=(.60,1,.30),omo=(-4,4),jar=(.42,1.94,.81),pied=(.36,1.30,.18),genou=(.34,-1,.35),orteil=(.03,-.44,-.11))
# en l'air : pattes arrière tendues derrière, pattes avant repliées (allure.gd les fait passer devant)
VOL=cote(dict(DEBOUT,bp=(0,0,-.90),b=0,sp=(2,2,1,0),cou=(-14,-6),teteW=(0,0,0),q=(-16,-8,-2,0,2,4,4)),av=(.26,-2.70,.78),main=(0,.20,-.33),mpole=(0,-1,-.6),doigt=(0,-.12,-.31),coude=(.10,1,-.3),omo=(4,0),jar=(.32,2.72,.70),pied=(.32,3.35,.12),orteil=(0,-.05,-.45),opole=(0,-1,.1),genou=(.12,-1,.1))
# le pain : couché, pattes avant pliées sous la poitrine
PAIN=cote(dict(COUCHE,b=57,sp=(-33,-27,-6,4),cou=(26,20),bp=(0,-.55,-2.35)),av=(.27,-2.42,.44),main=(-.06,.28,-.24),mpole=(0,-.65,-.75),doigt=(-.03,.33,.0),dpole=(0,0,-1),coude=(.16,1,.1),omo=(-18,0),vrille=.55)
# pour replier ses pattes sous lui, il les soulève l'une après l'autre, la main qui pend, et se repose dessus
REPLIE=cote(dict(COUCHE,b=60,cou=(28,24),bp=(0,-.52,-2.28)),av=(.30,-2.72,.86),main=(-.02,-.02,-.38),mpole=(0,-1,0),doigt=(0,.12,-.31),dpole=(0,-1,-.35),coude=(.16,1,.1),omo=(-14,0),vrille=.55)
# en boule : un disque plein (relevé sur de vrais chats vus de dessus). Le dos fait le tour, la cuisse remplit le milieu, la tête se pose
# contre elle, les pattes se rangent sous le menton, la queue longe la hanche et les pieds jusqu'au nez
def rond():
    d=dict(COUCHE); d.update(b=10,by=-76,br=-46,sp=(-14,-12,-10,-8),sy=(33,35,36,34),sr=(6,6,6,5),cou=(-43,-26),couy=(24,28),teteW=(-18,146,20),bp=(-.35,.05,-2.36))
    c=lambda x,y,z: (x,y,z)
    d.update(avL=c(.64,-.56,.21),avR=c(.30,-.84,.15),mainL=(.20,.32,-.05),mainR=(.33,.20,-.02),doigtL=(.08,.33,-.03),doigtR=(.24,.23,-.02),mpoleL=(0,0,1),mpoleR=(0,0,1),coudeL=(-.8,.5,.1),coudeR=(-.5,.5,-.9),omoL=(-6,0),omoR=(-2,0))
    d.update(jarL=c(.98,1.20,.32),jarR=c(.72,1.34,.17),piedL=c(1.16,.36,.21),piedR=c(.96,.46,.15),genouL=(-.2,-1,.5),genouR=(-.2,-1,-.1),orteilL=(-.05,-.44,-.05),orteilR=(.0,-.44,-.05),tpoleL=(-.3,.05,-1),tpoleR=(-.3,.05,-1))
    d["qW"]=((.62,.40,-.70),(.90,.06,-.62),(.86,-.46,-.30),(.42,-.91,-.06),(.04,-1,-.02),(-.26,-.97,0),(-.66,-.75,.03)); return d
# le nez au sol : l'avant du corps descend, le cou reste dans la ligne du dos, la tête à peine plus basse
RENIFLE=cote(dict(MARCHE,bp=(0,-.02,-.30),b=-6,sp=(-3,-4,-4,-2),cou=(-40,-26),teteW=(-48,0,0),q=(-6,0,4,4,2,-4,-8)),av=(.27,-2.02,.52),omo=(3,0))
# il mange, il boit : ramassé devant le bol, les pattes avant d'aplomb sous les épaules, les pieds juste derrière, le dos rond, le cou allongé dans sa ligne (relevé sur de vrais chats)
MANGE=cote(dict(DEBOUT,bp=(0,.02,-1.20),b=12,sp=(-11,-12,-7,1),cou=(-24,-22),teteW=(-40,0,0),q=(-14,-10,8,16,14,6,0)),av=(.31,-1.82,.52),coude=(.40,1,.25),omo=(0,3),jar=(.42,1.36,.34),pied=(.40,.49,.14),genou=(.36,-1,.40),orteil=(.03,-.44,-.05))
# campé : arrêté, l'arrière-train ramené sous lui, le dos rond, la tête un peu basse, la queue en point d'interrogation (relevé sur sa vidéo)
CAMPE=cote(dict(DEBOUT,bp=(0,.05,.02),b=18,sp=(-4,-13,-20,4),cou=(-6,30),teteW=(0,0,0),q=(101,10,4,6,14,28,34)),omo=(4,0)); CAMPE.update(avL=(.34,-1.90,.52),avR=(-.34,-1.72,.52),piedL=(.34,1.00,.18),piedR=(-.34,1.16,.18),jarL=(.36,1.20,1.00),jarR=(-.36,1.36,1.00))
# il lèche sa cuisse : assis, le dos rond, une patte arrière tendue devant lui, les orteils en l'air (relevé sur sa vidéo)
def soin():
    d=dict(ASSIS,b=83,br=-7,by=4,sp=(-17,-14,-33,-28),sy=(3,4,5,5),cou=(-23,-25),couy=(11,12),teteW=(-84,28,13),bp=(-.05,-.62,-2.50),avR=(-.44,-1.40,.52),avL=(.26,-1.72,.52),coudeR=(-.1,1,-.05),coudeL=(.05,1,-.05),omoL=(-6,0),omoR=(-10,0))
    d.update(jarL=(.72,-1.72,.44),piedL=(.84,-2.58,.52),genouL=(.45,-.3,1),orteilL=(.06,-.26,.33),tpoleL=(0,.05,-1),opoleL=(0,.8,.6),qW=((.05,.92,-.45),(0,1,-.10),(-.05,1,-.02),(-.08,1,0),(-.10,1,0),(-.10,1,.05),(-.06,1,.16))); return d
# griffes dans le tapis : l'avant baissé, l'arrière haut, il tire une patte après l'autre
GRATTE=mix(f_etire(.5),TAPI,.10); GRATTE=cote(GRATTE,av=(.36,-3.75,.52),main=MAIN,doigt=DOIGT); GRATTE.update(b=-13,cou=(6,10),teteW=(4,0,0))
AUTRES=dict(tapi=(TAPI,dict(tapi=1)),vol=(VOL,{},(0,0,0,0)),pain=(PAIN,dict(couche=1),(0,0,1,1)),replie=(REPLIE,dict(couche=1),(0,0,1,1)),rond=(rond(),dict(couche=.15),(0,0,0,0)),renifle=(RENIFLE,),mange=(MANGE,dict(tapi=.9)),gratte=(GRATTE,dict(etire=.7)),campe=(CAMPE,dict(campe=1)),soin=(soin(),dict(soin=1),(1,1,0,1)))
def pose_les_pattes():      # au sol, le poignet porte dans le bon sens dans toutes les postures debout, assises ou ramassées
    for d,c in((TAPI,"LR"),(RENIFLE,"LR"),(MANGE,"LR"),(CAMPE,"LR"),(GRATTE,"LR"),(AUTRES["soin"][0],"LR")): d.update(appuie(d,c))
    ASSIS.update(appuie(ASSIS,plus=2))
    AUTRES["rond"][0].update(cheville(AUTRES["rond"][0]))
# ---------------- le jeu, et quand on le porte ----------------
def _membres(P,bras,jarret,pied,bassin):
    "place les pattes d'après le corps : bras = de l'épaule aux doigts, jarret = de la hanche au jarret, pied = du jarret aux orteils"
    P["bp"]=tuple(V(*bassin)-RB["bassin"][1]); o=make(P)
    for S,s in(("L",1),("R",-1)):
        m=lambda a: V(s*a[0],a[1],a[2])
        P["av"+S]=tuple(o.H["epaule."+S]+m(bras[S] if isinstance(bras,dict) else bras)); P["jar"+S]=tuple(o.H["cuisse."+S]+m(jarret)); P["pied"+S]=tuple(V(*P["jar"+S])+m(pied))
    return P
def _cou(P,c1,c2):      # pentes voulues des deux vertèbres du cou, dans la pièce
    s=P["b"]+sum(P["sp"]); P["cou"]=(c1-19.8-s,c2-43.7-(c1-19.8)); return P
def dresse():      # debout sur ses pattes arrière, talons au sol, les pattes avant tendues vers le jouet
    P=_membres(_cou(dict(b=60,sp=(5,7,3,-5),teteW=(16,0,0)),78,82),(-.02,-1.62,.10),(.06,0,0),(0,0,0),(0,1.02,1.86))
    cote(P,omo=(16,0),coude=(.25,.7,-1),main=(-.05,-.36,.14),mpole=(0,.36,.9),doigt=(-.03,-.33,-.05),dpole=(0,-.1,1),jar=(.40,1.12,.36),pied=(.44,.30,.14),genou=(.45,-1,.55),orteil=(.04,-.44,-.05),tpole=(0,.05,-1))
    P["qW"]=((0,.85,-.55),(.08,.92,-.40),(.20,.97,-.14),(.36,.93,0),(.52,.85,.02),(.70,.70,.05),(.85,.45,.12)); return P
def pendu():      # tenu sous les bras : tout le corps s'allonge, les pattes arrière pendent
    P=_membres(_cou(dict(b=84,sp=(2,1,-3,-8),teteW=(3,0,0)),72,88),(.30,-1.35,-.55),(.10,-.55,-2.30),(.02,-.42,-.80),(0,0,3.2))
    cote(P,omo=(14,8),coude=(.5,.8,-.6),main=(.02,-.24,-.31),mpole=(0,-.31,.24),doigt=(0,-.14,-.32),dpole=(0,-.9,.4),genou=(.25,-1,.3),orteil=(0,-.28,-.38),opole=(0,-.8,.6),tpole=(0,.9,-.4))
    P["qW"]=((0,.45,-.90),(.02,.22,-.97),(.05,0,-1),(.08,-.22,-.97),(.10,-.50,-.86),(.10,-.78,-.62),(.08,-.97,-.20)); return P
def blotti():      # bien tenu, une main sous les fesses : il se ramasse et se laisse porter
    P=_membres(_cou(dict(b=74,sp=(-8,-10,-16,-8),teteW=(4,0,0)),66,86),dict(L=(.02,-.95,-.72),R=(.04,-.86,-.84)),(.14,-.62,-.92),(.04,-.84,-.22),(0,0,2.6))
    cote(P,omo=(2,4),coude=(.3,1,-.4),main=(-.03,-.22,-.32),mpole=(0,-.32,.22),doigt=(0,-.10,-.33),dpole=(0,-.95,.3),genou=(.35,-1,.8),orteil=(0,-.36,-.28),opole=(0,-.6,.8),tpole=(0,.3,-1))
    P["qW"]=((0,.30,-.95),(.02,-.05,-1),(.05,-.40,-.90),(.08,-.75,-.65),(.12,-.95,-.25),(.16,-.95,.15),(.2,-.85,.45)); return P
def joue():      # penché sur la balle : l'avant bas, les pattes écartées, prêt à taper
    P=cote(dict(DEBOUT,bp=(0,.05,-.62),b=-4,sp=(-1,0,-1,-3),teteW=(-26,0,0),q=(-6,4,14,16,10,-6,-16)),av=(.40,-2.30,.52),coude=(.35,1,.1),omo=(0,3),jar=(.40,1.98,.86),pied=(.36,1.66,.18),genou=(.28,-1,.25),orteil=(.02,-.44,-.11))
    return appuie(_cou(P,-2,8))
# ---------------- ses trois façons à lui de se coucher (relevées sur ses photos) ----------------
def _dos(d,L):      # le dos, du bassin au garrot, comme on le voit dans la pièce : (tourne à gauche, monte, roule) de chaque vertèbre
    av=np.eye(3); S=[]
    for t,m,r in L: R=rz(t)@rx(m)@ry(r); M=av.T@R; av=R; S.append((math.degrees(math.atan2(M[1,0],M[0,0])),math.degrees(math.asin(max(-1,min(1,-M[2,0])))),math.degrees(math.atan2(-M[2,1],M[2,2]))))
    d["by"],d["br"],d["b"]=S[0]; d["sy"],d["sr"],d["sp"]=zip(*S[1:]); return d
def _nuque(d,c1,c2):      # comme _cou, quand le dos a tourné
    s=math.degrees(math.asin(max(-1,min(1,-make(d).R["dos4"][2,1])))); d["cou"]=(c1-19.8-s,c2-43.7-(c1-19.8)); return d
def _bras(d,L,R):      # de chaque épaule au poignet ; le quatrième nombre, s'il y en a un : le poignet est à cette hauteur du sol
    o=make(d)
    for S,k in(("L",L),("R",R)): e=o.H["epaule."+S]; d["av"+S]=(e[0]+k[0],e[1]+k[1],k[3] if len(k)>3 else e[2]+k[2])
    return d
def allonge():      # les deux pattes avant allongées droit devant lui, presque collées, la tête haute ; il s'est laissé tomber sur une hanche, les pattes arrière sortent du même côté
    d=_nuque(_dos(dict(COUCHE,teteW=(0,0,0),bp=(.12,.62,-2.15)),((10,24,-45),(7,15,-36),(3,6,-24),(0,-1,-11),(-1,-6,0))),32,66)
    cote(d,main=(-.05,-.38,-.03),mpole=(0,0,1),doigt=(-.02,-.33,-.03),coude=(.45,.2,-1),omo=(2,0)); _bras(d,(-.24,-2.20,0,.20),(.22,-2.14,0,.20))
    d.update(jarL=(1.40,1.32,.48),jarR=(1.05,1.80,.17),piedL=(2.04,.62,.26),piedR=(1.80,1.28,.15),genouL=(.9,-1,-.35),genouR=(.3,-1,.1),orteilL=(.25,-.36,-.08),orteilR=(.36,-.25,-.05),tpoleL=(-.3,.05,-1),tpoleR=(-.3,.05,-1))
    d["qW"]=((.10,.76,-.66),(.25,.82,-.52),(.45,.84,-.28),(.70,.70,-.05),(.90,.40,0),(1,0,.02),(.90,-.40,.04)); return d
def etale():      # à plat ventre, le nez dans le tapis, une patte avant de chaque côté de la tête, les deux pattes arrière jetées du même côté
    d=_nuque(_dos(dict(COUCHE,teteW=(-34,0,0),bp=(-.55,.85,-2.21)),((-22,17.6,54),(-17,10,42),(-11,4.5,27),(-6,-3,12),(-3,-9,0))),-6,3)
    cote(d,main=(-.02,-.38,-.03),mpole=(0,0,1),doigt=(0,-.33,-.03),coude=(1,.45,.12),omo=(-4,0)); _bras(d,(.50,-2.02,0,.20),(-.46,-2.12,0,.20))
    d.update(jarR=(-2.18,2.08,.54),jarL=(-1.80,2.70,.17),piedR=(-2.88,1.56,.24),piedL=(-2.62,2.30,.15),genouR=(-.9,-1,-.25),genouL=(-.3,-1,0),orteilR=(-.42,-.12,-.08),orteilL=(-.43,-.08,-.05),tpoleR=(.3,.05,-1),tpoleL=(.3,.05,-1))
    d["qW"]=((-.30,.76,-.62),(-.60,.62,-.52),(-.85,.42,-.30),(-.97,.22,-.06),(-1,.05,0),(-1,-.05,0),(-.95,-.25,.02)); return d
def pacha():      # affalé sur le côté droit, le dos calé contre un coussin, le ventre à l'air, un avant-bras posé, l'autre patte qui pend, les pattes arrière étendues devant lui
    d=_dos(dict(COUCHE,teteW=(-4,66,-6),bp=(-.35,.75,-2.40)),((0,-2,-86),(5,-1,-86),(11,7,-83),(17,20,-78),(22,34,-70)))
    d.update(cou=(-4,-8),couy=(24,28),omoL=(4,0),omoR=(-10,0),mainL=(.20,.10,-.32),mpoleL=(1,0,.5),doigtL=(.10,.06,-.32),dpoleL=(1,0,.2),coudeL=(-.3,.8,-.1),mainR=(.37,.02,-.03),mpoleR=(0,0,1),doigtR=(.33,.02,-.03),dpoleR=(0,0,1),coudeR=(-1,.35,-.7))
    _bras(d,(1.22,.52,-.86),(.72,.12,0,.18))
    d.update(jarR=(1.92,1.50,.34),piedR=(2.62,1.02,.28),genouR=(.6,-1,.2),orteilR=(.38,-.22,.05),tpoleR=(0,.1,-1),opoleR=(-.2,.2,1),jarL=(2.00,2.45,.55),piedL=(2.80,2.25,.24),genouL=(1,-.8,.7),orteilL=(.44,-.06,-.06),tpoleL=(-.3,.05,-1))
    d["qW"]=((-.05,.88,-.55),(.20,.90,-.40),(.45,.86,-.22),(.70,.70,-.05),(.85,.50,0),(.95,.28,0),(.98,.05,.04)); return d
def bascule():      # à mi-chemin, avant de se laisser aller contre le coussin : sur une hanche, le corps passe par-dessus son coude droit
    d=_dos(dict(COUCHE,teteW=(-2,30,-4),bp=(-.10,.20,-2.24)),((0,16,-46),(2,8,-45),(5,7,-43),(8,10,-41),(10,14,-38)))
    d.update(cou=(8,10),couy=(10,12),omoL=(-6,0),omoR=(-10,0),mainL=(.05,-.12,-.35),mpoleL=(.3,-1,.3),doigtL=(.03,-.05,-.33),dpoleL=(.2,-1,.2),coudeL=(.2,1,-.1),mainR=(.20,-.31,-.05),mpoleR=(0,0,1),doigtR=(.15,-.30,-.03),dpoleR=(0,0,1),coudeR=(.3,.4,-.9))
    _bras(d,(.45,-.25,-.95),(.45,-.42,0,.20))
    d.update(jarL=(1.35,1.65,.62),piedL=(1.95,1.10,.36),genouL=(.8,-1,.8),orteilL=(.22,-.36,-.06),tpoleL=(-.2,.05,-1),jarR=(.80,1.15,.24),piedR=(1.15,.35,.20),genouR=(.4,-1,.4),orteilR=(.12,-.40,.05),tpoleR=(0,.1,-1),opoleR=(-.2,.2,1))
    d["qW"]=((.02,.85,-.70),(.30,.84,-.45),(.66,.70,-.18),(.86,.35,-.02),(.88,-.10,0),(.72,-.38,0),(.5,-.5,.03)); return d
def autres(): return dict(AUTRES,flanc=(flanc(),dict(couche=.35,ventre=.35),(0,0,0,0)),dresse=(dresse(),dict(assis=.12),(0,0,1,1)),pendu=(pendu(),{},(0,0,0,0)),blotti=(blotti(),dict(assis=.6),(0,0,0,0)),joue=(joue(),dict(tapi=.45)),frotte1=(frotte1(),dict(frotte=1),(1,0,1,1)),frotte2=(frotte2(),dict(frotte=1),(1,0,1,1)),frotte3=(frotte3(),dict(frotte=.45,toilette=.55),(1,0,1,1)),allonge=(cheville(allonge()),dict(allonge=1),(1,1,0,0)),etale=(cheville(etale()),dict(etale=1),(1,1,0,0)),bascule=(cheville(bascule()),dict(couche=.6,ventre=.3),(0,0,0,0)),pacha=(cheville(pacha()),dict(pacha=1),(0,0,0,0)))      # nom : (posture, chair, pattes au sol)
