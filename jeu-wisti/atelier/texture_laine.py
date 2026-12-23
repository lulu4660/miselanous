# textures/laine.png : 4 touffes de laine, 9 brins chacune. R = teinte du brin, V = relief en travers, B = profondeur (0 au fond), A = présence
import os,numpy as np; from PIL import Image
NC,CW,H,K=4,256,384,2; r=np.random.default_rng(11); out=[]
for c in range(NC):
    im=np.zeros((H*K,CW*K,4)); im[...,:3]=.5; Y,X=np.mgrid[0:H*K,0:CW*K]; a=1-(Y+.5)/(H*K); x=(X+.5)/(CW*K)
    for i,p in enumerate(np.argsort(r.random(9))):      # du fond vers l'avant
        x0=.5+(p-4)/9*.42; x1=.5+(p-4)/9*.92+r.normal(0,.035); haut=r.uniform(.70,.99); on=r.uniform(.006,.022); f=r.uniform(1.0,2.6); ph=r.uniform(0,6.3); l0=r.uniform(.040,.058)
        m=x0+(x1-x0)*a**1.4+on*np.sin(f*6.28*a+ph)*a; d=(x-m)/l0; t=np.clip(a/haut,0,1); large=np.sqrt(np.clip(1-t**7,0,1))*(1-.32*t); u=d/np.maximum(large,1e-3); k=(np.abs(u)<1)&(a<haut)
        tors=.5+.5*np.sin((a*26+u*1.3)*6.28/1.7+ph)      # la laine est torsadée
        im[k,0]=(r.uniform(.25,.85)+.18*(tors-.5))[k] if np.ndim(tors) else 0; im[k,1]=(u*.5+.5)[k]; im[k,2]=((.45+.55*i/8)*(.70+.30*tors)*np.sqrt(np.clip(1-u*u*.8,0,1)))[k]; im[k,3]=1
    out.append(im.reshape(H,K,CW,K,4).mean((1,3)))
A=np.concatenate(out,1); w=A[...,3:]; Image.fromarray((A*255+.5).clip(0,255).astype(np.uint8)).save(os.path.dirname(os.path.abspath(__file__))+"/../textures/laine.png"); print("laine",A.shape,"présence",w.mean().round(2))
