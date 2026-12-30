"""Les formes de base des meubles : planches aux arêtes douces, coussins, objets tournés, tubes, tissus.

Repère du jeu : x à droite, y en haut, z vers nous (le dos d'un meuble est du côté des z négatifs), en mètres.
Chaque point garde sa zone (0 à 7 : laquelle des couleurs du meuble), son creux (l'ombre où la lumière entre mal)
et son arête (un peintre y pose un filet clair). UV : en mètres, le long du fil du bois puis en travers.
"""
import json,math,struct; import numpy as np; from numba import njit,prange
V=lambda *a:np.array(a,np.float64)
def tour(ax=0.,ay=0.,az=0.):
    """Rotation en degrés : d'abord autour de x, puis de z, puis de y."""
    a,b,c=map(math.radians,(ax,ay,az)); X=np.array([[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]]); Y=np.array([[math.cos(b),0,math.sin(b)],[0,1,0],[-math.sin(b),0,math.cos(b)]]); Z=np.array([[math.cos(c),-math.sin(c),0],[math.sin(c),math.cos(c),0],[0,0,1]]); return Y@Z@X
class Forme:
    def __init__(s,p,t,uv,zone,arete=None,vif=None): s.p=np.asarray(p,np.float64); s.t=np.asarray(t,np.int64).reshape(-1,3); s.uv=np.asarray(uv,np.float64); s.zone=np.full(len(s.p),zone,np.float64) if np.isscalar(zone) else np.asarray(zone,np.float64); s.ar=np.zeros(len(s.p)) if arete is None else np.asarray(arete,np.float64); s.vif=vif      # vif : faces à garder nettes (groupe de lissage par point)
    def bouge(s,x=0.,y=0.,z=0.,r=None,e=None):
        if e is not None: s.p=s.p*e; 
        if e is not None and np.prod(e)<0: s.t=s.t[:,::-1]
        if r is not None: s.p=s.p@r.T
        s.p=s.p+(x,y,z); return s
    def plie(s,f): s.p=np.stack(f(*s.p.T),1) if isinstance(f(*s.p.T),tuple) else f(s.p); return s
    def normales(s):
        a,b,c=(s.p[s.t[:,i]] for i in range(3)); n=np.cross(b-a,c-a); k=np.round(s.p*20000).astype(np.int64)
        if s.vif is not None: k=np.concatenate([k,s.vif[:,None]],1)
        _,q=np.unique(k,axis=0,return_inverse=True); q=q.reshape(-1); r=np.zeros((q.max()+1,3))
        for i in range(3): np.add.at(r,q[s.t[:,i]],n)
        r=r[q]; l=np.linalg.norm(r,axis=1,keepdims=True); return r/np.maximum(l,1e-12)
def _axe(h,r,seg,pas):
    """Où couper le long d'un côté : l'arrondi, puis de quoi porter une ombre."""
    if r<=1e-5: a=np.array([0.])
    else: a=1-np.tan(np.linspace(math.pi/4,0,seg+1))      # du coin (0) au plat (1)
    i=h-r; n=max(1,int(math.ceil(2*i/pas))); m=np.linspace(-i,i,n+1); g=-h+a*r if r>1e-5 else np.array([-h]); l=np.concatenate([g[:-1],m,(-g[:-1])[::-1]]) if r>1e-5 else m; return l
def boite(lx,ly,lz,zone=0,r=.008,seg=None,pas=.30,fil=None,graine=[0]):
    """Une planche ou un bloc, posé au milieu, arêtes arrondies de r."""
    h=V(lx,ly,lz)/2; r=min(r,h.min()*.98); seg=seg or (1 if r<.013 else 2 if r<.04 else 3); A=[_axe(h[i],r,seg,pas) for i in range(3)]; P=[];T=[];U=[];G=[];b=0; graine[0]+=1; dec=np.random.default_rng(graine[0]).uniform(0,9,2); g=int(np.argmax(h)) if fil is None else fil
    for ax in range(3):
        u,v=[(1,2),(2,0),(0,1)][ax]
        for s in(-1,1):
            U_,V_=np.meshgrid(A[u],A[v],indexing="ij"); q=np.zeros(U_.shape+(3,)); q[...,u]=U_; q[...,v]=V_; q[...,ax]=s*h[ax]; n,m=U_.shape; i=np.arange(n*m).reshape(n,m); a,c,d,e=i[:-1,:-1].ravel(),i[1:,:-1].ravel(),i[1:,1:].ravel(),i[:-1,1:].ravel(); f=np.concatenate([np.stack([a,c,d],1),np.stack([a,d,e],1)]); T.append((f if s>0 else f[:,::-1])+b); q=q.reshape(-1,3); P.append(q); b+=n*m
            le=g if g!=ax else (u if h[u]>h[v] else v); tr=u if le==v else v; U.append(np.stack([q[:,le],q[:,tr]+q[:,ax]*.0],1)+dec+ax*.7); G.append(np.full(n*m,ax*2+(s>0)))
    p=np.concatenate(P); inn=np.clip(p,-(h-r),h-r); d=p-inn; l=np.linalg.norm(d,axis=1,keepdims=True); bord=(np.abs(d)>1e-6).sum(1)>=2; q=inn+d/np.maximum(l,1e-12)*r if r>1e-5 else p; return Forme(q,np.concatenate(T),np.concatenate(U),zone,bord*1.,None if r>1e-5 else np.concatenate(G))
def tourne(profil,zone=0,n=28,lisse=True,angle=360.,uvk=1.):
    """Objet tourné autour de y : profil = (rayon, hauteur), de bas en haut ; un point doublé garde l'arête vive."""
    q=np.array(profil,np.float64); m=len(q); plein=abs(angle-360)<1e-6; a=np.radians(np.linspace(0,angle,n+1)); s=np.concatenate([[0],np.cumsum(np.hypot(*np.diff(q,axis=0).T))]); p=np.stack([np.outer(q[:,0],np.sin(a)),np.repeat(q[:,1:],n+1,1),np.outer(q[:,0],np.cos(a))],-1).reshape(-1,3); r=np.maximum(q[:,0].max(),.02); uv=np.stack([np.tile(a*r,(m,1))*uvk,np.repeat(s[:,None],n+1,1)],-1).reshape(-1,2); T=[]; g=np.zeros(m,int); 
    for i in range(1,m): g[i]=g[i-1]+(1 if s[i]-s[i-1]<1e-9 else 0)
    for i in range(m-1):
        if g[i]!=g[i+1]: continue
        for j in range(n):
            a0,a1,b0,b1=i*(n+1)+j,i*(n+1)+j+1,(i+1)*(n+1)+j,(i+1)*(n+1)+j+1
            if q[i,0]>1e-6: T.append((a0,a1,b1 if q[i+1,0]>1e-6 else b0))
            if q[i+1,0]>1e-6: T.append((a0,b1,b0))
    return Forme(p,T,uv,zone,None,np.repeat(g,n+1) if lisse else np.arange(len(p)))
def arrondi(l,r=.01,n=3):
    """Adoucit les coins d'un profil."""
    l=[np.array(q,float) for q in l]; o=[l[0]]
    for a,b,c in zip(l,l[1:],l[2:]):
        u,v=a-b,c-b; lu,lv=np.linalg.norm(u),np.linalg.norm(v); k=min(r,lu*.45,lv*.45)
        if k<1e-6: o.append(b); continue
        p0,p1=b+u/lu*k,b+v/lv*k; o+=[(1-t)**2*p0+2*t*(1-t)*b+t*t*p1 for t in np.linspace(0,1,n+1)]
    return o+[l[-1]]
def cylindre(r,h,zone=0,n=24,b=.004,r2=None): r2=r if r2 is None else r2; b=min(b,r*.5,r2*.5,h*.4); f=tourne(arrondi([(0,0),(r,0),(r2,h),(0,h)],b,2),zone,n); return f
def tube(points,r,zone=0,n=8,ferme=False,plat=1.):
    """Un tube le long d'une ligne ; r : un rayon, ou un par point."""
    p=np.array(points,np.float64); k=len(p); r=np.full(k,r) if np.isscalar(r) else np.array(r,float); d=np.gradient(p,axis=0) if not ferme else np.roll(p,-1,0)-np.roll(p,1,0); d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9); u=np.cross(d[0],(0,1,0) if abs(d[0][1])<.9 else (1,0,0)); u/=np.linalg.norm(u); P=[];U=[]; s=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]); a=np.linspace(0,2*math.pi,n+1)
    for i in range(k): u=u-d[i]*(u@d[i]); u/=np.linalg.norm(u); w=np.cross(d[i],u); P.append(p[i]+r[i]*(np.outer(np.cos(a),u)+np.outer(np.sin(a),w)*plat)); U.append(np.stack([np.full(n+1,s[i]),a*r[i]],1))
    T=[]
    for i in range(k if ferme else k-1):
        i2=(i+1)%k
        for j in range(n): a0,a1,b0,b1=i*(n+1)+j,i*(n+1)+j+1,i2*(n+1)+j,i2*(n+1)+j+1; T+=[(a0,a1,b1),(a0,b1,b0)]
    P=np.concatenate(P); U=np.concatenate(U)
    if not ferme:
        for i,s_ in((0,1),(k-1,-1)): c=len(P); P=np.concatenate([P,[p[i]]]); U=np.concatenate([U,[U[i*(n+1)]]]); T+=[(c,i*(n+1)+j+1,i*(n+1)+j)[::s_] for j in range(n)]
    return Forme(P,T,U,zone)
def courbe(l,n=8,ferme=False):
    """Une ligne douce qui passe par ces points."""
    p=np.array(l,np.float64); k=len(p); r=[]
    for i in range(k if ferme else k-1):
        a,b,c,d=[p[j%k] if ferme else p[min(max(j,0),k-1)] for j in(i-1,i,i+1,i+2)]; t=(np.arange(n)/n)[:,None]; r.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    r=np.concatenate(r); return r if ferme else np.concatenate([r,p[-1:]])
def coussin(lx,ly,lz,zone=0,n=12,rond=.30,creux=0.,pli=.012,graine=1):
    """Un coussin plein, couché : lx × lz, haut de ly, dessus bombé, coins doux ; creux : on s'y est assis."""
    f=boite(lx,ly,lz,zone,r=min(ly*.48,lx*.3,lz*.3),seg=3,pas=max(lx,lz)/(n*.8)); x,y,z=f.p.T; u,v=x/(lx/2),z/(lz/2); g=np.random.default_rng(graine).uniform(0,6.28,4); b=np.clip(1-np.abs(u)**2.6,0,1)*np.clip(1-np.abs(v)**2.6,0,1); s=np.sign(y)*np.clip(np.abs(y)/(ly/2),0,1)
    y2=y*(1-rond*(1-b)*.9)+np.where(y>0,-creux*np.exp(-(u*u+v*v)*2.2),0)+pli*ly*4*s*b*(np.sin(u*5+g[0])*np.sin(v*4+g[1])*.5+.5*np.sin(u*3+v*6+g[2])); f.p=np.stack([x*(1-.035*(np.abs(v)**4)*0),y2,z],1); f.ar*=.35; return f
def oreiller(lx,lz,ep,zone=0,n=14,pinc=.10,graine=1):
    """Un coussin carré à quatre pointes, couché."""
    u=np.linspace(-1,1,n+1); U_,V_=np.meshgrid(u,u,indexing="ij"); g=np.random.default_rng(graine).uniform(0,6,3); h=(np.clip(1-U_**2,0,1)*np.clip(1-V_**2,0,1))**.42*ep/2*(1+.06*np.sin(U_*5+g[0])*np.cos(V_*4+g[1])); X=U_*lx/2*(1-pinc*(1-V_**2)*np.abs(U_)); Z=V_*lz/2*(1-pinc*(1-U_**2)*np.abs(V_)); P=[];T=[];Q=[];i=np.arange((n+1)**2).reshape(n+1,n+1); a,b,c,d=i[:-1,:-1].ravel(),i[:-1,1:].ravel(),i[1:,1:].ravel(),i[1:,:-1].ravel()
    for s in(1,-1): t=np.concatenate([np.stack([a,b,c],1),np.stack([a,c,d],1)]); T.append((t if s>0 else t[:,::-1])+len(P)*(n+1)**2); P.append(np.stack([X,s*h,Z],-1).reshape(-1,3)); Q.append(np.stack([X,Z],-1).reshape(-1,2))
    return Forme(np.concatenate(P),np.concatenate(T),np.concatenate(Q),zone)
def boule(r,zone=0,n=20,m=12,e=(1,1,1)): f=tourne([(math.sin(a)*r,-math.cos(a)*r) for a in np.linspace(0,math.pi,m+1)],zone,n); f.p*=e; return f
def _oreilles(p):
    """Triangule un contour (x, y) sans trou."""
    from collections import deque; n=len(p); a=sum(p[i-1][0]*p[i][1]-p[i][0]*p[i-1][1] for i in range(n)); l=list(range(n)) if a>0 else list(range(n))[::-1]; T=[]; e=0; c=lambda o,q,r:(q[0]-o[0])*(r[1]-o[1])-(q[1]-o[1])*(r[0]-o[0])
    while len(l)>3 and e<4*n*n:
        for k in range(len(l)):
            e+=1; i,j,m=l[k-1],l[k],l[(k+1)%len(l)]
            if c(p[i],p[j],p[m])<=1e-12: continue
            if any(q not in(i,j,m) and c(p[i],p[j],p[q])>=-1e-12 and c(p[j],p[m],p[q])>=-1e-12 and c(p[m],p[i],p[q])>=-1e-12 for q in l): continue
            T.append((i,j,m)); l.pop(k); break
        else: break
    if len(l)==3: T.append(tuple(l))
    return T,a>0
def plaque(contour,ep,zone=0,b=.004,zone_bord=None):
    """Une planche découpée : contour (x, y) vu de face, épaisse de ep en z, bord un peu arrondi."""
    p=np.array(contour,np.float64); n=len(p); T,sens=_oreilles(p.tolist())
    if not sens: p=p[::-1]; T,_=_oreilles(p.tolist())
    d1=np.roll(p,-1,0)-p; d0=p-np.roll(p,1,0); m=lambda d:np.stack([d[:,1],-d[:,0]],1)/np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9); no=m(d0)+m(d1); no/=np.maximum(np.linalg.norm(no,axis=1,keepdims=True),1e-9)
    an=[(b,ep/2),(b*.3,ep/2-b*.3),(0,ep/2-b),(0,-ep/2+b),(b*.3,-ep/2+b*.3),(b,-ep/2)]; P=[np.concatenate([p-no*r,np.full((n,1),z)],1) for r,z in an]; F=[]; T=np.array(T)
    for k in range(5):
        for i in range(n): j=(i+1)%n; F+=[(k*n+i,(k+1)*n+j,k*n+j),(k*n+i,(k+1)*n+i,(k+1)*n+j)]
    F=np.concatenate([np.array(F),T+6*n,T[:,::-1]+7*n]); P=np.concatenate(P+[P[0],P[5]]); s=np.concatenate([[0],np.cumsum(np.linalg.norm(d1,axis=1))])[:n]; U=np.concatenate([np.stack([s,np.full(n,z)],1) for r,z in an]+[p,p]); zz=np.full(len(P),zone,float); ar=np.concatenate([np.full(6*n,.5),np.zeros(2*n)])
    if zone_bord is not None: zz[:6*n]=zone_bord
    return Forme(P,F,U,zz,ar,np.concatenate([np.zeros(6*n),np.ones(n),np.full(n,2)]).astype(int))
def nappe(f,nu,nv,zone=0,double=True,lu=1.,lv=1.):
    """Un tissu : f(u,v) -> (x,y,z), u et v de 0 à 1."""
    u,v=np.meshgrid(np.linspace(0,1,nu+1),np.linspace(0,1,nv+1),indexing="ij"); p=np.stack(f(u,v),-1).reshape(-1,3); i=np.arange((nu+1)*(nv+1)).reshape(nu+1,nv+1); a,b,c,d=i[:-1,:-1].ravel(),i[:-1,1:].ravel(),i[1:,1:].ravel(),i[1:,:-1].ravel(); t=np.concatenate([np.stack([a,b,c],1),np.stack([a,c,d],1)]); U=np.stack([u*lu,v*lv],-1).reshape(-1,2)
    if double: k=len(p); return Forme(np.concatenate([p,p]),np.concatenate([t,t[:,::-1]+k]),np.concatenate([U,U]),zone,None,np.concatenate([np.zeros(k,int),np.ones(k,int)]))
    return Forme(p,t,U,zone)
@njit(parallel=True,fastmath=True,cache=True)
def _creux(P,N,A,B,C,D,loin,sol,mn,mx):
    n=len(P); r=np.empty(n)
    for i in prange(n):
        nx,ny,nz=N[i]; ox,oy,oz=P[i,0]+nx*.003,P[i,1]+ny*.003,P[i,2]+nz*.003; s=0.; w=0.
        for k in range(len(D)):
            dx,dy,dz=D[k]; c=dx*nx+dy*ny+dz*nz
            if c<=.02: continue
            w+=c; t=loin
            if sol and dy<-1e-4: t=min(t,max(oy,0.)/-dy)
            ix=1/(dx if abs(dx)>1e-9 else 1e-9); iy=1/(dy if abs(dy)>1e-9 else 1e-9); iz=1/(dz if abs(dz)>1e-9 else 1e-9)
            for g in range(len(mn)):
                x1,x2=(mn[g,0]-ox)*ix,(mx[g,0]-ox)*ix; y1,y2=(mn[g,1]-oy)*iy,(mx[g,1]-oy)*iy; z1,z2=(mn[g,2]-oz)*iz,(mx[g,2]-oz)*iz; e=max(min(x1,x2),min(y1,y2),min(z1,z2)); f=min(max(x1,x2),max(y1,y2),max(z1,z2))
                if f<max(e,0.) or e>t: continue
                for j in range(g*64,min((g+1)*64,len(A))):
                    ax,ay,az=A[j]; e1x,e1y,e1z=B[j,0]-ax,B[j,1]-ay,B[j,2]-az; e2x,e2y,e2z=C[j,0]-ax,C[j,1]-ay,C[j,2]-az; px,py,pz=dy*e2z-dz*e2y,dz*e2x-dx*e2z,dx*e2y-dy*e2x; de=e1x*px+e1y*py+e1z*pz
                    if abs(de)<1e-14: continue
                    q=1/de; tx,ty,tz=ox-ax,oy-ay,oz-az; u=(tx*px+ty*py+tz*pz)*q
                    if u<0 or u>1: continue
                    qx,qy,qz=ty*e1z-tz*e1y,tz*e1x-tx*e1z,tx*e1y-ty*e1x; v=(dx*qx+dy*qy+dz*qz)*q
                    if v<0 or u+v>1: continue
                    h=(e2x*qx+e2y*qy+e2z*qz)*q
                    if h>1e-5 and h<t: t=h
            s+=c*(t/loin)**.6
        r[i]=s/max(w,1e-6)
    return r
CASES=["herbe","herbe_haute","graminee","marguerite","tulipe","cosmos","lavande","lupin","tournesol","rose_tremiere","rosier","hortensia","narcisse","salade","carotte","tomate","roseau","menthe","geranium","fougere","mais","pensee","pampa","pivoine"]   # verdure.py
class Meuble:
    """Des formes, ce qu'il faut savoir pour vivre avec (boîtes, places, surfaces, lampes), et l'export."""
    def __init__(s): s.f=[]; s.boites=[]; s.places=[]; s.dessus=[]; s.lampes=[]; s.plus={}
    def __call__(s,f,x=0.,y=0.,z=0.,r=None,e=None): s.f.append(f.bouge(x,y,z,r,e)); return f
    def planche(s,x0,y0,z0,x1,y1,z1,zone=0,r=.006,**k): return s(boite(x1-x0,y1-y0,z1-z0,zone,r,**k),(x0+x1)/2,(y0+y1)/2,(z0+z1)/2)
    def corps(s,x0,y0,z0,x1,y1,z1,a=0.,**k): s.boites.append(dict(b=[round(float(q),3) for q in((x0+x1)/2,(y0+y1)/2,(z0+z1)/2,(x1-x0)/2,(y1-y0)/2,(z1-z0)/2,a)],**k)); return s
    def place(s,genre,y,x0,z0,x1,z1,**k): s.places.append(dict(genre=genre,y=round(float(y),3),r=[round(float(q),3) for q in(x0,z0,x1,z1)],**k)); return s
    def pose(s,y,x0,z0,x1,z1): s.dessus.append([round(float(q),3) for q in(y,x0,z0,x1,z1)]); return s
    def touffes(s,espece,c,r,n,taille,f=2,fl=3,co=4):
        """Du feuillage : n touffes dans un ovale (centre c, rayons r). Le jeu les fait pousser (scripts/maison/verdure.gd), rien n'est dans la maille."""
        r=(r,)*3 if np.isscalar(r) else r; L=s.plus.setdefault("feuilles",[]); L.append([espece,*(round(float(q),3) for q in(*c,*r)),n,round(float(taille),3),f,fl,co,len(L)+1]); return s
    def cartes(s,case,x,z,n,h,l,lx=0.,lz=0.,y=0.,f=2,fl=3,co=4):
        """Des plantes peintes, debout : n cartes de l x h, éparpillées dans un rectangle de demi-côtés lx, lz. case : son nom dans verdure.py."""
        L=s.plus.setdefault("plantes",[]); L.append([CASES.index(case),*(round(float(q),3) for q in(x,y,z,lx,lz)),n,round(float(h),3),round(float(l),3),f,fl,co,len(L)+1]); return s
    def etendue(s):
        """Les coins de tout ce qui pousse."""
        p=[]
        for q in s.plus.get("feuilles",[]): c,r,t=np.array(q[1:4]),np.array(q[4:7]),q[8]*.42; p+=[c-r-t,c+r+t]
        for q in s.plus.get("plantes",[]): x,y,z,lx,lz=q[1:6]; h,l=q[7:9]; p+=[np.array((x-lx-l*.40,y,z-lz-l*.40)),np.array((x+lx+l*.40,y+h*.92,z+lz+l*.40))]
        return np.array(p).reshape(-1,3)
    def lampe(s,x,y,z,r=.04,force=1.,abat=0,couleur=(1.,.60,.30)): s.lampes.append(dict(ou=[round(float(q),3) for q in(x,y,z)],r=r,force=force,abat=abat,couleur=couleur)); return s
    def maille(s,rayons=72,sol=True,loin=.55):
        P=[];N=[];U=[];Z=[];A=[];T=[];b=0
        for f in s.f: P.append(f.p); N.append(f.normales()); U.append(f.uv); Z.append(f.zone); A.append(f.ar); T.append(f.t+b); b+=len(f.p)
        J=np.concatenate([np.full(len(f.p),getattr(f,'jour',0.)) for f in s.f]); P,N,U,Z,A,T=map(np.concatenate,(P,N,U,Z,A,T)); a,b_,c=(P[T[:,i]] for i in range(3)); ok=np.linalg.norm(np.cross(b_-a,c-a),axis=1)>1e-11; T=T[ok]; a,b_,c=a[ok],b_[ok],c[ok]
        i=np.arange(rayons)+.5; y=1-2*i/rayons; q=np.sqrt(1-y*y); D=np.stack([q*np.cos(i*2.39996323),y,q*np.sin(i*2.39996323)],1); m=(len(a)+63)//64; mn=np.array([np.minimum(np.minimum(a[k*64:k*64+64],b_[k*64:k*64+64]),c[k*64:k*64+64]).min(0) for k in range(m)]); mx=np.array([np.maximum(np.maximum(a[k*64:k*64+64],b_[k*64:k*64+64]),c[k*64:k*64+64]).max(0) for k in range(m)])
        ao=np.maximum(_creux(P,N,a,b_,c,D,loin,sol,mn,mx),J); return P,N,U,Z,ao,A,T
def soude(P,N,U,C,T):
    """Un seul point quand tout est pareil : moins à dessiner."""
    k=np.concatenate([np.round(P*8000),np.round(N*60),np.round(U*500),C],1).astype(np.int64); _,i,j=np.unique(k,axis=0,return_index=True,return_inverse=True); return P[i],N[i],U[i],C[i],j.reshape(-1)[T]
def ecrit_glb(chemin,P,N,U,C,T):
    """Un .glb tout simple : une maille, une matière."""
    P=P.astype("<f4"); N=N.astype("<f4"); U=U.astype("<f4"); C=C.astype(np.uint8); I=T.astype("<u4" if len(P)>65535 else "<u2").reshape(-1); B=b""; vues=[]; acc=[]
    for a,ct,ty,cible,n in((P,5126,"VEC3",34962,0),(N,5126,"VEC3",34962,0),(U,5126,"VEC2",34962,0),(C,5121,"VEC4",34962,1),(I,5125 if I.dtype==np.dtype("<u4") else 5123,"SCALAR",34963,0)):
        d=a.tobytes(); vues.append(dict(buffer=0,byteOffset=len(B),byteLength=len(d),target=cible)); q=dict(bufferView=len(vues)-1,componentType=ct,count=len(a),type=ty)
        if n: q["normalized"]=True
        if len(acc)==0: q["min"]=[float(x) for x in P.min(0)]; q["max"]=[float(x) for x in P.max(0)]
        acc.append(q); B+=d+b"\0"*((4-len(d)%4)%4)
    j=dict(asset=dict(version="2.0",generator="atelier/maison"),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name="Meuble")],meshes=[dict(primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,TEXCOORD_0=2,COLOR_0=3),indices=4)])],accessors=acc,bufferViews=vues,buffers=[dict(byteLength=len(B))]); t=json.dumps(j,separators=(",",":")).encode(); t+=b" "*((4-len(t)%4)%4)
    open(chemin,"wb").write(struct.pack("<III",0x46546C67,2,28+len(t)+len(B))+struct.pack("<II",len(t),0x4E4F534A)+t+struct.pack("<II",len(B),0x004E4942)+B)
