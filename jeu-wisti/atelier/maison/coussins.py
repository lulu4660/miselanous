"""Le relief de chaque coussin où un chat se couche : sa hauteur tous les 6 cm, mesurée sur la maille (maison/modeles/*.glb), notée dans
le catalogue (maison/meubles.json : places[].h, de combien il monte ou descend autour de y, remis au milieu ; n : combien de points en x et en z).
A lancer apres fait.catalogue()."""
import json,struct,sys,os; import numpy as np
ICI=os.path.dirname(os.path.abspath(__file__))+"/../../maison/"
TYPES={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
def lit(chemin):
    b=open(chemin,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); d=b[20+n+8:]
    def acc(k):
        a=j["accessors"][k]; v=j["bufferViews"][a["bufferView"]]; t=np.dtype(TYPES[a["componentType"]]); c=NB[a["type"]]
        o=v.get("byteOffset",0)+a.get("byteOffset",0); pas=v.get("byteStride",0) or t.itemsize*c
        x=np.ndarray((a["count"],c),t,d,o,(pas,t.itemsize)).astype(np.float64)
        return x/np.iinfo(t).max if a.get("normalized") else x
    T=[]
    for q in j["nodes"]:
        if "mesh" not in q: continue
        s=np.array(q.get("scale",[1,1,1])); t=np.array(q.get("translation",[0,0,0])); assert q.get("rotation",[0,0,0,1])[3]>0.999
        for p in j["meshes"][q["mesh"]]["primitives"]:
            P=acc(p["attributes"]["POSITION"])*s+t; T.append(P[acc(p["indices"]).astype(int).ravel()].reshape(-1,3,3))
    return np.concatenate(T)
def hauteurs(T,Q,bas,haut):
    a,b,c=T[:,0],T[:,1],T[:,2]; r=np.full(len(Q),np.nan)
    d=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]); ok=np.abs(d)>1e-10; a,b,c,d=a[ok],b[ok],c[ok],d[ok]
    for i,(x,z) in enumerate(Q):
        u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/d; v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/d
        k=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6); y=u*a[:,1]+v*b[:,1]+(1-u-v)*c[:,1]; y=y[k]; y=y[(y>bas)&(y<haut)]
        if len(y): r[i]=y.max()
    return r
def tout():
    R=json.load(open(ICI+"meubles.json")); dit=[]
    for i,f in R.items():
        P=[p for p in f["places"] if p["genre"]!="dur"]
        if not P: continue
        T=lit(ICI+"modeles/%s.glb"%i)
        for p in P:
            p.pop("h",None); p.pop("n",None); x0,z0,x1,z1=p["r"]; n=[max(2,int(round((x1-x0)/.06))+1),max(2,int(round((z1-z0)/.06))+1)]
            X,Z=np.meshgrid(np.linspace(x0,x1,n[0]),np.linspace(z0,z1,n[1])); h=hauteurs(T,np.c_[X.ravel(),Z.ravel()],p["y"]-.22,p["y"]+(.10 if p["genre"]=="mou" else .06))
            if np.isnan(h).mean()>.4: dit.append((i,"trou",round(float(np.isnan(h).mean()),2))); continue
            h=np.where(np.isnan(h),np.nanmedian(h),h).reshape(n[1],n[0])-p["y"]; m=float(np.median(h)); p["y"]=round(p["y"]+m,3); h=np.clip(h-m,-.05,.09) # au bord, le coussin s'arrete : ses pattes, non
            q=np.pad(h,1,mode="edge"); h=(4*q[1:-1,1:-1]+q[:-2,1:-1]+q[2:,1:-1]+q[1:-1,:-2]+q[1:-1,2:])/8 # ses coussinets ne sont pas des aiguilles
            for b in f["boites"]: # la boite qui porte ce coussin s'arrete a la meme hauteur que lui : c'est elle que son corps touche
                x,y,z,l,t,e=b["b"][:6]
                if l>=(x1-x0)/2-.03 and e>=(z1-z0)/2-.03 and abs(x-(x0+x1)/2)<l and abs(z-(z0+z1)/2)<e and .012<abs(y+t-p["y"])<.12:
                    haut=p["y"]; bas=y-t; b["b"][1]=round((haut+bas)/2,3); b["b"][4]=round((haut-bas)/2,3); dit.append((i,"boite",round(y+t-haut,3)))
            if np.abs(h).max()<.005: continue
            p["h"]=[round(float(v),3) for v in h.ravel()]; p["n"]=n; dit.append((i,round(m,3),round(float(h.min()),3),round(float(h.max()),3)))
    json.dump(R,open(ICI+"meubles.json","w"),ensure_ascii=False,separators=(",",":")); return dit
if __name__=="__main__":
    d=tout(); print(len(d)); print([x for x in d if x[1]=="trou" or x[1]=="boite" and abs(x[2])>.03])
