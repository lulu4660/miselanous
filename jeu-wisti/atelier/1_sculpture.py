# Construit Wisti à partir du chat de base "Fripouille" (guillaume.bolis, CC-BY 4.0)
import bpy, bmesh, numpy as np, math, sys, os
from mathutils import Vector, Matrix
import os
R_=os.path.dirname(os.path.abspath(__file__))+"/"
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
d=np.load(R_+"src/body.npz"); V=d["V"].copy(); F=d["F"]; UV=d["UV"]; nm=[str(n) for n in d["nm"]]
W=np.zeros((len(V),len(nm)))
for k in range(4): np.add.at(W,(np.arange(len(V)),d["j"][:,k]),d["w"][:,k])
G=lambda n: next(i for i,x in enumerate(nm) if x.startswith(n+"_"))
def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
# ---------- 1. morphologie : tête de Wisti ----------
REPERES={   # repère : (position sur le modèle brut, position mesurée sur Wisti)
  'oeil':((0.27, -3.8, 3.81),(0.278, -3.772, 3.796)),
  'oeil_ext':((0.41, -3.72, 3.82),(0.386, -3.734, 3.834)),
  'oeil_int':((0.155, -3.86, 3.765),(0.17, -3.836, 3.754)),
  'aile':((0.095, -4.13, 3.575),(0.107, -4.123, 3.528)),
  'or_pointe':((0.67, -3.5, 4.66),(0.668, -3.408, 4.673)),
  'or_int':((0.28, -3.36, 4.31),(0.28, -3.41, 4.354)),
  'or_ext':((0.685, -3.12, 4.02),(0.68, -3.183, 4.001)),
  'nez_haut':((0.0, -4.155, 3.645),(-0.0, -4.147, 3.59)),
  'nez':((0.0, -4.172, 3.585),(0.0, -4.185, 3.543)),
  'nez_bas':((0.0, -4.15, 3.5),(-0.0, -4.094, 3.453)),
  'menton':((0.0, -3.92, 3.14),(-0.0, -3.935, 3.161)),
  'crane':((0.0, -3.3, 4.335),(-0.0, -3.32, 4.290)),
  'front':((0.0, -3.8, 4.13),(0.0, -3.776, 4.169)),
  'stop':((0.0, -3.97, 3.8),(-0.0, -3.976, 3.825)),
}
O=V.copy()
P0=[];P1=[]
for b_,x_ in REPERES.values():
    x_=(0.,)+tuple(x_[1:]) if b_[0]==0 else x_
    for sg in((1,) if b_[0]==0 else (1,-1)): P0.append((b_[0]*sg,b_[1],b_[2])); P1.append((x_[0]*sg,x_[1],x_[2]))
for q in[(.715,-3.3,3.6),(.6,-2.85,3.3),(.5,-3.6,3.3),(.45,-2.7,4.0),(.5,-3.75,3.55)]:   # joues et nuque ne bougent pas
    for sg in(1,-1): P0.append((q[0]*sg,q[1],q[2])); P1.append(P0[-1])
for q in[(0,-2.8,4.25),(0,-3.3,3.0),(0,-2.4,3.8)]: P0.append(q); P1.append(q)
P0=np.array(P0);P1=np.array(P1); D0=np.linalg.norm(P0[:,None]-P0[None],axis=2); Wr=np.linalg.solve(D0+1e-6*np.eye(len(P0)),P1-P0)
dep=np.linalg.norm(O[:,None]-P0[None],axis=2)@Wr
V=O+dep*smooth(-O[:,1],2.5,2.95)[:,None]; print("déplacement max",np.abs(dep[O[:,1]<-2.95]).max())
# museau et menton plus larges, comme sur la photo de face
mz=smooth(-O[:,1],3.70,3.95)*smooth(V[:,2],3.02,3.16)*(1-smooth(V[:,2],3.50,3.72)); V[:,0]*=1+(.20-.10*smooth(V[:,2],3.26,3.42))*mz
DZ=-V[:,2].min(); V[:,2]+=DZ
# ---------- corps : proportions d'un vrai chat (corps.py) ----------
sys.path.insert(0,R_); import corps; V=corps.deforme(V,F)(V)
# ---------- maillage ----------
me=bpy.data.meshes.new("Wisti"); me.from_pydata(V.tolist(),[],F.tolist())
ob=bpy.data.objects.new("Wisti",me); sc.collection.objects.link(ob); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
uvl=me.uv_layers.new(name="UVMap"); li=np.zeros(len(me.loops),int); me.loops.foreach_get("vertex_index",li)
u=UV[li].copy(); u[:,1]=1-u[:,1]; uvl.data.foreach_set("uv",u.ravel())
# masque peau nue d'après la texture d'origine (coussinets, truffe)
import json,struct
b=open(R_+"src/fripouille.glb","rb").read(); n=struct.unpack("<I",b[12:16])[0]; J=json.loads(b[20:20+n]); BIN=b[20+n+8:]
bv=J["bufferViews"][J["images"][1]["bufferView"]]; open(R_+"src/base.img","wb").write(BIN[bv.get("byteOffset",0):bv.get("byteOffset",0)+bv["byteLength"]])
im=bpy.data.images.load(R_+"src/base.img"); im.colorspace_settings.name="Non-Color"; w_,h_=im.size; px=np.array(im.pixels[:]).reshape(h_,w_,4)[:,:,:3]
uu=UV%1; col=px[np.clip(((1-uu[:,1])*h_).astype(int),0,h_-1),np.clip((uu[:,0]*w_).astype(int),0,w_-1)]
pink=((col[:,0]-col[:,1]>.13)&(col[:,2]>col[:,1]-.02)&(col[:,0]>.5)).astype(float)
at=me.attributes.new("pink","FLOAT","POINT"); at.data.foreach_set("value",pink)
for i,x in enumerate(nm):
    if W[:,i].max()<=0: continue
    g=ob.vertex_groups.new(name=x)
    for v in np.nonzero(W[:,i]>1e-4)[0]: g.add([int(v)],float(W[v,i]),"REPLACE")
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=1e-4)
bpy.ops.mesh.tris_convert_to_quads(face_threshold=math.radians(50),shape_threshold=math.radians(50))
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
print("quads",sum(len(p.vertices)==4 for p in me.polygons),"tris",sum(len(p.vertices)==3 for p in me.polygons))
m=ob.modifiers.new("s","SUBSURF"); m.levels=1; bpy.ops.object.modifier_apply(modifier="s"); me=ob.data
# densité locale autour des yeux
EYE=dict(c=np.array([.240,-3.703,3.794+.152]),r=.160)   # œil gauche (x>0)
OUV=dict(hw=math.radians(57),hu=math.radians(35),hl=math.radians(35),ex=2.4,ey=1.9)   # ouverture des paupières, mesurée sur 5 photos : presque ronde
YAW=math.radians(25); PIT=math.radians(7)
def refine():
    bm=bmesh.new(); bm.from_mesh(me); 
    fs=[f for f in bm.faces if (np.linalg.norm(np.array(f.calc_center_median())*[1 if f.calc_center_median().x>0 else -1,1,1]-EYE["c"])<.29)]
    es=list({e for f in fs for e in f.edges}); bmesh.ops.subdivide_edges(bm,edges=es,cuts=1,use_grid_fill=True,smooth=.0); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.to_mesh(me); bm.free()
refine(); refine()
def refine_nez():
    bm=bmesh.new(); bm.from_mesh(me)
    fs=[f for f in bm.faces if (Vector((f.calc_center_median().x,(f.calc_center_median().y+4.22)*.7,f.calc_center_median().z-3.68))).length<.19]
    bmesh.ops.subdivide_edges(bm,edges=list({e for f in fs for e in f.edges}),cuts=1,use_grid_fill=True); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.to_mesh(me); bm.free()
refine_nez(); refine_nez()
P=np.zeros((len(me.vertices),3)); me.vertices.foreach_get("co",P.ravel()) if False else None
P=np.array([v.co for v in me.vertices])
# ---------- 2. orbites ----------
f=np.array([math.sin(YAW)*math.cos(PIT),-math.cos(YAW)*math.cos(PIT),math.sin(PIT)])
lat=np.cross(np.array([0,0,1.]),f)*-1; lat/=np.linalg.norm(lat); lat=lat if lat[0]>0 else -lat   # vers la tempe
up=np.cross(lat,f); up=up if up[2]>0 else -up
TILT=math.radians(16)   # coin externe relevé
def almond(a,b_):      # rayon normalisé de l'ouverture (angles en radians)
    x=a*math.cos(TILT)+b_*math.sin(TILT); y=-a*math.sin(TILT)+b_*math.cos(TILT)
    x=x+.02; hw=OUV['hw']
    t=np.clip(np.abs(x)/hw,0,3); h=np.where(y>0,OUV['hu'],OUV['hl'])
    return (t**OUV['ex']+np.abs(y/h)**OUV['ey'])**.5
def eyecoords(Q):
    s=np.sign(Q[:,0]); q=Q*np.c_[s,np.ones(len(Q)),np.ones(len(Q))]-EYE["c"]; r=np.linalg.norm(q,axis=1); 
    return s,q,r,np.arctan2(q@lat,q@f),np.arcsin(np.clip((q@up)/r,-1,1))
ed_=np.array([e.vertices for e in me.edges])
def lisse(P,fo,n):   # tend la peau comme une membrane : pas de pli possible, les bords où fo=0 ne bougent pas
    g_=(fo[ed_[:,0]]>0)|(fo[ed_[:,1]]>0); E_=ed_[g_]; ut=np.unique(E_); ix=np.zeros(len(P),int); ix[ut]=np.arange(len(ut)); E_=ix[E_]; Q=P[ut].copy(); F_=(fo[ut])[:,None]; dg=np.maximum(np.bincount(E_.ravel(),minlength=len(ut)),1)[:,None]
    for _ in range(n): Q+=(np.stack([np.bincount(E_[:,0],Q[E_[:,1],k],len(ut))+np.bincount(E_[:,1],Q[E_[:,0],k],len(ut)) for k in range(3)],1)/dg-Q)*F_
    P=P.copy(); P[ut]=Q; return P
# efface l'orbite d'origine (repliée sur elle-même sous l'œil) : une peau lisse à la place
s,q,r,a,b_=eyecoords(P); axx=np.abs(P[:,0]); dm=(P[:,1]<-3.2)&(P[:,2]>3.40)
P=lisse(P,dm*(1-smooth(r,.31,.39))*smooth(axx,.045,.10)*.95,1800)
# front lisse
r=eyecoords(P)[2]; axx=np.abs(P[:,0]); P=lisse(P,(P[:,1]<-3.25)*smooth(P[:,2],3.90,4.02)*(1-smooth(P[:,2],4.36,4.46))*(1-smooth(axx,.48,.62))*.8,60)
# contour de l'œil : on découpe la peau et on la recoud en anneaux réguliers, du bord de la paupière à la joue et au front
def rayon(phi):     # bord de l'ouverture dans la direction phi (angles autour du regard)
    lo,hi=0.,1.5
    for _ in range(40):
        m=(lo+hi)/2; lo,hi=(m,hi) if almond(np.array(m*math.cos(phi)),np.array(m*math.sin(phi)))<1 else (lo,m)
    return lo
def sphere(a,b_,rr): return (math.cos(b_)*(math.cos(a)*f+math.sin(a)*lat)+math.sin(b_)*up)*rr+EYE["c"]
me.vertices.foreach_set("co",P.ravel()); me.update()
for sg in(1,-1):
    M_=np.array([sg,1,1]); bm=bmesh.new(); bm.from_mesh(me); dl=bm.verts.layers.deform.active; bm.normal_update()
    def pl(co): q=np.array(co)*M_-EYE["c"]; return q@lat,q@up,q@f,np.linalg.norm(q)
    def dedans(fc):
        u,v,w,d=pl(fc.calc_center_median()); return d<.45 and w>-.05 and (u/(.27 if u>0 else .185))**2+(v/(.23 if v>0 else .215))**2<1
    bmesh.ops.delete(bm,geom=[fc for fc in bm.faces if dedans(fc)],context="FACES")
    for _ in range(12):     # bord propre : ni dent, ni trou voisin accroché par un seul point
        dents={fc for fc in bm.faces if sum(len(e.link_faces)==1 for e in fc.edges)>=2 and pl(fc.calc_center_median())[3]<.45}
        for v in bm.verts:
            if pl(v.co)[3]<.45 and sum(len(e.link_faces)==1 for e in v.link_edges)>2: dents|=set(v.link_faces)
        if not dents: break
        bmesh.ops.delete(bm,geom=list(dents),context="FACES")
    be=[e for e in bm.edges if len(e.link_faces)==1 and pl(e.verts[0].co)[3]<.45]; nx_={}
    for e in be:
        for v,o in((e.verts[0],e.verts[1]),(e.verts[1],e.verts[0])): nx_.setdefault(v,[]).append(o)
    bcl=[]; vus=set()      # toutes les boucles ouvertes ; la plus longue est le tour de l'œil, les autres sont bouchées
    for v0 in list(nx_):
        if v0 in vus: continue
        bo=[v0]; vus.add(v0); prv=None
        while True:
            o=[x for x in nx_[bo[-1]] if x is not prv and x not in vus]
            if not o: break
            prv=bo[-1]; bo.append(o[0]); vus.add(o[0])
        bcl.append(bo)
    bcl.sort(key=len); bo=bcl.pop(); print("boucles annexes",[len(x) for x in bcl])
    assert bo[0] in nx_[bo[-1]],"contour non fermé"
    for bx in bcl:     # petit trou voisin, accroché au contour par un seul point
        c_=[v for v in bo if v in nx_[bx[0]] and v in nx_[bx[-1]]]; fc=bm.faces.new((c_[:1] if c_ else [])+bx); fc.smooth=True
    print("contour œil",sg,"points",len(bo),"arêtes",len(be))
    an_=np.unwrap([math.atan2(pl(v.co)[1],pl(v.co)[0]) for v in bo]); 
    if an_[-1]<an_[0]: bo.reverse(); an_=an_[::-1]
    # répartit les directions régulièrement là où le bord fait des allers-retours
    an_=np.maximum.accumulate(an_); n_=len(bo); reg=an_[0]+np.arange(n_)/n_*2*math.pi; an_=.6*an_+.4*reg
    B_=np.array([np.array(v.co)*M_ for v in bo]); Nb=np.array([np.array(v.normal)*M_ for v in bo]); ph=an_; K_=13; T_=np.linspace(0,1,K_)**1.25
    R_1=np.array([rayon(x) for x in ph]); dirs=[(math.cos(x),math.sin(x)) for x in ph]; r1=EYE["r"]*1.072
    rim=np.array([sphere(q_*d[0],q_*d[1],r1) for q_,d in zip(R_1,dirs)]); rim2=np.array([sphere((q_+.02)*d[0],(q_+.02)*d[1],r1) for q_,d in zip(R_1,dirs)]); tr_=rim2-rim; tr_/=np.linalg.norm(tr_,axis=1)[:,None]
    D_=B_-rim; L_=np.linalg.norm(D_,axis=1)[:,None]; co_=(tr_*D_/L_).sum(1)[:,None]; w_c=np.clip((1-co_)/.35,0,1)*.92; tr_=tr_*(1-w_c)+D_/L_*w_c; tr_/=np.linalg.norm(tr_,axis=1)[:,None]   # pas de fossé : la peau part droit vers le nez
    tb=D_-Nb*(D_*Nb).sum(1)[:,None]; tb/=np.maximum(np.linalg.norm(tb,axis=1),1e-6)[:,None]
    rings=[np.array([sphere(q_*.80*d[0],q_*.80*d[1],EYE["r"]*.84) for q_,d in zip(R_1,dirs)]),np.array([sphere(q_*.93*d[0],q_*.93*d[1],EYE["r"]*.99) for q_,d in zip(R_1,dirs)])]
    for t in T_[:-1]:
        h0,h1,h2,h3=2*t**3-3*t**2+1,t**3-2*t**2+t,-2*t**3+3*t**2,t**3-t**2; rings.append(h0*rim+h1*tr_*L_*1.0+h2*B_+h3*tb*L_*1.0)
    for it in range(6):    # régularise le long des anneaux
        for k in range(3,len(rings)): rings[k]=.5*rings[k]+.25*(np.roll(rings[k],1,0)+np.roll(rings[k],-1,0))
    vr=[]
    for R_k in rings:
        row=[]
        for p_,v0 in zip(R_k,bo):
            v=bm.verts.new(Vector(p_*M_)); 
            for g_,w_ in v0[dl].items(): v[dl][g_]=w_
            row.append(v)
        vr.append(row)
    vr.append(bo)
    for k in range(len(vr)-1):
        for i in range(n_):
            j=(i+1)%n_; q=[vr[k][i],vr[k][j],vr[k+1][j],vr[k+1][i]]; fc=bm.faces.new(q); fc.smooth=True
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free(); me.update()
P=np.array([v.co for v in me.vertices]); ed_=np.array([e.vertices for e in me.edges])
s,q,r,a,b_=eyecoords(P); rho=almond(a,b_); P=lisse(P,((r<.36)&(rho>1.25)&((q@f)>-.05)&(P[:,1]<-3))*smooth(np.abs(P[:,0]),.04,.08)*(1-smooth(r,.30,.36))*.5,14)
me.vertices.foreach_set("co",P.ravel()); me.update()
fl=[(e.verts[0].index,e.verts[1].index) for bm_ in [bmesh.new()] if bm_.from_mesh(me) is None for e in bm_.edges if len(e.link_faces)==2 and e.link_faces[0].normal.dot(e.link_faces[1].normal)<-.2]; print("plis visage",len(fl),[P[i].round(2).tolist() for i,_ in fl if P[i][1]<-3][:12])
# ---------- 2b. truffe, babines ----------
me.vertices.foreach_set("co",P.ravel()); me.update(); N_=np.array([v.normal for v in me.vertices])
ax=np.abs(P[:,0]); z=P[:,2]; front=(P[:,1]<-3.98)
hwz=np.interp(z,[3.600,3.625,3.655,3.680,3.703,3.718,3.730],[0,.024,.074,.099,.086,.053,0.])
inn=np.where(front,smooth(hwz-ax,-.012-.040*smooth(z,3.68,3.73),.014+.050*smooth(z,3.68,3.73))*(hwz>0),0); nose=inn.copy()
def gz(x0,z0,sx,sz,rot=0):
    c_,s_=math.cos(rot),math.sin(rot); dx=ax-x0; dz=z-z0; return np.exp(-(((dx*c_+dz*s_)/sx)**2+((-dx*s_+dz*c_)/sz)**2))*front
disp=.004*inn
disp-=.050*gz(.051,3.660,.020,.013,.5)+.026*gz(.075,3.673,.016,.010,.7)     # narines en virgule
disp+=.006*gz(.05,3.700,.045,.02)
disp-=.016*np.exp(-(ax/.010)**2)*smooth(z,3.44,3.48)*(1-smooth(z,3.60,3.66))*front   # sillon
disp+=.010*np.exp(-(((ax-.17)/.10)**2+((z-3.56)/.075)**2+((P[:,1]+4.08)/.16)**2))   # coussins à moustaches
P+=N_*disp[:,None]
# dessus de la truffe adouci : pas de bourrelet entre le poil et la peau nue
me.vertices.foreach_set("co",P.ravel()); bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); sm=[bm.verts[i] for i in np.nonzero(front&(ax<.17)&(z>3.685)&(z<3.86))[0]]
for _ in range(7): bmesh.ops.smooth_vert(bm,verts=sm,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
bm.to_mesh(me); bm.free(); P=np.array([v.co for v in me.vertices])
# menton un peu plus long et plus rond
P[:,2]-=.040*np.exp(-((P[:,0]/.22)**2+((P[:,2]-3.20)/.10)**2))*smooth(-P[:,1],3.62,3.85)*(P[:,2]<3.40)
# arête du nez plus fine : on creuse entre l'arête et le coin interne des yeux
av=smooth(-P[:,1],3.70,3.85); P[:,1]+=.018*np.exp(-(((np.abs(P[:,0])-.130)/.060)**2+((P[:,2]-3.86)/.13)**2))*av
# menton : ramené dans le plan des babines, bouche plus discrète
P[:,1]-=.034*np.exp(-((P[:,0]/.22)**2+((P[:,2]-3.22)/.12)**2))*smooth(-P[:,1],3.70,3.90)*(P[:,2]<3.475)
# doigts : trois sillons sur l'avant de chaque patte
z=P[:,2]; ax=np.abs(P[:,0])
for av_,(y1,y2) in(("avant",(-3.2,-1.5)),("arriere",(.9,2.6))):
    pb=(z<.42)&(P[:,1]>y1)&(P[:,1]<y2); xc=np.median(ax[pb]); lo,hi=np.percentile(ax[pb],[1,99]); hw_=(hi-lo)/2; xc=(hi+lo)/2; yf=P[pb][:,1].min(); print("patte",av_,"centre",xc,"demi-largeur",hw_,"avant",yf,"n",int(pb.sum()))
    u_=(ax-xc)/hw_; g_=sum(np.exp(-((u_-k)/.085)**2) for k in(-.50,0.,.50)); mk=pb*(1-smooth(P[:,1],yf+.16,yf+.42))*(1-smooth(z,.30,.42)); P-=N_*(g_*mk*.034)[:,None]; P+=N_*(sum(np.exp(-((u_-k)/.16)**2) for k in(-.74,-.25,.25,.74))*mk*.012)[:,None]
np.savez(R_+"src/misc.npz",dz=DZ)
at=me.attributes.new("truffe","FLOAT","POINT"); at.data.foreach_set("value",nose.astype(np.float32))
# ---------- 2c. profil, mesuré sur ses deux photos de côté : arcade et front plus en avant, babines droites, oreilles plus grandes ----------
ax,y_,z=np.abs(P[:,0]),P[:,1],P[:,2]; loin=smooth(eyecoords(P)[2],.185,.34); devant=smooth(-y_,3.05,3.45)
P[:,1]-=(.085*np.exp(-((z-4.20)/.17)**2)*(1-smooth(ax,.30,.60))+.040*np.exp(-((z-4.40)/.12)**2)*(1-smooth(ax,.25,.50)))*devant*loin      # front
P[:,1]-=.022*np.exp(-(((ax-.24)/.17)**2+((z-4.13)/.075)**2))*devant*loin      # arcades
P[:,1]-=.045*np.exp(-((ax/.24)**2+((z-3.47)/.13)**2))*smooth(-y_,3.72,3.98)      # babines et menton
P[:,2]-=.022*np.exp(-((ax/.30)**2+((y_+3.25)/.30)**2))*smooth(z,4.25,4.45)      # dessus du crâne plus plat
bo=np.stack([ax,y_,z],1)-np.array([.44,-3.24,4.50]); axe=np.array([.36,-.24,.90]); axe/=np.linalg.norm(axe); h_=bo@axe; k_=smooth(h_,-.02,.40)*smooth(ax,.20,.34)*(y_<-2.85)*(z>4.35)
ce=np.array([.44,-3.24,4.50])+np.clip(h_,0,1)[:,None]*axe; la=np.stack([ax,y_,z],1)-ce; dp=(la*.11+axe*(.085*np.clip(h_,0,.6)/.5)[:,None]+np.array([-.035,-.030,0]))*k_[:,None]; P+=dp*np.stack([np.sign(P[:,0]),np.ones(len(P)),np.ones(len(P))],1)
# ---------- 3. entaille, oreille gauche, bord externe près de la pointe ----------
eL=(P[:,0]>.35)&(P[:,2]>4.35); tip=P[eL][P[eL][:,2].argmax()]; print("pointe oreille",tip)
band=eL&(P[:,2]<tip[2]-.02)&(P[:,2]>tip[2]-.30); 
zc=tip[2]-.13; edge=P[band&(abs(P[:,2]-zc)<.03)]; ec=edge[edge[:,0].argmax()]; print("bord",ec)
dd=np.linalg.norm((P-ec)/np.array([.05,.08,.030]),axis=1); kk=np.where(eL,np.clip(1-dd,0,1),0); P[:,0]-=.034*kk
# ---------- 4. le corps entier rejoint la forme mesurée sur de vrais chats (src/anatomie.npz, voir LISEZMOI) ; le visage ne bouge pas ----------
AN_=np.load(R_+"src/anatomie.npz")["repos"]
if len(AN_)==len(P): print("anatomie : déplacement max",np.abs(AN_-P).max().round(3)); P=AN_.astype(float)
else: print("ATTENTION : anatomie.npz ne correspond plus au maillage",len(AN_),len(P))
# ---------- 5. d'après sa vidéo : le ventre qui pend devant les cuisses, les oreilles bien pointues ----------
import sys; sys.path.insert(0,R_); import silhouette
P=P+silhouette.retouche(P)
me.vertices.foreach_set("co",P.ravel()); me.update()
np.savez(R_+"src/eye.npz",c=EYE["c"],r=EYE["r"],f=f,lat=lat,up=up,TILT=TILT,ouv=np.array([OUV[k] for k in('hw','hu','hl','ex','ey')]))
bpy.ops.object.shade_smooth()
print("sommets",len(me.vertices),"faces",len(me.polygons))
bpy.ops.wm.save_as_mainfile(filepath=R_+"out/1_mesh.blend")
