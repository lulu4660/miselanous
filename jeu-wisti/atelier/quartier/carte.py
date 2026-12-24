# La carte de la balade, dessinée d'après le plan : ../../textures/ui/carte_quartier.png et empreinte.png
# python3 carte.py      (Chromium trace le SVG, comme pour les icônes ; ensuite le papier et l'aquarelle)
import os,sys,json,subprocess,tempfile,math,numpy as np,cv2
import plan as p
ICI=os.path.dirname(os.path.abspath(__file__))+"/"; T=ICI+"../../textures/ui/"; rng=np.random.default_rng(5)
L=lambda q:" ".join(f"{x:.2f},{z:.2f}" for x,z in q)
def rond(x,z,r,c,o=1,n=11,mou=.10,g=0):      # une tache d'aquarelle, jamais tout à fait ronde
    a=np.arange(n)*2*np.pi/n+rng.uniform(0,1); q=np.stack([x+np.cos(a)*r*(1+rng.uniform(-mou,mou,n)),z+np.sin(a)*r*(1+rng.uniform(-mou,mou,n))],1); m=(q+np.roll(q,-1,0))/2
    return f'<path d="M{m[-1][0]:.2f} {m[-1][1]:.2f} '+" ".join(f"Q{q[i][0]:.2f} {q[i][1]:.2f} {m[i][0]:.2f} {m[i][1]:.2f}" for i in range(n))+f'Z" fill="{c}" opacity="{o}"/>'
def ligne(q,l,c,o=1,plus=""): return f'<polyline points="{L(q)}" fill="none" stroke="{c}" stroke-width="{l:.2f}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}" {plus}/>'
S=['<rect x="-21" y="-17" width="42" height="34" fill="#b9d98a"/>']
for _ in range(90): S.append(rond(rng.uniform(-20,20),rng.uniform(-16,16),rng.uniform(.8,2.6),rng.choice(["#a9cf7b","#c8e29a","#d3e6a0","#a2ca78"]),.35))
# les chemins : un liseré, puis la couleur du sol
COUL=dict(paves=("#c9b295","#efe0c6"),dalles=("#c9b295","#f6ead2"),terre=("#c2a06c","#ecd3a2"))
def place(r,c): return f'<circle cx="{p.PLACE[0]}" cy="{p.PLACE[1]}" r="{r}" fill="{c}"/>'
for k in(0,1):
    for a,b,sol,l,q in sorted(p.CHEMINS,key=lambda c:c[2]!="terre"):
        if l: S.append(ligne(q,l+(.34 if k==0 else 0),COUL[sol][k]))
    S.append(f'<rect x="{12-.17*(1-k)}" y="{-10.6-.17*(1-k)}" width="{5.6+.34*(1-k)}" height="{4+.34*(1-k)}" rx=".5" fill="{COUL["paves"][k]}"/>'); S.append(place(p.PLACE[2]+.17*(1-k),COUL["dalles"][k]))
for r in(1.6,2.6,3.6): S.append(f'<circle cx="{p.PLACE[0]}" cy="{p.PLACE[1]}" r="{r+.6}" fill="none" stroke="#ddc9a6" stroke-width=".09" stroke-dasharray=".7 .16"/>')
# le potager
for x0,z0,x1,z1 in p.PLATES:
    S.append(f'<rect x="{x0}" y="{min(z0,z1)}" width="{x1-x0}" height="{abs(z1-z0)}" rx=".18" fill="#b98f63"/>')
    for x in np.arange(x0+.3,x1-.1,.5): S.append(rond(x,(z0+z1)/2,.2,rng.choice(["#6fae4c","#e2703e","#8cc05c","#f0b43c"]),1,7))
for q in p.BARRIERE: S.append(ligne(q,.13,"#9a7148",1,'stroke-dasharray=".08 .38"')+ligne(q,.06,"#b98a5a"))
# l'eau
x,z,a,b=p.ETANG; S.append(f'<ellipse cx="{x}" cy="{z}" rx="{a+.28}" ry="{b+.28}" fill="#a9b98a"/><ellipse cx="{x}" cy="{z}" rx="{a}" ry="{b}" fill="#7cc6dc"/><ellipse cx="{x-.3}" cy="{z-.25}" rx="{a*.72}" ry="{b*.62}" fill="#a5dcea"/>')
for dx,dz in((-1.4,.4),(.6,-.6),(.9,.7)): S.append(f'<path d="M{x+dx-.45} {z+dz} q.22 -.2 .45 0 q.22 .2 .45 0" fill="none" stroke="#fff" stroke-width=".1" stroke-linecap="round"/>')
for dx,dz,r in((-1.9,-.6,.35),(1.7,-.9,.3),(-1.0,1.2,.32)): S.append(rond(x+dx,z+dz,r,"#7fb65b",1,8))
x,z,r=p.FONTAINE; S.append(f'<circle cx="{x}" cy="{z}" r="{r}" fill="#cbb999"/><circle cx="{x}" cy="{z}" r="{r-.22}" fill="#7cc6dc"/><circle cx="{x}" cy="{z}" r=".62" fill="#d9c9ab"/><circle cx="{x}" cy="{z}" r=".42" fill="#a5dcea"/>')
# murets et haies
for q,e,h in p.MURETS: S.append(ligne(q,e+.16,"#a8987f")+ligne(q,e,"#dccfb6"))
for q,e,h in p.HAIES:
    S.append(ligne(q,e+.18,"#5f8f45"))
    q=np.array(q,float)
    for i in range(len(q)-1):
        n=int(np.linalg.norm(q[i+1]-q[i])/.55)+1
        for t in np.linspace(0,1,n): S.append(rond(*(q[i]+(q[i+1]-q[i])*t),e*.5,rng.choice(["#7fb457","#8fc063","#76ab52"]),1,8))
# petites choses
for n,x,z,t,r in p.P:
    if n=="banc": S.append(f'<g transform="translate({x} {z}) rotate({-t})"><rect x="-.7" y="-.26" width="1.4" height=".52" rx=".12" fill="#a9713f"/><path d="M-.6 -.05 H.6" stroke="#d09a63" stroke-width=".1"/></g>')
    elif n=="etal": S.append(f'<rect x="{x-1.2}" y="{z-.6}" width="2.4" height="1.2" rx=".15" fill="#fff8e8"/>'+"".join(f'<rect x="{x-1.2+i*.6}" y="{z-.6}" width=".3" height="1.2" fill="#e8694b"/>' for i in range(4)))
    elif n=="puits": S.append(f'<circle cx="{x}" cy="{z}" r=".72" fill="#b5a68c"/><circle cx="{x}" cy="{z}" r=".42" fill="#5f93a5"/>')
    elif n=="table": S.append(f'<circle cx="{x}" cy="{z}" r=".5" fill="#fff8e8" stroke="#c98a4a" stroke-width=".12"/>')
    elif n in("caisse","tonneau"): S.append(f'<circle cx="{x}" cy="{z}" r=".36" fill="#a9713f"/>')
    elif n=="caillou": S.append(rond(x,z,max(r,.22),"#c4bfb2",1,7))
    elif n=="pot": S.append(f'<circle cx="{x}" cy="{z}" r=".26" fill="#d0714a"/>'+rond(x,z,.2,"#e9879a",1,6))
# les maisons : le toit vu du ciel, deux pentes, la faîtière, l'ombre portée
TOITS=["#e2795a","#d9694f","#e58d62","#cf6a58","#e08457"]
for i,m in enumerate(p.M):
    x0,z0,x1,z1=p.boite_maison(m); d=.28; x0-=d; z0-=d; x1+=d; z1+=d; c="#4d93b8" if m[9]=="chez_wisti" else TOITS[i%5]; f="#7ab7d3" if m[9]=="chez_wisti" else None
    S.append(f'<rect x="{x0+.35}" y="{z0+.4}" width="{x1-x0}" height="{z1-z0}" rx=".3" fill="#4a6b3a" opacity=".28"/><rect x="{x0}" y="{z0}" width="{x1-x0}" height="{z1-z0}" rx=".25" fill="{c}"/>')
    if m[4] in "ns": zm=(z0+z1)/2; S.append(f'<rect x="{x0}" y="{z0}" width="{x1-x0}" height="{(z1-z0)/2}" rx=".25" fill="#ffffff" opacity=".22"/>'+"".join(f'<path d="M{x0+.2} {z} H{x1-.2}" stroke="#5b3426" stroke-opacity=".16" stroke-width=".09" stroke-dasharray=".42 .12" stroke-dashoffset="{k*.27}"/>' for k,z in enumerate(np.arange(z0+.5,z1-.1,.5)))+f'<path d="M{x0} {zm} H{x1}" stroke="#fff3df" stroke-width=".2"/>')
    else: xm=(x0+x1)/2; S.append(f'<rect x="{x0}" y="{z0}" width="{(x1-x0)/2}" height="{z1-z0}" rx=".25" fill="#ffffff" opacity=".22"/>'+"".join(f'<path d="M{x} {z0+.2} V{z1-.2}" stroke="#5b3426" stroke-opacity=".16" stroke-width=".09" stroke-dasharray=".42 .12" stroke-dashoffset="{k*.27}"/>' for k,x in enumerate(np.arange(x0+.5,x1-.1,.5)))+f'<path d="M{xm} {z0} V{z1}" stroke="#fff3df" stroke-width=".2"/>')
# les arbres : assez clairs pour qu'on voie le chemin passer dessous
VERT=dict(vert=("#6fa84f","#93c66b"),chene=("#5f9a4a","#86bd62"),pomme=("#78ad4e","#a3cf6c"),rose=("#e58fa3","#f7bccb"),**{"or":("#e2a13c","#f6c969")})
for x,z,r,h in p.B: S.append(rond(x+.1,z+.14,r,"#3e6b32",.25)+rond(x,z,r,"#76ab52",1)+rond(x-r*.2,z-r*.25,r*.55,"#a0cd70",1,8))
for x,z,t,h,r,e in p.A:
    a,b=VERT[e]; r*=.80; S.append('<g opacity=".90">'+rond(x+.25,z+.32,r,"#3e6b32",.28)+rond(x,z,r,a,1,13,.13)); S+= [rond(x+math.cos(k)*r*.38-r*.14,z+math.sin(k)*r*.38-r*.18,r*.42,b,.9,9) for k in np.arange(4)*1.57+.5]
    if e=="pomme": S+=[f'<circle cx="{x+math.cos(k)*r*.6:.2f}" cy="{z+math.sin(k)*r*.6:.2f}" r=".13" fill="#e2503c"/>' for k in np.arange(6)*1.05]
    S.append("</g>")
# chez Wisti : un cœur sur le toit
S.append('<g transform="translate(-3 15.15) scale(.0165)"><path d="M0 38 C-36 12 -44 -6 -40 -22 C-35 -40 -12 -42 0 -22 C12 -42 35 -40 40 -22 C44 -6 36 12 0 38Z" fill="#fff6e4"/></g>')
EMP='<g fill="#5b4326"><path d="M0 -2 C14 -2 24 10 24 20 C24 30 14 32 0 28 C-14 32 -24 30 -24 20 C-24 10 -14 -2 0 -2Z"/><ellipse cx="-26" cy="-6" rx="8.4" ry="11"/><ellipse cx="26" cy="-6" rx="8.4" ry="11"/><ellipse cx="-10" cy="-20" rx="8.6" ry="12"/><ellipse cx="10" cy="-20" rx="8.6" ry="12"/></g>'
def svg(boite,l,h,s): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{boite}" width="{l}" height="{h}">{s}</svg>'
with tempfile.TemporaryDirectory() as d:
    P=ICI+"../../polices/"; json.dump(dict(L=[dict(n="carte",s=svg("-20 -16 40 32",1240,992,"".join(S))),dict(n="patte",s=svg("-40 -40 80 80",192,192,EMP))],cabin=P+"Cabin-Bold.woff",rond=P+"MPlusRond-ExtraBold.woff",d=d),open(d+"/l.json","w"))
    subprocess.run(["node",ICI+"../ecrans/trace.js",d+"/l.json"],check=True); im=cv2.imread(d+"/carte.png").astype(np.float32)/255; e=cv2.imread(d+"/patte.png",-1)
H,W=im.shape[:2]
def bruit(s,g): b=cv2.GaussianBlur(np.random.default_rng(g).normal(size=(H,W)).astype(np.float32),(0,0),s); return b/b.std()
# les bords tremblent un peu, la couleur se dépose par endroits, le papier garde son grain
y,x=np.mgrid[:H,:W].astype(np.float32); im=cv2.remap(im,x+bruit(9,1)*1.5,y+bruit(9,2)*1.5,cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
bord=np.abs(im-cv2.GaussianBlur(im,(0,0),5)).max(-1); im*=(1-.32*np.clip(bord*1.7,0,.6))[...,None]; im*=(1+.030*bruit(38,3)+.018*bruit(2.4,4)+.010*bruit(.8,5))[...,None]
v=np.hypot((x/W-.5)*1.05,(y/H-.5)*1.05); im=im*(1-.16*np.clip(v-.42,0,1)[...,None]*2)+np.array([.86,.95,1.])*.045
cv2.imwrite(T+"carte_quartier.png",(im.clip(0,1)*255+.5).astype(np.uint8)); cv2.imwrite(T+"empreinte.png",cv2.resize(e,(96,96),interpolation=cv2.INTER_AREA)); print("carte",W,H)
