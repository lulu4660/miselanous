# La lumière du quartier, lancée par rayons (Cycles) : soleil, ciel et rebonds. blender -b --python cuit.py -- sol|grands|petits|cartes|sondes|vue [échantillons]
# Avec --lampes (sol, grands, sondes) : la nuit, seulement les réverbères et les fenêtres allumées, en blanc ; leur couleur vient dans le jeu.
import bpy,math,os,sys,time,numpy as np; from mathutils import Vector
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/quartier/"; A=sys.argv[sys.argv.index("--")+1:]; quoi=A[0]; ECH=int(A[1]) if len(A)>1 else 32; t0=time.time(); dit=lambda *a:print("CUIT",quoi,*a,round(time.time()-t0),"s",flush=True)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; col=sc.collection; sc.render.engine="CYCLES"; cy=sc.cycles; cy.device="CPU"; cy.use_adaptive_sampling=False; cy.use_denoising=False; cy.max_bounces=5; cy.diffuse_bounces=4; cy.sample_clamp_indirect=6
w=bpy.data.worlds.new("Ciel"); sc.world=w; w.use_nodes=True; FOND=w.node_tree.nodes["Background"].inputs; FOND[0].default_value=(.52,.70,1.,1); CIEL=.62; FOND[1].default_value=CIEL
sl=bpy.data.lights.new("Soleil","SUN"); sl.energy=9.; sl.angle=math.radians(1.1); sl.color=(1.,.74,.42); so=bpy.data.objects.new("Soleil",sl); so.rotation_euler=Vector((.52,-1.,-.60)).to_track_quat("-Z","Y").to_euler(); col.objects.link(so)
B=lambda p:np.stack([p[...,0],-p[...,2],p[...,1]],-1)
def matiere(nom,coul=None,image=None,transl=0.):
    m=bpy.data.materials.new(nom); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; n.clear(); o=n.new("ShaderNodeOutputMaterial"); d=n.new("ShaderNodeBsdfDiffuse"); l.new(d.outputs[0],o.inputs[0])
    if coul: d.inputs[0].default_value=(*coul,1)
    elif image: t=n.new("ShaderNodeTexImage"); t.image=image; u=n.new("ShaderNodeUVMap"); u.uv_map="Sol"; l.new(u.outputs[0],t.inputs[0]); l.new(t.outputs[0],d.inputs[0])
    else: a=n.new("ShaderNodeVertexColor"); a.layer_name="Teinte"; l.new(a.outputs[0],d.inputs[0])
    if transl: tr=n.new("ShaderNodeBsdfTranslucent"); tr.inputs[0].default_value=(*coul,1); x=n.new("ShaderNodeMixShader"); x.inputs[0].default_value=transl; l.new(d.outputs[0],x.inputs[1]); l.new(tr.outputs[0],x.inputs[2]); l.new(x.outputs[0],o.inputs[0])
    return m
def maille(nom,P,m,F=None,N=None):      # P : (n,k,3) polygones séparés
    n,k=P.shape[:2]; me=bpy.data.meshes.new(nom); me.vertices.add(n*k); me.vertices.foreach_set("co",P.astype(np.float32).ravel()); me.loops.add(n*k); me.loops.foreach_set("vertex_index",np.arange(n*k,dtype=np.int32)); me.polygons.add(n); me.polygons.foreach_set("loop_start",np.arange(0,n*k,k,dtype=np.int32)); me.update(calc_edges=True); me.materials.append(m)
    if N is not None: me.polygons.foreach_set("use_smooth",np.ones(n,bool)); me.normals_split_custom_set(N.reshape(-1,3).tolist())
    o=bpy.data.objects.new(nom,me); col.objects.link(o); return o
Z=np.load(O+"dur.npz"); MOY={"crepi":.80,"pierre":(.62,.50,.38),"tuiles":(.62,.19,.085),"bois":.66,"ecorce":(.24,.13,.08),"uni":.80,"vitre":(.05,.08,.11),"dalles":(.76,.65,.50)}; mt=np.array([MOY[m] if isinstance(MOY[m],tuple) else (MOY[m],)*3 for m in Z["M"]])*Z["T"]; mt=np.repeat(mt[:,None],3,1)
dur=maille("Dur",B(Z["P"]),matiere("dur"),N=None); a=dur.data.attributes.new("Teinte","FLOAT_COLOR","CORNER"); a.data.foreach_set("color",np.dstack([mt,np.ones(mt.shape[:2])]).astype(np.float32).ravel())
# le sol, avec la couleur moyenne de chaque chose, pour que ses rebonds soient justes
import struct
q=bpy.data.images.load(W+"../../decor/quartier/zones.png"); q.colorspace_settings.name="Non-Color"; L_,H_=q.size; z=np.empty(L_*H_*4,np.float32); q.pixels.foreach_get(z); z=z.reshape(H_,L_,4); f=lambda c:np.array(c,np.float32); c=np.ones((H_,L_,3),np.float32)*f((.21,.36,.07)); 
for k,v in((3,(.17,.09,.05)),(2,(.62,.44,.25)),(1,(.76,.65,.50)),(0,(.62,.49,.37))): c=c+(f(v)-c)*np.clip(z[...,k:k+1]*2-.5,0,1)
im=bpy.data.images.new("sol",L_,H_,float_buffer=True); im.colorspace_settings.name="Non-Color"; im.pixels.foreach_set(np.dstack([c,np.ones((H_,L_),np.float32)]).ravel()); S=np.load(O+"sol.npz"); P=S["P"][S["T"]]; P3=np.dstack([P[...,0],np.zeros(P.shape[:2]),P[...,1]]); cr=np.cross(P3[:,1]-P3[:,0],P3[:,2]-P3[:,0])[:,1]; P3[cr<0]=P3[cr<0][:,[0,2,1]]
sol=maille("Sol",B(P3),matiere("sol",image=im)); u=sol.data.uv_layers.new(name="Sol"); u.data.foreach_set("uv",np.stack([(P3[...,0]+20)/40,1-(P3[...,2]+16)/32],-1).astype(np.float32).ravel())
maille("Fond",B(np.array([[(-60,-.7,-60),(-60,-.7,60),(60,-.7,60),(60,-.7,-60)]],float)),matiere("fond",(.12,.22,.12)))
# les feuillages : de vraies petites feuilles, opaques, qui laissent passer un peu de jour
C=np.load(O+"cartes.npy"); r=np.random.default_rng(1); C_=C[r.permutation(len(C))]; k=11; ce=np.repeat(C_[:,:3],k,0); no=np.repeat(C_[:,3:6],k,0); ta=np.repeat(C_[:,6],k); e=r.normal(size=(len(ce),3)); e-=no*(e*no).sum(1,keepdims=True)*.6; ce=ce+e*ta[:,None]*.27; a1=r.normal(size=(len(ce),3)); a1/=np.linalg.norm(a1,axis=1,keepdims=True); a2=np.cross(a1,r.normal(size=(len(ce),3))); a2/=np.linalg.norm(a2,axis=1,keepdims=True); l_=((.035+ta*.075)*r.uniform(.8,1.3,len(ce)))[:,None]; Q=np.stack([ce-a1*l_-a2*l_*.55,ce+a1*l_-a2*l_*.55,ce+a1*l_+a2*l_*.55,ce-a1*l_+a2*l_*.55],1)
fe=maille("Feuilles",B(Q),matiere("feuilles",(.17,.33,.06),transl=.35)); dit("scène",len(Z["P"]),"triangles",len(Q),"feuilles")
LAMPES="--lampes" in A
REVERBERES=[(-5.,9.95),(7.,9.9),(12.8,4.9),(6.6,-2.),(-12.9,10.)]
def lampes():
    for x,z in REVERBERES: l=bpy.data.lights.new("Reverbere","POINT"); l.shadow_soft_size=.19; l.energy=170.; o=bpy.data.objects.new("Reverbere",l); o.location=B(np.array((x,2.47,z))); o.visible_camera=False; col.objects.link(o)
    m=Z["M"]=="vitre"; c=Z["P"][m].reshape(-1,6,3).mean(1); n=Z["N"][m].reshape(-1,6,3).mean(1); r=np.random.default_rng(7).random(len(c)); k=0      # deux fenêtres sur trois sont allumées (le même tirage que shaders/dehors/vitre.gdshader)
    for p,d in zip(c,n):
        if (np.sin(p[0]*12.9898+p[1]*78.233+p[2]*37.719)*43758.5453)%1<.66: l=bpy.data.lights.new("Fenetre","AREA"); l.size=.75; l.energy=9.; o=bpy.data.objects.new("Fenetre",l); o.location=B(p+d*.24); o.rotation_euler=Vector(B(d)).to_track_quat("-Z","Y").to_euler(); o.visible_camera=False; col.objects.link(o); k+=1
    dit("réverbères",len(REVERBERES),"fenêtres",k)
if LAMPES: lampes()
def allume(s,c): so.hide_render=not s; FOND[1].default_value=CIEL if c else 0
def seul(o): bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
b=sc.render.bake; b.use_pass_color=False; b.margin=4; b.margin_type="EXTEND"
def sur_points(o,ech):      # (ambiance avec tous les rebonds, soleil direct) par coin
    me=o.data; n=len(me.loops); R=[]; b.target="VERTEX_COLORS"
    for s,c,d,i in(((0,0,1,1),) if LAMPES else ((1,1,0,1),(0,1,1,0),(1,0,1,0))):
        allume(s,c); a=me.color_attributes.new("L","FLOAT_COLOR","CORNER"); me.color_attributes.active_color=a; b.use_pass_direct,b.use_pass_indirect=bool(d),bool(i); cy.samples=ech; seul(o); bpy.ops.object.bake(type="DIFFUSE"); q=np.empty(n*4,np.float32); me.color_attributes["L"].data.foreach_get("color",q); R.append(q.reshape(n,4)[:,:3].copy()); me.color_attributes.remove(me.color_attributes["L"])
    if LAMPES: return R[0],R[0][:,0]
    allume(1,1); return R[0]+R[1],R[2][:,0]
def fantome(P,N=None):      # une maille qui reçoit la lumière sans en changer rien
    o=maille("fantome",B(P),matiere("f",(.8,.8,.8)),N=N); o.visible_diffuse=o.visible_shadow=o.visible_glossy=o.visible_transmission=False; return o
def sur_image(o,L,H,ech,nom,ech_s):
    m=o.data.materials[0].node_tree.nodes; o.data.uv_layers.active=o.data.uv_layers["Lumiere"] if "Lumiere" in o.data.uv_layers else o.data.uv_layers[0]; R=[]; b.target="IMAGE_TEXTURES"
    for s,c,d,i,(l,h_),e in(((0,0,1,1,(L//2,H//2),ech),) if LAMPES else ((1,1,0,1,(L//2,H//2),ech),(0,1,1,0,(L//2,H//2),ech),(1,0,1,0,(L,H),ech_s))):
        im=bpy.data.images.new("c",l,h_,float_buffer=True); im.colorspace_settings.name="Non-Color"; t=m.get("CUISSON") or m.new("ShaderNodeTexImage"); t.name="CUISSON"; t.image=im
        for y in m: y.select=False
        t.select=True; m.active=t; allume(s,c); b.use_pass_direct,b.use_pass_indirect=bool(d),bool(i); cy.samples=e; seul(o); bpy.ops.object.bake(type="DIFFUSE"); q=np.empty(l*h_*4,np.float32); im.pixels.foreach_get(q); R.append(q.reshape(h_,l,4)[::-1,:,:3].copy()); dit("passe",len(R))
    if LAMPES: np.save(O+nom+"_lampes.npy",R[0].mean(-1).astype(np.float16)); dit(nom,"lampes",R[0].mean().round(3),"max",R[0].max().round(2)); return
    np.savez(O+nom+"_lum.npz",jour=(R[0]+R[1]).astype(np.float16),soleil=R[2][...,0].astype(np.float16)); dit(nom,"jour",(R[0]+R[1]).mean((0,1)).round(3),"soleil",R[2][...,0].mean().round(3))
if quoi=="sol": sur_image(sol,2000,1600,ECH,"sol",10)
elif quoi=="grands":
    k=Z["L"][:,0,0]>=0; o=maille("Grands",B(Z["P"][k]+Z["N"][k]*.002),matiere("g",(.8,.8,.8)),N=B(Z["N"][k])); o.visible_diffuse=o.visible_shadow=o.visible_glossy=o.visible_transmission=False; l=Z["L"][k]; u=o.data.uv_layers.new(name="Lumiere"); u.data.foreach_set("uv",np.stack([l[...,0],1-l[...,1]],-1).astype(np.float32).ravel()); sur_image(o,2048,2048,ECH,"grands",10)
elif quoi=="petits":
    k=np.nonzero(Z["L"][:,0,0]<0)[0]; P,N=Z["P"][k].astype(float),Z["N"][k].astype(float); fl=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); fl/=np.linalg.norm(fl,axis=1,keepdims=True)+1e-12; g=P.mean(1,keepdims=True); i,j=sur_points(fantome(P+(g-P)*.16+fl[:,None]*.004,B(N)),ECH); np.savez(O+"petits_lum.npz",k=k,jour=i.reshape(-1,3,3),soleil=j.reshape(-1,3)); dit("jour",i.mean(0).round(3),"soleil",j.mean().round(3))
elif quoi in("cartes","plantes"):      # une petite facette au cœur de chaque touffe
    if quoi=="cartes": c,n,t=C[:,:3],C[:,3:6],C[:,6:7]*.12; c=c+n*C[:,6:7]*.34
    else: X=np.load(O+"plantes.npy"); c=X[:,:3]+(0,1.,0)*X[:,4:5]*.55; n=np.broadcast_to(np.array((-.30,.90,-.30)),c.shape); t=np.full((len(c),1),.02)
    a1=np.cross(n,(.3,.2,.9)); a1/=np.linalg.norm(a1,axis=1,keepdims=True); a2=np.cross(n,a1); P=np.stack([c-a1*t-a2*t,c+a1*t-a2*t,c+a1*t+a2*t,c-a1*t+a2*t],1); f=(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])*n).sum(1)<0; P[f]=P[f][:,::-1]; i,j=sur_points(fantome(P),ECH); np.savez(O+quoi+"_lum.npz",jour=i.reshape(-1,4,3).mean(1),soleil=j.reshape(-1,4).mean(1)); dit("jour",i.mean(0).round(3),"soleil",j.mean().round(3))
elif quoi=="sondes":      # la lumière venue de six côtés, tous les 80 cm : elle éclaire Wisti partout où il va
    X,Y,Z_=np.linspace(-20,20,51),np.array([.04,.18,.40,.85]),np.linspace(-16,16,41); G=np.stack(np.meshgrid(Z_,Y,X,indexing="ij")[::-1],-1).reshape(-1,3); D=np.array([(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1.)]); Q=[]
    for d in D: u_=np.cross(d,(.3,.5,.81)); u_/=np.linalg.norm(u_); v=np.cross(d,u_); g=G+d*.004; Q.append(np.stack([g-u_*.02-v*.02,g+u_*.02-v*.02,g+u_*.02+v*.02,g-u_*.02+v*.02],1))
    dg=bpy.context.evaluated_depsgraph_get(); im_=np.zeros(len(G),bool)      # enfermée dans un mur : de tous côtés, elle en voit l'envers
    for a_,g in enumerate(B(G)):
        k=0
        for d in((1,0,0),(-1,0,0),(0,1,0),(0,-1,0)): t=sc.ray_cast(dg,Vector(g),Vector(d),distance=7.); k+=bool(t[0]) and t[4].name=="Dur" and t[2].dot(Vector(d))>0
        im_[a_]=k>=3
    i,j=sur_points(fantome(np.concatenate(Q)),ECH)
    np.savez(O+("sondes_lampes.npz" if LAMPES else "sondes_lum.npz"),jour=i.reshape(6,len(Z_),len(Y),len(X),4,3).mean(4),clos=im_.reshape(len(Z_),len(Y),len(X)),x=X,y=Y,z=Z_); dit("enfermées",im_.sum(),"jour",i.mean(0).round(3))
elif quoi=="vue":
    c=bpy.data.cameras.new("c"); c.lens_unit="FOV"; c.angle=math.radians(52); o=bpy.data.objects.new("c",c); col.objects.link(o); sc.camera=o; r=sc.render; r.resolution_x,r.resolution_y=560,760; cy.samples=ECH; cy.use_denoising=True; sc.view_settings.view_transform="AgX"; sc.view_settings.exposure=.3
    V={"a":((-3,.9,13.4),(-3.6,.7,8)),"b":((-13.4,1.0,10.9),(-8,.8,12.2)),"c":((-9,1.,8.2),(-9.4,1.,2)),"d":((4.4,1.1,2.4),(10,.9,1.2)),"e":((-5.,1.,-5.),(-10,.2,-9.6)),"f":((9.5,1.1,-7.0),(15,1.,-11)),"g":((-1.8,1.2,-6.2),(3.,.5,-11)),"h":((0,26,24),(0,0,1.5))}
    for n in(A[2:] or V): e,v=V[n]; o.location=B(np.array(e,float)); o.rotation_euler=(Vector(B(np.array(v,float)))-o.location).to_track_quat("-Z","Y").to_euler(); r.filepath=O+"vue_%s.png"%n; bpy.ops.render.render(write_still=True); dit(n)
