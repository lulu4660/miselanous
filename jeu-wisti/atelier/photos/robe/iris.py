# Ses iris, pris sur la photo de face -> prive/iris.png (deux cases, retournées de gauche à droite)
from robe import *; from PIL import Image
S=512; RHO=80.; G=lambda x,s:cv2.GaussianBlur(np.asarray(x,np.float32),(0,0),s); W_=np.array([.3,.5,.2])
def lisse(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
I=photo_brute("F"); gy,gx=np.mgrid[0:S,0:S]; px=(gx+.5)/S*2-1; py=1-(gy+.5)/S*2; r=np.hypot(px,py)
o=[]
# u = 0.5 - p.x/2 : l'image est retournée de gauche à droite ; case 0 = œil gauche du chat (à droite sur la photo)
for j,(cx,cy) in enumerate(((634.,573.),(312.,569.5))):
    c=np.stack([ND.map_coordinates(I[...,i],[cy-py*RHO,cx+px*RHO],order=3,mode="nearest") for i in range(3)],-1).clip(1e-4,1); s=srgb(c)*255; sat=s[...,0]-s[...,2]; l=c@W_
    ok=(sat>52)&(s[...,0]>95); ok=ND.binary_opening(ok,iterations=3); k,n=ND.label(ok); ok=np.isin(k,[i for i in range(1,n+1) if (k==i).sum()>2500]); 
    plein=ND.binary_fill_holes(ND.binary_closing(np.pad(ok,60),iterations=45))[60:-60,60:-60]; ok&=ND.binary_erosion(plein,iterations=20); ok=ND.binary_erosion(ok,iterations=5)
    blanc=ND.binary_dilation(G(s[...,2],3)>172,iterations=16); ok&=~blanc
    w=G(ok,1.5)*ok; med=np.median(c[ok],0); n3=lambda A,g,s_:np.stack([G(A[...,q]*g,s_) for q in range(3)],-1); bas=(n3(c,w,34)+med*.004)/(G(w,34)+.004)[...,None]; proche=(n3(c,w,8)+med*1e-4)/(G(w,8)+1e-4)[...,None]; D=np.where(ok[...,None],c/proche,1.)
    tot=np.zeros((S,S,3)); acc=np.zeros((S,S))
    for x,y,p in((D,w,1.),(D[:,::-1],w[:,::-1],.06),(D[::-1],w[::-1],.05),(D[::-1,::-1],w[::-1,::-1],.03)): d=ND.distance_transform_edt(y>.5); y=lisse(d,0,14); tot+=x*(y*p)[...,None]; acc+=y*p
    D=(tot+1e-4)/(acc+1e-4)[...,None]
    r2=np.where(r>.62,np.clip(1.24-r,.36,.62),r); k_=r2/np.maximum(r,1e-6); mx_,my_=((px*k_+1)/2*S-.5),((1-py*k_)/2*S-.5); D=np.stack([ND.map_coordinates(D[...,q],[my_,mx_],order=1,mode="nearest") for q in range(3)],-1)      # au bord, caché par les paupières : le dessin voisin, replié
    vu=lisse(ND.distance_transform_edt(ok),0,10)[...,None]; im=c*vu+bas*D**1.15*(1-vu); o.append((im,ok)); print(j,"iris vu",round(float(ok[r<1].mean()),2),"couleur",(srgb(med)*255).round())
T_=np.concatenate([x[0][:,::-1] for x in o],1)*1.12
Image.fromarray((srgb(T_.clip(0,1))*255+.5).astype(np.uint8)).save(R+"prive/iris.png"); K=np.concatenate([x[1][:,::-1] for x in o],1); Image.fromarray(np.vstack([(srgb(T_.clip(0,1))*255),np.repeat(K[...,None]*255.,3,2)]).astype(np.uint8)).save("iris_essai.png")
# la photo est éclairée d'un côté : la moitié de cet écart de clarté entre les deux yeux est rendue
a=cv2.imread(R+"prive/iris.png").astype(float); h=a.shape[0]; yy,xx=np.mgrid[0:h,0:h]; r=np.hypot(xx-h/2,yy-h/2)/(h/2); m=(r>.25)&(r<.65); L=[((a[:,j*h:(j+1)*h]/255)**2.2)[m].mean(0) for j in(0,1)]
for j in(0,1): a[:,j*h:(j+1)*h]=255*np.clip((a[:,j*h:(j+1)*h]/255)**2.2*(np.sqrt(L[0]*L[1])/L[j])**.5,0,1)**(1/2.2)
cv2.imwrite(R+"prive/iris.png",a.round().astype(np.uint8))
