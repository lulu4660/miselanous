"""Squelette de Wisti (unités de 10 cm, sol à z=0, il regarde vers -y) : os, articulations et poids de la peau."""
import numpy as np
DOS=[("bassin",(1.30,3.00)),("dos1",(.72,3.12)),("dos2",(.12,3.06)),("dos3",(-.48,3.00)),("dos4",(-1.06,3.00)),("cou1",(-1.62,3.06)),("cou2",(-2.14,3.36)),("tete",(-2.74,3.88))]
BOUT=(-4.25,3.75)
QUEUE=[(1.40,3.10),(1.76,2.94),(2.14,2.70),(2.60,2.38),(3.05,2.04),(3.50,1.74),(3.95,1.50),(4.42,1.32)]
AVANT=[("omo","dos4",(.24,-1.36,3.14)),("epaule","omo",(.42,-2.00,2.36)),("avantbras","epaule",(.44,-1.50,1.74)),("main","avantbras",(.34,-1.66,.50)),("doigts","main",(.34,-1.74,.14)),(None,None,(.34,-2.06,.08))]
ARRIERE=[("cuisse","bassin",(.32,1.04,2.72)),("jambe","cuisse",(.45,.42,1.66)),("meta","jambe",(.34,1.66,1.02)),("pied","meta",(.34,1.60,.18)),(None,None,(.34,1.14,.08))]
from corps import avance
def os_corps():
    B={"racine":(None,(0,0,0),(0,-.5,0))}; av="racine"
    for i,(k,p) in enumerate(DOS): q=DOS[i+1][1] if i+1<len(DOS) else BOUT; B[k]=(av,(0,*p),(0,*q)); av=k
    for i in range(7): B[f"queue{i+1}"]=("bassin" if i==0 else f"queue{i}",(0,*QUEUE[i]),(0,*QUEUE[i+1]))
    for s,S in((1,"L"),(-1,"R")):
        for ch in(AVANT,ARRIERE):
            for (k,p,h),(_,_,t) in zip(ch,ch[1:]): B[k+"."+S]=(p if p in B else p+"."+S,(h[0]*s,h[1],h[2]),(t[0]*s,t[1],t[2]))
        B["oreille."+S]=("tete",(.42*s,-3.25,4.42),(.68*s,-3.45,4.95))
    B={k:(p,*[q if k in('racine',) or k.startswith('oreille') else (q[0],float(avance(q[1])) if q!=(0,*BOUT) else q[1],q[2]) for q in(h,t)]) for k,(p,h,t) in B.items()}
    return B
