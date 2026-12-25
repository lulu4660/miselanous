class_name Piece
extends Node3D
## Le salon peint à la gouache, en fin d'après-midi. La lumière (soleil, ciel, tous les rebonds) est
## lancée par rayons dans Blender (atelier/piece) ; ce qui bouge avec Wisti est dans lumieres.gd.

const POUSSIERE: Array[int] = [0, 20, 40, 60, 90, 90, 90]  ## selon la finesse
const TAPIS := Vector2(1.8, 1.52)

var _au_sol: Array[ShaderMaterial] = []
var _pattes: Array[ShaderMaterial] = []
var _poussiere: CPUParticles3D
var _lumieres: Lumieres


func _ready() -> void:
	_lumieres = Lumieres.new()
	add_child(_lumieres)
	_decor()
	_sol()
	_franges()
	_fait_poussiere()
	_jardin()
	qualite(POUSSIERE.size() - 1)


## Des boules (centre monde, rayon) assombrissent le sol autour de Wisti, et le parquet le reflète.
func eclaire(chat: Chat) -> void:
	_lumieres.suit(chat.global_position, chat.visage())
	var boules := chat.boules()
	var pattes := Toucher.pattes(chat)
	var autour := Toucher.autour(boules, pattes)
	for m in _au_sol:
		m.set_shader_parameter("boules", boules)
		m.set_shader_parameter("sa_boule", autour)
	for m in _pattes:
		m.set_shader_parameter("pattes", pattes)


func _matiere(ombreur: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % ombreur)
	for nom: String in textures:
		m.set_shader_parameter(nom, load("res://decor/%s" % textures[nom]))
	return m


func _pieces(chemin: String) -> Array[Node]:
	var n: Node = load(chemin).instantiate()
	add_child(n)
	return n.find_children("*", "MeshInstance3D", true, false)


func _decor() -> void:
	var murs := _matiere("decor", {"image": "murs.png", "lumiere": "murs_lumiere.png"})
	murs.set_shader_parameter("metres", Vector2(4.8, 7.8))
	murs.set_shader_parameter("derive", 0.35)
	murs.set_shader_parameter("eclat", Vector3(1.50, 1.62, 1.78))
	var meubles := _matiere("meubles", {"image": "meubles.png", "lumiere": "meubles_lumiere.png"})
	meubles.set_shader_parameter("derive", 0.28)
	_au_sol.append(meubles)
	var rideaux := _matiere("vives", {})
	rideaux.set_shader_parameter("rideau", true)
	var m := {
		"Murs": murs,
		"Meubles": meubles,
		"Feuilles": _matiere("vives", {"image": "feuilles.png"}),
		"Rideaux": rideaux,
	}
	for f: String in ["murs", "meubles", "vives"]:
		for mi: MeshInstance3D in _pieces("res://decor/%s.glb" % f):
			# découpés en objets (atelier/piece/decoupe.py) : on ne dessine que ce qu'on voit
			mi.material_override = m[mi.name.get_slice("_", 0)]
			mi.extra_cull_margin = 0.15 if f == "vives" else 0.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# version légère, invisible : elle découpe le soleil sur Wisti
	for mi: MeshInstance3D in _pieces("res://decor/ombres.glb"):
		var noir := StandardMaterial3D.new()
		noir.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = noir
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _plan(taille: Vector2, pos: Vector3, m: Material) -> void:
	var plan := PlaneMesh.new()
	plan.size = taille
	_ajoute(plan, pos, m)


func _ajoute(maille: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = maille
	mi.position = pos
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _sol() -> void:
	var sol := {"couleur": "parquet.jpg", "lumiere": "sol_lumiere.png", "reflet": "reflet.png"}
	var tapis := {"couleur": "tapis.png", "lumiere": "tapis_lumiere.png"}
	_pattes = [_matiere("sol", sol), _matiere("tapis", tapis)]
	_au_sol.append_array(_pattes)
	_plan(Vector2(4.8, 4.6), Vector3(0, 0, 0.3), _pattes[0])
	_plan(TAPIS, Vector3(0, 0.003, -0.02), _pattes[1])


## Les franges du tapis, à gauche et à droite : de petits brins noués, chacun un peu de travers.
func _franges() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 5
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	for cote: float in [-1.0, 1.0]:
		for k in 118:
			var z := (k + 0.5) / 118.0 * TAPIS.y - TAPIS.y / 2.0
			var long := hasard.randf_range(0.034, 0.046)
			var fuite := hasard.randf_range(-0.010, 0.010)
			var teinte := Color(hasard.randf(), 0, 0)
			var base := p.size()
			for j in 4:
				var t := j / 3.0
				var l := 0.0042 * (1.0 - 0.45 * t)
				var x := cote * (TAPIS.x / 2.0 - 0.002 + long * t)
				for s: float in [-l, l]:
					p.append(Vector3(x, 0.0032 - 0.0014 * t, z + fuite * t * t + s))
					uv.append(Vector2(0, t))
					c.append(teinte)
			for j in 3:
				var b := base + j * 2
				i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_COLOR] = c
	t[Mesh.ARRAY_INDEX] = i
	var brins := ArrayMesh.new()
	brins.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	var m := _matiere("franges", {"lumiere": "sol_lumiere.png"})
	_au_sol.append(m)
	_ajoute(brins, Vector3(0, 0, -0.02), m)


## Les grains de poussière dorés qui flottent dans le soleil.
func _fait_poussiere() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.0056, 0.0056)
	q.material = _matiere("poussiere", {})
	_poussiere = CPUParticles3D.new()
	_poussiere.mesh = q
	_poussiere.lifetime = 14.0
	_poussiere.preprocess = 14.0
	_poussiere.position = Vector3(-0.3, 0.75, -0.1)
	_poussiere.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_poussiere.emission_box_extents = Vector3(1.5, 0.7, 1.2)
	_poussiere.gravity = Vector3(0, -0.0008, 0)
	_poussiere.direction = Vector3(1, 0.2, 0.4)
	_poussiere.spread = 180.0
	_poussiere.initial_velocity_min = 0.004
	_poussiere.initial_velocity_max = 0.022
	_poussiere.scale_amount_min = 0.35
	_poussiere.scale_amount_max = 1.0
	_poussiere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_poussiere)


func qualite(niveau: int) -> void:
	_lumieres.qualite(niveau)
	var grains := POUSSIERE[clampi(niveau, 0, POUSSIERE.size() - 1)]
	_poussiere.visible = grains > 0
	if grains > 0 and _poussiere.amount != grains:
		_poussiere.amount = grains


func _jardin() -> void:
	for i in 2:
		var m := _matiere("jardin", {"image": "jardin.jpg"})
		m.set_shader_parameter("moitie", float(i))
		var q := QuadMesh.new()
		q.size = Vector2(6.4, 4.2)
		var ou := Vector3(-1.2, 1.5, -4.6) if i == 0 else Vector3(-4.6, 1.5, 1.8)
		_ajoute(q, ou, m).rotation.y = 0.0 if i == 0 else PI / 2.0
	# en bas : la terrasse et l'herbe, jusqu'au pied du tableau
	for i in 2:
		var sol := _matiere("terrasse", {"image": "terrasse.jpg"})
		sol.set_shader_parameter("zone", Vector2(1.0, 0.0) if i == 0 else Vector2(0.45, 0.0))
		var plan := PlaneMesh.new()
		plan.size = Vector2(6.6, 2.7) if i == 0 else Vector2(2.3, 6.6)
		_ajoute(plan, Vector3(-1.3, -0.06, -3.36) if i == 0 else Vector3(-3.6, -0.06, 1.28), sol)
