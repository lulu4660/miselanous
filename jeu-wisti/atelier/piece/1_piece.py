# Le salon de Wisti, en mètres. Blender : x à droite, y vers le fond, z en haut ; dans Godot (x, z, -y).
# Arguments après « -- » : apercu fichier.png lacet tangage recul   ou rien (enregistre seulement out/piece.blend)
import bpy,bmesh,math,os,sys,numpy as np; from mathutils import Vector,Matrix,Euler
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/"; PH=O+"ph/"; X0,X1,Y0,Y1,H=-2.4,2.4,-2.6,2.0,2.6; FEN=(-1.60,-.16,.03,2.15); FG=(-1.75,-.25,.75,2.15)   # porte-fenêtre du fond (x,x,z,z), fenêtre de gauche (y,y,z,z)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; col=sc.collection
def mat(nom,coul=(.8,.8,.8),rug=.6,tex=None,ech=1.,teinte=None,nor=None,transl=0.):
    m=bpy.data.materials.new(nom); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; b=n["Principled BSDF"]; b.inputs["Base Color"].default_value=(*coul,1); b.inputs["Roughness"].default_value=rug
    if tex:
        c=n.new("ShaderNodeTexCoord"); g=n.new("ShaderNodeMapping"); g.inputs["Scale"].default_value=(ech,)*3; t=n.new("ShaderNodeTexImage"); t.image=bpy.data.images.load(PH+tex+"/Diffuse.jpg",check_existing=True); l.new(c.outputs["UV"],g.inputs[0]); l.new(g.outputs[0],t.inputs[0]); s=t.outputs[0]
        if teinte: x=n.new("ShaderNodeMix"); x.data_type="RGBA"; x.blend_type="MULTIPLY"; x.inputs[0].default_value=1; l.new(s,x.inputs[6]); x.inputs[7].default_value=(*teinte,1); s=x.outputs[2]
        l.new(s,b.inputs["Base Color"])
    if transl:
        o=n["Material Output"]; tr=n.new("ShaderNodeBsdfTranslucent"); tr.inputs[0].default_value=(*coul,1); mx=n.new("ShaderNodeMixShader"); mx.inputs[0].default_value=transl; l.new(b.outputs[0],mx.inputs[1]); l.new(tr.outputs[0],mx.inputs[2]); l.new(mx.outputs[0],o.inputs[0])
    return m
def objet(nom,V,F,m,uv=None):
    me=bpy.data.meshes.new(nom); me.from_pydata([tuple(v) for v in V],[],F); me.materials.append(m); o=bpy.data.objects.new(nom,me); col.objects.link(o)
    if uv is not None:
        u=me.uv_layers.new(name="UVMap")
        for l in me.loops: u.data[l.index].uv=uv[l.vertex_index]
    return o
def boite(nom,a,b,m):
    (x0,y0,z0),(x1,y1,z1)=a,b; V=[(x,y,z) for x in(x0,x1) for y in(y0,y1) for z in(z0,z1)]; F=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]; return objet(nom,V,F,m)
def panneau(nom,P,U,V_,trous,m,ech=1.):      # mur plan percé, origine P, axes U et V_, quadrillage fin pour les trous
    us=sorted({0,1,*[t[i] for t in trous for i in(0,1)]}); vs=sorted({0,1,*[t[i] for t in trous for i in(2,3)]}); V=[];F=[];uv=[]
    lu,lv=Vector(U).length,Vector(V_).length
    for v in vs:
        for u in us: V.append(Vector(P)+Vector(U)*u+Vector(V_)*v); uv.append((u*lu,v*lv))
    n=len(us)
    for j in range(len(vs)-1):
        for i in range(n-1):
            cu,cv=(us[i]+us[i+1])/2,(vs[j]+vs[j+1])/2
            if not any(t[0]<cu<t[1] and t[2]<cv<t[3] for t in trous): F.append((j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i))
    return objet(nom,V,F,m,uv)
terre=mat("mur_terre",rug=.95,tex="painted_plaster_wall",ech=.5,teinte=(1.0,.60,.42)); creme=mat("mur_creme",rug=.95,tex="painted_plaster_wall",ech=.5,teinte=(1.15,1.06,.94)); blanc=mat("blanc",(.86,.83,.77),.45); plafond=mat("plafond",(.88,.86,.82),.95); parquet=mat("parquet",rug=.35,tex="herringbone_parquet",ech=.62); lin=mat("lin",(.90,.85,.76),.95,transl=.55)
lx,ly=X1-X0,Y1-Y0
sol=panneau("Sol",(X0,Y0,0),(lx,0,0),(0,ly,0),[],parquet); panneau("Mur_fond",(X0,Y1,0),(lx,0,0),(0,0,H),[((FEN[0]-X0)/lx,(FEN[1]-X0)/lx,FEN[2]/H,FEN[3]/H)],terre)
panneau("Mur_gauche",(X0,Y0,0),(0,ly,0),(0,0,H),[((FG[0]-Y0)/ly,(FG[1]-Y0)/ly,FG[2]/H,FG[3]/H)],creme); panneau("Mur_droit",(X1,Y1,0),(0,-ly,0),(0,0,H),[],creme); panneau("Mur_avant",(X1,Y0,0),(-lx,0,0),(0,0,H),[],creme); panneau("Plafond",(X0,Y1,H),(lx,0,0),(0,-ly,0),[],plafond)
e=.014; h=.11
boite("Plinthe1",(X0,Y1-e,0),(FEN[0]-.06,Y1,h),blanc); boite("Plinthe2",(FEN[1]+.06,Y1-e,0),(X1,Y1,h),blanc); boite("Plinthe3",(X0,Y0,0),(X0+e,Y1,h),blanc); boite("Plinthe4",(X1-e,Y0,0),(X1,Y1,h),blanc)
def cadre(nom,a,b,z0,z1,barres,montants,place,l=.055,p=.05):      # menuiserie : cadre, montants verticaux, petits bois
    k=0
    for u0,u1,v0,v1 in [(a-l,a+l*.4,z0-.02,z1+l),(b-l*.4,b+l,z0-.02,z1+l),(a-l,b+l,z1-l*.4,z1+l),(a-l,b+l,z0-.03,z0+l*.6)]+[(m-w,m+w,z0,z1) for m,w in montants]+[(a,b,t-.013,t+.013) for t in barres]:
        A,B_=place(u0,v0,-p),place(u1,v1,p); boite(nom+str(k),tuple(map(min,A,B_)),tuple(map(max,A,B_)),blanc); k+=1
m_=(FEN[0]+FEN[1])/2; cadre("Porte",*FEN[:2],*FEN[2:],[.62,1.13,1.64],[(m_,.05),((FEN[0]+m_)/2,.012),((FEN[1]+m_)/2,.012)],lambda u,v,p:(u,Y1+.02+p,v)); m2=(FG[0]+FG[1])/2; cadre("Fenetre",*FG[:2],*FG[2:],[1.22,1.68],[(m2,.04)],lambda u,v,p:(X0-.02+p,u,v))
def rideau(nom,x0,x1,y,plis,ph):
    n,k=int(plis*16),26; V=[];F=[]
    for j in range(k+1):
        z=2.36-(2.35)*j/k; s=j/k
        for i in range(n+1): t=i/n; a=.020+.022*s; V.append((x0+(x1-x0)*(t+.012*math.sin(9*s+ph))+.006*math.sin(t*40+s*5),y+a*math.sin(t*plis*2*math.pi+ph+.5*math.sin(3*s+t*4)),z))
    for j in range(k):
        for i in range(n): a=j*(n+1)+i; F.append((a+n+1,a+n+2,a+1,a))
    o=objet(nom,V,F,lin); [setattr(p,"use_smooth",True) for p in o.data.polygons]; return o
rideau("Rideau1",-1.98,-1.50,1.90,6,.4); rideau("Rideau2",-.27,.10,1.90,5,1.7); boite("Tringle",(-2.05,1.89,2.36),(.17,1.91,2.38),mat("laiton",(.45,.30,.14),.3))
def pose(nom,x,y,z,rot=0.,ech=1.,garde=1.,pref=None):
    a=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=PH+f"{nom}/{nom}.gltf"); n=[o for o in bpy.data.objects if o not in a]; T=Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(rot),4,"Z")@Matrix.Scale(ech,4); r=[]
    bpy.context.view_layer.update()
    place={o:T@o.matrix_world for o in n if o.type=="MESH"}
    for o in place: o.parent=None
    bpy.context.view_layer.update()
    for o in n:
        if o.type!="MESH": continue
        o.data=o.data.copy(); o.data.transform(place[o]); o.matrix_basis=Matrix(); o.delta_location=(0,0,0); o.delta_scale=(1,1,1); o.animation_data_clear(); o.name=(pref or nom)+"_"+str(len(r)); r.append(o)
        if len(o.data.polygons)*garde<len(o.data.polygons)-10 and len(o.data.polygons)>3000: d=o.modifiers.new("d","DECIMATE"); d.ratio=garde
    for o in n:
        if o.type!="MESH": bpy.data.objects.remove(o)
    return r
pose("modern_wooden_cabinet",1.42,1.70,0,0,.80,.35); pose("ceramic_vase_01",.86,1.68,.545,20,.85,.2); pose("ceramic_vase_04",1.08,1.76,.545,70,.8,.2); cad=pose("hanging_picture_frame_01",1.45,1.985,1.38,0,1.25,.6)
pose("potted_plant_02",.46,1.42,0,200,.92,.30); pose("potted_plant_01",-1.84,1.38,0,30,1.05,.16); pose("mid_century_lounge_chair",1.60,.15,0,-62,.92); pose("side_table_01",-2.05,.45,0,90,.95); pose("wicker_basket_02",-2.05,.52,.522,30,.95,.4)
def coussin(x,y,z,rot):
    n=36; V=[];F=[];uv=[]
    for s in(1,-1):
        b=len(V)
        for j in range(n+1):
            for i in range(n+1):
                u,v=i/n*2-1,j/n*2-1; g=max(0,(1-u*u)*(1-v*v))**.42*.085+.004*math.sin(u*9+v*4)*(1-u*u)*(1-v*v); V.append((u*.23*(1-.07*(1-v*v)*abs(u)),v*.23*(1-.07*(1-u*u)*abs(v)),s*g)); uv.append((u*.5+.5,v*.5+.5))
        for j in range(n):
            for i in range(n): a=b+j*(n+1)+i; q=(a,a+1,a+n+2,a+n+1); F.append(q if s>0 else q[::-1])
    m=mat("raye",(.9,.9,.85),.95); nt=m.node_tree; c=nt.nodes.new("ShaderNodeTexCoord"); sp=nt.nodes.new("ShaderNodeSeparateXYZ"); mu=nt.nodes.new("ShaderNodeMath"); mu.operation="MULTIPLY"; mu.inputs[1].default_value=4.5; fr=nt.nodes.new("ShaderNodeMath"); fr.operation="FRACT"; gt=nt.nodes.new("ShaderNodeMath"); gt.operation="LESS_THAN"; gt.inputs[1].default_value=.5; mx=nt.nodes.new("ShaderNodeMix"); mx.data_type="RGBA"; mx.inputs[6].default_value=(.83,.81,.73,1); mx.inputs[7].default_value=(.37,.53,.26,1)
    l=nt.links; l.new(c.outputs["UV"],sp.inputs[0]); l.new(sp.outputs[0],mu.inputs[0]); l.new(mu.outputs[0],fr.inputs[0]); l.new(fr.outputs[0],gt.inputs[0]); l.new(gt.outputs[0],mx.inputs[0]); l.new(mx.outputs[2],nt.nodes["Principled BSDF"].inputs["Base Color"])
    o=objet("Coussin",V,F,m,uv); [setattr(p,"use_smooth",True) for p in o.data.polygons]; o.location=(x,y,z); o.rotation_euler=Euler([math.radians(a) for a in rot]); return o
coussin(-.36,1.70,.215,(69,0,7))
# le tableau : trois arches peintes, rien d'emprunté
for o in cad:
    for i,m in enumerate(o.data.materials):
        if m and("artwork" in m.name or "glass" in m.name):
            t=bpy.data.materials.get("tableau") or mat("tableau",(.8,.7,.55),.9); o.data.materials[i]=t; n=t.node_tree.nodes
            if "arches" not in bpy.data.images:
                N=256; y,x=np.mgrid[0:N,0:N]/(N-1.); a=np.ones((N,N,4),np.float32); a[...,:3]=(.86,.78,.64)
                for r,c in((.40,(.62,.24,.12)),(.30,(.86,.78,.64)),(.265,(.80,.50,.22)),(.18,(.86,.78,.64)),(.15,(.24,.32,.24))): dans=(np.abs(x-.5)<r)&(y>.14)&((y<.50)|((x-.5)**2+((y-.50)*1.35)**2<r*r)); a[dans,:3]=c
                im=bpy.data.images.new("arches",N,N); im.pixels=a.ravel().tolist(); im.pack()
            if not any(q.type=="TEX_IMAGE" for q in n):
                g=n.new("ShaderNodeTexCoord"); mp=n.new("ShaderNodeMapping"); mp.inputs["Location"].default_value=(1.80-.00,0,-.93+.0); mp.inputs["Rotation"].default_value=(0,0,0); ti=n.new("ShaderNodeTexImage"); ti.image=bpy.data.images["arches"]; se=n.new("ShaderNodeSeparateXYZ"); cb=n.new("ShaderNodeCombineXYZ"); l=t.node_tree.links; ge=n.new("ShaderNodeNewGeometry"); l.new(ge.outputs["Position"],se.inputs[0])
                for k,(ax,o0,ta) in enumerate((("X",1.45-.36,.72),("Z",1.38-.50,1.0))): u1=n.new("ShaderNodeMath"); u1.operation="SUBTRACT"; u1.inputs[1].default_value=o0; u2=n.new("ShaderNodeMath"); u2.operation="DIVIDE"; u2.inputs[1].default_value=ta; l.new(se.outputs[ax],u1.inputs[0]); l.new(u1.outputs[0],u2.inputs[0]); l.new(u2.outputs[0],cb.inputs[k])
                l.new(cb.outputs[0],ti.inputs[0]); l.new(ti.outputs[0],n["Principled BSDF"].inputs["Base Color"])
# tapis (pour la lumière renvoyée seulement ; le jeu dessine le vrai)
tap=objet("Tapis",[(-.90,-.74,.012),(.90,-.74,.012),(.90,.78,.012),(-.90,.78,.012)],[(0,1,2,3)],mat("tapis",(.36,.29,.22),1.),[(0,0),(1,0),(1,1),(0,1)])
# ---------- lumière : soleil bas derrière lui à gauche, jardin dehors
w=bpy.data.worlds.new("Jardin"); sc.world=w; w.use_nodes=True; nt=w.node_tree; env=nt.nodes.new("ShaderNodeTexEnvironment"); env.image=bpy.data.images.load(PH+"studio_garden.hdr"); mp=nt.nodes.new("ShaderNodeMapping"); mp.inputs["Rotation"].default_value=(0,0,math.radians(float(os.environ.get("CIEL","290")))); tc=nt.nodes.new("ShaderNodeTexCoord"); nt.links.new(tc.outputs["Generated"],mp.inputs[0]); nt.links.new(mp.outputs[0],env.inputs[0]); nt.links.new(env.outputs[0],nt.nodes["Background"].inputs[0]); nt.nodes["Background"].inputs[1].default_value=3.4
SOLEIL=Vector((.85,-2.0,-1.36)).normalized(); sl=bpy.data.lights.new("Soleil","SUN"); sl.energy=16; sl.angle=math.radians(1.6); sl.color=(1,.84,.64); so=bpy.data.objects.new("Soleil",sl); so.rotation_euler=SOLEIL.to_track_quat("-Z","Y").to_euler(); col.objects.link(so)
for nom,loc,rot,tx,ty,en in(("Portail_g",(X0+.02,(FG[0]+FG[1])/2,1.45),(0,math.radians(-90),0),1.4,1.5,60),("Portail_f",(m_,Y1-.03,1.09),(math.radians(-90),0,0),1.44,2.1,34)):
    a=bpy.data.lights.new(nom,"AREA"); a.shape="RECTANGLE"; a.size,a.size_y=tx,ty; a.energy=en; a.color=(.86,.93,1); q=bpy.data.objects.new(nom,a); q.location=loc; q.rotation_euler=rot; q.visible_camera=False; col.objects.link(q)
sc.render.engine="CYCLES"; sc.cycles.device="CPU"; sc.cycles.use_denoising=True; sc.cycles.max_bounces=8; sc.cycles.sample_clamp_indirect=8; sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - Medium High Contrast"
a=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
if not a: bpy.ops.wm.save_as_mainfile(filepath=O+"piece.blend")
if a and a[0]=="apercu":
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.12,location=(0,0,.17),scale=(1,1.1,1.45)); c1=bpy.context.object; bpy.ops.mesh.primitive_uv_sphere_add(radius=.075,location=(0,-.03,.41)); c2=bpy.context.object
    for o in(c1,c2): o.data.materials.append(mat("noir",(.012,.011,.012),.45))
    la,ta,re=map(float,a[2:5]); cam=bpy.data.cameras.new("c"); cam.sensor_fit="VERTICAL"; cam.angle=math.radians(30); co=bpy.data.objects.new("c",cam); col.objects.link(co); sc.camera=co; v=Vector((0,0,.24)); d=Vector((math.sin(la)*math.cos(ta),-math.cos(la)*math.cos(ta),math.sin(ta))); co.location=v+d*re; co.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.dof.use_dof=True; cam.dof.focus_distance=re-.05; cam.dof.aperture_fstop=.55*float(os.environ.get("FLOU","1"))
    r=sc.render; r.resolution_x,r.resolution_y=map(int,os.environ.get("TAILLE","405x720").split("x")); sc.cycles.samples=int(os.environ.get("ECH","40")); r.filepath=a[1]; bpy.ops.render.render(write_still=True)
