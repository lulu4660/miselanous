# proj.py : projette le modèle (au repos) dans l'appareil de chaque photo ; contour posé sur la photo
import sys,os,glob,json,struct,numpy as np,cv2; from numba import njit
R=os.path.abspath(os.path.dirname(os.path.abspath(__file__))+"/../../..")+"/"; CADRE=eval(open(R+'atelier/photos/superposer.py').read().split('def cameras')[0].split('CADRE=')[1]); CAM=json.load(open(R+"atelier/out/cameras.json")); U=os.environ["WISTI_PHOTOS"].rstrip("/")+"/"
T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}; NB={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
def glb(f):
    b=open(f,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); B=b[28+n:]
    def lit(i): a=J["accessors"][i]; v=J["bufferViews"][a["bufferView"]]; t=T[a["componentType"]]; k=NB[a["type"]]; return np.frombuffer(B,t,a["count"]*k,v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
    return J,lit
def pieces(f,noms=("Wisti","Oeil_L","Oeil_R")):
    J,lit=glb(f); o={}
    for m in J["meshes"]:
        if m["name"] in noms: p=m["primitives"][0]; a=p["attributes"]; o[m["name"]]=dict(P=lit(a["POSITION"]).astype(float),N=lit(a["NORMAL"]).astype(float),I=lit(p["indices"]).reshape(-1,3).astype(np.int64),**({"C":lit(a["COLOR_0"])} if "COLOR_0" in a else {}),**({"U2":lit(a["TEXCOORD_1"])} if "TEXCOORD_1" in a else {}),U=lit(a["TEXCOORD_0"]))
    return o
def vers_image(P,v,n):
    c=CAM[v]; d=P-np.array(c["position"]); x,y,z=[d@np.array(c[k]) for k in"xyz"]; pr=-z; u=(x/pr*.05-c["decale"][0])/c["taille"]; w=(y/pr*.05-c["decale"][1])/c["taille"]; return (u+.5)*n,(.5-w)*n,pr
@njit(cache=True)
def trace(X,Y,Z,I,A,n):
    zb=np.full((n,n),1e9); im=np.zeros((n,n,A.shape[1]))
    for k in range(len(I)):
        a,b,c=I[k]; d=(X[b]-X[a])*(Y[c]-Y[a])-(X[c]-X[a])*(Y[b]-Y[a])
        if abs(d)<1e-9 or Z[a]<.01 or Z[b]<.01 or Z[c]<.01: continue
        for j in range(max(0,int(min(Y[a],Y[b],Y[c]))),min(n,int(max(Y[a],Y[b],Y[c]))+2)):
            for i in range(max(0,int(min(X[a],X[b],X[c]))),min(n,int(max(X[a],X[b],X[c]))+2)):
                w1=((i-X[a])*(Y[c]-Y[a])-(X[c]-X[a])*(j-Y[a]))/d; w2=((X[b]-X[a])*(j-Y[a])-(i-X[a])*(Y[b]-Y[a]))/d; w0=1-w1-w2
                if w0<-1e-4 or w1<-1e-4 or w2<-1e-4: continue
                q=w0*Z[a]+w1*Z[b]+w2*Z[c]
                if q<zb[j,i]: zb[j,i]=q; im[j,i]=w0*A[a]+w1*A[b]+w2*A[c]
    return zb,im
def photo(v,n):
    from PIL import Image,ImageOps; f,b=CADRE[v]; return np.asarray(ImageOps.exif_transpose(Image.open(U+f+"-image.jpg")).convert("RGB").crop(b).resize((n,n),Image.LANCZOS))
def rendu(M,v,n):      # -> normale vue, qui (0 rien, 1 corps, 2 œil), couleur de sommet
    zb=np.full((n,n),1e9); no=np.zeros((n,n,3)); qui=np.zeros((n,n),int); c=CAM[v]; B=np.array([c[k] for k in"xyz"]).T; ex=np.zeros((n,n,2))
    for nom,m in M.items():
        X,Y,Z=vers_image(m["P"],v,n); A=np.hstack([m["N"]@B,(m["C"][:,3:].astype(float)/(np.iinfo(m["C"].dtype).max if m["C"].dtype.kind=="u" else 1) if "C" in m else np.zeros((len(X),1))),(m["U2"][:,:1] if "U2" in m else np.zeros((len(X),1)))]); z,im=trace(X,Y,Z,m["I"],A.astype(float),n); k=z<zb; zb[k]=z[k]; no[k]=im[k][:,:3]; ex[k]=im[k][:,3:]; qui[k]=1 if nom=="Wisti" else 2
    return zb,no,qui,ex
def planche(M,noms,sortie,n=520,bandes=True):
    L=[]
    for v in noms:
        p=(255*(photo(v,n)/255.)**.6); z,no,qui,ex=rendu(M,v,n); s=(np.clip(no@np.array([-.3,.55,.78]),0,1)*200+30)[...,None]*np.ones(3); s[qui==2]=(150,190,60); s[(qui==1)&(ex[...,0]>.5)]*=np.array([1,.6,.6]); s[qui==0]=p[qui==0]*.5+40
        bord=np.zeros((n,n),bool); zz=np.where(qui>0,z,9); g=np.maximum(abs(np.diff(zz,axis=0,prepend=zz[:1])),abs(np.diff(zz,axis=1,prepend=zz[:,:1]))); bord|=g>.012; q2=(qui==2).astype(np.uint8); bord|=cv2.morphologyEx(q2,cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0; tr=((qui==1)&(ex[...,0]>.5)).astype(np.uint8); o=p.copy(); o[cv2.morphologyEx(tr,cv2.MORPH_GRADIENT,np.ones((3,3),np.uint8))>0]=(80,160,255); o[bord]=(255,60,40); L.append(np.vstack([o,s]))
    cv2.imwrite(sortie,np.clip(np.hstack(L),0,255).astype(np.uint8)[...,::-1])
if __name__=="__main__": planche(pieces(sys.argv[1]),sys.argv[3:],sys.argv[2])
