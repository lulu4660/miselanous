"""Les matières du quartier, photographiées (vraies.py) : pavés, dalles, murs, tuiles, bois, chemins, terre, écorce, herbe.
python3 rue.py [noms] -> decor/quartier/*.png (1024 x 1024 ; A : le relief, pour que l'herbe pousse entre les pavés et que l'eau s'y pose).
Au sol, le soleil vient toujours du même côté (scripts/balade/quartier.gd, VERS) : le relief y prend donc sa vraie lumière ici, une fois pour toutes."""
import sys,os; import numpy as np,cv2; import vraies
D=os.path.dirname(os.path.abspath(__file__))+"/../../decor/quartier/"; N=1024; SOLEIL=-np.array([.52,-.60,1.0]); SOLEIL/=np.linalg.norm(SOLEIL)
def hauteur(s):
    """Le relief retrouvé d'après ses pentes (elles se répètent d'un bord à l'autre), 0 à 1."""
    h,l=s.shape[:2]; X=np.fft.fftfreq(l)[None]*2*np.pi; Y=np.fft.fftfreq(h)[:,None]*2*np.pi; d=X*X+Y*Y; d[0,0]=1; f=(-1j*X*np.fft.fft2(s[...,0])-1j*Y*np.fft.fft2(s[...,1]))/(d+4e-4); z=np.real(np.fft.ifft2(f)); a,b=np.percentile(z,(2,98)); return np.clip((z-a)/(b-a),0,1).astype(np.float32)
def sature(c,k): g=c@np.array([.3,.55,.15],np.float32); return g[...,None]+(c-g[...,None])*k
def matiere(nom,photo,metres,tours=1,teinte=(1,1,1),clair=.3,sat=1.,sol=True,relief=1.,tourne=False,creux=.35,contraste=1.):
    q,s,r,c=vraies.pose(photo,(N,N),metres,taille=metres/tours); h=hauteur(s)
    if tourne: c,h=np.rot90(c).copy(),np.rot90(h).copy(); s=np.rot90(s); s=np.stack([s[...,1],-s[...,0]],-1)
    c=sature(c,sat); g=c@np.array([.3,.55,.15],np.float32); m=g.mean(); c=c*(np.maximum(g,1e-4)/m)[...,None]**(contraste-1); c=c/ (c@np.array([.3,.55,.15],np.float32)).mean()*clair*np.array(teinte,np.float32)
    if sol: n=np.dstack([-s[...,0]*relief,np.ones((N,N)),-s[...,1]*relief]); n/=np.linalg.norm(n,axis=-1,keepdims=True); c=c*np.clip(1+.75*((n@SOLEIL)/SOLEIL[1]-1),.35,1.7)[...,None]
    c=c*(1-creux+creux*np.minimum(h*1.8,1))[...,None]; o=np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-6)**(1/2.4)-.055)
    cv2.imwrite(D+nom+".png",(np.clip(np.dstack([o[...,::-1],h]),0,1)*255+.5).astype(np.uint8)); return o
QUOI=dict(
 paves=("cobblestone_floor_08",2.,1,(1.06,1.,.90),.34,1.15),
 dalles=("stone_pathway",3.,1,(1.,.99,.98),.40,.62),
 terre=("grass_path_2",2.,1,(1.10,1.,.84),.36,.9),
 terreau=("brown_mud_leaves_01",2.,1,(1.,1.,1.),.105,.85),
 herbe=("Grass004",2.5,2,(1.,1.,1.),.16,1.),
 pierre=("castle_wall_slates",2.,1,(1.02,1.,.96),.33,.95,False),
 crepi=("painted_plaster_wall",3.,1,(1.,1.,1.),.74,.35,False,1.,False,.22),
 tuiles=("clay_roof_tiles_02",2.,1,(1.,1.06,1.10),.24,.86,False),
 bois=("weathered_planks",1.,1,(1.,1.,1.),.62,.35,False,1.,False,.5,.62),
 ecorce=("pine_bark",1.,1,(1.,1.06,1.12),.17,.55,False))
if __name__=="__main__":
    L=sys.argv[1:] or list(QUOI); W=np.zeros((800,2000,3))
    for i,n in enumerate(L): o=matiere(n,*QUOI[n]); W[i//5*400:i//5*400+395,i%5*400:i%5*400+395]=cv2.resize(np.clip(o,0,1).astype(np.float32),(395,395),interpolation=cv2.INTER_AREA)[...,::-1]
    if os.environ.get("VOIR"): cv2.imwrite(os.environ["VOIR"],(W*255).astype(np.uint8))
