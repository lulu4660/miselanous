extends Node
## La silhouette d'un chat : sa peau en 3 000 triangles au lieu de 44 000, avec les mêmes os et les
## mêmes formes. C'est elle, et non lui, que l'on dessine dans ses ombres.
##   godot --headless --path . res://essais/fait_silhouette.tscn

const BUT := 3000


func _ready() -> void:
	var modele: Node = load("res://modeles/wisti.glb").instantiate()
	var peau: MeshInstance3D = modele.find_child("Wisti", true, false)
	var m := peau.mesh as ArrayMesh
	var a := m.surface_get_arrays(0)
	var formes := m.surface_get_blend_shape_arrays(0)
	var vus := {}  # un seul point là où la couture de la peinture en fait deux
	var garde := PackedInt32Array()
	var vers := PackedInt32Array()
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for p in points:
		var c := (p * 20000.0).round()
		if not vus.has(c):
			vus[c] = garde.size()
			garde.append(vers.size())
		vers.append(vus[c])
	var suite := PackedInt32Array()
	var i := 0
	var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	while i < faces.size():
		var t := [vers[faces[i]], vers[faces[i + 1]], vers[faces[i + 2]]]
		if t[0] != t[1] and t[1] != t[2] and t[0] != t[2]:
			suite.append_array(PackedInt32Array(t))
		i += 3
	var tout := _ne_garde(a, garde, suite)
	var f := ImporterMesh.new()
	f.add_surface(Mesh.PRIMITIVE_TRIANGLES, tout, [], {}, null, "", _drapeaux(m))
	f.generate_lods(180.0, 0.0, [])
	var mieux := suite
	for k in f.get_surface_lod_count(0):
		var l := f.get_surface_lod_indices(0, k)
		print("palier %d : %d triangles" % [k, l.size() / 3])
		if absi(l.size() / 3 - BUT) < absi(mieux.size() / 3 - BUT):
			mieux = l
	# seulement les points qui servent encore
	var place := {}
	var restent := PackedInt32Array()
	var court := PackedInt32Array()
	for q in mieux:
		if not place.has(q):
			place[q] = restent.size()
			restent.append(garde[q])
		court.append(place[q])
	var ombre := ArrayMesh.new()
	ombre.blend_shape_mode = m.blend_shape_mode
	for k in m.get_blend_shape_count():
		ombre.add_blend_shape(m.get_blend_shape_name(k))
	var bs: Array[Array] = []
	for s: Array in formes:
		bs.append(_forme(s, restent))
	ombre.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, _ne_garde(a, restent, court), bs, {}, _drapeaux(m)
	)
	ombre.custom_aabb = m.get_aabb().grow(0.4)
	ResourceSaver.save(ombre, "res://modeles/silhouette.res", ResourceSaver.FLAG_COMPRESS)
	print("silhouette : %d points, %d triangles" % [restent.size(), court.size() / 3])
	get_tree().quit()


func _drapeaux(m: ArrayMesh) -> int:
	return m.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS


func _ne_garde(a: Array, lesquels: PackedInt32Array, faces: PackedInt32Array) -> Array:
	var r := []
	r.resize(Mesh.ARRAY_MAX)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	for quoi: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var pas: int = a[quoi].size() / n
		var l: Variant = a[quoi].slice(0, 0)
		for i in lesquels:
			l.append_array(a[quoi].slice(i * pas, i * pas + pas))
		r[quoi] = l
	r[Mesh.ARRAY_INDEX] = faces
	return r


func _forme(s: Array, lesquels: PackedInt32Array) -> Array:
	var r := []
	r.resize(3)
	for quoi in 2:
		var l := PackedVector3Array()
		for i in lesquels:
			l.append(s[quoi][i])
		r[quoi] = l
	return r
