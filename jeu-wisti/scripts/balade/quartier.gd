class_name Quartier
extends Node3D
## Le quartier de Wisti, dehors. Le plan est dans atelier/quartier/plan.py, la lumière est lancée
## par rayons dans Blender puis repeinte (atelier/quartier) ; heure_dehors.gd la met à l'heure.

const D := "res://decor/quartier/"
const ETANG := Vector4(-10.4, -9.4, 2.9, 2.0)
const VERS := Vector3(0.52, -0.60, 1.0)  ## où va le soleil
const FONTAINE := Vector2(9.6, 1.5)
const MAISON := Vector3(-3.0, 0.0, 13.2)
## L'herbe : clair, sombre, puis les deux couleurs de ses fleurs.
const VERTS := [Color("#6B893A"), Color("#3A5527"), Color("#F3EFE0"), Color("#F0C94A")]
## image, ombreur, mousse au pied
const MATIERES := {
	"crepi": 1.0,
	"pierre": 0.9,
	"tuiles": 0.0,
	"bois": 0.0,
	"ecorce": 0.6,
	"uni": 0.0,
	"dalles": 0.0,
}
const POLLEN: Array[int] = [0, 16, 30, 40, 60, 60, 60]  ## selon la finesse

static var _demandes: Array[String] = []

var heure := HeureDehors.new()
var curieux := Vector2.INF  ## quelqu'un se penche au bord : un poisson vient voir

var _lucioles: Lueurs
var _au_sol: ShaderMaterial
var _herbe: ShaderMaterial
var _ombres := Ombres.new()
var _eau: ShaderMaterial
var _pollen: CPUParticles3D
var _libre: Image
var _pas: Image
var _herbes: Array[MultiMeshInstance3D] = []
var _pre: Terrain  ## les brins, un par un, juste devant nous
var _herbier: Herbier
var _portee := 9.5  ## au-delà, seules les grandes plantes se voient (m)
var _touffes := 1.0  ## la part qu'on en montre
var _poissons: Array[Vector4] = []
var _pres_du_bord := 0.0
var _bord := Vector2.ZERO
var _t := 0.0


## Commence à charger le décor pendant que tu traces ton chemin : la porte s'ouvrira sans attendre.
static func prepare() -> void:
	if not _demandes.is_empty():
		return
	for f in ["zones", "pas", "sol_lumiere", "murs_lumiere", "libre", "feuilles", "plantes", "eau"]:
		_demandes.append(D + f + ".png")
	_demandes.append_array(HeureDehors.new().images())
	for f in ["paves", "dalles", "terre", "terreau", "herbe", "crepi", "pierre", "tuiles", "bois"]:
		_demandes.append(D + f + ".png")
	_demandes.append_array([D + "ecorce.png", D + "autour.hdr"])
	for f in ["sol", "herbes", "sondes_r", "sondes_v", "sondes_b", "harnais", "harnais_bibou"]:
		_demandes.append(D + f + ".res")
	for i in 8:
		_demandes.append_array([D + "dur_%d.res" % i, D + "feuillage_%d.res" % i])
	for f in _demandes:
		ResourceLoader.load_threaded_request(f)


## Vrai quand tout est arrivé.
static func pret() -> bool:
	for f in _demandes:
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true


## Rend la mémoire du téléphone.
static func oublie() -> void:
	for f in _demandes:
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(f)
	_demandes.clear()


func _ready() -> void:
	var soleil := DirectionalLight3D.new()
	var lueur: Vector3 = heure.globales().or_soleil
	var fort := maxf(lueur.x, maxf(lueur.y, lueur.z))
	soleil.light_color = Color(lueur.x / fort, lueur.y / fort, lueur.z / fort).linear_to_srgb()
	soleil.light_energy = 9.0 / PI * fort
	soleil.shadow_enabled = true
	soleil.shadow_bias = 0.03  # l'ombre part de la patte, pas à côté
	soleil.shadow_normal_bias = 1.0
	soleil.shadow_blur = 0.8
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	soleil.directional_shadow_max_distance = 5.0
	add_child(soleil)
	add_child(_ombres)
	var averse := Averse.new()
	averse.montre(heure.temps())
	add_child(averse)
	soleil.look_at_from_position(-VERS, Vector3.ZERO)
	_libre = (load(D + "libre.png") as Texture2D).get_image()
	_pas = (load(D + "pas.png") as Texture2D).get_image()
	_ciel()
	_bati()
	_verdure()
	_eaux()
	_fait_pollen()
	_allume()
	_globales()


## Les ombreurs de Wisti lisent la lumière de dehors tant qu'il est dehors.
func _globales() -> void:
	var g := heure.globales()
	var sondes := heure.sondes()
	for c in 3:
		g["sondes_" + "rvb"[c]] = sondes[c]
	for nom: String in g:
		RenderingServer.global_shader_parameter_set(nom, g[nom])
	RenderingServer.global_shader_parameter_set("sol_dehors", load(D + "sol_lumiere.png"))
	RenderingServer.global_shader_parameter_set("dehors", 1.0)
	RenderingServer.global_shader_parameter_set("plein_air", 0.0)
	Lieux.dehors = air
	Lumieres.dehors = au_soleil
	Lumieres.regarde_dehors(heure.moment)


func _exit_tree() -> void:
	Lieux.dehors = Callable()
	Lumieres.dehors = Callable()
	RenderingServer.global_shader_parameter_set("dehors", 0.0)
	# le reste, c'est la pièce qui le remet (Piece.reprend)


func _matiere(ombreur: String, images: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/dehors/%s.gdshader" % ombreur)
	m.render_priority = Robe.DERNIER if ombreur in ["feuillage", "herbe"] else 0
	for nom: String in images:
		m.set_shader_parameter(nom, load(D + images[nom]))
	return m


func _pose(maille: Mesh, m: Material, ou := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = maille
	mi.material_override = m
	mi.position = ou
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _ciel() -> void:
	var boule := SphereMesh.new()
	boule.radius = 60.0
	boule.height = 120.0
	boule.radial_segments = 48
	boule.rings = 24
	var ciel := _matiere("ciel", {"image": heure.ciel()})
	ciel.set_shader_parameter("clair", heure.vaut("ciel"))
	_pose(boule, ciel)


func _bati() -> void:
	var sols := {"zones": "zones.png", "lumiere": "sol_lumiere.png", "ciel": heure.ciel()}
	for s: String in ["paves", "dalles", "terre", "terreau", "herbe"]:
		sols[s] = s + ".png"
	var la_nuit: bool = heure.vaut("reverberes") > 0.0
	if la_nuit:
		sols["lampes"] = "heures/sol_lampes.png"
	_au_sol = _matiere("sol", sols)
	_au_sol.set_shader_parameter("clair", heure.vaut("ciel"))
	_pose(load(D + "sol.res"), _au_sol)
	var faites := {}
	for nom: String in MATIERES:
		var image := "crepi.png" if nom == "uni" else nom + ".png"
		var m := _matiere("dur", {"image": image, "lumiere": "murs_lumiere.png"})
		m.set_shader_parameter("mousse", MATIERES[nom])
		if la_nuit:
			m.set_shader_parameter("lampes", load(D + "heures/murs_lampes.png"))
		faites[nom] = m
	faites["vitre"] = _matiere("vitre", {"ciel": heure.ciel()})
	faites["vitre"].set_shader_parameter("clair", 0.78 * heure.vaut("ciel"))
	for i in 8:
		var maille: ArrayMesh = load(D + "dur_%d.res" % i)
		var mi := _pose(maille, null)
		for k in maille.get_surface_count():
			mi.set_surface_override_material(k, faites[maille.surface_get_name(k)])


func _verdure() -> void:
	var feuilles := _matiere("feuillage", {"image": "feuilles.png"})
	for i in 8:
		_pose(load(D + "feuillage_%d.res" % i), feuilles)
	_herbe = _matiere("herbe", {"image": "plantes.png"})
	var pre := _matiere("gazon_rue", {"zones": "zones.png", "lumiere": "sol_lumiere.png"})
	pre.set_shader_parameter("couleurs", PackedColorArray(VERTS))
	_pre = Terrain.new(pre)
	add_child(_pre)
	var touffe := _touffe()
	_herbier = load(D + "herbes.res")
	for mm: MultiMesh in _herbier.carres:
		mm.mesh = touffe
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _herbe
		mi.extra_cull_margin = 0.6
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_herbes.append(mi)


## Deux images croisées, en deux étages pour que le vent les courbe.
func _touffe() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	for c in 2:
		var cote := Vector3(0.25, 0, 0) if c == 0 else Vector3(0, 0, 0.25)
		for k in 3:
			var h := k / 2.0
			for s: float in [-1.0, 1.0]:
				p.append(cote * s + Vector3(0, h, 0))
				uv.append(Vector2(0.5 + 0.5 * s, 1.0 - h))
			if k < 2:
				var b := c * 6 + k * 2
				i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


func _eaux() -> void:
	var images := {"rides": "eau.png", "ciel": heure.ciel(), "lumiere": "sol_lumiere.png"}
	_eau = _matiere("eau", images)
	_eau.set_shader_parameter("clair", 0.68 * heure.vaut("ciel"))
	for i in 3:
		_poissons.append(Vector4(ETANG.x + i * 0.8 - 0.8, ETANG.y, i * 2.0, 1.0))
	_pose(_disque(ETANG.z + 0.05, ETANG.w + 0.05), _eau, Vector3(ETANG.x, -0.10, ETANG.y))
	var bassin := _matiere("eau", images)
	var loin: Array[Vector4] = [Vector4(99, 99, 0, 0), Vector4(99, 99, 0, 0), Vector4(99, 99, 0, 0)]
	bassin.set_shader_parameter("clair", 0.68 * heure.vaut("ciel"))
	bassin.set_shader_parameter("poissons", loin)
	bassin.set_shader_parameter("remous", 1.7)
	bassin.set_shader_parameter("fond", Color(0.36, 0.56, 0.56))
	_pose(_disque(1.36, 1.36), bassin, Vector3(FONTAINE.x, 0.40, FONTAINE.y))
	_pose(_disque(0.52, 0.52), bassin, Vector3(FONTAINE.x, 1.08, FONTAINE.y))
	var coupelle := bassin.duplicate()
	coupelle.set_shader_parameter("remous", 0.35)
	_pose(_disque(0.146, 0.146), coupelle, Vector3(7.45, 0.045, 2.05))
	_jets()


static func _disque(a: float, b: float) -> ArrayMesh:
	var p := PackedVector3Array([Vector3.ZERO])
	var i := PackedInt32Array()
	for k in 48:
		var w := TAU * k / 48.0
		p.append(Vector3(cos(w) * a, 0, sin(w) * b))
		i.append_array([0, k + 1, (k + 1) % 48 + 1])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


## Douze filets qui débordent de la vasque, et un petit bouquet au sommet.
func _jets() -> void:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	for k in 20:
		var haut := k >= 12
		var w := TAU * (k / 12.0 if not haut else (k - 12) / 8.0 + 0.05)
		var dir := Vector3(cos(w), 0, sin(w))
		var cote := Vector3(-sin(w), 0, cos(w))
		var de := dir * (0.58 if not haut else 0.02) + Vector3(0, 1.10 if not haut else 1.62, 0)
		var v := dir * (0.55 if not haut else 0.42) + Vector3(0, 0.25 if not haut else 1.25, 0)
		var fin := 0.40 if not haut else 1.10
		var duree := (v.y + sqrt(v.y * v.y + 19.62 * (de.y - fin))) / 9.81
		for j in 9:
			var t := duree * j / 8.0
			var q := de + v * t + Vector3(0, -4.905 * t * t, 0)
			var l := (0.030 + 0.030 * j / 8.0) * (0.6 if haut else 1.0)
			for s: float in [-1.0, 1.0]:
				p.append(q + cote * s * l)
				uv.append(Vector2(0.5 + 0.5 * s, j / 8.0))
				uv2.append(Vector2(fmod(k * 0.37, 1.0), 0))
			if j < 8:
				var b := k * 18 + j * 2
				i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_TEX_UV2] = uv2
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	_pose(m, _matiere("jet", {"rides": "eau.png"}), Vector3(FONTAINE.x, 0, FONTAINE.y))


## Le soir, les réverbères s'allument ; la nuit, plus de pollen : des lucioles.
func _allume() -> void:
	var fort: float = heure.vaut("reverberes")
	if fort > 0.0:
		var halos := Lueurs.reverberes()
		halos.force = fort
		add_child(halos)
	if il_fait_nuit():
		_pollen.visible = false
		_lucioles = Lueurs.lucioles(34, Vector3(0, 0.55, 0), Vector3(1, 0.8, 1) * Lueurs.AUTOUR)
		add_child(_lucioles)


func il_fait_nuit() -> bool:
	return heure.etat() in ["soir", "nuit"]


## Du pollen et des graines de pissenlit, dans l'air doré, autour de nous.
func _fait_pollen() -> void:
	_pollen = CPUParticles3D.new()
	_pollen.lifetime = 9.0
	_pollen.preprocess = 9.0
	_pollen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_pollen.emission_box_extents = Vector3(3.2, 0.9, 3.2)
	_pollen.gravity = Vector3.ZERO
	_pollen.direction = Vector3(0.5, 0.15, 0.9)
	_pollen.spread = 60.0
	_pollen.initial_velocity_min = 0.03
	_pollen.initial_velocity_max = 0.14
	_pollen.scale_amount_min = 0.5
	_pollen.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.6, 1.35, 0.85, 0.75)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color.WHITE)
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = g
	q.material = m
	_pollen.mesh = q
	add_child(_pollen)


func _process(delta: float) -> void:
	_t += delta
	if curieux != Vector2.INF:
		var milieu := Vector2(ETANG.x, ETANG.y)
		_bord = curieux + (milieu - curieux).normalized() * 1.25
	_pres_du_bord = move_toward(_pres_du_bord, float(curieux != Vector2.INF), delta * 0.35)
	for i in 3:  # les poissons tournent sans se presser, chacun sa ronde
		var a := _t * (0.13 + 0.03 * i) * (1.0 if i != 1 else -1.0) + i * 2.1
		var ou := func(b: float) -> Vector2:
			return Vector2(
				ETANG.x + 0.5 * i - 0.2 + (1.55 - 0.3 * i) * cos(b) + 0.35 * sin(b * 2.3),
				ETANG.y + (1.05 - 0.15 * i) * sin(b) + 0.2 * cos(b * 1.7)
			)
		var ici: Vector2 = ou.call(a)
		var v: Vector2 = ou.call(a + (0.05 if i != 1 else -0.05)) - ici
		if i > 0 and _pres_du_bord > 0.0:
			var k := smoothstep(0.0, 1.0, _pres_du_bord)
			var b := _t * (0.55 if i == 1 else -0.42) + i
			var la := _bord + Vector2(cos(b), 0.7 * sin(b)) * 0.34 * i
			ici = ici.lerp(la, k)
			v = v.lerp(Vector2(-sin(b), 0.7 * cos(b)) * (1.0 if i == 1 else -1.0), k)
		_poissons[i] = Vector4(ici.x, ici.y, atan2(v.x, v.y), 1.0)
	_eau.set_shader_parameter("poissons", _poissons)


## Le poil et les yeux de Wisti reflètent le ciel et les façades.
func reflets(chat: Chat) -> void:
	var autour: Texture2D = load(D + "autour.hdr")
	Robe.reflete(chat, autour, heure.teinte())
	Robe.adapte(chat, Heure.selon(Heure.ADAPTE))


func poisson(i: int) -> Vector3:
	return Vector3(_poissons[i].x, -0.12, _poissons[i].y)


## Wisti assombrit le sol sous lui et couche l'herbe où il passe.
func eclaire(chat: Chat) -> void:
	var oeil := chat.camera if chat.camera else get_viewport().get_camera_3d()
	Robe.vu_par(chat, oeil)
	_ombres.vient_de(Vector4(chat.global_position.x, 4.0, chat.global_position.z, 1.5))
	_ombres.suit(0, chat, oeil.global_position if oeil else Vector3(0, 2, 3))
	_pollen.position = chat.global_position + Vector3(0, 0.75, 0)
	if _lucioles:
		_lucioles.suivent(chat.global_position, Vector3(1, 1, 1) * Lueurs.AUTOUR)
	heure.pres_de(chat.visage())


func qualite(niveau: int) -> void:
	var n := POLLEN[clampi(niveau, 0, POLLEN.size() - 1)]
	_pollen.emitting = n > 0
	if n > 0:
		_pollen.amount = n
	_portee = 5.0 if niveau < 2 else (7.0 if niveau < 4 else 8.5)
	_herbe.set_shader_parameter("portee", _portee)
	_pre.visible = niveau >= 2
	_touffes = 1.0 if niveau >= 3 else (2 + niveau) / 5.0


## Loin de l'œil, la petite herbe est effacée : inutile de la faire calculer.
func montre_l_herbe(oeil: Vector3) -> void:
	for i in _herbes.size():
		var b := _herbier.boites[i]
		var pres := oeil.distance_to(oeil.clamp(b.position, b.end)) < _portee + 0.6
		var mm := _herbes[i].multimesh
		var n := int(mm.instance_count * _touffes) if pres else _herbier.grandes[i]
		if mm.visible_instance_count != n:
			mm.visible_instance_count = n
		_herbes[i].visible = n > 0


# ---------------------------------------------------------------- où l'on peut aller


## Distance (m) au premier obstacle, autour de ce point.
func air(p: Vector2) -> float:
	return _lit(p).r * 2.55


## Ce qu'il a sous les pattes, pour le bruit de ses pas.
func sol_pour_ses_pas(p: Vector3) -> String:
	var c := Vector2i(((Vector2(p.x, p.z) - PlanQuartier.COIN) * 10.0).floor())
	c = c.clamp(Vector2i.ZERO, _pas.get_size() - Vector2i.ONE)
	var v := _pas.get_pixel(c.x, c.y).r
	return "pave" if v > 0.75 else ("tapis" if v > 0.25 else "herbe")


## Pareil, mais seulement pour ce qui cacherait Wisti à la caméra.
func vue(p: Vector2) -> float:
	return _lit(p).b * 2.55


## Part de soleil en ce point : on suit le rayon jusqu'au sol.
func au_soleil(p: Vector3) -> float:
	if il_fait_nuit():
		return 0.0
	var s := VERS
	return _lit(Vector2(p.x, p.z) + Vector2(s.x, s.z) * (maxf(p.y, 0.0) / -s.y)).g


func _lit(p: Vector2) -> Color:
	var q := (p - PlanQuartier.COIN) * 12.5 - Vector2(0.5, 0.5)
	var t := _libre.get_size()
	var i := Vector2i(clampi(floori(q.x), 0, t.x - 2), clampi(floori(q.y), 0, t.y - 2))
	var f := (q - Vector2(i)).clamp(Vector2.ZERO, Vector2.ONE)
	var haut := _libre.get_pixel(i.x, i.y).lerp(_libre.get_pixel(i.x + 1, i.y), f.x)
	var bas := _libre.get_pixel(i.x, i.y + 1).lerp(_libre.get_pixel(i.x + 1, i.y + 1), f.x)
	return haut.lerp(bas, f.y)


## Vers où l'air est plus libre.
func ecarte(p: Vector2) -> Vector2:
	var e := 0.12
	return (
		Vector2(
			air(p + Vector2(e, 0)) - air(p - Vector2(e, 0)),
			air(p + Vector2(0, e)) - air(p - Vector2(0, e))
		)
		. normalized()
	)
