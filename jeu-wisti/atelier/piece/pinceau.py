# Le peintre : refait une image à la gouache, coup de pinceau par coup de pinceau, du plus large au plus fin.
# Chaque coup prend la couleur moyenne de ce qu'il couvre, suit la forme, et ne déborde jamais de son morceau d'objet.
import numpy as np,cv2; from numba import njit
def srgb(x): x=np.clip(x,0,None); return np.where(x<.0031308,x*12.92,1.055*np.power(x,1/2.4)-.055)
def lineaire(x): x=np.clip(x,0,None); return np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4)
def lisse1(rng,n,s): a=np.convolve(rng.normal(size=n+8*s),np.hanning(2*s+3),"same")[4*s:4*s+n]; return (a-a.mean())/(a.std()+1e-6)
def brosses(k=10,L=192,l=64,graine=5):
    """Empreintes de pinceau : (couverture, rayures des poils), le long de L, en travers de l."""
    rng=np.random.default_rng(graine); R=[]
    u=np.linspace(0,1,L)[:,None]; v=np.linspace(-1,1,l)[None]
    for i in range(k):
        poils=lisse1(rng,l,1)*.6+lisse1(rng,l,3)*.6; debut=.05+.035*lisse1(rng,l,2)[None]+.02*lisse1(rng,l,1)[None]; fin=.90+.05*lisse1(rng,l,2)[None]+.04*lisse1(rng,l,1)[None]
        bord=.90+.05*lisse1(rng,L,10)[:,None]; a=np.clip((u-debut)/.03,0,1)*np.clip((fin-u)/.05,0,1)*np.clip((bord-abs(v))/.10,0,1)
        sec=np.clip(1.25-np.clip((u-.45)/.55,0,1)*(.75+.5*poils[None]),0,1)      # le pinceau se vide : les poils se séparent
        ray=poils[None]*(.7+.5*u)+cv2.GaussianBlur(rng.normal(size=(L,l)),(0,0),2)*.8
        R.append(np.stack([a*sec,ray],-1))
    return np.array(R,np.float32)
@njit(cache=True,fastmath=True)
def _coups(toile,img,num,ang,ordre,R,longueur,B,opacite,seuil,dv,dt,ray,alea):
    H,W=num.shape; nb,BL,Bl,_=B.shape; faits=0
    for q in range(len(ordre)):
        y0,x0=ordre[q]; y=int(y0); x=int(x0)
        if y<0 or x<0 or y>=H or x>=W: continue
        n=num[y,x]
        if n<0: continue
        r=alea[q]; a=ang[y,x]+(r[0]-.5)*.5; c=np.cos(a); s=np.sin(a)
        if r[7]<.5: c=-c; s=-s
        # jusqu'où aller sans changer de couleur ni de morceau
        m0=img[y,x,0]; m1=img[y,x,1]; m2=img[y,x,2]; av=0.; ar=0.
        for sens in range(2):
            k=1.-2*sens; t=0.
            while t<longueur*.5:
                t+=R*.5; yy=int(y+s*t*k); xx=int(x+c*t*k)
                if yy<0 or xx<0 or yy>=H or xx>=W or num[yy,xx]!=n: break
                if abs(img[yy,xx,0]-m0)+abs(img[yy,xx,1]-m1)+abs(img[yy,xx,2]-m2)>seuil*3.2: break
            if sens==0: av=t
            else: ar=t
        lg=max(av+ar,R*1.7)+R*.9; cy=y+s*(av-ar)*.5; cx=x+c*(av-ar)*.5; hl=lg*.5; w=R*(.8+.4*r[1])
        # couleur moyenne sous le coup, et écart avec ce qui est déjà peint
        g0=g1=g2=e=0.; nn=0
        for i in range(-3,4):
            for j in range(-1,2):
                yy=int(cy+s*i/3.5*hl+c*j*.55*w); xx=int(cx+c*i/3.5*hl-s*j*.55*w)
                if yy<0 or xx<0 or yy>=H or xx>=W or num[yy,xx]!=n: continue
                g0+=img[yy,xx,0]; g1+=img[yy,xx,1]; g2+=img[yy,xx,2]; e+=abs(img[yy,xx,0]-toile[yy,xx,0])+abs(img[yy,xx,1]-toile[yy,xx,1])+abs(img[yy,xx,2]-toile[yy,xx,2]); nn+=1
        if nn<2 or e/nn<seuil: continue
        faits+=1; g0/=nn; g1/=nn; g2/=nn; v=1+dv*(r[2]-.5)*2; t=dt*(r[3]-.5)*2; t2=dt*(r[4]-.5)
        g0=g0*v+t*(.25+g0); g1=g1*v+t2*(.25+g1); g2=g2*v-t*(.25+g2); b=B[int(r[5]*nb)%nb]; op=opacite*(.75+.25*r[6])
        ex=abs(c)*hl+abs(s)*w+1; ey=abs(s)*hl+abs(c)*w+1
        for yy in range(max(0,int(cy-ey)),min(H,int(cy+ey)+2)):
            for xx in range(max(0,int(cx-ex)),min(W,int(cx+ex)+2)):
                if num[yy,xx]!=n: continue
                dx=xx-cx; dy=yy-cy; u=(dx*c+dy*s)/lg+.5; z=(-dx*s+dy*c)/(2*w)+.5
                if u<=0 or u>=1 or z<=0 or z>=1: continue
                fu=u*(BL-1); fz=z*(Bl-1); iu=int(fu); iz=int(fz); du=fu-iu; dz=fz-iz; i2=min(iu+1,BL-1); z2=min(iz+1,Bl-1)
                al=((b[iu,iz,0]*(1-du)+b[i2,iz,0]*du)*(1-dz)+(b[iu,z2,0]*(1-du)+b[i2,z2,0]*du)*dz)*op
                if al<=.004: continue
                p=1+ray*((b[iu,iz,1]*(1-du)+b[i2,iz,1]*du)*(1-dz)+(b[iu,z2,1]*(1-du)+b[i2,z2,1]*du)*dz)
                toile[yy,xx,0]+=(g0*p-toile[yy,xx,0])*al; toile[yy,xx,1]+=(g1*p-toile[yy,xx,1])*al; toile[yy,xx,2]+=(g2*p-toile[yy,xx,2])*al
    return faits
def sens(img,num,sigma,defaut):
    """Direction de chaque coup : le long des contours s'il y en a, sinon la direction du morceau."""
    H,W=num.shape; f=max(1,int(sigma/3)); g=cv2.resize(img@np.array((.3,.59,.11),np.float32),(W//f,H//f),interpolation=cv2.INTER_AREA); gx=cv2.Sobel(g,cv2.CV_32F,1,0,ksize=3); gy=cv2.Sobel(g,cv2.CV_32F,0,1,ksize=3); s=sigma/f
    a,b,c=[cv2.GaussianBlur(q,(0,0),s) for q in(gx*gx,gx*gy,gy*gy)]; d=cv2.resize(defaut.astype(np.float32),(W//f,H//f),interpolation=cv2.INTER_NEAREST); e=1.5e-4
    # moyenne en angle double : contour contre direction par défaut
    C=(c-a)+e*np.cos(2*d); S=-2*b+e*np.sin(2*d); return cv2.resize(.5*np.arctan2(S,C),(W,H),interpolation=cv2.INTER_NEAREST).astype(np.float32)
def peint(img,num,couches,defaut=None,graine=1,fond=None,vague=.35,dit=False):
    """img affichée (0..1, H×L×3), num : morceau de chaque point (-1 vide). couches : (rayon, longueur, opacité, seuil, écart de clarté, écart de teinte, rayures)."""
    rng=np.random.default_rng(graine); H,W=num.shape; img=img.astype(np.float32); num=num.astype(np.int32); B=brosses(); toile=(img if fond is None else fond).astype(np.float32).copy()
    if defaut is None: defaut=np.zeros((H,W),np.float32)
    v=cv2.resize(cv2.GaussianBlur(rng.normal(size=(H//32+2,W//32+2)).astype(np.float32),(0,0),2.2),(W,H),interpolation=cv2.INTER_CUBIC); defaut=defaut+v/v.std()*vague
    for R,lg,op,se,dv,dt,ra in couches:
        ang=sens(img,num,max(2.,R),defaut); pas=R*.95; yy,xx=np.mgrid[0:H:pas,0:W:pas]; o=np.stack([yy.ravel(),xx.ravel()],1)+rng.uniform(-.6,.6,(yy.size,2))*pas; o=o[(o>=0).all(1)&(o[:,0]<H)&(o[:,1]<W)]; o=o[num[o[:,0].astype(int),o[:,1].astype(int)]>=0]; o=o[rng.permutation(len(o))].astype(np.float32)
        n=_coups(toile,img,num,ang,o,float(R),float(lg*R),B,float(op),float(se),float(dv),float(dt),float(ra),rng.random((len(o),8),np.float32))
        if dit: print("   pinceau",R,":",n,"coups",flush=True)
    return toile
def bouche(img,plein):
    """Étend la peinture autour de chaque morceau, pour qu'aucun bord vide ne se voie de loin."""
    from scipy.ndimage import distance_transform_edt as d
    i=d(~plein,return_distances=False,return_indices=True); return img[i[0],i[1]]
@njit(cache=True)
def remplit(uv,val,H,W):
    """Numéro de morceau de chaque point de l'image, d'après les triangles dépliés."""
    r=-np.ones((H,W),np.int32)
    for k in range(len(uv)):
        a=uv[k]; x=a[:,0]*W-.5; y=(1-a[:,1])*H-.5; d=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0])
        if abs(d)<1e-9: continue
        for j in range(max(0,int(y.min())-1),min(H,int(y.max())+3)):
            for i in range(max(0,int(x.min())-1),min(W,int(x.max())+3)):
                w1=((i-x[0])*(y[2]-y[0])-(x[2]-x[0])*(j-y[0]))/d; w2=((x[1]-x[0])*(j-y[0])-(i-x[0])*(y[1]-y[0]))/d; w0=1-w1-w2; e=-.75/max(1.,np.sqrt(abs(d)))
                if w0>=e and w1>=e and w2>=e: r[j,i]=val[k]
    return r
def crayon(img,seg,ep,force,graine=3,teinte=(.62,.52,.62),bruit=9):
    """Un trait de crayon le long des arêtes : la pression change, la main tremble."""
    H,W=img.shape[:2]; rng=np.random.default_rng(graine); m=np.zeros((H,W),np.uint8); p=seg.copy(); p[:,[0,2]]*=W; p[:,[1,3]]=(1-p[:,[1,3]])*H; p=np.round((p-.5)*16).astype(int)
    for a,b,c,d in p: cv2.line(m,(int(a),int(b)),(int(c),int(d)),255,ep,cv2.LINE_AA,4)
    g=cv2.resize(cv2.GaussianBlur(rng.normal(size=(H//bruit+2,W//bruit+2)).astype(np.float32),(0,0),1.2),(W,H)); g=np.clip(.72+g/g.std()*.30,.15,1); a=(cv2.GaussianBlur(m,(0,0),.6).astype(np.float32)/255*g*force)[...,None]
    l=img@np.array((.3,.59,.11),np.float32); return img*(1-a)+(img*np.array(teinte,np.float32)*.80)*a
