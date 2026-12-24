# poser.py : l'inclinaison de chaque mèche, telle que la lumière du salon rende son visage comme sur ses photos. La photo ne laisse aucune clarté : seulement un sens, une pente, un relief.
from couche import *; from salon import jeu,lieu,melange,MURL
GP,GC=eval(os.environ.get("GAINS","(.7,1.)")); EC,B_=.0,.24; BR=eval(os.environ.get("BR","(-45,12)")); K_=1.25
def rang(y,ref): qs=np.linspace(1,99,50); return np.exp(np.interp(np.log(y+1e-5),np.log(np.percentile(y,qs)+1e-5)+np.arange(50)*1e-7,np.log(np.percentile(ref,qs)+1e-5)))
def pose_poil(v,ref=None,vite=False):
    im,cf,_,mq,_=propre(v); n=min(im.shape[0],1250); r=lambda a:cv2.resize(np.asarray(a,np.float32),(n,n),interpolation=cv2.INTER_AREA) if a.shape[0]!=n else np.asarray(a,np.float32); L=r(im@np.array([.3,.5,.2])); W=r(cf); A,zz,q,I=carte(v,n); ok=(q==1)&(I[...,9]>-.3); k_=n/1000; nu=lisse(I[...,11],.10,.45)+lisse(.52-I[...,9],0,.1); poi=ok&(nu<.5); s2=poi&(W>.8)&(I[...,1]>.325)
    H=relief(L,v,n); de=np.exp(H*.5*K_); y0=L[s2]
    if ref is not None: L=(rang(L.ravel(),ref) if False else np.exp(np.interp(np.log(L+1e-5),np.log(np.percentile(y0,np.linspace(1,99,50))+1e-5),np.log(np.percentile(ref,np.linspace(1,99,50))+1e-5)))).astype(np.float32)      # les deux photos n'ont pas la même exposition : même noir pour les deux
    be,co,N,T,Bi=sens(L,poi&(W>.3),I,v,n); be=be*poi; T2=T*np.cos(be)[...,None]+Bi*np.sin(be)[...,None]; Hm,corps,te,s=lieu(v); sl=(s*np.array([.3,.5,.2])[:,None]).sum(0); P=I[...,:3]@Hm[:,:3].T+Hm[:,3]; V=un(np.array(CAM[v]["position"])@Hm[:,:3].T+Hm[:,3]-P)
    G=lambda x,s:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s); o=(poi&(W>.3)).astype(np.float32); f=lambda x,s:G(x*o,s)/np.maximum(G(o,s),1e-3); yy,xx=np.mgrid[0:n,0:n]; C=.44+.56*np.clip(lisse(I[...,10],.20,.85),0,1); Lb=np.exp(f(np.log(L+EPS),3*k_))-EPS
    ang=np.radians(np.arange(BR[0],BR[1]+1,3.)); q_=(yy%4==0)&(xx%4==0)&poi; vol=melange(jeu(P[q_],N[q_],T2[q_],V[q_],ang,EC,B_,corps,sl,MURL),GP,GC)*C[q_][:,None]; a_=np.radians(-14); pr=.05*((ang-a_)/np.radians(20))**2; co_=(np.log(vol+EPS)-np.log(Lb[q_]+EPS)[:,None])**2*W[q_][:,None]+pr; m2=(n+3)//4
    vo=np.stack([cv2.GaussianBlur((lambda z:(z.__setitem__(q_[::4,::4],co_[:,j]),z)[1])(np.full((m2,m2),pr[j],np.float32)),(0,0),1.8*k_) for j in range(len(ang))],-1); z=np.exp(-(vo-vo.min(-1,keepdims=True))/.02); le=(z*ang).sum(-1)/z.sum(-1); le=cv2.resize(le.astype(np.float32),(n,n),interpolation=cv2.INTER_LINEAR); le=f(le,4*k_)
    jj=ND.distance_transform_edt(~poi,return_indices=True)[1]; le8=((le[jj[0],jj[1]]/np.pi+.5)*255).clip(0,255).astype(np.uint8); med=(cv2.medianBlur(le8,int(34*k_)*2+1).astype(np.float32)/255-.5)*np.pi; tache,nt=ND.label(poi&(abs(le-med)>np.radians(11))); aire=ND.sum(np.ones_like(le),tache,np.arange(nt+1)); aire[0]=1e9; petit=ND.binary_dilation(aire[tache]<(52*k_)**2,iterations=int(3*k_)); m_=G(petit,2.0*k_); le=np.where(poi,le*(1-m_)+med*m_,le); print("taches isolées ôtées",int((aire<(52*k_)**2).sum()))      # une tache seule au milieu d'un poil bien rangé n'existe pas
    clair=lambda a:melange(np.concatenate([jeu(P[z_],N[z_],(T2[z_]*np.cos(a)[:,None]+N[z_]*np.sin(a)[:,None]),V[z_],np.zeros(1),EC,B_,corps,sl,MURL)]),GP,GC)[:,0]*C[z_]
    z_=poi if not vite else poi&(yy%3==0)&(xx%3==0); pas_=np.radians(3.); a0=le[z_].astype(float); cib=np.log(L[z_]+EPS)-np.log(de[z_]); pe=(np.log(clair(a0+pas_)+EPS)-np.log(clair(a0-pas_)+EPS))/(2*pas_); pe=np.maximum(pe,0.); d=np.zeros(len(a0))
    for _ in range(4): c=np.log(clair(a0+d)+EPS); e=(cib-c)*W[z_]; d=np.clip(d+.8*(e*pe-.25*d)/(pe*pe+.25),-np.radians(20),np.radians(20))
    fi=np.zeros((n,n),np.float32); fi[z_]=d; tot=le+(G(fi,.45*k_) if not vite else fi); t=np.zeros((n,n)); t[z_]=clair(tot[z_].astype(float))*de[z_]; s3=s2&z_; l1,l2=np.log(t[s3]+EPS),np.log(L[s3]+EPS); print(v,(GP,GC),BR,"inclinaison",np.degrees(np.quantile(tot[s3],[.02,.25,.5,.75,.98])).round(),"ressemblance",np.corrcoef(l1,l2)[0,1].round(3),"écart",abs(l1-l2).mean().round(3),"photo",np.quantile(L[s3],[.05,.5,.95]).round(4),"jeu",np.quantile(t[s3],[.05,.5,.95]).round(4),flush=True)
    if not vite: h=lambda a:cv2.resize(np.clip(srgb(np.clip(a,0,1)),0,1)**.7,(800,800),interpolation=cv2.INTER_AREA); deg=lambda a:cv2.resize((a/np.radians(90)+.5).astype(np.float32),(800,800),interpolation=cv2.INTER_AREA).clip(0,1); Image.fromarray((np.vstack([np.hstack([h(np.where(poi,L,0)),h(t)]),np.hstack([deg(tot),deg(be)])])*255).astype(np.uint8)).save(f"poser_{v}.png")
    return be.astype(np.float32),tot.astype(np.float32),H.astype(np.float32),W,poi,L[s2]
if __name__=="__main__":
    if "essai" in ARG:
        for GP,GC in((.44,1.),(.7,1.),(1.,1.),(.7,1.6),(1.,1.6)): pose_poil("F",vite=True)
    else:
        ref=pose_poil("F")[-1]; pose_poil("T",ref)
