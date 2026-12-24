from essai2 import *
JN=None
def paupieres(f=R+"modeles/wisti.glb"):      # part des paupières et de l'oreille, point par point
    J,lit=glb(f); m=[m for m in J["meshes"] if m["name"]=="Wisti"][0]; a=m["primitives"][0]["attributes"]; N_=[J["nodes"][k]["name"] for k in J["skins"][0]["joints"]]; pp=0; oo=0
    for s in"01":
        if "WEIGHTS_"+s in a: w=lit(a["WEIGHTS_"+s]); w=w/(np.iinfo(w.dtype).max if w.dtype.kind=="u" else 1.); j=lit(a["JOINTS_"+s]); pp=pp+(w*np.isin(j,[i for i,n in enumerate(N_) if n.startswith("paup")])).sum(1); oo=oo+(w*np.isin(j,[i for i,n in enumerate(N_) if n.startswith("oreille")])).sum(1)
    return pp,oo
def compose(f=R+"modeles/wisti.glb",vues=(("F",0,1.),("T",0,.62),("T",1,.62))):
    M=pieces(f); m=M["Wisti"]; pp,oo=paupieres(f); mx=(np.iinfo(m["C"].dtype).max if m["C"].dtype.kind=="u" else 1); c=m["P"][m["I"]].mean(1); g=(c[:,2]>.17)&(c[:,1]>.25)
    im,ok,q=etale(m["U"].astype(float)*TX-.5,m["I"],np.hstack([m["P"],m["N"],m["U2"][:,:1],m["C"][:,3:]/mx,pp[:,None],oo[:,None]]).astype(float),g,TX); k=ok>0; A=im[k].astype(float); P=A[:,:3]; Nn=A[:,3:6]/np.maximum(np.linalg.norm(A[:,3:6],axis=1),1e-9)[:,None]; lid=A[:,8]; ore=A[:,9]
    O={}
    for v,mi,po in vues:
        if v not in PR: PR[v]=propre(v)
        I,cf=PR[v][:2]; x,y,co,vis=vue_(M,P,Nn,v,bool(mi)); s=I.shape[0]; C=np.stack([ND.map_coordinates(I[...,i],[y,x],order=1,mode="nearest") for i in range(3)],1); w=lisse(co,.10,.62)*vis*ND.map_coordinates(cf,[y,x],order=1,mode="constant"); O[v,mi]=[C,w*po]
    # la photo de trois quarts, ramenée au noir de la photo de face : même clarté rang pour rang, là où les deux voient la même peau
    CF,wF=O["F",0]
    for mi in(0,1):
        C,w=O["T",mi]; z=(wF>.55)&(w>.35)&(ore<.05)&(lid<.05); l=lum(C); qs=np.linspace(.5,99.5,60); a=np.percentile(lum(CF[z]),qs); b=np.percentile(l[z],qs) if mi==0 else TRANS[0]
        if mi==0: TRANS[:]=[b,a]
        n=np.interp(l,TRANS[0],TRANS[1]); haut=l>TRANS[0][-1]; n[haut]=TRANS[1][-1]*(l[haut]/TRANS[0][-1])**.8; te=C/np.maximum(l,1e-5)[:,None]; mt=np.median(te[z],0) if mi==0 else TRANS[2]; TRANS[2:]=[mt]; te=(te/mt)**.5*np.median(CF[z]/np.maximum(lum(CF[z]),1e-5)[:,None],0); O["T",mi][0]=te*n[:,None]; print("T",mi,"points communs",z.sum(),"noir",TRANS[1][[5,30,55]].round(4))
    return M,k,P,Nn,lid,ore,A,O
PR={}; TRANS=[]
if __name__=="__main__":
    M,k,P,Nn,lid,ore,A,O=compose(); num=0; s=0
    for (v,mi),(C,w) in O.items(): e=w**5; num=num+C*e[:,None]; s=s+e
    C=num/np.maximum(s,1e-12)[:,None]; a=np.clip(s**(1/5)/.10,0,1)
    old=cv2.imread(R+"prive/source/peau.png",-1).astype(float)/255; oc=lin(old[...,2::-1][k]); oa=old[...,3][k]; z=(a>.99)&(oa>.9)&(lid<.05)&(ore<.05); g=np.percentile(lum(C[z]),[10,50,90]); h=np.percentile(lum(oc[z]),[10,50,90]); print("ancienne",h,"nouvelle",g); ol=np.interp(lum(oc),[0,*h,.3],[0,*g,.3*g[2]/h[2]]); oc=ol[:,None]*np.median(C[z]/lum(C[z])[:,None],0)
    a=a*(1-lisse(lid,.35,.8)); C=C*a[:,None]+oc*(1-a)[:,None]; T_=np.zeros((TX,TX,3)); T_[k]=C; al=np.zeros((TX,TX)); al[k]=np.maximum(a,oa); np.savez("robe1.npz",T=T_.astype(np.float32),a=al.astype(np.float32),k=k)
    L=[]
    for v in "FTE": L.append(np.vstack([cv2.resize(srgb(photo_brute(v)),(900,900),interpolation=cv2.INTER_AREA),srgb(np.clip(dessous(M,v,T_,900),0,1))]))
    Image.fromarray((np.hstack(L).clip(0,1)**.75*255).astype(np.uint8)).save("essai3.png")
