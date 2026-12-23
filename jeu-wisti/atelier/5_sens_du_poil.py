# remplace les tangentes du GLB par le sens du poil (indépendant des UV)
import json,struct,bouche,numpy as np; from scipy.spatial import cKDTree
import os; W=os.path.dirname(os.path.abspath(__file__))+"/"; G=W+"../modeles/wisti.glb"
b=bytearray(open(G,"rb").read()); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); o0=20+n+8
def acc(i,k):
    a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; o=o0+v.get("byteOffset",0)+a.get("byteOffset",0); assert a["componentType"]==5126 and "byteStride" not in v; return o,a["count"],np.frombuffer(bytes(b[o:o+a["count"]*k*4]),"<f4").reshape(-1,k).copy()
f=np.load(W+"out/flux.npz"); T=cKDTree(f["P"])
for m in J["meshes"]:
    if not m["name"].startswith("Wisti"): continue
    for p in m["primitives"]:
        A=p["attributes"]; _,c,P=acc(A["POSITION"],3); _,_,N=acc(A["NORMAL"],3); d,i=T.query(np.stack([P[:,0],-P[:,2],P[:,1]],1)); D=f["D"][i]; D=np.stack([D[:,0],D[:,2],-D[:,1]],1)
        D-=N*(D*N).sum(1)[:,None]; D/=np.maximum(np.linalg.norm(D,axis=1),1e-6)[:,None]; o,_,_=acc(A["TANGENT"],4)
        b[o:o+c*16]=np.c_[D,np.ones(c)].astype("<f4").tobytes(); print("flux",c,"écart max",d.max())
        # l'intérieur de la bouche : peau nue (COLOR.a), UV2.x = -1, dans l'ombre
        z=np.load(W+"out/chair.npz",allow_pickle=True); V=z["V"].astype(float); w,po=bouche.machoire(V,np.array([(q[0],q[i],q[i+1]) for q in z["F"] for i in range(1,len(q)-1)])); dv,iv=cKDTree(V*.1).query(np.stack([P[:,0],-P[:,2],P[:,1]],1)); dedans=po[iv]&(dv<2e-5)
        def edite(nom,k,colonne,x):
            a=J["accessors"][A[nom]]; v=J["bufferViews"][a["bufferView"]]; o=o0+v.get("byteOffset",0)+a.get("byteOffset",0); ty,un={5126:("<f4",1.),5123:("<u2",65535.)}[a["componentType"]]; X=np.frombuffer(bytes(b[o:o+c*k*np.dtype(ty).itemsize]),ty).reshape(-1,k).copy(); X[dedans,colonne]=x*un; b[o:o+X.nbytes]=X.tobytes()
        edite("COLOR_0",4,3,1.); edite("TEXCOORD_1",2,0,-1.); print("bouche",int(dedans.sum()))
open(G,"wb").write(b)
