"""Les matières partagées, photographiées (vraies.py) : le grain des papiers peints et des tapis, et celui de tous les meubles.
python3 reelles.py -> maison/reel/{papier,laine}.webp (R et V : pentes, B : clarté) et maison/reel/meubles.webp (une couche
par matière de shaders/maison/meuble.gdshaderinc ; A : la rugosité)"""
import os; import numpy as np,cv2; import vraies
W=os.path.dirname(os.path.abspath(__file__))+"/"; S=W+"../../maison/reel/"; N=512
def ecrit(f,a,q): cv2.imwrite(S+f,cv2.cvtColor((np.clip(a,0,1)*255+.5).astype(np.uint8),cv2.COLOR_RGBA2BGRA if a.shape[-1]==4 else cv2.COLOR_RGB2BGR),[cv2.IMWRITE_WEBP_QUALITY,q]); print(f,a.shape,os.path.getsize(S+f)//1000,"Ko")
def couche(n,metres,relief=1.,clair=1.,mat=(.6,.3),droit=False,l=N):
    """n sur tant de mètres (un nombre entier de fois la photo) ; droit : le fil suit la hauteur de l'image."""
    q,s,r,c=vraies.pose(n,(l,l),metres,taille=metres/max(1,round(metres/vraies.TAILLE[n])))
    if droit: q,r=np.rot90(q),np.rot90(r); s=np.rot90(s); s=np.stack([s[...,1],-s[...,0]],-1)
    return np.dstack([.5+.5*np.clip(s*relief,-1,1),np.clip(.5*(1+(q-1)*clair),0,1),np.clip(mat[0]+(r-r.mean())*mat[1],.04,1)]).astype(np.float32)
# peint, bois, tissu, métal, osier, pierre, verni, peluche, miroir, eau, écorce, vieille peinture
PAS=(1.,1.,.3,.6,.35,1.,1.,.3,1.,1.,1.,.8)
COUCHES=[("white_plaster_02",1.,.30,.22,(.42,.5)),("american_walnut_veneer",1.,.55,.95,(.44,.5)),("rough_linen",.3,.95,.8,(.88,.1)),("Metal032",.6,.6,.35,(.30,.6)),("Wicker010A",.35,1.2,1.2,(.60,.4)),("smooth_concrete_floor",1.,.35,.45,(.46,.8)),("white_plaster_02",1.,.10,.10,(.16,.3)),("curly_teddy_natural",.3,1.3,1.5,(.95,.1)),None,None,("pine_bark",1.,1.3,1.1,(.86,.2),True),("wood_peeling_paint_weathered",.8,1.,0.,(.62,.3))]
if __name__=="__main__":
    os.makedirs(S,exist_ok=True); vraies.TAILLE.update(wood_peeling_paint_weathered=.8); plat=np.dstack([np.full((N,N),v,np.float32) for v in(.5,.5,.5,.1)]); L=[couche(c[0],c[1],*c[2:]) if c else plat for c in COUCHES]
    c=vraies.photo("wood_peeling_paint_weathered")[0]; c=cv2.resize(c,(N,N),interpolation=cv2.INTER_AREA); L[11][...,2]=np.clip(((c[...,0]-c[...,2])-.012)/.03,0,1)      # là où la peinture est partie, on voit le bois
    ecrit("meubles.webp",np.concatenate(L),95)
    ecrit("papier.webp",couche("painted_plaster_wall",1.,1.1,.5,l=1024)[...,:3],92); ecrit("laine.webp",couche("Carpet016",.5,1.,.75)[...,:3],93)
