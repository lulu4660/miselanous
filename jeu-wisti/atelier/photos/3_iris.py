# déplie les deux iris de la photo de face
import json,os,struct,numpy as np; from PIL import Image,ImageOps; from scipy import ndimage as N; from scipy.spatial.transform import Rotation as Ro; from scipy.interpolate import LinearNDInterpolator
src=open(os.path.dirname(os.path.abspath(__file__))+"/2_peau.py").read().split("pr=[m for m")[0]; exec(src); S=512
im=np.asarray(ImageOps.exif_transpose(Image.open(U+"1317c0da-image.jpg")).convert("RGB").crop((230,580,1230,1580))).astype(float); z=np.load(M+"calage.npz"); C0=np.array([0,-3.6,3.8]); cc=z["c"][0]; R=Ro.from_rotvec(cc[:3])
gy,gx=np.mgrid[0:S,0:S]; u=np.stack([(gx+.5)/S,(gy+.5)/S],-1); out=[]
for nom in("L","R"):
    m=[m for m in J["meshes"] if m["name"].startswith("Oeil") and m["name"].split(".")[-1].startswith(nom) or m["name"] in("Oeil"+nom,"Oeil_"+nom)][0]; pr=m["primitives"][0]; g=acc(pr["attributes"]["POSITION"]).astype(float); uv=acc(pr["attributes"]["TEXCOORD_0"]).astype(float)
    V=np.stack([g[:,0]*10,-g[:,2]*10,g[:,1]*10-.152],1); ctr=V.mean(0); av=V[:,1]<np.median(V[:,1]); P=LinearNDInterpolator(uv[av],V[av])(u.reshape(-1,2)); bon=np.isfinite(P[:,0]); P[~bon]=ctr
    q=R.apply(P-C0); f,d=np.exp(cc[5]),np.exp(cc[6]); s=f*d/(d+q[:,1]); px=500+cc[3]*100+s*q[:,0]; py=500+cc[4]*100-s*q[:,2]; c=np.stack([N.map_coordinates(im[...,i],[py,px],order=1) for i in range(3)],-1).reshape(S,S,3); c[~bon.reshape(S,S)]=0
    print(nom,m["name"],"centre px",px.reshape(S,S)[S//2,S//2].round(),py.reshape(S,S)[S//2,S//2].round()); out.append(c)
np.save(M+"../out/iris_brut.npy",np.array(out))
