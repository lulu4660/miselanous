# La lumière du salon, lancée par rayons (Cycles) : soleil, ciel et tous les rebonds de couleur entre les murs, le sol et les meubles.
# blender -b out/piece.blend --python 2_cuisson.py -- murs|meubles|sol|vives|sondes|pano|jardin [échantillons]
# Avec --heures : les autres lumières de la journée, chacune à part (ciel, lampes, soleil du matin, soleil de midi) ; heures.py les mélange.
# Rien n'est peint ici : 3_peinture.py lit ces images (couleur, clarté, soleil) et les repeint à la gouache.
import bpy,bmesh,math,os,sys,time,numpy as np; from mathutils import Vector
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/cuit/"; os.makedirs(O,exist_ok=True); A=sys.argv[sys.argv.index("--")+1:]; quoi=A[0]; N=int(A[1]) if len(A)>1 else 48
sc=bpy.context.scene; cy=sc.cycles; cy.use_adaptive_sampling=False; cy.use_denoising=False; cy.sample_clamp_indirect=6; cy.max_bounces=7; ob=bpy.data.objects; t0=time.time(); sc.render.use_persistent_data=True
dit=lambda *a:print("CUIT",quoi,*a,round(time.time()-t0),"s",flush=True)
SOLEIL=ob["Soleil"]; AUTRES=[o for o in ob if o.type=="LIGHT" and o is not SOLEIL]; FOND=sc.world.node_tree.nodes["Background"].inputs[1]; CIEL=FOND.default_value
def allume(soleil,ciel):
    SOLEIL.hide_render=not soleil; FOND.default_value=CIEL if ciel else 0
    for o in AUTRES: o.hide_render=not ciel
HEURES="--heures" in A; MORCEAUX=("ciel","lampes","matin","midi"); VERS=dict(or_=Vector((.52,-1.0,-.60)),matin=Vector((1.0,.25,-.62)),midi=Vector((.30,-.95,-.95))); LAMPES=[]      # vers où va le soleil (x, y, z de Blender)
def lampes():      # les vraies ampoules, un peu plus grosses que leur verre : sinon il les cacherait
    CHAUD=(1.0,.60,.30); AMBRE=(1.0,.52,.20); l=[((2.05,.86,1.40),.05,26.,CHAUD),((2.05,.86,1.37),.235,5.,(1.0,.55,.24)),((2.24,1.72,.678),.094,5.5,(1.0,.68,.40)),((-.52,1.28,.125),.013,2.6,(1.0,.46,.14))]
    b=[o for o in ob if "_b" in o.name and o.name.startswith("Guirlande")]
    for o in b: p=sum((Vector(c) for c in o.bound_box),Vector())/8; l.append(((p.x,p.y,p.z-.006),.019,.42,AMBRE))
    for i,(p,r,e,c) in enumerate(l): d=bpy.data.lights.new("Ampoule%d"%i,"POINT"); d.shadow_soft_size,d.energy,d.color=r,e,c; q=bpy.data.objects.new("Ampoule%d"%i,d); q.location=p; q.visible_camera=False; sc.collection.objects.link(q); LAMPES.append(q)
    dit("ampoules",len(l))
def morceau(q):      # n'allume que ce morceau-là ; le soleil en blanc : sa couleur viendra après
    allume(q in("matin","midi"),q=="ciel")
    for o in LAMPES: o.hide_render=q!="lampes"
    if q in VERS: SOLEIL.data.color=(1,1,1); SOLEIL.rotation_euler=VERS[q].normalized().to_track_quat("-Z","Y").to_euler()
if HEURES: lampes()
def seul(o): bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
def lit(c,k,n,t=np.float32):
    a=np.empty(n,t)
    if k=="pixels": c.pixels.foreach_get(a)
    else: c.foreach_get(k,a)
    return a
def feuille(o): return any(m and "leaves" in m.name for m in o.data.materials)
def applique(o):
    seul(o)
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
def reunit(l,nom):
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in l]; bpy.context.view_layer.objects.active=l[0]
    if len(l)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; o.name=o.data.name=nom; return o
def export(l,nom,**k): bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in l]; bpy.ops.export_scene.gltf(filepath=O+nom+".glb",use_selection=True,export_yup=True,**k); dit(nom+".glb",os.path.getsize(O+nom+".glb")//1024,"Ko")
def sur_image(o,nom,tailles,uv):      # trois images : couleur propre, clarté sans le soleil direct (rebonds compris), soleil direct
    o.data.uv_layers.active=o.data.uv_layers[uv]; o.data.uv_layers[uv].active_render=False; b=sc.render.bake; b.target="IMAGE_TEXTURES"; b.margin=6; b.margin_type="EXTEND"
    def pose(im):
        for m in o.data.materials:
            n=m.node_tree.nodes; q=n.get("CUISSON") or n.new("ShaderNodeTexImage"); q.name="CUISSON"; q.image=im
            for y in n: y.select=False
            q.select=True; n.active=q
    def cuit(t,direct,indirect,couleur,ech):
        im=bpy.data.images.new("c",*t,float_buffer=True,alpha=True); im.colorspace_settings.name="Non-Color"; pose(im); b.use_pass_direct,b.use_pass_indirect,b.use_pass_color=direct,indirect,couleur; cy.samples=ech; seul(o); bpy.ops.object.bake(type="DIFFUSE"); a=lit(im,"pixels",t[0]*t[1]*4).reshape(t[1],t[0],4)[::-1].copy(); bpy.data.images.remove(im); return a
    grand,petit=tailles
    if HEURES:
        c=cuit(petit,False,False,True,1); np.save(O+nom+"_temoin.npy",c[...,:3].astype(np.float16))      # doit tomber juste sur la couleur déjà rangée
        for q in MORCEAUX:
            morceau(q); c=cuit(petit,q in("ciel","lampes"),True,False,N if q!="lampes" else N*2); np.save(O+nom+"_"+q+".npy",c[...,:3].astype(np.float16)); dit(nom,q,c[...,:3].mean((0,1)).round(3))
            if q in VERS: c=cuit(petit if nom!="sol" else (2048,1963),True,False,False,12); np.save(O+nom+"_"+q+"_soleil.npy",c[...,0].astype(np.float16))
        return
    allume(True,True); a=cuit(grand,False,False,True,4); np.save(O+nom+"_couleur.npy",a[...,:3].astype(np.float16)); dit("couleur",a[...,:3].mean((0,1)))
    c=cuit(petit,False,True,False,N); allume(False,True); c+=cuit(petit,True,False,False,N); np.save(O+nom+"_clarte.npy",c[...,:3].astype(np.float16)); dit("clarté",c[...,:3].mean((0,1)))
    allume(True,False); s=cuit(petit if nom!="sol" else (2048,1963),True,False,False,12); np.save(O+nom+"_soleil.npy",s[...,:3].astype(np.float16)); dit("soleil",s[...,:3].max()); allume(True,True)
def aretes(o,uv,angle,nom):      # les arêtes vives, dans le repère de l'image : le peintre y passe un trait de crayon
    b=bmesh.new(); b.from_mesh(o.data); l=b.loops.layers.uv[uv]; r=[]
    for e in b.edges:
        if e.is_boundary or(len(e.link_faces)==2 and e.calc_face_angle(0)>angle):
            for q in e.link_loops: r.append((*q[l].uv,*q.link_loop_next[l].uv,e.calc_length()))
    b.free(); np.save(O+nom+"_aretes.npy",np.array(r,np.float32)); dit("arêtes",len(r))
def ilots(o,uv,t,nom):      # numéro d'îlot et direction, pour que chaque coup de pinceau reste sur sa planche
    me=o.data; b=bmesh.new(); b.from_mesh(me); l=b.loops.layers.uv[uv]; b.faces.ensure_lookup_table(); num=-np.ones(len(b.faces),int); k=0; vus={}
    for f in b.faces:
        if num[f.index]>=0: continue
        num[f.index]=k; p=[f]
        while p:
            g=p.pop()
            for q in g.loops:
                a,c=q[l].uv,q.link_loop_next[l].uv
                for v in q.edge.link_loops:
                    h=v.face
                    if num[h.index]<0 and((v[l].uv-c).length+(v.link_loop_next[l].uv-a).length<2e-5 or(v[l].uv-a).length+(v.link_loop_next[l].uv-c).length<2e-5): num[h.index]=k; p.append(h)
        k+=1
    b.free(); me.calc_loop_triangles(); T=lit(me.loop_triangles,"loops",len(me.loop_triangles)*3,np.int32).reshape(-1,3); F=lit(me.loop_triangles,"polygon_index",len(me.loop_triangles),np.int32); U=lit(me.uv_layers[uv].data,"uv",len(me.loops)*2).reshape(-1,2); mi=lit(me.polygons,"material_index",len(me.polygons),np.int32); np.savez_compressed(O+nom+"_ilots.npz",uv=U[T],ilot=num[F],matiere=mi[F],noms=np.array([m.name.split(".")[0] for m in me.materials])); dit("îlots",k,"triangles",len(T))
def nettoie(o,uv):      # ne garde que la découpe utile et une seule matière
    me=o.data
    for u in [u.name for u in me.uv_layers if u.name!=uv]: me.uv_layers.remove(me.uv_layers[u])
    me.materials.clear(); me.materials.append(bpy.data.materials.new(o.name)); me.polygons.foreach_set("material_index",np.zeros(len(me.polygons),np.int32)); me.update()
MAILLES=[o for o in ob if o.type=="MESH"]; MURS=["Mur_fond","Mur_gauche","Mur_droit"]; HORS=("Sol","Tapis","Plafond","Mur_avant",*MURS)
if quoi=="murs":      # trois murs l'un sous l'autre dans la même image ; la même échelle partout
    l=[ob[n] for n in MURS]
    for k,o in enumerate(l):
        me=o.data; u=me.uv_layers.new(name="Cuit"); co=np.array([me.vertices[q.vertex_index].co for q in me.loops]); x=(co[:,0]+2.4 if k==0 else co[:,1]+2.6)/4.8; u.data.foreach_set("uv",np.stack([x,(co[:,2]/2.6+2-k)/3],1).astype(np.float32).ravel())
    o=reunit(l,"Murs"); sur_image(o,"murs",((2048,3072),(1024,1536)),"Cuit")
    if HEURES: sys.exit()
    nettoie(o,"Cuit"); export([o],"murs",export_normals=False,export_materials="NONE")
elif quoi=="meubles":
    l=[o for o in MAILLES if o.name not in HORS and not feuille(o) and not o.name.startswith("Rideau")]
    for o in l:
        applique(o); me=o.data; seul(o); u=me.uv_layers.new(name="Cuit"); me.uv_layers.active=u; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=0,scale_to_bounds=False); bpy.ops.object.mode_set(mode="OBJECT")
        if me.uv_layers[0].name!="Cuit": me.uv_layers[0].name="Base"
    dit("dépliés",len(l)); o=reunit(l,"Meubles"); me=o.data; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); me.uv_layers.active=me.uv_layers["Cuit"]; bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM",rotate=True,rotate_method="AXIS_ALIGNED",scale=True,margin_method="ADD",margin=.0012,shape_method="AABB"); bpy.ops.object.mode_set(mode="OBJECT"); dit("rangés")
    U=lit(me.uv_layers["Cuit"].data,"uv",len(me.loops)*2).reshape(-1,2); ar=lit(me.polygons,"area",len(me.polygons)); me.calc_loop_triangles(); T=lit(me.loop_triangles,"loops",len(me.loop_triangles)*3,np.int32).reshape(-1,3); a_=U[T]; au=abs(np.cross(np.c_[a_[:,1]-a_[:,0],np.zeros(len(T))],np.c_[a_[:,2]-a_[:,0],np.zeros(len(T))])[:,2]).sum()/2; ech=math.sqrt(au/ar.sum()); dit("surface",ar.sum().round(1),"m² ; rempli",round(au,2),"; points par mètre en 4096 :",round(ech*4096)); np.save(O+"meubles_echelle.npy",ech)
    if "--essai" in A: sys.exit()
    if HEURES: sur_image(o,"meubles",((4096,4096),(2048,2048)),"Cuit"); sys.exit()
    ilots(o,"Cuit",4096,"meubles"); aretes(o,"Cuit",math.radians(38),"meubles"); bpy.data.meshes[me.name]; me.uv_layers["Base"].active_render=True; sur_image(o,"meubles",((4096,4096),(2048,2048)),"Cuit"); nettoie(o,"Cuit"); export([o],"meubles",export_normals=True,export_materials="NONE")
elif quoi=="sol":
    for nom,g,p in(("Sol",(4096,3925),(1536,1472)),("Tapis",(2048,1729),(1024,865))):
        o=ob[nom]; me=o.data; u=me.uv_layers.new(name="Cuit"); c=np.array([me.vertices[q.vertex_index].co[:2] for q in me.loops]); u.data.foreach_set("uv",((c-c.min(0))/np.ptp(c,0)).astype(np.float32).ravel()); sur_image(o,nom.lower(),(g,p),"Cuit")
elif quoi=="vives":      # feuilles et rideaux : ils bougent, et la lumière les traverse. Clarté gardée à chaque point, devant et derrière.
    def points(o,passe):
        me=o.data; me.calc_loop_triangles(); nl=len(me.loops); co=lit(me.vertices,"co",len(me.vertices)*3).reshape(-1,3); vi=lit(me.loops,"vertex_index",nl,np.int32); ls,lt=lit(me.polygons,"loop_start",len(me.polygons),np.int32),lit(me.polygons,"loop_total",len(me.polygons),np.int32); fi=np.repeat(np.arange(len(ls)),lt); no=lit(me.polygons,"normal",len(ls)*3).reshape(-1,3); P=co[vi]; ce=np.stack([np.bincount(fi,P[:,k])/lt for k in range(3)],1); r=[]
        for s in(1,-1):
            Q=P+(ce[fi]-P)*.22+no[fi]*.0015*s; d=bpy.data.meshes.new("double"); i=np.arange(nl)
            if s<0: i=np.concatenate([np.arange(a,a+b)[::-1] for a,b in zip(ls,lt)])
            d.vertices.add(nl); d.vertices.foreach_set("co",Q.astype(np.float32).ravel()); d.loops.add(nl); d.loops.foreach_set("vertex_index",i.astype(np.int32)); d.polygons.add(len(ls)); d.polygons.foreach_set("loop_start",ls); d.update(calc_edges=True); m=bpy.data.materials.new("mat"); m.use_nodes=True; d.materials.append(m)
            q=bpy.data.objects.new("double",d); sc.collection.objects.link(q); q.visible_diffuse=q.visible_shadow=q.visible_glossy=q.visible_transmission=False; c=d.color_attributes.new("Lum","FLOAT_COLOR","POINT"); d.color_attributes.active_color=c; b=sc.render.bake; b.target="VERTEX_COLORS"; b.use_pass_color=False; b.use_pass_direct=b.use_pass_indirect=True; cy.samples=N; seul(q); bpy.ops.object.bake(type="DIFFUSE"); r.append(lit(d.color_attributes["Lum"].data,"color",nl*4).reshape(-1,4)[:,:3]); bpy.data.objects.remove(q)
        nv=len(me.vertices); n_=np.bincount(vi,minlength=nv)[:,None]; moy=lambda a:np.stack([np.bincount(vi,a[:,k],minlength=nv) for k in range(3)],1)/np.maximum(n_,1); return moy(r[0]),moy(r[1])      # adouci entre faces voisines
    F=[o for o in MAILLES if feuille(o)]; R=[o for o in MAILLES if o.name.startswith("Rideau")]
    for o in F+R: applique(o)
    for o in R:
        b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.subdivide_edges(b,edges=b.edges[:],cuts=1,use_grid_fill=True,smooth=.6); b.to_mesh(o.data); b.free()
        co=lit(o.data.vertices,"co",len(o.data.vertices)*3).reshape(-1,3); vi=lit(o.data.loops,"vertex_index",len(o.data.loops),np.int32); u=o.data.uv_layers.new(name="Base"); u.data.foreach_set("uv",np.stack([co[vi,0]*2,co[vi,2]/2.4],1).astype(np.float32).ravel())
    r=[]
    for l,nom in((F,"Feuilles"),(R,"Rideaux")):
        for o in l:      # quelle image de feuille : la moitié gauche ou droite de feuilles.png
            for u in o.data.uv_layers: u.name="Base" if u is o.data.uv_layers[0] else u.name
            if nom=="Feuilles":
                U=lit(o.data.uv_layers[0].data,"uv",len(o.data.loops)*2).reshape(-1,2); U-=np.floor(U.min(0)+1e-3); k=0 if "potted_plant_01" in o.name else 1; U[:,0]=(np.clip(U[:,0],0,1)+k)/2; o.data.uv_layers[0].data.foreach_set("uv",U.ravel())
        o=reunit(l,nom)
        if HEURES:
            v={"co":lit(o.data.vertices,"co",len(o.data.vertices)*3).reshape(-1,3)}
            for q in MORCEAUX: morceau(q); v[q]=np.stack(points(o,None)); dit(nom,q,v[q].mean((0,1)).round(3))
            np.savez(O+nom.lower()+"_heures.npz",**v); continue
        av,ar=points(o,None); np.savez(O+nom.lower()+"_lum.npz",avant=av,arriere=ar); dit(nom,"devant",av.mean(0),"derrière",ar.mean(0))
        while o.data.color_attributes: o.data.color_attributes.remove(o.data.color_attributes[0])
        e=.55 if nom=="Feuilles" else .80; tr=np.array((1.0,1.0,.45) if nom=="Feuilles" else (1.0,.95,.86)); a=av+ar*e*tr; haut=lit(o.data.vertices,"co",len(o.data.vertices)*3).reshape(-1,3)[:,2]
        c=o.data.color_attributes.new("Lum","FLOAT_COLOR","POINT"); c.data.foreach_set("color",np.c_[np.sqrt(np.clip(a/8,0,1)),np.ones(len(a))].astype(np.float32).ravel()); o.data.color_attributes.active_color=c; o.data.color_attributes.render_color_index=0; nettoie(o,o.data.uv_layers[0].name); r.append(o)
    if HEURES: sys.exit()
    export(r,"vives",export_normals=True,export_vertex_color="ACTIVE",export_all_vertex_colors=False)
    for nom,k in(("potted_plant_01_leaves",0),("potted_plant_02_leaves",1)): i=[i for i in bpy.data.images if i.name.startswith(nom+"_diff") and i.name.endswith("_peint")][0]; w,h=i.size; np.save(O+"feuille%d.npy"%k,lit(i,"pixels",w*h*4).reshape(h,w,4)[::-1])
    for m in("potted_plant_01_leaves","potted_plant_02_leaves"): pass
elif quoi=="sondes":      # la lumière qui arrive de six côtés, en beaucoup de points de la pièce : c'est elle qui éclairera Wisti où qu'il aille
    X,Y,Z=np.linspace(-2.25,2.25,19),np.linspace(1.85,-2.35,18),np.array([.02,.10,.20,.34,.52,.75,1.05,1.5]); G=np.stack(np.meshgrid(Z,Y,X,indexing="ij")[::-1],-1).reshape(-1,3); D=[(1,0,0),(-1,0,0),(0,0,1),(0,0,-1),(0,-1,0),(0,1,0)]; V=[];F=[]      # Godot : +x -x +y -y +z -z
    for d in D:
        n=Vector(d); u=n.orthogonal().normalized(); v=n.cross(u)
        for g in G: k=len(V); V+=[Vector(g)+n*.004+(u*a+v*b)*.012 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]; F.append((k,k+1,k+2,k+3))
    # une sonde enfermée dans un meuble voit surtout du noir : elle prendra la lumière de ses voisines (3_peinture.py)
    dg=bpy.context.evaluated_depsgraph_get(); clos=np.zeros(len(G))
    for i,g in enumerate(G):
        v_=0
        for d in D: ok,p,n,*_=sc.ray_cast(dg,Vector(g),Vector(d)); v_+=ok and n.dot(Vector(d))>0
        clos[i]=v_>=2
    me=bpy.data.meshes.new("sondes"); me.from_pydata([tuple(v) for v in V],[],F); m=bpy.data.materials.new("s"); m.use_nodes=True; me.materials.append(m); o=bpy.data.objects.new("sondes",me); sc.collection.objects.link(o); o.visible_diffuse=o.visible_shadow=o.visible_glossy=o.visible_transmission=False; r=[]
    if HEURES:
        v={}
        for q in MORCEAUX:
            morceau(q); a_=me.color_attributes.new("L"+q,"FLOAT_COLOR","POINT"); me.color_attributes.active_color=a_; b=sc.render.bake; b.target="VERTEX_COLORS"; b.use_pass_color=False; b.use_pass_direct,b.use_pass_indirect=q in("ciel","lampes"),True; cy.samples=N; seul(o); bpy.ops.object.bake(type="DIFFUSE"); v[q]=lit(me.color_attributes["L"+q].data,"color",len(V)*4).reshape(6,len(Z),len(Y),len(X),4,4)[...,:3].mean(4); dit("sondes",q,v[q].mean((1,2,3)).round(3).tolist())
        np.savez(O+"sondes_heures.npz",clos=clos.reshape(len(Z),len(Y),len(X)),**v); sys.exit()
    for d,i,s,c in((False,True,True,True),(True,False,False,True)):
        allume(s,c); a_=me.color_attributes.new("L%d"%len(r),"FLOAT_COLOR","POINT"); me.color_attributes.active_color=a_; b=sc.render.bake; b.target="VERTEX_COLORS"; b.use_pass_color=False; b.use_pass_direct,b.use_pass_indirect=d,i; cy.samples=N; seul(o); bpy.ops.object.bake(type="DIFFUSE"); r.append(lit(me.color_attributes["L%d"%len(r)].data,"color",len(V)*4).reshape(6,len(Z),len(Y),len(X),4,4)[...,:3].mean(4))
    np.savez(O+"sondes.npz",lum=r[0]+r[1],clos=clos.reshape(len(Z),len(Y),len(X)),x=X,y=Y,z=Z); dit("sondes",len(G),"moyenne",(r[0]+r[1]).mean((1,2,3)).round(2).tolist(),"enfermées",clos.sum())
elif quoi=="pano":        # ce que l'on voit du milieu du tapis : reflets du parquet et des yeux de Wisti
    cy.use_denoising=True; cy.samples=N; c=bpy.data.cameras.new("c"); c.type="PANO"; c.panorama_type="EQUIRECTANGULAR"; o=bpy.data.objects.new("c",c); sc.collection.objects.link(o); o.location=(0,0,.36); o.rotation_euler=(math.radians(90),0,math.radians(180)); sc.camera=o; r=sc.render; r.resolution_x,r.resolution_y=1024,512; r.image_settings.file_format="HDR"
    if HEURES:
        for q in MORCEAUX: morceau(q); r.filepath=O+"pano_"+q+".hdr"; bpy.ops.render.render(write_still=True); i=bpy.data.images.load(r.filepath); np.save(O+"pano_"+q+".npy",lit(i,"pixels",1024*512*4).reshape(512,1024,4)[::-1].astype(np.float16)); dit("pano",q)
        sys.exit()
    r.filepath=O+"pano.hdr"; bpy.ops.render.render(write_still=True); i=bpy.data.images.load(r.filepath); np.save(O+"pano.npy",lit(i,"pixels",1024*512*4).reshape(512,1024,4)[::-1].astype(np.float16)); dit("pano")
elif quoi=="jardin":      # le jardin vu par la porte et la fenêtre
    im=bpy.data.images.load(W+"../out/ph/studio_garden.hdr"); w,h=im.size; a=lit(im,"pixels",w*h*4).reshape(h,w,4)[...,:3]; rot=math.radians(float(os.environ.get("TOUR","290"))); C=np.array((0,0,.45)); r=[]
    for P,U,V in(((-4.4,4.6,3.6),(6.4,0,0),(0,0,-4.2)),((-4.6,-5.0,3.6),(0,6.4,0),(0,0,-4.2))):
        s,t=np.meshgrid((np.arange(1536)+.5)/1536,(np.arange(1024)+.5)/1024); d=np.array(P)+s[...,None]*np.array(U)+t[...,None]*np.array(V)-C; d/=np.linalg.norm(d,axis=-1,keepdims=True); x=d[...,0]*math.cos(rot)-d[...,1]*math.sin(rot); y=d[...,0]*math.sin(rot)+d[...,1]*math.cos(rot); u=(-np.arctan2(y,x)/(2*math.pi)+.5)*w-.5; v=(np.arcsin(d[...,2])/math.pi+.5)*h-.5; i,j=np.floor(u).astype(int),np.clip(np.floor(v).astype(int),0,h-2); fu,fv=(u-i)[...,None],(v-j)[...,None]
        r.append((a[j,i%w]*(1-fu)*(1-fv)+a[j,(i+1)%w]*fu*(1-fv)+a[j+1,i%w]*(1-fu)*fv+a[j+1,(i+1)%w]*fu*fv))
    np.save(O+"jardin.npy",np.stack(r).astype(np.float16)); dit("jardin",[q.mean((0,1)).round(2) for q in r])
