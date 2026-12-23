# efface la pupille, les cils et les reflets des iris (le jeu les recrée en relief) et complète ce que la paupière cachait
import os,numpy as np; from PIL import Image; from scipy import ndimage as N
M=os.path.dirname(os.path.abspath(__file__))+"/"; a=np.load(M+"../out/iris_brut.npy"); S=512; BORD=.74*256
gy,gx=np.mgrid[0:S,0:S]; dx,dy=gx+.5-S/2,gy+.5-S/2; R=np.hypot(dx,dy); G=lambda x,s:N.gaussian_filter(x,s)
def etale(c,w):      # remplit les vides avec les couleurs voisines, du plus proche au plus lointain
    o=np.zeros_like(c); acc=np.zeros(w.shape)
    for s in(3,6,12,24,48,96):
        g=G(w,s); f=np.stack([G(c[...,i]*w,s) for i in range(3)],-1)/np.maximum(g,1e-6)[...,None]; k=(1-acc)*np.clip(g/.25,0,1); o+=f*k[...,None]; acc+=k
    return o/np.maximum(acc,1e-6)[...,None]
def nettoie(c):
    l=c.mean(2); sat=c[...,0]-c[...,2]; ok=(sat>18)&(l>100); ok=N.binary_opening(ok,iterations=3); k,n=N.label(ok); ok=k==np.argmax(np.bincount(k.ravel())[1:])+1; plein=N.binary_fill_holes(N.binary_closing(np.pad(ok,30),iterations=14))[30:-30,30:-30]
    pup=N.binary_dilation((l<112)&(np.abs(dx)<26)&(np.abs(dy)<84),iterations=5); haut=np.array([np.argmax(plein[:,i]) if plein[:,i].any() else S for i in range(S)]); ok=N.binary_erosion(plein,iterations=7)&~pup&(gy>haut[None]+30)
    w=N.gaussian_filter(ok.astype(float),2)*ok; lum=G(l*w,26)/np.maximum(G(w,26),1e-4); med=np.median(l[ok]); q=c*(med/np.maximum(lum,30))[...,None]**.85
    return q,w,np.median(q[ok],0)
(cg,wg,mg),(cd,wd,md)=nettoie(a[0]),nettoie(a[1]); print("couleurs",mg.round(),md.round()); cg=cg*(md/mg); o=[]
for j in(0,1):
    c,w=(cg,wg) if j==0 else (cd,wd); sources=[(c,w)]
    if j==0:   # l'œil gauche est barré par le reflet de la fenêtre : au centre, on prend le dessin de l'autre œil
        w=w*np.clip((R-96)/22,0,1); m=np.clip((c.mean(2)/md.mean()-1.10)/.08,0,1); w=w*(1-N.gaussian_filter(m,3)); fl=cd[:,::-1].copy(); wf=wd[:,::-1]*(1-np.exp(-(((dx+100)/44)**2+((dy+28)/34)**2))**.5*1.0).clip(0,1); sources=[(c,w),(fl,wf*.999)]
    sources+=[(s[::-1],v[::-1]) for s,v in sources]+[(s[::-1,::-1],v[::-1,::-1]) for s,v in sources]
    tot=np.zeros((S,S,3)); acc=np.zeros((S,S))
    for i,(s,v) in enumerate(sources):
        if j==1 and i>0: v=v*(np.clip((s[...,0]-s[...,2]-62)/20,0,1)<.3)     # la tache orange reste unique
        v=N.gaussian_filter(v,5)*(v>0); k=v*(1-np.clip(acc,0,1)); tot+=s*k[...,None]; acc+=k
    bon=np.clip(acc,0,1)*(acc>.35); im=np.where((acc>.35)[...,None],tot/np.maximum(acc,.35)[...,None],0); f=etale(im,bon); k=N.gaussian_filter(bon,4)[...,None]*(bon>0)[...,None]; im=im*k+f*(1-k)
    # couleur : jaune-vert pâle, moyenne de ses photos ; contraste du dessin un peu renforcé
    q=im/md; doux=np.stack([G(q[...,i],16) for i in range(3)],-1); q=doux+(q-doux)*1.35; coul=np.array([198,187,122.]); rr=R/BORD
    te=np.stack([np.interp(rr,[.1,.45,1.],[.93,1.,1.03]),np.interp(rr,[.1,.45,1.],[1.0,1.0,.96]),np.interp(rr,[.1,.45,1.],[.96,1.,.88])],-1); o.append(q*coul*te*np.interp(rr,[.10,.30,.62,.85,1.05],[.90,.98,1.04,.98,.84])[...,None])
im=np.concatenate(o,1).clip(0,255).astype(np.uint8); Image.fromarray(im).save(M+"../../prive/iris.png")
# dessin final : couleurs et tache orange de ses vrais yeux, fibres fines en rayons (la photo n'est nette qu'au milieu, et salie par les cils au bord)
b=np.asarray(Image.open(M+"../../prive/iris.png").convert("RGB")).astype(float); al=np.random.default_rng(11); o=[]; A_=np.arctan2(dy,dx)
def fibres(n,lon,graine):      # bruit serré autour du centre, étiré le long du rayon
    g=np.random.default_rng(graine).normal(0,1,(int(256/lon)+3,n)); g=N.gaussian_filter1d(g,.8,axis=1,mode="wrap"); g/=g.std(); torsade=A_+.05*np.sin(R/19.+graine)+.03*np.sin(R/7.+2.*graine); return N.map_coordinates(g,[R/lon,(torsade/(2*np.pi)%1)*n],order=3,mode="grid-wrap")
for j in(0,1):
    c=b[:,j*S:(j+1)*S]; anneau=np.arange(0,256); prof=np.array([np.median(c[(R>=r-3)&(R<r+3)],0) if 40<=r<=112 else [np.nan]*3 for r in anneau]); ok_=~np.isnan(prof[:,0]); prof=np.stack([np.interp(anneau,anneau[ok_],N.gaussian_filter1d(prof[ok_,i],5)) for i in range(3)],-1)
    bord=np.clip((anneau-112)/95,0,1)[:,None]; prof=prof*(1-bord*np.array([.10,.17,.34])); base=np.stack([np.interp(R,anneau,prof[:,i]) for i in range(3)],-1)      # plus doré et plus sombre vers le bord
    large=np.stack([G(c[...,i],22) for i in range(3)],-1)/np.maximum(np.stack([G(base[...,i],22) for i in range(3)],-1),1); base*=1+(np.clip(large,.88,1.12)-1)*np.clip((130-R)/40,0,1)[...,None]
    f=.50*fibres(150,60,3+j)+.42*fibres(300,42,13+j)+.30*fibres(520,30,23+j); f*=np.interp(R,[20,55,90,190,215],[.3,1.,1.15,.9,.5]); creux=np.clip(fibres(46,46,33+j)-1.05,0,1.2)*np.interp(R,[70,95,150,185],[0,1,.8,0])
    n=base*(1+.062*f-.16*creux)[...,None]*(1+.075*np.exp(-((R-84-5*fibres(26,400,43+j))/9)**2))[...,None]      # collerette claire autour de la pupille
    fin=c/np.maximum(np.stack([G(c[...,i],9) for i in range(3)],-1),1); n*=1+(np.clip(fin,.9,1.1)-1)*(np.clip((100-R)/18,0,1)*np.clip((np.abs(dx)-30)/14,0,1))[...,None]*.7      # vrai détail, là où la photo est propre
    if j==1: t=np.clip((c[...,0]-c[...,2]-88)/40,0,1)*np.exp(-(((dx-96)/34)**2+((dy+25)/22)**2)**2); t=G(t,1.3)[...,None]; n=n*(1-t)+(c*.92)*t      # sa petite tache orange
    o.append(n)
Image.fromarray(np.concatenate(o,1).clip(0,255).astype(np.uint8)).save(M+"../../prive/iris.png")
