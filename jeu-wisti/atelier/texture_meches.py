# textures/meches.png : 7 mèches de poils fins. R = teinte du poil, V = relief en travers du poil, B = profondeur dans la mèche, A = présence
import os,numpy as np; from PIL import Image
rng=np.random.default_rng(8); NC,CW,H,K=8,192,512,3; w,h=CW*K,H*2; at=np.zeros((h//2,NC*CW,4),np.float32)
for c in range(NC-1):
    im=np.zeros((h,w,4),np.float32); y=np.arange(h)/h; nb=rng.integers(26,32); pointes=rng.uniform(.25,.75,2)
    for k in range(nb):
        prof=k/(nb-1); x0=.09+.82*(((k*7)%nb)+rng.uniform(.2,.8))/nb; x1=x0+(pointes[np.argmin(abs(pointes-x0))]-x0)*rng.uniform(.15,.60)+rng.normal(0,.03); fin=rng.uniform(.66,1.) if k>2 else 1.
        xc=x0+(x1-x0)*y**1.7+.012*np.sin(y*rng.uniform(3,8)+rng.uniform(0,6)); ep=rng.uniform(.0145,.0235)*(.75+.25*prof); r=ep*np.clip((1-(y/fin)**2.2),0,1)**.6*np.clip(y/.05+.35,0,1); t=rng.random()
        X=(np.arange(w)+.5)/w; d=(X[None]-xc[:,None])/np.maximum(r[:,None],1e-5); m=(np.abs(d)<1)&(r[:,None]>.0015); im[m]=np.stack([np.full(m.sum(),t),(.5+.5*d[m]),np.full(m.sum(),.25+.75*prof),np.ones(m.sum())],1)
    q=im.reshape(H,2,CW,K,4).transpose(0,2,1,3,4).reshape(H,CW,2*K,4); a=q[...,3].mean(2); v=(q[...,:3]*q[...,3:]).sum(2)/np.maximum(q[...,3].sum(2),1e-6)[...,None]
    # la couleur déborde dans les vides : pas de liseré dans les versions réduites
    from scipy.ndimage import distance_transform_edt as edt
    i=edt(a<.05,return_distances=False,return_indices=True); v=v[i[0],i[1]]; at[:,c*CW:(c+1)*CW]=np.concatenate([v,a[...,None]],-1)
at[:,(NC-1)*CW:]=(.5,.5,1,1); Image.fromarray((at*255+.5).clip(0,255).astype(np.uint8)).save(os.path.dirname(os.path.abspath(__file__))+"/../textures/meches.png"); print("présence moyenne",at[:,:(NC-1)*CW,3].mean().round(2))
