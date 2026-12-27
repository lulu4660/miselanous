# le visage, repris sur ses photos superposées : oreilles droites, grands yeux, museau rond qui retombe, petit menton, gorge fournie
from forme6 import *
OE_K=1.13; OE_D=np.array([0,-.0009,-.0008])      # ses yeux : un peu plus grands que ceux de Wisti, autour du même centre
GU=g.forme("Wisti",g.noms_formes("Wisti").index("gueule")).astype(float)
def moyenne(v): return np.bincount(inv,v,nv)/np.bincount(inv,minlength=nv)
def dans(x,a,b,c,d): return lisse(x,a,b)*(1-lisse(x,c,d))
def base():
    r=gros(); r=lisse_s(r[:,None],10)[:,0]; d=Nu*r[:,None]; d=lisse_s(d,3); d[:,0]=np.where(x*(x+d[:,0])<0,-x*.6,d[:,0]); return U+d[inv]
def oreilles(V_,deg=10.5,avant=2.):
    Q=P+V_
    for c,w,s in(("L",woL,1),("R",woR,-1)):
        a=np.radians([avant,0,deg*s]); k=w>0; q=Ro.from_rotvec(a).apply(Q[k]-OR[c])+OR[c]; V_[k]+=(q-Q[k])*w[k][:,None]
    return V_
def yeux_(V_):
    for s in(1,-1):
        o=OEIL*[s,1,1]; r=P-o; l=np.linalg.norm(r,axis=1); w=(1-lisse(l,.0195,.034))*(P[:,2]>.33)*(P[:,0]*s>0); V_+=(r*(OE_K-1)+OE_D)*w[:,None]
    return V_
xp,yp,zp=P.T; axp=abs(xp); m_=np.linalg.norm(GU,axis=1); Np=N0
haut_l=(m_<.0015)&(zp>.33)      # la lèvre du haut et tout le museau
def museau(V_):
    D=np.zeros_like(P); f=lisse(zp,.352,.385)*haut_l
    # deux coussins ronds : ils avancent, et leur bord retombe de chaque côté du sillon
    b=np.exp(-.5*((axp-.0150)/.0085)**2-.5*((yp-.3505)/.0070)**2); D[:,2]+=.0030*b*f; D[:,0]+=np.sign(xp)*.0010*b*f*lisse(axp,.012,.022)
    bas=1-lisse(yp,.3455,.3600); D[:,1]-=.0030*dans(axp,.0035,.0110,.0210,.0330)*bas*f
    s_=np.exp(-.5*(xp/.0022)**2)*dans(yp,.340,.345,.3535,.3575); D[:,2]-=.0010*s_*f      # le sillon
    return V_+D
def menton(V_):
    # petit et rond, un peu en retrait ; la mâchoire et la gorge fournies viennent juste derrière, sans marche
    D=np.zeros_like(P); j=lisse(m_,.004,.016)*(zp>.33)
    m=np.exp(-.5*(xp/.016)**2)*lisse(zp,.345,.385)*lisse(.3405-yp,0,.0065)*(m_>.004); D[:,1]-=.0046*m; D[:,2]-=.0008*m
    cote=dans(axp,.006,.020,.030,.047)*dans(yp,.300,.326,.338,.3485)*lisse(zp,.300,.335)*(m_>.0004); D[:,2]+=.0105*cote*(1-lisse(zp,.378,.392))
    go=(1-lisse(axp,.030,.055))*dans(yp,.265,.300,.330,.342)*lisse(zp,.27,.31)*(1-lisse(zp,.360,.378)); D[:,2]+=.0055*go*lisse(Np[:,2]-.2*Np[:,1],-.1,.5)
    Du=np.stack([moyenne(D[:,k]) for k in range(3)],1); Du=lisse_s(Du,4); return V_+Du[inv]
def joues(V_):
    # sous les joues, le poil blanc file droit dans la collerette : pas de cou qu'on devine
    q=dans(yp,.262,.300,.338,.362)*dans(zp,.215,.255,.318,.345)*lisse(axp,.030,.055)*(1-lisse(wo,.02,.2)); D=np.zeros_like(P); D[:,0]=np.sign(xp)*.0085*q; D[:,2]+=.0040*q
    Du=np.stack([moyenne(D[:,k]) for k in range(3)],1); Du=lisse_s(Du,5); return V_+Du[inv]
if __name__=="__main__":
    V=base(); V=joues(V); V=menton(V); V=museau(V); V=yeux_(V); V=oreilles(V)
    V=np.stack([moyenne(V[:,k]) for k in range(3)],1)[inv]; print("max",(np.linalg.norm(V,axis=1).max()*1000).round(1)); np.savez("forme7.npz",U=V,tourne=f5["tourne"].item())
