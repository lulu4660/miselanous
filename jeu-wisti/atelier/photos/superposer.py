# superposer.py cameras : écrit la position de l'appareil de chaque photo pour essais/superpose.gd
# superposer.py A E … : planche « photo | jeu | moitié-moitié | contour du modèle sur la photo »
import os,sys,json,numpy as np
M=os.path.dirname(os.path.abspath(__file__))+"/"; S=M+"../out/"; os.makedirs(S,exist_ok=True)
CADRE={"A":("77b43284",(20,560,1320,1860)),"B":("88e8db90",(150,650,1449,1949)),"C":("11a0bd46",(180,300,1080,1200)),"D":("5daa0835",(480,640,1530,1690)),"E":("c2144c4f",(480,900,1280,1700)),"F":("1317c0da",(230,580,1230,1580)),"T":("3d44772d",(199,200,1449,1450)),"P":("7ce2c3f7",(400,150,1650,1400))}
def cameras():
    from scipy.spatial.transform import Rotation as Ro
    R=np.load(M+"cameras.npz"); C0=np.array([0,-3.6,3.8]); g=lambda v:[float(v[0]),float(v[2]),float(-v[1])]; o={}
    for v in R.files:
        c=R[v]; m=Ro.from_rotvec(c[:3]).as_matrix(); f,d=np.exp(c[5]),np.exp(c[6]); p=C0-m.T@np.array([0,d,0]); k=.05/(f*d)
        w=p-np.array([0,-3.703,3.794]); w/=np.linalg.norm(w); reg=[float(np.arctan2(w[0],-w[1])),float(np.arcsin(w[2]))]
        reg={"A":[-.12,-.05],"B":[.06,-.05],"C":[reg[0]*.4,.05],"D":[reg[0]*.4,.05],"P":[-.45,.05],"T":[-.45,.05]}.get(v,reg)     # là où il ne regarde pas l'appareil
        o[v]=dict(position=[p[0]/10,(p[2]+.152)/10,-p[1]/10],x=g(m[0]),y=g(m[2]),z=[-t for t in g(m[1])],taille=1000*k,decale=[-c[3]*100*k,c[4]*100*k],oreilles={"T":[.25,.35,1.]}.get(v,[0.,0.,0.]),regard=[max(-.27,min(.27,reg[0])),max(-.12,min(.24,reg[1]))],excitation={"C":.9,"D":.8,"E":.25,"T":.42}.get(v,0.))
    json.dump(o,open(S+"cameras.json","w"),indent=1)
def planche(noms,n=700):
    from PIL import Image,ImageOps; from scipy import ndimage as N
    U=os.environ["WISTI_PHOTOS"].rstrip("/")+"/"; L=[]; lum=lambda x:255*(x/255)**.62    # éclairci pour voir le noir
    for v in noms:
        f,b=CADRE[v]; p=ImageOps.exif_transpose(Image.open(U+f+"-image.jpg")).convert("RGB").crop(b).resize((n,n),Image.LANCZOS); g=Image.open(S+f"jeu_{v}.png").convert("RGB").resize((n,n),Image.LANCZOS)
        a=np.asarray(p).astype(float); h=np.asarray(g).astype(float); m=~((h[...,2]>h[...,0]+60)&(h[...,2]>110)); m=N.binary_opening(m,iterations=2); bord=m^N.binary_erosion(m,iterations=2)
        pe=lum(a); o=pe.copy(); o[bord]=(255,60,40); mix=.5*pe+.5*lum(np.where(m[...,None],h,a)); mix[bord]=(255,60,40); L.append(np.concatenate([pe,lum(np.where(m[...,None],h,150)),mix,o],1))
    Image.fromarray(np.concatenate(L,0).clip(0,255).astype(np.uint8)).save(S+"calques.jpg",quality=88)
cameras() if sys.argv[1:]==["cameras"] else planche(sys.argv[1:])
