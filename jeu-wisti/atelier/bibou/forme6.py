# Bibou est un gros chat : cou aussi large que la tête, flancs et ventre ronds, cuisses pleines, pattes épaisses (mesuré sur les photos assises)
from forme5 import *
import sys; from scipy.sparse import coo_matrix
f5=np.load("forme5.npz",allow_pickle=True); U=f5["U"].copy()
nv=inv.max()+1; Pu=np.zeros((nv,3)); Pu[inv]=P; Iu=inv[I]; e=np.concatenate([Iu[:,[0,1]],Iu[:,[1,2]],Iu[:,[2,0]]]); A_=coo_matrix((np.ones(len(e)*2),(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),(nv,nv)).tocsr(); A_.data[:]=1; dg=np.asarray(A_.sum(1)).ravel()
def lisse_s(a,n):
    for _ in range(n): a=.5*a+.5*(A_@a)/np.maximum(dg,1)[:,None]
    return a
Nu=np.zeros((nv,3)); Nu[inv]=N0; Nu=lisse_s(Nu,14); Nu/=np.linalg.norm(Nu,axis=1)[:,None]+1e-9
x,y,z=Pu.T; ax=abs(x)
def L_(a,b,c): return lisse(a,b,c)
W_=g.poids("Wisti"); NO=g.os(); 
def pds(*n):
    k=[NO.index(q) for q in n if q in NO]; w=(W_[0]*np.isin(W_[1],k)).sum(1); o=np.zeros(nv); o[inv]=w; return o

C=lambda *n:sum(pds(q+"."+c) for q in n for c in"LR")
bras_=np.clip(C("avantbras","main","doigts","coude","radius","poignet","paume"),0,1); main_=np.clip(C("main","doigts","paume"),0,1); haut_=np.clip(C("epaule","omo","deltoide","triceps","aisselle","poitrail"),0,1)
jambe_=np.clip(C("jambe","meta","pied","tibia","jarret","plante"),0,1); pied_=np.clip(C("pied","plante"),0,1); cuis_=np.clip(C("cuisse","quadriceps","fesse","genou"),0,1); queue_=np.clip(sum(pds(f"queue{i}") for i in range(1,8)),0,1); tete_=np.clip(pds("tete")+C("oreille","oeil","paupB","paupH"),0,1); cou_=np.clip(pds("cou1","cou2"),0,1)
def gros(k=1.):
    bas=lisse(-Nu[:,1],.15,.85); haut=lisse(Nu[:,1],.25,.9); cote=lisse(abs(Nu[:,0]),.25,.85); av=lisse(Nu[:,2],.2,.8)
    tronc=lisse(z,-.20,-.10)*(1-lisse(z,.20,.26)); ar=1-lisse(z,-.02,.12); r=tronc*((.0215+.0085*ar)*cote*(1-lisse(y,.275+.02*ar,.345+.015*ar))+(.0110+.0060*ar)*bas+(.0035+.0015*ar)*haut)
    r=np.maximum(r,.0125*lisse(z,.10,.16)*(1-lisse(z,.24,.29))*lisse(y,.15,.20)*(1-lisse(y,.315,.35))*np.maximum(cote,av))      # épaules et poitrail
    r=np.maximum(r,lisse(z,.165,.215)*(1-lisse(z,.312,.345))*lisse(y,.20,.25)*(1-lisse(y,.352,.380))*(.0110*np.maximum(np.maximum(cote,av),.9*bas)+.0040*haut))      # le cou
    r=np.maximum(r,.0345*cuis_*np.maximum(cote*lisse(x*Nu[:,0],0,.004),lisse(-Nu[:,2],.2,.8)*.7))
    r=r*(1-np.maximum(np.maximum(bras_,jambe_),np.maximum(queue_,tete_*lisse(y,.335,.355))))+bras_*(.0042-.0012*main_)+jambe_*(.0036-.0008*pied_)
    r*=1-tete_*lisse(z,.325,.35)
    coussin=lisse(.012-y,0,.006); r*=1-coussin      # la plante des pieds reste au sol
    return r*k
if __name__=="__main__":
    k=float(sys.argv[1]) if len(sys.argv)>1 else 1.
    r=gros(k); r=lisse_s(r[:,None],10)[:,0]; d=Nu*r[:,None]; d=lisse_s(d,3)
    # rien ne passe de l'autre côté du milieu
    d[:,0]=np.where(x*(x+d[:,0])<0,-x*.6,d[:,0]); U6=U+d[inv]; m=np.linalg.norm(U6,axis=1); print("max",m.max()*1000)
    for nom,q in(("cou",(abs(z-.26)<.02)&(cou_>.3)),("ventre",(abs(z-.0)<.03)&(cuis_<.3)),("poitrail",abs(z-.17)<.02)):
        if q.any(): w=[np.ptp((Pu+dd)[q&(y>.15)],0)*100 for dd in(0*d,d)]; print(nom,w[0].round(1),"->",w[1].round(1))
    # le bouc : un menton plus lourd, qui descend
    m=np.exp(-.5*(P[:,0]/.025)**2)*lisse(P[:,2],.322,.362)*lisse(.3398-P[:,1],0,.0065); U6[:,1]-=.0052*m; U6[:,2]+=.0010*m*lisse(P[:,2],.385,.395)
    # et large : sous la lèvre, la mâchoire avance de chaque côté du menton, le bouc y monte jusqu'aux coins de la bouche
    GU=g.forme("Wisti",g.noms_formes("Wisti").index("gueule")).astype(float); mq=np.clip(np.linalg.norm(GU,axis=1)/.006,0,1)*(P[:,2]>.3); a_=abs(P[:,0])
    k_=mq*lisse(a_,.007,.018)*(1-lisse(a_,.026,.038))*lisse(P[:,1],.314,.329); k_=lisse_s(np.bincount(inv,k_,nv)[:,None]/np.bincount(inv,minlength=nv)[:,None],2)[:,0][inv]*(mq>.05); U6[:,2]+=.0160*k_*lisse(.388-P[:,2],0,.020); U6[:,1]-=.0028*k_
    np.savez("forme6.npz",U=U6,tourne=f5["tourne"].item())
