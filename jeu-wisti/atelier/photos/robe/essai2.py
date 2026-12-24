from pose3 import *; from PIL import Image
lum=lambda c:c@np.array([.3,.5,.2]); SE={"F":92,"T":105}
MONTRE=len(sys.argv)<2
M_=pieces(R+'modeles/wisti.glb'); S_=poids(R+'modeles/wisti.glb')
def lisse(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
OEI={}
def propre(v):      # la photo sans fond, sans yeux, sans moustaches -> couleur, confiance
    im=photo_brute(v); k=im.shape[0]/1000; s8=srgb(im)*255; fl=cv2.GaussianBlur(s8,(0,0),2)
    m=cv2.resize(np.load(f'masque_{v}.npy').astype(np.float32),(im.shape[1],im.shape[0]))>.5
    n=im.shape[0]; o=np.zeros((n,n),bool); Mv=assis(M_,S_,v)      # l'œil : là où le modèle le place, un peu plus large
    for nom in("Oeil_L","Oeil_R"): x,y,z=vers_image(M_[nom]["P"],v,n); t,_=trace(x,y,z,M_[nom]["I"],np.zeros((len(x),1)),n); x,y,z=vers_image(Mv["Wisti"]["P"],v,n); q,_=trace(x,y,z,M_["Wisti"]["I"],np.zeros((len(x),1)),n); o|=(t<q+1e-6)&(t<1e8)
    geo=ND.binary_fill_holes(o); pres=ND.binary_dilation(geo,iterations=int(16*k)); j=(s8[...,0]-s8[...,2]>30)&(s8[...,0]>(62 if v=="F" else 112))|(s8.min(2)>120); o=(j&pres)|ND.binary_erosion(geo,iterations=int(7*k)); l,n=ND.label(o); t=np.bincount(l.ravel(),minlength=n+1); o=np.isin(l,[i for i in range(1,n+1) if t[i]>700*k*k]); o=ND.binary_dilation(ND.binary_fill_holes(o),iterations=int(1.5*k)+1)
    # moustaches : traits clairs, fins et longs, sous les yeux
    g=np.clip(srgb(lum(im)),0,1).astype(np.float32); th=np.zeros_like(g)
    for t in range(0,180,15): 
        L=int(23*k)|1; K=np.zeros((L,L),np.uint8); c=L//2; d=np.array([np.cos(np.radians(t)),np.sin(np.radians(t))])*c; cv2.line(K,tuple(np.round(c-d).astype(int).tolist()),tuple(np.round(c+d).astype(int).tolist()),1,1); th=np.maximum(th,cv2.morphologyEx(g,cv2.MORPH_OPEN,K))
    e=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int((7 if v=='F' else 10)*k)|1,)*2); fin=th-cv2.morphologyEx(th,cv2.MORPH_OPEN,e); w=fin>(.030 if v=='F' else .035); l,n=ND.label(w,np.ones((3,3))); s=ND.find_objects(l); h=np.arange(g.shape[0])[:,None]*np.ones(g.shape)/k
    gar=np.zeros(n+1,bool)
    for i,b in enumerate(s): gar[i+1]=np.hypot(b[0].stop-b[0].start,b[1].stop-b[1].start)>(55 if v=='F' else 42)*k and (b[0].start+b[0].stop)/2/k>(765 if v=="F" else 712)
    w=cv2.GaussianBlur(ND.binary_dilation(gar[l],iterations=int(1.5*k)).astype(np.float32),(0,0),.8*k); f=cv2.morphologyEx(g,cv2.MORPH_OPEN,e); f=cv2.GaussianBlur(f,(0,0),1.2*k)+.6*(g-cv2.GaussianBlur(g,(0,0),1.2*k)).clip(-.02,.02); cible=lin(np.minimum(g,f)); im=im*(1-w[...,None]*(1-(cible/np.maximum(lin(g),1e-5)).clip(0,1))[...,None]); w=w>.5
    bon=ND.binary_erosion(m,iterations=int(5*k))&~o; OEI[v]=o; i=ND.distance_transform_edt(~bon,return_indices=True)[1]; im2=im[i[0],i[1]]; d=ND.distance_transform_edt(~bon); a=(lisse(d,0,6*k)*(1-pres))[...,None]; im2=im2*(1-a)+np.stack([ND.gaussian_filter(im2[...,j],6*k) for j in range(3)],-1)*a
    return im2,np.where(m,1-lisse(np.where(pres,ND.distance_transform_edt(o)*(.25 if v=='F' else 2.),ND.distance_transform_edt(~bon)),2*k,14*k),0),w,m,o
if __name__=="__main__" and MONTRE:
    L=[]
    for v in "FT": im,cf,w,m,o=propre(v); s=lambda a:cv2.resize(np.asarray(a,np.float32),(900,900),interpolation=cv2.INTER_AREA); a=srgb(photo_brute(v)); b=a.copy(); b[w]=(1,.2,.1); b[o]=(.1,.9,.2); b[~m]*=.4; L.append(np.hstack([s(b),s(srgb(im)),np.repeat(s(cf)[...,None],3,2)]))
    Image.fromarray((np.vstack(L).clip(0,1)**.7*255).astype(np.uint8)).save("essai2.png")
