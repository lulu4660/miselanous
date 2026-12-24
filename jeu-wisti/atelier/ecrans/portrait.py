# Son portrait pour les cartes : python3 portrait.py dossier sortie.png   (noir.png et gris.png : le même Wisti du jeu sur deux fonds unis)
# Avec sa vraie robe, il va dans prive/portrait.png (jamais sur GitHub) ; sans, dans textures/ui/portrait.png.
import sys,cv2,numpy as np; D=sys.argv[1]
n,g=[cv2.imread(D+"/"+f).astype(np.float32)/255 for f in("noir.png","gris.png")]; fg=g[5,5].mean()-n[5,5].mean(); al=np.clip(1-(g-n).mean(-1)/fg,0,1); al[al<.03]=0; c=np.where(al[...,None]>.02,n/np.maximum(al,.02)[...,None],0)
y,x=np.where(al>.5); h=np.where((al>.5).sum(1)>30)[0][0]; H=n.shape[0]; cx=int(np.median(x[y<h+H*.35])); t=int(H*float(sys.argv[3]) if len(sys.argv)>3 else H*.72); y0=max(h-int(t*.04),0); x0=np.clip(cx-t//2,0,H-t)
c=c[y0:y0+t,x0:x0+t]; al=al[y0:y0+t,x0:x0+t]; l=c@np.array([.2,.5,.3],np.float32); c=np.clip(c*(1+.55*np.clip(.35-l,0,1)[...,None]),0,1); p=np.dstack([c*al[...,None],al]); p=cv2.resize(p,(420,420),interpolation=cv2.INTER_AREA); p[...,:3]/=np.maximum(p[...,3:],1e-3); cv2.imwrite(sys.argv[2],np.clip(p*255+.5,0,255).astype(np.uint8)); print(sys.argv[2],t,x0,y0)
