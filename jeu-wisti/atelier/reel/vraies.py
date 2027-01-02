"""De vraies matières photographiées (Poly Haven et ambientCG, licence CC0) pour les recettes de la maison (../maison/revetements.py) :
leur clarté, leur relief et leur brillance, posés morceau par morceau (chaque lame, chaque carreau a son bout de photo).
Les photos se téléchargent avec prend.py dans $LIBRE/matieres et $LIBRE/acg."""
import os,glob,math,functools; import numpy as np,cv2
L=os.environ.get("LIBRE",os.path.dirname(os.path.abspath(__file__))+"/../out/libre")+"/"
TAILLE=dict(oak_veneer_01=1.83,oak_veneer_03=1.,american_walnut_veneer=1.,white_oak_veneer=.5,weathered_planks=2.,painted_plaster_wall=2.,white_plaster_02=1.,rough_linen=.3,hessian_230=.3,cotton_jersey=.3,velour_velvet=.3,curly_teddy_natural=.3,polar_fleece=.3,smooth_concrete_floor=2.,concrete_wall_006=2.,worn_rock_natural_01=2.,slab_tiles=2.4,red_brick=1.4,leafy_grass=2.,forrest_ground_01=2.,gravel_floor_02=2.,ganges_river_pebbles=2.2,sand_01=1.5,wood_chips=2.,brown_mud_leaves_01=1.3,cobblestone_floor_08=2.,stone_pathway=2.,park_dirt=3.,castle_wall_slates=2.5,clay_roof_tiles_02=2.5,rustic_stone_wall=1.5,japanese_zelkova_bark=1.8,japanese_hackberry_bark=1.5,pine_bark=2.,jolcham_oak_bark_01=1.,snow_02=2.,wood_floor_deck=1.8,marble_01=1.5,interior_tiles=1.9,Grass004=1.3,Grass005=1.3,Carpet012=.6,Carpet016=1.,Wicker010A=.35,Wicker013=.6,Leather026=.4,Metal032=.6,Ground037=2.,Marble012=1.2,Moss001=.7,Moss002=1.,Gravel022=.8,Gravel023=.8,Ground048=1.2,Ground054=1.5,farm_soil=2.5,brown_mud_03=1.6,Carpet001=1.)
DEBOUT={"oak_veneer_01","white_oak_veneer"}      # le fil y est vertical : on le couche
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4).astype(np.float32)
@functools.lru_cache(24)
def photo(n):
    """couleur (linéaire), clarté (1 : la moyenne), pente du relief (vers la droite, vers le bas), rugosité ; le fil couché."""
    d=L+("matieres/" if os.path.isdir(L+"matieres/"+n) else "acg/")+n+"/"; f=lambda *k:next((g for q in k for g in sorted(glob.glob(d+f"*{q}*.jpg"))),None); c=lin(cv2.imread(f("Diffuse","Color"))[...,::-1].astype(np.float32)/255); q=c@np.array([.3,.55,.15],np.float32); q=q/q.mean()
    nn=cv2.imread(f("nor_gl","NormalGL"))[...,::-1].astype(np.float32)/127.5-1; z=np.maximum(nn[...,2],.2); s=np.stack([-nn[...,0]/z,nn[...,1]/z],-1); g=f("Rough"); r=cv2.imread(g,0).astype(np.float32)/255 if g else np.full(q.shape,.6,np.float32)
    if n in DEBOUT: c,q,r=[np.rot90(a).copy() for a in(c,q,r)]; s=np.rot90(s); s=np.stack([s[...,1],-s[...,0]],-1).copy()
    return c,q,s-s.mean((0,1)),r
def lis(a,u,v):
    """a lue en (u, v), en tours d'image, sans couture."""
    h,l=a.shape[:2]; return cv2.remap(np.pad(a,((0,1),(0,1))+((0,0),)*(a.ndim-2),mode="wrap"),((u%1)*l).astype(np.float32),((v%1)*h).astype(np.float32),cv2.INTER_LINEAR)
def doux(a,t):      # évite les points brillants quand la photo est plus fine que l'image
    return cv2.GaussianBlur(a,(0,0),t,borderType=cv2.BORDER_WRAP if 0 else cv2.BORDER_REFLECT) if t>.35 else a
def pose(n,forme,metres,num=None,ang=None,taille=None,graine=3,sens=None):
    """La matière n posée sur une image de cette forme qui mesure tant de mètres de large : clarté, pentes, rugosité, couleur."""
    H,W=forme[:2]; c,q,s,r=photo(n); t=taille or TAILLE[n]; Y,X=np.mgrid[0:H,0:W].astype(np.float32); X=(X+.5)/W*metres; Y=(Y+.5)/W*metres; fin=(metres/W)/(t/q.shape[1]); k=.42*fin if fin>1.15 else 0
    c,q,s,r=[doux(a,k) for a in(c,q,s,r)]
    if num is None: kx=max(1,round(metres/t)); ky=max(1,round(metres*H/W/t)); u,v=X/metres*kx,Y/(metres*H/W)*ky; a=np.zeros(1,np.float32)
    else:
        num=num.astype(int); g=np.random.default_rng(graine); m=int(num.max())+1; a=np.zeros((H,W),np.float32) if ang is None else ang.astype(np.float32); d=g.integers(0,2,m)*math.pi if sens is None else np.zeros(m); a=a+d[num]; co,si=np.cos(a),np.sin(a); u=(X*co+Y*si)/t+g.random(m)[num]; v=(-X*si+Y*co)/t+g.random(m)[num]
    q,s,r,c=lis(q,u,v),lis(s,u,v),lis(r,u,v),lis(c,u,v); co,si=np.cos(a),np.sin(a); s=np.stack([s[...,0]*co-s[...,1]*si,s[...,0]*si+s[...,1]*co],-1); return q,s,r,c
