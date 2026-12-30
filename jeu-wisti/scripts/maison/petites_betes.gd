class_name PetitesBetes
## Le hérisson et l'écureuil du jardin, modelés à la main. Chacun est un nœud dont les enfants
## bougent : voir marche() et assis().

const PIQUANT := [Color("4a382c"), Color("e9d9b8")]
const MUSEAU := Color("a98a66")
const ROUX := Color("c1602a")
const CREME := Color("f6ead2")
const NOIR := Color("17120f")


## Une boule étirée, tournée par base, ajoutée à la maille. dessous : la couleur du ventre.
static func _galet(
	a: SurfaceTool, ou: Vector3, base: Basis, couleur: Color, dessous := Color.TRANSPARENT
) -> void:
	var n := 7
	var m := 12
	var normales := base.inverse().transposed()
	for i in n:
		for k in m:
			for q: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
				var u: float = PI * (i + q[0]) / n
				var v: float = TAU * (k + q[1]) / m
				var p := Vector3(sin(u) * cos(v), -cos(u), sin(u) * sin(v))
				var bas := smoothstep(0.0, -0.45, p.y) if dessous.a > 0.0 else 0.0
				a.set_color(couleur.lerp(Color(dessous, 1.0), bas))
				a.set_normal((normales * p).normalized())
				a.add_vertex(ou + base * p)


## Un piquant, ou une mèche : fin au bout. e : par où sort la peau.
static func _poil(
	a: SurfaceTool, p: Vector3, vers: Vector3, large: float, e: Vector3, base: Color, bout: Color
) -> void:
	var cote := vers.cross(Vector3.UP if absf(vers.normalized().y) < 0.9 else Vector3.RIGHT)
	cote = cote.normalized() * large
	var haut := cote.cross(vers).normalized() * large
	var bord := [p + cote, p - cote * 0.5 + haut, p - cote * 0.5 - haut]
	for k in 3:
		for q: Array in [[bord[k], base], [bord[(k + 1) % 3], base], [p + vers, bout]]:
			a.set_color(q[1])
			a.set_normal(((q[0] as Vector3) - p + e * large * 1.4).normalized())
			a.add_vertex(q[0])


static func _taille(x: float, y: float, z: float, penche := 0.0) -> Basis:
	return Basis(Vector3.RIGHT, penche) * Basis.from_scale(Vector3(x, y, z))


static func _neuf(ou: Node3D, nom: String, a: SurfaceTool, brille := 0.12) -> MeshInstance3D:
	var mi := Formes.pose(ou, a.commit(), Formes.matiere(Color.WHITE, brille))
	mi.name = nom
	return mi


static func _maille() -> SurfaceTool:
	var a := SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	return a


## Vingt centimètres, un manteau de piquants, un petit nez qui n'arrête pas.
static func herisson(ou: Node3D) -> Node3D:
	var n := Node3D.new()
	ou.add_child(n)
	var dos := Node3D.new()
	dos.name = "Dos"
	n.add_child(dos)
	var a := _maille()
	var r := Vector3(0.062, 0.056, 0.090)
	_galet(a, Vector3.ZERO, Basis.from_scale(r * 0.94), PIQUANT[0], MUSEAU)
	var g := RandomNumberGenerator.new()
	g.seed = 3
	for i in 430:  # les piquants, couchés vers l'arrière
		var y := 1.0 - 1.18 * (i + 0.5) / 430.0
		var t := i * 2.39996
		var d := Vector3(sqrt(1.0 - y * y) * cos(t), y, sqrt(1.0 - y * y) * sin(t))
		if d.z > 0.90 and d.y < 0.30:
			continue  # la place de la frimousse
		var e := (d / r).normalized()
		var vers := e + Vector3(g.randfn(0, 0.16), 0.10, -0.62 + g.randfn(0, 0.12))
		if d.z > 0.62:  # la frange, au-dessus du front
			vers.z += 0.75
		var claire: Color = PIQUANT[1].darkened(g.randf_range(0.0, 0.28))
		_poil(
			a,
			d * r * 0.95,
			vers.normalized() * g.randf_range(0.019, 0.027),
			0.003,
			e,
			PIQUANT[0],
			claire
		)
	_neuf(dos, "Piquants", a, 0.05)
	var tete := Node3D.new()
	tete.name = "Tete"
	n.add_child(tete)
	a = _maille()
	_galet(a, Vector3(0, 0, 0.0), _taille(0.034, 0.031, 0.036), MUSEAU)
	_galet(a, Vector3(0, -0.006, 0.030), _taille(0.017, 0.015, 0.030, 0.12), MUSEAU.lightened(0.12))
	for s: float in [1.0, -1.0]:
		_galet(a, Vector3(0.027 * s, 0.022, -0.002), _taille(0.011, 0.012, 0.004), Color("7d6046"))
	_neuf(tete, "Frimousse", a, 0.06)
	a = _maille()
	_galet(a, Vector3(0, -0.005, 0.060), _taille(0.0062, 0.0056, 0.0060), NOIR)
	for s: float in [1.0, -1.0]:
		_galet(a, Vector3(0.0185 * s, 0.007, 0.025), _taille(0.0042, 0.0046, 0.0042), NOIR)
	_neuf(tete, "Nez", a, 1.0)
	for k in 4:
		a = _maille()
		_galet(a, Vector3(0, -0.012, 0.006), _taille(0.0105, 0.020, 0.0135), Color("6d5440"))
		_neuf(n, "Patte%d" % k, a, 0.05)
	marche_herisson(n, 0.0, 0.0)
	return n


## roule : 0 il trottine, 1 il est en boule.
static func marche_herisson(n: Node3D, pas: float, roule: float) -> void:
	var dos: Node3D = n.get_node("Dos")
	var haut := lerpf(0.060, 0.058, roule)
	dos.position = Vector3(
		0, haut + 0.003 * absf(sin(pas)) * (1.0 - roule), lerpf(-0.012, 0, roule)
	)
	dos.scale = Vector3(1, 1, 1).lerp(Vector3(1.02, 1.12, 0.76), roule)
	dos.rotation = Vector3(-0.10 * (1.0 - roule), 0, 0.05 * sin(pas) * (1.0 - roule))
	var tete: Node3D = n.get_node("Tete")
	tete.position = Vector3(0, 0.043, 0.066).lerp(Vector3(0, 0.040, 0.020), roule)
	tete.scale = Vector3.ONE * lerpf(1.0, 0.55, roule)
	tete.rotation.x = 0.16 + 0.10 * sin(pas * 0.9)
	for k in 4:
		var s := 1.0 if k % 2 else -1.0
		var devant := 1.0 if k < 2 else -1.0
		var p := sin(pas + (0.0 if k in [0, 3] else PI))
		var q: Node3D = n.get_node("Patte%d" % k)
		q.position = Vector3(0.036 * s, 0.024 + 0.006 * maxf(p, 0.0), 0.046 * devant + 0.014 * p)
		q.scale = Vector3.ONE * maxf(1.0 - roule, 0.01)


## Un écureuil roux : tout en queue, les oreilles en pinceau.
static func ecureuil(ou: Node3D) -> Node3D:
	var n := Node3D.new()
	ou.add_child(n)
	var tronc := Node3D.new()  # il pivote aux hanches
	tronc.name = "Tronc"
	n.add_child(tronc)
	var a := _maille()
	_galet(a, Vector3(0, 0.0, 0.0), _taille(0.038, 0.037, 0.044), ROUX, CREME)
	_galet(a, Vector3(0, 0.003, 0.034), _taille(0.031, 0.032, 0.042), ROUX, CREME)
	_neuf(tronc, "Corps", a)
	var tete := Node3D.new()
	tete.name = "Tete"
	tronc.add_child(tete)
	a = _maille()
	_galet(a, Vector3.ZERO, _taille(0.023, 0.022, 0.026), ROUX, CREME)
	_galet(a, Vector3(0, -0.006, 0.020), _taille(0.011, 0.010, 0.014), ROUX.lightened(0.2), CREME)
	for s: float in [1.0, -1.0]:
		var o := Basis(Vector3.BACK, -0.28 * s)
		_galet(a, Vector3(0.013 * s, 0.026, -0.006), o * _taille(0.006, 0.014, 0.004), ROUX)
		_galet(
			a, Vector3(0.017 * s, 0.042, -0.009), o * _taille(0.003, 0.012, 0.003), Color("7e3b1c")
		)
	_neuf(tete, "Frimousse", a)
	a = _maille()
	_galet(a, Vector3(0, -0.003, 0.034), _taille(0.0034, 0.0030, 0.0030), Color("4a2a22"))
	for s: float in [1.0, -1.0]:
		_galet(a, Vector3(0.0185 * s, 0.004, 0.011), _taille(0.0042, 0.0054, 0.0050), NOIR)
	_neuf(tete, "Yeux", a, 1.0)
	for s: float in [1.0, -1.0]:
		a = _maille()
		_galet(
			a, Vector3(0, -0.012, 0.004), _taille(0.0065, 0.019, 0.0075, 0.2), ROUX.darkened(0.08)
		)
		_neuf(tronc, "Bras%d" % int(s > 0.0), a)
		a = _maille()
		_galet(a, Vector3(0, 0.0, 0.0), _taille(0.015, 0.024, 0.027), ROUX.darkened(0.05))
		_galet(a, Vector3(0, -0.020, 0.012), _taille(0.008, 0.007, 0.024), ROUX.darkened(0.16))
		_neuf(n, "Cuisse%d" % int(s > 0.0), a)
	a = _maille()
	_galet(a, Vector3.ZERO, _taille(0.010, 0.011, 0.010), Color("8a5a2b"))
	_galet(a, Vector3(0, 0.007, 0), _taille(0.0108, 0.005, 0.0108), Color("5f4426"))
	_neuf(tronc, "Noisette", a, 0.5)
	var h := RandomNumberGenerator.new()
	h.seed = 8
	var avant := n  # la queue : des touffes de plus en plus légères, chacune portée par la précédente
	for i in 7:
		var q := Node3D.new()
		q.name = "Q%d" % i
		avant.add_child(q)
		a = _maille()
		var gros: float = [0.012, 0.018, 0.023, 0.026, 0.026, 0.022, 0.013][i]
		var ton := ROUX.lerp(Color("dd8443"), i / 7.0)
		_galet(a, Vector3(0, 0, -0.015), _taille(gros, gros, 0.024), ton.darkened(0.12))
		for k in 46:  # la fourrure, de longues mèches soufflées vers le bout
			var t := k * 2.39996
			var e := Vector3(cos(t), sin(t), 0.0)
			var p := e * gros * 0.80 + Vector3(0, 0, -0.030 * (k + 0.5) / 46.0)
			var vers := (e * h.randf_range(0.55, 0.85) + Vector3(0, 0, -1)).normalized()
			var long := h.randf_range(0.024, 0.036) * (0.75 if i == 0 else 1.0)
			_poil(a, p, vers * long, 0.0062, e, ton, ton.lightened(h.randf_range(0.04, 0.20)))
		_neuf(q, "Touffe", a)
		avant = q
	bouge_ecureuil(n, 0.0, 1.0, 0.0)
	return n


## bond : où il en est de son bond (0 à 1) ; assis : dressé sur ses pattes arrière ; grignote : le
## temps, quand il mange.
static func bouge_ecureuil(n: Node3D, bond: float, assis: float, grignote: float) -> void:
	var tend := sin(bond * TAU) * (1.0 - assis)
	var tronc: Node3D = n.get_node("Tronc")
	tronc.position = Vector3(0, lerpf(0.040, 0.046, assis), -0.012)
	tronc.rotation.x = lerpf(-0.12 + 0.30 * tend, -1.12, assis)
	var tete: Node3D = tronc.get_node("Tete")
	tete.position = Vector3(0, lerpf(0.020, 0.010, assis), 0.080)
	tete.rotation.x = lerpf(0.10 - 0.2 * tend, 1.10 + 0.05 * sin(grignote * 23.0), assis)
	for k in 2:
		var s := 1.0 if k else -1.0
		var bras: Node3D = tronc.get_node("Bras%d" % k)
		bras.position = Vector3(lerpf(0.017, 0.012, assis) * s, lerpf(-0.012, -0.024, assis), 0.052)
		bras.rotation = Vector3(lerpf(-0.7 * tend, -1.0, assis), 0, -0.35 * s * assis)
		var cuisse: Node3D = n.get_node("Cuisse%d" % k)
		cuisse.position = Vector3(0.024 * s, 0.028, -0.016)
		cuisse.rotation.x = 0.75 * tend
	var noix: Node3D = tronc.get_node("Noisette")
	noix.visible = assis > 0.6
	noix.position = Vector3(0, -0.043, 0.068 + 0.0015 * sin(grignote * 23.0))
	var q: Node3D = n
	for i in 7:
		q = q.get_node("Q%d" % i)
		q.position = Vector3(0, 0.040, -0.044) if i == 0 else Vector3(0, 0, -0.028)
		# assis, elle remonte le long du dos et s'enroule au bout ; en course, elle flotte derrière
		var courbe: float = [1.05, 0.52, 0.20, -0.05, -0.25, -0.60, -0.75][i]
		var ondule := 0.22 * sin(bond * TAU - i * 0.7)
		q.rotation.x = lerpf(
			ondule + (0.12 if i == 0 else 0.0), courbe + 0.02 * sin(grignote * 2.0), assis
		)
