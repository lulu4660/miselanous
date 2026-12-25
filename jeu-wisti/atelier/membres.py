"""Les pattes de Wisti comme de vrais volumes. Les os sont rigides (olécrane, rotule et talon compris), la cage thoracique, le dos et le bassin aussi ;
entre eux et la peau, une chair élastique qui garde son volume (chair_volume.py). On plie la patte, la chair trouve sa place."""
import numpy as np,chair_volume as cv
from scipy.spatial.transform import Rotation as Ro
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
AVANT=("omo","epaule","avantbras","main","doigts"); ARRIERE=("cuisse","jambe","meta","pied"); REF={AVANT:"dos4",ARRIERE:"bassin"}
uni=lambda v:v/np.linalg.norm(v)
def os_avant(rep):
    O,E,C,M,D=[rep(k+".L") for k in AVANT]; bout=D+np.array([0,-.04,.32]); u=uni(C-M); ar=np.array([0,0,-1.]); ar=uni(ar-u*(ar@u))
    return {"omo":(O+np.array([.10,-.10,0]),E+(O-E)*.10,.09),"epaule":(E+(C-E)*.04,C-(C-E)*.08,.09),"avantbras":(C+(M-C)*.07,M-(M-C)*.05,.085),"main":(M+(D-M)*.1,D-(D-M)*.1,.10),"doigts":(D+np.array([0,.02,.04]),bout,.10),"+avantbras":(C+ar*.05,C+ar*.13+u*.10,.07)}
def os_arriere(rep):
    H,K,J,P=[rep(k+".L") for k in ARRIERE]; bout=P+np.array([0,-.05,.40]); u=uni(K-H); av=np.array([0,0,1.]); av=uni(av-u*(av@u)); v=uni(J-P); ar=np.array([0,0,-1.]); ar=uni(ar-v*(ar@v))
    return {"cuisse":(H+(K-H)*.03,K-(K-H)*.10,.11),"jambe":(K+(J-K)*.08,J-(J-K)*.06,.085),"meta":(J+(P-J)*.08,P-(P-J)*.1,.085),"pied":(P+np.array([0,.0,.05]),bout,.09),"+meta":(J+ar*.05,J+ar*.10+v*.10,.06)}
MOU=.08
class Membre(cv.Volume):
    def __init__(s,Vs,Fs,rep,noms,pas=.075,noyau=True):
        av=noms is AVANT; d=(os_avant if av else os_arriere)(rep); s.chaine=noms; Z=rep("dos4")[2]; B=rep("bassin")
        boite=(np.array([-1.,-.08,Z-1.25]),np.array([1.05,4.2,3.05])) if av else (np.array([-1.,-.08,-2.55]),np.array([1.05,4.2,.35]))
        super().__init__(Vs,Fs,{k:v[:2] for k,v in d.items()},pas,{k:v[2] for k,v in d.items()},boite); X=s.X0; x,y,z=X.T; el=lambda c,r:(((X-c)/r)**2).sum(1)<1
        if av: tenu=el((0,2.68,.95),(.34,.56,1.0))|(z<boite[0][2]+.12)|((z>2.35)&(y>2.75))|((abs(x)<.28)&(y>3.08))|((x<-.12)&(y>1.9))|((x<-.02)&(y<1.95))
        else: tenu=el((0,3.05,-1.25),(.24,.34,.75))|el((0,2.55,.1),(.36,.55,.75))|(z>boite[1][2]-.12)|((abs(x)<.24)&(y>3.12))|((x<-.14)&(y>1.2))|((x<-.02)&(y<1.6))|(z<-2.0)&(y>2.0)
        # la peau du flanc et de l'aisselle est lâche : loin des os de la patte, la chair cède dix fois plus volontiers
        g=X[s.tet].mean(1); e=np.min([np.linalg.norm(g-(p+np.clip((g-p)@(q-p)/((q-p)@(q-p)),0,1)[:,None]*(q-p)),axis=1) for p,q,_ in d.values()],0); s.vol=s.vol*(1-(1-MOU)*smooth(e,.20,.48)); s.M=__import__("scipy.sparse",fromlist=["x"]).diags(np.repeat(s.vol,3))
        k=len(s.noms); s.noms.append("tronc"); m=tenu&~s.fixe; s.qui[m]=k; s.fixe|=m; s.attache(None)
        u=(~s.fixe[s.tet]).any(1); s.utile=np.nonzero(u)[0]; q=np.repeat(u,3); s.Gu=s.G[np.nonzero(q)[0]]; s.Bu=(s.Gu.T@__import__("scipy.sparse",fromlist=["x"]).diags(np.repeat(s.vol[u],3))).tocsr()[s.libre]
        Ku=(s.Gu.T@__import__("scipy.sparse",fromlist=["x"]).diags(np.repeat(s.vol[u],3))@s.Gu).tocsr(); s.Kf=Ku[s.libre][:,s.tenu]
    def pose(s,R,t,depart,iters=60):
        X=depart.copy(); f=s.tenu; q=s.qui[f]; X[f]=np.einsum("nij,nj->ni",R[q],s.X0[f])+t[q]; Kf=s.Kf@X[f]*(1+s.nu)
        for it in range(iters):
            F=(s.Gu@X).reshape(-1,3,3).transpose(0,2,1); U,S_,Vt=np.linalg.svd(F); d=np.sign(np.linalg.det(U)*np.linalg.det(Vt)); U[:,:,2]*=d[:,None]; S_[:,2]*=d; Rm=U@Vt; S2=np.maximum(S_,.15)
            for _ in range(5): c=S2.prod(1)-1; gr=np.stack([S2[:,1]*S2[:,2],S2[:,0]*S2[:,2],S2[:,0]*S2[:,1]],1); D=S2-S_; lam=((gr*D).sum(1)-c)/np.maximum((gr**2).sum(1),1e-9); S2=np.clip(S_+gr*lam[:,None],.1,4)
            Pv=(U*S2[:,None])@Vt; N=s.lu.solve(s.Bu@((Rm+s.nu*Pv).transpose(0,2,1).reshape(-1,3))-Kf); e=np.abs(N-X[s.libre]).max(); X[s.libre]=N
            if e<.0025: break
        return X
    def plie(s,r,rep,pas=5,iters=10,fin=45):
        """r[os] : (4,4), de la posture debout à la posture, vu du tronc. Rend la peau, dans le même repère."""
        X=s.X0.copy()
        for i in range(1,pas+1):
            z=entre(r,rep,s.chaine,i/pas); R=np.stack([z[k.strip("+")][:3,:3] for k in s.noms]); t=np.stack([z[k.strip("+")][:3,3] for k in s.noms]); X=s.pose(R,t,X,iters if i<pas else fin)
        return s.S@X
def entre(r,rep,chaine,u):      # articulation par articulation, de debout (0) à la posture (1)
    z={"tronc":np.eye(4)}; av="tronc"; A=np.eye(4)
    for k in chaine: l=np.linalg.inv(A)@r[k]; p=rep(k+".L"); q=l[:3,:3]@p+l[:3,3]-p; m=np.eye(4); m[:3,:3]=Ro.from_rotvec(Ro.from_matrix(l[:3,:3]).as_rotvec()*u).as_matrix(); m[:3,3]=p+q*u-m[:3,:3]@p; z[k]=z[av]@m; av=k; A=r[k]
    return z
MIROIR=np.diag([-1,1,1,1.])
def vus_du_tronc(m,o,chaine,S):
    """m : (os,4,4), déplacement de chaque os depuis le repos (dm). Côté droit : en miroir, pour ne garder qu'une patte."""
    ref=np.linalg.inv(m[o(REF[chaine])]); r={}
    for k in chaine: t=ref@m[o(k+"."+S)]; r[k]=MIROIR@t@MIROIR if S=="R" else t
    return r
