class_name Accueil
extends Ouverture
## Au refuge, par-dessus l'image : le titre, le petit texte, puis la fiche de chaque enclos. On
## passe de l'un à l'autre avec les flèches ou en glissant le doigt.

signal regarde(lequel: int)
signal adopte
signal appelle  ## dans l'enclos vide, une petite voix
signal decouvre

const PAPIER := Color("fffdf7")
const BORD := Color("e0a83a")
const FICHE := 1000.0
const HAUTE := 640.0
const PLUS_HAUT := 0.43  ## où ils sont dans l'écran, au-dessus de la fiche
const HISTOIRE: Array[String] = [
	"Bonjour, et bienvenue au refuge !\nLuciano de Reggiano, vétérinaire.",
	"Ici, des chats attendent une famille.\nAujourd'hui, la famille, c'est toi.",
	"Ceux qui partagent un enclos ne se quittent pas : on les adopte toujours par deux.",
	"Chez toi, tu les nourris, tu les caresses, tu joues avec eux… et tu les regardes grandir.",
	"Comment choisir ? Entre nous, en général, ce sont eux qui choisissent.",
	"Les flèches te mènent d'un enclos à l'autre. Prends ton temps, et fais leur connaissance.",
	"Ton cœur bat un peu plus fort ? C'est eux.\nFais-moi confiance, je suis médecin.",
]
## Ce que fait Luciano en disant chacune.
const GESTES := ["salut", "explique", "deux", "idee", "pense", "montre", "pouce"]
const LUI := 1500.0  ## sa hauteur, debout sur la carte
## Devant le dernier enclos : entre les deux, un petit miaulement.
const SECRET: Array[String] = [
	"Et celui du fond…\nOn dirait qu'il est vide.",
	"Chut…\nTu as entendu ?",
]

var reviens := Callable()  ## une autre partie attend : de quoi y retourner

var _marge := 0.0
var _retour: Touche
var _carte: Control
var _lui: Luciano
var _page := -1  ## la phrase du début qu'on lit ; -1 : on fait le tour
var _ici := 0
var _secret := -1  ## où l'on en est de la surprise ; -1 : pas encore, ou déjà passée
var _decouverts := false
var _de := Vector2.INF  ## là où le doigt s'est posé
var _t_carte := 0.0


func pose(taille: Vector2, marge: float) -> void:
	super(taille, marge)
	_marge = marge
	if reviens.is_valid() and _retour == null:
		_retour = Ui.bouton(self, "Ma partie", Rect2(0, 0, 330, 84), Color("8a7bb8"), reviens, 40)
	if _retour:
		_retour.position = Vector2(taille.x - 366.0, marge + 16.0)
	if _carte:
		_carte.position = _place()


func _place() -> Vector2:
	return Vector2((size.x - FICHE) * 0.5, size.y - _marge - 36.0 - _carte.size.y)


## On a touché le titre : il s'en va, et le petit texte commence.
func commence() -> void:
	if _part or _t < 0.45:
		return
	Bruits.joue("ouvre")
	_quitte_le_titre()
	_raconte(0.35)


## On arrive de la maison : pas de titre.
func sans_titre() -> void:
	_part = true
	_titre.visible = false
	_mots.visible = false
	axe = PLUS_HAUT
	_raconte(1.6)


## Le petit texte du début, phrase par phrase.
func _raconte(attend: float) -> void:
	var t := create_tween()
	t.tween_property(self, "axe", PLUS_HAUT, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_IN_OUT
	)
	t.parallel().tween_callback(_suite.bind(true)).set_delay(attend)


## geste : c'est Luciano qui parle, debout sur la carte.
func _dit(mots: String, geste := "") -> void:
	_nouvelle_carte(330.0)
	var l := Ui.recit(_carte, mots, Rect2(60, 34, FICHE - 120.0, 250), 50)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ui.image(_carte, "continuer", Rect2(FICHE - 100.0, 238, 72, 72))
	Bruits.joue("message")
	if geste != "" and Luciano.existe():
		_luciano(geste, l)


func _luciano(geste: String, l: Label) -> void:
	Luciano.etiquette(_carte)
	if _lui == null:
		_lui = Luciano.new(Luciano.BLOUSE)
		add_child(_lui)
		_lui.arrive(Vector2(size.x * 0.5 + 100.0, _place().y + 16.0), LUI)
	move_child(_lui, _carte.get_index())  # derrière la carte
	_lui.parle(geste, l)
	if _page + 1 < GESTES.size():
		Luciano.prepare(Luciano.BLOUSE, GESTES[_page + 1])


func _suite(debut := false) -> void:
	if not debut and _t_carte < 0.35:
		return
	if _lui and _lui.finit_sa_phrase():
		return
	_page += 1
	if _page < HISTOIRE.size():
		_dit(HISTOIRE[_page], GESTES[_page])
		return
	_page = -1
	if _lui:
		_lui.s_en_va()
		_lui = null
	_fiche(_ici)


## Le dernier enclos : rien, une petite voix, puis les voilà.
func _suite_du_secret() -> void:
	if _carte == null or _t_carte < 0.35:
		return
	_secret += 1
	_retire_la_carte()
	if _secret < SECRET.size():
		appelle.emit()
		await _attends(1.5)
		_dit(SECRET[_secret])
	else:
		decouvre.emit()
		await _attends(5.2)
		_secret = -1
		_decouverts = true
		_fiche(_ici)


func _attends(duree: float) -> Signal:
	return get_tree().create_timer(duree).timeout


## La fiche d'un enclos (voir Refuge.ENCLOS).
func _fiche(i: int) -> void:
	_ici = i
	var e: Dictionary = Refuge.ENCLOS[i]
	var libre: bool = e.pris == ""
	_nouvelle_carte(HAUTE)
	var nom := Ui.texte(_carte, e.noms, Rect2(130, 30, FICHE - 260.0, 90), 70, Color("7a4a1e"))
	nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if i > 0:
		_fleche(Rect2(22, 24, 104, 104), -1)
	if i < Refuge.ENCLOS.size() - 1:
		_fleche(Rect2(FICHE - 126.0, 24, 104, 104), 1)
	for k in 2:
		_age(e.eux[k], Rect2(100 + 410 * k, 134, 390, 74), e.eux[k].nom)
	Ui.recit(_carte, e.mots, Rect2(64, 236, FICHE - 128.0, 190), 46)
	_points(i)
	if libre:
		var b := Ui.bouton(
			_carte, "Les adopter", Rect2(210, 494, 580, 116), Color("6fbf46"), adopte.emit
		)
		b.bruit = "ouvre"
	else:
		var s := Ui.boite(Color("f3e3cd"), 30, Color("e6c79a"), 4)
		Ui.plaque(_carte, Rect2(60, 494, FICHE - 120.0, 116), s)
		var l := Ui.texte(
			_carte, e.pris, Rect2(80, 494, FICHE - 160.0, 116), 42, Color("a8623c"), Ui.GRAS
		)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _age(lui: Dictionary, place: Rect2, nom: String) -> void:
	Ui.plaque(_carte, place, Ui.boite(Color("f8efdc"), 37, Color("ecd6a8"), 4))
	var mots := "%s · %s" % [nom, Croissance.dit(lui.mois)]
	var l := Ui.texte(_carte, mots, place, 40, Color("6d5230"), Ui.GRAS)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _fleche(place: Rect2, sens: int) -> void:
	var t := Touche.new(place, va.bind(sens))
	t.bruit = "page"
	_carte.add_child(t)
	var s := Ui.boite(Color("f0a24a"), int(place.size.x * 0.5), Color("fff3da"), 7)
	s.shadow_color = Color(0.35, 0.2, 0.05, 0.25)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 4)
	Ui.plaque(t, Rect2(Vector2.ZERO, place.size), s)
	var c := place.size * 0.5
	var pointe := Line2D.new()
	pointe.points = [
		c + Vector2(-10 * sens, -22), c + Vector2(12 * sens, 0), c + Vector2(-10 * sens, 22)
	]
	pointe.width = 13.0
	pointe.antialiased = true
	pointe.default_color = Color.WHITE
	pointe.joint_mode = Line2D.LINE_JOINT_ROUND
	pointe.begin_cap_mode = Line2D.LINE_CAP_ROUND
	pointe.end_cap_mode = Line2D.LINE_CAP_ROUND
	t.add_child(pointe)


## Où l'on en est : un point par enclos, et rien qui annonce le dernier.
func _points(i: int) -> void:
	var n := Refuge.ENCLOS.size() - int(not _decouverts)
	for k in n:
		var grand := 24.0 if k == i else 16.0
		var c := Vector2(FICHE * 0.5 + (k - (n - 1) * 0.5) * 48.0, 458.0)
		var s := Ui.boite(Color("e0893a") if k == i else Color("e4d3b4"), int(grand * 0.5))
		Ui.plaque(_carte, Rect2(c - Vector2.ONE * grand * 0.5, Vector2.ONE * grand), s)


func va(sens: int) -> void:
	var i := clampi(_ici + sens, 0, Refuge.ENCLOS.size() - 1)
	if i == _ici:
		return
	regarde.emit(i)
	if i != Refuge.A_NOUS or _decouverts:
		_fiche(i)
		return
	_ici = i
	_secret = 0
	_retire_la_carte()
	await _attends(1.3)
	_dit(SECRET[0])


## Le rideau est tombé : on est chez toi.
func termine() -> void:
	plein = 0.0
	fini.emit()


## On les a choisis : la fiche descend, il ne reste qu'eux.
func s_efface(mots: String) -> void:
	_retire_la_carte()
	var l := Ui.texte(self, mots, Rect2(40, size.y * 0.74, size.x - 80.0, 170), 66, PAPIER)
	l.add_theme_color_override("font_outline_color", Color("3a2529"))
	l.add_theme_constant_override("outline_size", 22)
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.5).set_delay(0.5)


func _retire_la_carte() -> void:
	if _carte == null:
		return
	var c := _carte
	_carte = null
	var t := create_tween()
	t.tween_property(c, "position:y", size.y + 40.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_IN
	)
	t.tween_callback(c.queue_free)


func _nouvelle_carte(haute: float) -> void:
	_t_carte = 0.0
	if _carte:
		_carte.queue_free()
	_carte = Control.new()
	_carte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_carte)
	_carte.size = Vector2(FICHE, haute)
	_carte.position = _place()
	var s := Ui.boite(PAPIER, 46, BORD, 9)
	s.shadow_color = Color(0.1, 0.08, 0.1, 0.35)
	s.shadow_size = 18
	Ui.plaque(_carte, Rect2(Vector2.ZERO, _carte.size), s)
	_carte.pivot_offset = _carte.size * Vector2(0.5, 1.0)
	_carte.scale = Vector2.ONE * 0.93
	_carte.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_carte, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	t.tween_property(_carte, "modulate:a", 1.0, 0.14)


func _process(delta: float) -> void:
	super(delta)
	_t_carte += delta


## Un doigt qui glisse sur l'image passe à l'enclos d'à côté.
func _gui_input(e: InputEvent) -> void:
	if e is not InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if e.pressed:
		_de = e.position
		return
	var glisse: Vector2 = e.position - _de if _de.is_finite() else Vector2.ZERO
	_de = Vector2.INF
	if not _part:
		commence()
	elif _page >= 0:
		_suite()
	elif _secret >= 0:
		_suite_du_secret()
	elif _carte and absf(glisse.x) > 90.0 and absf(glisse.x) > absf(glisse.y):
		Bruits.joue("page")
		va(-int(signf(glisse.x)))
