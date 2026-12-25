# robe5.py : la forme de son poil, sans aucune lumière. R : pente de chaque mèche, G : son sens dans la peau, B : dessus ou dessous ses voisines, A : place de la tête.
import sys; sys.argv=sys.argv[:1]+["x"]
from pose3 import *; from essai2 import propre,lisse,lum; from essai3 import paupieres; from scipy.spatial import cKDTree; from PIL import Image; import time
F=R+"modeles/wisti.glb"; t0=time.time(); top=lambda *a:print(*a,round(time.time()-t0,1),"s",flush=True)
M=pieces(F); S=poids(F); m=M["Wisti"]; pp,oo=paupieres(F); mx=(np.iinfo(m["C"].dtype).max if m["C"].dtype.kind=="u" else 1); EC=ECOUTE["T"]; miroir=np.array([-1,1,1])
EF=ECOUTE["F"]; POSE={("F",0):assis(M,S,"F"),("F",1):assis(M,S,"F",[EF[1],EF[0],EF[2]]),("T",0):assis(M,S,"T"),("T",1):assis(M,S,"T",[EC[1],EC[0],EC[2]])}
att=[m["P"],m["N"],m["U2"][:,:1],m["C"][:,3:]/mx,pp[:,None],oo[:,None]]
for k_ in POSE: att+=[POSE[k_]["Wisti"]["P"],POSE[k_]["Wisti"]["N"]]
c=m["P"][m["I"]].mean(1); NO_,_,W_,Jo_=S; att+=[(W_*np.isin(Jo_,[i for i,n_ in enumerate(NO_) if n_ in("tete","machoire") or n_.split(".")[0] in("oreille","paupH","paupB","oeil")])).sum(1)[:,None]]; g=(c[:,2]>.13)&(c[:,1]>.25); im,ok,q=etale(m["U"].astype(float)*TX-.5,m["I"],np.hstack(att).astype(float),g,TX); autre=etale(m["U"].astype(float)*TX-.5,m["I"],np.zeros((len(m["P"]),1)),~g,TX)[1]>0; k=ok>0; A=im[k].astype(float); un=lambda a:a/np.maximum(np.linalg.norm(a,axis=1),1e-9)[:,None]; P=A[:,:3]; Nn=un(A[:,3:6]); genre=A[:,6]; nue=A[:,7]; lid=A[:,8]; ore=A[:,9]; top("texels",k.sum())
def zbuf(v):
    n=photo_brute(v).shape[0]; return silhouette(POSE[v,0],v,n)[0],n
ZB_={v:zbuf(v) for v in "FT"}; O={}; G_=lambda x,s_:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s_); W3=np.array([.3,.5,.2])
def matiere(v):      # la photo sans sa lumière : on ne garde que le dessin des poils et leur teinte
    im,cf=propre(v)[:2]; k_=im.shape[0]/1000; l=np.log(np.maximum(G_(im@W3,.55*k_),2.5e-4)); mm_=1/(.13 if v=="F" else .125)*k_
    hp=l-G_(l,1.15*mm_); fort=np.sqrt(G_(hp*hp,3.5*mm_)+.10**2); h=np.tanh(hp/fort*.62); l3=G_(l,.35*mm_); hg=l3-G_(l3,2.0*mm_); hg=np.tanh(hg/np.sqrt(G_(hg*hg,6*mm_)+.12**2)*.75)      # même contraste partout : ni zone claire, ni zone sombre
    b=np.stack([G_(im[...,j],2.2*mm_) for j in range(3)],-1); t=np.log(np.maximum(b,3e-4)); t=np.stack([t[...,0]-t[...,1],t[...,2]-t[...,1]],-1); return np.dstack([h,t,hg]).astype(np.float32),cf
import poser; PR={}; ref=None; REPOS=np.radians(-18)
for v in"FT":
    be,le,H_,W_,poi,y_=poser.pose_poil(v,ref); ref=y_ if ref is None else ref; I_,cf=matiere(v); n_=I_.shape[0]; ii=ND.distance_transform_edt(~ND.binary_erosion(poi,iterations=3),return_indices=True)[1]; g_=lambda a:cv2.resize(a[ii[0],ii[1]],(n_,n_),interpolation=cv2.INTER_LINEAR); PR[v]=(np.dstack([g_(np.clip(le,np.radians(-58),np.radians(34))),g_(be),I_[...,0],I_[...,3]]).astype(np.float32),cf)
top("photos")
for i,(v,mi) in enumerate(POSE):
    X=A[:,10+6*i:13+6*i]; Y=un(A[:,13+6*i:16+6*i])
    if mi: X,Y=X*miroir,Y*miroir
    zb,n=ZB_[v]; x,y,z=vers_image(X,v,n); d=np.array(CAM[v]["position"])-X; d=un(d); co=(Y*d).sum(1); a,b=[np.clip(np.round(t).astype(int),0,n-1) for t in(x,y)]; dans=(x>2)&(y>2)&(x<n-3)&(y<n-3); vis=dans&(z<zb[b,a]+.0022); I_,cf=PR[v][:2]; C=np.stack([ND.map_coordinates(I_[...,j],[y,x],order=1,mode="nearest") for j in range(4)],1); flou=1.
    for ray,pw in((4,.35),(9,.6),(16,.8)): e_=int(ray*n/1000)*2+1; mi_=ND.minimum_filter(zb,size=e_); flou=flou*np.where(z>mi_[b,a]+.007,pw,1.)
    if mi: C[:,1]*=-1      # vu dans un miroir, le poil tourne dans l'autre sens
    bas_=lisse(P[:,1],.432,.446)*.20; w=lisse(co,*((.09,.52) if v=="F" else (.10,.50)))*lisse(co,bas_-.01,bas_+.40*bas_/.2+.01)*vis*flou*ND.map_coordinates(cf,[y,x],order=1,mode="constant"); O[v,mi]=(C,w)
d_=lisse(ore,.25,.75)*(P[:,0]<0); C0,w0=O["F",0]; C1,w1=O["F",1]; e_=d_*w1/np.maximum(d_*w1+(1-d_)*w0,1e-6); O["F",0]=(C0*(1-e_)[:,None]+C1*e_[:,None],w0*(1-d_)+w1*d_)
top("projeté")

BO=np.floor((P-P.min(0))/.002).astype(int); DI=BO.max(0)+1; IX=np.ravel_multi_index(BO.T,DI); NB=ND.gaussian_filter(np.bincount(IX,minlength=DI.prod()).reshape(DI).astype(np.float32),5.0)
def fondu(w):      # là où une photo s'arrête (son cadre, un pli), elle cède la place en douceur : jamais de ligne nette
    s=ND.gaussian_filter(np.bincount(IX,w>.02,DI.prod()).reshape(DI).astype(np.float32),5.0)/np.maximum(NB,1e-4); return w*lisse(s.ravel()[IX],.52,.97)
O={k_:(C_,fondu(w_)) for k_,(C_,w_) in O.items()}; top("fondu")
CF,wF=O["F",0]
gauche=P[:,0]>0; pr=np.where(gauche[:,None],O["T",0][0],O["T",1][0]); wp=np.where(gauche,O["T",0][1],O["T",1][1]); lo=np.where(gauche[:,None],O["T",1][0],O["T",0][0]); wl=np.where(gauche,O["T",1][1],O["T",0][1])
W4=np.stack([wF*float(os.environ.get('FACE','2.0')),wp,wl*.6],1); sur=lisse(W4.max(1),.05,.55)*(1-.85*lisse(1-A[:,-1],.05,.30)); W4=(W4+1e-3)**5; W4*=(sur/W4.sum(1))[:,None]; W4=np.c_[W4,1-sur]
kk=cv2.imread(R+"textures/coups_poil.png",-1); kk=cv2.resize(kk,(TX,TX),interpolation=cv2.INTER_LINEAR).astype(np.float32)/255; pin=kk[...,0][k]; pin=np.tanh((pin-np.median(pin))/pin.std()*.6)
vide=np.c_[np.full(len(P),REPOS),np.zeros(len(P)),pin,pin*.3]; M4=CF*W4[:,:1]+pr*W4[:,1:2]+lo*W4[:,2:3]+vide*W4[:,3:]
vu=1-W4[:,3]; nez=lisse(-np.linalg.norm((P-[0,.3745,.4235])/[.014,.013,.016],axis=1),-1.25,-.75); gros=lisse(nue,.25,.75)*(genre>.5); h=M4[:,2]*(1-.5*gros)+M4[:,3]*.85*gros; h=np.clip(h,-1,1)*(1-.25*lisse(lid,.3,.8)); le=M4[:,0]*(1-gros)+REPOS*gros; be=M4[:,1]*(1-gros)
bou=genre<-.3; h[bou]*=.4; pa_=lisse(lid,.04,.30); le=le*(1-pa_)+np.radians(-19)*pa_; be=be*(1-pa_); h=h*(1-pa_)+pin*.6*pa_; pl=lisse(P[:,1],.432,.444)*lisse(abs(P[:,0]),.024,.030); le=np.where((le>np.radians(-48))&(nue<.3),np.radians(-48)+(le-np.radians(-48))*(1-pl),le)
# sur l'arête du nez, le poil est ras comme du velours : aucun trait, il file droit de la truffe au front (sa vidéo) ; entre les yeux et autour d'eux, il reste court et serré
x_,y_=abs(P[:,0]),P[:,1]; dos=(1-lisse(x_,.0036,.0112+.10*np.clip(.385-y_,0,.03)))*lisse(P[:,2],.383,.396)*(1-lisse(y_,.376,.404))*(1-gros)*(1-bou); mus=lisse(P[:,2],.368,.384)*(1-lisse(y_,.386,.402))*(1-gros); court=(1-lisse(x_,.012,.026))*lisse(y_,.385,.396)*(1-lisse(y_,.428,.444))*lisse(P[:,2],.35,.365)*(1-gros)
be=be*(1-.92*dos)*(1-.5*court); le=le*(1-.85*dos)+np.radians(-15)*.85*dos; h=h*(1-.80*dos)*(1-.45*court)*(1-.45*mus)
# autour de l'œil et sur le museau, le sens du poil tourne en douceur : sinon la lumière y dessine des plis
oe_=np.linalg.norm(np.c_[x_,P[:,1:]]-[.0249,.3951,.3735],axis=1); to_=np.maximum((1-lisse(oe_,.021,.033))*lisse(oe_,.0168,.0180),mus*.8)*(1-gros)*(1-bou); IF=np.floor((P-P.min(0))/.001).astype(int); DF=IF.max(0)+1; IFX=np.ravel_multi_index(IF.T,DF); w_=(1-pa_)+1e-3; gf=lambda a:ND.gaussian_filter(np.bincount(IFX,a*w_,DF.prod()).reshape(DF).astype(np.float32),2.6).ravel()[IFX]; nf=np.maximum(gf(np.ones(len(le))),1e-6); le=le+(gf(le)/nf-le)*to_; be=be+(gf(be)/nf-be)*to_
# au sommet du crâne, la photo s'arrête : la pente du poil tourne peu à peu du front vers la nuque, sans ligne
ha_=lisse(y_,.430,.446)*lisse(P[:,2],.262,.300)*(1-lisse(x_,.034,.046))*(1-gros); g3=lambda a:ND.gaussian_filter(np.bincount(IX,a,DI.prod()).reshape(DI).astype(np.float32),5.5).ravel()[IX]; le=le+(g3(le)/np.maximum(g3(np.ones(len(le))),1e-6)-le)*ha_
# sur la joue, les pentes changent en douceur : sinon, de profil, la lumière y dessine des anneaux
jo_=lisse(x_,.026,.036)*lisse(y_,.312,.330)*(1-lisse(y_,.402,.420))*lisse(P[:,2],.272,.296)*(1-gros)*(1-bou)*(1-pa_); so_=(1-lisse(np.linalg.norm(np.c_[x_,P[:,1:]]-[.0215,.3745,.3850],axis=1),.0090,.0185))*(1-gros)*(1-bou)*(1-pa_); jo_=np.maximum(jo_,so_); n3=np.maximum(g3(np.ones(len(le))),1e-6); le=le+(g3(le)/n3-le)*.85*jo_; be=be+(g3(be)/n3-be)*.6*jo_
zz_=P[:,2]-.10*np.clip(P[:,1]-.34,-.1,.05); fin=lisse(zz_,.165,.232)*lisse(P[:,1],.258,.310)
T=np.zeros((TX,TX,3),np.float32); T[k]=np.c_[.5+le/np.pi,.5+be/np.pi,.5+.5*h]; al=np.zeros((TX,TX),np.float32); al[k]=fin; bon=(ok==2)&(al>.02); d,i=ND.distance_transform_edt(~bon,return_indices=True); T=T[i[0],i[1]]
libre=(ok==2)|((d<64)&~autre); T[~libre]=(.5+REPOS/np.pi,.5,.5); al=np.where(ok==2,al,np.where(libre,al[i[0],i[1]],0)); o=np.dstack([T[...,::-1],al]); cv2.imwrite(R+"prive/visage.png",(o*255+.5).clip(0,255).astype(np.uint8)); top("posé")
