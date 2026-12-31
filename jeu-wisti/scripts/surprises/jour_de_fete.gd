class_name JourDeFete
extends Node
## Les jours qui comptent : la Saint-Valentin, et les vôtres (prive/dates.json). Ce jour-là, la
## maison s'est décorée toute seule, les chats ont un nœud, et Luciano n'est pas venu les mains
## vides.

const SAINT_VALENTIN := {nom = "saint_valentin", mois = 2, jour = 14}
## Ce qu'on sort des cartons : le long d'un mur, debout dans un coin, au milieu du passage.
const DECORS := {
	coeur = ["guirlande_coeurs", "ballons_coeur", "petales"],
	gateau = ["guirlande_fanions", "ballons_ronds", "gateau_chat"],
}
const LIBRE := {petales = 0.42, gateau_chat = 0.34}  ## ce qu'il faut de place autour (m)
const MOTS := {
	saint_valentin =
	[
		"Joyeuse Saint-Valentin !\nLes fleurs sont pour toi. Les croquettes, pour eux.",
		"J'avais un poème. Bibou s'est assis dessus.\nIl reste la fin : « toi, moi, deux chats ».",
	],
	anniversaire =
	[
		"Joyeux anniversaire !\nLe gâteau est aux croquettes. Ici, ce sont eux qui décident.",
		"Fais un vœu, vite !\nMoi, le mien est déjà là, il tient le téléphone.",
	],
	rencontre =
	[
		"Tu sais quel jour on est ?\nLe jour où je t'ai rencontrée{ans}.",
		"C'est ma plus belle trouvaille.\nMême les chats sont d'accord.",
	],
}

static var ou_sont_les_dates := "res://prive/dates.json"  ## (les essais ont les leurs)

var fete := {}  ## celle d'aujourd'hui
var _s: Surprises
var _salle: Salle = null
var _la: Array[Meuble] = []
var _noeuds: Array[Harnais] = []
var _ballons: Meuble = null
var _elan := Vector2.ZERO  ## les ballons : où ils penchent, et leur vitesse
var _vite := Vector2.ZERO
var _t := 0.0
var _depuis := 0.0  ## depuis quand tout est tranquille (s)


func _init(s: Surprises) -> void:
	_s = s
	name = "JourDeFete"


## Vos dates à vous : [{nom, jour, mois, annee}]. Restent hors du dépôt, comme les photos.
static func dates() -> Array:
	var l := [SAINT_VALENTIN]
	if FileAccess.file_exists(ou_sont_les_dates):
		var q: Variant = JSON.parse_string(FileAccess.get_file_as_string(ou_sont_les_dates))
		if q is Array:
			l.append_array(q)
	return l


## La fête de ce jour-là, ou rien. La vôtre passe avant celle de tout le monde.
static func du(d: Dictionary) -> Dictionary:
	var l := dates()
	l.reverse()
	for f: Dictionary in l:
		if int(f.mois) == int(d.month) and int(f.jour) == int(d.day):
			return f
	return {}


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 2.0
		_quel_jour()
	if fete.is_empty():
		return
	var ici: Salle = _s.salon.piece.salle
	if ici != _salle and _a_la_maison():
		decore()
	_mets_les_noeuds()
	_se_balancent(delta)
	_offre(delta)


func _quel_jour() -> void:
	var f := du(Fetes.date()) if Fetes.actives else {}
	if f.get("nom", "") == fete.get("nom", ""):
		return
	range_tout()
	fete = f


func _a_la_maison() -> bool:
	return not (_s.salon.refuge or _s.salon.promenade or _s.salon.maison.en_main())


# ---------------------------------------------------------------- la maison


## On décore la pièce où l'on est, sans rien déplacer de ce qui s'y trouve.
func decore() -> void:
	oublie()
	if fete.is_empty() or not _a_la_maison():
		return
	_salle = _s.salon.piece.salle
	var pose := Poser.new(_salle)
	var quoi: Array = DECORS["gateau" if fete.nom == "anniversaire" else "coeur"]
	for i in 3:
		_au_mur(pose, quoi[0])
	_ballons = _debout(pose, quoi[1])
	if not _salle.a_ciel_ouvert():
		_au_milieu(quoi[2])
	if not _la.is_empty():
		_salle.ombres_au_sol()
		_salle.changee.emit()
		_s.salon.piece.refait_la_lumiere(false)


## On va déplacer les meubles : ceux-là n'en sont pas.
func range_tout() -> void:
	for m in _la:
		if is_instance_valid(m) and not m.is_queued_for_deletion() and m.get_parent() == _salle:
			_salle.enleve(m)
	oublie()
	for n in _noeuds:
		if is_instance_valid(n):
			n.porte(false)
			n.queue_free()
	_noeuds.clear()


## La pièce vient de changer (ou va changer) : ce qu'on y avait posé n'existe plus.
func oublie() -> void:
	_la.clear()
	_ballons = null
	_salle = null


func _ajoute(o: Dictionary) -> Meuble:
	var m: Meuble = _salle.pose(o, false)
	_la.append(m)
	return m


## Tout en haut d'un mur qu'on voit, là où rien ne pend déjà.
func _au_mur(pose: Poser, quoi: String) -> void:
	var devant := _devant()
	var mieux := INF
	var bon := {}
	for k in _salle.vrais_murs():
		if not _salle.mur_visible(k):
			continue
		var b := _salle.bouts(k)
		for i in 21:
			for y: float in [1.24, 1.34, 1.46, 1.6, 1.8]:
				var o := {i = quoi, c = 0}
				pose.met_au_mur(o, k, lerpf(b.x, b.y, (i + 0.5) / 21.0), y)
				var vers := (Vector3(o.x, 0, o.z) - _milieu()).normalized()
				var note := (1.0 - vers.dot(devant)) * 1.2 + absf(1.24 - y) * 0.7
				for m in _la:
					note += 1.6 * maxf(1.0 - Vector2(m.o.x - o.x, m.o.z - o.z).length() / 1.7, 0.0)
				if note < mieux and pose.tient(o):
					mieux = note
					bon = o
	if not bon.is_empty():
		_ajoute(bon)


func _debout(pose: Poser, quoi: String) -> Meuble:
	var devant := _devant()
	var o := {i = quoi, c = 0, x = 0.0, y = 0.0, z = 0.0, a = 0.0}
	var ou := _milieu() + devant * 1.2 + devant.cross(Vector3.UP) * 0.5
	return _ajoute(o) if pose.cherche(o, ou, [], true) else null


## Par terre, bien en vue, tourné vers nous.
func _au_milieu(quoi: String) -> void:
	var devant := _devant()
	var de := _milieu() - devant * 0.2 + devant.cross(Vector3.UP) * 0.3
	var mieux := INF
	var bon := Vector3.INF
	for i in 160:
		var r := 0.13 * sqrt(i as float)
		var p := de + Vector3(cos(i * 2.39996), 0, sin(i * 2.39996)) * r
		var q := Vector2(p.x, p.z)
		if not _salle.bornes.grow(-0.55).has_point(q) or Lieux.meubles(q) < LIBRE[quoi]:
			continue
		var note := r - 0.8 * minf(Lieux.meubles(q), 0.75)
		if note < mieux:
			mieux = note
			bon = p
	if bon.is_finite():
		_ajoute({i = quoi, c = 0, x = bon.x, y = 0.006, z = bon.z, a = atan2(-devant.x, -devant.z)})


func _milieu() -> Vector3:
	var c := _salle.bornes.get_center()
	return Vector3(c.x, 0, c.y)


func _devant() -> Vector3:
	var v: Vector3 = -_s.salon.camera.global_basis.z * Vector3(1, 0, 1)
	return v.normalized() if v.length() > 0.05 else Vector3(0, 0, -1)


# ---------------------------------------------------------------- ce qui vit


## Chacun son nœud, sauf en promenade, où il y a déjà le harnais.
func _mets_les_noeuds() -> void:
	var chats: Array = _s.salon.duo.chats
	if _noeuds.is_empty() and not _s.salon.refuge:
		for c: Chat in chats:
			var n := Harnais.new(c, "noeud")
			c.squelette.add_child(n)
			n.porte(true)
			_noeuds.append(n)
	for n in _noeuds:
		if not is_instance_valid(n):
			_noeuds.clear()  # une autre partie, d'autres chats
			return
		var oui: bool = not _s.salon.promenade
		if n.visible != oui:
			n.porte(oui)


## Les ballons suivent l'air de la pièce, et un chat qui passe les bouscule.
func _se_balancent(delta: float) -> void:
	if not is_instance_valid(_ballons):
		return
	var t := Time.get_ticks_msec() * 0.001
	var vers := Vector2(sin(t * 0.61), sin(t * 0.47 + 1.3)) * 0.016
	for c: Chat in _s.salon.duo.chats:
		var d := Vector2(_ballons.position.x - c.position.x, _ballons.position.z - c.position.z)
		if c.visible and d.length() < 0.34:
			vers += d.normalized() * (0.34 - d.length()) * 0.4
	_vite += ((vers - _elan) * 9.0 - _vite * 1.1) * minf(delta, 0.05)
	_elan += _vite * minf(delta, 0.05)
	# le mur est juste derrière : ils rebondissent dessus
	var droit := Basis(Vector3.UP, _ballons.o.get("a", 0.0))
	var dos := Vector2(-droit.z.x, -droit.z.z)
	if _elan.dot(dos) > 0.02:
		_elan -= dos * (_elan.dot(dos) - 0.02)
		_vite -= dos * maxf(_vite.dot(dos), 0.0) * 1.6
	var penche := _elan.length()
	if penche > 0.0001:
		_ballons.basis = Basis(Vector3(_elan.y, 0, -_elan.x) / penche, penche) * droit


func touche(p: Vector2) -> bool:
	if not is_instance_valid(_ballons) or not _s.libre():
		return false
	var cam: Camera3D = _s.salon.camera
	var o := cam.project_ray_origin(p)
	var v := cam.project_ray_normal(p)
	var c := _ballons.position + Vector3(0, 0.86, 0)
	var q := o + v * maxf((c - o).dot(v), 0.0)
	if q.distance_to(c) > 0.36:
		return false
	var a := Vector2(v.x, v.z).normalized() + Vector2(c.x - q.x, c.z - q.z) * 2.0
	_vite += a * 0.42
	Bruits.joue("pose", 1.5)
	return true


# ---------------------------------------------------------------- le bouquet


## Une fois dans la journée, quand tout est calme, Luciano arrive avec des fleurs.
func _offre(delta: float) -> void:
	var sait: Dictionary = _s.salon.partie.sait
	if sait.get("fete_vue", "") == Fetes.jour():
		return
	_depuis = _depuis + delta if _s.libre() and not _s.scene() else 0.0
	if _depuis < (4.0 if sait.has("appelle") else 9.0) or _s.salon._calme < 2.0:
		return
	sait["fete_vue"] = Fetes.jour()
	_depuis = 0.0
	if not Luciano.existe():
		_s.trouve("fete")
		return
	Bruits.joue("tinte")
	_s.salon.ui.luciano(mots()[0], "bouquet", _et_puis)


func _et_puis() -> void:
	_s.salon.ui.luciano(mots()[1], "rougit", _s.trouve.bind("fete"))


## Ce qu'il a à dire. Vos dates peuvent avoir leurs mots à elles.
func mots() -> Array:
	var l: Array = fete.get("mots", MOTS.get(fete.nom, MOTS.saint_valentin))
	var ans := int(Fetes.date().year) - int(fete.get("annee", Fetes.date().year))
	var dit := ""
	if ans > 0:
		dit = ", il y a %s" % ("tout juste un an" if ans == 1 else "%d ans" % ans)
	return l.map(func(q: String) -> String: return q.replace("{ans}", dit))
