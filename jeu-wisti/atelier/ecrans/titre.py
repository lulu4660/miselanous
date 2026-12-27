# Le nom du jeu, peint : des lettres crème cernées de nuit, des oreilles de chat sur le W, des empreintes sur les i.
# python3 titre.py -> titre.png (Wisti) ; python3 titre.py deux -> titre_deux.png (Wisti & Bibou)
import os,sys,io,numpy as np,cv2; from PIL import Image,ImageDraw,ImageFont; from fontTools.ttLib import TTFont
ICI=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,ICI+"/../piece"); from pinceau import peint
F=TTFont(ICI+"/../../polices/MPlusRond-ExtraBold.woff"); F.flavor=None; b=io.BytesIO(); F.save(b)
rvb=lambda h:np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)/255; lisse=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); DEUX="deux" in sys.argv; H,W=780 if DEUX else 520,1080; S=2; rng=np.random.default_rng(5)
def police(t): b.seek(0); return ImageFont.truetype(b,t*S)
def vide(): return Image.new("L",(W*S,H*S),0)
def patte(d,x,y,r,a=0.):
    c,s=np.cos(a),np.sin(a)
    for u,w,p,q in((0,.42,.84,.66),(-1.12,-.24,.30,.42),(-.42,-.86,.32,.46),(.42,-.86,.32,.46),(1.12,-.24,.30,.42)):
        X,Y=x+(u*c-w*s)*r,y+(u*s+w*c)*r; d.ellipse([(X-p*r)*S,(Y-q*r)*S,(X+p*r)*S,(Y+q*r)*S],fill=255)
m=vide(); d=ImageDraw.Draw(m); T=330; base=430; x=88.; dessus=[]; po=police(T)
lettres=[("W",0),("ı",6),("s",-4),("t",4),("ı",-2)]
for k,(l,dy) in enumerate(lettres):
    L=po.getlength(l)/S; im=Image.new("L",(int(L*S)+200*S,H*S),0); ImageDraw.Draw(im).text((100*S,(base+dy)*S),l,font=po,fill=255,anchor="ls"); im=im.rotate((-3,2,-2,2,4)[k],center=((100+L/2)*S,(base-90)*S),resample=Image.BICUBIC)
    g=Image.new("L",m.size,0); g.paste(im,(int((x-100)*S),0)); m=Image.fromarray(np.maximum(np.array(m),np.array(g))); q=np.argwhere(np.array(g)>128); dessus.append((q[:,1].min()/S,q[:,1].max()/S,q[:,0].min()/S)); x+=L-(10 if k else 4)
if DEUX:      # l'autre nom, dessous, un peu plus petit
    T=232; base=686; po=police(T); LL=[("&",10,.72),("B",0,1),("ı",4,1),("b",-2,1),("o",4,1),("u",-1,1)]; large=[police(int(T*z)).getlength(l)/S-6 for l,_,z in LL]; x=(W-sum(large)-26)/2
    for k,(l,dy,z) in enumerate(LL):
        q=police(int(T*z)); L=q.getlength(l)/S; im=Image.new("L",(int(L*S)+200*S,H*S),0); ImageDraw.Draw(im).text((100*S,(base+dy)*S),l,font=q,fill=255,anchor="ls"); im=im.rotate((6,-2,3,-2,2,-3)[k],center=((100+L/2)*S,(base-70)*S),resample=Image.BICUBIC)
        g=Image.new("L",m.size,0); g.paste(im,(int((x-100)*S),0)); m=Image.fromarray(np.maximum(np.array(m),np.array(g))); q=np.argwhere(np.array(g)>128); dessus.append((q[:,1].min()/S,q[:,1].max()/S,q[:,0].min()/S)); x+=large[k]+(26 if k==0 else 0)
d=ImageDraw.Draw(m); w0,w1,wy=dessus[0]
rose=vide(); dr=ImageDraw.Draw(rose)
for sx,X in((1,w0+4),(-1,w1-4)):      # deux oreilles, au bout des branches du W
    P=[(X+8*sx,wy+60),(X+7*sx,wy-64),(X+62*sx,wy+6),(X+54*sx,wy+60)]; d.polygon([(a*S,c*S) for a,c in P],fill=255); Q=[(X+15*sx,wy+10),(X+18*sx,wy-34),(X+49*sx,wy+8)]; dr.polygon([(a*S,c*S) for a,c in Q],fill=255)
pat=vide(); dp=ImageDraw.Draw(pat)
for k,a in((1,-.18),(4,.20)): u=dessus[k]; patte(dp,(u[0]+u[1])/2,u[2]-58,31,a)
if DEUX: u=dessus[7]; patte(dp,(u[0]+u[1])/2,u[2]-40,22,.14)
bas=lambda i,s:cv2.resize(cv2.GaussianBlur(np.array(i).astype(np.float32)/255,(0,0),s) if s else np.array(i).astype(np.float32)/255,(W,H),interpolation=cv2.INTER_AREA)
rond=lambda i,s:lisse(bas(i,s*S),.42,.58); l=rond(m,3.2); r=rond(rose,3)*l; p=rond(pat,1.2); tout=np.maximum(l,p)
gros=cv2.dilate((tout*255).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(35,35))).astype(np.float32)/255; bord=lisse(cv2.GaussianBlur(gros,(0,0),2.2),.35,.65); ombre=cv2.GaussianBlur(np.roll(bord,(12,5),(0,1)),(0,0),9)*.42
yy,xx=np.mgrid[0:H,0:W].astype(np.float32); k=lisse(yy,120,440)[...,None]*(1-DEUX*lisse(yy,470,500)[...,None])+lisse(yy,500,690)[...,None]*DEUX; c=rvb("#fff8e4")*(1-k)+rvb("#ffd890")*k; c=c*(1-r[...,None])+rvb("#f2a07e")*r[...,None]; c=c*(1-p[...,None])+rvb("#f59a45")*p[...,None]
f=rvb("#33222b")*(1-k)+rvb("#4a2f2c")*k; num=(l>.5).astype(np.int32)+(p>.5)*2+(r>.5)*3; im=(f*(1-tout[...,None])+c*tout[...,None]).astype(np.float32); im=peint(np.clip(im*(1+.03*cv2.GaussianBlur(rng.normal(size=(H,W)).astype(np.float32),(0,0),14)[...,None]*14),0,1),num,[(22,4,.55,.0,.03,.015,.04),(9,4,.5,.02,.03,.012,.04)])[...,:3]
net=f*(1-tout[...,None])+c*tout[...,None]; im=im*.55+net*.45; clair=np.clip(np.roll(l,(5,3),(0,1))*-1+l,0,1)[...,None]; im=im*(1-.5*clair)+.5*clair
A=bord+ombre*(1-bord); C=(im*bord[...,None]+rvb("#241820")*(ombre*(1-bord))[...,None])/np.maximum(A,.004)[...,None]; o=(np.dstack([C[...,::-1],A]).clip(0,1)*255+.5).astype(np.uint8); y,x=np.where(o[...,3]>3); o=o[y.min():y.max()+1,x.min():x.max()+1]
cv2.imwrite(ICI+"/../../textures/ui/titre"+("_deux" if DEUX else "")+".png",o); print(o.shape)
