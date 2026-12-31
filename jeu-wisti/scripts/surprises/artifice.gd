class_name Artifice
extends Node3D
## Un feu d'artifice : des fusées qui montent, et des bouquets de toutes les formes, même la tête
## d'un chat. Tout est dessiné par shaders/surprises/artifice.gdshader ; ici, on allume les mèches.

const FEUX := 8  ## combien de bouquets à la fois
const GRAINS := 150
const VIE := 3.1
const MONTE := 1.0
const FORMES: Array[String] = ["pivoine", "saule", "anneau", "coeur", "patte", "chat", "annee"]
const DESSINS: Array[String] = ["anneau", "coeur", "patte", "chat", "annee"]
## Deux couleurs par bouquet : celle où il s'ouvre, celle où il s'éteint.
const COULEURS := [
	[Color("ffc25c"), Color("ff7a3c")],
	[Color("ff6f8f"), Color("ffc59a")],
	[Color("62dcc6"), Color("9be7ff")],
	[Color("a585ff"), Color("ff8fd0")],
	[Color("9fe06a"), Color("ffe58a")],
	[Color("6fa8ff"), Color("d9f1ff")],
]
const OR := [Color("ffbe55"), Color("ff9a45")]
## Chaque chiffre, d'un trait : des points dans une case de 1 sur 1,5.
const CHIFFRES := {
	"0":
	[
		0.5,
		1.5,
		0.14,
		1.28,
		0.0,
		0.75,
		0.14,
		0.22,
		0.5,
		0.0,
		0.86,
		0.22,
		1.0,
		0.75,
		0.86,
		1.28,
		0.5,
		1.5
	],
	"1": [0.2, 1.15, 0.55, 1.5, 0.55, 0.0],
	"2": [0.04, 1.12, 0.18, 1.4, 0.5, 1.5, 0.82, 1.38, 0.94, 1.08, 0.80, 0.80, 0.04, 0.0, 1.0, 0.0],
	"3": [0.06, 1.3, 0.5, 1.5, 0.9, 1.15, 0.5, 0.8, 0.96, 0.42, 0.5, 0.0, 0.04, 0.2],
	"4": [0.72, 0.0, 0.72, 1.5, 0.0, 0.45, 1.0, 0.45],
	"5": [0.9, 1.5, 0.16, 1.5, 0.08, 0.82, 0.55, 0.95, 0.96, 0.5, 0.55, 0.0, 0.04, 0.18],
	"6": [0.8, 1.5, 0.3, 1.1, 0.04, 0.5, 0.45, 0.0, 0.95, 0.4, 0.55, 0.85, 0.08, 0.55],
	"7": [0.0, 1.5, 1.0, 1.5, 0.36, 0.0],
	"8":
	[0.5, 0.8, 0.1, 1.15, 0.5, 1.5, 0.9, 1.15, 0.5, 0.8, 0.04, 0.4, 0.5, 0.0, 0.96, 0.4, 0.5, 0.8],
	"9": [0.2, 0.0, 0.7, 0.4, 0.96, 1.0, 0.55, 1.5, 0.05, 1.1, 0.45, 0.65, 0.92, 0.95],
}

var lueur := Color.BLACK  ## la lumière qu'il jette sur tout, à cet instant
var dernier := Vector3.INF  ## le dernier bouquet ouvert : ce que les chats regardent
var loin := 0.0  ## 1 : on l'entend à peine
var depart := 0.0  ## la hauteur d'où partent les fusées

var _m := ShaderMaterial.new()
var _n := MultiMeshInstance3D.new()
var _feux: Array[Dictionary] = []
var _tour := 0


func _init(annee: int) -> void:
	name = "Artifice"
	_m.shader = load("res://shaders/surprises/artifice.gdshader")
	_m.render_priority = Robe.DERNIER
	_m.set_shader_parameter("formes", _dessine(annee))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = FEUX * GRAINS
	var g := RandomNumberGenerator.new()
	g.seed = 31
	for i in mm.instance_count:
		var k := (floorf(float(i) / GRAINS) + 0.5) / FEUX
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(k, (i % GRAINS + 0.5) / GRAINS, g.randf(), g.randf()))
	mm.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	_n.multimesh = mm
	_n.material_override = _m
	_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_n)
	for i in FEUX:
		_feux.append({age = 99.0})


## Le trait des étincelles : de loin, il est plus large.
func pinceau(large: float) -> void:
	_m.set_shader_parameter("trait", large)


## Allume une mèche. ou : dans le plan du feu (m) ; couleurs : deux, ou rien, au hasard.
func tire(forme: String, ou: Vector2, taille: float, couleurs := []) -> void:
	var c: Array = couleurs if not couleurs.is_empty() else COULEURS.pick_random()
	_feux[_tour] = {
		age = -MONTE, forme = forme, ou = ou, taille = taille, de = c[0], vers = c[1], dit = false
	}
	_tour = (_tour + 1) % FEUX
	Bruitages.joue("fusee", lerpf(0.30, 0.08, loin), lerpf(1.0, 0.86, loin))


func fini() -> bool:
	return _feux.all(func(f: Dictionary) -> bool: return f.age > VIE)


func _process(delta: float) -> void:
	var b := PackedVector4Array()
	var t := PackedVector4Array()
	var f2 := PackedVector4Array()
	lueur = Color.BLACK
	for f in _feux:
		f.age += delta
		if f.age > VIE or not f.has("forme"):
			b.append(Vector4(0, 0, 0, 99))
			t.append(Vector4.ZERO)
			f2.append(Vector4.ZERO)
			continue
		var de: Color = f.de.srgb_to_linear()
		var vers: Color = f.vers.srgb_to_linear()
		b.append(Vector4(f.ou.x, f.ou.y, f.taille, f.age))
		t.append(Vector4(de.r, de.g, de.b, FORMES.find(f.forme)))
		f2.append(Vector4(vers.r, vers.g, vers.b, depart))
		if f.age < 0.0:
			continue
		if not f.dit:
			f.dit = true
			dernier = global_transform * Vector3(f.ou.x, f.ou.y, 0.0)
			Bruitages.joue("bouquet", lerpf(0.80, 0.20, loin), lerpf(1.0, 0.82, loin))
			if f.forme == "saule":
				Bruitages.joue("etincelles", lerpf(0.55, 0.12, loin))
		lueur += de * (exp(-f.age * 4.5) + 0.22 * exp(-f.age * 1.2))
	_n.visible = b.size() > 0 and not fini()
	_m.set_shader_parameter("bouquets", b)
	_m.set_shader_parameter("teintes", t)
	_m.set_shader_parameter("fins", f2)


# ---------------------------------------------------------------- les formes


## Une ligne par forme : où va chaque étincelle, et comment (w).
static func _dessine(annee: int) -> ImageTexture:
	var im := Image.create_empty(GRAINS, FORMES.size(), false, Image.FORMAT_RGBAF)
	var g := RandomNumberGenerator.new()
	g.seed = 12
	for k in FORMES.size():
		var l := _points(FORMES[k], annee)
		for i in GRAINS:
			var p := Vector3.ZERO
			if l.is_empty():  # en boule, toutes à peu près aussi loin
				var y := 1.0 - 2.0 * (i + 0.5) / GRAINS
				var a := i * 2.399963
				p = Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
				p *= g.randf_range(0.80, 1.05) if i % 3 else g.randf_range(0.35, 0.6)
			else:
				var q := l[(i * l.size()) / GRAINS]
				p = Vector3(q.x, q.y, 0.0) + Vector3(g.randfn(0, 0.012), g.randfn(0, 0.012), 0)
			var w := 1.0 if FORMES[k] in DESSINS else 0.0
			im.set_pixel(i, k, Color(p.x, p.y, p.z, 0.5 if FORMES[k] == "saule" else w))
	return ImageTexture.create_from_image(im)


static func _points(forme: String, annee: int) -> PackedVector2Array:
	var l := PackedVector2Array()
	match forme:
		"anneau":
			for i in 60:
				l.append(Vector2.from_angle(TAU * i / 60.0) * 0.95)
			for i in 26:
				l.append(Vector2.from_angle(TAU * i / 26.0) * 0.42)
		"coeur":
			for i in 75:
				var t := TAU * i / 75.0
				var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
				l.append(Vector2(16.0 * pow(sin(t), 3.0), y + 2.0) / 16.5)
		"patte":
			l.append_array(_rond(Vector2(0, -0.38), Vector2(0.50, 0.40), 40))
			l.append_array(_rond(Vector2(0, -0.40), Vector2(0.24, 0.18), 14))
			for q: Vector2 in [Vector2(0.66, 0.16), Vector2(0.27, 0.58)]:
				for sens: float in [-1.0, 1.0]:
					l.append_array(_rond(q * Vector2(sens, 1), Vector2(0.17, 0.23), 14))
		"chat":
			l.append_array(_tete_de_chat())
		"annee":
			var traits: Array[PackedVector2Array] = []
			var mots := str(annee)
			for k in mots.length():
				var t := PackedVector2Array()
				var c: Array = CHIFFRES[mots[k]]
				for i in range(0, c.size(), 2):
					var x: float = (c[i] + k * 1.42 - (mots.length() * 1.42 - 0.42) * 0.5) * 0.46
					x += 0.10 * signf(k - 1.5)  # une vitre a un montant au milieu
					t.append(Vector2(x, (c[i + 1] - 0.75) * 0.60))
				traits.append(t)
			var long := 0.0
			for t in traits:
				long += _longueur(t)
			for t in traits:
				l.append_array(_a_egale_distance(t, long / 148.0))
	return l


static func _longueur(file: PackedVector2Array) -> float:
	var d := 0.0
	for i in file.size() - 1:
		d += file[i].distance_to(file[i + 1])
	return d


## Des étincelles à égale distance, le long d'un trait.
static func _a_egale_distance(file: PackedVector2Array, pas: float) -> PackedVector2Array:
	var l := PackedVector2Array()
	var reste := 0.0
	for i in file.size() - 1:
		var d := file[i].distance_to(file[i + 1])
		while reste < d:
			l.append(file[i].lerp(file[i + 1], reste / d))
			reste += pas
		reste -= d
	return l


static func _rond(c: Vector2, r: Vector2, n: int) -> PackedVector2Array:
	var l := PackedVector2Array()
	for i in n:
		l.append(c + Vector2.from_angle(TAU * i / n) * r)
	return l


## Deux oreilles, des joues rondes, des yeux, un petit nez et des moustaches.
static func _tete_de_chat() -> PackedVector2Array:
	var bord := PackedVector2Array()
	for i in 33:  # le rond des joues, d'une oreille à l'autre par en dessous
		var a := lerpf(deg_to_rad(148.0), deg_to_rad(392.0), i / 32.0)
		bord.append(Vector2(cos(a) * 0.86, sin(a) * 0.72 - 0.12))
	bord.append_array([Vector2(0.80, 0.90), Vector2(0.34, 0.58), Vector2(0.0, 0.62)])
	bord.append_array([Vector2(-0.34, 0.58), Vector2(-0.80, 0.90)])
	bord.append(bord[0])
	var l := _a_egale_distance(bord, _longueur(bord) / 84.0)
	for sens: float in [-1.0, 1.0]:
		l.append_array(_rond(Vector2(0.34 * sens, 0.06), Vector2(0.11, 0.15), 11))
		for m: float in [-0.20, -0.34]:
			for x: float in [0.44, 0.60, 0.76, 0.92, 1.08]:
				l.append(Vector2(x * sens, m + (x - 0.44) * (m + 0.27) * 1.6))
	l.append_array([Vector2(-0.06, -0.20), Vector2(0.06, -0.20), Vector2(0.0, -0.27)])
	l.append_array([Vector2(-0.09, -0.38), Vector2(0.09, -0.38), Vector2(0.0, -0.34)])
	return l
