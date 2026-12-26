# Les matières du quartier, dessinées puis repeintes à la gouache par ../piece/pinceau.py. Elles se répètent sans couture.
# python3 matieres.py paves|dalles|terre|herbe|terreau|pierre|tuiles|bois|crepi|ecorce|feuilles|plantes|ciel|eau
# L'opacité des sols et des murs garde le relief (0 creux, 1 bosse) : le jeu s'en sert pour mêler deux sols et pour les ombres fines.
import sys,os,math,time,numpy as np,cv2; W=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,W+"../piece")
from pinceau import peint; from jardin import h,fondu,houppe,bosse; from scipy.spatial import cKDTree
D=W+"../../decor/quartier/"; os.makedirs(D,exist_ok=True); t0=time.time(); S=1024
def range_(nom,a): a=(np.clip(a,0,1)*255+.5).astype(np.uint8); a=a[...,[2,1,0]+([3] if a.shape[2]==4 else [])]; cv2.imwrite(D+nom,a,[cv2.IMWRITE_PNG_COMPRESSION,8] if nom.endswith("png") else [cv2.IMWRITE_JPEG_QUALITY,93]); print(nom,a.shape,os.path.getsize(D+nom)//1024,"Ko",round(time.time()-t0),"s",flush=True)
def bruit(rng,H,L,s,a=1.):      # un nuage doux qui se répète
    k=max(1,int(s/3)); g=rng.normal(size=(max(4,H//k),max(4,L//k))).astype(np.float32); p=int(12); g=cv2.GaussianBlur(np.pad(g,p,mode="wrap"),(0,0),max(1.,s/k))[p:-p,p:-p]; g=cv2.resize(np.pad(g,2,mode="wrap"),None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC)[2*k:-2*k,2*k:-2*k]; g=cv2.resize(g,(L,H)) if g.shape!=(H,L) else g; return g/g.std()*a
def boucle(im,num,couches,ang=None,**k):
    D_=128; p=lambda a:np.pad(a,((D_,D_),(D_,D_))+((0,0),)*(a.ndim-2),mode="wrap"); return np.clip(peint(p(im.astype(np.float32)),p(num),couches,p(ang) if ang is not None else None,**k)[D_:-D_,D_:-D_],0,1)
FIN=[(14,3.4,1,0,.05,.05,.035),(7,3.4,.95,.05,.06,.05,.045),(3.6,3.,.95,.10,.05,.04,.03)]
def pierres(rng,nx,ny,jeu,decale=0.,penche=0.):      # des pierres serrées : numéro, distance au joint (points)
    X,Y=np.meshgrid(np.arange(nx),np.arange(ny)); P=np.stack([(X+(Y%2)*decale+.5)/nx,(Y+.5)/ny],-1).reshape(-1,2)+rng.normal(0,jeu,(nx*ny,2))/(nx,ny); P%=1; e=np.array((1.,1.)); Q=np.vstack([P+(i,j) for i in(-1,0,1) for j in(-1,0,1)]); yy,xx=np.mgrid[0:S,0:S]; g=np.stack([(xx+.5)/S+bruit(rng,S,S,26,.0035),(yy+.5)/S+bruit(rng,S,S,26,.0035)],-1); r=nx/ny; T=cKDTree(Q*(1,1/r)); d,i=T.query(g*(1,1/r),k=2,workers=-1); a,b=Q[i[...,0]]*(1,1/r),Q[i[...,1]]*(1,1/r); m=np.linalg.norm(b-a,axis=-1); j=(d[...,1]**2-d[...,0]**2)/(2*np.maximum(m,1e-6))*S; ct=(g*(1,1/r)-a)*S; return i[...,0]%len(P),j.astype(np.float32),ct.astype(np.float32),len(P)
def dalles_(rng,n,tons,joint,large,rond,sombre=.80):      # couleur de chaque pierre, bord clair côté soleil, bord froid de l'autre
    num,j,ct,k=n; t=np.array([h(tons[i]) for i in rng.integers(0,len(tons),k)])*rng.uniform(.93,1.06,(k,1)); im=t[num].astype(np.float32); u=ct/np.maximum(np.linalg.norm(ct,axis=-1,keepdims=True),1); cote=-(u[...,0]*.46+u[...,1]*.88); b=np.clip(1-(j-large)/rond,0,1); im=im*(1+.20*np.clip(cote,0,1)*b+0*b)[...,None]; im=fondu(im,im*np.array((.72,.70,.92),np.float32),np.clip(-cote,0,1)*b*.85); m=np.clip((j-large)/2.2+.5,0,1); r=np.clip((j-large)/rond,0,1)**.5
    return fondu(np.ones_like(im)*joint,im,m),np.where(m>.5,num,k).astype(np.int32),r*m
q=sys.argv[1]; rng=np.random.default_rng(sum(map(ord,q)))
if q=="paves":      # 2 m de côté
    n=pierres(rng,15,15,.13,.5); g=bruit(rng,S,S,40); joint=fondu(np.ones((S,S,3),np.float32)*h("#8B7566"),h("#7F9A4E"),np.clip(g*.8-.3,0,1)); im,num,r=dalles_(rng,n,("#E0C6A8","#D3B49A","#EAD6B6","#C6A893","#D9C0AE","#CDB59F","#E6C9A0"),joint,3.2,15); im*=(1+bruit(rng,S,S,18,.03))[...,None]
    range_("paves.png",np.dstack([boucle(im,num,FIN,graine=2,vague=.6),r]))
elif q=="dalles":      # 3 m de côté
    n=pierres(rng,6,6,.20,.5); g=bruit(rng,S,S,40); joint=fondu(np.ones((S,S,3),np.float32)*h("#94806E"),h("#86A552"),np.clip(g*.9-.1,0,1)); im,num,r=dalles_(rng,n,("#F1DFC0","#E8D0AE","#F5E8CF","#DEC4A6","#EAD8C4"),joint,3.4,13); im*=(1+bruit(rng,S,S,60,.03)+bruit(rng,S,S,12,.018))[...,None]
    range_("dalles.png",np.dstack([boucle(im,num,FIN,graine=3,vague=.6),r]))
elif q=="pierre":      # un mur de pierres sèches, 2 m de côté
    n=pierres(rng,8,13,.21,.5); g=bruit(rng,S,S,50); joint=fondu(np.ones((S,S,3),np.float32)*h("#8A7364"),h("#6F8A4C"),np.clip(g-.7,0,1)); im,num,r=dalles_(rng,n,("#E3CBA6","#D2B692","#EEDBB9","#C3A78E","#DCC4AC","#CBB08A","#B99F8E"),joint,3.4,16); mousse=np.clip(bruit(rng,S,S,34)-1.15,0,1)*(r>.2); im=fondu(im,h("#93AC55"),mousse*.8); im*=(1+bruit(rng,S,S,14,.03))[...,None]
    range_("pierre.png",np.dstack([boucle(im,num,FIN,graine=4,vague=.4),r]))
elif q in("terre","terreau"):      # 2 m de côté : le sol battu, ses petits cailloux ; le terreau, ses feuilles mortes
    c=("#DDBE8E","#E9D1A3","#C9A677") if q=="terre" else ("#7A5641","#8E674B","#5F4236"); im=fondu(fondu(np.ones((S,S,3),np.float32)*h(c[0]),h(c[1]),np.clip(bruit(rng,S,S,46)*.6,0,1)),h(c[2]),np.clip(bruit(rng,S,S,30)*.6-.25,0,1)); r=.45+.12*bruit(rng,S,S,20); k=0; num=np.zeros((S,S),np.int32)
    def pose(x,y,rx,ry,a,co,haut):
        global k; k+=1
        for dx in(-S,0,S):
            for dy in(-S,0,S):
                if -40<x+dx<S+40 and -40<y+dy<S+40:
                    cv2.ellipse(im,(int((x+dx+2)*16),int((y+dy+3)*16)),(int(rx*17),int(ry*17)),a,0,360,(im[int(y)%S,int(x)%S]*np.array((.66,.62,.78),np.float32)).tolist(),-1,cv2.LINE_AA,4); cv2.ellipse(im,(int((x+dx)*16),int((y+dy)*16)),(int(rx*16),int(ry*16)),a,0,360,co.tolist(),-1,cv2.LINE_AA,4); cv2.ellipse(num,(int((x+dx)*16),int((y+dy)*16)),(int(rx*16),int(ry*16)),a,0,360,k,-1,cv2.LINE_8,4); g=np.zeros((S,S),np.float32); 
                    if haut: cv2.ellipse(r_,(int((x+dx)*16),int((y+dy)*16)),(int(rx*16),int(ry*16)),a,0,360,haut,-1,cv2.LINE_AA,4)
    r_=r.astype(np.float32).copy()
    if q=="terre":
        for i in range(300): s=rng.uniform(1.6,5.2)*(1.35 if i%23==0 else 1); pose(rng.uniform(0,S),rng.uniform(0,S),s*rng.uniform(1,1.5),s,rng.uniform(0,180),h(("#E9D6B2","#CDAF88","#BC9F80","#EBDBBD","#D8BA96")[rng.integers(5)]),.9)
        for i in range(11):      # quelques feuilles tombées, en pointe aux deux bouts, avec leur nervure
            s=rng.uniform(9,14); x,y=rng.uniform(40,S-40,2); a=rng.uniform(0,6.3); t=np.linspace(-1,1,13); w=(1-t*t)*.36*(1-.25*t); z=np.r_[np.c_[t,w],np.c_[t,-w][::-1]]*s*1.5; z=z@np.array(((np.cos(a),np.sin(a)),(-np.sin(a),np.cos(a)))); k+=1; co=h(("#CF8A45","#B26C38","#D9A94E")[rng.integers(3)]); f=lambda d:((z+(x+d,y+d*1.4))*16).round().astype(np.int32)
            cv2.fillPoly(im,[f(2)],(im[int(y),int(x)]*np.array((.66,.62,.78),np.float32)).tolist(),cv2.LINE_AA,4); cv2.fillPoly(im,[f(0)],co.tolist(),cv2.LINE_AA,4); cv2.fillPoly(num,[f(0)],k,cv2.LINE_8,4); cv2.fillPoly(r_,[f(0)],.8,cv2.LINE_AA,4); cv2.line(im,tuple(int(v) for v in f(0)[0]),tuple(int(v) for v in f(0)[12]),(co*.72).tolist(),1,cv2.LINE_AA,4)
    else:
        for i in range(120): s=rng.uniform(6,15); pose(rng.uniform(0,S),rng.uniform(0,S),s*1.5,s*.6,rng.uniform(0,180),h(("#B06A35","#D08F42","#8C5232","#A9803F","#6E8A45")[rng.integers(5)]),.8)
    range_(q+".png",np.dstack([boucle(im,num,FIN,graine=5,vague=.8),np.clip(r_,0,1)]))
elif q=="herbe":      # 2,5 m de côté, vue de dessus : des brins couchés en tous sens
    im=fondu(np.ones((S,S,3),np.float32)*h("#7FAE48"),h("#5E9742"),np.clip(bruit(rng,S,S,60)*.6,0,1)); im=fondu(im,h("#A9C757"),np.clip(bruit(rng,S,S,44)*.6-.1,0,1)); r=np.full((S,S),.4,np.float32); n=9000; X,Y=rng.uniform(0,S,n),rng.uniform(0,S,n); f=bruit(rng,S,S,70)
    for i in range(n):
        a=f[int(Y[i]),int(X[i])]*1.1+rng.normal(0,.5)-math.pi/2; l=rng.uniform(16,40); z=i/n; c=h("#4F8A3E")*(1-z)+h(("#C4D665","#93BF4E","#DCE07C","#7DB24A")[rng.integers(4)])*z
        for dx in(-S,0,S):
            for dy in(-S,0,S):
                x,y=X[i]+dx,Y[i]+dy
                if -45<x<S+45 and -45<y<S+45: p=np.array(((x-1.7,y),(x+1.7,y),(x+l*math.cos(a),y+l*math.sin(a)))); cv2.fillConvexPoly(im,(p*16).astype(np.int32),c.tolist(),cv2.LINE_AA,4); cv2.fillConvexPoly(r,(p*16).astype(np.int32),float(.3+.6*z),cv2.LINE_AA,4)
    range_("herbe.png",np.dstack([boucle(im,np.zeros((S,S),np.int32),[(12,3.4,1,0,.05,.05,.035),(5,3.6,.9,.07,.05,.05,.04),(2.6,3.4,.9,.13,.04,.03,.03)],graine=6,vague=.9),r]))
elif q=="tuiles":      # 2 m de côté : neuf rangs de tuiles rondes
    nx,ny=9,9; y,x=np.mgrid[0:S,0:S].astype(np.float32); x+=bruit(rng,S,S,50,2.); y+=bruit(rng,S,S,50,2.); pw,ph=S/nx,S/ny; tons=[h(c) for c in("#D9704A","#C95F42","#E58A5A","#B85540","#DD7F4E","#CF6C50","#E9A06A")]; im=np.zeros((S,S,3),np.float32); num=np.zeros((S,S),np.int32); r=np.zeros((S,S),np.float32); T=np.array([tons[i] for i in rng.integers(0,7,nx*ny)])*rng.uniform(.93,1.06,(nx*ny,1))
    q_=np.floor(y/ph).astype(int); fy=y/ph-q_; fx=x/pw; dec=(q_%2)*0.; c=np.floor(fx+dec).astype(int); u=fx+dec-c; num=(q_%ny)*nx+c%nx; im=T[num].astype(np.float32); dos=np.sin(np.pi*np.clip(u,0,1)); r=dos**.6*(.55+.45*fy); im*=(.72+.36*dos)[...,None]; im=fondu(im,im*np.array((.55,.50,.72),np.float32),np.clip(1-fy/.20,0,1)*.9); im=fondu(im,np.minimum(im*1.25+.04,1),np.clip((fy-.86)/.08,0,1)*dos*.7); im=fondu(im,h("#5E3B3A"),np.clip(1-dos/.22,0,1)*.7); im=fondu(im,h("#A7B263"),np.clip(bruit(rng,S,S,30)-1.4,0,1)*.7)
    range_("tuiles.png",np.dstack([boucle(im,num,FIN,np.full((S,S),1.57,np.float32),graine=7,vague=.15),np.clip(r,0,1)]))
elif q=="bois":      # 1 m de côté : sept planches debout, presque blanches (le jeu les teinte)
    n=7; y,x=np.mgrid[0:S,0:S].astype(np.float32); x+=bruit(rng,S,S,120,1.6); pw=S/n; c=np.floor(x/pw).astype(int)%n; u=x/pw-np.floor(x/pw); T=rng.uniform(.80,.96,n); v=cv2.resize(rng.normal(size=(24,300)).astype(np.float32),(S,S),interpolation=cv2.INTER_CUBIC); v=(v+np.roll(v,S//2,0))*.5; im=(T[c]*(1+.055*v))[...,None]*np.array((1.,.975,.94),np.float32); b=np.minimum(u,1-u)*pw; im=fondu(im,np.minimum(im*1.12,1),np.clip(1-abs(b-6)/4,0,1)*(u<.5)*.6); im=fondu(im,np.array((.33,.27,.34),np.float32),np.clip(1.4-b/2.6,0,1)*.85); r=np.clip(b/7,0,1)
    range_("bois.png",np.dstack([boucle(im,c.astype(np.int32),FIN,np.full((S,S),1.57,np.float32),graine=8,vague=.06),r]))
elif q=="crepi":      # 3 m de côté, clair : le jeu le teinte
    im=np.ones((S,S,3),np.float32)*.90*np.array((1,.992,.975)); im=im*(1+bruit(rng,S,S,90,.030)+bruit(rng,S,S,26,.018))[...,None]; im=fondu(im,np.array((.80,.76,.78),np.float32),np.clip(bruit(rng,S,S,60)-1.2,0,1)*.5); r=np.full((S,S),.8,np.float32)
    range_("crepi.png",np.dstack([boucle(im,np.zeros((S,S),np.int32),[(30,3.4,1,0,.05,.035,.04),(15,3.4,.9,.02,.045,.03,.04),(6,3.4,.85,.05,.04,.02,.03)],np.full((S,S),.8,np.float32),graine=9,vague=1.),r]))
elif q=="ecorce":      # 1 m de côté
    y,x=np.mgrid[0:S,0:S].astype(np.float32); v=bruit(rng,S,S,30); g=np.pad(rng.normal(size=(16,64)).astype(np.float32),4,mode="wrap"); g=cv2.resize(g,None,fx=16,fy=64,interpolation=cv2.INTER_CUBIC)[256:-256,64:-64]; r=np.clip(.5+.35*g+.1*v,0,1); im=fondu(fondu(np.ones((S,S,3),np.float32)*h("#8A6450"),h("#C49A74"),np.clip(r*1.7-.75,0,1)),h("#4C3540"),np.clip(.42-r,0,1)*2.6); im=fondu(im,h("#8FA455"),np.clip(bruit(rng,S,S,60)-.9,0,1)*.7)
    range_("ecorce.png",np.dstack([boucle(im,np.zeros((S,S),np.int32),FIN,np.full((S,S),1.57,np.float32),graine=10,vague=.2),r]))
elif q=="feuilles":      # quatre touffes : grandes feuilles, petites feuilles, fleurs de cerisier, feuilles et pommes. rouge = ton (0 ombre, 1 lumière), vert = fleur ou fruit
    N=1024; out=np.zeros((2*N,2*N,3),np.float32)
    def feuille(im,x,y,a,l,w,ton,al=1.):
        t=np.linspace(0,1,9); e=np.sin(np.pi*t**.8)*w; c,s=math.cos(a),math.sin(a); p=np.r_[np.c_[t*l,e],np.c_[t[::-1]*l,-e[::-1]]]; q=np.c_[x+p[:,0]*c-p[:,1]*s,y+p[:,0]*s+p[:,1]*c]; cv2.fillPoly(im,[(q*16).astype(np.int32)],(ton,0,al),cv2.LINE_AA,4); m=np.r_[np.c_[t*l,0*t],np.c_[t[::-1]*l,-e[::-1]]]; q=np.c_[x+m[:,0]*c-m[:,1]*s,y+m[:,0]*s+m[:,1]*c]; cv2.fillPoly(im,[(q*16).astype(np.int32)],(max(ton-.10,0),0,al),cv2.LINE_AA,4)
    for k in range(4):
        im=np.zeros((N,N,3),np.float32); n=(240,620,300,260)[k]; L=(120,62,92,104)[k]
        for i in range(n):
            z=i/n; q_=math.sqrt(rng.random())*(1.0-.30*z); a=rng.uniform(0,2*math.pi); R=N*.5-L*1.02; x,y=N/2+math.cos(a)*q_*R,N/2+math.sin(a)*q_*R; b=a+rng.normal(0,.75); ton=np.clip(.16+.62*z+rng.normal(0,.09)-.10*(y-N/2)/(N/2),.02,.98); l=L*rng.uniform(.75,1.15); feuille(im,x-math.cos(b)*l*.35,y-math.sin(b)*l*.35,b,l,l*rng.uniform(.22,.32),float(ton))
            if k==2 and i>90 and i%3!=0:
                s=rng.uniform(19,27); t_=float(np.clip(.45+.5*z+rng.normal(0,.06),0,1))
                for p in range(5): w=a+p*2*math.pi/5; cv2.ellipse(im,(int((x+math.cos(w)*s*.62)*16),int((y+math.sin(w)*s*.62)*16)),(int(s*.62*16),int(s*.46*16)),math.degrees(w),0,360,(t_,1,1),-1,cv2.LINE_AA,4)
                cv2.circle(im,(int(x*16),int(y*16)),int(s*.24*16),(max(t_-.35,0),1,1),-1,cv2.LINE_AA,4)
            if k==3 and i in(150,185,215,240,252): s=36; cv2.circle(im,(int(x*16),int(y*16)),s*16,(.45,1,1),-1,cv2.LINE_AA,4); cv2.circle(im,(int((x-9)*16),int((y-11)*16)),17*16,(.80,1,1),-1,cv2.LINE_AA,4)
        out[(k//2)*N:(k//2+1)*N,(k%2)*N:(k%2+1)*N]=im
    al=out[...,2]; plein=al>.5; from scipy.ndimage import distance_transform_edt as dist; i=dist(~plein,return_distances=False,return_indices=True); c=out[i[0],i[1]]; ray=cv2.GaussianBlur(rng.normal(size=al.shape).astype(np.float32),(0,0),sigmaX=9,sigmaY=2.2); c[...,0]=np.clip(c[...,0]+ray/ray.std()*.022,0,1); a=cv2.resize(np.dstack([c[...,0],c[...,1],np.zeros_like(al),al]),(1024,1024),interpolation=cv2.INTER_AREA); range_("feuilles.png",a)
elif q=="plantes":      # huit cases en haut (brins et fleurs des prés), huit en bas (grandes plantes) ; chaque case 256 x 512
    N=2; w,hh=256*N,512*N; out=np.zeros((2*hh,8*w,4),np.float32)
    def brin(im,x,l,p,e,c,c2,bas=None):      # une tige qui se courbe
        y0=(bas or hh-2); t=np.linspace(0,1,10); p=float(np.clip(x+p*l,.10*w,.90*w)-x)/l; X=x+p*l*t**1.8; Y=y0-l*t*(1-.10*abs(p)*t); E=e*(1-t)**.7*.5+.6
        for i in range(9): m=t[i]; co=c*(1-m)+c2*m; q=np.array(((X[i]-E[i],Y[i]),(X[i]+E[i],Y[i]),(X[i+1]+E[i+1],Y[i+1]),(X[i+1]-E[i+1],Y[i+1]))); cv2.fillConvexPoly(im,(q*16).astype(np.int32),(*co.tolist(),1.),cv2.LINE_AA,4)
        return X[-1],Y[-1]
    G=[h(c) for c in("#3F7A3C","#5B9640","#8FBC4C","#C6D968","#E6E890")]
    def touffe(im,n,l0,l1,e=9.,x0=.18,x1=.82):
        for i in range(n): z=i/n; l=rng.uniform(l0,l1)*(1-.35*z); k=rng.integers(1,4); brin(im,rng.uniform(x0,x1)*w,l,rng.normal(0,.28),e*rng.uniform(.7,1.3)*N/2,G[0]*(1-z)+G[1]*z,G[k]*(1-z)+G[k+1]*z)
    def petales(im,x,y,n,r,l,c,coeur,rc,ap=.75,a0=0.):
        for i in range(n): a=a0+i*2*math.pi/n+rng.normal(0,.05); co=np.clip(c*rng.uniform(.88,1.06),0,1); cv2.ellipse(im,(int((x+math.cos(a)*r*.6)*16),int((y+math.sin(a)*r*.6*ap)*16)),(int(r*.52*16),int(l*16)),math.degrees(math.atan2(math.sin(a)*ap,math.cos(a))),0,360,(*co.tolist(),1.),-1,cv2.LINE_AA,4)
        cv2.ellipse(im,(int(x*16),int(y*16)),(int(rc*16),int(rc*ap*16)),0,0,360,(*coeur.tolist(),1.),-1,cv2.LINE_AA,4); cv2.ellipse(im,(int((x-rc*.25)*16),int((y-rc*.3)*16)),(int(rc*.5*16),int(rc*.4*16)),0,0,360,(*np.minimum(coeur*1.3+.05,1).tolist(),1.),-1,cv2.LINE_AA,4)
    def feuillu(im,n,y0,y1,r,tons,x0=.2,x1=.8):
        for i in range(n): z=i/n; x,y=rng.uniform(x0,x1)*w,y1+(y0-y1)*rng.random(); a=rng.uniform(0,360); c=h(tons[min(int(z*len(tons)),len(tons)-1)])*rng.uniform(.92,1.06); cv2.ellipse(im,(int(x*16),int(y*16)),(int(r*rng.uniform(.8,1.2)*16),int(r*.5*16)),a,0,360,(*np.clip(c,0,1).tolist(),1.),-1,cv2.LINE_AA,4)
    for k in range(16):
        im=np.zeros((hh,w,4),np.float32); V=("#3F7A3C","#5B9640","#8FBC4C","#C6D968")
        if k<3: touffe(im,(46,34,26)[k],hh*.35,hh*(.62,.80,.95)[k],(11,9,8)[k])
        elif k==3:      # pâquerettes
            touffe(im,24,hh*.2,hh*.42)
            for i in range(6): x,y=brin(im,w*(.2+.12*i),hh*rng.uniform(.38,.72),rng.normal(0,.12),6,G[1],G[2]); petales(im,x,y,12,30,9,h("#FFF8E8"),h("#F4B92F"),12)
        elif k==4:      # coquelicots
            touffe(im,24,hh*.25,hh*.5)
            for i in range(4): x,y=brin(im,w*(.24+.17*i),hh*rng.uniform(.5,.84),rng.normal(0,.12),6,G[1],G[2]); petales(im,x,y,5,44,28,h("#E8462F"),h("#3B2530"),11,.7,rng.uniform(0,6)); petales(im,x,y+4,3,26,18,h("#F56A48"),h("#3B2530"),10,.7,1.)
        elif k==5:      # lavande
            for i in range(16):
                x,y=brin(im,w*rng.uniform(.25,.75),hh*rng.uniform(.5,.92),rng.normal(0,.22),6,h("#6E8F6A"),h("#8FAA78"))
                for j in range(11): v=j/11; cv2.ellipse(im,(int((x+rng.normal(0,4))*16),int((y+v*hh*.17)*16)),(int(11*(.6+.6*v)*16),int(9*16)),float(rng.uniform(-40,40)),0,360,(*(h(("#8A78C8","#A794DC","#7060B0","#C2B0EC")[rng.integers(4)])).tolist(),1.),-1,cv2.LINE_AA,4)
        elif k==6:      # boutons d'or et bleuets
            touffe(im,26,hh*.2,hh*.5)
            for i in range(7): x,y=brin(im,w*(.16+.11*i),hh*rng.uniform(.35,.74),rng.normal(0,.14),5,G[1],G[2]); petales(im,x,y,*((6,20,10,h("#F7CE3A"),h("#E39A25"),8) if i%2 else (9,27,8,h("#5E7FD8"),h("#3E4FA0"),9)))
        elif k==7:      # feuilles mortes au sol et petites pousses
            touffe(im,12,hh*.12,hh*.3,8); feuillu(im,26,hh*.97,hh*.86,19,("#B9672F","#D88A3C","#E2B04A","#8C5232"))
        elif k==8:      # tournesol
            x,y=brin(im,w*.5,hh*.80,.05,17,G[0],G[1]); feuillu(im,9,hh*.9,hh*.45,58,V[:3],.28,.72); petales(im,x,y,18,100,17,h("#F0A62B"),h("#5B3A2A"),50,.95,.1); petales(im,x,y,16,82,15,h("#FBCB45"),h("#6B4530"),46,.95,.3)
        elif k==9:      # roses trémières
            for u,l,co in((.32,.92,"#E77A9A"),(.62,.82,"#F6C3A8"),(.80,.66,"#D9506A")):
                x,y=brin(im,w*u,hh*l,rng.normal(0,.03),10,G[0],G[2])
                for j in range(9): v=j/9; yy=y+v*hh*l*.62; petales(im,x+(-1)**j*22*v+rng.normal(0,4),yy,6,14+30*v,10+15*v,h(co),h("#F9E08A"),4+7*v)
            feuillu(im,20,hh*.97,hh*.70,44,V,.18,.86)
        elif k==10: feuillu(im,60,hh*.96,hh*.62,46,("#3F7A3C","#6FA843","#A5CC57","#D3E67E"),.2,.8)      # salade
        elif k==11:      # fanes de carottes
            for i in range(40): brin(im,w*rng.uniform(.42,.58),hh*rng.uniform(.3,.6),rng.normal(0,.6),7,G[1],G[3])
        elif k==12:      # tomates sur leur tuteur
            brin(im,w*.5,hh*.94,0,12,h("#A47C55"),h("#C49A6C")); feuillu(im,70,hh*.97,hh*.12,42,V,.22,.78)
            for i in range(9): x,y=rng.uniform(.26,.74)*w,rng.uniform(.25,.85)*hh; cv2.circle(im,(int(x*16),int(y*16)),26*16,(*h("#D8432E").tolist(),1.),-1,cv2.LINE_AA,4); cv2.circle(im,(int((x-8)*16),int((y-9)*16)),10*16,(*h("#F58A62").tolist(),1.),-1,cv2.LINE_AA,4)
        elif k==13: touffe(im,60,hh*.5,hh*.97,13,.3,.7)      # roseaux
        elif k==14:      # herbe à chat : menthe aux épis pâles
            feuillu(im,90,hh*.97,hh*.38,34,("#4E7F5A","#79A878","#A5C99A","#CFE3BE"),.16,.84)
            for i in range(8): x,y=brin(im,w*(.2+.085*i),hh*rng.uniform(.62,.86),rng.normal(0,.08),7,h("#79A878"),h("#A5C99A")); [cv2.ellipse(im,(int((x+rng.normal(0,5))*16),int((y+j*13)*16)),(13*16,9*16),0,0,360,(*h(("#E6DCF6","#C9B7EA","#F5F0FC")[j%3]).tolist(),1.),-1,cv2.LINE_AA,4) for j in range(9)]
        else:      # géranium des pots
            feuillu(im,70,hh*.97,hh*.55,36,V,.16,.84)
            for i in range(9): x,y=rng.uniform(.2,.8)*w,rng.uniform(.42,.75)*hh; [petales(im,x+rng.normal(0,18),y+rng.normal(0,13),5,17,9,h(("#E5483C","#F0705A","#D93A4C")[rng.integers(3)]),h("#F9D08A"),3) for _ in range(9)]
        out[(k//8)*hh:(k//8+1)*hh,(k%8)*w:(k%8+1)*w]=im
    al=out[...,3]; plein=al>.5; from scipy.ndimage import distance_transform_edt as dist; i=dist(~plein,return_distances=False,return_indices=True); c=out[i[0],i[1],:3]; ray=cv2.GaussianBlur(rng.normal(size=al.shape).astype(np.float32),(0,0),sigmaX=2.,sigmaY=9.); c=c*(1+.05*ray/ray.std())[...,None]; range_("plantes.png",cv2.resize(np.dstack([c,al]).astype(np.float32),(2048,1024),interpolation=cv2.INTER_AREA))
elif q=="ciel":      # tout l'horizon : 360° sur 5120 points, de 6° sous l'horizon à 56° au-dessus ; ciel matin|jour|soir|nuit : la même vue à un autre moment, en plus petit
    from jardin import HEURES; M=sys.argv[2] if len(sys.argv)>2 else "or"; tt=HEURES[M]["ton"]; c_={"or":("#4FA3D8","#BFE0DC","#FFE4AE","#F6C9B8","#FFF3CC"),"matin":("#86BFE2","#D3E8E6","#FFDCC4","#F9D2CE","#FFF2DE"),"jour":("#3A96D8","#A4D9EE","#E6F4EE","#DDEFF2","#FFFFF2"),"soir":("#2C3A86","#9A80C0","#FF9E78","#E597A8","#FFB884"),"nuit":("#0B1638","#22376C","#3F5A90","#34508A","#7F9AD2")}[M]
    L,H=5120,1024; P=512; y,x=np.mgrid[0:H,0:L+2*P].astype(np.float32); x-=P; EL=lambda e:(56-e)/62*H; HOR=EL(0); im=fondu(h(c_[0]),h(c_[1]),np.clip(y/HOR,0,1)**.95); az=x/L*360-180; s=np.exp(-((az+27.5+360)%360/70)**2)+np.exp(-((360-(az+27.5+360)%360)/70)**2); s=np.clip(s,0,1)      # azimut 0 = nord (-z), positif vers l'est ; soleil à 27,5° vers l'ouest
    im=fondu(im,h(c_[2]),np.clip((y/HOR-.35)/.65,0,1)**1.2*(.45+.5*s)); im=fondu(im,h(c_[3]),np.clip((y/HOR-.62)/.38,0,1)**1.5*(1-s)*.55); sx,sy=(180-27.5)/360*L,EL(28); d=np.hypot(x-sx,(y-sy)*.86); im=fondu(im,h(c_[4]),np.exp(-(d/210)**1.1)*.95)
    xi=lambda a:P+a*L
    N_=[h(c) for c in("#C9A9BE","#E3B9B4","#F2CDB6","#FBE3C6","#FFF3DC","#FFFAEE")] if M=="or" else [h(HEURES[M]["nues"][0])*(1-t)*(.86+.14*min(t*3,1))+h(HEURES[M]["nues"][1])*t for t in(0,.2,.42,.64,.84,1.)]; pris_=[]
    for i in range(200):      # nuages : des lobes ronds, le ventre plat et rosé, la joue claire tournée vers le soleil
        cx,cy=rng.random(),EL(rng.uniform(8,46)); e=(1.55-1.05*cy/HOR)*rng.uniform(.75,1.35)
        if any(abs((cx-u+.5)%1-.5)*L<150*(e+w) and abs(cy-v)<62*(e+w) for u,v,w in pris_) or len(pris_)>19: continue
        pris_.append((cx,cy,e)); vers=1. if ((180-27.5)/360-cx+.5)%1-.5>0 else -1.; g=np.random.default_rng(i); lobes=sorted([(g.normal(0,.55),g.uniform(.5,1.)) for _ in range(9)],key=lambda q:-q[1])
        for u,t in lobes:
            for o in(-L,0,L):
                px=xi(cx)+u*150*e+o; r=t*62*e*math.exp(-u*u*.7)
                if -200<px<L+2*P+200: houppe(im,np.random.default_rng(int(u*1e6)%9999),px,cy-r*.62,r*1.25,r*.8,N_,int(26+r*.4),(.24,.46),(vers*.45,-.85))
    X=np.arange(L+2*P)-P; tour=lambda amp,k0:sum(amp/(k+1)*np.sin(X/L*2*np.pi*(k0*(k+1)+k)+rng.uniform(0,6)) for k in range(4))
    for base,amp,k0,c1,c2 in((EL(5.6),26,3,"#8FB4CC","#C3D6CC"),(EL(3.8),20,5,"#7DAAA0","#BACB92"),(EL(2.0),14,7,"#6F9F5E","#C3CC68")): l=base+tour(amp,k0); m=np.clip(y-l[None],0,1); im=fondu(im,fondu(tt(h(c2)),tt(h(c1)),np.clip((y-l[None])/70,0,1)),m)
    for i in range(40):      # au loin : des toits, un clocher, des bosquets
        a=rng.random(); px,py=int(xi(a)),int(EL(rng.uniform(.4,2.2))); w=int(rng.uniform(20,42)); hh=int(w*.55); cv2.rectangle(im,(px,py-hh),(px+w,py+14),tt(h(("#F7E3C0","#EFC9A8","#F2D9B0")[i%3])).tolist(),-1); cv2.fillPoly(im,[np.array(((px-4,py-hh),(px+w*.5,py-hh-w*.42),(px+w+4,py-hh)),np.int32)],tt(h(("#D9694A","#C75B45")[i%2])).tolist(),cv2.LINE_AA)
    px,py=int(xi(.71)),int(EL(1)); cv2.rectangle(im,(px,py-92),(px+26,py),tt(h("#F3DDB6")).tolist(),-1); cv2.fillPoly(im,[np.array(((px-5,py-92),(px+13,py-150),(px+31,py-92)),np.int32)],tt(h("#6E7FA8")).tolist(),cv2.LINE_AA)
    V=[[tt(h(c)) for c in t] for t in(("#24504F","#3A7552","#5E9A4C","#97BB50","#D8D660","#FBEE92"),("#2C5E58","#4A8558","#7BAA54","#B4C75C","#EBD96A","#FFF2A6"))]
    for i in range(150): px,py=xi(rng.random()),EL(rng.uniform(-.8,1.6)); r=rng.uniform(26,64); houppe(im,rng,px,py-r*.35,r,r*rng.uniform(.6,.95),V[i%2],int(22+r*.35),(.22,.42))
    im[int(EL(-1.6)):]=fondu(im[int(EL(-1.6)):],tt(h("#7FA64C")),np.clip((y[int(EL(-1.6)):]-EL(-1.6))/30,0,1)); im=np.clip(im,0,1); a=im[:,:P]; im[:,L:L+P]=fondu(im[:,L:L+P],a,((np.arange(P)/P)[None]*np.ones((H,1))).astype(np.float32)); im=im[:,P-0:P+L] if False else im
    p=peint(im,np.zeros(im.shape[:2],np.int32),[(26,3.2,1,0,.03,.03,.03),(13,3.4,.95,.04,.045,.04,.035),(6.5,3.2,.95,.08,.05,.04,.035),(3.4,3.,.95,.15,.05,.03,.03)],np.full(im.shape[:2],.06,np.float32),graine=11,vague=.5); 
    if M in("soir","nuit"):      # les étoiles, la lune à la place du soleil, et au loin des fenêtres allumées
        e=np.random.default_rng(5); net=np.abs(p-cv2.GaussianBlur(p,(0,0),9)).max(-1)<.05
        def point(px,py,r,c,f): u,v=np.mgrid[max(0,int(py-r-2)):int(py+r+3),max(0,int(px-r-2)):int(px+r+3)]; k=(slice(u[0,0],u[-1,0]+1),slice(v[0,0],v[0,-1]+1)); g=p[k]; w=np.clip((r+.8-np.hypot(v[:g.shape[0],:g.shape[1]]-px,u[:g.shape[0],:g.shape[1]]-py))/1.4,0,1)*f; p[k]=g+(c-g)*w[...,None]
        for i in range(620 if M=="nuit" else 70):
            px,py=e.uniform(P+4,P+L-4),EL(e.uniform(7,56) if M=="nuit" else e.uniform(30,56)); f=e.uniform(.5,1.); r=float(e.choice((1.9,2.7,3.9),p=(.55,.33,.12))); g=p[int(py),int(px)]
            if net[int(py),int(px)] and g[2]>g[1]*1.15 and not(M=="nuit" and np.hypot(px-P-sx,py-sy)<170): point(px,py,r,h("#F4F6FF"),f)
        if M=="nuit": point(P+sx,sy,52,h("#FFF6DE"),1.); [point(P+sx+u,sy+v,r,h("#E4DAC2"),.8) for u,v,r in((-16,-9,10),(13,15,13),(18,-18,7),(-6,22,6))]
        for i in range(34): point(xi(e.random()),EL(e.uniform(.7,2.0)),float(e.uniform(2.6,3.8)),h("#FFC766"),.95)
    p=p[:,P:P+L]; range_("ciel.jpg",p) if M=="or" else range_("heures/ciel_%s.jpg"%M,cv2.resize(p,(3072,614),interpolation=cv2.INTER_AREA))
elif q=="eau":      # 2 m de côté : des rides peintes (rouge : clair, vert : sombre), le reste se calcule dans le jeu
    a,b=bruit(rng,S,S,30),bruit(rng,S,S,14); im=np.dstack([np.clip(1-abs(a)*3.2,0,1),np.clip(1-abs(b)*2.6,0,1),np.clip(.5+.2*bruit(rng,S,S,60),0,1)]); range_("eau.png",boucle(im,np.zeros((S,S),np.int32),[(8,3.6,1,0,.02,.02,.03),(4,3.4,.95,.06,.02,.02,.03)],np.zeros((S,S),np.float32),graine=12,vague=.3))
