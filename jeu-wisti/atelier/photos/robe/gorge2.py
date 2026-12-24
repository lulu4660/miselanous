import sys; B_=sys.argv[1:]; sys.argv=sys.argv[:1]
from gorge import *
L=[]
for v in("F","debout","couche"):
    for mode in B_:
        a,b=(mode+":0").split(":")[:2]; m0=M["Wisti"]["P"]+champ_("avant" if a=="tout" else a); m0=tout() if a=="tout" else m0; ECOUTE[v]=[0.,0.,0.]; A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v); W_=A["Wisti"]; c=W_["P"][(P0[:,2]>.33)&(P0[:,1]>.35)].mean(0); i=np.where((P0[:,2]>.40))[0]; av=W_["P"][i].mean(0)-c; az=np.arctan2(av[0],av[2]); X={"Wisti":W_}; L.append(np.hstack([terre(X,az+a_,e_,480,c+np.array([0,-.03,-.02]),.30) for a_,e_ in((0,0),(.75,.05),(1.57,0.),(.3,-.35))]))
Image.fromarray(np.vstack(L).clip(0,255).astype(np.uint8)).save("gorge2.png")
m0=tout(); d=m0-M["Wisti"]["P"]; g=np.linalg.norm(d,axis=1)>3e-5; p,v=P0[g],d[g]; r=np.unique((p*1e5).round().astype(int),axis=0,return_inverse=True)[1].ravel(); n=np.bincount(r); p,v=[np.stack([np.bincount(r,a[:,k])/n for k in range(3)],1) for a in(p,v)]; np.savez_compressed(R+"atelier/photos/gorge.npz",p=p.astype(np.float32),v=v.astype(np.float32)); print("gorge.npz",len(p),"points")
