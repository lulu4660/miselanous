"""Les premiers meubles du salon avaient été peints à la main : on garde leurs couleurs et leurs dessins, on enlève les coups de
pinceau (le vrai grain vient de l'ombreur). Part de la version peinte, gardée dans l'histoire du dépôt (9872b7d).
python3 salon.py -> maison/images/salon.webp, maison/tapis/bancs.webp"""
import os,subprocess; import numpy as np,cv2
W=os.path.dirname(os.path.abspath(__file__))+"/../../"
peint=lambda f:cv2.imdecode(np.frombuffer(subprocess.run(["git","show","9872b7d:jeu-wisti/"+f],cwd=W,capture_output=True,check=True).stdout,np.uint8),cv2.IMREAD_UNCHANGED)
def lisse(a,n=3,c=.11,e=4.):
    a=a.astype(np.float32)/255
    for _ in range(n): a=cv2.bilateralFilter(a,9,c,e)
    return a
a=peint("maison/images/salon.webp"); c=lisse(a[...,:3]); g=c.mean(-1,keepdims=True); c=g+(c-g)*.90; o=(np.clip(c,0,1)*255+.5).astype(np.uint8); o=np.dstack([o,a[...,3]]) if a.shape[2]==4 else o; cv2.imwrite(W+"maison/images/salon.webp",o,[cv2.IMWRITE_WEBP_QUALITY,93])
b=peint("maison/tapis/bancs.webp").astype(np.float32)/255; r=cv2.GaussianBlur(b[...,2],(0,0),9); b[...,2]=.5+(r-.5)*.6; b[...,:2]=np.clip((cv2.GaussianBlur(b[...,:2],(0,0),1.1)-.5)*2.2+.5,0,1); cv2.imwrite(W+"maison/tapis/bancs.webp",(b*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,91])
# Les feuilles des plantes : plus de noir autour (il cernait chaque feuille), et un vert de plante, pas de citron.
from scipy.ndimage import distance_transform_edt as dist
f=W+"maison/images/salon.webp"; a=cv2.imread(f).astype(np.float32)/255; b,g,r=a[...,0],a[...,1],a[...,2]; vert=(g>1.12*r)&(g>1.5*b)&(g>.20); noir=a.max(2)<.17; n,num,st,_=cv2.connectedComponentsWithStats((vert|noir).astype(np.uint8),connectivity=4); part=np.bincount(num[vert],minlength=n)/np.maximum(st[:,4],1); bon=(st[:,4]>9000)&(part>.35)&(np.minimum(st[:,2],st[:,3])>90); bon[0]=False
ou=bon[num]; coeur=ou&vert&(dist(~(ou&noir))>7); d,i=dist(~coeur,return_indices=True); q=ou&~coeur; a[q]=a[i[0][q],i[1][q]]; l=a@np.array((.1,.6,.3),np.float32); k=cv2.GaussianBlur(ou.astype(np.float32),(0,0),.8)[...,None]
m=cv2.GaussianBlur(l,(0,0),30)[...,None]; v=np.array((.33,.74,.50),np.float32)*(.30+.62*l[...,None]+.9*(l[...,None]-m))*.86+.10*a; a=a*(1-k)+np.clip(v,0,1)*k; cv2.imwrite(f,(np.clip(a,0,1)*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,92])
