# projette les photos de Wisti sur la tête du modèle -> prive/source/peau.png (RVB sRGB, A = confiance). Le résultat va dans prive/, que Git ignore.
import json,os,struct,sys,numpy as np; from PIL import Image,ImageOps; from scipy import ndimage as N; from scipy.spatial.transform import Rotation as Ro
M=os.path.dirname(os.path.abspath(__file__))+"/"; U=os.environ["WISTI_PHOTOS"].rstrip("/")+"/"; G=M+"../out/realiste.glb"; os.makedirs(M+"../../prive/source",exist_ok=True); open(M+"../../prive/source/.gdignore","w").close(); TX=4096
b=open(G,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); D=b[28+n:]
T_={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; N_={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
def acc(i): a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; k=N_[a["type"]]; return np.frombuffer(D,T_[a["componentType"]],a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
pr=[m for m in J["meshes"] if m["name"].startswith("Wisti")][0]["primitives"][0]; A={k:acc(v) for k,v in pr["attributes"].items()}; F=acc(pr["indices"]).reshape(-1,3).astype(int)
g=A["POSITION"].astype(float); V=np.stack([g[:,0]*10,-g[:,2]*10,g[:,1]*10-.152],1); g=A["NORMAL"].astype(float); Nm=np.stack([g[:,0],-g[:,2],g[:,1]],1); UV=A["TEXCOORD_0"].astype(float)
# --- position 3D de chaque point de la texture de la tête
pos=np.zeros((TX,TX,3),np.float32); nor=np.zeros((TX,TX,3),np.float32); ok=np.zeros((TX,TX),bool)
c=V[F].mean(1); T=F[(c[:,1]<-2.35)&(c[:,2]>2.45)]
# paupières (1 = haut, -1 = bas) : cachées sur les photos, elles prennent le pelage voisin de l'œil
os_=[J["nodes"][i]["name"] for i in J["skins"][0]["joints"]]; lv=np.array([1. if "paupH" in o else -1. if "paupB" in o else 0. for o in os_]); lv=(lv[A["JOINTS_0"].astype(int)]*(A["WEIGHTS_0"]>.5)).sum(1); pau=np.zeros((TX,TX),np.float32)
for t in T:
    q=UV[t]*TX-.5; x0,y0=np.floor(q.min(0)-1).astype(int); x1,y1=np.ceil(q.max(0)+1).astype(int); x0,y0=max(x0,0),max(y0,0); X,Y=np.meshgrid(np.arange(x0,min(x1,TX-1)+1),np.arange(y0,min(y1,TX-1)+1))
    d=(q[1,1]-q[2,1])*(q[0,0]-q[2,0])+(q[2,0]-q[1,0])*(q[0,1]-q[2,1])
    if abs(d)<1e-9: continue
    a=((q[1,1]-q[2,1])*(X-q[2,0])+(q[2,0]-q[1,0])*(Y-q[2,1]))/d; e=((q[2,1]-q[0,1])*(X-q[2,0])+(q[0,0]-q[2,0])*(Y-q[2,1]))/d; f=1-a-e; m=(a>-.06)&(e>-.06)&(f>-.06)
    w=np.stack([a[m],e[m],f[m]],1); yy,xx=Y[m],X[m]; pos[yy,xx]=w@V[t]; nor[yy,xx]=w@Nm[t]; ok[yy,xx]=True; pau[yy,xx]=lv[t[0]]
P=pos[ok].astype(float); Q=nor[ok].astype(float); Q/=np.maximum(np.linalg.norm(Q,axis=1),1e-9)[:,None]; print("texels",len(P))
E_=dict(np.load(M+"../src/eye.npz")); E_["c"]=E_["c"]-[0,0,.152];  # même repère que V
L=pau[ok]; Lp=L!=0; cote=np.where(P[:,0]>0,1.,-1.); q=(P*np.stack([cote,cote*0+1,cote*0+1],1)-E_["c"])[Lp]; r_=float(E_["r"]); Ti=float(E_["TILT"]); uT=np.cos(Ti)*E_["up"]-np.sin(Ti)*E_["lat"]; lT=np.cos(Ti)*E_["lat"]+np.sin(Ti)*E_["up"]
la,ha,av=q@lT,q@uT*L[Lp],q@E_["f"]; hw_,hu_,hl_,ex_,ey_=E_['ouv']; bord=np.where(L[Lp]>0,hu_,hl_)*(1-np.clip(np.abs(np.arcsin(np.clip(la/r_,-1,1))+.02)/hw_,0,1)**ex_)**(1/ey_); recul=np.maximum(np.arctan2(ha,av)%(2*np.pi)-bord,0); recul=np.where(recul>3.5,0,recul)
Pp=P.copy(); Pp[Lp]=(E_["c"]+la[:,None]*lT+(L[Lp]*r_*(np.sin(bord)+.56+.80*recul))[:,None]*uT+.6*r_*E_["f"])*np.stack([cote,cote*0+1,cote*0+1],1)[Lp]; lisere=np.ones(len(P)); lisere[Lp]=.55+.85*np.clip(recul/.10,0,1); print("texels de paupière",Lp.sum())
z=np.load(M+"cameras.npz"); C0=np.array([0,-3.6,3.8])
lin=lambda x:np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4); srgb=lambda x:np.where(x<.0031308,x*12.92,1.055*np.maximum(x,1e-9)**(1/2.4)-.055)
def photo(f,box,k): im=ImageOps.exif_transpose(Image.open(U+f)).convert("RGB").crop(box); return lin(np.asarray(im).astype(float)/255),k
PH={"F":photo("1317c0da-image.jpg",(230,580,1230,1580),1.),"T":photo("3d44772d-image.jpg",(199,200,1449,1450),1.25),"A":photo("77b43284-image.jpg",(20,560,1320,1860),1.3),"B":photo("88e8db90-image.jpg",(150,650,1449,1949),1.299),"D":photo("5daa0835-image.jpg",(480,640,1530,1690),1.05),"E":photo("c2144c4f-image.jpg",(480,900,1280,1700),.8)}
S0={"F":92,"T":105,"A":122,"B":128,"D":112,"E":999}   # clarté au-delà de laquelle ce n'est plus le chat
MIN={"E":.42,"D":.30}   # on ne garde que ce qui fait bien face à l'appareil
ore=np.array([1. if "oreille" in o else 0. for o in os_]); ore=(ore[A["JOINTS_0"].astype(int)]*A["WEIGHTS_0"]).sum(1); Or=np.zeros((TX,TX),np.float32)
for t in T:
    q=UV[t]*TX-.5; x0,y0=np.maximum(np.floor(q.min(0)).astype(int),0); x1,y1=np.ceil(q.max(0)).astype(int)
    if ore[t].max()>.05: Or[y0:y1+1,x0:x1+1]=np.maximum(Or[y0:y1+1,x0:x1+1],ore[t].max())
Or=Or[ok]   # les oreilles bougent d'une photo à l'autre : elles ne viennent que des photos F et T
def vue(v,miroir):
    im,k=PH[v]; h,w,_=im.shape; cc=z[v]; R=Ro.from_rotvec(cc[:3]); X=Pp*[-1 if miroir else 1,1,1]; Y=Q*[-1 if miroir else 1,1,1]; q=R.apply(X-C0); f,d=np.exp(cc[5]),np.exp(cc[6]); s=f*d/(d+q[:,1]); px=(500+cc[3]*100+s*q[:,0])*k; py=(500+cc[4]*100-s*q[:,2])*k
    nq=R.apply(Y); vd=np.stack([-q[:,0],-(d+q[:,1]),-q[:,2]],1); vd/=np.linalg.norm(vd,axis=1)[:,None]; co=(nq*vd).sum(1)
    # visibilité : tampon de profondeur
    r=2.5; ix=(px/r).astype(int); iy=(py/r).astype(int); W=int(w/r)+1;H=int(h/r)+1; dans=(ix>=0)&(iy>=0)&(ix<W)&(iy<H); zb=np.full(H*W,1e9); vu=dans&~Lp; np.minimum.at(zb,iy[vu]*W+ix[vu],q[vu,1]); zb=N.minimum_filter(zb.reshape(H,W),3); vis=np.zeros(len(P)); vis[dans]=(q[dans,1]<zb[iy[dans],ix[dans]]+.10); vis[Lp]=1; co=np.where(Lp,.9,co)
    # masque du chat, sans les yeux ni le fond
    s8=srgb(im)*255; fl=N.gaussian_filter(s8,(2,2,0)); m=fl.max(2)<S0[v]; oeil=(fl[...,0]-fl[...,2]>34)&(fl[...,0]>70); oeil=N.binary_opening(oeil,iterations=2); oeil=N.binary_fill_holes(N.binary_closing(np.pad(oeil,40),iterations=int(14*k)))[40:-40,40:-40]; oeil=N.binary_dilation(oeil,iterations=int(19*k)); l,nn=N.label(N.binary_opening(m,iterations=4)); m=l==np.argmax(np.bincount(l.ravel())[1:])+1; m=N.binary_fill_holes(m); m2=N.binary_erosion(m,iterations=int(7*k)); conf=N.gaussian_filter(m2.astype(float),4*k)*m
    # on bouche les yeux et le bord avec la fourrure voisine
    bon=N.binary_erosion(m,iterations=3)&~oeil; idx=N.distance_transform_edt(~bon,return_indices=True)[1]; im2=im[idx[0],idx[1]]
    fo_=N.binary_dilation(~bon,iterations=1); lis=np.stack([N.gaussian_filter(im2[...,i],7*k) for i in range(3)],-1); fo_=N.gaussian_filter((~bon&m).astype(float),2*k)[...,None]; im2=im2*(1-fo_*.8)+lis*fo_*.8
    # l'éclairage figé de la photo est adouci : c'est la lumière du jeu qui doit bouger sur lui
    lum=N.gaussian_filter(im2.mean(2)*m,26*k)/np.maximum(N.gaussian_filter(m.astype(float),26*k),1e-3); med=np.median(lum[m]); im2=im2*np.clip((med*1.25/np.maximum(lum,1e-5)),.12,2.2)[...,None]**.30
    co_=np.stack([py,px]); col=np.stack([N.map_coordinates(im2[...,i],co_,order=1,mode="nearest") for i in range(3)],1); cf=N.map_coordinates(conf,co_,order=1,mode="constant")
    mi=MIN.get(v,.12); return col,np.clip((co-mi)/.75,0,1)**1.5*vis*cf*(1 if v in "FT" else 1-np.clip(Or*3,0,1))
Fc,Fw=vue("F",False); cen=np.clip((np.abs(P[:,0])-.10)/.18,0,1); cen=np.where(P[:,1]<-3.75,cen,1); num=Fc*(Fw**4)[:,None]; s=Fw**4; fort=Fw.copy()
# même exposition et même contraste que la photo de face, mesurés sur la zone vue par les deux
lf_=np.log(Fc+1e-3)
for v,mi_,po in(("T",0,.30),("T",1,.30),("E",0,.62),("A",0,.55),("E",1,.45),("A",1,.42),("B",0,.45),("B",1,.42),("D",0,.40),("D",1,.36)):
    C_,W_=vue(v,bool(mi_)); m=(Fw>.25)&(W_>.20)
    if m.sum()<20000: print(v,mi_,"trop peu de zone commune"); continue
    lc=np.log(C_+1e-3); a_,b_2=np.median(lf_[m],0),np.median(lc[m],0); k_=np.clip(np.std(lf_[m].mean(1))/np.std(lc[m].mean(1)),.6,1.25); C_=np.exp((lc-b_2)*k_+a_)-1e-3; y_=C_.mean(1,keepdims=True); C_=y_+(C_-y_)*.45+y_*(np.exp(a_)/np.exp(a_).mean()-1)*.55   # teinte ramenée à celle de la photo de face
    w_=W_*po*(cen if mi_ or v=="T" else 1); print(v,"miroir" if mi_ else "","commun",int(m.sum()),"contraste",round(float(k_),2),"apport",round(float((w_>fort).mean()),3)); fort=np.maximum(fort,w_); num+=C_*(w_**4)[:,None]; s+=w_**4
col=np.clip(num/np.maximum(s,1e-12)[:,None],0,1)
# son poil est mat, noir un peu brun : les reflets froids et les mèches qui brillent sur les photos viennent de la pièce, pas de lui
y_=col.mean(1,keepdims=True); med_=np.median(y_[s>0]); fort_=np.maximum(y_/med_,1e-4); fort_=np.where(fort_>1.25,1.25*(fort_/1.25)**.62,fort_); col=(y_+(col-y_)*.40)*np.array([1.05,.99,.95])*(fort_*med_/np.maximum(y_,1e-6))
col*=lisere[:,None]; al=np.clip(s**(1/4)/.08,0,1); al*=1-np.clip((3.42-P[:,2])/.15,0,1)*np.clip((P[:,1]+3.66)/.14,0,1); fondu=np.clip((-P[:,1]-2.70)/.90,0,1); al*=fondu*fondu*(3-2*fondu)*np.clip((P[:,2]-3.02-.10*np.clip((np.abs(P[:,0])-.2)/.3,0,1))/.20,0,1)
im=np.zeros((TX,TX,4)); im[ok,:3]=srgb(np.clip(col,0,1)); im[ok,3]=al
# déborde un peu autour des îlots pour éviter les coutures
idx=N.distance_transform_edt(~(ok&(im[...,3]>0)),return_distances=True,return_indices=True); dd,ii=idx; im2=im[ii[0],ii[1]]; im2[...,3]=np.where(ok,im[...,3],np.where(dd<12,im2[...,3],0)); im2[dd>60,:3]=0
im2[...,:3]*=(im2[...,3:]>0); Image.fromarray((im2*255+.5).astype(np.uint8)).save(M+"../../prive/source/peau.png"); print("couvert",(al>.5).mean().round(3),"niveau",np.percentile(srgb(col[al>.5]).mean(1)*255,[5,50,95]).round())
