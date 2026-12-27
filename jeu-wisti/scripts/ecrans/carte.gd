class_name Carte
extends Control
## La carte du quartier (atelier/quartier/carte.py), avec ce qu'on dessine dessus : le trait du
## doigt, les « ? », les empreintes de Wisti, et sa petite tête.

const CORAIL := Color("ef6a4c")

var trait_fait := PackedVector2Array():  ## ce que tu as tracé
	set(v):
		trait_fait = v
		_dessous.queue_redraw()
var trait_fin := PackedVector2Array():  ## de là, le retour à la maison
	set(v):
		trait_fin = v
		_dessous.queue_redraw()
var empreintes := PackedVector2Array():  ## par où il est passé
	set(v):
		if v.size() != _pas_faits:
			_pas_faits = v.size()
			empreintes = v
			_dessous.queue_redraw()
var marques: Array[Dictionary] = []
var tete := Vector2.INF
var bout := false  ## un rond bat au bout du trait

var _dessous := Control.new()  ## ce qui change rarement : la carte, le trait, les empreintes
var _pas_faits := 0
var _fond := Ui.image_de("carte_quartier")
var _patte := Ui.image_de("empreinte")
var _question := Ui.image_de("question")
var _tete := Ui.image_de("humeur_%sdehors" % ("bibou_" if Duo.nom == "Bibou" else ""))
var _point := _fait_point()
var _images := {}
var _t := 0.0


func _init(place: Rect2) -> void:
	position = place.position
	size = place.size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessous.size = size
	_dessous.show_behind_parent = true
	_dessous.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessous.draw.connect(_dessine_dessous)
	add_child(_dessous)


## Un petit rond corail cerné de blanc.
static func _fait_point() -> ImageTexture:
	var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length()
			var c := CORAIL.lerp(Color.WHITE, clampf(d - 19.5, 0.0, 1.0))
			c.a = clampf(31.0 - d, 0.0, 1.0)
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## Des mètres du quartier aux points de la carte, et l'inverse.
func sur_carte(p: Vector2) -> Vector2:
	return (p - PlanQuartier.COIN) / PlanQuartier.TAILLE * size


func en_metres(p: Vector2) -> Vector2:
	return p / size * PlanQuartier.TAILLE + PlanQuartier.COIN


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _ligne(p: PackedVector2Array) -> PackedVector2Array:
	var l := PackedVector2Array()
	for q in p:
		l.append(sur_carte(q))
	return l


func _dessine_dessous() -> void:
	_dessous.draw_texture_rect(_fond, Rect2(Vector2.ZERO, size), false)
	var k := size.x / 829.0
	if trait_fin.size() > 1:
		_pointille(_ligne(trait_fin), 15.0 * k)
	if trait_fait.size() > 1:
		var l := _ligne(trait_fait)
		_ruban(l, 21.0 * k, Color.WHITE)
		_ruban(l, 12.0 * k, CORAIL)
	_pas(_ligne(empreintes), 25.0 * k)


func _draw() -> void:
	var k := size.x / 829.0
	for m in marques:
		_marque(m, k)
	if bout and trait_fait.size() > 1:
		_dessin(_point, sur_carte(trait_fait[-1]), (42.0 + 6.0 * sin(_t * 5.0)) * k)
	if tete != Vector2.INF:
		_dessin(_tete, sur_carte(tete) + Vector2(0, -absf(sin(_t * 5.0)) * 3.0 * k), 86.0 * k)


func _marque(m: Dictionary, k: float) -> void:
	var ici := sur_carte(m.ou)
	if m.fait and m.quoi != "tresor":
		var nom: String = Rencontres.SORTES[m.quoi].image
		if not _images.has(nom):
			_images[nom] = Ui.image_de(nom)
		_dessin(_images[nom], ici, 62.0 * k)
	elif m.vu:
		_dessin(_question, ici, (52.0 + 4.0 * sin(_t * 3.0 + ici.x)) * k)


func _dessin(image: Texture2D, ou: Vector2, cote: float) -> void:
	draw_texture_rect(image, Rect2(ou - Vector2.ONE * cote * 0.5, Vector2.ONE * cote), false)


func _ruban(l: PackedVector2Array, large: float, c: Color) -> void:
	_dessous.draw_polyline(l, c, large, true)
	for i in l.size():  # des bouts et des coudes bien ronds
		var bord := i == 0 or i == l.size() - 1
		if bord or absf((l[i] - l[i - 1]).angle_to(l[i + 1] - l[i])) > 0.16:
			_dessous.draw_circle(l[i], large * 0.5, c, true, -1.0, true)


func _pointille(l: PackedVector2Array, cote: float) -> void:
	var reste := 0.0
	var place := Rect2(Vector2.ZERO, Vector2.ONE * cote)
	for i in l.size() - 1:
		var d := l[i].distance_to(l[i + 1])
		var ici := reste
		while ici < d:
			place.position = l[i].lerp(l[i + 1], ici / d) - place.size * 0.5
			_dessous.draw_texture_rect(_point, place, false)
			ici += cote * 1.5
		reste = ici - d


## Une patte à gauche, une patte à droite.
func _pas(l: PackedVector2Array, cote: float) -> void:
	var reste := 0.0
	var gauche := 1.0
	var place := Rect2(-Vector2.ONE * cote * 0.5, Vector2.ONE * cote)
	for i in l.size() - 1:
		var d := l[i].distance_to(l[i + 1])
		if d < 0.01:
			continue
		var sens := (l[i + 1] - l[i]) / d
		var ici := reste
		while ici < d:
			var p := l[i] + sens * ici + sens.orthogonal() * cote * 0.24 * gauche
			_dessous.draw_set_transform(p, sens.angle() + PI * 0.5)
			_dessous.draw_texture_rect(_patte, place, false)
			gauche = -gauche
			ici += cote * 0.86
		reste = ici - d
	_dessous.draw_set_transform(Vector2.ZERO)
