# remplace les tangentes du GLB par le sens du poil (indépendant des UV)
import json,struct,numpy as np; from scipy.spatial import cKDTree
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
open(G,"wb").write(b)
