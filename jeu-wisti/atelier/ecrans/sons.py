# Les petits sons de l'interface et la mélodie de la boîte à musique : tout est composé et calculé ici.
import sys,os,wave,numpy as np; O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=44100; rng=np.random.default_rng(3)
def note(f,dure,decroit,part=((1,1.),),attaque=.002):
    t=np.arange(int(dure*F))/F; return sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t*decroit*(1+.55*(r-1))) for r,a in part)*np.minimum(t/attaque,1)
def pose(L,duree):
    o=np.zeros(int(duree*F)); [np.add.at(o,np.arange(int(t*F),min(int(t*F)+len(x),len(o))),x[:max(len(o)-int(t*F),0)]) for t,x in L]; return o
def fondu(x): n=min(len(x),int(.012*F)); x=x.copy(); x[-n:]*=np.linspace(1,0,n); return x
def ecrit(nom,x,crete=.6,f=F):
    x=x/np.abs(x).max()*crete
    with wave.open(O+nom+".wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(f); w.writeframes((x*32767).astype("<i2").tobytes())
    print(nom,round(len(x)/f,2),"s")
BOIS=((1,1.),(2.76,.35),(5.4,.12)); LAME=((1,1.),(2.0,.16),(6.27,.13)); midi=lambda n: 440*2**((n-69)/12)
def souffle(d,k): x=rng.normal(size=int(d*F)); x=np.convolve(x,np.ones(9)/9,"same"); return x*np.exp(-np.arange(len(x))/F*k)
ecrit("ui_clic",fondu(note(880,.09,55,BOIS)+.10*souffle(.09,160)),.42)
ecrit("ui_retour",fondu(note(587,.11,45,BOIS)+.10*souffle(.11,150)),.42)
ecrit("ui_ouvre",fondu(pose([(0,note(659,.25,20,BOIS)),(.075,note(988,.30,17,BOIS))],.36)),.45)
ecrit("ui_message",fondu(pose([(0,note(784,.2,26,BOIS)),(.06,note(1047,.24,24,BOIS))],.30)),.36)
ecrit("ui_piece",fondu(pose([(0,note(1568,.4,16,LAME)),(.07,note(2093,.5,12,LAME))],.6)),.40)
ecrit("ui_gagne",fondu(pose([(i*.105,note(midi(n),.9,6.5,LAME)) for i,n in enumerate((77,81,84,89))]+[(.46,note(midi(93),1.1,5,LAME))],1.6)),.46)
# aménager : prendre, poser, ranger, acheter, et « ça ne va pas là »
if "maison" in sys.argv[1:]:
    ecrit("ui_prend",fondu(pose([(0,note(523,.10,40,BOIS)),(.045,note(698,.13,34,BOIS))],.20)+.06*souffle(.20,90)),.34)
    ecrit("ui_pose",fondu(pose([(0,note(196,.16,34,BOIS)),(.012,note(392,.10,46,BOIS))],.22)+.22*souffle(.22,120)),.46)
    ecrit("ui_refuse",fondu(pose([(0,note(330,.13,30,BOIS)),(.095,note(262,.17,24,BOIS))],.30)),.36)
    ecrit("ui_range",fondu(pose([(0,note(784,.12,34,BOIS)),(.06,note(659,.12,34,BOIS)),(.12,note(494,.20,24,BOIS))],.36)+.10*souffle(.36,30)),.38)
    ecrit("ui_achete",fondu(pose([(0,note(1568,.4,16,LAME)),(.06,note(2093,.5,12,LAME)),(.13,note(2637,.6,9,LAME))],.75)),.40); sys.exit()
# une petite valse en fa, 16 mesures ; chaque lame continue de sonner sur la suivante, et la fin rejoint le début
CHANT=[[84,0,81],[86,84,81],[79,0,82],[81,0,0],[77,81,86],[84,0,88],[86,82,79],[81,0,0],[89,0,88],[86,0,81],[82,86,84],[79,0,0],[81,84,89],[88,86,82],[79,81,76],[77,0,0]]
BASSE=dict(F=(65,72,69),D=(62,69,65),G=(55,70,62),C=(60,67,64),B=(58,70,65)); ACC="FDGFDCGFFDBCFBCF"; T=60/104; L=[]
for m,(c,a) in enumerate(zip(CHANT,ACC)):
    for b in range(3):
        t=(m*3+b)*T+rng.uniform(0,.008)
        if c[b]: L.append((t,(.95 if b==0 else .78)*note(midi(c[b]),3.2,2.5,LAME)))
        L.append((t+.004,(.34 if b==0 else .20)*note(midi(BASSE[a][b]),2.8,2.7,LAME)))
D=48*T; x=pose(L,D+3.4); n=int(D*F); y=x[:n].copy(); y[:len(x)-n]+=x[n:]      # la résonance de la fin revient au début : la boucle ne s'entend pas
k=int(.016*F); echo=np.roll(y,int(.031*F))*.16+np.roll(y,int(.057*F))*.10; y=y+echo; y=np.convolve(y,np.array([.25,.5,.25]),"same")[::2]; ecrit("boite_a_musique",y,.62,F//2)
# dehors : l'air dans les feuilles et quelques oiseaux, en boucle ; puis l'eau de la fontaine
def boucle(x,D,k=1.5):      # la fin se fond dans le début
    n=int(D*F2); m=int(k*F2); y=x[:n].copy(); r=np.sqrt(np.linspace(0,1,m)); y[:m]=y[:m]*r+x[n:n+m]*np.sqrt(1-r*r); return y
def bande(n,a,b,g):      # un souffle entre deux hauteurs
    X=np.fft.rfft(np.random.default_rng(g).normal(size=n)); f=np.fft.rfftfreq(n,1/F2); X*=1/(1+(np.maximum(f,1)/b)**4)*(1-1/(1+(f/a)**4))/np.sqrt(np.maximum(f,60)/60); y=np.fft.irfft(X,n); return y/y.std()
def lent(n,s,g): q=np.random.default_rng(g).normal(size=int(n/F2/s)+4); return np.interp(np.arange(n)/F2/s,np.arange(len(q)),q)
F2=22050; D=26.; n=int((D+2)*F2); feuilles=bande(n,500,3800,1)*(.55+.45*np.clip(.5+.5*lent(n,2.4,2),0,1.4))+.5*bande(n,120,700,3)*(.5+.5*np.clip(lent(n,3.5,4),0,1.4)); feuilles*=.022
def oiseau(motif,haut):      # chaque note glisse ; motif : (départ, durée, hauteur, glissé, force)
    fin=max(a+b for a,b,*_ in motif)+.05; y=np.zeros(int(fin*F2))
    for a,b,h,gl,v in motif:
        t=np.arange(int(b*F2))/F2; f=haut*h*(1+gl*(t/b)+.012*np.sin(2*np.pi*31*t)); e=np.sin(np.pi*np.minimum(t/b,1))**1.3; q=np.sin(2*np.pi*np.cumsum(f)/F2)+.12*np.sin(4*np.pi*np.cumsum(f)/F2); i=int(a*F2); y[i:i+len(q)]+=v*e*q
    return y
MESANGE=[(i*.23+j*.11,.085,(1.0,.80)[j],-.03,.9-.1*j) for i in range(4) for j in(0,1)]; ROUGE=[(0,.16,1.0,.18,.7),(.19,.07,1.35,-.2,.8),(.28,.06,1.15,.1,.7),(.36,.24,.95,.35,.8),(.64,.05,1.5,-.1,.6),(.71,.05,1.42,-.1,.6),(.78,.05,1.5,-.1,.5),(.86,.2,1.05,-.25,.6)]; PIAF=[(i*.17,.07,1.0+.06*(i%2),-.22,.8) for i in range(3)]
g=np.random.default_rng(12); x=feuilles.copy()
for t,m,h,v in((.9,ROUGE,3300,.085),(4.6,PIAF,3700,.05),(7.4,MESANGE,4300,.055),(10.9,ROUGE,3050,.035),(13.2,PIAF,3900,.07),(15.8,ROUGE,3500,.08),(19.4,MESANGE,4500,.03),(21.6,PIAF,3500,.05),(23.7,MESANGE,4200,.05)):
    q=oiseau(m,h)*v; i=int(t*F2); x[i:i+len(q)]+=q
    for r,k in((.043,.30),(.081,.18),(.13,.10)): i2=i+int(r*F2); x[i2:i2+len(q)]+=q*k*g.uniform(.8,1.1)      # l'écho des façades
ecrit("dehors",boucle(x,D),.40,F2)
D=7.; n=int((D+2)*F2); eau=bande(n,350,5200,21)*.05*(1+.12*lent(n,.09,22)); g=np.random.default_rng(23)
for _ in range(620):      # chaque goutte est une petite bulle qui sonne
    t=g.uniform(0,D+1.7); f=g.uniform(420,2300); d=g.uniform(.018,.07); q=np.arange(int(d*F2))/F2; b=np.sin(2*np.pi*f*(q+q*q*g.uniform(1,6)))*np.exp(-q*g.uniform(50,130)); i=int(t*F2); m=min(len(b),n-i); eau[i:i+m]+=b[:m]*g.uniform(.03,.17)
ecrit("fontaine",boucle(eau,D,1.2),.5,F2)
