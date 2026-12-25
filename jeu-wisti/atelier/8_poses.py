# Écrit scripts/poses.gd : les postures de postures.py, dans le repère du jeu (mètres, y en haut, z devant), prêtes à être mélangées en direct.
import os,sys,json,math,numpy as np,ossature,postures as po
W=os.path.dirname(os.path.abspath(__file__))+"/"; po.charge(ossature.os_corps()); uni=po.uni
D=lambda v: (float(v[0]),float(v[2]),-float(v[1])); M=lambda v: tuple(.1*x for x in D(v))      # direction, position
CHAIR=("assis","couche","ventre","etire","toilette","patte","tapi","frotte","campe","soin"); FACONS=("allonge","etale","pacha")
def plat(P,chair={},appui=(1,1,1,1)):
    "paramètres -> 47 nombres et 33 vecteurs (mêmes indices que scripts/corps.gd)"
    o=po.make(P); g=lambda k,d: P.get(k,d); RT=g("RT",np.eye(3)); rt=math.degrees(math.atan2(RT[0,2],RT[2,2])); m=RT.T@o.R["tete"]; x=math.asin(max(-1,min(1,m[2,1])))
    tete=(-math.degrees(x),math.degrees(math.atan2(-m[0,1],m[1,1])),math.degrees(math.atan2(-m[2,0],m[2,2])))
    f=[g("b",0),g("by",0),g("br",0),*g("sp",(0,)*4),*g("sy",(0,)*4),*g("sr",(0,)*4),*g("cou",(0,0)),*g("couy",(0,0)),*tete,rt,*g("omoL",(0,0)),*g("omoR",(0,0)),*g("oreille",(0,0)),*(chair.get(k,0) for k in CHAIR),*appui,0,*(chair.get(k,0) for k in FACONS)]
    v=[M(g("bp",(0,0,0)))]
    for S,s in(("L",1),("R",-1)):
        gp=RT.T@np.array(P["genouW"+S],float) if "genouW"+S in P else g("genou"+S,(s*.12,-1,.1))
        v+=[M(o.head("doigts."+S)),D(uni(np.array(g("coude"+S,(s*.10,1,-.15)),float))),D(uni(np.array(g("main"+S,po.MAIN),float))),D(uni(np.array(g("mpole"+S,(0,-1,.001)),float))),D(uni(np.array(g("doigt"+S,po.DOIGT),float))),D(uni(np.array(g("dpole"+S,(0,0,1)),float))),
            M(g("jar"+S,(s*.33,2.,1.08))),D(uni(np.array(gp,float))),M(g("pied"+S,(s*.30,1.98,.18))),D(uni(np.array(g("tpole"+S,(0,1,.001)),float))),D(uni(np.array(g("orteil"+S,po.ORTEIL),float))),D(uni(np.array(g("opole"+S,(0,0,1)),float)))]
    v+=[D(uni(o.R[f"queue{i+1}"]@(po.RB[f"queue{i+1}"][2]-po.RB[f"queue{i+1}"][1]))) for i in range(7)]+[D(uni(np.array(g("qpole",(0,.05,1)),float)))]
    assert len(f)==47 and len(v)==33; return f,v
def poses():
    return {"debout":plat(po.f_debout(0.)),"assis":plat(po.ASSIS,dict(assis=1)),"couche":plat(po.COUCHE,dict(couche=1)),"ventre":plat(po.f_ventre(0.),dict(ventre=1),(0,0,0,0)),
        "etire":plat(po.f_etire(.5),dict(etire=1)),"toilette":plat(po.f_toilette(.5),dict(toilette=1),(1,0,1,1)),"patte":plat(po.f_patte(.18),dict(patte=1),(0,1,1,1)),"marche":plat(po.MARCHE)}|{k:plat(*x) for k,x in po.autres().items()}
if __name__=="__main__":
    n=lambda x: ("%.4f"%x).rstrip("0").rstrip(".").replace("-0.0000","0") or "0"; r=lambda x: {"-0":"0.0"}.get(n(x),n(x) if "." in n(x) else n(x)+".0")
    L=['# gdlint: disable=max-line-length','class_name Poses',"extends RefCounted","## Écrit par atelier/8_poses.py à partir de postures.py : ne pas modifier à la main.","## Pour chaque posture : 47 nombres, puis 33 vecteurs (indices dans corps.gd).","","# gdlint:disable=max-line-length","","const TOUTES := {"]
    for k,(f,v) in poses().items(): L+=[f'\t"{k}":',"\t[","\t\t["+", ".join(map(r,f))+"],","\t\t["+", ".join(r(x) for w in v for x in w)+"],","\t],"]
    L+=["}",""]; open(W+"../scripts/poses.gd","w").write("\n".join(L)); print("poses",list(poses()))
    if len(sys.argv)>1:      # contrôle : positions de tous les os d'après postures.py, à comparer avec celles du jeu (essais/os.gd)
        json.dump({k:{b:[*M(po_.H[b]),*(float(x) for x in po_.R[b].ravel())] for b in po_.H} for k,po_ in ((k,po.make(p)) for k,p in dict(debout=po.f_debout(0.),assis=po.ASSIS,couche=po.COUCHE,ventre=po.f_ventre(0.),etire=po.f_etire(.5),toilette=po.f_toilette(.5),patte=po.f_patte(.18)).items())},open(sys.argv[1],"w"))
