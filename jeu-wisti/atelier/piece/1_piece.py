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
def coul(h): return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in(1,3,5))      # couleur de peintre (#rrvvbb) -> lumière
PECHE,CREME,BLANC,MIEL,CANARD,CORAIL,MOUTARDE,TERRE=map(coul,("#F2C39B","#F5E6C8","#FBF3E2","#D79A55","#2B7F86","#DE6350","#EBB23C","#D9703F"))
terre=mat("mur_terre",PECHE,.95); creme=mat("mur_creme",CREME,.95); blanc=mat("blanc",BLANC,.45); plafond=mat("plafond",BLANC,.95); parquet=mat("parquet",rug=.35,tex="herringbone_parquet",ech=.62,teinte=(1.75,1.55,1.30)); lin=mat("lin",(.93,.89,.80),.95,transl=.55)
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
def repeint(noms,f):      # f(rgb affiché 0..1, clarté, saturation) -> rgb affiché ; garde les détails, change la palette
    for m in bpy.data.materials:
        if m.name.split(".")[0] not in noms: continue
        b=[x for x in m.node_tree.nodes if x.type=="BSDF_PRINCIPLED"][0]; l=b.inputs["Base Color"].links
        if not l: continue
        t=l[0].from_node
        while t.type!="TEX_IMAGE": t=[k.from_node for q in t.inputs for k in q.links][0]
        i=t.image; w_,h_=i.size; a=np.empty(w_*h_*4,np.float32); i.pixels.foreach_get(a); a=a.reshape(h_,w_,4); c=a[...,:3]; ma,mi=c.max(-1),c.min(-1); a[...,:3]=np.clip(f(c,c@np.array((.3,.59,.11)),(ma-mi)/np.maximum(ma,1e-3)),0,1); n=bpy.data.images.new(i.name+"_peint",w_,h_,alpha=True); n.colorspace_settings.name=i.colorspace_settings.name; n.pixels.foreach_set(a.ravel()); n.pack(); t.image=n
af=lambda c:np.array([x*12.92 if x<.0031308 else 1.055*x**(1/2.4)-.055 for x in c]); sur=lambda l,m,c,k=.55:af(c)*(1+k*(np.clip(l/m,.35,1.9)-1))[...,None]; doux=lambda x,a,b:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def fauteuil(c,l,s_): cuir=doux(s_,.18,.26)*(1-doux(s_,.56,.64))*(1-doux(l,.38,.46)); metal=1-doux(s_,.12,.2); r_=sur(l,.42,MIEL); r_=r_*(1-cuir[...,None])+sur(l,.24,CORAIL)*cuir[...,None]; return r_*(1-metal[...,None])+sur(l,.7,BLANC)*metal[...,None]
def buffet(c,l,s_): lattes=doux(l,.36,.46)*doux(s_,.2,.3); r_=sur(l,.17,CANARD); r_=r_*(1-lattes[...,None])+sur(l,.55,coul("#E3AE66"))*lattes[...,None]; noir=(1-doux(s_,.14,.22))*(1-doux(l,.3,.4)); return r_*(1-noir[...,None])+np.array((.17,.24,.27))*noir[...,None]
def vert(c,l,s_): v=doux(c[...,1]-c[...,0],.0,.05); return c*(1-v[...,None])+(np.clip(c*np.array((1.02,1.34,.86))+np.array((.02,.05,0)),0,1))*v[...,None]
def pot(c,l,s_): t=doux(c[...,0]-c[...,2],.18,.30)*(1-doux(c[...,1]-c[...,0],-.02,.03)); return vert(c,l,s_)*(1-t[...,None])+sur(l,.47,TERRE)*t[...,None]
repeint(["mid_century_lounge_chair"],fauteuil); repeint(["modern_wooden_cabinet"],buffet); repeint(["potted_plant_01_leaves","potted_plant_02_leaves"],vert); repeint(["potted_plant_01_pot","potted_plant_02_pot"],pot)
repeint(["side_table_01"],lambda c,l,s_:sur(l,max(l.mean(),.1),CREME)); repeint(["ceramic_vase_01"],lambda c,l,s_:sur(l,.83,BLANC,.3)); repeint(["ceramic_vase_04"],lambda c,l,s_:sur(l,.82,MOUTARDE,.3)); repeint(["wicker_basket_02"],lambda c,l,s_:sur(l,max(l.mean(),.1),coul("#E0AE6C"),.8)); repeint(["hanging_picture_frame_01"],lambda c,l,s_:np.where((l<.35)[...,None],np.array(af(MIEL))*(.75+l[...,None]),c))
def coussin(x,y,z,rot):
    n=36; V=[];F=[];uv=[]
    for s in(1,-1):
        b=len(V)
        for j in range(n+1):
            for i in range(n+1):
                u,v=i/n*2-1,j/n*2-1; g=max(0,(1-u*u)*(1-v*v))**.42*.085+.004*math.sin(u*9+v*4)*(1-u*u)*(1-v*v); V.append((u*.23*(1-.07*(1-v*v)*abs(u)),v*.23*(1-.07*(1-u*u)*abs(v)),s*g)); uv.append((u*.5+.5,v*.5+.5))
        for j in range(n):
            for i in range(n): a=b+j*(n+1)+i; q=(a,a+1,a+n+2,a+n+1); F.append(q if s>0 else q[::-1])
    m=mat("raye",(.9,.9,.85),.95); nt=m.node_tree; c=nt.nodes.new("ShaderNodeTexCoord"); sp=nt.nodes.new("ShaderNodeSeparateXYZ"); mu=nt.nodes.new("ShaderNodeMath"); mu.operation="MULTIPLY"; mu.inputs[1].default_value=4.5; fr=nt.nodes.new("ShaderNodeMath"); fr.operation="FRACT"; gt=nt.nodes.new("ShaderNodeMath"); gt.operation="LESS_THAN"; gt.inputs[1].default_value=.5; mx=nt.nodes.new("ShaderNodeMix"); mx.data_type="RGBA"; mx.inputs[6].default_value=(*CREME,1); mx.inputs[7].default_value=(*MOUTARDE,1)
    l=nt.links; l.new(c.outputs["UV"],sp.inputs[0]); l.new(sp.outputs[0],mu.inputs[0]); l.new(mu.outputs[0],fr.inputs[0]); l.new(fr.outputs[0],gt.inputs[0]); l.new(gt.outputs[0],mx.inputs[0]); l.new(mx.outputs[2],nt.nodes["Principled BSDF"].inputs["Base Color"])
    o=objet("Coussin",V,F,m,uv); [setattr(p,"use_smooth",True) for p in o.data.polygons]; o.location=(x,y,z); o.rotation_euler=Euler([math.radians(a) for a in rot]); return o
coussin(-.36,1.70,.215,(69,0,7))
# le tableau : un dessin de Wisti fait à la main (dessin_wisti.py), rien d'emprunté
for o in cad:
    for i,m in enumerate(o.data.materials):
        if m and("artwork" in m.name or "glass" in m.name):
            t=bpy.data.materials.get("tableau") or mat("tableau",(.8,.7,.55),.9); o.data.materials[i]=t; n=t.node_tree.nodes
            if "dessin_wisti" not in bpy.data.images: im=bpy.data.images.load(W+"dessin_wisti.png"); im.name="dessin_wisti"
            if not any(q.type=="TEX_IMAGE" for q in n):
                g=n.new("ShaderNodeTexCoord"); mp=n.new("ShaderNodeMapping"); mp.inputs["Location"].default_value=(1.80-.00,0,-.93+.0); mp.inputs["Rotation"].default_value=(0,0,0); ti=n.new("ShaderNodeTexImage"); ti.image=bpy.data.images["dessin_wisti"]; se=n.new("ShaderNodeSeparateXYZ"); cb=n.new("ShaderNodeCombineXYZ"); l=t.node_tree.links; ge=n.new("ShaderNodeNewGeometry"); l.new(ge.outputs["Position"],se.inputs[0])
                for k,(ax,o0,ta) in enumerate((("X",1.45-.36,.72),("Z",1.38-.50,1.0))): u1=n.new("ShaderNodeMath"); u1.operation="SUBTRACT"; u1.inputs[1].default_value=o0; u2=n.new("ShaderNodeMath"); u2.operation="DIVIDE"; u2.inputs[1].default_value=ta; l.new(se.outputs[ax],u1.inputs[0]); l.new(u1.outputs[0],u2.inputs[0]); l.new(u2.outputs[0],cb.inputs[k])
                l.new(cb.outputs[0],ti.inputs[0]); l.new(ti.outputs[0],n["Principled BSDF"].inputs["Base Color"])
# tapis (pour la lumière renvoyée seulement ; le jeu dessine le vrai)
tap=objet("Tapis",[(-.90,-.74,.012),(.90,-.74,.012),(.90,.78,.012),(-.90,.78,.012)],[(0,1,2,3)],mat("tapis",(.66,.47,.33),1.),[(0,0),(1,0),(1,1),(0,1)])
# ---------- les lampes, éteintes à cette heure-ci : un lampadaire derrière le fauteuil, une boule sur le buffet, une lanterne par terre, une guirlande au mur
def tourne(nom,profil,m,x=0,y=0,z=0,n=28):      # objet tourné : profil (rayon, hauteur)
    V=[(x+r*math.cos(a*2*math.pi/n),y+r*math.sin(a*2*math.pi/n),z+h_) for r,h_ in profil for a in range(n)]; F=[(k*n+a,k*n+(a+1)%n,(k+1)*n+(a+1)%n,(k+1)*n+a) for k in range(len(profil)-1) for a in range(n)]; o=objet(nom,V,F,m); [setattr(p_,"use_smooth",True) for p_ in o.data.polygons]; return o
def luit(nom,coul,force):       # matière qui éclaire l'image sans éclairer la pièce : les vraies sources sont à part, bien plus nettes
    m=mat(nom,tuple(min(1,c) for c in coul),.9); b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value=(*coul,1); b.inputs["Emission Strength"].default_value=force; return m
CHAUD=(1.0,.52,.20); AMBRE=(1.0,.44,.14); laiton=bpy.data.materials["laiton"]; noirci=mat("noirci",(.035,.030,.028),.45)
abat=luit("abatjour",(1.0,.80,.52),.35); bulbe=luit("ampoule",(1.0,.72,.36),1.6); LAMPE=Vector((2.05,.86,1.36)); lx_,ly_=LAMPE[:2]
tourne("Lampadaire_pied",[(0,.0),(.15,.0),(.15,.018),(.02,.03),(.011,.05),(.011,1.30),(0,1.30)],noirci,lx_,ly_); tourne("Lampadaire_abat",[(.21,1.22),(.182,1.37),(.155,1.52)],abat,lx_,ly_); tourne("Lampadaire_dedans",[(.152,1.52),(.179,1.37),(.207,1.22)],abat,lx_,ly_)
bx,by,bz=2.24,1.72,.545; tourne("Boule_pied",[(0,0),(.055,0),(.055,.02),(.02,.035),(.02,.05)],laiton,bx,by,bz); tourne("Boule_verre",[(.0,.045)]+[(.088*math.sin(a/12*math.pi),.133-.088*math.cos(a/12*math.pi)) for a in range(1,12)]+[(0,.221)],luit("verre",(1.0,.86,.66),.5),bx,by,bz)
fx,fy=-.52,1.28; [boite("Lanterne_m%d"%k,(fx+sx*.062-.006,fy+sy*.062-.006,.012),(fx+sx*.062+.006,fy+sy*.062+.006,.205),noirci) for k,(sx,sy) in enumerate(((-1,-1),(-1,1),(1,-1),(1,1)))]
boite("Lanterne_bas",(fx-.074,fy-.074,0),(fx+.074,fy+.074,.014),noirci); tourne("Lanterne_toit",[(.108,.205),(.030,.262),(.016,.275),(0,.278)],noirci,fx,fy,n=4); tourne("Lanterne_bougie",[(0,.014),(.030,.014),(.030,.095),(0,.095)],luit("cire",(1.0,.86,.66),.3),fx,fy,n=16); tourne("Lanterne_flamme",[(0,.100),(.008,.110),(.0055,.128),(0,.146)],luit("flamme",(1.0,.72,.30),3.),fx,fy,n=10)
def balle(nom,x,y,z,r_,m,n=14,e=(1,1,1)): return tourne(nom,[(r_*math.sin(a/n*math.pi)*e[0],-r_*math.cos(a/n*math.pi)*e[2]) for a in range(n+1)],m,x,y,z,n=2*n)
uni=lambda nom,h:bpy.data.materials.get("uni_"+nom) or mat("uni_"+nom,coul(h),.85)
def tube(nom,q,r_,m):
    c_=bpy.data.curves.new(nom,"CURVE"); c_.dimensions="3D"; c_.bevel_depth=r_; c_.bevel_resolution=1; s_=c_.splines.new("POLY"); s_.points.add(len(q)-1); [setattr(p_,"co",(*v,1)) for p_,v in zip(s_.points,q)]; o=bpy.data.objects.new(nom,c_); col.objects.link(o); d_=bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o); o=bpy.data.objects.new(nom,d_); d_.materials.append(m); col.objects.link(o); return o
import random; hz=random.Random(4)
for k,(x,y,z,r_,c_) in enumerate(((-2.085,.545,.650,.062,"#DE6350"),(-1.995,.545,.645,.056,"#2B7F86"),(-2.045,.470,.655,.058,"#F0B93E"))):      # les pelotes dans le panier
    balle("Pelote%d"%k,x,y,z,r_,uni("pelote%d"%k,c_))
    for j in range(9): u=Vector((hz.gauss(0,1),hz.gauss(0,1),hz.gauss(0,1))).normalized(); v_=u.orthogonal().normalized(); w_=u.cross(v_); d_=hz.uniform(-.45,.45); tube("Brin%d_%d"%(k,j),[Vector((x,y,z))+(u*d_+(v_*math.cos(a/20*2*math.pi)+w_*math.sin(a/20*2*math.pi))*math.sqrt(1-d_*d_))*(r_*1.012) for a in range(21)],.0028,uni("pelote%d"%k,c_))
z_=.557
for k,(l_,p_,h_,a_,c_) in enumerate(((.225,.160,.030,3,"#DE6350"),(.210,.150,.024,-5,"#F5E6C8"),(.195,.145,.034,4,"#2F5D8A"),(.170,.125,.022,-9,"#EBB23C"))):      # les livres
    o=boite("Livre%d"%k,(-l_/2,-p_/2,0),(l_/2,p_/2,h_),uni("livre%d"%k,c_)); i=boite("Pages%d"%k,(-l_/2+.004,-p_/2-.0006,.004),(l_/2+.0006,p_/2+.0006,h_-.004),uni("pages","#FBF3E2"))
    for q in(o,i): q.data.transform(Matrix.Translation((.625,1.70,z_))@Matrix.Rotation(math.radians(a_),4,"Z"))
    z_+=h_
for k in range(9):      # un bouquet de boules jaunes dans le grand vase
    a_=k*2.4; e_=.035+.10*((k*7)%9)/9; h_=.98+.20*((k*5)%9)/9; q=[Vector((.86+e_*math.cos(a_)*t*t,1.68+e_*.6*math.sin(a_)*t*t,.74+(h_-.74)*t)) for t in(0,.25,.5,.75,1)]; tube("Tige%d"%k,q,.0022,uni("tige","#7E9A4A")); balle("Fleur%d"%k,*q[-1],.021+.005*(k%3),uni("fleur","#F4C531"),n=8)
gx,gy=.21,1.70; tourne("Gamelle",[(0,.002),(.082,.0),(.086,.006),(.070,.052),(.066,.054),(.058,.030),(0,.026)],uni("gamelle","#FBF3E2"),gx,gy); balle("Croquettes",gx,gy,.030,.055,uni("croquettes","#A5642F"),n=8,e=(1,1,.28))
for k in range(26): a_=k*2.39996; r_=.049*math.sqrt((k+.5)/26); balle("Croquette%d"%k,gx+r_*math.cos(a_),gy+r_*math.sin(a_),.044-.10*r_*r_/.05,.0075,uni("croquettes2",("#C07A3C")),n=4,e=(1,1,.7))
t_=bpy.data.curves.new("nom","FONT"); t_.body="Wisti"; t_.size=.034; t_.align_x="CENTER"; t_.extrude=.0004; o=bpy.data.objects.new("nom",t_); col.objects.link(o); d_=bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o)
for v in d_.vertices: x,y,z=v.co; r_=.0868-.0163*(y+.016)/.045; v.co=(gx+(r_+z)*math.sin(x/.078),gy-(r_+z)*math.cos(x/.078),.0145+y)      # le nom, enroulé autour de la gamelle
o=bpy.data.objects.new("Gamelle_nom",d_); d_.materials.clear(); d_.materials.append(uni("nom","#2B7F86")); col.objects.link(o)
def guirlande(nom,A,B,creux,k):     # un fil qui pend, une petite ampoule tous les 15 cm
    A,B=Vector(A),Vector(B); q=[A.lerp(B,t/60)-Vector((0,0,creux*4*(t/60)*(1-t/60))) for t in range(61)]
    c_=bpy.data.curves.new(nom+"_fil","CURVE"); c_.dimensions="3D"; c_.bevel_depth=.0022; c_.bevel_resolution=1; s_=c_.splines.new("POLY"); s_.points.add(60); [setattr(s_.points[t],"co",(*q[t],1)) for t in range(61)]; o=bpy.data.objects.new(nom+"_fil",c_); col.objects.link(o); d_=bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o); o=bpy.data.objects.new(nom+"_fil",d_); d_.materials.append(noirci); col.objects.link(o)
    r=[]
    for n_ in range(k): t=(n_+.5)/k*60; p_=q[int(t)].lerp(q[min(60,int(t)+1)],t%1); tourne(nom+"_b%d"%n_,[(0,-.052),(.011,-.044),(.0145,-.032),(.010,-.016),(.006,-.008),(.006,.002)],bulbe,*p_,n=10); r.append(p_-Vector((0,0,.032)))
    return r
AMPOULES=guirlande("Guirlande1",(-1.98,1.86,2.30),(.12,1.86,2.28),.34,13)+guirlande("Guirlande2",(.15,1.97,1.44),(1.03,1.97,1.32),.33,8)
# ---------- lumière : la fin de l'après-midi. Le soleil entre bas par la porte et traverse la pièce vers nous ; le ciel bleu fait le reste.
w=bpy.data.worlds.new("Ciel"); sc.world=w; w.use_nodes=True; b_=w.node_tree.nodes["Background"]; b_.inputs[0].default_value=(.40,.62,1.0,1); b_.inputs[1].default_value=1.6
SOLEIL=Vector((.52,-1.0,-.60)).normalized(); sl=bpy.data.lights.new("Soleil","SUN"); sl.energy=9.; sl.angle=math.radians(.9); sl.color=(1.0,.74,.42); so=bpy.data.objects.new("Soleil",sl); so.rotation_euler=SOLEIL.to_track_quat("-Z","Y").to_euler(); col.objects.link(so)
for nom,loc,rot,tx,ty,en,co_ in(("Portail_g",(X0+.02,(FG[0]+FG[1])/2,1.45),(0,math.radians(-90),0),1.4,1.5,14.,(.62,.80,1)),("Portail_f",(m_,Y1-.03,1.09),(math.radians(-90),0,0),1.44,2.1,14.,(.66,.82,1)),("Couloir",(-.4,Y0+.1,1.5),(math.radians(90),0,0),2.0,1.8,9.,(1,.86,.70))):
    a=bpy.data.lights.new(nom,"AREA"); a.shape="RECTANGLE"; a.size,a.size_y=tx,ty; a.energy=en; a.color=co_; q=bpy.data.objects.new(nom,a); q.location=loc; q.rotation_euler=rot; q.visible_camera=False; col.objects.link(q)
sc.render.engine="CYCLES"; sc.cycles.device="CPU"; sc.cycles.use_denoising=True; sc.cycles.max_bounces=8; sc.cycles.sample_clamp_indirect=8; sc.view_settings.view_transform="AgX"; sc.view_settings.look="AgX - Medium High Contrast"
a=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
if not a: bpy.ops.wm.save_as_mainfile(filepath=O+"piece.blend")
if a and a[0]=="apercu":
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.12,location=(0,0,.17),scale=(1,1.1,1.45)); c1=bpy.context.object; bpy.ops.mesh.primitive_uv_sphere_add(radius=.075,location=(0,-.03,.41)); c2=bpy.context.object
    for o in(c1,c2): o.data.materials.append(mat("noir",(.012,.011,.012),.45))
    la,ta,re=map(float,a[2:5]); cam=bpy.data.cameras.new("c"); cam.sensor_fit="VERTICAL"; cam.angle=math.radians(30); co=bpy.data.objects.new("c",cam); col.objects.link(co); sc.camera=co; v=Vector((0,0,.24)); d=Vector((math.sin(la)*math.cos(ta),-math.cos(la)*math.cos(ta),math.sin(ta))); co.location=v+d*re; co.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.dof.use_dof=True; cam.dof.focus_distance=re-.05; cam.dof.aperture_fstop=.55*float(os.environ.get("FLOU","1"))
    r=sc.render; r.resolution_x,r.resolution_y=map(int,os.environ.get("TAILLE","405x720").split("x")); sc.cycles.samples=int(os.environ.get("ECH","40")); r.filepath=a[1]; bpy.ops.render.render(write_still=True)
