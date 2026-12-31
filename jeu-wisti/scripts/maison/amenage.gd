# gdlint: disable=max-public-methods
class_name Amenage
extends Node3D
## On aménage la pièce : la vue passe au-dessus, un doigt choisit un meuble, le fait glisser, deux
## doigts s'approchent. Ce qu'on n'a pas encore s'essaie avant de s'acheter ; tout s'annule.

signal change  ## le choix, la bourse ou la réserve : la page du bas se met à jour

const TENU := 22.0  ## en deçà, un doigt qui bouge n'a fait que toucher (px)
const REVENTE := 0.5
const PAS := 40  ## combien de gestes on peut annuler
const PENCHE := 0.92  ## d'où l'on regarde (rad)
const VIF := 11.0
const REFUS := [  ## son portrait en roi ne se vend pas
	"Vendre Sa Majesté ?\nJamais. Elle vient de te faire les gros yeux.",
	"Ce tableau n'a pas de prix.\nEnfin si. Mais on ne te le dira pas.",
	"Sa Majesté veut bien changer de mur.\nPas de maison.",
]

var salon: Node3D
var piece: Piece
var salle: Salle
var foyer: Foyer
var partie: Partie
var poser: Poser
var o := {}  ## ce qui est choisi, tel qu'il est noté dans la pièce ; {} : rien
var n: Node3D  ## et lui, dans la pièce
var essai := false  ## il n'est pas encore à nous
var mur := -1  ## le mur choisi pour le papier peint ; -1 : tous
var surface := ""  ## « sols » ou « papiers » : on touche les murs et le sol, pas les meubles

var _avant: Array[Dictionary] = []
var _lacet := 0.55
var _lacet_voulu := 0.55
var _penche := PENCHE
var _penche_voulu := PENCHE
var _recul := 14.0
var _recul_voulu := 0.0
var _vise := Vector3.ZERO
var _vise_voulu := Vector3.ZERO
var _doigts := {}
var _depart := Vector2.ZERO
var _geste := ""  ## touche, tourne, glisse, pince
var _ecart := Vector2.ZERO  ## du doigt au pied de la chose qu'il tient
var _sauf: Array = []  ## elle, et ce qu'elle porte
var _portes: Array = []:  ## ce qu'il emmène avec lui, et où : [sa fiche, sa place, son angle]
	set(v):
		_portes = v
		poser.charge = v
var _tenait := {}  ## là où elle était quand on l'a prise
var _libre := false  ## on l'a tournée soi-même
var _t_lumiere := -1.0
var _cadre := MeshInstance3D.new()


func _init(s: Node3D) -> void:
	name = "Amenage"
	salon = s
	piece = s.piece
	salle = piece.salle
	partie = s.partie
	foyer = partie.foyer
	poser = Poser.new(salle)
	_cadre.mesh = ImmediateMesh.new()
	_cadre.material_override = ShaderMaterial.new()
	(_cadre.material_override as ShaderMaterial).shader = load(
		"res://shaders/maison/cadre.gdshader"
	)
	_cadre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cadre)
	entre()


## On arrive dans cette pièce.
func entre() -> void:
	_avant.clear()
	_laisse()
	salle.montre_le_rebord(true)
	_vise_voulu = salle.milieu() + Vector3(0, 0.12, 0)
	_vise = _vise_voulu
	_recul_voulu = _tout_voir()
	_recul = _recul_voulu * 0.8


# ---------------------------------------------------------------- la vue


func filme(camera: Camera3D, delta: float) -> void:
	var k := 1.0 - exp(-delta * VIF)
	_lacet = lerpf(_lacet, _lacet_voulu, k)
	_penche = lerpf(_penche, _penche_voulu, k)
	_vise = _vise.lerp(_vise_voulu, k * 0.7)
	_recul = lerpf(_recul, _recul_voulu, k * 0.7)
	var d := Vector3(sin(_lacet) * cos(_penche), sin(_penche), cos(_lacet) * cos(_penche))
	camera.look_at_from_position(_vise + d * _recul, _vise)
	salle.regarde_de(camera.position, [], true)


## Le recul qu'il faut pour voir toute la pièce, même en la faisant tourner.
func _tout_voir() -> float:
	var c: Camera3D = salon.camera
	var t := c.get_viewport().get_visible_rect().size
	var haut := tan(deg_to_rad(c.fov) * 0.5)
	var large := haut * t.x / t.y
	var loin := 0.0
	var d := Vector3(sin(_lacet) * cos(_penche), sin(_penche), cos(_lacet) * cos(_penche))
	var x := Vector3.UP.cross(d).normalized()
	var y := d.cross(x)
	for i in 8:
		var q := Vector3(
			salle.bornes.position.x if i & 1 else salle.bornes.end.x,
			0.0 if i & 4 else 1.0,
			salle.bornes.position.y if i & 2 else salle.bornes.end.y
		)
		q -= salle.milieu()
		loin = maxf(loin, q.dot(d) + maxf(absf(q.dot(x)) / large, absf(q.dot(y)) / haut))
	return loin * 0.99


func _process(delta: float) -> void:
	if _t_lumiere >= 0.0:
		_t_lumiere -= delta
		if _t_lumiere < 0.0:
			piece.refait_la_lumiere()


## La lumière se recalcule dès que les mains se posent.
func _eclaire(dans := 0.12) -> void:
	_t_lumiere = dans


# ---------------------------------------------------------------- les doigts


func geste(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p: Vector2 = salon.ui.vers_piece(e.position)
		if e.pressed:
			if not salon.ui.dans_piece(e.position):
				return
			_doigts[e.index] = p
			if _doigts.size() == 1:
				_depart = p
				_geste = "touche"
			else:
				if _geste == "glisse":
					_pose()
				_geste = "pince"
		elif _doigts.erase(e.index):
			if _doigts.is_empty():
				if _geste == "touche":
					_choisit(p)
				elif _geste == "glisse":
					_pose()
				_geste = ""
			elif _geste == "pince":
				_geste = "tourne"
	elif e is InputEventScreenDrag and _doigts.has(e.index):
		_bouge(e)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoome(0.93 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.07)


func _bouge(e: InputEventScreenDrag) -> void:
	var p: Vector2 = salon.ui.vers_piece(e.position)
	if _geste == "pince" and _doigts.size() >= 2:
		var k: Array = _doigts.keys()
		var a: Vector2 = _doigts[k[0]]
		var b: Vector2 = _doigts[k[1]]
		_doigts[e.index] = p
		var a2: Vector2 = _doigts[k[0]]
		var b2: Vector2 = _doigts[k[1]]
		_zoome(a.distance_to(b) / maxf(a2.distance_to(b2), 1.0))
		_decale((a2 + b2 - a - b) * 0.5)
		return
	_doigts[e.index] = p
	if _geste == "touche" and p.distance_to(_depart) > TENU:
		_geste = "glisse" if not o.is_empty() and _tient(_depart) else "tourne"
		if _geste == "glisse":
			_prend()
	if _geste == "tourne":
		_lacet_voulu -= e.relative.x * 0.0042
		_penche_voulu = clampf(_penche_voulu + e.relative.y * 0.0030, 0.42, 1.45)
	elif _geste == "glisse":
		_glisse(p)


func _zoome(k: float) -> void:
	_recul_voulu = clampf(_recul_voulu * k, 3.2, _tout_voir() * 1.08)


## Deux doigts font glisser la vue.
func _decale(d: Vector2) -> void:
	var c: Camera3D = salon.camera
	var par := (
		2.0 * _recul * tan(deg_to_rad(c.fov) * 0.5) / c.get_viewport().get_visible_rect().size.y
	)
	var x := c.global_basis.x
	var y := Vector3.UP.cross(x)
	_vise_voulu -= (x * d.x + y * d.y / maxf(sin(_penche), 0.4)) * par
	var r := salle.bornes
	_vise_voulu.x = clampf(_vise_voulu.x, r.position.x, r.end.x)
	_vise_voulu.z = clampf(_vise_voulu.z, r.position.y, r.end.y)


func _rayon(p: Vector2) -> Array[Vector3]:
	var c: Camera3D = salon.camera
	return [c.project_ray_origin(p), c.project_ray_normal(p)]


## Un petit coup : on choisit ce qu'il y a dessous.
func _choisit(p: Vector2) -> void:
	var r := _rayon(p)
	if surface != "":
		var q := salle.mur_sous(r[0], r[1])
		mur = q.m if not q.is_empty() and salle.mur_visible(q.m) and mur != q.m else -1
		if (surface == "clotures") == (mur == Jardin.FACADE) and salle.a_ciel_ouvert():
			mur = -1
		_encadre()
		change.emit()
		return
	var quoi := poser.sous(r[0], r[1])
	if essai:
		if quoi != n:
			renonce()
		return
	if quoi == null or quoi == n:
		_laisse()
	else:
		_met(quoi)
		Bruits.joue("clic")
	change.emit()


func _met(quoi: Node3D) -> void:
	_laisse()
	n = quoi
	if quoi is Meuble and not quoi.has_meta("trou"):
		o = (quoi as Meuble).o
	else:
		o = quoi.get_meta("trou" if quoi.has_meta("trou") else "o")
	_libre = false
	_encadre()


func _laisse() -> void:
	if is_instance_valid(n) and n is Meuble:
		(n as Meuble).choisi(0.0)
	o = {}
	n = null
	essai = false
	_encadre()


func laisse() -> void:
	if essai:
		renonce()
	else:
		_laisse()
		change.emit()


## Le doigt est-il sur ce qui est choisi, ou tout près ?
func _tient(p: Vector2) -> bool:
	var r := _rayon(p)
	if poser.sous(r[0], r[1]) == n:
		return true
	return p.distance_to((salon.camera as Camera3D).unproject_position(_milieu())) < 110.0


func _milieu() -> Vector3:
	if o.has("u"):
		var r := Poser.sur_le_mur(o)
		return salle.sur_le_mur(int(o.m), r.get_center().x, r.get_center().y)
	var ici := Vector3(o.x, o.get("y", 0.0), o.z)
	if o.has("t"):
		return ici
	var ce := Meubles.fiche(o.i)
	return ici + Vector3(0, ce.coin[1] + ce.taille[1] * 0.5, 0)


## Son pied : le point que le doigt mène.
func _pied() -> Vector3:
	if o.has("u"):
		return salle.sur_le_mur(int(o.m), o.u, 1.2)
	return Vector3(o.x, o.get("y", 0.0), o.z)


# ---------------------------------------------------------------- glisser


func _prend() -> void:
	if not essai:
		_photographie()
	_tenait = o.duplicate()
	_ecart = (salon.camera as Camera3D).unproject_position(_pied()) - _depart
	_prend_ses_choses()
	Bruits.joue("prend")


func _glisse(p: Vector2) -> void:
	var r := _rayon(p + _ecart)
	var k := int(o.get("m", -1))
	if poser.mene(o, r[0], r[1], _libre, _sauf):
		_replace(k)


## Il est là où dit sa fiche ; vert s'il y tient, rouge sinon.
func _replace(mur_d_avant := -1) -> void:
	for q: Array in _portes:
		q[0].merge(Poser.emmene(o, q), true)
	var va := poser.tient(o, _sauf)
	if o.has("u"):
		if mur_d_avant >= 0 and mur_d_avant != int(o.m):
			salle.refait_le_mur(mur_d_avant)
		salle.refait_le_mur(int(o.m))
		n = salle.cadre_de(o)
	elif o.has("t"):
		salle.replace_le_tapis(n)
	else:
		for m in salle.meubles:
			if m.o in _sauf:
				m.replace()
		piece.promene()
	if n is Meuble:
		(n as Meuble).choisi(1.0 if va else -1.0)
	_encadre(va)


## Le doigt se lève : il reste là, ou se pousse jusqu'à la place libre la plus proche.
func _pose() -> void:
	var va := poser.tient(o, _sauf)
	var k := int(o.get("m", -1))
	if not va:
		va = poser.cherche(o, _pied(), _sauf)
		if not va:
			o.merge(_tenait, true)
		_replace(k)
	if n is Meuble:
		(n as Meuble).choisi(0.0)
	_portes = []
	_fini("pose" if va else "refuse")


## Quelque chose a changé pour de bon.
func _fini(bruit := "pose") -> void:
	if bruit != "":
		Bruits.joue(bruit)
	salle.ombres_au_sol()
	_encadre()
	_eclaire()
	change.emit()


## Un cadre blanc autour de ce qui est choisi, avec un petit bec du côté de son devant.
func _encadre(va := true) -> void:
	var im: ImmediateMesh = _cadre.mesh
	im.clear_surfaces()
	if o.is_empty() and mur < 0:
		return
	var t := Transform3D.IDENTITY
	var r: Rect2
	var k := int(o.get("m", mur if o.is_empty() else -1))
	if k >= 0:
		var b := salle.bouts(k)
		r = Rect2(b.x, 0, b.y - b.x, salle.haut_du_mur(k)).grow(-0.03)
		if not o.is_empty():
			r = Poser.sur_le_mur(o).grow(0.05)
		var u := Vector3.RIGHT if Salle.en_travers(k) else Vector3.BACK
		t = Transform3D(Basis(u, Vector3.UP, Salle.VERS[k]), salle.sur_le_mur(k, 0.0, 0.0, 0.03))
	else:
		r = Poser.rect(o).grow(0.05)
		var y: float = salle.haut - 0.02 if Poser.genre(o) == "plafond" else o.get("y", 0.0) + 0.012
		t = Transform3D(Basis(Vector3.UP, o.get("a", 0.0)), Vector3(o.x, y, o.z))
		t.basis *= Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)
	var c := Color(1, 1, 1, 0.95) if va else Color(1.0, 0.35, 0.25, 0.95)
	var l := 0.028
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Rect2 in [
		Rect2(r.position, Vector2(r.size.x, l)),
		Rect2(r.position.x, r.end.y - l, r.size.x, l),
		Rect2(r.position, Vector2(l, r.size.y)),
		Rect2(r.end.x - l, r.position.y, l, r.size.y),
	]:
		for p: Vector2 in [
			q.position,
			q.position + Vector2(q.size.x, 0),
			q.end,
			q.position,
			q.end,
			q.position + Vector2(0, q.size.y)
		]:
			im.surface_set_color(c)
			im.surface_add_vertex(t * Vector3(p.x, p.y, 0))
	if k < 0 and not o.has("t"):
		var x := r.get_center().x
		for p: Vector2 in [Vector2(x - 0.09, 0), Vector2(x + 0.09, 0), Vector2(x, 0.09)]:
			im.surface_set_color(c)
			im.surface_add_vertex(t * Vector3(p.x, r.end.y + p.y, 0))
	im.surface_end()


# ---------------------------------------------------------------- prendre au catalogue


## Une chose de la réserve, ou à essayer si l'on n'en a pas.
func sort(quoi: String) -> void:
	if essai:
		_efface_l_essai()
	if Foyer.fiche(quoi).is_empty():
		return
	if not Foyer.pour_toujours(quoi) and salle.plan.objets.size() >= Foyer.PLEIN:
		salon.ui.message(
			"Cette pièce est pleine !\nRange quelque chose, ou construis-en une autre."
		)
		return
	if Foyer.pour_toujours(quoi):
		_revet(quoi)
		return
	var non := poser.refuse(quoi)
	if non != "":
		Bruits.joue("refuse")
		salon.ui.message(non)
		return
	var neuf := _neuve(quoi)
	var a_nous := foyer.en_reserve(quoi) > 0
	if a_nous:
		_photographie()
	var ce := Foyer.fiche(quoi)
	var contre: bool = (
		ce.get("rayon", "") not in ["tables", "assises", "plantes", "decors", "lumieres"]
	)
	if not poser.cherche(neuf, _vise * Vector3(1, 0, 1), [], contre):
		if a_nous:
			_avant.pop_back()
		_laisse()
		salon.ui.message("Il n'y a plus de place pour ça ici.\nRange ou pousse quelque chose.")
		change.emit()
		return
	_laisse()
	o = neuf
	essai = not a_nous
	if o.has("u"):
		salle.plan.trous.append(o)
		salle.refait_le_mur(int(o.m))
		n = salle.cadre_de(o)
	else:
		if a_nous:
			salle.plan.objets.append(o)
		n = salle.pose(o)
	if a_nous:
		foyer.prend(quoi)
	_libre = false
	regarde_le_mur(int(o.get("m", -1)))
	_regarde(_milieu())
	_fini()


func _neuve(quoi: String) -> Dictionary:
	if quoi.begins_with("tapis/"):
		return {t = quoi.get_slice("/", 1), c = 0, x = 0.0, z = 0.0, a = 0.0, g = 1.0}
	if Meubles.fiche(quoi).rayon == "ouvertures":
		return {i = quoi, c = 0, m = salle.vrais_murs()[0], u = 0.0}
	var neuf := {i = quoi, c = 0, x = 0.0, y = 0.0, z = 0.0, a = 0.0}
	if Meubles.fiche(quoi).pose == "mur":
		neuf.m = salle.vrais_murs()[0]
	elif Meubles.fiche(quoi).pose == "sol":  # il regarde vers toi
		neuf.a = snappedf(wrapf(_lacet, -PI, PI), PI * 0.5)
	return neuf


## La vue tourne jusqu'à voir ce mur, s'il est caché.
func regarde_le_mur(k: int) -> void:
	if k >= 0 and not salle.mur_visible(k):
		_lacet_voulu = _lacet + wrapf(Salle.TOURS[k] + 0.4 - _lacet, -PI, PI)


## La vue glisse vers là, si l'on est tout près.
func _regarde(p: Vector3) -> void:
	if _recul_voulu < _tout_voir() * 0.75:
		_vise_voulu = Vector3(p.x, _vise_voulu.y, p.z)


## Combien coûte ce qu'on essaie.
func prix() -> int:
	return int(Foyer.fiche(Foyer.nom_de(o)).get("prix", 0))


func achete() -> bool:
	var cout := prix()
	if not essai or partie.pieces < cout:
		Bruits.joue("refuse")
		return false
	# tel que c'était sans lui
	var trou := o.has("u")
	if trou:
		salle.plan.trous.pop_back()
	_photographie()
	if trou:
		salle.plan.trous.append(o)
	else:
		salle.plan.objets.append(o)
	partie.pieces -= cout
	essai = false
	Bruits.joue("achete")
	change.emit()
	return true


## Non merci : il repart, sans rien coûter.
func renonce() -> void:
	_efface_l_essai()
	Bruits.joue("retour")
	change.emit()


func _efface_l_essai() -> void:
	if o.has("u"):
		var k := int(o.m)
		salle.plan.trous = salle.plan.trous.filter(
			func(t: Dictionary) -> bool: return not is_same(t, o)
		)
		_laisse()
		salle.refait_le_mur(k)
	else:
		var parti := n
		_laisse()
		salle.enleve(parti)
	_eclaire()


# ---------------------------------------------------------------- ce qui est choisi


func tourne(de: float) -> void:
	if o.is_empty() or o.has("u") or o.has("m"):
		return
	if not essai:
		_photographie()
	_prend_ses_choses()
	_libre = true
	var avant := o.duplicate()
	o.a = wrapf(snappedf(o.get("a", 0.0) + de, PI * 0.25), -PI, PI)
	poser.rentre(o)
	if not poser.tient(o, _sauf) and not poser.cherche(o, _pied(), _sauf):
		o.merge(avant, true)
	_replace()
	if n is Meuble:
		(n as Meuble).choisi(0.0)
	_portes = []
	_fini("clic")


func _prend_ses_choses() -> void:
	_sauf = [o]
	_portes = []
	for q in poser.portes(o):
		_sauf.append(q)
		var d := Poser.tourne(Vector2(q.x - o.x, q.z - o.z), -(o.get("a", 0.0) as float))
		_portes.append([q, Vector3(d.x, q.y - o.get("y", 0.0), d.y), q.a - o.get("a", 0.0)])


## Un tapis, plus grand ou plus petit.
func agrandit(de: float) -> void:
	if not o.has("t"):
		return
	if not essai:
		_photographie()
	o.g = clampf(snappedf(o.get("g", 1.0) + de, 0.1), 0.5, 1.6)
	poser.rentre(o)
	var vieux := n
	n = salle.pose(o, false)
	salle.tapis.erase(vieux)
	salle.au_sol.erase((vieux as MeshInstance3D).material_override)
	vieux.queue_free()
	for t in salle.tapis:
		salle.replace_le_tapis(t)
	_fini("clic")


## c : un des jeux de couleurs, ou la liste des couleurs, une par partie.
func colore(c: Variant) -> void:
	if o.is_empty():
		return
	if not essai:
		_photographie()
	o.c = c
	if o.has("u"):
		salle.refait_le_mur(int(o.m))
		n = salle.cadre_de(o)
	elif o.has("t"):
		salle.replace_le_tapis(n)
	else:
		(n as Meuble).recolore()
	_fini("clic")


## Leur bac : il change de place et de couleur, mais il reste dans leur coin.
func _y_tient() -> bool:
	if o.get("i", "") != Foyer.BAC or salle.plan.genre != Foyer.LITIERE:
		return false
	var bacs: Array = salle.plan.objets.filter(
		func(q: Dictionary) -> bool: return q.get("i", "") == Foyer.BAC
	)
	if bacs.size() > 1:
		return false
	Bruits.joue("refuse")
	salon.ui.message("Ah non, ils en ont besoin !\nLeur bac reste dans leur coin.")
	return true


## Il part dans la réserve, avec ce qu'il porte.
func range_le() -> void:
	if o.is_empty() or essai or _y_tient():
		return
	if Meubles.fiche(o.i).has("garde"):
		_sa_majeste_refuse()
		return
	_photographie()
	for q in poser.portes(o):
		foyer.recoit(Foyer.nom_de(q))
		_retire(q)
	foyer.recoit(Foyer.nom_de(o))
	_retire(o)
	_laisse()
	_fini("range")


## Ce qu'on en tirerait.
func vaut() -> int:
	return int(prix() * REVENTE)


func vend() -> void:
	if o.is_empty() or essai or _y_tient():
		return
	_photographie()
	for q in poser.portes(o):
		foyer.recoit(Foyer.nom_de(q))
		_retire(q)
	partie.pieces += vaut()
	_retire(o)
	_laisse()
	_fini("achete")


## Il y a des choses qui ne se vendent pas.
func _sa_majeste_refuse() -> void:
	Bruits.joue("refuse")
	var n := int(partie.sait.get("roi_refuse", 0))
	partie.sait["roi_refuse"] = n + 1
	salon.ui.message(REFUS[n % REFUS.size()])
	salon.vie.surprises.trouve("roi")


func _retire(q: Dictionary) -> void:
	if q.has("u"):
		salle.plan.trous = salle.plan.trous.filter(
			func(t: Dictionary) -> bool: return not is_same(t, q)
		)
		salle.refait_le_mur(int(q.m))
		return
	salle.plan.objets = salle.plan.objets.filter(
		func(t: Dictionary) -> bool: return not is_same(t, q)
	)
	for m in salle.meubles:
		if is_same(m.o, q):
			salle.enleve(m)
			return
	for t in salle.tapis:
		if is_same(t.get_meta("o"), q):
			salle.enleve(t)
			return


## Le même, une deuxième fois, dans les mêmes couleurs.
func jumeau() -> void:
	if o.is_empty() or essai:
		return
	var c: Variant = o.get("c", 0)
	var g: float = o.get("g", 1.0)
	sort(Foyer.nom_de(o))
	if o.is_empty():
		return
	if g != 1.0:
		o.g = g
		agrandit(0.0)
	o.c = c.duplicate() if c is Array else c
	if o.has("u"):
		salle.refait_le_mur(int(o.m))
		n = salle.cadre_de(o)
	elif o.has("t"):
		salle.replace_le_tapis(n)
	else:
		(n as Meuble).recolore()


# ---------------------------------------------------------------- les murs, le sol, les rideaux


## Acheté une fois, un revêtement sert partout, dans toutes ses couleurs.
func _revet(quoi: String) -> void:
	var prix_a := int(Foyer.fiche(quoi).get("prix", 0))
	if not foyer.a(quoi):
		if partie.pieces < prix_a:
			Bruits.joue("refuse")
			salon.ui.message("Il te manque %d pièces pour ça." % (prix_a - partie.pieces))
			return
		_photographie()
		partie.pieces -= prix_a
		foyer.recoit(quoi)
		Bruits.joue("achete")
	else:
		_photographie()
	var nom := quoi.get_slice("/", 1)
	match quoi.get_slice("/", 0):
		"sols":
			salle.plan.sol = {i = nom, c = 0}
			salle.peint_le_sol()
		"papiers":
			for k in _murs_choisis():
				salle.plan.papiers[k] = {i = nom, c = 0}
				salle.peint_le_mur(k)
		"clotures":
			for k in _clotures_choisies():
				salle.plan.clotures[k] = {i = nom, c = 0}
				salle.refait_le_mur(k)
		"rideaux":
			_met_les_rideaux({i = nom, c = 0})
	_fini("clic")


func _murs_choisis() -> Array[int]:
	var l := salle.vrais_murs()
	if mur in l:
		return [mur]
	return l


func _clotures_choisies() -> Array[int]:
	return [mur] if mur in [0, 1, 2] else [0, 1, 2]


## Aux fenêtres : celle qui est choisie, ou toutes. {} : on les enlève.
func _met_les_rideaux(r: Dictionary) -> void:
	for t: Dictionary in salle.plan.trous:
		if Meubles.fiche(t.i).get("porte", false) or o.has("u") and not is_same(t, o):
			continue
		if r.is_empty():
			t.erase("r")
		else:
			t.r = r.duplicate()
	salle.refait_les_murs()
	if o.has("u"):
		n = salle.cadre_de(o)


func sans_rideaux() -> void:
	_photographie()
	_met_les_rideaux({})
	_fini("range")


## Ce que l'on repeint en ce moment : {genre, i, c}.
func revetement(genre: String) -> Dictionary:
	match genre:
		"sols":
			return salle.plan.sol
		"papiers":
			return salle.plan.papiers[_murs_choisis()[0]]
		"clotures":
			return salle.plan.clotures[_clotures_choisies()[0]]
		"rideaux":
			for t: Dictionary in salle.plan.trous:
				if t.has("r") and (not o.has("u") or is_same(t, o)):
					return t.r
	return {}


func repeint(c: Variant, genre: String) -> void:
	_photographie()
	match genre:
		"sols":
			salle.plan.sol.c = c
			salle.peint_le_sol()
		"papiers":
			for k in _murs_choisis():
				salle.plan.papiers[k].c = c
				salle.peint_le_mur(k)
		"clotures":
			for k in _clotures_choisies():
				salle.plan.clotures[k].c = c
				salle.refait_le_mur(k)
		"rideaux":
			var r := revetement(genre).duplicate()
			if not r.is_empty():
				r.c = c
				_met_les_rideaux(r)
	_fini("clic")


## quoi : « boiserie » ou « plafond ».
func peint_le_reste(quoi: String, c: String) -> void:
	_photographie()
	salle.plan[quoi] = c
	salle.peint_les_plinthes()
	salle.peint_le_plafond()
	_fini("clic")


# ---------------------------------------------------------------- annuler


## Tout ce qui peut changer, juste avant que ça change.
func _photographie() -> void:
	_avant.append(
		{
			plan = salle.plan.duplicate(true),
			reserve = foyer.reserve.duplicate(),
			acquis = foyer.acquis.duplicate(),
			pieces = partie.pieces
		}
	)
	if _avant.size() > PAS:
		_avant.pop_front()


func peut_annuler() -> bool:
	return essai or not _avant.is_empty()


func annule() -> void:
	if essai:
		renonce()
		return
	if _avant.is_empty():
		return
	var a: Dictionary = _avant.pop_back()
	_laisse()
	var plan := foyer.ici()
	plan.clear()
	plan.merge(a.plan)
	foyer.reserve = a.reserve
	foyer.acquis = a.acquis
	partie.pieces = a.pieces
	remonte()
	Bruits.joue("retour")
	change.emit()


## La pièce entière a changé d'un coup.
func remonte() -> void:
	_laisse()
	salle.monte(foyer.ici())
	salle.montre_le_rebord(true)
	_eclaire(0.0)


## Tout va dans la réserve : on repart d'une pièce nue.
func vide_tout() -> void:
	_photographie()
	foyer.vide(foyer.ici())
	remonte()
	_fini("range")


func remet_le_salon_d_avant() -> void:
	_photographie()
	foyer.remet_l_ancien_salon()
	remonte()
	_fini("gagne")


## C'est fini : les murs reprennent leur place autour de nous.
func finit() -> void:
	if essai:
		renonce()
	_laisse()
	salle.montre_le_rebord(false)
