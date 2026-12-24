# pose3.py : le modèle assis comme dans le jeu, oreilles tournées comme sur chaque photo
from robe import *; from scipy.spatial.transform import Rotation as Ro
ECOUTE={"F":[0.,0.,0.],"T":[.25,.35,1.]}      # tour de l'oreille gauche, de la droite, puis dressées (0 à 1)
PAUP={"F":.08,"T":-.10}; PA=[.56,1.]
AVANT,DEDANS=-.20,.12
def poids(f,mesh="Wisti"):
    J,lit=glb(f); m=[m for m in J["meshes"] if m["name"]==mesh][0]; a=m["primitives"][0]["attributes"]; s=J["skins"][0]; NO=[J["nodes"][k]["name"] for k in s["joints"]]; B=lit(s["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1); W=[];Jo=[]
    for t in"01":
        if "WEIGHTS_"+t in a: x=lit(a["WEIGHTS_"+t]); W.append(x/(np.iinfo(x.dtype).max if x.dtype.kind=="u" else 1.)); Jo.append(lit(a["JOINTS_"+t]))
    W=np.hstack(W).astype(float); W/=W.sum(1)[:,None]; return NO,B,W,np.hstack(Jo).astype(int)
def roule(t): c,s=np.cos(t),np.sin(t); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def matrices(S,v,ec=None):      # une matrice 3x4 par point
    NO,B,W,Jo=S; ec=ec or ECOUTE[v]; D=json.load(open(f"pose/os_{v}.json")); G=np.array([np.array(D[k]).reshape(3,4) if k in D else np.eye(4)[:3] for k in NO])
    for c,t,sg in zip("LR",ec,(1,-1)): i=NO.index("oreille."+c); o=np.linalg.inv(B[i])[:3,3]; A=roule(sg*t)@Ro.from_euler("XZ",[AVANT*ec[2],sg*DEDANS*ec[2]]).as_matrix(); G[i]=np.c_[A,o-A@o]
    f=PAUP.get(v,.06)
    for c,sg in(("L",-1),("R",1)):
        ss=lambda x,p,q:(lambda t:t*t*(3-2*t))(min(max((x-p)/(q-p),0),1)); part=PA[0]+(.56-PA[0])*ss(f,.20,.75) if f>0 else .72; ro=.32*f*(PA[1]+(1-PA[1])*ss(f,.25,.80)) if f>0 else .32*f
        for nom,a in(("paupH.",-f*part),("paupB.",f*(1.28-part))): i=NO.index(nom+c); o=np.linalg.inv(B[i]); Rb=o[:3,:3]; A=Rb@Ro.from_euler("Y",sg*ro).as_matrix()@Ro.from_euler("X",a).as_matrix()@np.linalg.inv(Rb); G[i]=np.c_[A,o[:3,3]-A@o[:3,3]]
    return np.einsum("nk,nkij->nij",W,G[Jo])
def assis(M,S,v,ec=None):
    m=dict(M["Wisti"]); G=matrices(S,v,ec); m["P"]=np.einsum("nij,nj->ni",G[:,:,:3],m["P"])+G[:,:,3]; m["N"]=np.einsum("nij,nj->ni",G[:,:,:3],m["N"]); m["G"]=G; return {**M,"Wisti":m}
def silhouette(M,v,n=1000,att=None):
    zz=np.full((n,n),1e9); q=np.zeros((n,n),int); A=None
    for i,(nom,m) in enumerate(M.items()):
        x,y,z=vers_image(m["P"],v,n); a=att if nom=="Wisti" and att is not None else np.zeros((len(x),1 if att is None else att.shape[1])); t,im=trace(x,y,z,m["I"],a.astype(float),n); A=im if A is None else A; k=t<zz; zz[k]=t[k]; q[k]=1 if nom=="Wisti" else 2; A[k]=im[k]
    return zz,q,A
