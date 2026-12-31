class_name Feuille
extends Control
## La lettre déchirée, par-dessus tout le reste : les bouts qu'on a, à leur place. Au dernier, ils
## se rapprochent, et on peut enfin la lire. On touche pour la refermer.

const LARGE := 900.0
const ECRITURE := "res://polices/Caveat-SemiBold.woff"
const ENCRE := Color("35437c")
const PAPIER := Color("fdf6e6")
## Les déchirures, sur une feuille de côté 1 : d'un bord à l'autre, et ce qui les relie.
const TRAVERS := [Vector2(0.0, 0.43), Vector2(0.46, 0.38), Vector2(0.72, 0.45), Vector2(1.0, 0.40)]
const HAUT := 0.47  ## où la déchirure du haut coupe le bord
const BAS := [0.36, 0.67]
const ECARTS := [
	Vector2(-26, -20), Vector2(24, -24), Vector2(-30, 22), Vector2(2, 30), Vector2(30, 18)
]
## Le ruban adhésif qui la tient, une fois recollée : où (sur 1), et de quel angle.
const RUBANS := [[0.47, 0.16, 0.12], [0.045, 0.43, 1.45], [0.955, 0.405, 1.70], [0.42, 0.78, -0.10]]
const TOURS := [-0.030, 0.024, 0.026, -0.018, -0.034]

var _ui: Interface
var _suite: Callable
var _bouts: Array[Control] = []
var _fibres: Array[Line2D] = []
var _rubans: Array[Polygon2D] = []
var _haute := 0.0
var _k := 0.0  ## 0 : cachée ; 1 : là
var _colle := 0.0  ## 1 : les bouts se touchent
var _entiere := false
var _nouveau := -1
var _age := 0.0
var _part := false
var _fond: ColorRect
var _table: Control
var _dit: Label


## la : les bouts qu'on a (de 0 à 4) ; nouveau : celui qu'on vient de trouver, ou -1.
func _init(ui: Interface, mots: String, la: Array, nouveau: int, suite: Callable) -> void:
	_ui = ui
	_suite = suite
	_nouveau = nouveau
	_entiere = la.size() >= TOURS.size()
	_colle = 1.0 if _entiere and nouveau < 0 else 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = ui.get_viewport().get_visible_rect().size
	ui.fete = true
	_fond = ColorRect.new()
	_fond.color = Color(0.09, 0.07, 0.10, 0.72)
	_fond.size = size
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fond)
	_table = Control.new()
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_table)
	var image := _ecrit(mots)
	_table.position = Vector2(size.x * 0.5, size.y * 0.5 - 40.0)
	var formes := decoupe(Vector2(LARGE, _haute))
	for i in formes.size():
		_bouts.append(_bout(formes[i], image if i in la else null))
	if nouveau >= 0:
		_table.move_child(_bouts[nouveau], -1)
	if _entiere:
		_colle_les_rubans()
	_dit = Ui.texte(self, "", Rect2(0, 0, size.x, 90), 50, Color.WHITE)
	_dit.position.y = minf(_table.position.y + _haute * 0.5 + 60.0, size.y - 150.0)
	_dit.text = (
		("Touche pour la refermer." if _entiere else "%d morceaux sur 5" % la.size())
		. replace("1 morceaux", "1 morceau")
	)


func _ready() -> void:
	Bruits.joue("deplie")
	_bouge()


## La lettre entière, écrite à la main dans une image à part ; l'écriture se serre s'il le faut.
func _ecrit(mots: String) -> Texture2D:
	var place := size.y - 560.0
	var l := Label.new()
	l.add_theme_font_override("font", load(ECRITURE))
	l.add_theme_color_override("font_color", ENCRE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = mots
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", -4)
	var cote := 74
	while true:
		l.add_theme_font_size_override("font_size", cote)
		l.size = Vector2(LARGE - 150.0, 10.0)
		_haute = Ui.hauteur_de(l) + 170.0
		if _haute <= place or cote <= 34:
			break
		cote -= 2
	_haute = clampf(_haute, 760.0, maxf(place, 760.0))
	l.position = Vector2(80, 80)
	l.size = Vector2(LARGE - 150.0, _haute - 160.0)
	var v := SubViewport.new()
	v.size = Vector2i(int(LARGE), int(_haute))
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var f := ColorRect.new()
	f.color = PAPIER
	f.size = Vector2(LARGE, _haute)
	v.add_child(f)
	for k in 3:  # les plis de quand elle était dans l'enveloppe
		var pli := ColorRect.new()
		pli.color = Color(0.55, 0.42, 0.25, [0.10, 0.05, 0.0][k])
		pli.size = Vector2(LARGE, [3.0, 16.0, 0.0][k])
		pli.position.y = _haute * 0.62
		v.add_child(pli)
	v.add_child(l)
	add_child(v)
	return v.get_texture()


## Les cinq bouts d'une feuille de cette taille, bord à bord : les mêmes déchirures des deux côtés.
static func decoupe(t: Vector2) -> Array[PackedVector2Array]:
	var r := RandomNumberGenerator.new()
	r.seed = 1402
	var a := _dechire(r, TRAVERS[0] * t, TRAVERS[1] * t)
	var b := _dechire(r, TRAVERS[1] * t, TRAVERS[2] * t)
	var c := _dechire(r, TRAVERS[2] * t, TRAVERS[3] * t)
	var h := _dechire(r, Vector2(HAUT * t.x, 0), TRAVERS[1] * t)
	var g := _dechire(r, TRAVERS[1] * t, Vector2(BAS[0] * t.x, t.y))
	var d := _dechire(r, TRAVERS[2] * t, Vector2(BAS[1] * t.x, t.y))
	var l: Array[PackedVector2Array] = [
		_suite_de([PackedVector2Array([Vector2.ZERO]), h, _envers(a)]),
		_suite_de([h, b, c, PackedVector2Array([Vector2(t.x, 0)])]),
		_suite_de([a, g, PackedVector2Array([Vector2(0, t.y)])]),
		_suite_de([b, d, _envers(g)]),
		_suite_de([c, PackedVector2Array([t]), _envers(d)]),
	]
	return l


static func _dechire(r: RandomNumberGenerator, de: Vector2, a: Vector2) -> PackedVector2Array:
	var n := int(de.distance_to(a) / 17.0)
	var cote := (a - de).normalized().orthogonal()
	var p := PackedVector2Array()
	var long := r.randf_range(0.0, TAU)
	for i in n + 1:
		var u := i / float(n)
		var tient := minf(u, 1.0 - u) * 8.0
		var e := sin(u * 7.0 + long) * 11.0 + r.randf_range(-6.0, 6.0)
		p.append(de.lerp(a, u) + cote * e * minf(tient, 1.0))
	return p


static func _envers(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.reverse()
	return q


static func _suite_de(l: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q: PackedVector2Array in l:
		for v in q:
			if p.is_empty() or p[-1].distance_to(v) > 0.5:
				p.append(v)
	if p[-1].distance_to(p[0]) < 0.5:
		p.remove_at(p.size() - 1)
	return p


## Un bout : son ombre, le papier écrit, et la fibre blanche de la déchirure. Sans image, seulement
## la place vide.
func _bout(forme: PackedVector2Array, image: Texture2D) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table.add_child(c)
	var au := PackedVector2Array()
	for p in forme:
		au.append(p - Vector2(LARGE, _haute) * 0.5)
	if image == null:
		var vide := Line2D.new()
		vide.points = au
		vide.closed = true
		vide.width = 3.0
		vide.default_color = Color(1, 1, 1, 0.16)
		c.add_child(vide)
		return c
	for k in 3:
		var o := Polygon2D.new()
		o.polygon = au
		o.color = Color(0.05, 0.03, 0.06, 0.13)
		o.position = Vector2(2, 4) * (k + 1.0)
		c.add_child(o)
	var q := Polygon2D.new()
	q.polygon = au
	q.uv = forme
	q.texture = image
	c.add_child(q)
	var fibre := Line2D.new()
	fibre.points = au
	fibre.closed = true
	fibre.width = 5.0
	fibre.default_color = Color(1, 1, 1, 0.85)
	fibre.antialiased = true
	c.add_child(fibre)
	_fibres.append(fibre)
	return c


func _colle_les_rubans() -> void:
	for l: Array in RUBANS:
		var r := Polygon2D.new()
		var p := PackedVector2Array()
		for x: float in [-1.0, 1.0]:
			for k in 7:  # le bout est coupé en dents de scie
				var y := (k / 6.0 * 2.0 - 1.0) * x
				p.append(Vector2(x * (70.0 + (5.0 if k % 2 else 0.0)), y * 21.0))
		r.polygon = p
		r.color = Color(0.93, 0.80, 0.55, 0.42)
		r.position = (Vector2(l[0], l[1]) - Vector2(0.5, 0.5)) * Vector2(LARGE, _haute)
		r.rotation = l[2]
		_table.add_child(r)
		_rubans.append(r)


func _process(delta: float) -> void:
	_age += delta
	_k = move_toward(_k, 0.0 if _part else 1.0, delta * (4.0 if _part else 2.6))
	if _entiere and _age > 1.5:
		if _colle == 0.0:
			Bruits.joue("papier")
		var avant := _colle
		_colle = move_toward(_colle, 1.0, delta * 0.8)
		if avant < 1.0 and _colle >= 1.0:
			Bruits.joue("gagne")
	_bouge()
	if _part and _k <= 0.0:
		_ui.fete = false
		queue_free()
		if _suite.is_valid():
			_suite.call()


func _bouge() -> void:
	var k := smoothstep(0.0, 1.0, _k)
	modulate.a = k
	_table.scale = Vector2.ONE * lerpf(0.90, 1.0, k)
	var ecart := 1.0 - smoothstep(0.0, 1.0, _colle)
	for i in _bouts.size():
		var vient := 1.0
		if i == _nouveau:
			vient = 1.0 - pow(1.0 - clampf((_age - 0.35) / 0.8, 0.0, 1.0), 3.0)
		var c := _bouts[i]
		c.position = ECARTS[i] * ecart + Vector2(60, 900) * (1.0 - vient)
		c.rotation = TOURS[i] * ecart + 0.7 * (1.0 - vient)
	for f in _fibres:
		f.modulate.a = lerpf(0.32, 1.0, ecart)
	for i in _rubans.size():
		var la := clampf((_age - 2.7 - i * 0.16) * 6.0, 0.0, 1.0) if _nouveau >= 0 else 1.0
		_rubans[i].modulate.a = la
		_rubans[i].scale = Vector2.ONE * lerpf(1.25, 1.0, la)
	_dit.modulate.a = clampf((_age - (2.6 if _entiere and _nouveau >= 0 else 1.0)) * 2.0, 0.0, 1.0)


func _gui_input(e: InputEvent) -> void:
	if e is not InputEventMouseButton or e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if _age < (3.0 if _entiere and _nouveau >= 0 else 0.9):
		return
	if not _part:
		Bruits.joue("papier")
	_part = true
