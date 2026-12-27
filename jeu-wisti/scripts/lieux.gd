class_name Lieux
extends RefCounted
## Le salon vu par Wisti : par où passer, où monter, et ce qu'il y a d'intéressant à chaque endroit.
## Mesuré sur decor/decor.glb.

enum { SOL, FAUTEUIL, BUFFET, CARTON }

const PAS := 0.05  ## taille d'une case de la carte
const COIN := Vector2(-2.4, -2.0)
const CASES := Vector2i(96, 92)
const LARGEUR := 0.13  ## la moitié de Wisti, plus un peu d'air
## Meubles posés au sol : rectangles (x, z, largeur, profondeur) et ronds (x, z, rayon).
const CARRES: Array[Rect2] = [
	Rect2(0.45, -1.95, 1.95, 0.47),  # buffet
	Rect2(-2.30, -0.74, 0.48, 0.58),  # petite table
	Rect2(-0.60, -1.90, 0.47, 0.33),  # coussin
]
const RONDS: Array[Vector3] = [
	Vector3(1.62, -0.11, 0.42),  # fauteuil
	Vector3(0.46, -1.42, 0.22),  # petite plante
	Vector3(-1.84, -1.38, 0.27),  # grande plante
	Vector3(-0.52, -1.28, 0.10),  # lanterne
	Vector3(2.05, -0.86, 0.15),  # lampadaire
	Vector3(1.90, -0.36, 0.30),  # fauteuil : le coin de son dossier
	Vector3(1.32, -0.27, 0.24),  # et celui de son accoudoir
]
## Le fauteuil : centre, direction de l'avant, et hauteur de l'assise tous les 8 cm
## (du dossier vers l'avant, puis de gauche à droite).
const SIEGE := Vector2(1.617, -0.117)
const SIEGE_AVANT := Vector2(-0.843, 0.538)
const ASSISE := [
	[0.54, 0.47, 0.42, 0.40, 0.40, 0.43, 0.50],
	[0.56, 0.49, 0.43, 0.41, 0.41, 0.43, 0.49],
	[0.59, 0.51, 0.46, 0.43, 0.43, 0.46, 0.52],
	[0.60, 0.54, 0.50, 0.46, 0.46, 0.47, 0.54],
	[0.61, 0.55, 0.52, 0.48, 0.47, 0.49, 0.55],
	[0.60, 0.56, 0.53, 0.49, 0.48, 0.49, 0.55],
	[0.56, 0.52, 0.50, 0.48, 0.47, 0.47, 0.50],
]
const PLATEAU := 0.557  ## dessus du buffet
## Le carton, quand on l'a sorti : son tour (x, z), et la hauteur de ses bords.
const BOITE := Rect2(-0.98, -0.12, 0.48, 0.58)
const CARTON_HAUT := 0.20

## Les endroits qu'il aime. ou : milieu du corps ; cap : vers où il regarde ;
## vue : d'où la caméra le voit bien (tour, hauteur).
const ENDROITS := {
	"fenetre": {ou = Vector3(-0.98, 0, -1.36), cap = 3.0, etage = SOL, vue = Vector2(0.55, 0.20)},
	"soleil": {ou = Vector3(-0.12, 0, 0.10), cap = 0.35, etage = SOL, vue = Vector2(0.0, 0.24)},
	"coussin":  # contre : là où il se laisse tomber, bien calé
	{
		ou = Vector3(-0.055, 0, -1.39),
		contre = Vector3(-0.12, 0, -1.545),
		cap = -2.077,
		etage = SOL,
		vue = Vector2(-0.30, 0.26),
	},
	"plante": {ou = Vector3(0.17, 0, -1.02), cap = 2.53, etage = SOL, vue = Vector2(-0.35, 0.18)},
	"coin":  # par : il arrive par là, pour longer le meuble sans se cogner
	{
		ou = Vector3(-1.69, 0, -0.44),
		par = Vector3(-1.50, 0, -0.94),
		cap = 0.06,
		cote = -1.0,
		etage = SOL,
		vue = Vector2(0.35, 0.16),
	},
	"feuillage":
	{ou = Vector3(-1.40, 0, -1.05), cap = -2.21, etage = SOL, vue = Vector2(0.5, 0.18)},
	"tapis": {ou = Vector3(0.45, 0, 0.38), cap = -0.9, etage = SOL, vue = Vector2(-0.1, 0.20)},
	"fauteuil":
	{
		ou = Vector3(1.440, 0.45, -0.004),
		contre = Vector3(1.469, 0.44, -0.070),
		cap = -1.003,
		etage = FAUTEUIL,
		vue = Vector2(-0.72, 0.36),
	},
	"buffet":
	{ou = Vector3(1.74, 0.557, -1.69), cap = -0.42, etage = BUFFET, vue = Vector2(-0.62, 0.10)},
	"lampe":  # tout au bout du buffet, le nez contre le globe
	{ou = Vector3(1.90, 0.557, -1.70), cap = 0.70, etage = BUFFET, vue = Vector2(-0.46, 0.20)},
	"rouleau":
	{ou = Vector3(1.305, 0.557, -1.70), cap = -0.42, etage = BUFFET, vue = Vector2(-0.35, 0.18)},
	"rideau": {ou = Vector3(0.06, 0, -1.30), cap = PI, etage = SOL, vue = Vector2(-0.34, 0.12)},
	"carton":
	{ou = Vector3(-0.74, 0.012, 0.07), cap = 0.0, etage = CARTON, vue = Vector2(0.12, 0.27)},
}
## Pour monter : d'où il saute, où il retombe. Pour descendre : pareil dans l'autre sens.
const SAUTS := {
	FAUTEUIL:
	{
		monte = [Vector3(0.875, 0, 0.357), Vector3(1.440, 0.45, -0.004)],
		descend = [Vector3(1.40, 0.46, 0.022), Vector3(0.76, 0, 0.43)],
	},
	BUFFET:
	{
		monte = [Vector3(1.05, 0, -1.20), Vector3(1.60, 0.557, -1.665)],
		descend = [Vector3(1.45, 0.557, -1.64), Vector3(1.03, 0, -1.12)],
	},
	CARTON:  # par-dessus le bord ; il arrive par derrière, et ressort vers toi
	{
		monte = [Vector3(-0.74, 0, -0.47), Vector3(-0.74, 0.012, 0.16)],
		descend = [Vector3(-0.74, 0.012, 0.07), Vector3(-0.66, 0, 0.90)],
		sommet = 0.30,
	},
}

## La place au chaud change avec l'heure (Heure.AU_CHAUD).
static var au_chaud: Vector3 = ENDROITS.soleil.ou
static var carton := false  ## il est là
static var dehors := Callable()  ## en promenade, c'est le quartier qui dit où l'on passe
static var voisins := PackedVector3Array()  ## l'autre chat, par terre : des ronds (x, z, rayon)

var _carte := AStarGrid2D.new()


## Un de ses endroits, tel qu'il est en ce moment.
static func endroit(nom: String) -> Dictionary:
	if nom != "soleil":
		return ENDROITS[nom]
	var l: Dictionary = ENDROITS.soleil.duplicate()
	l.ou = au_chaud
	return l


func _init() -> void:
	_carte.region = Rect2i(Vector2i.ZERO, CASES)
	_carte.cell_size = Vector2(PAS, PAS)
	_carte.offset = COIN + Vector2(PAS, PAS) * 0.5
	_carte.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	releve()


## Refait la carte : un meuble vient d'arriver, ou de partir.
func releve() -> void:
	_carte.update()
	_carte.fill_solid_region(_carte.region, false)
	for y in CASES.y:
		for x in CASES.x:
			var p := COIN + Vector2(x + 0.5, y + 0.5) * PAS
			var d := meubles(p)
			if d < LARGEUR:
				_carte.set_point_solid(Vector2i(x, y))
			else:
				# il longe volontiers les murs, mais ne frôle pas les meubles
				_carte.set_point_weight_scale(
					Vector2i(x, y), 1.0 + 1.5 * (1.0 - smoothstep(0.13, 0.30, d))
				)


## Et par-dessus, l'autre chat : il bouge, alors on ne le note que le temps de chercher un chemin.
func _note_les_voisins(oui: bool) -> void:
	for v in voisins:
		var r := v.z + LARGEUR
		var a := Vector2i(((Vector2(v.x - r, v.y - r) - COIN) / PAS).floor())
		var b := Vector2i(((Vector2(v.x + r, v.y + r) - COIN) / PAS).ceil())
		for y in range(maxi(a.y, 0), mini(b.y + 1, CASES.y)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, CASES.x)):
				var p := COIN + Vector2(x + 0.5, y + 0.5) * PAS
				if p.distance_to(Vector2(v.x, v.y)) < r:
					var plein := oui or meubles(p) < LARGEUR
					_carte.set_point_solid(Vector2i(x, y), plein)


## Distance au premier obstacle : meuble, mur, ou l'autre chat.
static func air(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	return minf(meubles(p), des_voisins(p))


static func des_voisins(p: Vector2) -> float:
	var d := INF
	for v in voisins:
		d = minf(d, p.distance_to(Vector2(v.x, v.y)) - v.z)
	return d


## Au premier meuble ou au premier mur.
static func meubles(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	var d := minf(minf(p.x + 2.4, 2.4 - p.x), minf(p.y + 1.98, 2.55 - p.y))
	for r in CARRES:
		var q := p.clamp(r.position, r.end)
		d = minf(d, p.distance_to(q))
	if carton:
		d = minf(d, p.distance_to(p.clamp(BOITE.position, BOITE.end)))
	for o in RONDS:
		d = minf(d, p.distance_to(Vector2(o.x, o.y)) - o.z)
	return d


## Pareil, mais dans une plante il peut passer la tête.
static func dur(p: Vector2) -> float:
	if dehors.is_valid():
		return dehors.call(p)
	var d := minf(minf(p.x + 2.4, 2.4 - p.x), minf(p.y + 1.98, 2.55 - p.y))
	for r in CARRES:
		d = minf(d, p.distance_to(p.clamp(r.position, r.end)))
	if carton:
		d = minf(d, p.distance_to(p.clamp(BOITE.position, BOITE.end)))
	for o: Vector3 in [RONDS[0], RONDS[4], RONDS[5], RONDS[6]]:
		d = minf(d, p.distance_to(Vector2(o.x, o.y)) - o.z)
	return minf(d, des_voisins(p))


static func libre(p: Vector3) -> bool:
	return air(Vector2(p.x, p.z)) >= LARGEUR


func _case(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - COIN) / PAS).floor()).clamp(Vector2i.ZERO, CASES - Vector2i.ONE)
	if not _carte.is_point_solid(c):
		return c
	# la case libre la plus proche
	for r in range(1, 14):
		var mieux := Vector2i(-1, -1)
		var pres := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if _carte.is_in_boundsv(q) and not _carte.is_point_solid(q):
					var l := (_carte.get_point_position(q) - p).length()
					if l < pres:
						pres = l
						mieux = q
		if mieux.x >= 0:
			return mieux
	return c


## Le point libre le plus proche.
func accessible(p: Vector3) -> Vector3:
	var q := Vector2(p.x, p.z)
	if air(q) >= LARGEUR:
		return Vector3(p.x, 0, p.z)
	_note_les_voisins(true)
	var c := _carte.get_point_position(_case(q))
	_note_les_voisins(false)
	return Vector3(c.x, 0, c.y)


## Le chemin le plus court qui contourne les meubles, en lignes droites.
func chemin(de: Vector3, vers: Vector3) -> PackedVector3Array:
	var a := Vector2(de.x, de.z)
	var b := Vector2(vers.x, vers.z)
	var pts := PackedVector2Array()
	if not voit(a, b):
		_note_les_voisins(true)
		pts = _carte.get_point_path(_case(a), _case(b))
		_note_les_voisins(false)
	var net := PackedVector3Array()
	var ici := a
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not voit(ici, pts[j]):
			j -= 1
		if voit(ici, b) and not net.is_empty():
			break
		ici = pts[j]
		net.append(Vector3(ici.x, 0, ici.y))
		i = j + 1
	net.append(Vector3(b.x, 0, b.y))
	return net


## Le même chemin, mais comme un chat le fait : il part dans le sens où il est tourné, s'incurve,
## et arrive déjà presque dans le bon sens. S'il n'y a pas la place, il garde les lignes droites.
func courbe(de: Vector3, cap_de: float, vers: Vector3, cap_vers := INF) -> PackedVector3Array:
	var droit := chemin(de, vers)
	var pts := PackedVector3Array([Vector3(de.x, 0, de.z)])
	pts.append_array(droit)
	if pts[0].distance_to(pts[-1]) < 0.35:
		return droit
	var sens := PackedVector3Array()
	for i in pts.size():
		var avant := (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector3.ZERO
		var apres := (pts[i + 1] - pts[i]).normalized() if i < pts.size() - 1 else Vector3.ZERO
		sens.append((avant + apres).normalized())
	sens[0] = _penche_vers(sens[0], cap_de, 2.3)
	if cap_vers != INF:
		sens[-1] = _penche_vers(sens[-1], cap_vers, 2.1)
	var net := PackedVector3Array()
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		var n := maxi(ceili(l / 0.09), 2)
		var elan := minf(l * 1.2, 0.95)
		for k in range(1, n + 1):
			var p := _hermite(pts[i], sens[i] * elan, pts[i + 1], sens[i + 1] * elan, float(k) / n)
			var bout := minf(p.distance_to(pts[0]), p.distance_to(pts[-1]))
			if air(Vector2(p.x, p.z)) < LARGEUR * (0.35 if bout < 0.2 else 1.05):
				return droit
			net.append(p)
	return net


## La direction d, tournée vers cap, mais de pas plus que limite.
static func _penche_vers(d: Vector3, cap: float, limite: float) -> Vector3:
	var a := atan2(d.x, d.z)
	a += clampf(angle_difference(a, cap), -limite, limite)
	return Vector3(sin(a), 0, cos(a))


static func _hermite(a: Vector3, va: Vector3, b: Vector3, vb: Vector3, t: float) -> Vector3:
	var u := t * t
	var w := u * t
	return (
		a * (2.0 * w - 3.0 * u + 1.0)
		+ va * (w - 2.0 * u + t)
		+ b * (3.0 * u - 2.0 * w)
		+ vb * (w - u)
	)


## Peut-il aller tout droit de l'un à l'autre ?
static func voit(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.04)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		# les deux bouts peuvent être tout près d'un meuble : il y va, ou il en vient
		var bord := minf(p.distance_to(a), p.distance_to(b))
		if air(p) < LARGEUR * (0.35 if bord < 0.25 else 1.0):
			return false
	return true


## Hauteur de ce qu'il a sous les pattes.
static func hauteur(etage: int, p: Vector3) -> float:
	if etage == BUFFET:
		return PLATEAU
	if etage == CARTON:
		return 0.012
	if etage == FAUTEUIL:
		var q := Vector2(p.x, p.z) - SIEGE
		var u := clampf((q.dot(SIEGE_AVANT) + 0.0) / 0.08, 0.0, 5.999)
		var w := clampf(q.dot(Vector2(-SIEGE_AVANT.y, SIEGE_AVANT.x)) / 0.08 + 3.0, 0.0, 5.999)
		var i := int(u)
		var j := int(w)
		return lerpf(
			lerpf(ASSISE[i][j], ASSISE[i][j + 1], w - j),
			lerpf(ASSISE[i + 1][j], ASSISE[i + 1][j + 1], w - j),
			u - i
		)
	return 0.0


## Ce que le doigt montre : {etage, point}, ou {} si c'est un mur.
static func touche(origine: Vector3, dir: Vector3) -> Dictionary:
	var mieux := {}
	var pres := INF
	var buffet := AABB(Vector3(0.45, 0.0, -1.95), Vector3(1.95, PLATEAU, 0.47))
	var p: Variant = buffet.intersects_ray(origine, dir)
	if p != null:
		pres = origine.distance_to(p)
		mieux = {etage = BUFFET, point = p}
	var d := Geometry3D.segment_intersects_sphere(
		origine, origine + dir * 8.0, Vector3(1.65, 0.50, -0.10), 0.46
	)
	if not d.is_empty() and origine.distance_to(d[0]) < pres:
		pres = origine.distance_to(d[0])
		mieux = {etage = FAUTEUIL, point = d[0]}
	if carton:
		var c := BOITE.position
		var b := AABB(Vector3(c.x, 0, c.y), Vector3(BOITE.size.x, CARTON_HAUT, BOITE.size.y))
		p = b.intersects_ray(origine, dir)
		if p != null and origine.distance_to(p) < pres:
			pres = origine.distance_to(p)
			mieux = {etage = CARTON, point = p}
	if dir.y < -0.01:
		var s := origine - dir * (origine.y / dir.y)
		if absf(s.x) < 2.4 and s.z > -2.0 and s.z < 2.6 and origine.distance_to(s) < pres:
			mieux = {etage = SOL, point = s}
	return mieux
