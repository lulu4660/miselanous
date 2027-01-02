"""Les touffes d'arbre (quatre : grandes feuilles, petites feuilles, en fleur, en fruit) faites de vrais rameaux -> decor/quartier/feuilles.png (1024).
Puis les plantes du quartier, reprises de maison/verdure.png et teintes -> decor/quartier/plantes.png. À lancer avant puis après verdure.py : python3 planches.py touffes|plantes"""
import math,os,sys; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W); import feuilles as V
from scipy.ndimage import distance_transform_edt as dist
Q=W+"../../decor/quartier/"
def borde(im,cote):
    """Réduit, et prolonge les tons sous le transparent pour que les bords ne noircissent pas au loin."""
    a=np.clip(im[...,3],0,1); p=cv2.resize(im*np.dstack([a]*3+[np.ones_like(a)]),cote,interpolation=cv2.INTER_AREA); al=p[...,3]; c=p[...,:3]/np.maximum(al,.02)[...,None]; i=dist(~(al>.35),return_distances=False,return_indices=True); return np.dstack([c[i[0],i[1]],al])
def ecrit(nom,im): cv2.imwrite(nom,(np.clip(im,0,1)[...,[2,1,0,3]]*255+.5).astype(np.uint8),[cv2.IMWRITE_PNG_COMPRESSION,8]); print(os.path.basename(nom),im.shape)
def touffe(k,N=1024):
    """Des rameaux partis du cœur, du fond sombre au dessus clair ; leurs bouts dépassent, le jour passe entre eux."""
    rng=V.rng=np.random.default_rng(40+k); im=np.zeros((N,N,4),np.float32); V.ESPECE[0]=("LeafSet024","LeafSet005","LeafSet024","LeafSet022")[k]; l0=(76,50,54,70)[k]; larg=(.74,.60,.66,.42)[k]; n=(88,124,84,98)[k]; fl=[]
    for i in range(n):
        z=i/n; im[...,0]*=1-.016*(im[...,3]>0); a=rng.uniform(0,2*math.pi); loin=math.sqrt(rng.random())*(.70-.25*z); x0,y0=N/2+math.cos(a)*(loin*.34-.07)*N,N/2+math.sin(a)*(loin*.34-.07)*N; b=a+rng.normal(0,.60); lon=N*rng.uniform(.14,.25)*(1-.2*z)
        m=rng.normal(0,.5); ton=float(np.clip(.20+.30*z+.34*rng.random()-.16*math.sin(a)*loin-.10*(rng.random()<.25),.05,.95)); u=np.linspace(0,1,9); X=x0+np.cos(b+m*u)*lon*u; Y=y0+np.sin(b+m*u)*lon*u+lon*.10*u*u; V.courbe(im,X,Y,3.2*(1-.7*u),np.full(9,ton*.45),.15)
        nf=int((7,9,7,9)[k]); cote=1
        for j in range(nf+1):
            v=(j+1)/(nf+1); q=min(int(v*8),7); d=math.atan2(Y[q+1]-Y[q],X[q+1]-X[q]); cote=-cote; l=l0*rng.uniform(.72,1.12)*(1-.25*abs(v-.5)); xx,yy=np.interp(v*.98,u,X),np.interp(v*.98,u,Y); an=d+(cote*rng.uniform(.55,1.15) if j<nf else 0)
            if not(l*.9<xx+math.cos(an)*l<N-4 and 0<yy<N) and not(4<xx+math.cos(an)*l<N-4 and 4<yy+math.sin(an)*l<N-4): continue
            V.feuille(im,xx,yy,an,l,l*larg*rng.uniform(.75,1.05),float(np.clip(ton*rng.uniform(.85,1.18)-.09*math.sin(an),.04,.97)),1.25,.46,float(np.clip(rng.beta(2.2,2.2)*.75+.25*ton,.02,.98)))
            if k==2 and i>18 and j%2==0: fl.append((i,xx+rng.normal(0,9),yy+rng.normal(0,9),ton))
        if k==2:
            for _,x,y,t in [f for f in fl if f[0]==i]:
                for _ in range(2):
                    xx,yy=x+rng.normal(0,18),y+rng.normal(0,18); r=rng.uniform(20,27); d=rng.uniform(0,6.28); ap=rng.uniform(.65,1)
                    if not(r+3<xx<N-r-3 and r+3<yy<N-r-3): continue
                    for p in range(5): e=d+p*1.2566; V.petale(im,xx,yy,math.atan2(math.sin(e)*ap,math.cos(e)),r*math.hypot(math.cos(e),math.sin(e)*ap),r*.98,float(np.clip(.50+.45*t-.08*math.sin(e),0,1)),0.,.25,.25)
                    V.boule(im,xx,yy,r*.20,r*.17,0,(.5,1,1)); [V.boule(im,xx+math.cos(e)*r*.34,yy+math.sin(e)*r*.30,2.6,2.6,0,(.8,1,1)) for e in rng.uniform(0,6.28,6)]
        if k==3 and i in(40,54,66,77,87,94): V.boule(im,N/2+math.cos(i*2.4)*N*.25,N/2+math.sin(i*2.4)*N*.24,37,35,0,(.62,1,1))
    im[...,0]=np.where(im[...,3]>0,.15+.85*im[...,0],im[...,0]); return borde(im,(512,512))
def brins(g,haut,n=46,fin=1.):
    """Une touffe d'herbe de bord de chemin : des brins fins, partis d'un pied serré, qui retombent ; le jour passe entre eux."""
    V.rng=rng=np.random.default_rng(g); H,L=2048,1024; im=np.zeros((H,L,4),np.float32)
    for i in range(n):
        z=i/n; x=L*(.5+rng.normal(0,.085)); d=rng.normal(0,1)*.9; h=H*haut*rng.uniform(.42,1.)*(1-.10*abs(d)); u=np.linspace(0,1,14); f=np.sign(d)*rng.uniform(.0,.42)*h*.30; X=x+d*L*.115*u+f*u**2.6; Y=H-6-h*(u-.10*abs(d)*u**3); X=np.clip(X,16,L-16)
        e=rng.uniform(8,13.5)*fin; E=e*np.minimum(1,.55+u*2)*(1-u**2.6)+.6; t=rng.uniform(.34,.66)+.18*z; V.courbe(im,X,Y,E,np.clip(t*(.30+.95*u**.7),0,1),.42)
    return borde(im,(256,512))
if sys.argv[1]=="touffes":
    T=[touffe(k) for k in range(4)]; ecrit(Q+"feuilles.png",np.vstack([np.hstack(T[:2]),np.hstack(T[2:])]))
if sys.argv[1]=="plantes":      # les mêmes plantes que la maison, aux couleurs du quartier
    lit=lambda f:cv2.imread(f,cv2.IMREAD_UNCHANGED)[...,[2,1,0,3]].astype(np.float32)/255; v=lit(W+"../../maison/verdure.png"); lin=lambda h:(np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255)**2.2
    CASES=eval(next(l for l in open(W+"../maison/verdure.py") if l.startswith("CASES="))[6:])
    def teint(nom,vert,fl="#FFFFFF",co="#E8B22A"):
        k=CASES.index(nom) if isinstance(nom,str) else 0; y,x=512*(1+k//8),256*(k%8); q=v[y:y+512,x:x+256] if isinstance(nom,str) else nom; t=q[...,:1]; g=lin(vert); s=lambda a,b:np.clip((t-a)/(b-a),0,1)**2*(3-2*np.clip((t-a)/(b-a),0,1))
        c=g*np.array((.26,.30,.30))*(1-s(.05,.5))+g*s(.05,.5); c=c*(1-.85*s(.45,.95))+.85*s(.45,.95)*(g*np.array((1.62,1.52,1.30))+np.array((.035,.030,.008))); f=(lin(fl)*(1-q[...,2:3])+lin(co)*q[...,2:3])*(.35+.80*t); m=s(0,1)*0+np.clip((q[...,1:2]-.3)/.4,0,1); return np.dstack([np.clip(c*(1-m)+f*m,0,1)**(1/2.2),q[...,3]])
    L=[(brins(5,.80),"#6F8A3A"),(brins(6,.95,38,.9),"#6B8A3C"),("graminee","#7C8C48","#B8A468"),("marguerite","#6A8A3E","#F4F2EA","#E0A81E"),("cosmos","#6A8A3E","#D0301C","#2A1A18"),("lavande","#75896A","#7A66B4"),("cosmos","#6A8A3E","#E9BE24","#B9791A"),(brins(9,.74,34,.85),"#8F8148"),
       ("tournesol","#5E8038","#EFA91C","#4A2C18"),("rose_tremiere","#587A3A","#CF5F80","#E9CF74"),("salade","#86A648"),("carotte","#5F8638","#D8702A"),("tomate","#557A36","#C2301C","#9A7448"),("roseau","#6F8644","#6A4226"),("menthe","#6C9268","#CFC0E6"),("geranium","#5B8238","#CC2C26","#E8B04A")]
    ecrit(Q+"plantes.png",np.vstack([np.hstack([teint(*c) for c in L[i:i+8]]) for i in(0,8)]))
