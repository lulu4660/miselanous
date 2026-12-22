# Écrit les animations de postures.py dans le squelette de Blender.
import bpy,numpy as np,sys,os
from mathutils import Vector,Matrix
R_=os.path.dirname(os.path.abspath(__file__))+"/"; sys.path.insert(0,R_); import postures as po
bpy.ops.wm.open_mainfile(filepath=R_+"out/2_rig.blend"); sc=bpy.context.scene; ao=bpy.data.objects["Squelette"]; U=.1; FPS=30; sc.render.fps=FPS
OS={b.name:(b.parent.name if b.parent else None,b.matrix_local.copy(),b.head_local.copy()) for b in ao.data.bones}
po.charge({b.name:(b.parent.name if b.parent else None,b.head_local/U,b.tail_local/U) for b in ao.data.bones})
def cle(o,f,derniers):
    PM={}
    for b,(p,M,h) in OS.items():
        T=Matrix.Translation(Vector(o.H[b])*U)@Matrix(o.R[b].tolist()).to_4x4()@Matrix.Translation(-h); PM[b]=T@M
        ba=(OS[p][1].inverted()@M).inverted()@(PM[p].inverted()@PM[b]) if p else M.inverted()@PM[b]
        pb=ao.pose.bones[b]; pb.rotation_mode="QUATERNION"; l,q,_=ba.decompose()
        if b in derniers and q.dot(derniers[b])<0: q=-q
        derniers[b]=q.copy(); pb.rotation_quaternion=q; pb.location=l; pb.keyframe_insert("rotation_quaternion",frame=f)
        if b in("racine","bassin"): pb.keyframe_insert("location",frame=f)
for nom,(fn,dur,boucle,pas) in po.ANIMS.items():
    a=bpy.data.actions.new(nom); a.use_fake_user=True; ao.animation_data_create(); ao.animation_data.action=a; n=int(round(dur*FPS)); d={}
    for f in sorted(set(range(0,n+1,pas))|{n}): cle(po.make(fn((f/n)%1. if boucle else f/n)),f,d)
bpy.ops.wm.save_as_mainfile(filepath=R_+"out/3_anim.blend")
