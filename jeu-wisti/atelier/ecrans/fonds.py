# Les fonds des écrans : bandeaux à l'aquarelle, cartes rayées, page des affaires, jardin derrière « Sortir ».
import os,sys,numpy as np,cv2; ICI=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[ICI,ICI+"/../piece"]; T=ICI+"/../../textures/ui/"; rng=np.random.default_rng(11)
def rvb(h): return np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255
def ecrit(n,a): cv2.imwrite(T+n+".png",(np.clip(a[...,[2,1,0]+([3] if a.shape[2]==4 else [])],0,1)*255+rng.uniform(0,1,a.shape[:2])[...,None]).clip(0,255).astype(np.uint8)); print(n,a.shape)
def lisse(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def tache(H,W,s): n=cv2.GaussianBlur(rng.normal(size=(H,W)).astype(np.float32),(0,0),s); return n/n.std()
def patte(m,x,y,r,a,v):      # une empreinte dans l'aquarelle encore humide
    c,s=np.cos(a),np.sin(a); f=lambda u,w:(int(x+(u*c-w*s)*r),int(y+(u*s+w*c)*r))
    cv2.ellipse(m,(f(0,.25),(r*1.25,r*1.0),np.degrees(a)),v,-1,cv2.LINE_AA)
    for u,w in((-.80,-.25),(-.30,-.72),(.30,-.72),(.80,-.25)): cv2.ellipse(m,(f(u,w),(r*.42,r*.56),np.degrees(a)),v,-1,cv2.LINE_AA)
def bandeau(nom,vif,sombre,centre=.5,large=.42,pale="#f4f4f1"):
    H,W=300,1350; yy,xx=np.mgrid[0:H,0:W]; x=xx/W; y=yy/H; n=.045*tache(H,W,34)+.018*tache(H,W,9)
    k=lisse(large-abs(x-centre)+n,0.0,large*.92)*(.80+.20*lisse(y,.0,.8)); m=np.zeros((H,W),np.float32)
    for q in range(7): patte(m,W*(centre+rng.uniform(-large*1.05,large*1.05)),H*rng.uniform(.52,.92),rng.uniform(15,26),rng.uniform(-.8,.8),float(rng.uniform(.3,.8)))
    for q in range(60): cv2.circle(m,(int(W*(centre+rng.normal()*large*.62)),int(H*rng.uniform(.30,.97))),int(rng.exponential(2.2)+1),float(rng.uniform(.2,.8)),-1,cv2.LINE_AA)
    m=cv2.GaussianBlur(m,(0,0),1.6); bord=cv2.GaussianBlur(k.astype(np.float32),(0,0),3); fil=np.clip(np.hypot(*np.gradient(bord))*70,0,1)
    c=rvb(pale)*(1-k[...,None])+rvb(vif)*k[...,None]; f=(m*.55*lisse(k,.02,.5)+.07*np.clip(tache(H,W,60),-1,1)*k+.06*fil)[...,None].clip(0,1); c=c*(1-f)+rvb(sombre)*f
    c[-7:]=rvb(vif)*.92; ecrit("bandeau_"+nom,c)
def carte(nom,corps,barre,haut,W=570,H=332,b=80,r=44):
    a=np.zeros((H*2,W*2),np.uint8); cv2.rectangle(a,(2*r,0),(2*W,2*H),255,-1); cv2.rectangle(a,(0,2*r if haut else 0),(2*W,2*H if haut else 2*(H-r)),255,-1); cv2.circle(a,(2*r,2*r if haut else 2*(H-r)),2*r,255,-1)
    if not haut: a[:, :2*r][:2*(H-r)]=255
    a=cv2.resize(a,(W,H),interpolation=cv2.INTER_AREA)/255.; yy=np.mgrid[0:H,0:W][0]; ray=.5+.5*np.sin(yy*2*np.pi/10.); c=np.empty((H,W,3)); c[:]=rvb(corps); d=yy<b if haut else yy>=H-b; c[d]=rvb(barre)
    c=c*(1+(.035*np.where(d,1.1,1.)*(ray*2-1))[...,None])*(1+.012*tache(H,W,40)[...,None]); ecrit(nom,np.dstack([c,a]))
def objets_gris():      # la page des affaires : les affaires de Wisti, en grand, à peine visibles
    from dessins import O,trace; import tempfile
    H,W=1050,1350; f=np.full((H,W),.955,np.float32); G=dict(plumeau=(860,180,720,-8),balle=(-90,330,470,0),souris=(330,640,560,0),brosse=(170,-120,520,20))
    with tempfile.TemporaryDirectory() as d:
        trace({n:(O[n],"-6 -8 112 112",400,0) for n in G},d)
        for n,(x,y,t,rot) in G.items():
            im=cv2.imread(f"{d}/{n}.png",-1).astype(np.float32)/255; im[...,:3]*=im[...,3:]; M=cv2.getRotationMatrix2D((im.shape[1]/2,im.shape[0]/2),rot,t/im.shape[0]); M[:,2]+=np.array([x+t/2-im.shape[1]/2,y+t/2-im.shape[0]/2]); im=cv2.warpAffine(im,M,(W,H)); l=im[...,:3]@np.array([.2,.5,.3],np.float32); al=im[...,3]; f=f*(1-al)+(.60*al*0+.70*al+.22*l)*al+f*0
    f=cv2.GaussianBlur(f.astype(np.float32),(0,0),5); yy=np.mgrid[0:H,0:W][0]; f=f*.55+.955*.45; f*=1+.012*np.sin(yy*2*np.pi/10.); f+=.006*tache(H,W,50); return f
def affaires(): f=objets_gris(); ecrit("fond_affaires",np.stack([f*1.0,f*.995,f*.965],-1))
def liste(): f=objets_gris(); f=1-(1-f)*.45; ecrit("fond_liste",np.stack([f*.985,f*.975,f*.80],-1))
def jardin():
    from pinceau import peint
    H,W=1050,1350; yy,xx=np.mgrid[0:H,0:W]; y=yy/H; x=xx/W; c=rvb("#8fd6d2")*(1-lisse(y,.0,.62)[...,None])+rvb("#e6f4dc")*lisse(y,.0,.62)[...,None]; num=np.zeros((H,W),np.int32)
    def pose(m,h,k): c[m]=rvb(h); num[m]=k
    pose(np.hypot(xx-1090,yy-250)<92,"#fff0b5",1)
    for q,(cx,cy,s) in enumerate(((240,210,1.),(700,150,.7),(1240,420,.6))): pose(np.minimum.reduce([np.hypot((xx-cx-dx*s)/1.35,yy-cy-dy*s)/(r*s) for dx,dy,r in((-90,14,46),(0,-14,66),(88,10,50))])<1,"#f6fbf3",2+q)
    pose(yy>H*(.62+.05*np.sin(x*5.2+.6)),"#a9dba6",6); pose(yy>H*(.74+.045*np.sin(x*4.1+2.6)),"#86cc8a",7)
    for q,(a,b,h) in enumerate(((120,300,"#f0b58a"),(980,1190,"#e9a28c"))):
        t=H*.60; pose((xx>a)&(xx<b)&(yy>t)&(yy<H*.79),"#fbf0d8",10+4*q); pose((yy<t+10)&(yy>t-110)&(abs(xx-(a+b)/2)<(yy-t+118)*(b-a+60)/2/128),h,11+4*q); pose((abs(xx-(a+b)/2)<24)&(yy>t+60)&(yy<H*.79),"#8fb9c9",12+4*q)
    for q,(cx,cy,r) in enumerate(((430,640,105),(790,690,84),(1290,640,120),(20,720,110))): pose((abs(xx-cx)<11)&(yy>cy)&(yy<cy+r*1.7),"#b08a5e",20+2*q); pose(np.hypot(xx-cx,(yy-cy)*1.08)<r*(1+.05*np.sin(np.arctan2(yy-cy,xx-cx)*7+q)),("#6dbb7c","#7cc787")[q%2],21+2*q)
    pose((xx>560)&(xx<700)&(yy>H*.86-0*xx),"#86cc8a",7)
    c=peint(np.clip(c*(1+.02*tache(H,W,20)[...,None]),0,1).astype(np.float32),num,[(34,4,.8,.0,.016,.010,.05),(15,4,.7,.02,.014,.008,.05)]); c=cv2.GaussianBlur(c.astype(np.float32),(0,0),1.6)*.78+np.array([.93,.985,.955])*.22; ecrit("fond_jardin",c)
if __name__=="__main__":
    q=sys.argv[1:] or ["bandeaux","cartes","affaires","liste","jardin"]
    if "bandeaux" in q:
        bandeau("vert","#7ad04c","#3f9c26"); bandeau("jaune","#ddc93a","#b09a10",.72,.62); bandeau("brun","#b98650","#7d5226",.5,.60,"#ecdcc2"); bandeau("bleu","#62bfdf","#2b86ad",.74,.62); bandeau("corail","#ee9c80","#c9593f",.6,.58)
    if "cartes" in q:
        carte("carte_date","#f1ebd6","#b5dadd",True); carte("carte_haut","#ecdcc0","#d6bd74",True); carte("carte_bas","#ecdcc0","#d6bd74",False)
    if "affaires" in q: affaires()
    if "liste" in q: liste()
    if "jardin" in q: jardin()
