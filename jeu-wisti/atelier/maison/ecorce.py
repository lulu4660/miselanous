"""L'écorce et la vieille peinture -> maison/ecorce.webp, une image qui se répète, le fil à l'horizontale :
R le relief des plaques (0 au fond d'une crevasse), V sa pente d'un bord à l'autre, B de larges taches (mousse, lichen),
A là où la peinture s'écaille en premier (1). python3 ecorce.py"""
import os; import numpy as np,cv2
from scipy.spatial import cKDTree
N=1024; rng=np.random.default_rng(4); ICI=os.path.dirname(os.path.abspath(__file__))+"/"
fy,fx=np.meshgrid(np.fft.fftfreq(N)*N,np.fft.fftfreq(N)*N,indexing="ij")
def flou(ax,ay,pente=0.):
    """Un hasard doux qui se répète ; ax, ay : combien de bosses en large et en haut."""
    f=np.fft.fft2(rng.normal(size=(N,N)))*np.exp(-.5*((fx/ax)**2+(fy/ay)**2)); z=np.real(np.fft.ifft2(f)); return z/z.std()
def rang(z): r=np.empty(N*N); r[np.argsort(z,axis=None)]=np.linspace(0,1,N*N); return r.reshape(N,N)
Y,X=np.meshgrid(np.arange(N)/N,np.arange(N)/N,indexing="ij")
# des plaques étirées dans le sens du fil : les deux plus proches voisines d'un semis, sur une page qui se referme
n=150; p=rng.random((n,2)); E=np.array([.30,1.]); tous=np.concatenate([(p+[a,b])*E for a in(-1,0,1) for b in(-1,0,1)])
q=np.stack([X+.030*flou(5,7)+.008*flou(22,26),Y+.012*flou(6,5)+.0045*flou(18,30)],-1)*E
d,_=cKDTree(tous).query(q.reshape(-1,2),k=2); creve=((d[:,1]-d[:,0]).reshape(N,N))
relief=np.clip(creve/.022,0,1)**.7; fil=rang(flou(10,120)); fin=rang(flou(40,90))
haut=relief*(.66+.20*fil+.14*fin); haut=cv2.GaussianBlur(np.tile(haut,(3,3)),(0,0),1.6)[N:2*N,N:2*N]
pente=np.clip(.5+(np.roll(haut,-5,0)-np.roll(haut,5,0))*.9,0,1)
tache=rang(flou(7,6)+.45*flou(26,26))
ecaille=rang(1.0*flou(7,16)+.55*flou(20,44)+.16*flou(70,120))
im=np.dstack([tache,pente,haut,ecaille]); im=cv2.resize(im,(512,512),interpolation=cv2.INTER_AREA)
cv2.imwrite(ICI+"../../maison/ecorce.webp",(np.clip(im,0,1)*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,101])
