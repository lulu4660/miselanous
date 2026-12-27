# champ très doux pour le crâne, les joues et le cou ; chaque oreille dans son plan
import forme as F; from forme import *
mi=np.array([-1,1,1]); Pt=P[ix]
def grille(pas,b0,b1,prox):
    G=np.stack(np.meshgrid(*[np.arange(a,b+1e-6,pas) for a,b in zip(b0,b1)],indexing="ij"),-1).reshape(-1,3); return G[cKDTree(Pt).query(G)[0]<prox]
S1=.030; C1=grille(.021,(0,.30,.17),(.084,.462,.42),.016)
def base1(p):      # symétrique : poids (x,y,z) par centre, x change de signe de l'autre côté
    a=np.exp(-.5*(np.linalg.norm(p[:,None]-C1[None],axis=2)/S1)**2); b=np.exp(-.5*(np.linalg.norm(p[:,None]-(C1*mi)[None],axis=2)/S1)**2); return a-b,a+b
def ch1(p,c): X_,Y_=base1(p); m=len(C1); return np.c_[X_@c[:m],Y_@c[m:2*m],Y_@c[2*m:]]
def lignes1(p,e): X_,Y_=base1(p); return np.c_[X_*e[:,:1],Y_*e[:,1:2],Y_*e[:,2:3]]
# le plan de chaque oreille
PL={}
for c,w in(("L",woL),("R",woR)):
    k=w>.6; m=P[k].mean(0); n=np.linalg.svd(P[k]-m,full_matrices=False)[2][2]; PL[c]=(m,n)
S2=.015; C2={c:grille(.009,*((min(a,b_),y0,z0) for a,b_,y0,z0 in[(0,0,0,0)]),(0,0,0),1) if 0 else None for c in"LR"}
for c,w in(("L",woL),("R",woR)):
    q=P[w>.25]; sel=[q[np.argmax(q[:,1])]]
    while True:
        d_=cKDTree(sel).query(q)[0]
        if d_.max()<.010: break
        sel.append(q[d_.argmax()])
    C2[c]=np.array(sel)
def plan(c,e): n=PL[c][1]; return e-(e@n)[:,None]*n
def ch2(p,wl,wr,o):
    r=np.zeros_like(p)
    for c,w in(("L",wl),("R",wr)):
        G=np.exp(-.5*(np.linalg.norm(p[:,None]-C2[c][None],axis=2)/S2)**2)*lisse(w,.05,.6)[:,None]; r+=plan(c,G@o[c])
    return r
zero=Pt[(Pt[:,2]<.17)|(Pt[:,1]<.30)&(Pt[:,2]<.30)][::12]; yeux=np.array([OEIL+np.array(q)/1000 for q in((0,0,0),(-9,0,8),(12,2,2),(0,10,5),(0,-9,6))]); yeux=np.r_[yeux,yeux*mi]
z_=np.load("cale.npz")["D"]; D_={}; i=0
for k in PAIRES: D_[k]=z_[i:i+3]/1000; i+=6
for k in SEULS: D_[k]=z_[i:i+3]/1000; i+=3
REP=[(X["aile"],np.array([.0008,.000,-.0045]),2.),(X["nez_h"],np.array([0,.0011,-.0050]),2.),(X["nez_b"],np.array([0,-.001,-.0035]),2.),(X["bouche"],np.array([0,.0010,-.0025]),1.5),(X["menton"],np.array([0,-.0025,-.0020]),1.),(X["crane"],np.array([0,-.002,-.002]),1.),(X["or_i"],np.array([-.002,-.0015,-.0005]),1.),(np.array([0,.425,.366]),np.zeros(3),1.)]
def donnees(U,pas=3):
    L=[]
    for v in VU:
        p,wl,wr,e,d,ok,_=contour(posee(P+U,v),v,pas); L.append((p,wl,wr,e,d,ok*1.))
    return [np.concatenate([l[i] for l in L]) for i in range(6)]
if __name__=="__main__":
    c1=np.zeros(3*len(C1)); o={c:np.zeros((len(C2[c]),3)) for c in"LR"}; print("centres",len(C1),{c:len(C2[c]) for c in"LR"}); U=np.zeros_like(P)
    for tour in range(8):
        if tour in(0,2,4,6): cale_oreilles(P+U)
        p,wl,wr,e,d,w=donnees(U); h=wl+wr; print(tour,"écart tête",(np.quantile(abs(d[(h<.3)&(w>0)]),[.5,.9])*1000).round(1),"oreilles",(np.quantile(abs(d[(h>.5)&(w>0)]),[.5,.9])*1000).round(1),"max",(np.linalg.norm(U,axis=1).max()*1000).round(1),flush=True)
        # tête : contours + repères + ce qui ne bouge pas
        k=(w>0)&(h<.5); cible=d[k]+(ch1(p[k],c1)*e[k]).sum(1); rob=1/(1+(d[k]/.006)**2); M=[lignes1(p[k],e[k])*rob[:,None]*.10]; y_=[cible*rob*.10]
        for q,m,po in REP: 
            for j in range(3): M.append(lignes1(q[None],np.eye(3)[j:j+1])*po); y_.append([m[j]*po])
        for j in range(3): E_=np.tile(np.eye(3)[j],(len(yeux),1)); M.append(lignes1(yeux,E_)*1.5); y_.append(np.zeros(len(yeux))); E_=np.tile(np.eye(3)[j],(len(zero),1)); M.append(lignes1(zero,E_)*.4); y_.append(np.zeros(len(zero)))
        M.append(np.eye(len(c1))*.10); y_.append(np.zeros(len(c1))); c1=np.linalg.lstsq(np.concatenate(M),np.concatenate(y_),rcond=None)[0]
        U=ch1(P,c1); U=U*(1-.55*lisse(wo,.2,.8))[:,None]
        # oreilles : ce qui reste, dans leur plan
        U=U+ch2(P,woL,woR,o); p,wl,wr,e,d,w=donnees(U)
        for c,wc in(("L",wl),("R",wr)):
            k=(w>0)&(wc>.05); G=np.exp(-.5*(np.linalg.norm(p[k][:,None]-C2[c][None],axis=2)/S2)**2)*lisse(wc[k],.05,.6)[:,None]; ep=plan(c,e[k]); cible=d[k]+(plan(c,G@o[c])*e[k]).sum(1); m=len(C2[c]); M=np.concatenate([G*ep[:,j:j+1] for j in range(3)],1); s=np.linalg.lstsq(np.r_[M,np.eye(3*m)*1.2],np.r_[cible,np.zeros(3*m)],rcond=None)[0]; o[c]=s.reshape(3,m).T
        U=ch1(P,c1)*(1-.55*lisse(wo,.2,.8))[:,None]+ch2(P,woL,woR,o); bo=np.linalg.norm(np.c_[abs(P[:,0]),P[:,1:]]-OEIL,axis=1); U*=lisse(bo,.017,.027)[:,None]
    np.savez("forme3.npz",U=U,c1=c1,oL=o["L"],oR=o["R"],tourne={f"{a}_{b}":t for (a,b),t in tourne.items()})
