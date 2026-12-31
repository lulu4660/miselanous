class_name Outils
extends Control
## Ce qui est posé sur la pièce : la flèche de la maison, les affaires, l'objet sorti, l'ampoule,
## et la main qui suit le doigt.

var ui: Interface
var manche: Manche  ## dehors, le rond sous le doigt qui guide Wisti
var _avec: Control  ## les boutons, quand on est avec lui
var _heure: Label  ## la petite heure, quand on est à la maison
var _degres: Label  ## et le temps qu'il fait
var _ciel: TextureRect
var _temps: Touche  ## le petit ciel se touche : le temps qui vient
var _coin: Control  ## la litière à portée de doigt, quand on est à la maison
var _coin_dit := ""
var _ampoule: Touche
var _objet: Touche
var _nom := ""
var _main: TextureRect
var _main_nom := ""
var _revoir: Touche  ## sa dernière chute, au ralenti
var _film: Control  ## ce qui s'affiche pendant le ralenti
var _bobine: Panel
var _prise := 0.0  ## l'anneau qui se remplit pendant qu'on garde le doigt sur lui
var _ou := Vector2.ZERO


func _init(i: Interface) -> void:
	ui = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func pose() -> void:
	for c in get_children():
		c.free()
	_objet = null
	_coin = null
	_coin_dit = ""
	_revoir = null
	_film = null
	_nom = ""
	_main_nom = ""
	manche = Manche.new()
	manche.size = size
	add_child(manche)
	if ui.salon.promenade and not ui.salon.partie.sait_guider:
		manche.enseigne()
	_avec = Control.new()
	_avec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avec.size = size
	add_child(_avec)
	if ui.salon.promenade:
		_icone("maisonnette", "rentrer", 14.0, ui.rentrer)
	else:
		_icone("retour", "maison", 14.0, ui.maison).bruit = "ouvre"
		_icone("affaires", "affaires", 200.0, ui.ouvre_affaires)
	_ampoule = Ui.touche(_avec, "ampoule", Rect2(size.x - 172, 18, 150, 150), ui.conseil)
	var photo := Rect2(size.x - 170, 200, 146, 146)
	Ui.touche(_avec, "appareil", photo, ui.prend_photo).bruit = ""
	_heure = Ui.etiquette(
		self, "", Rect2(size.x - 210, size.y - 84, 186, 60), HORIZONTAL_ALIGNMENT_RIGHT
	)
	_heure.add_theme_font_size_override("font_size", 54)
	_heure.add_theme_color_override("font_color", Color("3a7fb5"))
	_degres = Ui.etiquette(
		self, "", Rect2(size.x - 330, size.y - 84, 110, 60), HORIZONTAL_ALIGNMENT_LEFT
	)
	_degres.add_theme_font_size_override("font_size", 44)
	_degres.add_theme_color_override("font_color", Color("3a7fb5"))
	_ciel = Ui.image(self, "vu_soleil", Rect2(size.x - 402, size.y - 88, 64, 64))
	_temps = Ui.touche(self, "", Rect2(size.x - 420, size.y - 100, 210, 92), _ouvre_le_ciel)
	_main = Ui.image(self, "main", Rect2(0, 0, 150, 150))
	_main.pivot_offset = Vector2(75, 75)
	_main.visible = false
	rafraichit()


func _icone(nom: String, mots: String, y: float, action: Callable, ou := _avec) -> Touche:
	var t := Ui.touche(ou, "", Rect2(14, y, 170, 176), action)
	Ui.image(t, nom, Rect2(8, 32, 144, 144))
	Ui.etiquette(t, mots, Rect2(8, 0, 200, 44), HORIZONTAL_ALIGNMENT_LEFT)
	return t


## k : 0 à la maison, 1 avec lui.
func regle(k: float) -> void:
	_avec.modulate.a = k
	_avec.visible = k > 0.02
	for n: Control in [_heure, _degres, _ciel]:
		n.modulate.a = 1.0 - k
	_temps.visible = k < 0.5 and _ciel.visible
	if _coin:
		_coin.modulate.a = 1.0 - k
		_coin.visible = k < 0.98


func ferme() -> void:
	montre_main("", Vector2.ZERO)


func _ouvre_le_ciel() -> void:
	if not ui.occupe():
		ui.va(PageMeteo.new.bind(ui))


func rafraichit() -> void:
	var h := Time.get_time_dict_from_system()
	_heure.text = "%02d:%02d" % [h.hour, h.minute]
	_ciel.visible = Heure.sous_le_ciel()
	_degres.visible = _ciel.visible
	_temps.visible = _ciel.visible and ui.salon.promenade == null and _heure.modulate.a > 0.5
	if _ciel.visible:
		_degres.text = "%d°" % roundi(Meteo.ici().degres)
		_ciel.texture = Ui.image_de(Meteo.image())
	_montre_le_coin()
	var allume: bool = ui.salon.promenade != null or ui.veut_quelque_chose()
	var nom := "ampoule" if allume else "ampoule_eteinte"
	(_ampoule.get_child(0) as TextureRect).texture = Ui.image_de(nom)


## Leur litière, d'un seul geste, d'où que l'on soit ; là-bas, la pelle, et le chemin du retour.
func _montre_le_coin() -> void:
	if ui.salon.promenade:
		return
	var foyer := ui.partie.foyer
	var la: bool = foyer.ici().genre == Foyer.LITIERE
	var n := Litiere.combien(foyer)
	var dit := "%s %d" % [la, n]
	if dit == _coin_dit:
		return
	_coin_dit = dit
	var k := _coin.modulate.a if _coin else 1.0
	if _coin:
		_coin.queue_free()
	_coin = Control.new()
	_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin.size = size
	_coin.modulate.a = k
	_coin.visible = k > 0.02
	add_child(_coin)
	move_child(_coin, 0)
	var y := size.y - 200.0
	var m: Maisonnee = ui.salon.maison
	if la:
		var salon := m.va_dans.bind(foyer.rang("salon"), true)
		_icone("maisonnette", "salon", y, salon, _coin).bruit = "ouvre"
		var t := _icone("pelle", "nettoyer", y, m.litiere.nettoie, _coin)
		t.position.x = 200.0
		_compte(t, n)
	else:
		var t := _icone("litiere", "litière", y, m.litiere.y_va, _coin)
		t.bruit = "ouvre"
		_compte(t, n if n >= Litiere.SALE else 0)


## Un petit rond rouge : tant de mottes à ramasser.
func _compte(t: Touche, n: int) -> void:
	if n <= 0:
		return
	var r := Rect2(118, 40, 52, 52)
	Ui.plaque(t, r, Ui.boite(Color("e2573c"), 26, Color.WHITE, 5))
	Ui.texte(t, str(n), r, 34, Color.WHITE, Ui.ROND)


## La boîte de l'objet sorti : la toucher le range.
func montre_objet(nom: String) -> void:
	if nom == _nom:
		return
	_nom = nom
	if _objet:
		_objet.queue_free()
		_objet = null
	if nom != "":
		_objet = _icone("ranger_" + nom, "ranger", 386.0, ui.salon.range_objet)
		_objet.bruit = "retour"
		_objet.scale = Vector2.ONE * 0.4
		var t := _objet.create_tween()
		t.tween_property(_objet, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)


## Il vient de tomber : on peut le revoir au ralenti.
func montre_revoir(oui: bool) -> void:
	if oui == (_revoir != null) or _avec == null:
		return
	if not oui:
		_revoir.queue_free()
		_revoir = null
		return
	_revoir = Ui.touche(_avec, "", Rect2(size.x - 196, 382, 196, 176), ui.salon.betises.rejoue)
	Ui.image(_revoir, "revoir", Rect2(26, 0, 146, 146))
	Ui.etiquette(_revoir, "revoir", Rect2(26, 138, 146, 40), HORIZONTAL_ALIGNMENT_CENTER)
	_revoir.pivot_offset = Vector2(98, 80)
	_revoir.scale = Vector2.ONE * 0.4
	var t := _revoir.create_tween()
	t.tween_property(_revoir, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)


## Le ralenti : deux bandes sombres, comme au cinéma, et le film qui avance. On touche pour finir.
func au_ralenti(oui: bool) -> void:
	_avec.visible = not oui
	if _film:
		_film.queue_free()
		_film = null
	if not oui:
		return
	ui.efface_bulle()
	_film = Control.new()
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.size = size
	add_child(_film)
	var noir := Ui.boite(Color(0.06, 0.05, 0.08, 0.86))
	noir.set_corner_radius_all(0)
	const BANDE := 118.0
	Ui.plaque(_film, Rect2(0, 0, size.x, BANDE), noir)
	Ui.plaque(_film, Rect2(0, size.y - BANDE, size.x, BANDE), noir)
	Ui.texte(_film, "Au ralenti", Rect2(0, 0, size.x, BANDE), 46, Color("ffe9b8"), Ui.ROND)
	var fond := Rect2(120, size.y - BANDE * 0.5 - 6, size.x - 240, 12)
	Ui.plaque(_film, fond, Ui.boite(Color(1, 1, 1, 0.22), 6))
	_bobine = Ui.plaque(_film, Rect2(fond.position, Vector2(12, 12)), Ui.boite(Color("ffd874"), 6))


func avance_du_film(k: float) -> void:
	if _film:
		_bobine.size.x = maxf((size.x - 240.0) * k, 12.0)


## Clic ! Tout devient blanc un instant.
func eclair() -> void:
	var b := ColorRect.new()
	b.color = Color(1, 1, 1, 0.92)
	b.size = size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(b)
	var t := b.create_tween()
	t.tween_property(b, "color:a", 0.0, 0.38).set_ease(Tween.EASE_OUT)
	t.tween_callback(b.queue_free)


## On va le prendre : l'anneau se remplit autour du doigt (k de 0 à 1) ; p dans la pièce.
func montre_prise(k: float, p: Vector2) -> void:
	if k == _prise and (k == 0.0 or p == _ou):
		return
	_prise = k
	_ou = p
	queue_redraw()


func _draw() -> void:
	if _prise <= 0.0 or _prise >= 1.0:
		return
	var vu := smoothstep(0.0, 0.25, _prise)
	draw_arc(_ou, 118.0, 0.0, TAU, 72, Color(1, 1, 1, 0.40 * vu), 13.0, true)
	var fin := -PI * 0.5 + TAU * _prise
	draw_arc(_ou, 118.0, -PI * 0.5, fin, 72, Color(1.0, 0.85, 0.45, vu), 13.0, true)


## La main (ou la brosse) sous le doigt ; p dans la pièce.
func montre_main(nom: String, p: Vector2) -> void:
	_main.visible = nom != ""
	if nom == "":
		return
	if nom != _main_nom:
		_main_nom = nom
		_main.texture = Ui.image_de(nom)
	_main.position = p - Vector2(75, 95)
