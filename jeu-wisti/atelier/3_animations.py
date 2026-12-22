import bpy,numpy as np,math
from mathutils import Vector,Matrix,Quaternion
import os
R_=os.path.dirname(os.path.abspath(__file__))+"/"
bpy.ops.wm.open_mainfile(filepath=R_+"out/2_rig.blend"); sc=bpy.context.scene; ao=bpy.data.objects["Squelette"]; U=.1; FPS=30; sc.render.fps=FPS
RB={b.name:(b.parent.name if b.parent else None,b.matrix_local.copy(),b.head_local/U,b.tail_local/U) for b in ao.data.bones}
V=lambda *a: Vector(a)
def rx(d): return Matrix.Rotation(math.radians(-d),3,"X")   # + = lève le nez
def ry(d): return Matrix.Rotation(math.radians(d),3,"Y")
def rz(d): return Matrix.Rotation(math.radians(d),3,"Z")    # + = tourne la tête vers sa gauche
def fr(d,p):
    d=d.normalized(); y=(p-d*p.dot(d)).normalized(); return Matrix((d,y,d.cross(y))).transposed()
class Pose:
    def __init__(s): s.R={};s.H={}
    def head(s,b): p,_,h,_=RB[b]; return h.copy() if p is None else s.H[p]+s.R[p]@(h-RB[p][2])
    def put(s,b,R,H=None): s.H[b]=H if H is not None else s.head(b); s.R[b]=R; return s
    def tail(s,b): return s.H[b]+s.R[b]@(RB[b][3]-RB[b][2])
    def aim(s,b,d,pole_rest,pole): s.put(b,fr(d,pole)@fr(RB[b][3]-RB[b][2],pole_rest).transposed())
    def ik2(s,a,b,T,pole):
        "deux os vers la cible T ; pole = direction du genou/coude"
        A=s.head(a); l1=(RB[a][3]-RB[a][2]).length; l2=(RB[b][3]-RB[b][2]).length; v=T-A; L=min(v.length,(l1+l2)*.999); d=v.normalized()
        c=max(-1,min(1,(l1*l1+L*L-l2*l2)/(2*l1*L))); p=(pole-d*pole.dot(d)).normalized(); K=A+d*l1*c+p*l1*math.sqrt(1-c*c)
        rr=(RB[a][3]-(RB[a][2]+RB[b][3])/2); s.aim(a,K-A,rr,pole); s.aim(b,A+d*L-K,rr,pole)
def make(P):
    """P: paramètres -> Pose"""
    o=Pose(); g=lambda k,d: P.get(k,d); o.put("racine",Matrix.Identity(3))
    RT=g("RT",Matrix.Identity(3)); 
    base=RB["bassin"][2]+V(*g("bp",(0,0,0))); R=RT@rz(g("by",0))@ry(g("br",0))@rx(g("b",0)); o.put("bassin",R,base)
    sp=g("sp",(0,0,0)); sy=g("sy",(0,0,0)); sr=g("sr",(0,0,0))
    for i,k in enumerate(("dos1","dos2","dos3")): R=R@rz(sy[i])@ry(sr[i])@rx(sp[i]); o.put(k,R)
    n=g("cou",(0,0)); ny=g("couy",(0,0))
    Rn=R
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
        for k in("oeil.","paupH.","paupB."): o.put(k+S,o.R["tete"])
        w=V(*g("av"+S,(s*.40,-2.03,.52))); pol=RT@V(*g("coude"+S,(s*.12,1,-.15))); o.ik2("epaule."+S,"avantbras."+S,w,pol)
        md=V(*g("main"+S,(-s*.04,-.15,-.40))); dd=V(*g("doigt"+S,(0,-.37,-.04))); mp=V(*g("mpole"+S,(0,-1,0.001)))
        o.aim("main."+S,md,V(0,-1,0),mp); o.aim("doigts."+S,dd,V(0,0,1),V(*g("dpole"+S,(0,0,1))))
        hk=V(*g("jar"+S,(s*.34,1.98,1.12))); gp=V(*P["genouW"+S]) if "genouW"+S in P else RT@V(*g("genou"+S,(s*.12,-1,.1))); o.ik2("cuisse."+S,"jambe."+S,hk,gp)
        pw=V(*g("pied"+S,(s*.31,1.93,.20))); o.aim("meta."+S,pw-o.head("meta."+S),V(0,1,0),V(*g("tpole"+S,(0,1,0.001)))); o.aim("pied."+S,V(*g("orteil"+S,(0,-.51,-.12))),V(0,0,1),V(*g("opole"+S,(0,0,1))))
    return o
def key(o,f):
    PM={}
    for b,(p,M,h,t) in RB.items():
        T=Matrix.Translation(o.H[b]*U)@o.R[b].to_4x4()@Matrix.Translation(-h*U); PM[b]=T@M
        ba=(RB[p][1].inverted()@M).inverted()@(PM[p].inverted()@PM[b]) if p else M.inverted()@PM[b]
        pb=ao.pose.bones[b]; pb.rotation_mode="QUATERNION"; l,q,_=ba.decompose(); k=pb.rotation_quaternion
        if f>0 and q.dot(LAST.get(b,q))<0: q=-q
        LAST[b]=q.copy(); pb.rotation_quaternion=q; pb.location=l; pb.keyframe_insert("rotation_quaternion",frame=f)
        if b in("racine","bassin"): pb.keyframe_insert("location",frame=f)
LAST={}
def lerp(a,b,t):
    if isinstance(a,(tuple,list)): return tuple(lerp(x,y,t) for x,y in zip(a,b))
    return a+(b-a)*t
S3=lambda t:(lambda t:t*t*(3-2*t))(max(0,min(1,t)))
def mix(A,B,t):
    C=dict(A)
    for k in set(A)|set(B):
        if k in A and k in B: C[k]=lerp(A[k],B[k],t) if not isinstance(A[k],Matrix) else A[k]
        elif k in B: C[k]=B[k] if t>0 else B[k]
    return C
def action(name,fn,dur,loop,step=2):
    a=bpy.data.actions.new(name); a.use_fake_user=True; ao.animation_data_create(); ao.animation_data.action=a; LAST.clear(); n=int(round(dur*FPS))
    for f in range(0,n+1,step): key(make(fn((f/n)%1. if loop else f/n)),f)
    if n%step: key(make(fn(0. if loop else 1.)),n)
    ACT.append(name)
ACT=[]; s2=lambda t,p=0: math.sin(2*math.pi*(t+p))
# ---------------- POSES ----------------
def legs(**k): return k
DEBOUT=dict(bp=(0,0,-.04),b=2,sp=(-1,-1,-2),cou=(6,8),teteW=(0,0,0),avL=(.40,-2.03,.52),avR=(-.40,-1.93,.52),jarL=(.34,1.98,1.12),jarR=(-.34,2.10,1.12),piedL=(.31,1.93,.20),piedR=(-.31,2.05,.20),q=(18,10,2,-8,-14,-18,-16),qy=(0,)*7)
def assis():
    d=dict(b=53,sp=(6,-6,-10),cou=(-4,-8),teteW=(-2,0,0)); hy=.62; d["bp"]=(0,.55-1.45+hy*0,-2.62)
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*.27,-1.60,.52); d["main"+S]=(0,-.13,-.40); d["coude"+S]=(s*.10,1,-.1)
        d["jar"+S]=(s*.60,.42,.24); d["pied"+S]=(s*.68,-.50,.15); d["genou"+S]=(s*.36,-1.0,.30); d["orteil"+S]=(s*.03,-.51,-.03); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((.15,.95,-.30),(.45,.85,-.12),(.85,.35,-.02),(1,-.25,0),(.75,-.75,0),(.25,-1,0),(-.15,-1,.05)); return d
ASSIS=assis()
def couche():
    d=dict(b=4,sp=(3,-2,-6),cou=(16,8),teteW=(-2,0,0),bp=(0,-.05,-2.20))
    for S,s in(("L",1),("R",-1)):
        d["av"+S]=(s*.34,-2.75,.24); d["main"+S]=(-s*.02,-.42,-.06); d["mpole"+S]=(0,0,1); d["coude"+S]=(s*.35,1,-.35); d["doigt"+S]=(0,-.37,-.03)
        d["jar"+S]=(s*.62,1.38,.24); d["pied"+S]=(s*.70,.46,.15); d["genou"+S]=(s*.36,-1.0,.22); d["orteil"+S]=(s*.03,-.51,-.03); d["tpole"+S]=(0,.05,-1)
    d["qW"]=((.10,.95,-.45),(.40,.90,-.35),(.80,.55,-.08),(1,.05,0),(.90,-.45,0),(.5,-.85,0),(.1,-1,.03)); return d
COUCHE=couche()
def f_debout(t): d=dict(DEBOUT); d["bp"]=(0.02*s2(t),0,-.04+.012*s2(t,.2)); d["q"]=tuple(x+4*s2(t,-i*.1) for i,x in enumerate(d["q"])); d["qy"]=tuple(3*s2(t,-i*.09) for i in range(7)); return d
def f_assis(t): d=dict(ASSIS); d["sp"]=(6+.5*s2(t),-6,-10+.6*s2(t)); q=[list(x) for x in d["qW"]]; q[5][2]+=.10+.10*s2(t); q[6][2]+=.35+.35*s2(t,-.1); q[6][0]+=.3*s2(t,.2); d["qW"]=tuple(map(tuple,q)); return d
def f_couche(t): d=dict(COUCHE); d["sp"]=(3+.5*s2(t),-2,-6+.5*s2(t)); return d
def f_marche(t):
    d=dict(DEBOUT); duty=.64; st=1.25
    def foot(ph):
        u=(t+ph)%1.
        if u<duty: return (.5-u/duty)*-st, 0.
        v=(u-duty)/(1-duty); return (-.5+S3(v))*-st, math.sin(math.pi*v)
    def yz(ph): y,h=foot(ph); return y,h
    d["bp"]=(.05*s2(t,.0),0,-.07+.03*s2(2*t,.1)); d["br"]=2.5*s2(t,.05); d["by"]=3*s2(t,.25); d["sy"]=(-2*s2(t,.25),-2*s2(t,.25),-1.5*s2(t,.25)); d["sr"]=(-1*s2(t),-1.5*s2(t),-1.5*s2(t)); d["cou"]=(-6+1.5*s2(2*t),-4); d["teteW"]=(-4+1.2*s2(2*t,.3),0,0)
    for S,s,ph,pf in(("L",1,0,.25),("R",-1,.5,.75)):
        y,h=yz(-pf); lift=h*.42; d["av"+S]=(s*.30,-1.98+y+(.12*h),.52+lift); d["main"+S]=(0,-.13+.42*h,-.40+.1*h) ; d["doigt"+S]=(0,-.37+.18*h,-.04-.33*h); d["mpole"+S]=(0,-1,-.6*h+.001)
        y2,h2=yz(-ph); k=S3((y2/st+.5)) ; py=2.0+y2; d["pied"+S]=(s*.26,py,.20+.34*h2); d["jar"+S]=(s*.30,py+.05+.45*max(0,y2/st+.1)+.25*h2,1.12+.18*h2-.10*abs(y2)); d["orteil"+S]=(0,-.51+.15*h2,-.12-.30*h2)
    d["q"]=(-22,-14,-10,-4,8,12,14); d["qy"]=tuple(5*s2(t,.3-i*.08) for i in range(7)); return d
def f_etire(t):
    k=S3(t/.32)*(1-S3((t-.70)/.30)); d=mix(DEBOUT,dict(bp=(0,.35,-.10),b=-14,sp=(-9,-6,14),cou=(26,16),teteW=(14,0,0),avL=(.42,-3.35,.40),avR=(-.42,-3.35,.40),jarL=(.36,2.0,1.12),jarR=(-.36,2.06,1.12),piedL=(.33,1.93,.20),piedR=(-.33,2.0,.20),q=(-60,-22,-8,6,16,18,14),qy=(0,)*7),k)
    for S,s in(("L",1),("R",-1)): d["main"+S]=lerp((0,-.13,-.40),(0,-.40,-.24),k); d["coude"+S]=(s*.15,1,-.2); d["mpole"+S]=(0,-.4*(1-k)-.02,1*k+.001) if k>.02 else (0,-1,.001)
    d["oreille"]=(-18*k,12*k); return d
def f_toilette(t):
    k=S3(t/.14)*(1-S3((t-.86)/.14)); l=k*max(0,s2(6*t)); d=dict(ASSIS)
    d["avR"]=lerp(ASSIS["avR"],(-.20,-2.50,2.42+0),k); d["avR"]=(d["avR"][0],d["avR"][1]-.0*l,d["avR"][2]+.05*l); d["mainR"]=lerp((0,-.13,-.40),(.10,-.26,.30),k); d["doigtR"]=lerp((0,-.37,-.04),(.05,-.12,.35),k); d["mpoleR"]=lerp((0,-1,.001),(0,1,.6),k) if k<.01 or k>.0 else 0; d["coudeR"]=lerp((-.10,1,-.1),(-.25,.8,-.9),k)
    d["mpoleR"]=(0,-1+.0*k,.001-1.2*k); d["dpoleR"]=lerp((0,0,1),(0,-1,.2),k)
    d["cou"]=(-4-16*k,-8-14*k); d["teteW"]=(-2-20*k-9*l,-5*k,-8*k); d["sp"]=(6,-6,-10-3*k); return d
def f_patte(t):
    # deux coups de patte rapides
    k=S3(t/.18)*(1-S3((t-.80)/.20)); w=k*math.sin(2*math.pi*2*max(0,min(1,(t-.18)/.62))); d=dict(ASSIS)
    d["avL"]=lerp(ASSIS["avL"],(.26-.40*w,-2.95-.10*abs(w),2.35-.35*w),k); d["mainL"]=lerp((0,-.13,-.40),(-.18*w-.02,-.40,.08-.22*w),k); d["doigtL"]=lerp((0,-.37,-.04),(-.1*w,-.34,-.16),k); d["mpoleL"]=(0,-1+1.0*k,.001+1*k); d["coudeL"]=(.25,1,-.5*k-.1)
    d["b"]=53-3*k; d["sp"]=(6,-6,-10-3*k); d["cou"]=(-4-3*k,-8-2*k); d["teteW"]=(-2+3*k,-4*w,3*w); d["oreille"]=(8*k,-6*k); return d
def f_ventre(t):
    # sur le dos, pattes en l'air (photo du tapis)
    RT=ry(172)@Matrix.Identity(3); d=dict(RT=RT,b=0,sp=(4,3,4),cou=(-10,-12),tete=(-6,8,10+3*s2(t))); d["bp"]=(0,-.0,-3.28+.95)
    w=lambda s,a: a
    for S,s in(("L",1),("R",-1)):
        m=.12*s2(t,.25*(s+1)); x=-s
        d["av"+S]=(x*(.62+.1*m),-2.95+m,2.45+.06*s2(t,.1*s)); d["coude"+S]=(s*.35,1,-.1); d["main"+S]=(x*.02,-.38,.14+.08*s2(t,.2*s)); d["mpole"+S]=(0,-.3,-1.0); d["doigt"+S]=(0,-.36,.02+.08*s2(t,.3*s)); d["dpole"+S]=(0,-.1,-1)
        d["jar"+S]=(x*.74,1.98+m*.6,2.35); d["genouW"+S]=(x*.55,-.60,.75); d["pied"+S]=(x*.76,1.20+m,2.75); d["tpole"+S]=(0,.35,1); d["orteil"+S]=(x*.03,-.46,.10); d["opole"+S]=(0,-.1,-1)
    d["qW"]=((.1,.95,-.40),(.25,.95,-.25),(.5,.85,-.05),(.75,.6,0),(.9,.3,.02+.05*s2(t)),(.9,.1,.05+.15*s2(t)),(.8,-.1,.1+.25*s2(t,-.1))); d["qpole"]=(0,-.05,-1); return d
if __name__=="__main__":
    action("debout",f_debout,4,True,4); action("assis",f_assis,4,True,4); action("couche",f_couche,4,True,4); action("marche",f_marche,1.0,True,1); action("etire",f_etire,3.4,False,3); action("toilette",f_toilette,5,False,2); action("patte",f_patte,1.5,False,1); action("ventre",f_ventre,3.2,True,3)
    bpy.ops.wm.save_as_mainfile(filepath=R_+"out/3_anim.blend")
