# La lumière ne doit pas sauter d'un morceau d'image à l'autre : on la lisse dans la pièce (en 3D), entre points voisins tournés du même côté.
import json,struct,numpy as np; from numba import njit
def maille(f):
    b=open(f,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); o=28+n; T={5126:np.float32,5123:np.uint16,5125:np.uint32}; C={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
    def lis(i): a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; return np.frombuffer(b,T[a["componentType"]],a["count"]*C[a["type"]],o+v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,C[a["type"]])
    p=j["meshes"][0]["primitives"][0]; a=p["attributes"]; return lis(a["POSITION"]),lis(a["NORMAL"]),lis(a["TEXCOORD_0"]),lis(p["indices"]).reshape(-1,3).astype(np.int64)
@njit(cache=True)
def carte(U,I,P,N,H):      # position et direction de chaque point de l'image
    r=np.zeros((H,H,6),np.float32); plein=np.zeros((H,H),np.bool_)
    for k in range(len(I)):
        a,b,c=I[k]; x0,y0,x1,y1,x2,y2=U[a,0]*H-.5,U[a,1]*H-.5,U[b,0]*H-.5,U[b,1]*H-.5,U[c,0]*H-.5,U[c,1]*H-.5; d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(d)<1e-9: continue
        e=-.75/max(1.,np.sqrt(abs(d)))
        for j in range(max(0,int(min(y0,y1,y2))-1),min(H,int(max(y0,y1,y2))+3)):
            for i in range(max(0,int(min(x0,x1,x2))-1),min(H,int(max(x0,x1,x2))+3)):
                w1=((i-x0)*(y2-y0)-(x2-x0)*(j-y0))/d; w2=((x1-x0)*(j-y0)-(i-x0)*(y1-y0))/d; w0=1-w1-w2
                if w0>=e and w1>=e and w2>=e:
                    plein[j,i]=True
                    for q in range(3): r[j,i,q]=w0*P[a,q]+w1*P[b,q]+w2*P[c,q]; r[j,i,3+q]=w0*N[a,q]+w1*N[b,q]+w2*N[c,q]
    return r,plein
def lisse(L,f,rayon):      # rayon (m) : une valeur par point de l'image
    from scipy.spatial import cKDTree; P,N,U,I=maille(f); H=L.shape[0]; c,plein=carte(U.astype(np.float64),I,P,N,H); y,x=np.nonzero(plein); p=c[y,x,:3]; n=c[y,x,3:]; n=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-6); s=rayon[y,x]; v=L[y,x]; R=v.copy(); rng=np.random.default_rng(2)
    for r in np.unique(s[s>0]):
        ici=np.nonzero(s==r)[0]; m=rng.permutation(ici)[:max(40000,min(len(ici),260000))]; t=cKDTree(p[m]); q,k=t.query(p[ici],40,distance_upper_bound=2.2*r,workers=4); ok=k<len(m); k=m[np.where(ok,k,0)]
        w=ok*np.exp(-q.clip(0,1)**2/(2*(r*r)))*np.clip(np.einsum("ij,ikj->ik",n[ici],n[k]),0,1)**.6; w=w.astype(np.float32); R[ici]=((w[...,None]*v[k]).sum(1)+1e-3*v[ici])/(w.sum(1)+1e-3)[:,None]
    G=L.copy(); G[y,x]=R; return G
class Plat:      # un coussin mis à plat, face puis dos : on le peint d'un seul geste au lieu de morceau par morceau, puis on le recoud
    def __init__(s,c,m,echelle):      # c : carte(), m : les points du tissu, echelle : points par mètre
        q=c[m]; x=q[:,:3]-q[:,:3].mean(0); _,V=np.linalg.eigh(x.T@x); u,v=x@V[:,1],x@V[:,2]; s.m=m; s.u=((u-u.min())*echelle+12).astype(np.float32); s.v=((v-v.min())*echelle+12).astype(np.float32); s.face=q[:,3:]@V[:,0]>0; s.taille=(int(s.v.max())+13,int(s.u.max())+13)
    def etale(s,a,net):      # image de l'atlas -> deux images plates ; net : taille du filtre qui efface les points échappés des morceaux voisins
        import cv2; r=[]
        for f in(True,False):
            k=s.face==f; so=np.zeros((*s.taille,3),np.float32); n=np.zeros(s.taille,np.float32); i,j=np.rint(s.v[k]).astype(int),np.rint(s.u[k]).astype(int); np.add.at(so,(i,j),a[s.m][k][:,:3]); np.add.at(n,(i,j),1); im=so/np.maximum(n,1)[...,None]; vide=n==0
            for q in(1,2.5,8,30): w=cv2.GaussianBlur(n,(0,0),q); ici=vide&(w>.02); im[ici]=(cv2.GaussianBlur(so,(0,0),q)/np.maximum(w,1e-6)[...,None])[ici]; vide&=~ici      # les trous, de proche en proche
            r.append(np.dstack([cv2.medianBlur((np.clip(im[...,e],0,1)*255).astype(np.uint8),net).astype(np.float32)/255 for e in range(3)]))
        return r
    def recoud(s,a,plats):      # deux images plates -> l'atlas
        from scipy.ndimage import map_coordinates as va; v=a[s.m]
        for f,p in zip((True,False),plats): k=s.face==f; v[k,:3]=np.stack([va(p[...,e],(s.v[k],s.u[k]),order=1) for e in range(3)],-1)
        a[s.m]=v; return a
def rentre(entree,sortie,choix,pas):      # rentre d'un cheveu le bord des morceaux choisis (un oui/non par triangle), pour ne jamais lire la peinture du voisin
    b=bytearray(open(entree,"rb").read()); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); a=j["accessors"][j["meshes"][0]["primitives"][0]["attributes"]["TEXCOORD_0"]]; o=28+n+j["bufferViews"][a["bufferView"]].get("byteOffset",0)+a.get("byteOffset",0)
    _,_,U,I=maille(entree); U=U.copy(); F=I[choix]; _,g=np.unique(np.round(U,6),axis=0,return_inverse=True); g=g.ravel(); compte={}
    for t in F:
        for k in range(3): x,y,z=t[k],t[(k+1)%3],t[(k+2)%3]; e=(min(g[x],g[y]),max(g[x],g[y])); compte.setdefault(e,[]).append((x,y,z))
    d=np.zeros((g.max()+1,2)); c=np.zeros(g.max()+1)
    for e,l in compte.items():
        if len(l)>1: continue
        x,y,z=l[0]; v=U[y]-U[x]; m=np.array((-v[1],v[0]))/max(np.hypot(*v),1e-9); m=m*np.sign(m@(U[z]-U[x])); haut=abs(m@(U[z]-U[x])); m=m*min(pas,haut*.3)
        for q in(g[x],g[y]): d[q]+=m; c[q]+=1
    k=np.unique(F); s=g[k]; U[k]+=(d[s]/np.maximum(c[s],1)[:,None]*np.where(c[s]>1,1.25,1)[:,None]).astype(np.float32); b[o:o+U.nbytes]=U.astype(np.float32).tobytes(); open(sortie,"wb").write(b); return int((c>0).sum())
def comble(L,f,choix,seuil=.012,rayon=.06):      # l'intérieur caché du bois (là où deux barreaux se croisent) est noir : on y prolonge la lumière du bois voisin, tourné du même côté
    from scipy.spatial import cKDTree; from scipy.ndimage import binary_dilation as gros; P,N,U,I=maille(f); H=L.shape[0]; c,plein=carte(U.astype(np.float64),I,P,N,H); m=plein&choix; noir=m&gros(m&(L.max(-1)<seuil),iterations=2); bon=m&~noir; n=lambda k:c[k][:,3:]/np.maximum(np.linalg.norm(c[k][:,3:],axis=1,keepdims=True),1e-6)
    ecart=.5; t=cKDTree(np.hstack([c[bon][:,:3],n(bon)*ecart])); d,k=t.query(np.hstack([c[noir][:,:3],n(noir)*ecart]),24,distance_upper_bound=rayon,workers=4); v=L[bon]; ok=k<len(v); d=np.where(ok,d,9.); w=ok*np.exp(-(d-d[:,:1]).clip(0,1)**2/(2*.008**2)); w[~ok]=0; s=w.sum(1); R=L.copy(); x=L[noir]; g=s>0; x[g]=((w[...,None]*v[np.where(ok,k,0)]).sum(1)/np.maximum(s,1e-9)[:,None])[g]; R[noir]=x; return R,int(noir.sum()),int(g.sum())
