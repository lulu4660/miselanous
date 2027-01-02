class_name Jardin
extends Node3D
## Le jardin derrière la maison : le grand ciel, les prés et les arbres d'à côté, l'herbe qui pousse
## entre les allées, les clôtures, et la façade par où l'on rentre. Le reste (sol, meubles, lumière)
## est celui d'une pièce comme les autres (salle.gd).

const FACADE := 3  ## le mur de la maison ; les trois autres sont des clôtures
const TOIT := "toit"
const RAYON := 60.0  ## celui du ciel
const AUTOUR := 2.4  ## l'herbe continue un peu derrière les clôtures (m)
const BRINS := 6500
const DEHORS := 34.0  ## combien de touffes au mètre carré, chez les voisins
const PRES := ["gazon", 0]
## Les arbres d'à côté : de combien ils sont derrière la clôture, et où le long d'elle (0 à 1).
const VOISINS := [
	["chene", 0, 0.06, 4.2, 1.15],
	["bouleau", 0, 0.30, 2.6, 1.0],
	["cerisier", 0, 0.52, 5.4, 1.2],
	["saule", 0, 0.76, 4.6, 1.2],
	["grand_sapin", 0, 0.98, 4.8, 1.25],
	["pommier", 1, 0.25, 3.0, 1.1],
	["chene", 1, 0.80, 5.0, 1.0],
	["bouleau", 2, 0.30, 4.0, 1.1],
	["magnolia", 2, 0.85, 3.4, 1.1],
]

var s: Salle
var passants: Passants
var a_semer := false  ## un meuble a bougé : l'herbe repousse là où il était

var terrain := Terrain.new()

var _averse: Averse
var _ciel := ShaderMaterial.new()
var _pieces: Array[ShaderMaterial] = []  ## ce qu'on voit derrière chaque vitre
var _heure: HeureDehors
var _lampes := 0.0
var _herbe := MultiMeshInstance3D.new()
var _brins := ShaderMaterial.new()


## Ce qu'il a sous les pattes, pour le bruit de ses pas : herbe, pierre ou bois.
static func pas(salle: Salle, p: Vector3) -> String:
	var sol: String = salle.plan.sol.i
	for mi in salle.tapis:
		var o: Dictionary = mi.get_meta("o")
		var q := Poser.tourne(Vector2(p.x - o.x, p.z - o.z), -(o.get("a", 0.0) as float))
		if Poser.rect(o).has_point(q):
			sol = o.t
	if sol in ["terrasse", "terrasse_bois"]:
		return "bois"
	for dur: String in ["gravier", "galets", "dalles", "pave", "carreaux", "cour"]:
		if dur in sol and sol != "dalles_herbe":
			return "pave"
	return "herbe"


func _init(salle: Salle) -> void:
	name = "Jardin"
	s = salle


func _ready() -> void:
	_fait_le_ciel()
	_fait_les_pres()
	for v: Array in VOISINS:
		_plante(v[0], v[1], v[2], v[3], v[4])
	_brins.shader = load("res://shaders/maison/brins.gdshader")
	_brins.set_shader_parameter("image", load("res://maison/verdure.png"))
	_brins.render_priority = Robe.DERNIER
	_herbe.material_override = _brins
	_herbe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_herbe)
	s.au_sol.append(_brins)
	add_child(terrain)
	seme()
	passants = Passants.new(s)
	add_child(passants)
	var b := s.bornes
	_averse = Averse.new(Vector4(b.position.x, b.position.y, b.end.x, b.end.y))
	add_child(_averse)


func _process(_delta: float) -> void:
	if a_semer:
		a_semer = false
		seme()


func _fait_le_ciel() -> void:
	var boule := SphereMesh.new()
	boule.radius = RAYON
	boule.height = RAYON * 2.0
	boule.radial_segments = 48
	boule.rings = 24
	_ciel.shader = load("res://shaders/dehors/ciel.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = boule
	mi.material_override = _ciel
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _fait_les_pres() -> void:
	var m := Salle.ombreur("pre")
	Meubles.revet(m, "sols", PRES[0], PRES[1])
	var q := PlaneMesh.new()
	q.size = Vector2(RAYON, RAYON) * 1.9
	q.subdivide_width = 24
	q.subdivide_depth = 24
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(s.bornes.get_center().x, -0.012, s.bornes.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Un arbre chez les voisins : il ne fait pas d'ombre ici, et personne n'y grimpe.
func _plante(quoi: String, k: int, u: float, loin: float, taille: float) -> void:
	var b := s.bouts(k)
	var p := s.sur_le_mur(k, lerpf(b.x, b.y, u), 0.0, -loin)
	var m := Meuble.new({i = quoi, c = 0, x = p.x, y = -0.05, z = p.z, a = u * 9.0})
	m.scale = Vector3.ONE * taille
	for n: MeshInstance3D in [m, m.vert]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.mv.set_shader_parameter("loin_de_tout", 1.0)
	add_child(m)


## L'heure qu'il est : le ciel peint du moment, et la lumière derrière les vitres de la maison.
func dit(heure: HeureDehors, lampes: float) -> void:
	_ciel.set_shader_parameter("image", load(HeureDehors.D + heure.ciel()))
	_ciel.set_shader_parameter("clair", heure.vaut("ciel"))
	var teintes := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color("#d9cfbd")])
	for k in 3:
		teintes[k] = Meubles.couleurs(fiche_de(s.plan, k), s.plan.clotures[k].get("c", 0))[0]
	for m in s.au_sol:
		m.set_shader_parameter("teintes_clotures", teintes)
		m.set_shader_parameter("ciel", load(HeureDehors.D + heure.ciel()))
		m.set_shader_parameter("clair", heure.vaut("ciel"))
		m.set_shader_parameter("clotures", hauteurs(s))
	_heure = heure
	_averse.montre(heure.temps())
	passants.temps = heure.temps()
	_lampes = lampes
	for m in _pieces:
		m.set_shader_parameter("ciel", load(HeureDehors.D + heure.ciel()))
		m.set_shader_parameter("clair", heure.vaut("ciel"))
		m.set_shader_parameter("lampe_allumee", lampes)


# ---------------------------------------------------------------- l'herbe


## L'herbe pousse partout où il n'y a ni allée, ni pierre, ni meuble.
func seme() -> void:
	var ce := Meubles.revetement("sols", s.plan.sol.i)
	var ici: Dictionary = ce.get("brins", {})
	var dehors: Dictionary = Meubles.revetement("sols", PRES[0]).brins
	var g := RandomNumberGenerator.new()
	g.seed = 7
	var gene := _gene()
	var r := s.bornes
	var tout := r.grow(AUTOUR)
	var serre: float = minf(ici.get("serre", 0.0), BRINS / r.get_area() * 0.75)
	var places: Array[Transform3D] = []
	var quoi: Array[Color] = []
	for i in roundi(maxf(serre, DEHORS) * tout.get_area()):
		var p := Vector2(g.randf_range(tout.position.x, tout.end.x), 0.0)
		p.y = g.randf_range(tout.position.y, r.end.y - 0.05)
		var au_sort := Vector3(g.randf(), g.randf(), g.randf())
		var dedans := r.grow(-0.03).has_point(p)
		if absf(r.position.x - p.x) < 0.05 or absf(r.end.x - p.x) < 0.05:
			continue
		var sorte := ici if dedans else dehors
		if sorte.is_empty() or (not dedans and au_sort.x > DEHORS / maxf(serre, DEHORS)):
			continue
		if dedans and _pris(gene, p):
			continue
		var cases: Array = sorte.cases
		var k := int(cases[int(au_sort.y * cases.size()) % cases.size()])
		var fleur := k > 1
		if fleur and au_sort.z > 0.45:
			k = 0
			fleur = false
		var h: float = sorte.h * (0.75 + 0.6 * au_sort.z) * (2.1 if fleur else 1.0)
		var large := h * (0.75 if fleur else 0.95)
		var b := Basis(Vector3.UP, au_sort.x * TAU).scaled(Vector3(large, h, large))
		places.append(Transform3D(b, Vector3(p.x, 0.0, p.y)))
		quoi.append(Color(k, au_sort.y, h, 1.0 if fleur else 0.0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _brin()
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		mm.set_instance_custom_data(i, quoi[i])
	mm.custom_aabb = AABB(
		Vector3(tout.position.x, 0, tout.position.y), Vector3(tout.size.x, 0.6, tout.size.y)
	)
	_herbe.multimesh = mm
	var l := Meubles.couleurs(
		ce if not ici.is_empty() else Meubles.revetement("sols", PRES[0]), _c()
	)
	_brins.set_shader_parameter("couleurs", PackedColorArray(l))
	terrain.seme(r, ici, l, gene)


func _c() -> Variant:
	var ici := Meubles.revetement("sols", s.plan.sol.i).has("brins")
	return s.plan.sol.get("c", 0) if ici else PRES[1]


## Ce qui empêche l'herbe de pousser : [milieu, demi-tailles, angle, rond, allée].
func _gene() -> Array:
	var l := []
	for t in s.tapis:
		var o: Dictionary = t.get_meta("o")
		var rond: bool = Meubles.revetement("tapis", o.t).get("rond", false)
		l.append([Vector2(o.x, o.z), Salle.taille_du_tapis(o) * 0.5, o.get("a", 0.0), rond, true])
	for m in s.meubles:
		for b in m.boites():
			if b[0].y - b[1].y < 0.08 and not b[3].get("feuille", false):
				l.append([Vector2(b[0].x, b[0].z), Vector2(b[1].x, b[1].z), b[2], false, false])
		if m.boites().is_empty() and m.ce.taille[1] < 0.1 and m.ce.get("pose", "") == "sol":
			l.append(
				[
					Vector2(m.o.x, m.o.z),
					Vector2(m.ce.taille[0], m.ce.taille[2]) * 0.46,
					m.o.a,
					false,
					false
				]
			)
	return l


static func _pris(gene: Array, p: Vector2) -> bool:
	for q: Array in gene:
		var d: Vector2 = p - q[0]
		if absf(d.x) + absf(d.y) > q[1].x + q[1].y + 0.1:
			continue
		var c := cos(q[2])
		var e := Vector2(d.x * c - d.y * sin(q[2]), d.x * sin(q[2]) + d.y * c).abs()
		if (q[3] and e.length() < q[1].x) or (not q[3] and e.x < q[1].x and e.y < q[1].y):
			return true
	return false


## Une touffe : une carte qui plie.
static func _brin() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	for k in 3:
		for x: float in [-1.0, 1.0]:
			p.append(Vector3(0.5 * x, k * 0.5, 0))
			uv.append(Vector2(0.5 + 0.5 * x, 1.0 - k * 0.5))
		if k < 2:
			var b := k * 2
			i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


# ---------------------------------------------------------------- la clôture et la façade


static func fiche_de(plan: Dictionary, k: int) -> Dictionary:
	return Meubles.fiche("cloture_" + str(plan.clotures[k].i))


## Au-dessus de quoi le soleil passe, de chaque côté.
static func hauteurs(salle: Salle) -> Vector4:
	var h := Vector4(0, 0, 0, salle.haut + 0.5)
	for k in 3:
		h[k] = fiche_de(salle.plan, k).haut
	return h


## Un pan de clôture, répété d'un bout à l'autre ; il s'étire un peu pour tomber juste.
static func cloture(salle: Salle, k: int, dans: Node3D) -> void:
	var c: Dictionary = salle.plan.clotures[k]
	_repete(salle, k, dans, "cloture_" + str(c.i), c.get("c", 0), 0.0)


## Le toit au-dessus du mur de la maison, et ce qu'on devine derrière ses vitres.
func facade(dans: Node3D) -> void:
	_repete(s, FACADE, dans, TOIT, 0, s.haut)
	_pieces.clear()
	for t: Dictionary in s.trous(FACADE):
		var ce := Meubles.fiche(t.i)
		var q := QuadMesh.new()
		q.size = Vector2(ce.large, ce.haut)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := Salle.ombreur("dedans")
		m.set_shader_parameter("taille", q.size)
		_pieces.append(m)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = s.sur_le_mur(FACADE, t.u, t.get("bas", ce.bas) + ce.haut * 0.5, -0.22)
		if ce.has("battant"):  # plus loin, plus grand : le chat a la place d'y disparaître
			q.size = Vector2(1.1, 0.9)
			mi.position = s.sur_le_mur(FACADE, t.u, 0.45, -1.0)
		mi.rotation.y = Salle.TOURS[FACADE]
		dans.add_child(mi)
	if _heure:
		dit(_heure, _lampes)


## La nuit, la lumière de la maison déborde sur la terrasse.
func fenetres_allumees() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for t: Dictionary in s.trous(FACADE):
		var ce := Meubles.fiche(t.i)
		if ce.has("battant"):
			continue
		var y: float = t.get("bas", ce.bas) + ce.haut * 0.55
		(
			l
			. append(
				{
					ou = s.sur_le_mur(FACADE, t.u, y, 0.10),
					rayon = 0.30,
					couleur = Vector3(1.0, 0.62, 0.30) * 0.55 * (ce.large as float),
					abat = 0.0,
					flamme = false,
					halo = 0.0,
					fenetre = true,
				}
			)
		)
	return l


static func _repete(salle: Salle, k: int, dans: Node3D, quoi: String, c: Variant, y: float) -> void:
	var ce := Meubles.fiche(quoi)
	var b := salle.bouts(k)
	var n := maxi(roundi((b.y - b.x) / ce.large), 1)
	var pas := (b.y - b.x) / n
	var modele := Meuble.new({i = quoi, c = c, x = 0.0, z = 0.0})
	for quel: MeshInstance3D in [modele, modele.vert]:
		if quel == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quel.mesh
		mm.instance_count = n
		var base := (
			Basis(Vector3.UP, Salle.TOURS[k]) * Basis.from_scale(Vector3(pas / ce.large, 1, 1))
		)
		for i in n:
			var p := salle.sur_le_mur(k, b.x + (i + 0.5) * pas, y)
			mm.set_instance_transform(i, Transform3D(base, p))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = quel.material_override
		dans.add_child(mi)
	modele.free()
