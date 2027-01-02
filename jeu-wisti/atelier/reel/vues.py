"""Ce qu'on voit par les fenêtres : les mêmes vraies photos que les ciels (ciels.py), cadrées comme à travers une vitre, et
devant la porte, des dalles de pierre et de l'herbe photographiées. python3 vues.py [jardin] [terrasse]
-> decor/jardin.jpg, decor/terrasse.jpg (fin d'après-midi) et decor/heures/*_{matin,jour,soir,nuit}.jpg"""
import os,sys,math; import numpy as np,cv2; import ciels as C
JEU=C.JEU+"decor/"; M=os.path.dirname(C.L.rstrip("/"))+"/"
ou=lambda q,n:JEU+(f"{q}.jpg" if n=="or" else f"heures/{q}_{n}.jpg")
def ecrit(f,c): cv2.imwrite(f,(np.clip(C.srgb(c),0,1)*255+.5).astype(np.uint8)[...,::-1],[cv2.IMWRITE_JPEG_QUALITY,92]); print(f.split("/decor/")[1],os.path.getsize(f)//1000,"Ko",flush=True)
def cadre(b,u0,l=1536,h=1024,fov=72,hor=.63):
    """Une vue droite vers u0 (en tours), l'horizon à la hauteur hor."""
    f=l/2/math.tan(math.radians(fov/2)); Y,X=np.mgrid[0:h,0:l].astype(np.float32); x=(X+.5-l/2)/f; y=(hor*h-Y-.5)/f; u=(u0+np.arctan(x)/math.tau)%1; e=np.degrees(np.arctan(y/np.hypot(1,x)))
    return cv2.remap(b.astype(np.float32),(u*C.N-.5).astype(np.float32),((C.HAUT[0]-e)/(C.HAUT[0]-C.HAUT[1])*C.H-.5).astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
def jardin():
    C.N,C.HAUT=8192,(56.,-26.); C.H=round(C.N*82/360); P=C.paysage()
    for n in C.HEURES: c=C.fait(n,P,False); ecrit(ou("jardin",n),np.concatenate([cadre(c,.425),cadre(c,.655)]))
def lit(f): return C.lin(cv2.imread(M+f).astype(np.float32)[...,::-1]/255)
def pave(im,l,h,k): a=cv2.resize(im,None,fx=k,fy=k,interpolation=cv2.INTER_AREA); return np.tile(a,(h//a.shape[0]+2,l//a.shape[1]+2,1))[:h,:l]
def terrasse():
    l,h=1536,628; ppm=l/5.; d=lit("matieres/stone_pathway/Diffuse.jpg"); g=d.mean(-1,keepdims=True); d=(g*.72+d*.28)*np.array([1.10,1.02,.90])*1.9; d=pave(d,l,h,2.0*ppm/d.shape[1])
    a=lit("acg/Grass004/Grass004_1K-JPG_Color.jpg"); a=pave(a,l,h,1.3*ppm/a.shape[1]); b=lit("matieres/leafy_grass/Diffuse.jpg"); b=pave(b,l,h,2*ppm/b.shape[1]); r=np.random.default_rng(3); q=cv2.resize(cv2.GaussianBlur(r.normal(size=(16,40)).astype(np.float32),(0,0),1.2),(l,h),interpolation=cv2.INTER_CUBIC); q=np.clip(.5+q*1.4,0,1)[...,None]; herbe=a*(1-.45*q)*1.25+b*.45*q*1.2
    bord=.515*h+6*cv2.resize(r.normal(size=(1,90)).astype(np.float32),(l,1),interpolation=cv2.INTER_CUBIC)[0]; Y=np.arange(h)[:,None]; m=np.clip((Y-bord)/7,0,1)[...,None]; c=herbe*(1-m)+d*m
    for n,t in dict(matin=(.95,.84,.78),jour=(1.,1.,1.),soir=(.30,.24,.27),nuit=(.040,.055,.100),**{"or":(1.05,.88,.68)}).items(): ecrit(ou("terrasse",n),c*np.array(t))
if __name__=="__main__":
    for q in sys.argv[1:] or ("jardin","terrasse"): dict(jardin=jardin,terrasse=terrasse)[q]()
