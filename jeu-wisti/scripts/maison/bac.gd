class_name Bac
extends Node3D
## Le bac à litière, vivant : un vrai sable qui se creuse sous la pelle et sous les pattes, et les
## mottes qui y sont enterrées. Tout se compte dans le repère du bac, l'entrée devant (z).

const DEMI := Vector2(0.2244, 0.3136)  ## la moitié de ce que couvre le sable (m)
const COINS := 0.07  ## l'arrondi de ses angles
const SABLE := 0.075  ## sa hauteur, bien plein
const FOND := -0.052
const N := Vector2i(112, 152)  ## les points où sa hauteur est gardée
const MAILLE := Vector2i(38, 54)
const PLAT := 0.010  ## ses vagues, quand personne n'y a touché
const COULE := 0.00002  ## en dessous, ça ne coule plus
const PAR_IMAGE := 1300.0  ## tant de points à revoir par image, pas plus
const TALUS := 0.0030  ## d'un point au suivant, le sable ne tient pas plus raide que ça
const PLEIN := 9  ## au-delà, plus personne n'y met les pattes
const PIPI := 0
const CROTTE := 1

## Le bac, tel qu'il est noté dans la pièce ; ses mottes : [x, z, genre, enfoui, angle].
var o: Dictionary
var m := ShaderMaterial.new()
var mottes: Array[Meuble] = []  ## les mêmes, qu'on voit

var _h := PackedFloat32Array()
var _image := Image.new()
var _texture: ImageTexture
var _neuf: ImageTexture
var _ligne := 0  ## où en est le sable qui s'éboule
var _de := N  ## le coin où il est remué : de cette case…
var _a := -Vector2i.ONE  ## … à celle-ci
var _de_suite := N  ## et là où il coule encore : au tour d'après
var _a_suite := -Vector2i.ONE


func _init(meuble: Meuble) -> void:
	name = "Bac"
	o = meuble.o
	var bruit := FastNoiseLite.new()
	bruit.seed = roundi((o.get("x", 0.0) as float) * 100.0) + 7
	bruit.frequency = 0.021
	bruit.fractal_octaves = 2
	_image = bruit.get_image(N.x, N.y, false, false, false)
	_image.convert(Image.FORMAT_RF)
	_h = _image.get_data().to_float32_array()
	for i in _h.size():
		_h[i] = (_h[i] - 0.5) * 2.0 * PLAT
	m.shader = load("res://shaders/maison/sable.gdshader")
	m.set_shader_parameter("grains", load("res://maison/sable.png"))
	m.set_shader_parameter("taille", DEMI * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _maille()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.06
	add_child(mi)
	_niveau(-0.0016 * combien())
	for q: Array in liste():
		_enterre(q)
	_envoie()
	m.set_shader_parameter("creuse", _texture)
	set_process(false)


## Ses mottes, telles qu'elles sont gardées.
func liste() -> Array:
	return mottes_de(o)


static func mottes_de(objet: Dictionary) -> Array:
	var l: Variant = objet.get("mottes")
	if not l is Array:
		objet.mottes = []
		return objet.mottes
	for i in range(l.size() - 1, -1, -1):
		var q: Variant = l[i]
		if not (q is Array and q.size() == 5) or q.any(func(v: Variant) -> bool: return not bon(v)):
			l.remove_at(i)
	return l


static func bon(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and absf(v) < 10.0


func combien() -> int:
	return liste().size()


# ---------------------------------------------------------------- la forme


## Un rectangle aux angles ronds : ce point, ramené à l'intérieur.
static func dedans(p: Vector2, marge := 0.0) -> Vector2:
	var r := maxf(COINS - marge, 0.0)
	var c := DEMI - Vector2(marge, marge) - Vector2(r, r)
	var q := p.clamp(-c, c)
	return q + (p - q).limit_length(r)


static func y_est(p: Vector2, marge := 0.0) -> bool:
	return dedans(p, marge).distance_squared_to(p) < 1e-8


func _maille() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in MAILLE.y + 1:
		for i in MAILLE.x + 1:
			var k := Vector2(i, j) / Vector2(MAILLE) * 2.0 - Vector2.ONE
			var p := dedans(k * DEMI)
			var bord := (DEMI - p.abs()) / 0.05
			var pres := clampf(minf(bord.x, bord.y), 0.0, 1.0)
			# contre la paroi, il remonte un peu, il est dans l'ombre, et il ne bouge presque plus
			st.set_color(Color(smoothstep(-0.35, 1.0, pres), lerpf(0.25, 1.0, pres), 0))
			st.set_uv((p / DEMI + Vector2.ONE) * 0.5)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, SABLE + 0.005 * (1.0 - pres) * (1.0 - pres), p.y))
	for j in MAILLE.y:
		for i in MAILLE.x:
			var a := j * (MAILLE.x + 1) + i
			for q: int in [a, a + 1, a + MAILLE.x + 1, a + 1, a + MAILLE.x + 2, a + MAILLE.x + 1]:
				st.add_index(q)
	return st.commit()


func _case(p: Vector2) -> Vector2:
	return (p / DEMI + Vector2.ONE) * 0.5 * Vector2(N) - Vector2(0.5, 0.5)


## La hauteur du sable là (m, dans le repère du bac).
func hauteur(p: Vector2) -> float:
	var c := _case(p)
	var i := clampi(roundi(c.x), 0, N.x - 1)
	var j := clampi(roundi(c.y), 0, N.y - 1)
	return SABLE + _h[j * N.x + i]


func _niveau(de: float) -> void:
	for i in _h.size():
		_h[i] += de


## Une bosse, ou un trou : tant de haut, large de tant.
func bosse(ou: Vector2, haut: float, large: float, plafond := 0.030) -> void:
	var c := _case(ou)
	var pas := DEMI * 2.0 / Vector2(N)
	var r := Vector2(large, large) * 2.2 / pas
	var k := 1.0 / (large * large)
	var i0 := maxi(ceili(c.x - r.x), 0)
	var i1 := mini(floori(c.x + r.x), N.x - 1)
	var j0 := maxi(ceili(c.y - r.y), 0)
	var j1 := mini(floori(c.y + r.y), N.y - 1)
	var h := _h
	for j in range(j0, j1 + 1):
		var dy := (j - c.y) * pas.y
		var ligne := haut * exp(-dy * dy * k)
		var ici := j * N.x + i0
		for i in range(i0, i1 + 1):
			var dx := (i - c.x) * pas.x
			h[ici] = clampf(h[ici] + ligne * exp(-dx * dx * k), FOND, plafond)
			ici += 1
	_a_bouge(i0, j0, i1, j1)


## La pelle avance. ou : le milieu de son bout ; cap : vers où elle pointe (0 : le fond du bac).
## Renvoie le sable qu'elle a pris (m³).
func laboure(ou: Vector2, cap: float, prend: float) -> float:
	const DEMI_L := 0.050  # la moitié de sa largeur
	const LONG := 0.105
	const POUSSE := 0.045  # jusqu'où il s'entasse devant
	const RAIES := TAU / 0.0112  # d'une fente à l'autre
	var devant := Vector2(sin(cap), -cos(cap))
	var cote := Vector2(-devant.y, devant.x)
	var pas := DEMI * 2.0 / Vector2(N)
	# le rectangle, à peine plus grand qu'elle, où quelque chose va bouger
	var c := _case(ou - devant * (LONG - POUSSE) * 0.5)
	var r := (cote.abs() * (DEMI_L + 0.034) + devant.abs() * (LONG + POUSSE) * 0.5) / pas
	var i0 := maxi(ceili(c.x - r.x), 0)
	var i1 := mini(floori(c.x + r.x), N.x - 1)
	var j0 := maxi(ceili(c.y - r.y), 0)
	var j1 := mini(floori(c.y + r.y), N.y - 1)
	var h := _h
	var ote := 0.0
	var cases := PackedInt32Array()
	var poids := PackedFloat32Array()
	var total := 0.0
	var x0 := ((i0 + 0.5) / N.x * 2.0 - 1.0) * DEMI.x - ou.x
	for j in range(j0, j1 + 1):
		var y := ((j + 0.5) / N.y * 2.0 - 1.0) * DEMI.y - ou.y
		var u := x0 * cote.x + y * cote.y  # en travers de la pelle
		var w := x0 * devant.x + y * devant.y  # le long : 0 au bout, négatif vers le manche
		var ici := j * N.x + i0
		for i in range(i0, i1 + 1):
			var au := absf(u)
			if w > -LONG and w < POUSSE:
				if w < 0.002 and au < DEMI_L + 0.004:
					# le bout est au fond, le talon affleure ; derrière, les fentes ont laissé des raies
					var plus := h[ici] - lerpf(-0.030, -0.005, -w / LONG) - 0.0016 * cos(u * RAIES)
					if plus > 0.0:
						plus *= minf(1.0, (DEMI_L + 0.004 - au) * 160.0)
						h[ici] -= plus
						ote += plus
				elif au < DEMI_L + 0.034:
					# ce qu'elle pousse : un bourrelet devant, et un sillon de chaque côté
					var d := maxf(w, 0.0)
					var p := 1.0
					if au >= DEMI_L:
						d += (au - DEMI_L) * 1.25
						p = 0.55
					if w < -0.03:
						p *= 1.0 + (w + 0.03) * 22.0
					p *= 1.0 - d / 0.040
					if p > 0.0:
						cases.append(ici)
						poids.append(p)
						total += p
			ici += 1
			u += pas.x * cote.x
			w += pas.x * devant.x
	if total > 0.0 and ote > 0.0:
		var rend := ote * (1.0 - prend) / total
		for n in cases.size():
			var ici := cases[n]
			h[ici] = minf(h[ici] + poids[n] * rend, 0.034)
	_a_bouge(i0, j0, i1, j1)
	return ote * prend * pas.x * pas.y


## Un coup de patte : il tire le sable vers lui. vers : de quel côté il part.
func gratte(ou: Vector2, vers: Vector2, fort := 1.0) -> void:
	bosse(ou, -0.011 * fort, 0.019)
	bosse(ou + vers * 0.018, -0.006 * fort, 0.015)
	bosse(ou + vers * 0.052, 0.010 * fort, 0.022, 0.026)


# ---------------------------------------------------------------- les mottes


## Où en mettre une nouvelle : pas sur les autres.
static func une_place(l: Array, pres := Vector2.INF) -> Vector2:
	var mieux := Vector2.ZERO
	var note := -INF
	for k in 24:
		var p := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (DEMI - Vector2(0.055, 0.060))
		if pres.is_finite():
			p = dedans(pres + Vector2(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03)), 0.055)
		p = dedans(p, 0.045)
		var loin := 0.12
		for q: Array in l:
			loin = minf(loin, p.distance_to(Vector2(q[0], q[1])))
		if loin > note:
			note = loin
			mieux = p
	return mieux


## Une motte de plus. enfoui : 0, on la voit ; 1, il l'a bien recouverte.
static func ajoute(objet: Dictionary, pres := Vector2.INF, enfoui := -1.0) -> Array:
	var l := mottes_de(objet)
	var p := une_place(l, pres)
	var genre := CROTTE if randf() < 0.42 else PIPI
	if enfoui < 0.0:
		enfoui = [0.0, 0.25, 0.45, 1.0].pick_random()
	var q := [p.x, p.y, genre, enfoui, randf_range(-PI, PI)]
	l.append(q)
	return q


func _enterre(q: Array) -> void:
	var ou := Vector2(q[0], q[1])
	bosse(ou, lerpf(0.004, 0.011, q[3]), 0.034)
	var c := Meuble.new({i = "crotte" if int(q[2]) == CROTTE else "motte", c = 0, x = 0.0, z = 0.0})
	c.position = Vector3(ou.x, hauteur(ou) + lerpf(0.004, -0.032, q[3]), ou.y)
	c.rotation = Vector3(sin(q[4] * 3.0) * 0.25, q[4], cos(q[4] * 5.0) * 0.25)
	add_child(c)
	mottes.append(c)


## Certaines sont arrivées pendant qu'on ne regardait pas : on les montre aussi.
func a_jour() -> void:
	for i in range(mottes.size(), combien()):
		_enterre(liste()[i])


## Une pelletée de ce sable : un petit tas, un peu bosselé.
func tas(large: float, long: float, haut: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const TOUR := 26
	const RONDS := 7
	for r in RONDS + 1:
		var k := r / float(RONDS)
		for i in TOUR:
			var a := TAU * i / TOUR
			var creux := 1.0 + 0.10 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0)
			var y := haut * (1.0 - k * k) * (1.0 + 0.16 * sin(a * 2.0 + k * 5.0) * k)
			st.add_vertex(Vector3(cos(a) * large * k * creux, y, sin(a) * long * k * creux))
	for r in RONDS:
		for i in TOUR:
			var n := (i + 1) % TOUR
			for q: int in [
				r * TOUR + i,
				r * TOUR + n,
				(r + 1) * TOUR + i,
				r * TOUR + n,
				(r + 1) * TOUR + n,
				(r + 1) * TOUR + i
			]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var matiere := m.duplicate() as ShaderMaterial
	matiere.set_shader_parameter("relief", 0.0)
	mi.material_override = matiere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Il vient d'en faire une : elle apparaît, encore découverte.
func recoit(ou: Vector2) -> void:
	_enterre(ajoute(o, ou, 0.0))
	mottes[-1].scale = Vector3.ONE * 0.3
	create_tween().tween_property(mottes[-1], "scale", Vector3.ONE, 1.6)


## On l'avait prise, on la remet.
func repose(ou: Vector2, genre: int) -> void:
	var q := [ou.x, ou.y, genre, 0.2, 0.0]
	liste().append(q)
	_enterre(q)


## Là où l'on a versé, il est tout clair ; k : de 0 à 1, carreau par carreau.
func blanchit(k: PackedFloat32Array, combien_de: Vector2i) -> void:
	var points := PackedByteArray()
	for v in k:
		points.append(int(clampf(v * 1.5, 0.0, 1.0) * 255.0))
	var i := Image.create_from_data(combien_de.x, combien_de.y, false, Image.FORMAT_R8, points)
	if _neuf == null:
		_neuf = ImageTexture.create_from_image(i)
		m.set_shader_parameter("neuf", _neuf)
	else:
		_neuf.update(i)


## On tapote le bac : le sable neuf se met à plat.
func nivelle() -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(_a_plat, 1.0, 0.35, 0.9)
	t.tween_callback(_c_est_plat)


func _a_plat(k: float) -> void:
	m.set_shader_parameter("relief", k)


func _c_est_plat() -> void:
	for i in _h.size():
		_h[i] *= 0.35
	_envoie()
	_a_plat(1.0)


## Un coup de patte de plus, et elle s'enfonce ; il s'arrête à ce qui lui paraît bien caché.
func recouvre(jusqu_a: float) -> void:
	if mottes.is_empty():
		return
	var q: Array = liste()[-1]
	var k := move_toward(q[3], jusqu_a, jusqu_a * 0.13)
	q[3] = k
	var ou := Vector2(q[0], q[1])
	bosse(ou, 0.0035, 0.032)
	mottes[-1].position.y = hauteur(ou) + lerpf(0.004, -0.032, k)


## On l'a ramassée : elle n'est plus au bac.
func prend(i: int) -> Meuble:
	var c := mottes[i]
	mottes.remove_at(i)
	liste().remove_at(i)
	return c


# ---------------------------------------------------------------- le temps


func _a_bouge(i0: int, j0: int, i1: int, j1: int) -> void:
	_de_suite = _de_suite.min(Vector2i(i0, j0))
	_a_suite = _a_suite.max(Vector2i(i1, j1))
	set_process(true)


## Une pente trop raide s'éboule, un peu à la fois, et seulement là où quelque chose a bougé.
func _process(_delta: float) -> void:
	if _ligne > _a.y:  # un tour de plus
		_de = (_de_suite - Vector2i.ONE).max(Vector2i.ZERO)
		_a = (_a_suite + Vector2i.ONE).min(N - Vector2i(2, 2))
		_de_suite = N
		_a_suite = -Vector2i.ONE
		_ligne = _de.y
	if _a.x < _de.x:  # plus rien ne coule
		_envoie()
		set_process(false)
		return
	var h := _h
	var i0 := _de.x
	var i1 := _a.x
	var fin := mini(_ligne + ceili(PAR_IMAGE / float(i1 - i0 + 1)), _a.y + 1)
	for j in range(_ligne, fin):
		var k := j * N.x + i0
		var a := h[k]
		for i in range(i0, i1 + 1):
			var a_cote := h[k + 1]
			var d := a - a_cote
			if d > TALUS or d < -TALUS:
				d = (d - signf(d) * TALUS) * 0.3
				a -= d
				a_cote += d
				if d > COULE or d < -COULE:
					_coule_la(i, j)
			var dessous := h[k + N.x]
			d = a - dessous
			if d > TALUS or d < -TALUS:
				d = (d - signf(d) * TALUS) * 0.3
				a -= d
				h[k + N.x] = dessous + d
				if d > COULE or d < -COULE:
					_coule_la(i, j)
			h[k] = a
			a = a_cote
			k += 1
		h[k] = a
	_ligne = fin
	_envoie()


func _coule_la(i: int, j: int) -> void:
	_de_suite = _de_suite.min(Vector2i(i, j))
	_a_suite = _a_suite.max(Vector2i(i + 1, j + 1))


func _envoie() -> void:
	_image = Image.create_from_data(N.x, N.y, false, Image.FORMAT_RF, _h.to_byte_array())
	_image.convert(Image.FORMAT_RH)
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
	else:
		_texture.update(_image)
