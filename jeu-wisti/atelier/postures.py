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
def charge(B): RB.clear(); RB.update({k:(p,V(*h),V(*t)) for k,(p,h,t) in B.items()})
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
YC=-.16      # le corps a été rapproché de la tête d'autant (corps.py)
MAIN,DOIGT=(0,-.08,-.36),(0,-.32,-.06); PIED,ORTEIL=(0,-.06,-.84),(0,-.46,-.10)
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
        w=V(*g("av"+S,(s*.34,-1.66+YC,.50))); o.ik2("epaule."+S,"avantbras."+S,w,RT@V(*g("coude"+S,(s*.10,1,-.15))))
        o.aim("main."+S,V(*g("main"+S,MAIN)),V(0,-1,0),V(*g("mpole"+S,(0,-1,.001)))); o.aim("doigts."+S,V(*g("doigt"+S,DOIGT)),V(0,0,1),V(*g("dpole"+S,(0,0,1))))
        gp=V(*P["genouW"+S]) if "genouW"+S in P else RT@V(*g("genou"+S,(s*.12,-1,.1))); o.ik2("cuisse."+S,"jambe."+S,V(*g("jar"+S,(s*.34,1.66+YC,1.02))),gp)
        pw=V(*g("pied"+S,(s*.34,1.60+YC,.18))); o.aim("meta."+S,pw-o.head("meta."+S),V(0,1,0),V(*g("tpole"+S,(0,1,.001)))); o.aim("pied."+S,V(*g("orteil"+S,ORTEIL)),V(0,0,1),V(*g("opole"+S,(0,0,1))))
    return o
def lerp(a,b,t): return tuple(lerp(x,y,t) for x,y in zip(a,b)) if isinstance(a,(tuple,list)) else a+(b-a)*t
S3=lambda t:(lambda t:t*t*(3-2*t))(max(0,min(1,t)))
s2=lambda t,p=0: math.sin(2*math.pi*(t+p))
# ---------------- POSES ----------------
DEBOUT=dict(b=0,sp=(0,)*4,cou=(4,4),teteW=(0,0,0),avL=(.33,-1.70+YC,.50),avR=(-.33,-1.60+YC,.50),jarL=(.33,1.62+YC,1.02),jarR=(-.33,1.76+YC,1.02),piedL=(.33,1.56+YC,.18),piedR=(-.33,1.70+YC,.18),q=(14,8,2,-8,-14,-18,-18),qy=(0,)*7)
def assis():
    d=dict(b=80,sp=(-20,-13,-8,-5),cou=(5,1),teteW=(-2,0,0),bp=(0,.36,-2.40))      # calé sur sa photo de profil, assis devant la fenêtre
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*.27,-1.30,.50); d["omo"+S]=(-6,0); d["coude"+S]=(s*.20,1,-.1)
        d["jar"+S]=(s*.60,.94,.22); d["pied"+S]=(s*.66,.10,.15); d["genou"+S]=(s*.42,-1.,.9); d["orteil"+S]=(s*.03,-.46,-.05); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((.10,.95,-.30),(.40,.88,-.14),(.85,.40,-.02),(1,-.25,0),(.75,-.75,0),(.30,-1,0),(-.10,-1,.04)); return d
ASSIS=assis()
def couche():
    d=dict(b=4,sp=(2,-2,-2,0),cou=(2,-2),teteW=(-2,0,0),bp=(0,-.10,-1.98),affale=.95)
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*.42,-2.86,.17); d["omo"+S]=(2,0); d["main"+S]=(-s*.02,-.36,-.03); d["mpole"+S]=(0,0,1); d["coude"+S]=(s*.22,1,-.9); d["doigt"+S]=(0,-.32,-.03)
        d["jar"+S]=(s*.52,.93,.22); d["pied"+S]=(s*.60,.09,.15); d["genou"+S]=(s*.22,-1.,.75); d["orteil"+S]=(s*.03,-.46,-.05); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((.10,.95,-.62),(.40,.88,-.50),(.80,.55,-.22),(1,.05,0),(.90,-.45,0),(.5,-.85,0),(.1,-1,.03)); return d
COUCHE=couche()
def f_debout(t): d=dict(DEBOUT); d["bp"]=(0.02*s2(t),0,-.01+.012*s2(t,.2)); d["q"]=tuple(x+4*s2(t,-i*.1) for i,x in enumerate(d["q"])); d["qy"]=tuple(3*s2(t,-i*.09) for i in range(7)); return d
def f_assis(t):
    d=dict(ASSIS); a=d["sp"]; d["sp"]=(a[0]+.5*s2(t),a[1],a[2],a[3]+.6*s2(t)); q=[list(x) for x in d["qW"]]; q[5][2]+=.10+.10*s2(t); q[6][2]+=.35+.35*s2(t,-.1); q[6][0]+=.3*s2(t,.2); d["qW"]=tuple(map(tuple,q)); return d
def f_couche(t): d=dict(COUCHE); a=d["sp"]; d["sp"]=(a[0]+.5*s2(t),a[1],a[2],a[3]+.5*s2(t)); return d
def f_marche(t):
    d=dict(DEBOUT); duty=.64; st=1.25
    def foot(ph):
        u=(t+ph)%1.
        if u<duty: return (.5-u/duty)*-st, 0.
        v=(u-duty)/(1-duty); return (-.5+S3(v))*-st, math.sin(math.pi*v)
    d["bp"]=(.04*s2(t),0,-.06+.03*s2(2*t,.1)); d["br"]=2.5*s2(t,.05); d["by"]=3*s2(t,.25); d["sy"]=(-2*s2(t,.25),-1.5*s2(t,.25),-1.*s2(t,.25),-1.*s2(t,.25)); d["sr"]=(-1*s2(t),-1.*s2(t),-1.*s2(t),-1.*s2(t))
    d["cou"]=(-7+1.5*s2(2*t),-5); d["teteW"]=(-4+1.2*s2(2*t,.3),0,0)
    for S,s,ph,pf in(("L",1,0,.25),("R",-1,.5,.75)):
        y,h=foot(-pf); d["omo"+S]=(-y/st*20,0); d["av"+S]=(s*.27,-1.72+YC+y+.12*h,.50+.40*h); d["main"+S]=(0,-.08+.40*h,-.36+.1*h); d["doigt"+S]=(0,-.32+.16*h,-.06-.28*h); d["mpole"+S]=(0,-1,-.6*h+.001)
        y2,h2=foot(-ph); py=1.58+YC+y2; d["pied"+S]=(s*.25,py,.18+.32*h2); d["jar"+S]=(s*.28,py+.06+.42*max(0,y2/st+.1)+.24*h2,1.02+.18*h2-.10*abs(y2)); d["orteil"+S]=(0,-.46+.14*h2,-.10-.28*h2)
    d["q"]=(-20,-12,-8,-2,8,12,14); d["qy"]=tuple(5*s2(t,.3-i*.08) for i in range(7)); return d
def mix(A,B,t):
    C=dict(A)
    for k in set(A)|set(B): C[k]=lerp(A[k],B[k],t) if k in A and k in B else A.get(k,B.get(k))
    return C
def f_etire(t):
    k=S3(t/.32)*(1-S3((t-.70)/.30)); d=mix(DEBOUT,dict(bp=(0,.22,-.10),b=-17,sp=(-8,-5,6,8),cou=(26,14),teteW=(12,0,0),avL=(.34,-3.05,.36),avR=(-.34,-3.05,.36),jarL=(.35,1.66+YC,1.02),jarR=(-.35,1.72+YC,1.02),piedL=(.35,1.58+YC,.18),piedR=(-.35,1.64+YC,.18),q=(34,18,8,0,-8,-12,-14),qy=(0,)*7),k)
    for S,s in(("L",1),("R",-1)): d["omo"+S]=(16*k,0); d["main"+S]=lerp(MAIN,(0,-.33,-.17),k); d["coude"+S]=(s*.15,1,-.2); d["mpole"+S]=(0,-1+.5*k,.001+.9*k)
    d["oreille"]=(-18*k,12*k); return d
def f_toilette(t):
    k=S3(t/.14)*(1-S3((t-.86)/.14)); l=k*max(0,s2(6*t)); d=dict(ASSIS)
    d["avR"]=lerp(ASSIS["avR"],(-.17,-1.90,2.50),k); d["avR"]=(d["avR"][0],d["avR"][1],d["avR"][2]+.05*l); d["mainR"]=lerp(MAIN,(.06,-.22,.29),k); d["doigtR"]=lerp(DOIGT,(.05,-.10,.30),k); d["coudeR"]=lerp((-.20,1,-.1),(-.22,.25,-1),k); d["omoR"]=lerp(ASSIS["omoR"],(10,0),k)
    d["mpoleR"]=(0,-1+1.35*k,.001+1.*k); d["dpoleR"]=lerp((0,0,1),(0,1,.35),k)
    a=ASSIS["cou"]; d["cou"]=(a[0]-14*k,a[1]-14*k); d["teteW"]=(-2-20*k-9*l,-5*k,-8*k); a=ASSIS["sp"]; d["sp"]=(*a[:3],a[3]-3*k); return d
def f_patte(t):      # deux coups de patte rapides
    k=S3(t/.18)*(1-S3((t-.80)/.20)); w=k*math.sin(2*math.pi*2*max(0,min(1,(t-.18)/.62))); d=dict(ASSIS)
    d["avL"]=lerp(ASSIS["avL"],(.28-.36*w,-2.42-.10*abs(w),2.15-.32*w),k); d["mainL"]=lerp(MAIN,(-.18*w-.02,-.36,.08-.20*w),k); d["doigtL"]=lerp(DOIGT,(-.1*w,-.30,-.13),k); d["mpoleL"]=(0,-1+1.0*k,.001+1*k); d["coudeL"]=lerp((.20,1,-.1),(.14,.25,-1),k); d["omoL"]=lerp(ASSIS["omoL"],(14,0),k)
    a=ASSIS["sp"]; d["b"]=ASSIS["b"]-3*k; d["sp"]=(*a[:3],a[3]-3*k); a=ASSIS["cou"]; d["cou"]=(a[0]-3*k,a[1]-2*k); d["teteW"]=(-2+3*k,-4*w,3*w); d["oreille"]=(8*k,-6*k); return d
def f_ventre(t):      # sur le dos, pattes en l'air (photo du tapis)
    d=dict(RT=ry(172),b=0,sp=(2,-2,-4,-6),cou=(-20,-22),tete=(-34,8,10+3*s2(t)),bp=(0,0,-2.55))
    for S,s in(("L",1),("R",-1)):
        m=.12*s2(t,.25*(s+1)); x=-s
        d["omo"+S]=(4,-4); d["av"+S]=(x*(.50+.1*m),-2.66+m,2.15+.06*s2(t,.1*s)); d["coude"+S]=(s*.35,1,-.1); d["main"+S]=(x*.02,-.34,.12+.08*s2(t,.2*s)); d["mpole"+S]=(0,-.3,-1.0); d["doigt"+S]=(0,-.30,.02+.08*s2(t,.3*s)); d["dpole"+S]=(0,-.1,-1)
        d["jar"+S]=(x*.66,1.30+m*.6,2.10); d["genouW"+S]=(x*.55,-.70,.75); d["pied"+S]=(x*.68,.52+m,2.46); d["tpole"+S]=(0,.35,1); d["orteil"+S]=(x*.03,-.42,.09); d["opole"+S]=(0,-.1,-1)
    d["qW"]=((.1,.95,-.40),(.25,.95,-.20),(.5,.85,-.05),(.75,.6,0),(.9,.3,.02+.05*s2(t)),(.9,.1,.05+.15*s2(t)),(.8,-.1,.1+.25*s2(t,-.1))); d["qpole"]=(0,-.05,-1); return d
ANIMS=dict(debout=(f_debout,4,True,4),assis=(f_assis,4,True,4),couche=(f_couche,4,True,4),marche=(f_marche,1.0,True,1),etire=(f_etire,3.4,False,3),toilette=(f_toilette,5,False,2),patte=(f_patte,1.5,False,1),ventre=(f_ventre,3.2,True,3))
