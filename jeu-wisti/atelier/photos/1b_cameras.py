# retrouve l'appareil photo des photos A B C D E à partir des repères 3D de 1_calage.py ; O = points relevés à la main sur 1000
import os,numpy as np; from scipy.optimize import least_squares; from scipy.spatial.transform import Rotation as Ro
M=os.path.dirname(os.path.abspath(__file__))+"/"; z=np.load(M+"calage.npz",allow_pickle=True); X={k:x for k,x in zip(z["K"],z["X"])}; B={k:x for k,x in zip(z["K"],z["B"])}
X["oeil"]=np.array([.24+.419*.15,-3.703-.9*.15,3.794+.122*.15]); C0=np.array([0,-3.6,3.8])
O={"A":{"oeil":[(622,646),(292,620)],"oeil_ext":[(690,622),(232,602)],"oeil_int":[(553,680),(352,675)],"aile":[(478,880),(355,855)],"or_pointe":[(925,122),(42,32)],"or_int":[(690,265),(330,200)],"or_ext":[(905,430),(150,400)],"nez_haut":(415,840),"nez_bas":(412,912),"crane":(500,235)},
"B":{"oeil":[(812,592),(563,597)],"oeil_ext":[(856,572),(497,572)],"oeil_int":[None,(625,628)],"aile":[None,(690,855)],"or_pointe":[(930,-122),None],"nez_haut":(765,825),"nez":(785,845),"nez_bas":(745,905),"menton":(600,985)},
"C":{"oeil":[(630,512),(370,532)],"oeil_ext":[(680,487),(312,528)],"oeil_int":[(583,530),(427,548)],"aile":[(582,708),(485,712)],"or_pointe":[(785,45),None],"or_int":[(560,140),None],"or_ext":[(752,310),None],"nez_haut":(535,700),"nez_bas":(537,770),"menton":(515,830),"crane":(430,155)},
"D":{"oeil":[(785,580),(490,625)],"oeil_ext":[(828,545),(422,610)],"oeil_int":[(743,620),(560,640)],"aile":[(795,815),(665,835)],"or_pointe":[(845,45),(185,135)],"or_int":[(665,190),(405,285)],"or_ext":[None,(205,465)],"nez_haut":(735,790),"nez_bas":(730,890)},
"E":{"oeil":[(692,622),(370,620)],"oeil_ext":[(757,590),(312,602)],"oeil_int":[(640,655),(440,668)],"aile":[(615,830),(500,835)],"or_pointe":[(890,85),(130,120)],"or_int":[(660,250),(355,275)],"or_ext":[(885,470),(115,465)],"nez_haut":(560,822),"nez_bas":(553,893),"menton":(555,980),"crane":(510,270)}}
def proj(p,c): q=Ro.from_rotvec(c[:3]).apply(np.atleast_2d(p)-C0); f,d=np.exp(c[5]),np.exp(c[6]); s=f*d/(d+q[:,1]); return np.c_[500+c[3]*100+s*q[:,0],500+c[4]*100-s*q[:,2]]
def pts(v):
    for k,o in O[v].items():
        l=[(o,1)] if not isinstance(o,list) else [(q,s) for q,s in zip(o,(1,-1)) if q]
        for q,s in l: yield k,s,np.array(q,float),(40. if k.startswith("or_") else 14. if k in("menton","crane") else 7.)
R={}
for v in O:
    L=list(pts(v)); f0=lambda c:np.r_[np.concatenate([(proj(X[k]*[s,1,1],c)[0]-q)/w for k,s,q,w in L]),(c[6]-np.log({"D":4.}.get(v,9.)))/.35]
    best=None
    for y in(-60,-30,0,30,60):
        for t in(-40,0,30):
            r=least_squares(f0,np.r_[Ro.from_euler("zx",[y,t],degrees=True).as_rotvec(),0,0,np.log(700),np.log(8.)],loss="soft_l1",max_nfev=200)
            if best is None or r.cost<best.cost: best=r
    c=best.x; R[v]=c; print(v,"cout %.1f"%best.cost,"angles",Ro.from_rotvec(c[:3]).as_euler("zxy",degrees=True).round(0),"f %.0f d %.1f"%tuple(np.exp(c[5:])),[(k+("G" if s>0 else "D"),int(np.hypot(*(proj(X[k]*[s,1,1],c)[0]-q)))) for k,s,q,w in L])
for i,v in enumerate("FPT"): R[v]=z["c"][i]
np.savez(M+"cameras.npz",**R)
