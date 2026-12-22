# déplie les deux iris de la photo prise à la lumière du jour, bien centrés sur la pupille
import os,numpy as np; from PIL import Image,ImageOps; from scipy import ndimage as N; from scipy.optimize import least_squares; from scipy.spatial.transform import Rotation as Ro
M=os.path.dirname(os.path.abspath(__file__))+"/"; U=os.environ["WISTI_PHOTOS"].rstrip("/")+"/"; S=512
im=np.asarray(ImageOps.exif_transpose(Image.open(U+"77b43284-image.jpg")).convert("RGB")).astype(float); X0,Y0,K=20,560,1.3   # cadrage du calage
c=np.load(M+"cameras.npz")["A"]; R=Ro.from_rotvec(c[:3]); C0=np.array([0,-3.6,3.8]); f,d=np.exp(c[5]),np.exp(c[6]); e=np.load(M+"../src/eye.npz"); r=float(e["r"])
def px(p): q=R.apply(np.atleast_2d(p)-C0); s=f*d/(d+q[:,1]); return np.c_[X0+K*(500+c[3]*100+s*q[:,0]),Y0+K*(500+c[4]*100-s*q[:,2])]
gy,gx=np.mgrid[0:S,0:S]; p=np.stack([1-2*(gx+.5)/S,1-2*(gy+.5)/S],-1).reshape(-1,2); rr=np.hypot(*p.T); out=[]   # même sens que l'œil du jeu
for nom,sg,pup in(("gauche",1,(829.,1400.)),("droit",-1,(398.5,1367.5))):
    ce=(e["c"]-[0,0,.152])*[sg,1,1]; dirv=lambda a:np.array([np.sin(a[0])*np.cos(a[1]),-np.cos(a[0])*np.cos(a[1]),np.sin(a[1])])
    a=least_squares(lambda a:(px(ce+r*dirv(a))[0]-pup),[.1*sg,0]).x; ez=dirv(a); ey=np.array([0,0,1.])-ez*ez[2]; ey/=np.linalg.norm(ey); ex=np.cross(ey,ez)
    q=ce+r*(p[:,:1]*ex+p[:,1:]*ey+np.sqrt(np.clip(1-rr**2,0,1))[:,None]*ez); xy=px(q); t=np.stack([N.map_coordinates(im[...,i],[xy[:,1],xy[:,0]],order=1) for i in range(3)],-1); t[rr>.98]=0
    print(nom,"regard",np.degrees(a).round(1),"rayon de l'œil en pixels",round(float(np.linalg.norm(px(ce+r*ex)[0]-px(ce)[0])))); out.append(t.reshape(S,S,3))
np.save(M+"../out/iris_brut.npy",np.array(out))
