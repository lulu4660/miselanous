# chaque photo sans son éclairage : couleur du poil rapportée à celle du poil blanc sous la même lumière
import numpy as np, json; from PIL import Image; from scipy import ndimage as nd
C=json.load(open("../cadres.json")); L=[]
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def norm_flou(a,m,s): return fl(a*m,s)/(fl(m,s)+1e-6)
def fl(a,s):      # flou large : calculé en petit, puis agrandi
    k=max(1,int(s/6)); h=a.shape[0]//k*k; b=np.pad(a,((0,(-a.shape[0])%k),(0,(-a.shape[1])%k)),mode="edge"); q=b.reshape(b.shape[0]//k,k,b.shape[1]//k,k).mean((1,3)); q=nd.gaussian_filter(q,s/k); return np.asarray(Image.fromarray(q.astype(np.float32)).resize((b.shape[1],b.shape[0]),Image.BICUBIC))[:a.shape[0],:a.shape[1]]
for n in("face","haut","pain","assis","jour","loin"):
    c=C[n]; w=c[2]-c[0]; I=np.asarray(Image.open(f"../ph/{n}.jpg").convert("RGB").crop(c)).astype(np.float32)/255; W=int(1600*(1 if w>900 else .75 if w>600 else .5)); k=W/w
    I=np.asarray(Image.fromarray((I*255).astype(np.uint8)).resize((W,W),Image.LANCZOS)).astype(np.float32)/255; A=lin(I); t=nd.zoom(np.load(f"../masque_{n}.npz")["tete"].astype(np.float32),W/1000,order=1)[:W,:W]>.5; t=nd.binary_erosion(t,iterations=int(W*.008))
    if n=="loin": gy,gx=np.mgrid[:W,:W]/(W/1000); t=(gx>150)&(gx<860)&(gy>430)&(gy<985)
    l=A@np.array([.25,.6,.15]); s=(A.max(2)-A.min(2))/(A.max(2)+1e-4); g=W/1000; yy,xx=np.mgrid[:W,:W]/g
    zb_=(xx>120)&(xx<880)&(yy>380) if n=="loin" else (yy>330)
    # le blanc : bien plus clair que ce qui l'entoure
    bas=norm_flou(l,t.astype(np.float32),90*g); mb=t&(l>bas*.9)&(l>np.quantile(l[t],.35)); mb&=zb_
    ill=None
    for it in range(4):
        m=mb.astype(np.float32); f=[np.stack([norm_flou(A[...,j],m,q*g) for j in range(3)],-1) for q in(35,80,200)]; d=[fl(m,q*g)[...,None] for q in(35,80)]; p0=np.clip(d[0]/.25,0,1); p1=np.clip(d[1]/.12,0,1); ill=f[0]*p0+(1-p0)*(f[1]*p1+f[2]*(1-p1)); r=l/(ill@np.array([.25,.6,.15])+1e-5); mb=t&(r>.62)&(r<2.)&zb_
    if n=="loin":      # une seule valeur de blanc, prise à gauche et à droite de la truffe
        zz=t&(yy>600)&(yy<760)&(xx>380)&(xx<820)&(l>np.quantile(l[(yy>600)&(yy<760)&(xx>380)&(xx<820)],.55)); ill=np.broadcast_to(np.median(A[zz],0),A.shape); mb=zz
    R=np.clip(A/(ill+1e-5),0,9); r0=R@np.array([.25,.6,.15]); u=np.clip((r0-.10)/.5,0,1); rg=nd.gaussian_filter(u,16*g); ti_=max(3,int(7*g)); ou=nd.gaussian_filter(nd.grey_opening(r0,size=(ti_,ti_)),1.*g); far=np.clip((.32-rg)/.16,0,1); nr=r0*(1-far)+np.minimum(r0,ou)*far
    fo=nd.gaussian_filter(r0,9*g); bl_=np.clip((rg-.75)/.15,0,1); nr=nr*(1-bl_)+np.clip(nr,fo*.55,fo*1.07)*bl_; hors_=~(((yy<415)&(xx<305))|((yy<395)&(xx>685))); nr=np.where(hors_,nr,r0); R=R*(nr/(r0+1e-5))[...,None]; r=R@np.array([.25,.6,.15]); np.savez_compressed(f"../R_{n}.npz",R=R.astype(np.float16),W=W); print(n,W,"blanc",[round(float(np.quantile(r[mb],q)),2) for q in(.1,.5,.9)],"noir",[round(float(np.quantile(r[t&~mb],q)),3) for q in(.1,.5)])
    L.append((np.clip(np.where(t[...,None],R*.75,R*.3),0,1)**(1/2.2)*255).astype(np.uint8))
W=Image.new("RGB",(1800,1200)); [W.paste(Image.fromarray(a).resize((600,600),Image.LANCZOS),(i%3*600,i//3*600)) for i,a in enumerate(L)]; W.save("../R.png")
