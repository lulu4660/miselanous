# Le plan du quartier, une seule fois pour tout : le décor 3D, la carte à tracer, les obstacles et les lieux.
# Repère du jeu, en mètres : x vers la droite (est), z vers le bas de la carte (sud) ; le soleil vient du nord-ouest.
# python3 plan.py   écrit out/quartier/{zones,libre}.png et scripts/balade/plan.gd
import os,json,math,numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/quartier/"; X0,X1,Z0,Z1=-20.,20.,-16.,16.
# ---- les croisements et les chemins
N={"maison":(-3,13.0),"porte":(-3,11),"ouest":(-14.2,11),"allee":(-8.3,8.0),"est":(8.4,11),"coin":(15.2,10.2),"place_s":(9.6,5.0),"place_o":(6.1,1.5),"place_e":(13.1,1.5),"place_n":(9.6,-2.0),
"chene_s":(-9.2,5.0),"chene_e":(-5.9,1.6),"chene_o":(-13.2,1.6),"chene_n":(-9.6,-1.4),"etang":(-10.6,-5.6),"pont":(-5.4,-9.4),"potager_o":(-0.6,-7.4),"potager_e":(6.9,-7.0),"marche":(13.6,-8.2)}
# de, à, sol, largeur, points de passage
C=[("maison","porte","dalles",1.0,[]),("ouest","porte","paves",2.3,[(-8.6,11.15)]),("porte","est","paves",2.3,[(2.6,10.85)]),("est","coin","paves",2.3,[(12.2,11.0)]),("coin","place_e","paves",2.1,[(15.4,7.6),(14.4,4.2)]),
("est","place_s","paves",1.9,[(8.5,8.6)]),("porte","allee","terre",1.25,[(-4.2,9.3),(-6.2,8.5)]),("allee","chene_s","terre",1.25,[(-9.1,6.7)]),("allee","ouest","terre",1.1,[(-11.2,8.4),(-13.4,9.2)]),
("chene_s","chene_e","terre",1.25,[(-7.2,4.1)]),("chene_e","chene_n","terre",1.25,[(-7.0,-0.6)]),("chene_n","chene_o","terre",1.25,[(-12.2,-0.8)]),("chene_o","chene_s","terre",1.25,[(-12.0,4.2)]),
("chene_e","place_o","terre",1.35,[(-2.6,2.3),(1.8,1.3)]),("chene_n","etang","terre",1.2,[(-10.4,-3.4)]),("etang","pont","terre",1.1,[(-8.0,-6.3),(-6.3,-7.7)]),("pont","potager_o","terre",1.1,[(-3.2,-9.2)]),
("chene_e","potager_o","terre",1.1,[(-3.8,-1.4),(-1.6,-4.6)]),("potager_o","potager_e","terre",1.2,[(1.9,-6.2),(4.6,-5.9)]),("potager_e","place_n","terre",1.3,[(8.7,-4.9)]),("potager_e","marche","paves",1.6,[(10.2,-8.0)]),("marche","place_e","paves",1.9,[(14.6,-4.8),(14.3,-1.4)]),
("place_s","place_e","dalles",0,[(12.3,4.1)]),("place_e","place_n","dalles",0,[(12.3,-1.0)]),("place_n","place_o","dalles",0,[(6.9,-1.0)]),("place_o","place_s","dalles",0,[(6.9,4.1)])]
PLACE=(9.6,1.5,4.7); FONTAINE=(9.6,1.5,1.55)
# ---- les maisons : milieu de la façade (x,z), largeur, profondeur, côté où regarde la façade, hauteur des murs, du toit, couleurs du mur et des volets
M=[(-3,14.2,5.0,4.6,"n",3.1,1.9,"#F6E3BF","#3E7FA0","chez_wisti"),(-9.0,14.5,5.6,4.4,"n",4.4,1.7,"#EDB79A","#5E8F7A",""),(-15.4,14.1,5.2,4.6,"n",3.2,2.0,"#F0CB86","#A5533F",""),(3.0,14.6,5.4,4.4,"n",4.7,1.7,"#F3EBDD","#6A8FB5",""),(9.2,14.3,5.4,4.6,"n",3.3,2.0,"#F2C39B","#4F7F6A",""),(15.6,14.5,5.6,4.4,"n",4.4,1.8,"#E9D9A6","#B0603F",""),
(17.7,7.6,5.6,4.4,"o",3.4,1.9,"#EFC7A6","#4A7794",""),(17.6,1.2,6.2,4.6,"o",4.5,1.8,"#F7E2B8","#B4503E","cafe"),(17.8,-5.4,5.6,4.4,"o",3.2,2.0,"#E8B79C","#57806B",""),(13.6,-12.6,6.4,4.4,"s",3.6,1.9,"#F1D9A8","#3F7C84","boutique"),(7.0,-12.9,5.6,4.2,"s",4.4,1.7,"#EFC3A0","#7A6BA0","")]
# ---- murets et haies : points, épaisseur, hauteur
MURETS=[([(-17.2,9.5),(-14.9,9.5)],.34,.72),([(-12.6,9.5),(-5.6,9.5)],.34,.72),([(-2.9,9.4),(6.9,9.4)],.34,.72),([(10.1,9.4),(12.9,9.4)],.34,.72),([(-18.2,-14.6),(4.3,-14.6)],.42,1.45)]
HAIES=[([(-17.9,9.2),(-17.9,-14.2)],.95,1.55),([(-17.0,-13.8),(-14.6,-14.0)],.7,1.1),([(-4.9,7.7),(-1.2,5.9)],.6,.62),([(3.9,8.2),(6.6,8.0)],.65,.7),([(2.0,-0.9),(4.6,-1.2)],.6,.6)]
BARRIERE=[[(.6,-8.6),(6.2,-8.6)],[(6.2,-8.6),(6.2,-13.2)],[(.6,-8.6),(.6,-10.2)],[(.6,-11.6),(.6,-13.6)]]      # le potager : piquets de bois
# ---- arbres : x, z, tronc, hauteur du premier feuillage, rayon du feuillage, espèce
A=[(-9.5,1.7,.42,2.35,3.0,"chene"),(-15.6,-2.6,.20,1.75,1.7,"vert"),(-15.8,6.0,.18,1.7,1.5,"vert"),(-4.0,-4.0,.15,1.45,1.35,"pomme"),(-.9,4.4,.15,1.5,1.45,"rose"),(3.0,4.0,.16,1.6,1.4,"or"),(-15.2,-11.4,.24,1.7,1.9,"vert"),(-6.6,-13.0,.17,1.6,1.4,"or"),(-1.4,-12.4,.16,1.5,1.35,"pomme"),(15.9,4.6,.13,1.75,1.05,"vert"),(15.6,-2.2,.13,1.75,1.05,"vert"),(5.6,-3.4,.14,1.5,1.2,"rose"),(-12.6,7.0,.14,1.55,1.2,"or"),(1.3,-3.6,.15,1.5,1.3,"vert"),
# derrière les murs et entre les maisons
(-19.4,3.4,.2,1.9,1.7,"vert"),(-19.6,-5.6,.2,1.9,1.9,"or"),(-19.3,-12.6,.2,1.8,1.8,"vert"),(-13.4,-16.4,.2,1.9,1.7,"vert"),(-4.0,-16.6,.2,1.8,1.6,"vert"),(2.0,-16.4,.2,1.9,1.8,"rose"),(-18.9,9.9,.2,1.8,1.6,"vert"),(10.2,-14.6,.16,2.6,1.2,"vert"),(19.4,4.5,.16,2.6,1.4,"vert"),(19.4,-2.0,.16,2.6,1.4,"or"),(18.6,-9.6,.2,1.8,1.7,"vert"),(18.9,11.2,.2,1.9,1.7,"or"),(-12.1,16.4,.16,2.8,1.3,"vert"),(6.0,16.4,.16,2.9,1.3,"vert"),(12.3,16.6,.16,2.8,1.2,"or"),(0.1,16.6,.16,2.9,1.2,"vert")]
# ---- buissons ronds : x, z, rayon, hauteur
B=[(-16.2,3.2,.55,.8),(-16.4,-6.2,.6,.9),(-14.6,7.9,.45,.6),(-11.6,-12.6,.55,.8),(-3.2,-6.8,.45,.6),(-1.7,-2.0,.4,.5),(3.7,2.9,.45,.55),(1.4,7.9,.5,.65),(-6.9,6.4,.42,.5),(5.0,-1.9,.35,.45),(12.0,8.2,.5,.6),(-16.4,-9.2,.6,.9),(-4.4,-11.9,.5,.7),(11.6,-5.6,.45,.55)]
ETANG=(-10.4,-9.4,2.9,2.0)      # x, z, demi-axes
PLATES=[(1.35,-9.6,2.6,-9.0-.35),(1.35,-10.9,2.6,-11.9),(1.35,-12.5,2.6,-13.4),(3.4,-9.6,5.6,-9.35),(3.4,-10.9,5.6,-11.9),(3.4,-12.5,5.6,-13.4)]      # plates-bandes : x0,z0,x1,z1
# ---- petites choses posées : nom, x, z, tour (degrés), rayon de l'obstacle (0 : on passe)
P=[("banc",-5.4,3.9,-38,.62),("banc",-13.8,-1.6,140,.62),("banc",5.5,4.9,42,.62),("banc",13.2,-1.7,215,.62),("lampe",-5.0,9.95,0,.12),("lampe",7.0,9.9,0,.12),("lampe",12.8,4.9,0,.12),("lampe",6.6,-2.0,0,.12),("lampe",-12.9,10.0,0,.12),
("pot",-1.6,13.8,0,.26),("pot",-4.4,13.8,0,.26),("pot",-1.05,13.9,30,.2),("pot",-7.4,14.1,0,.26),("pot",-10.6,14.1,0,.26),("pot",1.2,14.2,0,.26),("pot",4.9,14.2,0,.26),("pot",11.2,13.9,0,.26),("pot",17.2,9.3,0,.26),("pot",17.3,-3.4,0,.26),("pot",10.9,-12.3,0,.26),
("tonneau",-12.3,13.95,0,.36),("tonneau",6.9,-9.6,0,.36),("caisse",11.5,-11.6,12,.38),("caisse",12.1,-11.75,-20,.38),("caisse",6.8,13.8,8,.38),("etal",14.6,-10.9,0,1.1),("carton",12.0,-9.95,24,.36),("table",15.7,2.9,0,.42),("table",15.7,-.4,0,.42),("puits",-1.7,-10.7,0,.72),
("panneau",-5.0,7.95,20,.1),("panneau",7.0,-5.4,-30,.1),("arrosoir",.2,-9.2,40,.16),("brouette",3.0,-7.9,-25,.5),("herbe_a_chat",-.35,-8.5,0,.2),("caillou",-13.6,-7.4,0,.35),("caillou",-7.3,-8.3,40,.18),("caillou",-13.0,-11.7,90,.4),("caillou",-11.9,2.9,10,.22),("caillou",12.6,6.6,70,.2),("souche",-14.6,-5.0,0,.34)]
PONT=(-7.0,-9.6,0.)      # petite passerelle de bois au bord de l'étang (x, z, tour)
# ---- ce qui peut arriver : sorte, x, z
LIEUX=[("fontaine",7.75,2.0),("etang",-7.15,-8.8),("banc",-6.35,3.1),("herbe",-.35,-7.95),("carton",12.0,-9.35),("papillon",-2.0,7.4),("papillon",2.3,-7.2),("papillon",-13.6,4.8),("oiseaux",1.8,1.4),("oiseaux",-8.7,7.4),("oiseaux",8.8,8.2),("soleil",-3.4,.2),("soleil",12.6,3.8),("voisin",-9.0,10.1),("voisin",3.4,10.0),("feuilles",-8.0,.4),("feuilles",.2,3.6)]
TRESORS=[(-8.2,2.6),(-14.0,-4.6),(-12.6,-6.6),(-4.6,-3.2),(-2.9,-10.9),(6.6,-8.9),(11.0,-10.9),(4.6,5.3),(-13.8,7.4),(-11.8,13.3),(14.9,-3.4),(1.0,5.0),(6.3,13.3),(-16.4,10.9),(12.9,7.3)]
R=50; L,H=int((X1-X0)*R),int((Z1-Z0)*R)      # 50 points par mètre
def pts(p): return ((np.array(p,float)-(X0,Z0))*R*16).round().astype(np.int32)
def courbe(P,n=14):      # une ligne souple qui passe par tous les points
    P=np.array(P,float)
    if len(P)==2: return P[0]+(P[1]-P[0])*np.linspace(0,1,n)[:,None]
    Q=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]]); r=[]
    for i in range(1,len(Q)-2):
        a,b,c,d=Q[i-1:i+3]
        for t in np.arange(n)/n: r.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(r+[P[-1]])
CHEMINS=[(a,b,sol,l,courbe([N[a],*v,N[b]])) for a,b,sol,l,v in C]
def boite_maison(m):      # x0,z0,x1,z1
    x,z,l,p,c=m[:5]; return {"n":(x-l/2,z,x+l/2,z+p),"s":(x-l/2,z-p,x+l/2,z),"o":(x,z-l/2,x+p,z+l/2)}[c]
def zones():      # paves, dalles, terre, terreau : 0..1, adouci au bord
    im=np.zeros((4,H,L),np.uint8)
    for a,b,sol,l,q in CHEMINS:
        if l: cv2.polylines(im[("paves","dalles","terre").index(sol)],[pts(q)],False,255,int(l*R),cv2.LINE_AA,4)
    cv2.circle(im[1],tuple(pts(PLACE[:2])),int(PLACE[2]*R*16),255,-1,cv2.LINE_AA,4)
    for m in M:      # devant chaque porte, un pas de dalles
        x,z,l,p,c=m[:5]; d={"n":(0,-1),"s":(0,1),"o":(-1,0)}[c]; q=[(x,z),(x+d[0]*1.7,z+d[1]*1.7)]; cv2.polylines(im[1],[pts(q)],False,255,int(1.25*R),cv2.LINE_AA,4)
    cv2.fillPoly(im[0],[pts([(12.0,-10.6),(17.6,-10.6),(17.6,-6.6),(12.0,-6.6)])],255,cv2.LINE_AA,4)
    for x0,z0,x1,z1 in PLATES: cv2.rectangle(im[3],tuple(pts((x0,z0))),tuple(pts((x1,z1))),255,-1,cv2.LINE_AA,4)
    for p,e,h in HAIES: cv2.polylines(im[3],[pts(p)],False,255,int((e+.15)*R),cv2.LINE_AA,4)
    for x,z,r,h in B: cv2.circle(im[3],tuple(pts((x,z))),int((r+.05)*R*16),255,-1,cv2.LINE_AA,4)
    for x,z,t,h,r,e in A: cv2.circle(im[3],tuple(pts((x,z))),int((t*2.4+.16)*R*16),255,-1,cv2.LINE_AA,4)
    cv2.ellipse(im[3],tuple(pts(ETANG[:2])),(int((ETANG[2]+.25)*R*16),int((ETANG[3]+.25)*R*16)),0,0,360,255,-1,cv2.LINE_AA,4)
    z=np.stack([cv2.GaussianBlur(i,(0,0),4.5) for i in im],-1).astype(np.float32)/255
    z[...,2]*=1-np.maximum(z[...,0],z[...,1]); z[...,1]*=1-z[...,0]*.0; return z
def pris(haut=False):      # ce que Wisti ne traverse pas ; haut : seulement ce qui cacherait la vue
    im=np.zeros((H,L),np.uint8); rond=lambda x,z,r:cv2.circle(im,tuple(pts((x,z))),int(r*R*16),255,-1,cv2.LINE_8,4)
    for m in M: x0,z0,x1,z1=boite_maison(m); cv2.rectangle(im,tuple(pts((x0,z0))),tuple(pts((x1,z1))),255,-1,cv2.LINE_8,4)
    for p,e,h in MURETS+HAIES:
        if haut and h<.7: continue
        cv2.polylines(im,[pts(p)],False,255,max(1,int(e*R)),cv2.LINE_8,4)
    if haut:
        for x,z,t,h,r,e in A: rond(x,z,t*1.2)
        for x,z,r,h in B:
            if h>.65: rond(x,z,r)
        rond(*FONTAINE); b=int(.25*R); im[:b]=im[-b:]=255; im[:,:b]=im[:,-b:]=255; return im
    for p in BARRIERE: cv2.polylines(im,[pts(p)],False,255,5,cv2.LINE_8,4)
    for x,z,t,h,r,e in A: rond(x,z,t*1.5)
    for x,z,r,h in B: rond(x,z,r)
    rond(*FONTAINE); cv2.ellipse(im,tuple(pts(ETANG[:2])),(int(ETANG[2]*R*16),int(ETANG[3]*R*16)),0,0,360,255,-1,cv2.LINE_8,4)
    for n,x,z,t,r in P:
        if n=="banc": c,s=math.cos(math.radians(t)),math.sin(math.radians(t)); cv2.polylines(im,[pts([(x-c*.62,z+s*.62),(x+c*.62,z-s*.62)])],False,255,int(.46*R),cv2.LINE_8,4)
        elif n=="etal": cv2.rectangle(im,tuple(pts((x-1.1,z-.45))),tuple(pts((x+1.1,z+.45))),255,-1,cv2.LINE_8,4)
        elif r: rond(x,z,r)
    b=int(.25*R); im[:b]=im[-b:]=255; im[:,:b]=im[:,-b:]=255; return im
def gd(v):
    if isinstance(v,(tuple,list)) and len(v)==2 and all(isinstance(q,(int,float)) for q in v): return "Vector2(%g, %g)"%tuple(v)
    if isinstance(v,(tuple,list)): return "["+", ".join(map(gd,v))+"]"
    return '"%s"'%v if isinstance(v,str) else "%g"%v
if __name__=="__main__":
    os.makedirs(O,exist_ok=True); D=W+"../../decor/quartier/"; os.makedirs(D,exist_ok=True); z=zones(); im=pris(); d=cv2.distanceTransform((im==0).astype(np.uint8),cv2.DIST_L2,5)/R
    q=cv2.resize(z,(L//2*2,H//2*2)); cv2.imwrite(D+"zones.png",(q[...,[2,1,0,3]]*255+.5).astype(np.uint8)); v=cv2.distanceTransform((pris(True)==0).astype(np.uint8),cv2.DIST_L2,5)/R; a=cv2.imread(D+"libre.png"); q=np.zeros(d[::4,::4].shape+(3,),np.uint8); q[...,2]=np.clip(d[::4,::4]*100,0,255); q[...,0]=np.clip(v[::4,::4]*100,0,255); q[...,1]=a[...,1] if a is not None and a.shape==q.shape else 0; cv2.imwrite(D+"libre.png",q); cv2.imwrite(O+"pris.png",im)
    # tout chemin doit rester praticable
    for a,b,sol,l,p in CHEMINS:
        i=((p-(X0,Z0))*R).astype(int); m=d[i[:,1],i[:,0]].min()
        if m<.30: print("ÉTROIT",a,b,round(float(m),2),p[d[i[:,1],i[:,0]].argmin()].round(1))
    for k,x,zz in LIEUX+[("tresor",*t) for t in TRESORS]:
        m=d[int((zz-Z0)*R),int((x-X0)*R)]
        if m<.16: print("COINCÉ",k,x,zz,round(float(m),2))
    os.makedirs(W+"../../scripts/balade",exist_ok=True); ids=list(N)
    t=["class_name PlanQuartier","extends RefCounted","## Le quartier : écrit par atelier/quartier/plan.py, ne pas modifier à la main.","","const COIN := Vector2(%g, %g)  ## le nord-ouest de la carte"%(X0,Z0),"const TAILLE := Vector2(%g, %g)  ## en mètres"%(X1-X0,Z1-Z0),"const CROISEMENTS: Array[Vector2] = ["]+["\t%s,  ## %d %s"%(gd(N[n]),i,n) for i,n in enumerate(ids)]+["]","## de, vers, les points du chemin","const CHEMINS := ["]
    for a,b,sol,l,p in CHEMINS:
        s=p[::3] if len(p)>8 else p; s=np.vstack([s,p[-1:]]) if not np.allclose(s[-1],p[-1]) else s; t+=["\t[","\t\t%d,"%ids.index(a),"\t\t%d,"%ids.index(b),"\t\t["]+["\t\t\t%s,"%gd([round(float(x),2) for x in q]) for q in s]+["\t\t]","\t],"]
    t+=["]","## ce qui peut arriver, et où","const LIEUX := ["]+['\t["%s", %s],'%(k,gd((x,zz))) for k,x,zz in LIEUX]+["]","const TRESORS: Array[Vector2] = ["]+["\t%s,"%gd(q) for q in TRESORS]+["]","## arbres : x, z, rayon du feuillage, hauteur du premier feuillage","const ARBRES: Array[Vector4] = ["]+["\tVector4(%g, %g, %g, %g),"%(x,zz,r,h) for x,zz,_,h,r,e in A]+["]"]
    open(W+"../../scripts/balade/plan.gd","w").write("\n".join(t)+"\n")
    print("plan écrit ;",len(CHEMINS),"chemins,",round(sum(np.linalg.norm(np.diff(p,axis=0),axis=1).sum() for *_,p in CHEMINS)),"m")
    vue=(np.stack([.45+.3*z[...,1]+.35*z[...,0]+.3*z[...,2],.65-.05*z[...,3]+.2*z[...,1]+.15*z[...,2],.35+.45*z[...,1]+.25*z[...,0]],-1)*(1-.55*(im[...,None]>0))*255).clip(0,255).astype(np.uint8)
    for a,b,*_ ,p in CHEMINS: cv2.polylines(vue,[pts(p)],False,(200,40,40),2,cv2.LINE_AA,4)
    for k,x,zz in LIEUX: cv2.circle(vue,tuple(pts((x,zz))),60*4,(30,30,200),-1,cv2.LINE_AA,4); cv2.putText(vue,k,tuple(pts((x,zz))//16),0,.6,(20,20,120),1,cv2.LINE_AA)
    for x,zz in TRESORS: cv2.circle(vue,tuple(pts((x,zz))),50*4,(200,160,0),-1,cv2.LINE_AA,4)
    for x,zz,_,h,r,e in A: cv2.circle(vue,tuple(pts((x,zz))),int(r*R*16),(20,90,20),2,cv2.LINE_AA,4)
    cv2.imwrite(O+"plan.png",cv2.resize(vue[...,::-1],None,fx=.7,fy=.7,interpolation=cv2.INTER_AREA))
