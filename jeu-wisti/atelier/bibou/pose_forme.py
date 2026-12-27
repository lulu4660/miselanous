import sys; from gl import *
g=Glb(); P=g.at("Wisti","POSITION"); U=np.load("forme6.npz",allow_pickle=True)["U"]; k=np.linalg.norm(U,axis=1)>-1; np.savez_compressed(R+"atelier/bibou/forme.npz",p=P.astype(np.float32),u=(np.round(U*2**17)/2**17).astype(np.float32))
