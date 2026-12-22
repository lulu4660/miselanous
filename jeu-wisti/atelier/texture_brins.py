# texture répétable des poils : R = hauteur du brin, G = teinte aléatoire, B = bruit doux
import os; import numpy as np; from PIL import Image; from scipy.spatial import cKDTree; from scipy.ndimage import gaussian_filter
rng=np.random.default_rng(3); S=512; n=92; g=(np.stack(np.meshgrid(np.arange(n),np.arange(n)),-1).reshape(-1,2)+.5+rng.uniform(-.42,.42,(n*n,2)))/n
q=np.concatenate([g+[i,j] for i in(-1,0,1) for j in(-1,0,1)]); h=np.tile(rng.beta(3,1.6,n*n)*.72+.28,9); c=np.tile(rng.random(n*n),9)
y,x=np.mgrid[0:S,0:S]; p=np.stack([(x+.5)/S,(y+.5)/S],-1).reshape(-1,2); d,i=cKDTree(q).query(p); d=d*n
R=np.clip(1-(d/.62)**1.6,0,1)*h[i]; R=R.reshape(S,S)/R.max(); C=c[i].reshape(S,S); B=gaussian_filter(rng.random((S,S)),14,mode="wrap"); B=(B-B.min())/(B.max()-B.min())
Image.fromarray((np.stack([R,C,B],-1)*255).astype(np.uint8)).save(os.path.join(os.path.dirname(os.path.abspath(__file__)),"../textures/brins.png")); print([ (R>t).mean().round(2) for t in(.1,.3,.5,.7,.9)])
