# ses iris : la couleur et les dégradés de ses photos, rapportés au blanc de son poil ; les fibres fines sont redessinées en rayons (la photo n'est pas assez nette)
import json,sys,numpy as np; from PIL import Image; from scipy import ndimage as N
c=json.load(open("../cadres.json")); S=512; G=N.gaussian_filter; gy,gx=np.mgrid[0:S,0:S]; u=(gx+.5)/S*2-1; v=(gy+.5)/S*2-1; RR=np.hypot(u,v); BORD=.80; lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.maximum(a,1e-9)**(1/2.4)-.055)
# centre et rayon de l'iris (droit, gauche), et le blanc de son poil juste à côté (joue, liste)
OE={"haut":([(303,632,70),(655,664,68)],(505,560,40),.40),"face":([(348,566,59),(668,578,57)],(470,520,34),.60)}
tot=[np.zeros((S,S,3)),np.zeros((S,S,3))]; w=[np.zeros((S,S)),np.zeros((S,S))]; an=np.linspace(0,1,101); prof=np.zeros((101,3)); pw=np.zeros(101)
for n,(yeux,bl,po) in OE.items():
    im=lin(np.asarray(Image.open(f"../ph/{n}.jpg").convert("RGB")).astype(float)/255); x0,y0,x1,y1=c[n]; k=(x1-x0)/1000; X,Y,r=[int(q) for q in(x0+k*bl[0],y0+k*bl[1],k*bl[2])]; z=im[Y-r:Y+r,X-r:X+r].reshape(-1,3); lz=z.mean(1); blanc=np.median(z[lz>np.quantile(lz,.7)],0)
    for j,(x,y,r) in enumerate(yeux):
        p=[y0+k*(y+v*r/BORD),x0+k*(x+u*r/BORD)]; t=np.stack([N.map_coordinates(im[...,i],p,order=1) for i in range(3)],-1)/blanc
        l=t.mean(2); sat=(t[...,1]-t[...,2])/(l+.02); ok=(sat>.18)&(l>.05)&(RR<BORD-.03); ok=N.binary_erosion(N.binary_opening(ok,iterations=3),iterations=7); ok&=v>-.62
        print(n,j,ok.mean().round(3),(np.median(t[ok],0)).round(3)); ww=G(ok*1.,6)*ok*po; tot[j]+=t*ww[...,None]; w[j]+=ww
        i=np.clip((RR/BORD*100).astype(int),0,100); 
        for a in range(101):
            m=ok&(i==a)
            if m.sum()>60: prof[a]+=np.median(t[m],0)*po; pw[a]+=po
ok=pw>0; prof=np.stack([np.interp(np.arange(101),np.flatnonzero(ok),N.gaussian_filter1d(prof[ok,i]/pw[ok],3)) for i in range(3)],-1); print(prof[[35,50,65,80,95]].round(3))
A_=np.arctan2(v,u); R=RR*256; out=[]
def fibres(n,lon,g):
    b=np.random.default_rng(g).normal(0,1,(int(256/lon)+3,n)); b=N.gaussian_filter1d(b,.8,axis=1,mode="wrap"); b/=b.std(); to=A_+.03*np.sin(R/23.+g)+.008*np.sin(R/9+2.*g); return N.map_coordinates(b,[R/lon,(to/(2*np.pi)%1)*n],order=3,mode="grid-wrap")
CIB=np.array(json.loads(sys.argv[1])) if len(sys.argv)>1 else np.array([.295,.258,.050])
for j in(0,1):
    base=np.stack([np.interp(RR/BORD*100,np.arange(101),prof[:,i]) for i in range(3)],-1); q=tot[j]/np.maximum(w[j],1e-3)[...,None]
    e=np.stack([G((q[...,i]/base[...,i])*w[j],26) for i in range(3)],-1)/np.maximum(G(w[j],26),1e-3)[...,None]; a=np.clip(G(w[j],26)*4,0,1)[...,None]; e=1+(np.clip(e,.70,1.40)-1)*.55*a      # ses vrais dégradés : plus vert près de la pupille, doré en bas et au bord
    f=.50*fibres(150,60,53+j)+.42*fibres(300,42,63+j)+.30*fibres(520,30,73+j); f*=np.interp(R,[20,55,90,190,215],[.3,1.,1.15,.9,.5]); cr=np.clip(fibres(46,46,83+j)-1.05,0,1.2)*np.interp(R,[70,95,150,185],[0,1,.8,0])
    n=base*e*(1+.12*f-.17*cr)[...,None]; vert=np.exp(-((R-88-5*fibres(26,400,93+j))/15)**2)[...,None]; n=n*(1+vert*np.array([-.06,.03,.0])); n/=np.median(n[(RR<BORD*.9)&(RR>.4)],0); n*=CIB; n*=1-.72*(np.clip((RR/BORD-.80)/.20,0,1)**1.6)[...,None]
    out.append(srgb(np.clip(n/np.array([.87,1.13,1.40]),0,1))[:,::-1])      # l'ombreur teinte l'iris au dernier moment : on l'a retiré d'avance
im=np.concatenate([out[1],out[0]],1); Image.fromarray((im*255).clip(0,255).astype(np.uint8)).save("../bibou_iris.png")
