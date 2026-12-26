# Les bruits de ses bêtises : dérapage, bulle, gobelet, carton, et le déclic de l'appareil photo. Tout est calculé ici.
# python3 folies.py  ->  ../../sons/
import os,wave,numpy as np
from scipy.signal import butter,sosfilt
O=os.path.dirname(os.path.abspath(__file__))+"/../../sons/"; F=44100; g=np.random.default_rng(25)
T=lambda d: np.arange(int(d*F))/F
def bande(d,a,b): return sosfilt(butter(2,[a,b],"band",fs=F,output="sos"),g.normal(size=int(d*F)+400))[400:]
def colle(L,d):
    o=np.zeros(int(d*F))
    for t,x in L: i=int(t*F); m=min(len(x),len(o)-i); o[i:i+m]+=x[:m]
    return o
def ecrit(nom,x,crete=.6):
    n=int(.01*F); x=np.array(x); x[-n:]*=np.linspace(1,0,n); x=x/np.abs(x).max()*crete
    with wave.open(O+nom+".wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(F); w.writeframes((x*32767).astype("<i2").tobytes())
    print(nom,round(len(x)/F,2),"s")
def griffe(h,d=.016): t=T(d); return (np.sin(2*np.pi*h*t)+.6*np.sin(2*np.pi*h*2.37*t))*np.exp(-t*320)+.3*bande(d,2500,9000)*np.exp(-t*420)
for i in range(3):      # il dérape : les griffes cherchent prise, les coussinets filent sur le parquet
    d=.58+.08*i; t=T(d); e=np.minimum(t/.03,1)*np.exp(-t*4.2); L=[]; a=.01
    while a<d*.72: L.append((a,griffe(g.uniform(1700,3400))*g.uniform(.4,1)*np.exp(-a*2.2))); a+=g.uniform(.018,.046)*(1+a)
    couine=np.sin(2*np.pi*np.cumsum(720-260*t/d+18*np.sin(2*np.pi*23*t))/F)*np.exp(-((t-.13)/.07)**2)
    ecrit("v_derape%d"%i,.55*bande(d,700,3600)*e*(.72+.28*np.sin(2*np.pi*31*t))+.9*colle(L,d)+.10*couine,.55)
for i in range(3):      # une bulle éclate
    t=T(.07); f=g.uniform(520,680)*(1+3.4*(t/.03).clip(0,1)); ecrit("v_pop%d"%i,np.sin(2*np.pi*np.cumsum(f)/F)*np.minimum(t/.0012,1)*np.exp(-t*88)+.35*bande(.07,3000,11000)*np.exp(-t*260),.42)
d=.62; t=T(d); ecrit("v_souffle",bande(d,500,2600)*np.sin(np.pi*np.minimum(t/d,1))**1.6*(1+.25*np.sin(2*np.pi*9*t))+.35*bande(d,2600,7000)*np.sin(np.pi*t/d)**2,.20)
for i in range(3):      # le gobelet en fer : il sonne clair, un peu fêlé
    t=T(.6); h=g.uniform(1500,1750); x=sum(a*np.sin(2*np.pi*h*r*t+g.uniform(0,6))*np.exp(-t*k) for r,a,k in((1,1,13),(1.01,.6,12),(2.31,.75,19),(3.87,.5,26),(5.12,.32,38),(6.9,.2,60))); ecrit("v_gobelet%d"%i,x*np.minimum(t/.0008,1)+.5*bande(.6,300,1500)*np.exp(-t*85),.46)
for i in range(2): d=.22+.05*i; t=T(d); ecrit("v_racle%d"%i,bande(d,900,3200)*np.sin(np.pi*t/d)**.8*(.6+.4*np.abs(np.sin(2*np.pi*27*t))),.30)
for i in range(3):      # le carton : un coup mat et creux, puis il craque
    t=T(.32); L=[(g.uniform(.02,.26),bande(.012,900,5200)*np.exp(-T(.012)*300)*g.uniform(.15,.5)) for _ in range(9)]
    ecrit("v_carton%d"%i,np.sin(2*np.pi*(g.uniform(95,125)*t+.9*(1-np.exp(-50*t))))*np.exp(-t*24)+.55*bande(.32,180,900)*np.exp(-t*26)+colle(L,.32),.55)
t=T(.20); ecrit("ui_photo",colle([(0,bande(.03,1500,7000)*np.exp(-T(.03)*170)+.5*np.sin(2*np.pi*420*T(.03))*np.exp(-T(.03)*140)),(.062,.8*bande(.04,900,6000)*np.exp(-T(.04)*130)),(.078,.45*bande(.05,2500,9000)*np.exp(-T(.05)*90))],.20),.40)
