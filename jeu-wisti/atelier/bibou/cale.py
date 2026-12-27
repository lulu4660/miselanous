from gl import *; from reperes import *; from scipy.optimize import least_squares; from scipy.spatial.transform import Rotation as Ro
g=Glb(); P=g.at("Wisti","POSITION").astype(float); I=g.tri("Wisti"); U2=g.at("Wisti","TEXCOORD_1"); tr=P[(abs(U2[:,0])<.1)&(P[:,1]>.33)]; print("truffe",tr.min(0).round(4),tr.max(0).round(4))
def devant(x,y,zmin=.2):      # point de la peau vu de face en x,y (mm)
    d=np.hypot(P[:,0]-x/1000,P[:,1]-y/1000); k=np.where((d<.0022)&(P[:,2]>zmin))[0]; return P[k[np.argmax(P[k,2])]] if len(k) else P[np.argmin(d+9*(P[:,2]<zmin))]
a=tr[np.argmax(tr[:,0]-.3*abs(tr[:,1]-.364))]
X=dict(oeil=np.array([.0249,.3951,.3735]),coin_i=devant(19.5,392,.33),coin_e=devant(41.5,400,.3),aile=a,nez_h=np.array([0,tr[:,1].max(),0]),nez_b=np.array([0,tr[:,1].min(),0]),bouche=devant(0,345,.33),menton=devant(0,336.5,.3),or_p=P[np.argmax(P[:,1]+0*(P[:,0]>0)-(P[:,0]<0))],or_i=devant(27,455,.25),or_e=devant(73,412,.2),crane=devant(0,454,.2))
for k in("nez_h","nez_b"): q=tr[abs(tr[:,1]-X[k][1])<.0012]; X[k][2]=q[:,2].max()
for k,v in X.items(): v=v.copy(); v[0]=abs(v[0]) if k not in("nez_h","nez_b","bouche","menton","crane") else 0; X[k]=v; print(k,(v*1000).round(1))
C0=np.array([0,.395,.345]); PAIRES=[k for k in X if X[k][0]>0]; SEULS=[k for k in X if X[k][0]==0]
def proj(p,c):      # c : rotation (3), centre (2, px/100), log échelle (px/m), log distance
    q=Ro.from_rotvec(c[:3]).apply(np.atleast_2d(p)-C0); s=np.exp(c[5]); d=np.exp(c[6]); e=s*d/(d-q[:,2]); return np.c_[500+c[3]*100+e*q[:,0],500+c[4]*100-e*q[:,1]]
def monde(D):      # déplacements -> repères : {nom:(R,L)} ou {nom:x}
    o={}; i=0
    for k in PAIRES: m=D[i:i+3]; a=D[i+3:i+6]; o[k]=((X[k]+m-a)*[-1,1,1]*1.0+0*a,X[k]+m+a); i+=6
    for k in SEULS: o[k]=X[k]+D[i:i+3]; i+=3
    return o
ND=6*len(PAIRES)+3*len(SEULS); V=list(O)
def ecarts(v,c,o):
    r=[]
    for k,q in O[v].items():
        l=zip(o[k],q) if isinstance(q,list) else [(o[k],q)]
        for p,z in l:
            if z is not None: r.append((proj(p,c)[0]-z)/POIDS[k])
    return np.concatenate(r)
def tout(z,libre=1.):
    D=z[:ND]/1000; o=monde(D); r=[]
    for j,v in enumerate(V):
        c=z[ND+7*j:ND+7*j+7]; r.append(ecarts(v,c,o)); d,s=DIST[v]; r.append([(c[6]-np.log(d))/s])
    i=0
    for k in PAIRES:
        sm=6. if k.startswith("or") else 3.; sa=4. if k=="or_p" else 2.5 if k.startswith("or") else .5; r.append(z[i:i+3]/sm/2); r.append(z[i+3:i+6]/sa); i+=6
    for k in SEULS: r.append(z[i:i+3]/[.4,3.,3.]/2); i+=3
    return np.concatenate(r)
if __name__=="__main__":
    o0=monde(np.zeros(ND)); cs=[]
    for v in V:
        best=None
        for y in(-25,0,25):
            for t in(-15,10,30):
                r=least_squares(lambda c:np.r_[ecarts(v,c,o0),(c[6]-np.log(DIST[v][0]))/.05],np.r_[Ro.from_euler("yx",[y,t],degrees=True).as_rotvec(),0,.5,np.log(5500),np.log(DIST[v][0])],loss="soft_l1"); best=r if best is None or r.cost<best.cost else best
        cs.append(best.x); print(v,"coût",round(best.cost,1))
    r=least_squares(tout,np.r_[np.zeros(ND),np.concatenate(cs)],loss="soft_l1",max_nfev=400); z=r.x; o=monde(z[:ND]/1000); print("coût",r.cost.round(1))
    for j,v in enumerate(V):
        c=z[ND+7*j:ND+7*j+7]; e=[]; print(v,"angles y,x,z",Ro.from_rotvec(c[:3]).as_euler("yxz",degrees=True).round(0),"px/m",np.exp(c[5]).round(0),"d",np.exp(c[6]).round(2),{k:[tuple((proj(p,c)[0]-q_).round(0).astype(int).tolist()) for p,q_ in(zip(o[k],q) if isinstance(q,list) else [(o[k],q)]) if q_ is not None] for k,q in O[v].items()})
    i=0
    for k in PAIRES: print(k,"bouge",z[i:i+3].round(1),"de travers",z[i+3:i+6].round(1)); i+=6
    for k in SEULS: print(k,"bouge",z[i:i+3].round(1)); i+=3
    np.savez("cale.npz",cam=np.stack([z[ND+7*j:ND+7*j+7] for j in range(len(V))]),vues=V,D=z[:ND]); 
