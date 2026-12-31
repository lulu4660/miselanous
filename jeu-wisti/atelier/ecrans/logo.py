# Le nom du jeu et son icône : un chaton tricolore, des oreilles pour l'accent, un cœur pour le point. Tout est dessiné ici.
# python3 logo.py   -> textures/ui/titre_*.png, textures/icone*.png, textures/ouverture.png
import io,json,math,os,subprocess,sys,tempfile,numpy as np,cv2; from fontTools.ttLib import TTFont; from fontTools.pens.svgPathPen import SVGPathPen; from fontTools.pens.transformPen import TransformPen
ICI=os.path.dirname(os.path.abspath(__file__)); T=ICI+"/../../textures/"; POL=ICI+"/../../polices/"; sys.path.insert(0,ICI+"/../piece"); from pinceau import peint
F=TTFont(POL+"MPlusRond-ExtraBold.woff"); G=F.getGlyphSet(); CM=F.getBestCmap()
NUIT,CREME,ROUX,BRUN,ROSE="#43263a","#fff4e2","#f49a4c","#7d5140","#f3796f"
def lettre(ch,x,y,t,a,dx=0):
    """Le tracé d'une lettre : corps t, posée en x,y, penchée de a degrés autour de son milieu."""
    k=t/1000; w=G[CM[ord(ch)]].width*k; r=math.radians(a); c,s=math.cos(r),math.sin(r); mx,my=x+w/2,y-.30*t
    f=lambda u,v:(mx+(u-mx)*c-(v-my)*s,my+(u-mx)*s+(v-my)*c); o=f(x,y); p=SVGPathPen(G,lambda v:f"{v:.1f}"); G[CM[ord(ch)]].draw(TransformPen(p,(c*k,s*k,s*k,-c*k,o[0],o[1]))); return p.getCommands(),w,(mx,my)
def coeur(x,y,r,a=0): return f'<path transform="translate({x:.1f} {y:.1f}) rotate({a}) scale({r/50:.3f})" d="M0,44 C-16,30 -50,8 -50,-17 C-50,-36 -36,-47 -22,-47 C-11,-47 -4,-41 0,-33 C4,-41 11,-47 22,-47 C36,-47 50,-36 50,-17 C50,8 16,30 0,44Z"'
TETE="M-150,8 C-152,-62 -96,-112 0,-112 C96,-112 152,-62 150,8 C149,40 138,66 112,86 C84,108 44,118 0,118 C-44,118 -84,108 -112,86 C-138,66 -149,40 -150,8Z"
OG="M-138,-30 C-148,-92 -146,-140 -134,-166 C-128,-180 -116,-180 -104,-170 C-78,-150 -54,-122 -38,-98Z"; OD="M138,-30 C148,-92 146,-140 134,-166 C128,-180 116,-180 104,-170 C78,-150 54,-122 38,-98Z"
def oeil(x):
    return f'''<g transform="translate({x} 6)"><ellipse rx="33" ry="38" fill="{NUIT}"/><ellipse rx="27" ry="32" cy="1" fill="url(#iris)"/><ellipse rx="19" ry="25" cy="-1" fill="#24131f"/>
    <ellipse cx="-9" cy="-14" rx="10.5" ry="12" fill="#fff"/><circle cx="10" cy="13" r="5.2" fill="#fff" opacity=".9"/></g>'''
def yeux_fermes(quoi):
    """ravi : ses yeux sourient ; pique : le nez lui chatouille ; atchoum : tout est fermé, sauf la bouche."""
    c={"ravi":"M-28,12 C-20,-14 20,-14 28,12","pique":"M-27,-4 C-14,10 14,10 27,-4 M-22,16 C-10,22 10,22 22,16"}.get(quoi); r=""
    for s in(-1,1): r+=f'<path transform="translate({s*62} 6)" d="{c or f"M{-s*24},-20 L{s*20},2 L{-s*24},24"}" fill="none" stroke="{NUIT}" stroke-width="{11 if c else 13}" stroke-linecap="round" stroke-linejoin="round"/>'
    return r
BOUCHE='<path d="M0,58 L0,66 M-24,64 C-23,80 -4,82 0,67 C4,82 23,80 24,64" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round"/>'%NUIT
def bouche(quoi):
    if quoi=="atchoum": return f'<path d="M-30,64 C-14,58 14,58 30,64 C38,92 22,112 0,112 C-22,112 -38,92 -30,64Z" fill="#8d2f45" stroke="{NUIT}" stroke-width="7" stroke-linejoin="round"/><path d="M-19,98 C-14,84 14,84 19,98 C12,108 -12,108 -19,98Z" fill="#f98f84"/>'
    if quoi=="pique": return f'<path d="M0,58 L0,66 M-20,74 C-12,62 -6,66 0,67 C6,66 12,62 20,74" fill="none" stroke="{NUIT}" stroke-width="7" stroke-linecap="round"/>'
    return BOUCHE
def tete(trait=13,dx=0,copain=False,oreille=0,mine=""):
    """Le chaton, de face. Origine : entre ses yeux. dx : il regarde sur le côté ; copain : le petit roux ; oreille : elles remuent (degrés)."""
    m="".join(f'<path d="M{s*88},{y} C{s*122},{y-6+q} {s*150},{y-8+q*1.6} {s*182},{y-4+q*2.4}" fill="none" stroke="#fff8ea" stroke-width="5" stroke-linecap="round"/>' for s in(-1,1) for y,q in((44,-7),(58,0),(72,7)))
    A,B=[f'transform="rotate({k*oreille:.1f} {x} -60)"' for k,x in((1,-90),(-1,90))]; og,od=ROUX,ROUX if copain else BRUN
    taches=f'''<g transform="translate({dx} 0)"><ellipse cx="0" cy="66" rx="66" ry="44" fill="{CREME}"/></g><g fill="none" stroke="#d9762f" stroke-linecap="round" stroke-width="12"><path d="M0,-116 L0,-74 M-34,-112 C-30,-98 -30,-88 -33,-78 M34,-112 C30,-98 30,-88 33,-78 M-146,14 C-130,14 -122,16 -114,20 M-142,40 C-128,38 -120,38 -112,40 M146,14 C130,14 122,16 114,20 M142,40 C128,38 120,38 112,40"/></g>''' if copain else f'''<g transform="translate({dx*.6} 0)"><path d="M-190,-130 L-14,-130 C-8,-96 -22,-70 -40,-52 C-54,-38 -52,-14 -70,2 C-92,22 -128,26 -190,30Z" fill="url(#roux)"/>
    <path d="M190,-130 L26,-130 C22,-104 34,-84 54,-70 C78,-54 80,-34 92,-14 C106,6 134,12 190,14Z" fill="url(#brun)"/>
    <g fill="none" stroke-linecap="round" stroke-width="11"><path d="M-62,-116 C-58,-98 -58,-88 -62,-76 M-92,-104 C-86,-88 -86,-80 -90,-68" stroke="#d9762f"/><path d="M70,-116 C67,-100 70,-92 76,-82" stroke="#5d392e"/></g></g>'''
    return f'''<g stroke-linejoin="round"><g fill="{NUIT}" stroke="{NUIT}" stroke-width="{2*trait}"><path d="{OG}" {A}/><path d="{OD}" {B}/><path d="{TETE}"/></g>
    <g {A}><path d="{OG}" fill="{og}"/><path d="M-124,-72 C-128,-112 -126,-134 -120,-148 C-102,-136 -84,-118 -70,-100Z" fill="#f7b0a0"/></g><g {B}><path d="{OD}" fill="{od}"/><path d="M124,-72 C128,-112 126,-134 120,-148 C102,-136 84,-118 70,-100Z" fill="{'#f7b0a0' if copain else '#e59a8e'}"/></g>
    <path d="{TETE}" fill="url(#{'roux' if copain else 'robe'})"/><g clip-path="url(#t)">{taches}
    <ellipse cx="0" cy="142" rx="150" ry="46" fill="#e8b894" opacity=".45"/><ellipse cx="{-98+dx}" cy="52" rx="29" ry="18" fill="#f98f84" opacity=".55"/><ellipse cx="{98+dx}" cy="52" rx="29" ry="18" fill="#f98f84" opacity=".55"/></g>
    <g transform="translate({dx} 0)">{yeux_fermes(mine) if mine else oeil(-62)+oeil(62)}<path d="M-12,42 C-12,36 12,36 12,42 C12,50 4,57 0,58 C-4,57 -12,50 -12,42Z" fill="{ROSE}" stroke="{NUIT}" stroke-width="5"/>
    {bouche(mine)}{m}</g></g>'''
def patte(x,y,a,fond=CREME,trait=12):
    return f'''<g transform="translate({x} {y}) rotate({a})" stroke-linejoin="round"><path id="p" d="M-34,14 C-40,-22 -20,-40 0,-40 C20,-40 40,-22 34,14 C32,34 16,40 0,40 C-16,40 -32,34 -34,14Z" fill="{fond}" stroke="{NUIT}" stroke-width="{2*trait}" paint-order="stroke"/>
    <path d="M-12,38 C-13,28 -12,22 -10,17 M12,38 C13,28 12,22 10,17" fill="none" stroke="{NUIT}" stroke-width="7" stroke-linecap="round"/></g>'''
DEFS=f'''<defs><radialGradient id="iris" cx=".5" cy=".8" r=".8"><stop offset="0" stop-color="#ffd76a"/><stop offset=".6" stop-color="#e79a35"/><stop offset="1" stop-color="#8a4a25"/></radialGradient>
<linearGradient id="robe" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffaf0"/><stop offset="1" stop-color="#ffe9cf"/></linearGradient><linearGradient id="roux" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb060"/><stop offset="1" stop-color="#f08d3e"/></linearGradient>
<linearGradient id="brun" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8f5f4b"/><stop offset="1" stop-color="#6d4335"/></linearGradient><linearGradient id="mots" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffdf4"/><stop offset=".45" stop-color="#ffeec6"/><stop offset="1" stop-color="#ffc877"/></linearGradient>
<linearGradient id="cc" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ff9a86"/><stop offset="1" stop-color="#ea5d62"/></linearGradient><clipPath id="t"><path d="{TETE}"/></clipPath></defs>'''
def titre(part="",mine=""):
    """Le nom du jeu, en trois couches : le chat, les lettres, et ses pattes par-dessus (scripts/ecrans/titre.gd les anime)."""
    W,H=1120,700; t=292; x=0; y=560; P=[]; mil=[]
    for k,(c,dy,a) in enumerate(zip("Calıcats",(4,-10,-20,-24,-24,-20,-10,4),(-7,-4,-3,-1,1,3,4,7))):
        d,w,m=lettre(c,x,y+dy,t,a); P.append(d); mil.append((*m,w)); x+=w-(17 if c not in"lı" else 14)
    dec=(W-x-14)/2; L=" ".join(P); ax,ay,_=mil[1]; ix,iy,_=mil[3]
    # l'accent : deux oreilles ; le point : un cœur
    ax,ay=ax-3,ay-82; o=[f'M{ax+s*4:.1f},{ay+4:.1f} C{ax+s*8:.1f},{ay-20:.1f} {ax+s*26:.1f},{ay-54:.1f} {ax+s*46:.1f},{ay-66:.1f} C{ax+s*56:.1f},{ay-70:.1f} {ax+s*62:.1f},{ay-62:.1f} {ax+s*64:.1f},{ay-48:.1f} C{ax+s*67:.1f},{ay-26:.1f} {ax+s*64:.1f},{ay-6:.1f} {ax+s*58:.1f},{ay+8:.1f} C{ax+s*40:.1f},{ay-4:.1f} {ax+s*22:.1f},{ay-4:.1f} {ax+s*4:.1f},{ay+4:.1f}Z' for s in(-1,1)]
    i_=[f'M{ax+s*24:.1f},{ay-12:.1f} C{ax+s*30:.1f},{ay-30:.1f} {ax+s*40:.1f},{ay-42:.1f} {ax+s*48:.1f},{ay-48:.1f} C{ax+s*52:.1f},{ay-34:.1f} {ax+s*52:.1f},{ay-18:.1f} {ax+s*50:.1f},{ay-7:.1f} C{ax+s*42:.1f},{ay-12:.1f} {ax+s*34:.1f},{ay-13:.1f} {ax+s*24:.1f},{ay-12:.1f}Z' for s in(-1,1)]
    tout=f'<path d="{L} {" ".join(o)}"/>{coeur(ix,iy-112,37)}/>'; mx=ix+226
    chat=f'<g transform="translate({mx:.0f} 214) scale(1.02)">{tete(12,mine=mine)}</g>'; pa=f'<g transform="translate({mx:.0f} 0)">{patte(-104,318,-8)}{patte(104,318,8)}</g>'
    if part in("tete","pattes"): tout_,chat,pa="",chat if part=="tete" else "",pa if part=="pattes" else ""
    else: tout_=1
    if part=="mots": chat=pa=""
    return W,H,f'''{DEFS}<filter id="o" x="-10%" y="-10%" width="120%" height="130%"><feGaussianBlur in="SourceAlpha" stdDeviation="9"/><feOffset dy="12"/><feComponentTransfer><feFuncA type="linear" slope=".38"/></feComponentTransfer><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>
    <g filter="url(#o)"><g transform="translate({dec:.0f} 0)">{chat}{f'<g fill="{NUIT}" stroke="{NUIT}" stroke-width="42" stroke-linejoin="round">{tout}</g>' if tout_ else ""}
    {f'''<path d="{L}" fill="url(#mots)" transform="translate(0 0)"/><path d="{" ".join(o)}" fill="{ROUX}"/><path d="{" ".join(i_)}" fill="#ffd3c0"/>{coeur(ix,iy-112,37)} fill="url(#cc)"/><ellipse cx="{ix-15:.0f}" cy="{iy-128:.0f}" rx="8" ry="6" fill="#fff" opacity=".75" transform="rotate(-30 {ix-15:.0f} {iy-128:.0f})"/>''' if tout_ else ""}{pa}</g></g>'''
def icone(fond=True,chat=True,s=1.95,y=500):
    N=1080; r="".join(f'<path d="M540,560 L{540+1100*math.cos(a):.0f},{560+1100*math.sin(a):.0f} L{540+1100*math.cos(a+.13):.0f},{560+1100*math.sin(a+.13):.0f}Z" fill="#fff" opacity=".13"/>' for a in np.linspace(0,2*math.pi,24,endpoint=False))
    f=f'<defs><radialGradient id="f" cx=".5" cy=".46" r=".75"><stop offset="0" stop-color="#ffe7a8"/><stop offset=".45" stop-color="#8fd3bf"/><stop offset="1" stop-color="#3f9d9b"/></radialGradient></defs><rect width="{N}" height="{N}" fill="url(#f)"/>{r}' if fond else ""
    if not chat: return N,N,DEFS+f
    c=f'''<g transform="translate(540 {y}) scale({s})"><path d="M-104,70 C-140,130 -152,230 -150,330 L-150,700 L150,700 L150,330 C152,230 140,130 104,70Z" fill="{CREME}" stroke="{NUIT}" stroke-width="26" stroke-linejoin="round" paint-order="stroke"/><path d="M-112,82 C-140,140 -152,240 -150,330 L-150,700 L-96,700 L-96,330 C-98,240 -96,170 -76,96Z" fill="{ROUX}"/><path d="M112,82 C140,140 152,240 150,330 L150,700 L104,700 L104,330 C104,250 98,170 76,96Z" fill="{BRUN}"/>
    <g transform="translate(0 -46)">{tete(13)}</g>{coeur(0,176,92)} fill="{NUIT}" stroke="{NUIT}" stroke-width="{26*50/92:.1f}" stroke-linejoin="round"/>{coeur(0,176,92)} fill="url(#cc)"/><ellipse cx="-42" cy="124" rx="19" ry="12" fill="#fff" opacity=".7" transform="rotate(-32 -42 124)"/>{patte(-86,182,58,ROUX,13)}{patte(86,182,-58,CREME,13)}</g>'''
    return N,N,DEFS+f+c
def une_couleur(s=1.26,y=545):
    """L'icône d'une seule couleur : le téléphone choisit laquelle. Les yeux, le nez et le cœur sont des trous."""
    yeux="".join(f'<ellipse cx="{x}" cy="-40" rx="27" ry="33"/>' for x in(-62,62)); vif="".join(f'<circle cx="{x-9}" cy="-52" r="10"/>' for x in(-62,62))
    return 1080,1080,f'''<defs><mask id="m" maskUnits="userSpaceOnUse" x="-600" y="-600" width="1200" height="1400"><rect x="-600" y="-600" width="1200" height="1400" fill="#fff"/><g fill="#000">{yeux}<path d="M-13,-5 C-13,-11 13,-11 13,-5 C13,4 4,11 0,12 C-4,11 -13,4 -13,-5Z"/>{coeur(0,176,92)}/></g><g fill="none" stroke="#000" stroke-width="13"><path d="M-104,78 C-70,96 70,96 104,78"/></g><g fill="#fff">{vif}</g></mask></defs>
    <g transform="translate(540 {y}) scale({s})" fill="#fff" stroke="#fff" stroke-width="12" stroke-linejoin="round" mask="url(#m)"><path d="M-104,70 C-140,130 -152,230 -150,330 L-150,700 L150,700 L150,330 C152,230 140,130 104,70Z"/><g transform="translate(0 -46)"><path d="{OG}"/><path d="{OD}"/><path d="{TETE}"/></g></g>'''
def ouverture():
    """Ce qu'on voit le temps que le jeu se réveille : sa tête, dans un rond de lumière."""
    return 720,720,f'''{DEFS}<defs><radialGradient id="r"><stop offset="0" stop-color="#fff2c9"/><stop offset=".8" stop-color="#ffcf8c"/><stop offset="1" stop-color="#f7b06c"/></radialGradient><clipPath id="c"><circle cx="360" cy="360" r="330"/></clipPath></defs><circle cx="360" cy="360" r="330" fill="url(#r)"/><g clip-path="url(#c)"><g transform="translate(360 640) scale(1.5)"><path d="M-104,-60 C-150,0 -150,80 -150,130 L150,130 C150,80 150,0 104,-60Z" fill="{CREME}" stroke="{NUIT}" stroke-width="24"/></g></g><g transform="translate(360 392) scale(1.5)">{tete(12)}</g>'''
def rend(L):
    """Chromium trace les dessins, sur fond transparent."""
    d=tempfile.mkdtemp(); json.dump(dict(cabin=POL+"Cabin-Bold.woff",rond=POL+"MPlusRond-ExtraBold.woff",d=d,L=[dict(n=n,s=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{s}</svg>') for n,(w,h,s) in L.items()]),open(d+"/q.json","w"))
    subprocess.run(["node",ICI+"/trace.js",d+"/q.json"],check=True); return {n:cv2.imread(f"{d}/{n}.png",-1).astype(np.float32)/255 for n in L}
def gouache(I,force=.42,graine=3):
    """Une légère matière de peinture, sans perdre la netteté du trait."""
    I=np.dstack([I,np.ones(I.shape[:2],np.float32)]) if I.shape[2]==3 else I; a=I[...,3]; c=I[...,2::-1]; g=cv2.cvtColor(c,cv2.COLOR_RGB2GRAY); g=cv2.GaussianBlur(g,(0,0),5); an=np.arctan2(cv2.Sobel(g,cv2.CV_32F,0,1),cv2.Sobel(g,cv2.CV_32F,1,0))+np.pi/2
    p=peint(c.astype(np.float32),np.where(a>.02,0,-1).astype(np.int32),[(11,4,1,.03,.05,.05,.05),(5,4,.9,.03,.05,.05,.05)],an.astype(np.float32),graine=graine)[...,:3]; return np.dstack([(c*(1-force)+p*force)[...,::-1],a])
def ecrit(n,x): cv2.imwrite(T+n,(np.clip(x,0,1)*255+.5).astype(np.uint8)); print(n,x.shape)
def taille(x,n,m=None): a=x[...,3:]; q=cv2.resize(np.dstack([x[...,:3]*a,a]),(n,m or n),interpolation=cv2.INTER_AREA); return np.dstack([q[...,:3]/np.maximum(q[...,3:],1/255),q[...,3]])
if __name__=="__main__":
    MINES=("","ravi","pique","atchoum"); C={"mots":("mots",""),"pattes":("pattes",""),**{"tete"+("_"+m if m else ""):("tete",m) for m in MINES}}
    R=rend(dict(**{"t_"+n:titre(*q) for n,q in C.items()},titre=titre(),icone=icone(),fond=icone(True,False),chat=icone(False,s=1.26,y=545),mono=une_couleur(),ouverture=ouverture()))
    t=gouache(R["titre"]); y,x=np.nonzero(t[...,3]>.02); t=t[y.min():y.max()+1,x.min():x.max()+1]; K=940/t.shape[1]; h=round(940*t.shape[0]/t.shape[1])
    cote=lambda n: taille(gouache(R["t_"+n])[y.min():y.max()+1,x.min():x.max()+1],940,h)
    def coupe(ns):  # le même cadre pour toutes ses mines
        l=[cote(n) for n in ns]; yy,xx=np.nonzero(np.max([q[...,3] for q in l],0)>.004); a,b,c,d=yy.min(),yy.max()+1,xx.min(),xx.max()+1
        for n,q in zip(ns,l): ecrit(f"ui/titre_{n}.png",q[a:b,c:d])
        print(ns[0],"Rect2(%d, %d, %d, %d)"%(c,a,d-c,b-a))
    print(h); coupe([n for n in C if n[0]=="t"]); coupe(["mots"]); coupe(["pattes"])
    N=1080; yy,xx=np.mgrid[0:N,0:N]+.5; q=np.abs(np.stack([xx,yy])-N/2)-(N/2-8-236); d=np.hypot(*np.maximum(q,0))+np.minimum(q.max(0),0)-236
    i=gouache(R["icone"]); i[...,3]=np.clip(.5-d,0,1); ecrit("icone.png",taille(i,512))
    ecrit("icone_fond.png",taille(gouache(R["fond"]),432)[...,:3]); ecrit("icone_avant.png",taille(gouache(R["chat"]),432)); ecrit("icone_mono.png",taille(R["mono"],432)); ecrit("ouverture.png",taille(gouache(R["ouverture"]),360))
