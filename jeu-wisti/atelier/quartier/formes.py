# Les formes du quartier, en numpy : boîtes aux bords cassés, tubes, tours de potier, panneaux percés. Repère du jeu (x, y vers le haut, z).
import math,numpy as np
METRES={"crepi":3.,"pierre":2.,"tuiles":2.,"bois":1.,"ecorce":1.,"uni":3.,"vitre":1.,"dalles":3.}
def h(c): return tuple(((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in(1,3,5)) if isinstance(c,str) else tuple(c)
def tour(a): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); return np.array(((c,0,s),(0,1,0),(-s,0,c)))
def penche(a,axe="x"): c,s=math.cos(math.radians(a)),math.sin(math.radians(a)); return np.array(((1,0,0),(0,c,-s),(0,s,c))) if axe=="x" else np.array(((c,-s,0),(s,c,0),(0,0,1)))
class Tas:
    """Des triangles, chacun avec sa matière, ses coordonnées d'image, sa normale et sa teinte ; les grands panneaux gardent leur place dans l'image de lumière."""
    def __init__(s,graine=3): s.P=[];s.N=[];s.U=[];s.T=[];s.M=[];s.G=[];s.grands=[];s.rng=np.random.default_rng(graine)
    def tri(s,m,P,U,N,t=(1,1,1),grand=-1,coin=None):
        P,U,N=np.array(P,float),np.array(U,float),np.array(N,float); n=len(P); c=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); bon=(np.linalg.norm(c,axis=1)>1e-9); inv=(c*N.mean(1)).sum(1)<0
        P[inv]=P[inv][:,[0,2,1]]; U[inv]=U[inv][:,[0,2,1]]; N[inv]=N[inv][:,[0,2,1]]; G=np.zeros((n,3,2))-1 if coin is None else np.array(coin,float)
        if coin is not None: G[inv]=G[inv][:,[0,2,1]]
        s.P.append(P[bon]); s.U.append(U[bon]/METRES[m]); s.N.append(N[bon]); s.T.append(np.broadcast_to(np.asarray(h(t)),(bon.sum(),3))); s.M+= [m]*int(bon.sum()); s.G.append(np.dstack([G[bon],np.full((bon.sum(),3,1),grand)]))
    def quads(s,m,Q,N,U=None,t=(1,1,1),axes=None):
        """Q : (n,4,3) dans l'ordre du tour. N : normale commune (3,), par quad (n,3) ou par coin (n,4,3)."""
        Q=np.asarray(Q,float).reshape(-1,4,3); n=len(Q); N=np.asarray(N,float); N=np.broadcast_to(N[None,None],(n,4,3)) if N.ndim==1 else(np.repeat(N[:,None],4,1) if N.ndim==2 else N)
        if U is None:
            if axes is None: k=abs(N[0,0]).argmax(); axes={0:((0,0,1),(0,-1,0)),1:((1,0,0),(0,0,1)),2:((1,0,0),(0,-1,0))}[k]
            U=np.stack([Q@np.array(axes[0],float),Q@np.array(axes[1],float)],-1)
        for k in range(n):
            a,b=np.linalg.norm(Q[k,1]-Q[k,0]),np.linalg.norm(Q[k,3]-Q[k,0]); g=-1; c=None
            if min(a,b)>.42 and a*b>.4: g=len(s.grands); s.grands.append((a,b)); e=np.array(((0,0),(1,0),(1,1),(0,1.))); c=e[[[0,1,2],[0,2,3]]]
            i=[[0,1,2],[0,2,3]]; s.tri(m,Q[k][i],np.asarray(U)[k][i],N[k][i],t,g,c)
    def boite(s,m,centre,demi,R=np.eye(3),t=(1,1,1),b=.012,hasard=None,sauf=()):
        """Boîte pleine aux arêtes cassées. sauf : faces inutiles (« bas », « dos »...)."""
        H=np.array(demi,float); b=min(b,H.min()*.45); C=np.array(centre,float); R=np.asarray(R); d=s.rng.uniform(0,1,2)*METRES[m] if hasard is None else np.array(hasard,float); noms={(1,-1):"bas",(1,1):"haut",(2,-1):"devant",(2,1):"dos",(0,-1):"gauche",(0,1):"droite"}
        for a in range(3):
            i,j=[(2,1),(0,2),(0,1)][a]
            for sg in(-1,1):
                if noms[(a,sg)] in sauf: continue
                q=np.zeros((4,3)); q[:,a]=sg*H[a]; q[:,i]=np.array((-1,1,1,-1))*(H[i]-b); q[:,j]=np.array((-1,-1,1,1))*(H[j]-b); n=np.zeros(3); n[a]=sg; U=np.stack([q[:,i],-q[:,j]],-1)+d; s.quads(m,(q@R.T+C)[None],n@R.T,U[None],t)
        if b<=0: return
        for a in range(3):      # arêtes le long de l'axe a
            i,j=[(1,2),(0,2),(0,1)][a]
            for si in(-1,1):
                for sj in(-1,1):
                    q=np.zeros((4,3)); q[:,a]=np.array((-1,1,1,-1))*(H[a]-b); q[:2,i]=si*H[i]; q[:2,j]=sj*(H[j]-b); q[2:,i]=si*(H[i]-b); q[2:,j]=sj*H[j]; n1=np.zeros(3); n1[i]=si; n2=np.zeros(3); n2[j]=sj; n=np.stack([n1*.8+n2*.35]*2+[n2*.8+n1*.35]*2); n/=np.linalg.norm(n,axis=1,keepdims=True); U=np.stack([q[:,a],np.array((0,0,b,b))],-1)+d; s.quads(m,(q@R.T+C)[None],(n@R.T)[None],U[None],t)
    def tube(s,m,P,rayons,n=8,t=(1,1,1),bouts=False):
        P=np.asarray(P,float); r=np.broadcast_to(np.asarray(rayons,float),(len(P),)); d=np.gradient(P,axis=0); d/=np.linalg.norm(d,axis=1,keepdims=True); u=np.cross(d[0],(0,0,1.) if abs(d[0][2])<.9 else (1.,0,0)); u/=np.linalg.norm(u); A=np.linspace(0,2*np.pi,n+1); X=[];Nn=[];lg=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]
        for k in range(len(P)): u=u-d[k]*(u@d[k]); u/=np.linalg.norm(u); w=np.cross(d[k],u); q=np.cos(A)[:,None]*u+np.sin(A)[:,None]*w; Nn.append(q); X.append(P[k]+q*r[k])
        X,Nn=np.array(X),np.array(Nn); tour_=max(1,round(2*np.pi*r.max()/METRES[m]))*METRES[m]; U=np.stack([np.broadcast_to(A/(2*np.pi)*tour_,X.shape[:2]),np.broadcast_to(-lg[:,None],X.shape[:2])],-1)
        i,j=np.meshgrid(np.arange(len(P)-1),np.arange(n),indexing="ij"); i,j=i.ravel(),j.ravel(); g=lambda Z:np.stack([Z[i,j],Z[i,j+1],Z[i+1,j+1],Z[i+1,j]],1); a,b,c=g(X),g(Nn),g(U); k=[[0,1,2],[0,2,3]]; s.tri(m,a[:,k].reshape(-1,3,3),c[:,k].reshape(-1,3,2),b[:,k].reshape(-1,3,3),t)
        if bouts:
            for e,sg in((0,-1),(-1,1)): c=P[e]; q=X[e]; s.tri(m,np.stack([np.broadcast_to(c,(n,3)),q[:-1],q[1:]],1),np.stack([np.zeros((n,2)),(q[:-1]-c)[:,[0,2]],(q[1:]-c)[:,[0,2]]],1),np.broadcast_to(d[e]*sg,(n,3,3)),t)
    def tourne(s,m,profil,centre,n=20,t=(1,1,1),R=np.eye(3),doux=38.):
        """Tour de potier : profil (rayon, hauteur) de bas en haut, dehors puis dedans."""
        p=np.array(profil,float); e=np.diff(p,axis=0); no=np.stack([e[:,1],-e[:,0]],-1); no/=np.maximum(np.linalg.norm(no,axis=1,keepdims=True),1e-9); A=np.linspace(0,2*np.pi,n+1); C=np.array(centre,float); lg=np.r_[0,np.cumsum(np.linalg.norm(e,axis=1))]; mx=p[:,0].max(); tr=max(1,round(2*np.pi*mx/METRES[m]*2))*METRES[m]/2
        for k in range(len(e)):
            n0,n1=no[k].copy(),no[k].copy()
            if k and no[k-1]@no[k]>math.cos(math.radians(doux)): n0=no[k-1]+no[k]
            if k<len(e)-1 and no[k+1]@no[k]>math.cos(math.radians(doux)): n1=no[k+1]+no[k]
            f=lambda q,a:np.stack([q[0]*np.cos(a),np.full_like(a,q[1]),q[0]*np.sin(a)],-1); a0,a1=A[:-1],A[1:]; Q=np.stack([f(p[k],a0),f(p[k],a1),f(p[k+1],a1),f(p[k+1],a0)],1)@np.asarray(R).T+C; Nn=np.stack([f(n0,a0),f(n0,a1),f(n1,a1),f(n1,a0)],1); Nn/=np.linalg.norm(Nn,axis=-1,keepdims=True); U=np.stack([np.stack([a0,a1,a1,a0],1)/(2*np.pi)*tr,np.broadcast_to(-np.array((lg[k],lg[k],lg[k+1],lg[k+1])),(n,4))],-1); i=[[0,1,2],[0,2,3]]; s.tri(m,Q[:,i].reshape(-1,3,3),U[:,i].reshape(-1,3,2),(Nn@np.asarray(R).T)[:,i].reshape(-1,3,3),t)
    def boule(s,m,centre,r,t=(1,1,1),n=8,k=5,ecrase=1.): s.tourne(m,[(r*math.sin(a)+1e-5,-r*ecrase*math.cos(a)) for a in np.linspace(0,math.pi,k+1)],centre,n,t,doux=80)
    def caillou(s,m,centre,R3,t=(1,1,1),graine=0):
        g=np.random.default_rng(graine); n,k=12,8; A=np.linspace(0,2*np.pi,n+1); B=np.linspace(0,np.pi,k+1); d=np.stack([np.sin(B)[:,None]*np.cos(A),np.broadcast_to(np.cos(B)[:,None],(k+1,n+1)),np.sin(B)[:,None]*np.sin(A)],-1); w=g.normal(size=(4,3)); f=1+sum(.10*np.sin(d@v*2.3+g.uniform(0,6)) for v in w); X=d*f[...,None]*np.array(R3); c=np.array(centre,float); Nn=d/np.array(R3); Nn/=np.linalg.norm(Nn,axis=-1,keepdims=True); i,j=[q.ravel() for q in np.meshgrid(np.arange(k),np.arange(n),indexing="ij")]; q=lambda Z:np.stack([Z[i,j],Z[i,j+1],Z[i+1,j+1],Z[i+1,j]],1); z=[[0,1,2],[0,2,3]]; U=np.stack([X[...,0]+X[...,2]*.6,-X[...,1]+X[...,2]*.3],-1); s.tri(m,(q(X)[:,z]).reshape(-1,3,3)+c,q(U)[:,z].reshape(-1,3,2),q(Nn)[:,z].reshape(-1,3,3),t)
    def fini(s):
        s.P,s.N,s.U,s.T,s.G=[np.concatenate(q) for q in(s.P,s.N,s.U,s.T,s.G)]; s.M=np.array(s.M); return s
def range_rectangles(tailles,L,dens):      # étagères : place de chaque panneau dans l'image de lumière (en points)
    t=np.maximum(np.ceil(np.array(tailles)*dens).astype(int),2)+3; o=np.argsort(-t[:,1]); R=np.zeros((len(t),2),int); x=y=hh=0
    for i in o:
        w,k=t[i]
        if x+w>L: x=0; y+=hh; hh=0
        if hh==0: hh=k
        R[i]=(x,y); x+=w
    return R,t-3,y+hh
