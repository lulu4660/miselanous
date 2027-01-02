"""Le grain de tout le jeu (decor/coup.png) : du hasard naturel, à toutes les tailles, qui se répète sans couture.
R et G : deux nuages indépendants qui couvrent toute l'échelle ; B : un troisième, plus fin et plus doux."""
import os; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/"; N=1024; r=np.random.default_rng(7)
def nuage(pente,court,long):
    f=np.hypot(np.fft.fftfreq(N)[:,None],np.fft.rfftfreq(N)[None]); a=np.where((f>1/long)&(f<1/court),np.maximum(f,1e-6)**-pente,0); q=np.fft.irfft2(np.fft.rfft2(r.normal(size=(N,N)))*a,s=(N,N)); return (q-q.mean())/q.std()
def etale(q): o=q.ravel().argsort().argsort().reshape(N,N)/(N*N-1); return .03+.94*o
im=np.stack([etale(nuage(1.15,3,300)),etale(nuage(1.15,3,300)),np.clip(.5+.096*nuage(.75,2.2,200),0,1)],-1)
cv2.imwrite(W+"../../decor/coup.png",(im*255+.5).astype(np.uint8)[...,::-1])
