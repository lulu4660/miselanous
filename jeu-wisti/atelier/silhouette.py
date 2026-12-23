"""Retouches relevées sur une vidéo de Wisti : le ventre qui pend devant les cuisses, les oreilles bien pointues."""
import numpy as np
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
VENTRE,OREILLE=.34,.085
def retouche(P,ventre=VENTRE,oreille=OREILLE):
    "P : sommets debout (repère d'ossature.py) -> déplacement à ajouter"
    x,y,z=np.abs(P[:,0]),P[:,1],P[:,2]; d=np.zeros_like(P,float)
    k=smooth(y,-1.35,.55)*(1-smooth(y,1.05,1.62))*(1-smooth(x,.16,.78))*(1-smooth(z,1.80,2.75)); d[:,2]-=ventre*k
    k=smooth(y,-1.0,.5)*(1-smooth(y,1.0,1.5))*np.exp(-((x-.62)/.30)**2)*np.exp(-((z-1.95)/.42)**2); d[:,0]+=np.sign(P[:,0])*.045*k      # et les flancs s'arrondissent un peu au-dessus
    c=np.array([.44,-3.24,4.50]); s=np.array([.705,-3.525,4.86]); a=s-c; L=np.linalg.norm(a); a/=L; q=np.stack([x,y,z],1)-c; h=q@a/L; m=smooth(h,.30,1.)*smooth(x,.24,.36)*(y<-2.85)*(z>4.35)      # la pointe : plus étroite, et plus haute
    cote=q-np.outer(h*L,a); e=np.outer(oreille*m*np.clip(h,0,1.1),a)-cote*(.42*m)[:,None]; d+=e*np.stack([np.sign(P[:,0]),np.ones(len(P)),np.ones(len(P))],1)
    return d
