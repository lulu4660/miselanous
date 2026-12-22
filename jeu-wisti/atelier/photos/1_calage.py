import os,numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation as Ro
# repères 3D sur le modèle brut (x>0 = côté gauche du chat) ; m = sur l'axe
B={"oeil":(.27,-3.80,3.81),"oeil_ext":(.41,-3.72,3.82),"oeil_int":(.155,-3.86,3.765),"aile":(.095,-4.13,3.575),"or_pointe":(.67,-3.50,4.66),"or_int":(.28,-3.36,4.31),"or_ext":(.685,-3.12,4.02),
"nez_haut":(0,-4.155,3.645),"nez":(0,-4.172,3.585),"nez_bas":(0,-4.15,3.50),"menton":(0,-3.92,3.14),"levre":(0,-4.09,3.31),"crane":(0,-3.30,4.335),"front":(0,-3.80,4.13),"stop":(0,-3.97,3.80)}
K=list(B); mid={k for k in K if B[k][0]==0}
OBS={"F":{"oeil":[(634,585),(313,585)],"oeil_ext":[(697,557),(252,560)],"oeil_int":[(573,612),(376,614)],"aile":[(530,778),(405,778)],"or_pointe":[(858,60),(105,68)],"or_int":[(635,245),(320,240)],"or_ext":[(858,425),(118,425)],"nez_haut":(465,742),"nez_bas":(466,815),"menton":(470,962),"crane":(470,255)},
"P":{"oeil":[(330,599),None],"oeil_ext":[(378,590),None],"nez":(85,795),"or_pointe":[(520,50),(147,112)],"or_int":[(420,285),None],"or_ext":[(685,400),(240,350)],"menton":(250,955),"levre":(118,850),"nez_haut":(95,762),"front":(200,395),"stop":(148,610)},
"T":{"oeil":[(410,552),(168,575)],"oeil_ext":[(465,527),(134,556)],"oeil_int":[(350,592),(199,592)],"aile":[(265,712),(160,714)],"or_pointe":[(615,50),(70,135)],"or_int":[(445,290),(340,300)],"or_ext":[(715,395),(190,420)],"nez_bas":(224,760),"menton":(262,892),"nez_haut":(205,690)}}
SIG=lambda v,k: (6. if v=="F" else 9.)*(5. if (k.startswith("or_") and v!="F") else 1.)*(2. if k in("menton","levre","crane","front") else 1.)
VW=list(OBS); C0=np.array([0,-3.6,3.8])
def unpack(p):
    X={}
    for i,k in enumerate(K): X[k]=np.array(p[3*i:3*i+3]); 
    c=p[3*len(K):].reshape(len(VW),7); return X,c
def proj(X,c):  # c: rotvec(3), tx,ty, log f, log d
    q=Ro.from_rotvec(c[:3]).apply(np.atleast_2d(X)-C0)   # repère caméra : x droite, y vers la scène, z haut
    f,d=np.exp(c[5]),np.exp(c[6]); s=f*d/(d+q[:,1]); return np.c_[500+c[3]*100+s*q[:,0],500+c[4]*100-s*q[:,2]]
def res(p):
    X,c=unpack(p); r=[]
    for v,cc in zip(VW,c):
        for k,o in OBS[v].items():
            pts=[(o,1)] if k in mid else [(q,s) for q,s in zip(o,(1,-1)) if q]
            for q,s in pts: r+=list((proj(X[k]*[s,1,1],cc)[0]-q)/SIG(v,k))
        r+=[(cc[6]-np.log(9.))/.35]
    for k in K:
        w=np.array([.12,.12,.12]); 
        if k in mid: w=np.array([1e-4,.12,.12])
        r+=list((X[k]-np.array(B[k]))/w)
    return np.array(r,float)
def cam(yaw,f): return [0,0,np.radians(yaw),0,0,np.log(f),np.log(9.)]
best=None
for ys in((0,60,40),(0,75,35),(0,-60,-40),(0,-75,-35)):
    p0=np.r_[np.array([B[k] for k in K]).ravel(),cam(ys[0],590),cam(ys[1],480),cam(ys[2],480)]
    s=least_squares(res,p0,loss="soft_l1",x_scale="jac",max_nfev=400); print(ys,round(s.cost,1))
    if best is None or s.cost<best.cost: best=s
X,c=unpack(best.x)
for k in K: print(f"{k:10s} base {np.round(B[k],3)} -> {np.round(X[k],3)}  ecart {np.round(X[k]-B[k],3)}")
for v,cc in zip(VW,c):
    e=[]; 
    for k,o in OBS[v].items():
        for q,s in ([(o,1)] if k in mid else [(q,s) for q,s in zip(o,(1,-1)) if q]): e.append((k,round(float(np.linalg.norm(proj(X[k]*[s,1,1],cc)[0]-q)),0)))
    print(v,"angles",Ro.from_rotvec(cc[:3]).as_euler("zxy",degrees=True).round(0),"f %.0f d %.1f"%tuple(np.exp(cc[5:])),e)
np.savez(os.path.dirname(os.path.abspath(__file__))+"/calage.npz",K=K,B=np.array([B[k] for k in K]),X=np.array([X[k] for k in K]),c=c)
