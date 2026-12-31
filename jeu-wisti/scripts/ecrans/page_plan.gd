class_name PagePlan
extends Page
## Le plan de la maison, vu du dessus : chaque pièce avec ses vrais meubles. On en touche une pour
## y aller, l'agrandir, ou la construire.

## Où elles sont sur le plan, en points d'époque.
const OU := {
	chambre = Rect2(6, 34, 44, 52),
	salon = Rect2(52, 34, 62, 52),
	litiere = Rect2(116, 34, 30, 52),
	veranda = Rect2(148, 34, 34, 52),
	bain = Rect2(6, 88, 44, 50),
	cuisine = Rect2(52, 88, 46, 50),
	bureau = Rect2(100, 88, 38, 50),
	jeux = Rect2(140, 88, 42, 50),
	jardin = Rect2(186, 34, 66, 104),
}

var m: Maisonnee
var _genre: String
var _contenu: Control


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	m = ui.salon.maison
	_genre = m.foyer.ici().genre
	bandeau("bleu", "La maison", Color("2b7296"))
	var t := Touche.new(Rect2(Vector2.ZERO, corps.size), Callable())
	t.bruit = ""
	corps.add_child(t)
	t.button_down.disconnect(t._va)
	t.button_up.disconnect(t._va)
	t.gui_input.connect(_touche)
	corps.move_child(t, 0)
	_remplit()


func _touche(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		for g: String in OU:
			if Ui.r(OU[g].position.x, OU[g].position.y, OU[g].size.x, OU[g].size.y).has_point(
				e.position
			):
				if g != _genre:
					Bruits.joue("clic")
				_genre = g
				_remplit()


func _la() -> int:
	for i in m.foyer.pieces.size():
		if m.foyer.pieces[i].genre == _genre:
			return i
	return -1


func _remplit() -> void:
	if _contenu:
		_contenu.queue_free()
	_contenu = Control.new()
	_contenu.size = corps.size
	_contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_contenu)
	for g: String in OU:
		_dessine(g)
	var i := _la()
	var ce: Dictionary = Foyer.PIECES[_genre]
	Ui.texte(_contenu, ce.nom, Ui.r(8, 141, 96, 17), 52, Ui.BRUN, Ui.GRAS, 0)
	if i < 0:
		_a_construire(ce)
	else:
		_chez_nous(m.foyer.pieces[i], i)
	Ui.bourse(_contenu, partie.pieces)
	Ui.image(_contenu, "coeur", Ui.r(170, 176.5, 14, 14))
	var mots := "Confort %d" % m.foyer.confort_total()
	Ui.texte(_contenu, mots, Ui.r(186, 175.5, 68, 16), 42, Ui.GRIS, Ui.ROND, 0)


func _a_construire(ce: Dictionary) -> void:
	var manque := m.manque(_genre)
	var mots := manque if manque != "" else "Une nouvelle pièce, toute vide."
	Ui.texte(_contenu, mots, Ui.r(8, 157, 130, 14), 36, Ui.OR, Ui.ROND, 0)
	var c := Color("6cb33f") if manque == "" else Color("c9bfae")
	var action := m.construit.bind(_genre) if manque == "" else Callable()
	var t := Ui.bouton(_contenu, "Construire  %d" % ce.prix, Ui.r(142, 144, 108, 27), c, action)
	t.bruit = "" if manque == "" else "refuse"


func _chez_nous(p: Dictionary, i: int) -> void:
	Ui.texte(_contenu, "Confort %d" % Foyer.confort(p), Ui.r(8, 157, 80, 14), 36, Ui.OR, Ui.ROND, 0)
	if i != m.foyer.ou:
		var va := m.va_dans.bind(i)
		Ui.bouton(_contenu, "Y aller", Ui.r(166, 144, 84, 27), Color("4d9fc4"), va).bruit = "ouvre"
		return
	var cout := Maisonnee.prix_du_mur(p)
	var x := 92.0
	for large: bool in [true, false]:
		var va := Maisonnee.peut_grandir(p, large) and partie.pieces >= cout
		var c := Color("f0952c") if va else Color("c9bfae")
		var mots := "Plus large" if large else "Plus profonde"
		if _genre == "jardin" and not large:
			mots = "Plus long"
		var t := Ui.bouton(_contenu, mots, Ui.r(x, 141, 78, 19), c, _agrandit.bind(large))
		(t.get_child(1) as Label).add_theme_font_size_override("font_size", 38)
		t.bruit = ""
		x += 81.0
	var grand := Maisonnee.peut_grandir(p, true) or Maisonnee.peut_grandir(p, false)
	if grand:
		Ui.image(_contenu, "piece", Ui.r(146, 161.5, 12, 12))
		Ui.texte(_contenu, str(cout), Ui.r(160, 160.5, 40, 14), 38, Ui.GRIS, Ui.ROND, 0)
	else:
		Ui.texte(
			_contenu, "On ne peut pas plus grand", Ui.r(92, 160.5, 160, 14), 36, Ui.GRIS, Ui.ROND
		)


func _agrandit(large: bool) -> void:
	m.agrandit(large)
	_remplit()


## Une pièce : son sol, ses tapis, ses meubles, à l'échelle. Pas encore construite : un pointillé.
func _dessine(g: String) -> void:
	var q: Rect2 = OU[g]
	var r := Ui.r(q.position.x, q.position.y, q.size.x, q.size.y)
	var la := {}
	for p in m.foyer.pieces:
		if p.genre == g:
			la = p
	var bord := Color("f0a52c") if g == _genre else Color("8b7b6b")
	var fond := Color("e9e1d0") if la.is_empty() else _teinte("sols", la.sol)
	if la.is_empty():
		bord = Color("f0a52c") if g == _genre else Color("cfc3ad")
	var v := Ui.plaque(_contenu, r, Ui.boite(fond, 10, bord, 9 if g == _genre else 6))
	if la.is_empty():
		Ui.image(v, "cadenas", Rect2(r.size.x * 0.5 - 38, r.size.y * 0.5 - 62, 76, 76))
		var nom: String = Foyer.PIECES[g].nom
		Ui.texte(v, nom, Rect2(0, r.size.y * 0.5 + 14, r.size.x, 40), 32, Color("8b7b6b"))
		return
	var d := Dessin.new()
	d.p = la
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = Vector2(10, 10)
	d.size = r.size - Vector2(20, 20)
	v.add_child(d)
	if m.foyer.ici() == la:
		Ui.image(v, "maisonnette", Rect2(r.size.x - 66, 6, 60, 60))


static func _teinte(genre: String, x: Dictionary) -> Color:
	var c := Meubles.moyenne(genre, x.i, x.c)
	return Color(c.x, c.y, c.z).linear_to_srgb()


class Dessin:
	extends Control
	## Les meubles vus du dessus, chacun de sa couleur.
	var p: Dictionary

	func _draw() -> void:
		var large: float = p.bornes[2] - p.bornes[0]
		var long: float = p.bornes[3] - p.bornes[1]
		var k := minf(size.x / large, size.y / long)
		var o := (size - Vector2(large, long) * k) * 0.5 - Vector2(p.bornes[0], p.bornes[1]) * k
		draw_rect(
			Rect2(o + Vector2(p.bornes[0], p.bornes[1]) * k, Vector2(large, long) * k),
			Color(1, 1, 1, 0.12)
		)
		var l: Array = p.objets.duplicate()
		l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _haut(x) < _haut(y))
		for q: Dictionary in l:
			if not q.has("t") and Meubles.fiche(q.i).pose == "plafond":
				continue
			var c := _couleur(q)
			var bout := PackedVector2Array()
			for s in Poser.coins(q):
				bout.append(o + s * k)
			if q.has("t") and Meubles.revetement("tapis", q.t).get("rond", false):
				draw_circle(
					o + Vector2(q.x, q.z) * k, Poser.rect(q).size.x * 0.5 * k, c, true, -1.0, true
				)
				continue
			draw_colored_polygon(bout, c)
			bout.append(bout[0])
			draw_polyline(bout, c.darkened(0.35), 2.0, true)
		if p.has("clotures"):
			_autour(Rect2(o + Vector2(p.bornes[0], p.bornes[1]) * k, Vector2(large, long) * k))

	## Ses clôtures, chacune de sa couleur, et le mur de la maison.
	func _autour(r: Rect2) -> void:
		var b := r.position + Vector2(r.size.x, 0)
		var l := [[r.position, b], [r.position, r.position + Vector2(0, r.size.y)], [b, r.end]]
		for i in mini(l.size(), p.clotures.size()):
			var ce := Meubles.fiche("cloture_" + str(p.clotures[i].i))
			var c := Meubles.couleurs(ce, p.clotures[i].c)
			draw_line(l[i][0], l[i][1], c[0] if not c.is_empty() else Color.WHITE, 6.0, true)
		var mur := PagePlan._teinte("papiers", p.papiers[Jardin.FACADE])
		draw_line(r.end - Vector2(r.size.x, 0), r.end, mur, 10.0, true)

	func _haut(q: Dictionary) -> float:
		return -1.0 if q.has("t") else q.get("y", 0.0) + Meubles.fiche(q.i).taille[1]

	func _couleur(q: Dictionary) -> Color:
		if q.has("t"):
			return PagePlan._teinte("tapis", {i = q.t, c = q.c})
		var l := Meubles.couleurs(Meubles.fiche(q.i), q.c)
		return l[0] if not l.is_empty() else Color("b98a5a")
