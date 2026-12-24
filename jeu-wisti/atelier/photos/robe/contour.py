# contour.py : la forme amenée exactement sur le contour de ses deux photos (face et trois quarts) -> contour.npz
from pose3 import *; from scipy.optimize import minimize; from scipy.spatial import cKDTree; from PIL import Image
def lisse(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
F=sys.argv[1]; M0=pieces(F); S=poids(F); NO,B,W,Jo=S; P0=M0["Wisti"]["P"]; I=M0["Wisti"]["I"]; OEIL=np.array([.024,.3946,.3703]); n=1000
wo=sum((W*(Jo==NO.index("oreille."+c))).sum(1) for c in"LR"); mq={v:np.load(f"masque_{v}.npy") for v in"FT"}; U_=np.zeros_like(P0); EC=dict(ECOUTE)
libre=lisse(np.linalg.norm(np.c_[abs(P0[:,0]),P0[:,1:]]-OEIL,axis=1),.0185,.030)*lisse(P0[:,2],.120,.200)
def lien(v,x0): D=dict(M0["Wisti"]); D["P"]=x0; return assis({**M0,"Wisti":D},S,v,EC[v])
def ecarts(v,U,pas=4):
    M=lien(v,P0+U); zz,q,A=silhouette(M,v,n,np.c_[P0,wo,np.arange(len(P0))*0.]); g=zz<1e8; dg=ND.gaussian_filter(np.where(g,ND.distance_transform_edt(g),-ND.distance_transform_edt(~g)),3.); gy,gx=np.gradient(dg); bord=g&~ND.binary_erosion(g); y,x=np.where(bord); k=(x>3)&(y>3)&(x<n-4)&(y<n-4)&((x+3*y)%pas==0); y,x=y[k],x[k]; nx,ny=-gx[y,x],-gy[y,x]; l=np.hypot(nx,ny)+1e-9; nx/=l; ny/=l
    m=ND.gaussian_filter(mq[v].astype(float),1.5); t=np.arange(-46,47); X=x[:,None]+nx[:,None]*t; Y=y[:,None]+ny[:,None]*t; val=ND.map_coordinates(m,[Y,X],order=1,mode="nearest")>.5; ch=val[:,:-1]&~val[:,1:]; dist=np.where(ch,abs(t[:-1]+.5),99); i=dist.argmin(1); d=t[i]+.5; ok=dist.min(1)<45
    c=CAM[v]; z=zz[y,x]; mm=z*c["taille"]/(n*.05); e=np.array(c["x"])[None]*nx[:,None]-np.array(c["y"])[None]*ny[:,None]; return A[y,x,:3],A[y,x,3],e,d*mm,ok,(x,y,d)
def champ(U,tours=12):
    L=[]
    for v in"FT":
        p,o,e,d,ok,_=ecarts(v,U); z=p[:,2]; w=ok*lisse(z,.150,.215)*(np.linalg.norm(np.c_[abs(p[:,0]),p[:,1:]]-OEIL,axis=1)>.020)
        if v=="T": w=w*~((p[:,1]<.330)&(z>.24))      # la gorge : c'est la posture, pas la forme
        if v=="F": w=w*(p[:,1]>.300)
        # ramené au repos : l'inverse de la pose du point
        k=cKDTree(P0).query(p)[1]; G=lien(v,P0)["Wisti"]["G"][k][:,:,:3]; e=np.einsum("nji,nj->ni",G,e); L.append((p,o,e,d,w))
    p,o,e,d,w=[np.concatenate([l[i] for l in L]) for i in range(5)]; mi=np.array([-1,1,1]); p,e=np.r_[p,p*mi],np.r_[e,e*mi]; o,d,w=[np.r_[a,a] for a in(o,d,w)]; k=w>.01; p,o,e,d,w=p[k],o[k],e[k],d[k],w[k]
    s=np.where(o>.5,.0095,.0095+.0085*(1-lisse(p[:,2],.245,.300))); D=np.linalg.norm(p[:,None]-p[None],axis=2); K=np.exp(-.5*(D/np.minimum(s[:,None],s[None]))**2)*w[None]; K/=K.sum(1)[:,None]+.4; u=np.zeros_like(p)
    for _ in range(tours): r=d-(u*e).sum(1); u=u+K@(e*r[:,None])
    # du contour vers toute la tête
    q=cKDTree(p); dd,i=q.query(P0,k=140); sv=np.where(wo>.5,.0095,.0095+.0085*(1-lisse(P0[:,2],.245,.300)))[:,None]; g=np.exp(-.5*(dd/sv)**2)*w[i]; return (g[...,None]*u[i]).sum(1)/(g.sum(1)+.25)[:,None]*libre[:,None],d
def tour_oreilles(U):
    zz=None
    for c,j in(("L",0),("R",1)):
        x0,y0,x1,y1=((480,45,740,310),(40,120,250,300))[j]; best=None
        for t in np.arange(-.1,.75,.05)+EC["T"][j]*0:
            E=list(EC["T"]); E[j]=t; M=assis({**M0,"Wisti":{**M0["Wisti"],"P":P0+U}},S,"T",E); g=silhouette({"Wisti":M["Wisti"]},"T",n)[0][y0:y1,x0:x1]<1e8; e=(g!=mq["T"][y0:y1,x0:x1]).mean(); best=(e,t) if best is None or e<best[0] else best
        EC["T"][j]=float(best[1]); print(c,"tour",round(best[1],2),"écart",round(best[0],4))
def planche(U,f):
    L=[]
    for v in"TF":
        g=silhouette(lien(v,P0+U),v)[0]<1e8; p=(255*(photo(v,1000)/255.)**.6).astype(np.uint8)
        for a,c in((g,(255,50,40)),(mq[v],(60,220,255))): e=ND.binary_dilation(a)^a; p[ND.binary_dilation(e)]=c
        L.append(p)
    Image.fromarray(np.hstack(L)).save(f)
if __name__=="__main__":
    for k in range(5):
        if k in(0,2,4): tour_oreilles(U_)
        dU,d=champ(U_); U_+=dU; l=np.linalg.norm(U_,axis=1); mx=np.where(wo>.5,.0085,.0095-.0050*(1-lisse(P0[:,2],.270,.315))); U_*=np.where(l>mx*.6,(mx*.6+mx*.4*np.tanh((l-mx*.6)/(mx*.4)))/np.maximum(l,1e-9),1)[:,None]; print(k,"écart au contour (mm)",(np.quantile(abs(d),[.5,.9,.98])*1000).round(1),"bouge",(np.quantile(np.linalg.norm(U_,axis=1),[.9,.99,1])*1000).round(1))
    # lissé le long de la peau, pour qu'aucune bosse ne reste
    t=cKDTree(P0); lo=np.where(np.linalg.norm(U_,axis=1)>2e-5)[0]; dd,i=t.query(P0[lo],k=120); g=np.exp(-.5*(dd/np.where(wo[lo]>.5,.0045,.0045+.0035*(1-lisse(P0[lo][:,2],.280,.320)))[:,None])**2); U_[lo]=(g[...,None]*U_[i]).sum(1)/g.sum(1)[:,None]; print("après lissage",(np.quantile(abs(champ(U_)[1]),[.5,.9,.98])*1000).round(1))
    np.savez("contour_brut.npz",U=U_,ec=EC["T"]); planche(U_,"c3.png")
    # vu sous d'autres angles, en terre
    def terre(U,az,el=.05,h=620):
        Mx=lien("F",P0+U); q=0; zz=np.full((h,h),1e9); im=np.zeros((h,h,3)); D=np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)]); r_=np.cross([0,1,0],D); r_/=np.linalg.norm(r_); u_=np.cross(D,r_); c0=np.array([0,.375,.30])
        for nom,m in Mx.items():
            p=m["P"]-c0; X=h/2+p@r_*h/.26; Y=h/2-p@u_*h/.26; Z=1-p@D; I_=m["I"]
            if nom=="Wisti": fn=np.cross(m["P"][I_[:,1]]-m["P"][I_[:,0]],m["P"][I_[:,2]]-m["P"][I_[:,0]]); r2=np.unique((P0*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); A=np.zeros((r2.max()+1,3)); [np.add.at(A,r2[I_[:,j]],fn) for j in range(3)]; Nn=A[r2]; Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-12
            else: Nn=m["N"]
            t,a=trace(X,Y,Z,I_,Nn,h); k=t<zz; zz[k]=t[k]; L_=r_*-.45+u_*.6+D*.66; s_=np.clip(a[k]@L_,0,1)[:,None]*190+40; im[k]=s_*(np.array([1,1,1]) if nom=="Wisti" else np.array([.8,.9,.3]))
        return im
    az=[.75,1.2,1.57,2.3,3.14]; Image.fromarray(np.vstack([np.hstack([terre(u,a) for a in az]) for u in(U_*0,U_)]).clip(0,255).astype(np.uint8)).save("c4.png")
