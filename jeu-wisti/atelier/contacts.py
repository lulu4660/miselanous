"""Les quelques points de la peau de Wisti qui touchent le sol quand il roule (CONTACTS dans scripts/chat.gd).
python3 atelier/contacts.py relevé.bin …   (relevés d'essais/anatomie.tscn) : écrit la liste, et de combien elle se trompe."""
import os,sys,numpy as np; W=os.path.dirname(os.path.abspath(__file__))+"/"; A=sys.argv[1:]; sys.argv=sys.argv[:1]; sys.path.insert(0,W+"../essais"); import anatomie as a
G=[];H=[]
for f in A:
    j,h,g=a.lit(f); n=np.array(j["noms"]); C=("couche","ventre","rond","allonge","etale","pacha"); q=np.isin(n[h[:,2].astype(int)],C); av=np.r_[np.zeros(6,int),np.arange(len(h)-6)]
    # seulement pendant qu'il roule, dans un sens ou dans l'autre
    k=np.where(q&(h[:,4]>.12)&(h[:,4]<.80)&np.array([" > " in n[int(x)] and n[int(x)].split(" > ")[0] in C for x in h[:,3]]))[0]; G.append(g[k]); H.append(h[k])
G=np.concatenate(G)[::2]; H=np.concatenate(H)[::2]; fam=lambda *n:np.isin(a.MAJ,[i for i,x in enumerate(a.OS) if x.split(".")[0] in n]); P=np.where(~fam("doigts","main","pied","meta","jambe","tibia","jarret","plante","avantbras","coude","radius","poignet","paume",*("queue%d"%i for i in range(1,8))))[0]; P=P[::3]
Y=np.stack([a.peau(g,h[21:37],P)[:,1] for g,h in zip(G,H)]); vrai=Y.min(1); jt=a.JT[P,a.WG[P].argmax(1)]; loc=np.einsum("vij,vj->vi",a.IB[jt],np.c_[a.V[P],np.ones(len(P))])[:,:3]; R=np.einsum("nvj,vj->nv",G[:,jt][:,:,1,:],np.c_[loc,np.ones(len(P))])
pris=[]; bas=np.full(len(G),9.)
for _ in range(14):
    e=np.minimum(bas[:,None],R)-vrai[:,None]; c=(np.abs(e)**3).mean(0)+1e3*((-e-.004).clip(0)**3).mean(0); k=int(c.argmin()); pris.append(k); bas=np.minimum(bas,R[:,k])
print(len(G),"instants ; écart avec la vraie peau : de %.0f à %.0f mm"%((bas-vrai).min()*1000,(bas-vrai).max()*1000)); print("\n".join('\t["%s", Vector3(%.4f, %.4f, %.4f)],'%(a.OS[jt[k]],*loc[k]) for k in pris))
