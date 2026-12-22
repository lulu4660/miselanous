"""Squelette de Wisti (unités de 10 cm, sol à z=0, il regarde vers -y) : os, articulations et poids de la peau.
Longueurs des os dans les rapports d'un vrai chat : bras = avant-bras, cuisse un peu plus courte que la jambe, talon au quart de la hauteur du dos."""
DOS=[("bassin",(1.42,3.28)),("dos1",(.80,3.42)),("dos2",(.14,3.44)),("dos3",(-.52,3.40)),("dos4",(-1.18,3.34)),("cou1",(-1.88,3.26)),("cou2",(-2.38,3.44)),("tete",(-2.84,3.88))]
BOUT=(-4.25,3.75)
QUEUE=[(1.55,3.40),(1.98,3.20),(2.45,2.90),(2.90,2.56),(3.33,2.20),(3.76,1.85),(4.21,1.56),(4.70,1.38)]
AVANT=[("omo","dos4",(.24,-1.52,3.52)),("epaule","omo",(.46,-2.46,2.66)),("avantbras","epaule",(.52,-1.84,1.78)),("main","avantbras",(.37,-2.08,.52)),("doigts","main",(.36,-2.16,.14)),(None,None,(.36,-2.49,.07))]
ARRIERE=[("cuisse","bassin",(.34,1.20,2.96)),("jambe","cuisse",(.50,.64,1.78)),("meta","jambe",(.33,2.00,1.08)),("pied","meta",(.30,1.98,.18)),(None,None,(.31,1.54,.07))]
def os_corps():
    B={"racine":(None,(0,0,0),(0,-.5,0))}; av="racine"
    for i,(k,p) in enumerate(DOS): q=DOS[i+1][1] if i+1<len(DOS) else BOUT; B[k]=(av,(0,*p),(0,*q)); av=k
    for i in range(7): B[f"queue{i+1}"]=("bassin" if i==0 else f"queue{i}",(0,*QUEUE[i]),(0,*QUEUE[i+1]))
    for s,S in((1,"L"),(-1,"R")):
        for ch in(AVANT,ARRIERE):
            for (k,p,h),(_,_,t) in zip(ch,ch[1:]): B[k+"."+S]=(p if p in B else p+"."+S,(h[0]*s,h[1],h[2]),(t[0]*s,t[1],t[2]))
        B["oreille."+S]=("tete",(.42*s,-3.25,4.42),(.68*s,-3.45,4.95))
    return B
