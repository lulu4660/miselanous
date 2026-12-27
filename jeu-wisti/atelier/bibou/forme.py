# la tête de Bibou : repères + contours de cinq photos, oreilles chacune à part
from sup0 import *; from scipy.spatial import cKDTree; import sys
lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
NO=g.os(); Wp,Jp=g.poids("Wisti"); wos=lambda *n:(Wp*np.isin(Jp,[NO.index(k) for k in n])).sum(1)
woL,woR=wos("oreille.L"),wos("oreille.R"); wo=woL+woR; wp=wos("paupH.L","paupB.L","paupH.R","paupB.R")
u,ix,inv=np.unique((P*1e5).round().astype(np.int64),axis=0,return_index=True,return_inverse=True); inv=inv.ravel()      # points jumeaux
tete=(P[:,2]>.255)&(P[:,1]>.30); IT=I[tete[I].all(1)]
B0=np.linalg.inv(g.binds()); OR={c:B0[NO.index("oreille."+c)][:3,3] for c in"LR"}
OK={"face":lambda x,y:y<690,"pain":lambda x,y:((x<600)&(y<700))|(y<430),"haut":lambda x,y:((x<500)&(y<790))|((x>=500)&(y<510)&~((x>885)&(y<275))),"assis":lambda x,y:y<730,"jour":lambda x,y:((x<500)&(y<770)&(y>150))|((x>600)&(y>470)&(y<760))}
VU=list(OK); mq={v:nd.binary_fill_holes(nd.binary_opening(np.load(f"../masque_{v}.npz")["tete"],iterations=3)) for v in VU}; mg={v:nd.gaussian_filter(m.astype(float),1.5) for v,m in mq.items()}
tourne={(v,c):np.zeros(3) for v in VU for c in"LR"}
def posee(Q,v):      # les oreilles bougent d'une photo à l'autre : tour propre à chaque photo
    R_=Q.copy()
    for c,w in(("L",woL),("R",woR)):
        a=tourne[v,c]
        if abs(a).max()>0: k=w>0; q=Ro.from_rotvec(a).apply(Q[k]-OR[c])+OR[c]; R_[k]=Q[k]+(q-Q[k])*w[k][:,None]
    return R_
def contour(Q,v,pas=3):
    c=cam[v]; n=1000; q=Ro.from_rotvec(c[:3]).apply(Q-C0); xy=proj(Q,c); zb,t,b=raster(xy,np.exp(c[6])-q[:,2],IT,n,n); f=t>=0; dg=nd.gaussian_filter(np.where(f,nd.distance_transform_edt(f),-nd.distance_transform_edt(~f)),2.5); gy,gx=np.gradient(dg); e=f&~nd.binary_erosion(f); y,x=np.where(e); k=(x>3)&(y>3)&(x<n-4)&(y<n-4)&((x+3*y)%pas==0)&OK[v](x,y); y,x=y[k],x[k]
    nx,ny=-gx[y,x],-gy[y,x]; l=np.hypot(nx,ny)+1e-9; nx/=l; ny/=l; s=np.arange(-75,76); val=nd.map_coordinates(mg[v],[y[:,None]+ny[:,None]*s,x[:,None]+nx[:,None]*s],order=1,mode="nearest")>.5; ch=val[:,:-1]&~val[:,1:]; dist=np.where(ch,abs(s[:-1]+.5),999); i=dist.argmin(1); d=s[i]+.5; ok=dist.min(1)<74
    T_=IT[t[y,x]]; bb=b[y,x]; p=(P[T_]*bb[...,None]).sum(1); z=zb[y,x]; mm=z/(np.exp(c[5])*np.exp(c[6])); e=np.c_[nx,-ny,0*nx]@Ro.from_rotvec(c[:3]).as_matrix(); return p,(woL[T_]*bb).sum(1),(woR[T_]*bb).sum(1),e,d*mm,ok&(p[:,2]>.272),(x,y,d)
def cale_oreilles(Q):      # le tour de chaque oreille dans chaque photo, autour de sa base
    for v in VU:
        for c in"LR":
            if v=="jour" and c=="L": continue
            best=None
            def ec(a):
                tourne[v,c]=a; p,wl,wr,e,d,ok,_=contour(posee(Q,v),v,5); w=(wl if c=="L" else wr)*ok; return np.r_[np.sqrt((w*np.clip(d,-.012,.012)**2).sum()/max(w.sum(),1))*1000,a*2.2]
            a=tourne[v,c].copy(); pas=.10; cout=(ec(a)**2).sum()
            for _ in range(3):
                for j in range(3):
                    for s in(1,-1):
                        q=a.copy(); q[j]+=s*pas; k=(ec(q)**2).sum()
                        if k<cout: a,cout=q,k; break
                pas/=2
            tourne[v,c]=a
    for c in"LR":      # la position moyenne est celle du repos
        m=np.mean([tourne[v,c] for v in("face","pain","assis")],0); print(c,"tour moyen",np.degrees(m).round(1),{v:np.degrees(tourne[v,c]).round(0).tolist() for v in VU})
def champ(U,k_):
    L=[]
    for v in VU:
        p,wl,wr,e,d,ok,_=contour(posee(P+U,v),v); L.append((p,wl,wr,e,d,ok*1.))
    p,wl,wr,e,d,w=[np.concatenate([l[i] for l in L]) for i in range(6)]; k=w>0; p,wl,wr,e,d,w=p[k],wl[k],wr[k],e[k],d[k],w[k]; med=(np.quantile(abs(d),[.5,.9])*1000).round(1); d=np.clip(d,-.010,.010)
    h=wl+wr<.3; mi=np.array([-1,1,1]); p2,e2=np.r_[p,p[h]*mi],np.r_[e,e[h]*mi]; d2,w2=np.r_[d,d[h]],np.r_[w,w[h]]; o2=np.r_[wl-wr,(wl-wr)[h]*0]
    s=np.where(abs(o2)>.5,.0065 if k_>2 else .010,.012); D2=np.linalg.norm(p2[:,None]-p2[None],axis=2); K=np.exp(-.5*(D2/np.minimum(s[:,None],s[None]))**2)*w2[None]; K/=K.sum(1)[:,None]+.6; un=np.zeros_like(p2)
    for _ in range(10): r=d2-(un*e2).sum(1); un=un+K@(e2*r[:,None])
    dd,i=cKDTree(p2).query(P,k=160); sv=np.where(wo>.5,.0065 if k_>2 else .010,.013)[:,None]; gg=np.exp(-.5*(dd/sv)**2)*w2[i]; return (gg[...,None]*un[i]).sum(1)/(gg.sum(1)+.4)[:,None]*libre[:,None],med
OEIL=np.array([.0249,.3951,.3735]); libre=lisse(np.linalg.norm(np.c_[abs(P[:,0]),P[:,1:]]-OEIL,axis=1),.0215,.034)*lisse(P[:,2],.235,.285)*lisse(P[:,1],.350,.372)
def reperes_doux():      # nez, bouche, base intérieure des oreilles : déplacement lissé des repères
    z_=np.load("cale.npz")["D"]; A,V_=[],[]; i=0
    for k in PAIRES:
        m,a=z_[i:i+3],z_[i+3:i+6]; i+=6
        if k=="aile": A+=[X[k],X[k]*[-1,1,1]]; m=np.array([m[0],0,-4.6]); V_+=[m,m*[-1,1,1]]
        if k=="or_i": A+=[X[k],X[k]*[-1,1,1]]; V_+=[m*.8,m*[-.8,.8,.8]]
    for k in SEULS:
        m=z_[i:i+3]; i+=3
        if k in("nez_h","nez_b","bouche"): A.append(X[k]); V_.append(np.array([0,m[1]*{"bouche":.5}.get(k,1),min(m[2],0)+(-1.5 if k=="bouche" else 0)]))
    A,V_=np.array(A),np.array(V_)/1000; fix=[]      # ce qui ne bouge pas : tour des yeux, front, joues
    for x,y in((25,412),(43,398),(25,380),(14,400),(0,425),(0,440),(60,385),(50,365),(0,405),(35,430)): q=devant(x,y,.28); fix+=[q,q*[-1,1,1]]
    A=np.r_[A,fix]; V_=np.r_[V_,np.zeros((len(fix),3))]; from scipy.interpolate import RBFInterpolator
    A,k=np.unique(A.round(5),axis=0,return_index=True); V_=V_[k]; f=RBFInterpolator(A*1000,V_,kernel="thin_plate_spline",smoothing=2.); r=np.zeros_like(P); k=np.where(tete)[0]; r[k]=f(P[k]*1000); loin=cKDTree(A).query(P)[0]; r*=(lisse(P[:,2],.30,.335)*lisse(P[:,1],.325,.345)*np.exp(-(loin/.05)**4))[:,None]*np.where(wo>.1,.3,1.)[:,None]; l=np.linalg.norm(np.c_[abs(P[:,0]),P[:,1:]]-OEIL,axis=1); return r*lisse(l,.0185,.030)[:,None]
def lisse_peau(U,s=.0035,k=60):
    lo=np.where(np.linalg.norm(U,axis=1)>2e-5)[0]; dd,i=cKDTree(P).query(P[lo],k=k); q=np.exp(-.5*(dd/s)**2); V_=U.copy(); V_[lo]=(q[...,None]*U[i]).sum(1)/q.sum(1)[:,None]; return V_
if __name__=="__main__":
    U=reperes_doux(); print("repères : au plus",(np.linalg.norm(U,axis=1).max()*1000).round(1),"mm")
    for k in range(7):
        if k in(0,2,4): cale_oreilles(P+U)
        dU,m=champ(U,k); U=U+dU; U=lisse_peau(U,.0025,40); U=(np.stack([np.bincount(inv,U[:,j]) for j in range(3)],1)/np.bincount(inv)[:,None])[inv]; print(k,"écart (mm) milieu, 90 % :",m,"bouge",(np.quantile(np.linalg.norm(U,axis=1),[.95,1])*1000).round(1),flush=True)
    np.savez("forme.npz",U=U,tourne={f"{a}_{b}":t for (a,b),t in tourne.items()}); L=[]
    for v in VU:
        a=np.asarray(Image.open(f"../t_{v}.png")).astype(float); xy,q,J,(zb,t,b)=rendu(posee(P+U,v),cam[v],I_=IT); f=t>=0; oe=t>=len(IT); n=np.cross(q[J[:,1]]-q[J[:,0]],q[J[:,2]]-q[J[:,0]]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-12; l=np.clip(n@np.array([.3,.5,.8]),0,1)*220+20; im=np.where(f[...,None],l[t][...,None],255.)*np.ones(3); im[oe]*=[1,1,.3]
        bord=(f^nd.binary_erosion(f,iterations=2))|(oe^nd.binary_erosion(oe,iterations=2)); o=a.copy(); o[bord]=(255,40,40); L.append(np.hstack([o,im]))
    Image.fromarray(np.vstack([np.hstack(L[:3]),np.hstack(L[3:]+[L[0]*0+255])]).clip(0,255).astype(np.uint8)).resize((2400,800),Image.LANCZOS).save("../sup1.png")
