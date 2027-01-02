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
