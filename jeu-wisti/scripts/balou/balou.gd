class_name Balou
extends Node
## Balou, le berger malinois : de temps en temps il passe, saute la clôture du jardin et vient voir
## si les chats veulent jouer. Il est gentil comme tout ; eux filent à la maison. Et si tu es à
## l'intérieur, il vient à la fenêtre.

signal vient(ou: String)  ## « jardin » ou « vitre »
signal parti

const CORPS := "res://prive/balou.scn"
const PREMIERE := Vector2(140.0, 260.0)  ## sa première visite (s de jeu)
const ENTRE := Vector2(420.0, 1000.0)  ## et entre deux
const HEURES := Vector2(7.0, 21.75)
const PRET := 12.0  ## on le prépare un peu avant, sans que rien ne saute à l'image (s)
const RETOMBE := 1.1  ## la place qu'il lui faut pour retomber (m)
const LE_SOL := -0.06  ## l'herbe derrière les vitres
const TROP := 150.0  ## au bout de ce temps, il rentre quoi qu'il arrive (s)
const AVEC_TOI := 17.0
const CARESSE := 6.0  ## ce qu'une caresse ajoute (s)

var salon: Node3D
var maison: Maisonnee
var corps: CorpsBalou
var course: CourseBalou
var fuite: Fuite
var ou := ""  ## où il est : « jardin », « vitre » ; vide : chez lui

var _attend := 0.0
var _etapes: Array[Callable] = []
var _t := 0.0  ## depuis le début de l'étape
var _total := 0.0
var _neuf := true
var _k := 0
var _jeu := 0.0
var _humeur := ""
var _de := Vector3.ZERO  ## où il prend son appel, dehors
var _a := Vector3.ZERO  ## où il retombe, dedans
var _vitre := {}
var _haut := 0.8  ## ce qu'il doit franchir
var _mur := 0  ## de quel côté il arrive
var _pas := 0.0
var _k_t := 0.0  ## quand il passera à autre chose
var _cote := 1.0
var _regard := 0.0  ## de combien la vue s'occupe de lui, de 0 à 1
var _ombre: MeshInstance3D
var _buee: MeshInstance3D
var _bue := 0.0
var _demande := false
var _t_bruit := 0.0


func _init(m: Maisonnee) -> void:
	maison = m
	salon = m.salon
	name = "Balou"


func _ready() -> void:
	fuite = Fuite.new(maison.allees)
	_attend = _dans(ENTRE if salon.partie.sait.has("balou") else PREMIERE)


static func _dans(v: Vector2) -> float:
	return randf_range(v.x, v.y)


static func existe() -> bool:
	return ResourceLoader.exists(CORPS)


func la() -> bool:
	return ou != ""


## Le sol qu'il occupe au jardin, du nez à la queue : des ronds (x, z, rayon).
func place_prise() -> PackedVector3Array:
	var r := PackedVector3Array()
	if ou != "jardin" or corps == null or course.libre or course.saute_t >= 0.0:
		return r
	for z: float in [0.50, 0.12, -0.28]:
		var p := corps.position + corps.basis.z * z
		r.append(Vector3(p.x, p.z, 0.34))
	return r


# ---------------------------------------------------------------- quand il vient


func _process(delta: float) -> void:
	if not la():
		_regard = move_toward(_regard, 0.0, delta * 1.2)
		if _peut_venir():
			_attend -= delta
			if _attend < PRET and not _demande:
				_demande = ResourceLoader.load_threaded_request(CORPS) == OK
			if _attend < 0.0:
				_attend = 20.0
				arrive()
		if fuite.caches and _t_bruit <= 0.0:
			_ils_ressortent()
		_t_bruit -= delta
		return
	if not _chez_nous():
		efface()
		return
	_t += delta
	_total += delta
	_t_bruit -= delta
	if _total > TROP and _etapes.size() > 4:
		_etapes = _etapes.slice(-4)
		_suivante()
	if _etapes.is_empty():
		_s_en_va()
		return
	if _etapes[0].call(delta):
		_etapes.pop_front()
		_suivante()
	if corps:
		course.eux = salon.duo.chats if ou == "jardin" and _k > 0 else []
		course.maj(delta)
		_se_montre(delta)
	if ou == "jardin" and _k > 0:
		fuite.rentrez(delta)
	elif ou == "vitre" and _k > 0:
		fuite.cachez_vous(delta, corps.position + Vector3(0, 0.8, 0))


func _suivante() -> void:
	_t = 0.0
	_neuf = true


## La première image d'une étape.
func _debut() -> bool:
	var n := _neuf
	_neuf = false
	return n


## Ni en promenade, ni pendant qu'on aménage, ni derrière le rideau d'un autre lieu.
func _chez_nous() -> bool:
	return not (
		salon.promenade or maison.en_main() or salon.ui.ouverture or not salon.is_inside_tree()
	)


func _peut_venir() -> bool:
	if not _chez_nous() or not salon.ui.a_la_maison() or salon.ui.occupe() or not existe():
		return false
	if salon.refuge or salon.objets.sorti != "" or salon.chat.porter.actif or fuite.caches:
		return false
	if not salon.partie.sait.has("appelle"):  # le tout début : on ne mélange pas tout
		return false
	var h: float = Heure.maintenant()
	var ciel := Meteo.nombres()
	return h > HEURES.x and h < HEURES.y and ciel.y < 0.7 and ciel.z < 0.7


## Il se met en route. Faux : il n'y a pas de place pour lui ici.
func arrive() -> bool:
	if la() or not _le_prepare():
		return false
	_total = 0.0
	_k = 0
	_jeu = AVEC_TOI
	_humeur = ""
	if maison.allees.au_jardin():
		if not _choisit_la_cloture():
			return false
		ou = "jardin"
		_etapes = [
			_s_annonce, _accourt, _par_dessus.bind(true), _invite, _poursuit, _devant_la_porte
		]
		_etapes.append_array(
			[_avec_toi, _on_le_siffle, _retourne_a_la_cloture, _par_dessus.bind(false), _file]
		)
	else:
		if not _choisit_la_vitre():
			return false
		ou = "vitre"
		_etapes = [_s_annonce, _longe_le_mur, _a_la_vitre, _on_le_siffle, _quitte_la_vitre]
	salon.objets.range_tout()
	_suivante()
	vient.emit(ou)
	return true


## Un matin, il est déjà là, endormi. etape : ce qu'il fait jusqu'à ce qu'on le siffle.
func est_deja_la(p: Vector3, cap: float, etape: Callable) -> bool:
	if la() or not _le_prepare() or not _choisit_la_cloture():
		return false
	_total = 0.0
	_k = 0
	_humeur = ""
	ou = "jardin"
	corps.position = p
	corps.rotation.y = cap
	corps.sol = 0.0
	corps.pose = "dort"
	corps.souffle = 0.0
	corps.joie = 0.0
	corps.tout_de_suite()
	corps.show()
	course.stoppe()
	course.libre = false
	_etapes = [etape, _on_le_siffle, _retourne_a_la_cloture, _par_dessus.bind(false), _file]
	_suivante()
	vient.emit(ou)
	return true


func _le_prepare() -> bool:
	if corps:
		return true
	if not existe():
		return false
	if _demande:
		ResourceLoader.load_threaded_get(CORPS)
		_demande = false
	corps = CorpsBalou.new()
	corps.hide()
	salon.ui.vue.add_child(corps)
	course = CourseBalou.new(corps)
	_ombre = _feuille("res://shaders/balou_ombre.gdshader", Vector2(1.3, 1.9))
	_ombre.rotation.x = -PI * 0.5
	_buee = _feuille("res://shaders/balou_buee.gdshader", Vector2(0.24, 0.20))
	return true


func _feuille(ombreur: String, taille: Vector2) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = taille
	var m := ShaderMaterial.new()
	m.shader = load(ombreur)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	salon.ui.vue.add_child(mi)
	return mi


## Tout de suite, sans finir : on sort, on aménage, on nettoie la litière.
func efface() -> void:
	fuite.tous_la()
	if la():
		_s_en_va()
	_t_bruit = 0.0


func _s_en_va() -> void:
	ou = ""
	_etapes.clear()
	_attend = _dans(ENTRE)
	_demande = false
	_t_bruit = 3.0
	# il ne reviendra pas de sitôt : on rend sa place dans la mémoire
	for n: Node3D in [corps, _ombre, _buee]:
		n.queue_free()
	corps = null
	parti.emit()


func _ils_ressortent() -> void:
	_t_bruit = randf_range(2.5, 4.5)
	var c := fuite.ressort()
	if c and fuite.caches.is_empty():
		var mots := "%s passe le nez dehors…\nLa voie est libre !"
		salon.ui.bulle(mots % Duo.NOMS[c.qui], Duo.portrait(c), 3.0)


# ---------------------------------------------------------------- par où il passe


## La clôture qu'on a sous les yeux, un endroit dégagé derrière, et pas sur le dos d'un chat.
func _choisit_la_cloture() -> bool:
	var s: Salle = salon.piece.salle
	var h := Jardin.hauteurs(s)
	var oeil: Vector3 = salon.camera.global_position
	var vers: Vector3 = -salon.camera.global_basis.z
	var note := -INF
	for k in 3:
		var b := s.bouts(k)
		for i in 14:
			var u := randf_range(b.x + 0.9, b.y - 0.9)
			var a := s.sur_le_mur(k, u, 0.0, 1.35)
			if Lieux.meubles(Vector2(a.x, a.z)) < 0.34 or h[k] > 1.7:
				continue
			var plus := s.sur_le_mur(k, u, 0.0, 2.1)
			var n := (a - oeil).normalized().dot(vers) * 4.0
			n += minf(Lieux.meubles(Vector2(plus.x, plus.z)), 0.5) + randf() * 0.4
			for c: Chat in salon.duo.chats:
				n -= 2.0 * maxf(1.8 - c.position.distance_to(a), 0.0)
			if n > note:
				note = n
				_a = a
				_de = s.sur_le_mur(k, u, 0.0, -1.20)
				_haut = maxf(h[k] + 0.04, 0.6)
				_mur = k
	return note > -INF


## La vitre la plus en vue, assez basse pour qu'il y mette le nez.
func _choisit_la_vitre(pres_de := Vector3.INF) -> bool:
	var s: Salle = salon.piece.salle
	if s.a_ciel_ouvert():
		return false
	var oeil: Vector3 = salon.camera.global_position
	var vers: Vector3 = -salon.camera.global_basis.z
	var note := -INF
	for v in s.vitres():
		if v.bas > 1.15 or v.haut - maxf(v.bas, 0.3) < 0.5 or v.demi < 0.3:
			continue
		var n: float = ((v.ou as Vector3) - oeil).normalized().dot(vers) * 3.0 + randf() * 0.8
		n += 0.5 if v.bas > 0.4 else 0.0
		if pres_de.is_finite():
			n = -(v.ou as Vector3).distance_to(pres_de)
		if not s._cotes[int(v.m)].visible:
			n -= 6.0
		if n > note:
			note = n
			_vitre = v
			_mur = int(v.m)
	return note > -INF


# ---------------------------------------------------------------- ce qu'il fait, étape par étape


func _s_annonce(_delta: float) -> bool:
	if _debut():
		_cote = -1.0 if randf() < 0.5 else 1.0
		var d_ou := _de if ou == "jardin" else (_vitre.ou as Vector3)
		Bruitages.joue("aboie_loin", 0.85, 1.0, d_ou)
		fuite.dresse_l_oreille(d_ou)
		var mots := "Ouaf ! Ouaf !\nBalou arrive !"
		salon.ui.bulle(mots, "portrait_balou", 2.8)
	_tourne_la_vue(_delta)
	return _t > 1.5


## Tu entends aboyer : tu regardes de ce côté.
func _tourne_la_vue(delta: float) -> void:
	var n: Vector3 = Salle.VERS[_mur]
	var e := angle_difference(salon._lacet_voulu, atan2(n.x, n.z))
	if absf(e) > 0.6 and salon._doigts.is_empty():
		salon._lacet_voulu += (e - signf(e) * 0.6) * (1.0 - exp(-delta * 2.6))


## Au jardin : on le voit accourir derrière la clôture.
func _accourt(_delta: float) -> bool:
	if _debut():
		if not _place_nette(1.4):
			_choisit_la_cloture()
		var d := (_de - _a).normalized()
		corps.position = _de + d * 5.5 + d.cross(Vector3.UP) * _cote * 1.4
		corps.rotation.y = atan2(-d.x, -d.z)
		corps.sol = 0.0
		corps.vitesse = 3.6
		corps.replante()
		corps.show()
		course.libre = true
		course.va(PackedVector3Array([_de + d * 1.6, _de]), 4.4)
		corps.oreilles = -0.3
		corps.souffle = 0.5
		corps.joie = 0.5
	corps.regarde = _a + Vector3(0, 0.5, 0)
	corps.pose = "ramasse" if course.reste() < 0.55 else "debout"
	corps.vite_pose = 12.0
	var la_haut := course.arrive() or course.reste() < 0.26
	return la_haut and (_t > 6.0 or _place_nette(RETOMBE))


## Personne là où il va retomber, ni maintenant ni dans une demi-seconde.
func _place_nette(loin: float) -> bool:
	for c: Chat in salon.duo.chats:
		if not c.visible or c.etage != Lieux.SOL:
			continue
		for t: float in [0.0, 0.5, 1.0]:
			var la := c.position + c.global_basis.z * c.allure.vitesse * t
			if Vector2(la.x - _a.x, la.z - _a.z).length() < loin:
				return false
	return true


## L'appel, le vol par-dessus la clôture, la réception.
func _par_dessus(_delta: float, entre: bool) -> bool:
	if _debut():
		var de := corps.position
		var vers := _a if entre else _de
		course.libre = true
		course.saute(de, de + (vers - de), _haut)
		Bruitages.joue("fouette", 0.4, 0.7)
	corps.regarde = Vector3.INF
	if course.saute_t >= 0.0:
		return false
	corps.replante()
	Bruitages.joue("tombe_tapis", 0.75, 0.72)
	salon.effets.poussiere(corps.position + corps.basis.z * 0.2, 0.8)
	course.libre = not entre
	if entre:
		_k = 1
		salon.partie.sait["balou"] = true
		var eux := fuite.dehors()
		if eux.size() > 1:
			salon.ui.bulle("Wisti et Bibou filent à la maison !", "portrait_balou", 3.2)
		elif eux.size() == 1:
			salon.ui.bulle("%s file à la maison !" % Duo.NOMS[eux[0].qui], "portrait_balou", 3.2)
	return true


## Les coudes par terre, le derrière en l'air : « on joue ? » Ça leur laisse un peu d'avance.
func _invite(_delta: float) -> bool:
	if _debut():
		course.vise(_a + (_a - _de).normalized() * 0.7, 1.6)
		corps.joie = 1.0
	var c := _le_plus_pres()
	if c:
		corps.regarde = c.visage()
	if _t > 0.45 and corps.pose != "appel" and corps.vitesse < 1.2:
		course.stoppe()
		corps.pose = "appel"
		corps.vite_pose = 9.0
		_aboie(0.9)
	return _t > 1.7


## Il galope derrière eux, sans jamais les rattraper.
func _poursuit(_delta: float) -> bool:
	if _debut():
		corps.pose = "debout"
		corps.vite_pose = 8.0
	var c := _le_plus_pres()
	if c == null or _t > 9.0:
		return true
	corps.regarde = c.visage()
	var d := c.position - corps.position
	if _jeu_du_pas(0.3):
		var vite := clampf((d.length() - 1.25) * 2.2, 0.0, 3.6)
		if vite < 0.5:
			course.tourne_vers(c.position)
		else:
			var l: PackedVector3Array = c.lieux.chemin(corps.position, c.position)
			course.va(l, vite, INF, 1.2)
	if _t_bruit <= 0.0:
		_aboie(0.7)
		_t_bruit = randf_range(1.6, 2.8)
	return false


func _jeu_du_pas(chaque: float) -> bool:
	_pas -= get_process_delta_time()
	if _pas > 0.0:
		return false
	_pas = chaque
	return true


## Trop tard : il renifle la chatière, et gémit un peu.
func _devant_la_porte(_delta: float) -> bool:
	if _debut():
		if fuite.caches.is_empty():
			return true
		var t := Sorties.la_chatiere(maison.foyer.ici())
		if t.is_empty():
			return true
		var p := Sorties.devant(salon.piece.salle, t, 0.84)
		_va(p, 1.9, Sorties.devant(salon.piece.salle, t, 0.0))
		_humeur = "va"
	if _t > 8.0:
		return true
	if not course.arrive():
		return false
	if _humeur == "va":
		_humeur = "flaire"
		_t = 0.0
		corps.pose = "flaire"
		corps.vite_pose = 5.0
		corps.regarde = Vector3.INF
		Bruitages.joue("truffe", 0.8)
	elif _humeur == "flaire" and _t > 1.5:
		_humeur = "geint"
		corps.pose = "debout"
		corps.penche = 0.6 * _cote
		Bruitages.joue("geint", 0.7)
	return _humeur == "geint" and _t > 2.7


## Il vient te voir. Tu peux le caresser, ou l'appeler ailleurs.
func _avec_toi(delta: float) -> bool:
	if _debut():
		corps.penche = 0.0
		_humeur = ""
		_vient_a_toi()
		if _k == 1:
			_k = 2
			var mots := "Balou voulait juste jouer…\nFais-lui une caresse !"
			if salon.partie.sait.get("balou_caresse", false):
				mots = "Balou est tout content de te voir !"
			salon.ui.bulle(mots, "portrait_balou", 4.0)
	_jeu -= delta
	corps.joie = move_toward(corps.joie, 0.55, delta * 0.12)
	corps.souffle = move_toward(corps.souffle, 0.9, delta * 0.3)
	if _humeur == "va":
		if not course.arrive():
			return false
		_pose_toi("assis", 4.0)
	corps.regarde = salon.camera.global_position
	if _t > _k_t and _jeu > 3.0:
		_s_occupe()
	return _jeu < 0.0


func _pose_toi(quoi: String, dure: float) -> void:
	_humeur = quoi
	corps.pose = quoi
	corps.vite_pose = 4.5
	_k_t = _t + dure


## Devant toi, tourné vers toi.
func _vient_a_toi() -> void:
	var oeil: Vector3 = salon.camera.global_position
	var c := Lieux.centre()
	var d := Vector3(oeil.x - c.x, 0, oeil.z - c.z).normalized()
	var r: Rect2 = salon.piece.salle.bornes.grow(-1.0)
	var p := Vector2(c.x + d.x * 0.7, c.z + d.z * 0.7).clamp(r.position, r.end)
	_va(Vector3(p.x, 0, p.y), 1.7, oeil)
	_humeur = "va"


func _s_occupe() -> void:
	match ["appel", "flaire", "assis", "couche", "cherche"].pick_random():
		"appel":
			_pose_toi("appel", 1.8)
			corps.joie = 1.0
			_aboie(0.6)
		"flaire":
			_pose_toi("flaire", 2.0)
			Bruitages.joue("truffe", 0.6)
		"assis":
			_pose_toi("assis", 3.5)
			corps.penche = 0.5 * _cote
			_cote = -_cote
		"couche":
			_pose_toi("couche", 4.0)
		"cherche":  # ils ne voudraient pas ressortir, par hasard ?
			corps.pose = "debout"
			_etapes.insert(1, _avec_toi)
			_etapes[0] = _devant_la_porte
			_suivante()


## Quelqu'un siffle, au loin : il dresse les oreilles.
func _on_le_siffle(_delta: float) -> bool:
	if _debut():
		Bruitages.joue("sifflet", 0.8)
		corps.penche = 0.0
		corps.pose = "debout" if ou == "jardin" else corps.pose
		corps.vite_pose = 6.0
		corps.oreilles = -0.4
		corps.souffle = 0.1
		var la_bas := _de if ou == "jardin" else _dehors_loin()
		corps.regarde = la_bas + (la_bas - corps.position).normalized() * 6.0 + Vector3(0, 0.8, 0)
		salon.ui.bulle("On le siffle : Balou rentre chez lui.", "portrait_balou", 3.0)
	return _t > 1.5


func _retourne_a_la_cloture(_delta: float) -> bool:
	if _debut():
		corps.oreilles = 0.0
		corps.joie = 0.4
		var d := (_de - _a).normalized()
		var l: PackedVector3Array = salon.chat.lieux.chemin(corps.position, _a - d * 0.8)
		l.append(_a)
		course.va(l, 3.6)
		_humeur = ""
	if _t > 9.0:
		return true
	corps.regarde = _de + Vector3(0, 0.8, 0)
	var droit := absf(angle_difference(corps.rotation.y, Chat._cap(corps.position, _de)))
	corps.pose = "ramasse" if course.reste() < 0.5 and droit < 0.5 else "debout"
	return course.arrive() or course.reste() < 0.3


## De l'autre côté, il s'éloigne sans se retourner.
func _file(_delta: float) -> bool:
	if _debut():
		var d := (_de - _a).normalized()
		course.vise(corps.position + d * 9.0 + d.cross(Vector3.UP) * _cote * 3.0, 4.4)
	return _t > 1.9


# ---------------------------------------------------------------- derrière la vitre


func _dehors_loin() -> Vector3:
	var s: Salle = salon.piece.salle
	return s.sur_le_mur(int(_vitre.m), _vitre.u + _cote * 4.6, 0.0, -1.2)


func _devant_la_vitre() -> Vector3:
	# pas juste derrière le montant du milieu
	var loin := 0.62 if _vitre.bas < 0.4 else 0.66
	var u: float = _vitre.u + (_cote * 0.33 if _vitre.demi > 0.55 else 0.0)
	var p: Vector3 = salon.piece.salle.sur_le_mur(int(_vitre.m), u, 0.0, -loin)
	return Vector3(p.x, LE_SOL, p.z)


## On l'aperçoit qui passe, puis il fait demi-tour et vient mettre son nez à la vitre.
func _longe_le_mur(_delta: float) -> bool:
	var s: Salle = salon.piece.salle
	if _debut():
		var de := _dehors_loin()
		corps.position = Vector3(de.x, LE_SOL, de.z)
		var pres: Vector3 = s.sur_le_mur(int(_vitre.m), _vitre.u + _cote * 0.35, 0.0, -1.15)
		corps.rotation.y = Chat._cap(de, pres)
		corps.sol = LE_SOL
		corps.vitesse = 2.4
		corps.pose = "debout"
		corps.replante()
		corps.show()
		corps.joie = 0.8
		corps.souffle = 0.5
		course.libre = true
		var fin := _devant_la_vitre()
		course.va(PackedVector3Array([pres, fin]), 2.4, Chat._cap(fin, _vitre.ou), 0.16)
		salon.partie.sait["balou"] = true
	corps.regarde = _vitre.ou
	return course.arrive() or _t > 7.0


func _a_la_vitre(delta: float) -> bool:
	var s: Salle = salon.piece.salle
	var n: Vector3 = Salle.VERS[int(_vitre.m)]
	if _debut():
		_k = 1
		_jeu = AVEC_TOI + 3.0
		var ici := _devant_la_vitre()
		corps.position = ici
		corps.rotation.y = atan2(n.x, n.z)
		corps.bord = s.sur_le_mur(int(_vitre.m), 0.0, _vitre.bas + 0.02, -0.13)
		if Salle.en_travers(int(_vitre.m)):
			corps.bord.x = ici.x
		else:
			corps.bord.z = ici.z
		_pose_toi("assis" if _vitre.bas < 0.4 else "fenetre", 4.5)
		corps.vite_pose = 5.5
		corps.joie = 1.0
		_aboie_derriere(0.75)
		var mots := "Balou est à la fenêtre !\nIl voudrait jouer avec les chats…"
		salon.ui.bulle(mots, "portrait_balou", 4.2)
		_rentre_vite()
	_jeu -= delta
	var c := _le_plus_pres(true)
	var toi := fmod(_t, 9.0) > 5.5 or c == null
	corps.regarde = salon.camera.global_position if toi else c.visage()
	corps.souffle = 0.85 if fmod(_t, 7.0) > 2.0 else 0.15
	_embue(delta, n)
	if _t > _k_t and _jeu > 3.0:
		_k_t = _t + randf_range(2.5, 4.5)
		match randi() % 4:
			0:
				_aboie_derriere(0.55)
			1:
				corps.penche = 0.7 * _cote
				_cote = -_cote
				Bruitages.joue("geint", 0.35)
			2:
				corps.penche = 0.0
				if _vitre.bas < 0.4:
					corps.pose = "appel" if corps.pose == "assis" else "assis"
			3:
				corps.joie = 1.0
	corps.joie = move_toward(corps.joie, 0.5, delta * 0.1)
	return _jeu < 0.0


## Celui qui était au jardin rentre par la chatière, le poil dressé.
func _rentre_vite() -> void:
	var c := maison.allees.absent()
	if (
		c == null
		or Sorties.la_chatiere(maison.foyer.ici()).is_empty()
		or maison.allees.en_travers()
	):
		return
	maison.allees.panique = true
	maison.allees.revient(c)
	salon.ui.bulle(
		"%s rentre du jardin à toute vitesse :\nBalou est là !" % Duo.NOMS[c.qui],
		Duo.portrait(c),
		3.8
	)


func _embue(delta: float, n: Vector3) -> void:
	var nez := corps.museau()
	var p: Vector3 = salon.piece.salle.sur_le_mur(int(_vitre.m), 0.0, 0.0, -0.05)
	var loin := (p - nez).dot(n)
	var veut := corps.souffle if loin < 0.42 else 0.0
	_bue = move_toward(
		_bue, veut * (0.75 + 0.25 * sin(_t * 13.0)), delta * (2.2 if veut > _bue else 0.35)
	)
	_buee.visible = _bue > 0.01
	var ici := nez + n * loin
	_buee.position = _buee.position.lerp(ici, 1.0 if _bue < 0.05 else 1.0 - exp(-delta * 2.0))
	_buee.rotation.y = atan2(n.x, n.z)
	(_buee.material_override as ShaderMaterial).set_shader_parameter("force", _bue)


func _quitte_la_vitre(_delta: float) -> bool:
	var s: Salle = salon.piece.salle
	if _debut():
		corps.pose = "debout"
		corps.vite_pose = 6.0
		corps.oreilles = 0.0
		corps.regarde = Vector3.INF
		_humeur = ""
	_buee.visible = _buee.visible and _t < 0.4
	if _t < 0.45:
		return false
	if _humeur == "":
		_humeur = "file"
		_k = 0
		var de: Vector3 = s.sur_le_mur(int(_vitre.m), _vitre.u + _cote * 0.8, 0.0, -1.2)
		course.va(PackedVector3Array([de, _dehors_loin()]), 2.6)
		var devant: Vector3 = s.sur_le_mur(int(_vitre.m), _vitre.u, 0.0, 0.55)
		fuite.respirez(devant)
	return _t > 3.6 or course.arrive()


# ---------------------------------------------------------------- lui et toi


## Le doigt l'a-t-il touché ? Il adore ça.
func touche(p: Vector2) -> bool:
	if not la() or corps == null or not corps.visible:
		return false
	var o: Vector3 = salon.camera.project_ray_origin(p)
	var ici := corps.touche(o, salon.camera.project_ray_normal(p))
	if not ici.is_finite():
		return false
	corps.joie = 1.0
	corps.souffle = 0.9
	corps.penche = 0.35 * _cote
	_cote = -_cote
	_jeu = minf(_jeu + CARESSE, 30.0)
	if ou == "vitre":
		_aboie_derriere(0.4)
		return true
	for i in 3:
		salon.effets.brille(ici + Vector3(randf_range(-0.12, 0.12), 0.08 * i, 0.0))
	Bruitages.joue("geint" if randf() < 0.3 else "truffe", 0.4, 1.1)
	Input.vibrate_handheld(18)
	if not salon.partie.sait.get("balou_caresse", false):
		salon.partie.sait["balou_caresse"] = true
		salon.ui.bulle("Balou adore les caresses !", "portrait_balou", 2.8)
	return true


## Les chats sont rentrés, et tu touches l'herbe : c'est lui qui vient.
func appelle(p: Vector2) -> bool:
	if ou != "jardin" or salon.chat.visible or _etapes.is_empty() or _etapes[0] != _avec_toi:
		return false
	var o: Vector3 = salon.camera.project_ray_origin(p)
	var t := Lieux.touche(o, salon.camera.project_ray_normal(p))
	if t.is_empty() or t.has("m"):
		return false
	corps.pose = "debout"
	corps.penche = 0.0
	_va(t.point, 2.2, salon.camera.global_position)
	_humeur = "va"
	_jeu = maxf(_jeu, 8.0)
	salon.effets.appelle(t.point)
	return true


## On passe d'une pièce à l'autre pendant qu'il est là.
func change_de_piece() -> void:
	fuite.tous_la()
	if not la():
		return
	var dehors := maison.allees.au_jardin()
	if dehors and _choisit_la_cloture():
		ou = "jardin"
		var c := Lieux.centre()
		corps.position = salon.chat.lieux.accessible(Vector3(c.x, 0, c.z - 1.2))
		corps.rotation.y = 0.0
		corps.sol = 0.0
		corps.bord = Vector3.INF
		corps.pose = "debout"
		corps.replante()
		course.libre = false
		_k = 1
		_jeu = AVEC_TOI
		_etapes = [_poursuit, _devant_la_porte, _avec_toi, _on_le_siffle]
		_etapes.append_array([_retourne_a_la_cloture, _par_dessus.bind(false), _file])
	elif not dehors and _choisit_la_vitre(salon.chat.position):
		ou = "vitre"
		_k = 1
		_etapes = [_longe_le_mur, _a_la_vitre, _on_le_siffle, _quitte_la_vitre]
		course.stoppe()
		course.saute_t = -1.0
		course.libre = false
		corps.hide()
	else:
		efface()
		return
	_buee.hide()
	_suivante()


# ---------------------------------------------------------------- petits outils


func _va(p: Vector3, vite: float, vers: Vector3) -> void:
	var fin: Vector3 = salon.chat.lieux.accessible(p)
	corps.pose = "debout"
	corps.vite_pose = 7.0
	Lieux.voisins = PackedVector3Array()
	course.libre = false
	course.va(salon.chat.lieux.chemin(corps.position, fin), vite, Chat._cap(fin, vers))


func _le_plus_pres(tous := false) -> Chat:
	var l: Array = salon.duo.chats if tous else fuite.dehors()
	var pres: Chat = null
	for c: Chat in l:
		if c.visible and (pres == null or _loin(c) < _loin(pres)):
			pres = c
	return pres


func _loin(c: Chat) -> float:
	return c.position.distance_to(corps.position)


func _aboie(force: float) -> void:
	corps.jappe()
	Bruitages.joue("aboie", force, randf_range(0.97, 1.03), corps.position)


func _aboie_derriere(force: float) -> void:
	corps.jappe()
	Bruitages.joue("aboie_loin", force, 1.04, corps.position)


## Son ombre, son souffle, et le mur qui s'efface avec lui.
func _se_montre(delta: float) -> void:
	if ou == "vitre" and course.libre:  # avant, il n'est pas encore à sa place
		corps.visible = salon.piece.salle._cotes[int(_vitre.m)].visible
	var m: ShaderMaterial = _ombre.material_override
	_ombre.visible = corps.visible
	_ombre.position = Vector3(corps.position.x, corps.sol + 0.012, corps.position.z)
	_ombre.rotation.y = corps.rotation.y
	m.set_shader_parameter("haut", maxf(corps.position.y - corps.sol, 0.0))
	var pres := 1.0 if ou == "jardin" else 0.35
	Bruitages.dure("halete", corps.souffle * pres * float(corps.visible) * 0.7)
	var voulu := 0.0
	if corps.visible and salon.ui.a_la_maison():
		if ou == "jardin":
			voulu = 1.0 if not salon.chat.visible or course.saute_t >= 0.0 else 0.55
		else:
			voulu = 0.85 if _etapes.size() == 3 and _t < 5.0 else 0.18
	_regard = move_toward(_regard, voulu, delta * 1.1)


## La vue s'occupe aussi de lui : elle se tourne quand il arrive, et ne garde que lui quand les
## chats sont rentrés.
func cadre(but: Vector3) -> Vector3:
	if not salon.chat.visible:
		but = _ou_ils_sont_rentres()
	if corps == null or not corps.visible or _regard <= 0.0:
		return but
	return but.lerp(_a_regarder(), smoothstep(0.0, 1.0, _regard))


## Lui, ou l'endroit de la clôture par où il arrive et s'en va.
func _a_regarder() -> Vector3:
	var lui := (corps.visage() + corps.croupe()) * 0.5
	var r: Rect2 = salon.piece.salle.bornes.grow(0.2)
	var p := Vector2(lui.x, lui.z).clamp(r.position, r.end)
	return Vector3(p.x, lui.y, p.y)


func _ou_ils_sont_rentres() -> Vector3:
	var t := Sorties.la_chatiere(maison.foyer.ici())
	if t.is_empty():
		return Lieux.centre() + Vector3(0, 0.3, 0)
	return Sorties.devant(salon.piece.salle, t, 0.5) + Vector3(0, 0.3, 0)


## Ce qu'il faut garder à l'image à la place d'un chat qu'on ne voit plus.
func a_sa_place(p: Vector3) -> Vector3:
	if salon.chat.visible:
		return p
	return _a_regarder() if corps and corps.visible else _ou_ils_sont_rentres()
