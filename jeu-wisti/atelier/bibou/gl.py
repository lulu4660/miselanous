# lecture du modèle, peau posée, petit rendu logiciel
import json,struct,numpy as np
from numba import njit,prange
from pathlib import Path
R=str(Path(__file__).resolve().parents[2])+"/"
T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
class Glb:
    def __init__(s,f=R+"modeles/wisti.glb"):
        b=open(f,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; s.J=json.loads(b[20:20+n]); s.B=b[28+n:]
    def lit(s,i):
        a=s.J["accessors"][i]; k=NB[a["type"]]
        if "bufferView" in a:
            v=s.J["bufferViews"][a["bufferView"]]; r=np.frombuffer(s.B,T[a["componentType"]],a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k).copy()
        else: r=np.zeros((a["count"],k),T[a["componentType"]])
        if "sparse" in a:
            q=a["sparse"]; g=lambda c,t,m:np.frombuffer(s.B,t,q["count"]*m,s.J["bufferViews"][q[c]["bufferView"]].get("byteOffset",0)+q[c].get("byteOffset",0)); r[g("indices",T[q["indices"]["componentType"]],1)]=g("values",T[a["componentType"]],k).reshape(-1,k)
        return r[:,0] if k==1 else r
    def prim(s,nom): return next(m for m in s.J["meshes"] if m["name"]==nom)["primitives"][0]
    def at(s,nom,a): return s.lit(s.prim(nom)["attributes"][a])
    def tri(s,nom): return s.lit(s.prim(nom)["indices"]).reshape(-1,3).astype(np.int64)
    def os(s): return [s.J["nodes"][k]["name"] for k in s.J["skins"][0]["joints"]]
    def binds(s): return s.lit(s.J["skins"][0]["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    def poids(s,nom):
        a=s.prim(nom)["attributes"]; f=lambda x:x/(np.iinfo(x.dtype).max if x.dtype.kind=="u" else 1.); q=[c for c in"01" if "WEIGHTS_"+c in a]
        return np.concatenate([f(s.lit(a["WEIGHTS_"+c])) for c in q],1),np.concatenate([s.lit(a["JOINTS_"+c]) for c in q],1).astype(int)
    def forme(s,nom,k):
        p=s.prim(nom); return s.lit(p["targets"][k]["POSITION"])
    def noms_formes(s,nom): return next(m for m in s.J["meshes"] if m["name"]==nom)["extras"]["targetNames"]
@njit(parallel=False,cache=True)
def raster(P,Z,I,w,h):
    zb=np.full((h,w),1e9); idt=np.full((h,w),-1); ba=np.zeros((h,w,3))
    for k in range(len(I)):
        a,b,c=I[k]; x0,y0=P[a]; x1,y1=P[b]; x2,y2=P[c]
        if Z[a]<=0 or Z[b]<=0 or Z[c]<=0: continue
        d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(d)<1e-12: continue
        for y in range(max(0,int(np.ceil(min(y0,y1,y2)-.5))),min(h-1,int(np.floor(max(y0,y1,y2)-.5)))+1):
            for x in range(max(0,int(np.ceil(min(x0,x1,x2)-.5))),min(w-1,int(np.floor(max(x0,x1,x2)-.5)))+1):
                X,Y=x+.5,y+.5; u=((X-x0)*(y2-y0)-(x2-x0)*(Y-y0))/d; v=((x1-x0)*(Y-y0)-(X-x0)*(y1-y0))/d
                if u<0 or v<0 or u+v>1: continue
                z=Z[a]*(1-u-v)+Z[b]*u+Z[c]*v
                if z<zb[y,x]: zb[y,x]=z; idt[y,x]=k; ba[y,x,0]=1-u-v; ba[y,x,1]=u; ba[y,x,2]=v
    return zb,idt,ba
def normales(P,I):
    u=np.unique((P*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); f=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); n=np.stack([np.bincount(u[I].T.ravel(),np.tile(f[:,j],3),u.max()+1) for j in range(3)],1)[u]; return n/np.maximum(np.linalg.norm(n,axis=1),1e-15)[:,None]
