class_name Rouleau
extends Node3D
## Un rouleau de papier, posé au bord d'un meuble (Coins.bord). Une patte, deux pattes... et il file
## jusqu'au milieu du tapis. Le ruban est un vrai ruban : il pend du bord, se froisse, et ses pattes
## l'emportent. On touche le papier : tout se rembobine.

signal tombe
signal deroule  ## il est allé jusqu'au bout

enum { RANGE, POUSSE, LIBRE, REVIENT }

const VERS := Vector3(-0.4472, 0, 0.8944)  ## vers où il file, dans le repère de ce bord
const LARGE := 0.092
const PLEIN := 0.046  ## son rayon, tout enroulé
const VIDE := 0.025
const PAS := 0.045  ## du papier, d'un point au suivant
const LONG := 62  ## combien de points, au plus
const PEND := 4  ## ceux qui restent posés là-haut
const PAPIER := Color("fbf6ea")

var chat: Chat
var etat := RANGE

var _bord := {}  ## là où il est posé ; {} : aucun meuble ne s'y prête, et il n'est pas là
var _vers := Vector3.BACK
var _version := -1
var _rouleau := Node3D.new()
var _tour: MeshInstance3D  ## le papier, qui s'amincit
var _carton: MeshInstance3D
var _ruban := MeshInstance3D.new()
var _maille := ArrayMesh.new()
var _ombre: MeshInstance3D
var _pts := PackedVector3Array()
var _avant := PackedVector3Array()
var _ou := Vector3.ZERO
var _vit := Vector3.ZERO
var _sens := Vector3.BACK  ## vers où il roule
var _angle := 0.0
var _calme := 0.0
var _t := 0.0
var _coup := 0
var _chute := 0.0
var _de := Vector3.ZERO
var _t_bruit := 0.0
var _hier: Array[Vector3] = []
var _dit := false


func _init(c: Chat) -> void:
	chat = c
	add_child(_rouleau)
	var h := LARGE * 0.5
	var blanc := PAPIER
	var gris := PAPIER.darkened(0.13)
	var brun := Color("b98a5c")
	var profil := PackedVector2Array(
		[Vector2(0.018, -h), Vector2(0.97, -h), Vector2(1.0, -h + 0.002)]
	)
	profil.append_array([Vector2(1.0, h - 0.002), Vector2(0.97, h), Vector2(0.018, h)])
	_tour = Formes.pose(
		_rouleau, Formes.tour(profil, [gris, blanc, blanc, blanc, gris], 30), Formes.matiere()
	)
	_tour.material_override.set_shader_parameter("brille", 0.04)
	var tube := PackedVector2Array([Vector2(0.018, -h - 0.001), Vector2(0.018, h + 0.001)])
	tube.append_array([Vector2(0.015, h + 0.001), Vector2(0.015, -h - 0.001)])
	_carton = Formes.pose(
		_rouleau, Formes.tour(tube, [brun, brun, brun.darkened(0.45)], 18), Formes.matiere()
	)
	_carton.material_override.set_shader_parameter("brille", 0.03)
	_ruban.mesh = _maille
	_ruban.material_override = Formes.matiere()
	_ruban.material_override.set_shader_parameter("brille", 0.04)
	_ruban.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ruban.custom_aabb = AABB(Vector3(-3.2, 0, -3), Vector3(6.4, 1.3, 6.4))
	add_child(_ruban)
	_ombre = Formes.ombre(self, 0.16)
	range_le()


func range_le() -> void:
	etat = RANGE
	_pts.clear()
	_avant.clear()
	_maille.clear_surfaces()
	_version = Lieux.version
	_bord = Lieux.bords.rouleau
	visible = not _bord.is_empty()
	if not visible:
		return
	_vers = _bord.repere.basis * VERS
	_ou = _bord.ou + Vector3(0, PLEIN, 0)
	_vit = Vector3.ZERO
	_sens = _vers
	_angle = 0.0
	_calme = 0.0
	_dit = false
	_pose()


func ou() -> Vector3:
	return _ou


## De combien ce point dépasse du bord (m) : moins de zéro, il est au-dessus du meuble. INF : il est
## à côté.
func _depasse(p: Vector3) -> float:
	var d: Vector3 = p - _bord.repere.origin
	var x: float = d.dot(_bord.repere.basis.x)
	if x < _bord.de - 0.02 or x > _bord.fin + 0.02:
		return INF
	return d.dot(_bord.repere.basis.z)


func rayon() -> float:
	return lerpf(PLEIN, VIDE, float(_pts.size()) / LONG)


## Il file, ou il traîne par terre.
func en_vrac() -> bool:
	return etat == LIBRE


func a_voir() -> bool:
	return etat == LIBRE and _chute < 2.6 and chat.etage == _bord.id


## Il reste du papier : ses pattes peuvent encore l'envoyer rouler.
func amuse() -> bool:
	return etat == LIBRE and _pts.size() < LONG - 1 and _ou.y < 0.3


## Le doigt est sur le papier. de, dir : le rayon qui part du doigt.
func touche(camera: Camera3D, p: Vector2) -> bool:
	if etat != LIBRE:
		return false
	if camera.unproject_position(_ou).distance_to(p) < 75.0:
		return true
	for i in range(0, _pts.size(), 2):
		if camera.unproject_position(_pts[i]).distance_to(p) < 42.0:
			return true
	return false


func rembobine() -> void:
	if etat == LIBRE:
		etat = REVIENT
		_t = 0.0
		Bruitages.joue("papier", 0.7, 1.25)


# ---------------------------------------------------------------- la bêtise


## Une étape de ce que fait Wisti ; vrai quand il a fini.
func pousse(delta: float) -> bool:
	var e := chat._etape
	if not e.has("parti"):
		if etat != RANGE or chat.etat != "assis" or chat.position.distance_to(_bord.ou) > 0.36:
			return true
		e.parti = true
		etat = POUSSE
		_t = 0.0
		_coup = 0
	_t += delta
	var p := chat.allure.prise
	if _coup >= 2:  # il se penche : jusqu'où est-ce que ça va ?
		p.lache(1)
		_montre(_ou)
		p.penche = 0.40 * smoothstep(0.0, 0.4, _t) * (1.0 - smoothstep(1.9, 2.5, _t))
		return _t > 2.5
	p.penche = 0.26 * smoothstep(0.1, 0.5, _t) * (1.0 - smoothstep(0.8, 1.2, _t))
	if _t < 1.0:
		_montre(_ou)
		return false
	var attend := 2.1 if _coup == 0 else 1.8
	if _t < attend:  # il te regarde : tu ne feras rien, il le sait
		chat._regard_libre = Vector3.INF
		chat._t_regard = 1.0
		return false
	var u := _t - attend
	if u < 0.02:
		_de = _ou
	var va: float = 0.016 if _coup == 0 else 0.045
	var avance := va * smoothstep(0.34, 0.50, u)
	var contre := _de - _vers * (PLEIN + Prise.COUSSIN * chat.taille + 0.004) + Vector3(0, 0.014, 0)
	contre += Vector3(0, 0.055 * (1.0 - smoothstep(0.05, 0.30, u)), 0)
	p.vise(1, contre + _vers * avance, (Vector3(0, 0.75, 0) - _vers * 0.4).normalized(), 22.0)
	if etat == POUSSE and u > 0.34:
		if u - delta <= 0.34:
			Bruitages.joue("papier", 0.25 + 0.2 * _coup, randf_range(0.95, 1.15))
		_angle += (_de + _vers * avance - _ou).length() / PLEIN
		_ou = _de + _vers * avance
		_pose()
	if u > 0.48 and _coup == 1 and etat == POUSSE:
		_part()
	if u < 0.62:
		return false
	p.lache(1)
	_coup += 1
	_t = 0.3 if _coup < 2 else 0.0
	return false


func _montre(quoi: Vector3) -> void:
	chat._regard_libre = quoi
	chat._t_regard = 0.4


## Il roule tout seul, maintenant.
func _part() -> void:
	etat = LIBRE
	_vit = _vers * 0.52
	_sens = _vers
	_chute = 0.0
	_calme = 0.0
	var sol: Vector3 = _bord.ou + Vector3(0, 0.002, 0)
	for i in PEND:
		_pts.append(sol - _vers * PAS * (PEND - 1 - i) * 0.55)
	_avant = _pts.duplicate()
	tombe.emit()


# ---------------------------------------------------------------- ça roule


func _process(delta: float) -> void:
	_t_bruit -= delta
	if _version != Lieux.version:  # la pièce a changé autour de lui
		range_le()
	if not visible:
		return
	match etat:
		POUSSE:
			if chat._etape.get("fais", "") != "farce":  # on l'a interrompu
				chat.allure.prise.lache(1)
				chat.allure.prise.penche = 0.0
				range_le()
		LIBRE:
			_chute += delta
			_roule(minf(delta, 0.034))
			_ses_pattes(delta)
			if _calme < 1.2:
				_flotte(minf(delta, 0.034))
				_dessine()
			_pose()
		REVIENT:
			_rentre(delta)


func _roule(dt: float) -> void:
	var r := rayon()
	var la_haut: bool = _ou.y > _bord.y - 0.05 and _depasse(_ou) < 0.012
	var bas: float = _bord.y + r if la_haut else r
	_vit.y -= 9.8 * dt
	var plat := Vector3(_vit.x, 0, _vit.z)
	var hier := _ou
	_ou += _vit * dt
	if _ou.y <= bas:
		_ou.y = bas
		if _vit.y < -0.6:
			Bruitages.joue("tombe_bois", clampf(-_vit.y * 0.12, 0.05, 0.4), 1.5)
			_vit.y *= -0.22
			plat = _sens * 1.25  # en tombant, il a pris de l'élan
		else:
			_vit.y = 0.0
		var frein := 0.20 if la_haut else (0.58 if Relief.accroche(_ou) > 0.5 else 0.36)
		plat = plat.move_toward(Vector3.ZERO, frein * dt)
	# les murs et les meubles le renvoient
	var o := Relief.obstacle(_ou, r) if not la_haut else Vector4.ZERO
	if o.w > 0.0 and o.y < 0.7:
		var n := Vector3(o.x, 0, o.z).normalized()
		_ou += n * o.w
		if plat.dot(n) < 0.0:
			plat -= n * plat.dot(n) * 1.35
			plat *= 0.6
	_vit = Vector3(plat.x, _vit.y, plat.z)
	if _pts.size() >= LONG:  # il n'y a plus rien sur le tube
		_vit.x *= exp(-dt * 5.0)
		_vit.z *= exp(-dt * 5.0)
		if not _dit:
			_dit = true
			deroule.emit()
	if plat.length() > 0.04:
		_sens = plat.normalized()
	_angle += (_ou - hier).length() / r
	# le papier sort derrière lui
	var sous := _ou - Vector3(0, r - 0.002, 0) if _ou.y <= bas + 0.01 else _ou - _sens * r
	while _pts.size() < LONG and _pts[-1].distance_to(sous) > PAS:
		var q := _pts[-1].move_toward(sous, PAS)
		_pts.append(q)
		_avant.append(q)
		_calme = 0.0
	if plat.length() > 0.25 and _t_bruit < 0.0 and _pts.size() < LONG:
		_t_bruit = randf_range(0.22, 0.34)
		var fort := clampf(plat.length() * 0.34, 0.08, 0.5)
		Bruitages.joue("papier", fort, randf_range(0.9, 1.15), _ou)
	if plat.length() > 0.02 or _ou.y > bas + 0.005:
		_calme = 0.0
	else:
		_calme += dt


## Le ruban : des points qui se tiennent par la main. Il pend, il tombe, il se froisse.
func _flotte(dt: float) -> void:
	var n := _pts.size()
	var chute := Vector3(0, -5.5 * dt * dt, 0)
	for i in range(PEND, n):
		var p := _pts[i]
		var v := (p - _avant[i]) * 0.90
		_avant[i] = p
		if p.y < 0.004:
			v *= Vector3(0.35, 0.0, 0.35)
		_pts[i] = p + v.limit_length(0.05) + chute
	for tour in 7:
		for i in range(PEND, n):
			var d := _pts[i] - _pts[i - 1]
			var l := d.length()
			if l <= PAS and l > PAS * 0.72:  # il plie, mais il ne se tasse pas tout à fait
				continue
			var trop := d * ((l - clampf(l, PAS * 0.72, PAS)) / maxf(l, 1e-5))
			if i == PEND:
				_pts[i] -= trop
			else:
				_pts[i] -= trop * 0.5
				_pts[i - 1] += trop * 0.5
	for i in range(PEND, n):
		var p := _pts[i]
		var s := _depasse(p)
		if s < 0.012:  # sur le meuble, ou contre lui
			if p.y > _bord.y - 0.05:
				p.y = maxf(p.y, _bord.y + 0.002)
			elif s > -0.12:
				p += _bord.repere.basis.z * (0.012 - s)
		p.y = maxf(p.y, 0.003)
		_pts[i] = p


## Ses pattes poussent le rouleau et emportent le papier.
func _ses_pattes(delta: float) -> void:
	var ici: Array[Vector3] = []
	for o: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		ici.append(chat._pres(o, Toucher.PATTE))
	var r := rayon()
	if _hier.size() == 4 and chat.position.distance_to(_ou) < 1.4:
		for i in 4:
			var bouge := (ici[i] - _hier[i]) / maxf(delta, 0.001)
			var d := (_ou - ici[i]) * Vector3(1, 0.3, 1)
			if d.length() < r + 0.022 and _ou.y < 0.3:
				var n := (d * Vector3(1, 0, 1)).normalized()
				var elan := (bouge - _vit).dot(n)
				if elan > 0.05:
					_vit += n * minf(elan * 1.05, 1.5)
			if bouge.length() > 0.10 and bouge.length() < 6.0 and ici[i].y < 0.06:
				_tire(ici[i], bouge * delta)
	_hier = ici


func _tire(patte: Vector3, de: Vector3) -> void:
	for i in range(PEND, _pts.size()):
		var d := _pts[i] - patte
		if absf(d.x) > 0.05 or absf(d.z) > 0.05 or absf(d.y) > 0.05:
			continue
		var k := 1.0 - smoothstep(0.02, 0.05, d.length())
		_pts[i] += Vector3(de.x, clampf(de.y, 0.0, 0.01), de.z) * k * 0.75
		_calme = 0.0


# ---------------------------------------------------------------- et ça se range


func _rentre(delta: float) -> void:
	_t += delta
	var vite := int(_t * 46.0) - int((_t - delta) * 46.0)
	for i in vite:
		if _pts.size() > PEND:
			_pts.remove_at(_pts.size() - 1)
			_avant.remove_at(_avant.size() - 1)
	var r := rayon()
	var la := _pts[-1] + Vector3(0, r, 0)
	if _pts.size() <= PEND:
		la = _bord.ou + Vector3(0, PLEIN, 0)
	var d := (la - _ou) * Vector3(1, 0, 1)
	_angle -= d.length() / r * minf(delta * 14.0, 1.0)
	if d.length() > 0.01:
		_sens = _sens.slerp(-d.normalized(), minf(delta * 9.0, 1.0)).normalized()
		_sens = (_sens * Vector3(1, 0, 1)).normalized() if _sens.length() > 0.1 else _vers
	_ou = _ou.lerp(la, 1.0 - exp(-delta * 14.0))
	if vite > 0 and _t_bruit < 0.0 and _pts.size() > PEND:
		_t_bruit = 0.20
		Bruitages.joue("papier", 0.35, randf_range(1.2, 1.4))
	_dessine()
	_pose()
	if _pts.size() <= PEND and _ou.distance_to(la) < 0.004:
		range_le()
		Bruitages.joue("tape", 0.3, 1.2)


func _pose() -> void:
	var r := rayon()
	# couché : son axe est en travers de la route
	var axe := Vector3(_sens.z, 0, -_sens.x)
	_rouleau.transform = Transform3D(
		Basis(axe, _angle) * Basis(_sens, axe, _sens.cross(axe)).orthonormalized(), _ou
	)
	_tour.scale = Vector3(r, 1.0, r)
	var sol: float = _bord.y if _ou.y > _bord.y - 0.05 and _depasse(_ou) < 0.0 else 0.0
	_ombre.position = Vector3(_ou.x, sol + 0.008, _ou.z)
	_ombre.visible = _ou.y - sol < 0.2


func _dessine() -> void:
	var n := _pts.size()
	_maille.clear_surfaces()
	if n < 2:
		return
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var teintes := PackedColorArray()
	var cote := Vector3(_vers.z, 0, -_vers.x)
	var lisse := _adoucit(_adoucit(_pts))  # le papier ondule, il ne fait pas des dents de scie
	for i in n:
		var t := lisse[mini(i + 2, n - 1)] - lisse[maxi(i - 2, 0)]
		if t.length_squared() > 1e-8:
			t = t.normalized()
			var c := cote - t * t.dot(cote)
			if c.length_squared() > 0.02:
				cote = c.normalized()
		var haut := t.cross(cote).normalized()
		if haut.y < 0.0:
			haut = -haut
		# une petite vague : jamais une bande de carton
		var vague := haut * 0.0022 * (1.0 + sin(i * 1.7)) if _pts[i].y < 0.02 else Vector3.ZERO
		var q := lisse[i] + vague
		sommets.append(q - cote * LARGE * 0.5)
		sommets.append(q + cote * LARGE * 0.5)
		normales.append(haut)
		normales.append(haut)
		# le pointillé, d'une feuille à la suivante
		var c := PAPIER.darkened(0.16 if i % 3 == 0 else 0.0)
		teintes.append(c)
		teintes.append(c)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = sommets
	a[Mesh.ARRAY_NORMAL] = normales
	a[Mesh.ARRAY_COLOR] = teintes
	_maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)


static func _adoucit(l: PackedVector3Array) -> PackedVector3Array:
	var r := l.duplicate()
	for i in range(1, l.size() - 1):
		r[i] = (l[i - 1] + l[i] * 2.0 + l[i + 1]) * 0.25
	return r
