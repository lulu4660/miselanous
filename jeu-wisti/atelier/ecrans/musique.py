"""La musique du jeu, composée et jouée ici : une guitare douce et un piano feutré à la maison, un ukulélé et un siffleur en balade.
python3 atelier/ecrans/musique.py : écrit sons/musique_maison.ogg et sons/musique_balade.ogg (il faut ffmpeg)."""
import os,subprocess,wave,numpy as np; from numba import njit; from scipy.signal import fftconvolve,butter,sosfilt
O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=44100; rng=np.random.default_rng(7); midi=lambda n: 440*2**((n-69)/12)
passe=lambda x,f,quoi="low",n=2: sosfilt(butter(n,f,quoi,fs=F,output="sos"),x)
@njit(cache=True)
def corde(x,P,g):      # une corde pincée : ce qui part revient, un peu plus doux à chaque tour
    n=len(x); b=.38; N=int(P-b); s=P-b-N; y=np.zeros(n); a0=(1-b)*(1-s); a1=(1-b)*s+b*(1-s); a2=b*s
    for i in range(n):
        r=0.
        if i>N+2: r=g*(a0*y[i-N]+a1*y[i-N-1]+a2*y[i-N-2])
        y[i]=x[i]+r
    return y
def pince(n,dure,t60,clair,force=1.):
    f=midi(n); P=F/f; m=int(dure*F); x=np.zeros(m); k=int(P)+1; b=rng.normal(size=k); b=passe(np.r_[b,b],min(clair*(.6+.4*force),15000))[k:]; b-=b.mean(); x[:k]=b; q=int(P*.17); x[q:q+k]-=.75*b   # le doigt pince près de la rosace
    y=corde(x,P,10**(-3*P/F/t60)); y=y+.55*passe(y,[95,125],"band")+.35*passe(y,[190,240],"band"); y*=np.minimum(np.arange(m)/60,1); y[-900:]*=np.linspace(1,0,900); return y/np.abs(y).max()*force
def piano(n,dure,force=1.):      # un piano droit, le feutre baissé
    f=midi(n); m=int((dure+1.1)*F); t=np.arange(m)/F; y=np.zeros(m)
    for k in range(1,11):
        h=f*k*np.sqrt(1+4e-4*k*k)
        if h>9000: break
        a=k**-1.55*np.exp(-k*.30*(1.25-.5*force)); d=(1.1+.55*k)*(f/260)**.45
        for det,ph in((-.0005,0),(.0006,1.3)): y+=a*np.sin(2*np.pi*h*(1+det)*t+ph)*(.72*np.exp(-t*d*1.9)+.28*np.exp(-t*d*.45))
    y*=np.minimum(t/.006,1)*np.where(t<dure,1,np.exp(-(t-dure)*7)); c=passe(rng.normal(size=2600),420)*np.exp(-np.arange(2600)/420); y[:2600]+=c/np.abs(c).max()*.16*np.abs(y).max(); return y/np.abs(y).max()*force
def lame(n,dure=1.8,force=1.): t=np.arange(int(dure*F))/F; f=midi(n); return force*sum(a*np.sin(2*np.pi*f*r*t)*np.exp(-t*d) for r,a,d in((1,1,2.6),(2.76,.25,6),(5.4,.09,13)))*np.minimum(t/.0025,1)
def nappe(ns,dure,force=1.):      # des cordes très loin derrière
    m=int((dure+1.2)*F); t=np.arange(m)/F; y=np.zeros((2,m))
    for n in ns:
        for i,d in enumerate((-.004,-.0015,.0019,.0043)): p=rng.uniform(0,1); s=((midi(n)*(1+d)*t+p)%1)*2-1; y[i%2]+=s
    y=np.stack([passe(passe(c,620),700) for c in y]); e=np.minimum(t/1.1,1)**1.5*np.where(t<dure,1,np.exp(-(t-dure)*3.2)); return y*e*force/len(ns)
def siffle(L):      # quelqu'un qui sifflote : les notes se lient, l'air passe un peu à côté ; L : (départ, durée, note) en secondes
    m=int((L[-1][0]+L[-1][1]+.4)*F); t=np.arange(m)/F; h=np.zeros(m); e=np.zeros(m)
    for a,d,n in L: i,j=int(a*F),min(int((a+d)*F),m); h[i:]=n; q=np.arange(j-i)/F; e[i:j]=np.maximum(e[i:j],np.minimum(q/.035,1)*np.minimum((d-q)/.07,1)*(.80+.20*np.exp(-q*3)))
    h=np.where(h==0,L[0][2],h); w=np.exp(-np.arange(4000)/(.014*F)); h=np.convolve(np.r_[np.full(4000,h[0]),h],w/w.sum())[4000:4000+m]; age=np.zeros(m)
    for a,d,n in L: i=int(a*F); age[i:]=t[i:]-a
    h=h+.16*np.sin(2*np.pi*5.3*t)*np.clip((age-.16)/.25,0,1); f=440*2**((h-69)/12); p=2*np.pi*np.cumsum(f)/F; e=passe(e,60); air=passe(rng.normal(size=m),[1500,5200],"band"); return e*(np.sin(p)+.05*np.sin(2*p)+.015*np.sin(3*p)+.030*air/air.std()*(.6+.4*np.sin(p)))
def salle(x,t60,part,g=3):      # l'écho d'une petite pièce, différent à chaque oreille
    m=int(t60*1.2*F); t=np.arange(m)/F; r=np.random.default_rng(g); o=[]
    for c in range(2):
        q=r.normal(size=m)*10**(-3*t/t60); q[:int(.012*F)]=0; q=passe(passe(q,3600),180,"high"); o.append(fftconvolve(x[c],q/np.sqrt((q*q).sum()))[:x.shape[1]+m])
    y=np.zeros((2,x.shape[1]+m-1)); y[:,:x.shape[1]]=x; return y+part*np.stack(o)[:,:y.shape[1]]
class Bande:      # on pose chaque son à sa place, de gauche (-1) à droite (1)
    def __init__(s,duree): s.x=np.zeros((2,int((duree+7)*F))); s.n=int(duree*F)
    def pose(s,t,y,fort=1.,ou=0.):
        i=max(int(t*F),0); a=(ou+1)*np.pi/4; g=np.array([np.cos(a),np.sin(a)])*np.sqrt(2)*fort; y=y if y.ndim==2 else np.stack([y,y]); m=min(y.shape[1],s.x.shape[1]-i); s.x[:,i:i+m]+=y[:,:m]*g[:,None]
    def fini(s,nom,t60,part,rms,hz=11000):
        y=salle(s.x,t60,part); z=y[:,:s.n].copy(); q=y[:,s.n:]; q=q[:,:s.n]; z[:,:q.shape[1]]+=q      # la fin résonne sur le début : la boucle ne s'entend pas
        z=np.stack([passe(passe(np.r_[c[-F:],c],hz),38,"high")[F:] for c in z]); z*=rms/z.std(); z=np.tanh(z*1.15)/1.15; print(nom,round(s.n/F,1),"s ; crête",round(np.abs(z).max(),2),"force",round(z.std(),3))
        tmp=O+nom+".tmp.wav"
        with wave.open(tmp,"wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(F); w.writeframes((np.clip(z.T,-1,1)*32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg","-v","error","-y","-i",tmp,"-c:a","libvorbis","-q:a","3","-map_metadata","-1","-fflags","+bitexact","-flags:a","+bitexact",O+nom+".ogg"],check=True); os.remove(tmp)
garde={}
def une(f,*a): k=(f.__name__,)+a; garde[k]=garde.get(k) if k in garde else f(*a); return garde[k]

def maison():      # fa majeur, tranquille ; A A B A
    T=60/76; ACC=dict(F=(41,(57,60,64,67)),CE=(40,(55,60,64,67)),Dm=(38,(57,60,65,69)),Bb=(46,(57,62,65,69)),FA=(45,(57,60,65,69)),Gm=(43,(58,62,65,70)),C=(48,(58,62,64,67)),Csus=(48,(58,60,65,67)),F9=(41,(57,60,65,67)),Am=(45,(55,60,64,67)),D7=(38,(57,60,66,69)))
    A=["F","CE","Dm","Bb","FA","Gm",("Bb","C"),"F9"]; B=["Bb","Am","Gm","F","Bb",("Am","D7"),"Gm",("Csus","C")]
    CA=[[(.5,.5,72),(1,.5,69),(1.5,.5,72),(2,1,74),(3,1,72)],[(0,1.5,72),(1.5,.5,70),(2,2,67)],[(.5,.5,69),(1,.5,65),(1.5,.5,69),(2,1,72),(3,1,69)],[(0,2.5,74),(2.5,.5,72),(3,1,70)],[(.5,.5,72),(1,.5,69),(1.5,.5,72),(2,1,77),(3,1,76)],[(0,1.5,74),(1.5,.5,72),(2,1,70),(3,1,74)],[(0,1,72),(1,.5,69),(1.5,.5,70),(2,1,67),(3,1,72)],[(0,3,69)]]
    CB=[[(0,1,74),(1,1,77),(2,1.5,81),(3.5,.5,79)],[(0,1.5,76),(1.5,.5,72),(2,2,69)],[(0,1,70),(1,1,74),(2,1.5,77),(3.5,.5,76)],[(0,3,72)],[(0,1,74),(1,1,77),(2,1,81),(3,1,82)],[(0,1,81),(1,1,79),(2,1,78),(3,1,81)],[(0,2,79),(2,1,77),(3,1,74)],[(0,2,72),(2,1,70),(3,1,67)]]
    b=Bande(32*4*T); PLAN=[(A,CA),(A,CA),(B,CB),(A,CA)]
    for p,(acc,chant) in enumerate(PLAN):
        for m in range(8):
            t0=(p*8+m)*4*T; a=acc[m]; a=a if isinstance(a,tuple) else (a,a); hum=lambda s=.010: rng.uniform(-s,s)
            for d in(0,1):      # la guitare : la basse, puis les doigts un par un
                ba,h=ACC[a[d]]; motif=(0,1,2,3) if d==0 else (2,1,3,1); f=.92 if d==0 else .78
                b.pose(t0+d*2*T+hum(.006),une(pince,ba+(12 if ba<40 and d else 0),2.6,2.6,1900,.9),.30*f,-.12)
                for i,k in enumerate(motif):
                    if i==0 and d==0: continue
                    b.pose(t0+(d*2+i*.5)*T+hum(),une(pince,h[k],2.0,2.0,3000,round(.7+.1*rng.integers(0,3),1)),.155*(1. if i%2==0 else .82)*rng.uniform(.88,1.08),-.30)
            if a[0]==a[1]: b.pose(t0,nappe([x for x in ACC[a[0]][1]],4*T),.050 if p else .032)
            else: [b.pose(t0+d*2*T,nappe([x for x in ACC[a[d]][1]],2*T),.050) for d in(0,1)]
            for i,(x,d,n) in enumerate(chant[m]):      # le piano chante ; il attend un rien avant les notes longues
                v=.62+.16*(d>=1)+.08*(n>76); t=t0+x*T+hum(.012)+(.018 if d>=2 else 0)
                b.pose(t,piano(n,d*T*.98+.05,v),.36,.16)
                if p==3 and d>=1: b.pose(t+.008,piano(n+12,d*T,.42),.15,.26)
                if p==2 and d>=1.5: b.pose(t+.012,piano(n-9 if n in(81,77) else n-8,d*T,.45),.15,.05)
            if p in(1,3) and m%2==1:      # quelques gouttes de lumière au-dessus
                for i,k in enumerate((3,2)): b.pose(t0+(2.5+i*.75)*T+hum(),lame(ACC[a[1]][1][k]+24,1.8,.8),.040,.55-.9*i)
    b.fini("musique_maison",1.9,.30,.105)

def balade():      # sol majeur, on marche ; A A B A
    T=60/106; sw=.12; ACC=dict(G=(43,(67,71,74,79)),Em=(40,(67,71,76,79)),C=(48,(67,72,76,79)),D=(50,(66,69,74,78)),Am=(45,(69,72,76,79)),GB=(47,(67,71,74,79)),D7=(50,(66,69,72,78)))
    A=["G","Em","C","D","G","Em",("Am","D7"),"G"]; B=["C","G","Am","D","C","GB","Am","D7"]
    CA=[[(0,.5,74),(.5,.5,71),(1,.5,74),(1.5,.5,76),(2,1,74),(3,1,71)],[(0,.5,67),(.5,.5,71),(1,1,76),(2,1,74),(3,1,71)],[(0,.5,72),(.5,.5,76),(1,1,79),(2,1,76),(3,1,72)],[(0,2.5,74)],[(0,.5,74),(.5,.5,71),(1,.5,74),(1.5,.5,76),(2,1,79),(3,1,74)],[(0,.5,76),(.5,.5,74),(1,1,71),(2,1,67),(3,1,71)],[(0,.5,69),(.5,.5,72),(1,1,76),(2,.5,74),(2.5,.5,72),(3,1,69)],[(0,2.5,67)]]
    CB=[[(0,1.5,76),(1.5,.5,79),(2,2,76)],[(0,1.5,74),(1.5,.5,79),(2,2,74)],[(0,.5,72),(.5,.5,74),(1,.5,76),(1.5,.5,72),(2,2,69)],[(0,1,78),(1,1,76),(2,2,74)],[(0,1.5,76),(1.5,.5,79),(2,2,81)],[(0,1.5,79),(1.5,.5,74),(2,2,71)],[(0,.5,72),(.5,.5,71),(1,.5,69),(1.5,.5,72),(2,1,76),(3,1,72)],[(0,3,74)]]
    pose=lambda x: x+(sw if abs(x%1-.5)<.01 else 0)      # les contretemps traînent un peu : on se balance
    b=Bande(32*4*T); g=np.random.default_rng(5); air=lambda d,k: passe(g.normal(size=int(d*F)),[5200,10500],"band")*np.exp(-np.arange(int(d*F))/F*k)
    for p,(acc,chant) in enumerate([(A,CA),(A,CA),(B,CB),(A,CA)]):
        for m in range(8):
            t0=(p*8+m)*4*T; a=acc[m]; a=a if isinstance(a,tuple) else (a,a)
            for d in(0,1):
                ba,h=ACC[a[d]]; b.pose(t0+d*2*T,une(pince,ba if d==0 or a[0]!=a[1] else ba+(7 if ba+7<55 else -5),1.0,.9,1300,.9),.34,-.05)
                for x,sens,v in((.5,-1,.55),(1,1,1.),(1.5,-1,.62)):      # le ukulélé : un aller, un retour
                    for i,n in enumerate(h[::sens]): b.pose(t0+(d*2+pose(x))*T+i*.011+g.uniform(0,.004),une(pince,n,.9,.75,5200,.8),.075*v*g.uniform(.85,1.1),-.34)
            for x in range(8): s=air(.09,60 if x%2 else 85); b.pose(t0+pose(x*.5)*T,s,.040*(1. if x%4==2 else .5),.42)
            if p in(1,3): [b.pose(t0+(x*T),lame(ACC[a[int(x>1)]][1][k]+12,1.1,.8),.040,.5) for x,k in((1,2),(3,1))]
        L=[((p*8+m)*4*T+pose(x)*T-(p*32*T),d*T*.93,n+12) for m in range(8) for x,d,n in chant[m]]; b.pose(p*32*T,siffle(L),.105 if p!=1 else .09,.14)
        if p in(2,3): b.pose(p*32*T,siffle([(t,d,n-12) for t,d,n in L]),.045,-.25)
    b.fini("musique_balade",1.1,.20,.100,12000)
maison(); balade()
