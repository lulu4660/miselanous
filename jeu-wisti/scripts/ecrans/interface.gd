# gdlint: disable=max-public-methods,max-returns
class_name Interface
extends CanvasLayer
## Deux écrans l'un sur l'autre, comme un livre ouvert : la pièce, et un panneau.
## À la maison, la pièce est en haut et les menus sous le pouce. Avec Wisti, tout glisse :
## la date et l'heure passent en haut, et lui vient en bas, en grand, là où le doigt le caresse.

const ECART := 14.0  ## entre les deux écrans
const GLISSE := 0.55  ## secondes pour échanger les deux écrans

var salon: Node3D
var partie: Partie
var vue: SubViewport
var cadre: TextureRect
var avec := false  ## vrai quand on est avec Wisti
var fete := false  ## une surprise se joue : les autres mots attendent
var marge := 0.0  ## ce que l'encoche et les coins du téléphone mangent
var outils: Outils
var rideau: Rideau
var ouverture: Ouverture  ## l'écran du titre, tant qu'on n'a pas touché
var guide: Guide
var traces := Traces.new()  ## ses pattes, sur la vitre

var _k := 0.0  ## 0 : à la maison, 1 : avec Wisti
var _taille := Vector2.ZERO
var _haut: Page
var _bulle: Bulle
var _bas: Control
var _page: Page
var _pile: Array[Callable] = []
var _mots: Message
var _geste := ""  ## le dernier geste de Luciano
var _conseils := 0
var _cadres: Array[Control] = []  ## les pointillés autour de son portrait
var _t := 0.0
var _t_page: Tween
var _compteur: Compteur


func _init(s: Node3D, p: Partie) -> void:
	salon = s
	partie = p


func _ready() -> void:
	add_child(Bruits.new())
	var nuit := ColorRect.new()
	nuit.color = Ui.NUIT
	nuit.set_anchors_preset(Control.PRESET_FULL_RECT)
	nuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nuit)
	vue = SubViewport.new()
	vue.size_2d_override_stretch = true
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vue.handle_input_locally = false
	# la pièce ne se dessine que dans son cadre, avec les ombres du jeu
	var racine := get_viewport()
	vue.positional_shadow_atlas_size = racine.positional_shadow_atlas_size
	for i in 4:
		vue.set_positional_shadow_atlas_quadrant_subdiv(
			i, racine.get_positional_shadow_atlas_quadrant_subdiv(i)
		)
	racine.disable_3d = true
	add_child(vue)
	cadre = TextureRect.new()
	cadre.texture = vue.get_texture()
	cadre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.material = ShaderMaterial.new()
	cadre.material.shader = load("res://shaders/cadre.gdshader")
	cadre.material.set_shader_parameter("grain", load("res://textures/grain.png"))
	add_child(cadre)
	add_child(traces)
	outils = Outils.new(self)
	add_child(outils)
	_bas = Control.new()
	_bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bas.clip_contents = true
	add_child(_bas)
	_bulle = Bulle.new()
	add_child(_bulle)
	guide = Guide.new(self)
	add_child(guide)
	_mots = Message.new()
	add_child(_mots)
	rideau = Rideau.new()
	add_child(rideau)
	add_child(Avance.new())
	salon.duo.change.connect(_autre_chat)
	racine.size_changed.connect(_place)
	_place()


func _process(delta: float) -> void:
	var but := 1.0 if avec else 0.0
	if _k != but:
		_k = move_toward(_k, but, delta / GLISSE)
		_range()
	if ouverture:
		_range()
	_t -= delta
	if _t < 0.0:
		_t = 0.5
		Luciano.passe_la_tete(self, 0.5)
		if _bas.visible and _page:
			_page.rafraichit()
		if _haut.visible:
			_haut.rafraichit()
		outils.rafraichit()


# ---------------------------------------------------------------- mise en place


func taille_panneau() -> Vector2:
	return Vector2(_taille.x, Ui.HAUT + marge)


func _place() -> void:
	_taille = get_viewport().get_visible_rect().size
	marge = _bords()
	_taille_la_piece()
	_bas.size = taille_panneau()
	_pose_le_haut()
	_mots.pose(_taille, marge)
	rideau.size = _taille
	if ouverture:
		ouverture.pose(_taille, marge)
	_taille_les_outils()
	_pile.resize(mini(_pile.size(), 1))
	if _pile.is_empty():
		_pile.append(PageMaison.new.bind(self))
	_montre(0)
	_range()


## La taille de l'image : son cadre, ou tout l'écran pendant le titre.
func _taille_la_piece() -> void:
	var h := _taille.y if ouverture else _taille.y - Ui.HAUT - marge - ECART
	cadre.size = Vector2(_taille.x, h)
	cadre.material.set_shader_parameter("taille", cadre.size)
	cadre.material.set_shader_parameter("vu", cadre.size)
	var fin := get_window().size.x / _taille.x
	vue.size = Vector2i((cadre.size * fin).round())
	vue.size_2d_override = Vector2i(cadre.size)


## Le titre : la pièce prend tout l'écran. Quand on le touche, elle se range dans son cadre ;
## l'image glisse sans jamais sauter, parce que l'objectif se décale au lieu de se couper.
func ouvre_le_titre(ensuite: Callable) -> void:
	if salon.refuge:
		ouverture = Accueil.new()
		salon.refuge.ecoute(ouverture)
		var une := Parties.derniere() if Partie.lit(Partie.CHEMIN) == null else 0
		if une > 0:
			ouverture.reviens = salon.change_de_partie.bind(Parties.reprend.bind(une))
	else:
		ouverture = Ouverture.new()
	add_child(ouverture)
	move_child(ouverture, rideau.get_index())
	_place()
	ouverture.eternue.connect(func() -> void: salon.vie.surprises.trouve("logo"))
	ouverture.fini.connect(
		func() -> void:
			ouverture.queue_free()
			ouverture = null
			salon.camera.set_perspective(30.0, 0.05, salon.camera.far)
			_taille_la_piece()
			_taille_les_outils()  # le titre prenait tout l'écran : ils seraient hors de l'image
			_range()
			ensuite.call()
	)
	if is_instance_valid(Intro.ici):  # c'est l'intro qui dira quand
		rideau.attend()
	elif not rideau.ferme:  # sinon, on arrive de la maison : il se lève tout seul
		leve_le_rideau()


## Le titre se montre. Après l'intro, tout est déjà dessiné : pas de lune, on ouvre.
func leve_le_rideau() -> void:
	var pret := func() -> bool: return not salon.piece.rayons.marche
	rideau.leve(ouverture.montre, not is_instance_valid(Intro.ici), pret)


## Ce que montre l'objectif quand l'image est plus haute que son cadre.
func _objectif() -> void:
	var k := ouverture.plein
	var h := _taille.y - Ui.HAUT - marge - ECART
	var c: Camera3D = salon.camera
	var point := 2.0 * c.near * tan(deg_to_rad(15.0)) / h * lerpf(1.0, Ouverture.LARGE, k)
	var axe := lerpf(h * 0.5, _taille.y * ouverture.axe, k)
	c.set_frustum(_taille.y * point, Vector2(0, (axe - _taille.y * 0.5) * point), c.near, c.far)
	cadre.material.set_shader_parameter("vu", Vector2(_taille.x, lerpf(h, _taille.y, k)))


## La date et l'heure, ou, dehors, la carte où l'on se suit.
func _pose_le_haut() -> void:
	if _haut:
		_haut.queue_free()
	_haut = PanneauBalade.new(self) if salon.promenade else PanneauHaut.new(self)
	_haut.add_child(CoinsDuCadre.new(_haut.size))
	add_child(_haut)
	move_child(_haut, _bas.get_index())


## Dehors, on est toujours avec lui ; au retour, on retrouve la maison. Le rideau cache le tour.
func en_balade(oui: bool) -> void:
	traces.efface()
	outils.ferme()
	_bulle.ferme()
	_mots.passe()
	avec = oui
	_k = 1.0 if oui else 0.0
	_pile.resize(1)
	_montre(0)
	_pose_le_haut()
	outils.pose()
	_range()


## On aménage : la pièce en haut, le catalogue en bas.
func en_amenagement(oui: bool) -> void:
	traces.efface()
	outils.ferme()
	_bulle.ferme()
	_pile.resize(1)
	_montre(0 if oui else -1)
	if oui:
		va(PageAmenage.new.bind(self))
	_range()


## On nettoie la litière : la pièce en haut, le compte en bas.
func en_nettoyage(oui: bool) -> void:
	traces.efface()
	outils.ferme()
	_bulle.ferme()
	_pile.resize(1)
	if oui:
		_pile.append(PageLitiere.new.bind(self))
	_montre(1 if oui else -1)
	_range()


## On vient de changer de pièce : le plan se referme.
func arrive_dans_la_piece() -> void:
	_pile.resize(2 if salon.maison.amenage else 1)
	_montre(0)


## L'encoche, la barre du bas et l'arrondi de l'écran.
func _bords() -> float:
	if not OS.has_feature("mobile"):
		return float(OS.get_environment("MARGE"))  # pour l'essayer sur un ordinateur
	var fen := Vector2(DisplayServer.window_get_size())
	var libre := DisplayServer.get_display_safe_area()
	var bord := maxf(libre.position.y, fen.y - libre.end.y)
	return clampf(bord * _taille.y / maxf(fen.y, 1.0), 0.0, 160.0)


func _taille_les_outils() -> void:
	outils.size = cadre.size
	traces.size = cadre.size
	outils.pose()


## Les deux écrans glissent ensemble, d'un seul mouvement.
func _range() -> void:
	var k := smoothstep(0.0, 1.0, _k)
	var pas := Ui.HAUT + marge + ECART
	_haut.position = Vector2(0, (k - 1.0) * pas)
	cadre.position = Vector2(0, k * pas)
	outils.position = cadre.position
	traces.position = cadre.position
	_bulle.position = cadre.position + Vector2((cadre.size.x - Bulle.TAILLE.x) * 0.5, 22)
	_bas.position = Vector2(0, k * pas + cadre.size.y + ECART)
	outils.visible = ouverture == null and salon.maison.en_main() == null
	_haut.visible = _k > 0.0
	_bas.visible = _k < 1.0
	if ouverture:  # le panneau monte par-dessus l'image
		_objectif()
		_bas.position.y = lerpf(_taille.y - Ui.HAUT - marge, _taille.y + 20.0, ouverture.plein)
	outils.regle(k)


## D'un point de l'écran à un point de la pièce, et l'inverse.
func vers_piece(p: Vector2) -> Vector2:
	return p - cadre.position


func depuis_piece(p: Vector2) -> Vector2:
	return p + cadre.position


func dans_piece(p: Vector2) -> bool:
	return Rect2(cadre.position, cadre.size).has_point(p)


# ---------------------------------------------------------------- pages


func va(page: Callable) -> void:
	_pile.append(page)
	_montre(1)


func retour() -> void:
	if _pile.size() > 1:
		_pile.pop_back()
		_montre(-1)


## La touche « retour » du téléphone : un pas en arrière. Faux s'il n'y a plus rien derrière.
func recule() -> bool:
	if rideau.ferme:
		pass
	elif ouverture:
		return false
	elif _mots.ouvert():
		_mots.passe()
	elif salon.promenade:
		rentrer()
	elif avec:
		maison()
	elif salon.maison.litiere.jeu:
		salon.maison.litiere.finit()
	elif salon.maison.amenage and _pile.size() == 2:
		if salon.maison.amenage.o.is_empty():
			salon.maison.finit()
		else:
			salon.maison.amenage.laisse()
	elif _pile.size() > 1:
		retour()
	else:
		return false
	return true


func maison() -> void:
	outils.ferme()
	_pile.resize(1)
	_montre(0)
	avec = false
	salon.gros_plan(false)


## Écourter la balade.
func rentrer() -> void:
	demande(
		Duo.dit("On rentre à la maison ?\nWisti prendra le chemin le plus court."),
		salon.promenade.rentre
	)


func avec_wisti() -> void:
	if avec:
		return
	if not salon.chat.visible:
		bulle("%s s'est mis à l'abri dans la maison !" % Duo.nom, Duo.portrait(salon.chat))
		return
	avec = true
	salon.appelle_toi()


## sens : 1 la page suivante arrive de droite, -1 on revient, 0 tout de suite.
func _montre(sens: int) -> void:
	var avant := _page
	_page = _pile.back().call()
	_page.add_child(CoinsDuCadre.new(_page.size))
	_bas.add_child(_page)
	if _t_page:
		_t_page.kill()
	for c in _bas.get_children():
		if c != _page and c != avant:
			c.queue_free()
	if avant == null:
		return
	if sens == 0 or not _bas.visible:
		avant.queue_free()
		return
	avant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.position.x = sens * _page.size.x
	_t_page = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_t_page.tween_property(_page, "position:x", 0.0, 0.30)
	_t_page.tween_property(avant, "position:x", -sens * _page.size.x, 0.30)
	_t_page.chain().tween_callback(avant.queue_free)


func page() -> Page:
	return _page


## Refait la page en cours : quelque chose vient de changer.
func refait() -> void:
	_montre(0)


func ouvre_affaires() -> void:
	if avec:
		maison()
	va(PageAffaires.new.bind(self))


func ouvre_sortir() -> void:
	va(PageSortir.new.bind(self))


func ouvre_fiche() -> void:
	va(PageFiche.new.bind(self))


## Le petit rond de l'autre : c'est de lui qu'on s'occupe maintenant.
func change_de_chat() -> void:
	if salon.duo.autre() == null:  # il est de l'autre côté du mur
		salon.maison.allees.appelle(salon.maison.allees.l_autre())
		return
	salon.occupe_toi_de(salon.duo.autre())
	if avec:
		salon.appelle_toi()


## Son nom, sa tête, ses besoins : tout ce qui parle du chat change avec lui.
func _autre_chat() -> void:
	_pile.resize(maxi(_pile.size(), 1))
	_montre(0)
	_pose_le_haut()
	_range()
	bulle(Duo.dit("Tu es avec Wisti") if avec else Duo.nom, Duo.portrait(salon.chat), 1.3)


# ---------------------------------------------------------------- actions


func sauve() -> void:
	salon.sauve()
	Bruits.joue("gagne")
	message("C'est noté dans le carnet.\nTout est gardé, tu peux fermer le jeu.")


func message(mots: String, suite := Callable()) -> void:
	_mots.dit(mots, suite)


## Luciano vient le dire lui-même, avec ce geste ; sans ses dessins, c'est un message ordinaire.
func luciano(mots: String, geste: String, suite := Callable()) -> void:
	_mots.dit(mots, suite, false, geste)


## Un petit mot en passant : il s'en va tout seul.
func bulle(mots: String, image := "", dure := Bulle.DURE) -> void:
	_bulle.dit(mots, image, dure)


func efface_bulle() -> void:
	_bulle.efface()


## Ce n'est pas le moment de dire autre chose : un message est là, ou une fête bat son plein.
func occupe() -> bool:
	return fete or pris()


## Vrai quand un message, le rideau ou le titre prend toute la place.
func pris() -> bool:
	return ouverture != null or rideau.ferme or _mots.ouvert() or (_k > 0.0 and _k < 1.0)


## Le jeu a commencé, et l'on voit la pièce.
func en_jeu() -> bool:
	return ouverture == null and not rideau.ferme


## Vrai sur le premier écran, celui de la maison.
func a_la_maison() -> bool:
	return not avec and _pile.size() == 1 and salon.promenade == null


## Où se trouve ce bouton sur l'écran, pour le montrer du doigt.
func ou_est(quoi: String) -> Vector2:
	match quoi:
		"voir":
			return _bas.position + (_page.corps.position + Vector2(128, 114) * Ui.P)
		"amenager":
			return _bas.position + (_page.corps.position + Vector2(44, 98) * Ui.P)
		"sortir":
			return _bas.position + (_page.corps.position + Vector2(56, 73) * Ui.P)
		"litiere":
			return cadre.position + Vector2(98, cadre.size.y - 105)
	return cadre.position + Vector2(94, 300)


## Clic ! Ce qu'on voit dans la pièce part dans l'album.
func prend_photo() -> void:
	var l := Album.liste()
	if l.size() >= Album.PLEIN:
		message("L'album est plein !\nJette quelques photos : Affaires, puis Souvenirs.")
		return
	outils.eclair()
	Bruits.joue("photo")
	var quoi: String = salon.duo.legende()
	await RenderingServer.frame_post_draw
	if Album.garde(vue.get_texture().get_image(), quoi):
		for c: Chat in salon.duo.chats:
			salon.vie.aujourdhui.note("photo", 1.0, c.qui)
		bulle("Dans l'album : « %s »" % quoi.trim_suffix("."), "objet_album", 2.6)
		partie.sait["photo"] = true
	else:
		bulle("La photo n'a pas pu être gardée.", "objet_album", 2.6)


func compte_les_images(oui: bool) -> void:
	if oui and _compteur == null:
		_compteur = Compteur.new(marge, salon.finesse)
		add_child(_compteur)
	elif not oui and _compteur:
		_compteur.queue_free()
		_compteur = null


func demande(mots: String, oui: Callable) -> void:
	_mots.dit(mots, oui, true)


## Le portrait touché : la vue s'approche de lui, ou s'éloigne.
func gros_plan() -> void:
	salon.gros_plan(not salon.pres_de_lui)
	for c in _cadres:
		if is_instance_valid(c):
			c.visible = salon.pres_de_lui


func suit_la_vue(c: Control) -> void:
	_cadres = _cadres.filter(func(o: Variant) -> bool: return is_instance_valid(o))
	_cadres.append(c)
	c.visible = salon.pres_de_lui


## Ce qu'on lit sur sa carte : le dessin, et un mot.
func humeur() -> Array[String]:
	var c: Chat = salon.chat
	if c.etat in Chat.DORMEUSES:
		return ["dort", "Il dort"]
	if c.plaisir > 0.35:
		return ["content", "Aux anges"]
	if partie.ventre < 0.30:
		return ["faim", partie.mot_faim()]
	if partie.soif < 0.30:
		return ["soif", partie.mot_soif()]
	if c.excitation > 0.45:
		return ["joueur", "Veut jouer"]
	match c.humeur.phase:
		Humeur.JOUEUR:
			return ["joueur", "Joueur"]
		Humeur.CURIEUX:
			return ["calme", "Curieux"]
		Humeur.ENDORMI:
			return ["dort", "A sommeil"]
	return ["calme", "Tranquille"]


## L'ampoule : ce qui lui ferait plaisir. C'est Luciano qui le dit, et parfois il en rajoute.
func conseil() -> void:
	_geste = Luciano.un_geste(_geste)
	if salon.promenade:
		luciano(Duo.dit(Conseils.dehors()), _geste)
	else:
		luciano(Conseils.donne(partie, salon.chat, avec), _geste)
	_conseils += 1
	if not Luciano.existe():
		return
	if _conseils % 4 == 2:
		luciano(Luciano.clin(), "pouce")
	elif _conseils % 4 == 0:
		var d := Luciano.doux()
		luciano(d[1], d[0])


## Vrai si l'ampoule doit s'allumer.
func veut_quelque_chose() -> bool:
	for c: Chat in salon.duo.chats:
		var b: Dictionary = partie.besoins[c.qui]
		if minf(minf(b.ventre, b.soif), b.poil) < 0.30:
			return true
	return Litiere.combien(partie.foyer) >= Litiere.SALE


## Les coins arrondis des panneaux : quatre petits morceaux de nuit.
class CoinsDuCadre:
	extends Control
	const R := 34.0

	func _init(taille: Vector2) -> void:
		size = taille
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 4:
			var s := Vector2(1.0 if i % 2 == 0 else -1.0, 1.0 if i < 2 else -1.0)
			var coin := Vector2(0.0 if i % 2 == 0 else size.x, 0.0 if i < 2 else size.y)
			var q := PackedVector2Array([coin - s])
			for a in 13:
				var t := a / 12.0 * PI * 0.5
				q.append(coin + s * (Vector2(1.0 - sin(t), 1.0 - cos(t)) * R))
			draw_colored_polygon(q, Ui.NUIT)
