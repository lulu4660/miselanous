class_name Meubles
extends RefCounted
## Le grand catalogue de la maison : meubles, lampes, plantes, fenêtres et portes
## (maison/meubles.json, fabriqué par atelier/maison/fait.py), papiers peints, sols et tapis
## (maison/revetements.json).

const MODELES := "res://maison/modeles/%s.glb"
const ZONES := 8
const BLANC := Color(1, 1, 1)
const SANS_ECORCE := ["Arche aux roses", "Treillis fleuri", "Grand palmier"]
const PEINTES := ["Piquets blancs", "Treillage fleuri"]

static var _tout := {}
static var _volumes := {}
static var _rev := {}
static var _mailles := {}  ## identifiant -> la maille, tant que quelqu'un s'en sert (WeakRef)


static func tout() -> Dictionary:
	if _tout.is_empty():
		_tout = _lit("res://maison/meubles.json")
		if not Toile.existe():  # sans son portrait, le cadre n'a rien à faire au catalogue
			for i: String in _tout.keys():
				if _tout[i].has("toile"):
					_tout.erase(i)
	return _tout


static func fiche(quoi: String) -> Dictionary:
	return tout().get(quoi, {})


## Ce que ses boîtes ne disent pas, à hauteur de chat : pieds, barreaux, traverses... [milieu,
## demi-tailles] (atelier/maison/volumes.py).
static func volumes(quoi: String) -> Array:
	if _volumes.is_empty():
		_volumes = _lit("res://maison/volumes.json")
	return _volumes.get(quoi, [])


## genre : « sols », « papiers » ou « tapis ».
static func revetements(genre: String) -> Dictionary:
	if _rev.is_empty():
		_rev = _lit("res://maison/revetements.json")
	return _rev[genre]


static func revetement(genre: String, quoi: String) -> Dictionary:
	return revetements(genre).get(quoi, {})


static func recette(genre: String, quoi: String) -> Texture2D:
	return load("res://maison/%s/%s.webp" % [genre, quoi])


static func _lit(chemin: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))


static func maille(quoi: String) -> Mesh:
	var garde: WeakRef = _mailles.get(quoi)
	if garde and garde.get_ref():
		return garde.get_ref()
	var scene: Node = (load(MODELES % quoi) as PackedScene).instantiate()
	var m: Mesh = (
		(scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	)
	scene.free()
	_mailles[quoi] = weakref(m)
	return m


## Les couleurs d'une chose : c est le numéro d'un de ses jeux de couleurs, ou la liste choisie à la
## main.
static func couleurs(ce: Dictionary, c: Variant) -> Array[Color]:
	var l: Array[Color] = []
	var jeux: Array = ce.get("couleurs", [])
	var choix: Array = []
	if c is Array:
		choix = c
	elif not jeux.is_empty():
		choix = jeux[clampi(int(c), 0, jeux.size() - 1)]
	for x: Variant in choix:
		l.append(Color.html(str(x)) if Color.html_is_valid(str(x)) else BLANC)
	# une couleur choisie à la main n'en dit pas toujours assez : le reste vient du modèle
	if c is Array and not jeux.is_empty():
		for i in range(l.size(), (jeux[0] as Array).size()):
			l.append(Color.html(jeux[0][i]))
	return l


## La peinture d'un meuble, prête à poser.
static func matiere(quoi: String, c: Variant) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	habille(m, quoi, c)
	return m


## À partir d'où une plante plie quand un chat la frôle (m) ; 0 si ce n'en est pas une.
static func souple(ce: Dictionary) -> float:
	var bas := INF
	for b: Dictionary in ce.get("boites", []):
		if b.get("feuille", false):
			bas = minf(bas, b.b[1] - b.b[4])
	return 0.0 if bas == INF else clampf(bas - 0.05, 0.03, 0.40)


static func habille(m: ShaderMaterial, quoi: String, c: Variant) -> void:
	var ce := fiche(quoi)
	var image: String = ce.get("image", "")
	var ombreur := "res://shaders/maison/meuble%s.gdshader" % ("" if image == "" else "_image")
	if m.shader == null or m.shader.resource_path != ombreur:
		m.shader = load(ombreur)
		m.set_shader_parameter("matieres", load("res://maison/reel/meubles.webp"))
		m.set_shader_parameter("souple", souple(ce))
	var l := couleurs(ce, c)
	if image != "":
		m.set_shader_parameter("image", load(image))
		var t := l[0].srgb_to_linear() if not l.is_empty() else BLANC
		m.set_shader_parameter("teinte", Vector4(t.r, t.g, t.b, 0.0 if l.is_empty() else l[0].a))
	var z := PackedVector4Array()
	var f := PackedVector4Array()
	z.resize(ZONES)
	f.resize(ZONES)
	var zones: Array = ce.get("zones", [])
	for i in ZONES:
		var k: Color = l[mini(i, l.size() - 1)].srgb_to_linear() if not l.is_empty() else BLANC
		var d: Array = zones[i] if i < zones.size() else [0, 0.0]
		z[i] = Vector4(k.r, k.g, k.b, _dehors(ce, i, d[0]))
		f[i] = Vector4(
			d[1],
			d[2] if d.size() > 2 else 0.0,
			d[3] if d.size() > 3 else 0.0,
			d[4] if d.size() > 4 else 0.0
		)
	m.set_shader_parameter("zones", z)
	m.set_shader_parameter("finis", f)


## La couleur moyenne d'un revêtement : ce que la lumière en renvoie.
## Dehors, un tronc a son écorce et une clôture peinte a vécu : les matières 10 et 11 de l'ombreur.
static func _dehors(ce: Dictionary, zone: int, matiere: int) -> int:
	if ce.get("rayon", "") == "arbres" and zone == 0 and matiere == 1:
		return 1 if ce.nom in SANS_ECORCE else 10
	return 11 if zone < 2 and ce.get("nom", "") in PEINTES else matiere


static func moyenne(genre: String, quoi: String, c: Variant) -> Vector3:
	var ce := revetement(genre, quoi)
	var l := couleurs(ce, c)
	var r := Vector3.ZERO
	for i in 4:
		var k := (l[i] if i < l.size() else l[0]).srgb_to_linear()
		r += Vector3(k.r, k.g, k.b) * (ce.poids[i] as float)
	return r


## Prépare un sol, un papier ou un tapis : son motif, ses quatre couleurs, sa taille.
static func revet(m: ShaderMaterial, genre: String, quoi: String, c: Variant) -> void:
	var ce := revetement(genre, quoi)
	var l := couleurs(ce, c)
	var q := PackedColorArray()
	for i in 4:
		q.append(l[i] if i < l.size() else l[0])
	m.set_shader_parameter("recette", recette(genre, quoi))
	m.set_shader_parameter("couleurs", q)
	m.set_shader_parameter("metres", ce.metres if ce.metres is float else 1.0)
	# son relief : le sien, ou le grain commun du papier (1 m) et de la laine (50 cm)
	var propre := ce.has("relief")
	var l_h := Vector2.ONE
	if ce.metres is Array:
		l_h = Vector2(ce.metres[0], ce.metres[1])
	else:
		l_h *= ce.metres as float
	l_h.y = ce.get("hauteur", l_h.y)
	var commun := "papier" if genre == "papiers" else "laine"
	m.set_shader_parameter(
		"relief",
		recette(genre, quoi + "_relief") if propre else load("res://maison/reel/%s.webp" % commun)
	)
	m.set_shader_parameter("propre", float(propre))
	m.set_shader_parameter(
		"pas_relief", Vector2.ONE if propre else l_h / (1.0 if genre == "papiers" else 0.5)
	)
