# Ce que le poil et les yeux de Wisti reflètent dehors : le ciel peint, une ligne d'arbres et de toits, le sol doré.
import os,numpy as np,cv2
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../decor/quartier/"); L,H=1024,512
c=cv2.imread(D+"ciel.jpg").astype(np.float32)/255; c=np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)*1.9
haut=90-(np.arange(H)+.5)*180/H; v=np.clip((56-haut)/62*c.shape[0],0,c.shape[0]-1); u=(np.arange(L)+.5)/L*c.shape[1]
o=cv2.remap(cv2.GaussianBlur(c,(0,0),6),np.tile(u.astype(np.float32),(H,1)),np.tile(v.astype(np.float32)[:,None],(1,L)),cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
az=np.radians((np.arange(L)+.5)/L*360-180); hh=np.radians(haut)[:,None]; so=np.array([-.40723,.46988,-.78314])
d=np.stack([np.cos(hh)*np.sin(az),np.sin(hh)*np.ones(L),-np.cos(hh)*np.cos(az)],-1); s=np.clip(d@so,0,1)[...,None]; dore=np.array([.50,.80,1.0],np.float32)
o=o+dore*(s**12*.9+s**60*2.2)
r=np.random.default_rng(4); x=np.arange(L)/L*2*np.pi; ligne=9+sum(r.uniform(.6,3.2)*np.sin(k*x+r.uniform(0,6.3)) for k in(2,3,5,7,11,17))*.55
w=np.clip((ligne-haut[:,None])/1.6+.5,0,1)[...,None]; vert=np.array([.13,.30,.22],np.float32)*(1+.35*np.sin(x*23)[None,:,None]); o=o*(1-w)+vert*w
w=np.clip((-2-haut[:,None])/3+.5,0,1)[...,None]; sol=np.array([.34,.55,.58],np.float32)*(1+.25*np.cos(x*2)[None,:,None]); o=o*(1-w)+sol*w
cv2.imwrite(D+"autour.hdr",o.astype(np.float32)); print("autour",o.mean((0,1)).round(2),o.max().round(1))
