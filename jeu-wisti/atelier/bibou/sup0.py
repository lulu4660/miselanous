from cale import *; from PIL import Image,ImageDraw; from scipy import ndimage as nd
z=np.load("cale.npz"); cam=dict(zip(z["vues"],z["cam"])); E={n:g.at(n,"POSITION").astype(float) for n in("Oeil_L","Oeil_R")}
def rendu(P_,c,E_=E,w=1000,I_=I):
    Q=np.r_[P_,E_["Oeil_L"],E_["Oeil_R"]]; J=np.r_[I_,g.tri("Oeil_L")+len(P_),g.tri("Oeil_R")+len(P_)+len(E_["Oeil_L"])]; q=Ro.from_rotvec(c[:3]).apply(Q-C0); Z=np.exp(c[6])-q[:,2]; xy=proj(Q,c)
    return xy,q,J,raster(xy,Z,J,w,w)
if __name__=="__main__":
    L=[]
    for v in("face","pain","assis","haut"):
        a=np.asarray(Image.open(f"../t_{v}.png")).astype(float); xy,q,J,(zb,t,b)=rendu(P,cam[v]); f=t>=0; oe=t>=len(I); n=np.cross(q[J[:,1]]-q[J[:,0]],q[J[:,2]]-q[J[:,0]]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-12; l=np.clip(n@np.array([.3,.5,.8]),0,1)*220+20; im=np.where(f[...,None],l[t][...,None],255.)*np.ones(3); im[oe]*=[1,1,.3]
        bord=(f^nd.binary_erosion(f,iterations=2))|(oe^nd.binary_erosion(oe,iterations=2)); o=a.copy(); o[bord]=(255,40,40); L.append(np.hstack([o,im]))
    G=np.vstack([np.hstack(L[:2]),np.hstack(L[2:])]); Image.fromarray(G.clip(0,255).astype(np.uint8)).resize((2000,1000),Image.LANCZOS).save("../sup0.png")
