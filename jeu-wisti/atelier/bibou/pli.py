# la peau de Bibou dans chaque posture du jeu, et un rendu simple de sa robe
import sys,json; from cale import *; from gl import R as g_R; from PIL import Image
f=np.load("forme6.npz",allow_pickle=True); U=f["U"]; NO=g.os(); IB=g.binds(); Wp,Jp=g.poids("Wisti"); UV=g.at("Wisti","TEXCOORD_0").astype(float)
def peau(pose,X=None):
    d=json.load(open(f"../poses/{pose}.json")); M=np.stack([np.r_[np.array(d[n.replace(":","_")]).reshape(3,4),[[0,0,0,1]]]@IB[k] for k,n in enumerate(NO)]); X=P+U if X is None else X
    return np.einsum("ij,ijkl,il->ik",Wp/Wp.sum(1)[:,None],M[Jp][:,:,:3,:],np.c_[X,np.ones(len(X))])
def vue(V,cap,haut,vise,larg,w=700,h=700):
    a,b=np.radians(cap),np.radians(haut); av=np.array([np.sin(a)*np.cos(b),np.sin(b),np.cos(a)*np.cos(b)]); dr=np.array([np.cos(a),0,-np.sin(a)]); up=np.cross(av,dr); q=V-np.array(vise); return np.c_[w/2+q@dr/larg*w,h/2-q@up/larg*w],3-q@av,av
def rendu(V,T,cap,haut,vise,larg,w=700,h=700):
    xy,z,av=vue(V,cap,haut,vise,larg,w,h); zb,t,b=raster(xy,z,I,w,h); ok=t>=0; n=normales(V,I); N=T.shape[0]; o=np.full((h,w,3),.55); uv=(UV[I[t[ok]]]*b[ok][:,:,None]).sum(1); c=T[np.clip((uv[:,1]*N).astype(int),0,N-1),np.clip((uv[:,0]*N).astype(int),0,N-1),:3]/255.; nn=(n[I[t[ok]]]*b[ok][:,:,None]).sum(1); l=.55+.45*np.clip(nn@av,0,1); o[ok]=np.maximum(c,.09)*l[:,None]; return o
if __name__=="__main__":
    T=np.array(Image.open(sys.argv[1] if len(sys.argv)>1 else g_R+"prive/bibou_robe.png").convert("RGB").resize((2048,2048),Image.BILINEAR)); As=peau("assis"); De=peau("debout"); print(As.min(0),As.max(0))
    L=[rendu(As,T,c,8,(0,.13,.05),.42) for c in(20,50,80,110,-40,-80)]+[rendu(De,T,c,h,(0,.15,0),.62) for c,h in((60,5),(90,5),(-90,5),(180,-60),(0,-60),(130,5))]
    o=np.concatenate([np.concatenate(L[k:k+6],1) for k in(0,6)],0); Image.fromarray((o.clip(0,1)*255).astype(np.uint8)).resize((2100,700),Image.LANCZOS).save(sys.argv[2] if len(sys.argv)>2 else "robe.png")
