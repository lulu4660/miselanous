"""La chair de Wisti : pour une posture, calcule la peau telle qu'elle devrait être (souple, cuisse pleine, posée au sol),
puis trouve les poids et quelques os de muscle qui la reproduisent avec le simple squelette du téléphone."""
import numpy as np, scipy.sparse as sp
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class Chair:
    def __init__(s,V,T,E,W,nm,B):
        s.V,s.T,s.nm,s.B=V,T,list(nm),B; n=len(V); A=sp.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(n,n)).tocsr(); s.A=sp.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
        s.rep=np.stack([np.array(B[k][1],float) for k in s.nm]); s.W=s.poids(W)
        y,z=V[:,1],V[:,2]; m=smooth(z,.62,.95)*(1-smooth(-y,2.70,3.0)*smooth(z,3.0,3.2))*(1-smooth(y,2.2,2.5)); s.m=s.lisse(m[:,None],.6,10); s.S0=s.etale(V,70); s.d=V-s.S0
        s.Wm=s.lisse(s.W,.6,25); pat=s.W[:,[i for i,k in enumerate(s.nm) if k[:4] in('avan','main','doig','jamb','meta','pied','cuis','queu','tete','orei')]].sum(1); s.ventre=s.lisse((smooth(-s.normales(V)[:,2],-.35,.35)*np.maximum(1-smooth(pat,.15,.7),1-smooth(np.abs(V[:,0]),.22,.42))*smooth(-y,-1.5,-1.0)*(1-smooth(-y,1.5,2.1)))[:,None],.6,12)[:,0]; av=s.W[:,[i for i,k in enumerate(s.nm) if k[:4] in('avan','main','doig')]].sum(1); s.ventre=np.clip(s.ventre*1.5,0,1)*s.lisse((1-smooth(av,.22,.50))[:,None],.6,4)[:,0]
        fes=lambda sx:smooth(V[:,0]*sx,.04,.16)*(1-smooth(z,2.75,3.0))*smooth(y,.75,1.0)*(1-smooth(y,1.60,1.8))      # cuisse, mollet et fesse
        s.pat={S:s.lisse(np.maximum(s.W[:,[s.nm.index(k+S) for k in("cuisse.","jambe.")]].sum(1)*(V[:,2]>.80),fes(sx)*(V[:,2]>1.2))[:,None],.6,6)[:,0] for S,sx in(("L",1),("R",-1))}
    def lisse(s,M,k,it):
        for _ in range(it): M=M+(s.A@M-M)*k
        return M
    def etale(s,X,it):
        S=X
        for _ in range(it): S=S+(s.A@S-S)*(.6*s.m)
        return S
    def poids(s,W):
        V=s.V; W=W.astype(float); W=W/np.maximum(W.sum(1),1e-9)[:,None]; ix=s.nm.index; tq=ix("tete"); ore=[ix("oreille.L"),ix("oreille.R")]
        t=(V[:,1]+3.02)-.35*(V[:,2]-3.9); m=(1-smooth(t,-.05,.34))*(V[:,2]>2.9); W[:,ore]=0; W/=np.maximum(W.sum(1),1e-9)[:,None]; W*=(1-m)[:,None]; W[:,tq]+=m
        for i,sx in zip(ore,(1,-1)):      # l'oreille seule, sans le crâne
            base=V-np.array([.42*sx,-3.25,4.42]); a=np.array([.40*sx,-.2,.9]); a/=np.linalg.norm(a); k=smooth(base@a,-.04,.14)*smooth(V[:,0]*sx,.18,.32)*(V[:,1]<-2.9)*(V[:,2]>4.2); W*=(1-k)[:,None]; W[:,i]+=k
        c=((V[:,2]>.55)*(1-smooth(-V[:,1],2.95,3.15)*(V[:,2]>3.1))*.6)[:,None]
        for _ in range(30): W=W+(s.A@W-W)*c
        art=(smooth(V[:,2],1.35,1.7)*(1-smooth(-V[:,1],2.75,3.0)*(V[:,2]>3.0))*(1-smooth(V[:,1],1.9,2.2))*.6)[:,None]      # épaules et hanches : transitions larges
        for _ in range(60): W=W+(s.A@W-W)*art
        return W/W.sum(1)[:,None]
    def os(s,P): R=np.stack([P.R[k] for k in s.nm]); H=np.stack([P.H[k] for k in s.nm]); return R,H-np.einsum("bij,bj->bi",R,s.rep)
    def lbs(s,W,R,t,V=None): V=s.V if V is None else V; return np.einsum("vb,bij,vj->vi",W,R,V,optimize=True)+W@t
    def normales(s,X): T=s.T; f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]); N=np.zeros_like(X); [np.add.at(N,T[:,i],f) for i in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]
    def cible(s,P,sol=True):
        R,t=s.os(P); X=s.lbs(s.W,R,t); M=np.einsum("vb,bij->vij",s.Wm,R,optimize=True); U,_,Vt=np.linalg.svd(M); M=U@Vt      # rotation moyenne de chaque point
        Y=s.etale(X,70)+np.einsum("vij,vj->vi",M,s.d)
        for S in"LR":      # cuisse et mollet repliés ne font plus qu'une seule masse ronde
            H,K,J=P.H["cuisse."+S],P.H["jambe."+S],P.H["meta."+S]; a,b=H-K,J-K; hb=np.array(s.B["bassin"][1]); I=P.H["bassin"]+P.R["bassin"]@(np.array([.36 if S=="L" else -.36,1.26,2.42])-hb); ang=np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1))); f=1-smooth(ang,60,98)
            f*=.25 if getattr(P,'surledos',0) else 1
            if f<=0: continue
            q=np.nonzero(s.pat[S]>.03)[0]; w=np.clip(s.pat[S][q]*1.6,0,1)*f
            for _ in range(4):      # les deux faces du pli se rapprochent jusqu'à se toucher
                N=s.normales(Y)[q]; Z=Y[q]; D=Z[None]-Z[:,None]; h=np.einsum("ijk,ik->ij",D,N); l2=(D**2).sum(2)-h**2; ok=(h>.0)&(h<.9)&(l2<.014)&(N@N.T<-.2); g=np.where(ok,h,9.).min(1); g=np.where(g>8,0,g)*.5*w
                dep=np.zeros_like(Y); dep[q]=N*g[:,None]
                for _ in range(6): dep=dep+(s.A@dep-dep)*.5
                Y=Y+dep
            for tour in range(4):      # et la cuisse devient une masse ronde
                for H_,rh in((H,.50),(I,.50),(J+(P.H['orteils.'+S]-J)*.55 if 'orteils.'+S in P.H else J+P.R['meta.'+S]@(np.array(s.B['meta.'+S][2])-np.array(s.B['meta.'+S][1]))*.55,.20)):      # la dernière : du genou au pied, pour qu'il n'y ait pas de jour sous la cuisse
                    N=s.normales(Y)[q]; Z=Y[q]; e0,e1=H_-K,J-K; n=np.cross(e0,e1); n/=np.linalg.norm(n); G=np.linalg.inv(np.array([[e0@e0,e0@e1],[e0@e1,e1@e1]])); r=Z-K; uv=np.stack([r@e0,r@e1],1)@G; u,v=uv.T; u,v=np.clip(u,0,1),np.clip(v,0,1); so=np.maximum(u+v,1); u,v=u/so,v/so
                    C=K+u[:,None]*e0+v[:,None]*e1; ray=u*rh+v*.29+(1-u-v)*.44; g=Z-C; h=g@n; plan=np.linalg.norm(g-h[:,None]*n,axis=1); cote=np.where(np.abs(N@n)>.05,np.sign(N@n),np.sign(h)); dans=plan<.04; d=np.linalg.norm(g,axis=1); g=np.where(dans[:,None],cote[:,None]*n,g/np.maximum(d,1e-6)[:,None]); dd=np.where(dans,h*cote,d)
                    po=np.clip(ray-dd,0,.6)*((g*N).sum(1)>-.1)*w; dep=np.zeros_like(Y); dep[q]=g*po[:,None]; Y=Y+dep
                Y=Y+(s.A@Y-Y)*(.5*np.clip(s.pat[S]*1.5,0,1)*f)[:,None]
            for _ in range(20): Y=Y+(s.A@Y-Y)*(.5*np.clip(s.pat[S]*2.5,0,1)*f)[:,None]
        if getattr(P,'affale',0): z=Y[:,2]; Y[:,2]=z-np.maximum(z-.05,0)*P.affale*s.ventre*(1-smooth(z,.45,1.0))      # couché, le ventre s'étale
        if sol: z=Y[:,2]; Y[:,2]=np.where(z<.06,.06*np.exp(np.minimum(z-.06,0)/.06),z)*(1-0)      # le ventre s'aplatit sur le sol
        return Y
