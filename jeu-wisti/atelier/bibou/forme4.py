# peu de réglages, tous lisibles : largeur de la tête étage par étage, sommet, museau ; oreilles : longueur, largeur, pointe, penché
import forme as F, sys; from forme import *
def bosse(x,c,l): t=np.clip(abs(x-c)/l,0,1); return .5+.5*np.cos(np.pi*t)
YK=np.array([.335,.355,.375,.395,.415,.435,.455]); PY=.020
def et_y(y,j): y=np.clip(y,YK[0],YK[-1]); return bosse(y,YK[j],PY)
def fz(z,k): return lisse(z,.165,.265)*(1-lisse(z,.300,.350)) if k==0 else lisse(z,.285,.335)*(1-lisse(z,.360,.395))
def sousjoue(y): return lisse(y,.285,.335)
def bases_tete(p):
    x,y,z=p.T; L=[]
    for j in range(len(YK)):
        for k in(0,1): b=np.zeros_like(p); b[:,0]=x/.065*et_y(y,j)*fz(z,k)*sousjoue(y); L.append(b)
    b=np.zeros_like(p); b[:,1]=lisse(y,.425,.455)*lisse(z,.24,.31); L.append(b)      # sommet du crâne
    return np.stack(L,2)      # (n,3,k)
EA={}
for c,w,s in(("L",woL,1),("R",woR,-1)):
    k=w>.6; q=P[k]; m,n=PLm=(q.mean(0),np.linalg.svd(q-q.mean(0),full_matrices=False)[2][2]); n=n*np.sign(n[2]); o=OR[c]; tip=q[np.argmax(q[:,1])]; a=tip-o; a-=n*(a@n); lg=np.linalg.norm(a); a/=lg; t=np.cross(n,a); t*=np.sign(t[0])*s; EA[c]=(o,a,t,n,lg)      # a : vers la pointe, t : vers le dehors
    print(c,"longueur",round(lg*1000,1),"largeur",np.ptp((q-o)@t).round(4),"plan",n.round(2))
def bases_oreille(p,c,w):
    o,a,t,n,lg=EA[c]; s=(p-o)@a/lg; r=(p-o)@t/.02; W=lisse(w,.02,.55)*lisse(s,-.15,.35); f=[(a,s),(t,r),(t,s),(a,r),(t,r*s),(a,r*s),(t,s*s),(a,r*r),(t,r*r)]; return np.stack([(W*g_)[:,None]*d_ for d_,g_ in f],2)
NH=bases_tete(P[:2]).shape[2]; NE=9
def champ_de(th,p,wl,wr): return bases_tete(p)@th[:NH]+bases_oreille(p,"L",wl)@th[NH:NH+NE]+bases_oreille(p,"R",wr)@th[NH+NE:]
def repli(U): bo=np.linalg.norm(np.c_[abs(P[:,0]),P[:,1:]]-OEIL,axis=1); return U*lisse(bo,.0165,.026)[:,None]
MUS=reperes_doux()      # nez et bouche, d'après les repères
def donnees(U,pas=2):
    L=[]
    for v in VU: p,wl,wr,e,d,ok,_=contour(posee(P+U,v),v,pas); L.append((p,wl,wr,e,d,ok*1.))
    return [np.concatenate([l[i] for l in L]) for i in range(6)]
def total(th): return repli(champ_de(th,P,woL,woR))+MUS*(1-lisse(wo,.05,.3))[:,None]
if __name__=="__main__":
    th=np.zeros(NH+2*NE); U=total(th)
    for tour in range(9):
        if tour in(0,1,2,4,6): cale_oreilles(P+U)
        p,wl,wr,e,d,w=donnees(U); h=wl+wr; a=(h<.3)&(w>0); b=(h>.5)&(w>0); print(tour,"écart tête",(np.quantile(abs(d[a]),[.5,.9])*1000).round(1),"oreilles",(np.quantile(abs(d[b]),[.5,.9])*1000).round(1),flush=True)
        if tour==8: break
        B=np.concatenate([bases_tete(p),bases_oreille(p,"L",wl),bases_oreille(p,"R",wr)],2); M=(B*e[...,None]).sum(1); rob=w/(1+(d/.006)**2); y_=d+M@th; reg=np.r_[np.ones(NH)*1.5,np.tile([1.,1.,1.5,2.5,2.,2.5,2.5,3.,3.],2)*2.2]
        # voisins semblables d'un étage à l'autre
        DD=np.zeros((2*(len(YK)-1),len(th))); 
        for j in range(len(YK)-1):
            for k in(0,1): DD[2*j+k,2*j+k]=2.5; DD[2*j+k,2*j+2+k]=-2.5
        n=np.linalg.lstsq(np.r_[M*rob[:,None],np.diag(reg),DD],np.r_[y_*rob,np.zeros(len(th)+len(DD))],rcond=None)[0]; th+=(n-th)*.7; U=total(th)
    print("largeur par étage (mm à 65 mm du milieu), arrière / avant :",[(round(YK[j]*1000),*(th[2*j:2*j+2]*1000).round(1)) for j in range(len(YK))],"sommet",(th[14]*1000).round(1)); print("oreille L",(th[NH:NH+NE]*1000).round(1)); print("oreille R",(th[NH+NE:]*1000).round(1))
    np.savez("forme4.npz",U=U,th=th,tourne={f"{a}_{b}":t for (a,b),t in tourne.items()})
