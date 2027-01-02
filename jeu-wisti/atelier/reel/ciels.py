"""Les ciels et le paysage autour du jardin et du quartier : de vraies photos du tour complet (Poly Haven, licence CC0).

Un ciel par heure, les arbres d'une prairie, et derrière eux une montagne boisée. Le soleil de chaque photo est tourné là
où le jeu met le sien. python3 ciels.py   ->   decor/quartier/ciel.jpg, heures/ciel_*.jpg (360°, de -6° à 56° de haut)
Les photos se téléchargent avec prend.py dans $LIBRE/ciels."""
import os,sys,math; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; JEU=W+"../../"; L=os.environ.get("LIBRE",W+"../out/libre")+"/ciels/"
N,H=5120,1024; lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4); srgb=lambda a:np.where(a<=.0031308,a*12.92,1.055*np.clip(a,0,None)**(1/2.4)-.055)
HAUT=(56.,-6.)
def hauteur(y): return HAUT[0]+(HAUT[1]-HAUT[0])*(y+.5)/H
def des_arbres(y): e=hauteur(y); return np.where(e>-6,-6+(e+6)*77/62,e)
def tour(im,az=0.,haut=hauteur,l=None,h=None):
    """La bande du tour complet que le jeu affiche, tournée de az (en tours)."""
    Y,X=np.mgrid[0:h or H,0:l or N].astype(np.float32); u=(X+.5)/(l or N)-az; e=haut(Y) if callable(haut) else haut[0]+(haut[1]-haut[0])*(Y+.5)/(h or H); gh,gl=im.shape[:2]; l=l or N
    return cv2.remap(im,((u%1)*gl-.5).astype(np.float32),((90-e)/180*gh-.5).astype(np.float32),cv2.INTER_AREA if gl>l else cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP)
def jpg(n): return lin(cv2.imread(L+n+".jpg").astype(np.float32)[...,::-1]/255).astype(np.float32)
def hdr(n): return cv2.imread(L+n+".hdr",cv2.IMREAD_UNCHANGED).astype(np.float32)[...,::-1]
def ou_soleil(h):
    g=cv2.GaussianBlur(h[:h.shape[0]//2+20].mean(-1),(0,0),6); y,x=np.unravel_index(g.argmax(),g.shape); return x/h.shape[1],90-y/h.shape[0]*180
def plein(m):
    """Ce qui tient au sol : on enlève les taches qui flottent dans le ciel."""
    b=(m>.5).astype(np.uint8); b[int(H*.965):]=1; n,q=cv2.connectedComponents(b); return m*cv2.dilate((q==q[-1,0]).astype(np.uint8),np.ones((5,5)))
def paysage():
    """Les arbres et la prairie (couleur, part), et la montagne derrière."""
    p=tour(jpg("meadow_2"),.16,des_arbres); r,g,b=p[...,0],p[...,1],p[...,2]; y=np.arange(H)[:,None]; e=des_arbres(y)
    ciel=np.clip((b/(np.maximum(r,g)+.004)-.98)/.16,0,1)*np.clip((b-.10)/.10,0,1); blanc=np.clip((np.minimum(np.minimum(r,g),b)-.42)/.16,0,1); arbres=(1-np.maximum(ciel,blanc))*(e<58); arbres=np.where(e<-.6,1,arbres); arbres=plein(arbres.astype(np.float32))
    m=tour(jpg("alps_field"),.40); r,g,b=m[...,0],m[...,1],m[...,2]; lum=m.mean(-1); e=hauteur(y); sombre=np.clip((.34-cv2.GaussianBlur(lum,(0,0),2.))/.06,0,1)*(e<27); sombre=np.where(e<.5,1,sombre); mont=np.maximum.accumulate(plein(sombre.astype(np.float32)),0)
    return p,arbres,m,mont
# heure : la photo, où va le soleil dans le jeu, l'exposition du ciel, la lumière sur le paysage, l'air au loin et sa part
HEURES={
 "matin":("kloppenheim_06_puresky",(1.,-.62,-.25),.62,(1.02,.84,.72),(.80,.70,.72),.50),
 "jour":("kloofendal_48d_partly_cloudy_puresky",(.30,-.95,.95),.52,(1.05,1.02,.95),(.42,.56,.76),.40),
 "or":("evening_road_01_puresky",(.52,-.60,1.),.60,(1.18,.88,.58),(.84,.66,.48),.40),
 "soir":("belfast_sunset_puresky",None,.34,(.20,.155,.20),(.34,.23,.31),.55),
 "nuit":(None,None,0.,(.020,.027,.050),(.030,.048,.095),.55)}
TEINTE={'jour':(.80,1.04,.97),'soir':(1.13,.90,.80),'or':(1.05,.98,.90)}
def nuit():
    """Une nuit claire : du bleu profond, un peu de lueur au ras des collines, et de vraies étoiles."""
    q=tour(hdr("qwantani_night_puresky"),.1); q=q/np.percentile(q,50); y=np.arange(H)[:,None,None]; e=np.clip(hauteur(y)/56,0,1); fond=np.array([.016,.030,.075])*(1-e)**.6*1.4+np.array([.006,.012,.036]); d=q.mean(-1,keepdims=True); flou=cv2.GaussianBlur(d[...,0],(0,0),5)[...,None]; et=np.clip(d-flou*1.10,0,None)*np.clip(e*3-.35,0,1); lacte=np.clip(flou-1.05,0,1.2)*np.clip(e*2.2-.5,0,1)
    return fond+et*np.array([.30,.33,.40])+lacte*np.array([.020,.021,.030])
def chaud(nom):
    """Le soir, l'orange au ras des collines et le bleu tout en haut."""
    if nom!="soir": return 1.
    e=np.clip(hauteur(np.arange(H)[:,None,None])/40,0,1)**.6; return np.array([1.28,.86,.50])*(1-e)+np.array([.78,.90,1.12])*e
def fait(nom,P,ecrit=True):
    photo,vers,expo,lum,air,part=HEURES[nom]; p,a,m,am=P
    if photo:
        h=hdr(photo); u,el=ou_soleil(h)
        if vers is None: az=.52-u
        else: d=-np.array(vers); az=math.atan2(d[0],-d[2])/math.tau+.5-u
        c=tour(h,az); el_=hauteur(np.arange(H)); hor=np.median(c[(el_<18.8)&(el_>2.7)]); c=c*expo/hor; c=c*np.array(TEINTE.get(nom,(1,1,1))); g=c.mean(-1,keepdims=True); c=np.clip(g+(c-g)*(1.35 if nom=='soir' else 1.),0,None); c=c*chaud(nom); c=c/(1+np.clip(c-.72,0,None)/1.1); print(nom,photo,"soleil",round(u,3),round(el,1),"tourné de",round(az,3))
    else: c=nuit()
    lum,air=np.array(lum),np.array(air); M=m*lum*.95; gris=M.mean(-1,keepdims=True); vert=np.array([.60,1.08,.66]); M=np.minimum((M*.7+gris*.3)*vert,.22*lum.max())*(1-part)+air*part*.50; c=c*(1-am[...,None])+M*am[...,None]
    loin=.10*part; A=(p*lum)*(1-loin)+air*loin*.5; c=c*(1-a[...,None])+A*a[...,None]
    if not ecrit: return c
    if nom=="nuit":     # un bleu presque uni : un grain d'un demi-ton évite les bandes, et sans perte, aucun petit carré autour des étoiles
        g=np.random.default_rng(5); v=np.clip(srgb(c),0,1)*255+g.normal(0,1.1,c.shape[:2])[...,None]+g.uniform(-.5,.5,c.shape); o=JEU+"decor/quartier/heures/ciel_nuit.webp"; cv2.imwrite(o,np.clip(v+.5,0,255).astype(np.uint8)[...,::-1],[cv2.IMWRITE_WEBP_QUALITY,101]); print(nom,os.path.getsize(o)//1000,"Ko"); return
    o=JEU+"decor/quartier/"+("ciel.jpg" if nom=="or" else f"heures/ciel_{nom}.jpg"); cv2.imwrite(o,(np.clip(srgb(c),0,1)*255+.5).astype(np.uint8)[...,::-1],[cv2.IMWRITE_JPEG_QUALITY,93]); print(nom,os.path.getsize(o)//1000,"Ko")
def nues():
    """Le plafond de nuages des jours gris (leur clarté seulement : la couleur vient de l'heure) -> decor/nues.webp, 360°, de 0 à 75° de haut."""
    a=tour(jpg("mud_road_puresky").mean(-1),0.,(75.,1.5),2048,512); a=a/cv2.GaussianBlur(np.tile(a,(1,3)),(0,0),170)[:,2048:4096]; b,c=np.percentile(a,(1,99)); a=np.clip((a-b)/(c-b),0,1); o=JEU+"decor/nues.webp"; cv2.imwrite(o,(a*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,90]); print("nues",a.mean(),os.path.getsize(o)//1000,"Ko")
if __name__=="__main__":
    if sys.argv[1:]==["nues"]: nues(); sys.exit()
    P=paysage()
    for n in sys.argv[1:] or HEURES: fait(n,P)
