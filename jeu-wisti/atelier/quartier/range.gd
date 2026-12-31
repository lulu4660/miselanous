extends SceneTree
## Range le quartier (range.py) dans des ressources du jeu : mailles, herbes, sondes de lumière.
## (il faut une vraie image : xvfb-run) godot --path . -s atelier/quartier/range.gd

const DE := "res://atelier/out/quartier/"
const VERS := "res://decor/quartier/"

var _octets: PackedByteArray


func _init() -> void:
	_harnais("noeud")
	_harnais("noeud_bibou")
	if "noeud" in OS.get_cmdline_user_args():
		quit()
		return
	_harnais("harnais")
	_harnais("harnais_bibou")
	if "harnais" in OS.get_cmdline_user_args():
		quit()
		return
	_sondes_lampes()
	if "lampes" in OS.get_cmdline_user_args():
		quit()
		return
	_octets = FileAccess.get_file_as_bytes(DE + "mailles.bin")
	var liste: Array = JSON.parse_string(FileAccess.get_file_as_string(DE + "mailles.json"))
	var dur: Array[ArrayMesh] = []
	var noms := []
	var feuilles: Array[ArrayMesh] = []
	var sol: ArrayMesh
	var herbes: Array[MultiMesh] = []
	for i in 8:
		dur.append(ArrayMesh.new())
		noms.append(PackedStringArray())
	for e: Dictionary in liste:
		match e.genre:
			"dur":
				var part: PackedStringArray = e.nom.split("_")
				_surface(dur[int(part[1])], e)
				noms[int(part[1])].append(part[0])
				dur[int(part[1])].surface_set_name(
					dur[int(part[1])].get_surface_count() - 1, part[0]
				)
			"sol":
				sol = ArrayMesh.new()
				_surface(sol, e)
			"cartes":
				var m := ArrayMesh.new()
				_surface(m, e)
				m.custom_aabb = m.get_aabb().grow(0.9)
				feuilles.append(m)
			"plantes":
				herbes.append(_plantes(e))
	for i in 8:
		print(ResourceSaver.save(dur[i], VERS + "dur_%d.res" % i, ResourceSaver.FLAG_COMPRESS))
		print(
			ResourceSaver.save(
				feuilles[i], VERS + "feuillage_%d.res" % i, ResourceSaver.FLAG_COMPRESS
			)
		)
	print(ResourceSaver.save(sol, VERS + "sol.res", ResourceSaver.FLAG_COMPRESS))
	var tout := Herbier.new()
	tout.carres = herbes
	tout.range_par_taille()
	print(ResourceSaver.save(tout, VERS + "herbes.res", ResourceSaver.FLAG_COMPRESS))
	_sondes()
	quit()


func _nombres(e: Dictionary, c: String) -> PackedFloat32Array:
	return _octets.slice(int(e[c][0]), int(e[c][0] + e[c][1] * 4)).to_float32_array()


func _v2(a: PackedFloat32Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	r.resize(a.size() / 2)
	for i in r.size():
		r[i] = Vector2(a[2 * i], a[2 * i + 1])
	return r


func _v3(a: PackedFloat32Array) -> PackedVector3Array:
	var r := PackedVector3Array()
	r.resize(a.size() / 3)
	for i in r.size():
		r[i] = Vector3(a[3 * i], a[3 * i + 1], a[3 * i + 2])
	return r


func _surface(m: ArrayMesh, e: Dictionary) -> void:
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = _v3(_nombres(e, "p"))
	t[Mesh.ARRAY_NORMAL] = _v3(_nombres(e, "n"))
	var forme := 0
	if e.has("u"):
		t[Mesh.ARRAY_TEX_UV] = _v2(_nombres(e, "u"))
	if e.has("l"):
		t[Mesh.ARRAY_TEX_UV2] = _v2(_nombres(e, "l"))
	if e.has("c"):
		var a := _nombres(e, "c")
		var c := PackedColorArray()
		c.resize(a.size() / 4)
		for i in c.size():
			c[i] = Color(a[4 * i], a[4 * i + 1], a[4 * i + 2], a[4 * i + 3])
		t[Mesh.ARRAY_COLOR] = c
	if e.has("j"):
		var a := _nombres(e, "j")
		var o := PackedByteArray()
		o.resize(a.size())
		for i in a.size():
			o[i] = roundi(clampf(a[i], 0.0, 1.0) * 255.0)
		t[Mesh.ARRAY_CUSTOM0] = o
		forme = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	t[Mesh.ARRAY_INDEX] = (_octets.slice(int(e.i[0]), int(e.i[0] + e.i[1] * 4)).to_int32_array())
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t, [], {}, forme)


func _plantes(e: Dictionary) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var a := _nombres(e, "b")
	mm.instance_count = a.size() / 20
	mm.buffer = a
	return mm


func _sondes() -> void:
	var octets := FileAccess.get_file_as_bytes(DE + "sondes.bin")
	var t := Vector3i(51, 41, 4)
	var tranche := t.x * t.y * 8
	for c in 3:
		var images: Array[Image] = []
		for k in t.z:
			var debut := (c * t.z + k) * tranche
			images.append(
				Image.create_from_data(
					t.x, t.y, false, Image.FORMAT_RGBAH, octets.slice(debut, debut + tranche)
				)
			)
		var tex := ImageTexture3D.new()
		tex.create(Image.FORMAT_RGBAH, t.x, t.y, t.z, false, images)
		print(ResourceSaver.save(tex, VERS + "sondes_%s.res" % "rvb"[c]))


## La nuit, ce que les réverbères envoient autour d'eux : quatre nombres par sonde, sans couleur.
func _sondes_lampes() -> void:
	var r := Resource.new()
	r.set_meta("lampes", FileAccess.get_file_as_bytes(DE + "sondes_lampes.bin").to_float32_array())
	print(ResourceSaver.save(r, VERS + "heures/sondes_lampes.res", ResourceSaver.FLAG_COMPRESS))


## Le harnais de chacun : le même squelette que lui, les mêmes changements de forme.
func _harnais(nom: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DE + nom + ".json"))
	var points := _trois(d.p)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = points
	t[Mesh.ARRAY_NORMAL] = _trois(d.n)
	var uv := PackedVector2Array()
	var genre := PackedVector2Array()
	for i in points.size():
		uv.append(Vector2(d.u[2 * i], d.u[2 * i + 1]))
		genre.append(Vector2(d.m[i], 0))
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_TEX_UV2] = genre
	t[Mesh.ARRAY_BONES] = PackedInt32Array(d.os)
	t[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(d.w)
	t[Mesh.ARRAY_INDEX] = PackedInt32Array(d.i)
	var m := ArrayMesh.new()
	m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var formes: Array[Array] = []
	for k in d.formes.size():
		m.add_blend_shape("forme_%d" % k)
		var g := []
		g.resize(3)
		var ecarts := _trois(d.formes[k])
		for i in points.size():
			ecarts[i] += points[i]
		g[Mesh.ARRAY_VERTEX] = ecarts
		g[Mesh.ARRAY_NORMAL] = t[Mesh.ARRAY_NORMAL]
		formes.append(g)
	m.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, t, formes, {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	)
	m.set_meta("attache", Vector3(d.attache[0], d.attache[1], d.attache[2]))
	m.set_meta("os", d.attache_os[0])
	print(ResourceSaver.save(m, VERS + nom + ".res"))


func _trois(a: Array) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in range(0, a.size(), 3):
		p.append(Vector3(a[i], a[i + 1], a[i + 2]))
	return p
