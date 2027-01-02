# gdlint: disable=max-public-methods
class_name Salle
extends Node3D
## Une pièce de la maison, montée d'après sa description (Foyer) : le sol, quatre murs percés de
## portes et de fenêtres, les plinthes, le jardin derrière, et tous les meubles. Elle dit aussi à la
## lumière (Rayons) ce qu'elle contient. Les murs : 0 au fond (z le plus petit), 1 à gauche, 2 à
## droite, 3 devant.

signal changee  ## un meuble est arrivé, parti, ou a bougé

const VERS := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
const TOURS: Array[float] = [0.0, PI / 2.0, -PI / 2.0, PI]
const PLINTHE := 0.085
const REBORD := 0.12  ## vu d'en haut, l'épaisseur des murs
const DEHORS := 2.6  ## le jardin peint, derrière chaque mur
const JARDIN := Vector2(6.4, 4.2)
const OMBRES := 1024  ## l'image des ombres au pied des meubles

var plan := {}
var bornes := Rect2(-2.4, -2.0, 4.8, 4.6)
var haut := 2.6
var meubles: Array[Meuble] = []
var jardins: Array[ShaderMaterial] = []
var dalles: Array[ShaderMaterial] = []
var tapis: Array[MeshInstance3D] = []
var au_sol: Array[ShaderMaterial] = []  ## les sols et tapis, où tombent les ombres des chats
var rideaux: Array[Rideaux] = []
var jardin: Jardin  ## dehors, tout ce qui est autour ; null dans la maison

var _pelouse: MeshInstance3D
var _cotes: Array[Node3D] = []
var _bords: Array[Node3D] = []  ## le sol qui continue, sous la caméra quand elle a passé un mur
var _murs: Array[MeshInstance3D] = []
var _sol: MeshInstance3D
var _plafond: MeshInstance3D
var _vue: SubViewport
var _d_en_haut := false
var _pieds: Node2D


func _init() -> void:
	name = "Salle"
	_vue = SubViewport.new()
	_vue.size = Vector2i(OMBRES, OMBRES)
	_vue.disable_3d = true
	_vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var blanc := ColorRect.new()
	blanc.size = _vue.size
	_vue.add_child(blanc)
	_pieds = Node2D.new()
	_vue.add_child(_pieds)
	add_child(_vue)


## Tout refaire : on entre dans une autre pièce.
func monte(p: Dictionary) -> void:
	plan = p
	bornes = Rect2(p.bornes[0], p.bornes[1], p.bornes[2] - p.bornes[0], p.bornes[3] - p.bornes[1])
	haut = p.get("haut", 2.6)
	for c in _cotes:
		c.queue_free()
	for q: Array in [meubles, tapis]:
		for n: Node in q:
			n.queue_free()
		q.clear()
	for n: Node in [_sol, _plafond, jardin] + _bords:
		if n:
			n.queue_free()
	jardin = null
	_cotes.clear()
	_murs.clear()
	au_sol.clear()
	for k in 4:
		var c := Node3D.new()
		add_child(c)
		_cotes.append(c)
		_murs.append(null)
	_fait_le_sol()
	_fait_le_plafond()
	refait_les_murs()
	for o: Dictionary in p.objets:
		pose(o, false)
	ombres_au_sol()
	if a_ciel_ouvert():
		jardin = Jardin.new(self)
		add_child(jardin)
		_plafond.visible = false
		refait_le_mur(Jardin.FACADE)


## Le jardin : des clôtures au lieu des murs, et le ciel au lieu du plafond.
func a_ciel_ouvert() -> bool:
	return plan.get("genre", "") == Foyer.JARDIN


# ---------------------------------------------------------------- le sol, le plafond


func _plan(taille: Vector2, m: Material) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = taille
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func ombreur(nom: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/maison/%s.gdshader" % nom)
	return m


func _fait_le_sol() -> void:
	var m := ombreur("sol")
	_sol = _plan(bornes.size, m)
	_sol.position = Vector3(bornes.get_center().x, 0, bornes.get_center().y)
	add_child(_sol)
	m.set_shader_parameter("poses", _vue.get_texture())
	au_sol.append(m)
	_bords.clear()
	for k in 4:
		var b := _plan(Vector2(bouts(k).y - bouts(k).x + 2.0, 1.0), m)
		b.position = sur_le_mur(k, (bouts(k).x + bouts(k).y) * 0.5, 0.0, -0.5)
		b.rotation.y = TOURS[k]
		b.visible = false
		add_child(b)
		_bords.append(b)
	peint_le_sol()


func peint_le_sol() -> void:
	var m: ShaderMaterial = _sol.material_override
	Meubles.revet(m, "sols", plan.sol.i, plan.sol.get("c", 0))
	var herbe := Meubles.revetement("sols", plan.sol.i).has("brins")
	m.set_shader_parameter("herbeux", 1.0 if herbe else 0.0)
	m.set_shader_parameter("cire", Meubles.revetement("sols", plan.sol.i).get("cire", 0.4))


func _fait_le_plafond() -> void:
	var m := ombreur("mur")
	_plafond = _plan(bornes.size, m)
	_plafond.position = Vector3(bornes.get_center().x, haut, bornes.get_center().y)
	_plafond.rotation.x = PI
	add_child(_plafond)
	m.set_shader_parameter("mur", 4)
	peint_le_plafond()


func peint_le_plafond() -> void:
	Meubles.revet(_plafond.material_override, "papiers", "uni", [plan.plafond, plan.plafond])


## Vu d'en haut, un mur a une épaisseur.
func _fait_le_rebord(k: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var b := bouts(k)
	var q := [
		[b.x - REBORD, 0.0], [b.y + REBORD, 0.0], [b.y + REBORD, REBORD], [b.x - REBORD, REBORD]
	]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(Vector2(q[i][0], q[i][1]))
		st.add_vertex(sur_le_mur(k, q[i][0], haut, -q[i][1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = ombreur("rebord")
	mi.visible = not _plafond.visible
	mi.set_meta("rebord", true)
	_cotes[k].add_child(mi)


## On regarde d'en haut : plus de plafond, et l'on voit la tranche des murs.
func montre_le_rebord(oui: bool) -> void:
	_d_en_haut = oui
	if a_ciel_ouvert():
		return
	_plafond.visible = not oui
	for c in _cotes:
		for n in c.get_children():
			if n.has_meta("rebord"):
				n.visible = oui
	if _pelouse:
		jardins.erase(_pelouse.material_override)
		_pelouse.queue_free()
		_pelouse = null
	if oui:
		_pelouse = _le_pre()


## Le pré autour de la maison, qu'on ne voit que d'en haut.
func _le_pre() -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/maison/pelouse.gdshader")
	m.set_shader_parameter(
		"bornes", Vector4(bornes.position.x, bornes.position.y, bornes.end.x, bornes.end.y)
	)
	if not jardins.is_empty():
		for quoi: String in ["image", "image2", "eclat"]:
			m.set_shader_parameter(quoi, jardins[0].get_shader_parameter(quoi))
	jardins.append(m)
	var mi := _plan(Vector2(60, 60), m)
	mi.position = Vector3(bornes.get_center().x, -0.09, bornes.get_center().y)
	add_child(mi)
	return mi


func milieu() -> Vector3:
	return Vector3(bornes.get_center().x, 0.36, bornes.get_center().y)


# ---------------------------------------------------------------- les murs


static func en_travers(k: int) -> bool:
	return k == 0 or k == 3


## Où est le mur : son z s'il va de gauche à droite, son x sinon.
func plan_du_mur(k: int) -> float:
	return [bornes.position.y, bornes.position.x, bornes.end.x, bornes.end.y][k]


## Ses deux bouts, en x ou en z.
func bouts(k: int) -> Vector2:
	if en_travers(k):
		return Vector2(bornes.position.x, bornes.end.x)
	return Vector2(bornes.position.y, bornes.end.y)


## Un point du mur k : u le long du mur (x ou z de la pièce), y sa hauteur, s de combien il s'en
## écarte.
func sur_le_mur(k: int, u: float, y: float, s := 0.0) -> Vector3:
	var p := plan_du_mur(k)
	return (Vector3(u, y, p) if en_travers(k) else Vector3(p, y, u)) + VERS[k] * s


## Ce qu'un chat posté là regarde, au jardin ou devant une porte ; INF : rien de spécial.
func a_voir(ici: Vector3, endroit: String) -> Vector3:
	if jardin == null:
		return Vector3.INF
	if endroit == "eau":
		for m in meubles:
			if m.ce.get("poissons", false) and ici.distance_to(m.position) < 2.0:
				return m.position + Vector3(randf_range(-0.3, 0.3), 0.02, randf_range(-0.3, 0.3))
	return jardin.passants.a_voir(ici)


## Ceux où l'on peut accrocher, percer, peindre : au jardin, la façade seulement.
func vrais_murs() -> Array[int]:
	if a_ciel_ouvert():
		return [Jardin.FACADE]
	return [0, 1, 2, 3]


func haut_du_mur(k: int) -> float:
	return Jardin.hauteurs(self)[k] if a_ciel_ouvert() and k != Jardin.FACADE else haut


func refait_les_murs() -> void:
	rideaux.clear()
	jardins.clear()
	dalles.clear()
	for k in 4:
		refait_le_mur(k)


## Les trous de ce mur, de gauche à droite.
func trous(k: int) -> Array:
	var l: Array = plan.trous.filter(func(t: Dictionary) -> bool: return int(t.m) == k)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.u < b.u)
	return l


func refait_le_mur(k: int) -> void:
	for n in _cotes[k].get_children():
		if n is not Meuble:
			n.queue_free()
	if a_ciel_ouvert() and k != Jardin.FACADE:
		Jardin.cloture(self, k, _cotes[k])
		return
	var m := ombreur("mur")
	m.set_shader_parameter("mur", k)
	var mi := MeshInstance3D.new()
	mi.mesh = _maille_du_mur(k)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cotes[k].add_child(mi)
	_murs[k] = mi
	peint_le_mur(k)
	if not a_ciel_ouvert():
		_fait_la_plinthe(k)
		_fait_le_rebord(k)
	elif jardin:
		jardin.facade(_cotes[k])
	var vitre := false
	for t: Dictionary in trous(k):
		var ce := Meubles.fiche(t.i)
		var o := {i = t.i, c = t.get("c", 0), x = 0.0, y = 0.0, z = 0.0, a = TOURS[k]}
		var ou := sur_le_mur(k, t.u, t.get("bas", ce.bas) - ce.bas)
		o.merge({x = ou.x, y = ou.y, z = ou.z}, true)
		var f := Meuble.new(o)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cotes[k].add_child(f)
		f.set_meta("trou", t)
		vitre = vitre or not ce.get("porte", false) or ce.has("battant")
		if not ce.get("porte", false):
			if t.has("r"):
				var r := Rideaux.new(self, k, t)
				_cotes[k].add_child(r)
				rideaux.append(r)
	if vitre and not a_ciel_ouvert():
		_fait_le_jardin(k)


func peint_le_mur(k: int) -> void:
	if _murs[k] == null:
		return
	var m: ShaderMaterial = _murs[k].material_override
	var p: Dictionary = plan.papiers[k]
	var ce := Meubles.revetement("papiers", p.i)
	Meubles.revet(m, "papiers", p.i, p.get("c", 0))
	m.set_shader_parameter("hauteur", haut if ce.get("hauteur", 0.0) > 0.0 else 0.0)
	m.set_shader_parameter("brille", ce.get("vernis", 0.0))


## Le mur, coupé en bandes autour de ses trous.
func _maille_du_mur(k: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(VERS[k])
	var b := bouts(k)
	var u := b.x
	for t: Dictionary in trous(k):
		var ce := Meubles.fiche(t.i)
		var bas: float = t.get("bas", ce.bas)
		var g: float = t.u - ce.large * 0.5
		var d: float = t.u + ce.large * 0.5
		_pan(st, k, u, g, 0.0, haut)
		_pan(st, k, g, d, 0.0, bas)
		_pan(st, k, g, d, bas + ce.haut, haut)
		u = d
	_pan(st, k, u, b.y, 0.0, haut)
	return st.commit()


func _pan(st: SurfaceTool, k: int, u0: float, u1: float, y0: float, y1: float) -> void:
	if u1 - u0 < 0.001 or y1 - y0 < 0.001:
		return
	# vu de la pièce, le mur se lit de gauche à droite
	var b := bouts(k)
	var gauche := k == 0 or k == 2
	var p := [Vector2(u0, y0), Vector2(u1, y0), Vector2(u1, y1), Vector2(u0, y1)]
	var ordre := [0, 2, 1, 0, 3, 2] if gauche else [0, 1, 2, 0, 2, 3]
	for i: int in ordre:
		var q: Vector2 = p[i]
		st.set_uv(Vector2(q.x - b.x if gauche else b.y - q.x, q.y))
		st.add_vertex(sur_le_mur(k, q.x, q.y))


## La plinthe : un petit bois au pied du mur, coupé aux portes.
func _fait_la_plinthe(k: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := bouts(k)
	var u := b.x
	for t: Dictionary in trous(k):
		var ce := Meubles.fiche(t.i)
		if t.get("bas", ce.bas) < 0.12:
			_bois(st, k, u, t.u - ce.large * 0.5 - 0.085)
			u = t.u + ce.large * 0.5 + 0.085
	_bois(st, k, u, b.y)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = ombreur("meuble")
	_cotes[k].add_child(mi)
	mi.set_meta("plinthe", true)
	_peint_la_plinthe(mi)


func peint_les_plinthes() -> void:
	for c in _cotes:
		for n in c.get_children():
			if n.has_meta("plinthe"):
				_peint_la_plinthe(n)


func _peint_la_plinthe(mi: MeshInstance3D) -> void:
	var c := Color.html(plan.boiserie).srgb_to_linear()
	var z := PackedVector4Array()
	var f := PackedVector4Array()
	z.resize(8)
	f.resize(8)
	z.fill(Vector4(c.r, c.g, c.b, 6))
	f.fill(Vector4(0.25, 0, 0, 0))
	mi.material_override.set_shader_parameter("zones", z)
	mi.material_override.set_shader_parameter("finis", f)
	mi.material_override.set_shader_parameter("matieres", load("res://maison/reel/meubles.webp"))


func _bois(st: SurfaceTool, k: int, u0: float, u1: float) -> void:
	if u1 - u0 < 0.01:
		return
	var profil := [
		[Vector2(0.014, 0.0), 0.35, 0.0],
		[Vector2(0.014, PLINTHE - 0.018), 0.95, 0.4],
		[Vector2(0.008, PLINTHE - 0.004), 1.0, 1.0],
		[Vector2(0.0, PLINTHE), 1.0, 0.6]
	]
	for i in 3:
		var a: Array = profil[i]
		var b: Array = profil[i + 1]
		var d: Vector2 = b[0] - a[0]
		st.set_normal((VERS[k] * d.y - Vector3.UP * d.x).normalized())
		var q := [[u0, a], [u1, a], [u1, b], [u0, b]]
		for j: int in [0, 2, 1, 0, 3, 2] if (k == 0 or k == 2) else [0, 1, 2, 0, 2, 3]:
			var c: Array = q[j]
			st.set_color(Color(1.0 / 16.0, c[1][1], c[1][2]))
			st.set_uv(Vector2(c[0], c[1][0].y))
			st.add_vertex(sur_le_mur(k, c[0], c[1][0].y, c[1][0].x))


## Derrière les vitres : le jardin peint, et l'herbe à ses pieds.
func _fait_le_jardin(k: int) -> void:
	var b := bouts(k)
	var large := maxf(b.y - b.x + 1.6, JARDIN.x)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/jardin.gdshader")
	m.set_shader_parameter("moitie", float(k % 2))
	m.set_shader_parameter("retourne", k > 1)
	jardins.append(m)
	var q := QuadMesh.new()
	q.size = Vector2(large, JARDIN.y * large / JARDIN.x)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = sur_le_mur(k, (b.x + b.y) * 0.5, q.size.y * 0.5 - 0.6 * large / JARDIN.x, -DEHORS)
	mi.rotation.y = TOURS[k]
	_cotes[k].add_child(mi)
	var d := ShaderMaterial.new()
	d.shader = load("res://shaders/terrasse.gdshader")
	d.set_shader_parameter("zone", Vector2(1.0, 0.0))
	dalles.append(d)
	var herbe := _plan(Vector2(large + 0.2, DEHORS + 0.05), d)
	herbe.position = sur_le_mur(k, (b.x + b.y) * 0.5, -0.06, -DEHORS * 0.5)
	herbe.rotation.y = TOURS[k]
	_cotes[k].add_child(herbe)


## La caméra est passée derrière un mur : il s'efface, avec tout ce qui y est accroché, et les
## grands meubles qui lui tournent le dos ; sauf si un des chats (eux) est dessus. Un meuble qui se
## met entre elle et ce qu'elle regarde (vers) s'efface aussi, le temps qu'elle le contourne.
func regarde_de(oeil: Vector3, eux: Array[Chat] = [], tout := false, vers := Vector3.INF) -> void:
	var caches := 0
	for k in _cotes.size():
		var devant := (oeil - sur_le_mur(k, 0.0, 0.0)).dot(VERS[k])
		_cotes[k].visible = devant > -0.02
		_bords[k].visible = not _cotes[k].visible and not _d_en_haut
		caches |= int(not _cotes[k].visible) << k
	for m in meubles:
		if m.o.has("m"):
			m.visible = _cotes[int(m.o.m)].visible
		elif not m.place.is_empty():
			m.efface = 24 if vers.is_finite() and _gene(m, oeil, vers) else maxi(m.efface - 1, 0)
			var oui := tout or m.murs & caches == 0 and m.efface == 0
			for c in eux:
				var loin := Vector2(c.position.x - m.o.x, c.position.z - m.o.z).length()
				if c.position.y > 0.1 and loin < m.ce.taille[0] * 0.5 + 0.3 and m.vert == null:
					oui = true
			m.montre(oui)
	for m in meubles:
		if m.porteur:
			m.visible = m.porteur.visible


## Il est grand et bouche la vue, ou bien la caméra est dedans.
static func _gene(m: Meuble, oeil: Vector3, vers: Vector3) -> bool:
	var loin := oeil.distance_to(vers)
	var d := Lieux.coupe(m.place, oeil, (vers - oeil) / loin)
	return d == 0.0 or d < loin - 0.25 and m.place.d.y > 0.5


## Les grands meubles contre un mur : il faudra les cacher avec lui. Et qui porte quoi.
func adosse() -> void:
	for m in meubles:
		m.murs = 0
		m.efface = 0
		m.place = {}
		m.porteur = null
	for m in meubles:
		if m.o.has("m") or m.ce.pose != "sol" or m.ce.taille[1] < 0.6 or m.ce.get("ajoure", false):
			continue
		var t: Array = m.ce.taille
		var a: float = m.o.get("a", 0.0)
		m.place = {
			c = Vector3(m.o.x, t[1] * 0.5, m.o.z),
			d = Vector3(t[0] * 0.5 + 0.06, t[1] * 0.5 + 0.06, t[2] * 0.5 + 0.06),
			cs = cos(a),
			sn = sin(a)
		}
		var houppe := m.houppe()
		if houppe.has_volume():  # sous un arbre, on voit
			m.place.c = m.vers(houppe.get_center())
			m.place.d = houppe.size * 0.5
		for autre in meubles:
			if autre.ce.pose != "dessus" or autre.o.get("y", 0.0) < 0.05:
				continue
			var ici := (Vector3(autre.o.x, 0.0, autre.o.z) - m.position).rotated(Vector3.UP, -a)
			if absf(ici.x) < t[0] * 0.5 and absf(ici.z) < t[2] * 0.5:
				autre.porteur = m
		if t[1] < 1.0:
			continue
		var r := Poser.entoure(m.o)
		var b := bornes
		var d := [
			r.position.y - b.position.y,
			r.position.x - b.position.x,
			b.end.x - r.end.x,
			b.end.y - r.end.y
		]
		for k in 4:
			if d[k] < 0.45:
				m.murs |= 1 << k


func mur_visible(k: int) -> bool:
	return _cotes[k].visible


## Le mur que ce rayon rencontre par l'intérieur, et où : {m, u, y} ; {} s'il n'en touche aucun.
func mur_sous(de: Vector3, dir: Vector3) -> Dictionary:
	for k in 4:
		var n: Vector3 = VERS[k]
		var d := (sur_le_mur(k, 0.0, 0.0) - de).dot(n)
		if d >= 0.0 or dir.dot(n) >= 0.0:
			continue
		var p := de + dir * (d / dir.dot(n))
		var u := p.x if en_travers(k) else p.z
		if p.y > 0.0 and p.y < haut and u > bouts(k).x and u < bouts(k).y:
			return {m = k, u = u, y = p.y}
	return {}


## La fenêtre ou la porte que ce rayon touche.
func trou_sous(de: Vector3, dir: Vector3) -> Node3D:
	var q := mur_sous(de, dir)
	if not q.is_empty():
		for n in _cotes[q.m].get_children():
			if n.has_meta("trou"):
				var r := Poser.sur_le_mur(n.get_meta("trou"))
				if r.grow(0.06).has_point(Vector2(q.u, q.y)):
					return n
	return null


## Le cadre de cette fenêtre-là, telle qu'elle est maintenant dans le mur.
func cadre_de(t: Dictionary) -> Node3D:
	for n in _cotes[int(t.m)].get_children():
		if n.has_meta("trou") and is_same(n.get_meta("trou"), t) and not n.is_queued_for_deletion():
			return n
	return null


# ---------------------------------------------------------------- les meubles


func pose(o: Dictionary, previens := true) -> Node3D:
	var n: Node3D
	if o.has("t"):  # un tapis
		n = _pose_le_tapis(o)
	else:
		var m := Meuble.new(o)
		meubles.append(m)
		n = m
	add_child(n)
	if previens:
		ombres_au_sol()
		changee.emit()
	return n


func enleve(n: Node3D) -> void:
	if n is Meuble:
		meubles.erase(n)
	else:
		tapis.erase(n)
		au_sol.erase((n as MeshInstance3D).material_override)
	n.queue_free()
	ombres_au_sol()
	changee.emit()


func _pose_le_tapis(o: Dictionary) -> MeshInstance3D:
	var ce := Meubles.revetement("tapis", o.t)
	var m := ombreur("sol")
	var taille := taille_du_tapis(o)
	var mi := MeshInstance3D.new()
	mi.mesh = _maille_du_tapis(taille, ce)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("o", o)
	m.set_shader_parameter("tapis", true)
	m.set_shader_parameter("cire", 0.0)
	m.set_shader_parameter("poses", _vue.get_texture())
	tapis.append(mi)
	au_sol.append(m)
	replace_le_tapis(mi)
	return mi


static func taille_du_tapis(o: Dictionary) -> Vector2:
	var m: Variant = Meubles.revetement("tapis", o.t).metres
	var t := Vector2(m[0], m[1]) if m is Array else Vector2(m, m)
	return t * (o.get("g", 1.0) as float)


func replace_le_tapis(mi: MeshInstance3D) -> void:
	var o: Dictionary = mi.get_meta("o")
	mi.position = Vector3(o.x, 0.0025 + 0.0012 * tapis.find(mi), o.z)
	mi.rotation.y = o.get("a", 0.0)
	Meubles.revet(mi.material_override, "tapis", o.t, o.get("c", 0))
	mi.material_override.render_priority = tapis.find(mi) + 1


## Un tapis rond, ou un rectangle aux coins à peine arrondis, avec ses franges.
func _maille_du_tapis(t: Vector2, ce: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 64 if ce.get("rond", false) else 4
	var bord := PackedVector2Array()
	for i in n:
		var a := TAU * (i + 0.5) / n
		bord.append(Vector2(cos(a), sin(a)) * (0.5 if n > 4 else sqrt(0.5)))
	for i in n:
		for q: Vector2 in [Vector2.ZERO, bord[i], bord[(i + 1) % n]]:
			st.set_uv(q + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(q.x * t.x, 0, q.y * t.y))
	if ce.get("franges", 0.0) > 0.0:
		_franges(st, t, 0.042)
	return st.commit()


## De petits brins noués, chacun un peu de travers. Ils prennent la couleur du bord.
func _franges(st: SurfaceTool, t: Vector2, long: float) -> void:
	var h := RandomNumberGenerator.new()
	h.seed = 5
	var n := int(t.y / 0.013)
	for cote: float in [-1.0, 1.0]:
		for k in n:
			var z := ((k + 0.5) / n - 0.5) * t.y
			var l := long * h.randf_range(0.80, 1.1)
			var fuite := h.randf_range(-0.010, 0.010)
			var x := cote * (t.x * 0.5 - 0.002)
			var uv := Vector2(0.5 + cote * 0.492, 0.5 + z / t.y)
			var p := [
				Vector3(x, 0, z - 0.0042),
				Vector3(x, 0, z + 0.0042),
				Vector3(x + cote * l, 0, z + fuite + 0.002),
				Vector3(x + cote * l, 0, z + fuite - 0.002)
			]
			st.set_uv(uv)
			for i: int in [0, 1, 2, 0, 2, 3] if cote < 0.0 else [0, 2, 1, 0, 3, 2]:
				st.add_vertex(p[i])


## Redessine l'ombre au pied de chaque meuble (maison/empreintes.png).
func ombres_au_sol() -> void:
	for n in _pieds.get_children():
		n.free()
	var image: Texture2D = load("res://maison/empreintes.png")
	var echelle := Vector2(OMBRES, OMBRES) / bornes.size
	var fois := CanvasItemMaterial.new()
	fois.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	for m in meubles:
		if not m.ce.has("empreinte") or m.o.get("y", 0.0) > 0.02:
			continue
		var e: Dictionary = m.ce.empreinte
		var s := Sprite2D.new()
		s.texture = image
		s.region_enabled = true
		s.region_rect = Rect2(e.ou[0], e.ou[1], e.n[0], e.n[1])
		s.centered = false
		s.material = fois
		var pas := Vector2((e.r[2] - e.r[0]) / e.n[0], (e.r[3] - e.r[1]) / e.n[1])
		var t := Transform2D(-(m.o.get("a", 0.0) as float), Vector2(m.o.x, m.o.z) - bornes.position)
		t = t * Transform2D(0.0, pas, 0.0, Vector2(e.r[0], e.r[1]))
		s.transform = Transform2D(0.0, echelle, 0.0, Vector2.ZERO) * t
		_pieds.add_child(s)
	_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
	if jardin:
		jardin.a_semer = true


# ---------------------------------------------------------------- ce qu'en sait la lumière


## Les vitres : {m, u, bas, haut, demi, carreaux, passe, ou}, la plus grande d'abord.
func vitres() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if a_ciel_ouvert():  # celles de la façade donnent sur la maison
		return l
	for t: Dictionary in plan.trous:
		var ce := Meubles.fiche(t.i)
		if ce.get("porte", false):
			continue
		var bas: float = t.get("bas", ce.bas)
		(
			l
			. append(
				{
					m = int(t.m),
					u = t.u,
					bas = bas,
					haut = bas + ce.haut,
					demi = ce.large * 0.5,
					carreaux = Vector2(ce.carreaux[0], ce.carreaux[1]),
					passe = ce.passe * Rideaux.laisse(t),
					ou = sur_le_mur(int(t.m), t.u, bas + ce.haut * 0.5),
				}
			)
		)
	l.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return a.demi * (a.haut - a.bas) > b.demi * (b.haut - b.bas)
	)
	return l


## Deux nombres à quatre par vitre, comme les attendent les ombreurs (lumiere_piece.gdshaderinc).
func nombres(v: Dictionary) -> Array[Vector4]:
	return [
		Vector4(v.m, v.u, v.bas, v.haut),
		Vector4(v.demi, v.carreaux.x, v.carreaux.y, plan_du_mur(v.m))
	]


## Les ampoules et les flammes de la pièce : {ou, rayon, couleur, abat}.
func lampes() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for m in meubles:
		for q: Dictionary in m.ce.get("lampes", []):
			var c: Array = q.couleur
			(
				l
				. append(
					{
						ou = m.vers(Vector3(q.ou[0], q.ou[1], q.ou[2])),
						rayon = q.r,
						couleur = Vector3(c[0], c[1], c[2]) * (q.force as float),
						abat = q.abat,
						meuble = m,
						flamme = q.get("flamme", false),
						halo = q.get("halo", 0.0),
					}
				)
			)
	if jardin:
		l.append_array(jardin.fenetres_allumees())
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.couleur.x > b.couleur.x)
	return l


## La pièce telle que les rayons la voient : des boîtes, des vitres, des couleurs.
func decrit() -> Dictionary:
	var b := []
	for m in meubles:
		var l := Meubles.couleurs(m.ce, m.o.get("c", 0))
		for q: Array in m.boites():
			if q[3].get("vide", false):
				continue
			var z: int = q[3].get("zone", 0)
			var t: Color = (
				l[mini(z, l.size() - 1)].srgb_to_linear() if not l.is_empty() else Color.GRAY
			)
			if m.ce.has("moyenne"):
				t = Color(m.ce.moyenne[0], m.ce.moyenne[1], m.ce.moyenne[2])
			b.append(
				[q, Vector3(t.r, t.g, t.b), q[1].x * q[1].y + q[1].y * q[1].z + q[1].x * q[1].z]
			)
	b.sort_custom(func(x: Array, y: Array) -> bool: return x[2] > y[2])
	b.resize(mini(b.size(), Rayons.BOITES))
	var boites := PackedVector4Array()
	var teintes := PackedVector3Array()
	for q: Array in b:
		var c: Vector3 = q[0][0]
		var d: Vector3 = q[0][1]
		var a: float = q[0][2]
		boites.append(Vector4(c.x, c.y, c.z, cos(a)))
		boites.append(Vector4(d.x, d.y, d.z, sin(a)))
		teintes.append(q[1])
	var ou := PackedVector4Array()
	var quoi := PackedVector3Array()
	for mi in tapis.slice(0, Rayons.TAPIS):
		var o: Dictionary = mi.get_meta("o")
		var t := (
			taille_du_tapis(o)
			* (0.443 if Meubles.revetement("tapis", o.t).get("rond", false) else 0.5)
		)
		var tour := absf(sin(o.get("a", 0.0))) > 0.7
		ou.append(Vector4(o.x, o.z, t.y if tour else t.x, t.x if tour else t.y))
		quoi.append(Meubles.moyenne("tapis", o.t, o.get("c", 0)))
	var v := PackedVector4Array()
	var toutes := vitres().slice(0, Rayons.VITRES)
	for q in toutes:
		v.append(Vector4(q.m, q.u, q.bas, q.haut))
		v.append(Vector4(q.demi, q.passe, 0, 0))
	var murs := PackedVector3Array()
	for p: Dictionary in plan.papiers:
		murs.append(Meubles.moyenne("papiers", p.i, p.get("c", 0)))
	var c := Color.html(plan.plafond).srgb_to_linear()
	var n := [boites.size() / 2, ou.size(), toutes.size()]
	boites.resize(Rayons.BOITES * 2)
	teintes.resize(Rayons.BOITES)
	ou.resize(Rayons.TAPIS)
	quoi.resize(Rayons.TAPIS)
	v.resize(Rayons.VITRES * 2)
	return {
		salle = murs_en_nombres(),
		plafond = haut,
		milieu = milieu(),
		combien = n[0],
		boites = boites,
		teintes = teintes,
		teinte_sol = Meubles.moyenne("sols", plan.sol.i, plan.sol.get("c", 0)),
		teinte_plafond = Vector3(c.r, c.g, c.b),
		teinte_murs = murs,
		tapis = ou,
		teinte_tapis = quoi,
		tapis_combien = n[1],
		vitres = v,
		vitres_combien = n[2],
		plein_air = a_ciel_ouvert(),
		clotures = Jardin.hauteurs(self) if a_ciel_ouvert() else Vector4.ONE * haut,
	}


func murs_en_nombres() -> Vector4:
	return Vector4(bornes.position.x, bornes.position.y, bornes.end.x, bornes.end.y)
