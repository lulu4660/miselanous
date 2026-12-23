"""La chair de Wisti : pour une posture, calcule la peau telle qu'elle devrait être (souple, cuisse pleine, posée au sol),
puis trouve les poids et quelques os de muscle qui la reproduisent avec le simple squelette du téléphone."""
import numpy as np, scipy.sparse as sp
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
class Chair:
    def __init__(s,V,T,E,W,nm,B):
        s.V,s.T,s.nm,s.B=V,T,list(nm),B; n=len(V); A=sp.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(n,n)).tocsr(); s.A=sp.diags(1/np.maximum(np.asarray(A.sum(1)).ravel(),1))@A
        s.rep=np.stack([np.array(B[k][1],float) for k in s.nm]); s.W=s.poids(W)
        y,z=V[:,1],V[:,2]; m=smooth(z,.62,.95)*(1-smooth(-y,2.70,3.0)*smooth(z,3.0,3.2))*(1-smooth(y,2.2,2.5)); s.m=s.lisse(m[:,None],.6,10); s.S0=s.etale(V,70); s.d=V-s.S0
        s.Wm=s.lisse(s.W,.6,25); pat=s.W[:,[i for i,k in enumerate(s.nm) if k[:4] in('avan','main','doig','jamb','meta','pied','cuis','queu','tete','orei')]].sum(1); s.ventre=s.lisse((smooth(-s.normales(V)[:,2],-.35,.35)*np.maximum(1-smooth(pat,.15,.7),1-smooth(np.abs(V[:,0]),.22,.42))*smooth(-y,-1.8,-1.3)*(1-smooth(-y,1.8,2.4)))[:,None],.6,12)[:,0]; av=s.W[:,[i for i,k in enumerate(s.nm) if k[:4] in('avan','main','doig')]].sum(1); s.ventre=np.clip(s.ventre*1.5,0,1)*s.lisse((1-smooth(av,.22,.50))[:,None],.6,4)[:,0]
        fes=lambda sx:smooth(V[:,0]*sx,.04,.16)*(1-smooth(z,3.0,3.3))*smooth(y,1.05,1.3)*(1-smooth(y,1.95,2.15))      # cuisse, mollet et fesse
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
        art=(smooth(V[:,2],1.35,1.7)*(1-smooth(-V[:,1],2.75,3.0)*(V[:,2]>3.0))*(1-smooth(V[:,1],2.05,2.35))*.6)[:,None]      # épaules et hanches : transitions larges
        for _ in range(60): W=W+(s.A@W-W)*art
        return W/W.sum(1)[:,None]
    def os(s,P): R=np.stack([P.R[k] for k in s.nm]); H=np.stack([P.H[k] for k in s.nm]); return R,H-np.einsum("bij,bj->bi",R,s.rep)
    def lbs(s,W,R,t,V=None): V=s.V if V is None else V; return np.einsum("vb,bij,vj->vi",W,R,V,optimize=True)+W@t
    def normales(s,X): T=s.T; f=np.cross(X[T[:,1]]-X[T[:,0]],X[T[:,2]]-X[T[:,0]]); N=np.zeros_like(X); [np.add.at(N,T[:,i],f) for i in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]
    def comble(s,Y,S,K,J,H,f,pas=.035,rayon=1.2):
        """Le creux derrière le genou se remplit : une grosse boule qu'on roulerait sur la hanche ne doit pas y tomber.
        La peau vue de côté monte jusqu'à la boule, celle qui est cachée dans le pli la suit."""
        from scipy.ndimage import grey_closing,gaussian_filter,map_coordinates
        n=np.cross(H-K,J-K); n/=np.linalg.norm(n); n=n if n[0]*(1 if S=="L" else -1)>0 else -n; e=np.cross(n,[0,0,1.]); e/=np.linalg.norm(e); g=np.cross(n,e); reg=np.clip(s.pat[S]*2.2,0,1)*f; c=(H+K+J)/3; m=int(4.4/pas)+1; d=np.hypot(*np.mgrid[-18:19,-18:19])*pas; u=np.random.default_rng(1).random((len(s.T),60,2)); u=np.where(u.sum(2,keepdims=True)>1,1-u,u); w=np.stack([1-u.sum(2),u[...,0],u[...,1]],2)
        for tour in range(4):
            N=s.normales(Y); r=Y-c; a,b,h=r@e,r@g,r@n; ok=(np.hypot(a,b)<2.1)&(h>-.75); k=(ok&(N@n>-.2))[s.T].all(1); t=s.T[k]
            A_,B_,H_=[np.einsum("fk,fjk->fj",x[t],w[k]).ravel() for x in(a,b,h)]; G=np.full((m,m),-9.); i,j=[np.clip(np.round((x+2.2)/pas).astype(int),0,m-1) for x in(A_,B_)]; np.maximum.at(G,(i,j),H_)
            F=grey_closing(G,footprint=d<=.62,structure=np.where(d<=.62,np.sqrt(np.maximum(rayon**2-d**2,0))-rayon,0)); vide=F<-3; o=gaussian_filter((~vide).astype(float),1.2); F=gaussian_filter(np.where(vide,0,F),1.2)/np.maximum(o,1e-3)
            fond=np.clip(map_coordinates(F,[(a+2.2)/pas,(b+2.2)/pas],order=1)-h,0,.35); su=ok*smooth(N@n,.10,.45); lib=(1-su)*reg; dep=fond*su
            for _ in range(60): dep=dep*(1-lib)+lib*np.maximum(s.A@dep,0)*.98
            dep=dep*reg
            for _ in range(5): dep=dep+(s.A@dep-dep)*.5
            Y=Y+dep[:,None]*n*.7
            for _ in range(3): Y=Y+(s.A@Y-Y)*(.5*np.clip(dep*12,0,1)*reg)[:,None]
        return Y
    def echine(s,P,Y,rayon=1.6,pas=.04):
        """Le creux entre le dos et la nuque se remplit : omoplates et peau lâche. Une grosse boule roulée le long du dos n'y tombe pas."""
        from scipy.ndimage import gaussian_filter1d,grey_closing
        N=s.normales(Y); y0,y1=P.H["tete"][1]-.1,P.H["dos1"][1]+1.2; y=Y[:,1]; x=np.abs(Y[:,0]); m=(x<.16)&(N[:,2]>.15)&(y<y1)&(y>y0); g=np.arange(y0,y1,pas); h=np.full(len(g),-9.)
        np.maximum.at(h,np.clip(((y[m]-y0)/pas).round().astype(int),0,len(g)-1),Y[m][:,2]); ok=h>-5; h=gaussian_filter1d(np.interp(g,g[ok],h[ok]),2)
        n=int(rayon/pas); u=np.arange(-n,n+1)*pas; f=gaussian_filter1d(grey_closing(h,footprint=np.ones(len(u),bool),structure=np.sqrt(np.maximum(rayon**2-u**2,0))-rayon)-h,3).clip(0)
        k=np.interp(y,g,f,left=0,right=0)*(1-smooth(y,P.H["dos2"][1]+.1,P.H["dos1"][1]+.2))*np.exp(-(x/.62)**2)*smooth(N[:,2],-.15,.55); return Y+s.lisse(k[:,None],.5,10)*np.array([0,.10,1.])
    def vrille(s,P,X):
        """L'avant-bras tourne peu à peu du coude au poignet : la peau ne se pince pas comme un papier de bonbon."""
        import postures as po
        for S in"LR":
            f,m="avantbras."+S,"main."+S; a=np.array(s.B[f][1],float); b=np.array(s.B[f][2],float); L=np.linalg.norm(b-a); e=(b-a)/L; reste=po.torsion(P.R[f],P.R[m],b-a); pris=getattr(P,"pris",{}).get(S,0.)
            if abs(reste)+abs(pris)<.05: continue
            u=np.clip((s.V-a)@e/L,0,1); u=u*u*(3-2*u); tour=u*(reste+pris)-pris; w=s.W[:,s.nm.index(f)]; ax=P.R[f]@e; Y=np.einsum("ij,vj->vi",P.R[f],s.V-a); co,si=np.cos(tour)[:,None],np.sin(tour)[:,None]
            Z=Y*co+np.cross(ax,Y)*si+ax*(Y@ax)[:,None]*(1-co); X=X+w[:,None]*(Z-Y)
        return X
    def vraie(s,P,base,Yb):
        """La posture P part de la peau d'un vrai chat (Yb) relevée dans la posture « base » : même chair, os déplacés."""
        W=s.W; L=lambda Q:(lambda R,t:(np.einsum("vb,bij->vij",W,R,optimize=True),W@t))(*s.os(Q)); A0,t0=L(base); U,d,Vt=np.linalg.svd(A0); d=np.maximum(d,.35); inv=np.einsum("vji,vj,vkj->vik",Vt,1/d,U)
        dep=np.einsum("vij,vj->vi",inv,Yb-(np.einsum("vij,vj->vi",A0,s.V)+t0)); A1,t1=L(P)
        # les pattes avant gardent leur propre forme, bien droites : celles du chat relevé se resserraient au poignet
        av=smooth(s.W[:,[s.nm.index(k+S) for S in"LR" for k in("avantbras.","main.","doigts.")]].sum(1)+.55*s.W[:,[s.nm.index("epaule."+S) for S in"LR"]].sum(1),.12,.62); dep=dep*(1-s.lisse(av[:,None],.5,14)); pli=np.zeros(len(s.V))
        for S in"LR":      # une patte qui a quitté le sol reprend sa propre chair
            ang=max(np.degrees(np.arccos(np.clip((np.trace(P.R[k+S].T@base.R[k+S])-1)/2,-1,1))) for k in("epaule.","avantbras.")); m=s.W[:,[s.nm.index(k+S) for k in("epaule.","avantbras.","main.","doigts.")]].sum(1); m=s.lisse(smooth(m,.25,.75)[:,None],.5,6); dep=dep*(1-m*smooth(ang,15,50))
            h=np.linalg.norm(s.V-(np.array(s.B["epaule."+S][2])+np.array(s.B["epaule."+S][1])*.0+np.array([0,.25,.15])),axis=1); pli=np.maximum(pli,smooth(ang,15,50)*(1-smooth(h,.55,1.35))*(1-smooth(s.W[:,[s.nm.index(k+S) for k in("avantbras.","main.","doigts.")]].sum(1),.15,.6)))
        X=s.vrille(P,np.einsum("vij,vj->vi",A1,s.V+dep)+t1); c=s.lisse(pli[:,None],.5,8)*.6      # la peau du poitrail se retend sous la patte levée
        for _ in range(90 if pli.max()>0 else 0): X=X+(s.A@X-X)*c
        return X
    def cible(s,P,sol=True):
        R,t=s.os(P); X=s.lbs(s.W,R,t); M=np.einsum("vb,bij->vij",s.Wm,R,optimize=True); U,_,Vt=np.linalg.svd(M); M=U@Vt      # rotation moyenne de chaque point
        Y=s.etale(X,70)+np.einsum("vij,vj->vi",M,s.d)
        for S in"LR":      # cuisse et mollet repliés ne font plus qu'une seule masse ronde
            H,K,J=P.H["cuisse."+S],P.H["jambe."+S],P.H["meta."+S]; a,b=H-K,J-K; hb=np.array(s.B["bassin"][1]); I=P.H["bassin"]+P.R["bassin"]@(np.array([.36 if S=="L" else -.36,1.50,2.68])-hb); ang=np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1))); f=1-smooth(ang,48,84)
            f*=.25 if getattr(P,'surledos',0) else 1
            if f<=0: continue
            q=np.nonzero(s.pat[S]>.03)[0]; w=np.clip(s.pat[S][q]*1.6,0,1)*f
            for _ in range(4):      # les deux faces du pli se rapprochent jusqu'à se toucher
                N=s.normales(Y)[q]; Z=Y[q]; D=Z[None]-Z[:,None]; h=np.einsum("ijk,ik->ij",D,N); l2=(D**2).sum(2)-h**2; ok=(h>.0)&(h<.9)&(l2<.014)&(N@N.T<-.2); g=np.where(ok,h,9.).min(1); g=np.where(g>8,0,g)*.5*w
                dep=np.zeros_like(Y); dep[q]=N*g[:,None]
                for _ in range(6): dep=dep+(s.A@dep-dep)*.5
                Y=Y+dep
            for tour in range(4):      # et la cuisse devient une masse ronde
                for H_,rh in((H,.58),(I,.58),(J+(P.H['orteils.'+S]-J)*.55 if 'orteils.'+S in P.H else J+P.R['meta.'+S]@(np.array(s.B['meta.'+S][2])-np.array(s.B['meta.'+S][1]))*.55,.26)):      # la dernière : du genou au pied, pour qu'il n'y ait pas de jour sous la cuisse
                    N=s.normales(Y)[q]; Z=Y[q]; e0,e1=H_-K,J-K; n=np.cross(e0,e1); n/=np.linalg.norm(n); G=np.linalg.inv(np.array([[e0@e0,e0@e1],[e0@e1,e1@e1]])); r=Z-K; uv=np.stack([r@e0,r@e1],1)@G; u,v=uv.T; u,v=np.clip(u,0,1),np.clip(v,0,1); so=np.maximum(u+v,1); u,v=u/so,v/so
                    C=K+u[:,None]*e0+v[:,None]*e1; ray=u*rh+v*.40+(1-u-v)*.47; g=Z-C; h=g@n; plan=np.linalg.norm(g-h[:,None]*n,axis=1); cote=np.where(np.abs(N@n)>.05,np.sign(N@n),np.sign(h)); dans=plan<.04; d=np.linalg.norm(g,axis=1); g=np.where(dans[:,None],cote[:,None]*n,g/np.maximum(d,1e-6)[:,None]); dd=np.where(dans,h*cote,d)
                    po=np.clip(ray-dd,0,.6)*((g*N).sum(1)>-.1)*w; dep=np.zeros_like(Y); dep[q]=g*po[:,None]; Y=Y+dep
                Y=Y+(s.A@Y-Y)*(.5*np.clip(s.pat[S]*1.5,0,1)*f)[:,None]
            for _ in range(12): Y=Y+(s.A@Y-Y)*(.5*np.clip(s.pat[S]*2.5,0,1)*f)[:,None]
            Y=s.comble(Y,S,K,J,H,f)
        if getattr(P,'affale',0): z=Y[:,2]; Y[:,2]=z-np.maximum(z-.05,0)*P.affale*s.ventre*(1-smooth(z,.45,1.0))      # couché, le ventre s'étale
        if sol: z=Y[:,2]; Y[:,2]=np.where(z<.06,.06*np.exp(np.minimum(z-.06,0)/.06),z)*(1-0)      # le ventre s'aplatit sur le sol
        return Y
