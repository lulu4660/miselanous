# Le rideau : la vraie silhouette de Wisti qui marche (trotteur.gd) devant une lune peinte. python3 trotteur.py DOSSIER
import sys,os,glob,numpy as np,cv2; ICI=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,ICI+"/../piece"); from pinceau import peint
T=ICI+"/../../textures/"; rvb=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255; lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); NUIT=rvb("#16141a")
def ecrit(n,c,a): cv2.imwrite(T+n+".png",(np.dstack([c[...,::-1],a]).clip(0,1)*255+.5).astype(np.uint8)); print(n,c.shape)
L=[1-cv2.imread(p,0).astype(np.float32)/255 for p in sorted(glob.glob(sys.argv[1]+"/*.png"))[:12]]; h,w=195,260; P=[cv2.resize(cv2.GaussianBlur(m,(0,0),1.2),(w,h),interpolation=cv2.INTER_AREA) for m in L]
a=np.vstack([np.hstack(P[4*k:4*k+4]) for k in range(3)]); ecrit("ui/trotteur",np.ones(a.shape+(3,),np.float32)*rvb("#1b1820"),a)
N=360; y,x=(np.mgrid[0:N,0:N].astype(np.float32)-N/2+.5); r=np.hypot(x,y); R=N/2-14; k=lisse(y,-R,R)[...,None]; c=rvb("#fff3c9")*(1-k)+rvb("#ffc979")*k
c=peint(np.clip(c,0,1).astype(np.float32),np.zeros((N,N),np.int32),[(26,4,1,0,.05,.03,.03),(12,4,.8,.02,.04,.03,.03)],(np.arctan2(y,x)+np.pi/2).astype(np.float32),graine=4)[...,:3]; d=lisse(R-r,-1,1); halo=np.exp(-np.clip(r-R,0,None)/4.5)*.30*lisse(N/2-1-r,0,6)
A=np.maximum(d,halo*(1-d)); ecrit("ui/lune",c,A)
f=c*A[...,None]+NUIT*(1-A[...,None]); m=np.zeros((N,N),np.float32); y0=(N-h*356//300)//2+16; g=cv2.resize(P[0],(w*356//300,h*356//300)); m[y0:y0+g.shape[0],(N-g.shape[1])//2:(N-g.shape[1])//2+g.shape[1]]=g; ecrit("ouverture",f*(1-m[...,None])+rvb("#1b1820")*m[...,None],np.ones((N,N),np.float32))
