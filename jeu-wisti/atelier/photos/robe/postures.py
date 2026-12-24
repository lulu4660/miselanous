# postures.py : la nuque et le cou en terre, dans toutes les postures. postures.py sortie.png [noms]
import sys; O_=sys.argv[1]; V_=sys.argv[2:]; sys.argv=sys.argv[:1]
import gorge as G; from gorge import *; from PIL import ImageDraw
def planche(m0,noms,f,h=300,vues=((1.57,.10),(2.5,.30),(-1.0,.10)),cols=5):
    T_=[]
    for v in noms:
        ECOUTE.setdefault(v,[0.,0.,0.]); A=assis({**M,"Wisti":{**M["Wisti"],"P":m0}},S,v); W_=A["Wisti"]; ce=W_["P"][(P0[:,2]>.16)&(P0[:,1]>.32)].mean(0); a=W_["P"][(P0[:,2]>.40)].mean(0)-W_["P"][(P0[:,2]<.0)&(P0[:,1]>.2)].mean(0); a0=np.arctan2(a[0],a[2])
        im=Image.fromarray(np.vstack([terre(A,a0+az,el,h,ce,.40) for az,el in vues]).clip(0,255).astype(np.uint8)); ImageDraw.Draw(im).text((6,6),v,fill=(255,220,0)); T_.append(np.asarray(im))
    while len(T_)%cols: T_.append(T_[0]*0)
    Image.fromarray(np.vstack([np.hstack(T_[i:i+cols]) for i in range(0,len(T_),cols)])).save(f)
if __name__=="__main__": planche(M["Wisti"]["P"],V_ or ["z_debout","z_assis","z_haut","z_cote","z_couche","z_rond","z_rondh"],O_,cols=7)
