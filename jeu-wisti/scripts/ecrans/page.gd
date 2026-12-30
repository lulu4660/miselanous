class_name Page
extends Control
## Un écran de l'interface : un fond, un bandeau, et un corps de 256 x 192 points d'époque.

## Où sont les quatre cartes autour du rond.
const COINS: Array[Vector2] = [Vector2(8, 40), Vector2(140, 40), Vector2(8, 120), Vector2(140, 120)]

var ui: Interface
var partie: Partie
var corps: Control


func _init(i: Interface, fond := "", en_haut := false) -> void:
	ui = i
	partie = i.partie
	size = i.taille_panneau()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var c := ColorRect.new()
	c.color = Ui.FOND
	c.size = size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	if fond != "":
		var f := Ui.image(self, fond, Rect2(Vector2.ZERO, size))
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	corps = Control.new()
	corps.size = Vector2(Ui.LARGE, Ui.HAUT)
	corps.position = Vector2((size.x - Ui.LARGE) * 0.5, i.marge if en_haut else 0.0)
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corps)


## Appelé deux fois par seconde.
func rafraichit() -> void:
	pass


## Le bandeau à l'aquarelle, son titre, et la flèche du retour.
func bandeau(nom: String, mots: String, ombre: Color, retour := true, au_centre := false) -> void:
	var y := corps.position.y
	var b := Ui.image(self, "bandeau_" + nom, Rect2(0, 0, size.x, y + 30.0 * Ui.P), true)
	move_child(b, corps.get_index())
	var cote := HORIZONTAL_ALIGNMENT_CENTER if au_centre else HORIZONTAL_ALIGNMENT_RIGHT
	if mots != "":
		Ui.titre(corps, mots, Ui.r(6, 0, 244, 29), cote, ombre)
	if retour:
		Ui.touche(corps, "retour", Ui.r(3, 1, 27, 27), ui.retour).bruit = "retour"


## Une des quatre cartes ; son nom est en haut pour celles du haut, en bas pour celles du bas.
func carte(coin: int, mots: String, date := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(c)
	c.position = COINS[coin] * Ui.P
	c.size = Vector2(108, 64) * Ui.P
	var nom := "carte_date" if date else ("carte_haut" if coin < 2 else "carte_bas")
	var i := Ui.image(c, nom, Rect2(Vector2.ZERO, c.size), true)
	i.flip_h = coin % 2 == 1
	var barre := Ui.r(4, 0.0 if coin < 2 else 48.6, 100, 15.4)
	var l := Ui.texte(c, mots, barre, 48, Color("2f7a95") if date else Ui.BRUN)
	l.name = "Nom"
	return c


## Un petit rond rouge sur un bouton : quelque chose t'attend dedans.
func pastille(t: Control, combien: int) -> void:
	if combien <= 0:
		return
	var r := Rect2(t.size.x - 34, -8, 48, 48)
	Ui.plaque(t, r, Ui.boite(Color("e2573c"), 24, Color.WHITE, 5))
	Ui.texte(t, str(combien), r, 32, Color.WHITE, Ui.ROND)


## Le disque clair qui mord sur les quatre cartes.
func disque(rayon: float) -> void:
	var cote := rayon * 2.0 * Ui.P
	var place := Rect2(Vector2(128, 112) * Ui.P - Vector2.ONE * cote * 0.5, Vector2.ONE * cote)
	Ui.plaque(corps, place, Ui.boite(Ui.FOND, int(cote * 0.5)))


## Son portrait dans une carte ; le toucher rapproche la vue, encore une fois l'éloigne.
func portrait(c: Control, coin: int) -> void:
	var place := Ui.r(44 if coin % 2 == 1 else 0, 15.4 if coin < 2 else 0.0, 64, 48.6)
	var t := Ui.touche(c, "", place, ui.gros_plan)
	var i := Ui.image(t, Duo.portrait(ui.salon.chat), Rect2(Vector2.ZERO, place.size))
	i.position.y = 5.0
	i.size.y = place.size.y - 5.0
	var p := Pointille.new()
	p.size = place.size
	t.add_child(p)
	ui.suit_la_vue(p)


## L'autre chat de la maison, dans un petit rond : on le touche, et on s'occupe de lui.
func voisin(place: Rect2) -> void:
	var l: Chat = ui.salon.maison.allees.l_autre()
	if l:
		corps.add_child(Voisin.new(l, place, ui.change_de_chat))


## Le petit rond « ? », au bout du nom.
func badge(c: Control, coin: int, action: Callable) -> void:
	var place := Ui.r(92 if coin % 2 == 1 else 1, 0.0 if coin < 2 else 48.6, 15, 15.4)
	Ui.touche(c, "question", place, action)


class Voisin:
	extends Touche
	var _chat: Chat
	var _veut := false
	var _tete: Texture2D
	var _fleches := Ui.image_de("echange")
	var _parti := false  ## de l'autre côté du mur
	var _la_bas: Texture2D

	func _init(c: Chat, ou: Rect2, action: Callable) -> void:
		super(ou, action)
		bruit = "ouvre"
		_chat = c
		_tete = Ui.image_de(Duo.portrait(c))

	func _process(_delta: float) -> void:
		var b: Dictionary = _chat.duo.salon.partie.besoins[_chat.qui]
		var veut := minf(minf(b.ventre, b.soif), b.jeu) < 0.30
		var parti := not _chat.visible
		if veut != _veut or parti != _parti:
			_veut = veut
			_parti = parti
			if parti:
				var dehors: bool = _chat.duo.salon.maison.allees.au_jardin()
				_la_bas = Ui.image_de("rond_rentrer" if dehors else "rond_jardin")
			queue_redraw()

	func _draw() -> void:
		var r := size.x * 0.5
		draw_circle(size * 0.5, r, Ui.OR, true, -1.0, true)
		draw_circle(size * 0.5, r - 5.0, Color("f7ead0"), true, -1.0, true)
		# sa tête dépasse un peu du rond, ses épaules non
		var h := size.y * 0.86
		var part := Vector2(_tete.get_size()) * Vector2(1.0, 0.78)
		draw_texture_rect_region(
			_tete, Rect2((size.x - h / 0.78) * 0.5, -2.0, h / 0.78, h), Rect2(Vector2.ZERO, part)
		)
		if _parti:  # sa tête s'efface un peu ; en bas, là où il est
			draw_circle(size * 0.5, r - 5.0, Color(Color("f7ead0"), 0.55), true, -1.0, true)
			draw_texture_rect(_la_bas, Rect2(size * 0.52, size * 0.54), false)
		else:
			draw_texture_rect(_fleches, Rect2(size * 0.60, size * 0.46), false)
		if _veut:  # il a faim, il a soif, ou il s'ennuie
			draw_circle(Vector2(size.x * 0.16, size.y * 0.16), 13.0, Color.WHITE)
			draw_circle(Vector2(size.x * 0.16, size.y * 0.16), 9.5, Color("e2573c"))


## Le cadre orange autour du portrait que la vue regarde de près.
class Pointille:
	extends Control
	var _camera := Ui.image_de("camera")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var o := Color("f0812e")
		var s := size - Vector2(4, 4)
		var a := Vector2(2, 2)
		for q: Array in [
			[a, a + Vector2(s.x, 0)],
			[a + Vector2(s.x, 0), a + s],
			[a + s, a + Vector2(0, s.y)],
			[a + Vector2(0, s.y), a]
		]:
			draw_dashed_line(q[0], q[1], o, 4.0, 11.0)
		draw_texture_rect(_camera, Rect2(size.x - 66.0, 2.0, 64, 64), false)
