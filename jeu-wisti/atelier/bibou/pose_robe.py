# la robe de Bibou posée sur la peau : ce que disent les photos (tête), ce que l'on voit de son corps, complété là où rien ne le montre
import sys; from cale import *; from PIL import Image; from numba import njit,prange; from scipy import ndimage as nd
N=int(sys.argv[1]) if len(sys.argv)>1 else 2048
f=np.load("forme7.npz",allow_pickle=True); U=f["U"]; to=f["tourne"].item(); z_=np.load("cale.npz"); cam=dict(zip(z_["vues"],z_["cam"])); NO=g.os(); Wp,Jp=g.poids("Wisti"); w_={c:(Wp*(Jp==NO.index("oreille."+c))).sum(1) for c in"LR"}; B0=np.linalg.inv(g.binds()); OR={c:B0[NO.index("oreille."+c)][:3,3] for c in"LR"}
lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
Q=P+U; NQ=normales(Q,I); NP=normales(P,I); T4=g.at("Wisti","TANGENT").astype(float)[:,:3]; UV=g.at("Wisti","TEXCOORD_0").astype(float); G2=g.at("Wisti","TEXCOORD_1").astype(float)[:,0]; COL=g.at("Wisti","COLOR_0").astype(float); COL/=65535 if COL.max()>255 else 255
zb,t,b=raster(UV*N,np.ones(len(UV)),I,N,N); ok=t>=0; ti=I[t[ok]]; bb=b[ok].astype(np.float32); del zb,b
ip=lambda A:(A[ti]*bb.reshape(len(ti),3,*([1]*(A.ndim-1)))).sum(1).astype(np.float32)
p=ip(P); q=ip(Q); n=ip(NQ); n/=np.linalg.norm(n,axis=1)[:,None]+1e-9; tg=ip(T4); tg/=np.linalg.norm(tg,axis=1)[:,None]+1e-9; ore=ip(np.where(abs(G2-.7)<.1,1.,0.)); truf=ip(np.where(abs(G2)<.1,1.,0.)*(P[:,1]>.33)); cous=ip(np.where(abs(G2-.35)<.1,1.,0.)); bou=ip(np.where(G2<-.5,1.,0.)); nue=ip(COL[:,3]); wo=ip(w_["L"]+w_["R"]); pau=ip((Wp*np.isin(Jp,[NO.index(a+c) for a in("paupH.","paupB.") for c in"LR"])).sum(1)); print("texels",len(p),"nue",nue.max())
@njit(parallel=True,cache=True)
def fils(p,t,cell,lon,ns,seed):      # un hasard par poil : bruit étiré dans le sens du poil
    r=np.empty(len(p),np.float32)
    for i in prange(len(p)):
        s=0.
        for k in range(ns):
            a=(k/(ns-1)-.5)*lon; x=(p[i,0]+t[i,0]*a)/cell+1000.; y=(p[i,1]+t[i,1]*a)/cell+1000.; z=(p[i,2]+t[i,2]*a)/cell+1000.; X=int(x); Y=int(y); Z=int(z); u=x-X; v=y-Y; w=z-Z; u=u*u*(3-2*u); v=v*v*(3-2*v); w=w*w*(3-2*w); c=0.
            for d in range(8):
                xi=X+(d&1); yi=Y+((d>>1)&1); zi=Z+(d>>2); h=np.uint32(xi*73856093)^np.uint32(yi*19349663)^np.uint32(zi*83492791)^np.uint32(seed*7919); h=np.uint32((h^(h>>np.uint32(13)))*np.uint32(1274126177)); h=h^(h>>np.uint32(16)); c+=(float(h&np.uint32(65535))/65535.)*((u if d&1 else 1-u)*(v if (d>>1)&1 else 1-v)*(w if d>>2 else 1-w))
            s+=c
        r[i]=s/ns
    return r
def egal(h):      # répartition égale entre 0 et 1
    s=np.sort(h[::37]); return np.searchsorted(s,h).astype(np.float32)/len(s)
fin=egal(fils(p,tg,.00042,.010,14,1)); moy=egal(fils(p,tg,.0012,.018,14,2)); gros=egal(fils(p,tg,.0040,.030,10,3)); print("fils")
# ---- le corps, d'après les photos où on le voit entier ----
def trace_(pts,y): a=np.array(sorted(pts)); return np.interp(y,a[:,0],a[:,1])
DR=[(.140,-.12),(.166,-.12),(.174,-.095),(.184,-.080),(.198,-.064),(.209,-.050),(.217,-.032),(.2245,-.021),(.236,-.029),(.251,-.039),(.278,-.058),(.297,-.074),(.312,-.088),(.322,-.12)]
GA=[(.125,.12),(.134,.12),(.137,.074),(.142,.060),(.152,.049),(.166,.047),(.180,.053),(.200,.061),(.225,.064),(.250,.058),(.268,.051),(.282,.052),(.297,.064),(.308,.078),(.320,.12)]
ZL=[(.14,-.5),(.200,.10),(.215,.165),(.24,.178),(.27,.192),(.30,.206),(.32,.222),(.34,.246),(.355,.266),(.366,.284),(.372,.300)]      # derrière cette ligne, vu de côté, c'est noir
def plis(a,b,m=.0030): return np.clip((a-b)/m*.5+.5,0,1)      # distance signée -> bord
jamb=ip((Wp*np.isin(Jp,[NO.index(a+c) for a in('cuisse','jambe','quadriceps','genou','fesse') for c in('.L','.R')])).sum(1)); jamb=nd.uniform_filter1d(jamb,1)
# assis, sa peau se plie : la bande de la cuisse et l'entre-pattes se dessinent là, pour que rien ne soit coupé par un pli
import json; d_=json.load(open("../poses/assis.json")); IB=g.binds(); M_=np.stack([(np.r_[np.array(d_[o.replace(":","_")]).reshape(3,4),[[0,0,0,1]]]@IB[k])[:3] for k,o in enumerate(NO)]); Mv=np.einsum("ij,ijkl->ikl",Wp/Wp.sum(1)[:,None],M_[Jp]); As=ip(np.einsum("nij,nj->ni",Mv[:,:,:3],Q)+Mv[:,:,3]); Ma=ip(Mv[:,:,:3])
PLI=np.array([[.066,.104,.112],[.080,.110,.103],[.091,.128,.091],[.102,.139,.078],[.112,.151,.062],[.122,.160,.048],[.131,.166,.030],[.137,.170,.012]]); LARG=np.array([.0185,.0185,.0180,.0170,.0155,.0130,.0090,.0020])
def au_pli(s):      # distance au bord de la bande, le long du pli
    r=np.full(len(s),-1.,np.float32)
    for k in range(len(PLI)-1): a,d=PLI[k],PLI[k+1]-PLI[k]; t=np.clip(((s-a)@d)/(d@d),0,1); r=np.maximum(r,LARG[k]+(LARG[k+1]-LARG[k])*t-np.linalg.norm(s-a-t[:,None]*d,axis=1))
    return r
def corps_blanc(p,s):
    x,y,z=p.T; m=.004; sx,sy,sz=s.T; ax=abs(sx)
    # poitrail et cou
    w=np.minimum(np.minimum(x-trace_(DR,y),trace_(GA,y)-x),(z-trace_(ZL,y))*.9)
    w=np.where(z>.12,w,-1.)
    # pattes avant : blanches sous le coude, avec leur tache noire au-dessus du poignet, en dedans
    av=(z>.12)&(z<.30)&(y<.205); jr=np.where(x<0,.167-y,.134-y); w=np.where(av,np.maximum(w,jr),w)
    def tache(cx,cy,cz,rx,ry,rz): return (1-np.sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2+((z-cz)/rz)**2))*min(rx,ry)
    w=np.minimum(w,-tache(-.0165,.062,.206,.011,.023,.017)); w=np.minimum(w,-tache(.0170,.066,.208,.0190,.032,.022))
    # ventre : blanc jusqu'au bas-ventre, une tache noire devant les cuisses, blanc entre elles
    ven=np.minimum(np.minimum(.023+.035*lisse(z,.03,.14)-abs(x),.205+.02*lisse(z,.05,.14)-y),np.minimum(z+.060,.205-z)); w=np.maximum(w,np.where(z<.20,ven,-1))
    aine=np.minimum(np.minimum(.030-abs(x),.215-y),np.minimum(-.050-z,z+.150)); w=np.maximum(w,aine)
    # le dehors et l'avant de la cuisse et du genou restent noirs
    w=np.where((z<.03)&(y>.10),np.minimum(w,np.where((jamb>.25)&(n[:,0]*np.sign(x)>-.35)&(abs(x)>.018),-1.,w)),w)
    # bande blanche sur l'avant de la cuisse gauche
    w=np.maximum(w,np.where((x>.012)&(z<.0)&(z>-.12),np.minimum(au_pli(s),-.030-z),-1))
    # pattes arrière : jambe blanche devant, jarret et dehors du pied noirs, doigts blancs
    ar=(z<-.06)&(y<.150); cote=lisse(abs(x),.030,.058); jb=np.minimum(np.minimum(np.where(x>0,.122,.115)-.016*cote-y,z-(-.158-.30*(y-.10)+.020*cote)),y-.030); w=np.where(ar,np.maximum(w,jb),w); w=np.where((z<-.06)&(z>-.36)&(y<.055),np.maximum(w,np.minimum(z+.176,.044-y+.6*np.maximum(z+.182,0))),w)
    # assis, vu de devant : une bande noire entre les pattes, et sous la cuisse un coin de jambe blanc
    band=np.where((x>.012)&(z<.0)&(z>-.12),np.minimum(au_pli(s),-.030-z),-1)
    ici=(z<.05)&(y>.075)&(z>-.21)&(y<.232); w=np.where(ici&(ax<.062),np.minimum(w,sy-.100),w)
    coin=np.minimum(np.minimum(np.minimum(.067-sy,sy-.012),sz-(.016+.85*(.067-sy))),np.minimum(np.minimum(z+.150-.012*lisse(abs(x),.03,.058),.150-y),.103-ax)); w=np.where(ici&(z<-.06),np.maximum(coin,band),np.where(ici&(z<-.02)&(ax>.040),np.minimum(w,np.maximum(coin,band)),w))
    w=np.where((z<-.21)|((y>.232)&(z<-.10)),-1,w)
    # la tête : noire au-dessus de la joue, blanche dessous ; le bouc sous sa lèvre
    yl=np.where(x<0,.357,.367)-.15*np.maximum(.300-z,0); w=np.where(z>.235,np.minimum(w,yl-y),w)
    # le bouc : toute la lèvre du bas et le menton, jusqu'à cette ligne relevée sur ses photos ; en haut, c'est la lèvre blanche qui le coupe
    # (il descend plus loin sur sa joue droite que sur la gauche) ; le dessous de la lèvre blanche est noir aussi
    yq=y+DQ[:,1]; 
    # ses poils rayonnent sous le menton : des pointes fines, jamais des miettes
    x0,y0=p0_[:,0],p0_[:,1]+DQ[:,1]; bas=np.interp(x0,XB,YB); an=np.arctan2(x0,.356-y0); pointe=np.zeros(len(x),np.float32)
    for pas,lon,g_ in((.030,.0034,1),(.021,.0028,2),(.044,.0040,3)): c_=an/pas+.37*g_; i_=np.floor(c_); u_=abs(c_-i_-.5)*2; h_=np.sin(i_*127.1+g_*311.7)*43758.5453; h_-=np.floor(h_); pointe=np.maximum(pointe,lon*(.25+.75*h_)*(1-u_**1.5))
    bouc=np.minimum(np.minimum(y0-bas+pointe-.0010,z-.316),np.where(mach>.98,1.,np.where(x<-.026,.3464,.3440)-yq)); w=np.where((mach>.2)&(z>.310),np.minimum(w,-bouc),w)
    levre=np.interp(abs(x),[0,.004,.0075,.011,.0145,.018,.024,.030,.034],[.3459,.3459,.3451,.3444,.3442,.3438,.3428,.3438,.3450]); ici_=p0_[:,1]; dessous=np.minimum(np.maximum(levre+.0007-.0010*moy-ici_,np.minimum(-.55-n[:,1],.3464-ici_)),np.minimum(.026-x,x+.034)); w=np.where((mach<=.2)&(z>.350)&(y<.350),np.minimum(w,-dessous),w); return np.where((bou>.01)&(z>.335)&(x<.027),-.004,w)
DQ=q-p; p0_=p; XB=[-.041,-.037,-.034,-.028,-.020,-.010,0,.008,.016,.022,.027,.030]; YB=[.3500,.3400,.3325,.3232,.3168,.3120,.3098,.3110,.3160,.3230,.3335,.3480]
LP=np.where(p[:,1]<.17,.006,np.where(p[:,2]>.15,.016,.011)).astype(np.float32)
GU=g.forme("Wisti",g.noms_formes("Wisti").index("gueule")).astype(float); mach=ip(np.clip(np.linalg.norm(GU,axis=1)/.006,0,1)*(P[:,2]>.3))
LP=np.where((mach>.15)|((p[:,1]<.345)&(p[:,2]>.325)),.0042,LP)      # sous le menton, le poil est court
racine=p-tg*(LP*(.70*moy+.30*fin)*(.45+1.1*gros))[:,None]; D=corps_blanc(racine,As+np.einsum('nij,nj->ni',Ma,racine-p))*1000; bl=np.clip(D/.9*.5+.5,0,1).astype(np.float32)
# pas d'éclats perdus loin de leur tache
IM=np.zeros((N,N),np.float32); IM[ok]=bl; TE=np.zeros((N,N),np.float32); TE[ok]=(p[:,2]>.335)&(p[:,1]<.365); bord=nd.binary_dilation(~ok,iterations=3)
for blanc in(True,False):
    m=ok&((IM>.5)==blanc); lab,k=nd.label(m,np.ones((3,3))); aire=np.bincount(lab.ravel()); gros_=aire>(N/4096)**2*2600; gros_[0]=False; g_=gros_[lab]; loin=nd.distance_transform_edt(~g_); pr=nd.minimum(loin,lab,np.arange(k+1)); tb=nd.maximum(bord,lab,np.arange(k+1)); jette=(~gros_)&(pr>N/4096*np.where(nd.maximum(TE,lab,np.arange(k+1))>.5,7,1.5))&(tb<.5); jette[0]=False; IM[jette[lab]]=0. if blanc else 1.; print("éclats",int(jette.sum()),"sur",k)
bl=IM[ok]
if len(sys.argv)>2:
    T=np.zeros((N,N,3),np.uint8); T[ok]=(bl[:,None]*np.array([205,206,200])+(1-bl[:,None])*22).astype(np.uint8); i_=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True); Image.fromarray(T[i_[0],i_[1]]).save(sys.argv[2]); sys.exit()
# ---- la tête, d'après ses photos ----
def posee(v):
    R_=Q.copy()
    for c in"LR":
        if f"{v}_{c}" in to: a=to[f"{v}_{c}"]; k=w_[c]>0; h=Ro.from_rotvec(a).apply(Q[k]-OR[c])+OR[c]; R_[k]=Q[k]+(h-Q[k])*w_[c][k][:,None]
    return R_
tete=(p[:,2]>.225)&(p[:,1]>.27); it=np.where(tete)[0]; RC=np.zeros((len(it),3),np.float32); PW=np.zeros(len(it),np.float32); AL=np.zeros(len(it),np.float32); RE=np.zeros(len(it),np.float32)
import pathlib; NET=dict(face=1.,haut=.55,pain=.30,assis=.20,jour=.10,loin=.05); VUES={}
O=np.array([.0249,.3951,.3735])
for v in NET:
    d=np.load(f"../R_{v}.npz"); W=int(d["W"]); R_=d["R"].astype(np.float32).clip(0,3); c=cam[v]; V_=posee(v); nv=normales(V_,I); qv=Ro.from_rotvec(c[:3]).apply(V_-C0); xy=proj(V_,c); Zc=np.exp(c[6])-qv[:,2]; zb,t2,_=raster(xy,Zc,I[(P[I[:,0],2]>.1)],1000,1000)
    tt,b2=ti[it],bb[it]; e=lambda A:(A[tt]*b2.reshape(len(tt),3,*([1]*(A.ndim-1)))).sum(1)
    xt=e(xy); zt=e(Zc); nt=e(nv)@Ro.from_rotvec(c[:3]).as_matrix().T; vue=-np.c_[(xt-500-c[3:5]*100)*[1,-1]/np.exp(c[5]+c[6]),-np.ones(len(xt))]; vue=np.c_[-vue[:,0],-vue[:,1],np.ones(len(xt))]; vue=np.c_[-(xt[:,0]-500-c[3]*100)/np.exp(c[5]+c[6]),(xt[:,1]-500-c[4]*100)/np.exp(c[5]+c[6]),np.ones(len(xt))]; vue/=np.linalg.norm(vue,axis=1)[:,None]; cs=(nt/np.linalg.norm(nt,axis=1)[:,None]*vue).sum(1)
    xi=np.clip(xt.astype(int),0,999); dz=zt-nd.maximum_filter(np.where(zb>1e8,0,zb),3)[xi[:,1],xi[:,0]]; vu=lisse(-dz,-.0045,-.0015)*(xt[:,0]>3)*(xt[:,0]<996)*(xt[:,1]>3)*(xt[:,1]<996)
    mk=np.load(f"../masque_{v}.npz")["tete"]
    if v=="loin": gy,gx=np.mgrid[:1000,:1000]; mk=(gx>150)&(gx<860)&(gy>430)&(gy<985)
    ms=nd.gaussian_filter(nd.binary_erosion(mk,iterations=6).astype(np.float32),3)[xi[:,1],xi[:,0]]; k=W/1000; co=[nd.map_coordinates(R_[...,j],[xt[:,1]*k-.5,xt[:,0]*k-.5],order=1,mode="nearest") for j in range(3)]; S=np.stack(co,1)
    if v=="loin": continue
    jl=np.interp(p[it,2],[.27,.30,.33,.36,.385,.41],[.352,.349,.3465,.3450,.3440,.3436]); vu=vu*lisse(p[it,1]-jl,-.001,.005)*(1-lisse(mach[it],.05,.2))*(1-.92*(v=="haut")*lisse(wo[it],.1,.5))
    if v=="jour": vu=vu*(q[it,0]<.02)*.6
    w=NET[v]*lisse(cs,.16,.62)**2*vu*ms; VUES[v]=(S,w,cs); print(v,"vus",(w>.01).mean().round(2),flush=True)
np.savez(f"tete_{N}.npz",it=it); L_=np.array([.25,.6,.15],np.float32)
# les grandes masses viennent de toutes les photos, le détail des poils d'une seule : la plus nette ici
NET=[v for v in NET if v in VUES]; Wt=np.stack([VUES[v][1] for v in NET],1); Wd=Wt**4/( (Wt**4).sum(1)[:,None]+1e-12); S=sum(VUES[v][0]*Wd[:,j:j+1] for j,v in enumerate(NET)); conf=lisse(Wt.max(1),.006,.05)
lum=S@L_; al=lisse(lum,.10,.62)
np.savez(f"pose_{N}.npz",ok=ok,p=p,q=q,n=n,tg=tg,bl=bl,D=D.astype(np.float32),ore=ore,truf=truf,cous=cous,bou=bou,nue=nue,wo=wo,pau=pau,mach=mach,fin=fin,moy=moy,gros=gros,it=it,S=S,al=al,conf=conf)
