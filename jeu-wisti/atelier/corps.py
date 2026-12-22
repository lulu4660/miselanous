"""Remodèle le corps du chat de base : proportions d'un vrai chat, mesurées en unités de 10 cm, sol à z=0.
Des repères pris sur la peau (coupes du tronc, des pattes, de la queue) sont déplacés, le reste suit en douceur."""
import numpy as np
# ligne du dos et du ventre : (y,z) avant -> (y,z) après
DOS=[(-2.6,-2.47,4.11),(-2.4,-2.23,3.88),(-2.2,-2.01,3.67),(-2.0,-1.86,3.49),(-1.6,-1.46,3.39),(-1.2,-1.08,3.34),(-.6,-.52,3.33),(0,.02,3.38),(.6,.55,3.45),(1.,.90,3.44),(1.4,1.25,3.35),(1.8,1.56,3.18)]
VENTRE=[(-3.0,-2.89,2.90),(-2.8,-2.65,2.48),(-2.6,-2.45,2.16),(-2.4,-2.20,1.92),(-2.,-1.80,1.74),(-1.6,-1.45,1.67),(-1.2,-1.10,1.67),(-.8,-.75,1.71),(-.4,-.38,1.77),(0,0,1.86),(.4,.36,1.97),(.8,.70,2.08)]
# largeur du tronc : y avant, y après, demi-largeur, hauteur du point le plus large
LARGE=[(-2.6,-2.5,.67,3.20),(-2.2,-2.06,.75,2.80),(-1.8,-1.66,.77,2.64),(-1.4,-1.28,.76,2.50),(-1.,-.9,.73,2.46),(-.4,-.35,.72,2.46),(.2,.2,.70,2.55),(.6,.55,.74,2.50),(1.,.90,.76,2.50),(1.4,1.23,.69,2.55),(1.8,1.55,.52,2.60)]
# pattes : z avant, z après, y avant, y arrière, x intérieur, x extérieur (None = laissé au tronc)
AVANT=[(.12,.12,-2.10,-1.64,.11,.57),(.25,.25,-2.07,-1.56,.13,.55),(.40,.39,-1.82,-1.50,.17,.51),(.55,.53,-1.80,-1.46,.18,.50),(.75,.70,-1.81,-1.44,.18,.51),(1.,.92,-1.83,-1.40,.17,.53),(1.25,1.14,-1.86,-1.34,.16,.56),(1.5,1.36,-1.91,-1.27,.15,.60),(1.7,1.55,-1.98,None,None,.63),(1.9,1.75,-2.08,None,None,.67),(2.1,1.95,-2.22,None,None,.69)]
ARRIERE=[(.12,.12,1.10,1.66,.12,.56),(.25,.25,1.12,1.76,.13,.55),(.40,.40,1.40,1.78,.17,.51),(.55,.54,1.44,1.79,.18,.50),(.75,.72,1.45,1.80,.18,.50),(1.,.95,1.42,1.85,.17,.52),(1.25,1.17,1.02,1.79,.15,.57),(1.5,1.40,.58,1.64,.13,.64),(1.7,1.60,.32,1.55,.11,.69),(1.9,1.80,.17,1.54,None,.74),(2.1,2.0,.12,1.57,None,.76),(2.3,2.18,.13,1.61,None,.77)]
QUEUE0=[(1.45,3.40),(1.95,3.30),(2.5,3.02),(3.05,2.68),(3.55,2.22),(4.02,1.80),(4.45,1.52),(4.97,1.22)]
QUEUE1=[(1.28,3.12),(1.70,2.96),(2.14,2.70),(2.60,2.38),(3.05,2.04),(3.50,1.74),(3.95,1.50),(4.42,1.32)]
R_QUEUE=[0,.25,.21,.19,.175,.16,.14,.10]
COU=.16      # le corps est rapproché de la tête : cou plus court
def avance(y): return y-COU*np.clip((np.asarray(y,float)+2.85)/.85,0,1)
# Wisti est costaud (photos de profil assis et de dos) : tronc plus profond et plus large
VENTRE=[(a,b,c-.15*float(np.interp(b,[-2.65,-2.2,-1.5,-.4,.7],[0,.75,1,1.1,.9]))) for a,b,c in VENTRE]; DOS=[(a,b,c+.05*float(np.interp(b,[-2.3,-1.5,.9,1.5],[0,1,1,0]))) for a,b,c in DOS]
LARGE=[(a,b,c*float(np.interp(b,[-2.5,-1.7,-.4,.9,1.55],[1.08,1.13,1.27,1.25,1.17])),d-.04) for a,b,c,d in LARGE]
DOS,VENTRE,LARGE=[[(a,float(avance(b)),*r) for a,b,*r in t] for t in(DOS,VENTRE,LARGE)]
AVANT,ARRIERE=[[(a,b,float(avance(c)),None if d is None else float(avance(d)),*r) for a,b,c,d,*r in t] for t in(AVANT,ARRIERE)]; QUEUE1=[(float(avance(a)),b) for a,b in QUEUE1]
def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def reperes(V,F):
    E=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0); A,B=[],[]
    def coupe(ax,c):
        a,b=V[E[:,0]],V[E[:,1]]; k=(a[:,ax]-c)*(b[:,ax]-c)<0; t=(c-a[k,ax])/(b[k,ax]-a[k,ax]); return a[k]+t[:,None]*(b[k]-a[k])
    def pose(p,q):
        for s in((1,-1) if abs(p[0])>.02 else (0,)): A.append((s*abs(p[0]),p[1],p[2])); B.append((s*abs(q[0]),q[1],q[2]))
    for y,y1,z1 in DOS: p=coupe(1,y); p=p[np.abs(p[:,0])<.10]; pose((0,y,p[:,2].max()),(0,y1,z1))
    for y,y1,z1 in VENTRE: p=coupe(1,y); p=p[np.abs(p[:,0])<.10]; pose((0,y,p[p[:,2]>1.4][:,2].min()),(0,y1,z1))
    d=np.array(DOS); v=np.array(VENTRE)
    for y,y1,w1,zw1 in LARGE:      # tout le tour du tronc suit la largeur
        p=coupe(1,y); h=p[np.abs(p[:,0])<.10][:,2].max(); h1=np.interp(y,d[:,0],d[:,2]); p=p[p[:,2]>2.15]; j=np.abs(p[:,0]).argmax(); w,zw=abs(p[j,0]),p[j,2]
        for f in(.5,.8,1.): 
            hh=zw+(h-zw)*(1-f**2)**.5; c=p[(p[:,2]>=zw-.02)&(np.abs(np.abs(p[:,0])/w-f)<.06)]
            if len(c): z=np.median(c[:,2]); pose((f*w,y,z),(f*w1,y1,zw1+(z-zw)/(h-zw)*(h1-zw1)))
        lo=2.2; c=p[(p[:,2]<lo+.12)&(p[:,0]>.3)]
        if -1.3<y<.5 and len(c): i=c[:,0].argmax(); b0=np.interp(y,v[:,0],p[:,2].min()*0+np.array([2.82,2.2,1.95,1.79,1.68,1.68,1.7,1.74,1.78,1.84,1.92,2.0])); b1=np.interp(y,v[:,0],v[:,2]); pose(c[i],(c[i][0]/w*w1,y1,b1+(c[i][2]-b0)/(zw-b0)*(zw1-b1)))
    for tab,(y0,y9) in((AVANT,(-3.3,-1.0)),(ARRIERE,(.2,2.6))):
        for z,z1,ya,yb,xa,xb in tab:
            p=coupe(2,z); p=p[(p[:,1]>y0)&(p[:,1]<y9)&(p[:,0]>.03)]; lo,hi=p.min(0),p.max(0)
            if z>=1.7 and tab is AVANT: hi[1]=-1.7
            if xa is None: xm=(.35,.40)
            fx=lambda x:np.interp(x,[lo[0],hi[0]],[xa if xa is not None else lo[0],xb]); fy=lambda y:np.interp(y,[lo[1],hi[1]],[ya,yb if yb is not None else ya+(hi[1]-lo[1])*.8])
            a=p[p[:,1].argmin()]; pose(a,(fx(a[0]),ya,z1))
            if yb is not None: a=p[p[:,1].argmax()]; pose(a,(fx(a[0]),yb,z1))
            a=p[p[:,0].argmax()]; pose(a,(xb,fy(a[1]),z1))
            if xa is not None: a=p[p[:,0].argmin()]; pose(a,(xa,fy(a[1]),z1))
    t0,t1=np.array(QUEUE0),np.array(QUEUE1)
    for i in range(1,8):
        def rep(t): d=t[min(i+1,7)]-t[i-1]; d=d/np.linalg.norm(d); return d,np.array([-d[1],d[0]])
        (da,na),(db,nb)=rep(t0),rep(t1); q=V-np.r_[0,t0[i]]; s=(np.abs(q[:,1:]@da)<.14)&(np.linalg.norm(q,axis=1)<.5)&(V[:,1]>1.9); r0=np.median(np.linalg.norm(np.c_[q[s,0],q[s,1:]@na],axis=1)) if s.sum()>4 else R_QUEUE[i]; r1=R_QUEUE[i]
        for x,h in((1,0),(0,1),(0,-1)): pose((x*r0,*(t0[i]+h*r0*na)),(x*r1,*(t1[i]+h*r1*nb)))
    # la tête ne bouge pas
    T=V[(V[:,1]<-2.98)&(V[:,2]>3.32)]; ch=[0]; dd=np.linalg.norm(T-T[0],axis=1)
    for _ in range(90): j=int(dd.argmax()); ch.append(j); dd=np.minimum(dd,np.linalg.norm(T-T[j],axis=1))
    for j in ch: A.append(T[j]); B.append(T[j])
    A,B=np.array(A,float),np.array(B,float); g=[]      # deux repères confondus : on n'en garde qu'un
    for i in range(len(A)):
        if all(np.linalg.norm(A[i]-A[j])>.035 for j in g): g.append(i)
    return A[g],B[g]
def deforme(V,F,lam=.004):
    A,B=reperes(V,F); K=np.linalg.norm(A[:,None]-A[None],axis=2); n=len(A); X=np.c_[A,np.ones(n)]
    M=np.block([[K-lam*np.eye(n)*0+0*K,X],[X.T,np.zeros((4,4))]]); M[:n,:n]-=lam*np.eye(n); S=np.linalg.solve(M,np.r_[B-A,np.zeros((4,3))])
    def f(Q):
        Q=np.atleast_2d(np.asarray(Q,float)); return Q+(np.linalg.norm(Q[:,None]-A[None],axis=2)@S[:n]+np.c_[Q,np.ones(len(Q))]@S[n:])*(1-smooth(-Q[:,1],2.80,3.02)*smooth(Q[:,2],3.15,3.45))[:,None]
    print("repères du corps",n,"écart",np.abs(f(A)-B).max().round(3)); return f
