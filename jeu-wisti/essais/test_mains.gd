extends Node
## Une vraie main : le doigt s'écrase, dérive et tremble, n'importe où sur sa vraie peau, pendant
## qu'il vit sa vie. On doit pouvoir le prendre partout, et jamais sans le vouloir.
## godot --headless --fixed-fps 30 --path . res://essais/test_mains.tscn -- maison
## parties : maison avec plumeau balle souris brosse croquettes erreurs lancement

const TOURS := 24
const PARTIES := [
	"maison", "avec", "plumeau", "balle", "souris", "brosse", "croquettes", "erreurs", "lancement"
]

var salon: Node3D
var chat: Chat
var echecs := 0
var _peau: MeshInstance3D
var _sommets: PackedVector3Array
var _os: PackedInt32Array
var _poids: PackedFloat32Array
var _ici: Array[Transform3D] = []


func _ready() -> void:
	Partie.efface()
	Meteo.forcee = "soleil"
	ecran_du_telephone(get_window())
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	chat = salon.chat
	await _images(60)
	_prepare()
	salon.ui.guide.set_process(false)
	salon.ui._mots.passe_tout()
	chat._attendu = false
	await _images(10)
	print(
		"      écran %s, pièce %s" % [get_viewport().get_visible_rect().size, salon.ui.cadre.size]
	)
	var quoi := OS.get_cmdline_user_args()
	for q in PARTIES if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		if q == "erreurs":
			await _erreurs()
		elif q == "lancement":
			await _lancement()
		elif not q in PARTIES:
			_verifie("partie inconnue : %s" % q, false)
		else:
			await _prises(q)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


## Sans écran, le moteur fait une image carrée : ici, celle d'un Pixel 11 Pro (1280 × 2856).
static func ecran_du_telephone(fenetre: Window) -> void:
	fenetre.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	fenetre.content_scale_size = Vector2i(1080, 2410)


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	if not ok:
		echecs += 1


# ---------------------------------------------------------------- sa vraie peau


func _prepare() -> void:
	_peau = chat._maille
	var a := _peau.mesh.surface_get_arrays(0)
	_sommets = a[Mesh.ARRAY_VERTEX]
	_os = a[Mesh.ARRAY_BONES]
	_poids = a[Mesh.ARRAY_WEIGHTS]
	chat.vivant.modification_processed.connect(_releve)


## Le doigt a pu passer à l'autre chat : à partir de maintenant, c'est lui qu'on vise.
func _suis() -> void:
	if chat != salon.chat:
		chat.vivant.modification_processed.disconnect(_releve)
		chat = salon.chat
		_peau = chat._maille
		chat.vivant.modification_processed.connect(_releve)
	await _images(1)


## Ses os tels qu'on les voit : après le regard, la queue et les muscles.
func _releve() -> void:
	var sk := _peau.skin
	var s := chat.squelette
	_ici.resize(sk.get_bind_count())
	for i in sk.get_bind_count():
		var os := s.find_bone(sk.get_bind_name(i))
		if os < 0:
			os = sk.get_bind_bone(i)
		_ici[i] = s.global_transform * s.get_bone_global_pose(os) * sk.get_bind_pose(i)


## Un point de lui, au hasard, sur l'écran ; hors de l'image : un autre.
func _sur_lui() -> Vector2:
	var par := _os.size() / _sommets.size()
	var image := Rect2(salon.ui.cadre.position, salon.ui.cadre.size).grow(-Porter.BORD * 1.5)
	for essai in 60:
		var k := randi() % _sommets.size()
		var p := Vector3.ZERO
		for j in par:
			p += (_ici[_os[k * par + j]] * _sommets[k]) * _poids[k * par + j]
		var d: Vector2 = salon.ui.depuis_piece(salon.camera.unproject_position(p))
		if image.has_point(d) and not _sur_un_bouton(d):
			return d
	return Vector2.INF


func _sur_un_bouton(d: Vector2) -> bool:
	for b: BaseButton in salon.ui.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and b.get_global_rect().has_point(d):
			return true
	return false


# ---------------------------------------------------------------- le doigt


func _touche(p: Vector2, bas: bool, doigt := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = doigt
	e.position = p
	e.pressed = bas
	_envoie(e)


func _glisse(de: Vector2, vers: Vector2, doigt := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = doigt
	e.position = vers
	e.relative = vers - de
	_envoie(e)


## Par le même chemin que sur le téléphone : le moteur en fait aussi une souris, pour les boutons.
func _envoie(e: InputEvent) -> void:
	Input.parse_input_event(e.xformed_by(get_window().get_final_transform()))
	Input.flush_buffered_events()


## Le doigt se pose et reste : jusqu'à trois millimètres en s'écrasant, puis trois par seconde.
## Renvoie au bout de combien de temps on le tient, ou -1.
func _garde(d: Vector2, dure: float) -> float:
	var ecrase := Vector2.from_angle(randf() * TAU) * randf_range(6.0, 45.0)
	var derive := Vector2.from_angle(randf() * TAU) * randf_range(0.0, 45.0)
	var ici := d
	_touche(d, true)
	for i in int(dure * 30.0):
		await get_tree().process_frame
		var t := i / 30.0
		var tremble := Vector2(sin(t * 50.0), cos(t * 63.0)) * 3.0
		var veut := d + ecrase * smoothstep(0.0, 0.3, t) + derive * t + tremble
		_glisse(ici, veut)
		ici = veut
		if salon.chat.porter.actif:  # le doigt prend celui qu'il touche, même si l'autre était visé
			return t
	return -1.0


func _prises(q: String) -> void:
	var pris := 0
	var tenus := 0
	var lent := 0.0
	var rates: Array[String] = []
	for tour in TOURS:
		await _suis()
		if q == "maison":
			salon.ui.maison()
		else:
			salon.ui.avec_wisti()
			if q != "avec" and salon.objets.sorti != q:
				salon.sort_objet(q)
		await _images(randi_range(30, 110))
		var d := _sur_lui()
		if d == Vector2.INF:
			continue
		var etat := chat.etat
		var saute := chat.allure.saut > 0.0
		var ici := chat.position
		var t := await _garde(d, 2.4 if saute else 1.9)
		if t >= 0.0:
			pris += 1
			lent = maxf(lent, t)
			await _images(24)  # il reste dans les mains tant qu'on ne lâche pas
			tenus += int(salon.chat.porter.actif)
		else:
			rates.append("%s (mode « %s »)" % [etat, salon._mode])
			print(
				(
					"      raté : visé %s, il a fait %.2f m, il s'est écarté de %.0f points"
					% [salon._sur_lui, ici.distance_to(chat.position), salon._ecart]
				)
			)
		_touche(d, false)
		await _images(36)
	var n := pris + rates.size()
	print("      %s : pris %d fois sur %d, en %.1f s au plus" % [q, pris, n, lent])
	_verifie("on le prend (%s) %s" % [q, rates], n >= TOURS / 2 and rates.size() <= n / 20)
	_verifie("et il reste dans les mains (%s)" % q, tenus == pris)
	salon.range_objet()


## Ce qui ne doit jamais le prendre : un petit coup, une caresse, la vue qu'on tourne.
func _erreurs() -> void:
	var fautes: Array[String] = []
	var venu := 0
	for tour in TOURS:
		var loin := tour % 2 == 0
		if loin:
			salon.ui.maison()
		else:
			salon.ui.avec_wisti()
		await _images(randi_range(40, 90))
		await _suis()
		var d := _sur_lui()
		if d == Vector2.INF:
			continue
		var coup := tour % 4 < 2
		if coup:
			await _garde(d, randf_range(0.06, 0.26))
		else:
			_touche(d, true)
			var pas := Vector2.from_angle(randf() * TAU) * randf_range(9.0, 22.0)
			for i in 40:
				_glisse(d, d + pas * (i if i < 20 else 40 - i))
				await get_tree().process_frame
		if salon.chat.porter.actif:
			fautes.append("%s, %s" % ["petit coup" if coup else "caresse", chat.etat])
		_touche(d, false)
		await _images(4)
		venu += int(loin and coup and salon.ui.avec)
		await _images(30)
	_verifie("jamais pris sans le vouloir %s" % [fautes], fautes.is_empty())
	_verifie("de loin, un petit coup mène à lui (%d fois)" % venu, venu >= TOURS / 4 - 1)
	await _mains_du_telephone()
	await _lache_sur_le_panneau()
	await _loin_de_lui()


## Un doigt de la main qui tient le téléphone touche le bord pendant ce temps.
func _mains_du_telephone() -> void:
	salon.ui.avec_wisti()
	await _images(60)
	for sens in 6:
		var bord: Vector2 = salon.ui.cadre.position + Vector2(10, 500)
		if sens % 2:
			bord.x = salon.ui.cadre.size.x - 8.0
		await _suis()
		while not chat.porter.peut():
			await _images(1)
		var d := _sur_lui()
		_touche(d, true)
		await _images(3)
		_touche(bord, true, 1)
		await _images(24)
		if not salon.chat.porter.actif:
			print("      %s mode « %s » sur lui %s" % [chat.etat, salon._mode, salon._sur_lui])
		_verifie("un doigt au bord ne gêne pas (%d)" % sens, salon.chat.porter.actif)
		_touche(bord, false, 1)
		await _images(3)
		_verifie("il se lève : on le tient toujours", salon.chat.porter.actif)
		_touche(d, false)
		for i in 60:  # au-dessus d'un meuble, on l'y dépose d'abord en douceur
			if salon.chat.porter.actif:
				await _images(1)
		_verifie("le doigt se lève : on le pose", not salon.chat.porter.actif)
		await _images(50)


## Le doigt qui le porte descend sur les boutons du bas, et s'y lève : on le pose quand même.
func _lache_sur_le_panneau() -> void:
	salon.ui.maison()
	await _images(50)
	await _suis()
	while not chat.porter.peut():
		await _images(1)
	var d := _sur_lui()
	await _garde(d, 2.0)
	var bas: Vector2 = (
		salon.ui.depuis_piece(salon.ui.cadre.size * Vector2(0.5, 1.0)) + Vector2(0, 330)
	)
	for i in 25:
		_glisse(d.lerp(bas, i / 25.0), d.lerp(bas, (i + 1) / 25.0))
		await _images(1)
	_verifie("au-dessus des boutons, on le porte encore", salon.chat.porter.actif)
	_touche(bas, false)
	await _images(2)
	var rien: bool = salon._doigts.is_empty() and salon.ui.a_la_maison()
	_verifie("lâché là, il retombe et rien ne s'ouvre", not salon.chat.porter.actif and rien)
	await _images(50)


## Le doigt attend loin de lui : on ne le prend pas.
func _loin_de_lui() -> void:
	var fautes := 0
	for tour in 8:
		if tour % 2:
			salon.ui.maison()
		else:
			salon.ui.avec_wisti()
		await _images(50)
		await _suis()
		var cadre := Rect2(salon.ui.cadre.position, salon.ui.cadre.size).grow(-80.0)
		var d := Vector2.ZERO
		var mieux := -1.0
		for coin: Vector2 in [Vector2(0, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			var p := cadre.position + cadre.size * coin
			var loin := INF
			for c: Chat in salon.duo.chats:
				for os in c.squelette.get_bone_count():
					var o: Vector3 = c._os(c.squelette.get_bone_name(os))
					loin = minf(
						loin,
						salon.ui.depuis_piece(salon.camera.unproject_position(o)).distance_to(p)
					)
			if loin > mieux:
				mieux = loin
				d = p
		chat._plan.clear()
		fautes += int(await _garde(d, 1.2) >= 0.0)
		_touche(d, false)
		await _images(20)
	_verifie("le doigt loin de lui ne le prend pas", fautes == 0)


## Comme chez toi : le titre, un nouveau jour, il t'attendait... et tout de suite, on le prend.
## Une fois sur deux, le doigt se pose même avant que l'image soit en place.
func _lancement() -> void:
	var ui: Interface = salon.ui
	var rates: Array[String] = []
	var mots := 0
	for tour in 12:
		if tour % 3 == 1:
			salon.partie.dernier_jour = "2026-01-01"
		ui.maison()
		salon.ouvre(true, true)
		while ui.rideau.ferme:
			await _images(1)
		await _images(20)
		var titre := Vector2(540, 2000)
		_touche(titre, true)
		await _images(3)
		_touche(titre, false)
		if tour % 2:
			await _images(randi_range(8, 30))
		else:
			while ui.ouverture:
				await _images(1)
			await _images(randi_range(2, 60))
		mots += int(ui._mots.ouvert())
		while chat.allure.saut > 0.0:
			await _images(1)
		var d := _sur_lui()
		var t := await _garde(d, 3.0)
		if t < 0.0 and not ui._mots.ouvert():
			rates.append("%d : %s, mode « %s »" % [tour, chat.etat, salon._mode])
		_touche(d, false)
		await _images(4)
		while ui._mots.ouvert():
			ui._mots.passe()
		await _images(30)
	print("      %d messages du jour" % mots)
	_verifie("dès le lancement, on le prend %s" % [rates], rates.is_empty())
	await _rien_devant()


## Rien d'invisible ne doit arrêter le doigt devant la pièce : seuls les boutons qu'on voit.
func _rien_devant() -> void:
	var devant := {}
	for loin: bool in [true, false]:
		if loin:
			salon.ui.maison()
		else:
			salon.ui.avec_wisti()
		salon.ui.bulle("Un petit mot en passant.", "main")
		await _images(40)
		var cadre := Rect2(salon.ui.cadre.position, salon.ui.cadre.size)
		for i in 24 * 34:
			var e := InputEventMouseMotion.new()
			e.position = (
				cadre.position + cadre.size * Vector2(i % 24 + 0.5, i / 24 + 0.5) / Vector2(24, 34)
			)
			_envoie(e)
			var c := get_viewport().gui_get_hovered_control()
			if c and not c is Touche:
				devant[c.get_class() + " " + str(c.name)] = true
	_verifie("rien d'invisible devant lui %s" % [devant.keys()], devant.is_empty())
