# Range ce qui a été cuit dans jeu-wisti/decor, au format du jeu. Lumières gardées en racine carrée de (valeur / 8).
import json,os,shutil,struct,numpy as np; from PIL import Image; from scipy.ndimage import distance_transform_edt,gaussian_filter,median_filter
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/cuit/"; D=W+"../../decor/"; os.makedirs(D,exist_ok=True); f=lambda n:np.load(O+n+".npy").astype(np.float32)
srgb=lambda a:np.where(a<.0031308,a*12.92,1.055*np.clip(a,1e-9,None)**(1/2.4)-.055); u8=lambda a:(np.clip(a,0,1)*255+.5).astype(np.uint8)
a=f("atlas"); Image.fromarray(np.dstack([u8(srgb(a[...,:3])),u8(a[...,3])])).save(D+"meubles.png")
def lit(n):      # sous le tapis il fait noir : on y prolonge la lumière d'à côté, sinon le noir déborde
    a=f(n)[...,:3]
    if n.startswith("sol"): t=a.shape[0]; y,x=np.mgrid[0:t,0:t]; X=(x+.5)/t*4.8-2.4; Y=2.0-(y+.5)/t*4.6; i=distance_transform_edt((abs(X)<.93)&(Y>-.77)&(Y<.81),return_distances=False,return_indices=True); a=a[i[0],i[1]]
    return a
for n in("sol","tapis"):
    a=lit(n); a=np.dstack([gaussian_filter(median_filter(a[...,k],3,mode="nearest"),1.6,mode="nearest") for k in range(3)]); print(n,a.mean((0,1)).round(3),a.max().round(2)); l=gaussian_filter(lit(n+"_lampe")[...,0],1.0,mode="nearest"); print(n,"lampe",l.max().round(2)); Image.fromarray(u8(np.dstack([np.sqrt(a/8),np.sqrt(l/8)]))).save(D+n+"_lumiere.png")      # transparence = la lampe seule
a=f("jardin")[...,:3]; Image.fromarray(u8(np.sqrt(a/8))).save(D+"jardin.png")
a=f("pano")[...,:3]; a=a.reshape(256,2,512,2,3).mean((1,3)); m=a.max(-1); e=np.ceil(np.log2(np.maximum(m,1e-9))); r=np.dstack([np.clip(a/2.**e[...,None]*256,0,255).astype(np.uint8),(e+128).astype(np.uint8)])
Image.fromarray(u8(np.sqrt(a/8))).save(D+"reflet.png")      # la pièce telle que le parquet ciré la reflète
open(D+"salon.hdr","wb").write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y 256 +X 512\n"+r.tobytes()); print("panorama",a.mean((0,1)).round(3))
# la même pièce floutée, pour le reflet le long des poils : à gauche fenêtre encore lisible, à droite clarté large (projection en octaèdre)
b=a.reshape(64,4,128,4,3).mean((1,3)); v,u=np.meshgrid((np.arange(64)+.5)/64*np.pi,(np.arange(128)+.5)/128*2*np.pi,indexing="ij"); L=np.stack([np.sin(v)*np.sin(u),np.cos(v),-np.sin(v)*np.cos(u)],-1).reshape(-1,3); w=np.sin(v).ravel(); b=b.reshape(-1,3); T=64; q=((np.arange(T)+.5)/T*2-1); x,z=np.meshgrid(q,q); y=1-abs(x)-abs(z); k=y<0; x2=np.where(k,(1-abs(z))*np.sign(x),x); z2=np.where(k,(1-abs(x))*np.sign(z),z); d=np.stack([x2,y,z2],-1).reshape(-1,3); d/=np.linalg.norm(d,axis=1,keepdims=True); c=np.clip(d@L.T,0,1); r=[]
for e in(26,2.5): p_=c**e*w; r.append(((p_@b)/p_.sum(1,keepdims=True)).reshape(T,T,3))
print("salle",r[0].max((0,1)).round(2),r[1].max((0,1)).round(2),r[1].min((0,1)).round(2)); Image.fromarray(u8(np.sqrt(np.concatenate(r,1)/8))).save(D+"salle.png")
shutil.copy(O+"ombres.glb",D)
# le bord de la porte, collé à la source, éblouissait : la clarté est arrondie au-dessus de 0,9 (les lampes gardent la leur)
b=bytearray(open(O+"decor.glb","rb").read()); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); base=28+n; TY={5123:np.uint16,5121:np.uint8,5126:np.float32}
def vue(k,c): q=j["accessors"][k]; v=j["bufferViews"][q["bufferView"]]; return np.frombuffer(b,TY[q["componentType"]],q["count"]*c,base+v.get("byteOffset",0)+q.get("byteOffset",0)).reshape(-1,c)
for o in j["nodes"]:
    nom,m=o["name"],j["meshes"][o["mesh"]]
    p=m["primitives"][0]["attributes"]; c=vue(p["COLOR_0"],4 if j["accessors"][p["COLOR_0"]]["type"]=="VEC4" else 3); t=vue(p["TEXCOORD_0"],2); x=np.iinfo(c.dtype).max; l=(c[:,:3]/x)**2*8; u,v=(2+.875)/4,(3+.5)/4      # case des matières unies, bande « lueur »
    lampe=(np.abs(t[:,0]-u)<.02)&((np.abs(t[:,1]-v)<.02)|(np.abs(1-t[:,1]-v)<.02))&(nom=="Meubles")
    y=l.max(1,keepdims=True); z=np.where(y>.9,.9+1.1*(1-np.exp(-(y-.9)/1.1)),y); l2=np.where(lampe[:,None],l,l*z/np.maximum(y,1e-6)); print(nom,"lampes",lampe.sum(),"max",l[~lampe].max().round(2),"->",l2[~lampe].max().round(2)); c[:,:3]=(np.sqrt(l2/8)*x+.5).astype(c.dtype)
open(D+"decor.glb","wb").write(b)
P=W+"../out/ph/"
for s,d,t in(("painted_plaster_wall/Diffuse.jpg","platre.jpg",1024),("herringbone_parquet/Diffuse.jpg","parquet.jpg",1024),("herringbone_parquet/nor_gl.jpg","parquet_relief.jpg",1024),("herringbone_parquet/Rough.jpg","parquet_brillant.jpg",512)): Image.open(P+s).convert("L" if "Rough" in s else "RGB").resize((t,t),Image.LANCZOS).save(D+d,quality=90)
print({x:os.path.getsize(D+x)//1024 for x in sorted(os.listdir(D)) if not x.endswith(".import")})
