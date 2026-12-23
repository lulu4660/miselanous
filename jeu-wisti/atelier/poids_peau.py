"""Poids de la peau : quel os entraîne quel point. Lisses et larges aux épaules et aux hanches, pour que la peau roule sans se plisser."""
import numpy as np
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def poids(V,E,W,nm):
    "V : points (10 cm), E : arêtes, W : points x os (chaleur de Blender) ; quatre os au plus par point"
    n=len(V); de,vers=np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]]; nb=np.maximum(np.bincount(de,minlength=n),1)
    def voisins(W):      # moyenne des points voisins
        M=np.zeros_like(W)
        for k in np.nonzero(W.max(0)>0)[0]: M[:,k]=np.bincount(de,W[vers,k],n)/nb
        return M
    nm=list(nm); ix=nm.index; tq=ix("tete"); ore=[ix("oreille.L"),ix("oreille.R")]; W=W.astype(float); W=W/np.maximum(W.sum(1),1e-9)[:,None]
    t=(V[:,1]+3.02)-.35*(V[:,2]-3.9); m=(1-smooth(t,-.05,.34))*(V[:,2]>2.9); W[:,ore]=0; W/=np.maximum(W.sum(1),1e-9)[:,None]; W*=(1-m)[:,None]; W[:,tq]+=m      # crâne et mâchoire rigides
    for i,sx in zip(ore,(1,-1)):      # l'oreille seule, sans le crâne
        base=V-np.array([.42*sx,-3.25,4.42]); a=np.array([.40*sx,-.2,.9]); a/=np.linalg.norm(a); k=smooth(base@a,-.04,.14)*smooth(V[:,0]*sx,.18,.32)*(V[:,1]<-2.9)*(V[:,2]>4.2); W*=(1-k)[:,None]; W[:,i]+=k
    def lisse(W,c,it):
        for _ in range(it): W=W+(voisins(W)-W)*c[:,None]
        return W
    cou=(1-smooth(-V[:,1],2.95,3.15)*(V[:,2]>3.1)); W=lisse(W,(V[:,2]>.55)*cou*.6,30)
    W=lisse(W,smooth(V[:,2],1.35,1.7)*(1-smooth(-V[:,1],2.75,3.0)*(V[:,2]>3.0))*(1-smooth(V[:,1],2.05,2.35))*.6,60)      # épaules et hanches
    W=lisse(W,smooth(V[:,1],-.1,.4)*(1-smooth(V[:,1],1.9,2.1))*smooth(V[:,2],.9,1.25)*(1-smooth(V[:,2],2.4,2.8))*.6,GENOU)
    # le ventre pend sous le dos : les pattes le frôlent en marchant, elles ne le tirent presque pas
    pat=[i for i,k in enumerate(nm) if k.startswith(("epaule","avantbras","main","cuisse","jambe","meta"))]; y,z=V[:,1],V[:,2]
    m=(1-smooth(np.abs(V[:,0]),.60,.82))*(1-smooth(z,1.95,2.45))*smooth(z,1.25,1.45)*smooth(y,-1.40,-1.10)*(1-smooth(y,.35,.75)); l=W[:,pat].sum(1); l2=l+m*(smooth(l,.52,.94)-l); tr=np.maximum(1-l,1e-6)
    aut=[i for i in range(len(nm)) if i not in pat]; ok=(1-l)>.02; l2=np.where(ok,l2,l); W[:,pat]*=(l2/np.maximum(l,1e-6))[:,None]; W[:,aut]*=((1-l2)/tr)[:,None]; W=lisse(W,m*.5,14)
    s=-np.sort(-W,1)[:,4:5]; W=np.maximum(W-s,0); return W/W.sum(1)[:,None]
GENOU=80
