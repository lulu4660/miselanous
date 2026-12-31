# Les deux héros de l'intro, dans le trait du logo : la petite tricolore et son copain roux. Un trot de seize images, puis assis.
# python3 chatons.py -> ../../textures/intro/marche_*.png (4 x 4 images de 440 x 330), assis_*.png, enseigne.png, papillon.png
import math,sys,os; from logo import *
D=T+"intro/"; L,H,N=440,330,16; SOL=280; FOULEE=61.5      # ce qu'une patte recule, posée (voir intro.gd : CADENCE, VITE)
def patte_(p):
    """Où est une patte à cet instant de son pas : posée la moitié du temps, elle recule avec le sol ; puis elle passe devant."""
    p%=1
    if p<.5: return FOULEE*(.5-p*2),0.
    k=(p-.5)*2; e=k*k*(3-2*k); return FOULEE*(-.5+e),20*math.sin(math.pi*k)**.8
def jambe(x,y,p,c,pied,e=30,arriere=False):
    dx,h=patte_(p); X,Y=x+dx,SOL-14-h; g=(x+X)/2+(-9 if arriere else 7)*(h/20+.35); d=f"M{x:.1f},{y:.1f} Q{g:.1f},{(y+Y)/2:.1f} {X:.1f},{Y:.1f}"; q=f'<ellipse cx="{X+5:.1f}" cy="{Y+3:.1f}" rx="21" ry="13.5" transform="rotate({-h*.9 if dx>0 else h*1.1:.1f} {X:.1f} {Y:.1f})"'
    return f'<path d="{d}" fill="none" stroke="{NUIT}" stroke-width="{e+15}" stroke-linecap="round"/>{q} fill="{NUIT}" stroke="{NUIT}" stroke-width="15"/>',f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{e}" stroke-linecap="round"/>{q} fill="{pied}"/>'
def trotte(k,copain):
    p=k/N; b=-4.5*math.cos(4*math.pi*p+.5); t=2*math.pi*p; base=ROUX if copain else CREME; loin="#cf7a38" if copain else "#dcc3a4"
    pal=[(loin,"#e6d3b6"),(loin,"#e6d3b6"),(ROUX if copain else ROUX,CREME),(base,CREME)]
    J=[jambe(126,214+b,p+.5,*pal[0],arriere=True),jambe(232,214+b,p,*pal[1]),jambe(112,214+b,p,*pal[2],arriere=True),jambe(218,214+b,p+.5,*pal[3])]
    a=math.sin(t-.6)*9; q=f"M92,{190+b:.1f} C58,{178+b:.1f} {40+a*.4:.1f},{140+b:.1f} {52+a:.1f},{104+b:.1f} C{58+a*1.4:.1f},{84+b:.1f} {74+a*1.7:.1f},{78+b:.1f} {80+a*1.9:.1f},{92+b:.1f}"
    corps=f"M82,{196+b:.1f} C78,{160+b:.1f} 108,{146+b:.1f} 150,{148+b:.1f} C190,{150+b:.1f} 236,{146+b:.1f} 254,{172+b:.1f} C266,{204+b:.1f} 250,{236+b:.1f} 214,{240+b:.1f} C176,{245+b:.1f} 130,{246+b:.1f} 104,{238+b:.1f} C88,{230+b:.1f} 83,{214+b:.1f} 82,{196+b:.1f}Z"
    taches=f'<path d="M60,130 L150,130 C156,164 134,176 128,196 C122,216 96,220 60,226Z" fill="url(#roux)"/><path d="M168,130 L232,130 C232,160 218,178 196,176 C176,174 166,158 168,130Z" fill="url(#brun)"/>' if not copain else f'<ellipse cx="176" cy="{250+b:.1f}" rx="92" ry="24" fill="{CREME}"/><g fill="none" stroke="#d9762f" stroke-width="10" stroke-linecap="round"><path d="M112,{140+b:.1f} L108,{178+b:.1f} M142,{138+b:.1f} L139,{180+b:.1f} M172,{138+b:.1f} L171,{178+b:.1f}"/></g>'
    bt=-3.4*math.cos(4*math.pi*p-.5); inc=1.6*math.sin(4*math.pi*p); bout=f'<path d="{q}" fill="none" stroke="{CREME}" stroke-width="22" stroke-linecap="round" pathLength="100" stroke-dasharray="0 82 40"/>'
    return f'''<svg x="{k%4*L}" y="{k//4*H}" width="{L}" height="{H}" viewBox="0 0 {L} {H}"><clipPath id="c{k}"><path d="{corps}"/></clipPath>{J[0][0]}{J[1][0]}{J[0][1]}{J[1][1]}
    <path d="{q}" fill="none" stroke="{NUIT}" stroke-width="37" stroke-linecap="round"/><path d="{q}" fill="none" stroke="{ROUX if copain else BRUN}" stroke-width="22" stroke-linecap="round"/>{bout}
    <path d="{corps}" fill="{NUIT}" stroke="{NUIT}" stroke-width="15" stroke-linejoin="round"/>{J[2][0]}{J[3][0]}<path d="{corps}" fill="{base}"/><g clip-path="url(#c{k})">{taches}</g>{J[2][1]}{J[3][1]}
    <g transform="translate(276 {126+bt:.1f}) rotate({inc:.2f}) scale(.605)">{tete(12.5,16,copain,5*math.sin(4*math.pi*p-1.2))}</g></svg>'''
def assis(copain):
    c,g,d=(ROUX,ROUX,ROUX) if copain else (CREME,ROUX,BRUN)
    return 300,440,f'''{DEFS}<g transform="translate(150 178) scale(.84)"><path d="M-104,60 C-140,130 -150,230 -150,400 L150,400 C150,230 140,130 104,60Z" fill="{c}" stroke="{NUIT}" stroke-width="25" paint-order="stroke"/><path d="M-112,82 C-140,140 -150,240 -150,400 L-96,400 C-98,240 -96,170 -76,96Z" fill="{g}"/><path d="M112,82 C140,140 150,240 150,400 L104,400 C104,250 98,170 76,96Z" fill="{d}"/>{f'<ellipse cx="0" cy="250" rx="62" ry="140" fill="{CREME}"/>' if copain else ''}{tete(12.5,0,copain)}</g>'''
def enseigne():
    d=[]; x=0
    for ch in "Le refuge":
        if ch==" ": x+=26; continue
        q,w,_=lettre(ch,x,0,104,0); d.append(q); x+=w-3
    r=lambda c,e: f'fill="{c}" stroke="{NUIT}" stroke-width="{e}" stroke-linejoin="round" paint-order="stroke"'
    return 640,200,f'''{DEFS}<path d="M70,0 L70,40 M570,0 L570,40" stroke="{NUIT}" stroke-width="12"/><path d="M24,52 C120,38 520,38 616,52 C626,90 626,130 616,172 C520,186 120,186 24,172 C14,130 14,90 24,52Z" {r("#c98a50",14)}/><path d="M40,82 C200,72 420,74 600,84 M36,112 C220,104 460,106 604,114 M40,146 C200,140 440,142 600,148" fill="none" stroke="#a96c3a" stroke-width="5" opacity=".55"/>
    <g transform="translate({320-x/2-34:.0f} 148)"><path d="{' '.join(d)}" {r("#fff4dc",13)}/></g>{coeur(320+x/2+22,112,30)} {r("url(#cc)",20)}/>'''
def papillon():      # deux images : ailes ouvertes, ailes relevées
    def un(x,k): return "".join(f'<g transform="translate({x} 60) scale({s*k} 1)"><path d="M3,2 C14,-34 44,-44 50,-26 C54,-10 30,4 4,6Z" fill="#ffb25e" stroke="{NUIT}" stroke-width="6" stroke-linejoin="round"/><path d="M3,6 C22,4 40,14 34,28 C28,40 8,30 3,10Z" fill="#ff8f6b" stroke="{NUIT}" stroke-width="6" stroke-linejoin="round"/><circle cx="36" cy="-20" r="6" fill="#fff3d6"/></g>' for s in(-1,1))+f'<path d="M{x},46 L{x},80" stroke="{NUIT}" stroke-width="9" stroke-linecap="round"/><path d="M{x},46 C{x-4},34 {x-10},30 {x-16},28 M{x},46 C{x+4},34 {x+10},30 {x+16},28" fill="none" stroke="{NUIT}" stroke-width="4" stroke-linecap="round"/>'
    return 240,120,un(60,1)+un(180,.42)
if __name__=="__main__":
    os.makedirs(D,exist_ok=True); d=dict(enseigne=enseigne(),papillon=papillon())
    for n,c in(("tricolore",False),("roux",True)): d["marche_"+n]=(4*L,4*H,DEFS+"".join(trotte(k,c) for k in range(N))); d["assis_"+n]=assis(c)
    for n,x in rend(d).items(): ecrit("intro/"+n+".png",gouache(x,.34))
