class_name Meuble
extends MeshInstance3D
## Un meuble posé dans la pièce : sa maille, ses couleurs, et la place qu'il y prend.

var o: Dictionary  ## {i, c, x, y, z, a} : lequel, ses couleurs, où, tourné de combien (voir Foyer)
var ce: Dictionary  ## sa fiche au catalogue
var m := ShaderMaterial.new()
var murs := 0  ## s'il est grand, ceux auxquels il tourne le dos : un bit par mur
var efface := 0  ## il bouchait la vue : encore tant d'images avant qu'il revienne
var place := {}  ## la boîte où il tient (voir Lieux.coupe)
var porteur: Meuble = null  ## le meuble sur lequel il est posé


func _init(objet: Dictionary) -> void:
	o = objet
	ce = Meubles.fiche(o.i)
	mesh = Meubles.maille(o.i)
	material_override = m
	recolore()
	replace()
	extra_cull_margin = 0.02
	if ce.get("taille", [1, 1, 1])[1] < 0.03:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func recolore() -> void:
	Meubles.habille(m, o.i, o.get("c", 0))


func replace() -> void:
	position = Vector3(o.x, o.get("y", 0.0), o.z)
	rotation.y = o.get("a", 0.0)


func allume(force: float) -> void:
	m.set_shader_parameter("allume", force)


## 0 : posé ; 1 : on le déplace, et il va là ; -1 : là, il ne tient pas.
func choisi(comment: float) -> void:
	m.set_shader_parameter("choisi", comment)


## D'un point du meuble à la pièce.
func vers(p: Vector3) -> Vector3:
	return Vector3(o.x, o.get("y", 0.0), o.z) + p.rotated(Vector3.UP, o.get("a", 0.0))


## Ses boîtes dans la pièce : [milieu, demi-tailles, angle, zone, sans ombre].
func boites() -> Array:
	return boites_de(o, ce)


static func boites_de(o: Dictionary, ce: Dictionary) -> Array:
	var l := []
	var a: float = o.get("a", 0.0)
	var ici := Vector3(o.x, o.get("y", 0.0), o.z)
	for b: Dictionary in ce.get("boites", []):
		var v: Array = b.b
		l.append(
			[
				ici + Vector3(v[0], v[1], v[2]).rotated(Vector3.UP, a),
				Vector3(v[3], v[4], v[5]),
				a + deg_to_rad(v[6]),
				b
			]
		)
	return l


## La place qu'il prend au sol : quatre coins (x, z).
static func pied(o: Dictionary, ce: Dictionary, marge := 0.0) -> PackedVector2Array:
	var t: Array = ce.taille
	var c: Array = ce.coin
	var a: float = o.get("a", 0.0)
	var p := PackedVector2Array()
	var x0: float = c[0] - marge
	var z0: float = c[2] - marge
	var x1: float = c[0] + t[0] + marge
	var z1: float = c[2] + t[2] + marge
	for q: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
		var v := Vector3(q.x, 0, q.y).rotated(Vector3.UP, a)
		p.append(Vector2(v.x + o.x, v.z + o.z))
	return p
