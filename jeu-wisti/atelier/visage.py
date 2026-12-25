"""Le visage de Wisti d'après sa vidéo : appelé par 9_dessin.py une fois la tête en forme, juste avant de calculer la lumière.
1. éveillé, ses yeux sont presque ronds : l'ouverture relevée image par image (centre, demi-axes, penchant, en degrés autour du centre de l'œil) ;
2. entre le sourcil et le nez, la peau est pleine : pas de creux, donc pas d'air fâché.
Tout est en mètres, dans le repère du jeu ; la correction est la même des deux côtés."""
import math,numpy as np
OEIL=np.array([.0249,.3951,.3735]); LACET,TANGAGE=math.radians(25),math.radians(7)
FACE=np.array([math.sin(LACET)*math.cos(TANGAGE),math.sin(TANGAGE),math.cos(LACET)*math.cos(TANGAGE)]); TEMPE=np.array([math.cos(LACET),0,-math.sin(LACET)]); HAUT=np.cross(FACE,TEMPE); HAUT=HAUT*np.sign(HAUT[1])
AVANT=dict(hw=57.,h=35.,ex=2.4,ey=1.9,penche=16.,x0=-.02)      # l'ouverture sculptée au départ (1_sculpture.py)
RIVE=dict(cx=1.5,cy=7.5,hw=47.,hh=38.,penche=9.,coin=5.,ou=203.)      # la vraie ; coin : le petit bec sombre, côté nez (même formule dans shaders/oeil.gdshader)
lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def angles(Q):      # -> côté, distance, longitude (vers la tempe), latitude, en degrés
    c=np.where(Q[:,0]<0,-1.,1.); q=np.c_[Q[:,0]*c,Q[:,1:]]-OEIL; r=np.linalg.norm(q,axis=1); return c,r,np.degrees(np.arctan2(q@TEMPE,q@FACE)),np.degrees(np.arcsin(np.clip(q@HAUT/np.maximum(r,1e-9),-1,1)))
def point(a,b,r,c): a,b=np.radians(a),np.radians(b); p=(np.cos(b)[:,None]*(np.cos(a)[:,None]*FACE+np.sin(a)[:,None]*TEMPE)+np.sin(b)[:,None]*HAUT)*np.asarray(r)[:,None]+OEIL; p[:,0]*=c; return p
def bord_avant(phi):      # rayon de l'ancienne ouverture dans la direction phi
    lo,hi=np.zeros_like(phi),np.full_like(phi,1.5); t=math.radians(AVANT["penche"]); hw,h=math.radians(AVANT["hw"]),math.radians(AVANT["h"])
    for _ in range(36):
        m=(lo+hi)/2; a,b=m*np.cos(phi),m*np.sin(phi); x=a*math.cos(t)+b*math.sin(t)+.02; y=-a*math.sin(t)+b*math.cos(t); ext=(abs(x)/hw)**AVANT["ex"]+abs(y/h)**AVANT["ey"]>1; lo,hi=np.where(ext,lo,m),np.where(ext,m,hi)
    return np.degrees(lo)
def bord(phi):      # la même chose pour la vraie ouverture
    t=math.radians(RIVE["penche"]); lo,hi=np.zeros_like(phi),np.full_like(phi,90.)
    for _ in range(36):
        m=(lo+hi)/2; a,b=m*np.cos(phi)-RIVE["cx"],m*np.sin(phi)-RIVE["cy"]; x=a*math.cos(t)+b*math.sin(t); y=-a*math.sin(t)+b*math.cos(t); ext=(x/RIVE["hw"])**2+(y/RIVE["hh"])**2>1; lo,hi=np.where(ext,lo,m),np.where(ext,m,hi)
    d=(np.degrees(phi)-RIVE["ou"]+180)%360-180; return lo+RIVE["coin"]*np.exp(-(d/13.)**2)
def tempe(Q):      # entre l'œil et l'oreille, le poil est clairsemé : on y devine sa peau brune (0 à 1), relevée sur la vidéo
    q=np.c_[abs(Q[:,0]),Q[:,1:]]; L=np.array([[.0285,.4130,.3825],[.0400,.4185,.3700],[.0530,.4185,.3570],[.0640,.4165,.3350]]); d=np.full(len(q),9.); v=np.zeros(len(q)); s=np.zeros(len(q))
    for k,(a,b) in enumerate(zip(L,L[1:])): t=np.clip((q-a)@(b-a)/((b-a)@(b-a)),0,1); e=q-a-t[:,None]*(b-a); n=np.linalg.norm(e,axis=1); m=n<d; d[m]=n[m]; v[m]=e[m,1]; s[m]=(k+t[m])/3
    return (1-lisse(d,.0035,.0140-.0060*(v<0)))*(.80+.20*lisse(s,0,.35))
def recoud(Q,I):      # points jumeaux recousus, voisins
    u=np.unique((Q*1e5).round().astype(np.int64),axis=0,return_inverse=True)[1].ravel(); n=u.max()+1; t=u[I]; e=np.unique(np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),1),axis=0); e=e[e[:,0]!=e[:,1]]; X=np.stack([np.bincount(u,Q[:,i],n) for i in range(3)],1)/np.bincount(u,minlength=n)[:,None]; return u,n,e,X
def normales(X,u,I): t=u[I]; f=np.cross(X[t[:,1]]-X[t[:,0]],X[t[:,2]]-X[t[:,0]]); n=np.stack([np.bincount(t.T.ravel(),np.tile(f[:,j],3),len(X)) for j in range(3)],1); return n/np.maximum(np.linalg.norm(n,axis=1),1e-15)[:,None]
FIN=((0,30.),(45,30.),(80,32.),(110,36.),(150,34.),(180,28.),(205,20.),(225,16.),(250,15.),(290,15.),(330,20.),(360,30.))      # jusqu'où la peau est retendue autour de l'œil, en degrés au-delà du bord, selon la direction
def yeux(Q,I,fixe):
    """Autour de chaque œil, la peau est retendue d'un seul tenant : son bord glisse de l'ancienne ouverture à la vraie, et du bord jusqu'au front, au nez
    et à la joue, une seule surface douce (plaque mince) remplace l'orbite creuse. Les points s'y répartissent sans jamais se croiser (carte harmonique)."""
    from scipy.interpolate import RBFInterpolator; from scipy.sparse import coo_matrix,identity,diags; from scipy.sparse.linalg import splu; from scipy.sparse.csgraph import connected_components
    u,n,e,X=recoud(Q,I); f0=np.bincount(u,fixe,n)/np.bincount(u,minlength=n); N=normales(X,u,I); c,r,a,b=angles(X); m=np.hypot(a,b); phi=np.arctan2(b,a); av,ap=bord_avant(phi),bord(phi); D=np.zeros_like(X); bande=np.zeros(n); pl=lambda k:np.c_[a[k],b[k]]
    for cote in(1,-1):
        ici=(c==cote)&(f0<.3)&(r<.055)&(X[:,2]>.33); dedans=ici&(r<.0163)&(m<av-1); rive=np.zeros(n,bool); rive[e[dedans[e].any(1)]]=True; rive&=ici&~dedans; fin=ap+np.interp(np.degrees(phi)%360,*np.array(FIN).T); zone=ici&~rive&~dedans&(m<fin)
        k=zone[e].all(1); g=connected_components(coo_matrix((np.ones(k.sum()),e[k].T),(n,n)),False)[1]; v=e[(rive[e[:,0]]&zone[e[:,1]])]; w=e[(rive[e[:,1]]&zone[e[:,0]])]; touche=np.r_[v[:,1],w[:,0]]; zone&=g==np.bincount(g[touche]).argmax()      # la peau qui touche le bord de la paupière, rien d'autre
        q=e[zone[e].any(1)]; loin=np.zeros(n,bool); loin[q]=True; loin&=~zone&~rive; i=np.where(zone)[0]; ix=np.full(n,-1); ix[i]=np.arange(len(i)); lg=1/np.maximum(np.linalg.norm(X[q[:,0]]-X[q[:,1]],axis=1),3e-4)*.0+1
        R,C_=np.r_[q[:,0],q[:,1]],np.r_[q[:,1],q[:,0]]; W=np.r_[lg,lg]; k=ix[R]>=0; R,C_,W=R[k],C_[k],W[k]; som=np.bincount(ix[R],W,len(i)); lib=ix[C_]>=0; A=diags(som)-coo_matrix((W[lib],(ix[R[lib]],ix[C_[lib]])),(len(i),)*2); cible=pl(slice(None)).copy(); z=np.where(rive|dedans)[0]; f=(ap/av)[z]*np.where(rive[z],av[z]/m[z],1); cible[z]*=f[:,None]
        B=np.stack([np.bincount(ix[R[~lib]],W[~lib]*cible[C_[~lib],j],len(i)) for j in(0,1)],1); cible[i]=splu(A.tocsc()).solve(B)
        joue=ici&(m>fin)&(m<fin+13)&(N[:,2]>-.3)&(abs(X[:,0])>.0002); K=np.r_[np.where(joue)[0][::max(1,joue.sum()//500)]]; bo=np.where(rive)[0]; T=RBFInterpolator(np.r_[pl(K),cible[bo]],np.r_[r[K],r[bo]*0+.01715]*1000,kernel="thin_plate_spline",smoothing=.3); rr=r.copy(); ecart=np.zeros(n); q_=np.where(loin)[0]; ecart[q_]=r[q_]-T(pl(q_))/1000; ecart=splu(A.tocsc()).solve(np.bincount(ix[R[~lib]],W[~lib]*ecart[C_[~lib]],len(i))); rr[i]=T(cible[i])/1000+ecart; rr[bo]=.01715
        ou=pl(slice(None)); ou[i]=cible[i]; mm,ph=np.hypot(*ou.T),np.arctan2(ou[:,1],ou[:,0]); pres=ici&~dedans&~rive; fi=bord(ph)+np.interp(np.degrees(ph)%360,*np.array(FIN).T); bande[pres]=(np.exp(-((mm-fi)/6.5)**2)*lisse(mm-bord(ph),1.,5.))[pres]
        k=np.r_[i,z]; D[k]=point(cible[k,0],cible[k,1],rr[k],c[k])-X[k]; print("œil",cote,"bord",len(bo),"peau",len(i),"dedans",int(dedans.sum()),"bouge de %.1f mm au plus"%(1000*np.linalg.norm(D[k],axis=1).max()))
    return (D+adoucit(X+D,e,bande,60))[u]
def rond(X,e,f,tours):      # arrondit une arête large, puis rend à la peau la hauteur perdue
    p=1/np.maximum(np.linalg.norm(X[e[:,0]]-X[e[:,1]],axis=1),3e-4); n=len(X); d=np.maximum(np.bincount(e[:,0],p,n)+np.bincount(e[:,1],p,n),1e-9)[:,None]; moy=lambda Y:np.stack([np.bincount(e[:,0],Y[e[:,1],i]*p,n)+np.bincount(e[:,1],Y[e[:,0],i]*p,n) for i in range(3)],1)/d; Y=X.copy()
    for _ in range(tours): Y+=(moy(Y)-Y)*(.6*f)[:,None]
    h=X-Y
    for _ in range(3*tours): h+=(moy(h)-h)*.6
    return Y+h*f[:,None]*.8-X
def nappe(X,t,f,source,sigma):
    """Pose chaque point (de poids f) sur la surface courbe qui passe au mieux par la peau voisine (triangles « source »), quelle que soit la taille des mailles."""
    from scipy.spatial import cKDTree
    a,b,c=X[t[source]].transpose(1,0,2); n=np.cross(b-a,c-a); aire=np.linalg.norm(n,axis=1)/2; n/=np.maximum(2*aire,1e-15)[:,None]; k=np.random.default_rng(3).choice(len(a),24000,p=aire/aire.sum()); g=np.random.default_rng(4).random((24000,2)); g=np.where(g.sum(1)[:,None]>1,1-g,g); S=a[k]+(b-a)[k]*g[:,:1]+(c-a)[k]*g[:,1:]; SN=n[k]; R=np.zeros_like(X); i=np.where(f>.01)[0]; A=cKDTree(S)
    for j,v in zip(i,A.query_ball_point(X[i],2.6*sigma)):
        v=np.array(v,int)
        if len(v)<40: continue
        d=S[v]-X[j]; w=np.exp(-(d**2).sum(1)/2/sigma**2); m=(SN[v]*w[:,None]).sum(0); m/=np.linalg.norm(m)+1e-12; w=w*np.clip(SN[v]@m,0,1)**2; m=(SN[v]*w[:,None]).sum(0); m/=np.linalg.norm(m)+1e-12
        p=np.cross(m,[1.,0,0] if abs(m[0])<.8 else [0,1.,0]); p/=np.linalg.norm(p); q=np.cross(m,p); x,y,z=d@p/sigma,d@q/sigma,d@m; M=np.c_[np.ones_like(x),x,y,x*x,x*y,y*y]; B=M*w[:,None]; h=np.linalg.solve(B.T@M+np.diag([1e-6,1e-6,1e-6,.02,.02,.02])*w.sum(),B.T@z); R[j]=m*h[0]*f[j]
    return R
def adoucit(X,e,f,tours):      # efface une couture sans creuser la peau (deux pas en avant, deux en arrière)
    k=(f[e[:,0]]>.01)|(f[e[:,1]]>.01); e=e[k]; t=np.unique(e); ix=np.full(len(X),-1); ix[t]=np.arange(len(t)); e=ix[e]; Y=X[t].copy(); n=len(t); F=f[t][:,None]; p=1/np.maximum(np.linalg.norm(Y[e[:,0]]-Y[e[:,1]],axis=1),3e-4); d=(np.bincount(e[:,0],p,n)+np.bincount(e[:,1],p,n))[:,None]; F=F*(f[t]>.01)[:,None]
    for _ in range(tours):
        for pas in(.62,-.60): Y+=(np.stack([np.bincount(e[:,0],Y[e[:,1],i]*p,n)+np.bincount(e[:,1],Y[e[:,0],i]*p,n) for i in range(3)],1)/d-Y)*F*pas
    R=np.zeros_like(X); R[t]=Y-X[t]; return R
def peau_(u,p): n=u.max()+1; return lisse(np.bincount(u,p,n)/np.bincount(u,minlength=n),.6,1.)
def retouche(Q,I,peau):
    """Q : la peau en forme ; peau : 0 sur les paupières mobiles, 1 ailleurs. Rend de combien chaque point bouge."""
    Q=Q.astype(float); D=yeux(Q,I,1-peau); u,n,e,X=recoud(Q,I); X=X+np.stack([np.bincount(u,D[:,i],n) for i in range(3)],1)/np.bincount(u,minlength=n)[:,None]; x,y,z=abs(X[:,0]),X[:,1],X[:,2]
    b=np.exp(-((x-.0105)/.0080)**2-((y-.4190)/.0085)**2)*(z>.35)*.0009; V=normales(X,u,I)*b[:,None]      # l'arcade, à peine saillante : son profil sur la vidéo
    dos=(1-lisse(x,.0075,.0130))*lisse(y,.374,.382)*(1-lisse(y,.425,.440))*lisse(z,.36,.37); V+=adoucit(X+V,e,dos,40)
    _,_,a,bb=angles(X); m=np.hypot(a,bb); ph=np.arctan2(bb,a); arcade=lisse(m-bord(ph),1.,7.)*(1-lisse(x,.026,.036))*lisse(y,.380,.396)*(1-lisse(y,.434,.450))*lisse(z,.335,.350)*peau_(u,peau)
    t=u[I]; source=((m>bord(ph)+.5)&(peau_(u,peau)>.9))[t].all(1)&(X[t][...,2]>.32).all(1)&(X[t][...,1]>.36).all(1)
    for sigma in(.0055,.0045): V+=nappe(X+V,t,arcade,source,sigma)      # l'arcade et la racine du nez : une seule surface, sans couture
    crane=lisse(y,.428,.442)*lisse(z,.318,.338)*(1-lisse(x,.024,.036)); Y=X+V; g=rond(Y,e,crane,6); V+=g; print("sommet du crâne arrondi, au plus %.1f mm"%(1000*np.linalg.norm(g,axis=1).max())); return D+V[u]      # l'arête du nez est un plan net, sans vagues
