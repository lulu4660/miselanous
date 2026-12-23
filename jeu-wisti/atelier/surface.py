# La peau du chat lue dans le GLB : tirer des points dessus, puis suivre le sens du poil.
import json,struct,numpy as np; from scipy.spatial import cKDTree
T_={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; N_={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
def nrm(x): return x/np.maximum(np.linalg.norm(x,axis=1),1e-9)[:,None]
class Surface:
    def __init__(s,chemin,graines=1200000,alea=11,bouge=None):      # bouge : retouche des sommets avant tout calcul
        s.rng=np.random.default_rng(alea); b=open(chemin,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; s.J=json.loads(b[20:20+n]); s.D=b[28+n:]
        s.mi=[i for i,m in enumerate(s.J["meshes"]) if m["name"].startswith("Wisti")][0]; pr=s.J["meshes"][s.mi]["primitives"][0]; A=s.A={k:s.acc(v) for k,v in pr["attributes"].items()}; F=s.acc(pr["indices"]).reshape(-1,3).astype(int)
        s.V0=A["POSITION"].astype(float); s.V=V=s.V0 if bouge is None else bouge(s); s.Nm=A["NORMAL"].astype(float); s.Fl=A["TANGENT"][:,:3].astype(float); s.U=A["TEXCOORD_0"].astype(float); s.C=A["COLOR_0"].astype(float)/65535; s.K=A["TEXCOORD_1"].astype(float); s.Lg=s.C[:,2]*.020; s.Nue=s.C[:,3]
        e1,e2=V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]; nx=np.cross(e1,e2); ar=np.linalg.norm(nx,axis=1)/2; ok=ar>1e-12; s.F=F=F[ok]; e1=e1[ok];e2=e2[ok]; s.e1,s.e2,s.ar=e1,e2,ar[ok]; s.fn=nrm(nx[ok]); s.cf=V[F].mean(1)
        d11=(e1*e1).sum(1);d12=(e1*e2).sum(1);d22=(e2*e2).sum(1);dt=np.maximum(d11*d22-d12**2,1e-24); s.g1=(d22[:,None]*e1-d12[:,None]*e2)/dt[:,None]; s.g2=(d11[:,None]*e2-d12[:,None]*e1)/dt[:,None]
        s.ts,s.Ps=s.tire(graines,s.ar+1e-9); s.arbre=cKDTree(s.Ps)
        kf=nrm(s.rng.normal(size=(26,3)))*s.rng.uniform(40,300,26)[:,None]; s.kf,s.ph=kf,s.rng.uniform(0,6.28,26)
    def acc(s,i): a=s.J["accessors"][i]; v=s.J["bufferViews"][a["bufferView"]]; k=N_[a["type"]]; return np.frombuffer(s.D,T_[a["componentType"]],a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
    def tire(s,k,p):      # k points au hasard, selon la densité p de chaque triangle
        t=s.rng.choice(len(s.F),k,p=p/p.sum()); r=s.rng.random((k,2)); r=np.where(r.sum(1)[:,None]>1,1-r,r); return t,s.V[s.F[t,0]]+s.e1[t]*r[:,:1]+s.e2[t]*r[:,1:]
    def bary(s,t,p): q=p-s.V[s.F[t,0]]; a=np.clip((q*s.g1[t]).sum(1),-.05,1.05); c=np.clip((q*s.g2[t]).sum(1),-.05,1.05); return np.stack([1-a-c,a,c],1)
    def itp(s,X,t,w): return np.einsum("ij,ij...->i...",w,X[s.F[t]])
    def face(s,X): return X[s.F].mean(1)
    def onde(s,p): return (np.sin(p@s.kf.T+s.ph)*(90/np.linalg.norm(s.kf,axis=1))**.5).sum(1)/4.   # ondulation continue du pelage
    def trace(s,t,p,L,pas,biais):      # suit la peau dans le sens du poil : triangles, points, directions, normales
        o=[]
        for k in range(pas+1):
            w=s.bary(t,p); nn=nrm(s.itp(s.Nm,t,w)); d=s.itp(s.Fl,t,w); d=nrm(d-nn*(d*nn).sum(1)[:,None]); an=biais+.05*s.onde(p); d=d*np.cos(an)[:,None]+np.cross(nn,d)*np.sin(an)[:,None]; o.append((t,p,d,nn))
            if k<pas: q=p+d*(L/pas)[:,None]; i=s.arbre.query(q,workers=-1)[1]; t=s.ts[i]; p=q-s.fn[t]*((q-s.Ps[i])*s.fn[t]).sum(1)[:,None]
        return o
