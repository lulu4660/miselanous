# forme complète de Bibou : tête (forme4), arête du nez, oreille gauche abîmée, menton, collerette, corps dodu
import forme as F; from forme4 import *
f=np.load("forme4.npz",allow_pickle=True); U=f["U"].copy(); F.tourne.update({tuple(k.split("_")):v for k,v in f["tourne"].item().items()})
g2=lambda a,s:np.exp(-.5*(a/s)**2); x,y,z=P.T; N0=normales(P,I)
def corps(kr=1.,kb=1.):
    D=np.zeros_like(P); pas_oreille=1-lisse(wo,.02,.2); pas_oeil=lisse(np.linalg.norm(np.c_[abs(x),y,z]-OEIL,axis=1),.018,.030)
    D[:,2]+=.0024*g2(x,.0085)*g2(y-.388,.011)*lisse(z,.37,.39)*pas_oeil      # arête du nez pleine
    m=g2(x,.016)*g2(y-.334,.007)*lisse(z,.365,.385)*lisse(.3415-y,-.001,.002); D[:,1]-=.0020*m; D[:,2]+=.0002*m      # le bouc épaissit le menton
    # collerette : le poil blanc du cou et du poitrail, long et épais
    q=lisse(z,.165,.215)*(1-lisse(z,.315,.345))*lisse(y,.215,.260)*(1-lisse(y,.335,.375))*lisse(N0[:,2]*.6-N0[:,1]*.5+abs(N0[:,0])*.35+.1,.0,.35); r=.0065*kr*q; D+=N0*r[:,None]*pas_oreille[:,None]
    # ventre et flancs dodus
    v=lisse(z,-.10,-.02)*(1-lisse(z,.09,.17))*lisse(.30-y,.0,.09); fl=lisse(z,-.13,-.05)*(1-lisse(z,.10,.18)); D[:,1]-=.0070*kb*v*lisse(-N0[:,1],-.1,.5); D[:,0]+=N0[:,0]*.0050*kb*fl*(1-lisse(y,.32,.38))*lisse(y,.13,.18)
    return D
def oreille_abimee(U):
    # sa pointe usée, son bord du dehors dentelé, le petit repli clair de sa base : rien de plus que ce que montrent les photos
    o,a,t,n,lg=EA["L"]; s_=(P-o)@a/lg; r_=(P-o)@t; k=woL>.5; gr=np.linspace(0,1.06,24); bo=np.array([[r_[k&(abs(s_-c)<.05)].min(),r_[k&(abs(s_-c)<.05)].max()] if (k&(abs(s_-c)<.05)).sum()>3 else [np.nan]*2 for c in gr]); ok=~np.isnan(bo[:,0]); de,ex=[np.interp(s_,gr[ok],bo[ok,j]) for j in(0,1)]; W=lisse(woL,.15,.6)
    q=np.clip((r_-de)/np.maximum(ex-de,.004),0,1); V_=U.copy()
    creux=np.interp(s_,[.16,.24,.31,.38,.45,.53,.61,.70,.77,.84,.92,1.05],[0,.7,2.0,.6,1.8,.3,1.4,.2,2.2,3.2,2.6,1.5]); V_-=np.outer(W*q**2.5*creux*.001,t)
    V_-=np.outer(W*lisse(s_,.70,1.)*(.3+.7*q)*.0030,a)
    pli=np.exp(-.5*((s_-.13)/.08)**2)*np.exp(-.5*((q-.86)/.10)**2)*W; V_+=np.outer(pli*.0030,n); return V_
if __name__=="__main__":
    U=U+corps(); U=oreille_abimee(U); m=np.linalg.norm(U,axis=1); print("max",m.max()*1000,"pas bougé",(m<1e-5).mean().round(2)); U[m<2e-5]=0
    U=(np.stack([np.bincount(inv,U[:,j]) for j in range(3)],1)/np.bincount(inv)[:,None])[inv]; np.savez("forme5.npz",U=U,tourne={f"{a}_{b}":t for (a,b),t in tourne.items()})
