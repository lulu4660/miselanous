# Feuilles et rideaux : chaque point garde combien il reçoit de chaque lumière (ciel, soleil d'or, matin, midi, lampes) ; leurs couleurs viennent en jouant, avec l'heure.
# decor/vives.glb : COLOR = racine de (ciel, or, matin, midi) / 8, deuxième UV = (racine de lampes / 8, 0) ; out/teintes.npz : la couleur moyenne de chacune.
import json,struct,os,numpy as np; from scipy.spatial import cKDTree
W=os.path.dirname(os.path.abspath(__file__))+"/"; C=W+"../out/cuit/"; D=W+"../../decor/"; Q=("ciel","or","matin","midi","lampes")
b=open(C+"vives.glb","rb").read(); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); corps=bytearray(b[28+n:]); T={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}; K={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
def lis(i): a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; return np.frombuffer(bytes(corps),T[a["componentType"]],a["count"]*K[a["type"]],v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,K[a["type"]])
def ajoute(a,genre):
    while len(corps)%4: corps.append(0)
    j["bufferViews"].append(dict(buffer=0,byteOffset=len(corps),byteLength=a.nbytes,target=34962)); corps.extend(a.tobytes()); j["accessors"].append(dict(bufferView=len(j["bufferViews"])-1,componentType=5126,count=len(a),type=genre)); return len(j["accessors"])-1
V={}; lum=lambda a:a@np.array((.3,.59,.11))
for nom,e,tr in(("feuilles",.55,(1.0,1.0,.45)),("rideaux",.80,(1.0,.95,.86))):      # ce qui vient de derrière traverse la feuille, ou le voile
    h=np.load(C+nom+"_heures.npz"); o=np.load(C+nom+"_lum.npz"); m=lambda av,ar:np.nan_to_num(av+ar*e*np.array(tr)); d={q:m(*h[q]) for q in("ciel","lampes","matin","midi")}; d["or"]=np.maximum(m(o["avant"],o["arriere"])-d["ciel"],0); V[nom]=(cKDTree(h["co"]),d)
t={q:np.mean([(d[q]*lum(d[q])[:,None]).sum(0)/(lum(d[q])**2).sum() for _,d in V.values()],0) for q in Q}; np.savez(W+"../out/teintes.npz",**t); print("teintes",{q:t[q].round(2).tolist() for q in Q})
for me in j["meshes"]:
    nom="feuilles" if "Feuille" in me["name"] else "rideaux"; a,d=V[nom]
    for p in me["primitives"]:
        at=p["attributes"]; P=lis(at["POSITION"]); q,k=a.query(np.stack([P[:,0],-P[:,2],P[:,1]],1)); s=np.stack([np.sqrt(np.clip(lum(d[c])[k]/8,0,1)) for c in Q],1).astype(np.float32); print(nom,len(P),"écart",q.max().round(5),"moyennes",(s**2*8).mean(0).round(3))
        at["COLOR_0"]=ajoute(s[:,:4],"VEC4"); at["TEXCOORD_1"]=ajoute(np.c_[s[:,4],np.zeros(len(s),np.float32)],"VEC2")
j["buffers"][0]["byteLength"]=len(corps); t_=json.dumps(j,separators=(",",":")).encode(); t_+=b" "*(-len(t_)%4)
while len(corps)%4: corps.append(0)
open(D+"vives.glb","wb").write(struct.pack("<III",0x46546C67,2,28+len(t_)+len(corps))+struct.pack("<II",len(t_),0x4E4F534A)+t_+struct.pack("<II",len(corps),0x004E4942)+bytes(corps))
