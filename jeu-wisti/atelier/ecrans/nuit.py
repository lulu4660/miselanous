# La nuit : l'air presque immobile, des grillons près et loin, et une chouette de temps en temps. Tout est calculé ici, en boucle.
import os,wave,numpy as np; O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=22050; D=26.; n=int((D+2)*F)
def bande(n,a,b,g):      # un souffle entre deux hauteurs
    X=np.fft.rfft(np.random.default_rng(g).normal(size=n)); f=np.fft.rfftfreq(n,1/F); X*=1/(1+(np.maximum(f,1)/b)**4)*(1-1/(1+(f/a)**4))/np.sqrt(np.maximum(f,60)/60); y=np.fft.irfft(X,n); return y/y.std()
def lent(n,s,g): q=np.random.default_rng(g).normal(size=int(n/F/s)+4); return np.interp(np.arange(n)/F/s,np.arange(len(q)),q)
def grillon(haut,rythme,force,g,coups=3):      # trois petits coups d'archet, un silence, et il recommence ; parfois il se tait
    h=np.random.default_rng(g); y=np.zeros(n); t=h.uniform(0,.5); d=.017
    q=np.arange(int(d*F))/F; e=np.sin(np.pi*q/d)**1.4; chante=lent(n,3.1,g+50)>-.75
    while t<D+1.7:
        for c in range(coups):
            i=int((t+c*.029)*F); f=haut*(1+h.normal()*.002)
            if chante[i]: y[i:i+len(q)]+=np.sin(2*np.pi*f*(q-.6*q*q))*e*h.uniform(.8,1)
        t+=rythme*h.uniform(.94,1.06)
    return y*force
def chouette(t0,force,k=1.):      # hou… hou, hou-ou
    y=np.zeros(n)
    for a,b,v in((0,.42,1.),(1.05,.16,.55),(1.32,.75,.95)):
        q=np.arange(int(b*F))/F; f=365*k*(1+.035*np.sin(np.pi*q/b)-.02*q/b)*(1+.006*np.sin(2*np.pi*13*q)*(b>.5)); e=np.sin(np.pi*np.minimum(q/b,1))**.8; s=np.cumsum(f)*2*np.pi/F; i=int((t0+a)*F); y[i:i+len(q)]+=v*e*(np.sin(s)+.10*np.sin(2*s))
    for r,m in((.11,.34),(.23,.22),(.37,.12)): y[int(r*F):]+=y[:-int(r*F)]*m      # l'écho des façades
    return y*force
x=bande(n,220,1500,1)*.012*(.6+.4*np.clip(lent(n,3.,2),0,1.3))
x+=grillon(4250,.47,.030,5)+grillon(4620,.39,.017,6)+grillon(3980,.55,.012,7)+grillon(4900,.33,.007,8,4)
x+=chouette(6.2,.022)+chouette(17.6,.012,1.06)
m=int(1.5*F); k=int(D*F); y=x[:k].copy(); r=np.sqrt(np.linspace(0,1,m)); y[:m]=y[:m]*r+x[k:k+m]*np.sqrt(1-r*r)      # la fin se fond dans le début
y=y/np.abs(y).max()*.40
with wave.open(O+"nuit.wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(F); w.writeframes((y*32767).astype("<i2").tobytes())
print("nuit",D,"s",round(float(np.sqrt((y*y).mean())),4))
