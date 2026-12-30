class_name Ui
## Les briques de l'interface. Un écran fait 1080 x 810 : 256 x 192 points d'époque.

const LARGE := 1080.0
const HAUT := 810.0
const P := LARGE / 256.0  ## un point d'époque
const FOND := Color("f7f6f2")
const NUIT := Color("16141a")
const BRUN := Color("5b4326")
const GRIS := Color("5d5a55")
const OR := Color("9c7429")

const GRAS := "res://polices/Cabin-Bold.woff"
const ROND := "res://polices/MPlusRond-ExtraBold.woff"
const FIN := "res://polices/MPlusRond-Medium.woff"


static func image_de(nom: String) -> Texture2D:
	if nom.begins_with("portrait"):  # leurs vraies têtes : hors du dépôt
		var vrai := "res://prive/%s.png" % nom
		return load(vrai if ResourceLoader.exists(vrai) else "res://textures/ui/portrait.png")
	return load("res://textures/ui/%s.png" % nom)


## Rectangle en points d'époque.
static func r(x: float, y: float, l: float, h: float) -> Rect2:
	return Rect2(x * P, y * P, l * P, h * P)


static func image(ou: Control, nom: String, place: Rect2, etire := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = image_de(nom)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = (
		TextureRect.STRETCH_SCALE if etire else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ou.add_child(t)
	t.position = place.position
	t.size = place.size
	return t


static func texte(
	ou: Control,
	mots: String,
	place: Rect2,
	taille: int,
	couleur := BRUN,
	police := GRAS,
	cote := HORIZONTAL_ALIGNMENT_CENTER,
	plie := false
) -> Label:
	var l := Label.new()
	if plie:  # avant d'écrire, sinon la boîte prend la largeur du texte entier
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
	l.text = mots
	l.add_theme_font_override("font", load(police))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.horizontal_alignment = cote
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ou.add_child(l)
	l.position = place.position
	l.size = place.size
	return l


## Un texte de plusieurs lignes.
static func recit(ou: Control, mots: String, place: Rect2, taille := 40, couleur := BRUN) -> Label:
	var l := texte(ou, mots, place, taille, couleur, FIN, HORIZONTAL_ALIGNMENT_LEFT, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	while taille > 26 and hauteur_de(l) > place.size.y:  # trop long pour sa place : un peu plus petit
		taille -= 1
		l.add_theme_font_size_override("font_size", taille)
	return l


## La hauteur qu'il faut pour lire tout ce texte. On demande à la police : une étiquette qui
## n'est pas encore à l'écran ne sait pas compter ses lignes.
static func hauteur_de(l: Label) -> float:
	var police := l.get_theme_font("font")
	var gros := l.get_theme_font_size("font_size")
	var haut := police.get_multiline_string_size(l.text, 0, l.size.x, gros).y
	return haut * (1.0 + 3.0 / police.get_height(gros)) + 6.0


## Blanc, avec son ombre : les titres des bandeaux.
static func titre(ou: Control, mots: String, place: Rect2, cote: int, ombre: Color) -> Label:
	var l := texte(ou, mots, place, 74, Color.WHITE, GRAS, cote)
	l.add_theme_color_override("font_shadow_color", ombre)
	l.add_theme_constant_override("shadow_offset_x", 4)
	l.add_theme_constant_override("shadow_offset_y", 5)
	l.add_theme_constant_override("shadow_outline_size", 3)
	return l


## Les petits mots posés sur la pièce : gris, cernés de blanc.
static func etiquette(ou: Control, mots: String, place: Rect2, cote: int) -> Label:
	var l := texte(ou, mots, place, 38, Color("4f5b64"), GRAS, cote)
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 14)
	return l


## Un disque blanc, ou un anneau, tout prêt : le redessiner à chaque image ne coûte rien.
static func rond(rayon: float, large := 0.0) -> GradientTexture2D:
	var bout := rayon + 2.0
	var vide := Color(1, 1, 1, 0)
	var g := Gradient.new()
	if large > 0.0:
		var m := large * 0.5
		var l := [rayon - m - 0.6, rayon - m + 0.6, rayon + m - 0.6, rayon + m + 0.6]
		bout += m
		g.offsets = PackedFloat32Array(l.map(func(d: float) -> float: return d / bout))
		g.colors = PackedColorArray([vide, Color.WHITE, Color.WHITE, vide])
	else:
		g.offsets = PackedFloat32Array([(rayon - 0.6) / bout, (rayon + 0.6) / bout])
		g.colors = PackedColorArray([Color.WHITE, vide])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = int(bout * 2.5)
	t.height = t.width
	return t


static func boite(fond: Color, rayon := 24, bord := Color.TRANSPARENT, large := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.set_corner_radius_all(rayon)
	s.corner_detail = clampi(rayon / 5, 6, 40)
	s.border_color = bord
	s.set_border_width_all(large)
	s.anti_aliasing_size = 1.2
	return s


static func plaque(ou: Control, place: Rect2, s: StyleBox) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ou.add_child(p)
	p.position = place.position
	p.size = place.size
	return p


static func touche(ou: Control, nom: String, place: Rect2, action: Callable) -> Touche:
	var t := Touche.new(place, action)
	ou.add_child(t)
	if nom != "":
		image(t, nom, Rect2(Vector2.ZERO, place.size))
	return t


## Un bouton de papier avec son texte.
static func bouton(
	ou: Control, mots: String, place: Rect2, couleur: Color, action: Callable, taille := 46
) -> Touche:
	var t := Touche.new(place, action)
	ou.add_child(t)
	var tout := Rect2(Vector2.ZERO, place.size)
	var s := boite(couleur, 30, Color.WHITE, 6)
	s.shadow_color = Color(0.2, 0.15, 0.1, 0.28)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 5)
	plaque(t, tout, s)
	texte(t, mots, tout, taille, Color.WHITE)
	return t


## La bourse, en bas à gauche : la pièce, trois points, et ce qu'il y a dedans.
static func bourse(ou: Control, combien: int) -> Label:
	image(ou, "piece", r(5, 175.5, 16, 16))
	texte(ou, "· · ·", r(21, 175.5, 18, 16), 40, GRIS, ROND)
	return texte(ou, str(combien), r(40, 175.5, 60, 16), 46, GRIS, ROND, HORIZONTAL_ALIGNMENT_LEFT)
