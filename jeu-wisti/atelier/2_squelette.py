import bpy,bmesh,numpy as np,math,sys
from mathutils import Vector,Matrix
import os
R_=os.path.dirname(os.path.abspath(__file__))+"/"
bpy.ops.wm.open_mainfile(filepath=R_+"out/1_mesh.blend"); sc=bpy.context.scene; ob=bpy.data.objects["Wisti"]; me=ob.data
rng=np.random.default_rng(7)
def smooth(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
e=np.load(R_+"src/eye.npz"); C=e["c"]; r=float(e["r"]); f,lat,up,T=e["f"],e["lat"],e["up"],float(e["TILT"])
P=np.array([v.co for v in me.vertices]); n=len(P); N=np.array([v.normal for v in me.vertices])
sys.path.insert(0,R_); import ossature,poids_peau
# ---------- squelette (ossature.py) : nom -> (parent, tête, queue) ----------
B=ossature.os_corps(); corps_=[k for k in B]
def monte(B):
    arm=bpy.data.armatures.new("Squelette"); ao=bpy.data.objects.new("Squelette",arm); sc.collection.objects.link(ao); bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode="EDIT")
    for k,(p,h,t) in B.items():
        b=arm.edit_bones.new(k); b.head=h; b.tail=t; b.use_deform=k!="racine"
        if p: b.parent=arm.edit_bones[p]
    return arm,ao
# poids par diffusion de chaleur, sur la peau seule, puis très lissés (poids_peau.py)
ob.vertex_groups.clear(); arm,ao=monte(B); bpy.ops.object.mode_set(mode="OBJECT"); bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); ao.select_set(True); bpy.context.view_layer.objects.active=ao; bpy.ops.object.parent_set(type="ARMATURE_AUTO")
Wc=np.zeros((n,len(corps_))); gi_={g.index:corps_.index(g.name) for g in ob.vertex_groups}
for v in me.vertices:
    for g in v.groups: Wc[v.index,gi_[g.group]]=g.weight
print("sans poids",int((Wc.sum(1)<.5).sum())); aretes=np.array([e.vertices for e in me.edges]); np.savez(R_+"out/chair.npz",V=P,F=np.array([list(p.vertices) for p in me.polygons],object),E=aretes,W=Wc,nm=np.array(corps_)); Wc=poids_peau.poids(P,aretes,Wc,corps_)
ob.modifiers.clear(); ob.parent=None; ob.vertex_groups.clear(); bpy.data.objects.remove(ao); bpy.data.armatures.remove(arm)
for s_,S in((1,"L"),(-1,"R")):
    c=C*[s_,1,1]; F_=f*[s_,1,1]
    for k in("oeil.","paupH.","paupB."): B[k+S]=("tete",tuple(c),tuple(c+F_*.25))
# ---------- paupières (calottes sur la sphère de l'oeil) ----------
hw,hu_,hl_,ex_,ey_=e["ouv"]; off=.02; upT=math.cos(T)*up-math.sin(T)*lat; latT=math.cos(T)*lat+math.sin(T)*up
def edge(l,h): t=np.clip(abs(l+off)/hw,0,1); return h*(1-t**ex_)**(1/ey_)
bm=bmesh.new(); bm.from_mesh(me); dl=bm.verts.layers.deform.verify(); tr=bm.verts.layers.float["truffe"]; lidlay=bm.verts.layers.float.new("paup")
for nme in B:
    if nme not in ob.vertex_groups: ob.vertex_groups.new(name=nme)
newv=[]
for s_,S in((1,"L"),(-1,"R")):
  for upper in(1,0):
    ls=np.radians(np.linspace(-72,72,33)); rad=r*(1.05 if upper else 1.032); grid=[]
    gi=ob.vertex_groups[("paupH." if upper else "paupB.")+S].index
    for l in ls:
        ed=edge(l,hu_ if upper else hl_); row=[]
        for j,(da,rr) in enumerate([(-.06,r*.985),(-.035,r*1.02)]+[(x,rad) for x in np.radians([0,3,8,15,25,37,50,64,78,92])]):
            psi=(ed+da) if upper else -(ed+da)
            q=(math.cos(l)*(math.cos(psi)*f+math.sin(psi)*upT)+math.sin(l)*latT)*rr+C; v=bm.verts.new(Vector(q*[s_,1,1])); v[dl][gi]=1.; v[lidlay]=1. if j>2 else 2.; row.append(v)
        grid.append(row)
    for i in range(len(grid)-1):
        for j in range(len(grid[0])-1):
            q=[grid[i][j],grid[i+1][j],grid[i+1][j+1],grid[i][j+1]]; fc=bm.faces.new(q); fc.smooth=True; fc.normal_update()
            if fc.normal.dot(q[2].co-Vector(C*[s_,1,1]))<0: fc.normal_flip()
bm.to_mesh(me); bm.free()
P=np.array([v.co for v in me.vertices]); nt=len(P)
# ---------- poids ----------
M=np.zeros((len(B),nt)); lB=list(B)
for i,k in enumerate(corps_): M[lB.index(k),:n]=Wc[:,i]
for S in"LR":
    for k in("paupH.","paupB."):
        gi=ob.vertex_groups[k+S].index
        for v in me.vertices[n:]:
            for x in v.groups:
                if x.group==gi: M[lB.index(k+S),v.index]=1.
M/=np.maximum(M.sum(0),1e-9)
ob.vertex_groups.clear()
for i,k in enumerate(B):
    vg=ob.vertex_groups.new(name=k)
    for v in np.nonzero(M[i]>.003)[0]: vg.add([int(v)],float(M[i,v]),"REPLACE")
# ---------- armature ----------
arm,ao=monte(B)
for k in B:
    b=arm.edit_bones[k]
    if k.startswith(("paup","oeil")):
        s_=1 if k.endswith("L") else -1; b.align_roll(Vector(upT*[s_,1,1]))   # axe X local = axe latéral de la paupière
    elif k.startswith("oreille"): b.align_roll(Vector((0,-1,0)))
    elif k.startswith(("omo","epaule","avantbras","main","doigts","cuisse","jambe","meta","pied")): b.align_roll(Vector((0,-1,0)) if not k.startswith(("doigts","pied")) else Vector((0,0,1)))
    else: b.align_roll(Vector((0,0,1)))
bpy.ops.object.mode_set(mode="OBJECT")
ob.parent=ao; mod=ob.modifiers.new("Squelette","ARMATURE"); mod.object=ao
# ---------- UV uniformes ----------
bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active=ob
# la tête a droit à des mailles de texture plus fines que le corps
cen=np.array([p.center for p in me.polygons]); tete_f=(cen[:,1]<-3.02)&(cen[:,2]>3.05)
def deplie(sel,k,angle=75):
    bpy.ops.object.mode_set(mode="OBJECT"); me.vertices.foreach_set("select",np.zeros(len(me.vertices),bool)); me.edges.foreach_set("select",np.zeros(len(me.edges),bool)); me.polygons.foreach_set("select",sel); me.update(); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle),margin_method="FRACTION",island_margin=.001,area_weight=0.,correct_aspect=True,scale_to_bounds=False); bpy.ops.object.mode_set(mode="OBJECT")
    q=np.zeros(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",q); q=q.reshape(-1,2); ls=np.zeros(len(me.loops),bool); a=0.;u=0.
    for i in np.nonzero(sel)[0]:
        p=me.polygons[int(i)]; ix=list(p.loop_indices); ls[ix]=True; a+=p.area; xx,yy_=q[ix].T; u+=abs(np.dot(xx,np.roll(yy_,1))-np.dot(yy_,np.roll(xx,1)))/2
    q[ls]*=k*math.sqrt(a/u)*.08; me.uv_layers[0].data.foreach_set("uv",q.ravel())
bpy.context.scene.tool_settings.use_uv_select_sync=False; bpy.context.scene.tool_settings.mesh_select_mode=(False,False,True)
poit_f=~tete_f&(cen[:,1]<-1.)&(np.abs(cen[:,0])<.75)&(cen[:,2]>1.2)&(cen[:,2]<3.5)   # le poitrail s'étire quand il s'assoit
bouche_f=tete_f&(cen[:,1]<-3.55)&(cen[:,2]<3.60)&(np.abs(cen[:,0])<.42)   # menton et lèvres à part : sinon la texture s'y superpose
deplie(tete_f&~bouche_f,2.3); deplie(bouche_f,2.3,40); deplie(poit_f,1.5,42); deplie(~tete_f&~poit_f,1.,60)
def superposes(sel,R=1024):     # faces dont le dépliage recouvre une autre face de la même zone
    q=np.zeros(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",q); q=q.reshape(-1,2); L=[(int(i),q[list(me.polygons[int(i)].loop_indices)]) for i in np.nonzero(sel)[0]]; a=np.concatenate([x for _,x in L]); o,e=a.min(0),np.ptp(a,axis=0).max(); g=np.full((R+1,R+1),-1); out=np.zeros(len(sel),bool)
    for i,x in L:
        x=(x-o)/e*R; x0,y0=np.ceil(x.min(0)).astype(int); x1,y1=np.floor(x.max(0)).astype(int); X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1))
        if not X.size: continue
        d=np.stack([(x[(k+1)%len(x),0]-x[k,0])*(Y-x[k,1])-(x[(k+1)%len(x),1]-x[k,1])*(X-x[k,0]) for k in range(len(x))]); m=(d>1e-6).all(0)|(d<-1e-6).all(0); v=g[Y[m],X[m]]
        if (v>=0).sum()>2: out[i]=True
        else: g[Y[m],X[m]]=i
    return out
for zone,k_,noms in((tete_f&~bouche_f,2.3,"tete"),(bouche_f,2.3,"bouche"),(poit_f,1.5,"poitrail")):
    reste=zone
    for essai in range(3):
        su=superposes(reste); print("superposées",noms,int(su.sum()))
        if not su.any(): break
        deplie(su,k_,20); reste=su
me.polygons.foreach_set("select",np.ones(len(me.polygons),bool)); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method="FRACTION",margin=.0015,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
uv=np.zeros(len(me.loops)*2); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,2)
# la découpe ne change plus quand on retouche la forme : pelage.png et les textures des photos restent à leur place (effacer src/decoupe.npz pour en refaire une)
if os.path.exists(R_+"src/decoupe.npz"):
    de_=np.load(R_+"src/decoupe.npz"); vi_=np.zeros(len(me.loops),int); me.loops.foreach_get("vertex_index",vi_)
    if len(vi_)==len(de_["vi"]) and (vi_==de_["vi"]).all(): uv=de_["uv"].astype(float); me.uv_layers[0].data.foreach_set("uv",uv.ravel()); print("découpe reprise de src/decoupe.npz")
    else: print("ATTENTION : decoupe.npz ne correspond plus au maillage")
aw=sum(p.area for p in me.polygons); 
def pa(p): q=uv[list(p.loop_indices)]; x,y=q[:,0],q[:,1]; return abs(np.dot(x,np.roll(y,1))-np.dot(y,np.roll(x,1)))/2
au=np.array([pa(p) for p in me.polygons]); al=np.array([p.area for p in me.polygons]); den=np.sqrt(al/np.maximum(au,1e-12)); print("aire",aw,"uv",au.sum(),"unités/UV pct",np.percentile(den,[2,25,50,75,98]).round(2))
# ---------- sens et longueur du poil ----------
me.update(); N=np.array([v.normal for v in me.vertices]); x,y,z=P.T; ax=np.abs(x); sgn=np.sign(x)
wh=M[list(B).index("tete")]+sum(M[list(B).index(k+S)] for S in"LR" for k in("oreille.","paupH.","paupB."))
leg=sum(M[list(B).index(k+S)] for S in"LR" for k in("epaule.","avantbras.","main.","doigts.","cuisse.","jambe.","meta.","pied."))
tw=sum(M[list(B).index(f"queue{i}")] for i in range(1,8)); eara=M[list(B).index("oreille.L")]+M[list(B).index("oreille.R")]
av_n=(N*np.stack([.30*sgn,-1*np.ones(nt),np.zeros(nt)],1)).sum(1); inn=smooth(av_n,.10,.40)*smooth(z,4.20,4.42)*smooth(ax,.42,.50)*(y>-3.60)*wh
med=1-smooth(ax-(.470+(z-4.40)*.45),.015,.095); inn0=inn.copy(); inn=inn*(1-.62*med)
ho=P[(eara>.3)&(inn0<.12)]; bo_=np.full(nt,9.); ii_=np.nonzero(inn0>.02)[0]; bo_[ii_]=np.sqrt(((P[ii_][:,None]-ho[None])**2).sum(2).min(1)); rim=smooth(bo_,.015,.070); inn*=rim   # liseré de fourrure noire sur le bord de l'oreille   # moitié interne de l'oreille garnie de poils
D=np.zeros((nt,3)); D+=np.array([0,1.,-.35])*(1-wh)[:,None]
D+=(smooth(-N[:,1],.15,.75)*(1-wh))[:,None]*np.array([0,-1.,-2.4]); low=smooth(-z,-2.3,-1.3); D+=(leg*low)[:,None]*np.array([0,.25,-2.2]); D+=(leg*(1-low))[:,None]*np.array([0,.3,-.7])
D+=tw[:,None]*np.array([0,1.,-.35])*2
nz=P-np.array([0,-4.32,3.68]); nz/=np.linalg.norm(nz,axis=1)[:,None]; D+=wh[:,None]*nz*1.6
ed=np.stack([(P-np.array([.42*0,-3.25,4.42]))[:,0]*0+.35*sgn,np.zeros(nt)-.1,np.ones(nt)],1); D=D*(1-eara)[:,None]+ed*eara[:,None]*1.6
D=np.where((inn0>.3)[:,None],np.stack([sgn*(.95-.35*smooth(z,4.5,4.85)),-.15*np.ones(nt),.62*np.ones(nt)],1),D)
D+=(1.6*np.exp(-((x/.26)**2+((z-3.16)/.13)**2))*smooth(-y,3.55,3.8))[:,None]*np.array([0,-.1,-1.]); D-=N*(D*N).sum(1)[:,None]; D/=np.maximum(np.linalg.norm(D,axis=1),1e-6)[:,None]
ea_=np.array([e.vertices for e in me.edges]); dga=np.maximum(np.bincount(ea_.ravel(),minlength=nt),1)[:,None]      # sens du poil lissé : pas de zigzag sur le corps
for _ in range(40):
    mo_=np.stack([np.bincount(ea_[:,0],D[ea_[:,1],k],nt)+np.bincount(ea_[:,1],D[ea_[:,0],k],nt) for k in range(3)],1)/dga; D=D+(mo_-D)*(.7*(1-wh))[:,None]; D-=N*(D*N).sum(1)[:,None]; D/=np.maximum(np.linalg.norm(D,axis=1),1e-6)[:,None]
par=lambda nm_: (lambda a:(me.attributes[nm_].data.foreach_get("value",a),a)[1])(np.zeros(nt,np.float32))
nose=par("truffe"); pink=par("pink"); lid=par("paup")
pad=pink*(z<.6)*smooth(-N[:,2],-.1,.35); nose=np.clip(nose,0,1)
# intérieur d'oreille : normale vers l'avant/le côté
from mathutils.bvhtree import BVHTree
ao_=BVHTree.FromPolygons([tuple(p) for p in P],[tuple(p.vertices) for p in me.polygons]); k_=np.arange(40)+.5; phi=np.arccos(1-k_/40*.97); th_=math.pi*(1+5**.5)*k_; dirs=np.stack([np.cos(th_)*np.sin(phi),np.sin(th_)*np.sin(phi),np.cos(phi)],1)
occ=np.ones(nt)
for i in range(nt):
    n_=Vector(N[i]); o_=Vector(P[i])+n_*.012; R3_=np.array(n_.to_track_quat("Z","Y").to_matrix()); h_=0.; w_=0.
    for d_ in dirs@R3_.T:
        c_=max(float(d_@N[i]),.05); hit=ao_.ray_cast(o_,Vector(d_),1.1); w_+=c_; h_+=c_*(1. if hit[0] is None else min(1.,hit[3]/1.1)**.7)
    occ[i]=h_/w_
eo_=np.array([e.vertices for e in me.edges]); dgo=np.maximum(np.bincount(eo_.ravel(),minlength=nt),1)
for _ in range(3): occ=.5*occ+.5*(np.bincount(eo_[:,0],occ[eo_[:,1]],nt)+np.bincount(eo_[:,1],occ[eo_[:,0]],nt))/dgo
lid_=np.zeros(nt,np.float32); me.attributes["paup"].data.foreach_get("value",lid_); ey_=np.min([np.linalg.norm(P-C*[s,1,1],axis=1) for s in(1,-1)],axis=0); occ=np.maximum(np.where(lid_>0,.85,occ),.85*(1-smooth(ey_,.17,.215)))
occ*=1-.70*np.exp(-((P[:,2]-3.43)/.055)**2)*(np.abs(P[:,0])<.30)*smooth(-P[:,1],3.72,3.85)
cx_,cy_,cz_=np.abs(P[:,0]),P[:,1],P[:,2]
ment_=np.exp(-((cx_/.26)**2+((cz_-3.25)/.13)**2))*smooth(-cy_,3.55,3.8); occ=np.maximum(occ,.80*ment_)      # le menton duveteux sort de l'ombre
for c0,ra in(((.105,-3.88,4.02),.085),((.120,-3.93,3.90),.075),((.125,-4.00,3.80),.070)): occ*=1-.72*np.exp(-((cx_-c0[0])**2+(cy_-c0[1])**2+(cz_-c0[2])**2)/ra**2)   # noir profond entre l'œil et le nez
print("occlusion",np.percentile(occ,[1,10,50,90]).round(2))
ln=np.full(nt,.150); ln=ln*(1-leg*low)+.085*leg*low; ln=np.where(z<.55,np.minimum(ln,.050),ln); ln=ln*(1-tw)+.160*tw
belly=smooth(-N[:,2],.2,.8)*(z>1.3)*(1-wh)*(1-tw); ln+=.05*belly
dn=np.linalg.norm(P-np.array([0,-4.20,3.58]),axis=1); lf=.026+.100*smooth(dn,.22,1.10); mento=np.exp(-((x/.24)**2+((z-3.18)/.14)**2))*smooth(-y,3.55,3.8); lf=lf+.045*mento; ln=ln*(1-wh)+lf*wh
ln=np.where(lid>0,.040,ln); ln=ln*(1-eara)+.048*eara; ln=np.where(inn0>.3,.024+.030*med,ln)
eyed=np.min([np.linalg.norm(P-C*[s,1,1],axis=1) for s in(1,-1)],axis=0); ln*=.22+.78*smooth(eyed,.165,.32); ln=np.where(lid>0,.004,np.maximum(ln,.009))
ln*=(1-np.clip(nose*1.3,0,1))*(1-np.clip(pad*1.2,0,1)); print("poil",ln.min(),ln.max(),"coussinets",int((pad>.5).sum()),"truffe",int((nose>.5).sum()))
bare=np.clip(np.maximum.reduce([nose,pad,inn*.95,(lid>1.5)*.30]),0,1); kind=np.where(nose>.05,0.,np.where(pad>.05,.35,np.where(inn>.05,.7,1.)))
np.savez(R_+'out/flux.npz',P=P*.1,D=D)
me.calc_tangents(uvmap=me.uv_layers[0].name); nl=len(me.loops); vi=np.zeros(nl,int); me.loops.foreach_get("vertex_index",vi)
tg=np.zeros(nl*3); me.loops.foreach_get("tangent",tg); tg=tg.reshape(-1,3); bs=np.zeros(nl); me.loops.foreach_get("bitangent_sign",bs); nn=np.zeros(nl*3); me.loops.foreach_get("normal",nn); nn=nn.reshape(-1,3)
bt=np.cross(nn,tg)*bs[:,None]; dv=D[vi]; ft=(dv*tg).sum(1); fb=(dv*bt).sum(1); q=np.sqrt(ft**2+fb**2)+1e-6
col=np.stack([occ[vi],inn[vi],ln[vi]/.2,bare[vi]],1).astype(np.float32); me.free_tangents()
ca=me.color_attributes.new("Poil","FLOAT_COLOR","CORNER"); ca.data.foreach_set("color",col.ravel()); me.color_attributes.active_color=ca
u2=me.uv_layers.new(name="UV2"); u2.data.foreach_set("uv",np.stack([kind[vi],np.clip(eyed[vi],0,1)],1).astype(np.float32).ravel()); me.uv_layers.active_index=0
for a in("pink","truffe","paup"): me.attributes.remove(me.attributes[a])
mt=bpy.data.materials.new("Pelage"); me.materials.clear(); me.materials.append(mt)
# ---------- yeux ----------
for s_,S in((1,"L"),(-1,"R")):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=40,ring_count=24); o=bpy.context.object; o.name="Oeil_"+S; o.data.name=o.name
    F_,U_=f*[s_,1,1],up*[s_,1,1]; X_=np.cross(U_,-F_)  # droite vue de face
    R3=Matrix((X_,U_,F_)).transposed(); cc=Vector(C*[s_,1,1])
    for v in o.data.vertices: v.co=R3@v.co
    uvd=o.data.uv_layers[0].data
    for lp in o.data.loops:
        q=np.array(o.data.vertices[lp.vertex_index].co)/r; uvd[lp.index].uv=(.5+.5*float(q@X_),.5+.5*float(q@U_))
    for v in o.data.vertices: v.co=v.co+cc
    o.data.flip_normals(); bpy.ops.object.shade_smooth(); vg=o.vertex_groups.new(name="oeil."+S); vg.add(range(len(o.data.vertices)),1.,"REPLACE"); o.parent=ao; o.modifiers.new("a","ARMATURE").object=ao; o.data.materials.append(bpy.data.materials.new("Oeil_"+S)); o.color=(.9,.85,.2,1)
# ---------- moustaches ----------
from mathutils.bvhtree import BVHTree
bv=BVHTree.FromPolygons([tuple(p) for p in P[:n]],[tuple(p.vertices) for p in me.polygons if max(p.vertices)<n])
vs=[];fs=[]
def poil(p0,d0,L,droop,w):
    p=Vector(p0); d=Vector(d0).normalized(); seg=12; ring=[]
    for i in range(seg+1):
        t=i/seg; ww=w*(1-t)**.7+w*.08; a=d.cross(Vector((0,0,1))).normalized(); b=d.cross(a).normalized(); base=len(vs)
        for k in range(3): an=2*math.pi*k/3; vs.append(p+(a*math.cos(an)+b*math.sin(an))*ww)
        if i: fs.extend([(base-3+k,base-3+(k+1)%3,base+(k+1)%3,base+k) for k in range(3)])
        d=(d+Vector((0,.045,-droop))).normalized(); p=p+d*L/seg
for s_ in(1,-1):
    for row in range(4):
        for c in range(3 if row<3 else 2):
            tgt_=Vector((s_*(.17+.055*c),-4.02+.05*c,3.60-.045*row)); o_=Vector((s_*(.6+.1*c),-4.6,tgt_.z)); h=bv.ray_cast(o_,(tgt_-o_).normalized())[0] or tgt_
            L=(.62+.34*c/2+rng.uniform(-.08,.10))*(1 if row<3 else .75); poil(h,(s_*1.,-.42+.24*c+rng.normal(0,.10),.10-.17*row+rng.normal(0,.10)),L*.98,rng.uniform(.030,.060)+.010*row,.0020)
    for c in range(3):
        o_=Vector((s_*(.21+.055*c),-4.6,4.22+.012*c)); h=bv.ray_cast(o_,Vector((0,1,0)))[0]
        if h: poil(h,(s_*(.22+.22*c),-.55,.95-.1*c),.40+.07*c+rng.uniform(-.05,.05),.055,.0016)
wm=bpy.data.meshes.new("Moustaches"); wm.from_pydata([tuple(v) for v in vs],[],fs); wo=bpy.data.objects.new("Moustaches",wm); sc.collection.objects.link(wo); wo.vertex_groups.new(name="tete").add(range(len(vs)),1.,"REPLACE"); wo.parent=ao; wo.modifiers.new("a","ARMATURE").object=ao; wm.materials.append(bpy.data.materials.new("Moustaches")); wo.color=(1,1,1,1)
for p in wm.polygons: p.use_smooth=True
U=.1
for o in sc.objects:
    if o.type=="MESH": o.data.transform(Matrix.Scale(U,4))
    if o.type=="ARMATURE": o.data.transform(Matrix.Scale(U,4))
ob.color=(.62,.58,.55,1); print("total",len(me.vertices),len(me.polygons)); bpy.ops.wm.save_as_mainfile(filepath=R_+"out/2_rig.blend")
