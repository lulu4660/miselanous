# Le jardin derrière les vitres : une composition inventée (ciel d'or, collines, arbres ronds, une petite maison, des fleurs), peinte par pinceau.py.
import numpy as np,cv2; from pinceau import peint
H,W=1024,1536; h=lambda c:np.array([int(c[i:i+2],16)/255 for i in(1,3,5)],np.float32)
def fondu(a,b,t): return a+(b-a)*np.clip(t,0,1)[...,None]
def houppe(im,rng,cx,cy,rx,ry,tons,n=90,r=(.16,.34),lum=(-.62,-.78)):
    """Un feuillage : des boules de feuilles, claires vers le soleil, froides à l'ombre."""
    a=rng.uniform(0,2*np.pi,n); q=np.sqrt(rng.random(n)); X=cx+rx*q*np.cos(a); Y=cy+ry*q*np.sin(a); R=min(rx,ry)*rng.uniform(*r,n); ec=((X-cx)/rx*lum[0]+(Y-cy)/ry*lum[1])      # du sombre au clair
    for i in np.argsort(ec):
        for k,(d,f) in enumerate(((0,1),(.20,.80),(.40,.54),(.58,.28))):
            t=np.clip((ec[i]+.95)/1.9+.17*k-.12+rng.normal(0,.05),0,.999)*(len(tons)-1); c=tons[int(t)]*(1-t%1)+tons[int(t)+1]*(t%1)
            cv2.ellipse(im,(int((X[i]+lum[0]*R[i]*d)*16),int((Y[i]+lum[1]*R[i]*d)*16)),(int(R[i]*f*16),int(R[i]*f*.86*16)),float(rng.uniform(-30,30)),0,360,c.tolist(),-1,cv2.LINE_AA,4)
# Le même jardin à chaque moment de la journée. ciel : en haut, au milieu, près des collines ; astre : ce qui éclaire (x, y, couleur, étendue) dans chaque vue ;
# ton(c) : ce que devient une couleur du plein soleil d'or à cette heure-là.
_g=lambda c:float(np.dot(c,(.3,.59,.11)))
_vers=lambda a,b,q,k:(lambda c:(c*(1-q)+(h(a)+(h(b)-h(a))*np.clip(_g(c)*1.08,0,1))*q)*k)
HEURES={
    "or":dict(ciel=("#5FB0DA","#BFE0DC","#FFE9B8"),astre=((330,130,"#FFF1C4",430),(1500,60,"#FFF1C4",430)),nues=("#F2C9B4","#FFF6E2"),ton=lambda c:c,vitre="#5E8FA6",brume=None),
    "matin":dict(ciel=("#86BFE2","#CFE6E6","#FFD9C6"),astre=((1700,420,"#FFE3CF",620),(720,-40,"#FFF0D6",560)),nues=("#F3C3BE","#FFF1E8"),ton=_vers("#3E5C78","#FFF0DC",.24,1.),vitre="#8FB4C4",brume=("#FBE9E2",.62)),
    "jour":dict(ciel=("#3F9BDA","#97D3EC","#DDF0EE"),astre=((760,-260,"#FFFFF4",420),(900,-300,"#FFFFF4",380)),nues=("#D3E2EE","#FFFFFF"),ton=_vers("#1E5A50","#F6FBE8",.16,1.),vitre="#4F86A4",brume=None),
    "soir":dict(ciel=("#33408A","#8C78BE","#FFA98A"),astre=((250,690,"#FFC08A",520),(1540,660,"#FFB58C",420)),nues=("#8F6FA8","#FFB3A0"),ton=_vers("#141F55","#D79AC4",.52,.80),vitre="#FFCB6A",brume=None),
    "nuit":dict(ciel=("#0F1B42","#203468","#41598E"),astre=((400,170,"#8FA8DC",250),(1700,60,"#5A74B0",300)),nues=("#2A3E72","#5870A6"),ton=_vers("#050F33","#86B4F2",.76,.70),vitre="#FFC25A",brume=None)}
def bosse(x,rng,amp,per): return sum(amp/(k+1)*np.sin(x/per*(k+1.3)*2*np.pi+rng.uniform(0,6)) for k in range(3))
def vue(k,heure="or"):
    E=HEURES[heure]; brut=h; tt=E["ton"]; c_=E["ciel"]; rng=np.random.default_rng((21,8)[k]); y,x=np.mgrid[0:H,0:W].astype(np.float32); HOR=770; im=fondu(brut(c_[0]),brut(c_[1]),(y/HOR)**.9); im=fondu(im,brut(c_[2]),np.clip((y/HOR-.45)/.55,0,1)**1.3*.95)
    sx,sy,sc,sr=E["astre"][k]; d=np.hypot(x-sx,(y-sy)*1.05); im=fondu(im,brut(sc),np.exp(-(d/sr)**1.3)*.95)
    if heure=="nuit":
        if k==0: cv2.circle(im,(400,170),46,brut("#FFF6DE").tolist(),-1,cv2.LINE_AA); [cv2.circle(im,(400+u,170+v),r,brut("#E6DCC4").tolist(),-1,cv2.LINE_AA) for u,v,r in((-14,-8,9),(12,14,12),(16,-16,6))]
    for cx,cy,s in(((980,250,1.25),(560,420,.8),(1370,470,.75),(110,400,.7)) if k==0 else ((420,240,1.3),(960,400,.8),(1250,250,.7),(120,470,.6))):      # nuages
        for i in range(26): a=np.clip(rng.normal(0,.85),-1.45,1.45); q=rng.random(); px,py,r=cx+a*105*s,cy-abs(rng.normal(0,34))*s*np.exp(-a*a*.5)+q*14*s,s*rng.uniform(26,56)*np.exp(-a*a*.22); c=brut(E["nues"][0])*(1-q)+brut(E["nues"][1])*q; cv2.circle(im,(int(px),int(py)),int(r),c.tolist(),-1,cv2.LINE_AA)
    X=np.arange(W)
    for base,amp,per,c1,c2 in((640,34,900,"#93B7C4","#B9CFC0"),(690,26,620,"#7FA98F","#B4C582"),(728,16,520,"#6F9F5E","#BFCB62")):      # collines
        l=base+bosse(X,rng,amp,per); m=np.clip(y-l[None],0,1); t=np.clip((y-l[None])/90,0,1); im=fondu(im,fondu(tt(h(c2)),tt(h(c1)),t),m)
    V1=[tt(h(c)) for c in("#1F4A4A","#2C6A4C","#4E8E48","#8DB548","#D8D660","#FBEE92")]; V2=[tt(h(c)) for c in("#24504F","#3A7552","#6A9C4C","#A9C152","#EBD96A","#FFF2A6")]; V3=[tt(h(c)) for c in("#4C3A3A","#8A4B34","#C9703A","#EBA046","#FBD26A","#FFEFAE")]
    def tronc(px,py,hh,l): cv2.fillPoly(im,[np.array(((px-l,py),(px-l*.5,py-hh),(px+l*.5,py-hh),(px+l,py)),np.int32)],tt(h("#5B4238")).tolist(),cv2.LINE_AA)
    if k==0:      # la petite maison
        cv2.rectangle(im,(930,668),(1040,752),tt(h("#F7E3C0")).tolist(),-1); cv2.rectangle(im,(1006,668),(1040,752),tt(h("#C9A995")).tolist(),-1); cv2.fillPoly(im,[np.array(((916,672),(946,622),(1026,622),(1054,672)),np.int32)],tt(h("#D9694A")).tolist(),cv2.LINE_AA); cv2.rectangle(im,(998,600),(1012,632),tt(h("#B85540")).tolist(),-1); [cv2.rectangle(im,(u,694),(u+16,716),tt(h("#5E8FA6")).tolist(),-1) for u in(942,974)]
    for px,py,rx,ry,V,hh in(((300,560,190,165,V1,200),(820,610,95,105,V2,120),(1290,560,170,185,V3,190),(620,680,70,58,V1,60)) if k==0 else ((250,540,200,190,V2,210),(760,600,120,130,V1,140),(1330,590,150,150,V2,170))): tronc(px,py+ry+hh*.42,hh,max(7,rx*.075)); houppe(im,rng,px,py,rx,ry,V,int(70+rx*.35))
    l=790+bosse(X,rng,9,700); m=np.clip(y-l[None],0,1); im=fondu(im,fondu(tt(h("#C9D05E")),tt(h("#5F9A4C")),np.clip((y-l[None])/210,0,1)),m)      # la prairie, rayée de soleil
    b=cv2.GaussianBlur(rng.normal(size=(H,W)).astype(np.float32),(0,0),sigmaX=60,sigmaY=7); im=fondu(im,tt(h("#EFE07A")),np.clip(b/b.std()-.35,0,1)*m*.75)
    for px in np.arange(-20,W+60,105): houppe(im,rng,px+rng.uniform(-20,20),822+rng.uniform(-10,12),rng.uniform(62,92),rng.uniform(34,52),(V1,V2)[int(rng.random()*2)],34,(.26,.46))
    for i in range(520): px,py=rng.uniform(0,W),rng.uniform(806,1010); s=1.6+(py-800)/38; c=tt(h(("#E8503F","#FFF4DC","#F6C437","#F29BB0","#FFFFFF","#7C7CC4")[int(rng.random()*6)])); cv2.ellipse(im,(int(px),int(py)),(int(s*1.35),int(s)),float(rng.uniform(0,90)),0,360,c.tolist(),-1,cv2.LINE_AA)
    if E["brume"]: im=fondu(im,brut(E["brume"][0]),np.exp(-((y-735)/95)**2)*E["brume"][1]*(.75+.25*np.sin(x/210+k)))      # la brume du matin dort au pied des collines
    if heure in("soir","nuit") and k==0:      # la petite maison est allumée
        d=np.hypot(x-966,(y-712)*1.1); im=np.minimum(im+brut("#FF9A3C")*(np.exp(-(d/70)**1.3)*.30)[...,None],1); [cv2.rectangle(im,(u-1,692),(u+17,718),brut("#FFD98A").tolist(),-1) for u in(942,974)]
    num=np.zeros((H,W),np.int32); p=peint(im,num,[(30,3.2,1,0,.05,.05,.035),(16,3.4,.95,.05,.06,.06,.04),(8,3.2,.95,.10,.07,.06,.04),(4.2,3.,.95,.17,.06,.04,.03)],np.full((H,W),.08,np.float32),graine=k+3,vague=.5)
    if heure in("soir","nuit"):      # les étoiles, d'une pointe de pinceau ; le soir, les toutes premières seulement
        e=np.random.default_rng(40+k); ciel=np.abs(p-cv2.GaussianBlur(p,(0,0),9)).max(-1)<.05
        for i in range(210 if heure=="nuit" else 26):
            px,py=int(e.uniform(4,W-4)),int(e.uniform(4,560 if heure=="nuit" else 240)); r=float(e.choice((1.5,2.2,3.3),p=(.55,.33,.12))); f=e.uniform(.55,1.)*(1-py/900)
            if ciel[py,px] and p[py,px,2]<.80 and p[py,px,2]>p[py,px,1]*1.15 and not(k==0 and heure=="nuit" and np.hypot(px-400,py-170)<150): t=np.clip((r+.8-np.hypot(x-px,y-py))/1.2,0,1)*f; p=p+(brut("#F4F6FF")-p)*t[...,None]
    return p
def terrasse(heure="or"):      # devant la porte, vue de dessus : l'herbe en haut (loin), de grandes dalles claires en bas (contre la maison). 6,6 m × 2,7 m
    tt=HEURES[heure]["ton"]; rng=np.random.default_rng(12); L,l=628,1536; y,x=np.mgrid[0:L,0:l].astype(np.float32); im=fondu(h("#A9BF55"),h("#6FA24C"),y/L*1.3); b=cv2.GaussianBlur(rng.normal(size=(L,l)).astype(np.float32),(0,0),sigmaX=50,sigmaY=9); im=fondu(im,h("#EFE07A"),np.clip(b/b.std()-.2,0,1)*.7)
    def fleurs(n,y0,y1):
        for i in range(n): c=h(("#E8503F","#FFF4DC","#F6C437","#F29BB0","#FFFFFF","#7C7CC4")[int(rng.random()*6)]); s=rng.uniform(2.6,5); cv2.ellipse(im,(int(rng.uniform(0,l)),int(rng.uniform(y0,y1))),(int(s*1.3),int(s)),float(rng.uniform(0,90)),0,360,c.tolist(),-1,cv2.LINE_AA)
    fleurs(260,0,300); haut=318
    for r in range(4):      # les dalles, un peu de travers, l'herbe entre elles
        y0=haut+r*80; u=-rng.uniform(0,120)
        while u<l:
            w=rng.uniform(110,190); j=3.5; p=np.array(((u+j,y0+j),(u+w-j,y0+j),(u+w-j,y0+80-j),(u+j,y0+80-j)))+rng.normal(0,2.2,(4,2)); c=(h("#F3DDBD")*(1-(q:=rng.random()))+h("#E2BFA0")*q)*rng.uniform(.94,1.05); cv2.fillPoly(im,[(p*16).astype(np.int32)],(c*.72*np.array((.95,.92,1.1),np.float32)).tolist(),cv2.LINE_AA,4); cv2.fillPoly(im,[((p*.94+p.mean(0)*.06-(1,1.5))*16).astype(np.int32)],c.tolist(),cv2.LINE_AA,4); u+=w
    im=np.apply_along_axis(tt,2,np.clip(im,0,1)) if heure!="or" else im; return peint(np.clip(im,0,1),np.zeros((L,l),np.int32),[(16,3.4,1,0,.05,.05,.035),(8,3.4,.95,.05,.05,.05,.04),(4,3.,.95,.12,.05,.04,.03)],np.full((L,l),.08,np.float32),graine=9,vague=.4)
