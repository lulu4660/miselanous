class_name Meuble
extends MeshInstance3D
## Un meuble posé dans la pièce : sa maille, ses couleurs, et la place qu'il y prend.

var o: Dictionary  ## {i, c, x, y, z, a} : lequel, ses couleurs, où, tourné de combien (voir Foyer)
var ce: Dictionary  ## sa fiche au catalogue
var m := ShaderMaterial.new()
var vert: MeshInstance3D  ## son feuillage, ses fleurs ; null : il n'en a pas
var mv: ShaderMaterial
var murs := 0  ## s'il est grand, ceux auxquels il tourne le dos : un bit par mur
var efface := 0  ## il bouchait la vue : encore tant d'images avant qu'il revienne
var place := {}  ## la boîte où il tient (voir Lieux.coupe)
var bac: Bac = null  ## son sable, si c'est le bac des chats
var battant: Chatiere = null  ## ce qui se balance dedans : une chatière
var porteur: Meuble = null  ## le meuble sur lequel il est posé


func _init(objet: Dictionary) -> void:
	o = objet
	ce = Meubles.fiche(o.i)
	mesh = Meubles.maille(o.i)
	material_override = m
	if Verdure.en_a(ce):
		vert = MeshInstance3D.new()
		vert.mesh = Verdure.maille(o.i)
		mv = Verdure.matiere()
		vert.material_override = mv
		add_child(vert)
	if ce.has("battant"):
		battant = Chatiere.new(o, ce)
		add_child(battant)
	if ce.has("bac"):
		mesh = Meubles.maille("bac_vide")
		bac = Bac.new(self)
		mv = bac.m
		add_child(bac)
	if ce.has("toile"):
		add_child(Toile.new(ce.toile))
	recolore()
	replace()
	extra_cull_margin = 0.02
	if (ce.get("taille", [1, 1, 1])[1] as float) < 0.03:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func recolore() -> void:
	Meubles.habille(m, o.i, o.get("c", 0))
	if battant:
		battant.recolore(o.get("c", 0))
	if mv:
		mv.set_shader_parameter("zones", m.get_shader_parameter("zones"))


func replace() -> void:
	position = Vector3(o.x, o.get("y", 0.0), o.z)
	rotation.y = o.get("a", 0.0)


func allume(force: float) -> void:
	m.set_shader_parameter("allume", force)


## 0 : posé ; 1 : on le déplace, et il va là ; -1 : là, il ne tient pas.
func choisi(comment: float) -> void:
	m.set_shader_parameter("choisi", comment)
	if mv:
		mv.set_shader_parameter("choisi", comment)


## Un arbre qu'on efface parce qu'il bouche la vue garde son ombre.
func montre(oui: bool) -> void:
	if vert == null:
		visible = oui
		return
	visible = true
	var ombre := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not oui:
		ombre = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	cast_shadow = ombre
	vert.cast_shadow = ombre


## D'un point du meuble à la pièce.
func vers(p: Vector3) -> Vector3:
	return Vector3(o.x, o.get("y", 0.0), o.z) + p.rotated(Vector3.UP, o.get("a", 0.0))


## Son feuillage, dans son repère à lui.
func houppe() -> AABB:
	var r := AABB()
	for b: Dictionary in ce.get("boites", []):
		if b.get("feuille", false):
			var d := Vector3(b.b[3], b.b[4], b.b[5])
			var q := AABB(Vector3(b.b[0], b.b[1], b.b[2]) - d, d * 2.0)
			r = r.merge(q) if r.has_volume() else q
	return r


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
