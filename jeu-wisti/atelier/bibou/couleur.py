# la couleur finale : blanc, noir, rose, et le duvet des oreilles -> prive/bibou_robe.png (rvb : ce que le poil diffuse ; a : poil dessus ou dessous)
import sys; from gl import *; from PIL import Image; from scipy import ndimage as nd
N=int(sys.argv[1]); d=np.load(f"pose_{N}.npz"); g_=lambda k:d[k]; lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
ok,q,p,bl,ore,truf,cous,bou,nue,wo,fin,moy,gros,it,S,conf,mach,n=[g_(k) for k in("ok","q","p","bl","ore","truf","cous","bou","nue","wo","fin","moy","gros","it","S","conf","mach","n")]
L_=np.array([.25,.6,.15],np.float32); BL=np.array([.805,.81,.76],np.float32); M=len(bl)
Sf=np.tile(np.array([1.,1.,1.],np.float32),(M,1)); cf=np.zeros(M,np.float32); Sf[it]=S; cf[it]=conf; cf*=lisse(q[:,2],.286,.302);      # derrière la joue la photo rase la peau : le dessin suffit
lum=Sf@L_
# yeux : paupières et bord noirs, jamais un bout d'iris
O=np.array([.0249,.3951,.3735]); de=np.linalg.norm(np.c_[abs(q[:,0]),q[:,1:]]-O,axis=1); jaune=lisse(Sf[:,1]-Sf[:,2],.10,.22)*lisse(Sf[:,1]/(Sf[:,0]+.01),.80,.92)*(de<.026); oeil=np.maximum(1-lisse(de,.0178,.0194),jaune*(1-lisse(de,.0225,.0245)))
al=lisse(lum,.10,.60); al=bl*(1-cf)+al*cf
# le blanc garde ses mèches (un peu plus claires, un peu plus sombres), jamais l'ombre de la photo
det=np.clip(lum,.70,1.06); tein=np.clip(Sf/(lum[:,None]+1e-3),.86,1.16); tein=1+(tein-1)*.8
detc=.86+.20*(.5*fin+.5*moy)-.12*gros*lisse(gros,.55,1.); det=detc*(1-cf)+det*cf; tein=1+(tein-1)*(cf*al)[:,None]
c=BL*tein*(det*al)[:,None]
# un peu crème sur le poitrail, un peu brun là où le noir prend le soleil
cr=lisse(p[:,2],.12,.2)*lisse(.34-p[:,1],0,.05)*al*.05*gros; c*=1-cr[:,None]*np.array([.2,.8,1.8],np.float32)
# truffe rose, piquée de petits points bruns ; narines sombres
rose=np.array([.60,.300,.262],np.float32); ph=np.clip(Sf*BL,.10,.80); ph=ph/(ph@L_)[:,None]*np.clip(ph@L_,.20,.55)[:,None]; tr=lisse(truf,.3,.7); fd=cf*(1-lisse(-n[:,1],.45,.85)); cible=rose*(1-fd)[:,None]+ph*.92*fd[:,None]; c=c*(1-tr[:,None])+cible*tr[:,None]
# intérieur des oreilles : sa peau brun-rose sous de longs poils clairs
dedans=lisse(ore,.35,.75)*lisse(nue,.25,.7); eo=np.clip(Sf*BL*.80,.012,.62); fo=np.array([.115,.075,.062],np.float32)*(.55+.9*moy)[:,None]; eo=eo*cf[:,None]+fo*(1-cf[:,None]); c=c*(1-dedans[:,None])+eo*dedans[:,None]
# coussinets roses, un peu grisés ; bouche
c=c*(1-lisse(cous,.3,.7)[:,None])+np.array([.46,.255,.225],np.float32)*(.8+.4*gros)[:,None]*lisse(cous,.3,.7)[:,None]; b_=lisse(bou,.3,.7)[:,None]; c=c*(1-b_)+np.array([.020,.0125,.012],np.float32)*b_
c*=(1-oeil)[:,None]; al_=np.clip(al*(1-oeil),0,1)
# dessus / dessous
h=.25+.5*moy*.6+.5*fin*.4+.05; lh=np.clip(.5+(lum-.9)*.9,0,1); noirh=np.clip(.32+np.sqrt(np.clip(lum,0,.12)/.12)*.45,0,1); hp=lh*al+noirh*(1-al); h=h*(1-cf*.8)+hp*cf*.8
T=np.zeros((N,N,4),np.float32); T[ok]=np.c_[np.clip(c,0,1),np.clip(h,0,1)]; T[~ok,3]=.5
# bords étendus, pour qu'aucune couture ne se voie
i=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True); T=T[i[0],i[1]]
srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.maximum(a,1e-9)**(1/2.4)-.055); o=np.concatenate([srgb(T[...,:3]),T[...,3:]],-1); Image.fromarray((o*255+.5).astype(np.uint8),"RGBA").save(sys.argv[2])
