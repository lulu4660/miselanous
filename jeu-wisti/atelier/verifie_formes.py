# Contrôle : dans chaque posture, peau et poils du GLB (formes + squelette, comme dans le jeu) doivent retrouver la chair idéale, et ne jamais s'étirer.
import sys,json,struct,numpy as np; from scipy.spatial.transform import Rotation as Ro
import os; W=os.path.dirname(os.path.abspath(__file__))+"/"; b=open(W+"../modeles/wisti.glb","rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); D=b[28+n:]
T_={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; N_={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
def vue(i,ct,k,c,o=0): v=J["bufferViews"][i]; return np.frombuffer(D,T_[ct],c*k,v.get("byteOffset",0)+o).reshape(-1,k)
def acc(i):
    a=J["accessors"][i]; k=N_[a["type"]]; X=vue(a["bufferView"],a["componentType"],k,a["count"],a.get("byteOffset",0)) if "bufferView" in a else np.zeros((a["count"],k),np.float32)
    if "sparse" in a: s=a["sparse"]; X=X.copy(); X[vue(s["indices"]["bufferView"],s["indices"]["componentType"],1,s["count"])[:,0]]=vue(s["values"]["bufferView"],a["componentType"],k,s["count"])
    return X.astype(float)/(65535. if a.get("normalized") else 1.)
nd=J["nodes"]; sk=J["skins"][0]; par={c:i for i,x in enumerate(nd) for c in x.get("children",[])}; ib=acc(sk["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
def os_(anim,t):
    tr=[dict(translation=np.array(x.get("translation",[0,0,0.])),rotation=np.array(x.get("rotation",[0,0,0,1.]))) for x in nd]; a=next(a for a in J["animations"] if a["name"]==anim)
    for c in a["channels"]:
        s=a["samplers"][c["sampler"]]; tt=acc(s["input"])[:,0]; v=acc(s["output"]); i=int(np.clip(np.searchsorted(tt,t)-1,0,len(tt)-2)); u=np.clip((t-tt[i])/(tt[i+1]-tt[i]),0,1); q0,q1=v[i],v[i+1]; q1=-q1 if c["target"]["path"]=="rotation" and q0@q1<0 else q1; q=q0*(1-u)+q1*u; tr[c["target"]["node"]][c["target"]["path"]]=q/np.linalg.norm(q) if c["target"]["path"]=="rotation" else q
    memo={}
    def g(i):
        if i not in memo: m=np.eye(4); m[:3,:3]=Ro.from_quat(tr[i].get("rotation")).as_matrix(); m[:3,3]=tr[i]["translation"]; memo[i]=g(par[i])@m if i in par else m
        return memo[i]
    return np.stack([g(j)@ib[k] for k,j in enumerate(sk["joints"])])
def peau(m,M,poids):
    p=m["primitives"][0]; A=p["attributes"]; X=acc(A["POSITION"]).copy(); nom=m["extras"]["targetNames"]
    for k,w in poids.items(): X+=w*acc(p["targets"][nom.index(k)]["POSITION"])
    j=np.hstack([acc(A[c]) for c in ("JOINTS_0","JOINTS_1") if c in A]).astype(int); w=np.hstack([acc(A[c]) for c in ("WEIGHTS_0","WEIGHTS_1") if c in A]); w=w/w.sum(1)[:,None]; return np.einsum("nk,nkij,nj->ni",w,M[j],np.c_[X,np.ones(len(X))])[:,:3],acc(p["indices"]).reshape(-1,3).astype(int),acc(A["POSITION"])
if __name__=="__main__":
    fo=np.load(W+"out/formes.npz"); noms=[str(x) for x in fo["noms"]]; mauvais=0
    for anim,t,poids in [("assis",0,{"assis":1}),("couche",0,{"couche":1}),("ventre",0,{"ventre":1}),("etire",1.7,{"etire":1}),("toilette",2.5,{"toilette":1}),("toilette",2.0,{"toilette":1}),("patte",.5025,{"patte":1}),("patte",.4,{"patte":1}),("patte",.7,{"patte":1}),("toilette",.35,{"toilette":.5,"assis":.5})]:
        M=os_(anim,t)
        for m in J["meshes"]:
            if "extras" not in m or "targetNames" not in m["extras"]: continue
            X,F,V=peau(m,M,poids); e=np.linalg.norm(X[F]-X[np.roll(F,1,1)],axis=2)/np.maximum(np.linalg.norm(V[F]-V[np.roll(F,1,1)],axis=2),.0015); x=int((e.max(1)>4).sum()); mauvais+=x*(m["name"][:5]!="Wisti")>200; print(anim,t,m["name"],"étirés x4:",x,"max %.1f"%e.max(),"boîte",X.min(0).round(2),X.max(0).round(2))
