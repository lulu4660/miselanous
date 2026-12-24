# Les petits sons de l'interface et la mélodie de la boîte à musique : tout est composé et calculé ici.
import os,wave,numpy as np; O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=44100; rng=np.random.default_rng(3)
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
t=np.arange(int(.12*F))/F; ecrit("ui_rebond",fondu(np.sin(2*np.pi*(95*t+55/38*(1-np.exp(-38*t))))*np.exp(-t*42)+.25*note(420,.12,75)),.5)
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
