"""Les os d'appoint : muscles et plis de la peau autour de chaque articulation. Leur place se calcule en direct d'après les vrais os
(scripts/muscles.gd fait exactement le même calcul à chaque image)."""
import os,numpy as np; from scipy.spatial.transform import Rotation as Ro
# nom : (comment, os de départ, os suivi, articulation qui le porte, part)
#  mi : à mi-chemin des deux os ; droit : comme l'os suivi, sans la torsion qu'il a prise autour de lui-même ; tord : l'os de départ, avec une part de la torsion de l'autre ; suit : la peau entre le tronc et l'articulation
AVANT={"aisselle":("mi","tronc","epaule","epaule",.35),"deltoide":("mi","omo","epaule","epaule",.5),"triceps":("droit","omo","epaule","epaule",.25),"poitrail":("suit","tronc","epaule","avantbras",.45),"coude":("mi","epaule","avantbras","avantbras",.5),"radius":("tord","avantbras","main","main",.5),"poignet":("mi","avantbras","main","main",.5),"paume":("mi","main","doigts","doigts",.5)}
ARRIERE={"aine":("mi","tronc","cuisse","cuisse",.35),"fesse":("mi","tronc","cuisse","cuisse",.7),"quadriceps":("droit","tronc","cuisse","cuisse",.25),"flanc":("suit","tronc","cuisse","jambe",.45),"genou":("mi","cuisse","jambe","jambe",.5),"tibia":("tord","jambe","meta","meta",.5),"jarret":("mi","jambe","meta","meta",.5),"plante":("mi","meta","pied","pied",.5)}
MEMBRES=((("omo","epaule","avantbras","main","doigts"),AVANT,"dos4"),(("cuisse","jambe","meta","pied"),ARRIERE,"bassin"))
TIENT=dict(aisselle="dos4",poitrail="dos4",deltoide="epaule",triceps="epaule",coude="avantbras",radius="avantbras",poignet="main",paume="doigts",aine="bassin",flanc="bassin",fesse="cuisse",quadriceps="cuisse",genou="jambe",tibia="jambe",jarret="meta",plante="pied")      # le vrai os dont il fait partie
_f=os.path.dirname(os.path.abspath(__file__))+"/muscles.npz"; REGLAGE={k=="avant":v for k,v in np.load(_f).items()} if os.path.exists(_f) else {}
NOMS=[k+"."+S for S in"LR" for _,t,_ in MEMBRES for k in t]
def vrille(q,d): v=q.as_quat(); t=v[:3]@d; n=np.hypot(t,v[3]); return Ro.from_quat(np.r_[d*t,v[3]]/n) if n>1e-9 else Ro.identity()
def part(q,u): return Ro.from_rotvec(q.as_rotvec()*u)
def plis(R,chaine):      # de combien chaque articulation est pliée : ce que sentent les muscles (0 debout)
    f=[]; av=np.eye(3)
    for k in chaine: q=Ro.from_matrix(av.T@R[k]).as_quat(); q=q if q[3]>=0 else -q; f+=[q[0],q[1],q[2],1-q[3]]; av=R[k]
    return np.array(f)
def places(r,rep,chaine,table,S="L",reglage=None,ech=1.):
    """r[os] : (4,4) vus du tronc -> rotation et translation (x -> R x + t) de tous les os : tronc, chaîne, appoint. ech : dm par unité de rep.
    reglage (appoint,6,plis) : ce que la simulation a appris à chaque muscle : de combien il tourne et glisse encore, selon les plis."""
    p0={k:rep(k+"."+S) for k in chaine}; R={"tronc":np.eye(3)}|{k:r[k][:3,:3] for k in chaine}; p={k:R[k]@p0[k]+r[k][:3,3] for k in chaine}; L=[(np.eye(3),np.zeros(3))]+[(r[k][:3,:3],r[k][:3,3]) for k in chaine]
    ax={k:(p0[n]-p0[k])/np.linalg.norm(p0[n]-p0[k]) for k,n in zip(chaine,chaine[1:])}; g_=np.array([1,1,1.]) if S=="L" else np.array([-1,1,1.]); d_=g_*g_[0]      # la droite est en miroir de la gauche
    reg=REGLAGE.get(table is AVANT) if reglage is None else reglage; ph=plis(R,chaine)*np.tile(np.r_[d_,1],len(chaine))
    for i,(g,a,b,j,u) in enumerate(table.values()):
        q=Ro.from_matrix(R[a].T@R[b]); pj=p[j]
        if g=="droit": t=vrille(q,ax[b]); q=q*t.inv()*part(t,u)
        else: q=part(vrille(q,ax[a]) if g=="tord" else q,u)
        if g=="suit": pj=p0[j]+(pj-p0[j])*u
        M=R[a]@q.as_matrix()
        if reg is not None: c=reg[i]@ph; pj=pj+M@(c[3:]*g_)/ech; M=M@Ro.from_rotvec(c[:3]*d_).as_matrix()
        L.append((M,pj-M@p0[j]))
    return np.stack([x[0] for x in L]),np.stack([x[1] for x in L])
def complete(noms,R,t,rep):
    """R, t : déplacements des vrais os depuis le repos ; remplit ceux des os d'appoint. rep(os) : place au repos, même unité que t."""
    o=noms.index
    if NOMS[0] not in noms: return R,t
    for ch,tab,tr in MEMBRES:
        for S in"LR":
            A,b=R[o(tr)],t[o(tr)]; r={}
            for k in ch: m=np.eye(4); m[:3,:3]=A.T@R[o(k+"."+S)]; m[:3,3]=A.T@(t[o(k+"."+S)]-b); r[k]=m
            Q,q=places(r,rep,ch,tab,S,ech=10.)
            for i,k in enumerate(tab): R[o(k+"."+S)]=A@Q[len(ch)+1+i]; t[o(k+"."+S)]=A@q[len(ch)+1+i]+b
    return R,t
