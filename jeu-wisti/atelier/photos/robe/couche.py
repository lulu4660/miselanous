# couche.py : comment son poil est couché, relevé sur chaque photo : sens dans la peau (tour) et inclinaison (leve). Aucune lumière gardée : elle sert à trouver l'inclinaison, puis on la jette.
from lampe import *; from numba import prange
EPS=.0012; BR=eval(os.environ.get('BR','(-50,6)'))
@njit(parallel=True,fastmath=True,cache=True)
def volume(N,T,V,Vi,ou,D,X,fond,ang,ec,b):      # clarté de chaque point pour chaque inclinaison
    o=np.zeros((len(N),len(ang)),np.float32)
    for i in prange(len(N)):
        n=N[i]; v=V[i]
        for a in range(len(ang)):
            c=np.cos(ang[a]); s_=np.sin(ang[a]); t=T[i]*c+n*s_; tv=t[0]*v[0]+t[1]*v[1]+t[2]*v[2]; vp=v-t*tv; nvp=(vp*vp).sum(); r=0.
            for k in range(len(D)):
                d=D[k]; tl=t[0]*d[0]+t[1]*d[1]+t[2]*d[2]; s=(tl+tv-ec)/b; cone=(.86*np.exp(-.5*s*s)+.14*np.exp(-.055*s*s))/(b*2.9); lp=d-t*tl; q=.5+.5*(vp*lp).sum()/np.sqrt(max(nvp*(lp*lp).sum(),1e-5)); tour=np.sqrt(max(q,0.))*.25
                kk=1-np.sqrt(min(max(.5+.5*(v*d).sum(),0.),1.)); f=.046+.954*kk**5; x=((n*d).sum()+.22)/.82; x=0. if x<0 else 1. if x>1 else x; r+=X[k]*(.06+tour)*cone*f*x*x*(3-2*x)*Vi[ou[i],k]
            o[i,a]=r+fond
    return o
def sens(L,ok,I,v,n):      # direction des poils visibles, ramenée dans la peau
    k=n/1000; l=np.log(np.maximum(L,3e-4)).astype(np.float32); G=lambda x,s:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s); o=ok.astype(np.float32); f=lambda x,s:G(x*o,s)/np.maximum(G(o,s),1e-3)
    h=np.where(ok,G(l,.8*k)-f(l,5*k),0); h/=np.sqrt(f(h*h,14*k)+.02**2); gx,gy=cv2.Sobel(h,cv2.CV_32F,1,0),cv2.Sobel(h,cv2.CV_32F,0,1); s=8*k; a,b,c=f(gx*gx,s),f(gy*gy,s),f(gx*gy,s); th=.5*np.arctan2(2*c,a-b)+np.pi/2; co=np.sqrt((a-b)**2+4*c*c)/(a+b+1e-6)      # th : le long du poil (image, y vers le bas)
    C=CAM[v]; X,Y,Z=[np.array(C[q]) for q in"xyz"]; N=un(I[...,3:6]); T=I[...,6:9]; T=un(T-N*(T*N).sum(-1)[...,None]); d=np.cos(th)[...,None]*X-np.sin(th)[...,None]*Y; nz=N@Z; w=d-Z*((d*N).sum(-1)/np.where(abs(nz)<.12,.12,nz))[...,None]; w=un(w); w*=np.sign((w*T).sum(-1))[...,None]; Bi=np.cross(N,T); be=np.arctan2((w*Bi).sum(-1),(w*T).sum(-1))
    p=lisse(co,.18,.55)*lisse(nz,.18,.45)*ok*(1-lisse(abs(be),1.1,1.45)); q=f(p*np.exp(1j*be).real,12*k)+1j*f(p*np.exp(1j*be).imag,12*k); fo=f(p,12*k); return np.angle(q+.12)*lisse(fo,.05,.35),co,N,T,Bi
def relief(im,v,n):      # chaque mèche passe dessus ou dessous ses voisines : même contraste partout, ni zone claire ni zone sombre
    k=n/1000; G=lambda x,s:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s); mm=1/(.13 if v=="F" else .125)*k; l=np.log(np.maximum(G(im,.55*k),2.5e-4)); hp=l-G(l,1.15*mm); fort=np.sqrt(G(hp*hp,3.5*mm)+.10**2); return np.tanh(hp/fort*.62)
def couche(v,verbeux=True,forte=1.7):
    im,cf,_,mq,_=propre(v); n=min(im.shape[0],1250); r=lambda a:cv2.resize(np.asarray(a,np.float32),(n,n),interpolation=cv2.INTER_AREA) if a.shape[0]!=n else np.asarray(a,np.float32); L=r(im@np.array([.3,.5,.2])); W=r(cf); A,zz,q,I=carte(v,n); ok=(q==1)&(I[...,9]>-.3); k_=n/1000; nu=lisse(I[...,11],.10,.45)+lisse(.52-I[...,9],0,.1); poi=ok&(nu<.5)
    H=relief(L,v,n); de=np.exp(H*.5*1.25)      # comme dans le jeu : dessus = exp((h - 0.5) * 1.25)
    be,co,N,T,Bi=sens(L,poi&(W>.3),I,v,n); be=be*poi; print(v,"tour (degrés)",np.degrees(np.quantile(be[poi&(W>.8)],[.05,.25,.5,.75,.95])).round(),flush=True)
    T2=T*np.cos(be)[...,None]+Bi*np.sin(be)[...,None]; V=un(np.array(CAM[v]["position"])-I[...,:3]); G=lambda x,s:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s); o=(poi&(W>.3)).astype(np.float32); f=lambda x,s:G(x*o,s)/np.maximum(G(o,s),1e-3)
    yy,xx=np.mgrid[0:n,0:n]; pas=int(round(4*k_)); g=(yy%pas==0)&(xx%pas==0)&ok; P=I[g][:,:3]; D=ciel(); Vi=ombres(A,P,D).T; num=np.full((n,n),-1); num[g]=np.arange(g.sum()); i=ND.distance_transform_edt(num<0,return_indices=True)[1]; ou=num[i[0],i[1]]
    Lm=np.log(L+EPS); Lb=np.exp(f(Lm,3*k_))-EPS; s=g&(W>.8)&poi&(I[...,10]>.4)&(I[...,1]>.325); w=1/(Lb[s]+.004); le=np.zeros((n,n),np.float32)+np.radians(sum(BR)/2); ec,b=.0,.24; ang=np.radians(np.arange(BR[0],BR[1]+1,4.)); a_=np.radians(sum(BR)/2); y=Lb[s]
    for tour in range(5):
        t=T2[s]*np.cos(le[s])[:,None]+N[s]*np.sin(le[s])[:,None]; B=np.stack([reflet(t,N[s],V[s],d,ec,b)*Vi[ou[s],j] for j,d in enumerate(D)],1); m=B.mean()*.05; Br=np.vstack([B*w[:,None],np.eye(len(D))*m*np.sqrt(s.sum())*3]); x,_=nnls(Br,np.r_[y*w,np.zeros(len(D))]); p=B@x; ra=np.corrcoef(np.log(p+EPS),np.log(y+EPS))[0,1]; kd=np.where(x>x.max()*.03)[0]; print(v,"tour",tour,"ressemblance",ra.round(3),"sources",len(kd),"d'où",((D[kd]*x[kd][:,None]).sum(0)/x[kd].sum()).round(2),flush=True)
        if tour==4: break
        X=x[kd]*(1+(forte-1)*min(tour+1,3)/3)      # une source plus forte que la moyenne : seules les mèches bien tournées l'accrochent
        q_=(yy%4==0)&(xx%4==0)&poi; vol=volume(N[q_],T2[q_],V[q_],Vi[:,kd].astype(np.float64),ou[q_],D[kd],X,.0004,ang,ec,b); pr=.16*((ang-a_)/np.radians(25))**2; co_=(np.log(vol+EPS)-np.log(Lb[q_]+EPS)[:,None])**2*W[q_][:,None]+pr; m2=(n+3)//4; vo=np.stack([cv2.GaussianBlur((lambda z:(z.__setitem__(q_[::4,::4],co_[:,j]),z)[1])(np.full((m2,m2),pr[j],np.float32)),(0,0),2.2*k_) for j in range(len(ang))],-1)
        # sans saut : minimum doux, pondéré par la vraisemblance
        z=np.exp(-(vo-vo.min(-1,keepdims=True))/.035); le=(z*ang).sum(-1)/z.sum(-1); le=cv2.resize(le.astype(np.float32),(n,n),interpolation=cv2.INTER_LINEAR); le=f(le,5*k_); Dk,Xk,Vk=D[kd],X,Vi[:,kd].astype(np.float64)
    # chaque mèche, une à une : de l'inclinaison douce, on ne s'écarte que dans un seul sens de la pente
    z=poi; pas_=np.radians(3.); clair=lambda a:volume(N[z],T2[z]*np.cos(a)[:,None]+N[z]*np.sin(a)[:,None],V[z],Vk,ou[z],Dk,Xk,.0004,np.zeros(1),ec,b)[:,0]; a0=le[z].astype(float); cib=np.log(L[z]+EPS)-np.log(de[z]); c0=np.log(clair(a0)+EPS); pe=(np.log(clair(a0+pas_)+EPS)-np.log(clair(a0-pas_)+EPS))/(2*pas_); pm=np.zeros((n,n),np.float32); pm[z]=pe; pe=f(pm,6*k_)[z]; d=np.zeros(len(a0))
    for _ in range(5): c=np.log(clair(a0+d)+EPS); e=(cib-c)*W[z]; d=np.clip(d+.7*(e*pe-.9*d)/(pe*pe+.9),-np.radians(22),np.radians(22))
    fi=np.zeros((n,n),np.float32); fi[z]=d; tot=le+G(fi,.45*k_); s2=z&(W>.8); print(v,"inclinaison (degrés)",np.degrees(np.quantile(tot[s2],[.02,.25,.5,.75,.98])).round())
    e=np.zeros((n,n)); e[z]=clair(tot[z].astype(float))*de[z]; print(v,"photo retrouvée à",np.corrcoef(np.log(e[s2]+EPS),np.log(L[s2]+EPS))[0,1].round(3))
    if verbeux: h=lambda a:cv2.resize(np.clip(srgb(np.clip(a,0,1)),0,1)**.7,(800,800),interpolation=cv2.INTER_AREA); deg=lambda a:cv2.resize((a/np.radians(90)+.5).astype(np.float32),(800,800),interpolation=cv2.INTER_AREA).clip(0,1); Image.fromarray((np.vstack([np.hstack([h(np.where(poi,L,0)),h(e)]),np.hstack([deg(tot),deg(be)])])*255).astype(np.uint8)).save(f"couche_{v}.png")
    return be.astype(np.float32),tot.astype(np.float32),H.astype(np.float32),W,Dk,Xk
if __name__=="__main__":
    for v in(ARG or ["F","T"]): be,le,H,W,D,x=couche(v); np.savez(f"couche_{v}.npz",be=be,le=le,H=H,W=W,D=D,x=x)
