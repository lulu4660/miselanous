"""Les bruits de la vie de Wisti : ses pas, ses repas, sa langue, ses griffes, les caresses, la brosse, les jouets. Tout est calculé ici, rien n'est enregistré.
python3 atelier/ecrans/bruitages.py : écrit sons/v_*.wav (joués par scripts/bruitages.gd)."""
import os,wave,numpy as np; from scipy.signal import butter,sosfilt,fftconvolve
O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=44100; g=np.random.default_rng(11); T=lambda d: np.arange(int(d*F))/F
def passe(x,f,quoi="low",n=2): return sosfilt(butter(n,f,quoi,fs=F,output="sos"),x)
bande=lambda d,a,b,n=2: (lambda y:y/y.std())(passe(g.normal(size=int(d*F)+400),[a,b],"band",n)[400:])
cloche=lambda t,m,s: np.exp(-((t-m)/s)**2)
def colle(L,d): o=np.zeros(int(d*F)); [np.add.at(o,np.arange(int(t*F),min(int(t*F)+len(x),len(o))),x[:max(len(o)-int(t*F),0)]) for t,x in L]; return o
def ecrit(nom,x,crete=.5,f=F,boucle=False):
    if not boucle: n=min(len(x),int(.006*F)); x=x.copy(); x[-n:]*=np.linspace(1,0,n)
    x=x/np.abs(x).max()*crete
    if f!=F: x=passe(np.r_[x,x,x] if boucle else x,f*.42,"low",4); x=(x[len(x)//3:2*len(x)//3] if boucle else x)[::F//f]
    with wave.open(O+"v_"+nom+".wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(f); w.writeframes((x*32767).astype("<i2").tobytes())
def en_boucle(x,d,k=.4): n=int(d*F); m=int(k*F); y=x[:n].copy(); r=np.sqrt(np.linspace(0,1,m)); y[:m]=y[:m]*r+x[n:n+m]*np.sqrt(1-r*r); return y
def lent(n,s): return np.interp(np.arange(n)/F/s,np.arange(int(n/F/s)+3),g.normal(size=int(n/F/s)+3))
# --- ses coussinets : un tout petit coup mou, et parfois le bout d'une griffe sur le bois
def coussinet(grave,mou,clair,d=.10): t=T(d); f=grave*(1+.7*np.exp(-t*70)); return np.sin(2*np.pi*np.cumsum(f)/F)*np.exp(-t*48)*np.minimum(t/.004,1)+mou*bande(d,180,clair)*np.exp(-t*62)*np.minimum(t/.003,1)
def griffe(h): t=T(.018); return np.sin(2*np.pi*h*t)*np.exp(-t*420)+.4*bande(.018,2500,8000)*np.exp(-t*600)
for i in range(4):
    x=coussinet(g.uniform(105,135),.30,1300); y=colle([(0,x)]+[(g.uniform(.004,.030),griffe(g.uniform(2600,4200))*g.uniform(.03,.10)) for _ in range(2 if i%2 else 1)],.11); ecrit("pas_bois%d"%i,y,.5,22050)
    ecrit("pas_tapis%d"%i,coussinet(g.uniform(70,88),.55,480,.11),.5,22050)
    t=T(.13); h=bande(.13,1800,7500)*(cloche(t,.025,.016)+.6*cloche(t,.066,.022)); grains=colle([(g.uniform(0,.1),griffe(g.uniform(1500,5000))*g.uniform(.1,.6)) for _ in range(9)],.13); ecrit("pas_herbe%d"%i,.20*h+.12*grains+.5*np.pad(coussinet(75,.4,400,.11),(0,len(t)-len(T(.11)))),.45)
    t=T(.12); ecrit("pas_pave%d"%i,coussinet(g.uniform(120,150),.55,2400,.12)+.10*bande(.12,2500,6500)*np.exp(-t*70),.5,22050)
for i in range(2):      # il retombe : tout son poids, quatre pattes à peine décalées
    ecrit("tombe_bois%d"%i,colle([(a,coussinet(g.uniform(62,80),.42,1100,.22)*v) for a,v in((0,1),(.024,.8),(.055,.55),(.071,.5))]+[(.01+.02*k,griffe(3000+500*k)*.10) for k in range(3)],.32),.75,22050)
    ecrit("tombe_tapis%d"%i,colle([(a,coussinet(g.uniform(52,64),.6,420,.22)*v) for a,v in((0,1),(.022,.8),(.05,.55),(.07,.5))],.32),.75,22050)
# --- à table
def croque():
    L=[]
    for _ in range(g.integers(5,9)): d=g.uniform(.006,.022); t=T(d); h=g.uniform(1400,5200); L.append((abs(g.normal(0,.028)),(np.sin(2*np.pi*h*t)*.6+bande(d,900,8500)*.5)*np.exp(-t*g.uniform(160,380))*g.uniform(.3,1)))
    t=T(.12); return passe(colle(L,.14),6500)+.10*np.pad(bande(.12,350,1500)*np.exp(-t*34),(0,int(.14*F)-len(t)))
for i in range(5): ecrit("croque%d"%i,croque(),.5)
for i in range(4):      # la langue frappe l'eau et la soulève : un petit « lap » rond, une goutte
    t=T(.10); f0=g.uniform(430,620); f=f0*(1+1.5*(t/.05)**1.5*(t<.05)+1.5*(t>=.05)); lap=np.sin(2*np.pi*np.cumsum(f)/F)*np.minimum(t/.003,1)*np.exp(-t*52); ecrit("lape%d"%i,colle([(0,lap),(0,.22*bande(.05,900,5200)*np.exp(-T(.05)*95)),(g.uniform(.05,.075),(lambda q:np.sin(2*np.pi*g.uniform(1300,1900)*(q+4*q*q))*np.exp(-q*110)*.28)(T(.05)))],.15),.42)
for i in range(4):      # une langue râpeuse sur le poil
    d=g.uniform(.17,.23); t=T(d); e=np.sin(np.pi*np.minimum(t/d,1))**1.4; rape=.55+.45*np.abs(np.sin(np.pi*g.uniform(75,100)*t)); ecrit("leche%d"%i,bande(d,1700,6200)*e*rape+.35*bande(d,350,1100)*e,.36)
# --- ses griffes dans le tapis : des boucles de laine qui lâchent l'une après l'autre
for i in range(4):
    d=g.uniform(.24,.32); t=0.; L=[]
    while t<d-.03: L.append((t,(griffe(g.uniform(900,2300))+.7*bande(.018,500,3800)*np.exp(-T(.018)*260))*np.sin(np.pi*(t+.02)/d)*g.uniform(.5,1))); t+=g.uniform(.008,.017)
    x=colle(L,d+.03); t=T(d+.03)[:len(x)]; ecrit("griffe%d"%i,x+.16*bande(d+.03,400,2600)[:len(x)]*np.sin(np.pi*np.minimum(t/d,1)),.5)
# --- ta main, la brosse, ses jouets (en boucle : le jeu règle leur force selon le geste)
n=int(2.6*F); x=bande(2.6,650,3400)*(1+.28*lent(n,.05))+.5*bande(2.6,3400,8000)*(1+.5*lent(n,.02)); ecrit("caresse",en_boucle(x,2.),.30,F,True)
t=T(2.6); poils=np.zeros(n)
for a in np.sort(g.uniform(0,2.58,2100)): i=int(a*F); q=int(.004*F); poils[i:i+q]+=g.uniform(.2,1)*g.normal(size=len(poils[i:i+q]))*np.exp(-np.arange(len(poils[i:i+q]))/60)
ecrit("brosse",en_boucle(passe(poils,[1300,8200],"band")*3+.35*bande(2.6,900,5000)*(1+.2*lent(n,.04)),2.),.34,F,True)
ecrit("roule",en_boucle(bande(2.6,90,420)*(1+.35*np.sin(2*np.pi*7*t))+.10*bande(2.6,900,2400),2.),.40,22050,True)
L=[]; a=0.
while a<2.6: L.append((a,griffe(g.uniform(2300,2900))*g.uniform(.6,1))); L.append((a+.009,griffe(1500)*.5)); a+=1/44
ecrit("mecanique",en_boucle(colle(L,2.6)+.05*np.sin(2*np.pi*88*t)+.03*bande(2.6,500,2500),2.,.0227),.30,F,True)
def couic(h,d): t=T(d); f=h*(1+.33*np.sin(np.pi*t/d)); p=2*np.pi*np.cumsum(f)/F; return (np.sin(p)+.35*np.sin(2*p)+.12*np.sin(3*p))*np.sin(np.pi*t/d)**.7+.10*bande(d,2500,7000)*np.sin(np.pi*t/d)
for i in range(2): ecrit("couic%d"%i,colle([(0,couic(1500+160*i,.10)),(.13,.7*couic(1750+160*i,.075))],.23),.30)
def grelot(): f=g.uniform(3100,3400); t=T(.45); return sum(a*np.sin(2*np.pi*f*r*t+g.uniform(0,6))*np.exp(-t*d) for r,a,d in((1,1,11),(1.51,.6,15),(2.09,.45,20),(2.93,.2,30)))
for i in range(3): ecrit("grelot%d"%i,colle([(max(0,k*.052+g.normal(0,.012)) if k else 0,grelot()*v) for k,v in enumerate((1,.7,.8,.4)[:g.integers(3,5)])],.62),.30)
for i in range(3): d=.20+.03*i; t=T(d); x=bande(d,500,2600)*cloche(t,d*.45,d*.20)+.45*bande(d,2600,8000)*cloche(t,d*.55,d*.15); ecrit("fouette%d"%i,x,.34)
for i in range(3): t=T(.09); ecrit("tape%d"%i,coussinet(g.uniform(150,190),.5,1500,.09),.5,22050)
for i in range(2):      # la balle, selon où elle rebondit
    t=T(.14); ecrit("rebond_bois%d"%i,np.sin(2*np.pi*(g.uniform(150,175)*t+1.6*(1-np.exp(-55*t))))*np.exp(-t*36)+.30*np.sin(2*np.pi*g.uniform(560,700)*t)*np.exp(-t*80)+.10*bande(.14,1500,5000)*np.exp(-t*160),.6,22050); ecrit("rebond_tapis%d"%i,coussinet(g.uniform(95,115),.5,520,.14),.55,22050)
d=.5; t=T(d); ecrit("prend",bande(d,350,2400)*(cloche(t,.10,.07)+.7*cloche(t,.27,.09)),.22,22050)      # on le soulève : le poil et les manches se frôlent
# --- la pièce, fenêtre fermée : le jardin, de loin (il faut sons/dehors.wav, fait par sons.py)
with wave.open(O+"dehors.wav") as w: q=np.frombuffer(w.readframes(w.getnframes()),"<i2")/32768; f2=w.getframerate()
s=lambda x,f,n=2: sosfilt(butter(n,f,"low",fs=f2,output="sos"),np.r_[x[-f2:],x])[f2:]
y=s(q,1500)+.20*q; k=int(.09*f2); y=y+.35*s(np.roll(y,k),1200)+.22*s(np.roll(y,int(k*1.9)),900); y=y/np.abs(y).max()*.4
with wave.open(O+"dedans.wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(f2); w.writeframes((y*32767).astype("<i2").tobytes())
# --- dehors, sur quoi il marche : 0 l'herbe, 1 les pavés et les dalles, 2 la terre (decor/quartier/pas.png, une case tous les 10 cm)
from PIL import Image
Q=O+"../decor/quartier/"
if os.path.exists(Q+"zones.png"):
    z=np.stack([np.array(c.resize((400,320),4)) for c in Image.open(Q+"zones.png").split()],-1)/255; dur=np.maximum(z[...,0],z[...,1]); mou=np.maximum(z[...,2],z[...,3]); Image.fromarray(np.where((dur>.42)&(dur>=mou),255,np.where(mou>.42,128,0)).astype("uint8")).save(Q+"pas.png")
# --- la pluie : mille petites gouttes dans l'herbe et sur les feuilles, et la même entendue derrière une vitre
g=np.random.default_rng(61); D=6.5; n=int(D*F)
def gouttes(combien,a,b,duree):
    o=np.zeros(n+F)
    for _ in range(combien): d=g.uniform(*duree); t=T(d); h=g.uniform(a,b); i=int(g.uniform(0,D)*F); x=(np.sin(2*np.pi*h*t*(1+.25*t/d))+.6*g.normal(size=len(t)))*np.exp(-t*5.5/d)*g.uniform(.15,1)**2; o[i:i+len(x)]+=x
    return o[:n]
q=.55*bande(D,900,7000,1)[:n]*(1+.16*lent(n,.35))+.35*bande(D,250,900)[:n]*(1+.2*lent(n,.5)); x=q+1.5*gouttes(1500,1200,4800,(.004,.014))+1.1*gouttes(260,480,1500,(.012,.030))
ecrit("pluie",en_boucle(x,6.),.42,22050,True)
y=1.5*passe(q,700,"low",2)+1.2*passe(gouttes(520,900,2400,(.006,.018)),2600)+.9*gouttes(46,520,1100,(.018,.045)); ecrit("carreau",en_boucle(y,6.),.40,22050,True)
# --- le vent dans les branches, et le tonnerre : tout près il craque puis roule, au loin il ne fait que rouler
g=np.random.default_rng(97); D=8.6; n=int(D*F); souffle=(.35+.65*np.clip(lent(n,1.1)*.5+.5,0,1.4)); v=.9*bande(D,160,620,1)[:n]*souffle+.35*bande(D,620,1900,1)[:n]*souffle**2.2+.10*bande(D,2500,5200,1)[:n]*souffle**3
ecrit("vent",en_boucle(v,8.),.42,22050,True)
def tonnerre(D,craque,roule):
    n=int(D*F); t=T(D)[:n]; x=bande(D,38,150,1)[:n]*np.clip(.55+.75*lent(n,.22),0,2)*np.exp(-t*roule)*np.clip(t*(9 if craque else 1.8),0,1)
    x=x*2.4+.8*bande(D,150,420,1)[:n]*np.clip(.3+.8*lent(n,.12),0,2)*np.exp(-t*roule*1.7)*np.clip(t*9,0,1)
    if craque:
        for i in range(9): i0=int((.02+.30*g.uniform()**1.5)*F); d=g.uniform(.05,.16); c=bande(d,500,5200,1)*np.exp(-T(d)*g.uniform(24,50))*g.uniform(.5,1.5); m=min(len(c),n-i0); x[i0:i0+m]+=c[:m]*1.5
    return x*np.clip((D-t)*2,0,1)
ecrit("tonnerre0",tonnerre(4.6,True,.85),.80,22050); ecrit("tonnerre1",tonnerre(5.4,False,.60),.55,22050)
# --- la chatière : le battant de plastique tape dans son cadre, l'aimant claque, et il vibre un peu
g=np.random.default_rng(47)
def battant(h): t=T(.16); return sum(a*np.sin(2*np.pi*h*r*t+g.uniform(0,6))*np.exp(-t*d) for r,a,d in((1,1,44),(1.62,.6,60),(2.4,.35,85),(3.9,.18,120)))+.55*bande(.16,500,3200)*np.exp(-t*95)
for i in range(3): ecrit("chatiere%d"%i,colle([(0,battant(g.uniform(300,350))),(g.uniform(.020,.034),.45*battant(g.uniform(380,440))),(.002,griffe(g.uniform(2300,2900))*.35)],.24),.42,22050)
# --- la litière : des milliers de petits grains (la pelle qui laboure, le sable qui passe entre les fentes, le sac qu'on verse)
def pluie_de_grains(d,combien,bas,haut,mort): x=np.zeros(int(d*F)); q=int(.0035*F); e=np.exp(-np.arange(q)/F*mort); [np.add.at(x,np.arange(i,i+q),g.uniform(.15,1)**2*np.sin(2*np.pi*g.uniform(bas,haut)*np.arange(q)/F)*e) for i in g.integers(0,len(x)-q,combien)]; return x/x.std()
n=int(2.6*F); ecrit("sable",en_boucle((pluie_de_grains(2.6,5200,900,4200,900)+.55*bande(2.6,300,1700))*(1+.30*lent(n,.05)),2.),.34,F,True)
ecrit("tamis",en_boucle((pluie_de_grains(2.6,4200,2600,7600,1500)+.22*bande(2.6,3000,9000))*(1+.25*lent(n,.03)),2.),.22,F,True)
ecrit("verse",en_boucle((pluie_de_grains(2.6,9000,1400,6200,1100)+.40*bande(2.6,700,5200))*(1+.16*lent(n,.09)),2.),.30,F,True)
for i in range(3): t=T(.12); ecrit("motte%d"%i,coussinet(g.uniform(170,230),.4,900,.12)+.16*np.pad(pluie_de_grains(.09,150,1200,4200,900),(0,int(.12*F)-int(.09*F)))*np.exp(-t*30),.46,22050)
for i in range(3):      # ploc : au fond du seau, dans son sac
    t=T(.30); f=g.uniform(150,185); ecrit("seau%d"%i,np.sin(2*np.pi*(f*t+.9*(1-np.exp(-40*t))))*np.exp(-t*24)+.32*np.sin(2*np.pi*f*2.7*t)*np.exp(-t*38)+.10*bande(.30,1800,6500)*(np.exp(-t*30)+.5*cloche(t,.07,.02)),.60,22050)
for i in range(4): d=g.uniform(.20,.27); t=T(d); ecrit("creuse%d"%i,(pluie_de_grains(d,520,900,4600,900)+.7*bande(d,350,2200))*np.sin(np.pi*np.minimum(t/d,1))**1.3*(1+.3*np.sin(np.pi*t/d*3)),.42,22050)
