"""Les petites images du catalogue pour les sols, les papiers peints, les tapis et les rideaux -> maison/vignettes/<genre>_<nom>.webp"""
import json,os,cv2,numpy as np
W=os.path.dirname(os.path.abspath(__file__))+"/../../maison/"; N=192; R=json.load(open(W+"revetements.json"))
rvb=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255; lin=lambda c:c**2.2
def peint(genre,nom,c,t):
    r=cv2.imread(W+f"{genre}/{nom}.webp")[...,::-1].astype(np.float32)/255; k=[lin(rvb(x)) for x in c]; k+= [k[0]]*(4-len(k))
    r=cv2.resize(r,t,interpolation=cv2.INTER_AREA); m=lambda a,b,q:a+(b-a)*q[...,None]; o=m(m(k[0],k[1],r[...,1]),m(k[2],k[3],r[...,1]),r[...,2])*(2*r[...,:1]); return np.clip(o,0,1)**(1/2.2)
def coins(h,l,q): y,x=np.mgrid[0:h,0:l]+.5; d=np.hypot(np.maximum(np.abs(x-l/2)-l/2+q,0),np.maximum(np.abs(y-h/2)-h/2+q,0)); return np.clip(q-d+.5,0,1)
def ecrit(n,o,a):
    im=np.zeros((N,N,4),np.float32); h,l=a.shape; y,x=(N-h)//2,(N-l)//2; im[y:y+h,x:x+l]=np.dstack([o[...,::-1],a]); s=im[...,3].copy(); s=cv2.GaussianBlur(np.roll(s,3,0),(0,0),4)*.25
    A=im[...,3]+s*(1-im[...,3]); C=im[...,:3]*im[...,3:]/np.maximum(A,1e-4)[...,None]+np.array([.15,.2,.25])*((s*(1-im[...,3]))/np.maximum(A,1e-4))[...,None]; cv2.imwrite(W+f"vignettes/{n}.webp",(np.dstack([C,A])*255+.5).clip(0,255).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,90])
for genre in("sols","papiers"):
    for nom,f in R[genre].items():
        m=f["metres"] if not isinstance(f["metres"],list) else f["metres"][0]; voit=1.7 if genre=="sols" else 1.1; q=peint(genre,nom,f["couleurs"][0],(256,256)); n=max(1,int(np.ceil(voit/m)))
        q=np.tile(q,(n,n,1)); c=min(q.shape[0],max(40,int(256*voit/m))); q=cv2.resize(q[:c,:c],(168,168),interpolation=cv2.INTER_AREA); ecrit(f"{genre}_{nom}",q,coins(168,168,20))
for nom,f in R["tapis"].items():
    m=f["metres"] if isinstance(f["metres"],list) else [f["metres"]]*2; k=176/max(m); t=(int(m[0]*k),int(m[1]*k)); ecrit("tapis_"+nom,peint("tapis",nom,f["couleurs"][0],t),coins(t[1],t[0],min(t)/2 if f.get("rond") else 7))
RI=dict(lin=("#EFE4CF",150,5,1.),voile=("#F7F3EA",150,8,.62),velours=("#B5483C",150,4,1.),court=("#E9C27C",92,6,1.),store=("#D9C39A",104,0,1.))
for nom,(c,h,p,a) in RI.items():
    x=np.linspace(0,1,168); y=np.linspace(0,1,h)[:,None]; o=np.zeros((h,168,3),np.float32); al=np.full((h,168),a,np.float32)
    if p: d=np.abs(x-.5)*2; g=.80+.24*np.sin(x*np.pi*2*p*2)*(.6+.4*y); al*=(d>.26+.10*np.sin(y*np.pi)*(1 if nom!="court" else .4)-.0)
    else: g=.86+.16*np.abs(np.sin(y*np.pi*4))*np.ones(168)
    o[:]=lin(rvb(c)); o=np.clip(o*(g*np.ones((h,1)))[...,None],0,1)**(1/2.2)
    F=np.zeros((168,168,3),np.float32); F[:]=(.72,.85,.90); F[100:]=(.66,.80,.56); A=coins(168,168,14); F[:,82:86]=(.95,.93,.88); F[70:74]=(.95,.93,.88); F[:14]=(.93,.89,.82); F[5:10,6:162]=(.60,.40,.24); F[10:10+h]=F[10:10+h]*(1-al[...,None])+o*al[...,None]; ecrit("rideaux_"+nom,F,A)
