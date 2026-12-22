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
head=smooth(-V[:,1],2.55,3.05)
def bump(c,s): return np.exp(-(((V-np.array(c))/np.array(s))**2).sum(1))
def bump2(c,s): return bump(c,s)+bump((-c[0],c[1],c[2]),s)
O=V.copy()
V[:,0]*=1-.05*head*(1-smooth(O[:,2],4.2,4.4))                # tête un peu plus étroite
cranium=smooth(O[:,2],3.95,4.3)*head
V[:,2]+=.05*cranium                                            # front plus haut
V[:,2]-=.045*bump((0,-4.12,3.52),(.24,.30,.20))                # nez plus bas : museau allongé
V[:,1]-=.045*bump((0,-4.15,3.48),(.30,.35,.30))                # museau plus avancé
V[:,1]-=.045*bump((0,-3.98,3.78),(.13,.25,.16))                # arête du nez plus droite
V[:,1]-=.12*bump((0,-3.92,3.17),(.26,.28,.13)); V[:,2]+=.01*bump((0,-3.85,3.12),(.35,.4,.16))                 # menton moins lourd
V[:,0]*=1-.07*bump((0,-3.95,3.40),(.55,.30,.22))
ear=smooth(O[:,2],4.22,4.62)*smooth(np.abs(O[:,0]),.25,.42)*head
V[:,2]+=.085*ear                                               # oreilles plus hautes
V[:,0]*=1+.02*ear
# corps : mâle adulte élancé, encolure pleine
neck=np.exp(-((O[:,1]+2.5)/.55)**2)*smooth(O[:,2],2.2,2.9)
V[:,0]*=1+.13*neck
poitr=smooth(-O[:,1],.2,1.1)*(1-smooth(-O[:,1],2.0,2.7))*(1-smooth(O[:,2],2.3,3.0))*smooth(O[:,2],1.3,1.9)
V[:,0]*=1-.13*poitr
# queue : s'affine vers la pointe
tl=np.array([(1.45,3.40),(1.95,3.30),(2.5,3.02),(3.05,2.68),(3.55,2.22),(4.02,1.80),(4.45,1.52),(4.97,1.22)]); tq=np.zeros(len(V)); cq=np.zeros((len(V),2)); bq=np.full(len(V),1e9); sh=O[:,1:]+[0,-O[:,2].min()]
for i in range(7):
    a_,b_=tl[i],tl[i+1]; u_=np.clip(((sh-a_)@(b_-a_))/((b_-a_)@(b_-a_)),0,1); c_=a_+u_[:,None]*(b_-a_); d_=np.linalg.norm(sh-c_,axis=1); m_=d_<bq; bq[m_]=d_[m_]; tq[m_]=((i+u_)/7)[m_]; cq[m_]=c_[m_]
qz=(sh[:,0]>1.95)&(np.abs(O[:,0])<.42)&(bq<.42)&(sh[:,1]>.75); ec=1-(.04+.42*smooth(tq,.25,1.))*qz*smooth(sh[:,0],1.95,2.6)
V[:,0]*=ec; cc_=cq+[0,O[:,2].min()]; V[:,1:]=np.where(qz[:,None],cc_+(V[:,1:]-cc_)*ec[:,None],V[:,1:])
DZ=-V[:,2].min(); V[:,2]+=DZ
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
EYE=dict(c=np.array([.264,-3.728,3.955]),r=.158)   # œil gauche (x>0)
YAW=math.radians(17); PIT=math.radians(6)
def refine():
    bm=bmesh.new(); bm.from_mesh(me); 
    fs=[f for f in bm.faces if (np.linalg.norm(np.array(f.calc_center_median())*[1 if f.calc_center_median().x>0 else -1,1,1]-EYE["c"])<.29)]
    es=list({e for f in fs for e in f.edges}); bmesh.ops.subdivide_edges(bm,edges=es,cuts=1,use_grid_fill=True,smooth=.0); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.to_mesh(me); bm.free()
refine(); refine()
def refine_nez():
    bm=bmesh.new(); bm.from_mesh(me)
    fs=[f for f in bm.faces if (Vector((f.calc_center_median().x,(f.calc_center_median().y+4.22)*.7,f.calc_center_median().z-3.61))).length<.19]
    bmesh.ops.subdivide_edges(bm,edges=list({e for f in fs for e in f.edges}),cuts=1,use_grid_fill=True); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bm.to_mesh(me); bm.free()
refine_nez(); refine_nez()
P=np.zeros((len(me.vertices),3)); me.vertices.foreach_get("co",P.ravel()) if False else None
P=np.array([v.co for v in me.vertices])
# ---------- 2. orbites ----------
f=np.array([math.sin(YAW)*math.cos(PIT),-math.cos(YAW)*math.cos(PIT),math.sin(PIT)])
lat=np.cross(np.array([0,0,1.]),f)*-1; lat/=np.linalg.norm(lat); lat=lat if lat[0]>0 else -lat   # vers la tempe
up=np.cross(lat,f); up=up if up[2]>0 else -up
TILT=math.radians(17)   # coin externe relevé
def almond(a,b_):      # rayon normalisé de l'ouverture (angles en radians)
    x=a*math.cos(TILT)+b_*math.sin(TILT); y=-a*math.sin(TILT)+b_*math.cos(TILT)
    x=x+.04; hw=math.radians(50)
    t=np.clip(np.abs(x)/hw,0,3); h=np.where(y>0,math.radians(35),math.radians(36))
    return (t**2.0+np.abs(y/h)**1.75)**.5
def eyecoords(Q):
    s=np.sign(Q[:,0]); q=Q*np.c_[s,np.ones(len(Q)),np.ones(len(Q))]-EYE["c"]; r=np.linalg.norm(q,axis=1); 
    return s,q,r,np.arctan2(q@lat,q@f),np.arcsin(np.clip((q@up)/r,-1,1))
s,q,r,a,b_=eyecoords(P); rho=almond(a,b_); near=(r<.42)&((q@f)>-.02)&(P[:,1]<-3)
tgt=np.where(rho<.92,EYE["r"]*.80,EYE["r"]*1.075)
k=np.where(rho<1.10,1.,1-smooth(rho,1.10,1.6))*np.where(rho<.95,1,smooth(np.abs(P[:,0]),.07,.13)); nr=r+(tgt-r)*k
nr=np.where((rho>1.0)&(np.abs(P[:,0])>.11)&(rho<2.0),np.maximum(nr,EYE['r']*(1.075-.03*smooth(rho,1.5,2.0))),nr); sel=near&(rho<2.0); q2=q*(nr/r)[:,None]; P[sel]=((q2+EYE["c"])*np.c_[s,np.ones(len(s)),np.ones(len(s))])[sel]
me.vertices.foreach_set("co",P.ravel()); bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
sm=[bm.verts[i] for i in np.nonzero(near&(rho>1.18)&(rho<2.6)&(np.abs(P[:,0])<.60))[0]]
for _ in range(5): bmesh.ops.smooth_vert(bm,verts=sm,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
sm=[bm.verts[i] for i in np.nonzero(near&(rho>1.06)&(rho<3.2)&(np.abs(P[:,0])<.21))[0]]
for _ in range(14): bmesh.ops.smooth_vert(bm,verts=sm,factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
bm.to_mesh(me); bm.free(); P=np.array([v.co for v in me.vertices])
# ---------- 2b. truffe, babines ----------
me.vertices.foreach_set("co",P.ravel()); me.update(); N_=np.array([v.normal for v in me.vertices])
ax=np.abs(P[:,0]); z=P[:,2]; front=(P[:,1]<-3.98)
hwz=np.interp(z,[3.52,3.545,3.60,3.65,3.70,3.735],[0,.020,.074,.090,.064,0.])
inn=np.where(front,smooth(hwz-ax,-.012,.014)*(hwz>0),0); nose=inn.copy()
def gz(x0,z0,sx,sz,rot=0):
    c_,s_=math.cos(rot),math.sin(rot); dx=ax-x0; dz=z-z0; return np.exp(-(((dx*c_+dz*s_)/sx)**2+((-dx*s_+dz*c_)/sz)**2))*front
disp=.010*inn
disp-=.050*gz(.043,3.612,.021,.016,.5)+.026*gz(.071,3.628,.022,.010,.7)     # narines en virgule
disp+=.012*gz(.055,3.655,.045,.022)
disp-=.016*np.exp(-(ax/.010)**2)*smooth(z,3.44,3.48)*(1-smooth(z,3.60,3.66))*front   # sillon
disp+=.030*np.exp(-(((ax-.15)/.10)**2+((z-3.52)/.075)**2+((P[:,1]+4.10)/.16)**2))   # coussins à moustaches
P+=N_*disp[:,None]
np.savez(R_+"src/misc.npz",dz=DZ)
at=me.attributes.new("truffe","FLOAT","POINT"); at.data.foreach_set("value",nose.astype(np.float32))
# ---------- 3. entaille, oreille gauche, bord externe près de la pointe ----------
eL=(P[:,0]>.35)&(P[:,2]>4.35); tip=P[eL][P[eL][:,2].argmax()]; print("pointe oreille",tip)
band=eL&(P[:,2]<tip[2]-.02)&(P[:,2]>tip[2]-.30); 
zc=tip[2]-.13; edge=P[band&(abs(P[:,2]-zc)<.03)]; ec=edge[edge[:,0].argmax()]; print("bord",ec)
dd=np.linalg.norm((P-ec)/np.array([.06,.09,.045]),axis=1); kk=np.where(eL,np.clip(1-dd,0,1),0); P[:,0]-=.055*kk**.8
me.vertices.foreach_set("co",P.ravel()); me.update()
np.savez(R_+"src/eye.npz",c=EYE["c"],r=EYE["r"],f=f,lat=lat,up=up,TILT=TILT)
bpy.ops.object.shade_smooth()
print("sommets",len(me.vertices),"faces",len(me.polygons))
bpy.ops.wm.save_as_mainfile(filepath=R_+"out/1_mesh.blend")
