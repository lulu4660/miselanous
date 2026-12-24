# 5_oreilles.py : la forme des oreilles, un champ de déplacement dans le plan de l'oreille, commun aux deux,
# calé sur leurs contours lus à la main dans six photos (chaque oreille peut tourner). Écrit oreille.npz, lu par ../9_dessin.py.
# Il lui faut ../out/realiste.glb et ../out/cameras.json (écrit par superposer.sh) ; il n'ouvre aucune photo.
import json,os,struct,numpy as np
from scipy.optimize import least_squares; from scipy.spatial.transform import Rotation as Ro
ICI=os.path.dirname(os.path.abspath(__file__))+"/"; CAM=json.load(open(ICI+"../out/cameras.json"))
T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
def glb(f):
    b=open(f,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); B=b[28+n:]
    def lit(i): a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; t=T[a["componentType"]]; k=NB[a["type"]]; return np.frombuffer(B,t,a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
    return J,lit
def pieces(f,noms=("Wisti","Oeil_L","Oeil_R")):
    J,lit=glb(f); o={}
    for m in J["meshes"]:
        if m["name"] in noms: p=m["primitives"][0]; a=p["attributes"]; o[m["name"]]=dict(P=lit(a["POSITION"]).astype(float),N=lit(a["NORMAL"]).astype(float),I=lit(p["indices"]).reshape(-1,3).astype(np.int64),**({"C":lit(a["COLOR_0"])} if "COLOR_0" in a else {}),**({"U2":lit(a["TEXCOORD_1"])} if "TEXCOORD_1" in a else {}),U=lit(a["TEXCOORD_0"]))
    return o
def vers_image(P,v,n):
    c=CAM[v]; d=P-np.array(c["position"]); x,y,z=[d@np.array(c[k]) for k in"xyz"]; pr=-z; u=(x/pr*.05-c["decale"][0])/c["taille"]; w=(y/pr*.05-c["decale"][1])/c["taille"]; return (u+.5)*n,(.5-w)*n,pr
M=pieces(ICI+"../out/realiste.glb",("Wisti",)); W=M["Wisti"]; P=W["P"]; I=W["I"]
B=np.array([.047,.440,.327]); T=np.array([.0741,.4907,.3567])
Lc={ # contours lus sur les agrandissements (tuile 520 px ; photo, x,y,w du cadre, côté +1 = oreille gauche)
 "FR":("F",.03,.02,.36,-1,[(88,430),(72,350),(62,260),(54,190),(52,140),(60,95),(80,70),(105,64),(140,70),(175,88),(215,122),(255,168),(300,215),(345,262)]),
 "FL":("F",.60,.02,.36,1,[(412,420),(420,330),(425,250),(425,190),(420,135),(410,95),(390,68),(360,58),(325,65),(285,85),(245,120),(205,165),(165,215),(125,265)]),
 "TL":("T",.44,.02,.36,1,[(75,320),(100,265),(125,200),(150,145),(180,95),(215,62),(250,47),(285,52),(320,75),(350,115),(380,160),(405,210),(420,270),(425,330),(428,390),(425,440)]),
 "PL":("P",.42,.04,.36,1,[(60,330),(75,270),(95,200),(120,130),(145,95),(180,78),(215,82),(250,105),(290,150),(325,205),(360,260)]),
 "ER":("E",.04,.06,.36,-1,[(70,400),(55,330),(47,260),(48,190),(58,130),(80,100),(115,88),(160,90),(205,115),(255,155),(305,205),(350,250)]),
 "EL":("E",.64,.04,.36,1,[(130,235),(165,195),(205,150),(250,110),(295,75),(335,62),(370,65),(390,95),(398,140),(397,200),(393,260),(388,320),(378,380)]),
 "DR":("D",.10,.10,.36,-1,[(75,370),(58,290),(50,210),(52,140),(62,85),(85,58),(120,50),(160,58),(200,80),(245,115),(290,155),(335,200)])}
a=(T-B)/np.linalg.norm(T-B); H=np.linalg.norm(T-B); S=np.array([-1,1,1.])
def local(Q): d=Q-B; t=d@a; r=d-t[:,None]*a; return t/H,r
t,r=local(P); near=(P[:,0]>.018)&(P[:,1]>.425)&(t>.05)&(np.linalg.norm(r,axis=1)<.03)&(P[:,2]>.30)&(P[:,2]<.372)
c=r[near&(t>.3)&(t<.8)]; w,v=np.linalg.eigh(np.cov(c.T)); b=v[:,2]*np.sign(v[0,2]); print("travers",b.round(3),"axe",a.round(3),"hauteur mm",H*1000); n_=np.cross(a,b)
tri=I[near[I].all(1)]; G=near.nonzero()[0]; inv=np.full(len(P),-1); inv[G]=np.arange(len(G)); tri=inv[tri]; X=P[G]; tx,rx=local(X); sx=rx@b*1000
KT=np.array([.15,.4,.6,.8,1.0,1.12]); KS=np.array([-18.,-9,0,9,18])      # t, travers en mm
def poids(t,s):
    def h(K,x):
        x=np.clip(x,K[0],K[-1]-1e-9); i=np.clip(np.searchsorted(K,x,"right")-1,0,len(K)-2); f=(x-K[i])/(K[i+1]-K[i]); f=f*f*(3-2*f)*.5+f*.5; m=np.zeros((len(x),len(K))); m[np.arange(len(x)),i]=1-f; m[np.arange(len(x)),i+1]=f; return m
    return np.einsum("ij,ik->ijk",h(KT,t),h(KS,s)).reshape(len(t),-1)
Wx=poids(tx,sx)*np.clip((tx-.10)/.25,0,1)[:,None]; NQ=len(KT)*len(KS)
E=np.concatenate([np.stack([np.arange(len(G))]*3,1),tri,tri[:,[0,0,1]],tri[:,[1,1,2]],tri[:,[2,2,0]]])      # points : sommets, milieux, centres
def deforme(q): D=Wx@q.reshape(NQ,2)/1000; return X+D[:,:1]*a+D[:,1:]*b
vues=[]
for k,(ph,x,y,w,cote,L) in Lc.items():
    L=np.array(L,float)/520*w+[x,y]; cam=CAM[ph]; p=np.array(cam["position"]); d=np.linalg.norm((B*(S if cote<0 else 1)) -p); mm=cam["taille"]*d/.05*1000; q=np.repeat(L,2,0)[1:-1].reshape(-1,2,2); mid=np.concatenate([L[:-1]*(1-f)+L[1:]*f for f in(.25,.75)]); tg=np.tile(L[1:]-L[:-1],(2,1)); tg/=np.linalg.norm(tg,axis=1)[:,None]; no=np.stack([tg[:,1],-tg[:,0]],1); cen=L.mean(0); no*=np.sign(((mid-cen)*no).sum(1))[:,None]; vues.append((k,ph,cote,mm,mid*mm,tg,no))
def proj1(Q,ph): u,v,_=vers_image(Q,ph,1.); return np.stack([u,v],1)
def residu(z,tout=False):
    q=z[:2*NQ]; Y=deforme(q); o=[]; det={}
    for i,(k,ph,cote,mm,mid,tg,no) in enumerate(vues):
        g=z[2*NQ+5*i:2*NQ+5*i+5]; Yk=(Ro.from_rotvec(g[:3]).apply(Y-B)+B); Yk=Yk[E].mean(1)
        if cote<0: Yk=Yk*S
        u=proj1(Yk,ph)*mm+g[3:]; d=u[None]-mid[:,None]; tt=abs((d*tg[:,None]).sum(2)); nn=(d*no[:,None]).sum(2); nn=np.where(tt<1.6,nn,-99); m=nn.max(1); m=np.where(m<-50,-4,m); o.append(m); det[k]=m
        o.append(g[:3]*2.5); o.append(g[3:]*.5)
    Q=q.reshape(len(KT),len(KS),2); o+=[.30*np.diff(Q,2,axis=0).ravel(),.30*np.diff(Q,2,axis=1).ravel(),.10*np.diff(Q,axis=1).ravel(),.04*q]
    return det if tout else np.concatenate(o)
z0=np.zeros(2*NQ+5*len(vues)); r0=residu(z0,True); print("avant",{k:round(float(np.abs(v).mean()),2) for k,v in r0.items()})
sol=least_squares(residu,z0,loss="soft_l1",f_scale=1.5,max_nfev=40); z=sol.x; r1=residu(z,True); print("après",{k:round(float(np.abs(v).mean()),2) for k,v in r1.items()}); print("pires",{k:round(float(np.abs(v).max()),2) for k,v in r1.items()})
print("rotations °",{vues[i][0]:np.degrees(z[2*NQ+5*i:2*NQ+5*i+3]).round(0).tolist()+z[2*NQ+5*i+3:2*NQ+5*i+5].round(1).tolist() for i in range(len(vues))}); print(z[:2*NQ].reshape(len(KT),len(KS),2).round(1).transpose(2,0,1))
np.savez(ICI+"oreille.npz",B=B,a=a,b=b,H=H,KT=KT,KS=KS,q=z[:2*NQ].reshape(len(KT),len(KS),2))
