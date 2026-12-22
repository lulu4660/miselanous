"""Le corps reste celui du chat de base, sculpté d'après un vrai chat. On n'y corrige que ce qui s'écarte
des proportions relevées sur des photos de vrais chats de profil (hauteur du dos = 1) :
queue .87 de long et plus fine, nuque sans creux, tronc à peine plus ramassé que la moyenne car Wisti est costaud."""
import numpy as np
def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
QUEUE0=np.array([(1.55,3.46),(2.02,3.29),(2.5,3.02),(3.05,2.68),(3.55,2.22),(4.02,1.80),(4.45,1.52),(4.97,1.22)])      # axe de la queue, avant
QUEUE1=np.array([(1.55,3.40),(1.98,3.20),(2.45,2.90),(2.90,2.56),(3.33,2.20),(3.76,1.85),(4.21,1.56),(4.70,1.38)])      # après
R_QUEUE=[.25,.225,.195,.175,.16,.145,.125,.08]
def axe(P,n=400):      # courbe lisse par les points (Catmull-Rom)
    Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); u=np.linspace(0,len(P)-1-1e-6,n); i=u.astype(int); t=(u-i)[:,None]; a,b,c,d=Q[i],Q[i+1],Q[i+2],Q[i+3]
    return u,.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3)
def queue(V):
    u,A=axe(QUEUE0); _,B=axe(QUEUE1); tg=lambda X:(lambda d:d/np.linalg.norm(d,axis=1)[:,None])(np.gradient(X,axis=0)); ta,tb=tg(A),tg(B)
    q=np.nonzero((V[:,1]>1.5)&(V[:,2]>.9)&((V[:,1]>2.15)|(V[:,2]>2.55)))[0]; P=V[q]; d=np.linalg.norm(P[:,None,1:]-A[None],axis=2); k=d.argmin(1); r=np.stack([P[:,0],((P[:,1:]-A[k])*np.stack([-ta[k,1],ta[k,0]],1)).sum(1)],1); s=((P[:,1:]-A[k])*ta[k]).sum(1)
    R=np.linalg.norm(r,axis=1); bins=np.clip((u[k]*4).astype(int),0,27); r0=np.array([np.median(R[(bins==b)&(u[k]>.8)]) if ((bins==b)&(u[k]>.8)).sum()>3 else np.nan for b in range(28)]); ok=~np.isnan(r0); r0=np.interp(np.arange(28),np.nonzero(ok)[0],r0[ok]); f=np.interp(u[k],np.arange(8),R_QUEUE)/np.interp(u[k]*4,np.arange(28)+.5,r0); f=np.minimum(f,1)
    N=np.stack([-tb[k,1],tb[k,0]],1); X=np.c_[r[:,0]*f,B[k]+N*(r[:,1]*f)[:,None]+tb[k]*(s*.7)[:,None]]; w=smooth(u[k],.15,1.1)*(d.min(1)<.75); V=V.copy(); V[q]=P+(X-P)*w[:,None]; return V
JAMBES=[((0,-2.16,.14),(.37,-2.08,.52),(.45,-1.95,1.20),.90,.94,(.36,-2.16)),((0,1.98,.18),(.33,2.02,1.00),(.40,1.45,1.35),.80,.84,(.30,1.98))]      # bas des pattes : cheville, haut, fin ; finesse
def pattes(V):
    V=V.copy()
    for (_,yc,zc),(xh,yh,zh),(xf,yf,zf),pied,tube,(xp,yp) in JAMBES:
        for s in(1,-1):
            q=np.nonzero((V[:,0]*s>.02)&(V[:,2]<zf+.45)&(np.abs(V[:,1]-(yc+yh)/2)<1.15)&((V[:,1]>.9)|(yc<0)))[0]; P=V[q]; z=P[:,2]; ax=np.interp(z,[zc,zh,zf],[xp,xh,xf])*s; ay=np.interp(z,[zc,zh,zf],[yp,yh,yf]); t=smooth(z,.26,.50); k=pied+(tube-pied)*t; k=k+(1-k)*smooth(z,zh,zf+.2)
            av=(1-t); X=P.copy(); large=1-(.15 if yc<0 else .08)*smooth(z,.30,.55)*(1-smooth(z,zh+.25,zf+.45)); X[:,0]=ax+(P[:,0]-ax)*(k+av*.06)*large; X[:,1]=ay+(P[:,1]-ay)*k; X[:,2]=np.where(z<.45,z*(1-.12*(1-smooth(z,.25,.45))),z); V[q]=X
    return V
def deforme(V,F):
    _,un,inv=np.unique(np.round(V,4),axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); G=inv[F]      # points en double le long des coutures : soudés pour le lissage
    E=np.unique(np.sort(np.concatenate([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]),1),axis=0); E=E[E[:,0]!=E[:,1]]; n=len(un); nb=np.maximum(np.bincount(E.ravel(),minlength=n),1)[:,None]
    def lisse(M,k,it):
        for _ in range(it): M=M+(np.stack([np.bincount(E[:,0],M[E[:,1],c],n)+np.bincount(E[:,1],M[E[:,0],c],n) for c in range(M.shape[1])],1)/nb-M)*k
        return M
    def f(V):
        V=pattes(queue(V[un])); x,y,z=V.T; av=1-smooth(-y,2.80,3.02)*smooth(z,3.15,3.45)      # la tête ne bouge pas
        dessus=smooth(z,3.0,3.7)*av; V=V.copy(); V[:,2]+=(.20*np.exp(-((y+2.34)/.27)**2)+.06*np.exp(-((y+1.85)/.30)**2))*dessus*(1-smooth(np.abs(x),.25,.75)); V[:,0]*=1+.10*np.exp(-((y+2.45)/.32)**2)*smooth(z,2.7,3.1)*av
        c=(smooth(z,2.6,3.1)*np.exp(-((y+2.25)/.55)**2)*av*.5)[:,None]; V=lisse(V,c,10)
        x,y,z=V.T; c=(np.exp(-(((y-1.98)/.42)**2+((z-3.02)/.50)**2+(x/.62)**2))*.55)[:,None]; V=lisse(V,np.minimum(c*1.3,.5),14); return V[inv]      # fesses rondes autour de la queue
    return f
