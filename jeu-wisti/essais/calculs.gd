extends Node
## Le temps de calcul de chaque image (tout sauf le dessin), en jouant : moyenne et pire image.
## godot --headless --fixed-fps 60 --path . res://essais/calculs.tscn [-- balade porter…]
## Une image à 60 par seconde laisse 16,7 ms ; un téléphone va deux à trois fois moins vite qu'ici.

const IMAGES := 900
const JEUX := ["repos", "marche", "plumeau", "balle", "porter", "balou", "litiere", "balade"]
## Au-delà, une nouveauté a alourdi le jeu : complet.sh le signale.
## En « étalons », le temps d'un petit calcul toujours pareil, refait à côté : la machine des essais
## va plus ou moins vite d'un moment à l'autre. La 0.27, à 60 images par seconde : 1,7 à 2,1 dans
## la pièce, 3,3 à 3,7 quand on le porte, 3,9 en balade. La 0.28, avec deux chats : 3,8 à 4,4 dans
## la pièce (deux fois un chat, et presque rien de plus), 5,8 quand on en porte un.
## 0.34 : deux corps pleins, qui se contournent et contournent tout, valent 0,4 étalon de plus
## 0.34.1 : la balle, de 6,8 à 7,5 selon l'heure ; la 0.34.0 fait 5 % de plus au même moment
const LIMITES := {"litiere": 9.2, "balade": 7.0, "porter": 8.2, "plumeau": 7.0, "balle": 7.8}
const LIMITE := 6.6

var salon: Node3D
var echecs := 0
var _t := PackedFloat32Array()
var _etalons := PackedFloat32Array()


func _ready() -> void:
	seed(3)
	Engine.max_fps = 0
	Partie.efface()
	var t := Time.get_ticks_usec()
	Foyer.depart = Foyer.salon_d_avant()
	if OS.has_environment("PLAN"):  # une autre pièce : un fichier .json
		Foyer.depart = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("PLAN")))
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	print(
		(
			"ouverture %.0f ms, moteur %s"
			% [(Time.get_ticks_usec() - t) / 1e3, OS.has_feature("debug")]
		)
	)
	salon.chat._attendu = false
	salon.ui.avec_wisti()
	for i in 60:
		await get_tree().process_frame
	var voulus := Array(OS.get_cmdline_user_args()).filter(
		func(q: String) -> bool: return q in JEUX
	)
	var mesures := 0
	for jeu: String in JEUX:
		if voulus and not jeu in voulus:
			continue
		seed(5)
		_t.clear()
		_etalons.clear()
		await call("_" + jeu)
		_dit(jeu)
		mesures += 1
	if mesures == 0:
		echecs += 1
		print("ECHEC rien n'a été mesuré")
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


func _joue(n: int, geste := Callable()) -> void:
	var avant := Time.get_ticks_usec()
	for i in n:
		if geste.is_valid():
			geste.call(i)
		await get_tree().process_frame
		var ici := Time.get_ticks_usec()
		_t.append((ici - avant) / 1000.0)
		if i % 20 == 0:
			_etalons.append(_etalon())
		avant = Time.get_ticks_usec()


func _etalon() -> float:
	var debut := Time.get_ticks_usec()
	var b := Basis.IDENTITY
	var v := Vector3.RIGHT
	for i in 2500:
		b = b.rotated(v, 0.01).orthonormalized()
		v = (v + b.x * 0.1).normalized()
	return (Time.get_ticks_usec() - debut) / 1000.0


func _dit(jeu: String) -> void:
	var somme := 0.0
	for v in _t:
		somme += v
	var pire := _t.duplicate()
	pire.sort()
	var ou := _t.find(pire[-1])
	print(
		(
			"CALCULS %-8s moyenne %.2f ms   une sur cent %.2f   pire %.2f (image %d)"
			% [jeu, somme / _t.size(), pire[int(pire.size() * 0.99)], pire[-1], ou]
		)
	)
	_etalons.sort()
	var vaut := somme / _t.size() / _etalons[_etalons.size() / 2]
	print("        soit %.2f étalons de %.2f ms" % [vaut, _etalons[_etalons.size() / 2]])
	if vaut > LIMITES.get(jeu, LIMITE):
		echecs += 1
		print("ECHEC %s : trop de calculs par image" % jeu)


func _repos() -> void:
	salon.chat.automatique = false
	await _joue(IMAGES)


func _marche() -> void:
	salon.chat.automatique = true
	for lieu: String in ["soleil", "fenetre", "toi"]:
		salon.chat.va_vers(lieu, 0.8)
		await _joue(IMAGES / 3)


func _plumeau() -> void:
	salon.sort_objet("plumeau")
	await _joue(IMAGES, func(i: int) -> void: _doigt(i, Vector2(540 + 260 * sin(i * 0.05), 1250)))
	_touche(Vector2(540, 1250), false)
	salon.range_objet()


func _balle() -> void:
	salon.sort_objet("balle")
	await _joue(IMAGES, _lance)
	salon.range_objet()


func _porter() -> void:
	salon.chat.oublie()
	salon.chat.porter.prend()
	await _joue(IMAGES)
	salon.chat.porter.pose()


## On nettoie leur litière, sans s'arrêter : le sable se laboure et s'éboule, un point à la fois.
## Balou passe au jardin : lui, les deux chats qui filent, puis lui et toi.
func _balou() -> void:
	if not Balou.existe():
		await _joue(30)
		return
	salon.ui.maison()
	salon.maison._y_va(salon.partie.foyer.rang(Foyer.JARDIN))
	for i in 60:
		await get_tree().process_frame
	salon.maison.balou.arrive()
	await _joue(IMAGES)
	salon.maison.balou.efface()
	salon.maison._y_va(salon.partie.foyer.dernier)


func _litiere() -> void:
	var m: Maisonnee = salon.maison
	m._y_va(m.foyer.rang(Foyer.LITIERE))
	for i in 6:
		Bac.ajoute(Litiere.bacs(m.foyer)[0])
	m.litiere.ici().a_jour()
	while salon.ui._mots.ouvert():
		salon.ui._mots.passe_tout()
	salon.ui.maison()
	await _calme(90)
	m.litiere.nettoie()
	await _calme(240)
	await _joue(IMAGES / 2, _laboure)
	print("        phase %d, %d mottes au seau" % [m.litiere.jeu.phase, m.litiere.jeu.jetees])
	m.litiere.finit()
	m._y_va(0)
	salon.ui.avec_wisti()
	await _calme(60)


func _laboure(i: int) -> void:
	var jeu: Nettoyage = salon.maison.litiere.jeu
	var p := Vector3(0.17 * sin(i * 0.045), Bac.SABLE, 0.22 * sin(i * 0.11))
	var e: InputEvent = InputEventScreenTouch.new() if i == 0 else InputEventScreenDrag.new()
	if i == 0:
		e.pressed = true
	e.position = salon.ui.depuis_piece(salon.camera.unproject_position(jeu.to_global(p)))
	jeu.geste(e)


func _calme(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _balade() -> void:
	var t := Trajet.new()
	for k: int in [1, 4, 6]:
		t.vers(PlanQuartier.CROISEMENTS[k])
	Quartier.prepare()
	while not Quartier.pret():
		await get_tree().process_frame
	var debut := Time.get_ticks_usec()
	salon._sort(t.complet(), Rencontres.tire())
	print("sortir %.0f ms" % ((Time.get_ticks_usec() - debut) / 1e3))
	await get_tree().process_frame
	await _joue(IMAGES)


func _touche(ou: Vector2, pose: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = ou
	e.pressed = pose
	Input.parse_input_event(e)


func _doigt(i: int, ou: Vector2) -> void:
	if i == 0:
		_touche(ou, true)
		return
	var e := InputEventScreenDrag.new()
	e.position = ou
	Input.parse_input_event(e)


func _lance(i: int) -> void:
	if i % 200 != 5:
		return
	_touche(Vector2(540, 1500), true)
	var e := InputEventScreenDrag.new()
	e.position = Vector2(600, 1100)
	e.relative = Vector2(60, -400)
	Input.parse_input_event(e)
	_touche(Vector2(600, 1100), false)
