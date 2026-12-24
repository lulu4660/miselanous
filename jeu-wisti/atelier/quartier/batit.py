# Bâtit le quartier d'après plan.py : maisons, murets, arbres, fontaine, étang, petites choses, touffes de feuilles, herbe et fleurs.
# python3 batit.py   écrit out/quartier/{dur,sol}.npz, feuillage.npz, plantes.npz ; la lumière vient ensuite (cuit.py, dans Blender).
import math,json,numpy as np,cv2; from formes import *; from plan import *; from scipy.spatial import Delaunay
PROPS,ARBRES,BUISSONS,PPM,HAUT,LARGE=P,A,B,R,H,L; T=Tas(); rng=np.random.default_rng(7); CARTES=[]; PLANTES=[]      # cartes : x,y,z, nx,ny,nz, taille, case, tour, espèce, creux ; plantes : x,y,z, tour, taille, case, penche, haut
PIERRE=("#FFFFFF","#F4EDE6","#EFE6DC"); BOIS=("#A9794F","#8F6442","#C0915F"); UP=np.array((0,1.,0))
ESPECE={"chene":0,"vert":1,"or":2,"pomme":3,"rose":4,"haie":5,"glycine":6,"rosier":7}
def touffe(c,R,n,taille,case,esp,creux=.0,bas=-.75):      # des cartes de feuilles sur une boule écrasée
    R=np.array(R,float); d=rng.normal(size=(n*3,3)); d/=np.linalg.norm(d,axis=1,keepdims=True); d=d[d[:,1]>bas][:n]; q=rng.uniform(.80,1.02,(len(d),1))
    for v,k in zip(d,q[:,0]): N=v/R; N/=np.linalg.norm(N); CARTES.append((*(np.array(c)+v*R*k),*N,taille*rng.uniform(.8,1.2),case if case>=0 else rng.integers(0,2),rng.uniform(-.6,.6),esp,min(1.,.35+.65*(v[1]*.5+.5)**.8)*(1-creux)))
def plante(x,y,z,taille,case,penche=0.): PLANTES.append((x,y,z,rng.uniform(0,2*math.pi),taille,case,penche,0))
# ------------------------------------------------------------------ maisons
def maison(m):
    x,z,l,p,c,hm,ht,mur,volet,genre=m; W_={"n":(0,0,-1.),"s":(0,0,1.),"o":(-1.,0,0)}[c]; W_=np.array(W_); U_=np.cross(UP,W_); B0=np.array((x,0,z)); R=np.stack([U_,UP,W_],1); tr=R.T
    L=lambda u,v,w=0.:B0+U_*u+UP*v+W_*w; r=np.random.default_rng(int(abs(x*100)+abs(z*10)))
    def bo(mat,u,v,w,du,dv,dw,t,b=.012,sauf=(),Q=np.eye(3)): T.boite(mat,L(u,v,w),(du,dv,dw),R@Q,t,b,sauf=sauf)
    def pan(mat,P,A,Bv,trous,N,t):      # panneau percé : A, Bv vecteurs entiers, trous en mètres
        la,lb=np.linalg.norm(A),np.linalg.norm(Bv); us=sorted({0,la,*[q[i] for q in trous for i in(0,1)]}); vs=sorted({0,lb,*[q[i] for q in trous for i in(2,3)]}); a,b=A/la,Bv/lb; Q=[]
        for i in range(len(us)-1):
            for j in range(len(vs)-1):
                cu,cv=(us[i]+us[i+1])/2,(vs[j]+vs[j+1])/2
                if not any(q[0]<cu<q[1] and q[2]<cv<q[3] for q in trous): Q.append([P+a*us[i]+b*vs[j],P+a*us[i+1]+b*vs[j],P+a*us[i+1]+b*vs[j+1],P+a*us[i]+b*vs[j+1]])
        T.quads(mat,Q,N,t=t,axes=(a,-b))
    et=hm>4; wf=.78; hf=1.05; porte=float(r.choice((-.26,.0,.24)))*l*.8 if genre!="chez_wisti" else -.0; F=[]      # fenêtres : u, v bas
    libre_=[u for u in np.linspace(-l/2+.95,l/2-.95,3) if abs(u-porte)>1.05]; F=[(u,1.0) for u in libre_]+([(u,2.95) for u in np.linspace(-l/2+.95,l/2-.95,3)] if et else [])
    trous=[(porte+l/2-.48,porte+l/2+.48,0,2.08)]+[(u+l/2-wf/2,u+l/2+wf/2,v,v+hf) for u,v in F]; pan("crepi",L(-l/2,0),U_*l,UP*hm,trous,W_,mur)
    for u0,u1,v0,v1 in trous:      # l'épaisseur du mur
        a,b=u0-l/2,u1-l/2; e=-.17; T.quads("crepi",[[L(a,v0),L(a,v1),L(a,v1,e),L(a,v0,e)]],U_,t=mur,axes=(W_,-UP)); T.quads("crepi",[[L(b,v0),L(b,v1),L(b,v1,e),L(b,v0,e)]],-U_,t=mur,axes=(W_,-UP)); T.quads("crepi",[[L(a,v1),L(b,v1),L(b,v1,e),L(a,v1,e)]],-UP,t=mur,axes=(U_,W_))
        if v0>0: T.quads("uni",[[L(a,v0),L(b,v0),L(b,v0,e),L(a,v0,e)]],UP,t="#EFE3D2",axes=(U_,W_))
    clair="#FBF1DF"
    for u,v in F:
        a,b,c_=u-wf/2,u+wf/2,v+hf; T.quads("vitre",[[L(a,v,-.15),L(b,v,-.15),L(b,c_,-.15),L(a,c_,-.15)]],W_,U=np.array([[(0,1),(1,1),(1,0),(0,0)]],float),t="#FFFFFF")
        for q in((a+.03,v+hf/2,.03,hf/2),(b-.03,v+hf/2,.03,hf/2),(u,v+hf/2,.028,hf/2),(u,v+.03,wf/2,.03),(u,c_-.03,wf/2,.03),(u,v+hf*.62,wf/2,.016)): bo("uni",q[0],q[1],-.125,q[2],q[3],.022,clair,.006,("dos",))
        bo("uni",u,v-.04,.05,wf/2+.10,.045,.10,"#F1E2CC",.014); bo("uni",u,c_+.06,.012,wf/2+.10,.06,.03,"#F1E2CC",.012)
        for sg in(-1,1): bo("bois",u+sg*(wf/2+.235),v+hf/2,.045,.215,hf/2+.02,.018,volet,.007,Q=tour(-sg*7.)); [bo("bois",u+sg*(wf/2+.235),v+hf*k,.075,.18,.028,.012,volet,.005,Q=tour(-sg*7.)) for k in(.2,.8)]
        if r.random()<.62:      # jardinière
            bo("bois",u,v+.05,.17,wf/2+.02,.085,.075,"#B07A4C",.01); [plante(*L(u+k,v+.12,.17),.36,15) for k in np.linspace(-wf/2+.08,wf/2-.08,5)]
    bo("bois",porte,1.03,-.13,.455,1.03,.025,volet,.008); [bo("bois",porte+k,1.03,-.10,.05,.96,.012,volet,.005) for k in(-.36,.36)]; [bo("bois",porte,q,-.10,.40,.05,.012,volet,.005) for q in(.14,1.02,1.92)]; T.boule("uni",L(porte+.34,1.0,-.065),.035,"#D8A748",8,5)
    for q in((porte-.55,1.08,.075,1.08),(porte+.55,1.08,.075,1.08),(porte,2.15,.63,.075)): bo("pierre",q[0],q[1],.02,q[2],q[3],.045,"#FFFFFF",.014)
    bo("dalles",porte,.055,.22,.66,.055,.24,"#FFFFFF",.02); bo("pierre",(-l/2+porte-.63)/2,.22,.0,(porte-.63+l/2)/2+.03,.22,.05,"#FFFFFF",.02); bo("pierre",(l/2+porte+.63)/2,.22,.0,(l/2-porte-.63)/2+.03,.22,.05,"#FFFFFF",.02)
    if genre=="chez_wisti":      # sa chatière, et la glycine autour de la porte
        bo("uni",porte,.24,-.095,.15,.17,.012,"#FBF1DF",.006); bo("uni",porte,.22,-.082,.10,.12,.008,"#8A6A4C",.005)
        for u in np.linspace(-2.2,2.2,30): q=2.45+.28*math.sin(u*2.1)+rng.normal(0,.05); touffe(L(u,q,.12),(.26,.24,.17),7,.36,1,ESPECE["glycine"]); touffe(L(u,q-.26,.17),(.16,.24,.10),4,.27,2,ESPECE["glycine"])
        for sg in(-1,1): T.tube("ecorce",[L(sg*(2.15+.06*math.sin(k*1.7)),k*.42,.09) for k in range(7)],[.05-.004*k for k in range(7)],7); [touffe(L(sg*2.15,v,.12),(.16,.24,.12),5,.30,1,ESPECE["glycine"]) for v in(1.2,1.6,2.0)]
    # pignons et côtés
    hr=hm+ht; mi=-p/2
    for sg in(-1,1):
        N=U_*sg; k=l/2*sg; pan("crepi",L(k,0,0),-W_*p,UP*hm,[],N,mur); T.tri("crepi",[[L(k,hm,0),L(k,hm,-p),L(k,hr,mi)]],[[(0,-hm),(p,-hm),(p/2,-hr)]],np.broadcast_to(N,(1,3,3)),mur); T.boite("pierre",L(k,.22,-p/2),(.05,.22,p/2+.03),R,"#FFFFFF",.02)
        if r.random()<.7: T.quads("vitre",[[L(k+sg*.012,hm*.45,mi-.3),L(k+sg*.012,hm*.45,mi+.3),L(k+sg*.012,hm*.45+.8,mi+.3),L(k+sg*.012,hm*.45+.8,mi-.3)]],N,U=np.array([[(0,1),(1,1),(1,0),(0,0)]],float)); [T.boite("uni",L(k+sg*.02,hm*.45+.4,mi+q),(.03,.46,.04),R,clair,.01) for q in(-.32,0,.32)]; [T.boite("uni",L(k+sg*.02,hm*.45+q,mi),(.035,.04,.36),R,clair,.01) for q in(-.03,.83)]
    pan("crepi",L(-l/2,0,-p),U_*l,UP*hm,[],-W_,mur)
    # toit : deux pans épais, chevrons, faîtage, cheminée
    pente=ht/(p/2); av=.38; dl=l/2+.24; ec=.085
    for sg in(1,-1):
        w0,w1=(av,mi) if sg>0 else (-p-av,mi); v0,v1=hm-av*pente,hr; A,B_,C_,D_=L(-dl,v0+ec,w0),L(dl,v0+ec,w0),L(dl,v1+ec,w1),L(-dl,v1+ec,w1); n=np.cross(B_-A,D_-A); n/=np.linalg.norm(n); n*=np.sign(n[1]); lg=np.linalg.norm(D_-A); k=5
        for i in range(k): f0,f1=i/k,(i+1)/k; T.quads("tuiles",[[A+(B_-A)*f0,A+(B_-A)*f1,D_+(C_-D_)*f1,D_+(C_-D_)*f0]],n,U=np.array([[(f0*2*dl,lg),(f1*2*dl,lg),(f1*2*dl,0),(f0*2*dl,0)]]),t="#FFFFFF")
        dn=UP*ec; T.quads("bois",[[A-dn,B_-dn,C_-dn,D_-dn]],-n,t="#B98A60",axes=(U_,W_)); T.quads("tuiles",[[A,B_,B_-dn,A-dn]],W_*sg,U=np.array([[(0,.9*2/9),(2*dl,.9*2/9),(2*dl,1.3*2/9),(0,1.3*2/9)]]),t="#E9B79A"); [T.quads("bois",[[q0,q1,q1-dn*1.5,q0-dn*1.5]],U_*s2,t="#A9794F",axes=(W_,-UP)) for q0,q1,s2 in((A,D_,-1),(B_,C_,1))]
        if sg>0: [T.boite("bois",L(u,hm-av*pente*.55-.035,av*.52),(.045,.05,av*.62),R@penche(math.degrees(math.atan(pente))),"#9B6E48",.008) for u in np.arange(-l/2+.2,l/2,.52)]
    T.tube("tuiles",[L(-dl,hr+ec,mi),L(0,hr+ec+.01,mi),L(dl,hr+ec,mi)],.10,8,"#F0A98A"); cu=float(r.choice((-.3,.28)))*l; T.boite("crepi",L(cu,hr+.12,mi-.5),(.26,.62,.22),R,mur,.02); T.boite("pierre",L(cu,hr+.76,mi-.5),(.31,.05,.27),R,"#FFFFFF",.015); T.tourne("uni",[(.11,0),(.09,.26),(.12,.28)],L(cu,hr+.80,mi-.5),12,"#C9704E")
    if genre in("cafe","boutique"):      # le store rayé
        a,b=-l/2+.35,l/2-.35; n=int((b-a)/.27); cl=(volet,"#FFF5E2"); v0,v1,w1=2.62,2.18,1.15
        for i in range(n):
            u0,u1=a+(b-a)*i/n,a+(b-a)*(i+1)/n; Q=[[L(u0,v0,.03),L(u1,v0,.03),L(u1,v1,w1),L(u0,v1,w1)]]; nn=np.cross(U_,W_*w1+UP*(v1-v0)); nn/=np.linalg.norm(nn); nn*=np.sign(nn[1])
            for sg in(1,-1): T.quads("uni",np.array(Q)+nn*sg*.003,nn*sg,t=cl[i%2],axes=(U_,W_))
            um=(u0+u1)/2; bas=[(u0,v1),(u1,v1),(u1,v1-.13),(um,v1-.20),(u0,v1-.13)]
            for sg in(1,-1): w=w1+sg*.003; T.quads("uni",[[L(*bas[0],w),L(*bas[1],w),L(*bas[2],w),L(*bas[4],w)]],W_*sg,t=cl[i%2],axes=(U_,-UP)); T.tri("uni",[[L(*bas[4],w),L(*bas[2],w),L(*bas[3],w)]],[[(0,0),(.2,0),(.1,.1)]],np.broadcast_to(W_*sg,(1,3,3)),cl[i%2])
        [T.tube("uni",[L(u,2.05,.04),L(u,v1,w1-.02)],.014,6,"#6B5A55") for u in(a+.05,b-.05)]
    # au pied des murs, des fleurs
    for u in np.arange(-l/2+.2,l/2,.17):
        if abs(u-porte)>.85: k=int(rng.choice((9,9,5,5,3,1,2,4))) if hm<4 or rng.random()<.8 else 1; plante(*L(u+rng.normal(0,.04),0,rng.uniform(.14,.34)),{9:1.35,5:.62,3:.42,4:.5,1:.4,2:.42}[k]*rng.uniform(.8,1.15),k,.03)
for m in M: maison(m)
# ------------------------------------------------------------------ murets, haies, barrière
for P,e,hh in MURETS:
    for (xa,za),(xb,zb) in zip(P,P[1:]):
        d=np.array((xb-xa,zb-za)); lg=np.hypot(*d); a=math.degrees(math.atan2(-d[1],d[0])); n=max(1,round(lg/2.1)); R=tour(a)
        for i in range(n): f=(i+.5)/n; T.boite("pierre",(xa+d[0]*f,hh/2-.05,za+d[1]*f),(lg/n/2+.004,hh/2-.02,e/2),R,"#FFFFFF",.015,sauf=("bas",))
        k=round(lg/.42)
        for i in range(k): f=(i+.5)/k; T.boite("uni",(xa+d[0]*f,hh+rng.normal(-.005,.008),za+d[1]*f),(lg/k/2-.006,.055,e/2+.055),R@penche(rng.normal(0,1.2),"z")@tour(rng.normal(0,1.5)),("#E9D6B8","#DCC5A8","#F0E0C6","#D2BBA6")[rng.integers(4)],.02)
        for f in np.arange(.1,lg,.16):
            for sg in(-1,1):
                if rng.random()<.8: u=np.array((d[1],-d[0]))/lg*sg*(e/2+rng.uniform(.04,.16)); plante(xa+d[0]*f/lg+u[0],0,za+d[1]*f/lg+u[1],rng.uniform(.22,.42),int(rng.choice((0,1,2,3,4,6),p=(.3,.25,.2,.1,.08,.07))))
        if hh>1:
            for f in np.arange(1.,lg,2.6): touffe((xa+d[0]*f/lg,hh*rng.uniform(.55,.85),za+d[1]*f/lg+e/2+.03),(.55,.40,.10),16,.34,int(rng.integers(1,3)),ESPECE["rosier"])
for P,e,hh in HAIES:
    for (xa,za),(xb,zb) in zip(P,P[1:]):
        d=np.array((xb-xa,zb-za)); lg=np.hypot(*d); u=d/lg; n=np.array((-u[1],u[0]))
        for i in range(int(lg*(64 if hh>1 else 42))):
            s=rng.uniform(-.1,lg+.1); a=rng.uniform(0,1); 
            if a<.62: sg=rng.choice((-1,1)); y=hh*rng.uniform(.10,.95); o=sg*e/2*rng.uniform(.86,1.02); N=(n[0]*sg,.30,n[1]*sg)
            else: o=rng.uniform(-.5,.5)*e; y=hh*rng.uniform(.92,1.03); N=(n[0]*o/e*1.2,1.,n[1]*o/e*1.2)
            N=np.array(N)/np.linalg.norm(N); CARTES.append((xa+u[0]*s+n[0]*o,y,za+u[1]*s+n[1]*o,*N,.42*rng.uniform(.8,1.25),1,rng.uniform(-.6,.6),ESPECE["haie"],.30+.70*(y/hh)**.8))
        T.boite("uni",((xa+xb)/2,hh*.45,(za+zb)/2),(lg/2,hh*.40,e*.30),tour(math.degrees(math.atan2(-d[1],d[0]))),"#2F5B3A",0,sauf=("bas",))
for x,z,r,hh in BUISSONS: touffe((x,hh*.42,z),(r,hh*.56,r),int(60+90*r),.36,int(rng.integers(0,3)) if r<.5 else 1,ESPECE[("vert","rosier","or","haie")[rng.integers(4)]],bas=-.5); T.boule("uni",(x,hh*.40,z),r*.72,"#2F5B3A",10,6,hh/r*.6)
POTEAUX=set()
for P in BARRIERE:
    (xa,za),(xb,zb)=P; d=np.array((xb-xa,zb-za)); lg=np.hypot(*d); a=math.degrees(math.atan2(-d[1],d[0])); R=tour(a); [T.boite("bois",((xa+xb)/2,y,(za+zb)/2),(lg/2,.035,.016),R@penche(90,"z")@penche(-90,"z"),"#F4EADA",.006) for y in(.24,.56)]
    for f in np.arange(.07,lg,.165): T.boite("bois",(xa+d[0]*f/lg,.36,za+d[1]*f/lg),(.052,.36+rng.normal(0,.012),.011),R@penche(rng.normal(0,1.3),"z"),"#F8F0E2",.006)
    for f in np.arange(0,lg+.1,1.86):
        q=(round(xa+d[0]*f/lg,1),round(za+d[1]*f/lg,1))
        if q in POTEAUX: continue
        POTEAUX.add(q); T.boite("bois",(xa+d[0]*f/lg,.42,za+d[1]*f/lg),(.042,.42,.042),R,"#EFE3D0",.01)
# ------------------------------------------------------------------ arbres
for x,z,t,hb,R_,esp in ARBRES:
    g=np.random.default_rng(int(abs(x*31+z*17))); n=9; H_=hb+R_*.75; lean=g.normal(0,.10,2); axe=np.array([(x+lean[0]*(k/n)**1.5*3,H_*k/n-.03,z+lean[1]*(k/n)**1.5*3) for k in range(n+1)]); rr=np.array([t*(1+.95*math.exp(-k*1.5)) *(1-.62*k/n) for k in range(n+1)]); T.tube("ecorce",axe,rr,12 if t>.3 else 9)
    if z>-16 and x>-19: 
        for k in range(5): a=k*2*math.pi/5+g.uniform(-.4,.4); q=[(x+math.cos(a)*t*f,t*y,z+math.sin(a)*t*f) for f,y in((.5,.75),(1.3,.30),(2.1,.06),(2.9,-.12))]; T.tube("ecorce",q,[t*.42,t*.30,t*.17,t*.06],7)
    lobes=[((x+lean[0]*2,hb+R_*.62,z+lean[1]*2),(R_*.78,R_*.62,R_*.78))]
    for k in range(7 if R_>1.3 else 5): a=k*2*math.pi/(7 if R_>1.3 else 5)+g.uniform(-.3,.3); q=g.uniform(.42,.62)*R_; lobes.append(((x+math.cos(a)*q,hb+R_*g.uniform(.18,.95),z+math.sin(a)*q),(R_*g.uniform(.40,.54),)*1+(R_*g.uniform(.34,.44),)+(R_*g.uniform(.40,.54),)))
    for k in range(1,6): c=np.array(lobes[min(k,len(lobes)-1)][0]); b0=axe[min(5+k//2,n)]; m_=(b0+c)/2+(0,-.12*R_,0); T.tube("ecorce",[b0,m_,c],[t*.42,t*.30,t*.12],7)
    case={"chene":0,"vert":-1,"or":0,"pomme":3,"rose":2}[esp]; ts=R_*.34+.28
    for c,r in lobes: touffe(c,r,int(9+30*(r[0]/ts)**1.4*.75),ts,case,ESPECE[esp],bas=-.95)
# ------------------------------------------------------------------ la fontaine et l'étang
fx,fz,fr=FONTAINE; T.tourne("pierre",[(fr+.10,0),(fr+.10,.07),(fr,.09),(fr,.40),(fr+.07,.43),(fr+.07,.50),(fr-.22,.50),(fr-.22,.12)],(fx,0,fz),40); T.tourne("uni",[(.30,.12),(.26,.35),(.15,.45),(.12,.80),(.16,.92),(.55,1.02),(.62,1.10),(.60,1.13),(.50,1.09),(.10,1.02),(.08,1.30),(.13,1.36),(.13,1.42),(.04,1.46),(.03,1.62),(1e-4,1.64)],(fx,0,fz),24,"#EEDFC8")
T.tourne("uni",[(.13,0),(.17,.02),(.185,.062),(.165,.066),(.14,.030),(1e-4,.026)],(7.45,0,2.05),20,"#D9C6AE")      # à hauteur de chat, une petite coupelle
ex,ez,ea,eb=ETANG
for i in range(34): a=i*2*math.pi/34; g=rng.normal(0,.03,2); T.caillou("uni",(ex+math.cos(a)*(ea+.08+g[0]),.02,ez+math.sin(a)*(eb+.08+g[1])),(rng.uniform(.18,.27),rng.uniform(.09,.15),rng.uniform(.17,.25)),("#D8C6AC","#C5B3A2","#E3D3BB","#B8A79A")[rng.integers(4)],i)
for i in range(64): a=rng.uniform(0,2*math.pi); T.caillou("uni",(ex+math.cos(a)*(ea+.02),-.12,ez+math.sin(a)*(eb+.02)),(.2,.14,.2),"#9C8E80",i+99) if i<40 else None
for i in range(90):
    a=rng.uniform(1.3,5.2) if rng.random()<.8 else rng.uniform(0,6.28); q=rng.uniform(.80,1.0)
    if not -.55<((a+math.pi)%(2*math.pi)-math.pi)<.9: plante(ex+math.cos(a)*ea*q,-.08,ez+math.sin(a)*eb*q,rng.uniform(.75,1.15),13,.04)
for i in range(26):      # nénuphars
    a=rng.uniform(0,6.28); q=math.sqrt(rng.random())*.78; r=rng.uniform(.10,.19); k=9; cx,cz=ex+math.cos(a)*ea*q,ez+math.sin(a)*eb*q; b=rng.uniform(0,6.28); w=b+np.linspace(.25,2*math.pi-.25,k+1); P3=np.stack([cx+np.cos(w)*r,np.full(k+1,-.092+rng.uniform(0,.004)),cz+np.sin(w)*r],-1); T.tri("uni",[[(cx,-.090,cz),P3[j],P3[j+1]] for j in range(k)],[[(0,0),(.1,0),(0,.1)]]*k,np.broadcast_to(UP,(k,3,3)),("#5E9A4C","#79AE55","#4C8A52")[rng.integers(3)])
    if i%5==0: [T.tri("uni",[[(cx,-.07,cz),(cx+math.cos(v)*.065,-.02,cz+math.sin(v)*.065),(cx+math.cos(v+.75)*.065,-.02,cz+math.sin(v+.75)*.065)]],[[(0,0),(.1,0),(0,.1)]],np.broadcast_to(UP,(1,3,3)),"#F9D3DC") for v in np.arange(0,6.28,.78)]
for i in range(8): T.boite("bois",(-8.55+i*.17,.012,-9.55+rng.normal(0,.015)),(.080,.018,.52),tour(rng.normal(0,1.2)),BOIS[rng.integers(3)],.006)
# ------------------------------------------------------------------ petites choses
def pose(nom,x,z,a,r):
    R=tour(a); L=lambda u,y,w:np.array((x,0,z))+R@np.array((u,y,w)); bois=lambda:BOIS[rng.integers(3)]; g=np.random.default_rng(int(abs(x*77+z*13)))
    bo=lambda m,c,d,t,b=.01,Q=np.eye(3):T.boite(m,L(*c),d,R@Q,t,b)
    if nom=="banc": [bo("bois",(0,.41,-.14+.115*k),(.62,.020,.050),"#C98F58") for k in range(4)]; [bo("bois",(0,.58+.14*k,-.22-.035*k),(.62,.05,.016),"#C98F58",.008,penche(-12)) for k in range(2)]; [(bo("uni",(u,.20,.16),(.03,.20,.035),"#5B6B70"),bo("uni",(u,.42,-.2),(.03,.42,.03),"#5B6B70",.01,penche(-8)),bo("uni",(u,.36,-.0),(.028,.022,.20),"#5B6B70")) for u in(-.5,.5)]
    elif nom=="lampe": T.tourne("uni",[(.13,0),(.12,.10),(.07,.16),(.055,.34),(.035,.40),(.032,2.20),(.05,2.24),(.10,2.30),(.02,2.31)],(x,0,z),12,"#47565E"); T.tourne("uni",[(.09,2.31),(.13,2.62),(.10,2.63)],(x,0,z),6,"#FFE9B0"); T.tourne("uni",[(.17,2.62),(.15,2.66),(.03,2.80),(.02,2.88),(1e-4,2.89)],(x,0,z),6,"#47565E")
    elif nom=="pot":
        t=("#D5764F","#C96747","#E08B60")[g.integers(3)]; e=r/.26; T.tourne("uni",[(.13*e,0),(.19*e,.26*e),(.225*e,.27*e),(.225*e,.33*e),(.19*e,.33*e),(.18*e,.29*e),(1e-4,.29*e)],(x,0,z),18,t); k=int(g.choice((15,15,5,14))); [plante(x+g.normal(0,.05),.27*e,z+g.normal(0,.05),{15:.50,5:.55,14:.5}[k]*e,k) for _ in range(6)]
    elif nom=="tonneau": T.tourne("bois",[(.27,0),(.33,.22),(.345,.40),(.33,.58),(.27,.80),(.245,.80),(.24,.75),(1e-4,.74)],(x,0,z),20,"#B07E50"); [T.tourne("uni",[(q+.004,y-.03),(q+.012,y),(q+.004,y+.03)],(x,0,z),20,"#5D5A60") for y,q in((.12,.303),(.40,.345),(.68,.303))]
    elif nom=="caisse": [bo("bois",(0,.045+.11*k,sg*.20),(.26,.046,.010),"#D6A874",.005) for k in range(3) for sg in(-1,1)]; [bo("bois",(sg*.26,.045+.11*k,0),(.010,.046,.21),"#CB9A66",.005) for k in range(3) for sg in(-1,1)]; bo("bois",(0,.02,0),(.25,.012,.2),"#B98A5C",.004); f=[("#E86A3C","#F08A3E"),("#D8432E","#C93A38"),("#8FB548","#B2CC5A")][g.integers(3)]; [T.boule("uni",L(g.uniform(-.2,.2),.27+g.uniform(0,.06),g.uniform(-.15,.15)),.052,f[g.integers(2)],8,5) for _ in range(20)]
    elif nom=="etal":
        bo("bois",(0,.74,0),(1.05,.022,.42),"#C99663"); [bo("bois",(u,.36,w),(.03,.36,.03),"#A9794F") for u in(-.98,.98) for w in(-.36,.36)]; [bo("bois",(u,1.10,w),(.025,1.10,.025),"#A9794F") for u in(-1.05,1.05) for w in(-.40,.40)]; [bo("bois",(-.7+.7*k,.80,.04),(.31,.045,.30),"#D9B07C",.006) for k in range(3)]
        for k,f in enumerate((("#F08A3E","#F4A24C"),("#D8432E","#E4603F"),("#9CC04E","#C9D667"))): [T.boule("uni",L(-.7+.7*k+g.uniform(-.24,.24),.88+g.uniform(0,.05),g.uniform(-.2,.26)),.055,f[g.integers(2)],8,5) for _ in range(26)]
        n=8
        for i in range(n):
            u0,u1=-1.2+2.4*i/n,-1.2+2.4*(i+1)/n; Q=[[L(u0,2.32,-.55),L(u1,2.32,-.55),L(u1,2.08,.62),L(u0,2.08,.62)]]; N=R@np.array((0,.98,.2)); t=("#D9684A","#FFF5E2")[i%2]; [T.quads("uni",np.array(Q)+N*sg*.003,N*sg,t=t) for sg in(1,-1)]; [T.quads("uni",[[L(u0,2.08,.62),L(u1,2.08,.62),L((u0+u1)/2+.09,1.92,.62),L((u0+u1)/2-.09,1.92,.62)]]+R@np.array((0,0,.003*sg)),R@np.array((0,0,1.))*sg,t=t) for sg in(1,-1)]
    elif nom=="carton": c="#D3A673"; [bo("uni",q,d,c,.003) for q,d in(((0,.006,0),(.24,.006,.21)),((-.24,.13,0),(.005,.13,.21)),((.24,.13,0),(.005,.13,.21)),((0,.13,-.21),(.24,.13,.005)),((0,.10,.21),(.24,.10,.005)))]; [bo("uni",(sg*.31,.235,0),(.075,.004,.20),"#DDB382",.002,penche(-sg*28,"z")) for sg in(-1,1)]; bo("uni",(0,.225,-.285),(.23,.004,.075),"#DDB382",.002,penche(25))
    elif nom=="table":
        T.tourne("uni",[(.17,0),(.15,.03),(.03,.05),(.026,.70)],(x,0,z),12,"#4F6B70"); T.tourne("uni",[(.31,.70),(.32,.725),(.30,.74),(1e-4,.74)],(x,0,z),22,"#F6EAD6")
        for sg in(-1,1): c=np.array((x-.05,0,z+sg*.52)); [T.tube("uni",[c+(u,0,w),c+(u*.8,.44,w*.8)],.014,6,"#4F6B70") for u in(-.16,.16) for w in(-.15,.15)]; T.tourne("uni",[(.19,.44),(.195,.46),(.18,.475),(1e-4,.475)],c,16,"#C8694E"); T.tube("uni",[c+(-.16,.46,sg*.12),c+(-.12,.84,sg*.2),c+(0,.90,sg*.23),c+(.12,.84,sg*.2),c+(.16,.46,sg*.12)],.014,6,"#4F6B70")
    elif nom=="puits": T.tourne("pierre",[(.66,0),(.66,.62),(.72,.64),(.72,.72),(.50,.72),(.50,.2),(1e-4,.2)],(x,0,z),26); [bo("bois",(u,1.05,0),(.05,.70,.05),"#9B6E48") for u in(-.62,.62)]; [T.quads("tuiles",[[L(-.85,1.72,sg*.55),L(.85,1.72,sg*.55),L(.85,2.15,0),L(-.85,2.15,0)]]+np.array((0,.012*k,0)),(R@np.array((0,.8*k,sg*.6*k))),U=np.array([[(0,.7),(1.7,.7),(1.7,0),(0,0)]])) for sg in(-1,1) for k in(1,-1)]; T.tube("bois",[L(-.6,1.45,0),L(.6,1.45,0)],.05,8,"#B98A5C"); T.tube("uni",[L(.1,1.42,0),L(.1,.98,0)],.012,5,"#D9C19A"); T.tourne("bois",[(.10,.72),(.13,.95),(.12,.95),(.09,.75)],L(.1,.02,0),12,"#A9794F")
    elif nom=="panneau": bo("bois",(0,.62,0),(.035,.62,.035),"#A9794F"); [T.boite("bois",L(.12*sg,y,.04),(.27,.075,.014),R@penche(4*sg,"z"),t,.008) for y,sg,t in((1.10,1,"#F1D9A8"),(.90,-1,"#E9C68E"))]
    elif nom=="arrosoir": T.tourne("uni",[(.10,0),(.11,.02),(.10,.24),(.085,.25),(.085,.2),(1e-4,.2)],(x,0,z),16,"#6FA3A0"); T.tube("uni",[L(.09,.06,0),L(.22,.18,0),L(.32,.30,0)],[.022,.016,.014],8,"#6FA3A0"); T.tube("uni",[L(.31,.29,0),L(.36,.32,0)],[.018,.045],8,"#5E918F",True); T.tube("uni",[L(-.09,.05,0),L(-.18,.14,0),L(-.15,.27,0),L(0,.33,0),L(.07,.25,0)],.010,6,"#5E918F")
    elif nom=="brouette": bo("uni",(0,.36,0),(.36,.012,.24),"#5F8F7C",.004); [bo("uni",(0,.46,sg*.25),(.40,.10,.010),"#5F8F7C",.004,penche(sg*14)) for sg in(-1,1)]; [bo("uni",(sg*.38,.46,0),(.010,.10,.24),"#5F8F7C",.004,penche(-sg*18,"z")) for sg in(-1,1)]; [T.tube("bois",[L(.62,.18,sg*.06),L(0,.33,sg*.19),L(-.75,.46,sg*.25)],.018,7,"#B98A5C") for sg in(-1,1)]; T.tourne("uni",[(.10,-.03),(.17,-.03),(.17,.03),(.10,.03)],L(.62,.17,0),16,"#4B4A50",R@penche(90)); [bo("bois",(-.32,.16,sg*.2),(.018,.17,.018),"#A9794F") for sg in(-1,1)]; [plante(*L(g.uniform(-.25,.25),.36,g.uniform(-.13,.13)),.5,int(g.choice((3,6,5)))) for _ in range(9)]
    elif nom=="caillou": T.caillou("uni",(x,r*.35,z),(r*1.05,r*.75,r*.85),("#CDBBA6","#BDAE9E","#DACAB4")[g.integers(3)],int(abs(x*10)))
    elif nom=="souche": T.tourne("ecorce",[(.42,-.02),(.33,.08),(.30,.30),(.29,.33)],(x,0,z),16); T.tourne("uni",[(.29,.33),(1e-4,.335)],(x,0,z),16,"#E0B683")
for q in PROPS: pose(*q)
# ------------------------------------------------------------------ le sol (avec le trou de l'étang), l'herbe et les fleurs
a=np.linspace(0,2*np.pi,72,endpoint=False); bord=np.c_[ex+ea*np.cos(a),ez+eb*np.sin(a)]; gx,gz=np.meshgrid(np.arange(-24,24.1,2),np.arange(-20,20.1,2)); G=np.c_[gx.ravel(),gz.ravel()]; G=G[((G[:,0]-ex)/(ea+.5))**2+((G[:,1]-ez)/(eb+.5))**2>1]; S=np.vstack([bord,G]); D_=Delaunay(S).simplices; c=S[D_].mean(1); D_=D_[((c[:,0]-ex)/ea)**2+((c[:,1]-ez)/eb)**2>1]
np.savez(O+"sol.npz",P=S,T=D_)
zo=zones(); pr=pris(); dl_=cv2.distanceTransform((pr==0).astype(np.uint8),cv2.DIST_L2,5)/PPM; chem=np.maximum(np.maximum(zo[...,0],zo[...,1]),zo[...,2]); dc=cv2.distanceTransform((chem<.35).astype(np.uint8),cv2.DIST_L2,5)/PPM; g_=lambda s:(lambda q:q/q.std())(cv2.resize(cv2.GaussianBlur(rng.normal(size=(HAUT//10,LARGE//10)).astype(np.float32),(0,0),s*PPM/10),(LARGE,HAUT)))
haut_,fl1,fl2,fl3=g_(1.1),g_(.7),g_(.7),g_(.6); N_=135000; X,Z=rng.uniform(-19.8,19.8,N_),rng.uniform(-15.8,15.8,N_); i,j=((Z-Z0)*PPM).astype(int),((X-X0)*PPM).astype(int); chene=np.hypot(X+9.5,Z-1.7)
for x,z,c,p_,d,q,ho,a1,a2,a3,te,ch in zip(X,Z,chem[i,j],pr[i,j],dl_[i,j],dc[i,j],haut_[i,j],fl1[i,j],fl2[i,j],fl3[i,j],zo[i,j,3],chene):
    if c>.42 or p_ or ((x-ex)/(ea+.2))**2+((z-ez)/(eb+.2))**2<1: continue
    if te>.5:
        if rng.random()<.10 and d>.05: PLANTES.append((x,0,z,rng.uniform(0,6.28),rng.uniform(.16,.26),7,0,0))
        continue
    bordure=math.exp(-(q/.22)**2); u=rng.random()
    if c>.05 and u<.45: continue
    t=.135+.045*np.clip(ho,-1.2,1.6)+.05*bordure+.05*math.exp(-d/.15); k=0 if ho<.3 else(1 if rng.random()<.7 else 2)
    if a1>1.25 and u<.16: k,t=3,.23
    elif a2>1.35 and u<.17: k,t=4,.38
    elif a3>1.3 and u<.15: k,t=6,.30
    elif a2<-1.6 and u<.13: k,t=5,.42
    elif bordure>.5 and u<.05: k,t=int(rng.choice((3,6,4))),.26
    if ch<2.6 and u<.2: k,t=7,.2
    PLANTES.append((x,0,z,rng.uniform(0,6.28),t*rng.uniform(.8,1.25),k,0,0))
for n,(x0,z0,x1,z1) in enumerate(PLATES):      # le potager, en rangs
    k=(10,12,11,8,10,8)[n]; t={10:.42,12:.95,11:.36,8:1.75}[k]; dx={10:.34,12:.5,11:.17,8:.42}[k]; za,zb=min(z0,z1),max(z0,z1)
    for z in np.arange(za+.16,zb-.05,.36 if k!=8 else .5):
        for x in np.arange(min(x0,x1)+.14,max(x0,x1),dx): PLANTES.append((x+rng.normal(0,.02),0,z+rng.normal(0,.02),rng.uniform(0,6.28),t*rng.uniform(.85,1.12),k,0,0))
for i in range(26): a=rng.uniform(0,6.28); q=math.sqrt(rng.random())*.30; plante(-.35+math.cos(a)*q,0,-8.5+math.sin(a)*q,rng.uniform(.34,.50),14)
T.fini(); print("triangles",len(T.P),"grands panneaux",len(T.grands),"cartes",len(CARTES),"plantes",len(PLANTES))
R_,t_,Hl=range_rectangles(T.grands,2048,41); print("image de lumière : hauteur",Hl); assert Hl<=2048
g=T.G[:,0,2].astype(int); u=T.G[...,:2].copy(); k=g>=0; u[k]=(R_[g[k]][:,None]+1.5+u[k]*(t_[g[k]][:,None]-1))/2048; u[~k]=-1
np.savez(O+"dur.npz",P=T.P.astype(np.float32),N=T.N.astype(np.float32),U=T.U.astype(np.float32),T=T.T.astype(np.float32),M=T.M,L=u.astype(np.float32)); np.save(O+"cartes.npy",np.array(CARTES,np.float32)); np.save(O+"plantes.npy",np.array(PLANTES,np.float32))
