class_name Verdure
extends RefCounted
## Ce qui pousse au jardin. La fiche d'un arbre ou d'un massif ne dit que l'essentiel (des boules de
## feuillage, des rangées de fleurs : atelier/maison/formes.py) ; ici, on en fait une maille : des
## touffes tournées vers nous, et des cartes peintes, debout. Voir shaders/maison/feuilles.gdshader.

## les plantes : huit cases en large, quatre rangs, celui du haut pour les touffes
const CARRES := 8.0
const HAUTEUR := 2.55  ## la plus grande tige qu'on sache noter (m)
const TOURNE := 2.39996323  ## l'angle des graines de tournesol : rien ne se superpose

static var _mailles := {}

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _coin := PackedVector2Array()
var _c := PackedColorArray()
var _zones := PackedByteArray()
var _i := PackedInt32Array()


static func en_a(ce: Dictionary) -> bool:
	return ce.has("feuilles") or ce.has("plantes")


static func maille(quoi: String) -> ArrayMesh:
	var garde: WeakRef = _mailles.get(quoi)
	if garde and garde.get_ref():
		return garde.get_ref()
	var m := Verdure.new()._pousse(Meubles.fiche(quoi))
	_mailles[quoi] = weakref(m)
	return m


## La matière, aux couleurs de ce meuble.
static func matiere() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/maison/feuilles.gdshader")
	m.set_shader_parameter("image", load("res://maison/verdure.png"))
	m.render_priority = Robe.DERNIER
	return m


func _pousse(ce: Dictionary) -> ArrayMesh:
	var tout := []
	for b: Array in ce.get("feuilles", []):
		_boule(b, tout)
	_eclaire(tout)
	for t: Dictionary in tout:
		_touffe(t)
	for r: Array in ce.get("plantes", []):
		_rang(r)
	var l := []
	l.resize(Mesh.ARRAY_MAX)
	l[Mesh.ARRAY_VERTEX] = _p
	l[Mesh.ARRAY_NORMAL] = _n
	l[Mesh.ARRAY_TEX_UV] = _uv
	l[Mesh.ARRAY_TEX_UV2] = _coin
	l[Mesh.ARRAY_COLOR] = _c
	l[Mesh.ARRAY_CUSTOM0] = _zones
	l[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	var format := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l, [], {}, format)
	var r := AABB(_p[0], Vector3.ZERO)
	for p in _p:
		r = r.expand(p)
	m.custom_aabb = r.grow(0.32)
	return m


## Une boule de feuillage : [espèce, centre, rayons, combien, taille, feuille, fleur, cœur, graine].
func _boule(b: Array, tout: Array) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = int(b[12]) * 7919 + int(b[7])
	var centre := Vector3(b[1], b[2], b[3])
	var rayon := Vector3(b[4], b[5], b[6])
	var n := int(b[7])
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var q := sqrt(maxf(1.0 - y * y, 0.0))
		var a := i * TOURNE + int(b[12])
		var d := Vector3(cos(a) * q, y, sin(a) * q)
		var f := g.randf_range(0.30, 0.62) if i % 5 == 4 else g.randf_range(0.76, 1.0)
		tout.append(
			{
				p = centre + d * rayon * f,
				n = (d / rayon).normalized(),
				jour = f,
				taille = (b[8] as float) * g.randf_range(0.82, 1.18),
				espece = int(b[0]),
				z = [int(b[9]), int(b[10]), int(b[11])],
				hasard = g.randf(),
				roule = g.randf_range(-1.5, 1.5)
			}
		)


## Le jour entre par le dessus et par les bords : ce qui est au cœur de l'arbre reste sombre.
func _eclaire(tout: Array) -> void:
	if tout.is_empty():
		return
	var r := AABB(tout[0].p, Vector3.ZERO)
	for t: Dictionary in tout:
		r = r.expand(t.p)
	var c := r.get_center()
	var d := (r.size * 0.5).max(Vector3(0.05, 0.05, 0.05))
	for t: Dictionary in tout:
		var q: Vector3 = (t.p - c) / d
		var bord := clampf(q.length() / 1.05, 0.0, 1.0)
		t.jour = clampf(0.10 + 0.25 * t.jour + 0.42 * bord * bord + 0.30 * q.y, 0.0, 1.0)
		t.n = (t.n + q.normalized() * 0.8 + Vector3(0, 0.35, 0)).normalized()


func _touffe(t: Dictionary) -> void:
	var k := _p.size()
	var u: float = t.espece * 0.25
	var cs := cos(t.roule) * (t.taille as float) * 0.5
	var sn := sin(t.roule) * (t.taille as float) * 0.5
	var miroir: bool = t.hasard > 0.5
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var x := -q.x if miroir else q.x
		_uv.append(Vector2(u + 0.125 + x * 0.123, 0.125 - q.y * 0.123))
		_coin.append(Vector2(q.x * cs - q.y * sn, q.x * sn + q.y * cs))
		_note(t.p, t.n, t.jour, t.hasard, t.z, 0.0)
	_i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


## Des plantes debout : [case, x, y, z, demi-côtés, combien, haut, large, feuille, fleur, cœur,
## graine].
func _rang(r: Array) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = int(r[12]) * 104729 + int(r[0]) * 31 + int(r[6])
	var n := int(r[6])
	var serre := maxf(r[4], r[5]) < 0.22
	for i in n:
		var a := i * PI / n + g.randf_range(-0.25, 0.25) if serre else g.randf_range(0.0, PI)
		var ou := Vector3(
			(
				r[1]
				+ (
					(r[4] as float)
					* (((i * 0.618 + g.randf() * 0.2) * 2.0) - floorf(i * 0.618) * 2.0 - 1.1)
				)
			),
			r[2],
			r[3] + (r[5] as float) * g.randf_range(-1.0, 1.0)
		)
		var h: float = (r[7] as float) * g.randf_range(0.84, 1.08)
		_carte(
			int(r[0]), ou, a, h, (r[8] as float) * h / r[7], [int(r[9]), int(r[10]), int(r[11])], g
		)


func _carte(
	quoi: int, ou: Vector3, a: float, h: float, l: float, z: Array, g: RandomNumberGenerator
) -> void:
	var k := _p.size()
	var cote := Vector3(cos(a), 0, sin(a)) * l * 0.5
	var face := Vector3(-sin(a), 0, cos(a))
	var penche := face * g.randf_range(-0.10, 0.10) * h + cote * g.randf_range(-0.16, 0.16)
	var miroir := g.randf() > 0.5
	var hasard := g.randf()
	for rang in 3:
		var y := rang * 0.5
		for s: float in [-1.0, 1.0]:
			var u := 0.5 + 0.485 * (-s if miroir else s)
			_uv.append(
				Vector2((quoi % 8 + u) / CARRES, (1.0 + quoi / 8 + 0.994 - 0.988 * y) * 0.25)
			)
			_coin.append(Vector2.ZERO)
			var p := ou + cote * s + Vector3(0, y * h, 0) + penche * y * y
			var n := (Vector3(0, 1.0, 0) + face * 0.25 + cote.normalized() * s * 0.25).normalized()
			_note(p, n, 0.35 + 0.55 * y, hasard, z, y * h)
	for rang in 2:
		var b := k + rang * 2
		_i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])


func _note(p: Vector3, n: Vector3, jour: float, hasard: float, z: Array, h: float) -> void:
	_p.append(p)
	_n.append(n)
	_c.append(Color(jour, hasard, 0.0))
	_zones.append_array([z[0], z[1], z[2], clampi(roundi(h / HAUTEUR * 255.0), 0, 255)])
