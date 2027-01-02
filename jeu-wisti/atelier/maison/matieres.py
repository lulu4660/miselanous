"""Le grain des meubles, dans une seule image qui se répète : R le fil du bois, V la trame du tissu, B l'osier, A la pierre -> maison/matieres.webp"""
import numpy as np,cv2,os
from revetements import bruit,JEU
N=1024; y,x=np.mgrid[0:N,0:N].astype(np.float32)+.5; n=lambda a,b,c:np.clip((a-b)/(c-b),0,1)
fil=.55*cv2.resize(bruit(N,40,1.0,1)[::1,:],(N,N)); r=np.random.default_rng(2)
a=np.pad(r.normal(size=(170,10)).astype(np.float32),((0,0),(3,3)),mode="wrap"); a=np.pad(a,((3,3),(0,0)),mode="wrap"); a=cv2.GaussianBlur(a,(0,0),sigmaX=1.0,sigmaY=.8); ky,kx=N/170,N/10; a=cv2.resize(a,None,fx=kx,fy=ky,interpolation=cv2.INTER_CUBIC); a=a[round(3*ky):round(3*ky)+N,round(3*kx):round(3*kx)+N]; a/=a.std(); g=bruit(N,5,1.2,3); bois=.5+.115*a+.05*g; bois-=.12*n(a,1.5,2.4)      # quelques veines franches
T=16; u,v=(x/N*64)%1,(y/N*64)%1; dessus=((np.floor(x/N*64)+np.floor(y/N*64))%2)<1; trame=np.where(dessus,np.sin(np.pi*v),np.sin(np.pi*u)); trame=.5+.42*(trame-.62)+.08*bruit(N,90,1,4)
# l'osier : des brins couchés qui passent dessus, dessous
c,l=np.floor(x/N*16),np.floor(y/N*32); fx,fy=(x/N*16)%1,(y/N*32)%1; passe=((c+l)%2)<1; brin=np.sin(np.pi*fy)**.7; osier=brin*np.where(passe,.55+.45*np.sin(np.pi*fx),.28+.20*np.cos(np.pi*fx)**2)+.05*bruit(N,60,1,5)
pierre=.5+.16*bruit(N,6,1.1,6)+.07*bruit(N,40,1,7); pierre-=.22*np.exp(-(bruit(N,5,1.3,8)/.06)**2)
im=np.stack([osier,trame,bois,pierre],-1); cv2.imwrite(JEU+"matieres.webp",(np.clip(im,0,1)*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,101]); print([round(float(im[...,i].mean()),2) for i in range(4)],os.path.getsize(JEU+"matieres.webp"))
