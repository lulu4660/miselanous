class_name Lettre
extends Node
## La lettre en morceaux : cinq bouts de papier égarés dans la maison, au jardin, en promenade, et
## un sous un chat. Réunis, ils se recollent. Le texte reste hors du dépôt (prive/lettre.txt) ;
## tant qu'il n'y est pas, rien de tout ça n'existe.

const BOUTS := ["salon", "litiere", "jardin", "balade", "chat"]
const QUOI := "bout_de_lettre"
const COUCHE := 12.0  ## depuis combien de temps il est couché dessus (s)

static var ou_est_elle := "res://prive/lettre.txt"  ## (les essais ont la leur)

var _s: Surprises
var _salle: Salle = null
var _la: Meuble = null
var _nom := ""  ## lequel est posé là
var _eclat := 4.0
var _couches := {}  ## chat -> depuis combien de temps il est couché
var _a_montrer := ""  ## ramassé en promenade : on le regarde une fois rentré
var _t := 0.0


func _init(s: Surprises) -> void:
	_s = s
	name = "Lettre"


static func mots() -> String:
	if not FileAccess.file_exists(ou_est_elle):
		return ""
	return FileAccess.get_file_as_string(ou_est_elle).strip_edges()


static func existe() -> bool:
	return mots() != ""


## Les bouts qu'on a, dans l'ordre où on les a trouvés.
func trouves() -> Array:
	var sait: Dictionary = _s.salon.partie.sait
	if sait.get("lettre") is not Array:
		sait["lettre"] = []
	return sait["lettre"]


func entiere() -> bool:
	return trouves().size() >= BOUTS.size()


func manque(nom: String) -> bool:
	return existe() and nom not in trouves()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_regarde()
	_sous_un_chat(delta)
	if not is_instance_valid(_la):
		return
	_eclat -= delta
	if _eclat <= 0.0 and _s.tranquille():
		_eclat = randf_range(6.0, 9.0)
		_s.salon.effets.brille(_la.position + Vector3(0, 0.05, 0))


## Le bout de cette pièce-ci est par terre, dans un coin.
func _regarde() -> void:
	if not existe():
		return
	var salon: Node3D = _s.salon
	if salon.refuge or salon.promenade or salon.maison.en_main():
		return
	if _a_montrer != "" and _s.libre() and not _s.scene():
		var nom := _a_montrer
		_a_montrer = ""
		_montre_la(nom)
	if salon.piece.salle == _salle:
		return
	oublie()
	_salle = salon.piece.salle
	var genre: String = salon.partie.foyer.ici().genre
	var nom := genre if genre in ["litiere", "jardin"] else "salon"
	if manque(nom):
		var ou := _un_coin(nom)
		if ou.is_finite():
			_pose_la(nom, ou)


func _pose_la(nom: String, ou: Vector3) -> void:
	_nom = nom
	_la = _salle.pose(
		{i = QUOI, c = 0, x = ou.x, y = ou.y, z = ou.z, a = randf_range(-0.7, 0.7)}, false
	)
	_la.rotation.x = 0.42  # il s'est posé un peu de travers : on voit l'écriture
	_la.position.y += 0.055 if _salle.a_ciel_ouvert() else 0.024
	_salle.ombres_au_sol()


## La pièce vient de changer (ou va changer) : ce qu'on y avait posé n'existe plus.
func oublie() -> void:
	_la = null
	_nom = ""
	_salle = null


## On déplace les meubles : il se rangera ailleurs.
func range_tout() -> void:
	if is_instance_valid(_la) and not _la.is_queued_for_deletion() and _la.get_parent() == _salle:
		_salle.enleve(_la)
	oublie()


## Au bord de la pièce, à côté d'un meuble s'il y en a, là où l'on peut le voir. Toujours au même
## endroit tant que rien ne bouge.
func _un_coin(nom: String) -> Vector3:
	var r := RandomNumberGenerator.new()
	r.seed = hash(nom + str(_s.salon.partie.sait.get("ne_le", 0)))
	var b := _salle.bornes
	var milieu := b.get_center()
	var devant: Vector3 = -_s.salon.camera.global_basis.z
	var de := Vector2(devant.x, devant.z).normalized()
	var mieux := -INF
	var bon := Vector3.INF
	for i in 90:
		var p := Vector2(
			r.randf_range(b.position.x + 0.22, b.end.x - 0.22),
			r.randf_range(b.position.y + 0.22, b.end.y - 0.22)
		)
		var libre := Lieux.meubles(p)
		if libre < 0.12:
			continue
		var note := r.randf() * 0.5 - absf(libre - 0.2) * 0.9
		note += 0.4 * (p - milieu).normalized().dot(de)  # plutôt au fond
		if _cache(p, milieu - de * 1.2):
			note -= 0.8  # caché derrière quelque chose
		if note > mieux:
			mieux = note
			bon = Vector3(p.x, 0.0, p.y)
	return bon


## Un meuble entre ce bout de papier et là d'où l'on regarde ?
func _cache(p: Vector2, oeil: Vector2) -> bool:
	return range(1, 8).any(func(k: int) -> bool: return Lieux.meubles(p.lerp(oeil, k / 9.0)) < 0.02)


## Un chat qui se relève : il était couché dessus depuis le début.
func _sous_un_chat(delta: float) -> void:
	if trouves().size() < 2 or not manque("chat") or is_instance_valid(_la):
		return
	for c: Chat in _s.salon.duo.chats:
		if c.etat in Chat.COUCHEES:
			_couches[c] = float(_couches.get(c, 0.0)) + delta
			continue
		var depuis: float = _couches.get(c, 0.0)
		_couches[c] = 0.0
		if depuis < COUCHE or not _s.libre() or c.etage > 0.01 or _salle == null:
			continue
		_pose_la("chat", c.position)
		_s.salon.effets.brille(c.position + Vector3(0, 0.08, 0))
		var qui: String = c.qui.capitalize()
		_s.salon.ui.bulle("%s était couché sur quelque chose !" % qui, "morceau", 5.0)


func touche(p: Vector2) -> bool:
	if not is_instance_valid(_la) or not _s.libre():
		return false
	var cam: Camera3D = _s.salon.camera
	var c := _la.position + Vector3(0, 0.02, 0)
	if cam.is_position_behind(c):
		return false
	var loin := p.distance_to(cam.unproject_position(c))
	var large := cam.unproject_position(c + cam.global_basis.x * 0.11).distance_to(
		cam.unproject_position(c)
	)
	var taille: float = _s.salon.ui.vue.get_visible_rect().size.x
	if loin > maxf(large, taille * 0.045):
		return false
	var nom := _nom
	range_tout()
	ramasse(nom)
	_montre_la(nom)
	return true


func ramasse(nom: String) -> void:
	if not manque(nom):
		return
	trouves().append(nom)
	Bruits.joue("papier")
	_s.salon.sauve()


## Ramassé en promenade : on verra ce que c'est à la maison.
func rapporte() -> void:
	ramasse("balade")
	_a_montrer = "balade"


func _montre_la(nom: String) -> void:
	ouvre(nom, _et_apres)


## La lettre, telle qu'on l'a pour l'instant.
func ouvre(nouveau := "", suite := Callable()) -> void:
	var l: Array = trouves().map(func(n: String) -> int: return BOUTS.find(n))
	_s.salon.ui.add_child(Feuille.new(_s.salon.ui, mots(), l, BOUTS.find(nouveau), suite))


func _et_apres() -> void:
	var n := trouves().size()
	if entiere():
		_s.salon.ui.luciano(
			"Voilà, tu as tout retrouvé.\nJe l'avais déchirée, je n'osais pas te la donner.",
			"rougit",
			_c_est_range
		)
	elif n == 1:
		(
			_s
			. salon
			. ui
			. luciano(
				(
					"Un bout de papier ? Fais voir… Ce n'est rien.\nSurtout, ne cherche pas les %d autres."
					% (BOUTS.size() - 1)
				),
				"rougit"
			)
		)


func _c_est_range() -> void:
	_s.salon.ui.bulle(
		"Elle est rangée dans leur journal :\ntu peux la relire quand tu veux.", "lettre", 6.0
	)
	_s.trouve("lettre")
