# salon.py : la lumière du salon, exactement comme dans chat_peint.gdshaderinc, pour savoir ce qu'un poil renvoie
from lampe import *; from numba import prange
W3=np.array([.3,.5,.2]); REB=np.array([1.42,1.56,1.86]); NOIR=np.array([.0034,.0031,.0029]); CIEL=np.array([6.6,7.,7.4])
_h=cv2.imread(R+"decor/murs.hdr",cv2.IMREAD_UNCHANGED)[...,::-1].astype(np.float32); _n=3
for _ in range(_n): _h=(_h[::2,::2]+_h[1::2,::2]+_h[::2,1::2]+_h[1::2,1::2])/4      # LOD 3, puis 4, mêlés
_g=(_h[::2,::2]+_h[1::2,::2]+_h[::2,1::2]+_h[1::2,1::2])/4; _u=np.stack([cv2.warpAffine(np.pad(_g[...,i],((1,1),(1,1)),mode="wrap").astype(np.float32),np.float32([[2,0,.5-2],[0,2,.5-2]]),(_h.shape[1],_h.shape[0]),flags=cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE) for i in range(3)],-1); MUR=(.4*_h+.6*_u).astype(np.float64)*REB
MURL=((MUR@W3)).astype(np.float64)
def lieu(v):
    d=json.load(open(f"lieu_{v}.json")); H=np.array(d["H"]).reshape(3,4); p=np.array(d["tete"][:3]); i=np.array([(p[0]+2.25)*4,(p[2]+1.85)*4.04762,3.8*np.log((max(p[1],0)+.25)/.27)]); S4=np.array([d["sonde_"+q] for q in"rvb"]).reshape(3,8,18,19,4); from scipy.ndimage import map_coordinates as mc; s=np.array([[mc(S4[c,...,k],[[i[2]],[i[1]],[i[0]]],order=1,mode="nearest")[0] for k in range(4)] for c in range(3)]); return H,np.array(d["corps"]),np.array(d["tete"]),s
@njit(fastmath=True,cache=True)
def ss(a,b,x): t=(x-a)/(b-a); t=0. if t<0 else 1. if t>1 else t; return t*t*(3-2*t)
@njit(fastmath=True,cache=True)
def un_reflet(tx,ty,tz,tv,n,v,vp0,vp1,vp2,nvp,l,ec,b):
    tl=tx*l[0]+ty*l[1]+tz*l[2]; s=(tl+tv-ec)/b; cone=(.86*np.exp(-.5*s*s)+.14*np.exp(-.055*s*s))/(b*2.9); a0,a1,a2=l[0]-tx*tl,l[1]-ty*tl,l[2]-tz*tl; q=.5+.5*(vp0*a0+vp1*a1+vp2*a2)/np.sqrt(max(nvp*(a0*a0+a1*a1+a2*a2),1e-5)); tour=np.sqrt(max(q,0.))*.25; k=1-np.sqrt(min(max(.5+.5*(l[0]*v[0]+l[1]*v[1]+l[2]*v[2]),0.),1.)); return (.06+tour)*cone*(.046+.954*k**5)*ss(-.22,.60,n[0]*l[0]+n[1]*l[1]+n[2]*l[2])
@njit(fastmath=True,cache=True)
def vers(p,x,y,z):
    a,b,c=x-p[0],y-p[1],z-p[2]; l=np.sqrt(a*a+b*b+c*c); return a/l,b/l,c/l
@njit(fastmath=True,cache=True)
def cache(p,l,corps):
    j=1.
    for i in range(len(corps)): d0,d1,d2=corps[i,0]-p[0],corps[i,1]-p[1],corps[i,2]-p[2]; r=corps[i,3]; b=d0*l[0]+d1*l[1]+d2*l[2]; h=np.sqrt(max(d0*d0+d1*d1+d2*d2-b*b,0.)); j*=1-(1-ss(r*.55,r*1.15,h))*ss(0.,r*.7,b)
    return j
@njit(fastmath=True,cache=True)
def mur(M,x,y,z):
    h,w=M.shape; u=(np.arctan2(x,-z)/(2*np.pi)+.5)*w-.5; q=np.arccos(min(max(y,-1.),1.))/np.pi*h-.5; i=int(np.floor(u)); j=int(np.floor(q)); a=u-i; b=q-j; j0=min(max(j,0),h-1); j1=min(max(j+1,0),h-1); return (M[j0,i%w]*(1-a)+M[j0,(i+1)%w]*a)*(1-b)+(M[j1,i%w]*(1-a)+M[j1,(i+1)%w]*a)*b
DP=np.array([(-1.26 if i<3 else -.50,.45+.65*(i%3),-2.) for i in range(6)]); DF=np.array([(-2.4,1.11 if i<2 else 1.79,.63 if i%2==0 else 1.37) for i in range(4)])
@njit(parallel=True,fastmath=True,cache=True)
def jeu(P,N,T,V,ang,ec,b,corps,sl,M):      # -> (points, inclinaisons, 3) : pièce, vitres, fond ; clartés seules, avant « dessus » et creux
    o=np.zeros((len(N),len(ang),3),np.float32); ici=sl[3]; aide=1+1.5*(1-ss(.05,.42,ici))
    for i in prange(len(N)):
        n=N[i]; v=V[i]; p=P[i]; L=np.zeros((10,3)); f=np.zeros(10)
        for k in range(10):
            q=DP[k] if k<6 else DF[k-6]; d0,d1,d2=q[0]-p[0],q[1]-p[1],q[2]-p[2]; l2=d0*d0+d1*d1+d2*d2; l=np.sqrt(l2); L[k,0]=d0/l; L[k,1]=d1/l; L[k,2]=d2/l; f[k]=(.455*max(-d2,0.) if k<6 else .49*max(-d0,0.))/(l*l2)
        po=cache(p,vers(p,-.88,1.10,-2.),corps); fe=cache(p,vers(p,-2.4,1.45,1.),corps); fond=max(sl[0]*n[0]+sl[1]*n[1]+sl[2]*n[2]+sl[3],.03)*aide
        for a in range(len(ang)):
            co=np.cos(ang[a]); si=np.sin(ang[a]); tx,ty,tz=T[i,0]*co+n[0]*si,T[i,1]*co+n[1]*si,T[i,2]*co+n[2]*si; tv=tx*v[0]+ty*v[1]+tz*v[2]; v0,v1,v2=v[0]-tx*tv,v[1]-ty*tv,v[2]-tz*tv; nvp=v0*v0+v1*v1+v2*v2; s=0.
            for k in range(10): s+=(po if k<6 else fe)*f[k]*un_reflet(tx,ty,tz,tv,n,v,v0,v1,v2,nvp,L[k],ec,b)
            tl=min(max(ec-tv,-.97),.97); r=np.sqrt(1-tl*tl); a0,a1,a2=v0+n[0]*.02,v1+n[1]*.02,v2+n[2]*.02; q=np.sqrt(a0*a0+a1*a1+a2*a2); a0/=q; a1/=q; a2/=q; b0,b1,b2=ty*a2-tz*a1,tz*a0-tx*a2,tx*a1-ty*a0; w=0.
            for k in range(3): 
                ph=(k-1)*1.35; c_=np.cos(ph); s_=np.sin(ph); l0,l1,l2=tx*tl+(a0*c_+b0*s_)*r,ty*tl+(a1*c_+b1*s_)*r,tz*tl+(a2*c_+b2*s_)*r; kk=1-np.sqrt(min(max(.5+.5*(l0*v[0]+l1*v[1]+l2*v[2]),0.),1.)); w+=mur(M,l0,l1,l2)*(.046+.954*kk**5)*(.26+.25*np.cos(ph*.5))*ss(-.30,.75,n[0]*l0+n[1]*l1+n[2]*l2)*(.34+.66*ss(-.85,.10,l1))
            o[i,a,0]=w*aide*min(max(ici/.40,.15),2.)*(.45+.55*r*r); o[i,a,1]=s; o[i,a,2]=fond
    return o
CL=CIEL@W3; NL=NOIR@(W3*REB)
def melange(o,gp,gc): return o[...,0]*gp+o[...,1]*CL*gc+o[...,2]*NL
if __name__=="__main__":
    for v in "FT":
        n=500; A,zz,q,I=carte(v,n); H,corps,te,s=lieu(v); sl=(s*W3[:,None]).sum(0); k=(q==1)&(I[...,11]<.1)&(I[...,9]>.52)&(I[...,1]>.33); P=I[k][:,:3]@H[:,:3].T+H[:,3]; N=un(I[k][:,3:6]); T=I[k][:,6:9]; T=un(T-N*(T*N).sum(1)[:,None]); V=un(np.array(CAM[v]["position"])@H[:,:3].T+H[:,3]-P); ang=np.radians(np.arange(-60,61,10.)); o=jeu(P,N,T,V,ang,0.,.24,corps,sl,MURL); print(v,"probe",s.round(3).tolist()); 
        for j,a in enumerate(ang): print(round(np.degrees(a)),"pièce",np.quantile(o[:,j,0],[.05,.5,.95]).round(4),"vitres",(np.quantile(o[:,j,1],[.05,.5,.95])*CL).round(4),"fond",(o[:,j,2].mean()*NL).round(4))
