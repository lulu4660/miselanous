class_name Formes
## De petites formes peintes, tournées comme sur un tour de potier.


static func matiere(teinte := Color.WHITE, brille := 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/objet.gdshader")
	m.set_shader_parameter("teinte", teinte)
	m.set_shader_parameter("brille", brille)
	return m


static func pose(ou: Node3D, maille: Mesh, m: Material, place := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = maille
	i.material_override = m
	i.position = place
	ou.add_child(i)
	return i


## Toutes ces pièces en une seule maille, posée à leur place : un seul dessin au lieu de dix.
static func soude(n: Node3D, des: int, brille := 0.25) -> ArrayMesh:
	var a := SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: MeshInstance3D in n.get_children().slice(des):
		var teinte: Color = (i.material_override as ShaderMaterial).get_shader_parameter("teinte")
		var l := i.mesh.surface_get_arrays(0)
		var c: Variant = l[Mesh.ARRAY_COLOR]
		var suite: Variant = l[Mesh.ARRAY_INDEX]
		for k in suite.size() if suite else l[Mesh.ARRAY_VERTEX].size():
			var v: int = suite[k] if suite else k
			a.set_color(teinte * (c[v] if c else Color.WHITE))
			a.set_normal((i.basis.inverse().transposed() * l[Mesh.ARRAY_NORMAL][v]).normalized())
			a.add_vertex(i.transform * l[Mesh.ARRAY_VERTEX][v])
		n.remove_child(i)
		i.free()
	a.index()
	var m := a.commit()
	pose(n, m, matiere(Color.WHITE, brille))
	return m


## profil : (rayon, hauteur), de bas en haut ; couleurs : une par segment.
static func tour(profil: PackedVector2Array, couleurs: Array, n := 40) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profil.size() - 1:
		var a := profil[i]
		var b := profil[i + 1]
		s.set_color(couleurs[mini(i, couleurs.size() - 1)])
		for k in n:
			var t0 := TAU * k / n
			var t1 := TAU * (k + 1) / n
			var q := [_p(a, t0), _p(b, t0), _p(b, t1), _p(a, t1)]
			var na := [
				_n(profil, i, t0), _n(profil, i + 1, t0), _n(profil, i + 1, t1), _n(profil, i, t1)
			]
			for j: int in [0, 1, 2, 0, 2, 3]:
				s.set_normal(na[j])
				s.add_vertex(q[j])
	return s.commit()


static func _p(a: Vector2, t: float) -> Vector3:
	return Vector3(a.x * cos(t), a.y, a.x * sin(t))


static func _n(profil: PackedVector2Array, i: int, t: float) -> Vector3:
	var d := profil[mini(i + 1, profil.size() - 1)] - profil[maxi(i - 1, 0)]
	var n := Vector2(d.y, -d.x).normalized()
	return Vector3(n.x * cos(t), n.y, n.x * sin(t))


## Une boule rayée ; bandes : [jusqu'à quelle hauteur (de -1 à 1), couleur].
static func boule(r: float, bandes: Array, n := 28, autour := 36) -> ArrayMesh:
	var p := PackedVector2Array()
	var c := []
	for i in n + 1:
		var a := PI * i / n
		p.append(Vector2(sin(a), -cos(a)) * r)
		var y := -cos(PI * (i + 0.5) / n)
		for b: Array in bandes:
			if y < b[0]:
				c.append(b[1])
				break
	return tour(p, c, autour)


static func ombre(ou: Node3D, taille: float) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * taille
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ombre.gdshader")
	var i := pose(ou, q, m, Vector3(0, 0.010, 0))
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.sorting_offset = 1.0
	return i


# ---------------------------------------------------------------- les objets


## Un bol : 7 cm de rayon, 4 de haut. Renvoie ce qu'il contient, dans « Dedans ».
static func bol(ou: Node3D, couleur: Color, contenu: String) -> Node3D:
	var clair := Color("fbf3e2")
	var p := PackedVector2Array(
		[
			Vector2(0.0, 0.002),
			Vector2(0.066, 0.002),
			Vector2(0.071, 0.006),
			Vector2(0.062, 0.034),
			Vector2(0.0625, 0.038),
			Vector2(0.060, 0.0395),
			Vector2(0.0565, 0.037),
			Vector2(0.050, 0.012),
			Vector2(0.0, 0.010)
		]
	)
	var teintes := [couleur, couleur, couleur, clair, clair, clair, clair, clair]
	pose(ou, tour(p, teintes), matiere(Color(0.9, 0.88, 0.86), 0.12))
	ombre(ou, 0.27)
	var d := Node3D.new()
	d.name = "Dedans"
	ou.add_child(d)
	match contenu:
		"eau":
			var m := matiere(Color("7fb9cf"), 0.5)
			m.set_shader_parameter("eau", 1.0)
			var disque := PackedVector2Array([Vector2(0.0565, 0.0), Vector2(0.0, 0.0002)])
			pose(d, tour(disque, [Color.WHITE]), m, Vector3(0, 0.031, 0))
		"patee":
			var dome := PackedVector2Array(
				[
					Vector2(0.050, 0.0),
					Vector2(0.046, 0.009),
					Vector2(0.036, 0.015),
					Vector2(0.018, 0.019),
					Vector2(0.0, 0.020)
				]
			)
			pose(d, tour(dome, [Color("b9705a")]), matiere(Color.WHITE, 0.4), Vector3(0, 0.022, 0))
		_:
			_croquettes(d)
	return d


static func _croquettes(ou: Node3D) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 7
	var grain := boule(0.0062, [[2.0, Color("a9672f")]])
	var bois := [matiere(Color(1, 1, 1), 0.1), matiere(Color(0.78, 0.74, 0.7), 0.1)]
	for i in 58:
		var a := g.randf() * TAU
		var r := sqrt(g.randf()) * 0.046
		var y := 0.024 + 0.013 * (1.0 - r / 0.046) + g.randf_range(-0.002, 0.003)
		var c := pose(ou, grain, bois[i % 2], Vector3(cos(a) * r, y, sin(a) * r))
		c.scale = Vector3(1.0, 0.62, 1.0)
		c.rotation = Vector3(g.randf(), g.randf(), g.randf())
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func balle(ou: Node3D) -> void:
	var rouge := Color("d8432f")
	var creme := Color("fdf0d2")
	var ocre := Color("eda52f")
	pose(
		ou,
		boule(
			Objets.BALLE,
			[[-0.52, rouge], [-0.30, ocre], [0.12, rouge], [0.42, creme], [2.0, rouge]]
		),
		matiere(Color.WHITE, 0.5)
	)


static func souris(ou: Node3D) -> void:
	var gris := Color("9aa6b0")
	var rond := boule(0.024, [[2.0, gris]])
	var corps := pose(ou, rond, matiere(Color.WHITE, 0.12), Vector3(0, 0.018, 0))
	corps.scale = Vector3(0.80, 0.80, 1.55)
	for c: float in [-1.0, 1.0]:
		var rose := boule(0.0095, [[2.0, Color("e9b3bd")]])
		var o := pose(ou, rose, matiere(), Vector3(c * 0.011, 0.036, 0.014))
		o.scale = Vector3(1.0, 1.0, 0.35)
		pose(
			ou,
			boule(0.0026, [[2.0, Color("221d26")]]),
			matiere(),
			Vector3(c * 0.0085, 0.024, 0.031)
		)
	pose(ou, boule(0.0036, [[2.0, Color("e98a9a")]]), matiere(), Vector3(0, 0.018, 0.038))
	var queue := CylinderMesh.new()
	queue.top_radius = 0.0010
	queue.bottom_radius = 0.0022
	queue.height = 0.055
	pose(ou, queue, matiere(Color("d49aa8")), Vector3(0, 0.016, -0.058)).rotation.x = -1.45
	var cle := TorusMesh.new()
	cle.inner_radius = 0.004
	cle.outer_radius = 0.008
	pose(ou, cle, matiere(Color("eda52f"), 0.6), Vector3(0, 0.045, -0.010)).rotation.z = PI * 0.5


static func poisson(ou: Node3D) -> void:
	var orange := Color("ee7a35")
	var creme := Color("fdf0d2")
	var bandes := [[-0.35, orange], [-0.15, creme], [0.15, orange], [0.35, creme], [2.0, orange]]
	var corps := pose(ou, boule(0.017, bandes), matiere(), Vector3(0, 0.010, 0))
	corps.rotation.z = PI * 0.5
	corps.scale = Vector3(0.52, 1.55, 1.0)
	var queue := PrismMesh.new()
	queue.size = Vector3(0.026, 0.020, 0.007)
	var bout := pose(ou, queue, matiere(orange), Vector3(-0.031, 0.009, 0))
	bout.rotation = Vector3(PI * 0.5, PI * 0.5, 0)
	ombre(ou, 0.11)


## Une pincée d'herbe à chat : des brins secs, en petit tas. Renvoie les brins.
static func herbe(ou: Node3D) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 7
	s.rings = 3
	m.mesh = s
	m.instance_count = 150
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 12
	for i in m.instance_count:
		var a := hasard.randf() * TAU
		var r := 0.060 * sqrt(hasard.randf())
		var h := 0.020 * (1.0 - r / 0.064) * hasard.randf()
		var t := Vector3(
			hasard.randf_range(0.004, 0.010), 0.0011, hasard.randf_range(0.0018, 0.0034)
		)
		var b := (
			Basis(Vector3.UP, hasard.randf() * TAU) * Basis(Vector3.BACK, hasard.randfn(0.0, 0.35))
		)
		var la := Vector3(cos(a) * r, 0.003 + h, sin(a) * r)
		m.set_instance_transform(i, Transform3D(b * Basis.from_scale(t), la))
		m.set_instance_color(i, Color("5f8f34").lerp(Color("2f5a26"), hasard.randf()))
	var i := MultiMeshInstance3D.new()
	i.multimesh = m
	i.material_override = matiere(Color.WHITE, 0.0)
	i.custom_aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 0.2, 1.2))
	ou.add_child(i)
	return i


static func boite_a_musique(ou: Node3D) -> Node3D:
	var bois := Color("b97c43")
	var b := BoxMesh.new()
	b.size = Vector3(0.105, 0.055, 0.080)
	pose(ou, b, matiere(bois), Vector3(0, 0.0275, 0))
	var h := BoxMesh.new()
	h.size = Vector3(0.113, 0.008, 0.088)
	pose(ou, h, matiere(Color("8a5528")), Vector3(0, 0.058, 0))
	pose(ou, h, matiere(Color("8a5528")), Vector3(0, 0.004, 0))
	var coeur := pose(
		ou, boule(0.011, [[2.0, Color("e2573c")]]), matiere(), Vector3(0, 0.030, 0.041)
	)
	coeur.scale.z = 0.25
	var axe := Node3D.new()
	axe.position = Vector3(0.056, 0.030, 0)
	ou.add_child(axe)
	var tige := CylinderMesh.new()
	tige.top_radius = 0.0025
	tige.bottom_radius = 0.0025
	tige.height = 0.026
	var dore := matiere(Color("eda52f"), 0.6)
	pose(axe, tige, dore, Vector3(0.011, 0, 0)).rotation.z = PI * 0.5
	pose(axe, tige, dore, Vector3(0.022, 0.012, 0))
	pose(axe, boule(0.006, [[2.0, Color("fdf0d2")]]), matiere(), Vector3(0.026, 0.026, 0))
	ombre(ou, 0.24)
	return axe
