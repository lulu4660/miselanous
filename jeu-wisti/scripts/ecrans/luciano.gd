class_name Luciano
extends Control
## Luciano de Reggiano, le vétérinaire du refuge : dessiné, et jamais animé pour de vrai. Deux
## dessins par geste, qu'on échange pendant qu'il parle, comme dans un livre qu'on feuillette.
## Ses dessins sont dans prive/ : sans eux, le jeu parle tout seul, comme avant.

const NOM := "Luciano de Reggiano"
const LETTRES := 46.0  ## ce qu'il dit en une seconde
const POSE := 0.17  ## le temps d'un dessin
const BLOUSE := "vet"
const CHEZ_TOI := "ville"
const FORME := 810.0 / 1296.0  ## large, sur haut
const HAUT := 1100.0  ## sa hauteur s'il était entier
const BUSTE := 0.57  ## on ne voit que le haut de son corps, des cheveux à la taille

## Quand il passe dire un mot, sans rien expliquer : [le geste, les mots].
const DOUX := [
	["salut", "Tu crois au coup de foudre ?\nOu je ressors, et je repasse par la chatière ?"],
	["fier", "Vacciné, vermifugé, propre et très câlin. À adopter d'urgence.\nJe parle de moi."],
	["coeur", "J'ai soigné beaucoup de cœurs.\nLe mien, c'est toi qui l'as."],
	["explique", "Un chat m'a donné ton numéro.\nEnfin… il a marché sur ton téléphone."],
	[
		"calme",
		"Tu as un poil de chat sur l'épaule.\nNon, laisse : ça me fait une excuse pour approcher."
	],
	["pouce", "Eux, ils ronronnent quand tu arrives.\nMoi aussi, mais ça s'entend moins."],
	["idee", "Si tu étais une croquette, tu serais la dernière du paquet. Celle qu'on se dispute."],
	["fier", "J'ai nettoyé mes lunettes, pour être sûr. C'est bien toi, la plus belle vue d'ici."],
	[
		"explique",
		"Radio, prise de sang, écho : tout est normal. C'est juste toi qui me fais cet effet."
	],
	["coeur", "Tu m'as griffé le cœur.\nPas besoin de pansement : un bisou suffira."],
	["salut", "Je passais juste voir si tout allait bien.\nBon. D'accord. Je passais te voir."],
	["calme", "Ils dorment seize heures par jour. Moi, je passe les miennes à penser à toi."],
	["idee", "Ordonnance du jour : un câlin à chacun. Et je compte bien faire la queue."],
	["montre", "Attention, sol glissant : je viens encore de craquer pour toi."],
	["pouce", "Diagnostic : sourire contagieux.\nJe crois bien que je l'ai attrapé."],
	["fier", "La plus jolie moustache de la maison ?\nJe te laisse réfléchir. Mais pas trop."],
	["explique", "Gratte-moi derrière l'oreille, pour voir. Je ne réponds plus de rien."],
	[
		"coeur",
		"Un chat a neuf vies. J'en passerais huit avec toi.\nLa neuvième, c'est pour la sieste."
	],
]
## Après un vrai conseil, de temps en temps.
const CLINS := [
	"Fin du conseil.\nDébut du numéro de charme.",
	"Ça fera un bisou. Je prends aussi la carte.",
	"Ça marche aussi sur les vétérinaires.\nJe dis ça comme ça.",
	"Et regarde-moi dans les lunettes quand je t'explique.",
	"Je pourrais te l'expliquer encore. Juste pour rester un peu.",
	"Oui, je dis ça à tout le monde. Non, c'est faux.",
	"Je note : très douée… et très jolie.\nC'est pour le dossier.",
	"Si tu ne trouves pas, appelle-moi.\nSi tu trouves, appelle-moi aussi.",
]
## On tapote ses lunettes ; à la cinquième fois : [il les essuie, puis il avoue].
const LUNETTES := [
	[
		"Hé, mes lunettes !\nAttends, il y a des traces de doigts partout…",
		"Voilà. Je te vois de nouveau.\nEnfin, toi… je te vois même les yeux fermés."
	],
	[
		"Encore ? Je venais de les nettoyer !\nBon. Un petit coup de chiffon…",
		"Sans elles, tout est flou. Sauf toi.\nLa science n'explique pas pourquoi."
	],
	[
		"C'est fragile, ces choses-là, tu sais.\nUn peu comme moi.",
		"Quoi, je suis tout rouge ?\nC'est la lampe. C'est sûrement la lampe."
	],
	[
		"Cinq fois. Tu as touché mes lunettes cinq fois.\nJe compte, figure-toi.",
		"Bon, j'avoue : je les salis exprès.\nComme ça, tu t'approches."
	],
]
const VERRES := Rect2(0.32, 0.135, 0.36, 0.115)  ## où elles sont dans ses dessins
const GESTES := ["explique", "idee", "montre", "calme"]

static var absent := false  ## pour les essais : comme si ses dessins manquaient
static var _clin := randi() % CLINS.size()
static var _doux := randi() % DOUX.size()
static var _vient := randf_range(360.0, 600.0)  ## avant qu'il passe la tête de lui-même

var tenue := CHEZ_TOI
var geste := ""

var _dessins: Array[Texture2D] = []
var _image: TextureRect
var _label: Label
var _dit := 0.0
var _t := 0.0
var _k := 0
var _part := false


static func existe() -> bool:
	return not absent and ResourceLoader.exists(_chemin(BLOUSE, "salut", 0))


static func _chemin(t: String, g: String, k: int) -> String:
	return "res://prive/luciano_%s_%s%s.webp" % [t, g, "_2" if k else ""]


## Un geste pour un conseil, jamais le même deux fois de suite.
static func un_geste(avant := "") -> String:
	return GESTES.filter(func(g: String) -> bool: return g != avant).pick_random()


static func clin() -> String:
	_clin = (_clin + 1) % CLINS.size()
	return CLINS[_clin]


static func doux() -> Array:
	_doux = (_doux + 1) % DOUX.size()
	return DOUX[_doux]


## Ses prochains dessins se préparent pendant qu'on lit.
static func prepare(t: String, g: String) -> void:
	for k in 2:
		if ResourceLoader.exists(_chemin(t, g, k)):
			ResourceLoader.load_threaded_request(_chemin(t, g, k))


func _init(habit := CHEZ_TOI) -> void:
	tenue = habit
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_image)


## Il se tient derrière la boîte, sur le côté droit ; il arrive par en bas, d'un petit élan.
func arrive(boite: Rect2) -> void:
	size = Vector2(HAUT * FORME, HAUT * BUSTE)
	position = _sa_place(boite)
	_image.size = Vector2(size.x, HAUT)
	_image.pivot_offset = _image.size * Vector2(0.5, 1.0)
	_image.position.y = size.y
	var t := create_tween()
	t.tween_property(_image, "position:y", 0.0, 0.46).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)


## La boîte a changé de hauteur : il suit.
func reste(boite: Rect2) -> void:
	create_tween().tween_property(self, "position", _sa_place(boite), 0.18)


## Le bas de son dessin est caché par la boîte ; sa main tendue ne sort pas de l'écran.
func _sa_place(boite: Rect2) -> Vector2:
	return Vector2(boite.end.x + 24.0 - size.x * 0.925, boite.position.y + 40.0 - size.y)


## Il le dit en faisant ce geste ; ses mots s'écrivent à mesure sur cette étiquette.
func parle(ce_geste: String, sur: Label = null, dure := 0.0) -> void:
	_change(ce_geste)
	_label = sur
	_dit = dure
	if sur:
		sur.visible_ratio = 0.0
		_dit = sur.get_total_character_count() / LETTRES
	_t = 0.0


func _change(g: String) -> void:
	if g == geste:
		return
	geste = g
	_dessins.clear()
	for k in 2:
		var c := _chemin(tenue, g, k)
		if ResourceLoader.exists(c):
			_dessins.append(ResourceLoader.load_threaded_get(c) if _prete(c) else load(c))
	_montre(0)


static func _prete(c: String) -> bool:
	return ResourceLoader.load_threaded_get_status(c) == ResourceLoader.THREAD_LOAD_LOADED


func _montre(k: int) -> void:
	_k = k
	if not _dessins.is_empty():
		_image.texture = _dessins[k % _dessins.size()]


func bavarde() -> bool:
	return _dit > 0.0


## On a touché : s'il parlait encore, tout s'écrit d'un coup.
func finit_sa_phrase() -> bool:
	if not bavarde():
		return false
	_dit = 0.0
	if is_instance_valid(_label):
		_label.visible_ratio = 1.0
	_montre(0)
	return true


## p : là où l'on a touché, dans le repère de son parent. Elles bougent, et ça tinte.
func touche_ses_lunettes(p: Vector2, combien: int) -> bool:
	var q := (p - position - _image.position) / _image.size
	if _part or not VERRES.has_point(q) or not ResourceLoader.exists(_chemin(tenue, "essuie", 0)):
		return false
	Bruits.joue("tinte", 0.94 + 0.06 * combien)
	var t := create_tween()
	for a: float in [0.022, -0.016, 0.008, 0.0]:
		t.tween_property(_image, "rotation", a * (1.0 + 0.25 * combien), 0.055)
	return true


## Il s'en va, par où il est venu.
func s_en_va() -> void:
	if _part:
		return
	_part = true
	_dit = 0.0
	var t := create_tween()
	(
		t
		. tween_property(_image, "position:y", size.y * 1.02, 0.36)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_IN)
	)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	if _dit <= 0.0:
		return
	_t += delta
	_dit -= delta
	if is_instance_valid(_label):
		var n := _label.get_total_character_count()
		_label.visible_ratio = minf(_t * LETTRES / maxf(n, 1.0), 1.0)
	if _dit <= 0.0:
		_montre(0)
		_image.rotation = 0.0
		return
	var k := int(_t / POSE)
	if k % 2 != _k:  # un dessin, l'autre, et la feuille bouge un peu
		_montre(k % 2)
		_image.rotation = [-0.006, 0.007, 0.0, -0.009, 0.005][k % 5]


## Son nom, sur le bord de la boîte.
static func etiquette(boite: Control) -> void:
	var s := Ui.boite(Color("e0893a"), 30, Color("fff3da"), 6)
	s.shadow_color = Color(0.1, 0.08, 0.1, 0.25)
	s.shadow_size = 6
	var place := Rect2(30, -40, 440, 68)
	Ui.plaque(boite, place, s)
	var l := Ui.texte(boite, NOM, place, 38, Color.WHITE, Ui.GRAS)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Son portrait dans une bulle, ou le dessin qu'on aurait mis sans lui.
static func portrait(sinon: String) -> String:
	return "portrait_luciano" if existe() else sinon


## La première fois qu'il vient à la maison. neuf : on arrive du refuge, il vient de nous parler.
static func se_presente(ui: Interface, neuf: bool) -> void:
	if neuf:
		ui.luciano("Re-bonjour !\nC'est encore Luciano. J'ai laissé ma blouse au refuge.", "salut")
	else:
		ui.luciano("Bonjour !\n%s, vétérinaire du refuge. Je viens aux nouvelles." % NOM, "salut")


static func reste_dans_le_coin(ui: Interface) -> void:
	ui.luciano(
		"Une question ? Touche l'ampoule, et j'arrive.\nMême sans question, d'ailleurs.", "pouce"
	)


## Deux jours sur trois, il commence la journée par une de ses phrases.
static func passe_te_voir(ui: Interface, jour: String) -> void:
	if existe() and hash(jour) % 3 != 0 and ui.partie.sait.has("luciano"):
		_drague(ui)


## Et quand on joue depuis un moment, il passe la tête, sans raison valable.
static func passe_la_tete(ui: Interface, delta: float) -> void:
	if ui.ouverture or not ui.a_la_maison() or ui.partie.sait.get("luciano") == null:
		return
	_vient -= delta
	if _vient < 0.0 and not ui.occupe() and existe():
		_vient = randf_range(600.0, 1100.0)
		_drague(ui)


static func _drague(ui: Interface) -> void:
	var d := doux()
	ui.luciano(d[1], d[0])
