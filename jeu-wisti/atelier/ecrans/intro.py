# Le paysage de l'intro, peint couche par couche en plein jour (l'ombreur de l'intro y met ensuite l'heure qu'il est).
# python3 intro.py [couche ...] -> ../../textures/intro/*.png ; les couches « qui tournent » se raccordent à gauche et à droite.
import os,sys,math,numpy as np,cv2
ICI=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[ICI,ICI+"/../piece"]; from pinceau import peint
T=ICI+"/../../textures/intro/"; os.makedirs(T,exist_ok=True)
def rvb(h): return np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255
def mel(a,b,k): a=rvb(a) if isinstance(a,str) else a; b=rvb(b) if isinstance(b,str) else b; return a*(1-k)+b*k
def rampe(L,k):
    k=min(max(k,0),.9999)*(len(L)-1); i=int(k); return mel(L[i],L[i+1],k-i)
class Toile:
    """Une feuille deux fois trop grande, transparente ; on y pose de la gouache opaque. tourne : ce qui sort d'un côté rentre de l'autre."""
    def __init__(s,w,h,tourne=True,graine=1): s.w,s.h,s.t=w,h,tourne; s.a=np.zeros((h*2,w*2,4),np.uint8); s.r=np.random.default_rng(graine)
    def _c(s,c): return tuple(float(x) for x in(np.clip(c[[2,1,0]],0,1)*255).round())+(255.,)
    def _x(s): return(-s.w,0,s.w) if s.t else(0,)
    def forme(s,P,c):
        P=np.asarray(P,np.float64); c=rvb(c) if isinstance(c,str) else c
        for d in s._x():
            Q=P+(d,0)
            if Q[:,0].max()>-5 and Q[:,0].min()<s.w+5: cv2.fillPoly(s.a,[(Q*2*16).round().astype(np.int32)],s._c(c),cv2.LINE_AA,4)
    def dab(s,x,y,a,b,ang,c):
        c=rvb(c) if isinstance(c,str) else c
        for d in s._x():
            if -a*2<x+d<s.w+a*2: cv2.ellipse(s.a,(int((x+d)*32),int(y*32)),(max(1,int(a*32)),max(1,int(b*32))),ang,0,360,s._c(c),-1,cv2.LINE_AA,4)
    def trait(s,P,c,e):
        c=rvb(c) if isinstance(c,str) else c; P=np.asarray(P,np.float64)
        for d in s._x(): cv2.polylines(s.a,[((P+(d,0))*32).round().astype(np.int32)],False,s._c(c),max(1,int(round(e*2))),cv2.LINE_AA,4)
    def ombre(s,P,k,c="#3c4a63"):
        """Une ombre transparente, seulement là où il y a déjà de la peinture."""
        m=np.zeros(s.a.shape[:2],np.uint8); P=np.asarray(P,np.float64)
        for d in s._x(): cv2.fillPoly(m,[((P+(d,0))*32).round().astype(np.int32)],255,cv2.LINE_AA,4)
        m=cv2.GaussianBlur(m,(0,0),3).astype(np.float32)[...,None]/255*k; s.a[...,:3]=(s.a[...,:3]*(1-m)+rvb(c)[[2,1,0]]*255*m).astype(np.uint8)
    def feuillage(s,x,y,r,pal,n=1.,plat=.85,trait_=.11,lum=(-.45,-.75),fleurs=None):
        """Une boule de feuilles : des touches, du sombre au clair, plus claires là où le soleil la touche."""
        R=s.r; s.dab(x,y,r,r*plat,0,rampe(pal,.12)); q=int(210*n); k=np.sqrt(R.random(q))*1.05; a=R.random(q)*2*math.pi; X,Y=np.cos(a)*k,np.sin(a)*k; Z=np.sqrt(np.clip(1-k*k,0,1)); L=np.array([lum[0],lum[1],.5]); L/=np.linalg.norm(L); l=np.clip(X*L[0]+Y*L[1]+Z*L[2],-1,1)*.5+.5; l+=R.normal(size=q)*.085
        for i in np.argsort(l*.8+R.random(q)*.35):
            t=r*trait_*R.uniform(.7,1.35); s.dab(x+X[i]*r,y+Y[i]*r*plat,t,t*R.uniform(.42,.7),R.uniform(0,180),np.clip(rampe(pal,l[i])*R.uniform(.96,1.04),0,1))
        if fleurs:
            for i in range(int(fleurs[1])): k,a=math.sqrt(R.random())*.93,R.random()*2*math.pi; s.fleur(x+math.cos(a)*k*r,y+math.sin(a)*k*r*plat,fleurs[2],fleurs[0][R.integers(len(fleurs[0]))])
    def fleur(s,x,y,r,c,coeur="#f7d774"):
        R=s.r; a0=R.random()*6; c=rvb(c); [s.dab(x+math.cos(a0+k*1.257)*r*.55,y+math.sin(a0+k*1.257)*r*.5,r*.52,r*.40,math.degrees(a0+k*1.257),np.clip(c*R.uniform(.88,1.06),0,1)) for k in range(5)]; s.dab(x,y,r*.24,r*.22,0,coeur)
    def arbre(s,x,y,h,pal,tronc="#7a5a44",larg=.62):
        R=s.r; e=h*.045; s.forme([(x-e,y),(x-e*.6,y-h*.55),(x+e*.6,y-h*.55),(x+e*1.1,y)],tronc); s.forme([(x+e*.1,y),(x+e*.15,y-h*.55),(x+e*.6,y-h*.55),(x+e*1.1,y)],mel(tronc,"#3f3244",.45))
        B=[(x+R.normal()*h*.02,y-h*.62,h*.27)]+[(x+math.cos(a)*h*larg*.30*R.uniform(.8,1.15),y-h*.63+math.sin(a)*h*.17*R.uniform(.7,1.2),h*R.uniform(.15,.21)) for a in np.linspace(0,2*math.pi,8)[:-1]+R.random()]
        for b in sorted(B,key=lambda b:-b[1]): s.feuillage(*b,pal,n=.75)
    def herbes(s,x0,x1,y,h,pal,n,pente=.25,e=2.2,varie=.5):
        R=s.r
        for i in range(n):
            x=R.uniform(x0,x1); k=R.uniform(1-varie,1+varie*.4); p=R.normal()*pente*h*k; yb=y+R.uniform(0,h*.18); c=rampe(pal,np.clip(R.beta(2,2)+.12*(k-1),0,1)); w=e*R.uniform(.7,1.4)
            s.forme([(x-w,yb),(x-w*.6+p*.35,yb-h*k*.55),(x+p,yb-h*k),(x+w*.7+p*.35,yb-h*k*.55),(x+w,yb)],c)
    def ecrit(s,nom,couches=((9,7,1,.05,.03,.02,.05),(4.5,6,.75,.03,.02,.02,.05)),ang=0.,flou=0,taille=None):
        a=s.a.astype(np.float32)/255; al=cv2.resize(a[...,3],(s.w,s.h),interpolation=cv2.INTER_AREA); c=cv2.resize(a[...,:3]*a[...,3:],(s.w,s.h),interpolation=cv2.INTER_AREA)/np.maximum(al,1/255)[...,None]
        if couches:
            m=80 if s.t else 0; g=lambda x:np.concatenate([x[:,-m:],x,x[:,:m]],1) if m else x; num=np.where(g(al)>.35,0,-1).astype(np.int32); c=peint(g(c)[...,::-1].copy(),num,list(couches),np.full(num.shape,ang,np.float32),graine=3)[...,::-1]; c=c[:,m:m+s.w]
        p=np.dstack([c*al[...,None],al])
        if flou: b=int(flou*4); p=np.concatenate([p[:,-b:],p,p[:,:b]],1) if s.t else p; p=cv2.GaussianBlur(p,(0,0),flou); p=p[:,b:b+s.w] if s.t else p
        if taille: p=cv2.resize(p,taille,interpolation=cv2.INTER_AREA)
        al=p[...,3:]; c=p[...,:3]/np.maximum(al,1/255); plein=al[...,0]>.02      # la couleur déborde un peu sous le transparent : pas de liseré
        f=cv2.GaussianBlur(p,(0,0),6); c=np.where(plein[...,None],c,f[...,:3]/np.maximum(f[...,3:],1e-3)); cv2.imwrite(T+nom+".png",(np.dstack([c,al]).clip(0,1)*255+.5).astype(np.uint8)); print(nom,p.shape,os.path.getsize(T+nom+".png")//1024,"Ko",flush=True)
VERTS=["#2f5a4a","#3f7a50","#63994f","#93b855","#cfd772"]; OLIVE=["#4a5f46","#6a8450","#93a85a","#bfc672","#e6e09a"]; ROUX=["#6b4a3a","#a8653f","#d08c4a","#ebb765","#f7dd98"]; SAPIN=["#24483f","#2f6150","#4a7c58","#76a066","#a9c27a"]
def ligne(w,n,graine,forts):      # une crête qui se raccorde
    r=np.random.default_rng(graine); x=np.linspace(0,w,n); y=sum(f*np.sin(2*np.pi*x/w*k+r.random()*6.28) for k,f in forts); return x,y
def lointain():
    s=Toile(1620,430,graine=4)
    for (base,forts,c,g) in((150,((1,38),(2,26),(5,7)),"#a9c3cf",1),(230,((1,-24),(3,24),(4,9)),"#93b9a9",7)):
        x,y=ligne(1620,160,g,forts); s.forme(list(zip(x,base+y))+[(1620,440),(0,440)],c)
        for q in range(130): i=s.r.integers(len(x)); s.dab(x[i],base+y[i]+2,s.r.uniform(5,13),s.r.uniform(7,17),0,np.clip(rvb(c)*s.r.uniform(.86,.98),0,1))
        for q in range(26):
            i=s.r.integers(len(x)); yy=base+y[i]+s.r.uniform(30,120); s.dab(x[i],yy,s.r.uniform(60,170),s.r.uniform(7,18),s.r.uniform(-7,7),np.clip(mel(c,"#e4dca8",s.r.uniform(.15,.5)),0,1))
    x,y=ligne(1620,160,7,((1,-24),(3,24),(4,9))); V=lambda u:230+float(np.interp(u%1620,x,y))
    def maisonnette(u,v,l,h,m="#f3e6d3",t="#cf8264"):
        s.forme([(u,v),(u,v-h),(u+l,v-h),(u+l,v)],m); s.forme([(u+l*.62,v),(u+l*.62,v-h),(u+l,v-h),(u+l,v)],mel(m,"#8d90ad",.45)); s.forme([(u-4,v-h),(u+l*.12,v-h-h*.62),(u+l*.88,v-h-h*.62),(u+l+4,v-h)],t); s.forme([(u+l*.60,v-h),(u+l*.60,v-h*1.62),(u+l*.88,v-h*1.62),(u+l+4,v-h)],mel(t,"#6d5468",.4)); [s.forme([(u+l*a,v-h*.72),(u+l*a,v-h*.34),(u+l*a+5,v-h*.34),(u+l*a+5,v-h*.72)],"#6f7c93") for a in(.16,.40)]
    for u,l,h in((560,46,26),(604,36,34),(655,52,24),(706,40,32),(745,50,27),(520,34,22),(800,36,24)): maisonnette(u,V(u+20)+26,l,h)
    u=668; v=V(u)+22; s.forme([(u,v),(u,v-86),(u+24,v-86),(u+24,v)],"#f3e6d3"); s.forme([(u+14,v),(u+14,v-86),(u+24,v-86),(u+24,v)],"#c3bccb"); s.forme([(u-4,v-86),(u+12,v-136),(u+28,v-86)],"#7f8fa8"); s.dab(u+9,v-68,4,7,0,"#6f7c93")
    for u in list(range(480,860,31))+[60,95,250,1010,1190,1230,1420]: s.feuillage(u+s.r.uniform(-8,8),V(u)+s.r.uniform(24,40),s.r.uniform(13,22),[mel(c,"#a6c3bd",.42) for c in VERTS],n=.22,trait_=.24)
    s.ecrit("lointain")
def milieu():
    s=Toile(1620,760,graine=9); x,y=ligne(1620,200,12,((1,46),(2,-22),(3,12))); V=lambda u:350+float(np.interp(u%1620,x,y)); s.forme(list(zip(x,350+y))+[(1620,770),(0,770)],"#9cc06a")
    for q in range(90): u,k=s.r.uniform(0,1620),s.r.random(); s.dab(u,V(u)+20+k*380,s.r.uniform(50,190),s.r.uniform(6,20),s.r.uniform(-8,8),rampe(["#7fa957","#a9c96d","#d7dc86","#b9d07a"],s.r.random()))
    for u0,l in((180,330),(1010,380)):      # des rangs : lavande et blé
        for j in range(9): P=[(u0+t*l+j*17,V(u0+l*.5)+70+t*130-j*4+14*math.sin(t*3)) for t in np.linspace(0,1,24)]; s.trait(P,mel("#a58fc4" if u0<500 else "#ecd189","#ffffff",.04*(j%3)),6); s.trait([(a,b+5) for a,b in P],"#7b6fa3" if u0<500 else "#c9a95e",2.4)
    P=[(700+60*math.sin(t*4.2)+t*140,V(760)+20+t*420) for t in np.linspace(0,1,40)]; [s.dab(a,b,10+26*i/40,5+8*i/40,0,"#ecdcb2") for i,(a,b) in enumerate(P)]
    for u in range(0,1620,24):       # la haie
        s.feuillage(u,V(u)+18+s.r.uniform(-4,4),s.r.uniform(17,25),VERTS if s.r.random()<.8 else OLIVE,n=.32,trait_=.2)
    for u,h,p in((90,250,VERTS),(255,190,OLIVE),(430,300,VERTS),(905,230,ROUX),(985,285,VERTS),(1270,205,OLIVE),(1390,320,VERTS),(1520,215,OLIVE),(610,170,ROUX)): s.arbre(u,V(u)+42,h,p)
    for u,h in((545,240),(575,190),(1160,250),(1195,200)):
        for j in range(9): k=j/9; s.feuillage(u,V(u)+40-h*k,h*.115*(1.12-k),SAPIN,n=.30,plat=1.25,trait_=.17)
    for q in range(16): u=s.r.uniform(0,1620); s.dab(u,V(u)+s.r.uniform(110,300),5,3.4,0,"#fff8ea")
    s.ecrit("milieu")
SOL=430      # là où ils marchent, depuis le bas de la couche « pres »
def pres():
    H=1080; s=Toile(1620,H,graine=15); sol=H-SOL; r=s.r
    for u in range(-10,1620,72): s.feuillage(u+r.uniform(-12,12),sol-190+r.uniform(-34,30),r.uniform(62,92),VERTS if r.random()<.75 else SAPIN,n=.95,fleurs=None)
    for u in range(20,1620,150): s.feuillage(u+r.uniform(-20,20),sol-235+r.uniform(-20,20),r.uniform(58,82),VERTS,n=.9,fleurs=(["#f3a7b0","#fbd9d5","#f7c0b4","#fff1e2"],r.integers(9,17),10.5))
    # la barrière blanche
    for y in(sol-196,sol-88): s.forme([(-20,y),(-20,y+22),(1640,y+22),(1640,y)],"#e9e0cf"); s.forme([(-20,y+15),(-20,y+22),(1640,y+22),(1640,y+15)],"#b9b3b6")
    for u in range(12,1620,54):
        h=250+7*math.sin(u); s.forme([(u,sol-6),(u,sol-h+20),(u+17,sol-h),(u+34,sol-h+20),(u+34,sol-6)],"#f8f1e0"); s.forme([(u+25,sol-6),(u+25,sol-h+11),(u+34,sol-h+20),(u+34,sol-6)],"#cfc8c4"); s.trait([(u+9,sol-30),(u+9,sol-h+40)],"#e4d9c4",1.2)
    for u in range(0,1620,118): s.feuillage(u+r.uniform(-30,30),sol-30+r.uniform(-8,8),r.uniform(30,52),VERTS if r.random()<.7 else OLIVE,n=.62,trait_=.15,fleurs=((["#fff8ea","#ffd76a","#f3a7b0","#b9a3da"][int(r.integers(4))],),r.integers(4,10),8))
    s.herbes(0,1620,sol+2,64,VERTS,900,e=2.0)
    # le chemin de terre claire, et ses bords d'herbe
    x,y=ligne(1620,120,3,((2,5),(5,3))); s.forme(list(zip(x,sol-10+y))+[(1620,H),(0,H)],"#e3cfa4")
    for q in range(700): k=r.random(); s.dab(r.uniform(0,1620),sol+2+k*(H-sol),r.uniform(14,60)*(.5+k),r.uniform(2,6)*(.6+k),r.uniform(-4,4),rampe(["#c9ac7c","#dcc494","#eedfb9","#f7edcf"],r.random()))
    for q in range(120): k=r.random(); u,v=r.uniform(0,1620),sol+14+k*180; g=r.uniform(3,8)*(.6+k); s.dab(u+1,v+g*.5,g*1.15,g*.6,0,"#b3946a"); s.dab(u,v,g,g*.62,0,rampe(["#bdb3a6","#e5dccb"],r.random()))
    s.herbes(0,1620,sol+4,38,VERTS,520,e=1.8)
    s.ecrit("pres",ang=0.)
def devant():
    s=Toile(1620,520,graine=21); r=s.r; H=520
    s.forme([(0,H),(0,H-150),(1620,H-150),(1620,H)],"#356844")
    for (h,n,e,k) in((250,520,3.6,0),(215,560,4.4,.12),(170,620,5.0,.22)): s.herbes(0,1620,H-60+k*180,h,[mel(c,"#2c5148",.30-k) for c in VERTS],n,e=e,pente=.22)
    def tige(u,h,c="#4d8a4a"): d=r.normal()*22; P=[(u+d*t*t,H-40-h*t) for t in np.linspace(0,1,14)]; s.trait(P,c,4.6); return P[-1]
    for u in np.arange(30,1620,86)+r.uniform(-26,26,19):
        g=r.random(); h=r.uniform(230,360)
        if g<.36:      # coquelicot
            a,b=tige(u,h); c=rvb("#e8503a"); [s.dab(a+math.cos(t)*15,b+math.sin(t)*11,21,16,math.degrees(t),np.clip(c*r.uniform(.84,1.08),0,1)) for t in(.4,2.7,4.2,5.4)]; s.dab(a,b+2,7,6,0,"#3a2733")
        elif g<.68:      # marguerite
            a,b=tige(u,h); [s.dab(a+math.cos(t)*17,b+math.sin(t)*13,13,5.4,math.degrees(math.atan2(math.sin(t)*.76,math.cos(t))),"#fffaf0" if math.sin(t)<.3 else "#dfdce8") for t in np.arange(0,6.28,.483)]; s.dab(a,b,9.5,7.6,0,"#f2b93f"); s.dab(a-2,b-2,5,3.4,0,"#ffd76a")
        else:      # lavande
            for v in(-13,0,15): a,b=tige(u+v,h*r.uniform(.85,1.05),"#6c9a5e"); [s.dab(a+r.normal()*4,b+j*9,8.5-abs(j-4)*.5,6.4,r.uniform(-40,40),rampe(["#6f5fa8","#9a85cc","#c5b2e6"],r.random())) for j in range(9)]
    s.herbes(0,1620,H+10,150,[mel(c,"#234640",.35) for c in VERTS],420,e=5.5,pente=.25)
    s.ecrit("devant",flou=1.6)
def nuages():
    s=Toile(1024,420,tourne=False,graine=30); r=s.r
    for cx,cy,L in((260,150,210),(740,120,150),(700,310,250),(210,340,120)):
        B=[(cx+L*u*.86,cy-L*.17*(1-u*u)*r.uniform(.6,1.3),L*r.uniform(.17,.27)*(1.12-abs(u)*.7)) for u in np.linspace(-1,1,11)]
        for a,b,g in B: s.dab(a,b+g*.32,g,g*.72,0,"#d3ddee")
        for a,b,g in B: s.dab(a-g*.06,b,g*.94,g*.70,0,"#eef2f8")
        for a,b,g in B: s.dab(a-g*.20,b-g*.20,g*.66,g*.46,0,"#ffffff")
    s.ecrit("nuages",flou=3.2)
def maison():
    """La façade : le mur crépi, la porte et sa chatière (le trou seulement : le battant est à part), la fenêtre, les pots, le rosier."""
    W,H=1760,1820; s=Toile(W,H,tourne=False,graine=40); r=s.r; sol=H-SOL; MD=W-56; mur=mel("#f7e4c4","#ffffff",.12)
    s.forme([(60,sol),(60,250),(MD,250),(MD,sol)],mur)
    for q in range(1500): u,v=r.uniform(64,W),r.uniform(330,sol-60); k=(u-60)/W*.35+(v-300)/1200*.35; s.dab(u,v,r.uniform(12,48),r.uniform(5,14),r.uniform(-25,25),np.clip(rampe(["#fdf1d8","#f6e3c3","#ecd2ae","#e2c4a2"],k+r.normal()*.13),0,1))
    for v in range(300,sol-70,74):      # la chaîne d'angle
        l=78 if (v//74)%2 else 54; s.forme([(60,v),(60,v+66),(60+l,v+66),(60+l,v)],rampe(["#e8d3b0","#f4e6cb","#dcc3a0"],r.random())); s.forme([(60,v+58),(60,v+66),(60+l,v+66),(60+l,v+58)],"#c4a988"); s.forme([(MD-l,v),(MD-l,v+66),(MD,v+66),(MD,v)],rampe(["#e2c9a4","#ecdcbf","#d6bb98"],r.random())); s.forme([(MD-l,v+58),(MD-l,v+66),(MD,v+66),(MD,v+58)],"#c4a988")
    u=60      # le soubassement de pierres
    while u<W:
        for j in range(2): l=r.uniform(54,104); s.forme([(u+j*20,sol-92+j*46),(u+j*20,sol-50+j*46),(u+j*20+l-5,sol-50+j*46),(u+j*20+l-5,sol-92+j*46)],rampe(["#b9b0a8","#cfc4b4","#a9a3a6","#ddd0ba"],r.random()))
        u+=74
    # le toit : des tuiles rondes, et la gouttière
    s.a[608:(sol-2)*2,:120]=0; s.a[608:(sol-2)*2,MD*2:]=0; s.a[(sol-96)*2:(sol+2)*2,MD*2:]=0; s.forme([(0,236),(0,284),(W,284),(W,236)],"#6d3a35")
    for j in range(7):
        y=250-(6-j)*44; s.forme([(0,y-44),(0,y+8),(W,y+8),(W,y-44)],"#a4523c")
        for u in range(-20,W,46): x=u+(j%2)*23; c=rampe(["#b85f43","#cf7650","#e08f61","#c56a4a"],r.random()); s.forme([(x,y-46),(x,y+6),(x+9,y+20),(x+23,y+25),(x+37,y+20),(x+46,y+6),(x+46,y-46)],c); s.forme([(x+30,y-46),(x+30,y+22),(x+37,y+20),(x+46,y+6),(x+46,y-46)],np.clip(c*.80,0,1)); s.trait([(x+12,y-38),(x+12,y+8)],np.clip(c*1.13,0,1),3)
    s.forme([(20,272),(20,304),(W,304),(W,272)],"#8fb0a6"); s.forme([(20,292),(20,304),(W,304),(W,292)],"#5f8078"); s.trait([(20,277),(W,277)],"#c3dbd2",2)
    s.ombre([(60,304),(60,372),(MD,392),(MD,304)],.42,"#8a6b7a")
    def cadre(x0,y0,x1,y1,e,c="#fbf3e2",o="#c9b79c"): s.forme([(x0-e,y0-e),(x0-e,y1),(x1+e,y1),(x1+e,y0-e)],c); s.trait([(x1+e-2,y0-e),(x1+e-2,y1)],o,3); s.trait([(x0-e,y0-e+2),(x1+e,y0-e+2)],"#fffaf0",2)
    # la porte, verte comme un vieux volet
    X0,X1,Y0=300,716,sol-930; s.ombre([(X0-6,Y0),(X1+70,Y0+30),(X1+70,sol),(X0-6,sol)],.30,"#8a6b7a"); cadre(X0,Y0,X1,sol,30); s.forme([(X0,Y0),(X0,sol),(X1,sol),(X1,Y0)],"#4f8f86")
    for i in range(6): a=X0+i*(X1-X0)/6; s.forme([(a+3,Y0+4),(a+3,sol),(a+(X1-X0)/6-2,sol),(a+(X1-X0)/6-2,Y0+4)],rampe(["#4c8b83","#5fa197","#57978d"],r.random())); s.trait([(a+7,Y0+8),(a+7,sol-4)],"#7dbbae",1.6); s.trait([(a+(X1-X0)/6-1,Y0+4),(a+(X1-X0)/6-1,sol)],"#2f625d",2.4)
    for y in(Y0+120,sol-330): s.forme([(X0+6,y),(X0+6,y+40),(X1-6,y+40),(X1-6,y)],"#67a99e"); s.trait([(X0+6,y+40),(X1-6,y+40)],"#2f625d",4)
    s.forme([(X0+128,Y0+210),(X0+128,Y0+430),(X1-128,Y0+430),(X1-128,Y0+210)],"#fbf3e2"); cx=(X0+X1)/2; s.forme([(X0+140,Y0+222),(X0+140,Y0+418),(X1-140,Y0+418),(X1-140,Y0+222)],"#86a9b5"); s.trait([(cx,Y0+222),(cx,Y0+418)],"#fbf3e2",6); s.trait([(X0+140,Y0+320),(X1-140,Y0+320)],"#fbf3e2",6)
    s.dab(X1-52,sol-470,15,15,0,"#a77c33"); s.dab(X1-54,sol-474,11,11,0,"#f0c863"); s.dab(X1-57,sol-478,4,3,0,"#fff3c9")
    # la chatière : le cadre clair, et le noir du passage
    CX,CL,CH=cx,172,206; s.forme([(CX-CL/2-22,sol-24),(CX-CL/2-22,sol-CH-46),(CX+CL/2+22,sol-CH-46),(CX+CL/2+22,sol-24)],"#fbf3e2"); s.trait([(CX+CL/2+20,sol-CH-44),(CX+CL/2+20,sol-26)],"#c9b79c",3.4); s.forme([(CX-CL/2,sol-26)]+[(CX-math.cos(t)*CL/2,sol-CH+40-math.sin(t)*62) for t in np.linspace(0,math.pi,22)]+[(CX+CL/2,sol-26)],"#3a2a33")
    # la marche
    s.forme([(X0-64,sol-26),(X0-64,sol+16),(X1+64,sol+16),(X1+64,sol-26)],"#cbbfb0"); s.forme([(X0-64,sol-26),(X0-52,sol-34),(X1+52,sol-34),(X1+64,sol-26)],"#e9decb"); s.forme([(X0-64,sol+4),(X0-64,sol+16),(X1+64,sol+16),(X1+64,sol+4)],"#9c9196")
    # la lanterne
    s.trait([(X1+72,Y0+110),(X1+112,Y0+110),(X1+112,Y0+138)],"#4a3f48",7); s.forme([(X1+86,Y0+160),(X1+112,Y0+134),(X1+138,Y0+160)],"#4a3f48"); s.forme([(X1+92,Y0+160),(X1+98,Y0+226),(X1+126,Y0+226),(X1+132,Y0+160)],"#ffe3a1"); s.trait([(X1+92,Y0+160),(X1+98,Y0+226),(X1+126,Y0+226),(X1+132,Y0+160)],"#4a3f48",5)
    # la fenêtre : on verra leurs têtes ; les carreaux restent vides, l'intérieur est derrière
    A0,A1,B0,B1=960,1400,sol-890,sol-400; s.ombre([(A0-10,B0),(A1+66,B0+26),(A1+66,B1+50),(A0-10,B1+30)],.26,"#8a6b7a"); cadre(A0,B0,A1,B1,26)
    for x0,x1 in((A0-150,A0-34),(A1+34,A1+150)):
        s.forme([(x0,B0-14),(x0,B1+14),(x1,B1+14),(x1,B0-14)],"#4f8f86")
        for y in np.arange(B0+8,B1-4,25): s.forme([(x0+13,y),(x0+13,y+17),(x1-13,y+17),(x1-13,y)],"#6fb0a4"); s.trait([(x0+13,y+18),(x1-13,y+18)],"#2f625d",2.6)
        s.trait([(x1-1,B0-14),(x1-1,B1+14)],"#2f625d",3)
    s.a[int(B0*2):int(B1*2),int(A0*2):int(A1*2)]=0; mx=(A0+A1)/2
    for P,e in(([(mx,B0),(mx,B1)],15),([(A0,B0+(B1-B0)*.34),(A1,B0+(B1-B0)*.34)],10),([(A0,B0),(A0,B1)],15),([(A1,B0),(A1,B1)],15),([(A0,B0),(A1,B0)],15)): s.trait(P,"#fbf3e2",e); s.trait([(a+e*.42,b+(0 if P[0][0]==P[1][0] else e*.42)) for a,b in P] if P[0][0]==P[1][0] else [(a,b+e*.42) for a,b in P],"#cdbfa8",2.4)
    s.forme([(A0-52,B1),(A0-52,B1+30),(A1+52,B1+30),(A1+52,B1)],"#efe2cb"); s.forme([(A0-52,B1+21),(A0-52,B1+30),(A1+52,B1+30),(A1+52,B1+21)],"#b7a893")
    # la jardinière et ses géraniums
    s.forme([(A0-10,B1+34),(A0+4,B1+104),(A1-4,B1+104),(A1+10,B1+34)],"#b5694a"); s.forme([(A0-10,B1+34),(A0-8,B1+46),(A1+8,B1+46),(A1+10,B1+34)],"#d58a63")
    for u in np.arange(A0+6,A1,44): s.feuillage(u+r.uniform(-8,8),B1+32+r.uniform(-6,16),r.uniform(28,38),VERTS,n=.5,trait_=.17,fleurs=(["#e8503a","#f07a5a","#d63a4a"],7,9))
    # le rosier grimpant, tout autour de la porte
    for P in([(230,sol),(214,sol-300),(238,sol-620),(222,sol-900),(300,sol-1010),(470,sol-1040),(640,sol-1022)],[(240,sol-500),(180,sol-640),(150,sol-820)]): s.trait(P,"#6d5140",9)
    for u,v,g in((222,sol-150,40),(208,sol-300,52),(238,sol-450,46),(226,sol-600,60),(182,sol-700,56),(224,sol-800,66),(160,sol-850,58),(232,sol-930,72),(310,sol-1000,70),(400,sol-1030,62),(490,sol-1046,58),(580,sol-1032,52),(660,sol-1016,42)): s.feuillage(u,v,g,VERTS,n=.75,trait_=.15,fleurs=(["#f3a7b0","#f8c4c0","#ec8d9c","#fff1e2"],g/5,11.5))
    for u,g,c in((800,46,["#fff8ea","#f3e3a0"]),(1610,54,["#b9a3da","#d6c6ee"])):      # deux pots
        s.forme([(u-46,sol-88),(u-34,sol+8),(u+34,sol+8),(u+46,sol-88)],"#c4714d"); s.forme([(u+12,sol-88),(u+10,sol+8),(u+34,sol+8),(u+46,sol-88)],"#9c5440"); s.forme([(u-52,sol-104),(u-52,sol-82),(u+52,sol-82),(u+52,sol-104)],"#dd8d65"); s.feuillage(u,sol-138,g+14,VERTS,n=.8,trait_=.15,fleurs=(c,16,9.5))
    s.herbes(820,1750,sol+8,46,VERTS,300,e=1.8); s.herbes(40,232,sol+8,50,VERTS,120,e=1.8)
    s.a[sol*2+34:]=0
    s.ecrit("maison",couches=((7,7,.85,.04,.02,.015,.05),(3.6,6,.75,.03,.02,.015,.05)))
    # le battant de la chatière, à part ; il se balance
    b=Toile(196,220,tourne=False,graine=2); P=[(10,214)]+[(98-math.cos(t)*86,78-math.sin(t)*62) for t in np.linspace(0,math.pi,22)]+[(184,214)]; b.forme(P,"#e9a05c"); b.forme([(20,206)]+[(98-math.cos(t)*76,80-math.sin(t)*54) for t in np.linspace(0,math.pi,22)]+[(176,206)],"#f6c07c")
    [b.dab(98+x,128+y,rx,ry,a,"#c97a3e") for x,y,rx,ry,a in((0,12,25,20,0),(-29,-9,9,12,-24),(-11,-24,9,13,-6),(11,-24,9,13,6),(29,-9,9,12,24))]; b.ecrit("battant",couches=((5,6,.8,.05,.02,.02,.05),),taille=None)
def dedans():      # l'intérieur, derrière les carreaux : un mur chaud, une lampe, un rideau
    s=Toile(480,540,tourne=False,graine=50); r=s.r; s.forme([(0,0),(0,540),(480,540),(480,0)],"#d99a5e")
    for q in range(420): u,v=r.uniform(0,480),r.uniform(0,540); d=math.hypot(u-330,(v-230)*.9)/330; s.dab(u,v,r.uniform(20,60),r.uniform(8,20),r.uniform(-30,30),rampe(["#ffe9ae","#f9c878","#e29f5c","#b56f4a","#7f4a44"],np.clip(d+r.normal()*.05,0,1)))
    s.forme([(300,300),(322,190),(368,190),(392,300)],"#fff3cf"); s.trait([(346,300),(346,470)],"#6d4a3c",9); s.forme([(60,420),(60,440),(250,440),(250,420)],"#7a4a38"); [s.forme([(70+i*22,420),(70+i*22,420-h),(70+i*22+18,420-h),(70+i*22+18,420)],c) for i,(h,c) in enumerate(((74,"#b2473a"),(88,"#3f6f73"),(66,"#e0b35a"),(82,"#7a5b86"),(92,"#c9764a"),(70,"#4f7a55"),(84,"#d8c39a")))]
    for x0,k in((0,1),(480,-1)):
        for j in range(5): a=x0+k*j*20; s.forme([(a,0),(a+k*22,0),(a+k*(20-j*2),540),(a-k*j*3,540)],rampe(["#f6e2cb","#e5bfa4","#fbeedb"],(j%3)/2))
    s.ecrit("dedans")
def cache():      # la touffe devant la porte : ils passent derrière avant d'entrer
    s=Toile(300,170,tourne=False,graine=61); r=s.r; s.herbes(26,274,150,66,VERTS,70,e=2.2,pente=.4)
    for u,g in((66,30),(104,40),(150,46),(196,38),(236,28)): s.feuillage(u,132-g*.35,g,VERTS,n=.6,trait_=.17,fleurs=(["#fff8ea","#ffe9a8","#f3a7b0"],6,9))
    s.herbes(30,270,156,40,VERTS,80,e=2.0,pente=.5); s.ecrit("cache")
if __name__=="__main__":
    import concurrent.futures as F; q=sys.argv[1:] or ["lointain","milieu","pres","devant","nuages","maison","dedans","cache"]
    with F.ProcessPoolExecutor(3) as E:
        for f in [E.submit(globals()[n]) for n in q]: f.result()
