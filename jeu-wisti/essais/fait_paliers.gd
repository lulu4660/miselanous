extends Node
## Le chat tel que le jeu le charge (modeles/chat.scn), à partir de modeles/wisti.glb. Vu de loin,
## 44 000 triangles et 18 000 mèches sont plus petits qu'un point d'écran : on prépare ici sa peau
## en trois finesses et son poil en trois parts, plus la crête à part (Robe.recule les choisit).
##   godot --headless --path . res://essais/fait_paliers.tscn

const PEAUX := {"Wisti_2": 13000, "Wisti_3": 6500}  ## triangles
const PARTS := [0.25, 0.5, 1.0]  ## la même suite dans shaders/poils.gdshaderinc et robe.gd
const TOUT := [
	Mesh.ARRAY_VERTEX,
	Mesh.ARRAY_NORMAL,
	Mesh.ARRAY_TANGENT,
	Mesh.ARRAY_COLOR,
	Mesh.ARRAY_TEX_UV,
	Mesh.ARRAY_TEX_UV2,
	Mesh.ARRAY_BONES,
	Mesh.ARRAY_WEIGHTS
]


func _ready() -> void:
	var chat: Node = load("res://modeles/wisti.glb").instantiate()
	add_child(chat)
	var os: Skeleton3D = chat.find_children("*", "Skeleton3D", true, false)[0]
	_peaux(chat.find_child("Wisti", true, false), os)
	_poils(chat.find_child("Poils1", true, false))
	remove_child(chat)
	var s := PackedScene.new()
	s.pack(chat)
	print("scène : ", ResourceSaver.save(s, "res://modeles/chat.scn", ResourceSaver.FLAG_COMPRESS))
	get_tree().quit()


## Sa peau, plus légère. Seules les faces changent : chaque point gardé vient de sa vraie peau,
## avec sa couleur, ses os et ses formes. Son visage garde deux fois plus de détail que son corps.
func _peaux(peau: MeshInstance3D, os: Skeleton3D) -> void:
	var m := peau.mesh as ArrayMesh
	var a := m.surface_get_arrays(0)
	var tete := os.get_bone_global_rest(os.find_bone("tete")).origin + Vector3(0, 0, 0.03)
	var b := a.duplicate()
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
	for i in p.size():
		var d := p[i] - tete
		p[i] = tete + d * (1.0 + 1.3 * exp(-pow(d.length() / 0.075, 2.0)))
	b[Mesh.ARRAY_VERTEX] = p
	var f := ImporterMesh.new()
	f.add_surface(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, null, "", _drapeaux(m))
	f.generate_lods(60.0, 25.0, [])
	for nom: String in PEAUX:
		var mieux: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in f.get_surface_lod_count(0):
			var l := f.get_surface_lod_indices(0, k)
			if absi(l.size() / 3 - PEAUX[nom]) < absi(mieux.size() / 3 - PEAUX[nom]):
				mieux = l
		_ajoute(peau, nom, mieux)


## Son poil : chaque mèche a son rang, tiré de son hasard. De loin, il n'en reste qu'une sur quatre,
## plus large : à l'écran, la même fourrure.
func _poils(poils: MeshInstance3D) -> void:
	var m := poils.mesh as ArrayMesh
	var a := m.surface_get_arrays(0)
	var teinte: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var parts: Array[PackedInt32Array] = []
	parts.resize(PARTS.size() + 1)
	for i in range(0, faces.size(), 3):
		var v := faces[i]
		var c := teinte[v]
		var ou := 0
		if uv[v].x >= 128.0:
			ou = PARTS.size()  # la crête
		elif not (c.g > 0.01 and c.g < 0.5):  # le duvet clair de l'oreille reste toujours
			var rang := fposmod(roundf(c.r * 255.0) / 255.0 * 7.13, 1.0)
			while rang > PARTS[ou]:
				ou += 1
		parts[ou].append_array([v, faces[i + 1], faces[i + 2]])
	_ajoute(poils, "Poils_0", _droites(parts[0], uv))
	for k in parts.size():
		if k == PARTS.size() - 1:
			continue  # le reste ne se voyait pas, même tout près (Robe.PLEIN)
		_ajoute(poils, "Poils_%d" % (k + 1) if k < PARTS.size() else "Crete", parts[k])
	poils.free()


## Les mêmes mèches, d'un seul trait, sans le rang du milieu qui ne les courbe que d'un
## millimètre.
func _droites(faces: PackedInt32Array, uv: PackedVector2Array) -> PackedInt32Array:
	var chef := {}
	for i in range(0, faces.size(), 3):  # les points d'une mèche se tiennent par leurs faces
		var tetes: Array = [faces[i], faces[i + 1], faces[i + 2]].map(_chef.bind(chef))
		for t: int in tetes:
			chef[t] = tetes.min()
	var meches := {}
	for v: int in chef.keys():
		meches.get_or_add(_chef(v, chef), []).append(v)
	var r := PackedInt32Array()
	for m: Array in meches.values():
		m.sort_custom(func(x: int, y: int) -> bool: return uv[x].y < uv[y].y)
		var bas: Array = m.slice(0, 2)
		var haut: Array = m.slice(-2)
		if uv[bas[0]].x > uv[bas[1]].x:
			bas.reverse()
		if uv[haut[0]].x > uv[haut[1]].x:
			haut.reverse()
		r.append_array([bas[0], bas[1], haut[0], haut[0], bas[1], haut[1]])
	return r


func _chef(v: int, chef: Dictionary) -> int:
	while chef.get(v, v) != v:
		v = chef[v]
	chef.get_or_add(v, v)
	return v


## La même maille, avec ces faces-là et les seuls points qui y servent.
func _ajoute(de: MeshInstance3D, nom: String, faces: PackedInt32Array) -> void:
	var m := de.mesh as ArrayMesh
	var a := m.surface_get_arrays(0)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var place := PackedInt32Array()
	place.resize(n)
	place.fill(-1)
	var gardes := PackedInt32Array()
	var court := PackedInt32Array()
	for q in faces:
		if place[q] < 0:
			place[q] = gardes.size()
			gardes.append(q)
		court.append(place[q])
	var r := []
	r.resize(Mesh.ARRAY_MAX)
	for quoi: int in TOUT:
		if a[quoi]:
			r[quoi] = _prend(a[quoi], gardes, a[quoi].size() / n)
	r[Mesh.ARRAY_INDEX] = court
	var neuve := ArrayMesh.new()
	neuve.blend_shape_mode = m.blend_shape_mode
	for k in m.get_blend_shape_count():
		neuve.add_blend_shape(m.get_blend_shape_name(k))
	var formes: Array[Array] = []
	for s: Array in m.surface_get_blend_shape_arrays(0):
		var f := []
		f.resize(3)
		for quoi in 3:
			if s[quoi]:
				f[quoi] = _prend(s[quoi], gardes, s[quoi].size() / n)
		formes.append(f)
	neuve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r, formes, {}, _drapeaux(m))
	neuve.custom_aabb = m.custom_aabb
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = neuve
	mi.skin = de.skin
	mi.transform = de.transform
	de.get_parent().add_child(mi)
	mi.skeleton = de.skeleton
	mi.owner = de.owner
	print("%s : %d points, %d triangles" % [nom, gardes.size(), court.size() / 3])


func _drapeaux(m: ArrayMesh) -> int:
	return m.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS


func _prend(de: Variant, lesquels: PackedInt32Array, pas: int) -> Variant:
	var l: Variant = de.slice(0, 0)
	l.resize(lesquels.size() * pas)
	var o := 0
	for i in lesquels:
		for k in pas:
			l[o] = de[i * pas + k]
			o += 1
	return l
