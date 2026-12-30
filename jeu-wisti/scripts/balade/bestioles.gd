class_name Bestioles
## Ce qui vit dans le quartier : papillons, petits oiseaux, une feuille au vent,
## une lueur dans l'herbe.

## Trois papillons de jour, et le papillon de nuit du salon.
const AILES := [Color("f2a53a"), Color("7fb8e6"), Color("f7f0dc"), Color("f3e2b8")]

static var _oiseau: ArrayMesh  ## son corps, d'une seule pièce


## Lequel volerait à cette heure-ci ?
static func sorte() -> int:
	return 3 if Heure.nuit() > 0.5 else randi() % 3


## Un petit papillon. Ses deux ailes sont ses deux premiers enfants.
static func papillon(ou: Node3D, sorte: int) -> Node3D:
	var n := Node3D.new()
	ou.add_child(n)
	var c: Color = AILES[sorte % AILES.size()]
	for s: float in [1.0, -1.0]:
		var haut := [Vector2(0.002, 0.004), Vector2(0.012, 0.020), Vector2(0.026, 0.024)]
		haut.append_array([Vector2(0.031, 0.013), Vector2(0.022, 0.000)])
		var bas := [Vector2(0.002, 0.000), Vector2(0.020, -0.002), Vector2(0.023, -0.014)]
		bas.append_array([Vector2(0.012, -0.021), Vector2(0.004, -0.010)])
		var a := SurfaceTool.new()
		a.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lobe(a, haut, s, c, Vector2(0.0205, 0.0145))
		_lobe(a, bas, s, c, Vector2(0.0165, -0.0095))
		var m := Formes.matiere(Color.WHITE, 0.1)
		m.set_shader_parameter("lueur", 0.32 if sorte == 3 else 0.0)
		Formes.pose(n, a.commit(), m)
	var corps := CapsuleMesh.new()
	corps.radius = 0.0018
	corps.height = 0.026
	Formes.pose(n, corps, Formes.matiere(Color("4a352a"), 0.1)).rotation.x = PI * 0.5
	return n


## Une aile toute ronde : le clair au milieu, un liseré sombre, et un petit œil dessiné dessus.
static func _lobe(a: SurfaceTool, bord: Array, s: float, c: Color, oeil: Vector2) -> void:
	var tour: Array[Vector2] = []
	var n := bord.size()
	for k in n:
		for i in 4:
			var avant: Vector2 = bord[(k - 1 + n) % n]
			var apres: Vector2 = bord[(k + 1) % n]
			var loin: Vector2 = bord[(k + 2) % n]
			tour.append((bord[k] as Vector2).cubic_interpolate(apres, avant, loin, i / 4.0))
	var milieu := Vector2.ZERO
	for p in tour:
		milieu += p / tour.size()
	var pose := func(p: Vector2, teinte: Color, haut: float) -> void:
		a.set_color(teinte)
		a.set_normal(Vector3.UP)
		a.add_vertex(Vector3(p.x * s, haut, -p.y))
	var fonce := c.darkened(0.5)
	for k in tour.size():
		var p := tour[k]
		var q := tour[(k + 1) % tour.size()]
		var pp := milieu.lerp(p, 0.80)
		var qq := milieu.lerp(q, 0.80)
		for t: Array in [[milieu, c], [pp, c.darkened(0.12)], [qq, c.darkened(0.12)]]:
			pose.call(t[0], t[1], 0.0)
		for t: Array in [[pp, c.darkened(0.18)], [p, fonce], [q, fonce]]:
			pose.call(t[0], t[1], 0.0)
		for t: Array in [[pp, c.darkened(0.18)], [q, fonce], [qq, c.darkened(0.18)]]:
			pose.call(t[0], t[1], 0.0)
	for k in 6:
		var b := Vector2.from_angle(k * TAU / 6.0) * 0.0024
		var d := Vector2.from_angle((k + 1) * TAU / 6.0) * 0.0024
		for cote: float in [0.0004, -0.0004]:
			pose.call(oeil, c.darkened(0.70), cote)
			pose.call(oeil + b, fonce, cote)
			pose.call(oeil + d, fonce, cote)


static func bat_des_ailes(n: Node3D, t: float, vite := 1.0) -> void:
	var a := 0.75 + 0.62 * sin(t * 19.0 * vite) + 0.15 * sin(t * 5.0)
	(n.get_child(0) as Node3D).rotation.z = a
	(n.get_child(1) as Node3D).rotation.z = -a


## Un rouge-gorge tout rond. Enfants : aile gauche, aile droite, puis le corps.
static func oiseau(ou: Node3D) -> Node3D:
	var n := Node3D.new()
	ou.add_child(n)
	var brun := Color("8d7257")
	var roux := Color("e07a35")
	var clair := Color("f4ead6")
	for s: float in [1.0, -1.0]:
		var a := SurfaceTool.new()
		a.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bord := [
			Vector3(0, 0, 0.020),
			Vector3(0.030 * s, 0, 0.018),
			Vector3(0.062 * s, 0, -0.012),
			Vector3(0.030 * s, 0, -0.028),
			Vector3(0, 0, -0.026)
		]
		for k in range(1, 4):
			for q: int in [0, k, k + 1]:
				a.set_color(brun.darkened(0.12 * q))
				a.set_normal(Vector3.UP)
				a.add_vertex(bord[q])
		var aile := Formes.pose(n, a.commit(), Formes.matiere(Color.WHITE, 0.05))
		aile.position = Vector3(0.020 * s, 0.052, 0)
	if _oiseau:
		Formes.pose(n, _oiseau, Formes.matiere())
		return n
	var corps := Formes.pose(
		n, Formes.boule(0.030, [[-0.45, clair], [0.1, roux], [2.0, brun]], 14, 18), Formes.matiere()
	)
	corps.position = Vector3(0, 0.044, 0)
	corps.scale = Vector3(0.92, 0.95, 1.35)
	corps.rotation.x = -0.25
	var tete := Formes.pose(
		n, Formes.boule(0.020, [[0.15, roux], [2.0, brun]], 12, 16), Formes.matiere()
	)
	tete.position = Vector3(0, 0.078, 0.028)
	var bec := CylinderMesh.new()
	bec.top_radius = 0.0
	bec.bottom_radius = 0.0045
	bec.height = 0.013
	bec.radial_segments = 8
	bec.rings = 0
	Formes.pose(n, bec, Formes.matiere(Color("4c4038")), Vector3(0, 0.077, 0.052)).rotation.x = (
		PI / 2
	)
	var queue := BoxMesh.new()
	queue.size = Vector3(0.018, 0.004, 0.044)
	var sombre := Formes.matiere(brun.darkened(0.2))
	Formes.pose(n, queue, sombre, Vector3(0, 0.050, -0.056)).rotation.x = 0.3
	var patte := CylinderMesh.new()
	patte.top_radius = 0.0012
	patte.bottom_radius = 0.0012
	patte.height = 0.022
	patte.radial_segments = 5
	patte.rings = 0
	for s: float in [1.0, -1.0]:
		Formes.pose(n, patte, Formes.matiere(Color("6b5546")), Vector3(0.009 * s, 0.011, 0.002))
		var oeil := SphereMesh.new()
		oeil.radius = 0.0028
		oeil.height = 0.0056
		oeil.radial_segments = 8
		oeil.rings = 4
		Formes.pose(
			n, oeil, Formes.matiere(Color("17120f"), 0.9), Vector3(0.0155 * s, 0.083, 0.038)
		)
	_oiseau = Formes.soude(n, 2)
	return n


## posé : 0 en vol, 1 les ailes fermées.
static func ailes(n: Node3D, t: float, pose: float) -> void:
	var a := lerpf(0.2 + 1.05 * sin(t * 62.0), -1.25, pose)
	(n.get_child(0) as Node3D).rotation.z = a
	(n.get_child(1) as Node3D).rotation.z = -a


static func feuille(ou: Node3D) -> Node3D:
	var n := Node3D.new()
	ou.add_child(n)
	var a := SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dore := Color("d8842f")
	for k in 8:
		var bord := func(i: int, s: float) -> Vector3:
			var u := i / 8.0
			var l := 0.021 * sin(PI * pow(u, 0.85))
			return Vector3(l * s, 0.006 * s * s * sin(PI * u) + 0.004 * u, (u - 0.5) * 0.075)
		for s: float in [1.0, -1.0]:
			var suite := [bord.call(k, 0.0), bord.call(k, s), bord.call(k + 1, s)]
			suite.append_array([bord.call(k, 0.0), bord.call(k + 1, s), bord.call(k + 1, 0.0)])
			for v: Vector3 in suite:
				a.set_color(dore.darkened(0.25) if absf(v.x) < 0.001 else dore)
				a.set_normal(Vector3.UP)
				a.add_vertex(v)
	Formes.pose(n, a.commit(), Formes.matiere(Color.WHITE, 0.15))
	return n


## Une lueur qui scintille dans l'herbe : quelque chose est caché là.
static func lueur(ou: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 7
	p.lifetime = 1.8
	p.preprocess = 1.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.10
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.16
	p.angle_max = 90.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var im := Image.create(48, 48, true, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var v := (Vector2(x, y) - Vector2(23.5, 23.5)) / 23.5
			var etoile := maxf(0.0, 1.0 - (sqrt(absf(v.x)) + sqrt(absf(v.y))))
			var halo := 0.35 * pow(maxf(0.0, 1.0 - v.length()), 3.0)
			im.set_pixel(x, y, Color(1.0, 0.92, 0.62, clampf(etoile * 2.2 + halo, 0.0, 1.0)))
	im.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.albedo_color = Color(2.2, 1.9, 1.2)
	q.material = m
	p.mesh = q
	var fondu := Gradient.new()
	fondu.set_color(0, Color(1, 1, 1, 0))
	fondu.add_point(0.35, Color.WHITE)
	fondu.set_color(fondu.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fondu
	p.position.y = 0.06
	ou.add_child(p)
	return p
