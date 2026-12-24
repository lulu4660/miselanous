# decor/murs.hdr : la pièce sans ses fenêtres (elles sont calculées à part), en petit, pour les reflets du poil
import os,cv2,numpy as np; D=os.path.dirname(os.path.abspath(__file__))+"/../../decor/"
a=cv2.imread(D+"salon.hdr",-1).astype(np.float32); H,W=a.shape[:2]; b,r=a[...,0],a[...,2]; m=((b>r*1.15)&(b>.5)).astype(np.uint8); m=cv2.dilate(cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((9,9)),borderType=cv2.BORDER_REPLICATE),np.ones((5,5)))
w=(1-m).astype(np.float32); pad=60; P=lambda x:np.concatenate([x[:,-pad:],x,x[:,:pad]],1); flou=lambda x,s:cv2.GaussianBlur(P(x),(0,0),s)[:,pad:-pad]; o=np.zeros_like(a); d=np.zeros((H,W))
for s in(4,8,16,32,64): n,k=flou(a*w[...,None],s),flou(w,s); q=(k>.05)&(d==0); o[q]=(n/np.maximum(k,1e-4)[...,None])[q]; d[q]=1
f=np.minimum(np.where(m[...,None]>0,flou(o,6),a),3.); cv2.imwrite(D+"murs.hdr",cv2.resize(f,(256,128),interpolation=cv2.INTER_AREA)); print("murs.hdr")
