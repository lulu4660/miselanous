"""blender -b -P maille.py -- volume.npz peau.npz triangles : la peau de Balou, tirée de son volume, puis allégée (la tête garde ses détails)."""
import bpy, bmesh, sys, numpy as np, openvdb as vdb
a = sys.argv[sys.argv.index("--")+1:]; z = np.load(a[0]); S, lo, h = z["S"], z["lo"], float(z["h"]); n = int(a[2])
k = int(round(-lo[0]/h)); D = np.concatenate([S[:k:-1], S[k:]], 0)     # le miroir, autour de x = 0
G = vdb.FloatGrid(float(3*h)); G.copyFromArray(np.clip(D, -3*h, 3*h)); G.gridClass = vdb.GridClass.LEVEL_SET
p, q = G.convertToQuads(0.); p = p*h+np.array([-(S.shape[0]-1-k)*h, lo[1], lo[2]]); print("brut", len(p), len(q))
me = bpy.data.meshes.new("b"); me.from_pydata(p.tolist(), [], q[:, ::-1].tolist()); ob = bpy.data.objects.new("b", me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
bm = bmesh.new(); bm.from_mesh(me); seen = set(); gros = []
for v in bm.verts:                       # on ne garde que le plus gros morceau
    if v in seen: continue
    pile = [v]; seen.add(v); m = []
    while pile:
        w = pile.pop(); m.append(w)
        for e in w.link_edges:
            o = e.other_vert(w)
            if o not in seen: seen.add(o); pile.append(o)
    gros.append(m)
gros.sort(key=len); bmesh.ops.delete(bm, geom=[v for m in gros[:-1] for v in m], context="VERTS"); bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True); bm.to_mesh(me); bm.free()
g = ob.vertex_groups.new(name="g")
P = np.empty(len(me.vertices)*3, np.float32); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3)
f = np.clip((P[:, 2]-.30)/.06, 0, 1)*np.clip((P[:, 1]-.70)/.03, 0, 1); f = np.maximum(f, np.clip((P[:, 1]-.80)/.03, 0, 1)); f = np.maximum(f, .5*np.clip((-P[:, 2]-.40)/.03, 0, 1)*np.clip((P[:, 1]-.15)/.05, 0, 1)); f = np.maximum(f, .55*np.clip((.06-P[:, 1])/.02, 0, 1))
for v in np.unique((f*20).round()): g.add(np.nonzero((f*20).round() == v)[0].tolist(), 1-float(v)/20*.93, "REPLACE")
m = ob.modifiers.new("d", "DECIMATE"); m.ratio = n/(2*len(me.polygons)); m.vertex_group = "g"; m.vertex_group_factor = 1.; m.use_collapse_triangulate = True
e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
P = np.empty(len(e.vertices)*3, np.float32); e.vertices.foreach_get("co", P); T = np.empty(len(e.loop_triangles)*3, np.int32); e.loop_triangles.foreach_get("vertices", T); print("peau", len(P)//3, len(T)//3)
P = P.reshape(-1, 3)
sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__))); import sculpte
def g(P): return sculpte.champ(np.c_[np.abs(P[:, 0]), P[:, 1:]].astype(np.float64))[0]
for _ in range(3):                       # chaque point se pose exactement sur la forme voulue
    e = .0006; d = g(P); G = np.stack([(g(P+e*u)-g(P-e*u))/(2*e) for u in np.eye(3)], -1); P = P-np.clip(d, -.0015, .0015)[:, None]*G/np.maximum((G*G).sum(1, keepdims=True), .25)
# son patron : la tête et les pieds prennent plus de place sur la feuille que le ventre
T = T.reshape(-1, 3); W = P[:, [0, 2, 1]]*[1, -1, 1]; k = 1+1.5*np.clip((P[:, 1]-.66)/.05, 0, 1)*np.clip((P[:, 2]-.20)/.06, 0, 1); W = W*k[:, None]
m2 = bpy.data.meshes.new("u"); m2.from_pydata(W.tolist(), [], T.tolist()); o2 = bpy.data.objects.new("u", m2); bpy.context.collection.objects.link(o2)
for o in bpy.context.selected_objects: o.select_set(False)
bpy.context.view_layer.objects.active = o2; o2.select_set(True); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=np.radians(72), island_margin=.003, area_weight=.3); bpy.ops.object.mode_set(mode="OBJECT")
U = np.empty(len(m2.loops)*2, np.float32); m2.uv_layers.active.data.foreach_get("uv", U); print("patron", U.min(), U.max())
np.savez(a[1], P=P, T=T, U=U.reshape(-1, 3, 2))
