# efface la pupille et le reflet des iris : le jeu les redessine
import os,numpy as np; from PIL import Image; from scipy import ndimage as N
M=os.path.dirname(os.path.abspath(__file__))+"/"; a=np.load(M+"../out/iris_brut.npy"); S=512; o=[]; rng=np.random.default_rng(3); nr,na=256,1024
def flou(x,s): return np.stack([N.gaussian_filter(x[...,i],s,mode=("nearest","wrap")) for i in range(3)],-1)
for j,(c,(cx,cy)) in enumerate(zip(a,((300,242),(210,238)))):
    l=c.mean(2); sat=c[...,0]-c[...,2]; ok=(sat>48)&(l>92); ok=N.binary_opening(ok,iterations=2); k,n=N.label(ok); ok=k==np.argmax(np.bincount(k.ravel())[1:])+1; ok=N.binary_erosion(N.binary_fill_holes(ok)&(l>85)&(sat>40),iterations=9)
    r,t=np.mgrid[0:nr,0:na]; t=t/na*2*np.pi; x=cx+r*np.cos(t); y=cy+r*np.sin(t)
    p=np.stack([N.map_coordinates(c[...,i],[y,x],order=1,mode="constant") for i in range(3)],-1); w=N.map_coordinates(ok.astype(float),[y,x],order=1,mode="constant")>.95; w[:34]=False
    med=np.median(p[w],0); q=p/med
    # lumière générale retirée, marbrures gardées
    W=w.astype(float); bas=flou(q*W[...,None],(26,60))/np.maximum(N.gaussian_filter(W,(26,60),mode=("nearest","wrap")),1e-3)[...,None]; det=np.where(w[...,None],q/np.maximum(bas.mean(2,keepdims=True),.2),0)
    # le reste de l'anneau est rempli avec des morceaux de la partie visible, raccordés en douceur
    tot=np.zeros((nr,na,3)); acc=np.zeros((nr,na)); dist=N.distance_transform_edt(np.pad(w,((1,1),(0,0)),mode="constant"))[1:-1]; po0=np.clip(dist/22,0,1)
    dec=[(0,0,1)]+[(int(s_),int(d_),f_) for f_ in(1,-1) for d_ in(0,24,-24,48,-48) for s_ in rng.permutation(np.arange(40,na,61))]
    for s_,d_,f_ in dec:
        q_=np.roll(det[:,::f_],s_,1); g_=np.roll(po0[:,::f_],s_,1); q_=np.roll(q_,d_,0); g_=np.roll(g_,d_,0).copy()
        if d_>0: g_[:d_]=0
        if d_<0: g_[d_:]=0
        k_=g_*(1-np.clip(acc,0,1))**2; tot+=q_*k_[...,None]; acc+=k_
        if acc.min()>.9: break
    tot=np.where(acc[...,None]>.02,tot/np.maximum(acc,.02)[...,None],1.); rr=np.arange(nr)[:,None,None]/205.
    coul=np.array([190,156,88.]); an=np.interp(rr,[.15,.35,.62,.85,1.05],[.80,.92,1.06,.98,.80]); te=np.stack([np.interp(rr[...,0],[.15,.45,.8],[1.05,1.0,1.0]),np.interp(rr[...,0],[.15,.45,.8],[.90,1.0,1.0]),np.interp(rr[...,0],[.15,.45,.8],[.72,.98,1.05])],-1)
    tot=np.clip(1+(tot-1)*1.45,.30,1.6)*coul*an*te
    gy,gx=np.mgrid[0:S,0:S]; dx,dy=gx+.5-S/2,gy+.5-S/2; R=np.hypot(dx,dy); T=(np.arctan2(dy,dx)%(2*np.pi))/(2*np.pi)*na; print("couleur",med.round(),"rempli",round(float((acc>.02).mean()),2))
    o.append(np.stack([N.map_coordinates(np.pad(tot[...,i],((0,0),(0,4)),mode="wrap"),[np.minimum(R,250),T],order=1) for i in range(3)],-1))
im=np.concatenate(o,1).clip(0,255).astype(np.uint8); Image.fromarray(im).save(M+"../../prive/iris.png")
