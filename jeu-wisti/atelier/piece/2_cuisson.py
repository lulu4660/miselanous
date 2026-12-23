# Cuisson de la lumière du salon (Cycles). blender -b out/piece.blend --python 2_cuisson.py -- coque|meubles|sol|pano|jardin [échantillons]
import bpy,bmesh,math,os,sys,time,numpy as np; from mathutils import Vector
W=os.path.dirname(os.path.abspath(__file__))+"/"; O=W+"../out/cuit/"; os.makedirs(O,exist_ok=True); A=sys.argv[sys.argv.index("--")+1:]; quoi=A[0]; N=int(A[1]) if len(A)>1 else 64; T=int(os.environ.get("CUIT","2048"))
sc=bpy.context.scene; sc.cycles.samples=N; sc.cycles.use_adaptive_sampling=True; sc.cycles.adaptive_threshold=.02; sc.cycles.use_denoising=True; sc.cycles.sample_clamp_indirect=2.5; ob=bpy.data.objects; t0=time.time()
def ecrit(im,nom): a=np.empty(im.size[0]*im.size[1]*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(im.size[1],im.size[0],4)[::-1]; np.save(O+nom+".npy",a.astype(np.float16)); print("CUIT",nom,a.shape,"max",a[...,:3].max(),"moy",a[...,:3].mean(),round(time.time()-t0),"s",flush=True)
def image(nom,t,m):       # image flottante branchée (active) dans toutes les matières de m
    im=bpy.data.images.new(nom,t,t,float_buffer=True,alpha=True); im.colorspace_settings.name="Non-Color"
    for x in m:
        n=x.node_tree.nodes; q=n.new("ShaderNodeTexImage"); q.image=im; q.name="CUISSON"
        for y in n: y.select=False
        q.select=True; n.active=q
    return im
def seul(o): bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
if quoi=="decor":         # murs, menuiseries et meubles : lumière gardée à chaque point du modèle, matières réunies dans une seule image
    CELLES=["modern_wooden_cabinet","ceramic_vase_01","ceramic_vase_04","potted_plant_02_pot","potted_plant_02_leaves","potted_plant_01_leaves","potted_plant_01_pot","mid_century_lounge_chair","side_table_01","wicker_basket_02","hanging_picture_frame_01","tableau","raye","lin","unis"]; UNIS=["blanc","laiton","noirci","lueur"]; LUIT=("abatjour","verre","ampoule","cire","flamme"); C=512; AT=np.zeros((4*C,4*C,4),np.float32); AT[...,3]=1
    def pix(im,t):
        w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4); k=max(1,w//t); return a[:h//k*k,:w//k*k].reshape(h//k,k,w//k,k,4).mean((1,3))
    def case(m):
        n=m.name.split(".")[0]
        for x in("_glass","_artwork"): n="tableau" if n.endswith(x) else n
        return CELLES.index("unis" if n in UNIS or n in LUIT else n)
    def source(m,e):
        b=[x for x in m.node_tree.nodes if x.type=="BSDF_PRINCIPLED"][0]; l=b.inputs[e].links; vus=set(); f=[l[0].from_node] if l else []
        while f:
            x=f.pop()
            if x.type=="TEX_IMAGE": return x.image
            if x in vus: continue
            vus.add(x); f+=[k.from_node for q in x.inputs for k in q.links]
    y,x=np.mgrid[0:C,0:C]/(C-1.)
    lin_=pix(bpy.data.images.load(W+"../out/ph/rough_linen/Diffuse.jpg"),C)[...,:3]; g=lin_.mean(-1); g=g/g.mean(); g=np.tile(g[::2,::2],(2,2))[:C,:C]
    plein={"raye":np.where(((x*4.5)%1<.5)[...,None],(.80,.78,.70),(.33,.48,.23))*(g**1.2)[...,None],"lin":np.array((.90,.85,.76))*(g**.7)[...,None],"unis":np.array(((.86,.83,.77),(.45,.30,.14),(.035,.030,.028),(1,1,1)))[(x*3.999).astype(int)]}
    L=[o for o in ob if o.type=="MESH" and o.name not in("Sol","Tapis","Plafond","Mur_avant")]; vues=set(); murs=[]; reste=[]
    for o in L:
        bpy.context.view_layer.objects.active=o; o.select_set(True)
        with bpy.context.temp_override(object=o,active_object=o):
            for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
        me=o.data
        if o.name.startswith("Mur_"):       # quadrillage fin en bas, large en haut (hors champ)
            b=bmesh.new(); b.from_mesh(me)
            for ax,a0,a1 in((0,-2.4,2.4),(1,-2.6,2.0),(2,0,2.6)):
                p=list(np.arange(a0+.06,a1,.06)) if ax<2 else list(np.arange(.03,1.75,.06))+[1.95,2.2,2.4]
                for q in p: co=[0,0,0]; co[ax]=q; no=[0,0,0]; no[ax]=1; bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],plane_co=co,plane_no=no)
            b.to_mesh(me); b.free(); murs.append(o); u=me.uv_layers[0]; u.name="Atlas"
            t=(1.0,.60,.42) if o.name=="Mur_fond" else (1.15,1.06,.94); k=me.color_attributes.new("Teinte","FLOAT_COLOR","POINT"); k.data.foreach_set("color",np.tile((*t,1),len(me.vertices)).astype(np.float32)); continue
        reste.append(o)
        if len(me.polygons)==6:              # petites planches : points tous les 12 cm pour porter la lumière
            b=bmesh.new(); b.from_mesh(me)
            for _ in range(6):
                e=[q for q in b.edges if q.calc_length()>.12]
                if e: bmesh.ops.subdivide_edges(b,edges=e,cuts=1,use_grid_fill=True)
            b.to_mesh(me); b.free()
        n=len(me.loops); uv=np.zeros(n*2,np.float32)
        if me.uv_layers: me.uv_layers[0].data.foreach_get("uv",uv)
        uv=uv.reshape(-1,2); mi=np.empty(len(me.polygons),int); me.polygons.foreach_get("material_index",mi); tot=np.empty(len(me.polygons),int); me.polygons.foreach_get("loop_total",tot); mi=np.repeat(mi,tot); vi=np.empty(n,int); me.loops.foreach_get("vertex_index",vi); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get("co",co); co=co.reshape(-1,3)
        for s_,m in enumerate(me.materials):
            q=mi==s_
            if not q.any(): continue
            k=case(m); nom=CELLES[k]; cx,cy=k%4*C,k//4*C
            if nom=="tableau": uv[q]=np.stack([(co[vi[q],0]-1.09)/.72,(co[vi[q],2]-.88)/1.0],1)
            if nom=="lin": uv[q]=np.stack([np.abs((co[vi[q],0]*2.2)%2-1),co[vi[q],2]/2.4],1)
            if nom=="unis": n_=m.name.split(".")[0]; uv[q]=((UNIS.index(n_ if n_ in UNIS else "lueur")+.5)/4,.5)
            bas=np.floor(uv[q].min(0)+1e-4) if nom not in("tableau","lin","unis") else 0; r=uv[q]-bas; print("CUIT case",k,nom,"uv max",r.max(0).round(2)) if r.max()>1.02 else None
            uv[q]=(np.clip(r,0,1)*(C-12)+6+np.array((cx,cy)))/(4*C)
            if nom in vues: continue
            vues.add(nom)
            if nom in plein: a=np.dstack([plein[nom],np.ones((C,C))])
            else:
                a=np.ones((C,C,4),np.float32); i=bpy.data.images["arches"] if nom=="tableau" else source(m,"Base Color"); a_=pix(i,C)[...,:3]
                if a_.shape[0]<C: a_=np.repeat(np.repeat(a_,C//a_.shape[0],0),C//a_.shape[1],1)
                if i.colorspace_settings.name=="sRGB" and not i.is_float: a_=np.where(a_<.04045,a_/12.92,((a_+.055)/1.055)**2.4) if nom!="tableau" else a_
                a[...,:3]=a_; al=source(m,"Alpha") if "leaves" in nom else None
                if al is not None: z=pix(al,C); a[...,3]=z[...,3] if al==i else z[...,0]
            j=(np.arange(C)*C/(C-12.)-6*C/(C-12.)).clip(0,C-1).astype(int); AT[cy:cy+C,cx:cx+C]=a[j][:,j]      # marge autour de chaque case
        while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name="Atlas").data.foreach_set("uv",uv.ravel())
    np.save(O+"atlas.npy",AT[::-1]); print("CUIT atlas",len(vues),round(time.time()-t0),"s",flush=True)
    def reunit(l,nom):
        bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in l]; bpy.context.view_layer.objects.active=l[0]; bpy.ops.object.join() if len(l)>1 else None; o=bpy.context.view_layer.objects.active; o.name=nom; return o
    f=[]
    for o in list(reste):                    # les feuilles à part : elles sont découpées
        s_=[i for i,m in enumerate(o.data.materials) if "leaves" in m.name]
        if s_ and len(o.data.materials)==1: f.append(o); reste.remove(o)
        elif s_: print("CUIT ! feuilles mêlées",o.name)
    G=[reunit(murs,"Murs"),reunit(reste,"Meubles"),reunit(f,"Feuilles")]
    for o in G:
        for m in o.data.materials:
            for x in list(m.node_tree.links):
                if x.to_socket.name=="Alpha" and x.to_node.type=="BSDF_PRINCIPLED": q=x.to_node; m.node_tree.links.remove(x); q.inputs["Alpha"].default_value=1
        # chaque face est mesurée sur un double un peu rétréci et décollé : ses coins ne sont plus enfouis dans les objets voisins
        me=o.data; me.calc_loop_triangles(); nl,nv=len(me.loops),len(me.vertices); g=lambda c,k,n,t=np.float32:(lambda a:(c.foreach_get(k,a),a)[1])(np.empty(n,t)); co=g(me.vertices,"co",nv*3).reshape(-1,3); vi=g(me.loops,"vertex_index",nl,np.int32); ls,lt=g(me.polygons,"loop_start",len(me.polygons),np.int32),g(me.polygons,"loop_total",len(me.polygons),np.int32); fi=np.repeat(np.arange(len(ls)),lt); no=g(me.polygons,"normal",len(ls)*3).reshape(-1,3); mi=g(me.polygons,"material_index",len(ls),np.int32); nc=g(me.corner_normals,"vector",nl*3).reshape(-1,3)
        P=co[vi]; ce=np.stack([np.bincount(fi,P[:,k])/lt for k in range(3)],1); Q=P+(ce[fi]-P)*.22+no[fi]*.0012; d=bpy.data.meshes.new("double"); d.from_pydata([],[],[]); d.vertices.add(nl); d.vertices.foreach_set("co",Q.astype(np.float32).ravel()); d.loops.add(nl); d.loops.foreach_set("vertex_index",np.arange(nl,dtype=np.int32)); d.polygons.add(len(ls)); d.polygons.foreach_set("loop_start",ls); d.polygons.foreach_set("material_index",mi); d.update(calc_edges=True)
        for m in me.materials: d.materials.append(m)
        d.uv_layers.new(name="Atlas").data.foreach_set("uv",g(me.uv_layers["Atlas"].data,"uv",nl*2)); q=bpy.data.objects.new("double",d); col=sc.collection; col.objects.link(q); q.visible_diffuse=q.visible_shadow=q.visible_glossy=q.visible_transmission=False; q.matrix_world=o.matrix_world
        c=d.color_attributes.new("Lum","FLOAT_COLOR","POINT"); d.color_attributes.active_color=c; seul(q); b=sc.render.bake; b.target="VERTEX_COLORS"; b.use_pass_color=False; b.use_pass_direct=b.use_pass_indirect=True; bpy.ops.object.bake(type="DIFFUSE")
        a=g(d.color_attributes["Lum"].data,"color",nl*4).reshape(-1,4)[:,:3]
        cle=np.unique(np.hstack([vi[:,None],np.round(nc*6).astype(np.int32)]),axis=0,return_inverse=True)[1].ravel(); w=np.bincount(cle); a=np.stack([np.bincount(cle,a[:,k])/w for k in range(3)],1)[cle]      # adouci entre faces voisines lisses
        # le grain du calcul s'efface entre points voisins de même orientation : large sur les murs, serré sur les meubles
        from mathutils.kdtree import KDTree
        rayon=.10 if o.name=="Murs" else .035; k0=np.unique(cle,return_index=True)[1]; kd=KDTree(len(k0)); [kd.insert(P[i],k_) for k_,i in enumerate(k0)]; kd.balance(); al,nl_=a[k0],nc[k0]; no_=nl_/np.maximum(np.linalg.norm(nl_,axis=1,keepdims=True),1e-6); ad=al.copy()
        for k_,i in enumerate(k0):
            v_=kd.find_n(P[i],28); j_=np.fromiter((q_[1] for q_ in v_),int,len(v_)); r_=np.fromiter((q_[2] for q_ in v_),float,len(v_)); p_=np.exp(-(r_/rayon)**2*2)*(np.clip(no_[j_]@no_[k_],0,1)**6)+1e-9; m_=np.sum(al[j_]*p_[:,None],0)/p_.sum(); ad[k_]=m_
        a=ad[cle]
        if o.name=="Feuilles":       # une feuille ne reste jamais noire : elle laisse passer la clarté de ses voisines
            y=a.mean(1); ok=np.nonzero(y>.08)[0][::7]; kd=KDTree(len(ok)); [kd.insert(P[i],k_) for k_,i in enumerate(ok)]; kd.balance(); bas_=np.nonzero(y<.30)[0]; vo=np.array([a[ok[[n_[1] for n_ in kd.find_n(P[i],24)]]].mean(0) for i in bas_]); a[bas_]=np.maximum(a[bas_],vo*.55)
        print("CUIT",o.name,nl,"coins",len(ls),"faces, lumière",np.percentile(a.mean(1),[5,50,95,99.5]).round(3),round(time.time()-t0),"s",flush=True)
        if "Teinte" in me.color_attributes: a=a*g(me.color_attributes["Teinte"].data,"color",nv*4).reshape(-1,4)[vi][:,:3]
        mf=g(me.polygons,"material_index",len(ls),np.int32)[fi]      # abat-jour, ampoules et flammes : leur propre lueur, plus vive au milieu
        for k_,m in enumerate(me.materials):
            if m.name.split(".")[0] in LUIT: b_=m.node_tree.nodes["Principled BSDF"]; q_=mf==k_; f_=np.exp(-((P[q_,2]-1.36)/.13)**2)*.75+.25 if m.name.startswith("abat") else 1.; a[q_]=np.array(b_.inputs["Emission Color"].default_value[:3])*b_.inputs["Emission Strength"].default_value*np.reshape(f_,(-1,1))
        while me.color_attributes: me.color_attributes.remove(me.color_attributes[0])
        c=me.color_attributes.new("Lum","FLOAT_COLOR","CORNER"); c.data.foreach_set("color",np.hstack([np.sqrt(np.clip(a/8,0,1)),np.ones((nl,1),np.float32)]).ravel().astype(np.float32)); me.color_attributes.active_color=c; me.color_attributes.render_color_index=0
        bpy.data.objects.remove(q); me.materials.clear(); me.materials.append(bpy.data.materials.new(o.name)); me.polygons.foreach_set("material_index",np.zeros(len(ls),np.int32)); me.update()
    # ce qui découpe le soleil : version légère, jamais dessinée
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in G]; bpy.ops.export_scene.gltf(filepath=O+"decor.glb",use_selection=True,export_yup=True,export_normals=False,export_vertex_color="ACTIVE",export_all_vertex_colors=False); print("CUIT glb",os.path.getsize(O+"decor.glb")//1024,"Ko")
elif quoi=="ombres":      # ce qui découpe le soleil : version légère, jamais dessinée
    L=[o for o in ob if o.type=="MESH" and o.name.startswith(("Mur_fond","Mur_gauche","Porte","Fenetre","Rideau","Coussin"))]
    for o in L:
        if len(o.data.polygons)>500: d=o.modifiers.new("d","DECIMATE"); d.ratio=.12
        o.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active=L[0]
    for o in L:
        with bpy.context.temp_override(object=o,active_object=o): [bpy.ops.object.modifier_apply(modifier=m.name) for m in list(o.modifiers)]
    bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name="Ombres"
    while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
    bpy.ops.export_scene.gltf(filepath=O+"ombres.glb",use_selection=True,export_yup=True,export_normals=False,export_materials="NONE"); print("CUIT ombres",len(o.data.polygons),os.path.getsize(O+"ombres.glb")//1024,"Ko")
elif quoi=="sol":         # sol et tapis : lumière sans la couleur ; le soleil direct est retiré, le jeu l'ajoute avec l'ombre du chat
    sol,tap,so,la=ob["Sol"],ob["Tapis"],ob["Soleil"],ob["Lampe"]; autres=[o for o in ob if o.type=="LIGHT" and o not in(so,la)]; fond=sc.world.node_tree.nodes["Background"].inputs[1]; ciel=fond.default_value
    def allume(s,l,a): so.hide_render=not s; la.hide_render=not l; fond.default_value=ciel if a else 0; [setattr(o,"hide_render",not a) for o in autres]
    for o,t in((sol,320),(tap,200)):
        u_=o.data.uv_layers.new(name="Cuit"); o.data.uv_layers.active=u_; c_=np.array([o.data.vertices[l.vertex_index].co[:2] for l in o.data.loops]); u_.data.foreach_set("uv",((c_-c_.min(0))/np.ptp(c_,0)).astype(np.float32).ravel())      # toute la surface dans l'image
        im=image(o.name,t,[o.data.materials[0]]); som=0; b=sc.render.bake; b.use_pass_color=False; b.margin=2
        if o is sol: tap.hide_render=False
        for d,i,s,l in((False,True,True,True),(True,False,False,False)): b.use_pass_direct,b.use_pass_indirect=d,i; allume(s,l,True); seul(o); bpy.ops.object.bake(type="DIFFUSE"); a=np.empty(t*t*4,np.float32); im.pixels.foreach_get(a); som=som+a
        im.pixels.foreach_set(som); ecrit(im,o.name.lower()); allume(False,True,False); b.use_pass_direct,b.use_pass_indirect=True,False; seul(o); bpy.ops.object.bake(type="DIFFUSE"); ecrit(im,o.name.lower()+"_lampe"); allume(True,True,True)      # la lampe seule : le jeu y ajoute l'ombre du chat
elif quoi=="pano":        # ce que voit Wisti autour de lui : éclaire son poil et se reflète dans ses yeux
    c=bpy.data.cameras.new("c"); c.type="PANO"; c.panorama_type="EQUIRECTANGULAR"; o=bpy.data.objects.new("c",c); sc.collection.objects.link(o); o.location=(0,0,.36); o.rotation_euler=(math.radians(90),0,math.radians(180)); sc.camera=o; r=sc.render; r.resolution_x,r.resolution_y=1024,512; r.image_settings.file_format="HDR"; r.filepath=O+"pano.hdr"; bpy.ops.render.render(write_still=True); ecrit(bpy.data.images.load(r.filepath),"pano"); print("CUIT pano",round(time.time()-t0),"s")
elif quoi=="jardin":      # le jardin vu par la porte et la fenêtre, projeté sur deux plans dehors
    im=[i for i in bpy.data.images if "studio_garden" in i.name][0]; w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,4)[...,:3]; nt=sc.world.node_tree; rot=[n for n in nt.nodes if n.type=="MAPPING"][0].inputs["Rotation"].default_value[2]; f=nt.nodes["Background"].inputs[1].default_value; C=np.array((0,0,.45)); r=[]
    for P,U,V in(((-4.4,4.6,3.6),(6.4,0,0),(0,0,-4.2)),((-4.6,-5.0,3.6),(0,6.4,0),(0,0,-4.2))):
        s,t=np.meshgrid((np.arange(768)+.5)/768,(np.arange(512)+.5)/512); d=np.array(P)+s[...,None]*np.array(U)+t[...,None]*np.array(V)-C; d/=np.linalg.norm(d,axis=-1,keepdims=True); x=d[...,0]*math.cos(rot)-d[...,1]*math.sin(rot); y=d[...,0]*math.sin(rot)+d[...,1]*math.cos(rot); u=(-np.arctan2(y,x)/(2*math.pi)+.5)*w-.5; v=(np.arcsin(d[...,2])/math.pi+.5)*h-.5; i,j=np.floor(u).astype(int),np.clip(np.floor(v).astype(int),0,h-2); fu,fv=(u-i)[...,None],(v-j)[...,None]
        r.append((a[j,i%w]*(1-fu)*(1-fv)+a[j,(i+1)%w]*fu*(1-fv)+a[j+1,i%w]*(1-fu)*fv+a[j+1,(i+1)%w]*fu*fv))
    yy,xx=np.mgrid[0:512,0:768]; hz=np.random.default_rng(5)
    for q_ in range(2):       # la nuit bleue, et les lumières des voisins au loin, floues
        g_=r[q_].mean(-1,keepdims=True); r[q_]=(g_+(r[q_]-g_)*.35)*np.array((.10,.26,.62))*f*.55
        for _ in range(26):
            cx,cy,ra=hz.uniform(0,768),hz.normal(250,52),hz.uniform(5,13); c_=np.array([(1,.52,.18),(1,.62,.30),(1,.40,.12),(.20,.75,.95),(1,.30,.38)][hz.choice(5,p=(.34,.26,.16,.16,.08))]); d_=np.hypot(xx-cx,yy-cy); r[q_]+=(np.clip(ra-d_,0,1.5)/1.5*(.72+.28*(d_/ra).clip(0,1)**4)+.10*np.exp(-(d_/(ra*2.6))**2))[...,None]*c_*hz.uniform(.35,1.5)
    np.save(O+"jardin.npy",np.concatenate(r,0).astype(np.float16)); print("CUIT jardin",[q.mean() for q in r])
