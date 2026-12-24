# robe.py : les pixels de ses photos, posés tels quels sur la forme actuelle
import sys; from proj import *; from scipy import ndimage as ND
TX=4096
@njit(cache=False)
def etale(U,I,A,garde,TX):
    im=np.zeros((TX,TX,A.shape[1]),np.float32); ok=np.zeros((TX,TX),np.uint8); q=np.full((TX,TX),-1,np.int32)
    for k in range(len(I)):
        a,b,c=I[k]
        if not garde[k]: continue
        xa,ya,xb,yb,xc,yc=U[a,0],U[a,1],U[b,0],U[b,1],U[c,0],U[c,1]; d=(xb-xa)*(yc-ya)-(xc-xa)*(yb-ya)
        if abs(d)<1e-9: continue
        for j in range(max(0,int(min(ya,yb,yc))-1),min(TX,int(max(ya,yb,yc))+3)):
            for i in range(max(0,int(min(xa,xb,xc))-1),min(TX,int(max(xa,xb,xc))+3)):
                w1=((i-xa)*(yc-ya)-(xc-xa)*(j-ya))/d; w2=((xb-xa)*(j-ya)-(i-xa)*(yb-ya))/d; w0=1-w1-w2; m=min(w0,w1,w2)
                if m<-.02 and not(m>-.8 and ok[j,i]==0): continue
                if ok[j,i]==2: continue
                im[j,i]=w0*A[a]+w1*A[b]+w2*A[c]; ok[j,i]=2 if m>=-.02 else 1; q[j,i]=k
    return im,ok,q
lin=lambda x:np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4); srgb=lambda x:np.where(x<.0031308,x*12.92,1.055*np.maximum(x,1e-9)**(1/2.4)-.055)
def texels(f=R+"modeles/wisti.glb"):
    M=pieces(f); m=M["Wisti"]; P=m["P"]; I=m["I"]; c=P[I].mean(1); g=(c[:,2]>.20)&(c[:,1]>.27); im,ok,q=etale(m["U"].astype(float)*TX-.5,I,np.hstack([P,m["N"],m["U2"][:,:1],m["C"].astype(float)/(np.iinfo(m["C"].dtype).max if m["C"].dtype.kind=="u" else 1)]).astype(float),g,TX); return M,im,ok,q
def densite(M):
    m=M["Wisti"]; P,I,U=m["P"],m["I"],m["U"]*TX; a3=np.linalg.norm(np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]),axis=1)/2*1e6; d=lambda i,j:U[I[:,i]]-U[I[:,j]]; a2=abs(d(1,0)[:,0]*d(2,0)[:,1]-d(1,0)[:,1]*d(2,0)[:,0])/2; r=np.sqrt(a2/np.maximum(a3,1e-9)); c=P[I].mean(1)
    for nom,k in(("museau",(c[:,2]>.38)&(c[:,1]>.35)),("front",(c[:,2]>.34)&(c[:,1]>.40)&(c[:,1]<.43)),("joue",(abs(c[:,0])>.035)&(c[:,2]>.33)&(c[:,1]<.40)&(c[:,1]>.35)),("oreille",c[:,1]>.45),("corps",c[:,2]<.1)): print(nom,"texels par mm",np.median(r[k]).round(2))

def vue_(M,P,Nn,v,miroir=False,n=0):      # où tombe chaque texel sur la photo, et s'il y est visible
    im=photo_brute(v); n=im.shape[0]; X=P*[-1 if miroir else 1,1,1]; Y=Nn*[-1 if miroir else 1,1,1]; x,y,z=vers_image(X,v,n); c=CAM[v]; d=np.array(c["position"])-X; d/=np.linalg.norm(d,axis=1)[:,None]; co=(Y*d).sum(1)
    if v not in ZB: 
        zb=np.full((n,n),1e9); zo=np.full((n,n),1e9)
        for nom,m in M.items(): a,b,e=vers_image(m["P"],v,n); t,_=trace(a,b,e,m["I"],np.zeros((len(a),1)),n); zb=np.minimum(zb,t); zo=np.minimum(zo,t) if nom!="Wisti" else zo
        ZB[v]=(zb,zo<=zb+1e-6)
    zb,oeil=ZB[v]; i=np.clip(np.round(x).astype(int),0,n-1); j=np.clip(np.round(y).astype(int),0,n-1); dans=(x>2)&(y>2)&(x<n-3)&(y<n-3); vis=dans&(z<zb[j,i]+.0022); return x,y,co,vis
ZB={}
def photo_brute(v):
    from PIL import Image,ImageOps; f,b=CADRE[v]; return lin(np.asarray(ImageOps.exif_transpose(Image.open(U+f+"-image.jpg")).convert("RGB").crop(b)).astype(float)/255)
def dessous(M,v,T_,n=1000):      # le modèle, texture seule, sans aucune lumière
    zb=np.full((n,n),1e9); o=np.full((n,n,3),.5)
    for nom,m in M.items():
        a,b,e=vers_image(m["P"],v,n); z,im=trace(a,b,e,m["I"],m["U"].astype(float),n); k=z<zb; zb[k]=z[k]
        if nom=="Wisti": co=[im[...,1]*TX-.5,im[...,0]*TX-.5]; c=np.stack([ND.map_coordinates(T_[...,i],co,order=1,mode="nearest") for i in range(3)],-1); o[k]=c[k]
        else: o[k]=(.45,.36,.05)
    return o
